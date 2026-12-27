"""Builds Tools/style-lab/out/names-preview-pick-mock.html (git-ignored: it holds the game's art): Nameplates & Names with a
pick beside each of the picture's three people. Font, window, places, gnoll, cat and human from the built
plates-names-clearer mock (its -build.py first); the Horde people cut from our own test's shots (runs q602f, q31e7), where
they stand on a plain dark panel.
python -I Tools/names-preview-pick-mock-build.py"""
import base64, io, json, pathlib, re
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
TOOLS = pathlib.Path(__file__).resolve().parent
OUT = TOOLS / "style-lab/out"
SHOTS = "C:/Program Files (x86)/World of Warcraft/_forever_/Screenshots/WoWScrnShot_122726_%s.png"
built = (OUT / "plates-names-clearer-mock.html").read_text(encoding="utf-8")
keep = json.JSONDecoder().raw_decode(built[built.index("const IMG=") + 10:])[0]


def cut(shot, box):
    a = np.asarray(shot.crop(box)).astype(int)
    mask = Image.fromarray(((np.abs(a - (20, 26, 23)).max(2) > 7) * 255).astype("uint8"))
    w, h = mask.size
    im = Image.new("L", (w + 2, h + 2), 0)
    im.paste(mask, (1, 1))
    ImageDraw.floodfill(im, (0, 0), 128)
    for y in range(h + 2):  # (a small hole is dark cloth, a big one the panel between the legs)
        for x in range(w + 2):
            if im.getpixel((x, y)) == 0:
                ImageDraw.floodfill(im, (x, y), 200)
                hole = np.asarray(im) == 200
                b = np.asarray(im).copy()
                b[hole] = 255 if hole.sum() <= 60 else 128
                im = Image.fromarray(b)
    alpha = Image.fromarray(((np.asarray(im)[1:-1, 1:-1] == 255) * 255).astype("uint8"))
    out = shot.crop(box).convert("RGBA")
    out.putalpha(alpha.filter(ImageFilter.GaussianBlur(.5)))
    out = out.crop(alpha.getbbox())
    buf = io.BytesIO()
    out.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


row, strip = (Image.open(SHOTS % n).convert("RGB") for n in ("110419", "111421"))
for name, x in (("tauren", 860), ("inn", 1328), ("trainer", 236), ("prof", 1484)):
    keep[name] = cut(row, (860 + x - 66, 540 + 40, 860 + x + 66, 540 + 147))
for name, x in (("flight", 397), ("quest", 552), ("grunt", 709), ("bank", 864), ("stable", 1024), ("vendor", 1176), ("repair", 1331)):
    keep[name] = cut(strip, (1010 + x - 60, 620 + 48, 1010 + x + 60, 620 + 182))
font = re.search(r"@font-face\{font-family:MarcellusHere;.*?\)\}", built).group(0)
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / "names-preview-pick-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONTS*/", font), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps(keep))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = OUT / "names-preview-pick-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
