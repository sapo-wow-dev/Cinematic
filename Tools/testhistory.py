"""The test queue's history: why each run was queued, what came back, which runs were wasted.

The user, 2026-12-10: "i often find myself running tests 10-20 times easily ... have sessions provide feedback,
lessons learned, post mortems". The queue ran 582 tests in 17 days; 40 sessions went past /test's 3-run budget and
nothing said why: `wait` took each entry off the queue and the reason was gone. This file keeps it.

Every `testqueue.py add` gives a justification (what the run answers; from a session's run 2 on, why the last run
couldn't and what changed since). At run 4, 7, 10... the add needs a reevaluation in the feature's ledger first
(what broke the plan, everything still unknown, does this run cover it): no hard stop, a re-plan. `wait` records
each result and flags the runs that were wasted. `testqueue.py report` and the /test-retro skill read it all.

    Tools/tests/history.jsonl   one JSON object a line, git-ignored like the logs (this PC's runs)
        {"kind": "add", "id", "at", "session", "test", "args", "run", "why", "answers", "changed", "ledger", "code"}
        {"kind": "result", "id", "at", "session", "test", "client", "result", "flags"}
        (backfilled ones: "why" from the 2026-12-10 transcript review, or "unknown")
"""
import hashlib
import json
import os
import re
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
HISTORY = os.path.join(ROOT, "Tools", "tests", "history.jsonl")
POSTMORTEMS = os.path.join(ROOT, "Tools", "tests", "postmortems")

# Why a run is queued. The first three mean the run before was lost to the test (or its setup): counted as wasted.
WHYS = {
    "first": "the first run for this work",
    "next-build": "the code changed after the last run answered what it asked",
    "test-bug": "the last run was the test's fault (a wrong verdict, a step that couldn't happen, a bad probe)",
    "setup": "the last run's setup didn't hold (addons, a leftover flag, place, client, a file needing a restart)",
    "missed-state": "the last run left out a state or question that was knowable before it",
    "new-question": "the last log raised a question nobody could have asked before it",
    "user-redo": "the user asked for it again (the Requeue button)",
    "confirm": "the full confirm run before the commit",
}
WASTED_BY = {"test-bug": "test-bug", "setup": "setup", "user-redo": "user-redo"}  # (next run's why: this run lost)
AVOIDABLE = {"missed-state"}  # (not lost, but a run the planning should have saved)
BUDGET = 3


def reeval_due(n):
    """Run n needs a reevaluation first: 4, 7, 10, ..."""
    return n > BUDGET and (n - BUDGET - 1) % 3 == 0


def load(path=HISTORY):
    out = []
    try:
        with open(path, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line:
                    try:
                        out.append(json.loads(line))
                    except ValueError:
                        pass
    except OSError:
        pass
    return out


def append(path, recs, lock):
    """Appends records under the queue's lock (several sessions write at once)."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with lock(path):
        with open(path, "a", encoding="utf-8", newline="\n") as f:
            for r in recs:
                f.write(json.dumps(r, ensure_ascii=False, sort_keys=True) + "\n")


def runs_of(recs, session, queued=()):
    """[(id, add record or None, [result records])] of one session in order: every run that ran (a result) or still
    waits in the queue (queued ids). An add replaced or removed before it ran isn't a run."""
    order, adds, res, first = [], {}, {}, {}
    for r in recs:
        if r.get("session") != session or not r.get("id"):
            continue
        i = r["id"]
        if i not in adds and i not in res:
            order.append(i)
        first[i] = min(first.get(i, "~"), r.get("at") or "~")
        if r.get("kind") == "add":
            adds[i] = r
        elif r.get("kind") == "result":
            res.setdefault(i, []).append(r)
    # (By time, not file order: a backfill appends old runs after newer ones. A stable sort keeps file order on ties.)
    order.sort(key=lambda i: first[i])
    return [(i, adds.get(i), res.get(i, [])) for i in order if i in res or i in queued]


def fingerprint(root=ROOT):
    """The addon's code as the game loads it: every .lua/.toc/.xml outside Tools/, docs/ and .git, by size and time.
    Cheap (a stat per file, no reads); the same print = not a byte of code changed since."""
    h = hashlib.sha1()
    for base, dirs, files in os.walk(root):
        rel = os.path.relpath(base, root).replace("\\", "/")
        if rel == ".":
            dirs[:] = [d for d in dirs if d not in (".git", "Tools", "docs", ".claude", "node_modules")]
        for name in sorted(files):
            if name.endswith((".lua", ".toc", ".xml")) and name != "TestQueueList.lua":
                try:
                    st = os.stat(os.path.join(base, name))
                except OSError:
                    continue
                h.update(("%s/%s %d %d\n" % (rel, name, st.st_size, st.st_mtime_ns)).encode())
    return h.hexdigest()[:12]


def flags_of(result):
    """What a result line says about the run itself: a run that didn't really run."""
    out = []
    head = (result or "").split(" ")[0]
    if head in ("STOPPED", "CUT-OFF", "DID-NOT-START"):
        out.append(head.lower())
    m = re.search(r"\bpass=(\d+) fail=(\d+) skip=(\d+)", result or "")
    if m and m.group(1) == "0" and m.group(2) == "0" and int(m.group(3)) > 0:
        out.append("all-skip")
    return out


def failed(result):
    m = re.search(r"\bfail=(\d+)", result or "")
    return bool(m and int(m.group(1)) > 0)


def wasted(runs):
    """{id: reason} for a session's runs (runs_of): a run that didn't run (flags), or one the next run's why says was
    lost (test-bug, setup, user-redo)."""
    out = {}
    for k, (i, add, res) in enumerate(runs):
        fl = sorted({f for r in res for f in r.get("flags") or []})
        if fl:
            out[i] = fl[0]
        nxt = runs[k + 1][1] if k + 1 < len(runs) else None
        why = (nxt or {}).get("why", "")
        if why in WASTED_BY and i not in out:
            out[i] = WASTED_BY[why]
    return out


def justify_problem(n, why, answers, changed):
    """Why an add's justification is refused, or "" when fine. Every run says what it answers; from run 2 on, why
    the last run couldn't and what changed since."""
    if len((answers or "").split()) < 3:
        return ("--answers \"<the open questions this run closes>\" (a few words each) is needed on every run: say what "
                "the log must tell you that you don't know now.")
    if n == 1:
        return ""
    if why not in WHYS or why == "first":
        return ("this is the session's run %d: --why one of %s (why the last run couldn't settle it)."
                % (n, ", ".join(k for k in WHYS if k != "first")))
    if len((changed or "").split()) < 2:
        return ("--changed \"<what changed since the last run: the fix, the test change, the setup>\" is needed from "
                "run 2 on.")
    return ""


REEVAL = re.compile(r"^#{2,3} Reevaluation before run (\d+)\b", re.M)
REEVAL_PARTS = ("Broke:", "Unknown:", "Covers:")


def reeval_problem(ledger, n, root=ROOT):
    """Why run n isn't reevaluated yet, or "": the ledger needs a '## Reevaluation before run n' section with a
    Broke:, an Unknown: and a Covers: line, each said in words."""
    if not ledger:
        return "no --ledger given (Tools/tests/<feature>.md: the reevaluation goes in it)."
    path = ledger if os.path.isabs(ledger) else os.path.join(root, ledger)
    try:
        text = open(path, encoding="utf-8").read()
    except OSError:
        return "the ledger %s isn't there: make it (the /test skill's ledger), with the reevaluation in it." % ledger
    heads = [m for m in REEVAL.finditer(text) if int(m.group(1)) == n]
    if not heads:
        return "%s has no \"## Reevaluation before run %d\" section." % (ledger, n)
    start = heads[-1].end()
    nxt = re.search(r"^#{1,3} ", text[start:], re.M)
    body = text[start:start + nxt.start()] if nxt else text[start:]
    missing = []
    for part in REEVAL_PARTS:
        m = re.search(r"^\s*[-*]?\s*\**%s\**\s*(.*)$" % re.escape(part), body, re.M)
        if not m or len(m.group(1).split()) < 4:
            missing.append(part)
    if missing:
        return "%s's reevaluation for run %d needs %s in words (4 or more)." % (ledger, n, ", ".join(missing))
    return ""


REEVAL_TEMPLATE = """## Reevaluation before run {n}
- Broke: <which assumption broke the plan: why the runs so far didn't settle it>
- Unknown: <EVERYTHING still unknown, not just the next thing; each as a question>
- Covers: <does this run answer all of it? which step answers which question; if not, why it can't>"""


def run_lines(runs, waste=None):
    waste = wasted(runs) if waste is None else waste
    out = []
    for k, (i, add, res) in enumerate(runs, 1):
        add = add or {}
        result = "; ".join("%s %s" % (r.get("client", ""), (r.get("result") or "").split(" (")[0]) for r in res) or "waiting"
        out.append("  run %d %s %s %s | why %s | answers: %s | %s%s" % (
            k, i, add.get("test", (res[0] if res else {}).get("test", "")), add.get("args", ""), add.get("why", "?"),
            add.get("answers", "?"), result, ("  WASTED (%s)" % waste[i]) if i in waste else ""))
    return out


def summary(runs):
    w = wasted(runs)
    lines = run_lines(runs, w)
    whys = {}
    for _, add, _ in runs:
        whys[(add or {}).get("why", "unknown")] = whys.get((add or {}).get("why", "unknown"), 0) + 1
    lines.append("  %d run(s), %d wasted; why: %s" % (len(runs), len(w), ", ".join(
        "%s %d" % kv for kv in sorted(whys.items(), key=lambda kv: -kv[1]))))
    return lines


def result_records(qid, got, entry, recs):
    """New result records for qid (got: {client: (saved, fields)}), the ones not in recs yet."""
    have = {(r.get("id"), r.get("client")) for r in recs if r.get("kind") == "result"}
    out = []
    for client, (saved, r) in sorted(got.items()):
        if (qid, client) in have:
            continue
        out.append({"kind": "result", "id": qid, "client": client, "at": time.strftime("%Y-%m-%d %H:%M",
                    time.localtime(saved)), "session": (entry or {}).get("session") or r.get("session", ""),
                    "test": r.get("test", (entry or {}).get("test", "")), "result": r.get("result", ""),
                    "flags": flags_of(r.get("result", ""))})
    return out


def wait_notes(runs, qid):
    """What wait says after a result: the waste flags, a FAIL that a test-bug rerun would call false, the post-mortem
    once the session is past its budget, and the reevaluation coming at its next run."""
    out = []
    ids = [i for i, _, _ in runs]
    if qid not in ids:
        return out
    k = ids.index(qid)
    res = runs[k][2]
    for r in res:
        for f in r.get("flags") or []:
            out.append("WASTED? %s run (%s): %s" % (r.get("client"), f, {
                "all-skip": "every step skipped, so the test checked nothing: its setup trusted something that "
                            "wasn't so. Make the test set it up or say why before the next run (its --why: setup "
                            "or test-bug)",
                "stopped": "stopped before the end", "cut-off": "cut off (a reload or logout mid-run)",
                "did-not-start": "never started"}.get(f, f)))
    n = len(runs)
    if n >= BUDGET:
        out.append("runs: this session has had %d run(s) (budget %d). When this work is done: python -I "
                   "Tools/testqueue.py postmortem --session \"%s\" and fill it in." % (n, BUDGET,
                                                                                     (runs[k][1] or res[0]).get("session", "")))
    if reeval_due(n + 1):
        out.append("next: run %d needs a reevaluation in the ledger first (testqueue.py add says what)." % (n + 1))
    return out


def slug(text):
    return re.sub(r"[^a-z0-9]+", "-", (text or "").lower()).strip("-")[:48] or "session"


POSTMORTEM = """# Post-mortem: {session}
Date: {date}. Runs: {n} (budget {budget}), {w} wasted. Ledger: {ledger}

## Runs (from the queue's history)
{runs}

## What went wrong
<!-- Each wasted or avoidable run: what really happened, in a line. -->

## What would have caught it before the run
<!-- Offline (run.py, the sim, a stand-in), the preflight, reading the game's code, a probe in an earlier run... -->

## Changes made because of it
<!-- REQUIRED: the kit code, queue check, preflight, skill line or engine rule changed, with file:line. A lesson with
     no change behind it doesn't count; if none could be made, say why and what it would need. -->

## Cause
<!-- One of: test-bug, setup, missed-state, new-question, user-redo, game-fact, other. -->
cause:
"""


def postmortem(runs, session, root=ROOT, now=None):
    """Writes the stub Tools/tests/postmortems/<date>-<slug>.md (kept if it's there); returns its path."""
    now = now or time.strftime("%Y-%m-%d")
    os.makedirs(os.path.join(root, "Tools", "tests", "postmortems"), exist_ok=True)
    path = os.path.join(root, "Tools", "tests", "postmortems", "%s-%s.md" % (now, slug(session)))
    if os.path.exists(path):
        return path, False
    ledgers = sorted({(a or {}).get("ledger") for _, a, _ in runs if (a or {}).get("ledger")})
    w = wasted(runs)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(POSTMORTEM.format(session=session, date=now, n=len(runs), budget=BUDGET, w=len(w),
                                  ledger=", ".join(ledgers) or "(none)", runs="\n".join(run_lines(runs, w))))
    return path, True


def report(recs, days=14, session=None, now=None, root=ROOT):
    """The text of `testqueue.py report`: runs per session, why they were queued, which were wasted."""
    now = now or time.time()
    since = time.strftime("%Y-%m-%d", time.localtime(now - days * 86400))
    sessions = []
    for s in sorted({r.get("session") for r in recs if r.get("session")}):
        if session and s != session:
            continue
        runs = [x for x in runs_of(recs, s) if any((r.get("at") or "") >= since for r in x[2])]
        if runs:
            sessions.append((s, runs))
    total = sum(len(r) for _, r in sessions)
    why, waste, out = {}, {}, []
    for _, runs in sessions:
        for _, add, _ in runs:
            k = (add or {}).get("why", "unknown")
            why[k] = why.get(k, 0) + 1
        for v in wasted(runs).values():
            waste[v] = waste.get(v, 0) + 1
    over = [(s, r) for s, r in sessions if len(r) > BUDGET]
    nw = sum(waste.values())
    out.append("== test runs since %s: %d run(s), %d session(s), %d over the %d-run budget" % (
        since, total, len(sessions), len(over), BUDGET))
    out.append("why queued: " + (", ".join("%s %d" % kv for kv in sorted(why.items(), key=lambda kv: -kv[1])) or "-"))
    out.append("wasted: %d (%d%%)%s" % (nw, round(100 * nw / total) if total else 0, (": " + ", ".join(
        "%s %d" % kv for kv in sorted(waste.items(), key=lambda kv: -kv[1]))) if nw else ""))
    avoid = why.get("missed-state", 0)
    if avoid:
        out.append("avoidable (missed-state: knowable before the run before): %d" % avoid)
    out.append("sessions over budget (runs, wasted, reevaluations):")
    for s, runs in sorted(over, key=lambda kv: -len(kv[1])):
        w = wasted(runs)
        kinds = {}
        for v in w.values():
            kinds[v] = kinds.get(v, 0) + 1
        due = sum(1 for k in range(1, len(runs) + 1) if reeval_due(k))
        done = sum(1 for _, a, _ in runs if (a or {}).get("reeval"))
        out.append("  %3d  %-48s wasted %d%s  reevaluated %d/%d" % (
            len(runs), s[:48], len(w), (" (" + ", ".join("%s %d" % kv for kv in sorted(kinds.items())) + ")")
            if kinds else "", done, due))
        if session:
            out += run_lines(runs, w)
    pm_dir = os.path.join(root, "Tools", "tests", "postmortems")
    pms = sorted(f for f in os.listdir(pm_dir) if f.endswith(".md")) if os.path.isdir(pm_dir) else []
    recent = [f for f in pms if f[:10] >= since]
    out.append("post-mortems: %d since %s (Tools/tests/postmortems)%s" % (len(recent), since, (", last " + pms[-1]) if pms else ""))
    return "\n".join(out)


RESULT = re.compile(r'\bid=(\S+) test=(\S+) session="((?:[^"\\]|\\.)*)" result=(.*?) log=(\S+)$')


def backfill(path, logs_dir, lock, whys=None):
    """Result records for every queued run in the archived logs (Tools/tests/logs) not in the history yet, and an add
    record with its why where whys ({"<id>|<session>": (why, note)}, the transcript review) knows it. Returns how many runs."""
    recs = load(path)
    have = {(r.get("id"), r.get("session")) for r in recs if r.get("kind") == "result"}
    added = {(r.get("id"), r.get("session")) for r in recs if r.get("kind") == "add"}
    seen = {}
    for name in sorted(os.listdir(logs_dir)):
        if "testQueue" not in name:
            continue
        with open(os.path.join(logs_dir, name), encoding="utf-8", errors="replace") as f:
            for line in f:
                m = RESULT.search(line.strip())
                if m:
                    client = name[11:].split("-")[0]
                    seen[(m.group(1), client, m.group(3))] = (line.strip()[:16], m)
    new = []
    for (qid, client, _), (at, m) in sorted(seen.items(), key=lambda kv: kv[1][0]):
        session = re.sub(r"\\(.)", r"\1", m.group(3))
        key = "%s|%s" % (qid, session)  # (ids came back across sessions before 2026-12-10: keyed with the session)
        if whys and key in whys and (qid, session) not in added:
            why, note = whys[key]
            new.append({"kind": "add", "id": qid, "at": at, "session": session, "test": m.group(2), "args": "",
                        "why": why if why in WHYS else "unknown", "answers": note, "backfilled": True})
            added.add((qid, session))
        if (qid, session) in have:
            continue
        new.append({"kind": "result", "id": qid, "client": client, "at": at, "session": session, "test": m.group(2),
                    "result": m.group(4), "flags": flags_of(m.group(4)), "backfilled": True})
        have.add((qid, session))
    # (A result's add must come first for runs_of's order: write backfilled adds just before their results.)
    if new:
        append(path, new, lock)
    return len(new)
