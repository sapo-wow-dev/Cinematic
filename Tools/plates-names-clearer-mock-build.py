"""Builds Tools/style-lab/out/plates-names-clearer-mock.html (git-ignored: it holds the game's art): Nameplates & Names,
a clearer round. Art, font and window from the built show-one-page mock (show-one-page-mock-build.py first). The bodies are
the game's own models, cut out of our Controls test's screenshots (2026-12-25) by taking the empty forest away.
python -I Tools/plates-names-clearer-mock-build.py"""
import base64, io, json, pathlib, re
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
TOOLS = pathlib.Path(__file__).resolve().parent
OUT = TOOLS / "style-lab/out"
built = (OUT / "show-one-page-mock.html").read_text(encoding="utf-8")
img = json.JSONDecoder().raw_decode(built[built.index('{"img"'):])[0]["img"]
keep = {k: v for k, v in img.items() if k in ("atworld", "atinstance")}


def shot(client, name):
    path = "C:/Program Files (x86)/World of Warcraft/_%s_/Screenshots/WoWScrnShot_122526_%s.png" % (client, name)
    return np.asarray(Image.open(path).convert("RGB")).astype(int)


def solid(mask):
    """The biggest piece of a mask, its small holes filled (a big one is the ground between the legs)."""
    h, w = mask.shape
    a = np.asarray(Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))) > 127
    seen, best = np.zeros_like(a), []
    for y, x in zip(*np.nonzero(a)):
        if seen[y, x]:
            continue
        todo, piece = [(y, x)], []
        seen[y, x] = True
        while todo:
            p = todo.pop()
            piece.append(p)
            for q in ((p[0] + 1, p[1]), (p[0] - 1, p[1]), (p[0], p[1] + 1), (p[0], p[1] - 1)):
                if 0 <= q[0] < h and 0 <= q[1] < w and a[q] and not seen[q]:
                    seen[q] = True
                    todo.append(q)
        if len(piece) > len(best):
            best = piece
    im = Image.new("L", (w + 2, h + 2), 0)
    for y, x in best:
        im.putpixel((x + 1, y + 1), 255)
    ImageDraw.floodfill(im, (0, 0), 128)
    for y in range(h + 2):
        for x in range(w + 2):
            if im.getpixel((x, y)) == 0:
                hole = im.copy()
                ImageDraw.floodfill(hole, (x, y), 200)
                ImageDraw.floodfill(im, (x, y), 255 if (np.asarray(hole) == 200).sum() <= 45 else 128)
    return np.asarray(im)[1:-1, 1:-1] != 128


def cut(figure, empty, box, feet, least):
    x0, y0, x1, y1 = box
    a = figure[y0:y1, x0:x1]
    d = a - empty[y0:y1, x0:x1]
    rows = np.arange(y0, y1)[:, None] * np.ones((1, x1 - x0))
    shade = (d.max(2) <= 2) & (d.max(2) - d.min(2) < 14) & (rows > feet - 34)  # (its shade on the ground: darker, no other color)
    alpha = Image.fromarray((solid((np.abs(d).max(2) > least) & ~shade & (rows < feet + 2)) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(.6))
    im = Image.fromarray(a.astype("uint8")).convert("RGBA")
    im.putalpha(alpha)
    im = im.crop(alpha.point(lambda v: 255 if v > 20 else 0).getbbox())
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


both, bare, animal, turned = shot("forever", "214651"), shot("forever", "214710"), shot("retail", "221812"), shot("forever", "224358")
empty = np.roll(shot("forever", "214705"), -186, 1)  # (the same forest seen 186 px round: nobody in the middle)
keep["mFoe"] = cut(both, bare, (1180, 354, 1280, 492), 486, 26)
keep["mNpc"] = cut(both, bare, (795, 370, 860, 480), 473, 26)
keep["mCat"] = cut(animal, empty, (985, 400, 1070, 507), 502, 20)
keep["mFriend"] = cut(turned, np.roll(empty, -34, 0), (1000, 345, 1080, 480), 476, 20)
font = re.search(r"@font-face\{font-family:MarcellusHere;.*?\)\}", built).group(0)
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / "plates-names-clearer-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONTS*/", font), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps(keep))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = OUT / "plates-names-clearer-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
