"""Do the small boxes' edge lines show in the saved screenshots? (2026-12-18)

A kit test's size check passed while the Now pill had no top or bottom line in game (qace9..q786c): a line's size
says nothing of whether the game draws it (a line of exactly one pixel was dropped, qb9dc). /cine debug pilledge
logs, for every line, the pixels it should fill (EDGE|box|side|x0|y0|x1|y1, from the screenshot's top left) just
before the screenshot it belongs to. This reads those lines from a queue run's log and, in each png, looks at the
middle half of each line for a row brighter than the box's inside and the ground outside it.

    python -I Tools/edgeshot.py testQueue_q786c [forever]
    python -I Tools/edgeshot.py --latest [forever]    the newest pilledge run of that client (prerelease's check):
                                                      none, or older than the code it checks = listed, never a FAIL

Says OK or MISSING per box and side, and exits 1 if any is missing. Needs the game's Screenshots folder.
"""
import json
import os
import re
import subprocess
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SHOTS = [r"C:\Program Files (x86)\World of Warcraft\_forever_\Screenshots",
         r"C:\Program Files (x86)\World of Warcraft\_retail_\Screenshots"]


def lum(p):
    return 0.3 * p[0] + 0.59 * p[1] + 0.11 * p[2]


def check(im, side, x0, y0, x1, y1):
    """Rows (or columns) of the line's spot that are brighter than the pixels three away on both sides."""
    w, h = im.size
    horizontal = side in ("top", "bottom")
    if horizontal:
        xs = range(int(x0 + (x1 - x0) * 0.25), int(x0 + (x1 - x0) * 0.75) + 1)
        centre = (y0 + y1) / 2
        lo, hi = int(centre - 2), int(centre + 2)
        def at(a, b): return im.getpixel((a, b)) if 0 <= a < w and 0 <= b < h else (0, 0, 0)
        best = 0
        for pos in range(lo, hi + 1):
            hits = 0
            for x in xs[::max(1, len(xs) // 12)]:
                here, before, after = lum(at(x, pos)), lum(at(x, pos - 3)), lum(at(x, pos + 3))
                if here > before + 10 and here > after + 10 or here > max(before, after) + 25:
                    hits += 1
            best = max(best, hits / max(1, len(xs[::max(1, len(xs) // 12)])))
        return best
    ys = range(int(y0 + (y1 - y0) * 0.25), int(y0 + (y1 - y0) * 0.75) + 1)
    centre = (x0 + x1) / 2
    lo, hi = int(centre - 2), int(centre + 2)
    def at(a, b): return im.getpixel((a, b)) if 0 <= a < w and 0 <= b < h else (0, 0, 0)
    best = 0
    for pos in range(lo, hi + 1):
        hits = 0
        samples = ys[::max(1, len(ys) // 12)]
        for y in samples:
            here, before, after = lum(at(pos, y)), lum(at(pos - 3, y)), lum(at(pos + 3, y))
            if here > before + 10 and here > after + 10 or here > max(before, after) + 25:
                hits += 1
        best = max(best, hits / max(1, len(samples)))
    return best


CODE = ("Style/StyleThemes.lua", "Style/TintStyle.lua", "Dev/PillEdgeTest.lua")


def latest(client):
    """The newest finished pilledge run of this client, as testQueue_<id>, or why there is none to read."""
    import time
    history = os.path.join(ROOT, "Tools", "tests", "history.jsonl")
    best = None
    try:
        with open(history, encoding="utf-8") as f:
            for line in f:
                try:
                    r = json.loads(line)
                except ValueError:
                    continue
                if r.get("kind") == "result" and r.get("test") == "pilledge" and r.get("client") == client:
                    best = r
    except OSError:
        pass
    if not best:
        return None, "no pilledge run on %s yet (/cine debug pilledge, then Tools/edgeshot.py)" % client
    ran = time.mktime(time.strptime(best["at"], "%Y-%m-%d %H:%M"))
    newest = max((os.path.getmtime(os.path.join(ROOT, p)) for p in CODE if os.path.exists(os.path.join(ROOT, p))),
                 default=0)
    if newest > ran + 60:
        return None, "last pilledge run %s on %s is older than the code it checks: run it again" % (best["id"], client)
    return "testQueue_" + best["id"], ""


def main():
    from PIL import Image
    if sys.argv[1] == "--latest":
        client = sys.argv[2] if len(sys.argv) > 2 else "forever"
        name, why = latest(client)
        if not name:
            print("edgeshot: " + why)
            return 0
    else:
        name = sys.argv[1]
        client = sys.argv[2] if len(sys.argv) > 2 else "forever"
    text = subprocess.run([sys.executable, "-I", os.path.join(ROOT, ".claude", "skills", "test", "read_log.py"), name, client],
                          capture_output=True, text=True, encoding="utf-8", errors="replace").stdout
    if "EDGE|" not in text:  # (the game's saved file moves on: read_log keeps a copy of every log it saw)
        import glob
        kept = sorted(glob.glob(os.path.join(ROOT, "Tools", "tests", "logs", "*-%s-%sLog-*.txt" % (client, name))))
        if kept:
            with open(kept[-1], encoding="utf-8", errors="replace") as f:
                text = f.read()
    edges = []
    missing = total = 0
    for line in text.splitlines():
        m = re.search(r"EDGE\|([^|]*)\|(\w+)\|([-\d.]+)\|([-\d.]+)\|([-\d.]+)\|([-\d.]+)", line)
        if m:
            edges.append((m.group(1), m.group(2), *[float(m.group(i)) for i in range(3, 7)]))
            continue
        s = re.search(r"screenshot [^:]*: (WoWScrnShot_\w+)", line)
        if s and edges:
            path = next((os.path.join(d, s.group(1) + ".png") for d in SHOTS if os.path.exists(os.path.join(d, s.group(1) + ".png"))), None)
            if not path:
                print("no png for", s.group(1))
                edges = []
                continue
            im = Image.open(path).convert("RGB")
            bad = []
            for box, side, x0, y0, x1, y1 in edges:
                total += 1
                if check(im, side, x0, y0, x1, y1) < 0.6:
                    missing += 1
                    bad.append(f"{box!r} {side}")
            print(f"{s.group(1)}: {len(edges)} lines, {len(bad)} missing" + (": " + "; ".join(bad[:12]) if bad else ""))
            edges = []
    print(f"edgeshot: {total} lines read, {missing} not drawn")
    return 1 if missing or not total else 0


if __name__ == "__main__":
    sys.exit(main())
