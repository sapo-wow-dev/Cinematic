"""The bug list, Tools/bugs.md: one row per bug players could hit. /fixbug,
/checkup, /release and /support change it through this script, never by hand. From the
repo root:

    python -I Tools/bugs.py list [--p 1,2] [--all]
    python -I Tools/bugs.py add --p 2 --bug "..." [--client Forever] [--players "1 (2026-12-12, v2.1.54)"]
                                [--know "..."] [--next "..."] [--new]
    python -I Tools/bugs.py add --suspected --bug "..." [--new]
    python -I Tools/bugs.py seen B4 --when "2026-12-12, v2.1.54"
    python -I Tools/bugs.py set B4 [--p 1] [--bug ...] [--client ...] [--players ...] [--know ...] [--next ...]
    python -I Tools/bugs.py fixed B4 <commit>|uncommitted --searched "..." --where "..." --guard "test: Tools/..."
    python -I Tools/bugs.py ship v2.1.56
    python -I Tools/bugs.py close B4 --why "the player says it's gone"
    python -I Tools/bugs.py open B4 --p 2 [--know ...] [--next ...]
    python -I Tools/bugs.py fixes REF [REF2]
    python -I Tools/bugs.py check
    python -I Tools/bugs.py selftest

list   the open bugs, worst first; --p only those priorities; --all the fixed
       ones waiting on a player, the suspected and the closed too.
add    a new row. Refused when a row anywhere in the list looks like the same
       bug (it names it): use seen, set or open on that one, or --new when
       it really is another.
seen   one more player has it: their date and version join the row, the count
       goes up. Only on an open bug: a report of a fixed one is either an
       older version (nothing to do) or the fix didn't hold (open).
fixed  the fix is made: its commit, or "uncommitted" while it has none. Refused
       until the bug's two questions are answered (the user, 2027-01-02;
       how: .claude/skills/fixbug/two-questions.md):
         --searched  the mistake looked for, and where
         --where     where else it is: each place broken, safe (why) or not
                     checked (why); "nowhere else" when there is none
         --guard     what stops it coming back, "<kind>: <what>". Kinds, best
                     first: code, check, test (each names its file), then
                     note, none (each says "because ...")
       Kept in the list, so giving the commit later needs none of them again.
ship   run after the release's tag: each bug whose fix commit is in that tag
       leaves Open, to "Fix shipped" when a player reported it, else to
       Closed. One still "uncommitted", or with a commit not in the tag,
       stays and is named.
close  confirmed gone, not a bug, or a suspicion that came to nothing. Not a
       way around fixed: "Fixed ..." as the why of an open bug is refused.
open   back to Open, from any other part: a suspicion proved, a fix that didn't
       hold (its answers go too: what was meant to stop it didn't).
fixes  the commits REF..REF2 (default HEAD) that aren't "Dev:" and aren't in
       the list: read them for bugs fixed without a row.
check  the list is well formed and its commits are in the history. Exit 1 on a FAIL.

The list is public with the repo: no player names in it.
"""
import argparse
import datetime
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIST = os.path.join(ROOT, "Tools", "bugs.md")

# Each part of the list: its heading's first words and its table's columns
# (Suspected is a plain list: "- B12: text").
PARTS = {
    "open": ("## Open", ("#", "P", "State", "Bug", "Client", "Players", "What we know", "Next")),
    "shipped": ("## Fix shipped", ("#", "Bug", "Client", "Reported", "Fixed in")),
    "suspected": ("## Suspected", None),
    "closed": ("## Closed", ("#", "Bug", "Client", "Why", "Date")),
    "answers": ("## Where else, never again", ("#", "Searched", "Where else", "Never again")),
}
# The parts that hold bugs (the answers' rows are about bugs in these).
BUG_PARTS = ("open", "shipped", "suspected", "closed")
# A fixed bug's answers: column -> the option that gives it.
ANSWERS = {"Searched": "--searched", "Where else": "--where", "Never again": "--guard"}
RE_GUARD = re.compile(r"^(code|check|test|note|none): (.+)$")
RE_PATH = re.compile(r"[\w.\-/\\]+\.(?:lua|py|toc|xml|sh|txt)\b|Tools/hooks/[\w-]+")
RE_FILLER = re.compile(r"^(not checked|not known|to do|no idea|see above|n/?a)\W*$", re.I)
RE_ID = re.compile(r"^B\d+$")
RE_BULLET = re.compile(r"^- (B\d+): (.*)$")
RE_STATE = re.compile(r"^(open|fixed uncommitted|fixed [0-9a-f]{7,40})$")
RE_CELL = re.compile(r"(?<!\\)\|")
PRIORITIES = ("1", "2", "3", "4", "-")
# Words that say nothing about which bug it is.
COMMON = set("the and for with when while its it's not off has have had that this from under over too are was were "
             "still then they them than one out into onto after before shows show showing hidden".split())


class Refused(Exception):
    """What was asked doesn't fit the list; nothing is written."""


def git(*args):
    r = subprocess.run(["git"] + list(args), cwd=ROOT, capture_output=True, text=True, encoding="utf-8",
                       errors="replace")
    return r.returncode, r.stdout.strip()


class Git:
    """What the list asks git (the selftest has its own)."""

    def commit(self, ref):
        """Its short hash, or None."""
        code, out = git("rev-parse", "--verify", "-q", "--short=8", ref + "^{commit}")
        return out if code == 0 and out else None

    def inside(self, commit, ref):
        return git("merge-base", "--is-ancestor", commit, ref)[0] == 0

    def log(self, start, end):
        code, out = git("log", "--reverse", "--format=%h %s", "%s..%s" % (start, end))
        if code != 0:
            raise Refused("no such range: %s..%s" % (start, end))
        return [l.split(" ", 1) for l in out.splitlines()]

    def file(self, path):
        return os.path.isfile(os.path.join(ROOT, path))


def answer_problem(column, text, vcs):
    """What's wrong with one answer of a fixed bug, or None."""
    if RE_FILLER.match(text):
        return "says nothing"
    if column == "Searched":
        return None if len(text.split()) >= 3 else "say what was looked for and where"
    if column == "Where else":
        return None if len(text.split()) >= 2 else 'name the places, or "nowhere else"'
    m = RE_GUARD.match(text)
    if not m:
        return 'starts with its kind: "code: ", "check: ", "test: ", "note: " or "none: "'
    kind, what = m.groups()
    if kind in ("note", "none"):
        return None if re.search(r"\bbecause \w+ \w+", what) else '%s says why nothing better: "because ..."' % kind
    paths = RE_PATH.findall(what)
    if not paths:
        return "%s names its file" % kind
    gone = [p for p in paths if not vcs.file(p)]
    return "no such file (from the repo root): %s" % ", ".join(gone) if gone else None


def cells(line):
    return [c.strip().replace("\\|", "|") for c in RE_CELL.split(line.strip())[1:-1]]


def row_line(values):
    return "| " + " | ".join(clean(v).replace("|", "\\|") or "-" for v in values) + " |"


def clean(text):
    return " ".join(str(text).split())


def words(text):
    return {w for w in re.findall(r"[a-z0-9']{3,}", text.lower()) if w not in COMMON}


def same_bug(a, b):
    a, b = words(a), words(b)
    both = len(a & b)
    return both >= 3 and both >= 0.6 * min(len(a), len(b))


class Bugs:
    """The list's text, its rows read out of it; every other line stays as it is."""

    def __init__(self, text, vcs):
        self.vcs = vcs
        self.lines = text.replace("\r\n", "\n").split("\n")
        self.rows = {}  # part -> [dict by column name] ("#" and "Bug" in all)
        self.problems = []
        self.spans = {}  # part -> (first line, line after the last) of its rows
        for part, (heading, columns) in PARTS.items():
            self.read_part(part, heading, columns)

    def read_part(self, part, heading, columns):
        self.rows[part] = []
        at = [i for i, l in enumerate(self.lines) if l.startswith(heading)]
        if len(at) != 1:
            self.problems.append('%d headings "%s", not 1' % (len(at), heading))
            return
        end = next((i for i in range(at[0] + 1, len(self.lines)) if self.lines[i].startswith("## ")),
                   len(self.lines))
        if columns is None:
            found = [i for i in range(at[0], end) if RE_BULLET.match(self.lines[i])]
            first = found[0] if found else next(
                (i for i in range(at[0] + 1, end) if self.lines[i].startswith("- ")), end)
            last = first
            while last < end and RE_BULLET.match(self.lines[last]):
                ident, text = RE_BULLET.match(self.lines[last]).groups()
                self.rows[part].append({"#": ident, "Bug": text})
                last += 1
            if len(found) != last - first:
                self.problems.append("%s: its numbered lines aren't all together" % heading)
            self.spans[part] = (first, last)
            return
        head = next((i for i in range(at[0] + 1, end) if self.lines[i].startswith("|")), None)
        if head is None or tuple(cells(self.lines[head])) != columns:
            self.problems.append("%s: its table's columns aren't %s" % (heading, " | ".join(columns)))
            return
        last = head + 2
        while last < end and self.lines[last].startswith("|"):
            values = cells(self.lines[last])
            if len(values) != len(columns):
                self.problems.append("line %d: %d cells, not %d" % (last + 1, len(values), len(columns)))
            else:
                self.rows[part].append(dict(zip(columns, values)))
            last += 1
        self.spans[part] = (head + 2, last)

    def text(self):
        out = list(self.lines)
        for part, (first, last) in sorted(self.spans.items(), key=lambda s: -s[1][0]):
            columns = PARTS[part][1]
            out[first:last] = [row_line([r.get(c, "") for c in columns]) if columns
                               else "- %s: %s" % (r["#"], clean(r["Bug"])) for r in self.rows[part]]
        return "\n".join(out)

    def bugs(self):
        """Every bug, with its part."""
        return [(part, r) for part in BUG_PARTS for r in self.rows[part]]

    def find(self, ident):
        for part, r in self.bugs():
            if r["#"] == ident.upper():
                return part, r
        raise Refused("no bug %s in the list" % ident)

    def answers(self, ident):
        """A fixed bug's two questions, answered, or None."""
        return next((r for r in self.rows["answers"] if r["#"] == ident), None)

    def open_row(self, ident):
        part, r = self.find(ident)
        if part != "open":
            raise Refused("%s isn't open, it's under \"%s\": bugs.py open %s first if it's back or proved"
                          % (r["#"], PARTS[part][0][3:], r["#"]))
        return r

    def next_id(self):
        return "B%d" % (1 + max([int(r["#"][1:]) for _, r in self.bugs()
                                 if RE_ID.match(r["#"])] or [0]))

    def put_open(self, row):
        """Into Open, after the last row of its priority or a worse one ("-" is last)."""
        rows, rank = self.rows["open"], PRIORITIES.index(row["P"])
        at = max([i + 1 for i, r in enumerate(rows)
                  if r["P"] in PRIORITIES and PRIORITIES.index(r["P"]) <= rank] or [0])
        rows.insert(at, row)

    # The commands: each changes the rows and returns what it says.

    def add(self, bug, p=None, client="?", players="0", know="", next_="", suspected=False, new=False):
        if not clean(bug):
            raise Refused("--bug is empty")
        if not new:
            like = [(part, r) for part, r in self.bugs() if same_bug(bug, r["Bug"])]
            if like:
                raise Refused("looks like one already in the list (--new if it's another):\n" + "\n".join(
                    "  %s (%s) %s" % (r["#"], PARTS[part][0][3:], r["Bug"]) for part, r in like))
        ident = self.next_id()
        if suspected:
            self.rows["suspected"].append({"#": ident, "Bug": bug})
            return "%s added under Suspected" % ident
        need_priority(p)
        need_players(players)
        self.put_open({"#": ident, "P": p, "State": "open", "Bug": bug, "Client": client, "Players": players,
                       "What we know": know, "Next": next_})
        return "%s added, priority %s" % (ident, p)

    def seen(self, ident, when):
        r = self.open_row(ident)
        n = count(r["Players"])
        m = re.match(r"^\d+\s*\((.*)\)(.*)$", r["Players"])
        rest = re.sub(r"^\d+[\s;]*", "", r["Players"])
        was, after = (m.group(1), m.group(2)) if m else (rest, "")
        r["Players"] = "%d (%s)%s" % (n + 1, "; ".join(x for x in (was, when) if x), after)
        return "%s: %d player%s now" % (r["#"], n + 1, "" if n == 0 else "s")

    def set(self, ident, **fields):
        r = self.open_row(ident)
        fields = {k: v for k, v in fields.items() if v is not None}
        if not fields:
            raise Refused("nothing to set")
        if "Players" in fields:
            need_players(fields["Players"])
        if "P" in fields:
            need_priority(fields["P"])
        r.update(fields)
        if "P" in fields:
            self.rows["open"].remove(r)
            self.put_open(r)
        return "%s: %s set" % (r["#"], ", ".join(fields))

    def fixed(self, ident, commit, searched=None, where=None, guard=None):
        r = self.open_row(ident)
        if commit != "uncommitted":
            short = self.vcs.commit(commit)
            if not short:
                raise Refused("no such commit: %s" % commit)
            commit = short
        kept = self.answers(r["#"])
        now, wrong = dict(kept or {"#": r["#"]}), []
        for (column, option), given in zip(ANSWERS.items(), (searched, where, guard)):
            if given is not None:
                now[column] = clean(given)
                problem = answer_problem(column, now[column], self.vcs)
            else:
                problem = None if now.get(column) else "missing"
            if problem:
                wrong.append("  %s (%s): %s" % (option, column, problem))
        if wrong:
            raise Refused("%s isn't fixed until its two questions are answered: where else is this an issue, and what "
                          "stops it coming back? (how: .claude/skills/fixbug/two-questions.md)\n%s"
                          % (r["#"], "\n".join(wrong)))
        if kept:
            kept.update(now)
        else:
            self.rows["answers"].insert(0, now)
        r["State"] = "fixed " + commit
        return "%s: fixed %s" % (r["#"], commit)

    def ship(self, version, today):
        if not re.match(r"^v\d+\.\d+\.\d+$", version) or not self.vcs.commit(version):
            raise Refused("no such release tag: %s" % version)
        said, left = [], []
        for r in list(self.rows["open"]):
            if not r["State"].startswith("fixed "):
                continue
            commit = r["State"].split(" ", 1)[1]
            if commit == "uncommitted":
                left.append("%s stays open: its fix has no commit here (bugs.py fixed %s <commit>, then ship again): %s"
                            % (r["#"], r["#"], r["Bug"]))
                continue
            if not self.vcs.inside(commit, version):
                left.append("%s stays open: its fix %s isn't in %s: %s" % (r["#"], commit, version, r["Bug"]))
                continue
            self.rows["open"].remove(r)
            done = "%s (%s)" % (version, commit)
            if count(r["Players"]) > 0:
                self.rows["shipped"].insert(0, {"#": r["#"], "Bug": r["Bug"], "Client": r["Client"],
                                                "Reported": r["Players"], "Fixed in": done})
                said.append("%s shipped, waiting on the player: %s" % (r["#"], r["Bug"]))
            else:
                self.close_row(r, "Fixed in " + done + ", no player reported it", today)
                said.append("%s shipped and closed, no player had reported it: %s" % (r["#"], r["Bug"]))
        return "\n".join(said + left + ["ship %s: %d moved, %d fixed but not in it" % (version, len(said), len(left))])

    def close_row(self, r, why, today):
        self.rows["closed"].insert(0, {"#": r["#"], "Bug": r["Bug"], "Client": r.get("Client", "?"), "Why": why,
                                       "Date": today})

    def close(self, ident, why, today):
        part, r = self.find(ident)
        if part == "closed":
            raise Refused("%s is closed already" % r["#"])
        if not clean(why):
            raise Refused("--why is empty")
        if part != "shipped" and re.match(r"\W*fixed\b", why, re.I) and not self.answers(r["#"]):
            raise Refused("%s: a bug we fixed goes through bugs.py fixed (open it first if it's only suspected), then "
                          "ship. Not our fix? Start --why with whose it was" % r["#"])
        self.rows[part].remove(r)
        if r.get("Fixed in"):
            why = "%s. Fixed in %s" % (why.rstrip("."), r["Fixed in"])
        self.close_row(r, why, today)
        return "%s closed" % r["#"]

    def reopen(self, ident, p, know=None, next_=None):
        part, r = self.find(ident)
        if part == "open":
            raise Refused("%s is open already" % r["#"])
        need_priority(p)
        was = {"shipped": "Came back: the fix in %s didn't hold" % r.get("Fixed in"),
               "closed": "Was closed: %s" % r.get("Why"), "suspected": ""}[part]
        players = r.get("Reported", "0")
        kept = self.answers(r["#"])
        if kept:  # (The next fix answers again: this guard let it back.)
            self.rows["answers"].remove(kept)
            was += ". Its guard didn't stop it: %s" % kept["Never again"]
        self.rows[part].remove(r)
        self.put_open({"#": r["#"], "P": p, "State": "open", "Bug": r["Bug"], "Client": r.get("Client", "?"),
                       "Players": players if re.match(r"^\d", players) and not re.match(r"^\d{4}-", players)
                       else "1 (%s)" % players,
                       "What we know": ". ".join(x.rstrip(".") for x in (was, know or "") if x), "Next": next_ or ""})
        return "%s open again, priority %s" % (r["#"], p)

    def unlisted(self, start, end):
        """The commits players get that no row names."""
        text = self.text()
        return [(h, s) for h, s in self.vcs.log(start, end)
                if not s.startswith("Dev:") and h[:7] not in text]

    def listing(self, only=None, everything=False):
        out = []
        for r in self.rows["open"]:
            if only and r["P"] not in only:
                continue
            out.append("%-4s P%s  %-16s %s [%s, players: %s]%s" % (
                r["#"], r["P"], r["State"], r["Bug"], r["Client"], r["Players"],
                ("" if r["Next"] == "-" else "\n        next: " + r["Next"])
                + ("\n        fixed before the two questions were asked: where else, never again"
                   if r["State"] != "open" and not self.answers(r["#"]) else "")))
        waiting = sum(1 for r in self.rows["open"] if r["State"] != "open" and (not only or r["P"] in only))
        out.append("%d open, %d of them fixed and waiting for a release" % (len(out), waiting))
        if everything:
            for part, what in (("shipped", "Fixed in"), ("suspected", None), ("closed", "Why")):
                out.append("\n%s (%d)" % (PARTS[part][0][3:], len(self.rows[part])))
                out += ["%-4s %s%s" % (r["#"], r["Bug"], " [%s]" % r[what] if what else "") for r in self.rows[part]]
        return "\n".join(out)

    def check(self):
        fails = list(self.problems)
        seen = set()
        for part, r in self.bugs():
            if not RE_ID.match(r["#"]):
                fails.append('%s: "%s" isn\'t a number like B12' % (PARTS[part][0], r["#"]))
            elif r["#"] in seen:
                fails.append("%s is in the list twice" % r["#"])
            seen.add(r["#"])
        answered = set()
        for r in self.rows["answers"]:
            if r["#"] not in seen or r["#"] in answered:
                fails.append("%s: answers for %s" % (r["#"], "no bug in the list" if r["#"] not in seen else
                                                     "it twice"))
            answered.add(r["#"])
            fails += ["%s: no answer under %s" % (r["#"], c) for c in ANSWERS if r[c] in ("", "-")]
        for r in self.rows["open"]:
            if r["P"] not in PRIORITIES:
                fails.append('%s: priority "%s"' % (r["#"], r["P"]))
            if count(r["Players"]) is None:
                fails.append('%s: Players doesn\'t start with a count: "%s"' % (r["#"], r["Players"]))
            if not RE_STATE.match(r["State"]):
                fails.append('%s: state "%s" (open, fixed <commit> or fixed uncommitted)' % (r["#"], r["State"]))
            elif r["State"] not in ("open", "fixed uncommitted"):
                commit = r["State"].split(" ", 1)[1]
                if not self.vcs.commit(commit) or not self.vcs.inside(commit, "HEAD"):
                    fails.append("%s: its fix %s isn't in the history (rebased? give its new commit)"
                                 % (r["#"], commit))
        for r in self.rows["shipped"]:
            if not re.match(r"^v\d+\.\d+\.\d+", r["Fixed in"]):
                fails.append('%s: Fixed in doesn\'t start with a version: "%s"' % (r["#"], r["Fixed in"]))
        return fails


def count(players):
    m = re.match(r"^(\d+)(?![\d-])", players)
    return int(m.group(1)) if m else None


def need_players(players):
    if count(players) is None:
        raise Refused('--players starts with a count: "1 (2026-12-12, v2.1.54)"')


def need_priority(p):
    if p not in PRIORITIES:
        raise Refused("--p is one of %s" % ", ".join(PRIORITIES))


def load():
    try:
        with open(LIST, encoding="utf-8", newline="") as f:
            text = f.read()
    except OSError:
        sys.exit("bugs: no %s" % LIST)
    return text, Bugs(text, Git())


def save(old, bugs):
    text = bugs.text()
    if "\r\n" in old:
        text = text.replace("\n", "\r\n")
    tmp = LIST + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="") as f:
        f.write(text)
    os.replace(tmp, LIST)


SAMPLE = """# Bug list

Some words | with a bar.

## Open

| # | P | State | Bug | Client | Players | What we know | Next |
|---|---|---|---|---|---|---|---|
| B1 | 1 | open | Opening the Minimap page froze the game | Forever | 0 (our tests) | a \\| b | look |
| B2 | 2 | fixed aaaaaaa1 | Glow on quest objects blocked in a fight | Forever | 1 (2026-12-12, v2.1.54) | x | ship |
| B3 | 4 | fixed bbbbbbb2 | Portrait bars sit too low | Forever | 0 | x | ship |
| B4 | 4 | fixed uncommitted | Why window says not on screen | both | 1 | x | ship |
| B5 | 4 | fixed ccccccc3 | Letterbox leaves a gap on ultrawide | both | 2 | x | ship |

## Fix shipped, not confirmed by the player

| # | Bug | Client | Reported | Fixed in |
|---|---|---|---|---|
| B6 | Chat comes up for messages in another tab | Forever | 2026-11-23 | v2.1.28 |

## Suspected, seen only by us

Read from the code.

- B7: A measuring nameplate is never freed
- Not a bug, a note.

## Closed

| # | Bug | Client | Why | Date |
|---|---|---|---|---|

## Where else, never again

| # | Searched | Where else | Never again |
|---|---|---|---|
| B5 | letterbox heights, both clients | nowhere else | test: Tools/offline/a.lua |

## Where bugs have clustered

| Area | All |
|---|---|
| Chat | 51 |
"""


class FakeGit:
    commits = {"aaaaaaa1": 1, "bbbbbbb2": 2, "v1.0.1": 3, "ccccccc3": 4, "HEAD": 5}

    def commit(self, ref):
        return ref if ref in self.commits else None

    def inside(self, commit, ref):
        return self.commits[commit] <= self.commits[ref]

    def file(self, path):
        return path in ("Tools/offline/a.lua", "Core.lua", "Tools/hooks/pre-commit")

    def log(self, start, end):
        return [["aaaaaaa1", "Quests: glow"], ["ddddddd4", "Dev: a test"], ["eeeeeee5", "Chat: no longer jumps"]]


def selftest():
    fails = []

    def check(name, cond):
        print("%s  %s" % ("PASS" if cond else "FAIL", name))
        if not cond:
            fails.append(name)

    def fresh(text=SAMPLE):
        return Bugs(text, FakeGit())

    def refused(fn, *args, **kw):
        try:
            fn(*args, **kw)
        except Refused as e:
            return str(e) or "refused"
        return None

    def ids(b, part):
        return [r["#"] for r in b.rows[part]]

    b = fresh()
    check("read and written back: the same text, a bar in a cell too", b.text() == SAMPLE)
    check("windows line ends read the same", fresh(SAMPLE.replace("\n", "\r\n")).text() == SAMPLE)
    check("a good list has no problem", b.check() == [])

    b.add("Minimap button gone after a raid", p="2", client="retail", players="1 (2026-12-12)")
    check("add: the next number, after the last of its priority", ids(b, "open")[:3] == ["B1", "B2", "B8"])
    again = fresh(b.text())
    check("add: the new row reads back, the rest untouched",
          again.find("b8")[1]["Client"] == "retail" and again.check() == []
          and "| Chat | 51 |" in b.text() and "- Not a bug, a note." in b.text())
    for part, text in (("open", "Minimap page froze the game on opening"),
                       ("shipped", "Chat comes up, messages in another tab"),
                       ("suspected", "measuring nameplate never freed")):
        check("add: the same bug under %s is refused and named" % part,
              ids(fresh(), part)[0 if part != "open" else 0] in (refused(fresh().add, text, p="1") or ""))
    check("add: --new takes it anyway", refused(fresh().add, "Minimap page froze the game", p="1", new=True) is None)
    check("add: another bug in the same area isn't refused",
          refused(fresh().add, "Minimap blips vanish indoors", p="3") is None)
    check("add: no priority, refused", refused(fresh().add, "Loot window jumps sideways") is not None)
    check("add: players with no count, refused",
          refused(fresh().add, "Loot window jumps sideways", p="3", players="2026-12-12") is not None)
    b = fresh()
    b.add("Dots flicker on raid frames", suspected=True)
    check("add --suspected: in its list, before the note", "B8: Dots flicker on raid frames\n- Not a bug" in b.text())
    b = fresh()
    b.add("A pipe | in\na text", p="3")
    check("a bar and a line break in a text don't break the table",
          fresh(b.text()).find("B8")[1]["Bug"] == "A pipe | in a text" and fresh(b.text()).check() == [])

    b = fresh()
    b.seen("B2", "2026-12-13, v2.1.55")
    b.seen("B4", "2026-12-13")
    check("seen: the count goes up, the dates are kept",
          b.find("B2")[1]["Players"] == "2 (2026-12-12, v2.1.54; 2026-12-13, v2.1.55)"
          and b.find("B4")[1]["Players"] == "2 (2026-12-13)")
    check("seen: a shipped one is refused, says how to reopen", "open B6" in (refused(b.seen, "B6", "x") or ""))
    b.set("B4", P="1")
    check("set: a new priority moves the row", ids(b, "open") == ["B1", "B4", "B2", "B3", "B5"])
    check("set: nothing given, refused", refused(b.set, "B4", P=None) is not None)
    good = {"searched": "every page's first open", "where": "nowhere else", "guard": "test: Tools/offline/a.lua, 1 | 2"}
    check("fixed: an unknown commit is refused", "commit" in (refused(b.fixed, "B1", "nope", **good) or ""))
    said = refused(b.fixed, "B1", "uncommitted") or ""
    check("fixed: no answers, refused, each named", all(o in said for o in ANSWERS.values())
          and b.find("B1")[1]["State"] == "open" and b.answers("B1") is None)
    for name, option, bad in (
            ("an empty search", "searched", " "), ("a search that says nothing", "searched", "n/a"),
            ("a place not looked at", "where", "not checked"), ("a guard of no kind", "guard", "be careful next time"),
            ("a test with no file", "guard", "test: an offline one"),
            ("a test that isn't there", "guard", "test: Tools/offline/gone.lua"),
            ("one file of two that isn't there", "guard", "code: Core.lua, Gone.lua"),
            ("a note with no reason", "guard", "note: in the engine rules"), ("none with no reason", "guard", "none: no")):
        said = refused(fresh().fixed, "B1", "uncommitted", **dict(good, **{option: bad})) or ""
        check("fixed: %s is refused, only that one named" % name, said.count("\n") == 1 and "--" + option in said)
    for guard in ("code: Core.lua:12 takes no nil", "check: Tools/hooks/pre-commit runs it",
                  "none: because the game gives no sign of it"):
        check('fixed: "%s" will do' % guard,
              refused(fresh().fixed, "B1", "uncommitted", **dict(good, guard=guard)) is None)
    b.fixed("B1", "uncommitted", **good)
    check("fixed: uncommitted, its answers kept", b.find("B1")[1]["State"] == "fixed uncommitted" and b.check() == []
          and fresh(b.text()).answers("B1")["Never again"] == good["guard"])
    b = fresh(b.text())
    b.fixed("B1", "aaaaaaa1")
    check("fixed: the commit later needs no answers again", b.find("B1")[1]["State"] == "fixed aaaaaaa1"
          and len(b.rows["answers"]) == 2)
    b.fixed("B1", "aaaaaaa1", where="Minimap page: broken, fixed too")
    check("fixed: one answer can be changed alone", b.answers("B1")["Where else"].startswith("Minimap")
          and b.answers("B1")["Searched"] == good["searched"] and len(b.rows["answers"]) == 2)
    b.ship("v1.0.1", "2026-12-12")
    check("ship: the answers stay", b.find("B1")[0] == "closed" and b.answers("B1") and fresh(b.text()).check() == [])
    b.reopen("B1", "1")
    check("open: came back, its answers go and the guard that let it is said", b.answers("B1") is None
          and "a.lua" in b.find("B1")[1]["What we know"] and refused(b.fixed, "B1", "uncommitted") is not None)
    check("close: an open or suspected bug we fixed goes through fixed",
          refused(fresh().close, "B1", "Fixed in aaaaaaa1", "x") is not None
          and refused(fresh().close, "B7", "fixed", "x") is not None
          and refused(fresh().close, "B1", "the game's patch fixed it", "x") is None)
    check("list: a fix from before the questions says so", fresh().listing().count("two questions") == 3)
    check("fixed rows from before the questions pass the check and ship", fresh().check() == [])

    b = fresh()
    said = b.ship("v1.0.1", "2026-12-12")
    check("ship: reported by a player -> Fix shipped, version and commit",
          b.find("B2")[0] == "shipped" and b.find("B2")[1]["Fixed in"] == "v1.0.1 (aaaaaaa1)"
          and b.find("B2")[1]["Reported"] == "1 (2026-12-12, v2.1.54)")
    check("ship: no player -> Closed", b.find("B3")[0] == "closed" and "v1.0.1" in b.find("B3")[1]["Why"])
    check("ship: uncommitted, or a commit after the tag, stays open and is named",
          ids(b, "open") == ["B1", "B4", "B5"] and "B4 stays" in said and "B5 stays" in said)
    check("ship: run again, nothing moves", "0 moved" in b.ship("v1.0.1", "2026-12-12"))
    check("ship: the list still reads back well", fresh(b.text()).check() == [] and fresh(b.text()).text() == b.text())
    check("ship: no such tag, refused", refused(b.ship, "v9.9.9", "x") is not None)

    b.reopen("B2", "1", know="again on v1.0.1")
    check("open: a fix that didn't hold is open again, with what it was",
          b.find("B2")[1]["State"] == "open" and "v1.0.1" in b.find("B2")[1]["What we know"])
    b.reopen("B6", "3")
    check("open: a row with only dates gets a count", b.find("B6")[1]["Players"] == "1 (2026-11-23)")
    b.reopen("B7", "3")
    check("open: a suspicion proved, no player yet", b.find("B7")[1]["Players"] == "0" and b.check() == [])
    b = fresh()
    b.close("B6", "the player says it's gone", "2026-12-12")
    check("close: the version it was fixed in is kept", b.find("B6")[0] == "closed"
          and "v2.1.28" in b.find("B6")[1]["Why"] and ids(b, "shipped") == [])
    check("close: twice, refused", refused(b.close, "B6", "x", "x") is not None)
    check("the empty parts still take a row", fresh(b.text()).check() == []
          and refused(fresh(b.text()).ship, "v1.0.1", "2026-12-12") is None)
    b = fresh()
    b.close("B7", "freed after all", "2026-12-12")
    b.add("Dots flicker on raid frames", suspected=True)
    check("an emptied Suspected takes a new line, above its note",
          "- B8: Dots flicker on raid frames\n- Not a bug" in b.text())

    check("fixes: not Dev:, not one the list names",
          fresh().unlisted("v1", "HEAD") == [("eeeeeee5", "Chat: no longer jumps")])
    check("list --p", "B2" in fresh().listing(["2"]) and "B1" not in fresh().listing(["2"]))
    for name, old, new in (
            ("a number twice", "| B3 | 4", "| B2 | 4"), ("a state no one knows", "| open |", "| maybe |"),
            ("a fix not in the history", "fixed ccccccc3", "fixed fffffff9"), ("a missing cell", "| x | ship |", "| x |"),
            ("a missing part", "## Closed", "## Gone"), ("answers for no bug", "| B5 | letterbox", "| B99 | letterbox"),
            ("an empty answer", "| nowhere else |", "| - |"), ("a shipped row with no version", "v2.1.28", "soon")):
        check("check finds %s" % name, fresh(SAMPLE.replace(old, new, 1)).check() != [])
    print("bugs selftest: %s" % ("all passed" if not fails else "%d FAILED" % len(fails)))
    return not fails


def parse(argv):
    ap = argparse.ArgumentParser(prog="bugs.py")
    sub = ap.add_subparsers(dest="cmd", required=True)

    def command(name, *args, fields=()):
        s = sub.add_parser(name)
        for a in args:
            s.add_argument(a)
        for f in fields:
            s.add_argument("--" + f, dest=f + "_" if f == "next" else f)
        return s

    s = command("list", fields=("p",))
    s.add_argument("--all", action="store_true")
    s = command("add", fields=("p", "bug", "client", "players", "know", "next"))
    s.add_argument("--suspected", action="store_true")
    s.add_argument("--new", action="store_true")
    command("seen", "id").add_argument("--when", required=True)
    command("set", "id", fields=("p", "bug", "client", "players", "know", "next"))
    command("fixed", "id", "commit", fields=("searched", "where", "guard"))
    command("ship", "version")
    command("close", "id").add_argument("--why", required=True)
    command("open", "id", fields=("p", "know", "next"))
    command("fixes", "start").add_argument("end", nargs="?", default="HEAD")
    command("check")
    command("selftest")
    return ap.parse_args(argv)


def main():
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(encoding="utf-8")
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(2)
    a = parse(sys.argv[1:])
    if a.cmd == "selftest":
        sys.exit(0 if selftest() else 1)
    old, bugs = load()
    fails = bugs.check()
    if a.cmd == "check":
        for f in fails:
            print("FAIL  " + f)
        print("bug list: %s" % ("%d FAILED" % len(fails) if fails else "all passed, %d open" % len(bugs.rows["open"])))
        sys.exit(1 if fails else 0)
    if bugs.problems:  # (A part it can't read: writing could lose rows.)
        sys.exit("bugs: the list can't be read, nothing done:\n  " + "\n  ".join(bugs.problems))
    today = datetime.date.today().isoformat()
    try:
        if a.cmd == "list":
            print(bugs.listing(a.p.split(",") if a.p else None, a.all))
            return
        if a.cmd == "fixes":
            found = bugs.unlisted(a.start, a.end)
            for h, s in found:
                print("%s %s" % (h, s))
            print("%d commits no row names, %s..%s" % (len(found), a.start, a.end))
            return
        if a.cmd == "add":
            said = bugs.add(a.bug or "", a.p, a.client or "?", a.players or "0", a.know or "", a.next_ or "",
                            a.suspected, a.new)
        elif a.cmd == "seen":
            said = bugs.seen(a.id, a.when)
        elif a.cmd == "set":
            said = bugs.set(a.id, **{"P": a.p, "Bug": a.bug, "Client": a.client, "Players": a.players,
                                     "What we know": a.know, "Next": a.next_})
        elif a.cmd == "fixed":
            said = bugs.fixed(a.id, a.commit, a.searched, a.where, a.guard)
        elif a.cmd == "ship":
            said = bugs.ship(a.version, today)
        elif a.cmd == "close":
            said = bugs.close(a.id, a.why, today)
        else:
            said = bugs.reopen(a.id, a.p, a.know, a.next_)
    except Refused as e:
        sys.exit("bugs: " + str(e))
    save(old, bugs)
    print(said)


if __name__ == "__main__":
    main()
