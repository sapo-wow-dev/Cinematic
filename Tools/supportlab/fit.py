"""Support Lab: fit the Shape clue (plan section 11.3, step 2).

A frame the addon makes later has no live frame, so only its name and the code that
creates it speak. This learns, from the frames our hand support decided, which name
shapes mean "handle" and which mean "leave alone": naive Bayes over name pieces
(CamelCase words, the last word, the first word, digits), logs-odds per piece.

  python -I Tools/supportlab/fit.py            held-out score (leave one addon out), no files written
  python -I Tools/supportlab/fit.py --write    also writes Dev/SupportLabShape.lua (the model, dev only)
  python -I Tools/supportlab/fit.py --vectors  prints the test vectors the Lua side checks

Held-out: each addon is scored by a model that never saw it. That is the first honest
score; the window-word list in backtest.py was tuned on all addons.
"""
import math
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import backtest  # noqa: E402
import corpus  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Dev" / "SupportLabShape.lua"
MIN_COUNT = 2     # a piece seen fewer times than this says nothing
SURE = 1.5        # summed log-odds past this: a vote (Lua reads the same number)
KEEP = 0.35       # a piece weaker than this is left out of the table


def split_words(seg):
    """CamelCase words of one letters-and-digits run. Digits run becomes '#'.
    (Lua's SL shape code does exactly this, char by char.)"""
    out, i, n = [], 0, len(seg)
    while i < n:
        c = seg[i]
        if c.isdigit():
            while i < n and seg[i].isdigit():
                i += 1
            out.append("#")
        elif c.isalpha():
            j = i
            if c.isupper():
                k = i
                while k < n and seg[k].isalpha() and seg[k].isupper():
                    k += 1
                if k - i > 1:
                    # an upper run: "UIParent" = UI + Parent; "HUD" alone stays one word
                    if k < n and seg[k].isalpha() and seg[k].islower():
                        out.append(seg[i:k - 1].lower())
                        i = k - 1
                        continue
                    out.append(seg[i:k].lower())
                    i = k
                    continue
                j = i + 1
            while j < n and seg[j].isalpha() and seg[j].islower():
                j += 1
            out.append(seg[i:j].lower())
            i = j
        else:
            i += 1
    return out


def pieces(name, addon):
    """The features of a frame name, the addon's own name taken off the front."""
    if addon and name[:len(addon)].lower() == addon.lower():
        name = name[len(addon):]
    words = []
    for seg in re.split(r"[^A-Za-z0-9]+", name):
        if seg:
            words += split_words(seg)
    feats = set(words)
    if words:
        feats.add("last:" + words[-1])
        feats.add("first:" + words[0])
    if "_" in name:
        feats.add("_")
    return sorted(feats)


def examples():
    """(addon, name, label) for every code name our hand support decided."""
    out = []
    for p in sorted(corpus.SUPPORT.glob("*.lua")):
        addon = p.stem
        frames = backtest.addon_frames(addon, "_forever_")
        if not frames:
            continue
        handled, left = backtest.truth_for(addon)
        for n in frames:
            if backtest.matches(n, handled):
                out.append((addon, n, "handle"))
            elif backtest.matches(n, left):
                out.append((addon, n, "leave"))
    return out


def train(rows):
    c = {"handle": {}, "leave": {}}
    tot = {"handle": 0, "leave": 0}
    for addon, name, label in rows:
        tot[label] += 1
        for f in pieces(name, addon):
            c[label][f] = c[label].get(f, 0) + 1
    model = {}
    for f in set(c["handle"]) | set(c["leave"]):
        h, l = c["handle"].get(f, 0), c["leave"].get(f, 0)
        if h + l < MIN_COUNT:
            continue
        w = math.log((h + 0.5) / (tot["handle"] + 1)) - math.log((l + 0.5) / (tot["leave"] + 1))
        # the part of it that is the piece, not the class sizes
        w -= 0.0
        if abs(w) >= KEEP:
            model[f] = round(w, 2)
    prior = math.log((tot["handle"] + 1) / (tot["leave"] + 1))
    return model, round(prior, 2)


def score(model, name, addon):
    return sum(model.get(f, 0) for f in pieces(name, addon))


def rule_votes(name):
    """What Code + Names say without the Shape clue (as in SupportLab.lua)."""
    win = bool(backtest.WINDOW.search(name))
    row = bool(backtest.ROW_WORDS.search(name))
    handle = leave = 0
    if win:
        leave += 2 + 2  # Code and Names both say window, each counts double
    else:
        handle += 1  # Code: its code creates it
        if row:
            handle += 1
    return handle, leave


def verdict(handle, leave):
    if leave > handle:
        return "leave"
    if handle >= 2 and leave == 0:
        return "sure"
    if handle == 0:
        return "leave"
    return "ask"


def evaluate(rows, use_shape):
    by = {}
    for r in rows:
        by.setdefault(r[0], []).append(r)
    tally = {"sure_ok": 0, "sure_bad": 0, "leave_ok": 0, "leave_bad": 0, "ask_h": 0, "ask_l": 0}
    for addon, mine in by.items():
        model = train([r for r in rows if r[0] != addon])[0] if use_shape else None
        for _, name, label in mine:
            h, l = rule_votes(name)
            if use_shape:
                s = score(model, name, addon)
                if s >= SURE:
                    h += 1
                elif s <= -SURE:
                    l += 1
            v = verdict(h, l)
            if v == "sure":
                tally["sure_ok" if label == "handle" else "sure_bad"] += 1
            elif v == "leave":
                tally["leave_ok" if label == "leave" else "leave_bad"] += 1
            else:
                tally["ask_h" if label == "handle" else "ask_l"] += 1
    return tally


def show(title, t):
    n = sum(t.values())
    decided = t["sure_ok"] + t["sure_bad"] + t["leave_ok"] + t["leave_bad"]
    right = t["sure_ok"] + t["leave_ok"]
    print(f"{title:28} decided {decided}/{n} ({100 * decided // n}%), right {right}/{decided} "
          f"({100 * right // max(decided, 1)}%); sure {t['sure_ok']} ok {t['sure_bad']} wrong; "
          f"leave {t['leave_ok']} ok {t['leave_bad']} wrong; ask {t['ask_h'] + t['ask_l']}")


def lua_table(model):
    items = ['\t["%s"] = %s,' % (k.replace('"', ""), v) for k, v in sorted(model.items())]
    return "\n".join(items)


VECTORS = [("FishFryActionBar", "FishFry"), ("GuidelimeOngoingWindow", "Guidelime"), ("HealKitRaid3", "HealKit"),
           ("EUI_SecondaryStats", "EllesmereUI"), ("UIParentFoo2Bar", "X"), ("AB_Bar10", "AB")]


def main():
    rows = examples()
    h = sum(1 for r in rows if r[2] == "handle")
    print(f"{len(rows)} decided frames from {len({r[0] for r in rows})} addons: {h} handled, {len(rows) - h} left alone")
    show("rules (Code + Names)", evaluate(rows, False))
    show("rules + Shape (held out)", evaluate(rows, True))
    model, prior = train(rows)
    if "--vectors" in sys.argv:
        for name, addon in VECTORS:
            print(name, addon, pieces(name, addon), round(score(model, name, addon), 2))
    if "--write" in sys.argv:
        vec = "\n".join('\t{ "%s", "%s", %.2f },' % (n, a, score(model, n, a)) for n, a in VECTORS)
        OUT.write_text(
            "-- Generated by Tools/supportlab/fit.py: do not edit. The Shape clue's model (dev only):\n"
            "-- name pieces and how far each leans to 'handle' (+) or 'leave alone' (-). No addon code.\n"
            "local _, ns = ...\n"
            "ns.SUPPORTLAB_SHAPE = { sure = %s, prior = %s,\n weights = {\n%s\n },\n vectors = {\n%s\n } }\n"
            % (SURE, prior, lua_table(model), vec), encoding="utf-8")
        print(f"wrote {OUT.name}: {len(model)} pieces")


if __name__ == "__main__":
    main()
