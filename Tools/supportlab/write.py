"""Support Lab step 8: the draft the page saved (CinematicDB.supportLab) becomes
Support/<Addon>.lua in the house style, and the Support block of both TOCs.

  python -I Tools/supportlab/write.py <Addon> [--saved FILE] [--stdout] [--force]

Reads the newest saved-variables file that has a draft for the addon (or --saved).
Writes only frames the draft is sure of (one row each) and the ones left alone;
an Ask nobody answered is listed in a comment, never turned on. Traps become a
comment for a person: logic stays hand-written (plan section 2.3).
Won't overwrite an existing Support file without --force.
"""
import glob
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WOW = Path(r"C:\Program Files (x86)\World of Warcraft")


def find_saved(addon):
    best = None
    for path in glob.glob(str(WOW / "*" / "WTF" / "Account" / "*" / "SavedVariables" / "Cinematic*.lua")):
        text = Path(path).read_text(encoding="utf-8", errors="replace")
        if '["supportLab"]' in text and f'["{addon}"]' in text.split('["supportLab"]', 1)[1]:
            if best is None or os.path.getmtime(path) > os.path.getmtime(best):
                best = path
    return best


def read_draft(text, addon):
    block = text.split('["supportLab"]', 1)[1]
    m = re.search(r'\["%s"\]\s*=\s*\{' % re.escape(addon), block)
    if not m:
        return None
    depth, i = 1, m.end()
    while depth and i < len(block):
        depth += {"{": 1, "}": -1}.get(block[i], 0)
        i += 1
    body = block[m.end():i]
    inner = body.split('["lines"]', 1)[1] if '["lines"]' in body else body
    end = inner.find("}")  # the lines table only (not the keys after it)
    lines = re.findall(r'"((?:[^"\\]|\\.)*)"', inner[:end] if end > 0 else inner)
    fam = re.search(r'\["family"\]\s*=\s*"([^"]*)"', body)
    return {"lines": lines, "family": fam.group(1) if fam else ""}


def build(addon, draft):
    sure, ask, leave, traps = [], [], [], []
    for line in draft["lines"]:
        if line.startswith("@"):
            traps.append(line[1:].replace("|", ": "))
            continue
        name, verdict, row, clues = (line.split("|") + ["", "", ""])[:4]
        {"sure": sure, "ask": ask, "leave": leave}.get(verdict, ask).append((name, row, clues))
    out = [f"-- Cinematic: {addon}. Drafted by Support Lab (Tools/supportlab/write.py) from the addon's own",
           "-- frames; read it, then fix by hand what the draft marks. Frame names only: a row it can only guess at (own row,",
           "-- a bar row?) is left for a person, so a frame with no follows has its own row.", "local _, ns = ...",
           "local L = ns.L", ""]
    if sure:
        out.append("for _, known in ipairs({")
        for i, (name, row, clues) in enumerate(sure):
            key = (addon[:1].lower() + addon[1:] + re.sub(r"^%s" % re.escape(addon), "", name)).replace("_", "")
            out.append(f'\t{{ key = "{key}", label = "{name}", about = L["a frame found by Support Lab"], names = {{ "{name}" }}'
                       + (f', follows = "{row}"' if row and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", row) else "") + " },  -- " + clues)
        out += ["}) do", f'\tknown.addon, known.short = "{addon}", known.label', "\ttable.insert(ns.ADDON_FRAMES, known)", "end", ""]
    else:
        out += [f'table.insert(ns.ADDON_NOTES, {{ addon = "{addon}", label = "{addon}", works = L["Drafted by Support Lab"],',
                f'\tabout = L["{addon} was read by Support Lab: no frame was sure."] }})', ""]
    if leave:
        out.append(f'ns.WhenAddonLoads("{addon}", function()')
        out.append("\tns.LeaveAlone({ " + ", ".join(f'"{n}"' for n, _, _ in leave) + " })")
        out += ["end)", ""]
    if ask:
        out.append("-- ASKED, nobody answered (not turned on):")
        out += [f"--   {n}  [{c}]" for n, _, c in ask]
        out.append("")
    if traps:
        out.append("-- NEEDS A PERSON (logic a map can't say):")
        out += [f"--   {t}" for t in traps]
        out.append("")
    return "\n".join(out)


def add_to_tocs(addon):
    for name in ("Cinematic.toc", "CinematicDev.toc"):
        path = ROOT / name
        raw = path.read_bytes().decode("utf-8")
        entry = f"Support\\{addon}.lua"
        if entry in raw:
            continue
        nl = "\r\n" if "\r\n" in raw else "\n"
        lines = raw.split(nl)
        last = max(i for i, l in enumerate(lines) if l.startswith("Support\\"))
        lines.insert(last + 1, entry)
        path.write_bytes(nl.join(lines).encode("utf-8"))
        print("added to " + name)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not args:
        sys.exit(__doc__)
    addon = args[0]
    saved = sys.argv[sys.argv.index("--saved") + 1] if "--saved" in sys.argv else find_saved(addon)
    if not saved:
        sys.exit(f"no saved draft for {addon}: press Add support on the Support Lab page, then /reload")
    draft = read_draft(Path(saved).read_text(encoding="utf-8", errors="replace"), addon)
    if not draft:
        sys.exit("no draft in " + saved)
    text = build(addon, draft)
    if "--stdout" in sys.argv:
        print(text)
        return
    target = ROOT / "Support" / f"{addon}.lua"
    if target.exists() and "--force" not in sys.argv:
        sys.exit(f"{target.name} exists: extend it by hand, or --force")
    target.write_text(text, encoding="utf-8")
    add_to_tocs(addon)
    print(f"wrote {target.relative_to(ROOT)} from {saved}")


if __name__ == "__main__":
    main()
