"""The release audit: the code that ships, last release -> this one. From the
repo root:

    python -I Tools/release-audit.py areas [REF [NEW]] [--out DIR]
    python -I Tools/release-audit.py impact [REF [NEW]]
    python -I Tools/release-audit.py base
    python -I Tools/release-audit.py snapshot
    python -I Tools/release-audit.py since [SNAPSHOT]
    python -I Tools/release-audit.py selftest

REF is the last release (default: the latest tag), NEW a commit (default: the
working tree, untracked files too). Only what players get counts: the files
Cinematic.toc loads, the TOC itself and Bindings.xml (not Dev/, Tools/, docs/;
Locales/ only in the impact scan: translations are the release's step 5).

areas    the shipped files changed since REF, grouped by area folder (root
         files: "Core"), a big area cut in parts of about 2500 changed
         lines, each part's files and +/- counts. With --out, one diff file
         per part (8 lines of context, new and untracked files whole, the
         commits since REF that touched it at the top) for a reviewer each.
         Every commit since the tag is in it, not only what's uncommitted:
         commits made between releases were never reviewed by one.
base     where the release audit starts: the end of the last checkup
         (/checkup, Tools/checkups.md) when it is since the latest
         tag and still in this branch's history, else the tag. Line 1 is
         the ref alone; then which checkup, and every finding still open
         and flag still to decide from the checkups since the tag. A
         checkup's end may be a snapshot (below): it counts while the commit
         it was taken on is still in the history.
snapshot the working tree as it is now (uncommitted and untracked files too,
         .gitignore'd ones not) saved as a commit on top of HEAD, kept by
         refs/checkups/<hash> (local, never pushed). /checkup ends with one:
         it is what the checkup read and checked, so the release diffs from
         it (areas, impact) and reads only what came after. Built in a copy
         of the index: the shared one is never touched. Prints the hash.
since    what changed in the working tree since SNAPSHOT (default: the last
         checkup's end), Tools/checkups.md and Tools/bugs.md left out (the
         checkup commits them after its snapshot). Last line: "since <hash>: unchanged" or
         "since <hash>: N files changed"; "stale" when its commit left the
         history (a rebase) and the release starts from the tag again.
impact  what this release could change for players who already have it,
         beyond their saved settings (Tools/upgrade-check.py does those):
           LABEL GONE    player text (L["..."]) the old code shows and the
                         new doesn't: a renamed or removed option, page or
                         message (guides, videos, /cine find, muscle memory);
           PAGE          a settings page added or gone (RegisterSubpage);
           COMMAND       a /cine word added or gone (Slash.lua);
           BINDING       a key binding added or gone (Bindings.xml): a gone
                         one loses the key players set;
           CVAR          a game setting Cinematic now touches, or no longer
                         does, and each new write of one (Tools/cvarcheck.py;
                         its ledger, Tools/cvars-owned.txt, says how the
                         player's own gets back);
           TOC           a file the player copy loads added or gone, or a
                         ## header (SavedVariables, Interface) changed;
           HOOK          a new hook on a game function or frame (taint,
                         other addons, behavior in fights);
           LOAD          more busy-event handlers or OnUpdates than before
                         (CPU in fights, raids, cities).
         Each line is a flag for the review to judge (meant, and what the
         player sees; or a finding), never an error. Exit 0.
"""
import collections
import difflib
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "Tools"))
import cvarcheck  # noqa: E402
TOC = "Cinematic.toc"
EXTRA = ("Cinematic.toc", "Bindings.xml")
CHECKUPS = "Tools/checkups.md"
RE_CHECKUP = re.compile(r"^## (\d{4}-\d{2}-\d{2}) (\S+)\.\.(\S+)\s*$")
RE_ITEM = re.compile(r"^- \[(finding|flag) ([^\]]+)\]")
PART_LINES = 2500
CONTEXT = 8
# Events that fire many times a second in fights, raids and cities.
BUSY = ("COMBAT_LOG_EVENT_UNFILTERED", "UNIT_AURA", "UNIT_HEALTH", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT",
        "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_COMBAT",
        "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES",
        "ACTIONBAR_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_STATE", "BAG_UPDATE", "UNIT_THREAT_LIST_UPDATE",
        "CURSOR_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_SOFT_INTERACT_CHANGED", "UNIT_TARGET")

RE_L = re.compile(r'\bL\["((?:[^"\\]|\\.)*)"\]')
RE_PAGE = re.compile(r'RegisterSubpage\([^,()]*,\s*"([^"]+)"')
RE_CMD = re.compile(r'\b(?:cmd|sub)\s*==\s*"([^"]+)"')
RE_BIND = re.compile(r'<Binding\s+name="([^"]+)"')
RE_HOOK = re.compile(r'hooksecurefunc\(\s*([^,()]+?)\s*(?:,\s*"([^"]+)")?\s*,')
RE_EVENT = re.compile(r'RegisterEvent\(\s*"([A-Z_]+)"')
RE_UNIT_EVENT = re.compile(r'RegisterUnitEvent\(\s*"([A-Z_]+)"')
RE_ONUPDATE = re.compile(r'SetOnUpdate\(|HookOnUpdate\(|SetScript\(\s*"OnUpdate"\s*,\s*[^n]')


def git(*args):
    r = subprocess.run(["git"] + list(args), cwd=ROOT, capture_output=True, text=True, encoding="utf-8",
                       errors="replace")
    return r.returncode, r.stdout


class Tree:
    """Files at a commit (ref) or in the working tree (ref None)."""

    def __init__(self, ref=None):
        self.ref = ref

    def read(self, path):
        if self.ref is None:
            try:
                with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace") as f:
                    return f.read()
            except OSError:
                return None
        code, out = git("show", "%s:%s" % (self.ref, path))
        return out if code == 0 else None


class Fake:
    """A tree from a dict (the selftest)."""

    def __init__(self, files):
        self.files = files

    def read(self, path):
        return self.files.get(path)


def toc_files(text):
    out = []
    for line in (text or "").splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            out.append(line.replace("\\", "/"))
    return out


def shipped(tree):
    return toc_files(tree.read(TOC)) + [p for p in EXTRA if tree.read(p) is not None]


def area_of(path):
    return path.split("/")[0] if "/" in path else "Core"


def latest_tag():
    _, out = git("tag", "--sort=-v:refname")
    tags = out.split()
    if not tags:
        sys.exit("release-audit: no tag to start from; give a ref")
    return tags[0]


def changed_files(old, new):
    """(path, old text, new text) of each shipped file that differs, Locales left out."""
    out = []
    for path in sorted(set(shipped(old)) | set(shipped(new))):
        if path.startswith("Locales/"):
            continue
        a, b = old.read(path), new.read(path)
        if (a or "").replace("\r\n", "\n") != (b or "").replace("\r\n", "\n"):
            out.append((path, a, b))
    return out


def file_diff(path, a, b):
    a = (a or "").replace("\r\n", "\n").splitlines(keepends=True)
    b = (b or "").replace("\r\n", "\n").splitlines(keepends=True)
    lines = list(difflib.unified_diff(a, b, "a/" + path, "b/" + path, n=CONTEXT))
    plus = sum(1 for l in lines if l.startswith("+") and not l.startswith("+++"))
    minus = sum(1 for l in lines if l.startswith("-") and not l.startswith("---"))
    return "".join(l if l.endswith("\n") else l + "\n" for l in lines), plus, minus


def parts(changed):
    """Areas, each cut in parts of about PART_LINES changed lines: [(name, [(path, diff, +, -)])]."""
    by_area = collections.OrderedDict()
    for path, a, b in changed:
        diff, plus, minus = file_diff(path, a, b)
        by_area.setdefault(area_of(path), []).append((path, diff, plus, minus))
    out = []
    for area, files in by_area.items():
        chunks, cur, size = [], [], 0
        for f in files:
            if cur and size + f[2] + f[3] > PART_LINES:
                chunks.append(cur)
                cur, size = [], 0
            cur.append(f)
            size += f[2] + f[3]
        chunks.append(cur)
        for i, chunk in enumerate(chunks):
            out.append(("%s-%d" % (area, i + 1) if len(chunks) > 1 else area, chunk))
    return out


def parse_checkups(text):
    """[{date, start, end, items: [(kind, status, line)]}] in file order."""
    out = []
    for line in (text or "").splitlines():
        m = RE_CHECKUP.match(line)
        if m:
            out.append({"date": m.group(1), "start": m.group(2), "end": m.group(3), "items": []})
            continue
        m = RE_ITEM.match(line)
        if m and out:
            out[-1]["items"].append((m.group(1), m.group(2).strip(), line[2:]))
    return out


def checkup_base(checkups, tag, is_ancestor, is_snapshot=lambda ref: False):
    """(ref to audit from, that checkup or None, still-open items of every checkup since the tag)."""
    # (A checkup ending at the tag's own commit counts: a release writes what it
    # leaves open there, so it reaches the next release. 2026-12-09, v2.1.49.)
    # A snapshot end is never in HEAD's history itself: the commit it was taken
    # on is what has to be (2026-12-10, /checkup reads the uncommitted work too).
    def on(ref):
        return ref + "^" if is_snapshot(ref) else ref

    since = [c for c in checkups if is_ancestor(tag, on(c["end"])) and is_ancestor(on(c["end"]), "HEAD")]
    pending = [(c["date"], i[2]) for c in since for i in c["items"]
               if (i[0], i[1]) in (("finding", "open"), ("flag", "ask"))]
    if not since:
        return tag, None, pending
    return since[-1]["end"], since[-1], pending


def git_is_ancestor(a, b):
    return subprocess.run(["git", "merge-base", "--is-ancestor", a, b], cwd=ROOT,
                          capture_output=True).returncode == 0


SNAPSHOT_SUBJECT = "checkup snapshot"
# (Both are written after the checkup's snapshot, by the checkup itself.)
SKIP_SINCE = (CHECKUPS, "Tools/bugs.md")


def since_lines(name_status):
    """git diff --name-status lines that count as a change since a checkup."""
    return [l for l in name_status.splitlines() if l.split("\t", 1)[-1] not in SKIP_SINCE]


def git_is_snapshot(ref):
    code, out = git("log", "-1", "--format=%s", ref, "--")
    return code == 0 and out.startswith(SNAPSHOT_SUBJECT)


def worktree_tree():
    """The working tree as a git tree id, built in a copy of the index (the shared one untouched)."""
    _, index = git("rev-parse", "--git-path", "index")
    index = os.path.join(ROOT, index.strip())
    tmp_dir = os.path.join(ROOT, "Tools", ".cache")
    os.makedirs(tmp_dir, exist_ok=True)
    tmp = os.path.join(tmp_dir, "snapshot-index")
    if os.path.exists(index):
        shutil.copyfile(index, tmp)  # its stat cache: only changed files get hashed
    env = dict(os.environ, GIT_INDEX_FILE=tmp)
    try:
        for args in (["add", "-A", "--", "."], ["write-tree"]):
            r = subprocess.run(["git"] + args, cwd=ROOT, env=env, capture_output=True, text=True)
            if r.returncode != 0:
                sys.exit("release-audit: git %s failed: %s" % (" ".join(args), r.stderr.strip()))
        return r.stdout.strip()
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)


def cmd_snapshot(args):
    import datetime
    tree = worktree_tree()
    code, out = git("commit-tree", tree, "-p", "HEAD", "-m",
                    "%s %s" % (SNAPSHOT_SUBJECT, datetime.date.today().isoformat()))
    if code != 0:
        sys.exit("release-audit: commit-tree failed")
    commit = out.strip()
    _, short = git("rev-parse", "--short", commit)
    short = short.strip()
    git("update-ref", "refs/checkups/" + short, commit)
    print(short)


def last_checkup_end():
    cs = parse_checkups(Tree(None).read(CHECKUPS))
    return cs[-1]["end"] if cs else None


def cmd_since(args):
    snap = args[0] if args else last_checkup_end()
    if not snap or git("rev-parse", "--verify", "-q", snap + "^{commit}")[0] != 0:
        print("since %s: stale (no such commit): the release starts from the tag" % snap)
        return
    on = snap + "^" if git_is_snapshot(snap) else snap
    if not git_is_ancestor(on, "HEAD"):
        print("since %s: stale (its commit left the history): the release starts from the tag" % snap)
        return
    _, out = git("diff", "--name-status", "--no-renames", snap, worktree_tree())
    lines = since_lines(out)
    ship = set(shipped(Tree(None))) | set(shipped(Tree(snap)))
    for l in lines:
        path = l.split("\t", 1)[-1]
        print("  %s  %s%s" % (l.split("\t")[0], path, "  (ships)" if path in ship else ""))
    if not lines:
        print("since %s: unchanged" % snap)
    else:
        print("since %s: %d files changed, %d that ship"
              % (snap, len(lines), sum(1 for l in lines if l.split("\t", 1)[-1] in ship)))


def cmd_base(args):
    tag = args[0] if args else latest_tag()
    text = Tree(None).read(CHECKUPS)
    ref, c, pending = checkup_base(parse_checkups(text), tag, git_is_ancestor, git_is_snapshot)
    print(ref)
    if c:
        print("checkup base: %s, the end of the checkup of %s (%s..%s); the release audit reads %s.. only"
              % (ref, c["date"], c["start"], c["end"], ref))
    else:
        print("checkup base: %s (no checkup since it); the release audit reads everything since the tag" % ref)
    print("still open from checkups since %s: %d" % (tag, len(pending)))
    for date, line in pending:
        print("  %s %s" % (date, line))


def cmd_areas(args):
    out_dir = None
    if "--out" in args:
        i = args.index("--out")
        out_dir = args[i + 1]
        del args[i:i + 2]
    ref = args[0] if args else latest_tag()
    new_ref = args[1] if len(args) > 1 else None
    old, new = Tree(ref), Tree(new_ref)
    found = parts(changed_files(old, new))
    if out_dir:
        if os.path.isdir(out_dir):
            shutil.rmtree(out_dir)
        os.makedirs(out_dir)
    total_plus = total_minus = 0
    for name, files in found:
        plus, minus = sum(f[2] for f in files), sum(f[3] for f in files)
        total_plus += plus
        total_minus += minus
        where = ""
        if out_dir:
            where = os.path.join(out_dir, name + ".diff")
            _, log = git("log", "--format=%h %s", "%s..%s" % (ref, new_ref or ""), "--", *[f[0] for f in files])
            with open(where, "w", encoding="utf-8") as fh:
                fh.write("# Area %s, %s -> %s. Commits since %s that touched it:\n"
                         % (name, ref, new_ref or "working tree", ref))
                for l in log.splitlines() or ["(none: all uncommitted)"]:
                    fh.write("#   %s\n" % l)
                fh.write("\n")
                for f in files:
                    fh.write(f[1])
            where = " -> " + where
        print("%-16s %3d files  +%-5d -%-5d%s" % (name, len(files), plus, minus, where))
        for f in files:
            print("    %s  +%d -%d" % (f[0], f[2], f[3]))
    print("release audit: %d parts, %d files, +%d -%d shipped lines, %s -> %s"
          % (len(found), sum(len(f) for _, f in found), total_plus, total_minus, ref, new_ref or "working tree"))


def counts(tree, files, pattern, group=1):
    c = collections.Counter()
    for path in files:
        text = tree.read(path)
        if text:
            for m in pattern.finditer(text):
                c[m.group(group) if group else path] += 1
    return c


def hooks(tree, files):
    c = collections.Counter()
    for path in files:
        for m in RE_HOOK.finditer(tree.read(path) or ""):
            c[m.group(1) + ("." + m.group(2) if m.group(2) else "")] += 1
    return c


def impact(old, new):
    """The flag lines, in order."""
    old_files, new_files = shipped(old), shipped(new)
    old_code = [p for p in old_files if not p.startswith("Locales/")]
    new_code = [p for p in new_files if not p.startswith("Locales/")]
    lines = []

    def gone_new(kind, a, b, gone_only=False):
        for k in sorted(set(a) - set(b)):
            lines.append("%-8s GONE  %s" % (kind, k))
        if not gone_only:
            for k in sorted(set(b) - set(a)):
                lines.append("%-8s NEW   %s" % (kind, k))

    la, lb = counts(old, old_code, RE_L), counts(new, new_code, RE_L)
    gone_new("LABEL", ['"%s"' % k for k in la], ['"%s"' % k for k in lb], gone_only=True)
    gone_new("PAGE", counts(old, old_code, RE_PAGE), counts(new, new_code, RE_PAGE))
    slash = ("Slash.lua", "SlashComplete.lua")
    gone_new("COMMAND", ["/cine " + k for k in counts(old, [p for p in old_code if p in slash], RE_CMD)],
             ["/cine " + k for k in counts(new, [p for p in new_code if p in slash], RE_CMD)])
    gone_new("BINDING", counts(old, ["Bindings.xml"], RE_BIND), counts(new, ["Bindings.xml"], RE_BIND))
    lines += cvarcheck.flags(old.read, new.read)
    gone_new("TOC", [p for p in old_files if p not in EXTRA], [p for p in new_files if p not in EXTRA])
    ha = [l for l in (old.read(TOC) or "").splitlines() if l.startswith("##") and "Notes" not in l]
    hb = [l for l in (new.read(TOC) or "").splitlines() if l.startswith("##") and "Notes" not in l]
    for l in ha:
        if l not in hb:
            lines.append("TOC      WAS   %s" % l.strip())
    for l in hb:
        if l not in ha:
            lines.append("TOC      NOW   %s" % l.strip())
    a, b = hooks(old, old_code), hooks(new, new_code)
    for k in sorted(b):
        if b[k] > a.get(k, 0):
            lines.append("HOOK     NEW   %s%s" % (k, "" if not a.get(k) else "  (%d -> %d)" % (a[k], b[k])))
    for name, pattern in (("event", RE_EVENT), ("unit event", RE_UNIT_EVENT)):
        a, b = counts(old, old_code, pattern), counts(new, new_code, pattern)
        for k in sorted(b):
            if k in BUSY and b[k] > a.get(k, 0):
                lines.append("LOAD     MORE  %s %s: %d -> %d handlers" % (name, k, a.get(k, 0), b[k]))
    a, b = counts(old, old_code, RE_ONUPDATE, 0), counts(new, new_code, RE_ONUPDATE, 0)
    for k in sorted(b):
        if b[k] > a.get(k, 0):
            lines.append("LOAD     MORE  OnUpdate in %s: %d -> %d" % (k, a.get(k, 0), b[k]))
    return lines


def cmd_impact(args):
    ref = args[0] if args else latest_tag()
    new_ref = args[1] if len(args) > 1 else None
    lines = impact(Tree(ref), Tree(new_ref))
    for l in lines:
        print("  " + l)
    print("impact scan: %d flags for existing players, %s -> %s"
          % (len(lines), ref, new_ref or "working tree"))


def selftest():
    fails = []

    def check(name, cond):
        print("%s  %s" % ("PASS" if cond else "FAIL", name))
        if not cond:
            fails.append(name)

    old = Fake({
        "Cinematic.toc": "## Interface: 1\n## SavedVariables: CinematicDB\nCore.lua\nUI/Page.lua\nGone.lua\n",
        "Bindings.xml": '<Bindings><Binding name="CINE_TOGGLE"/><Binding name="CINE_OLD"/></Bindings>',
        "Core.lua": 'print(L["Fade the UI"])\nf:RegisterEvent("UNIT_AURA")\nSetCVar("nameplateShowAll", 1)\n',
        "UI/Page.lua": 'RegisterSubpage(c, "Old Page", x)\nL["Kept"]\n',
        "Slash.lua": "",
        "Gone.lua": "x = 1\n",
    })
    new = Fake({
        "Cinematic.toc": "## Interface: 2\n## SavedVariables: CinematicDB\nCore.lua\nUI/Page.lua\nSlash.lua\n",
        "Bindings.xml": '<Bindings><Binding name="CINE_TOGGLE"/></Bindings>',
        "Core.lua": ('print(L["Fade your UI"])\nf:RegisterEvent("UNIT_AURA")\ng:RegisterEvent("UNIT_AURA")\n'
                     'hooksecurefunc(PlayerFrame, "Show", fn)\nns.SetOnUpdate(f, fn)\n'
                     'f:RegisterEvent("PLAYER_LOGIN")\n'),
        "UI/Page.lua": 'RegisterSubpage(c, "New Page", x)\nL["Kept"]\n',
        "Slash.lua": 'if cmd == "why" then end\n',
    })
    lines = impact(old, new)
    text = "\n".join(lines)
    check("renamed label flagged", 'LABEL    GONE  "Fade the UI"' in text)
    check("kept label not flagged", '"Kept"' not in text)
    check("new label not flagged (only gone ones are)", "Fade your UI" not in text)
    check("page gone and new", "PAGE     GONE  Old Page" in text and "PAGE     NEW   New Page" in text)
    check("command new", "COMMAND  NEW   /cine why" in text)
    check("binding gone", "BINDING  GONE  CINE_OLD" in text and "CINE_TOGGLE" not in text)
    check("cvar no longer set", "CVAR     GONE  nameplateShowAll" in text)
    check("toc file gone and new", "TOC      GONE  Gone.lua" in text and "TOC      NEW   Slash.lua" in text)
    check("toc header changed", "TOC      WAS   ## Interface: 1" in text and "TOC      NOW   ## Interface: 2" in text)
    check("SavedVariables unchanged not flagged", "SavedVariables" not in text)
    check("new hook", "HOOK     NEW   PlayerFrame.Show" in text)
    check("busy event more", "LOAD     MORE  event UNIT_AURA: 1 -> 2 handlers" in text)
    check("quiet event not flagged", "PLAYER_LOGIN" not in text)
    check("new OnUpdate", "LOAD     MORE  OnUpdate in Core.lua: 0 -> 1" in text)
    check("same trees: no flags", impact(old, old) == [])

    changed = changed_files(old, new)
    names = [c[0] for c in changed]
    check("changed files: shipped only, gone file in", names == ["Bindings.xml", "Cinematic.toc", "Core.lua",
                                                                "Gone.lua", "Slash.lua", "UI/Page.lua"])
    check("line endings alone are no change", changed_files(
        Fake({TOC: "A.lua\n", "A.lua": "x\r\ny\r\n"}), Fake({TOC: "A.lua\n", "A.lua": "x\ny\n"})) == [])
    found = dict(parts(changed))
    check("areas: root files in Core, folders by name", "Core" in found and "UI" in found
          and [f[0] for f in found["UI"]] == ["UI/Page.lua"])
    big = [("UI/F%d.lua" % i, "", "x\n" * 1000) for i in range(4)]
    cut = parts(big)
    check("a big area is cut in parts", [n for n, _ in cut] == ["UI-1", "UI-2"]
          and all(sum(f[2] for f in fs) <= PART_LINES for _, fs in cut))
    check("a new file is in whole", parts([("A.lua", None, "a\nb\n")])[0][1][0][2] == 2)
    record = """# Checkups
## 2026-12-01 v1..aaa
- [finding fixed bbb] Core.lua:3 nil
- [flag decided: keep, told] Zone text moved
## 2026-12-05 aaa..ccc
- [finding open] UI/Page.lua:9 wrong client
- [finding dropped] nit
- [flag ask] New card on by default
## 2026-12-07 ccc..ddd
- [finding open] lost in a rebase
"""
    cs = parse_checkups(record)
    check("checkups parsed: ranges and items", [(c["start"], c["end"], len(c["items"])) for c in cs]
          == [("v1", "aaa", 2), ("aaa", "ccc", 3), ("ccc", "ddd", 1)])
    order = ["v0", "v1", "aaa", "ccc", "HEAD"]  # ddd: no longer in the history (rebased away)

    def anc(a, b):
        return a in order and b in order and order.index(a) <= order.index(b)

    ref, c, pending = checkup_base(cs, "v1", anc)
    check("base: the last checkup still in the history", ref == "ccc" and c["date"] == "2026-12-05")
    check("base: open findings and undecided flags carried, fixed/dropped/decided not",
          [p[1] for p in pending] == ["[finding open] UI/Page.lua:9 wrong client", "[flag ask] New card on by default"])
    ref, c, pending = checkup_base(cs, "ccc", anc)
    check("base: a checkup ending at the tag carries its open items; one before it doesn't",
          ref == "ccc" and c is not None and c["date"] == "2026-12-05"
          and [p[1] for p in pending] == ["[finding open] UI/Page.lua:9 wrong client",
                                          "[flag ask] New card on by default"])
    ref, c, pending = checkup_base(cs[:1], "ccc", anc)
    check("base: a checkup ending before the tag is the release's, not carried",
          ref == "ccc" and c is None and pending == [])
    ref, c, _ = checkup_base(cs, "HEAD", anc)
    check("base: no checkup since a newer tag -> the tag", ref == "HEAD" and c is None)
    check("base: no record -> the tag", checkup_base(parse_checkups(None), "v1", anc)[0] == "v1")
    # A checkup that read the uncommitted work ends at a snapshot: a commit off
    # the history whose parent (the HEAD it was taken on) is in it.
    snaps = cs + parse_checkups("## 2026-12-08 ccc..snap1\n- [flag ask] Read with the uncommitted work\n")
    is_snap = lambda r: r.startswith("snap")

    def anc_s(a, b):
        under = {"snap1^": "ccc", "snap2^": "gone"}
        return anc(under.get(a, a), under.get(b, b))

    ref, c, pending = checkup_base(snaps, "v1", anc_s, is_snap)
    check("base: a snapshot end counts while the commit under it is in the history",
          ref == "snap1" and c["date"] == "2026-12-08" and pending[-1][1] == "[flag ask] Read with the uncommitted work")
    ref, _, _ = checkup_base(snaps, "v1", anc_s)
    check("base: the same end not known as a snapshot is off the history -> the checkup before", ref == "ccc")
    ref, _, _ = checkup_base(parse_checkups("## 2026-12-08 ccc..snap2\n"), "v1", anc_s, is_snap)
    check("base: a snapshot whose commit was rebased away -> the tag", ref == "v1")
    check("since: the checkup's own record and the bug list don't count, anything else does",
          since_lines("M\tTools/checkups.md\nM\tTools/bugs.md\n") == []
          and since_lines("M\tTools/bugs.md\nM\tTools/bugs.py\nM\tCore.lua\n") == ["M\tTools/bugs.py", "M\tCore.lua"])
    print("release-audit selftest: %s" % ("all passed" if not fails else "%d FAILED" % len(fails)))
    return not fails


def main():
    args = sys.argv[1:]
    cmds = {"areas": cmd_areas, "impact": cmd_impact, "base": cmd_base, "snapshot": cmd_snapshot,
            "since": cmd_since}
    if not args or args[0] not in list(cmds) + ["selftest"]:
        print(__doc__)
        sys.exit(2)
    if args[0] == "selftest":
        sys.exit(0 if selftest() else 1)
    cmds[args[0]](args[1:])


if __name__ == "__main__":
    main()
