"""Builds Tools/style-lab/out/quest-vision-medal-closeup.png: the medal on a real nameplate and target frame, at the shot's
own pixels, and the same pixels enlarged. Its art comes from quest-vision-menu-mock.html (build that first).
python -I Tools/quest-vision-medal-closeup.py"""
import base64, io, pathlib, re
from PIL import Image, ImageDraw
OUT = pathlib.Path(__file__).resolve().parent / "style-lab" / "out"
page = (OUT / "quest-vision-menu-mock.html").read_text(encoding="utf-8")
def art(name):
    data = re.search(r'"%s": "data:image/png;base64,([^"]+)"' % name, page).group(1)
    return Image.open(io.BytesIO(base64.b64decode(data))).convert("RGBA")
def medal(size, have):
    n = 1024
    im = art("medal").resize((n, n), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    for r, wide, color in ((0.875, 0.15, (255, 207, 63)), (0.825, 0.05, (255, 242, 184))):  # (the arc's outer edge, its width)
        e = n / 2 * r
        d.arc((n / 2 - e, n / 2 - e, n / 2 + e, n / 2 + e), -90, -90 + 360 * have, fill=color, width=int(n / 2 * wide))
    bag = art("bag")
    bag = bag.resize((int(n * 0.6 * bag.width / bag.height), int(n * 0.6)), Image.LANCZOS)
    im.alpha_composite(bag, ((n - bag.width) // 2, (n - bag.height) // 2))
    return im.resize((size, size), Image.LANCZOS)
shot = Image.open("C:/Program Files (x86)/World of Warcraft/_forever_/Screenshots/WoWScrnShot_122226_092331.png").convert("RGB")
def place(box, at, size):
    im = shot.crop(box)
    m = medal(size, 5 / 8)
    im.paste(m, (at[0] - size // 2, at[1] - size // 2), m)
    return im
plate = place((660, 317, 1060, 417), (62, 50), 28)    # left of the bar, 4 off it
target = place((1240, 850, 1500, 950), (25, 51), 30)
gap = 24
sheet = Image.new("RGB", (1200 + 2 * gap, 100 + 300 + 400 + 4 * gap), (16, 16, 16))
sheet.paste(plate, (gap, gap))
sheet.paste(target, (gap * 2 + 400, gap))
sheet.paste(plate.resize((1200, 300), Image.NEAREST), (gap, 100 + 2 * gap))
sheet.paste(target.resize((1040, 400), Image.NEAREST), (gap, 400 + 3 * gap))
sheet.save(OUT / "quest-vision-medal-closeup.png")
