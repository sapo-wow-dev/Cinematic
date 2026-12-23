"""Support Lab step 1: the corpus. Reads every Support/*.lua and says what each
one is made of: DATA (frame rows and declarative calls only), MIXED (some logic)
or LOGIC (mostly code), plus the truth set: the frames it names and the action
each gets. Plan: Tools/addon-support-2-plan.md.

  python -I Tools/supportlab/corpus.py            table of all files
  python -I Tools/supportlab/corpus.py FishFry    one file's truth
  python -I Tools/supportlab/corpus.py --json     the truth set as JSON
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SUPPORT = ROOT / "Support"

# Calls that only declare a decision: their lines are data.
DECLARE = re.compile(
    r"ns\.(ADDON_FRAMES|ADDON_NOTES|LeaveAlone|FadeWithRows?|FollowOwnAlpha|HOVER_BY_RECT|NO_SECRET_ALPHA|"
    r"AddConflict|AddFeatureYield|AddFrameMap|AddonKitExpect|WhenAddonLoads|FadeFoundByName|ClaimLinkPart|"
    r"AddPortraitFrame|AddPowerBarFrame|AddPetFrame)|table\.insert\(ns\.ADDON_FRAMES")
# Anything here is logic.
LOGIC = re.compile(r"\b(function|hooksecurefunc|C_Timer|CreateFrame|AddScanner|HookScript|SetScript|"
                   r"while|repeat|C_|GetChildren|EnumerateFrames|SetPoint|SetAlpha|GetAlpha)\b")
NAMES = re.compile(r'"([A-Za-z][A-Za-z0-9_%.*+\-\^\$\[\]]{3,})"')
KEY_ACTION = [
    ("leave", re.compile(r"LeaveAlone(?:Frame)?\s*\(")),
    ("follow", re.compile(r"FollowOwnAlpha\s*\(")),
    ("hover", re.compile(r"HOVER_BY_RECT")),
    ("nosecret", re.compile(r"NO_SECRET_ALPHA")),
    ("fadewith", re.compile(r"FadeWithRows?\s*\(")),
    ("row", re.compile(r"ADDON_FRAMES")),
]


def code_lines(text):
    out = []
    for raw in text.splitlines():
        line = raw.split("--")[0].strip()
        if line:
            out.append(line)
    return out


TOK = re.compile(r'\b(function|if|for|while|do|repeat|until|end|then|elseif)\b')


def classify_lines(lines):
    """data/logic split by block nesting: a line inside a function that is not a
    WhenAddonLoads callback, or inside if/while/repeat, is logic."""
    stack, data, logic = [], 0, 0
    for ln in lines:
        flat = re.sub(r'"[^"\n]*"', '""', ln)
        toks = TOK.findall(flat)
        in_logic = any(k in ("fn", "if", "while", "repeat") for k in stack)
        opened_logic = False
        for t in toks:
            if t == "function":
                stack.append("wrap" if "WhenAddonLoads" in ln else "fn")
                opened_logic = opened_logic or stack[-1] == "fn"
            elif t == "if":
                stack.append("if")
                opened_logic = True
            elif t == "for":
                stack.append("for")
            elif t == "while":
                stack.append("while")
                opened_logic = True
            elif t == "repeat":
                stack.append("repeat")
                opened_logic = True
            elif t == "do":
                if not stack or stack[-1] not in ("for", "while"):
                    stack.append("do")
            elif t in ("end", "until"):
                if stack:
                    stack.pop()
        if in_logic or opened_logic:
            logic += 1
        else:
            data += 1
    return data, logic


def analyse(path):
    text = path.read_text(encoding="utf-8", errors="replace")
    lines = code_lines(text)
    data, logic = classify_lines(lines)
    total = max(1, data + logic)
    share = logic / total
    kind = "DATA" if logic == 0 else ("MIXED" if share < 0.35 else "LOGIC")
    actions = {}
    for ln in lines:
        for name, rx in KEY_ACTION:
            if rx.search(ln):
                actions[name] = actions.get(name, 0) + 1
    # truth: names with the action of the construct they sit in
    truth = {}
    for m in re.finditer(r"(?s)(LeaveAlone(?:Frame)?|FollowOwnAlpha|HOVER_BY_RECT|NO_SECRET_ALPHA|FadeWithRows?|names\s*=|patterns\s*=)\s*[\(\[{=]?\s*(\{[^{}]*\}|\"[^\"]*\"|\[\"[^\"]*\"\])", text):
        act = {"LeaveAlone": "leave", "LeaveAloneFrame": "leave", "FollowOwnAlpha": "follow", "HOVER_BY_RECT": "hover",
               "NO_SECRET_ALPHA": "nosecret", "FadeWithRow": "fadewith", "FadeWithRows": "fadewith"}.get(m.group(1).strip(), "row")
        for n in NAMES.findall(m.group(2)):
            truth.setdefault(n, act)
    return {"file": path.name, "addon": path.stem, "lines": len(lines), "logic": logic, "share": round(share, 2),
            "kind": kind, "actions": actions, "truth": truth}


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    rows = [analyse(p) for p in sorted(SUPPORT.glob("*.lua"))]
    if "--json" in sys.argv:
        print(json.dumps({r["addon"]: r["truth"] for r in rows}, indent=1))
        return
    if args:
        for r in rows:
            if r["addon"].lower() == args[0].lower():
                print(r["file"], r["kind"], f'{r["lines"]} lines, {r["logic"]} logic ({r["share"]})')
                for n, a in r["truth"].items():
                    print(f"  {a:9} {n}")
        return
    cnt = {"DATA": 0, "MIXED": 0, "LOGIC": 0}
    print(f'{"addon":28}{"kind":7}{"lines":>6}{"logic":>6}  truth names')
    for r in rows:
        cnt[r["kind"]] += 1
        print(f'{r["addon"]:28}{r["kind"]:7}{r["lines"]:>6}{r["logic"]:>6}  {len(r["truth"])}')
    print(f'\n{len(rows)} files: {cnt["DATA"]} DATA, {cnt["MIXED"]} MIXED, {cnt["LOGIC"]} LOGIC; '
          f'{sum(len(r["truth"]) for r in rows)} named frames in the truth set')


if __name__ == "__main__":
    main()
