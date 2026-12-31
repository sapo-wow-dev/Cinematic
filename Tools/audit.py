"""The audit kit: an audit fix must not break the states next to its bug.
The process is the /audit skill (.claude/skills/audit/SKILL.md); fix cards
live in Tools/audits/. From the repo root:

  python -I Tools/audit.py diff <test.lua> [args] [--base REF] [--new REF|worktree|staged|DIR]
          [--card CARD.md ...] [--loose]
      A matrix test (Tools/offline/matrix.lua) on the old code and on the new,
      cell by cell. A cell whose outcome changed must be declared in a card's
      "Meant to change" table: an undeclared change FAILs (a neighbor the fix
      broke), a declared one that didn't happen FAILs (the fix doesn't work;
      --loose makes that a NOTE). The new run's pins FAIL too. Base: HEAD.
      New: the working tree. Both run the new tree's harness and test.
      Several: each test in quotes with its args, "a.lua forever" "a.lua retail".
  python -I Tools/audit.py card <CARD.md> [CARD.md ...] [--new ...] [--loose]
      diff for every Test: line of each card, against that card's Base: ref.
  python -I Tools/audit.py oldtests [--base REF] [--new ...] [test.lua ...]
      The OLD version of offline tests run on the NEW code: each FAIL is an
      expectation the change breaks (they need the user's OK). No tests named:
      every Tools/offline test that differs between base and new.
  python -I Tools/audit.py refs <word> [word...]
      Who relies on a function, setting, frame or event: the addon's code,
      Support/, settings defaults and migrations, built-in profiles, offline
      and Dev tests, ledgers, engine rules, fix cards, memory.
  python -I Tools/audit.py guard <commit message file>
      The commit-msg hook (Tools/hooks/commit-msg): a staged change to an
      existing expectation (an offline test's Check or pins, a ledger's
      settled answer, an engine rule) needs an "Expectation-changed:" line
      naming its file, with "OK'd by the user YYYY-MM-DD". An audit commit
      needs a "Risk:" line and its fix card (Tools/audits/*.md).
  python -I Tools/audit.py since [REF]
      Every expectation changed by the commits since REF (last tag), with the
      OK line each commit gave, for the release review. Never a FAIL.
  python -I Tools/audit.py pending
      The same for what isn't committed yet (the working tree against HEAD):
      what the commit hook will want the user's OK for, so a release asks
      while its checks run and not at the commit. Never a FAIL.
  python -I Tools/audit.py precommit <staged dir>
      The pre-commit hook: each staged fix card's matrices, HEAD vs staged.
  python -I Tools/audit.py prerelease [REF] [--all]
      The matrices of the fix cards added or changed since REF (last tag), or
      naming a test that was, against REF, --loose: any change since the tag
      no card declares FAILs. A release and a checkup run this. --all: every
      card's matrices (run when wanted, about an hour).
  python -I Tools/audit.py warm [REF]
      Keeps the old-code runs of every fix card's matrix for REF (last tag),
      three at a time, so the release's prerelease starts with them done.
      Run it in the background after the tag is pushed.
  python -I Tools/audit.py selftest
      The guard's and diff's own checks on made-up input.

diff, card and oldtests run three tests at a time (the user's most), a new one
waiting while the PC is low on memory: give one command the whole list, never a
loop of them. Printed in the order given.

Exit 1 on a FAIL (guard: the commit is refused). Needs lupa (run.py).
"""
import concurrent.futures
import copy
import filecmp
import hashlib
import io
import glob
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "Tools"))
import runcache  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "Tools", "offline"))
import many  # noqa: E402  (three at a time, and its wait for free memory)
PY = sys.executable
MEMORY = os.path.expanduser(r"~\.claude\projects\C--dev-Cinematic\memory")
HARNESS = ("Tools/offline/run.py", "Tools/offline/wow.lua", "Tools/offline/load.lua", "Tools/offline/matrix.lua",
           # (The Addons page with made-up addons, for its matrices: addons*matrix.lua.)
           "Tools/offline/addonspagestage.lua",
           # (The profiler's timing helpers as pass-throughs, for a matrix loading one player file with its
           # own ns: 2a418e08. Copied to the old side too, where it's missing.)
           "Tools/offline/timedstubs.lua",
           # (The checks' shared helpers: a matrix's clock and finders.)
           "Tools/offline/checkkit.lua",
           # (The roll cards' stand-ins, for their matrices: rollframesmatrix, rollmovedmatrix.)
           "Tools/offline/rollkit.lua")
# Tools/offline files that are no test (the stand-in game and helpers).
NOT_TESTS = {"wow.lua", "addonspagestage.lua", "checkkit.lua", "load.lua", "matrix.lua", "check.lua", "export.lua", "upgrade-dump.lua", "migrate-test.lua"}
ARCHIVE_PATHS = [".pkgmeta", "*.lua", "*.toc", "*.xml", "Tools/offline"]
OK_RE = re.compile(r"ok'?d by the user\b.*\b20\d\d-\d\d-\d\d", re.I)
AUDIT_RE = re.compile(r"code audit|audit fix|from an? audit|^audit\b|^audit:", re.I | re.M)


def git(*args, cwd=ROOT, check=False, input_text=None):
    out = subprocess.run(["git"] + list(args), cwd=cwd, capture_output=True, text=True,
                         encoding="utf-8", errors="replace", input=input_text)
    if check and out.returncode != 0:
        raise RuntimeError("git %s: %s" % (" ".join(args), out.stderr.strip()))
    return out


def last_tag():
    return git("describe", "--tags", "--abbrev=0").stdout.strip()


# --- code trees ---------------------------------------------------------------

_trees = {}
_trees_lock = threading.RLock()


def export(ref, side=""):
    """A folder holding ref's code (its .lua, .toc, .xml and Tools/offline).
    side: one of its own, for runs that need other files copied into it."""
    if (ref, side) in _trees:
        return _trees[(ref, side)]
    into = tempfile.mkdtemp(prefix="cine-audit-")
    data = subprocess.run(["git", "archive", "--format=tar", ref, "--"] + ARCHIVE_PATHS, cwd=ROOT,
                          capture_output=True).stdout
    if not data:
        raise RuntimeError("can't read %s from git" % ref)
    with tarfile.open(fileobj=io.BytesIO(data)) as tar:
        tar.extractall(into)
    _trees[(ref, side)] = into
    return into


def staged():
    """A folder holding what's staged now (the index, a temporary one too)."""
    if ":staged" in _trees:
        return _trees[":staged"]
    into = tempfile.mkdtemp(prefix="cine-audit-")
    files = git("ls-files", "-z", "--", *ARCHIVE_PATHS).stdout.split("\0")
    files = [f for f in files if f]
    for i in range(0, len(files), 200):
        git("checkout-index", "--prefix=%s/" % into.replace("\\", "/"), "--", *files[i:i + 200])
    _trees[":staged"] = into
    return into


def tree(which, side=""):
    if which in (None, "worktree"):
        return ROOT
    with _trees_lock:
        if which == "staged":
            return staged()
        if os.path.isdir(which):
            return which
        return export(which, side)


def cleanup():
    for path in _trees.values():
        shutil.rmtree(path, ignore_errors=True)
    _trees.clear()


def with_pictures(code, test):
    """The working tree's Textures in code's folder, for a test that opens them
    (75 MB: hard links, and only then). Both sides get the same ones."""
    into = os.path.join(code, "Textures")
    if os.path.abspath(code) == os.path.abspath(ROOT) or os.path.isdir(into) or not os.path.exists(test):
        return
    with open(test, encoding="utf-8", errors="replace") as f:
        if 'open("Textures/' not in f.read():
            return

    def link(src, dst):
        try:
            os.link(src, dst)
        except OSError: # (another drive)
            shutil.copyfile(src, dst)

    with _trees_lock:
        if not os.path.isdir(into):
            half = into + ".half" # (named as whole only once it is: another thread looks)
            shutil.copytree(os.path.join(ROOT, "Textures"), half, copy_function=link)
            os.rename(half, into)


def with_harness(code, test, harness_from):
    """code, with the harness and the test from harness_from (both sides alike)."""
    with_pictures(code, os.path.join(harness_from, test))
    if os.path.abspath(code) == os.path.abspath(harness_from):
        return code
    for rel in list(HARNESS) + [test]:
        src = os.path.join(harness_from, rel)
        if os.path.exists(src):
            dst = os.path.join(code, rel)
            # (Already there as it is: left alone, so runs side by side never
            # rewrite a file another is reading.)
            if os.path.exists(dst) and filecmp.cmp(src, dst, shallow=False):
                continue
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copy(src, dst)
    return code


# (oldtests: a test that takes a client as its first argument; one that ran at
# all (a PASS line, or a matrix's cells); one that errored.)
CLIENT_ARG_RE = re.compile(r"client\s*=\s*arg\s+and\s+arg\[1\]")
RAN_RE = re.compile(r"^(PASS |CELL |ALL PASS|all checks passed)", re.M | re.I)
TRACEBACK_RE = re.compile(r"^stack traceback:", re.M)


def run_lua(code, test, args, nopins=False):
    env = dict(os.environ)
    if nopins:
        env["MATRIX_NOPINS"] = "1"
    proc = subprocess.run([PY, "-I", "Tools/offline/run.py", test] + list(args), cwd=code, env=env,
                          stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8",
                          errors="replace")
    return proc.returncode, proc.stdout + proc.stderr


# --- matrices -----------------------------------------------------------------

CELL_RE = re.compile(r"^CELL (\S+) \| (.*?): (.*)$")


def cells(output):
    out = {}
    for line in output.splitlines():
        m = CELL_RE.match(line.strip())
        if m:
            out[(m.group(1), m.group(2))] = m.group(3).strip()
    return out


def matches(key, pattern):
    have = set(key.split())
    return all(pair in have for pair in pattern.split())


def read_card(path, text=None):
    """A fix card's Base:, Test: lines and its Meant to change rows."""
    if text is None:
        with open(path, encoding="utf-8") as f:
            text = f.read()
    card = {"path": path, "base": None, "tests": [], "changes": []}
    section = None
    for line in text.splitlines():
        s = line.strip()
        if s.startswith("#"):
            section = s.lstrip("#").strip().lower()
            continue
        m = re.match(r"^(?:[-*]\s*)?Base:\s*`?([^`\s]+)`?", s)
        if m and card["base"] is None:
            card["base"] = m.group(1)
        m = re.match(r"^(?:[-*]\s*)?Test:\s*`?([^`]+?)`?\s*$", s)
        if m:
            parts = m.group(1).split()
            card["tests"].append((parts[0], parts[1:]))
        if section and section.startswith("meant to change") and s.startswith("|"):
            row = [c.strip().strip("`") for c in s.strip("|").split("|")]
            if len(row) < 4 or set(row[0]) <= set("-: ") or row[0].lower() == "matrix":
                continue
            card["changes"].append({"matrix": row[0], "cell": row[1], "before": row[2], "after": row[3],
                                    "card": path, "hit": False})
    return card


def common(keys):
    """The name=value pairs every key has (where a group of cells lies)."""
    sets = [set(k.split()) for k in keys]
    both = set.intersection(*sets) if sets else set()
    return " ".join(p for p in keys[0].split() if p in both) if keys else ""


def compare(base, new, changes, loose=False, pin_fails=()):
    """Lines for the cell-by-cell comparison (cells grouped by change), and how many FAILs."""
    lines, fails, groups, order = [], 0, {}, []

    def add(kind, name, was, now, key, note=""):
        g = (kind, name, was, now, note)
        if g not in groups:
            groups[g] = []
            order.append(g)
        groups[g].append(key)
    for (name, key), now in sorted(new.items()):
        was = base.get((name, key))
        if was is None:
            add("NOTE new cell", name, "", now, key)
            continue
        if was == now:
            continue
        if was.startswith("error:"):
            add("NOTE old code errors", name, was, now, key)
            continue
        rows = [c for c in changes if c["matrix"] == name and matches(key, c["cell"])]
        good = [c for c in rows if c["before"] in ("*", was) and c["after"] in ("*", now)]
        for c in good:
            c["hit"] = True
        if good:
            add("PASS as declared", name, was, now, key)
        elif rows:
            add("FAIL not as declared", name, was, now, key, "the card says %s -> %s" % (rows[0]["before"],
                                                                                          rows[0]["after"]))
        else:
            add("FAIL UNDECLARED", name, was, now, key)
    for (name, key), was in sorted(base.items()):
        if (name, key) not in new:
            add("NOTE cell gone", name, was, "", key)
    for g in order:
        kind, name, was, now, note = g
        keys = groups[g]
        if kind.startswith("FAIL"):
            fails += len(keys)
        where = common(keys)
        lines.append("%s %s: %s -> %s in %d cell%s%s%s" % (
            kind.split()[0], name, was or "(none)", now or "(none)", len(keys), "" if len(keys) == 1 else "s",
            (" where " + where) if where else "", " [%s]" % " ".join(kind.split()[1:]) +
            ((": " + note) if note else "")))
        for k in keys[:6]:
            lines.append("      " + k)
        if len(keys) > 6:
            lines.append("      ... %d more" % (len(keys) - 6))
    names = {name for name, _ in new}
    # (A row naming a client is that client's: on the other's run its cells
    # aren't there to change. 2026-12-03, inert-misc-styles: swing, Forever
    # only, failed every retail run as "no cell changed".)
    clients = {m for _, key in new for m in re.findall(r"client=(\w+)", key)}
    for c in changes:
        named = re.findall(r"client=(\w+)", c["cell"])
        if named and clients and not set(named) & clients:
            continue
        if c["matrix"] in names and not c["hit"]:
            soft = loose or c.get("loose")
            word = "NOTE" if soft else "FAIL"
            fails += 0 if soft else 1
            lines.append("%s %s | %s: declared %s -> %s (%s), but no cell changed so" % (
                word, c["matrix"], c["cell"], c["before"], c["after"], os.path.basename(c["card"])))
    if pin_fails:
        fails += len(pin_fails)
        lines.append("FAIL %d cells don't give what the test pins now (the new code's own PASS/FAIL):" % len(pin_fails))
        lines += ["      " + l[5:] for l in pin_fails[:8]]
        if len(pin_fails) > 8:
            lines.append("      ... %d more" % (len(pin_fails) - 8))
    return lines, fails


_tree_hash = []
_tree_hash_lock = threading.Lock()


def worktree_hash():
    """One id for everything a run reads from the working tree: every .lua, .toc and .xml file and all of
    Tools/offline (what git archive gives the old side), by path and content. Once a run, about 0.3 s."""
    with _tree_hash_lock:
        if _tree_hash:
            return _tree_hash[0]
        h = hashlib.sha256()
        skip = {".git", ".cache", "Logs", "Release", "__pycache__", ".claude"}
        offline = os.path.join(ROOT, "Tools", "offline")
        for top, dirs, files in os.walk(ROOT):
            dirs[:] = sorted(d for d in dirs if d not in skip)
            inside = top == offline or top.startswith(offline + os.sep)
            for name in sorted(files):
                if inside or name.endswith((".lua", ".toc", ".xml")):
                    path = os.path.join(top, name)
                    try:
                        with open(path, "rb") as f:
                            data = f.read()
                    except OSError:
                        continue
                    h.update(os.path.relpath(path, ROOT).encode("utf-8", "replace") + b"\0")
                    h.update(hashlib.sha256(data).digest())
        _tree_hash.append(h.hexdigest())
        return _tree_hash[0]


# (A test that plays the user's own saved settings: Tools/sim/saved.lua, or its own look in WTF.)
SAVED_RE = re.compile(r"\bWTF\b|sim[/\\]+saved\b")
SAVED_GLOB = r"C:\Program Files (x86)\World of Warcraft\_*_\WTF\Account\*\SavedVariables\CinematicDev.lua"


def saved_files(source, test):
    """The user's saved settings, when the test reads them: they change at every logout and /reload, so a run kept from
    before that isn't today's (tickrestmatrix said "changed since v2.1.80" where only they had, 2026-12-29)."""
    for rel in [test] + [h for h in HARNESS if h.endswith(".lua")]:
        try:
            with open(os.path.join(source, rel), encoding="utf-8", errors="replace") as f:
                if SAVED_RE.search(f.read()):
                    return sorted(glob.glob(SAVED_GLOB))
        except OSError:
            pass
    return []


def new_key(new, source, test, args):
    """The run cache's key for the new code's cells: the working tree's content, or a commit's id plus the
    harness and test copied in; None (not kept) for staged code or a folder."""
    if new in (None, "worktree"):
        return runcache.key("audit new", worktree_hash(), test, list(args), files=saved_files(source, test))
    sha = runcache.commit(new)
    return sha and runcache.key("audit new", sha, test, list(args),
                                files=[os.path.join(source, rel) for rel in list(HARNESS) + [test]] + saved_files(source, test))


def old_key(sha, test, args, source):
    """The kept old-code run's key (cmd_warm writes the same one diff reads)."""
    return runcache.key("audit base", sha, test, list(args),
                        files=[os.path.join(source, rel) for rel in list(HARNESS) + [test]] + saved_files(source, test))


def diff(test, args, base_ref="HEAD", new="worktree", changes=(), loose=False, pins=True, code=None, say=print):
    # (code: diffs()' answer for (new code, where the harness and test come
    # from, a function giving the old code); say: where its NOTE lines go.)
    # (The harness and the test from the new tree, or the working tree when
    # the new code is an older commit: the same on both sides.)
    if code:
        new_code, source, old_code = code
    else:
        new_code = tree(new)
        source = new_code if os.path.exists(os.path.join(new_code, test)) else ROOT
        new_code = with_harness(new_code, test, source)

        def old_code():
            return with_harness(tree(base_ref), test, source)
    # (The old code's cells, kept between runs for a commit (runcache): its
    # code is fixed, and the harness and test copied in are in the key.)
    sha = runcache.commit(base_ref)
    k = sha and old_key(sha, test, args, source)
    kept = runcache.get(k)
    if kept:
        out_b = kept["output"]
    else:
        # (Taken out of git only here: 2.7 s a command its kept cells don't need.)
        _, out_b = run_lua(old_code(), test, args, nopins=True)
        if cells(out_b):
            runcache.put(k, {"output": out_b})
    # (The new code's cells too, kept for the same code: a re-run with the code unchanged, a release's second
    # prerelease run after only docs or locale files changed, reads them back instead of running 795 tests.)
    nk = new_key(new, source, test, args)
    kept_n = runcache.get(nk)
    if kept_n:
        out_n = kept_n["output"]
    else:
        _, out_n = run_lua(new_code, test, args)
        if cells(out_n):
            runcache.put(nk, {"output": out_n})
    base, now = cells(out_b), cells(out_n)
    label = "%s %s" % (test, " ".join(args))
    if not now:
        tail = "\n      ".join(out_n.strip().splitlines()[-6:])
        return ["FAIL %s: no CELL lines on the new code\n      %s" % (label, tail)], 1
    if not base:
        tail = "\n      ".join(out_b.strip().splitlines()[-4:])
        say("NOTE %s: no CELL lines on %s (the test can't run there)\n      %s" % (label, base_ref, tail))
    pin_fails = [l.strip() for l in out_n.splitlines() if l.startswith("FAIL ")]
    if not pins and pin_fails:
        # (An old commit as the new side: the pins say what's right today, so
        # a bug fixed later fails them there. Counted, not failed.)
        say("NOTE %s %s: %d cells don't give today's pins at %s (fixed later, or still open)" % (
            test, " ".join(args), len(pin_fails), new))
        pin_fails = []
    for c in changes:
        c["hit"] = False
    lines, fails = compare(base, now, list(changes), loose, pin_fails)
    changed = sum(1 for k in now if k in base and base[k] != now[k])
    summary = "%s %s: %d cells, %d changed since %s, %d FAIL" % ("FAIL" if fails else "PASS", label, len(now),
                                                                  changed, base_ref, fails)
    return lines + [summary], fails


def side_by_side(run, items):
    """run(item) for each, three at a time; the answers in order, as they come."""
    def one(item):
        with many.room():
            return run(item)
    with concurrent.futures.ThreadPoolExecutor(many.MOST) as pool:
        for answer in pool.map(one, items):
            yield answer


def diffs(jobs, loose=False):
    """diff for each job (test, args, base, new, changes, pins), three at a
    time: (lines, fails) in order, the same as one after another.

    Runs side by side never change a file another reads: each old code and
    source of harness and tests is a folder of its own, every test in it
    before its first run; a new code a test isn't in (the working tree's is
    copied in) is another folder than the one the rest run from untouched."""
    ready, code = {}, []
    for test, args, base, new, changes, pins in jobs:
        new_code = tree(new)
        source = new_code if os.path.exists(os.path.join(new_code, test)) else ROOT
        if source != new_code:
            new_code = with_harness(tree(new, "with the working tree's tests"), test, source)
        ready.setdefault((base, source), []).append(test)
        code.append((new_code, source))

    def old_code(base, source):
        with _trees_lock:
            folder = tree(base, source)
            for test in ready.pop((base, source), ()):
                with_harness(folder, test, source)
            return folder

    def one(item):
        (test, args, base, new, changes, pins), (new_code, source) = item
        notes = []
        lines, fails = diff(test, args, base, new, copy.deepcopy(list(changes)), loose, pins,
                            (new_code, source, lambda: old_code(base, source)), notes.append)
        return notes + lines, fails
    return side_by_side(one, list(zip(jobs, code)))


def all_cards():
    out = []
    for path in sorted(glob.glob(os.path.join(ROOT, "Tools", "audits", "*.md"))):
        name = os.path.basename(path)
        if name.upper().startswith(("README", "TEMPLATE")):
            continue
        out.append(read_card(path))
    return out


# --- expectations (the guard) --------------------------------------------------

def parse_diff(text):
    """Per file: old path, new path, deleted?, and the old line numbers removed."""
    files, cur = [], None
    for line in text.splitlines():
        if line.startswith("diff --git "):
            m = re.match(r"diff --git a/(.*) b/(.*)$", line)
            cur = {"old": m.group(1), "new": m.group(2), "deleted": False, "added": False, "removed": [],
                   "plus": []}
            files.append(cur)
        elif cur is None:
            continue
        elif line.startswith("+") and not line.startswith("+++ "):
            cur["plus"].append(line[1:])
        elif line.startswith("deleted file mode"):
            cur["deleted"] = True
        elif line.startswith("new file mode"):
            cur["added"] = True
        elif line.startswith("rename from "):
            cur["old"] = line[len("rename from "):]
        elif line.startswith("rename to "):
            cur["new"] = line[len("rename to "):]
        elif line.startswith("@@"):
            m = re.match(r"@@ -(\d+)(?:,(\d+))? \+", line)
            start, count = int(m.group(1)), int(m.group(2) if m.group(2) is not None else 1)
            cur["removed"].extend(range(start, start + count))
    return files


def call_spans(text, word):
    """(first line, last line, name) of each word( ... ) call in Lua text."""
    spans = []
    for m in re.finditer(r"(?<![\w.:])%s\(" % re.escape(word), text):
        before = text[max(0, m.start() - 9):m.start()]
        if before.endswith("function "):
            continue
        line_start = text.rfind("\n", 0, m.start()) + 1
        if "--" in text[line_start:m.start()]:
            continue
        i, depth, quote = m.end(), 1, None
        while i < len(text) and depth:
            ch = text[i]
            if quote:
                if ch == "\\":
                    i += 1
                elif ch == quote:
                    quote = None
            elif ch in "\"'":
                quote = ch
            elif ch == "-" and text.startswith("--", i):
                nl = text.find("\n", i)
                i = len(text) if nl < 0 else nl
                continue
            elif ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
            i += 1
        name = re.search(r"([\"'])(.+?)(?<!\\)\1", text[m.end():i])
        first = text.count("\n", 0, m.start()) + 1
        last = text.count("\n", 0, i) + 1
        spans.append((first, last, name.group(2).strip(" :") if name else "%s at line %d" % (word, first)))
    return spans


def pins_span(text):
    m = re.search(r"(?m)^\s*pins\s*=\s*\{", text)
    if not m:
        return None
    first = text.count("\n", 0, m.start()) + 1
    depth, i = 0, m.end() - 1
    while i < len(text):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                break
        i += 1
    return first, text.count("\n", 0, i) + 1


def ledger_answers(text):
    out = {}
    for line in text.splitlines():
        s = line.strip()
        if not re.match(r"^\|\s*Q\d", s):
            continue
        row = [c.strip() for c in s.strip("|").split("|")]
        if len(row) >= 4:
            out[row[0]] = row[3]
    return out


def is_test(path):
    return (path.startswith("Tools/offline/") and path.endswith(".lua")
            and os.path.basename(path) not in NOT_TESTS)


def expectations(diff_text, old_text):
    """[(file, what)] for each existing expectation the diff changes."""
    found = []
    for f in parse_diff(diff_text):
        old, new = f["old"], f["new"]
        if f["added"]:
            continue
        if re.match(r"^Tools/offline/sweep-baseline-\w+\.txt$", new):
            # (A FAIL line added is a failure taken as known: the sweep stops
            # seeing it. 6f79106 added two stack overflows that way. Lines
            # taken off are fixes: no OK needed.)
            added = [l.strip() for l in f["plus"] if l.strip().startswith("FAIL")]
            if added:
                found.append((new, "%d FAIL line%s taken as known: %s" % (
                    len(added), "" if len(added) == 1 else "s", "; ".join(a[:90] for a in added[:3]))))
            continue
        if is_test(old):
            text = old_text(old)
            if text is None:
                continue
            checks = call_spans(text, "Check")
            pins = pins_span(text)
            if f["deleted"] or not is_test(new):
                if checks or pins:
                    found.append((old, "test removed (%d checks%s)" % (len(checks), ", pins" if pins else "")))
                continue
            removed = set(f["removed"])
            names = [name for first, last, name in checks if removed & set(range(first, last + 1))]
            if names:
                found.append((old, "checks changed: " + "; ".join(names[:6]) + (" ..." if len(names) > 6 else "")))
            if pins and removed & set(range(pins[0], pins[1] + 1)):
                found.append((old, "matrix pins changed"))
        elif old.startswith("Tools/tests/") and old.endswith(".md"):
            text = old_text(old)
            if text is None:
                continue
            was = ledger_answers(text)
            now = {} if f["deleted"] else ledger_answers(new_text_cache.get(new) or "")
            for q, answer in was.items():
                if not answer or answer.lower().startswith("open"):
                    continue
                if now.get(q) != answer:
                    found.append((old, "%s answer %r -> %r" % (q, answer, now.get(q, "(gone)"))))
        elif old.startswith("Tools/engine/rules/") and old.endswith(".lua"):
            text = old_text(old)
            if text is None:
                continue
            lines = text.splitlines()
            ids = set()
            for n in f["removed"]:
                if n - 1 >= len(lines):
                    continue
                line = lines[n - 1]
                m = re.match(r"^\s*(id|rule|works|fails|clients|status)\s*=", line)
                if not m:
                    continue
                if m.group(1) == "status" and "tested" not in line:
                    continue
                rid = None
                for back in range(n - 1, -1, -1):
                    mid = re.match(r'^\s*id\s*=\s*"([^"]+)"', lines[back])
                    if mid:
                        rid = mid.group(1)
                        break
                ids.add(rid or "line %d" % n)
            for rid in sorted(ids):
                found.append((old, "rule %s changed" % rid))
    return found


new_text_cache = {}


def oks(message):
    lines = [l for l in message.splitlines() if not l.startswith("#")]
    return [l for l in lines if l.strip().lower().startswith("expectation-changed:")]


def covered(path, ok_lines):
    base = os.path.basename(path)
    for line in ok_lines:
        if (path in line or base in line) and OK_RE.search(line):
            return True
    return False


def guard(message, diff_text, old_text, card_exists):
    """Problems with a commit: [str]. Empty = it may land."""
    problems = []
    ok_lines = oks(message)
    for path, what in expectations(diff_text, old_text):
        if not covered(path, ok_lines):
            problems.append("%s: %s" % (path, what))
    body = "\n".join(l for l in message.splitlines() if not l.startswith("#"))
    if AUDIT_RE.search(body):
        if not re.search(r"(?m)^\s*Risk:", body):
            problems.append("an audit commit needs a Risk: line (who could notice, how likely, what's pinned)")
        refs = re.findall(r"Tools/audits/[\w.\-]+\.md", body)
        if not refs:
            problems.append("an audit commit names its fix card (Tools/audits/<date>-<area>.md)")
        for ref in refs:
            if not card_exists(ref):
                problems.append("%s isn't staged or committed" % ref)
    return problems


def head_mark():
    """Where pre-commit notes HEAD for this index (one per index file: sessions
    committing side by side, each with its own temporary index, never read
    or remove each other's)."""
    index = os.environ.get("GIT_INDEX_FILE") or git("rev-parse", "--git-path", "index").stdout.strip()
    key = git("hash-object", "--stdin", input_text=os.path.abspath(index).replace("\\", "/").lower()).stdout.strip()
    rel = git("rev-parse", "--git-path", "cine-precommit-head-" + key[:12]).stdout.strip()
    return os.path.join(ROOT, rel)


def cmd_mark():
    with open(head_mark(), "w", encoding="utf-8") as f:
        f.write(git("rev-parse", "HEAD").stdout.strip())
    return 0


def cmd_guard(msgfile):
    if os.environ.get("CINE_SKIP_CHECKS"):
        return 0
    gitdir = git("rev-parse", "--git-dir").stdout.strip()
    if os.path.exists(os.path.join(ROOT, gitdir, "MERGE_HEAD")) or git("rev-parse", "-q", "--verify", "HEAD").returncode:
        return 0
    # (HEAD moved while pre-commit's checks ran: another session committed, and
    # this index was built on the HEAD before, so committing it would undo
    # their commit. Seen 2026-11-23: three commits landed in a 4-minute check.)
    mark = head_mark()
    if os.path.exists(mark):
        with open(mark, encoding="utf-8") as f:
            was = f.read().strip()
        try:
            os.remove(mark)
        except OSError:
            pass
        now = git("rev-parse", "HEAD").stdout.strip()
        if was and now and was != now:
            print("commit-msg: HEAD moved from %s to %s while the checks ran (another session committed).\n"
                  "This index was built on %s, so the commit would undo what landed since. Build the index again\n"
                  "on the new HEAD (only your files) and commit again. Nothing committed." % (was[:8], now[:8], was[:8]))
            return 1
    with open(msgfile, encoding="utf-8", errors="replace") as f:
        message = f.read()
    diff_text = git("diff", "--cached", "-U0", "--no-color", "-M", "HEAD").stdout

    def old_text(path):
        out = git("show", "HEAD:" + path)
        return out.stdout if out.returncode == 0 else None
    for f in parse_diff(diff_text):
        if f["new"].startswith("Tools/tests/") and not f["deleted"]:
            new_text_cache[f["new"]] = git("show", ":" + f["new"]).stdout

    def card_exists(ref):
        return git("cat-file", "-e", ":" + ref).returncode == 0 or git("cat-file", "-e", "HEAD:" + ref).returncode == 0
    problems = guard(message, diff_text, old_text, card_exists)
    if not problems:
        return 0
    print("commit-msg: this commit changes what existing tests, ledgers or rules expect, or is an audit "
          "commit without its notes:")
    for p in problems:
        print("  - " + p)
    print("A changed expectation needs the user's OK first (show them was -> now, wait for a yes), then one line\n"
          "per file in the message:\n"
          "  Expectation-changed: Tools/offline/x.lua: <check>: <was> -> <now> (OK'd by the user 2026-11-23)\n"
          "The /audit skill has the whole rule. Nothing committed.")
    return 1


def cmd_since(ref):
    ref = ref or last_tag()
    commits = git("rev-list", "--reverse", "--no-merges", "%s..HEAD" % ref).stdout.split()
    total = 0
    for c in commits:
        diff_text = git("diff", "-U0", "--no-color", "-M", c + "^", c).stdout
        new_text_cache.clear()
        for f in parse_diff(diff_text):
            if f["new"].startswith("Tools/tests/") and not f["deleted"]:
                new_text_cache[f["new"]] = git("show", "%s:%s" % (c, f["new"])).stdout

        def old_text(path, c=c):
            out = git("show", "%s^:%s" % (c, path))
            return out.stdout if out.returncode == 0 else None
        found = expectations(diff_text, old_text)
        if not found:
            continue
        message = git("log", "-1", "--format=%B", c).stdout
        subject = message.splitlines()[0][:90] if message else ""
        print("%s %s" % (c[:8], subject))
        ok_lines = oks(message)
        for path, what in found:
            total += 1
            print("  %s %s: %s" % ("OK'd " if covered(path, ok_lines) else "NO OK", path, what[:200]))
    print("expectations changed since %s: %d" % (ref, total))
    return 0


# --- refs ---------------------------------------------------------------------

def cmd_pending():
    diff_text = git("diff", "-U0", "--no-color", "-M", "HEAD").stdout
    new_text_cache.clear()
    for f in parse_diff(diff_text):
        if f["new"].startswith("Tools/tests/") and not f["deleted"]:
            with open(os.path.join(ROOT, f["new"]), encoding="utf-8", errors="replace") as fh:
                new_text_cache[f["new"]] = fh.read()

    def old_text(path):
        out = git("show", "HEAD:" + path)
        return out.stdout if out.returncode == 0 else None
    found = expectations(diff_text, old_text)
    for path, what in found:
        print("  %s: %s" % (path, what))
    print("expectations changed and not committed: %d%s" % (
        len(found), " (each needs the user's OK in its commit)" if found else ""))
    return 0


def cmd_refs(words, limit=12):
    words = [w for w in words if w]
    pat = re.compile("|".join(re.escape(w) for w in words), re.I)
    groups = [
        ("code", lambda p: p.endswith(".lua") and not p.startswith(("Tools/", "Dev/", "Support/", "Locales/", "Libs/"))),
        ("other addons (Support/)", lambda p: p.startswith("Support/") and p.endswith(".lua")),
        ("settings updates (Migrations.lua)", lambda p: p == "Migrations.lua"),
        ("built-in profiles' settings", lambda p: p.startswith("Tools/offline/profile-settings-")),
        ("offline tests", lambda p: is_test(p)),
        ("in-game tests (Dev/)", lambda p: p.startswith("Dev/") and p.endswith(".lua")),
        ("test ledgers", lambda p: p.startswith("Tools/tests/") and p.endswith(".md")),
        ("engine rules", lambda p: p.startswith("Tools/engine/rules/")),
        ("fix cards", lambda p: p.startswith("Tools/audits/") and p.endswith(".md")),
    ]
    files = git("ls-files", "--cached", "--others", "--exclude-standard").stdout.split("\n")
    files = [f for f in files if f and os.path.exists(os.path.join(ROOT, f))]
    for title, want in groups:
        hits = []
        for path in files:
            if not want(path):
                continue
            try:
                with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace") as f:
                    for n, line in enumerate(f, 1):
                        if pat.search(line):
                            hits.append("%s:%d: %s" % (path, n, line.strip()[:150]))
            except OSError:
                continue
        print("== %s: %d" % (title, len(hits)))
        for h in hits[:limit]:
            print("  " + h)
        if len(hits) > limit:
            print("  ... %d more" % (len(hits) - limit))
    hits = []
    for path in sorted(glob.glob(os.path.join(MEMORY, "*.md"))):
        with open(path, encoding="utf-8", errors="replace") as f:
            for n, line in enumerate(f, 1):
                if pat.search(line):
                    hits.append("%s:%d: %s" % (os.path.basename(path), n, line.strip()[:150]))
    print("== memory notes: %d" % len(hits))
    for h in hits[:limit]:
        print("  " + h)
    print("(Also: python -I .claude/skills/test/known.py %s for test logs and API docs.)" % " ".join(words))
    return 0


# --- commands -----------------------------------------------------------------

def opt(argv, name, default=None, many=False):
    vals, rest, i = [], [], 0
    while i < len(argv):
        if argv[i] == name and i + 1 < len(argv):
            vals.append(argv[i + 1])
            i += 2
        else:
            rest.append(argv[i])
            i += 1
    argv[:] = rest
    if many:
        return vals
    return vals[-1] if vals else default


def report(lines):
    for line in lines:
        print(line)


def cmd_card(paths, new_for_all, loose):
    cards = [read_card(path) for path in paths]
    jobs = []
    for card in cards:
        base = card["base"] or "HEAD"
        # (A landed fix's card, Base: <fix>^: against its own fix commit, so a
        # later fix on the same cells isn't read as this one's. --new overrides.)
        new = new_for_all or (base[:-1] if base.endswith("^") else "worktree")
        for test, args in card["tests"]:
            jobs.append((test, args, base, new, card["changes"],
                         new in ("worktree", "staged") or os.path.isdir(new)))
    answers = diffs(jobs, loose)
    fails, bad = 0, []
    for card in cards:
        mine = 0
        if len(cards) > 1:
            print("== %s" % os.path.basename(card["path"]))
        for _ in card["tests"]:
            lines, f = next(answers)
            report(lines)
            sys.stdout.flush()
            mine += f
        if not card["tests"]:
            print("FAIL %s: no Test: line" % card["path"])
            mine += 1
        if mine:
            bad.append(os.path.basename(card["path"]))
        fails += mine
    if len(cards) > 1:
        print("%d cards, %d tests: %s" % (len(cards), len(jobs), "FAIL in " + ", ".join(bad) if bad else "all passed"))
    return fails


def cmd_oldtests(base_ref, new, tests):
    if not tests:
        names = git("diff", "--name-only", base_ref, "--", "Tools/offline").stdout.split()
        tests = [t for t in names if is_test(t)]
    new_code = tree(new)
    folder = tempfile.mkdtemp(prefix="cine-audit-old-")
    fails, runs = 0, []
    try:
        files = git("ls-files", "--cached", "--others", "--exclude-standard", "--", *ARCHIVE_PATHS).stdout.split("\n")
        for rel in [f for f in files if f]:
            src = os.path.join(new_code, rel)
            if os.path.exists(src):
                dst = os.path.join(folder, rel)
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                shutil.copy(src, dst)
        for test in tests:
            parts = test.split()
            old = git("show", "%s:%s" % (base_ref, parts[0]))
            if old.returncode != 0:
                print("NOTE %s: not in %s (a new test)" % (parts[0], base_ref))
                continue
            # (A test whose first argument isn't a client (discoverdefault.lua's is
            # a .toc to load) gets none: "forever" there crashed it at load, no
            # FAIL line, read as "every old check holds" (2026-12-11).)
            clients = [["forever"], ["retail"]] if CLIENT_ARG_RE.search(old.stdout) else [[]]
            # (All written before the first run: none changes while one reads it.)
            with open(os.path.join(folder, parts[0]), "w", encoding="utf-8", newline="") as f:
                f.write(old.stdout)
            with_pictures(folder, os.path.join(folder, parts[0]))
            runs += [(parts[0], client) for client in (parts[1:] and [parts[1:]] or clients)]
        outputs = side_by_side(lambda r: run_lua(folder, r[0], r[1])[1], runs)
        for (name, client), out in zip(runs, outputs):
            bad = [l.strip() for l in out.splitlines() if l.startswith("FAIL ")]
            # (A run that errored, or said nothing passed, didn't check anything.)
            if not bad and (TRACEBACK_RE.search(out) or not RAN_RE.search(out)):
                first = next((l for l in out.splitlines() if l.strip()), "no output")
                bad = ["FAIL did not run: " + first.strip()]
            fails += len(bad)
            print("%s %s %s (its %s version on the new code): %s" % (
                "FAIL" if bad else "PASS", name, " ".join(client), base_ref,
                "%d old expectations broken" % len(bad) if bad else "every old check holds"))
            for l in bad[:12]:
                print("      " + l[:220])
    finally:
        shutil.rmtree(folder, ignore_errors=True)
    return fails


def cmd_precommit(staged_dir):
    names = git("diff", "--cached", "--name-only", "--diff-filter=AM", "--", "Tools/audits").stdout.split()
    names = [n for n in names if n.endswith(".md") and not os.path.basename(n).upper().startswith(("README", "TEMPLATE"))]
    if not names:
        return 0
    # (A commit never queues behind another session's long run.)
    os.environ["CINE_SLOT"] = "1"
    code_changed = any(not p.startswith(("Tools/", ".claude/", "docs/")) for p in
                       git("diff", "--cached", "--name-only").stdout.split())
    # (Every card's rows count, staged ones as staged, the rest as in HEAD:
    # two cards on one matrix each declare their own cells.)
    head_cards = [n for n in git("ls-tree", "--name-only", "HEAD", "Tools/audits/").stdout.split()
                  if n.endswith(".md") and not os.path.basename(n).upper().startswith(("README", "TEMPLATE"))]
    changes, tests = [], []
    for name in sorted(set(names) | set(head_cards)):
        is_staged = name in names
        card = read_card(name, git("show", (":" if is_staged else "HEAD:") + name).stdout)
        old = git("show", "HEAD:" + name)
        old_rows = set()
        if is_staged and old.returncode == 0:
            old_rows = {(c["matrix"], c["cell"], c["before"], c["after"]) for c in read_card(name, old.stdout)["changes"]}
        # (The fix in this commit: a staged card's new rows must happen. A
        # card staged without code, its older rows, a card whose Base is an
        # older commit (its fix already landed) and cards not staged only
        # catch an undeclared change.)
        base = card["base"] or "HEAD"
        on_head = base == "HEAD" or (git("rev-parse", "-q", "--verify", base + "^{commit}").stdout.strip() ==
                                     git("rev-parse", "HEAD").stdout.strip())
        for c in card["changes"]:
            new_row = (c["matrix"], c["cell"], c["before"], c["after"]) not in old_rows
            c["loose"] = not (is_staged and code_changed and new_row and on_head)
        changes += card["changes"]
        if is_staged:
            tests += [t for t in card["tests"] if t not in tests]
    # (Side by side, as in prerelease: a long check is a long window for
    # another session's commit to land under this one, which commit-msg then
    # refuses.)
    base_code = tree("HEAD")
    for test, _ in tests:
        with_harness(base_code, test, staged_dir)
        with_harness(staged_dir, test, staged_dir)

    def one(item):
        test, args = item
        return diff(test, args, "HEAD", staged_dir, copy.deepcopy(changes))
    fails = 0
    workers = max(2, min(8, (os.cpu_count() or 4) // 2))
    with concurrent.futures.ThreadPoolExecutor(workers) as pool:
        for lines, f in pool.map(one, tests):
            report(["audit: " + l for l in lines if not l.startswith("PASS ") or " cells, " in l])
            fails += f
    return fails


def cmd_warm(ref):
    """Keep the old code's run of every fix card's matrix (runcache), nothing
    else: three at a time, none already kept. Run it after a tag is pushed, so
    the release's prerelease finds the old side done (about 570 s of its first
    run). Only tests with cells are kept; the rest run again at the release."""
    ref = ref or last_tag()
    sha = runcache.commit(ref)
    if not sha or runcache.off():
        print("warm: nothing kept (%s)" % ("CINE_NOCACHE is set" if sha else "%s isn't a commit" % ref))
        return 1
    tests = []
    for card in all_cards():
        for t in card["tests"]:
            if t not in tests:
                tests.append(t)
    todo = [t for t in tests if not os.path.exists(runcache._path(old_key(sha, t[0], t[1], ROOT)))]
    print("warm %s: %d tests, %d kept already, %d to run" % (ref, len(tests), len(tests) - len(todo), len(todo)))
    if not todo:
        return 0
    base_code = tree(ref)
    for test, _ in todo:
        with_harness(base_code, test, ROOT)
    started = time.time()

    def one(item):
        test, args = item
        _, out = run_lua(base_code, test, args, nopins=True)
        if not cells(out):
            return False
        runcache.put(old_key(sha, test, args, ROOT), {"output": out})
        return True
    kept = 0
    for ok in side_by_side(one, todo):
        kept += ok
    print("warm %s: %d kept, %d printed no cells (run again at the release), %d s" % (
        ref, kept, len(todo) - kept, time.time() - started))
    return 0


def changed_paths(ref):
    """The fix cards and offline tests added or changed since ref, committed or not; None when git can't say."""
    where = ("--", "Tools/audits", "Tools/offline")
    diffed = git("diff", "--name-only", "--no-renames", ref, *where)
    new = git("ls-files", "--others", "--exclude-standard", *where)
    if diffed.returncode or new.returncode:
        return None
    return set(diffed.stdout.splitlines()) | set(new.stdout.splitlines())


def new_cards(cards, changed):
    """The cards a release runs: the card itself, or a test it names, added or changed (changed_paths)."""
    if changed is None:
        return cards
    return [c for c in cards if os.path.relpath(c["path"], ROOT).replace("\\", "/") in changed
            or any(test in changed for test, _ in c["tests"])]


def card_runs(cards):
    tests = []
    for card in cards:
        for t in card["tests"]:
            if t not in tests:
                tests.append(t)
    return tests


def cmd_prerelease(ref, every=False):
    # (A release runs only the new cards' tests, the user 2026-12-19: all 822 were 3260 s of a 3367 s run.
    # Every card's rows still count: a new card's matrix can show a change an older card declares.)
    ref = ref or last_tag()
    cards = all_cards()
    changes = [c for card in cards for c in card["changes"]]
    tests = card_runs(cards if every else new_cards(cards, changed_paths(ref)))
    older = len(card_runs(cards)) - len(tests)
    note = " (%d more in older cards: audit.py prerelease --all)" % older if older else ""
    if not tests:
        print("audit matrices vs %s: 0 tests, 0 FAIL%s" % (ref, note))
        return 0
    # (Side by side: about 6 minutes one after another at 59 runs. The old
    # code exported and every test copied in first, so no two runs write a
    # file at once; each run gets its own copy of the card rows it marks.)
    base_code = tree(ref)
    for test, _ in tests:
        with_harness(base_code, test, ROOT)

    def one(item):
        test, args = item
        return diff(test, args, ref, "worktree", copy.deepcopy(changes), loose=True)
    fails = 0
    workers = max(2, min(8, (os.cpu_count() or 4) // 2))
    with concurrent.futures.ThreadPoolExecutor(workers) as pool:
        for lines, f in pool.map(one, tests):
            report([l for l in lines if not l.startswith("PASS ") or "cells" in l])
            fails += f
    print("audit matrices vs %s: %d tests, %d FAIL%s" % (ref, len(tests), fails, note))
    return fails


def selftest():
    fails = 0

    def check(name, ok):
        nonlocal fails
        fails += 0 if ok else 1
        print(("PASS " if ok else "FAIL ") + name)
    cards = [{"path": os.path.join(ROOT, "Tools", "audits", n + ".md"), "tests": [("Tools/offline/%s.lua" % n, [])]}
             for n in ("card", "test", "old")]
    picked = new_cards(cards, {"Tools/audits/card.md", "Tools/offline/test.lua", "Tools/offline/wow.lua"})
    check("release: a new or changed card runs, and one whose test changed; an older one doesn't",
          picked == cards[:2])
    check("release: every card when git can't say what changed", new_cards(cards, None) == cards)
    old_test = ('local function Check(name, ok) end\n'
                'Check(client .. ": 1 the card plays", played == 1, played)\n'
                'Check(client .. ": 3 the game\'s zone line shows",\n'
                '\tAlpha("ZoneTextString") == 1)\n'
                'Matrix.Run({ name = "x",\n'
                '\tpins = {\n'
                '\t\t{ "", "shown" },\n'
                '\t},\n'
                '})\n')
    d = ("diff --git a/Tools/offline/zonecardgame.lua b/Tools/offline/zonecardgame.lua\n"
         "@@ -4 +4 @@\n-\tAlpha(\"ZoneTextString\") == 1)\n+\tAlpha(\"ZoneTextString\") == 0)\n")
    found = expectations(d, lambda p: old_test)
    check("guard: a check's continuation line changed is that check",
          found == [("Tools/offline/zonecardgame.lua", "checks changed: 3 the game's zone line shows")])
    d2 = "diff --git a/Tools/offline/zonecardgame.lua b/Tools/offline/zonecardgame.lua\n@@ -7 +7 @@\n"
    check("guard: a pin changed", expectations(d2, lambda p: old_test) ==
          [("Tools/offline/zonecardgame.lua", "matrix pins changed")])
    d3 = "diff --git a/Tools/offline/zonecardgame.lua b/Tools/offline/zonecardgame.lua\n@@ -9,0 +10,3 @@\n"
    check("guard: checks only added need no OK", expectations(d3, lambda p: old_test) == [])
    d4 = ("diff --git a/Tools/offline/old.lua b/Tools/offline/old.lua\ndeleted file mode 100644\n@@ -1,9 +0,0 @@\n")
    check("guard: a test deleted", expectations(d4, lambda p: old_test)[0][1].startswith("test removed (2 checks"))
    d5 = ("diff --git a/Tools/offline/a.lua b/Tools/offline/b.lua\nsimilarity index 100%\n"
          "rename from Tools/offline/a.lua\nrename to Tools/offline/b.lua\n")
    check("guard: a test only renamed", expectations(d5, lambda p: old_test) == [])
    msg_ok = ("Fix\n\nExpectation-changed: Tools/offline/zonecardgame.lua: 3: shows -> hidden "
              "(OK'd by the user 2026-11-23)\n")
    check("guard: the OK line lets it through", guard(msg_ok, d, lambda p: old_test, lambda r: True) == [])
    check("guard: no OK line, refused", len(guard("Fix\n", d, lambda p: old_test, lambda r: True)) == 1)
    check("guard: an OK line without a date, refused",
          len(guard("Expectation-changed: zonecardgame.lua (OK'd by the user)\n", d, lambda p: old_test,
                    lambda r: True)) == 1)
    check("guard: an audit commit needs Risk and its card",
          len(guard("More fixes from the code audit: ...\n", "", lambda p: None, lambda r: True)) == 2)
    check("guard: audit commit with both",
          guard("Fixes from a code audit\n\nRisk: low\nCard: Tools/audits/2026-11-23-x.md\n", "",
                lambda p: None, lambda r: True) == [])
    check("guard: lazyaudit.lua / audit.py aren't audit commits",
          guard("lazyaudit.lua and auditsettings.lua: new checks\n", "", lambda p: None, lambda r: True) == [])
    ledger_old = "| Q1 | x? | both | yes offline | run 1 |\n| Q2 | y? | forever | open | run 1 |\n"
    ledger_new = "| Q1 | x? | both | no | run 2 |\n| Q2 | y? | forever | yes | run 2 |\n"
    new_text_cache["Tools/tests/z.md"] = ledger_new
    d6 = "diff --git a/Tools/tests/z.md b/Tools/tests/z.md\n@@ -1,2 +1,2 @@\n"
    found = expectations(d6, lambda p: ledger_old)
    check("guard: a settled ledger answer changed; an open one filled is fine",
          len(found) == 1 and found[0][1].startswith("Q1 answer"))
    rules_old = ('return {\n  {\n    id = "a.b",\n    rule = "x",\n    status = "tested",\n    tested = "1",\n  },\n}\n')
    d7 = "diff --git a/Tools/engine/rules/x.lua b/Tools/engine/rules/x.lua\n@@ -6 +6 @@\n@@ -4 +4 @@\n"
    check("guard: a rule's text changed; its tested date isn't", expectations(d7, lambda p: rules_old) ==
          [("Tools/engine/rules/x.lua", "rule a.b changed")])
    d8 = ("diff --git a/Tools/offline/sweep-baseline-forever.txt b/Tools/offline/sweep-baseline-forever.txt\n"
          "@@ -3,0 +4,1 @@\n+FAIL cards | Card Vision | Enable Page: Lua error setting true: x.lua:#: stack overflow\n"
          "@@ -9,1 +9,0 @@\n-FAIL aggroMarkSize | Nameplate Style | Size: Lua error\n")
    found = expectations(d8, lambda p: "")
    check("guard: a sweep baseline FAIL line added needs an OK; one taken off doesn't",
          len(found) == 1 and found[0][1].startswith("1 FAIL line taken as known"))
    d9 = ("diff --git a/Tools/offline/sweep-baseline-retail.txt b/Tools/offline/sweep-baseline-retail.txt\n"
          "@@ -9,1 +9,0 @@\n-FAIL aggroMarkSize | Nameplate Style | Size: Lua error\n")
    check("guard: a sweep baseline only pruned needs no OK", expectations(d9, lambda p: "") == [])
    base = {("m", "card=up gap=within"): "hidden", ("m", "card=gone gap=within"): "hidden"}
    new = {("m", "card=up gap=within"): "shown", ("m", "card=gone gap=within"): "shown"}
    rows = [{"matrix": "m", "cell": "card=gone gap=within", "before": "hidden", "after": "shown", "card": "c",
             "hit": False}]
    lines, f = compare(base, new, rows)
    check("diff: the bdb2e1d miss (card up, undeclared) FAILs, the declared cell passes",
          f == 1 and any("UNDECLARED" in l and "card=up" in l for l in lines))
    check("diff: a group's cells share where they lie", common(["a=1 b=2 c=3", "a=1 b=5 c=3"]) == "a=1 c=3")
    rows[0]["hit"] = False
    lines, f = compare(base, base, rows)
    check("diff: a declared change that didn't happen FAILs", f == 1)
    rows[0]["hit"] = False
    lines, f = compare(base, base, rows, loose=True)
    check("diff: ... a NOTE with --loose", f == 0)
    card = read_card("x.md", "# X\nBase: abc123\nTest: Tools/offline/z.lua forever\n## Meant to change\n"
                             "| Matrix | Cell | Before | After |\n|---|---|---|---|\n| m | card=up | a | b |\n")
    check("card: Base, Test and rows read", card["base"] == "abc123" and card["tests"] ==
          [("Tools/offline/z.lua", ["forever"])] and len(card["changes"]) == 1 and card["changes"][0]["after"] == "b")
    # (Side by side: the answers in the order asked for, three at a time at most.)
    now, most, lock = [0], [0], threading.Lock()

    def slow(i):
        with lock:
            now[0] += 1
            most[0] = max(most[0], now[0])
        time.sleep(0.02 * (6 - i))
        with lock:
            now[0] -= 1
        return i
    held = os.environ.get("CINE_SLOT")
    os.environ["CINE_SLOT"] = "1"  # (not waiting on other sessions' checks)
    check("side by side: in order, never more than three", list(side_by_side(slow, range(6))) == list(range(6))
          and 1 < most[0] <= 3)
    os.environ.pop("CINE_SLOT")
    if held:
        os.environ["CINE_SLOT"] = held
    # (Each old code and source its own folder, its tests in it before the first run.)
    made, real = [], (tree, with_harness, run_lua, runcache.get, runcache.put)
    with tempfile.TemporaryDirectory() as top:
        def fake_tree(which, side=""):
            path = ROOT if which == "worktree" else os.path.join(top, "%s-%s" % (which, os.path.basename(side) or "x"))
            if which == "has":  # (a new code the test is in)
                os.makedirs(os.path.join(path, "Tools/offline"), exist_ok=True)
                open(os.path.join(path, "Tools/offline/a.lua"), "w").close()
            return path

        def fake_run(code, test, args, nopins=False):
            made.append(("run", code, test))
            return 0, "CELL m | x=1: a\n"
        globals().update(tree=fake_tree, run_lua=fake_run,
                         with_harness=lambda code, test, source: made.append(("copy", code, test)) or code)
        runcache.get, runcache.put = (lambda k: None), (lambda k, v: None)
        try:
            answers = list(diffs([("Tools/offline/a.lua", [], "old", "worktree", [], True),
                                  ("Tools/offline/b.lua", [], "old", "worktree", [], True),
                                  ("Tools/offline/a.lua", [], "old", "has", [], True)]))
        finally:
            globals().update(tree=real[0], with_harness=real[1], run_lua=real[2])
            runcache.get, runcache.put = real[3], real[4]
    olds = {}
    for what, code, test in made:
        if os.path.basename(code).startswith("old"):
            olds.setdefault(code, []).append(what)
    check("side by side: an old code per source, every test in it before its first run",
          len(olds) == 2 and all("copy" not in w[w.index("run"):] for w in olds.values())
          and sorted(w.count("copy") for w in olds.values()) == [1, 2] and [f for _, f in answers] == [0, 0, 0])
    # (The new code's cells are kept per working-tree content: the same tree and test the same key, another
    # test or argument another, staged code none.)
    k1, k2 = new_key("worktree", ROOT, "a.lua", ["x"]), new_key(None, ROOT, "a.lua", ["x"])
    check("run cache: the new code's key is the working tree's, per test and arguments, none for staged code",
          k1 == k2 and k1 != new_key("worktree", ROOT, "b.lua", ["x"]) and k1 != new_key("worktree", ROOT, "a.lua", [])
          and new_key("staged", ROOT, "a.lua", []) is None)
    # (A test on the user's saved settings: other settings, another key, old code's and new; the other tests' stay.)
    real_glob = SAVED_GLOB
    with tempfile.TemporaryDirectory() as top:
        for name, text in (("live.lua", 'dofile("Tools/sim/saved.lua")'), ("own.lua", "dir _forever_\\WTF"), ("plain.lua", "x")):
            with open(os.path.join(top, name), "w") as f:
                f.write(text)
        path = os.path.join(top, "CinematicDev.lua")
        globals()["SAVED_GLOB"] = path
        try:
            def keys(name):
                return old_key("abc", name, [], top), new_key("worktree", top, name, []), new_key("HEAD", top, name, [])
            seen = []
            for text in ("one", "two"):
                with open(path, "w") as f:
                    f.write(text)
                seen.append([keys(n) for n in ("live.lua", "own.lua", "plain.lua")])
            one, two = seen
            check("run cache: other saved settings, another key for a test that plays them, and only for it",
                  all(a != b for i in (0, 1) for a, b in zip(one[i], two[i])) and one[2] == two[2])
        finally:
            globals()["SAVED_GLOB"] = real_glob
    print("audit selftest: %s" % ("all passed" if fails == 0 else "%d FAILED" % fails))
    return fails


def main():
    # (Windows' console is cp1252: a hit with an arrow in it broke refs.)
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
        if cmd == "mark":
            try:
                return cmd_mark()
            except Exception as err:
                print("pre-commit: couldn't note HEAD: %s" % err)
                return 0
        if cmd == "guard":
            try:
                return cmd_guard(argv[0])
            except Exception as err:  # (a broken guard never blocks a commit)
                print("commit-msg: the audit guard broke, not checked: %s" % err)
                return 0
        if cmd == "diff":
            base = opt(argv, "--base", "HEAD")
            new = opt(argv, "--new", "worktree")
            cards = opt(argv, "--card", many=True)
            loose = "--loose" in argv
            argv = [a for a in argv if a != "--loose"]
            changes = [c for p in cards for c in read_card(p)["changes"]]
            argv = [a.replace("\\", "/") for a in argv]
            # (Several, or one in quotes with its args; else a test, then its args.)
            # (An argument can be a .lua too, framesdirty.lua's scenario: only Tools/offline's are tests.)
            several = " " in argv[0] or any(re.match(r"Tools/offline/\w+\.lua\b", a) for a in argv[1:])
            tests = [a.split() for a in argv] if several else [argv]
            fails = 0
            for lines, f in diffs([(t[0], t[1:], base, new, changes, True) for t in tests], loose):
                report(lines)
                sys.stdout.flush()
                fails += f
            return 1 if fails else 0
        if cmd == "card":
            new = opt(argv, "--new", None)
            loose = "--loose" in argv
            return 1 if cmd_card([a for a in argv if a != "--loose"], new, loose) else 0
        if cmd == "oldtests":
            base = opt(argv, "--base", "HEAD")
            new = opt(argv, "--new", "worktree")
            return 1 if cmd_oldtests(base, new, argv) else 0
        if cmd == "refs":
            return cmd_refs(argv)
        if cmd == "since":
            return cmd_since(argv[0] if argv else None)
        if cmd == "pending":
            return cmd_pending()
        if cmd == "precommit":
            return 1 if cmd_precommit(argv[0]) else 0
        if cmd == "prerelease":
            every = "--all" in argv
            argv = [x for x in argv if x != "--all"]
            return 1 if cmd_prerelease(argv[0] if argv else None, every) else 0
        if cmd == "warm":
            return cmd_warm(argv[0] if argv else None)
        if cmd == "selftest":
            return 1 if selftest() else 0
        sys.exit(__doc__)
    finally:
        cleanup()


if __name__ == "__main__":
    sys.exit(main())
