"""Dev tests must take the library's steps (Dev/TestSteps.lua), not make them again.

    python -I Tools/offline/stepslint.py            check against the baseline
    python -I Tools/offline/stepslint.py --selftest  the rules against the code of the failures they were made for
    python -I Tools/offline/stepslint.py --update   write the baseline (counts only go down: refused if one went up)
    python -I Tools/offline/stepslint.py --update --adopt RULE   a NEW rule's first baseline: its counts as they stand

A ratchet: Tools/offline/stepslint-baseline.txt holds, per file and rule, how many copies
the old tests still have. A file may have fewer (migrating one to Steps.* is how it
goes down), never more, and a new file starts at none. Exit 1 on any rise.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BASELINE = os.path.join(ROOT, "Tools", "offline", "stepslint-baseline.txt")
SKIP = {"TestKit.lua", "TestKitWrap.lua", "TestSteps.lua", "TestQueueList.lua"}
GETTER = re.compile(r"[:.](GetPoint|GetBottom|GetTop|GetLeft|GetRight|GetCenter|GetWidth|GetHeight|GetStringWidth|GetStringHeight)\(")
NUMBER = re.compile(r'type\([^)]*\)\s*==\s*"number"')
GUARD = re.compile(r"issecretvalue|Secret\(|Steps\.(Num|Gap)|Plain\(")


def secret_geometry(text):
    """type(v) == "number" is true for a SECRET number: a geometry value checked only that way
    (and nothing in the 4 lines either side that guards: issecretvalue, Steps.Num/Gap, Plain,
    Secret) errors on its first sum. q4400, 2026-12-16."""
    lines = text.split("\n")
    n = 0
    for i, line in enumerate(lines):
        if not NUMBER.search(line):
            continue
        window = "\n".join(lines[max(0, i - 4):i + 5])
        if GETTER.search(window) and not GUARD.search(window):
            n += 1
    return n


TOGETHER = re.compile(r'r:WaitFor\(\s*"[^"]*(together|at once|same time|same frame|simultaneous)', re.I)


def together_wait(text):
    """A wait whose words name a time condition ("TOGETHER", "at once") in a file that never
    uses Steps.Together checks something looser. qfb48, 2026-12-16."""
    return 0 if "Steps.Together" in text else len(TOGETHER.findall(text))


RULES = {
    "own-cine": (re.compile(r"^local function (Cine|SetCine)\b", re.M), "Steps.Cine(r, on)"),
    "own-crowd": (re.compile(r"^local function Crowd\b", re.M), 'Steps.Need(r, "crowd", ...)'),
    "friend-rows": (re.compile(r'"plateInCitiesFriends"'), "Steps.FriendRows / Steps.FRIEND_ROWS"),
    "world-wait": (re.compile(
        r'r:WaitFor\("(Leave the fight|Finish the fight|Hit any|Start a fight|Target any enemy|Paused till the fight|'
        r'Waiting for the fight|Out of the fight|Stand among)'), 'Steps.Need(r, "outOfFight" | "fight" | "enemyTarget" | "crowd")'),
    "secret-geometry": (secret_geometry, "Steps.Num(v) / Steps.Gap(a, b) on a text's GetPoint / GetBottom / ... (type(v) == \"number\" lets a secret one in)"),
    "together-wait": (together_wait, "Steps.Together(items, seconds) in the wait's check, and log Steps.TogetherLine"),
}


def count():
    found = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "Dev", "*.lua"))):
        name = os.path.basename(path)
        if name in SKIP:
            continue
        text = open(path, encoding="utf-8", errors="replace").read()
        for rule, (pattern, _) in RULES.items():
            n = pattern(text) if callable(pattern) else len(pattern.findall(text))
            if n:
                found[(name, rule)] = n
    return found


def load():
    base = {}
    if os.path.exists(BASELINE):
        for line in open(BASELINE, encoding="utf-8"):
            line = line.strip()
            if line and not line.startswith("#"):
                name, rule, n = line.split()
                base[(name, rule)] = int(n)
    return base


def selftest():
    """The two failures the rules exist for, as the code that made them (and its fixed twin)."""
    q4400 = ('local _, _, _, x, y = text:GetPoint(1)\n'
             'list[#list + 1] = { x = type(x) == "number" and x or nil, y = type(y) == "number" and y or nil }')
    qfb48 = 'r:WaitFor("GAIN COMBO POINTS twice at once", { check = function() return #L() >= 2 end })'
    cases = [
        ("q4400: a type() check beside GetPoint, no guard, is counted", secret_geometry(q4400) == 1),
        ("q4400 fixed: Steps.Num beside it is not", secret_geometry(q4400 + "\nlocal a = Steps.Num(x)") == 0),
        ("q4400 fixed: issecretvalue beside it is not", secret_geometry(q4400 + "\nif issecretvalue(x) then end") == 0),
        ("a type() check far from any getter is not counted", secret_geometry('local n = tonumber(x)\n' + "\n" * 10
                                                                               + 'if type(n) == "number" then end') == 0),
        ("qfb48: a wait that says 'at once' with no Steps.Together is counted", together_wait(qfb48) == 1),
        ("qfb48 fixed: Steps.Together in the file is not", together_wait(qfb48 + "\nSteps.Together(list, 0.3)") == 0),
        ("a wait with no time words is not counted", together_wait('r:WaitFor("Hit any mob", { check = f })') == 0),
    ]
    bad = 0
    for name, ok in cases:
        bad += not ok
        print(("PASS " if ok else "FAIL ") + name)
    return 1 if bad else 0


def main():
    if "--selftest" in sys.argv:
        return selftest()
    now, base = count(), load()
    rose = {k: (base.get(k, 0), n) for k, n in now.items() if n > base.get(k, 0)} if base else {}
    if "--update" in sys.argv:
        adopt = set(sys.argv[sys.argv.index("--adopt") + 1:]) if "--adopt" in sys.argv else set()
        rose = {k: v for k, v in rose.items() if k[1] not in adopt}
        if rose:
            print("refused: these went up (use the library instead):")
            for (name, rule), (a, b) in sorted(rose.items()):
                print(f"  {name} {rule}: {a} -> {b}")
            return 1
        with open(BASELINE, "w", encoding="utf-8", newline="\n") as f:
            f.write("# Tools/offline/stepslint.py: copies of library steps the old tests still make (only goes down)\n")
            for (name, rule), n in sorted(now.items()):
                f.write(f"{name} {rule} {n}\n")
        print(f"baseline written: {sum(now.values())} copies in {len({k[0] for k in now})} files")
        return 0
    for (name, rule), (a, b) in sorted(rose.items()):
        print(f"FAIL {name}: {rule} {a} -> {b}: use {RULES[rule][1]}")
    gone = sum(base.values()) - sum(min(base.get(k, 0), n) for k, n in now.items())
    print(f"{'FAIL' if rose else 'PASS'} stepslint: {sum(now.values())} copies left in {len({k[0] for k in now})} files"
          f"{'; ' + str(gone) + ' fewer than the baseline (run --update to keep it)' if gone and not rose else ''}")
    return 1 if rose else 0


sys.exit(main())
