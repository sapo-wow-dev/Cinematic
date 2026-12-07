"""The game's global functions per client, and every call in Cinematic's code to one the client doesn't have.

The list comes from the simulation probe's engine step (Dev/SimProbeTest.lua, /cine debug simprobe engine: every
function in _G and in each C_ namespace, saved as CinematicDB.simGlobalsLog). Made after a player's error
(2026-12-07, known error shoulder-talk-close-global-gone): CloseBankFrame() called on WoW Forever, which has only
C_Bank.CloseBankFrame.

From the repo root:

    python -I Tools/engine/globals.py                      (every client's saved dev copy, else the lists kept)
    python -I Tools/engine/globals.py <SavedVariables file> ...
    python -I Tools/engine/globals.py --selftest

For each client with a saved list it writes Tools/engine/api/<client>-globals.txt (git-ignored: Blizzard's data,
kept on this PC only, like the API docs), one name a line after a `# client ...` header. Then for every list kept,
MISSING lines: a bare call in our code (Name(, not ns.Name( or x:Name() to a global that client doesn't have, with
no check of it in the 8 lines before (if Name, Name and, Name or, type(Name), pcall(Name, _G.Name, _G["Name"]).
Names our own code defines are left out. A Lua function of a game addon that loads on demand counts only if it was
loaded when the probe ran: check those by hand.
"""
import os
import re
import sys
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(ROOT, ".claude", "skills", "test"))
import savedlogs  # noqa: E402

OUT_DIR = os.path.join(ROOT, "Tools", "engine", "api")
KEY = "simGlobalsLog"
HEADER = re.compile(r"^client (\w+)\|")
CALL = re.compile(r'(?<![.:\w"\'])([A-Z][A-Za-z0-9_]*)\s*\(')
DEF = re.compile(r'(?:^|\s)function\s+([A-Za-z_]\w*)\s*\(|^\s*([A-Za-z_]\w*)\s*=|local\s+function\s+(\w+)'
                 r'|local\s+([\w,\s]+)(?:=|$)')
SKIP_TOP = (".", "Tools", "Libs")
LONG_OPEN = re.compile(r"\[(=*)\[")
LONG_DONE = re.compile(r"\[(=*)\[.*?\]\1\]")
NAMESPACED = re.compile(r"\b(C_\w+)\s+and\s+(?:\1)\.(\w+)\b")


def parse(lines):
    """(client, header, {names}) or None."""
    if not lines or not HEADER.match(lines[0]):
        return None
    return HEADER.match(lines[0]).group(1), lines[0], {n.strip() for n in lines[1:] if n.strip()}


def strip(line):
    line = re.sub(r'"(?:\\.|[^"\\])*"', '""', line)
    line = re.sub(r"'(?:\\.|[^'\\])*'", "''", line)
    return line.split("--")[0]


def code_files(root=ROOT):
    for base, dirs, files in os.walk(root):
        rel = os.path.relpath(base, root)
        if rel != "." and (rel.startswith(SKIP_TOP) or "Libs" in rel.split(os.sep)):
            dirs[:] = []
            continue
        for f in sorted(files):
            if f.endswith(".lua"):
                yield os.path.join(base, f)


def ours(root=ROOT):
    """({name: [(file, line)]} bare calls, {names our code defines}, {file: lines})."""
    calls, defs, texts = {}, set(), {}
    for path in code_files(root):
        with open(path, encoding="utf-8", errors="replace") as handle:
            lines = handle.read().splitlines()
        rel = os.path.relpath(path, root)
        texts[rel] = lines
        close = None  # (inside a long string or comment: its closing ]] or ]==])
        for n, raw in enumerate(lines, 1):
            if close:
                if close in raw:
                    raw, close = raw.split(close, 1)[1], None
                else:
                    continue
            raw = LONG_DONE.sub('""', raw)
            opened = LONG_OPEN.search(raw)
            if opened:
                raw, close = raw[:opened.start()], "]" + opened.group(1) + "]"
            line = strip(raw)
            for m in DEF.finditer(line):
                for g in m.groups():
                    if g:
                        defs.update(w for w in re.split(r"[,\s]+", g) if w)
            for m in CALL.finditer(line):
                calls.setdefault(m.group(1), []).append((rel, n))
    return calls, defs, texts


def guarded(name, lines, n, have=frozenset()):
    e = re.escape(name)
    window = "\n".join(lines[max(0, n - 8):n])
    # (A fallback after a namespace's call this client has: C_Spell and C_Spell.GetSpellName or ...,
    # if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then ... return end. Not reached here.)
    # (On the call's own line, or an if line above it: another line's C_ check covers its own call only.)
    scope = [lines[n - 1]] + [l for l in lines[max(0, n - 8):n - 1] if re.search(r"\bif\b.*\bthen\b", l)]
    for space, field in NAMESPACED.findall("\n".join(scope)):
        if space + "." + field in have:
            return True
    # (Checked: the name in an if/elseif condition not as a call, Name and/or, and Name, type(Name),
    # pcall(Name, Name ~= nil, _G.Name, _G["Name"].)
    guard = re.compile(r"\b(?:else)?if\b[^\n]*?\b%s\b(?!\s*\()[^\n]*?\bthen\b|\b%s\s+(?:and|or)\b|\band\s+%s\b(?!\s*\()"
                       r"|type\((_G\.)?%s\)|pcall\(%s\b|\b%s\s*~=\s*nil|_G\[\"%s\"\]|_G\.%s\b" % ((e,) * 8))
    return guard.search(window) is not None


# Calls checked by hand, each not reached where its global's missing (file, name): why. A line moves: kept by
# file and name, so a new call of the same name in that file isn't caught; keep this list short.
CHECKED = {
    ("Style/TooltipStyle.lua", "GetItemInfo"): "in a pcall, after C_Item.GetItemQualityByID (one line up)",
    ("Dev/HearthToysTest.lua", "GetItemInfo"): "in a pcall, after C_Item.GetItemNameByID (one line up)",
    ("Effects.lua", "GetNumQuestLogEntries"): "inside elseif GetQuestLogTitle (gone with it)",
    ("UI/TooltipParts.lua", "GetNumQuestLogEntries"): "inside elseif GetQuestLogTitle (gone with it)",
    ("Visions/QuestMobs.lua", "GetNumQuestLogEntries"): "inside elseif GetQuestLogTitle and ... (gone with it)",
    ("QoL/IconBrowser.lua", "GetSpellTabInfo"): "inside elseif GetNumSpellTabs (gone with it)",
    ("QoL/IconBrowser.lua", "GetSpellBookItemName"): "inside elseif GetNumSpellTabs (gone with it)",
    ("QoL/IconBrowser.lua", "GetSpellBookItemTexture"): "inside elseif GetNumSpellTabs (gone with it)",
    ("QoL/Reload.lua", "PVEFrame_ToggleFrame"): "only when PVEFrame was open before a reload, in Try's pcall",
    ("QoL/Reload.lua", "ToggleSpellBook"): "only when SpellBookFrame was open before a reload, in Try's pcall",
}


def missing(have, scan):
    """[(name, [(file, line)])] for unguarded bare calls to names not in have."""
    calls, defs, texts = scan
    out = []
    for name in sorted(calls):
        if name in defs or name in have:
            continue
        bare = [(f, n) for f, n in calls[name] if not guarded(name, texts[f], n, have)
                and (f.replace(os.sep, "/"), name) not in CHECKED]
        if bare:
            out.append((name, bare))
    return out


def report(client, have, scan):
    found = missing(have, scan)
    for name, where in found:
        print("MISSING %s: %s() at %s" % (client, name, ", ".join("%s:%d" % w for w in where[:6])
                                                     + (" (+%d)" % (len(where) - 6) if len(where) > 6 else "")))
    print("%s: %d functions listed, %d called names missing" % (client, len(have), len(found)))
    return found


def kept():
    """{client: names} from the lists kept in Tools/engine/api."""
    out = {}
    if not os.path.isdir(OUT_DIR):
        return out
    for f in os.listdir(OUT_DIR):
        m = re.match(r"^(\w+)-globals\.txt$", f)
        if m:
            with open(os.path.join(OUT_DIR, f), encoding="utf-8") as handle:
                out[m.group(1)] = {l.strip() for l in handle if l.strip() and not l.startswith("#")}
    return out


def run(paths):
    for client_hint, path in paths:
        parsed = parse(savedlogs.log_tables(path).get(KEY))
        if not parsed:
            print("%s: no %s in %s (run /cine debug simprobe engine, then /reload)" % (client_hint, KEY, path))
            continue
        client, header, names = parsed
        os.makedirs(OUT_DIR, exist_ok=True)
        out = os.path.join(OUT_DIR, "%s-globals.txt" % client)
        with open(out, "w", encoding="utf-8", newline="\n") as handle:
            handle.write("# %s\n# Made by Tools/engine/globals.py from the simulation probe's simGlobalsLog. Don't edit.\n"
                         % header)
            handle.write("\n".join(sorted(names)) + "\n")
        print("%s: %d functions -> %s" % (client, len(names), os.path.relpath(out, ROOT)))
    lists = kept()
    if not lists:
        print("no globals list kept yet")
        return False
    scan = ours()
    bad = False
    for client, names in sorted(lists.items()):
        bad = bool(report(client, names, scan)) or bad
    return not bad


def selftest():
    problems = []
    parsed = parse(["client forever|version 1|build 2|toc 16001|at x", "C_Bank.CloseBankFrame", "GetTime", ""])
    if not parsed or parsed[0] != "forever" or parsed[2] != {"C_Bank.CloseBankFrame", "GetTime"}:
        problems.append("parse: %r" % (parsed,))
    if parse(["no header"]) is not None:
        problems.append("a list with no header was read")
    with tempfile.TemporaryDirectory() as tmp:
        with open(os.path.join(tmp, "a.lua"), "w", encoding="utf-8") as handle:
            handle.write("\n".join([
                "local function Mine() end",
                "Mine()",
                "CloseBankFrame()",                       # missing, bare: found
                "if ClosePetStables then ClosePetStables() end",  # guarded
                "if a then elseif Other and CloseTrainer then",
                "  CloseTrainer()",                       # guarded by an elseif's and
                "if CloseMail() then end",                # a call in a condition isn't a check: found
                "local t = { [==[ Vision( ]==] }",           # a long string: not a call
                "local x = [==[",
                "OldName(",
                "]==]",
                "local n = C_Spell and C_Spell.GetSpellName or function(id) return (GetSpellInfo(id)) end",  # here
                "local m = C_Gone and C_Gone.Name or function() return OldGone() end",  # not here: found
                "local s = \"OldCall(\"",                  # in a string
                "-- Gone()",                              # in a comment
                "C_Bank.CloseBankFrame()",                # namespaced: not a bare call
                "GetTime()",                              # there
                "x:Method()",
            ]))
        found = missing({"GetTime", "C_Spell.GetSpellName"}, ours(tmp))
        names = [n for n, _ in found]
        if names != ["CloseBankFrame", "CloseMail", "OldGone"]:
            problems.append("missing: %r (want CloseBankFrame, CloseMail, OldGone)" % names)
        elif found[0][1] != [("a.lua", 3)]:
            problems.append("missing: wrong place %r" % (found[0][1],))
        sv = os.path.join(tmp, "CinematicDev.lua")
        with open(sv, "w", encoding="utf-8") as handle:
            handle.write("CinematicDB = {\n[\"%s\"] = {\n\"client retail|version 1|build 2|toc 3|at x\", -- [1]\n"
                         "\"GetTime\", -- [2]\n},\n}\n" % KEY)
        if parse(savedlogs.log_tables(sv).get(KEY)) is None:
            problems.append("SavedVariables not read")
    # The fix held: no bare CloseBankFrame/ClosePetStables in the addon (Forever has only the C_ ones).
    calls, defs, texts = ours()
    for name in ("CloseBankFrame", "ClosePetStables"):
        bare = [w for w in calls.get(name, []) if not guarded(name, texts[w[0]], w[1])]
        if bare:
            problems.append("bare %s() in our code: %r" % (name, bare))
    print("globals selftest: " + ("ok" if not problems else "FAIL\n  " + "\n  ".join(problems)))
    return not problems


def main():
    if sys.argv[1:] == ["--selftest"]:
        sys.exit(0 if selftest() else 1)
    paths = [("file", p) for p in sys.argv[1:]] or savedlogs.saved_files()
    sys.exit(0 if run(paths) else 1)


if __name__ == "__main__":
    main()
