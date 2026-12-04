"""Which audit matrices a commit reaches, so the commit hook runs those on the
commit (HEAD vs what's staged) instead of a release running every fix card's
matrix against the last tag and then bisecting 200 commits to find who changed
a cell (v2.1.40, 2026-12-03: an hour). From the repo root:

  python -I Tools/reach.py build [test.lua ...]
      Runs every fix card's matrix (Tools/audits, Test: lines) with a call
      hook (Tools/offline/run.py, CINE_REACH_DIR) and keeps, per matrix, the
      addon functions it called: Tools/.cache/reach.json. A function is kept
      by its header line's text (and which of the same text it is), not its
      line number, so the map holds while files change around it. ~5 min on
      16 cores; run again when the hook says many functions are new to it.
  python -I Tools/reach.py tests [--base REF] [--new REF|staged] [--run]
      The matrices a change reaches and why (default: HEAD vs staged);
      --run runs them, base vs new (new a commit: what it changed).
  python -I Tools/reach.py precommit <staged dir>
      The pre-commit hook: each reached matrix on HEAD's code and on what's
      staged (Tools/audit.py diff, every card's rows as declared). A changed
      cell no card declares FAILs the commit: fix the code, or write a fix
      card (Tools/audits, /audit skill) whose Meant to change rows say it.
  python -I Tools/reach.py postcommit
      The post-commit hook: a commit the check passed gets a note
      (refs/notes/cine-reach, local), so a release skips it.
  python -I Tools/reach.py release [REF]
      prerelease.py's matrix check: each commit since REF (last tag) with no
      note, vs its parent, and the uncommitted work vs HEAD. More than 30
      unchecked commits, or more runs than matrices: every fix card's matrix
      against REF instead (Tools/audit.py prerelease, as before).
  python -I Tools/reach.py selftest
      The function finder and the hunk reader on made-up Lua.

What reaches a matrix: a changed line inside a function it called; a changed
line outside every function (top-level code runs at load, in every matrix); a
changed line in a function the map doesn't know yet (a matrix that called
anything in that file); a deleted file; a .toc change (every matrix). A new
file's lines alone reach nothing (the .toc line that loads it does).
"""
import concurrent.futures
import copy
import json
import os
import re
import shutil
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "Tools"))
import audit  # noqa: E402

MAP = os.path.join(ROOT, "Tools", ".cache", "reach.json")
SEP = "\x1f"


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


def load_map():
    try:
        with open(MAP, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def read_reach_files(folder, code_dir):
    """{run name: {file: {line defined, ...}}} from the runs in code_dir."""
    out = {}
    for name in os.listdir(folder):
        if not name.endswith(".txt"):
            continue
        with open(os.path.join(folder, name), encoding="utf-8", errors="replace") as f:
            first = f.readline().strip()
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


def cmd_build(paths):
    import hashlib
    tests = card_tests(paths)
    folder = tempfile.mkdtemp(prefix="cine-reach-")
    os.environ["CINE_REACH_DIR"] = folder
    os.environ.pop("CINE_REACH_RUN", None)
    started = time.time()

    def one(item):
        test, args = item
        code, out = audit.run_lua(ROOT, test, args)
        return item, code, out
    bad = []
    workers = os.cpu_count() or 4
    with concurrent.futures.ThreadPoolExecutor(workers) as pool:
        for (test, args), code, out in pool.map(one, tests):
            if not audit.cells(out):
                bad.append(test_key(test, args))
    runs = read_reach_files(folder, ROOT)
    shutil.rmtree(folder, ignore_errors=True)
    parsed = {}

    def funcs(path):
        if path not in parsed:
            try:
                with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace") as f:
                    parsed[path] = functions(f.read())
            except OSError:
                parsed[path] = []
        return parsed[path]
    old = load_map() if paths else None
    data = old or {"tests": {}, "known": {}}
    for test, args in tests:
        k = test_key(test, args)
        tag = hashlib.sha1(k.encode("utf-8")).hexdigest()[:16]
        called = runs.get(tag, {})
        entry = {}
        for path, defined in called.items():
            by_first = {}
            for first, _, key in funcs(path):
                by_first.setdefault(first, key)
            entry[path] = sorted({by_first[d] for d in defined if d in by_first})
        if entry:
            data["tests"][k] = entry
    for path in parsed:
        data["known"][path] = sorted({key for _, _, key in parsed[path]})
    data["built"] = time.strftime("%Y-%m-%d %H:%M")
    data["head"] = audit.git("rev-parse", "HEAD").stdout.strip()
    os.makedirs(os.path.dirname(MAP), exist_ok=True)
    tmp = MAP + ".%d.tmp" % os.getpid()
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(data, f)
    os.replace(tmp, MAP)
    print("reach: %d matrices mapped in %.0f s, %d files; %s" % (
        len(data["tests"]), time.time() - started, len(data["known"]), MAP))
    for k in bad:
        print("NOTE reach: %s printed no CELL lines (mapped from what it called anyway)" % k)
    return 0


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


def reached(data, base="HEAD", new="staged"):
    """[(test, args, why)] the change from base to new reaches."""
    args = ["diff", "-U0", "--no-renames", "--no-color"]
    args += ["--cached", base] if new == "staged" else [base] if new == "worktree" else [base, new]
    text = audit.git(*args, "--", "*.lua", "*.toc").stdout
    files = {p: h for p, h in hunks(text).items()
             if p and not p.startswith(("Tools/", ".claude/", "docs/", "Locales/translations"))}
    why = {}  # test key -> reason
    user_keys = {}  # (file, function key) -> reason: functions using a name top-level code sets
    index = {}  # the new code's functions' texts, read when first needed
    top = []  # (lines, line number, file): changed top-level code lines

    def hit(k, reason):
        why.setdefault(k, reason)
    tests = data["tests"]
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
        known = set(data["known"].get(path, ()))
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
            if key not in known:
                for k, entry in tests.items():
                    if path in entry:
                        hit(k, "%s: new to the map: %s (a matrix that calls into the file)" % (path, name))
                continue
            for k, entry in tests.items():
                if key in entry.get(path, ()):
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
        for k, entry in tests.items():
            if key in entry.get(fpath, ()):
                hit(k, reason)
    out = []
    for k in sorted(why):
        parts = k.split()
        out.append((parts[0], parts[1:], why[k]))
    return out


def cards_in_index():
    names = [n for n in audit.git("ls-files", "--", "Tools/audits/").stdout.split()
             if n.endswith(".md") and not os.path.basename(n).upper().startswith(("README", "TEMPLATE"))]
    staged = set(audit.git("diff", "--cached", "--name-only", "--diff-filter=AM", "--", "Tools/audits").stdout.split())
    cards = [audit.read_card(n, show("staged", n)) for n in names]
    return cards, staged


def cmd_tests(base, new, run):
    data = load_map()
    if not data:
        print("reach: no map yet: python -I Tools/reach.py build")
        return 1
    rows = reached(data, base, new)
    for test, args, why in rows:
        print("%s %s  <- %s" % (test, " ".join(args), why))
    print("reach: %d of %d mapped matrices reached (map built %s)" % (len(rows), len(data["tests"]), data.get("built")))
    if not run or not rows:
        return 0
    # (--run: each reached matrix on base and new, as the hook does; new may
    # be a commit, to see what one already made changed.)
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


NOTES = "refs/notes/cine-reach"


def git_dir():
    return os.path.join(ROOT, audit.git("rev-parse", "--git-dir").stdout.strip())


def cmd_precommit(staged_dir):
    """The hook's check; when it passes on a map, the staged tree is noted so
    post-commit marks the commit checked (refs/notes/cine-reach) and a
    release skips it."""
    fails = precommit(staged_dir)
    if fails is None:
        return 0
    if not fails:
        tree_id = audit.git("write-tree").stdout.strip()
        if tree_id:
            folder = os.path.join(git_dir(), "cine-reach-ok")
            os.makedirs(folder, exist_ok=True)
            with open(os.path.join(folder, tree_id), "w", encoding="utf-8") as f:
                f.write("map %s" % load_map().get("built"))
    return fails


def cmd_postcommit():
    """post-commit: the commit whose tree the hook checked gets its note."""
    folder = os.path.join(git_dir(), "cine-reach-ok")
    tree_id = audit.git("rev-parse", "HEAD^{tree}").stdout.strip()
    path = os.path.join(folder, tree_id)
    if not tree_id or not os.path.exists(path):
        return 0
    with open(path, encoding="utf-8") as f:
        what = f.read().strip()
    audit.git("notes", "--ref", NOTES, "add", "-f", "-m", "matrices checked at commit (%s)" % what, "HEAD")
    os.remove(path)
    return 0


def precommit(staged_dir):
    data = load_map()
    if not data:
        print("reach: no map, matrices not checked (python -I Tools/reach.py build, once)")
        return None
    started = time.time()
    rows = reached(data, "HEAD", "staged")
    if not rows:
        return 0
    cards, staged_cards = cards_in_index()
    # (A staged card's own matrices: Tools/audit.py precommit runs them, its rows strict.)
    own = {(t[0], tuple(t[1])) for c in cards if c["path"] in staged_cards for t in c["tests"]}
    rows = [r for r in rows if (r[0], tuple(r[1])) not in own]
    if not rows:
        return 0
    changes = [c for card in cards for c in card["changes"]]
    base_code = audit.tree("HEAD")
    for test, _, _ in rows:
        if os.path.exists(os.path.join(staged_dir, test)):
            audit.with_harness(base_code, test, staged_dir)

    def one(row):
        test, args, why = row
        if not os.path.exists(os.path.join(staged_dir, test)):
            return ["NOTE %s: not in this commit's files (gone), skipped" % test], 0, why
        lines, f = audit.diff(test, args, "HEAD", staged_dir, copy.deepcopy(changes), loose=True)
        return lines, f, why
    fails = 0
    workers = max(2, min(8, (os.cpu_count() or 4) // 2))
    with concurrent.futures.ThreadPoolExecutor(workers) as pool:
        for lines, f, why in pool.map(one, rows):
            if f:
                audit.report(["reach: " + l for l in lines if not l.startswith("PASS ")])
                print("reach:   (reached by %s)" % why)
            fails += f
    print("reach: %d matrices this commit reaches, HEAD vs staged, %d FAIL (%.0f s)" % (
        len(rows), fails, time.time() - started))
    if fails:
        print("reach: a changed cell needs a fix: the code, or a fix card (Tools/audits, /audit) whose")
        print("reach: \"Meant to change\" rows declare it, staged with this commit.")
    return fails


RELEASE_MOST = 30  # (more unchecked commits than this: the one comparison against the tag is cheaper)


def cmd_release(ref):
    """The release's matrix check: each commit since ref the hook didn't
    mark (made before the hook, a release's quick commit, CINE_SKIP_CHECKS,
    commit-tree), commit vs its parent, and the uncommitted work vs HEAD.
    Many unchecked: every card's matrix against ref instead (audit.py
    prerelease), as before."""
    ref = ref or audit.last_tag()
    commits = audit.git("rev-list", "--reverse", "--first-parent", "%s..HEAD" % ref).stdout.split()
    marked = {line.split()[1] for line in audit.git("notes", "--ref", NOTES, "list").stdout.splitlines()
              if len(line.split()) == 2}
    unmarked = [c for c in commits if c not in marked]
    dirty = any(not p.startswith(("Tools/", ".claude/", "docs/")) for p in
                audit.git("diff", "--name-only", "HEAD", "--", "*.lua", "*.toc").stdout.split())
    data = load_map()
    print("reach: %d commits since %s, %d checked at commit, %d not%s" % (
        len(commits), ref, len(commits) - len(unmarked), len(unmarked), ", and uncommitted work" if dirty else ""))
    if not data or len(unmarked) > RELEASE_MOST:
        print("reach: %s: every fix card's matrix against %s instead" % (
            "no map" if not data else "more than %d unchecked" % RELEASE_MOST, ref))
        return audit.cmd_prerelease(ref)
    units = [(c + "^", c) for c in unmarked] + ([("HEAD", "worktree")] if dirty else [])
    plan = []
    for base, new in units:
        for test, args, why in reached(data, base, new):
            plan.append((base, new, test, args, why))
        audit.cleanup()
    if len(plan) >= len(data["tests"]):
        print("reach: %d matrix runs to check them one by one: every card's matrix against %s instead" % (
            len(plan), ref))
        return audit.cmd_prerelease(ref)
    cards = audit.all_cards()
    changes = [c for card in cards for c in card["changes"]]

    def one(item):
        base, new, test, args, why = item
        if not os.path.exists(os.path.join(audit.tree(new), test)) and not os.path.exists(os.path.join(ROOT, test)):
            return [], 0, item
        lines, f = audit.diff(test, args, base, new, copy.deepcopy(changes), loose=True, pins=new == "worktree")
        return lines, f, item
    for base, new in units:  # (exported before the runs side by side)
        audit.tree(base), audit.tree(new)
    fails = 0
    workers = max(2, min(8, (os.cpu_count() or 4) // 2))
    with concurrent.futures.ThreadPoolExecutor(workers) as pool:
        for lines, f, item in pool.map(one, plan):
            if f:
                # (A card row for another commit's change didn't happen in this one: no news.)
                audit.report([l for l in lines if not (l.startswith("NOTE ") and "but no cell changed" in l)])
                print("      (%s: %s)" % (item[1][:10] if item[1] != "worktree" else "uncommitted", item[4]))
            fails += f
    print("audit matrices, commits the hook didn't check since %s: %d commits%s, %d runs, %d FAIL" % (
        ref, len(unmarked), " + uncommitted" if dirty else "", len(plan), fails))
    return fails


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
            return cmd_build([a.replace("\\", "/") for a in argv])
        if cmd == "tests":
            return cmd_tests(audit.opt(argv, "--base", "HEAD"), audit.opt(argv, "--new", "staged"), "--run" in argv)
        if cmd == "precommit":
            try:
                return 1 if cmd_precommit(argv[0]) else 0
            except Exception as err:  # (a broken check never blocks a commit)
                print("reach: the check broke, matrices not checked: %r" % err)
                return 0
        if cmd == "postcommit":
            try:
                return cmd_postcommit()
            except Exception as err:
                print("reach: couldn't mark the commit checked: %r" % err)
                return 0
        if cmd == "release":
            return 1 if cmd_release(argv[0] if argv else None) else 0
        if cmd == "selftest":
            return 1 if selftest() else 0
        sys.exit(__doc__)
    finally:
        audit.cleanup()


if __name__ == "__main__":
    sys.exit(main())
