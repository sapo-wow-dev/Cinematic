"""The test queue, the sessions' side: queue a kit test for the next game run, wait for its result.

Several Claude sessions work at once; each queues its own kit test here instead of handing the user a command.
The user /reloads once, clicks Run all, and the game runs every queued test one after another (Dev/TestQueue.lua),
then reloads to save. Each session's `wait` sees its own result then.

    python -I Tools/testqueue.py add <test> [args] --session "<short name>" [--note "what it checks"] [--needs "be in a city"]
                                     [--client forever|retail|both]   (default: either, the first client that runs it)
        queues a kit test (the name /cine debug takes; its args: step numbers, full); prints the id. --needs: where the
        user must be or what they need (the picker shows it; what the test asks is found on its own)
    python -I Tools/testqueue.py wait <id> [--timeout MIN] [--keep]
        waits for the result in the saved file (run it in the background); prints the result line and the log
        to read (read_log.py testQueue_<id>); then takes the entry off the queue unless --keep. Not clean (a FAIL,
        stop, reported issue): also prints "requeue: <add command>" for the session's Requeue button
    python -I Tools/testqueue.py list [--client retail]   what's queued, each client's result; --client: just what that
                                                          client still owes
    python -I Tools/testqueue.py remove <id ...> | --session "<name>"
    python -I Tools/testqueue.py errors --session "<name>" [--client forever]
        the last queue run's errors, load errors at its reloads and between tests too (wait prints this as well):
        each not accepted in Tools/errors/known.lua is claimed for one session (Dev/TestQueueErrorClaims.json);
        FIX NOW lines are this session's to fix at the root without asking. Exit 1 when any are
    python -I Tools/testqueue.py catalog         rescans every kit test for what it asks of the user (add/remove do too)
    python -I Tools/testqueue.py selftest        checks this script on a scratch copy

The list is Dev/TestQueueList.lua (git-ignored), read by the game at /reload; a lock file keeps two sessions from
writing it at once. It also names what either account of a client has already finished (ns.TestQueueDone, from
every account's saved file), so a second account isn't offered the first one's tests. A test changed after it was queued runs with the code loaded at that /reload.
"""
import argparse
import importlib.util
import json
import os
import random
import re
import sys
import tempfile
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
QUEUE = os.path.join(ROOT, "Dev", "TestQueueList.lua")
sys.path.insert(0, os.path.join(ROOT, ".claude", "skills", "test"))
import errorlog  # noqa: E402
import savedlogs  # noqa: E402
sys.path.insert(0, os.path.join(ROOT, "Tools"))
import knownrules  # noqa: E402
import rehearse  # noqa: E402
import testscan  # noqa: E402
import testhistory  # noqa: E402

HEAD = ("-- The test queue's list (Tools/testqueue.py writes it, Dev/TestQueue.lua runs it). Not kept in git.\n"
        "local _, ns = ...\nns.TestQueueList = {\n")
# (zone, class: where the run must be, checked by the game: the zone's name as
# GetRealZoneText says it, the class token as UnitClass's second value;
# empty = anywhere. The user, 2026-12-02: "it should be in the title".)
FIELDS = ("id", "test", "args", "session", "note", "needs", "client", "added", "zone", "class")
CLIENTS = ("forever", "retail")  # (either / both)
# A client an entry can be for alone: Classic Era too (2026-12-07, the globals list per client; the game side,
# Dev/TestQueue.lua, already knew it). "both" stays Forever and Retail.
ONE_CLIENT = CLIENTS + ("classic_era",)
HISTORY = testhistory.HISTORY  # (the selftest points it at a scratch copy)
ENTRY = re.compile(r"^\s*\{(.*)\},\s*$")
FIELD = re.compile(r'(\w+) = "((?:[^"\\]|\\.)*)"')
ISSUE = re.compile(r'\bissue client=(\S+) id=(\S+) test=(\S+) step=(\S+) msg="((?:[^"\\]|\\.)*)"')
RESULT = re.compile(r"\bid=(\S+) test=(\S+) session=\"((?:[^\"\\]|\\.)*)\" result=(.*?) log=(\S+)$")


def lua_str(text):
    return '"%s"' % str(text).replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ").replace("\r", " ")


def unlua(text):
    return re.sub(r"\\(.)", r"\1", text)


def read(path):
    if not os.path.exists(path):
        return []
    out = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            if line.startswith("ns.TestQueueCatalog"):
                break
            m = ENTRY.match(line)
            if m:
                out.append({k: unlua(v) for k, v in FIELD.findall(m.group(1))})
    return out


def scan(root=ROOT):
    """{test name: {asks, first, reloads, needs, file, setup, steps}}: what each kit test asks of the user, step by
    step (Tools/testscan.py). The totals are a full run's; the game adds up just the steps a run picks."""
    return testscan.scan(root)


def catalog_line(name, c):
    def part(asks, reloads, first, key=None):
        return "{ %sasks = %d, reloads = %d, first = %s }" % ("key = %s, " % lua_str(key) if key else "", asks,
                                                             reloads, lua_str(first))
    steps = c.get("steps")
    return '\t[%s] = { asks = %d, reloads = %d, first = %s, file = %s, setup = %s%s },\n' % (
        lua_str(name), c["asks"], c["reloads"], lua_str(c["first"]), lua_str(c["file"]),
        part(*(c.get("setup") or (0, 0, ""))),
        "" if steps is None else ", steps = { %s }" % ", ".join(
            part(s["asks"], s["reloads"], s["first"], s["key"]) for s in steps))


DONE_HEAD = "-- What an account of each client has finished (testqueue.py reads every account's saved file).\n"
DONE_LINE = re.compile(r'^\t(\w+) = \{(.*)\},$')
DONE_ID = re.compile(r'\["(q\w+)"\] = true')


def finished():
    """{client: ids run or dropped there}, from every account's saved CinematicDB.testQueueDone. (The user,
    2026-12-25: a second account offered 8 tests the main one had finished; each account saves its own marks.)"""
    out = {}
    for client, path in savedlogs.saved_files():
        try:
            with open(path, encoding="utf-8", errors="replace") as f:
                inside = False
                for line in f:
                    if inside:
                        m = DONE_ID.match(line)
                        if not m:
                            break
                        out.setdefault(client, set()).add(m.group(1))
                    elif line.startswith('["testQueueDone"] = {'):
                        inside = True
        except OSError:  # (the game rewriting it as it saves: the marks already in the list stay)
            continue
    return out


def read_done(path):
    """{client: ids} as the list has them now."""
    out, inside = {}, False
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            for line in f:
                m = inside and DONE_LINE.match(line)
                if m:
                    out[m.group(1)] = set(DONE_ID.findall(m.group(2)))
                inside = inside or line.startswith("ns.TestQueueDone")
    return out


def done_marks(path, entries):
    """The list's own marks and the saved files', for the entries still in it (an id is never used twice)."""
    ids, had, now = {e.get("id") for e in entries}, read_done(path), finished()
    marks = {c: (had.get(c, set()) | now.get(c, set())) & ids for c in set(had) | set(now)}
    return {c: found for c, found in marks.items() if found}


def done_text(marks):
    return DONE_HEAD + "ns.TestQueueDone = {\n" + "".join("\t%s = { %s },\n" % (
        c, ", ".join('["%s"] = true' % i for i in sorted(marks[c]))) for c in sorted(marks)) + "}\n"


def refresh_done(path):
    """The marks alone brought up to date (no rescan of the tests); True when they changed."""
    if not os.path.exists(path) or done_marks(path, read(path)) == read_done(path):
        return False
    with Lock(path):
        marks = done_marks(path, read(path))
        with open(path, encoding="utf-8") as f:
            text = f.read().split(DONE_HEAD)[0]
        tmp = path + ".tmp"
        with open(tmp, "w", encoding="utf-8", newline="\n") as f:
            f.write(text + done_text(marks))
        os.replace(tmp, path)
    return True


def saved_times():
    """When each saved file was last written: a wait refreshes the marks only when one changed."""
    out = {}
    for _, path in savedlogs.saved_files():
        try:
            out[path] = os.path.getmtime(path)
        except OSError:
            pass
    return out


def write(path, entries, catalog=None):
    catalog = scan() if catalog is None else catalog
    body = "".join("\t{ %s },\n" % ", ".join("%s = %s" % (k, lua_str(e.get(k, ""))) for k in FIELDS) for e in entries)
    cat = "".join(catalog_line(name, c) for name, c in sorted(catalog.items()))
    done = done_text(done_marks(path, entries))
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="\n") as f:
        f.write(HEAD + body + "}\n-- What each kit test asks of you (testqueue.py scans the tests' code).\n"
                "ns.TestQueueCatalog = {\n" + cat + "}\n" + done)
    os.replace(tmp, path)


class Lock:
    """A lock file beside the list: one writer at a time (a stale one, over 30 s old, is taken over)."""

    def __init__(self, path):
        self.path = path + ".lock"

    def __enter__(self):
        start = time.time()
        while True:
            try:
                os.close(os.open(self.path, os.O_CREAT | os.O_EXCL | os.O_WRONLY))
                return self
            except FileExistsError:
                try:
                    if time.time() - os.path.getmtime(self.path) > 30:
                        os.remove(self.path)
                        continue
                except OSError:
                    pass
                if time.time() - start > 20:
                    raise SystemExit("testqueue: the list is locked (%s); try again" % self.path)
                time.sleep(0.1)

    def __exit__(self, *_):
        try:
            os.remove(self.path)
        except OSError:
            pass


def old_tests(root=ROOT):
    """The older tests (Dev/TestKitWrap.lua's OLD list): queued too, the user clicks Done on each."""
    path = os.path.join(root, "Dev", "TestKitWrap.lua")
    if not os.path.exists(path):
        return set()
    return set(re.findall(r'\{\s*cmd\s*=\s*"([^"]+)"', open(path, encoding="utf-8", errors="ignore").read()))


def kit_tests():
    spec = importlib.util.spec_from_file_location("kit_names", os.path.join(ROOT, "Tools", "kit-names.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return {name for name, _ in mod.kit_names()} | old_tests()


def results():
    """{id: {client: (saved time, result line fields)}} from each client's saved file (its last line per id)."""
    out = {}
    for client, path in savedlogs.saved_files():
        # (The game deletes and rewrites its saved file as it saves: gone for a moment, a wait
        # crashed on it (FileNotFoundError, 2026-12-11, q acfa). Skipped this round: wait reads again.)
        try:
            saved = os.path.getmtime(path)
            tables = savedlogs.log_tables(path)
        except OSError:
            continue
        for line in tables.get("testQueueLog", []):
            m = RESULT.search(line)
            if m:
                out.setdefault(m.group(1), {})[client] = (saved, {
                    "test": m.group(2), "session": unlua(m.group(3)), "result": m.group(4), "log": m.group(5),
                    "line": line})
    return out


def requeue_command(entry):
    """The add command that queues this entry again (the session's Requeue button runs it)."""
    if not entry:
        return ""
    parts = ["python -I Tools/testqueue.py add", entry["test"]]
    if entry.get("args"):
        parts.append(entry["args"])
    parts.append("--session %s" % lua_str(entry.get("session", "")))
    for key in ("note", "needs", "client", "zone", "class"):
        if entry.get(key):
            parts.append("--%s %s" % (key, lua_str(entry[key])))
    # (The justification, 2026-12-10: a Requeue is the user's re-do, its answers the run's own.)
    add = next((r for r in testhistory.load(HISTORY) if r.get("kind") == "add" and r.get("id") == entry.get("id")), {})
    parts.append("--why user-redo --answers %s --changed %s" % (
        lua_str(add.get("answers") or entry.get("note") or "the same questions as the run before"),
        lua_str("nothing: the user's re-do of %s" % entry.get("id", "the last run"))))
    if add.get("ledger"):
        parts.append("--ledger %s" % lua_str(add["ledger"]))
    # (The user's re-do isn't refused for what the first add already gave a why for.)
    for key, flag in (("game_only", "--game-only"), ("no_tryout", "--no-tryout")):
        if add.get(key):
            parts.append("%s %s" % (flag, lua_str(add[key])))
    return " ".join(parts)


def issues():
    """{id: [(client, step, message)]}: what the user reported with Report issue, from each client's saved file."""
    out = {}
    for client, path in savedlogs.saved_files():
        for line in savedlogs.log_tables(path).get("testQueueLog", []):
            m = ISSUE.search(line)
            if m:
                out.setdefault(m.group(2), []).append((client, m.group(4), unlua(m.group(5))))
    return out


def needed(entry):
    """The clients an entry waits for: one of them (either), or each of them."""
    want = (entry or {}).get("client", "")
    if want == "both":
        return "all", CLIENTS
    if want in ONE_CLIENT:
        return "all", (want,)
    return "any", CLIENTS


def owed(entry, got):
    """The clients still owing this entry a result."""
    how, clients = needed(entry)
    have = [c for c in clients if c in got]
    if how == "any":
        return [] if have else list(clients)
    return [c for c in clients if c not in got]


def good(result):
    # (An older test's RAN: the user clicked Done; its FAIL lines counted.)
    return result.startswith(("DONE", "RAN")) and " fail=0 " in result


def client_from_needs(needs):
    """The client a --needs text names ("WoW Forever, out of a fight"), or "" for none or both.
    (2026-12-03: three Forever-only runs said so only in --needs, client either, and sat in the retail queue.)"""
    if re.search(r"\bclassic[ _]era\b", needs or "", re.I):
        return "classic_era"
    forever = re.search(r"\bforever\b", needs or "", re.I) is not None
    retail = re.search(r"\bretail\b", needs or "", re.I) is not None
    return "forever" if forever and not retail else "retail" if retail and not forever else ""


def pin_problem(test_needs, zone, cls, why=""):
    """Why a --zone/--class pin is refused, or "" when fine. A pin holds the run back everywhere else, so it must be
    the test's own need (its code's needs names the zone or class) or come with --pin-why. (2026-12-03: simcalturn
    counts its own 20+ plates, yet a session pinned it to Stormwind City and mage; the user: "this test requiring
    stormwind is bad". A run that checks its own state needs no place, test-queue memory.)"""
    if why.strip():
        return ""
    words = (test_needs or "").lower()
    bad = [(flag, value) for flag, value in (("--zone", zone), ("--class", cls))
           if value and value.lower() not in words]
    if not bad:
        return ""
    return ("%s: the test's own needs (%r) don't name it, so the run doesn't need it. Drop the pin (the test checks "
            "its own state), or say why with --pin-why \"...\"" % (", ".join("%s %r" % b for b in bad), test_needs))


GROUP_WORDS = re.compile(r"\b(party|raid|group)\b", re.I)


def group_problem(test_needs, needs, why=""):
    """Why a --needs naming a group is refused, or "" when fine. The queue can't see whether the player is grouped, so a
    group the run needs must be in the test's own needs (its Define's needs: shown on every run) and the step must wait
    for it (r:WaitFor), not skip. (2026-12-23, "Black bar with PRD": a --needs line asked for a party the test's code
    never named; run 9 started solo and its raid step skipped, run 10 was skipped by hand: 2 wasted runs.)"""
    if why.strip() or not GROUP_WORDS.search(needs or "") or GROUP_WORDS.search(test_needs or ""):
        return ""
    return ("--needs names a group (%r), but the test's own needs (%r) don't: add it to the test's Define needs and make "
            "the step r:WaitFor a group instead of skipping, or say why with --pin-why \"...\"" % (needs, test_needs))


HANDS_OFF_NEEDS = re.compile(r"\b(stand(ing)? still|in cine ?mode|cine ?mode on|out of (a )?(fight|combat)|hands off"
                             r"|anywhere|somewhere quiet|the mouse)\b|[,;.:()\s]|\b(and|then|be|keep|it|a|for|moment|while)\b", re.I)


def needs_problem(needs):
    """Why a --needs is refused, or "" when fine. Any --needs shows the run as Needs you, so one that says only what
    the queue or the test does anyway (stand still, CineMode on, out of a fight) is refused. (2026-12-03: passtimer's
    "stand still in CineMode, out of a fight" made a hands-off run Needs you; the user: "fix passtimer's needs too".)"""
    if not (needs or "").strip() or HANDS_OFF_NEEDS.sub("", needs).strip():
        return ""
    return ("%r is hands off: the queue waits out a fight and the test turns CineMode on itself, and any --needs makes "
            "the run Needs you. Drop --needs (put it in --note), or name what the player must do or where to be."
            % needs)


def session_problem(session):
    """Why a --session is refused, or "" when fine. It must be the session's sidebar title, word for word, so the
    in-game box names a session the user can find. (2026-12-03: the box said "rest-loops", a name the session made up;
    the sidebar said "Put Cinematic's polling loops to sleep at rest" and its handle was "rest-sleep"; the user: "the
    session names dont match to what the test shows".) A title has spaces; a made-up handle has none."""
    s = (session or "").strip()
    if s and re.search(r"\s", s):
        return ""
    return ("%r looks like a made-up handle, not the session's sidebar title. Pass the title word for word "
            "(look it up with the session tools: list_sessions / get_session), e.g. --session \"Finish the "
            "standing-still loops\"." % session)


def real_session_titles():
    """Titles of the sessions the Claude app has saved on disk that are not archived, or None when the folder is not
    found. 2026-12-18: the box said "Camera director event-driven refactor", the title of a session archived 9 days
    before (q007e); the user: "the session name is wrong ... fixed for future tests". Read only by `add`/`errors`."""
    base = os.path.join(os.environ.get("LOCALAPPDATA", ""), "Claude-Data")
    if not os.path.isdir(base):
        return None
    titles, seen = set(), False
    for root, _dirs, files in os.walk(base):
        if "claude-code-sessions" not in root:
            continue
        for name in files:
            if not (name.startswith("local_") and name.endswith(".json")):
                continue
            try:
                with open(os.path.join(root, name), "r", encoding="utf-8", errors="replace") as f:
                    d = json.load(f)
            except (OSError, ValueError):
                continue
            seen = True
            if isinstance(d, dict) and d.get("title") and not d.get("isArchived"):
                titles.add(d["title"])
    return titles if seen else None


def session_title_problem(session, titles):
    """Why a well-formed --session is still refused: no session has that title. "" when fine or titles unknown."""
    if titles is None or (session or "").strip() in titles:
        return ""
    return ("%r is not the title of an open (not archived) session. Use this session's own title "
            "from get_session \"self\", word for word." % session)


# Steps no session may queue on its own: (test, step key). 2026-12-03, perf reststill (~90 s hands off, every loop
# old and new, in CineMode and out) ran 5 times that day, once only to read the Copy chat button's row; the user:
# "i dont like tests using it. it wastes a lot of time". A focused check of a few seconds in the change's own step.
BLOCKED_STEPS = {("perf", "reststill")}


def blocked_problem(test, words, steps, user_asked=""):
    """Why a run is refused for a blocked step, or "" when fine. words: the run's words after step_words (a key, or
    its number); "full" runs every step, so it counts too. --user-asked (the user's own words) lets it through."""
    if (user_asked or "").strip():
        return ""
    keys = [s.get("key") for s in steps]
    for t, key in sorted(BLOCKED_STEPS):
        if t != test or key not in keys:
            continue
        number = str(keys.index(key) + 1)
        if key in words or number in words or "full" in words:
            return ("%s %s is blocked: the user doesn't want it queued (~90 s, it wastes their time). Put a short "
                    "focused check in the change's own step. Only if the user asks for it in chat: --user-asked "
                    "\"<their words>\"." % (test, key))
    return ""


PROTECTED_CALLS = ("TargetUnit", "ClearTarget", "FocusUnit", "AssistUnit", "TargetLastTarget", "CastSpellByName",
                   "UseAction", "UseItemByName", "SendChatMessage")


def protected_calls(text):
    """(line number, call) of a protected game call in a kit test's text, outside an r:Click and not marked
    '-- protected-ok'. The game takes these only from a player's click, never from a step's timer: run q878c
    (2026-12-15, namereshow) called TargetUnit from a step, 19 blocked, nothing targeted, a wasted run."""
    found = []
    for number, line in enumerate(text.split("\n"), 1):
        code = line.split("--", 1)[0]
        if "r:Click" in code or "protected-ok" in line:
            continue
        for name in PROTECTED_CALLS:
            if re.search(r"(?<![\w.:])(?:_G\.)?%s\s*\(" % name, code) or re.search(r"pcall\(\s*_G\.%s\b" % name, code):
                found.append((number, name))
    return found


def protected_problem(test, root=ROOT):
    """Why a kit test is refused for a protected call in its steps, or "" when fine."""
    dev = os.path.join(root, "Dev")
    if not os.path.isdir(dev):
        return ""
    for fname in sorted(os.listdir(dev)):
        if not fname.endswith("Test.lua"):
            continue
        text = open(os.path.join(dev, fname), encoding="utf-8", errors="ignore").read()
        if not re.search(r'\bname\s*=\s*"%s"' % re.escape(test), text) or "TestKit.Define" not in text:
            continue
        found = protected_calls(text)
        if found:
            return ("%s calls %s: the game takes it only from a player's click, so a step's timer is FORBIDDEN "
                    "(run q878c wasted a run on it). Use r:Click, ask the user to do it, or mark the line "
                    "'-- protected-ok'." % (fname, ", ".join("%s (line %d)" % (n, l) for l, n in found[:4])))
    return ""


def known_error_problem(test, root=ROOT, entries=None):
    """Why a kit test is refused for doing what a traced error says never to do (Tools/errors/known.lua), or "".
    The commit check says it too, but a test runs before its commit: q8ab2 (2026-12-26, themestwo) opened the
    character window from a step and brought a fixed error back."""
    import importlib.util
    dev, where = os.path.join(root, "Dev"), os.path.join(ROOT, "Tools", "errors", "errors.py")
    if not os.path.isdir(dev) or not os.path.exists(where):
        return ""
    files = []
    for fname in sorted(os.listdir(dev)):
        if fname.endswith("Test.lua"):
            text = open(os.path.join(dev, fname), encoding="utf-8", errors="ignore").read()
            if re.search(r'\bname\s*=\s*"%s"' % re.escape(test), text) and "TestKit.Define" in text:
                files.append("Dev/" + fname)
    if not files:
        return ""
    spec = importlib.util.spec_from_file_location("cine_errors", where)
    errors = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(errors)
    hits = errors.check(root, entries, files)
    return "; ".join("%s:%d: %s (known error %s)" % (rel, n, e["dont"], e["id"]) for rel, n, e, _ in hits[:3])


WOW = os.environ.get("CINE_WOW", r"C:\Program Files (x86)\World of Warcraft")
CLIENT_DIR = {"forever": "_forever_", "retail": "_retail_", "classic_era": "_classic_era_"}


def declared_addons(test, root=ROOT):
    """The addons a kit test lists in its Define (addons = { "A", "B" } or addons = NAME with a local NAME = { ... }
    above it), or []. Read from the test's file, no game needed."""
    dev = os.path.join(root, "Dev")
    if not os.path.isdir(dev):
        return []
    for fname in sorted(os.listdir(dev)):
        if not fname.endswith("Test.lua"):
            continue
        text = open(os.path.join(dev, fname), encoding="utf-8", errors="ignore").read()
        if not re.search(r'\bname\s*=\s*"%s"' % re.escape(test), text) or "TestKit.Define" not in text:
            continue
        at = re.search(r'\bname\s*=\s*"%s"' % re.escape(test), text).start()
        begin = text.rfind("TestKit.Define", 0, at)
        end = text.find("TestKit.Define", at)
        block = text[begin:end if end > 0 else len(text)]
        m = re.search(r"^\s*addons\s*=\s*(\{[^}]*\}|\w+)\s*,", block, re.M)
        if not m:
            return []
        body = m.group(1)
        if not body.startswith("{"):
            d = re.search(r"\blocal\s+%s\s*=\s*(\{[^}]*\})" % re.escape(body), text)
            body = d.group(1) if d else ""
        return re.findall(r'"([^"]+)"', body)
    return []


def addons_enable_off(test, root=ROOT):
    """True when the test's Define says addonsEnable = false (the kit then never turns its addons on)."""
    dev = os.path.join(root, "Dev")
    for fname in sorted(os.listdir(dev)) if os.path.isdir(dev) else []:
        if not fname.endswith("Test.lua"):
            continue
        text = open(os.path.join(dev, fname), encoding="utf-8", errors="ignore").read()
        m = re.search(r'\bname\s*=\s*"%s"' % re.escape(test), text)
        if m and "TestKit.Define" in text:
            end = text.find("TestKit.Define", m.start())
            return re.search(r"\baddonsEnable\s*=\s*false\b", text[text.rfind("TestKit.Define", 0, m.start()):
                                                                   end if end > 0 else len(text)]) is not None
    return False


def addons_problem(test, client, wow=None, root=ROOT):
    """Why a run is refused for addons its test needs (Define's addons = { ... }) that the client can't have loaded,
    or "". On disk: the addon's folder under Interface/AddOns; a not installed one is refused. One disabled in the
    newest character's WTF/Account/*/*/*/AddOns.txt is the kit's to turn on (a Reload, off again at the end), so
    it is refused only for a test that says addonsEnable = false. (2026-12-16, q2776 minimapareas: three addons off in that list, three FAILs and four
    steps that could not answer.) Which character logs in isn't known here: the newest AddOns.txt is taken."""
    need = declared_addons(test, root)
    base = os.path.join(wow or WOW, CLIENT_DIR.get(client or "forever", "_forever_"))
    if not need or not os.path.isdir(base):
        return ""
    bad = [n for n in need if not os.path.isdir(os.path.join(base, "Interface", "AddOns", n))]
    lists = []
    wtf = os.path.join(base, "WTF", "Account")
    if os.path.isdir(wtf):
        for acct in os.listdir(wtf):
            for dirpath, _, files in os.walk(os.path.join(wtf, acct)):
                if "AddOns.txt" in files and dirpath.count(os.sep) - wtf.count(os.sep) <= 4:
                    lists.append(os.path.join(dirpath, "AddOns.txt"))
    off, who = [], ""
    if lists:
        newest = max(lists, key=os.path.getmtime)
        who = os.path.basename(os.path.dirname(newest))
        text = open(newest, encoding="utf-8", errors="ignore").read()
        if addons_enable_off(test, root):
            off = [n for n in need if n not in bad and re.search(r"^%s:\s*disabled\s*$" % re.escape(n), text, re.M)]
    if not bad and not off:
        return ""
    parts = []
    if bad:
        parts.append("not installed: " + ", ".join(bad))
    if off:
        parts.append("%s not enabled for %s" % (", ".join(off), who))
    return ("the test needs addons (its Define's addons) the client doesn't have: %s. The player installs or enables them for "
            "that character (AddOns button at the character screen, tick them), then /reload (this test never turns "
            "them on itself); or say why not with --no-addons-check \"...\"."
            % "; ".join(parts))


def solo_problem(words, steps, no_solo="", test=None, ahead=0):
    """Why a run is refused for leaving out its test's solo step, or "" when fine. A test with a step keyed "solo"
    (its addon loaded alone with Cinematic, a Reload) run as picked steps without it starts in whatever addon list
    the last run left: 2026-12-09, "flareui tracker" ran with only CinematicDev loaded and skipped, a wasted run.
    No words, "full" or "steps" run every step, solo too. --no-solo "<why>" lets it through, unless other runs not
    run yet wait ahead of it (ahead: how many): they change the addon list first (2026-12-10, q9584 queued
    --no-solo "FlareUI already alone" behind an Interface Style run, which changed the list: 2 SKIPs)."""
    # (addonkit's words are addon names, its solo stage its own: 2026-12-10 "addonkit FlareUI" was refused.)
    if test in NAMES_TAKEN:
        return ""
    keys = [s.get("key") for s in steps]
    if "solo" not in keys or not words or "full" in words or "steps" in words:
        return ""
    number = str(keys.index("solo") + 1)
    if "solo" in words or number in words:
        return ""
    after = [k for k in ("back", "done") if k in keys and k not in words and str(keys.index(k) + 1) not in words]
    queue_it = "Queue \"solo %s%s\"" % (" ".join(words), (" " + " ".join(after)) if after else "")
    if (no_solo or "").strip():
        if ahead:
            return ("--no-solo can't hold with %d run(s) not run yet ahead of it in the queue: they can change the "
                    "addon list first. %s." % (ahead, queue_it))
        return ""
    return ("its solo step (the addon loaded alone with Cinematic, a Reload) is left out, so the run takes whatever "
            "addons are loaded then. %s, or say why not with --no-solo \"...\"." % queue_it)


WHOLE_RERUN_WHYS = ("test-bug", "setup", "missed-state", "new-question", "confirm")
WHOLE_RERUN_STEPS = 12


def whole_problem(words, steps, why="", whole_why=""):
    """Why a re-run of a long test with no steps named is refused, or "" when fine. A re-run answers a question about
    one change; the whole test re-runs every step, and the failures of unrelated ones cost the reading and the user's
    time (2026-12-22, q998c rangehint: all 25 default steps queued to see what one 0.25 s wait broke; 11 FAILs in
    style-page and click steps, two skipped by the user: "we dont need to retest everything"). Run 1 (no why), a
    next-build or user-redo run, picked steps, or --whole-why "<why every step is needed>" go through."""
    if why not in WHOLE_RERUN_WHYS or len(steps) <= WHOLE_RERUN_STEPS or (whole_why or "").strip():
        return ""
    if words and "full" not in words and "steps" not in words:
        return ""
    return ("a re-run (%s) of %s's %d steps names none: queue just the steps the change touches, e.g. \"%s ...\" "
            "(grep the test file for what it uses), or say why all are needed with --whole-why \"...\"." % (
                why, "this test", len(steps), steps[0].get("key") if steps else "step"))


def order_problem(steps, words):
    """Why a run is refused for naming steps in another order than the test file lists them, or "" when fine. The
    game runs the picked steps in the FILE's order, not the order queued: 2026-12-16, q3a98 queued "backsetup hearth
    partial", partial ran first and wrote 0 live (one-way), voiding hearth, a wasted run."""
    keys = [s.get("key") for s in steps]
    at = []
    for w in words:
        i = keys.index(w) if w in keys else (int(w) - 1 if w.isdigit() and 0 < int(w) <= len(keys) else None)
        if i is not None:
            at.append((i, keys[i]))
    if [i for i, _ in at] == sorted(i for i, _ in at):
        return ""
    return ("the game runs steps in the test file's order, not the order given: queue \"%s\" (a step that ends in a "
            "one-way write goes last in the file, or gets its own run)." % " ".join(k for _, k in sorted(at)))


def runs_ahead(entries, client, done):
    """How many entries of the queue not run yet (no result saved under their id: done) the game would run before
    a new one for this client: one for any client, or for the same one."""
    def fits(c):
        return c in ("", "either", "both") or client in ("", "either", "both") or c == client
    return sum(1 for e in entries if e.get("id") not in done and fits(e.get("client", "")))


def tidy(entries):
    """Each entry's client from its --needs when it named none; an older, not yet run entry of the same session,
    test, args and client is replaced by the newest (2026-12-03: four "simcalfight" of one session waited in the
    retail queue, each superseding the last). Returns (entries, {replaced id: replacing id})."""
    for e in entries:
        if e.get("client", "") in ("", "either"):
            e["client"] = client_from_needs(e.get("needs", ""))
    newest, replaced = {}, {}
    for e in entries:
        key = (e.get("session", ""), e.get("test", ""), e.get("args", ""), e.get("client", ""))
        if key in newest:
            replaced[newest[key]["id"]] = e["id"]
        newest[key] = e
    keep = [e for e in entries if e.get("id") not in replaced]
    return keep, replaced


# Kit tests whose words are names, not steps (their Define's mergeArgs: the queue runs them as one): every word
# queued as given. "addonkit OneMoreQuest" was refused as "not a step", 2026-12-07, though /addon-support queues it so.
NAMES_TAKEN = {"addonkit"}


def step_words(steps, words, test=None):
    """A run's words for a stepped test: (words to queue, the first word that's no step, or None).
    A key written out whole and unique is kept as the key: the game picks a step by its key, and a number moves
    when a session adds a step before it (2026-12-03: run q7d17 queued "tickpace" as 18, a step was added, the
    game ran "turn"). A loop-made key ("row" .. i: the scan sees "row") or one used twice: its number, as before."""
    if test in NAMES_TAKEN:
        return list(words), None
    keys = [s.get("key") for s in steps]
    out = []
    for word in words:
        if steps and word in keys:
            i = keys.index(word)
            # (A key with a space goes as its number: the game splits the run's words at spaces, and qe018's
            # "service row" became "service" and "row", no step, so only step 1 ran, 2026-12-11.)
            exact = steps[i].get("exact") and keys.count(word) == 1 and " " not in word
            out.append(word if exact else str(i + 1))
        # (A key=value word is the test's own, read by it: screenfx's ids=, at=, speed=.)
        elif steps and not (word.isdigit() or word in ("full", "steps") or "=" in word):
            return out, word
        else:
            out.append(word)
    return out, None


def number_problem(steps, words, test=None):
    """Why a run is refused for naming a step by its number when it has a key, or "" when fine. A number is the
    list's position at this moment: 2026-12-16, q87c5 ("questarea 12" meant "order", but a step added before it
    made 12 "cleared"): a whole run spent on a step already seen. A step with a space or a repeated key (a loop's
    "row" .. i) has no key to type, so its number goes through."""
    if test in NAMES_TAKEN:
        return ""
    keys = [s.get("key") for s in steps]
    for word in words:
        if word.isdigit() and 1 <= int(word) <= len(keys):
            key = keys[int(word) - 1]
            if key and " " not in key and keys.count(key) == 1:
                return ("step %s is %r today: queue the key, not the number (a number moves when a step is added "
                        "before it, q87c5 ran the wrong step): %s %s" % (word, key, test, key))
    return ""


def add(path, test, args, session, note, known=None, needs="", catalog=None, client="", zone="", cls=""):
    known = kit_tests() if known is None else known
    if test not in known:
        raise SystemExit("testqueue: %r is neither a kit test (ns.TestKit.Define in Dev/*.lua) nor an older one "
                         "(Dev/TestKitWrap.lua's OLD list)" % test)
    with Lock(path):
        entries = read(path)
        # (Never an id used before, 2026-12-10: random ids came back, q3814 for two sessions and q1a4c twice in one,
        # and a wait read the old run's result. The history holds every id ever queued.)
        ids = {e.get("id") for e in entries} | {r.get("id") for r in testhistory.load(HISTORY)}
        while True:
            new = "q%04x" % random.randrange(0x10000)
            if new not in ids:
                break
        entries.append({"id": new, "test": test, "args": args, "session": session, "note": note, "needs": needs,
                        "client": client,
                        "added": time.strftime("%Y-%m-%d %H:%M"), "zone": zone, "class": cls.upper()})
        entries, replaced = tidy(entries)
        write(path, entries, catalog)
    for old in sorted(replaced):
        print("replaced %s (same session, test and steps, not run yet) with %s" % (old, replaced[old]))
    return new, len(entries)


def syntax_problem():
    """A changed .lua file in the checkout that doesn't parse (luacheck's E0 codes): the game would stop loading the
    addon at that file, and every test fails at login. q3370 (2026-12-11) ran on another session's half-saved
    Options.lua: 0/3, a wasted run. Only the changed files, so it takes a second or two; None if luacheck or git
    isn't there."""
    import shutil
    import subprocess
    exe = shutil.which("luacheck") or os.path.join(os.path.expanduser("~"), "bin", "luacheck.exe")
    if not os.path.exists(exe):
        return None
    try:
        out = subprocess.run(["git", "diff", "--name-only", "HEAD", "--", "*.lua"], cwd=ROOT, capture_output=True,
                             text=True, timeout=30).stdout.split()
        files = [f for f in out if os.path.exists(os.path.join(ROOT, f))]
        if not files:
            return None
        res = subprocess.run([exe, "--codes", "--no-color"] + files, cwd=ROOT, capture_output=True, text=True,
                             timeout=120).stdout
    except (OSError, subprocess.SubprocessError):
        return None
    broken = [line.strip() for line in res.splitlines() if re.search(r"\(E0\d\d\)", line)]
    if broken:
        return ("a changed file doesn't parse (another session saving it halfway?): " + "; ".join(broken[:3]) +
                ". Wait for it, then queue again.")
    return None


def run_keys(steps, words):
    """The step keys a run's words pick ([] for all)."""
    keys = [s.get("key") for s in steps]
    return [w if w in keys else keys[int(w) - 1] for w in words if w in keys or w.isdigit() and 0 < int(w) <= len(keys)]


def tryout(test, steps, words, client="", game_only="", left_out="", play=rehearse.play, show=print):
    """The chosen steps played offline on a copy of the player's settings (Tools/rehearse.py): (why the run is refused
    or "", {client, sorted, note} to keep for its result, or None when it wasn't judged). (2026-12-28: 212 of 1166 runs
    in ten days went to a bug in the test; /test asked for this by hand and nothing checked that it was done.)"""
    if test in NAMES_TAKEN:  # (addonkit: other addons' frames)
        return "", None
    if left_out.strip():
        if len(left_out.split()) < 3:
            return "--no-tryout: say why in a few words", None
        show("tryout: left out (%s)" % left_out)
        return "", None
    client = client if client in rehearse.FOLDERS else "forever" if client in ("", "either", "both") else client
    waived, bad = rehearse.waivers(game_only, [s.get("key") for s in steps])
    if bad:
        return bad, None
    began = time.time()
    found, why = play(test, words, client)
    s = rehearse.judge(test, found, rehearse.load_limits(), waived)
    for line in rehearse.say(test, s, why, time.time() - began):
        show(line)
    if why:
        return "", None
    note = "%d passed, %d failed, %d for the game" % (s["passed"], len(s["bad"]),
                                                     len(s["waits"]) + len(s["waived"]) + len(s["limits"]) + len(s["standin"]))
    return rehearse.problem(s), {"client": client, "sorted": s, "note": note}


def rules_note(test, steps, words, client="", show=print):
    """Prints the engine rules about the game calls a run's steps make (Tools/knownrules.py). Never stops the add."""
    try:
        for line in knownrules.lines(test, run_keys(steps, words), client if client in rehearse.FOLDERS else "forever"):
            show(line)
    except Exception as exc:  # (a help, not a gate)
        show("testqueue: the known rules weren't looked up (%s)" % exc)


def run_learned(qid, client, log_key, show=print):
    """A result's game log against its offline tryout: what the tryout can't judge is learned (rehearse.learn)."""
    for c, path in savedlogs.saved_files():
        if c == client:
            lines = savedlogs.log_tables(path).get(log_key, [])
            if lines:
                for line in rehearse.learn(qid, lines):
                    show(line)
                return


def remove(path, ids=(), session=None, catalog=None):
    with Lock(path):
        entries = read(path)
        keep = [e for e in entries if e.get("id") not in ids and not (session and e.get("session") == session)]
        write(path, keep, catalog)
    return len(entries) - len(keep)


STEPS_LINE = re.compile(r"start: /cine debug (\S+)[^,]*, [\d-]+, (\d+) of (\d+) step")


def stale_note(lines, steps_on_disk):
    """A line when the run's start line counts fewer steps than the test file has now: the game ran the code of an
    older /reload (q949f and qd71c, 2026-12-23, ran a test with 1 step while the file had 2: two wasted runs). None
    when it matches. lines: the run's copied log; steps_on_disk: {test name: step count, or (fewest, most)
    where some clients leave steps out: qab18's retail-only step read as STALE on Forever} from scan()."""
    for line in lines:
        m = STEPS_LINE.search(line)
        if m:
            name, total = m.group(1), int(m.group(3))
            now = steps_on_disk.get(name)
            low, now = now if isinstance(now, tuple) else (now, now)
            # (More than the file spells out: steps made in a loop, which scan() can't count. qada1, 2026-12-25.)
            if now is not None and total < low:
                return ("STALE: the run loaded %s with %d step(s) but the file has %d now: it ran the code of an older "
                        "/reload. Not a result for the change: /reload, then Run all, and queue again (--why setup)"
                        % (name, total, now))
            return None
    return None


def run_stale(qid, client, log_key):
    """Prints stale_note for a result's copied log."""
    for c, path in savedlogs.saved_files():
        if c == client:
            lines = savedlogs.log_tables(path).get(log_key, [])
            counts = {n: (sum(not s.get("maybe") for s in c["steps"]), len(c["steps"])) for n, c in scan().items()
                      if c.get("steps") is not None}
            note = stale_note(lines, counts)
            if note:
                print(note)
            return 1 if note else 0
    return 0


CRASH_WITHIN = 60  # (seconds from the save to the crash report)


def crash_reports(saved_path, saved, folder=None):
    """The game's crash reports written as, or just after, it saved this file. The saved file is written before the
    UI is torn down, so a run can pass, save, and crash the game in the same /reload (2026-12-25, qd627: two crashes,
    and no session heard of them)."""
    if folder is None:  # (<client>/WTF/Account/<name>/SavedVariables/<file>)
        folder = saved_path
        for _ in range(5):
            folder = os.path.dirname(folder)
        folder = os.path.join(folder, "Errors")
    out = []
    try:
        for name in sorted(os.listdir(folder)):
            if "_Crash_" in name and name.endswith(".txt"):
                full = os.path.join(folder, name)
                if -2 <= os.path.getmtime(full) - saved <= CRASH_WITHIN:
                    out.append(full)
    except OSError:
        pass
    return out


def run_crashes(path):
    """Prints the crash reports of a result's /reload; returns how many."""
    try:
        saved = os.path.getmtime(path)
    except OSError:
        return 0
    # (The report comes up to a second or so after the save: give it time.)
    time.sleep(max(0, min(5, saved + 5 - time.time())))
    found = crash_reports(path, saved)
    for full in found:
        print("GAME CRASH at the /reload after this run: %s\n  any test since the /reload before can be the cause;"
              " python -I Tools/errors/errors.py match <the report>" % full)
    return len(found)


def run_errors(qid, client, log_key):
    """Prints a result's errors (errorlog.py: the kit's inspected ones in its copied log, and the saved
    deverror / BLOCKED / ERROR lines since it started, matched to the known errors); returns how many kinds."""
    for c, path in savedlogs.saved_files():
        if c == client:
            tables = savedlogs.log_tables(path)
            crashes = run_crashes(path) if log_key in tables else 0
            return crashes + errorlog.report(tables.get(log_key, []), tables.get("log", []))
    return 0


# The queue-wide error sweep (the user, 2026-11-25: "i need the test kit to auto fix errors"). A test's own errors
# reach the session that queued it; a load error at a reload, or one between two tests, belonged to no test and
# so to no session: the same ones came back every reload. The sweep takes every saved deverror / BLOCKED / ERROR
# line from the reload the queue started on to the save, one per error, matched to Tools/errors/known.lua, and
# claims each one that isn't accepted for one session (the first whose wait or `errors` sees it), so it's fixed
# once, at its root, without asking.
CLAIMS = os.path.join(ROOT, "Dev", "TestQueueErrorClaims.json")
CLAIM_DAYS = 1  # (a claim older than this, its error still coming: up for grabs again)
CLOCK = re.compile(r"^(\d\d):(\d\d):(\d\d)")
QSTART = re.compile(r"^\d{4}-\d\d-\d\d (\d\d):(\d\d):(\d\d) queue start")
NOTE = re.compile(r"^[\d:.]+ (deverror: |BLOCKED|ERROR: )")


def _clock(m):
    return int(m.group(1)) * 3600 + int(m.group(2)) * 60 + int(m.group(3))


def error_sig(line):
    """One error's name: its first line without the time, the kind word, the [in ...] stamp or the path's start."""
    head = line.split("\n", 1)[0]
    head = re.sub(r"^[\d:.]+ ", "", head)
    head = re.sub(r"^(deverror: |ERROR: )", "", head)
    head = re.sub(r"^(caught|warning|error|blocked|BLOCKED):? ", "", head)
    head = re.sub(r" \[(in|after) [^\]]*\]$", "", head)
    head = re.sub(r"(\.\.\.|\S*?)(ter)?face/AddOns/", "AddOns/", head)
    return head.strip()


def queue_errors(game, queue_log):
    """{sig: {"count", "line" (the fullest one, with its stack), "first" (its time)}}: every saved error from the
    session the last queue started in (its reload's load errors too) to the end of the log."""
    starts = [QSTART.match(l) for l in queue_log]
    starts = [m for m in starts if m]
    if not starts:
        return {}
    at = _clock(starts[-1])
    sessions = [i for i, l in enumerate(game) if "session: ----" in l]
    begin = None
    for i in reversed(sessions):  # (from the end: the log runs back over older days)
        c = CLOCK.match(game[i])
        if c and _clock(c) <= at:
            begin = i
            break
    if begin is None:
        return {}
    out = {}
    for line in game[begin:]:
        if not NOTE.search(line):
            continue
        sig = error_sig(line)
        e = out.setdefault(sig, {"count": 0, "line": line, "first": line[:8]})
        e["count"] += 1
        if len(line) > len(e["line"]):
            e["line"] = line
    return out


_known = None


def known_errors():
    """(Tools/errors/errors.py, its entries), or (None, why) when lupa or known.lua can't load."""
    global _known
    if _known is None:
        try:
            sys.path.insert(0, os.path.join(ROOT, "Tools", "errors"))
            import errors as mod
            _known = (mod, mod.load())
        except Exception as err:  # (lupa missing, known.lua broken: say so, carry on)
            _known = (None, str(err))
    return _known


def known_line(text):
    """KNOWN <id> [status] ... per entry it matches, or NEW."""
    mod, entries = known_errors()
    if mod is None:
        return "known errors not loaded (%s)" % entries
    hits = mod.find(text, entries)
    if not hits:
        return "NEW: no known entry; root first (/error), then an entry in Tools/errors/known.lua"
    return "; ".join("KNOWN %s [%s] %s: %s" % (e["id"], e["status"], {
        "accepted": "accepted, nothing to fix", "fixed": "REGRESSION: fixed before, back"}.get(e["status"], "open"),
        e["title"]) for e in hits)


def accepted(text):
    """True when every known entry it matches is accepted (nothing to fix)."""
    mod, entries = known_errors()
    if mod is None:
        return False
    hits = mod.find(text, entries)
    return bool(hits) and all(e["status"] == "accepted" for e in hits)


def read_claims(path=CLAIMS):
    import json
    try:
        with open(path, encoding="utf-8") as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def claim_errors(session, found, path=CLAIMS, now=None):
    """Claims each unclaimed (or long-stale) error in found for session; returns [(sig, entry, owner)]."""
    import json
    now = time.time() if now is None else now
    out = []
    with Lock(path):
        claims = read_claims(path)
        for sig, e in sorted(found.items(), key=lambda kv: kv[1]["first"]):
            if accepted(e["line"]):
                continue
            c = claims.get(sig)
            if not c or now - c.get("at", 0) > CLAIM_DAYS * 86400:
                c = claims[sig] = {"session": session, "at": now, "first": e["first"]}
            out.append((sig, e, c["session"]))
        with open(path, "w", encoding="utf-8") as f:
            json.dump(claims, f, indent=1, sort_keys=True)
    return out


def sweep(session, client=None, show=print, files=None, claims_path=CLAIMS):
    """Prints the queue run's errors, each FIX NOW (claimed for session) or whose; returns how many are this
    session's to fix."""
    mine, seen = 0, set()
    for c, path in (files if files is not None else savedlogs.saved_files()):
        if (client and c != client) or c in seen:
            continue
        seen.add(c)  # (the newest saved file of each client)
        tables = savedlogs.log_tables(path)
        found = queue_errors(tables.get("log", []), tables.get("testQueueLog", []))
        rows = claim_errors(session, found, claims_path)
        show("== queue errors (%s, the whole run: load errors at its reloads and between tests too): %d to fix" % (
            c, len(rows)))
        for sig, e, owner in rows:
            ours = owner == session
            mine += 1 if ours else 0
            stack = [s.strip() for s in e["line"].split("\n")[1:5] if s.strip()]
            show("  %s %s x%d, first %s\n    %s%s" % ("FIX NOW (yours):" if ours else "claimed by %s:" % owner, sig,
                                                   e["count"], e["first"], known_line(e["line"]),
                                                   "".join("\n      " + s for s in stack) if ours else ""))
    if mine:
        show("FIX NOW: %d error(s) are yours. Fix each at its root (/error's rules, a known.lua entry) without asking,"
             " whoever's feature it is; commit only your own lines (USER RULE 2026-11-25)" % mine)
    return mine


def wait(path, qid, timeout_min, keep, poll=5.0, found=results, catalog=None, reported=issues, errors_of=run_errors,
         swept=None):
    """Until every client the entry asked for (--client) saved a result; exit 0 when all are clean (no FAIL, stop,
    reported issue or error: every error gets listed in the reply, whoever's it is)."""
    entry = next((e for e in read(path) if e.get("id") == qid), None)
    if entry is None and qid not in found():
        raise SystemExit("testqueue: no %s in the queue" % qid)
    stop = time.time() + timeout_min * 60
    said, errs, seen = set(), 0, None
    while True:
        try:
            times = saved_times()
            if times != seen:
                refresh_done(path)
                seen = times
        except (Exception, SystemExit) as exc:  # (a locked list: tried again next round, the wait goes on)
            print("testqueue: finished marks not refreshed (%s)" % exc)
        got = found().get(qid, {})
        for client, (saved, r) in sorted(got.items()):
            if client not in said:
                said.add(client)
                print("%s %s, saved %s: %s" % (qid, client, time.strftime("%H:%M", time.localtime(saved)), r["result"]))
                errs += errors_of(qid, client, r["log"])
                print("log: python -I .claude/skills/test/read_log.py %s %s" % (r["log"][:-3], client))
                try:
                    # (An older /reload's code says nothing about this test's: not learned from.)
                    if not run_stale(qid, client, r["log"]):
                        run_learned(qid, client, r["log"])
                except Exception as exc:  # (a check on the wait: never stops it)
                    print("testqueue: stale check skipped (%s)" % exc)
        left = owed(entry, got)
        if got and not left:
            history_notes(qid, got, entry)
            told = reported().get(qid, [])
            for client, step, msg in told:
                print("ISSUE the user reported (%s, step %s): %s" % (client, step, msg))
            if not keep:
                remove(path, ids=(qid,), catalog=catalog)
            passed = all(good(r["result"]) for _, r in got.values()) and not told
            session = (entry or {}).get("session") or next(iter(got.values()))[1]["session"]
            for client in sorted(got):
                errs += (swept or sweep)(session, client)
            clean = passed and not errs
            if errs:
                print("ERRORS: %d kind(s) above; list each with its owner, get every one fixed" % errs)
            # (Errors alone don't requeue: the run itself was good, the errors get fixed.)
            if not passed and entry is not None:
                # (The session offers a Requeue button; the user, 2026-11-23: "sometimes i just mess it up".)
                print("requeue: %s" % requeue_command(entry))
            return 0 if clean else 1
        if not got and entry is not None and not any(e.get("id") == qid for e in read(path)):
            # (Replaced by a newer run of the same test, or removed: its wait ends instead of sitting 10 h.)
            print("testqueue: %s was taken off the queue before it ran (replaced or removed); nothing to wait for" % qid)
            return 3
        if time.time() > stop:
            print("testqueue: %s still owed by %s after %d min (the game saves on /reload; is it still queued?)" % (
                qid, " and ".join(left), timeout_min))
            return 2
        time.sleep(poll)


def history_notes(qid, got, entry, show=print):
    """Records the result in the history (Tools/testhistory.py) and prints what it says: a wasted run, the runs so
    far past the budget, a reevaluation due next."""
    recs = testhistory.load(HISTORY)
    new = testhistory.result_records(qid, got, entry, recs)
    if new:
        testhistory.append(HISTORY, new, Lock)
        recs += new
    session = (entry or {}).get("session") or next(iter(got.values()))[1].get("session", "")
    for line in testhistory.wait_notes(testhistory.runs_of(recs, session), qid):
        show(line)


def add_problem(session, why, answers, changed, ledger, queued, show=print, history=None):
    """The justification and reevaluation check of an add: (problem or "", the run number, the add record's
    extra fields). Prints the runs so far when a reevaluation is due."""
    recs = testhistory.load(history or HISTORY)
    runs = testhistory.runs_of(recs, session, queued)
    n = len(runs) + 1
    why = why or ("first" if n == 1 else "")
    problem = testhistory.justify_problem(n, why, answers, changed)
    if problem:
        return problem, n, {}
    ledger = ledger or next((a.get("ledger") for _, a, _ in reversed(runs) if (a or {}).get("ledger")), "")
    reeval = testhistory.reeval_due(n) and why != "user-redo"
    if reeval:
        problem = testhistory.reeval_problem(ledger, n)
        if problem:
            show("this is the session's run %d: time to reevaluate before it (not a stop: write it, then add again)."
                 % n)
            show("the runs so far:")
            for line in testhistory.summary(runs):
                show(line)
            show("put this in the ledger, filled in:\n" + testhistory.REEVAL_TEMPLATE.format(n=n))
            return problem, n, {}
    code = testhistory.fingerprint()
    last = next((a for _, a, _ in reversed(runs) if a and a.get("code")), None)
    if last and last["code"] == code and why not in ("user-redo", "setup", "confirm"):
        show("warning: not a byte of the addon's code changed since run %s (%s); unless the game's state is what "
             "changed, it will show the same thing." % (last["id"], last.get("at", "")))
    return "", n, {"why": why, "answers": answers, "changed": changed, "ledger": ledger, "code": code,
                   "reeval": reeval}


def show(path, client=None):
    entries, done, told = read(path), results(), issues()
    if client:
        entries = [e for e in entries if client in owed(e, done.get(e["id"], {}))
                   and e.get("client", "") in ("", "both", client)]
    if not entries:
        print("testqueue: nothing queued" + (" that %s still owes" % client if client else ""))
    for e in entries:
        got = done.get(e["id"], {})
        parts = ["%s: %s" % (c, got[c][1]["result"].split(" (")[0]) for c in sorted(got)]
        left = owed(e, got)
        if needed(e)[0] == "any" and left:
            parts.append("waiting (either client)")
        else:
            parts += ["%s: waiting" % c for c in left]
        print("%-6s %-16s %-10s %-8s %-24s %s  %s" % (e["id"], e["test"], e.get("args", ""), e.get("client", "") or "either",
                                                     e.get("session", ""), e.get("added", ""), " | ".join(parts)))
        for c, step, msg in told.get(e["id"], []):
            print("       ISSUE (%s, step %s): %s" % (c, step, msg))


def selftest():
    fails = 0
    global sweep, HISTORY  # (wait's own checks never claim the real saved errors, nor write the real history)
    real_sweep, sweep = sweep, (lambda *a, **k: 0)
    real_history = HISTORY
    with tempfile.TemporaryDirectory() as tmp:
        HISTORY = os.path.join(tmp, "history.jsonl")
        try:
            return _selftest(fails, real_sweep)
        finally:
            sweep, HISTORY = real_sweep, real_history


def _selftest(fails, sweep):

    def check(name, ok, detail=""):
        nonlocal fails
        fails += 0 if ok else 1
        print("%s %s%s" % ("PASS" if ok else "FAIL", name, (" (%s)" % (detail,)) if detail else ""))

    # (A saved file gone as it's read, the game rewriting it: skipped, no crash. A wait died on
    # FileNotFoundError, 2026-12-11.)
    real_files = savedlogs.saved_files
    with tempfile.TemporaryDirectory() as gone_dir:
        savedlogs.saved_files = lambda: [("forever", os.path.join(gone_dir, "CinematicDev.lua"))]
        try:
            got, err = results(), ""
        except OSError as e:
            got, err = None, repr(e)
        finally:
            savedlogs.saved_files = real_files
    check("a saved file gone mid-read is skipped, not a crash", got == {}, err)

    known = {"kitcheck", "hoverplate"}
    with tempfile.TemporaryDirectory() as tmp:
        dev = os.path.join(tmp, "Dev")
        os.makedirs(dev)
        with open(os.path.join(dev, "AskTest.lua"), "w", encoding="utf-8") as f:
            f.write('-- r:WaitFor("in a comment")\nlocal function Ask(r) r:WaitFor("Hit any mob once", { events = {} }) end\n'
                    'ns.TestKit.Define({ name = "asktest", key = "askTest", needs = "be near a mob",\n'
                    '  steps = { { key = "a", run = function(r) Ask(r); r:WaitFor(nil, { check = f }); tile:Click()\n'
                    '    r:WaitFor("Reload", { buttons = { { kind = "reload" } } }) end } } })\n')
        with open(os.path.join(dev, "QuietTest.lua"), "w", encoding="utf-8") as f:
            f.write('ns.TestKit.Define({ name = "quiettest", key = "quietTest",\n'
                    '  steps = { { key = "a", run = function(r) r:WaitFor(nil, { check = f }); r:Shot("x") end } } })\n')
        # (Per step, 2026-11-25: a run of the hands-off steps isn't "Needs you" for one step that asks.)
        with open(os.path.join(dev, "MixedTest.lua"), "w", encoding="utf-8") as f:
            f.write('local steps = { { key = "look", run = function(r) r:Shot("a") end } }\n'
                    'local function Wait(r) r:WaitFor("Waiting for it to load", { handsOff = true, check = f }) end\n'
                    'for i = 1, 2 do steps[#steps + 1] = { key = "row" .. i, run = function(r) Wait(r)\n'
                    '  r:WaitFor("The test does it: hands off", { check = f }) end } end\n'
                    'steps[#steps + 1] = { key = "hit", say = "Hit a mob \\"once\\" -- not a comment", run = function(r) end }\n'
                    'steps[#steps + 1] = { key = "auto", say = "Watch it fade", handsOff = true, seconds = 5, run = function(r) end }\n'
                    'steps[#steps + 1] = { key = "then", run = function(r)\n'
                    '  r:WaitFor("TARGET a friendly PLAYER. Then HANDS OFF.", { handsOff = true, check = f }) end }\n'
                    'ns.TestKit.Define({ name = "mixedtest", key = "mixedTest", setup = function(r)\n'
                    '  r:Prompt("Stand still") end, steps = steps })\n')
        cat = scan(tmp)
        ask, quiet, mixed = cat.get("asktest", {}), cat.get("quiettest", {}), cat.get("mixedtest", {})
        check("scan: helper prompt counted; comment, frame:Click() and the Reload box (a reload) not",
              ask.get("asks") == 1 and ask.get("reloads") == 1 and ask.get("first") == "Hit any mob once", ask)
        check("scan: the test's needs", ask.get("needs") == "be near a mob", ask)
        check("scan: a wait on the game only is hands off", quiet.get("asks") == 0 and quiet.get("reloads") == 0, quiet)
        steps = mixed.get("steps") or []
        check("scan: steps from a built list, in order, by key",
              [s["key"] for s in steps] == ["look", "row", "hit", "auto", "then"], steps)
        check("scan: handsOff = true and \"hands off\" words aren't asks; a say is; \"TARGET ... Then HANDS OFF\" is",
              [s["asks"] for s in steps] == [0, 0, 1, 0, 1] and steps[2]["first"] == 'Hit a mob "once" -- not a comment',
              steps)
        check("scan: the setup on its own", mixed.get("setup") == (1, 0, "Stand still"), mixed.get("setup"))
        words, bad = step_words(steps, ["hit", "row", "2", "full"])
        check("a step's key kept as its key (a number moves); a loop-made key as its number; numbers as given",
              words == ["hit", "2", "2", "full"] and bad is None, (words, bad))
        check("a word that's no step: refused", step_words(steps, ["nosuch"])[1] == "nosuch")
        check("a bare number for a keyed step: refused, the key named (q87c5, 2026-12-16); the key, a space key, "
              "a number past the list, full and key=value: through",
              "'hit'" in number_problem(steps, ["3"], "x") and number_problem(steps, ["hit"], "x") == ""
              and number_problem(steps, ["9", "full", "ids=1"], "x") == ""
              and number_problem([{"key": "service row"}], ["1"], "x") == ""
              and number_problem(steps, ["3"], "addonkit") == "", number_problem(steps, ["3"], "x"))
        ordd = [{"key": "a"}, {"key": "b"}, {"key": "c"}]
        check("steps queued out of the file's order: refused, file order named (q3a98, 2026-12-16)",
              order_problem(ordd, ["a", "c", "b"]).count('"a b c"') == 1 and order_problem(ordd, ["a", "b", "full"]) == ""
              and order_problem(ordd, ["3", "1"]) != "" and order_problem(ordd, []) == "")
        spaced = [{"key": "place", "exact": True}, {"key": "service row", "exact": True}]
        check("a key with a space goes as its number (the game splits words at spaces: qe018 ran step 1 alone)",
              step_words(spaced, ["place", "service row"]) == (["place", "2"], None),
              step_words(spaced, ["place", "service row"]))
        check("a test's own key=value word kept (screenfx ids=, 2026-12-11: refused as no step)",
              step_words(steps, ["2", "ids=123,175"]) == (["2", "ids=123,175"], None))
        check("addonkit's words are addon names: kept as given, never refused",
              step_words(steps, ["OneMoreQuest", "hit"], "addonkit") == (["OneMoreQuest", "hit"], None))
        perf_steps = [{"key": "idlekeepers"}, {"key": "reststill", "exact": True}, {"key": "chathover"}]
        check("perf reststill blocked by key, by number and by full; other steps and tests not",
              blocked_problem("perf", ["reststill", "chathover"], perf_steps)
              and blocked_problem("perf", ["2"], perf_steps) and blocked_problem("perf", ["full"], perf_steps)
              and not blocked_problem("perf", ["chathover", "1"], perf_steps)
              and not blocked_problem("other", ["reststill"], perf_steps))
        check("perf reststill let through with the user's words",
              not blocked_problem("perf", ["reststill"], perf_steps, "run reststill"))
        check("a protected call in a step is found; r:Click, a comment and a marked line are not",
              protected_calls("pcall(_G.TargetUnit, unit)\nTargetUnit(unit)\nr:Click('x', function() TargetUnit(u) end)"
                              "\n-- TargetUnit(u)\nClearTarget() -- protected-ok") == [(1, "TargetUnit"), (2, "TargetUnit")],
              protected_calls("pcall(_G.TargetUnit, unit)\nTargetUnit(unit)"))
        told = os.path.join(tmp, "told")
        os.makedirs(os.path.join(told, "Dev"))
        for one, body in (("bad", "ToggleCharacter('x')"), ("good", "-- ToggleCharacter('x')")):
            with open(os.path.join(told, "Dev", one.title() + "Test.lua"), "w", encoding="utf-8") as f:
                f.write('ns.TestKit.Define({ name = "%s" })\n%s\n' % (one, body))
        rule = [{"id": "r1", "dont": "never", "check": {"pattern": r"ToggleCharacter\("}}]
        check("a test doing what a known error forbids is refused; another's file or a comment isn't",
              "BadTest.lua:2" in known_error_problem("bad", told, rule) and known_error_problem("good", told, rule) == "",
              known_error_problem("bad", told, rule))
        path = os.path.join(tmp, "TestQueueList.lua")
        a, n = add(path, "kitcheck", "", 'Hover "plate" fix', "a note\nwith a line", known, catalog=cat)
        b, n = add(path, "hoverplate", "2 3", "Other session", "", known, needs="be in a city", catalog=cat)
        check("two added", n == 2 and a != b)
        entries = read(path)
        check("read back with quotes and the line break", entries[0]["session"] == 'Hover "plate" fix'
              and entries[0]["note"] == "a note with a line" and entries[1]["args"] == "2 3"
              and entries[1]["needs"] == "be in a city", entries)
        text = open(path, encoding="utf-8").read()
        check("a Lua table the game reads", text.startswith("-- ") and "ns.TestQueueList = {" in text
              and text.rstrip().endswith("}"))
        check("the catalog in the same file",
              '["asktest"] = { asks = 1, reloads = 1, first = "Hit any mob once"' in text
              and 'steps = { { key = "a", asks = 1, reloads = 1, first = "Hit any mob once" } }' in text, text[-600:])
        try:
            add(path, "nosuchtest", "", "x", "", known)
            check("an unknown test refused", False)
        except SystemExit:
            check("an unknown test refused", True)
        with Lock(path):
            check("lock file held", os.path.exists(path + ".lock"))
        check("lock file gone after", not os.path.exists(path + ".lock"))
        line = ('2026-11-23 14:05:03 id=%s test=kitcheck session="Hover \\"plate\\" fix" '
                'result=DONE pass=11 fail=0 skip=1 (DONE: ...) log=testQueue_%sLog') % (a, a)
        m = RESULT.search(line)
        check("result line parsed", m and m.group(1) == a and unlua(m.group(3)) == 'Hover "plate" fix'
              and m.group(4).startswith("DONE pass=11"), m and m.groups())
        fake = {a: {"forever": (time.time(), {"result": m.group(4), "log": m.group(5), "line": line})}}
        code = wait(path, a, 0.01, False, poll=0.01, found=lambda: fake, catalog=cat)
        check("wait: a clean result is exit 0, entry taken off", code == 0 and [e["id"] for e in read(path)] == [b], code)
        # Finished on either account (2026-12-25): each client's marks from all its accounts, only for queued ids.
        saves = []
        for n, (client, ids) in enumerate((("forever", ["qzzzz"]), ("forever", [b]), ("retail", []))):
            saves.append((client, os.path.join(tmp, "saved%d.lua" % n)))
            with open(saves[-1][1], "w", encoding="utf-8") as f:
                f.write('CinematicDB = {\n["testQueueDone"] = {\n' + "".join('["%s"] = true,\n' % i for i in ids)
                        + '},\n["other"] = {\n["%s"] = true,\n},\n}\n' % b)
        savedlogs.saved_files = lambda: saves
        try:
            check("finished: every account of a client counts, the next table doesn't",
                  finished() == {"forever": {b, "qzzzz"}}, finished())
            changed = refresh_done(path)
            check("finished: marked for its client only, unqueued ids left out", changed
                  and read_done(path) == {"forever": {b}}, read_done(path))
            check("finished: the queue and catalog kept", [e["id"] for e in read(path)] == [b]
                  and '["asktest"]' in open(path, encoding="utf-8").read())
            check("finished: nothing new, nothing written", refresh_done(path) is False)
            savedlogs.saved_files = lambda: []
            write(path, read(path), cat)
            check("finished: marks stay when a saved file is gone for a moment", read_done(path) == {"forever": {b}})
        finally:
            savedlogs.saved_files = real_files
        code = wait(path, b, 0.001, True, poll=0.01, found=lambda: {}, catalog=cat)
        check("wait: no result in time is exit 2, entry kept", code == 2 and len(read(path)) == 1, code)
        check("classic era: named in --needs, its own client, owed by it alone",
              client_from_needs("Classic Era, anywhere") == "classic_era"
              and needed({"client": "classic_era"}) == ("all", ("classic_era",))
              and client_from_needs("WoW Forever") == "forever")
        c, n = add(path, "kitcheck", "", "Both clients", "", known, catalog=cat, client="both")
        clean = (time.time(), {"result": "DONE pass=1 fail=0 skip=0", "log": "testQueue_%sLog" % c, "line": ""})
        check("both: owed by each client until each saved", owed(read(path)[-1], {}) == ["forever", "retail"]
              and owed(read(path)[-1], {"forever": clean}) == ["retail"]
              and owed(read(path)[-1], {"forever": clean, "retail": clean}) == [])
        code = wait(path, c, 0.001, True, poll=0.01, found=lambda: {c: {"forever": clean}}, catalog=cat)
        check("both: one client's result isn't the end (exit 2, kept)", code == 2 and any(e["id"] == c for e in read(path)), code)
        code = wait(path, c, 0.01, False, poll=0.01, found=lambda: {c: {"forever": clean, "retail": clean}}, catalog=cat)
        check("both: done once each client saved, then taken off", code == 0 and not any(e["id"] == c for e in read(path)), code)
        line = '2026-11-23 11:02:00 issue client=forever id=%s test=mouseplate step=3/4:hover msg="mousing over, \\"nothing\\" happens"' % c
        m = ISSUE.search(line)
        check("an issue line parsed", m and m.group(2) == c and m.group(4) == "3/4:hover"
              and unlua(m.group(5)) == 'mousing over, "nothing" happens', m and m.groups())
        d, n = add(path, "kitcheck", "", "Issue", "", known, catalog=cat)
        code = wait(path, d, 0.01, True, poll=0.01, catalog=cat,
                    found=lambda: {d: {"forever": clean}}, reported=lambda: {d: [("forever", "3/4:hover", "it broke")]})
        check("a clean result with an issue isn't clean (exit 1)", code == 1, code)
        remove(path, ids=(d,), catalog=cat)
        f, n = add(path, "hoverplate", "2 3", 'Hover "plate" fix', "a note", known, needs="be in a city",
                   catalog=cat, client="retail")
        cmd = requeue_command(next(e for e in read(path) if e["id"] == f))
        check("requeue: the same add command back, as the user's re-do", cmd == 'python -I Tools/testqueue.py add '
              'hoverplate 2 3 --session "Hover \\"plate\\" fix" --note "a note" --needs "be in a city" --client "retail" '
              '--why user-redo --answers "a note" --changed "nothing: the user\'s re-do of %s"' % f, cmd)
        bad = (time.time(), {"result": "DONE pass=3 fail=1 skip=0", "log": "testQueue_%sLog" % f, "line": ""})
        import io
        import contextlib
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = wait(path, f, 0.01, False, poll=0.01, catalog=cat, found=lambda: {f: {"retail": bad}}, reported=dict)
        check("a FAIL: exit 1, taken off, the requeue command printed", code == 1 and not any(e["id"] == f for e in read(path))
              and ("requeue: " + cmd) in out.getvalue(), out.getvalue())
        good_run = (time.time(), {"result": "DONE pass=3 fail=0 skip=0", "log": "x", "line": ""})
        g, n = add(path, "kitcheck", "", "Clean", "", known, catalog=cat)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            wait(path, g, 0.01, False, poll=0.01, catalog=cat, found=lambda: {g: {"forever": good_run}}, reported=dict)
        check("a clean result: no requeue line", "requeue:" not in out.getvalue(), out.getvalue())
        # Errors (2026-11-25): a good run with errors isn't clean, but isn't requeued either.
        h, n = add(path, "kitcheck", "", "Errors", "", known, catalog=cat)
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = wait(path, h, 0.01, False, poll=0.01, catalog=cat, found=lambda: {h: {"forever": good_run}},
                        reported=dict, errors_of=lambda *_: 2)
        check("errors: exit 1, ERRORS line, no requeue", code == 1 and "ERRORS: 2 kind(s)" in out.getvalue()
              and "requeue:" not in out.getvalue(), out.getvalue())
        with tempfile.TemporaryDirectory() as errors_dir:
            for name, at in (("a_Crash_1.txt", 1000.4), ("b_Crash_2.txt", 900), ("c_Crash_3.txt", 1100),
                             ("d_Error_4.txt", 1000.4), ("a_Crash_1.dmp", 1000.4)):
                full = os.path.join(errors_dir, name)
                open(full, "w").close()
                os.utime(full, (at, at))
            got = [os.path.basename(p) for p in crash_reports("", 1000, errors_dir)]
        check("a crash at the save's /reload: found; an older, a later and a non-crash report: not",
              got == ["a_Crash_1.txt"], str(got))
        test_log = ["10:00:00 start: /cine debug kitcheck", "10:01:00 DONE: 3 pass, 0 fail, 0 skip; errors +0, blocked +36",
                    "10:01:00   during the test: blocked x36: CinematicDev: UNKNOWN() (in combat) | at Frames.lua:4936"
                    " | another feature: say whose and get it fixed | first in step 3 probe",
                    "10:01:05   after the test: error x1: attempt to index nil | at nil | owner: check the file"]
        game = ["09:00:00 session: ---- login", "09:30:00 deverror: error: before the test",
                "10:00:30 deverror: blocked: CinematicDev: UNKNOWN() (in combat)\n  [CinematicDev/Frames.lua]:4936:",
                "10:00:40 deverror: error: something else [in kitcheck step 5/7 shots]\n  [CinematicDev/Core.lua]:1:"]
        out = io.StringIO()
        n = errorlog.report(test_log, game, show=lambda s: out.write(s + "\n"))
        text = out.getvalue()
        check("errorlog: kit lines + the saved one not in them, not the one before the test",
              n == 3 and "blocked x36 at Frames.lua:4936" in text and "errors +0, blocked +36" in text
              and "something else" in text and "before the test" not in text, text)
        check("errorlog: each error's step (the kit's first in, the saved line's [in], after DONE)",
              "during the test, in step 3 probe: blocked x36" in text and "after the test, in after DONE: error x1" in text
              and "[in kitcheck step 5/7 shots]" in text and "(no test or step said)" not in text, text)
        check("errorlog: no test log, nothing read", errorlog.report([], game, show=lambda s: None) == 0)
        check("either: any one client is enough", owed({"client": ""}, {"retail": clean}) == [])
        # The retail queue (2026-12-03): Forever-only runs said so only in --needs; one session's reruns piled up.
        tq = os.path.join(tmp, "TidyList.lua")
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            p1, _ = add(tq, "kitcheck", "9", "quick-tab", "", known, needs="WoW Forever, out of a fight", catalog=cat)
            p2, _ = add(tq, "kitcheck", "", "Retail run", "", known, needs="on retail, a mount", catalog=cat)
            p3, _ = add(tq, "kitcheck", "", "Both named", "", known, needs="Forever or retail", catalog=cat)
            s1, _ = add(tq, "hoverplate", "", "Sim bench", "first", known, catalog=cat)
            s2, _ = add(tq, "hoverplate", "", "Sim bench", "second", known, catalog=cat)
            s3, n = add(tq, "hoverplate", "2", "Sim bench", "other steps", known, catalog=cat)
        byid = {e["id"]: e for e in read(tq)}
        check("tidy: --needs naming one client sets it; both or none stays either",
              byid[p1]["client"] == "forever" and byid[p2]["client"] == "retail" and byid[p3]["client"] == "", byid)
        check("tidy: the newest of one session's same test and steps replaces the older; other steps kept",
              s1 not in byid and byid[s2]["note"] == "second" and s3 in byid and n == 5
              and ("replaced %s" % s1) in out.getvalue(), (list(byid), out.getvalue()))
        old = [{"id": "qa", "test": "t", "args": "", "session": "S", "needs": "WoW Forever", "client": ""},
               {"id": "qb", "test": "t", "args": "", "session": "S", "needs": "", "client": "forever"}]
        kept, gone = tidy(old)
        check("tidy: an old entry's client from --needs, then the same as the newer one: replaced",
              [e["id"] for e in kept] == ["qb"] and gone == {"qa": "qb"}, (kept, gone))
        check("needs: only hands-off words refused; a place, an action or none is fine",
              needs_problem("stand still in CineMode, out of a fight") != ""
              and needs_problem("Stand still somewhere quiet; hands off the mouse") != ""
              and needs_problem("Stand still a moment in CineMode, out of a fight") != ""
              and needs_problem("WoW Forever, out of a fight") == "" and needs_problem("be near a mob") == ""
              and needs_problem("") == ""
              and needs_problem("a training dummy or a mob near you (you start the fight)") == ""
              and needs_problem("a city with many plates up (Stormwind), out of a fight") == ""
              and needs_problem("Gamepad UI off") == "",
              needs_problem("stand still in CineMode, out of a fight"))
        check("session: the sidebar title is fine; a made-up handle or nothing is refused",
              session_problem("Put Cinematic's polling loops to sleep at rest") == ""
              and session_problem("Support: tooltips stop showing after ~1 min") == ""
              and session_problem("rest-loops") != "" and session_problem("perf_fights") != ""
              and session_problem("Tooltips") != "" and session_problem("") != ""
              and session_problem("   ") != "", session_problem("rest-loops"))
        check("session title: a title no session has is refused; a real one, or no sessions found, is fine",
              session_title_problem("Camera director event-driven refactor", {"Gamepad menu navigation"}) != ""
              and session_title_problem("Gamepad menu navigation", {"Gamepad menu navigation"}) == ""
              and session_title_problem("Anything at all", None) == "",
              session_title_problem("Camera director event-driven refactor", {"x"}))
        flare = [{"key": k} for k in ("solo", "setup", "target", "rows", "tracker", "own", "back", "done")]
        check("solo: an addon test's steps without its solo step refused (2026-12-09, flareui tracker); with it,"
              " the whole test, a test with none, or a why is fine",
              "solo tracker back done" in solo_problem(["tracker"], flare)
              and solo_problem(["solo", "tracker", "back", "done"], flare) == ""
              and solo_problem(["1", "tracker"], flare) == "" and solo_problem([], flare) == ""
              and solo_problem(["full"], flare) == "" and solo_problem(["tracker"], [{"key": "tracker"}]) == ""
              and solo_problem(["tracker"], flare, "FlareUI is in your list already") == ""
              and solo_problem(["FlareUI"], flare + [{"key": "FlareUI"}], test="addonkit") == "",
              solo_problem(["tracker"], flare))
        many = [{"key": "s%d" % i} for i in range(1, 21)]
        two = [{"key": "a"}, {"key": "b"}]
        quiet = {"steps": two, "words": ["a"], "show": lambda s: None}
        failing = lambda t, w, c: ([("a", "PASS", "x"), ("a", "FAIL", "selftest: the page is shut")], "")  # noqa: E731
        check("tryout: an offline FAIL refuses the run and says how to go on",
              "fails offline" in tryout("t", play=failing, **quiet)[0])
        why, tried = tryout("t", play=failing, game_only="a: only the game draws it", **quiet)
        check("tryout: --game-only lets that step through, kept for the result",
              why == "" and tried["sorted"]["waived"] and tried["client"] == "forever", why)
        check("tryout: --game-only for a step the test hasn't got is refused",
              "no step" in tryout("t", play=failing, game_only="z: only the game draws it", **quiet)[0])
        check("tryout: one that can't be judged doesn't stop the run",
              tryout("t", play=lambda t, w, c: ([], "no stand-in"), **quiet) == ("", None))
        check("tryout: --no-tryout needs its why", tryout("t", left_out="no", play=failing, **quiet)[0] != ""
              and tryout("t", left_out="the stand-in is broken today", play=failing, **quiet) == ("", None))
        check("run_keys: keys and numbers", run_keys(two, ["b", "1", "full"]) == ["b", "a"])
        check("whole: a re-run of a long test with no steps named is refused (2026-12-22, q998c rangehint, 25 steps for "
              "one wait); run 1, picked steps, a short test, next-build/user-redo or a --whole-why is fine",
              "s1 ..." in whole_problem([], many, "new-question")
              and whole_problem(["full"], many, "test-bug") != ""
              and whole_problem([], many, "") == "" and whole_problem([], many, "next-build") == ""
              and whole_problem([], many, "user-redo") == "" and whole_problem(["s3", "s4"], many, "new-question") == ""
              and whole_problem([], many[:12], "new-question") == ""
              and whole_problem([], many, "new-question", "every step reads the new wait") == "",
              whole_problem([], many, "new-question"))
        line = [{"id": "q1", "client": "forever"}, {"id": "q2", "client": "retail"}, {"id": "q3", "client": ""},
                {"id": "q4", "client": "forever"}]
        check("solo: --no-solo refused with runs not run yet ahead (2026-12-10, q9584 behind an Interface Style "
              "run: 2 SKIPs); none ahead, or ahead only for the other client or already run, fine",
              "solo self back done" in solo_problem(["self"], flare, "FlareUI is in your list already", ahead=2)
              and solo_problem(["self"], flare, "FlareUI is in your list already", ahead=0) == ""
              and runs_ahead(line, "forever", {"q4"}) == 2 and runs_ahead(line, "retail", set()) == 2
              and runs_ahead(line, "", set()) == 4 and runs_ahead([], "forever", set()) == 0,
              runs_ahead(line, "forever", {"q4"}))
        with tempfile.TemporaryDirectory() as scratch:
            # (2026-12-16, q2776 minimapareas: its addons off in AddOns.txt, three FAILs and four useless steps.)
            os.makedirs(os.path.join(scratch, "Dev"))
            with open(os.path.join(scratch, "Dev", "NeedyTest.lua"), "w", encoding="utf-8") as f:
                f.write('local ADDONS = { "Aone", "Btwo" }\nns.TestKit.Define({\n\tname = "needy",\n\taddons = ADDONS,\n})\n'
                        'ns.TestKit.Define({\n\tname = "literal",\n\taddons = { "Aone" },\n})\n'
                        'ns.TestKit.Define({\n\tname = "strict",\n\taddons = ADDONS,\n\taddonsEnable = false,\n})\n'
                        'ns.TestKit.Define({\n\tname = "plain",\n})\n')
            wow = os.path.join(scratch, "wow")
            for a in ("Aone", "Btwo"):
                os.makedirs(os.path.join(wow, "_forever_", "Interface", "AddOns", a))
            char = os.path.join(wow, "_forever_", "WTF", "Account", "ACCT", "91", "Me-Realm")
            os.makedirs(char)
            lst = os.path.join(char, "AddOns.txt")
            with open(lst, "w") as f:
                f.write("Aone: enabled\nBtwo: disabled\n")
            off = addons_problem("strict", "forever", wow, scratch)
            kit_on = addons_problem("needy", "forever", wow, scratch)
            with open(lst, "w") as f:
                f.write("Aone: enabled\nBtwo: enabled\n")
            on = addons_problem("needy", "forever", wow, scratch)
            os.rmdir(os.path.join(wow, "_forever_", "Interface", "AddOns", "Btwo"))
            gone = addons_problem("needy", "forever", wow, scratch)
            check("addons: a test's declared addons (list, local name, none) read from its file; one disabled or "
                  "missing on disk is refused with the reason, all on is fine, an untouched test is not asked",
                  declared_addons("needy", scratch) == ["Aone", "Btwo"] and declared_addons("literal", scratch) == ["Aone"]
                  and declared_addons("plain", scratch) == [] and "Btwo not enabled for Me-Realm" in off and kit_on == "" and on == ""
                  and "not installed: Btwo" in gone and addons_problem("plain", "forever", wow, scratch) == ""
                  and addons_problem("needy", "retail", wow, scratch) == "", (off, on, gone))
        turn ="a busy spot with 20+ nameplates up (any city), out of a fight"
        check("pin: a zone or class the test's needs don't name is refused; named, or with a why, is fine",
              "--zone 'Stormwind City'" in pin_problem(turn, "Stormwind City", "")
              and "--class 'mage'" in pin_problem(turn, "", "mage") and pin_problem(turn, "", "") == ""
              and pin_problem("Stormwind City, out of a fight", "Stormwind City", "") == ""
              and pin_problem("a mage with Blink", "", "MAGE") == ""
              and pin_problem(turn, "Stormwind City", "mage", why="matches run q1234 there") == "",
              pin_problem(turn, "Stormwind City", "mage"))
        check("group: a --needs naming a party the test's own needs don't is refused; declared, or with a why, is fine",
              "names a group" in group_problem("out of a fight", "in a party or raid")
              and group_problem("a party or raid, out of a fight", "in a party") == ""
              and group_problem("out of a fight", "out of a fight") == ""
              and group_problem("out of a fight", "in a party", why="the step waits") == "",
              group_problem("out of a fight", "in a party or raid"))
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = wait(tq, s2, 1, False, poll=0.01, catalog=cat,
                        found=lambda: (remove(tq, ids=(s2,), catalog=cat), {})[1])
        check("wait: an entry taken off before it ran ends the wait (exit 3), no 10 h sit",
              code == 3 and "taken off the queue" in out.getvalue(), (code, out.getvalue()))
        check("namescale is a kit test now, no older ones left (2026-11-29)",
              "namescale" in kit_tests() and not old_tests())
        check("remove by session", remove(path, session="Other session", catalog=cat) == 1 and read(path) == [])
        # The queue-wide sweep (2026-11-25): the load error at the queue's reload and one between tests are swept,
        # one line per error, a day-old session's not; each claimed once, the second session sees whose it is.
        game = ["09:00:00 session: ---- old day ----",
                "12:30:00 deverror: caught: AddOns/CinematicDev/Old.lua:1: gone",
                "12:40:00 session: ---- CinematicDev dev ----",
                "12:40:01 deverror: warning: Interface/AddOns/CinematicDev/CinematicDev.toc:232 Error loading "
                "Interface/AddOns/CinematicDev/Style/Studio/Frames/CombatBand.lua [in test queue, between tests]",
                "12:41:12 deverror: caught: ...terface/AddOns/CinematicDev/Visions/CombatVision.lua:321: attempt to"
                " index field 'db' (a nil value) [in test queue, between tests]\n  [CinematicDev/Visions/CombatVision.lua]:321",
                "12:41:12 ERROR: ...terface/AddOns/CinematicDev/Visions/CombatVision.lua:321: attempt to index field 'db'"
                " (a nil value)\n[CinematicDev/Visions/CombatVision.lua]:321: in function <x>\n[CinematicDev/Studio.lua]:471",
                "12:41:20 chat: not an error"]
        qlog = ["2026-11-25 12:24:50 queue start: 5 test(s)", "2026-11-25 12:41:37 queue start: 4 test(s)"]
        swept = queue_errors(game, qlog)
        check("sweep: the queue's reload and between tests, one per error, not an older session's",
              sorted(swept) == ["AddOns/CinematicDev/CinematicDev.toc:232 Error loading AddOns/CinematicDev/Style/Studio/"
                                "Frames/CombatBand.lua",
                                "AddOns/CinematicDev/Visions/CombatVision.lua:321: attempt to index field 'db' (a nil value)"]
              and swept[sorted(swept)[1]]["count"] == 2 and "Studio.lua]:471" in swept[sorted(swept)[1]]["line"],
              sorted(swept))
        saved = os.path.join(tmp, "CinematicDev.lua")
        with open(saved, "w", encoding="utf-8") as f:
            f.write("CinematicDB = {\n")
            for key, lines in (("log", game), ("testQueueLog", qlog)):
                f.write('["%s"] = {\n' % key)
                for line in lines:
                    f.write('"%s",\n' % line.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n"))
                f.write("},\n")
            f.write("}\n")
        claims, said = os.path.join(tmp, "claims.json"), []
        mine = sweep("Session A", files=[("forever", saved)], show=said.append, claims_path=claims)
        text = "\n".join(said)
        check("sweep: both claimed for the first session, FIX NOW with the stack",
              mine == 2 and text.count("FIX NOW (yours):") == 2 and "Studio.lua]:471" in text, text)
        said = []
        mine = sweep("Session B", files=[("forever", saved)], show=said.append, claims_path=claims)
        text = "\n".join(said)
        check("sweep: the next session sees whose they are, none its own",
              mine == 0 and text.count("claimed by Session A:") == 2 and "FIX NOW" not in text, text)
        stale = read_claims(claims)
        for c in stale.values():
            c["at"] -= 2 * 86400
        import json
        with open(claims, "w", encoding="utf-8") as f:
            json.dump(stale, f)
        check("sweep: a claim a day old with its error still coming: taken again",
              sweep("Session B", files=[("forever", saved)], show=lambda s: None, claims_path=claims) == 2)
    fails += _history_selftest(check)
    print("testqueue selftest: %s" % ("all pass" if not fails else "%d FAIL" % fails))
    return 1 if fails else 0


def _history_selftest(check):
    """The history (2026-12-10): a justification on every add, a reevaluation at run 4, 7, 10, wasted runs flagged,
    the report, the post-mortem stub and the backfill. Checks count through check(); returns 0."""
    import io
    import contextlib
    th = testhistory
    check("justify: every run says what it answers; run 2 on, why and what changed",
          th.justify_problem(1, "", "", "") != "" and th.justify_problem(1, "", "does the band fade", "") == ""
          and "--why" in th.justify_problem(2, "", "does the band fade", "")
          and "--why" in th.justify_problem(2, "first", "does the band fade", "x y")
          and "--changed" in th.justify_problem(2, "test-bug", "does the band fade", "")
          and th.justify_problem(2, "test-bug", "does the band fade", "the probe reads the shown alpha") == "")
    check("reevaluation due at 4, 7, 10, not 1-3, 5, 6",
          [n for n in range(1, 12) if th.reeval_due(n)] == [4, 7, 10])
    check("flags: all skipped, stopped, cut off; a clean or failing run none",
          th.flags_of("DONE pass=0 fail=0 skip=7 (x)") == ["all-skip"] and th.flags_of("STOPPED pass=1") == ["stopped"]
          and th.flags_of("CUT-OFF") == ["cut-off"] and th.flags_of("DONE pass=3 fail=1 skip=2") == []
          and th.flags_of("DONE pass=3 fail=0 skip=0") == [])
    with tempfile.TemporaryDirectory() as tmp:
        hist = os.path.join(tmp, "h.jsonl")
        led = os.path.join(tmp, "ledger.md")
        said = []

        def run(qid, why, result, session="Make the band fade", at="2026-12-10 10:0"):
            th.append(hist, [{"kind": "add", "id": qid, "at": at + qid[-1], "session": session, "test": "kitcheck",
                              "why": why, "answers": "q", "code": "c%s" % qid}], Lock)
            if result:
                th.append(hist, [{"kind": "result", "id": qid, "client": "forever", "at": at + qid[-1],
                                  "session": session, "test": "kitcheck", "result": result,
                                  "flags": th.flags_of(result)}], Lock)
        run("q001", "first", "DONE pass=0 fail=0 skip=4")
        run("q002", "setup", "DONE pass=2 fail=1 skip=0")
        run("q003", "test-bug", "DONE pass=3 fail=0 skip=0")
        run("q009", "first", "", session="Other")  # (another session's)
        th.append(hist, [{"kind": "add", "id": "q00r", "at": "2026-12-10 10:04", "session": "Make the band fade",
                          "why": "next-build", "answers": "q"}], Lock)  # (replaced before it ran: not a run)
        runs = th.runs_of(th.load(hist), "Make the band fade")
        check("runs_of: the session's runs in order; one replaced before it ran left out",
              [i for i, _, _ in runs] == ["q001", "q002", "q003"], [i for i, _, _ in runs])
        check("wasted: the all-skip run, and the run a test-bug rerun calls lost",
              th.wasted(runs) == {"q001": "all-skip", "q002": "test-bug"}, th.wasted(runs))
        args = ("Make the band fade", "next-build", "does it fade in a fight now", "the fade reads the curve")
        why, n, _ = add_problem(*args, "", set(), show=said.append, history=hist)
        check("run 4: refused without a reevaluation, the runs so far and the template shown",
              n == 4 and "--ledger" in why and any("run 3 q003" in s for s in said)
              and any("## Reevaluation before run 4" in s for s in said), (why, said))
        with open(led, "w", encoding="utf-8") as f:
            f.write("# Fade: test ledger\n\n## Reevaluation before run 4\n- Broke: x\n- Unknown: y\n")
        why, n, _ = add_problem(*args, led, set(), show=lambda s: None, history=hist)
        check("run 4: a reevaluation with lines too short or missing is refused, naming them",
              "Broke:" in why and "Covers:" in why, why)
        with open(led, "a", encoding="utf-8") as f:
            f.write("## Reevaluation before run 4\n- Broke: the probe trusted a leftover flag twice\n"
                    "- Unknown: does the fade follow the curve in a fight\n"
                    "- **Covers:** step 2 answers it, step 3 checks after the fight\n\n## Runs\n")
        why, n, extra = add_problem(*args, led, set(), show=lambda s: None, history=hist)
        check("run 4: with the reevaluation written, queued; the record says it was reevaluated",
              why == "" and extra.get("reeval") is True and extra.get("ledger") == led, why)
        why, n, extra = add_problem("Make the band fade", "user-redo", "the same questions again", "nothing: a redo",
                                    "", set(), show=lambda s: None, history=hist)
        check("run 4: the user's re-do (Requeue) needs no reevaluation", why == "" and not extra.get("reeval"), why)
        why, n, _ = add_problem("Brand new work", "", "does the band fade at all", "", "", set(),
                                show=lambda s: None, history=hist)
        check("a session's first run: answers alone", why == "" and n == 1, why)
        why, n, _ = add_problem("Other", "", "does the band fade at all", "", "", {"q009"}, show=lambda s: None,
                                history=hist)
        check("a run still waiting in the queue counts", n == 2 and "--why" in why, (n, why))
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            text = th.report(th.load(hist), days=3650, now=time.mktime(time.strptime("2026-12-11", "%Y-%m-%d")),
                             root=tmp)
        check("report: runs, why, wasted and the sessions over budget",
              "3 run(s), 1 session(s), 0 over" in text and "wasted: 2 (67%)" in text and "setup 1" in text, text)
        path, made = th.postmortem(runs, "Make the band fade", root=tmp, now="2026-12-10")
        body = open(path, encoding="utf-8").read()
        check("postmortem: a stub with the runs filled in, kept the second time",
              made and path.endswith("2026-12-10-make-the-band-fade.md") and "run 1 q001" in body
              and "WASTED (all-skip)" in body and "## Changes made because of it" in body
              and th.postmortem(runs, "Make the band fade", root=tmp, now="2026-12-10")[1] is False, body[:300])
        logs = os.path.join(tmp, "logs")
        os.makedirs(logs)
        with open(os.path.join(logs, "2026-12-01-forever-testQueueLog-abcdef12.txt"), "w", encoding="utf-8") as f:
            f.write('2026-12-01 10:00:00 id=qaaa test=kitcheck session="Old work" result=DONE pass=0 fail=0 skip=3 '
                    '(x) log=testQueue_qaaaLog\n2026-12-01 10:05:00 id=qbbb test=kitcheck session="Old work" '
                    'result=DONE pass=3 fail=0 skip=0 (x) log=testQueue_qbbbLog\n')
        n1 = th.backfill(hist, logs, Lock, {"qbbb|Old work": ("test-bug", "the probe was wrong")})
        n2 = th.backfill(hist, logs, Lock, {"qbbb|Old work": ("test-bug", "the probe was wrong")})
        old = th.runs_of(th.load(hist), "Old work")
        check("backfill: archived runs once, with the review's why; the earlier run counted wasted",
              n1 == 3 and n2 == 0 and [i for i, _, _ in old] == ["qaaa", "qbbb"]
              and th.wasted(old) == {"qaaa": "all-skip"} and old[1][1]["why"] == "test-bug", (n1, n2, old))
        global HISTORY
        real, HISTORY = HISTORY, hist
        try:
            said = []
            got = {"forever": (time.time(), {"result": "DONE pass=0 fail=0 skip=5 (x)", "log": "x", "session": "Other",
                                             "test": "kitcheck"})}
            history_notes("q009", got, {"id": "q009", "session": "Other", "test": "kitcheck"}, show=said.append)
            history_notes("q009", got, {"id": "q009", "session": "Other", "test": "kitcheck"}, show=lambda s: None)
            recs = [r for r in th.load(hist) if r.get("id") == "q009" and r.get("kind") == "result"]
            check("wait: the result recorded once, an all-skip run called out",
                  len(recs) == 1 and any("WASTED? forever run (all-skip)" in s for s in said), said)
            said = []
            got = {"forever": (time.time(), {"result": "DONE pass=3 fail=0 skip=0 (x)", "log": "x"})}
            th.append(hist, [{"kind": "add", "id": "q004", "at": "2026-12-10 10:05", "session": "Make the band fade",
                              "why": "next-build", "answers": "q"}], Lock)
            history_notes("q004", got, {"id": "q004", "session": "Make the band fade"}, show=said.append)
            check("wait: past the budget, the post-mortem command named",
                  any("postmortem --session \"Make the band fade\"" in s for s in said), said)
            th.append(hist, [{"kind": "add", "id": "q0001", "session": "Long ago", "why": "first"}], Lock)
            draws = iter([0x0001, 0x0001, 0x0002])  # (q0001 is in the history already)
            real_rr, random.randrange = random.randrange, lambda n: next(draws)
            try:
                qid, _ = add(os.path.join(tmp, "List.lua"), "kitcheck", "", "Fresh ids", "", {"kitcheck"}, catalog={})
            finally:
                random.randrange = real_rr
            check("add: never an id the history has seen (2026-12-10: q3814 for two sessions, a wait read the old "
                  "result)", qid == "q0002", qid)
        finally:
            HISTORY = real
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = p.add_subparsers(dest="cmd", required=True)
    a = sub.add_parser("add")
    a.add_argument("test")
    a.add_argument("args", nargs="*")
    a.add_argument("--session", required=True)
    a.add_argument("--note", default="")
    a.add_argument("--needs", default="")
    a.add_argument("--client", default="", choices=["", "either", "forever", "retail", "classic_era", "both"])
    a.add_argument("--zone", default="", help="the zone the run must be in, as the game names it (Stormwind City)")
    a.add_argument("--class", dest="cls", default="", help="the class it must be run on (mage, druid...)")
    a.add_argument("--pin-why", default="", help="why a --zone/--class the test's own needs don't name is needed")
    a.add_argument("--user-asked", default="", help="the user's own words asking for a blocked step (perf reststill)")
    a.add_argument("--no-addons-check", default="",
                   help="why the addons the test declares are queued although the AddOns list has them off")
    a.add_argument("--no-solo", default="", help="why an addon test's steps are queued without its solo step")
    a.add_argument("--whole-why", default="",
                   help="why a re-run of a long test needs every step (else name the steps the change touches)")
    a.add_argument("--game-only", default="",
                   help="\"step: what only the game can show; step2: ...\": its offline FAILs don't refuse the run")
    a.add_argument("--no-tryout", default="", help="why the offline tryout (Tools/rehearse.py) is left out")
    a.add_argument("--why", default="", choices=[""] + list(testhistory.WHYS),
                   help="from run 2 on: why the last run couldn't settle it")
    a.add_argument("--answers", default="", help="every run: the open questions this run closes")
    a.add_argument("--changed", default="", help="from run 2 on: what changed since the last run")
    a.add_argument("--ledger", default="", help="the feature's ledger (Tools/tests/<feature>.md); needed at run 4, 7...")
    a.add_argument("--wait", action="store_true",
                   help="after queueing, stay and wait for the result in this same call (run the whole add in the "
                        "BACKGROUND: the session is woken when the result is saved, no second command to forget)")
    a.add_argument("--timeout", type=float, default=600, help="with --wait: minutes to wait")
    w = sub.add_parser("wait")
    w.add_argument("id")
    w.add_argument("--timeout", type=float, default=240)
    w.add_argument("--keep", action="store_true")
    ls = sub.add_parser("list")
    ls.add_argument("--client", choices=list(ONE_CLIENT))
    sub.add_parser("catalog")
    r = sub.add_parser("remove")
    r.add_argument("ids", nargs="*")
    r.add_argument("--session")
    sub.add_parser("selftest")
    rp = sub.add_parser("report")
    rp.add_argument("--days", type=float, default=14)
    rp.add_argument("--session")
    pm = sub.add_parser("postmortem")
    pm.add_argument("--session", required=True)
    bf = sub.add_parser("backfill")
    bf.add_argument("--whys", default="", help="a JSON file of {id: [why, note]} (a transcript review)")
    e = sub.add_parser("errors")
    e.add_argument("--session", required=True)
    e.add_argument("--client", choices=list(ONE_CLIENT))
    o = p.parse_args()
    if o.cmd in ("add", "errors"):
        why = session_problem(o.session) or session_title_problem(o.session, real_session_titles())
        if why:
            print("testqueue: refused, --session " + why)
            return 1
    if o.cmd == "errors":
        return 1 if sweep(o.session, o.client) else 0
    if o.cmd == "add":
        # (A step's key in place of its number ran the whole test, 2026-12-02: "platematch spellbottom" ran all 13
        # steps, 3 minutes. A key is turned into its number; any other word for a stepped test is refused.)
        info = (scan() or {}).get(o.test) or {}
        why = pin_problem(info.get("needs", ""), o.zone, o.cls, o.pin_why)
        if why:
            print("testqueue: not queued, a needless place pin: " + why)
            return 1
        why = group_problem(info.get("needs", ""), o.needs, o.pin_why)
        if why:
            print("testqueue: not queued, a group the test doesn't declare: " + why)
            return 1
        why = needs_problem(o.needs)
        if why:
            print("testqueue: not queued, a hands-off --needs: " + why)
            return 1
        why = syntax_problem()
        if why:
            print("testqueue: not queued, " + why)
            return 1
        why = number_problem(info.get("steps") or [], o.args, o.test)
        if why:
            print("testqueue: not queued, " + why)
            return 1
        fixed, bad = step_words(info.get("steps") or [], o.args, o.test)
        if bad:
            print("not a step of %s: %r. Its steps: %s" % (o.test, bad,
                  ", ".join("%d %s" % (i + 1, s.get("key")) for i, s in enumerate(info.get("steps") or []))))
            return 1
        why = order_problem(info.get("steps") or [], fixed) if o.test not in NAMES_TAKEN else ""
        if why:
            print("testqueue: not queued, " + why)
            return 1
        why = blocked_problem(o.test, fixed, info.get("steps") or [], o.user_asked)
        if why:
            print("testqueue: not queued, " + why)
            return 1
        why = known_error_problem(o.test)
        if why:
            print("testqueue: not queued, the test does what a known error says never to do: " + why)
            return 1
        why = protected_problem(o.test)
        if why:
            print("testqueue: not queued, " + why)
            return 1
        ahead = 0
        if (o.no_solo or "").strip():
            ahead = runs_ahead(read(QUEUE), "" if o.client == "either" else o.client, set(results()))
        why = solo_problem(o.args, info.get("steps") or [], o.no_solo, o.test, ahead)
        if why:
            print("testqueue: not queued, " + why)
            return 1
        why = whole_problem(o.args, info.get("steps") or [], o.why, o.whole_why)
        if why:
            print("testqueue: not queued, " + why)
            return 1
        o.args = fixed
        why, run, extra = add_problem(o.session, o.why, o.answers, o.changed, o.ledger, {e["id"] for e in read(QUEUE)})
        if why:
            print("testqueue: not queued, " + why)
            return 1
        why, tried = tryout(o.test, info.get("steps") or [], o.args, o.client, o.game_only, o.no_tryout)
        if why:
            print("testqueue: not queued, " + why)
            return 1
        rules_note(o.test, info.get("steps") or [], o.args, o.client)
        qid, n = add(QUEUE, o.test, " ".join(o.args), o.session, o.note, needs=o.needs,
                     client="" if o.client == "either" else o.client, zone=o.zone, cls=o.cls)
        rec = {"kind": "add", "id": qid, "at": time.strftime("%Y-%m-%d %H:%M"), "session": o.session, "test": o.test,
               "args": " ".join(o.args), "run": run}
        rec.update(extra)
        if tried:
            rehearse.keep(qid, o.test, tried["client"], tried["sorted"])
            rec["tryout"] = tried["note"]
        elif o.no_tryout:
            rec["tryout"] = "left out: " + o.no_tryout
        if o.game_only:
            rec["game_only"] = o.game_only
        if o.no_tryout:
            rec["no_tryout"] = o.no_tryout
        testhistory.append(HISTORY, [rec], Lock)
        print("queued %s: %s %s (%d in the queue), the session's run %d. The user: /reload, then Run all." % (
            qid, o.test, " ".join(o.args), n, run))
        if not o.wait:
            print("then: python -I Tools/testqueue.py wait %s   (in the background; or queue with --wait and the add "
                  "itself waits, 2026-12-17: a queued run was never waited on)" % qid)
        if o.client == "either" and not client_from_needs(o.needs):
            # (2026-12-16, run q861d of "Dedupe tab toggles and drop style link": no --client, the retail game took it
            # and a reload cut it off; nothing ran. The user plays Forever mainly.)
            print("note: no --client, so whichever client runs it first takes it (a retail run can be cut off by a "
                  "reload and tests nothing). A Forever check: add --client forever.")
        if o.wait:
            # (USER RULE 2026-12-17, run qb074 queued with no wait started, the result sat unread until the user said so:
            # one background call that queues AND waits leaves no second command to forget.)
            print("waiting for %s in this same call (the user's /reload saves the log; the saved result prints here)" % qid,
                  flush=True)
            return wait(QUEUE, qid, o.timeout, False)
        return 0
    if o.cmd == "wait":
        return wait(QUEUE, o.id, o.timeout, o.keep)
    if o.cmd == "catalog":
        with Lock(QUEUE):
            entries, cat = read(QUEUE), scan()
            entries, replaced = tidy(entries)
            write(QUEUE, entries, cat)
        for old in sorted(replaced):
            print("replaced %s (same session, test and steps, not run yet) with %s" % (old, replaced[old]))
        quiet = sorted(n for n, c in cat.items() if not c["asks"] and not c["reloads"] and not c["needs"])
        print("catalog: %d kit tests, %d hands off: %s" % (len(cat), len(quiet), ", ".join(quiet)))
        return 0
    if o.cmd == "list":
        show(QUEUE, o.client)
        return 0
    if o.cmd == "report":
        print(testhistory.report(testhistory.load(HISTORY), o.days, o.session))
        return 0
    if o.cmd == "postmortem":
        runs = testhistory.runs_of(testhistory.load(HISTORY), o.session)
        if not runs:
            print("testqueue: no runs for %r in the history" % o.session)
            return 1
        path, made = testhistory.postmortem(runs, o.session)
        print("%s %s: fill in every section; \"Changes made\" names the kit, queue, preflight or skill change with "
              "file:line" % ("wrote" if made else "already there:", os.path.relpath(path, ROOT)))
        return 0
    if o.cmd == "backfill":
        import json
        whys = {}
        if o.whys:
            whys = {k: tuple(v) for k, v in json.load(open(o.whys, encoding="utf-8")).items()}
        n = testhistory.backfill(HISTORY, os.path.join(ROOT, "Tools", "tests", "logs"), Lock, whys)
        print("backfill: %d record(s) added to %s" % (n, os.path.relpath(HISTORY, ROOT)))
        return 0
    if o.cmd == "remove":
        if not o.ids and not o.session:
            raise SystemExit("testqueue: remove <id ...> or --session NAME")
        print("removed %d" % remove(QUEUE, ids=set(o.ids), session=o.session))
        return 0
    return selftest()


if __name__ == "__main__":
    sys.exit(main())
