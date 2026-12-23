"""Support Lab step 5 (offline): learn each installed addon from its code alone
(the Code and Names clues), vote, and compare with what we decided by hand.

  python -I Tools/supportlab/backtest.py [Addon ...] [--client _forever_] [-v]

Truth = frames named in Support/<Addon>.lua (handled) plus the frames in
Tools/offline/addon-frames/<Addon>.txt (left alone, with why). Per frame:
Same, Missed (truth frame the clues never found), Differs (handled vs left
alone), Extra (clues say handle, nobody decided it). Score = Same / (Same +
Missed + Differs). Rows aren't compared yet (needs the in-game Screen clue).
Plan: Tools/addon-support-2-plan.md section 3.
"""
import fnmatch
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import corpus  # noqa: E402

ROOT = corpus.ROOT
WOW = Path(r"C:\Program Files (x86)\World of Warcraft")
CREATE = re.compile(r"CreateFrame\s*\(\s*[\"'][A-Za-z]+[\"']\s*,\s*[\"']([A-Za-z][\w]*)[\"']")
# the same name through an addon's own wrapper (CreateStyledFrame("Frame", "Name", ...)) or a global set by hand
WRAPPED = re.compile(r"\b[A-Za-z_.:]*(?:Frame|Button|Create)[A-Za-z_]*\s*\(\s*[\"'](?:Frame|Button|StatusBar|ScrollFrame|CheckButton|Cooldown|EditBox|Slider)[\"']\s*,\s*[\"']([A-Za-z][\w]*)[\"']")
PCALLED = re.compile(r"pcall\s*\(\s*CreateFrame\s*,\s*[\"'][A-Za-z]+[\"']\s*,\s*[\"']([A-Za-z][\w]*)[\"']")
GLOBALSET = re.compile(r"_G\[\s*[\"']([A-Za-z][\w]*)[\"']\s*\]\s*=")
XMLNAME = re.compile(r"<(?:Frame|Button|StatusBar|ScrollFrame|CheckButton|Cooldown|EditBox|Slider)\b[^>]*\bname=\"([A-Za-z][\w$]*)\"")
WINDOW = re.compile(r"(Options|Settings|Config|Setup|Window|Dialog|Popup|Tooltip|Welcome|Wizard|Guide|Editor|Panel|Proxy|Owner|Catcher|Capture|Helper|Template|Gallery|Dev|Tutorial|Profiler|Search|Report|Sizer|Diagram|Integration|Toast|Pane|Keybind|Binding|Minimap.*Button|MinimapButton|QuestLog|AutoComplete|Header|Mover)", re.I)
ROW_WORDS = re.compile(r"(player|target|focus|pet|party|raid|cast|buff|aura|minimap|chat|quest|tracker|objective|bar|bag|micro|stance|totem|cooldown|meter|loot|plate|unitframe|xp|rep)", re.I)


def addon_frames(addon, client):
    """Named frames the addon's own files create: {name: clue set}."""
    root = WOW / client / "Interface" / "AddOns" / addon
    found = {}
    if not root.is_dir():
        return None
    for path in root.rglob("*"):
        if path.suffix not in (".lua", ".xml") or "Libs" in path.parts or "Locales" in path.parts:
            continue
        text = path.read_text(encoding="utf-8", errors="replace")
        for n in CREATE.findall(text) + PCALLED.findall(text) + WRAPPED.findall(text) + GLOBALSET.findall(text):
            if "%" not in n and "$" not in n:
                found.setdefault(n, set()).add("code")
        if path.suffix == ".xml":
            for n in XMLNAME.findall(text):
                if "$" not in n:
                    found.setdefault(n, set()).add("code")
    return found


def verdict(name, clues):
    """Vote: leave when the name says window/helper; handle when a row word agrees; else ask."""
    votes = {"leave": 0, "handle": 0}
    if WINDOW.search(name):
        votes["leave"] += 2  # a window word counts double: windows draw too (same as Dev/SupportLab.lua)
        clues.add("names")
    if ROW_WORDS.search(name):
        votes["handle"] += 1
        clues.add("names")
    if votes["leave"] > votes["handle"]:
        return "leave"
    if votes["handle"] > votes["leave"]:
        return "handle"
    return "ask"


def truth_for(addon):
    row = corpus.analyse(corpus.SUPPORT / f"{addon}.lua")
    # a lowercase name is a row key and an addon-less name a game frame: neither is a frame the addon makes
    own = lambda n: n[:1].isupper() and n.lower().startswith(addon.lower()[:5])  # noqa: E731
    handled = {n for n, a in row["truth"].items() if a != "leave" and own(n)}
    left = {n for n, a in row["truth"].items() if a == "leave"}
    lst = ROOT / "Tools" / "offline" / "addon-frames" / f"{addon}.txt"
    if lst.exists():
        for line in lst.read_text(encoding="utf-8").splitlines():
            if line.strip() and not line.startswith("#"):
                left.add(line.split()[0])
    return handled, left


def matches(name, pats):
    out = False
    for p in pats:
        if "%" in p or "^" in p:  # a Lua pattern
            rx = "^" + re.sub(r"%d", r"\\d", p.strip("^$")).replace("%", "") + "$"
            try:
                out = out or re.match(rx, name) is not None
            except re.error:
                pass
        elif "*" in p:
            out = out or fnmatch.fnmatch(name, p)
        else:
            out = out or name == p
    return out


def run(addon, client, verbose):
    frames = addon_frames(addon, client)
    if frames is None:
        return None
    handled, left = truth_for(addon)
    if not handled and not left:
        return {"addon": addon, "skip": "no named frames in the truth"}
    same = missed = differs = extra = 0
    notes = []
    verdicts = {n: verdict(n, c) for n, c in frames.items()}
    for t in sorted(handled):
        hit = [n for n in frames if matches(n, [t])] or ([t] if t in frames else [])
        if not hit:
            missed += 1
            notes.append(f"Missed  {t} (handled by hand; its code never names it)")
            continue
        v = [verdicts[n] for n in hit]
        if all(x == "leave" for x in v):
            differs += 1
            notes.append(f"Differs {t} (hand handles, clues leave)")
        else:
            same += 1
    for t in sorted(left):
        hit = [n for n in frames if matches(n, [t])]
        if hit and any(verdicts[n] == "handle" for n in hit):
            differs += 1
            notes.append(f"Differs {t} (hand leaves alone, clues handle)")
        elif hit:
            same += 1
    for n, v in sorted(verdicts.items()):
        known = matches(n, handled) or matches(n, left)
        if v == "handle" and not known:
            extra += 1
            notes.append(f"Extra   {n} (clues handle it; nobody decided)")
    denom = same + missed + differs
    return {"addon": addon, "same": same, "missed": missed, "differs": differs, "extra": extra,
            "found": len(frames), "score": round(100 * same / denom) if denom else None, "notes": notes}


def main():
    argv = sys.argv[1:]
    client = "_forever_"
    if "--client" in argv:
        client = argv[argv.index("--client") + 1]
    verbose = "-v" in argv
    names = [a for a in argv if not a.startswith("-") and a != client]
    if not names:
        names = [p.stem for p in sorted(corpus.SUPPORT.glob("*.lua"))]
    print(f'{"addon":26}{"score":>6}{"same":>6}{"miss":>6}{"diff":>6}{"extra":>6}{"found":>7}')
    scores, results = [], []
    for a in names:
        r = run(a, client, verbose)
        if r:
            results.append(r)
        if r is None:
            print(f"{a:26}  not installed")
            continue
        if "skip" in r:
            print(f"{a:26}  {r['skip']}")
            continue
        scores.append(r["score"] if r["score"] is not None else 0)
        print(f'{a:26}{str(r["score"]) + "%":>6}{r["same"]:>6}{r["missed"]:>6}{r["differs"]:>6}{r["extra"]:>6}{r["found"]:>7}')
        if verbose:
            for n in r["notes"][:25]:
                print("    " + n)
    if scores:
        print(f"\n{len(scores)} addons scored, mean {round(sum(scores) / len(scores))}%")
    base = Path(__file__).with_name("backtest-baseline.txt")
    cur = {r["addon"]: r["score"] for r in results if r.get("score") is not None}
    if "--update" in argv:
        base.write_text("".join(f"{a} {v}\n" for a, v in sorted(cur.items())), encoding="utf-8")
        print(f"baseline saved: {base.name}")
    elif base.exists() and not [a for a in argv if not a.startswith("-")]:
        old = dict(l.split() for l in base.read_text(encoding="utf-8").split("\n") if l)
        drops = [f"{a}: {old[a]} -> {v}" for a, v in cur.items() if a in old and v < int(old[a])]
        print("FAIL, score dropped: " + "; ".join(drops) if drops else "baseline: no drops")
        if drops:
            sys.exit(1)


if __name__ == "__main__":
    main()
