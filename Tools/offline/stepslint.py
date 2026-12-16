"""Dev tests must take the library's steps (Dev/TestSteps.lua), not make them again.

    python -I Tools/offline/stepslint.py            check against the baseline
    python -I Tools/offline/stepslint.py --update   write the baseline (counts only go down: refused if one went up)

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
RULES = {
    "own-cine": (re.compile(r"^local function (Cine|SetCine)\b", re.M), "Steps.Cine(r, on)"),
    "own-crowd": (re.compile(r"^local function Crowd\b", re.M), 'Steps.Need(r, "crowd", ...)'),
    "friend-rows": (re.compile(r'"plateInCitiesFriends"'), "Steps.FriendRows / Steps.FRIEND_ROWS"),
    "world-wait": (re.compile(
        r'r:WaitFor\("(Leave the fight|Finish the fight|Hit any|Start a fight|Target any enemy|Paused till the fight|'
        r'Waiting for the fight|Out of the fight|Stand among)'), 'Steps.Need(r, "outOfFight" | "fight" | "enemyTarget" | "crowd")'),
}


def count():
    found = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "Dev", "*.lua"))):
        name = os.path.basename(path)
        if name in SKIP:
            continue
        text = open(path, encoding="utf-8", errors="replace").read()
        for rule, (pattern, _) in RULES.items():
            n = len(pattern.findall(text))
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


def main():
    now, base = count(), load()
    rose = {k: (base.get(k, 0), n) for k, n in now.items() if n > base.get(k, 0)} if base else {}
    if "--update" in sys.argv:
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
