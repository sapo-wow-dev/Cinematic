"""Game settings WoW Forever's gamepad UI lays its own values over, and what our
shipped code does with each. From the repo root:

    python -I Tools/padcheck.py            the check (the pre-commit hook runs it)
    python -I Tools/padcheck.py new        the missing ledger lines, to classify and paste in
    python -I Tools/padcheck.py selftest

With the gamepad UI on, GetCVar reads the game's value for these, not the
player's, and SetCVar stores one that never shows (engine rule
forever.gamepad.softtarget-temp). Two features broke on that (the Shoulder Cam,
2026-12-10; Glow on quest objects, 2026-12-12) before anything looked for it.

Tools/offline/gamepad-ledger.txt has a line per file and setting:

    <file> | <setting> | <how>

    set         only in a ns.CVarSet: Core.lua doesn't write it there, nor save
                "yours" (PAD_LAID; Tools/offline/gamepadcvarsmatrix.lua tries every set)
    own <why>   its own code handles the gamepad UI: how
    read <why>  never written here

A setting named in a file with no line FAILs, and so does a line no longer in
the code. A direct write (SetCVar("...")) of one listed as set or read FAILs.
The list of settings is Core.lua's PAD_LAID; it must match the offline gamepad
mode's (Tools/offline/gamepadmode.lua) and, where the game's own code is
exported on this PC, the game's: a game patch that adds one FAILs here.
What it can't see: a write whose setting is only in a variable (Tools/cvarcheck.py
lists every write).
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEDGER = "Tools/offline/gamepad-ledger.txt"
MODE = "Tools/offline/gamepadmode.lua"
HOWS = ("set", "own", "read")
GAME = [os.path.join(base, "World of Warcraft", "_forever_", "BlizzardInterfaceCode", "Interface", "AddOns")
        for base in (r"C:\Program Files (x86)", r"C:\Program Files")]

sys.path.insert(0, os.path.join(ROOT, "Tools"))
import cvarcheck  # noqa: E402  (its reading of our code: comments cut, Cinematic.toc's files)

RE_PAIR = re.compile(r'\b([A-Za-z]\w+)\s*=\s*"([^"]*)"')
RE_GAME = re.compile(r'\bSet(?:up)?TempCVar\(\s*"(\w+)"\s*,\s*"?([\w.]+)"?')
RE_DIRECT = r'SetCVar\w*\s*[(,]\s*"%s"'


def read(path):
    try:
        with open(os.path.join(ROOT, path), encoding="utf-8", errors="replace") as f:
            return f.read()
    except OSError:
        return None


def table(text, start):
    """{name: value} of the Lua table whose line has start."""
    at = (text or "").find(start)
    if at < 0:
        return {}
    return dict(RE_PAIR.findall(text[at:text.index("}", at)]))


def same(a, b):
    try:
        return float(a) == float(b)
    except ValueError:
        return a == b


def compare(a, b, whose):
    """The differences between PAD_LAID and another list."""
    out = ["%s has %s, Core.lua's PAD_LAID doesn't" % (whose, k) for k in sorted(set(b) - set(a))]
    out += ["Core.lua's PAD_LAID has %s, %s doesn't" % (k, whose) for k in sorted(set(a) - set(b))]
    out += ["%s: %s in Core.lua's PAD_LAID, %s in %s" % (k, a[k], b[k], whose)
            for k in sorted(set(a) & set(b)) if not same(a[k], b[k])]
    return out


def game_list():
    """The game's own list from its exported code, or None without it."""
    for base in GAME:
        path = os.path.join(base, "Blizzard_Gamepad", "Core.lua")
        if os.path.exists(path):
            with open(path, encoding="utf-8", errors="replace") as f:
                return dict(RE_GAME.findall(f.read())) or None
    return None


def named(text, names):
    """{setting: named in a direct write} for each of names a file's code has."""
    out = {}
    code = "\n".join(cvarcheck.code_of(line) for line in text.splitlines())
    for name in names:
        if re.search(r"\b%s\b" % name, code):
            out[name] = bool(re.search(RE_DIRECT % name, code))
    return out


def parse(text):
    """({(file, setting): how}, bad lines)."""
    out, bad = {}, []
    for n, line in enumerate((text or "").splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = [p.strip() for p in line.split(" | ", 2)]
        how = parts[2].split(" ", 1) if len(parts) == 3 else [""]
        if how[0] not in HOWS or (how[0] != "set" and len(how) < 2):
            bad.append("%s:%d: not a ledger line (own and read say why): %s" % (LEDGER, n, line[:100]))
        else:
            out[(parts[0], parts[1])] = parts[2]
    return out, bad


def judge(found, ledger):
    """found: {(file, setting): direct write}."""
    out = []
    for key in sorted(set(found) - set(ledger)):
        out.append("NEW %s | %s: the gamepad UI lays its own value over it. What happens there?" % key)
    for key in sorted(set(ledger) - set(found)):
        out.append("no longer in the code: %s | %s" % key)
    for key in sorted(set(found) & set(ledger)):
        if found[key] and not ledger[key].startswith("own"):
            out.append("%s | %s: listed as %s, but written directly" % (key + (ledger[key].split(" ")[0],)))
    return out


def scan(names):
    found = {}
    for path in cvarcheck.shipped(read):
        text = read(path) or ""
        if path == "Core.lua":  # (the list itself)
            at = text.find("ns.PAD_LAID = {")
            text = text[:at] + text[text.index("}", at):] if at >= 0 else text
        for name, direct in named(text, names).items():
            found[(path, name)] = direct
    return found


def selftest():
    names = ["SoftTargetInteract", "SoftTargetInteractRange"]
    lua = 'local A = { SoftTargetInteract = "3" } -- SoftTargetInteractRange\nSetCVar("SoftTargetInteract", 1)'
    cases = [
        ("a name in a comment isn't one", named(lua, names) == {"SoftTargetInteract": True}),
        ("a longer name isn't the shorter", named("x.SoftTargetInteractRange = 1", names) == {"SoftTargetInteractRange": False}),
        ("a new one flagged", len(judge({("A.lua", "X"): False}, {})) == 1),
        ("a gone one flagged", len(judge({}, {("A.lua", "X"): "set"})) == 1),
        ("a direct write listed as read flagged", len(judge({("A.lua", "X"): True}, {("A.lua", "X"): "read it"})) == 1),
        ("a direct write handled passes", not judge({("A.lua", "X"): True}, {("A.lua", "X"): "own it"})),
        ("own needs a why", len(parse("A.lua | X | own")[1]) == 1),
        ("a set line reads", parse("A.lua | X | set") == ({("A.lua", "X"): "set"}, [])),
        ("a value that differs flagged", len(compare({"X": "1"}, {"X": "2"}, "game")) == 1),
        ("1.0 is 1", not compare({"X": "1.0"}, {"X": "1"}, "game")),
        ("the game's line read", RE_GAME.findall('SetupTempCVar("A", 1);  C_CVar.SetTempCVar("B", x and 0 or 1)')
         == [("A", "1"), ("B", "x")]),
    ]
    bad = [name for name, ok in cases if not ok]
    for name in bad:
        print("FAIL  selftest: " + name)
    print("padcheck selftest: %d cases, %s" % (len(cases), "%d FAIL" % len(bad) if bad else "ALL PASS"))
    return 1 if bad else 0


def main(args):
    if args[:1] == ["selftest"]:
        return selftest()
    laid = table(read("Core.lua"), "ns.PAD_LAID = {")
    if not laid:
        print("FAIL  gamepad settings: Core.lua's PAD_LAID not found")
        return 1
    found = scan(sorted(laid))
    ledger, problems = parse(read(LEDGER))
    if args[:1] == ["new"]:
        for key in sorted(set(found) - set(ledger)):
            print("%s | %s | " % key)
        return 0
    problems += compare(laid, table(read(MODE), "M.TEMPS = {"), MODE)
    game = game_list()
    if game:
        problems += compare(laid, game, "the game's Blizzard_Gamepad/Core.lua")
    problems += judge(found, ledger)
    for line in problems:
        print("FAIL  " + line)
    if problems:
        print("gamepad settings: %d to look at (Tools/padcheck.py's top says how; Tools/gamepad-kit.md)" % len(problems))
        return 1
    print("PASS  gamepad settings: %d the gamepad UI lays over, %d uses in our code, each with a way%s"
          % (len(laid), len(found), "" if game else " (the game's own list isn't exported here: not compared)"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
