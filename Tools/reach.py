"""Which audit matrices a commit reaches, so when a release's matrix check
(every fix card's matrix against the last tag) FAILs, the commit that changed
the cell is found without bisecting 200 commits by hand (v2.1.40, 2026-12-03:
an hour). From the repo root:

  python -I Tools/reach.py build [test.lua ...]
      Runs every fix card's matrix (Tools/audits, Test: lines) with a call
      hook (Tools/offline/run.py, CINE_REACH_DIR) and keeps, per matrix, the
      addon functions it called: Tools/.cache/reach.json. A function is kept
      by its header line's text (and which of the same text it is), not its
      line number, so the map holds while files change around it. 3 runs at
      a time (the hook makes a run 2 to 3 times longer); run again when tests
      says many functions are new to it.
  python -I Tools/reach.py tests [--base REF] [--new REF|staged] [--run]
      The matrices a change reaches and why (default: HEAD vs staged);
      --run runs them, base vs new (new a commit: what it changed).
  python -I Tools/reach.py selftest
      The function finder, the hunk reader and the re-run planner on made-up Lua.
  python -I Tools/reach.py build --all [--stale] [--estimate] [test.lua ...]
      The same for every Lua check in Tools/prerelease.py (its lua_checks:
      the offline check, the sweeps, switchreload, the cost gate, every listed
      and found test) as well as the cards' matrices, at most 3 runs at a time
      through many.py's memory gate (never more: a 16 GB sweep froze the PC
      2026-12-03); the map is saved every 60 runs. --stale: only the runs with
      no entry yet, whose script or a file it names changed, or that called
      into a file edited since. --estimate: count them and add up their last
      times, run nothing. Plain build (and with test names) is the cards' only.
  python -I Tools/reach.py since REF
      What a re-run since REF would run and why (nothing is run): what
      prerelease.py --since REF runs of its Lua checks.
  python -I Tools/reach.py cards --since REF [--all]
      audit.py prerelease for the fix cards' matrices that change reaches (of
      the new cards only; --all: of every card).

What reaches a matrix (or any mapped check): a changed line inside a function it called; a changed
line outside every function (top-level code runs at load, in every matrix); a
changed line in a function the map doesn't know yet (a matrix that called
anything in that file); a deleted file; a .toc change (every matrix). A new
file's lines alone reach nothing (the .toc line that loads it does).

The re-run after a fix (prerelease.py --since REF or --after-fail; rerun_plan
here) first asks unshipped_plan, which needs no map: with no code of the
player's copy changed, only the checks whose script, helper, input, fix card or
dev-only test changed run (2026-12-29: until then every re-run ran them all, as
the map held almost none of a release's checks). Else since_plan runs, of
the Lua checks: those the change reaches as above; those whose own script, or a
Tools file their text names (load.lua, a stand-in, an input; found by the file
names in the text, over what those name in turn), changed; those with no entry
in the map (an unknown check always runs); those whose script or named files
changed since the map was built; and those that called a function (or a file's
top-level code) whose text at REF is not the text the map was built from, since
what it calls now may not be what it called then. All of them when: no map
(format 2, with build --all), a .toc line that is not a file, an .xml, or a data
file or helper under Tools/ that no check names (a baseline, say: it may be
read in a way the text doesn't show). Never narrowed, so run whenever code
changed: luacheck, the compile, the TOCs, the upgrade check, the audit kit, the
addon kits, the scanners, every tool's selftest and the updates on your own
saved settings (their input is outside the repo).

The map (Tools/.cache/reach.json, format 2): per run key (script and
arguments) {file: positions in known[file]}; known[file] is the file's function
keys (header text and its count among the same), append-only, so positions
hold; bodies and tops: a hash of each function's text and of the file's lines
outside functions, from before the first run; sums: each file's hash;
scripts: a hash of each check's script and the files it names.
"""
import concurrent.futures
import copy
import fnmatch
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "Tools"))
import audit  # noqa: E402

MAP = os.environ.get("CINE_REACH_MAP") or os.path.join(ROOT, "Tools", ".cache", "reach.json")  # (CINE_REACH_MAP: a trial map)
SEP = "\x1f"
PY = sys.executable


# --- the functions in a Lua file, without running it ---------------------------

LONG_OPEN = re.compile(r"\[(=*)\[")
NAME = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
NUMBER = re.compile(r"0[xX][0-9A-Fa-f]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?")


def functions(text):
    """[(first line, last line, key)] for every function in text (1-based lines).
    key: the header line's text, stripped, and its count among same-text lines."""
    lines = text.split("\n")
    out, stack = [], []  # stack: (kind, line)
    i, n, line = 0, len(text), 1

    def long_end(j, eqs):
        close = "]" + eqs + "]"
        k = text.find(close, j)
        return n if k < 0 else k + len(close)
    prev = ""  # (the last token's end, outside comments: "." ":" ".." or other)
    while i < n:
        c = text[i]
        if c == "\n":
            line += 1
            i += 1
        elif c in " \t\r":
            i += 1
        elif c == "-" and text.startswith("--", i):
            m = LONG_OPEN.match(text, i + 2)
            if m:
                k = long_end(m.end(), m.group(1))
            else:
                k = text.find("\n", i)
                k = n if k < 0 else k
            line += text.count("\n", i, k)
            i = k
        elif c == "[" and LONG_OPEN.match(text, i):
            m = LONG_OPEN.match(text, i)
            k = long_end(m.end(), m.group(1))
            line += text.count("\n", i, k)
            i = k
            prev = "s"
        elif c in "\"'":
            k = i + 1
            while k < n and text[k] != c and text[k] != "\n":
                k += 2 if text[k] == "\\" else 1
            line += text.count("\n", i, min(k + 1, n))
            i = k + 1
            prev = "s"
        elif c.isalpha() or c == "_":
            m = NAME.match(text, i)
            word = m.group(0)
            # (t.end / t:do are fields, not keywords; "a .. end" isn't.)
            if prev not in (".", ":"):
                if word in ("function", "if", "do", "repeat"):
                    stack.append((word, line))
                elif word in ("end", "until") and stack:
                    kind, first = stack.pop()
                    if kind == "function":
                        out.append((first, line))
            i = m.end()
            prev = "w"
        elif c.isdigit():
            m = NUMBER.match(text, i)
            i = m.end()
            prev = "n"
        elif c == "." and text.startswith("..", i):
            k = i + 3 if text.startswith("...", i) else i + 2
            i = k
            prev = ".."
        else:
            prev = c
            i += 1
    # (Keyed by the header line's text and its count among lines of the same
    # text; several functions on one line share its key.)
    keys, count, fixed = {}, {}, []
    for first, last in sorted(out):
        head = lines[first - 1].strip() if first - 1 < len(lines) else ""
        # (ns.Module("part", function() ... end): a whole file's code, run at
        # load when the part is on: its lines are the file's top level.)
        if head.startswith("ns.Module("):
            continue
        if first not in keys:
            count[head] = count.get(head, 0) + 1
            keys[first] = "%s%s%d" % (head, SEP, count[head])
        fixed.append((first, last, keys[first]))
    return fixed


def innermost(funcs, line):
    """The key of the smallest function holding line, or None (top-level)."""
    best = None
    for first, last, key in funcs:
        if first <= line <= last and (best is None or last - first < best[1] - best[0]):
            best = (first, last, key)
    return best and best[2]


# --- the map -------------------------------------------------------------------

def card_tests(paths=None):
    tests = []
    for card in audit.all_cards():
        for t in card["tests"]:
            if t not in tests and (not paths or t[0] in paths):
                tests.append(t)
    return tests


def test_key(test, args):
    return " ".join([test] + list(args))


def text_sha(text):
    """A short hash of a file's text, line ends alike (git's show and a worktree read differ in them)."""
    return hashlib.sha1(text.replace("\r\n", "\n").encode("utf-8", "replace")).hexdigest()[:16]


def fn_hashes(text):
    """({function key: hash of its text}, hash of the lines outside every function): what a function's calls
    can depend on. Nested functions count in their parent's."""
    lines = text.replace("\r\n", "\n").split("\n")
    funcs = functions(text)
    out, covered = {}, set()
    for first, last, key in funcs:
        out[key] = hashlib.sha1("\n".join(lines[first - 1:last]).encode("utf-8", "replace")).hexdigest()[:12]
        covered.update(range(first, last + 1))
    top = [l for i, l in enumerate(lines, 1) if i not in covered and l.strip()]
    return out, hashlib.sha1("\n".join(top).encode("utf-8", "replace")).hexdigest()[:12]


# (The map's file, format 2: a check's entry is {file: [positions in known[file]]}, not the header texts, so
# it is a tenth of the size (47 MB for the 434 matrices alone before). known[file] only ever grows, so a
# position keeps its meaning. A format 1 file is read as if converted.)
FORMAT = 2


def load_map():
    try:
        with open(MAP, encoding="utf-8") as f:
            data = json.load(f)
    except (OSError, ValueError):
        return None
    data.setdefault("checks", {})
    if data.get("format", 1) < 2:
        index = {}
        for entry in data["tests"].values():
            for path, keys in list(entry.items()):
                if path not in index:
                    index[path] = {k: i for i, k in enumerate(data["known"].get(path, ()))}
                entry[path] = [index[path][k] for k in keys if k in index[path]]
    for section in ("tests", "checks"):
        for entry in data[section].values():
            for path in entry:
                entry[path] = set(entry[path])
    return data


def save_map(data):
    out = dict(data)
    out["format"] = FORMAT
    for section in ("tests", "checks"):
        out[section] = {k: {p: sorted(v) for p, v in e.items()} for k, e in data[section].items()}
    out.pop("_idx", None)
    os.makedirs(os.path.dirname(MAP), exist_ok=True)
    tmp = MAP + ".%d.tmp" % os.getpid()
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(out, f)
    os.replace(tmp, MAP)


def fn_index(data, path):
    """{function key: position in known[path]}, kept in memory only."""
    cache = data.setdefault("_idx", {})
    if path not in cache:
        cache[path] = {k: i for i, k in enumerate(data["known"].get(path, ()))}
    return cache[path]


def read_reach_files(folder, code_dir=None, tag=None):
    """{run name: {file: {line defined, ...}}} from the runs in folder; code_dir: only runs made there (a
    test's own copy of the code, as switchreload's, has another first line: code_dir None takes every run)."""
    out = {}
    for name in os.listdir(folder):
        if not name.endswith(".txt") or (tag and not name.startswith(tag + ".")):
            continue
        with open(os.path.join(folder, name), encoding="utf-8", errors="replace") as f:
            first = f.readline().strip()
            if code_dir is not None:
                try:
                    if not os.path.samefile(first, code_dir):
                        continue
                except OSError:
                    continue
            for row in f:
                parts = row.rstrip("\n").split("\t")
                if len(parts) == 3:
                    out.setdefault(name.split(".")[0], {}).setdefault(parts[0], set()).add(int(parts[1]))
    return out


def player_lua_files():
    out = audit.git("ls-files", "--cached", "--others", "--exclude-standard", "--", "*.lua").stdout.split()
    return [f for f in out if not f.startswith(("Tools/", ".claude/", "Release/", "docs/"))
            and os.path.isfile(os.path.join(ROOT, f))]


def all_items(paths=None, everything=False):
    """[(key, argv after python -I, is a fix card's matrix)]: the cards' matrices, and with everything every
    Lua check of prerelease.py too (its own list: Tools/prerelease.py lua_checks)."""
    items, seen = [], set()
    for test, args in card_tests(paths):
        k = test_key(test, args)
        if k not in seen:
            seen.add(k)
            items.append((k, ["Tools/offline/run.py", test] + list(args), True))
    if everything:
        import prerelease
        for name, argv, *_ in prerelease.lua_checks():
            k = prerelease.check_key(argv)
            if k not in seen:
                seen.add(k)
                items.append((k, argv, False))
    return items


def merged(data):
    out = dict(data["tests"])
    out.update(data["checks"])
    return out


def stale_items(data, items):
    """The items with no entry, whose script or files it names changed since the map was built, or that
    call into a file that changed since."""
    have = merged(data)
    scripts, sums = data.get("scripts", {}), data.get("sums", {})
    tree = ToolTree()
    now = {}

    def moved(path):
        if path not in now:
            try:
                with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace", newline="") as f:
                    now[path] = text_sha(f.read())
            except OSError:
                now[path] = None
        return now[path] != sums.get(path)
    return [it for it in items if it[0] not in have or scripts.get(it[0]) != tree.closure_sha(it[0], it[1])
            or any(moved(p) for p in have[it[0]])]


def run_checks(items, folder, at_once=3, limit=3600, say=print, cwd=None, each=None):
    """Runs each item (key, argv) with the call hook on, at most at_once at a time through many.py's memory
    gate (a new one waits while the PC has under 4 GB free). {key: (good, seconds, note)}."""
    sys.path.insert(0, os.path.join(ROOT, "Tools", "offline"))
    import many
    results, lock = {}, threading.Lock()

    def one(item):
        key, argv = item[0], item[1]
        env = dict(os.environ, CINE_REACH_DIR=folder, CINE_REACH_RUN=key, CINE_SLOT="1")
        if argv[0].endswith("switchreload.py"):
            argv = argv + ["--jobs", "1"]  # (it runs 3 Lua runs at once by itself: 3 here would be 9)
        with many.room():
            began = time.time()
            with tempfile.TemporaryFile() as f:
                p = subprocess.Popen([PY, "-I"] + argv, cwd=cwd or ROOT, env=env, stdin=subprocess.DEVNULL, stdout=f,
                                     stderr=subprocess.STDOUT)
                try:
                    code = p.wait(timeout=limit)
                except subprocess.TimeoutExpired:
                    many.stop(p)
                    p.wait()
                    code = "stopped after %d s" % limit
                f.seek(0)
                out = f.read().decode("utf-8", "replace")
        good = code == 0 or (item[2] and bool(audit.cells(out)))  # (a matrix: its cells are the answer)
        note = "" if good else "exit %s: %s" % (code, (out.strip().splitlines() or ["no output"])[-1][:120])
        with lock:
            results[key] = (good, time.time() - began, note, out)
            say("%s %s (%.0f s)%s" % ("ok  " if good else "FAIL", key, time.time() - began, "" if good else "  " + note))
        return key
    with concurrent.futures.ThreadPoolExecutor(max(1, min(16, at_once))) as pool:
        # (Every item is queued at once and a free slot takes the next: no batch waits for its slowest run.)
        for fut in concurrent.futures.as_completed([pool.submit(one, it) for it in items]):
            key = fut.result()
            if each:
                each(key, results[key])
    return results


HOOK_SLOWDOWN = 2.5  # (measured 2026-12-22: the 27 runs that finished took 1040 s each on average)
UNTIMED_S = 900  # (a matrix: about 14 minutes under the hook)
MAX_HOURS = 3.0


def projected_hours(known, count, at_once):
    """What a build costs: the timed runs' seconds times the hook's slowdown, the untimed ones at UNTIMED_S,
    over the runs going at once."""
    work = sum(known) * HOOK_SLOWDOWN + (count - len(known)) * UNTIMED_S
    return work / max(1, at_once) / 3600.0


def known_times(items):
    try:
        with open(os.path.join(ROOT, "Tools", ".cache", "prerelease-times.json"), encoding="utf-8") as f:
            times = json.load(f)
    except (OSError, ValueError):
        return []
    import prerelease
    by_key = {prerelease.check_key(argv): name for name, argv, *_ in prerelease.lua_checks()}
    return [times[by_key[it[0]]] for it in items if by_key.get(it[0]) in times]


def estimate_ok(items, at_once):
    """False (and says why) when the build would run over MAX_HOURS: --force starts it anyway."""
    hours = projected_hours(known_times(items), len(items), at_once)
    if hours <= MAX_HOURS:
        return True
    print("reach: %d runs would take about %.1f hours (over %.0f): not started. Drop --all (the fix cards' matrices "
          "only), or pass --force." % (len(items), hours, MAX_HOURS))
    return False


def cmd_build(argv):
    """build [--all] [--stale | --missing] [--with-gates] [--at-once N (3, up to 16)] [--estimate] [--only text] [test.lua ...]"""
    only = audit.opt(argv, "--only", None)
    at_once = int(audit.opt(argv, "--at-once", "3") or 3)
    everything, only_stale, estimate = "--all" in argv, "--stale" in argv, "--estimate" in argv
    paths = [a.replace("\\", "/") for a in argv if not a.startswith("--")]
    items = all_items(paths, everything)
    if only:
        items = [it for it in items if only in it[0]]
    if "--with-gates" not in argv:
        # (switchreload.py ran 3600 s with no output under the hook, 2 of 2 runs, 2026-12-22: it stays unmapped too.)
        items = [it for it in items if "switchreload.py" not in it[0]]
        # (The cost gates of Tools/sim/inert.py take ~700 s a run and fail under the call hook, which slows them:
        # they stay unmapped, so --since always runs them. --with-gates maps them anyway.)
        items = [it for it in items if "Tools/sim/inert.py" not in it[0]]
    old = load_map()
    data = old if old and old.get("format", 1) >= 2 else None
    if "--missing" in argv and data:
        have = merged(data)  # (resume a stopped build: only runs with no entry, edited files or not)
        items = [it for it in items if it[0] not in have]
    elif only_stale and data:
        items = stale_items(data, items)
    if estimate:
        times = {}
        try:
            with open(os.path.join(ROOT, "Tools", ".cache", "prerelease-times.json"), encoding="utf-8") as f:
                times = json.load(f)
        except (OSError, ValueError):
            pass
        import prerelease
        by_key = {prerelease.check_key(argv): name for name, argv, *_ in prerelease.lua_checks()}
        known = [times[by_key[it[0]]] for it in items if by_key.get(it[0]) in times]
        print("reach: %d runs to map (%d with a time from the last prerelease: %.0f s of work, %d without: matrices "
              "or never timed)" % (len(items), len(known), sum(known), len(items) - len(known)))
        print("reach: about %.1f hours at %d at a time (the call hook makes a run %.1fx longer; a run with no time "
              "counts %d s)" % (projected_hours(known, len(items), at_once), at_once, HOOK_SLOWDOWN, UNTIMED_S))
        return 0
    if "--force" not in argv and not estimate_ok(items, at_once):
        return 2
    if not items:
        print("reach: nothing to map (every run has an entry whose script and files are unchanged)")
        return 0
    started = time.time()
    data = data or {"tests": {}, "checks": {}, "known": {}}
    for k in ("sums", "bodies", "tops", "scripts"):
        data.setdefault(k, {})
    old_sums = dict(data["sums"])
    # (What every file looked like before the first run: the map describes these, whatever is edited while it
    # builds; a run that ended on another text of a file counts as calling all of it.)
    snap = {}
    for path in player_lua_files():
        try:
            with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace", newline="") as f:
                snap[path] = f.read()
        except OSError:
            pass
    snap_sha = {p: text_sha(t) for p, t in snap.items()}
    parsed = {}

    def info(path):
        if path not in parsed:
            parsed[path] = (functions(snap[path]), fn_hashes(snap[path]))
        return parsed[path]
    tree = ToolTree()
    folder = tempfile.mkdtemp(prefix="cine-reach-")
    bad = []
    wanted = {it[0]: it for it in items}

    def finish(d):
        d["format"] = FORMAT
        d["built"] = time.strftime("%Y-%m-%d %H:%M")
        d["head"] = audit.git("rev-parse", "HEAD").stdout.strip()
        return d

    def take(key, res):
        """Folds one finished run into the map."""
        item = wanted[key]
        for section in ("tests", "checks"):
            data[section].pop(key, None)
        tag = hashlib.sha1(key.encode("utf-8")).hexdigest()[:16]
        called = read_reach_files(folder, None, tag).get(tag, {})
        for name in [n for n in os.listdir(folder) if n.startswith(tag + ".")]:
            os.remove(os.path.join(folder, name))
        if not res[0]:
            bad.append("%s  %s" % (key, res[2]))
            return
        entry = {}
        for path, defined in called.items():
            if path not in snap:
                continue
            funcs, (hashes, top) = info(path)
            known = data["known"].setdefault(path, [])
            bodies = data["bodies"].setdefault(path, [])
            at = {k: i for i, k in enumerate(known)}
            for _, _, k in funcs:
                if k not in at:
                    at[k] = len(known)
                    known.append(k)
                    bodies.append(None)
                bodies[at[k]] = hashes[k]
            data["tops"][path] = top
            data["sums"][path] = snap_sha[path]
            try:
                with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace", newline="") as f:
                    same = text_sha(f.read()) == snap_sha[path]
            except OSError:
                same = False
            if same:
                by_first = {}
                for first, _, k in funcs:
                    by_first.setdefault(first, k)
                entry[path] = {at[by_first[d]] for d in defined if d in by_first}
            else:  # (edited while this ran: every function of it, so any change to the file reaches this run)
                entry[path] = {at[k] for _, _, k in funcs}
        if entry:
            data["tests" if item[2] else "checks"][key] = entry
            data["scripts"][key] = tree.closure_sha(key, item[1])
        else:
            bad.append("%s  the call hook recorded no function of the addon" % key)

    def say(line):
        print(line)
        sys.stdout.flush()
    # (A batch at a time, saved after each: a build of hours that dies keeps what it did, and a run with no
    # entry is just unmapped, which always runs.)
    at_once = max(1, min(16, int(audit.opt(argv, "--at-once", 3))))
    # (The slowest first, by the last prerelease's times: a long run starts at once next to the short ones and
    # not alone at the end. Runs with no time, the matrices, are short.)
    try:
        with open(os.path.join(ROOT, "Tools", ".cache", "prerelease-times.json"), encoding="utf-8") as f:
            times = json.load(f)
        import prerelease
        by_key = {prerelease.check_key(a): n for n, a, *_ in prerelease.lua_checks()}
        items.sort(key=lambda it: -times.get(by_key.get(it[0]), 0))
    except (OSError, ValueError):
        pass
    done = [0]

    def each(key, res):
        take(key, res)
        done[0] += 1
        if done[0] % 16 == 0:
            save_map(finish(data))  # (saved every 16: a build of hours that dies keeps what it did)
    run_checks(items, folder, at_once=at_once, say=say, each=each)
    save_map(finish(data))
    # (A file whose text is not what an entry not rebuilt saw: that entry is dropped, so it always runs.)
    for key in [k for k in merged(data) if k not in wanted]:
        for section in ("tests", "checks"):
            entry = data[section].get(key)
            if entry and any(p in snap_sha and old_sums.get(p) not in (None, snap_sha[p]) for p in entry):
                del data[section][key]
    shutil.rmtree(folder, ignore_errors=True)
    save_map(finish(data))
    print("reach: %d of %d runs mapped in %.0f s (%d matrices, %d checks, %d files); %s" % (
        len(items) - len(bad), len(items), time.time() - started, len(data["tests"]), len(data["checks"]),
        len(data["known"]), MAP))
    for line in bad:
        print("NOTE reach: not mapped (so it always runs): " + line)
    return 0


# --- what names what under Tools/ ---------------------------------------------------

CODE_EXT = (".lua", ".py")
# (A changed file with one of these that no check names could be read by one in a way the text doesn't show.)
DATA_EXT = (".lua", ".txt", ".json", ".csv", ".tsv", ".xml", ".toc", ".yml", ".yaml", ".cfg", ".ini")
# Files whose readers no text shows (a name built at run time, a tool that is no
# Lua check): the Lua check scripts that read each, () = none of them (what does
# read it runs on every re-run anyway). One not here and unnamed runs all.
# (Since v2.1.66 an addon kit baseline and modules.lua each ran all 1582.)
READ_BY = (
    ("Tools/addon-kit/*.txt", ()),                  # (the addon kit's own tools)
    ("Tools/offline/addon-baseline/*", ()),         # (addon-check.py)
    ("Tools/offline/addon-frames/*.txt", ()),       # (addon-check.py and supportlab/backtest.py)
    ("Tools/viewturn/last-result.txt", ()),         # (a report analyze.py leaves: nothing reads it)
    ("Tools/offline/profile-settings-*.txt", ("Tools/offline/check.lua", "Tools/offline/rangehint.lua")),
    ("Tools/upgrade-declared.txt", ()),             # (upgrade-check.py)
    ("Tools/offline/upgrade-dump.lua", ()),         # (upgrade-check.py)
    ("Tools/offline/modules.lua", ()),              # (opt-in, by modulesall.py)
    ("Tools/offline/modulesall.py", ()),
    ("Tools/offline/modulesbreaks.py", ()),
    ("Tools/offline/many.py", ()),                  # (the runners' queue: no check's result depends on it)
    ("Tools/offline/rangecopies.lua", ()),          # (run by hand: no PASS lines)
    ("Tools/offline/rangecopiescost.lua", ()),
    ("Tools/offline/rangerows.lua", ()),
    ("Tools/viewturn/*", ()),                       # (the camera films' own tools and last result)
    ("Tools/errors/known.lua", ()),                 # (errors.py, the commit hook's own check: no Lua check)
)


def read_by(path, closures):
    """The checks READ_BY says read path, or None when it has no line."""
    for pattern, scripts in READ_BY:
        if fnmatch.fnmatchcase(path, pattern):
            return {k for k, c in closures.items() if any(s in c for s in scripts)}
    return None
TOKEN = re.compile(r"[A-Za-z0-9_][\w.-]*\.(?:lua|txt|json|py|csv|tsv)\b")
GENERIC_DIRS = {"offline", "sim", "Tools", "."}


LUA_COMMENT = re.compile(r"--\[(=*)\[.*?\]\1\]|--[^\n]*", re.S)
PY_COMMENT = re.compile(r'(?m)^\s*#[^\n]*|"""(?:.|\n)*?"""')


def code_only(path, text):
    """text without its comments (and a Python file's docstrings): a file named in a comment isn't one the code
    uses (run.py's comment names reach.py and audit.py; a change to either isn't a change to every check)."""
    return (LUA_COMMENT if path.endswith(".lua") else PY_COMMENT).sub("", text)


class ToolTree:
    """The files under Tools/: which a check's script names (a name in its text, over the Lua and Python files it
    names in turn: dofile("Tools/offline/load.lua"), a stand-in, a baseline), so a changed file reaches the
    checks that use it. Text is read once and only for Lua and Python."""

    def __init__(self, root=None, files=None):
        self.root = root or ROOT
        if files is None:
            out = audit.git("ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "Tools").stdout
            files = [f for f in out.split("\0") if f]
        self.files = [f for f in files if os.path.isfile(os.path.join(self.root, f))]
        self.set = set(self.files)
        self.by_base, self.by_stem = {}, {}
        for f in self.files:
            base = os.path.basename(f)
            self.by_base.setdefault(base, []).append(f)
            self.by_stem.setdefault(os.path.splitext(base)[0], []).append(f)
        self._text, self._refs, self._sha, self._close = {}, {}, {}, {}

    def text(self, path):
        if path not in self._text:
            t = ""
            full = os.path.join(self.root, path)
            if path.endswith(CODE_EXT) and os.path.getsize(full) < 4 * 2 ** 20:
                with open(full, encoding="utf-8", errors="replace") as f:
                    t = code_only(path, f.read())
            self._text[path] = t
        return self._text[path]

    def refs(self, path):
        if path not in self._refs:
            out = set()
            for tok in set(TOKEN.findall(self.text(path))):
                out.update(self.by_base.get(tok, ()))
            out.discard(path)
            self._refs[path] = out
        return self._refs[path]

    def seeds(self, argv):
        out = set()
        for a in argv:
            a = a.replace("\\", "/")
            if a in self.set:
                out.add(a)
            elif "/" not in a and len(a) > 3 and not a.startswith("-"):
                out.update(self.by_stem.get(a, ()))  # (a scenario named without its .lua)
        return out

    def closure(self, key, argv):
        if key not in self._close:
            seen, todo = set(), list(self.seeds(argv))
            while todo:
                f = todo.pop()
                if f not in seen:
                    seen.add(f)
                    todo.extend(self.refs(f))
            self._close[key] = seen
        return self._close[key]

    def file_sha(self, path):
        if path not in self._sha:
            try:
                with open(os.path.join(self.root, path), "rb") as f:
                    self._sha[path] = hashlib.sha1(f.read().replace(b"\r\n", b"\n")).hexdigest()[:12]
            except OSError:
                self._sha[path] = ""
        return self._sha[path]

    def closure_sha(self, key, argv):
        h = hashlib.sha1()
        for f in sorted(self.closure(key, argv)):
            h.update(("%s %s\n" % (f, self.file_sha(f))).encode("utf-8"))
        return h.hexdigest()[:16]

    def mentions(self, needle):
        return {f for f in self.files if f.endswith(CODE_EXT) and needle in self.text(f)}

    def claimed_by(self, path, closures):
        """The checks (closures: {key: files}) whose files hold path or name it (its file name, or the
        folder it sits in when that is a folder of its own: addon-frames/)."""
        keys = {k for k, c in closures.items() if path in c}
        named = self.mentions(os.path.basename(path))
        folder = os.path.basename(os.path.dirname(path))
        if folder and folder not in GENERIC_DIRS and path.count("/") >= 2:
            named |= self.mentions(folder + "/")
        return keys | {k for k, c in closures.items() if c & named}


# --- what a change reaches -------------------------------------------------------

HUNK = re.compile(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@")


def hunks(diff_text):
    """{path: {"status": A|M|D, "old": [(a, b)], "new": [(c, d)]}} from a -U0 diff."""
    files, cur = {}, None
    for row in diff_text.splitlines():
        if row.startswith("diff --git "):
            cur = {"status": "M", "old": [], "new": [], "path": None}
        elif cur is not None and row.startswith("new file mode"):
            cur["status"] = "A"
        elif cur is not None and row.startswith("deleted file mode"):
            cur["status"] = "D"
        elif cur is not None and row.startswith("--- "):
            if row != "--- /dev/null":
                cur["path"] = row[6:] if row.startswith("--- a/") else row[4:]
        elif cur is not None and row.startswith("+++ "):
            if row != "+++ /dev/null":
                cur["path"] = row[6:] if row.startswith("+++ b/") else row[4:]
            files[cur["path"]] = cur
        elif cur is not None:
            m = HUNK.match(row)
            if m:
                a, b = int(m.group(1)), int(m.group(2) or "1")
                c, d = int(m.group(3)), int(m.group(4) or "1")
                cur["old"].append((a, b))
                cur["new"].append((c, d))
    return files


def code_line(lines, ln):
    s = lines[ln - 1].strip() if 0 < ln <= len(lines) else ""
    return bool(s) and not (s.startswith("--") and not s.startswith(("--[[", "--[=")))


def show(ref, path):
    if ref == "worktree":
        try:
            with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace", newline="") as f:
                return f.read()
        except OSError:
            return ""
    spec = (":" + path) if ref == "staged" else "%s:%s" % (ref, path)
    out = audit.git("show", spec)
    return out.stdout if out.returncode == 0 else ""


BLOCK_HEAD = re.compile(r"^(do|if|for|while|repeat|else|elseif)\b")
STRUCTURE = re.compile(r"^(do|end|else|then|repeat|until\b.*|[})\],;]+|end[)}\],;]*)$")
CHAIN = r"[A-Za-z_][\w]*(?:\s*[.:]\s*[A-Za-z_]\w*|\[\s*\"[^\"]*\"\s*\])*"


def statement(lines, ln):
    """The top-level statement a line belongs to: its own text when it starts
    one (or sits in a do/if/for block), else the col-0 line it continues."""
    s = lines[ln - 1]
    t = s.strip()
    if s[:1] not in (" ", "\t") and not STRUCTURE.match(t) and not t.startswith(("}", ")", "]")):
        return t
    k = ln - 1
    while k > 0:
        head = lines[k - 1]
        h = head.strip()
        if head[:1] not in (" ", "\t") and h and not h.startswith("--"):
            # (In a top-level do/if/for block, or after a closed one: the line's own.)
            return t if BLOCK_HEAD.match(h) or STRUCTURE.match(h) else h
        k -= 1
    return t


# (A call at load that only files something away for one reader: what it
# files reaches the matrices whose test file names that reader. Kit tests
# (Dev/*Test.lua) are read by the test kit alone.)
REGISTRY_CALLS = [("ns.TestKit.Define(", "TestKit")]


def top_names(lines, ln):
    """[(name, same file only?)] a top-level line sets, [] for a structural
    line (do, end, a closing bracket), None when it can't be told."""
    t = lines[ln - 1].strip()
    if not t or STRUCTURE.match(t):
        return []
    s = statement(lines, ln)
    if STRUCTURE.match(s):
        return []
    for call, name in REGISTRY_CALLS:
        if s.startswith(call):
            return [(name, None)]
    m = re.match(r"local\s+function\s+(\w+)", s)
    if m:
        return [(m.group(1), True)]
    m = re.match(r"function\s+(%s)" % CHAIN, s)
    if m:
        return [chain_name(m.group(1))]
    m = re.match(r"local\s+([\w\s,]+?)\s*(?:=(?!=)|$)", s)
    if m:
        return [(n.strip(), True) for n in m.group(1).split(",") if n.strip()]
    m = re.match(r"(%s(?:\s*,\s*%s)*)\s*=(?!=)" % (CHAIN, CHAIN), s)
    if m:
        return [chain_name(c.strip()) for c in m.group(1).split(",")]
    # (obj:Method(...) at load: registers obj's events, sets its scripts; it
    # reaches what uses obj. A plain call at load could do anything.)
    m = re.match(r"(%s)\s*:\s*\w+\s*[(\"{]" % r"[A-Za-z_]\w*(?:\.\w+)*", s)
    if m and not m.group(1).startswith("ns."):
        return [chain_name(m.group(1))]
    return None


def chain_name(chain):
    """(search text, same file only?): ns.X.Y -> X.Y anywhere; a capital
    global anywhere; local.x -> local.x in its own file."""
    chain = re.sub(r"\s+", "", chain).replace(":", ".")
    if chain.startswith("ns."):
        return chain[3:], False
    root = chain.split(".")[0]
    return chain, not (root.isupper() or root[:1].isupper() and "_" in root)


def users(name, path, new, index):
    """(file, function key) for each function in the new code whose text uses
    name (path: only that file's)."""
    if not index:
        folder = audit.tree(new)
        names = audit.git("ls-files", "--", "*.lua").stdout.split()
        for rel in names:
            if rel.startswith(("Tools/", "Locales/")):
                continue
            try:
                with open(os.path.join(folder, rel), encoding="utf-8", errors="replace") as f:
                    text = f.read()
            except OSError:
                continue
            ls = text.split("\n")
            index[rel] = [(key, "\n".join(ls[a - 1:b])) for a, b, key in functions(text)]
    pat = re.compile(r"(?<!\w)" + re.escape(name).replace(r"\.", r"\s*[.:]\s*") + r"(?!\w)")
    for rel in ([path] if path else index):
        for key, text in index.get(rel, ()):
            if pat.search(text):
                yield rel, key


def toc_change(base, new, path):
    """(files added, files taken out, a changed line that isn't a file) of a .toc."""
    args = ["diff", "-U0", "--no-color"]
    args += ["--cached", base] if new == "staged" else [base] if new == "worktree" else [base, new]
    added, removed, other = [], [], ""
    for row in audit.git(*args, "--", path).stdout.splitlines():
        if row[:1] not in "+-" or row.startswith(("+++", "---")):
            continue
        line = row[1:].strip()
        if not line or line.startswith("#") and not line.startswith("##"):
            continue
        if line.startswith("##"):
            other = other or line
        elif line.lower().endswith((".lua", ".xml")):
            (added if row[0] == "+" else removed).append(line.replace("\\", "/"))
        else:
            other = other or line
    # (A file both taken out and put back: moved in the order.)
    moved = set(added) & set(removed)
    if moved:
        other = other or "moved: " + sorted(moved)[0]
    return [a for a in added if a.endswith(".lua")], removed, other


def reached(data, base="HEAD", new="staged", which="tests", diff_text=None, show_fn=None):
    """[(test, args, why)] the change from base to new reaches. which: "tests" (the fix cards' matrices) or
    "all" (every check in the map too). diff_text and show_fn: a made-up change, for the selftest."""
    rows = reached_why(data, base, new, which, diff_text, show_fn)
    out = []
    for k in sorted(rows):
        parts = k.split()
        out.append((parts[0], parts[1:], rows[k]))
    return out


def reached_why(data, base="HEAD", new="staged", which="tests", diff_text=None, show_fn=None):
    """{key: why} for each map entry the change reaches."""
    show = show_fn or globals()["show"]
    if diff_text is None:
        args = ["diff", "-U0", "--no-renames", "--no-color"]
        args += ["--cached", base] if new == "staged" else [base] if new == "worktree" else [base, new]
        diff_text = audit.git(*args, "--", "*.lua", "*.toc").stdout
    text = diff_text
    files = {p: h for p, h in hunks(text).items()
             if p and not p.startswith(("Tools/", ".claude/", "docs/", "Locales/translations"))}
    why = {}  # test key -> reason
    user_keys = {}  # (file, function key) -> reason: functions using a name top-level code sets
    index = {}  # the new code's functions' texts, read when first needed
    top = []  # (lines, line number, file): changed top-level code lines

    def hit(k, reason):
        why.setdefault(k, reason)
    tests = data["tests"] if which == "tests" else merged(data)
    for path, h in sorted(files.items()):
        if path.endswith(".toc"):
            # (A file line added: that file's top-level code, as if each line
            # were added; one taken out: as the file deleted; anything else
            # (## lines, the order): every matrix.)
            added, removed, other = toc_change(base, new, path)
            if other:
                for k in tests:
                    hit(k, "%s changed (what loads): %s" % (path, other[:60]))
                continue
            for rel in removed:
                for k, entry in tests.items():
                    if rel in entry:
                        hit(k, "%s no longer loads %s" % (path, rel))
            for rel in added:
                lines = show(new, rel).split("\n")
                funcs = functions("\n".join(lines))
                top += [(lines, ln, rel) for ln in range(1, len(lines) + 1)
                        if code_line(lines, ln) and innermost(funcs, ln) is None]
            continue
        if h["status"] == "A":
            continue
        if h["status"] == "D":
            for k, entry in tests.items():
                if path in entry:
                    hit(k, "%s deleted" % path)
            continue
        old_text, new_text = show(base, path), show(new, path)
        old_funcs, new_funcs = functions(old_text), functions(new_text)
        old_lines, new_lines = old_text.split("\n"), new_text.split("\n")
        kidx = fn_index(data, path)
        keys = set()
        for (a, b), (c, d) in zip(h["old"], h["new"]):
            # (Old lines a..a+b-1 became new c..c+d-1; b == 0: an insertion
            # after old line a, d == 0: a deletion after new line c. Blank
            # and comment lines change nothing a matrix sees.)
            olds = [ln for ln in range(a, a + b) if code_line(old_lines, ln)]
            news = [ln for ln in range(c, c + d) if code_line(new_lines, ln)]
            if not olds and not news:
                continue
            for ln in olds:
                key = innermost(old_funcs, ln)
                if key:
                    keys.add(key)
                else:
                    top.append((old_lines, ln, path))
            for ln in news:
                # (An added line in a function that was there before: that
                # function, found on the old side where the hunk sits. In a
                # new function: reached through its callers' changes.)
                if innermost(new_funcs, ln) is not None:
                    at = a if not b else a + min(ln - c, b - 1)
                    key = innermost(old_funcs, at) if at else None
                    if key and (b or innermost(old_funcs, at + 1) == key):
                        keys.add(key)
                else:
                    top.append((new_lines, ln, path))
        for key in keys:
            name = key.split(SEP)[0][:70]
            at = kidx.get(key)
            if at is None:
                for k, entry in tests.items():
                    if path in entry:
                        hit(k, "%s: new to the map: %s (a check that calls into the file)" % (path, name))
                continue
            for k, entry in tests.items():
                if at in entry.get(path, ()):
                    hit(k, "%s: %s" % (path, name))
    # (Top-level code runs at load in every matrix, but what it does is set
    # a name: it reaches the matrices calling a function that uses that
    # name. A line whose name can't be told (a call at load, a block's head)
    # reaches every matrix.)
    readers = {}
    for lines, ln, path in top:
        names = top_names(lines, ln)
        if names is None:
            reason = "%s:%d top-level code (runs at load): %s" % (path, ln, lines[ln - 1].strip()[:60])
            for k in tests:
                hit(k, reason)
            break
        for name, here in names:
            if here is None:  # (a registry's one reader: matrices whose test names it)
                for k in tests:
                    test = k.split()[0]
                    if test not in readers:
                        try:
                            with open(os.path.join(ROOT, test), encoding="utf-8", errors="replace") as f:
                                readers[test] = f.read()
                        except OSError:
                            readers[test] = ""
                    if re.search(r"(?<!\w)%s(?!\w)" % re.escape(name), readers[test]):
                        hit(k, "%s:%d files a %s entry, which this test reads" % (path, ln, name))
                continue
            for fpath, key in users(name, path if here else None, new, index):
                if key in data["known"].get(fpath, ()):
                    user_keys.setdefault((fpath, key), "%s:%d sets %s, used in %s" % (path, ln, name, fpath))
    for (fpath, key), reason in sorted(user_keys.items()):
        at = fn_index(data, fpath).get(key)
        for k, entry in tests.items():
            if at in entry.get(fpath, ()):
                hit(k, reason)
    return why


# --- the re-run after a fix: which checks to run --------------------------------

def blobs(ref, paths):
    """{path: its text at ref, None where it isn't there}, one git process for all."""
    if ref == "worktree":
        out = {}
        for path in paths:
            try:
                with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace", newline="") as f:
                    out[path] = f.read()
            except OSError:
                out[path] = None
        return out
    spec = "".join("%s:%s\n" % (ref, p) for p in paths).encode("utf-8")
    raw = subprocess.run(["git", "cat-file", "--batch"], cwd=ROOT, input=spec, capture_output=True).stdout
    out, pos = {}, 0
    for path in paths:
        end = raw.find(b"\n", pos)
        if end < 0:
            out[path] = None
            continue
        head = raw[pos:end].decode("utf-8", "replace")
        pos = end + 1
        if head.endswith(" missing") or len(head.split()) < 3:
            out[path] = None
            continue
        size = int(head.split()[2])
        out[path] = raw[pos:pos + size].decode("utf-8", "replace")
        pos += size + 1
    return out


def dirty_checks(data, ref, blob_fn=None):
    """{key: why} the checks that called a function (or ran a file's top-level code) whose text at ref is not the
    text the map was built from: it may call other functions now than it did, so what it called then says
    nothing sure about what a later change reaches. Only the files whose text moved are read."""
    sums = data.get("sums", {})
    texts = (blob_fn or blobs)(ref, sorted(sums))
    moved = {}
    for path, want in sums.items():
        text = texts.get(path)
        if text is not None and text_sha(text) == want:
            continue
        if text is None:
            moved[path] = None
            continue
        hashes, top = fn_hashes(text)
        bodies = data["bodies"].get(path, ())
        known = data["known"].get(path, ())
        changed = {i for i, k in enumerate(known) if hashes.get(k) != (bodies[i] if i < len(bodies) else None)}
        moved[path] = (changed, top != data["tops"].get(path))
    out = {}
    if not moved:
        return out
    for key, entry in merged(data).items():
        for path, ids in entry.items():
            if path not in moved:
                continue
            m = moved[path]
            if m is None:
                out[key] = "%s is gone since the map was built" % path
            elif m[1]:
                out[key] = "%s's top-level code changed since the map was built" % path
            elif ids & m[0]:
                at = min(ids & m[0])
                out[key] = "%s: %s changed since the map was built" % (
                    path, data["known"][path][at].split(SEP)[0][:60])
            else:
                continue
            break
    return out


def since_plan(ref, paths, items, light, data=None, blob_fn=None, tree=None, diff_text=None, show_fn=None):
    """(run, everything): which of the items (key, argv, is a card's matrix) a re-run since ref needs. run:
    {key: why} for those to run; everything: why every one runs (a change the map can't narrow), else None.
    Never skipped: an item with no entry in the map, whose script or a file it names changed since the map
    was built or since ref, or that reached by what changed. paths: every path changed since ref."""
    keys = [it[0] for it in items]
    data = data if data is not None else load_map()
    if not data or data.get("format", 1) < 2 or not data.get("sums"):
        return {k: "no map of the checks yet" for k in keys}, \
            "no map of the checks yet (python -I Tools/reach.py build --all)"
    tree = tree or ToolTree()
    closures = {k: tree.closure(k, argv) for k, argv, _ in items}
    run = {}

    def add(k, why):
        if k in closures:
            run.setdefault(k, why)
    for p in sorted(paths):
        p = p.replace("\\", "/")
        if light(p):
            continue
        ext = os.path.splitext(p)[1].lower()
        if p.startswith((".claude/", "docs/")):
            continue
        if p.startswith("Tools/"):
            by = tree.claimed_by(p, closures)
            listed = read_by(p, closures)
            for k in by | (listed or set()):
                add(k, "%s changed (its script or a file it names)" % p)
            # (A script deleted that nothing names: nothing left can run it. A data file is different, its
            # name may be built at run time.)
            gone = ext in CODE_EXT and p not in tree.set
            if not by and listed is None and not gone and (ext in DATA_EXT
                                                           or (ext == ".py" and p.startswith("Tools/offline/"))):
                return {k: "%s changed" % p for k in keys}, \
                    "%s changed and no check names it (a baseline or a helper: it may be read in a way the text doesn't show)" % p
            continue
        if ext in (".lua", ".toc"):
            continue  # (by the functions it changed, below)
        if ext == ".xml":
            return {k: "%s changed" % p for k in keys}, "%s changed (what loads: not narrowed)" % p
        for k in tree.claimed_by(p, closures):
            add(k, "%s changed (its script names it)" % p)
    for k, why in reached_why(data, ref, "worktree", "all", diff_text, show_fn).items():
        add(k, why)
    for k, why in dirty_checks(data, ref, blob_fn).items():
        add(k, why)
    scripts = data.get("scripts", {})
    have = merged(data)
    for k, argv, _ in items:
        if k not in have:
            add(k, "not in the map yet (an unknown check always runs)")
        elif scripts.get(k) != tree.closure_sha(k, argv):
            add(k, "its script or a file it names changed since the map was built")
    return run, None


# --- a re-run when nothing that ships changed (no map needed) -----------------------

KIT_NAME = re.compile(r'Define\w*\(\{\s*name\s*=\s*"(\w+)"')
DEV_EXPORT = re.compile(r"(?m)^(?:function\s+)?(ns(?:\.\w+)+)\s*(?:=(?!=)|\()")
NS_NAME = re.compile(r"\bns\.\w+(?:\.\w+)?")
NEWS_WORDS = re.compile(r"[Cc]hangelog|What's new|[Ww]hats-?[Nn]ew")


def toc_lines(text):
    return {l.strip().replace("\\", "/") for l in (text or "").splitlines() if l.strip() and not l.startswith("#")}


def dev_exports(text):
    """The ns.X (or ns.X.Y) names a dev file sets at its top level, but for a `local function` or a value it
    only calls (ns.TestKit.Define({...}) is no export)."""
    out = set()
    for m in DEV_EXPORT.finditer(text or ""):
        if m.group(0).startswith("function") or not m.group(0).endswith("("):
            out.add(".".join(m.group(1).split(".")[:3]))
    return out


def unshipped_plan(paths, items, light, now, was, tree=None):
    """({key: why}, None) for a change that touches no code a player gets, else (None, why not). What a check
    answers comes from the addon's code and the Tools files its script names, so with the player's code the same
    since the last whole run, only these can answer differently: a check whose script, helper or input changed,
    a changed fix card's tests, and the checks of a changed dev-only file (by its name, its kit tests' names, or
    those of a dev file using what it sets on ns). Changelog.lua is text: the checks that speak of it, and the
    offline check, which loads it. now, was: path -> text (None: no such file) today and at the ref.
    Not narrowed here: a file Cinematic.toc loads (now or then), the .toc itself, any .xml, a Tools data file no
    check names (as in since_plan). Player code that calls into a dev file (Options.lua opening a dev page) is no
    reason to run all: no player has that file, and dev-only work never re-runs a release (the user, 2026-12-28)."""
    paths = [p.replace("\\", "/") for p in paths]
    tree = tree or ToolTree()
    closures = {k: tree.closure(k, argv) for k, argv, _ in items}
    own = {k: {f for f in tree.seeds(argv) if f != "Tools/offline/run.py" and f.endswith(CODE_EXT)
               and os.path.getsize(os.path.join(tree.root, f)) < 4 * 2 ** 20} for k, argv, _ in items}
    scripts = {f: now(f) or "" for f in set().union(*own.values())}  # (comments too: a header names its dev test)

    def speaking(found):
        """The checks whose own script holds what found(text) looks for: each script read and searched once."""
        hit = {f for f, text in scripts.items() if found(text)}
        return {k for k, files in own.items() if files & hit}
    ship_now, ship_was = toc_lines(now("Cinematic.toc")), toc_lines(was("Cinematic.toc"))
    all_now, all_was = toc_lines(now("CinematicDev.toc")), toc_lines(was("CinematicDev.toc"))
    shipped, loaded = ship_now | ship_was, all_now | all_was
    run, dev = {}, set()

    def add(keys, why):
        for k in keys:
            run.setdefault(k, why)
    for p in sorted(paths):
        ext = os.path.splitext(p)[1].lower()
        if p.startswith("Tools/audits/") and p.endswith(".md"):
            text = now(p)
            if text is not None:
                tests = {test_key(*t) for t in audit.read_card(os.path.join(ROOT, p), text)["tests"]}
                add(tests & set(closures), "%s changed (its fix card)" % p)
        elif light(p) or p.startswith((".claude/", "docs/")):
            continue
        elif p == "Changelog.lua":
            add(speaking(NEWS_WORDS.search) | tree.claimed_by(p, closures)
                | {k for k in closures if k == "Tools/offline/check.lua"}, "Changelog.lua changed (What's new)")
        elif p in shipped or p == "Cinematic.toc" or ext == ".xml":
            return None, "%s changed (the player's copy)" % p
        elif p == "CinematicDev.toc":
            dev |= {f for f in all_now ^ all_was if f not in shipped}
        elif p in loaded and p.startswith("Tools/"):
            return None, "%s changed (a tool the dev copy loads)" % p
        elif p in loaded:
            dev.add(p)
        elif p.startswith("Tools/"):
            by, listed = tree.claimed_by(p, closures), read_by(p, closures)
            gone = ext in CODE_EXT and p not in tree.set
            if not by and listed is None and not gone and (ext in DATA_EXT
                                                           or (ext == ".py" and p.startswith("Tools/offline/"))):
                return None, "%s changed and no check names it" % p
            add(by | (listed or set()), "%s changed (its script or a file it names)" % p)
        else:
            add(tree.claimed_by(p, closures), "%s changed (its script names it)" % p)
    if not dev:
        return run, None
    add({k for k in closures if k == "Tools/offline/check.lua"}, "a dev-only file changed (the check loads it)")
    users_of = {}  # (every ns.X and ns.X.Y a file of the dev copy names -> those files: read once)
    for f in all_now:
        if f.endswith(".lua"):
            for m in set(NS_NAME.findall(now(f) or "")):
                users_of.setdefault(m, set()).add(f)
                users_of.setdefault(".".join(m.split(".")[:2]), set()).add(f)
    seen, todo = set(), sorted(dev)
    while todo:
        f = todo.pop()
        if f in seen:
            continue
        seen.add(f)
        text = (now(f) or "") + "\n" + (was(f) or "")
        for name in dev_exports(text):
            todo += [g for g in users_of.get(name, ()) if g not in seen and g not in shipped]
        base = os.path.basename(f)
        kits = [(n, re.compile(r"\b%s\b" % n)) for n in set(KIT_NAME.findall(text))]
        add(speaking(lambda t: base in t or any(n in t and word.search(t) for n, word in kits))
            | tree.claimed_by(f, closures), "%s changed (dev copy only)" % f)
    return run, None


def rerun_plan(ref, paths, items, light):
    """What prerelease.py's re-run asks: unshipped_plan first, since_plan's map when the player's code changed."""
    def now(path):
        try:
            with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace") as f:
                return f.read()
        except OSError:
            return None
    old = {}

    def was(path):
        if path not in old:
            old[path] = blobs(ref, [path]).get(path)
        return old[path]
    run, why = unshipped_plan(paths, items, light, now, was)
    if run is not None:
        return run, None, "no code of the player's copy changed"
    run, everything = since_plan(ref, paths, items, light)
    return run, everything, why


def cmd_since(ref, plain=False):
    """since REF: what a re-run since REF would run, and why (nothing is run)."""
    import prerelease
    paths = prerelease.changed_since(ref)
    if paths is None:
        print("reach: git can't list what changed since %s" % ref)
        return 1
    items = all_items(None, True)
    run, everything, why = rerun_plan(ref, paths, items, lambda p: prerelease.light_only([p]))
    for k in sorted(run):
        print("%s  <- %s" % (k, run[k]))
    print("reach: %d of %d Lua checks run since %s (%s)%s" % (len(run), len(items), ref, why,
                                                              ("; ALL: " + everything) if everything else ""))
    return 0


def cmd_cards(ref, every=False):
    """cards --since REF: audit.py prerelease (every fix card's matrix, the last tag's code against this), only
    for the matrices the change since REF can reach; every one when it can't tell."""
    import prerelease
    paths = prerelease.changed_since(ref)
    cards = audit.all_cards()
    items = all_items(None, False)
    if paths is None:
        run = {it[0] for it in items}
    else:
        run = set(rerun_plan(ref, paths, items, lambda p: prerelease.light_only([p]))[0])
    for card in cards:
        card["tests"] = [t for t in card["tests"] if test_key(*t) in run]
    mine = [t for card in cards for t in card["tests"]]
    if not mine:
        print("audit matrices vs %s: 0 tests, 0 FAIL (none reached by what changed since %s: %d skipped)" % (
            audit.last_tag(), ref, len(items)))
        return 0
    audit.all_cards = lambda: cards
    print("reach: %d of %d fix-card matrices reached by what changed since %s" % (len({test_key(*t) for t in mine}),
                                                                              len(items), ref))
    sys.stdout.flush()
    return 1 if audit.cmd_prerelease(None, every) else 0


def cmd_tests(base, new, run):
    data = load_map()
    if not data:
        print("reach: no map yet: python -I Tools/reach.py build")
        return 1
    rows = reached(data, base, new, "tests")
    for test, args, why in rows:
        print("%s %s  <- %s" % (test, " ".join(args), why))
    print("reach: %d of %d mapped matrices reached (map built %s)" % (len(rows), len(data["tests"]), data.get("built")))
    if not run or not rows:
        return 0
    # (--run: each reached matrix on base and new; new may be a commit, to
    # see what one already made changed.)
    cards = audit.all_cards()
    changes = [c for card in cards for c in card["changes"]]
    started = time.time()

    def one(row):
        test, args, _ = row
        return audit.diff(test, args, base, new, copy.deepcopy(changes), loose=True, pins=new == "staged")
    fails = 0
    workers = max(2, min(8, (os.cpu_count() or 4) // 2))
    with concurrent.futures.ThreadPoolExecutor(workers) as pool:
        for lines, f in pool.map(one, rows):
            audit.report([l for l in lines if not l.startswith("PASS ") or " cells, " in l])
            fails += f
    print("reach: %d matrices run, %d FAIL (%.0f s)" % (len(rows), fails, time.time() - started))
    return 1 if fails else 0


# --- selftest -----------------------------------------------------------------

def selftest():
    fails = 0

    def check(name, ok, got=None):
        nonlocal fails
        fails += 0 if ok else 1
        print(("PASS " if ok else "FAIL ") + name + ("" if ok else "  got %r" % (got,)))
    src = "\n".join([
        "local x = 1",                                   # 1
        "local function A(a)",                           # 2
        "  if a then return 'end' end",                  # 3
        "  local s = [[ function",                       # 4
        "  end ]] -- function end",                      # 5
        "  for i = 1, 2 do t.end_ = i end",              # 6
        "end",                                           # 7
        "--[==[ function",                               # 8
        "]==]",                                          # 9
        "f:SetScript('OnUpdate', function(self)",        # 10
        "  repeat x = x + 1 until x > 3",                # 11
        "end)",                                          # 12
        "local function A(a)",                           # 13 (same text again)
        "end",                                           # 14
        "local t = { a = function() end, b = 2 }",       # 15
    ])
    fs = functions(src)
    got = [(a, b) for a, b, _ in fs]
    check("functions: ranges past strings, long comments, loops", got == [(2, 7), (10, 12), (13, 14), (15, 15)], got)
    keys = [k for _, _, k in fs]
    check("functions: same header text counted apart", keys[0] != keys[2] and keys[0].split(SEP)[0] ==
          keys[2].split(SEP)[0], keys)
    check("innermost: a line in A", innermost(fs, 4) == keys[0], innermost(fs, 4))
    check("innermost: top-level", innermost(fs, 1) is None and innermost(fs, 9) is None)
    diff_text = "\n".join([
        "diff --git a/X.lua b/X.lua", "index 1..2 100644", "--- a/X.lua", "+++ b/X.lua",
        "@@ -3 +3 @@", "-a", "+b", "@@ -9,0 +10,2 @@", "+c", "+d",
        "diff --git a/N.lua b/N.lua", "new file mode 100644", "--- /dev/null", "+++ b/N.lua", "@@ -0,0 +1 @@", "+x",
        "diff --git a/G.lua b/G.lua", "deleted file mode 100644", "--- a/G.lua", "+++ /dev/null", "@@ -1 +0,0 @@",
        "-y"])
    h = hunks(diff_text)
    check("hunks: changed, added, deleted files", h["X.lua"]["old"] == [(3, 1), (9, 0)] and h["N.lua"]["status"] == "A"
          and h["G.lua"]["status"] == "D", h)
    lua = ["local A, B = 1", "ns.LIST = {", "	{ x = 1 },", "}", "do", "	local watch = CreateFrame()",
           "	watch:RegisterEvent('X')", "end", "Fn = ns.Profiled('Fn', Fn)", "ns.Setup()", "BINDING_X = 1",
           "box.added = {}"]
    got = [top_names(lua, i) for i in range(1, len(lua) + 1)]
    want = [[("A", True), ("B", True)], [("LIST", False)], [("LIST", False)], [], [], [("watch", True)],
            [("watch", True)], [], [("Fn", True)], None, [("BINDING_X", False)], [("box.added", True)]]
    check("top_names: what each top-level line sets", got == want, got)
    wrapped = "ns.Module('style', function()\nlocal Look = 1\nlocal function F()\nend\nend)"
    got = [(a, b) for a, b, _ in functions(wrapped)]
    check("functions: an ns.Module wrapper is the file's top level", got == [(3, 4)], got)
    kit = ["ns.TestKit.Define({", "\tkey = 'x',", "})"]
    got = [top_names(kit, i) for i in (1, 2)]
    check("top_names: a kit test's lines file a TestKit entry", got == [[("TestKit", None)]] * 2, got)
    # --- the re-run after a fix ----------------------------------------------------
    x_old = "local function f()\n  return 1\nend\nlocal function g()\n  return 2\nend\nlocal function k()\n  return 3\nend\nlocal top = 1\n"
    x_new = x_old.replace("return 1", "return 11")                     # f changed
    x_k = x_old.replace("return 3", "return 33")                       # k changed: no check calls it
    y_old = "local function h()\n  return 1\nend\n"
    diff_f = "diff --git a/X.lua b/X.lua\n--- a/X.lua\n+++ b/X.lua\n@@ -2 +2 @@\n-  return 1\n+  return 11\n"
    diff_k = "diff --git a/X.lua b/X.lua\n--- a/X.lua\n+++ b/X.lua\n@@ -8 +8 @@\n-  return 3\n+  return 33\n"
    work = tempfile.mkdtemp(prefix="cine-reach-selftest-")
    try:
        for name, text in (("Tools/offline/load.lua", "-- helper\n"),
                           ("Tools/offline/a.lua", 'dofile("Tools/offline/load.lua")\nlocal f = io.open("Tools/offline/base.txt")\n'),
                           ("Tools/offline/b.lua", 'dofile("Tools/offline/load.lua")\n'),
                           ("Tools/offline/c.lua", 'dofile("Tools/offline/load.lua")\n'),
                           ("Tools/offline/base.txt", "x\n"), ("Tools/offline/other.txt", "y\n"),
                           ("Tools/offline/own-folder/F.txt", "z\n")):
            os.makedirs(os.path.dirname(os.path.join(work, name)), exist_ok=True)
            with open(os.path.join(work, name), "w", encoding="utf-8") as f:
                f.write(text)
        tree = ToolTree(work, ["Tools/offline/load.lua", "Tools/offline/a.lua", "Tools/offline/b.lua",
                               "Tools/offline/c.lua", "Tools/offline/base.txt", "Tools/offline/other.txt",
                               "Tools/offline/own-folder/F.txt"])
        items = [("Tools/offline/%s.lua" % n, ["Tools/offline/run.py", "Tools/offline/%s.lua" % n], False)
                 for n in "abc"]
        data = {"format": 2, "tests": {}, "known": {}, "bodies": {}, "tops": {}, "sums": {}, "scripts": {},
                "checks": {}}
        for path, text in (("X.lua", x_old), ("Y.lua", y_old)):
            hashes, top = fn_hashes(text)
            keys = [k for _, _, k in functions(text)]
            data["known"][path] = keys
            data["bodies"][path] = [hashes[k] for k in keys]
            data["tops"][path] = top
            data["sums"][path] = text_sha(text)
        xk = data["known"]["X.lua"]
        # (a calls f and g in X.lua, b calls h in Y.lua, c has no entry: never mapped)
        data["checks"]["Tools/offline/a.lua"] = {"X.lua": {0, 1}}
        data["checks"]["Tools/offline/b.lua"] = {"Y.lua": {0}}
        for it in items[:2]:
            data["scripts"][it[0]] = tree.closure_sha(it[0], it[1])

        def texts_as_built(ref, paths):
            return {"X.lua": x_old, "Y.lua": y_old}
        light = lambda p: p.endswith(".md")  # noqa: E731

        def plan(paths, diff, shown, blob=texts_as_built, d=data):
            return since_plan("R", paths, items, light, d, blob, tree, diff,
                              lambda ref, path: shown.get(ref, {}).get(path, ""))
        run, every = plan(["X.lua"], diff_f, {"R": {"X.lua": x_old}, "worktree": {"X.lua": x_new}})
        check("since: a fix in a function only a calls runs a, not b; c, never mapped, runs",
              every is None and set(run) == {"Tools/offline/a.lua", "Tools/offline/c.lua"}, (run, every))
        run, every = plan(["X.lua"], diff_k, {"R": {"X.lua": x_old}, "worktree": {"X.lua": x_k}})
        check("since: a function no check calls reaches none (only the never-mapped c runs)",
              every is None and set(run) == {"Tools/offline/c.lua"}, run)
        run, every = plan(["Tools/offline/b.lua"], "", {})
        check("since: a check's own script changed runs it, and not the others",
              every is None and set(run) == {"Tools/offline/b.lua", "Tools/offline/c.lua"}, run)
        run, every = plan(["Tools/offline/load.lua"], "", {})
        check("since: a helper every script names reaches every check", every is None and len(run) == 3, run)
        run, every = plan(["Tools/offline/base.txt"], "", {})
        check("since: an input only a's script names runs a (and the never-mapped c)",
              every is None and set(run) == {"Tools/offline/a.lua", "Tools/offline/c.lua"}, run)
        run, every = plan(["Tools/offline/other.txt"], "", {})
        check("since: a data file no check names runs every check", bool(every) and len(run) == 3, (run, every))
        run, every = plan(["Tools/offline/own-folder/F.txt"], "", {})
        check("since: an unnamed data file in a folder of its own: every check", bool(every), run)
        run, every = plan(["Tools/addon-kit/baseline-forever.txt", "Tools/offline/modules.lua"], "", {})
        check("since: a file READ_BY says no Lua check reads runs none for it (c, never mapped, still runs)",
              every is None and set(run) == {"Tools/offline/c.lua"}, (run, every))
        check("READ_BY: a file it names a reader of reaches that check, one with no line says so",
              read_by("Tools/offline/profile-settings-retail.txt",
                      {"k": {"Tools/offline/check.lua"}, "j": {"Tools/offline/a.lua"}}) == {"k"}
              and read_by("Tools/offline/new.txt", {}) is None)
        run, every = plan(["Tools/tests/x.md", "docs/a.md"], "", {})
        check("since: notes alone reach nothing (c, never mapped, still runs)",
              every is None and set(run) == {"Tools/offline/c.lua"}, run)
        run, every = plan(["Tools/reach.py"], "", {})
        check("since: a tool only a comment names (run.py's note on reach.py) reaches none of them",
              every is None and set(run) == {"Tools/offline/c.lua"}, run)
        run, every = plan(["Core.xml"], "", {})
        check("since: an .xml changed (what loads): every check", bool(every), run)
        moved = lambda ref, paths: {"X.lua": x_old.replace("return 2", "return 22"), "Y.lua": y_old}  # noqa: E731
        run, every = plan([], "", {}, moved)
        check("since: a function a called changed between the map's build and ref: a runs, b doesn't",
              every is None and set(run) == {"Tools/offline/a.lua", "Tools/offline/c.lua"} and
              "changed since the map was built" in run["Tools/offline/a.lua"], run)
        topmoved = lambda ref, paths: {"X.lua": x_old + "local more = 1\n", "Y.lua": y_old}  # noqa: E731
        run, every = plan([], "", {}, topmoved)
        check("since: top-level code of a file a called changed since the build: a runs",
              "Tools/offline/a.lua" in run and "Tools/offline/b.lua" not in run, run)
        gone = lambda ref, paths: {"X.lua": None, "Y.lua": y_old}  # noqa: E731
        run, every = plan([], "", {}, gone)
        check("since: a file gone since the build: its checks run", "Tools/offline/a.lua" in run, run)
        old_scripts = dict(data["scripts"])
        with open(os.path.join(work, "Tools/offline/load.lua"), "w", encoding="utf-8") as f:
            f.write("-- helper, edited\n")
        tree2 = ToolTree(work, tree.files)
        got = since_plan("R", [], items, light, data, texts_as_built, tree2, "", lambda r, p: "")[0]
        check("since: a file a script names edited since the map was built: its checks run again",
              len(got) == 3 and "since the map was built" in got["Tools/offline/a.lua"], got)
        data["scripts"] = old_scripts
        run, every = since_plan("R", ["X.lua"], items, light, {"tests": {}, "known": {}}, None, tree, "", None)
        check("since: no map: everything runs", bool(every) and len(run) == 3, every)
        old1 = {"tests": {"t.lua a": {"X.lua": ["f()\x1f1"]}}, "known": {"X.lua": ["f()\x1f1", "g()\x1f1"]}}
        with open(MAP + ".selftest", "w", encoding="utf-8") as f:
            json.dump(old1, f)
        real_map = globals()["MAP"]
        globals()["MAP"] = MAP + ".selftest"
        try:
            got = load_map()
        finally:
            globals()["MAP"] = real_map
            os.remove(MAP + ".selftest")
        check("map: a format 1 file reads as positions in known", got["tests"]["t.lua a"]["X.lua"] == {0}, got)
        # (the real thing, small: a run with the call hook records the functions it called)
        os.makedirs(os.path.join(work, "Tools", "offline"), exist_ok=True)
        with open(os.path.join(work, "A.lua"), "w", encoding="utf-8") as f:
            f.write("function Called()\n  return 1\nend\nfunction NotCalled()\n  return 2\nend\n")
        with open(os.path.join(work, "Tools", "offline", "t.lua"), "w", encoding="utf-8") as f:
            f.write('dofile("A.lua")\nCalled()\nprint("PASS t")\n')
        folder = tempfile.mkdtemp(prefix="cine-reach-selftest-")
        key = "Tools/offline/t.lua"
        res = run_checks([(key, [os.path.join(ROOT, "Tools", "offline", "run.py"), key], False)], folder,
                         say=lambda line: None, cwd=work)
        tag = hashlib.sha1(key.encode("utf-8")).hexdigest()[:16]
        called = read_reach_files(folder, None, tag).get(tag, {}).get("A.lua", set())
        shutil.rmtree(folder, ignore_errors=True)
        check("build: a run with the call hook records the functions it called, not the others",
              res[key][0] and 1 in called and 4 not in called, (res.get(key), called))
    finally:
        shutil.rmtree(work, ignore_errors=True)
    # (unshipped_plan, on made-up files: a uses helper.lua, b names the dev test Two by its kit name, n is What's new's.)
    files = {"Cinematic.toc": "Core.lua\n", "CinematicDev.toc": "Core.lua\nDev/One.lua\nDev/Two.lua\nDev/Kit.lua\n",
             "Core.lua": "if ns.Shared then ns.Shared() end\n", "Dev/One.lua": "ns.OneArt = {}\n",
             "Dev/Two.lua": "local art = ns.OneArt\nns.TestKit.Define({\n\tname = \"twotest\",\n})\n",
             "Dev/Kit.lua": "function ns.Shared() end\n",
             "Tools/offline/a.lua": "dofile('Tools/offline/helper.lua')\n", "Tools/offline/helper.lua": "\n",
             "Tools/offline/b.lua": "Run(\"twotest\")\n", "Tools/offline/n.lua": "-- What's new\n",
             "Tools/offline/check.lua": "\n", "Tools/offline/loose.txt": "\n", "Core.xml": "\n",
             "Tools/audits/c.md": "Test: Tools/offline/a.lua\n"}
    work = tempfile.mkdtemp(prefix="cine-reach-selftest-")
    try:
        for name, text in files.items():
            os.makedirs(os.path.dirname(os.path.join(work, name)), exist_ok=True)
            with open(os.path.join(work, name), "w", encoding="utf-8") as f:
                f.write(text)
        tree = ToolTree(work, [f for f in files if f.startswith("Tools/")])
        items = [("Tools/offline/%s.lua" % n, ["Tools/offline/run.py", "Tools/offline/%s.lua" % n], False)
                 for n in ("a", "b", "n", "check")]

        def plan(*paths, was=None):
            old = dict(files, **(was or {}))
            run, why = unshipped_plan(paths, items, lambda p: p.endswith(".md"), files.get, old.get, tree)
            return None if run is None else {k[len("Tools/offline/"):-len(".lua")] for k in run}
        for name, want, got in (
                ("notes reach nothing", set(), plan("Tools/tests/x.md", "docs/a.html")),
                ("a check's own script runs it alone", {"b"}, plan("Tools/offline/b.lua")),
                ("a helper runs the checks that name it", {"a"}, plan("Tools/offline/helper.lua")),
                ("a changed fix card runs its test", {"a"}, plan("Tools/audits/c.md")),
                ("What's new runs its own checks and the offline check", {"n", "check"}, plan("Changelog.lua")),
                ("a dev file runs the checks of the dev test using it", {"b", "check"}, plan("Dev/One.lua")),
                ("a dev file new in the dev .toc counts as changed", {"b", "check"},
                 plan("CinematicDev.toc", was={"CinematicDev.toc": "Core.lua\nDev/One.lua\nDev/Kit.lua\n"})),
                ("player code is not narrowed", None, plan("Core.lua", "Tools/offline/b.lua")),
                ("a file gone from the player's .toc is not narrowed", None,
                 plan("Old.lua", was={"Cinematic.toc": "Core.lua\nOld.lua\n"})),
                ("a dev file the player's code calls is dev-only all the same", {"check"}, plan("Dev/Kit.lua")),
                ("an .xml is not narrowed", None, plan("Core.xml")),
                ("a data file no check names is not narrowed", None, plan("Tools/offline/loose.txt"))):
            check("unshipped: " + name, got == want, got)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    got = blobs("HEAD", ["Tools/reach.py", "no/such/file.lua"])
    check("blobs: a file at a commit, and one that isn't there", isinstance(got["Tools/reach.py"], str)
          and got["no/such/file.lua"] is None, {k: type(v) for k, v in got.items()})
    return fails


def main():
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except (AttributeError, ValueError):
            pass
    argv = sys.argv[1:]
    if not argv:
        sys.exit(__doc__)
    cmd = argv.pop(0)
    try:
        if cmd == "build":
            return cmd_build(argv)
        if cmd == "since":
            return cmd_since(argv[0] if argv else "HEAD")
        if cmd == "cards" and "--since" in argv:
            return cmd_cards(argv[argv.index("--since") + 1], "--all" in argv)
        if cmd == "tests":
            return cmd_tests(audit.opt(argv, "--base", "HEAD"), audit.opt(argv, "--new", "staged"), "--run" in argv)
        if cmd == "selftest":
            return 1 if selftest() else 0
        sys.exit(__doc__)
    finally:
        audit.cleanup()


if __name__ == "__main__":
    sys.exit(main())
