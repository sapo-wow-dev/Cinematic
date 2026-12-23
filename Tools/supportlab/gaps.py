"""Support Lab: read the in-game Rebuild's log (CinematicDB.supportLabLog, saved by
/cine debug supportlab) and judge it.

  python -I Tools/supportlab/gaps.py [--saved FILE] [--update]

Prints each addon's score and its gaps (Missed / Differs / Extra / Asked, each with
the clues that voted: the cause to fix). `--update` saves the scores to
gaps-baseline.txt; a plain run FAILs when a score drops below it, so the score
can only rise (plan section 3). The gap lines are what to pin: a Missed or Differs
becomes a case once its clue is fixed.
"""
import glob
import os
import re
import sys
from pathlib import Path

WOW = Path(r"C:\Program Files (x86)\World of Warcraft")
BASE = Path(__file__).with_name("gaps-baseline.txt")


def unescape(s):
    """A Lua string as the game saves it (\\" and \\\\ and \\n)."""
    return re.sub(r'\\(.)', lambda m: {"n": "\n"}.get(m.group(1), m.group(1)), s)


def newest_saved():
    best = None
    for path in glob.glob(str(WOW / "*" / "WTF" / "Account" / "*" / "SavedVariables" / "Cinematic*.lua")):
        if '["supportLabLog"]' in Path(path).read_text(encoding="utf-8", errors="replace"):
            if best is None or os.path.getmtime(path) > os.path.getmtime(best):
                best = path
    return best


def main():
    saved = sys.argv[sys.argv.index("--saved") + 1] if "--saved" in sys.argv else newest_saved()
    if not saved:
        sys.exit("no supportLabLog in any saved variables: run /cine debug supportlab, then /reload")
    text = Path(saved).read_text(encoding="utf-8", errors="replace")
    block = text.split('["supportLabLog"]', 1)[1]
    block = block[:block.index("\n\t},") if "\n\t}," in block else len(block)]
    lines = [unescape(m) for m in re.findall(r'"((?:SL|SLGAP|SLTRAP|SLNEW)\|(?:[^"\\]|\\.)*)"', block)]
    scores, gaps = {}, {}
    for line in lines:
        parts = line.split("|")
        if parts[0] == "SL":
            kv = dict(p.split("=", 1) for p in parts[2:])
            scores[parts[1]] = (None if kv["score"] == "nil" else int(kv["score"]), kv)
        elif parts[0] == "SLGAP":
            gaps.setdefault(parts[1], []).append(parts[2:])
    print(f"{len(scores)} addons in {saved}")
    for addon, (score, kv) in sorted(scores.items()):
        print(f'{addon:28}{str(score) + "%":>6}  same {kv["same"]} missed {kv["missed"]} differs {kv["differs"]} '
              f'extra {kv["extra"]} asked {kv["asked"]}  frames {kv["frames"]}  seen {kv.get("seen", "?")}  {kv["ms"]} ms')
        for g in gaps.get(addon, [])[:15]:
            print("    " + " | ".join(g))
    cur = {a: s for a, (s, _) in scores.items() if s is not None}
    if cur:
        print(f"\nmean {round(sum(cur.values()) / len(cur))}%")
    if "--update" in sys.argv:
        BASE.write_text("".join(f"{a} {v}\n" for a, v in sorted(cur.items())), encoding="utf-8")
        print("baseline saved")
    elif BASE.exists():
        old = dict(l.split() for l in BASE.read_text(encoding="utf-8").split("\n") if l)
        drops = [f"{a}: {old[a]} -> {v}" for a, v in cur.items() if a in old and v < int(old[a])]
        print("FAIL, score dropped: " + "; ".join(drops) if drops else "baseline: no drops")
        sys.exit(1 if drops else 0)


if __name__ == "__main__":
    main()
