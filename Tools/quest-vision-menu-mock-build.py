"""Builds Tools/style-lab/out/quest-vision-menu-mock.html (git-ignored: it holds the game's art): Quest Vision as one page,
and its marks on a real game shot. Our own new art (medal, speech bubble, light shaft) is drawn here, by Art below.
The figures come from combat-text-one-page-mock.html (its build cuts them out of the author's screenshots): build that first.
python -I Tools/quest-vision-menu-mock-build.py"""
import base64, io, json, pathlib, re, struct
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT, OUT = TOOLS.parent, TOOLS / "style-lab" / "out"
GAME = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_")
ART = GAME / "BlizzardInterfaceArt/Interface"


def blp(name):
    path = ART / name
    data = path.read_bytes()
    if data[8] == 3:  # (plain BGRA: Pillow can't read these)
        w, h = struct.unpack("<II", data[12:20])
        at = struct.unpack("<I", data[20:24])[0]
        return Image.frombytes("RGBA", (w, h), data[at:at + w * h * 4], "raw", "BGRA")
    return Image.open(path).convert("RGBA")


def tight(im):
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox())


def ours(name):
    return Image.open(ROOT / "Textures" / (name + ".tga")).convert("RGBA")


def tint(im, rgb):  # (white art in a color, as SetVertexColor)
    r, g, b, a = im.split()
    return Image.merge("RGBA", [c.point(lambda v, k=k: v * k // 255) for c, k in zip((r, g, b), rgb)] + [a])


def medal(n=256):
    """A dark struck coin with a bronze rim and a groove the progress fills. Lit from the top left."""
    y, x = np.mgrid[0:n, 0:n].astype(float)
    x, y = (x - (n - 1) / 2) / (n / 2), (y - (n - 1) / 2) / (n / 2)
    r, light = np.hypot(x, y), np.clip(0.5 - (x + y) * 0.45, 0, 1)
    rgb = np.zeros((n, n, 3))
    face = np.array([15, 11, 8]) * np.ones((n, n, 1))  # (nearly black: the icon stands out at a nameplate's size)
    rim = np.array([74, 46, 20]) + (np.array([246, 206, 128]) - np.array([74, 46, 20])) * (light ** 1.6)[..., None]
    groove = np.array([14, 10, 7]) * np.ones((n, n, 1))
    rgb[:] = face
    rgb[r > 0.69] = rim[r > 0.69] * 0.8
    rgb[r > 0.72] = groove[r > 0.72]
    rgb[r > 0.88] = rim[r > 0.88]
    rgb[r > 0.95] = [16, 11, 7]
    a = np.clip((0.985 - r) * n / 4, 0, 1)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a * 255]).astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(0.7))


def bright(im):
    """The bag, brighter. (In the game: drawn twice, the second added, or a bag of our own.)"""
    out = ImageEnhance.Color(ImageEnhance.Brightness(im.convert("RGB")).enhance(1.5)).enhance(1.15).convert("RGBA")
    out.putalpha(im.getchannel("A"))
    return out


def speech(n=512):
    """The game has no sharp talk icon: a bubble in its cursor icons' way (thick dark outline, light from the top)."""
    shape = Image.new("L", (n, n))
    d = ImageDraw.Draw(shape)
    d.rounded_rectangle((60, 90, 452, 350), 110, fill=255)
    d.polygon([(130, 320), (110, 440), (250, 340)], fill=255)
    outline = shape.filter(ImageFilter.MaxFilter(29))
    ramp = np.linspace(0, 1, n)[:, None, None]
    body = (np.array([255, 252, 238]) * (1 - ramp) + np.array([214, 178, 112]) * ramp) * np.ones((n, n, 1))
    im = Image.merge("RGBA", (*Image.new("RGB", (n, n), (22, 15, 9)).split(), outline))
    im.paste(Image.fromarray(body.astype(np.uint8), "RGB"), (0, 0), shape)
    d = ImageDraw.Draw(im)
    for x in (165, 256, 347):
        d.ellipse((x - 26, 194, x + 26, 246), fill=(92, 58, 24, 255))
    return tight(im.resize((128, 128), Image.LANCZOS))


def shaft(w=128, h=256):
    y, x = np.mgrid[0:h, 0:w].astype(float)
    x, up = (x - (w - 1) / 2) / (w / 2), 1 - y / (h - 1)
    wide = 0.30 + 0.12 * up
    a = (0.55 * np.exp(-(x / wide) ** 2 * 1.6) + 0.45 * np.exp(-(x / 0.09) ** 2)) * np.clip(up * 9, 0, 1) * (1 - up) ** 1.15
    a *= np.clip((1 - np.abs(x)) * 5, 0, 1)
    im = np.full((h, w, 4), 255, np.uint8)
    im[..., 3] = np.clip(a * 255, 0, 255)
    return Image.fromarray(im, "RGBA")


GOLD = (255, 209, 70)
quest = blp("CURSOR/Crosshair/UIQuestCrosshair2x.BLP")
W, H = quest.size
art = {
    "bang": tight(quest.crop((150, 0, 230, 125))), "sword": tight(blp("CURSOR/Crosshair/UIAttackCrosshair2x.BLP").crop((0, 0, 126, 126))),
    "bag": bright(tight(blp("CURSOR/Crosshair/UIPickupCrosshair2x.BLP").crop((0, 0, 126, 126)))),
    "gear": tight(blp("CURSOR/Crosshair/UIInteractCrosshair2x.BLP").crop((0, 0, 126, 126))),
    "today": tight(blp("Waypoint/WaypoinMapPinUI.BLP").crop((44, 34, 68, 60))),
    "star4": tint(Image.merge("RGBA", (*Image.new("RGB", (128, 128), "white").split(), blp("Cooldown/star4.blp").convert("L"))), (255, 209, 51)),
    "speech": speech(), "medal": medal(), "shaft": tint(shaft(), GOLD),
    "glow": tint(ours("CraftGlow"), GOLD), "flare": tint(ours("CraftFlare").resize((256, 256), Image.LANCZOS), (255, 232, 150)),
    "ring": tint(ours("CraftRing").resize((256, 256), Image.LANCZOS), GOLD), "mote": tint(ours("LowHealth/Mote"), (255, 226, 130)),
    "lake": Image.open(TOOLS / "LetterboxScene.tga").convert("RGBA"), "page": blp("QuestFrame/QuestBG.blp").crop((0, 0, 298, 330)),
    "item": blp("ICONS/INV_Misc_Bag_07.blp").crop((4, 4, 60, 60)), "face": blp("CHARACTERFRAME/TemporaryPortrait-Male-Human.blp").resize((64, 64)),
}
figures = (OUT / "combat-text-one-page-mock.html").read_text(encoding="utf-8")
data = {k: re.search(r'"%s"\s*:\s*"(data:image/png;base64,[^"]+)"' % k, figures).group(1) for k in ("foe", "friend", "plate", "you")}
field = Image.open(GAME / "Screenshots/WoWScrnShot_121026_181654.png").convert("RGB")
crate = field.crop((1700, 545, 1775, 640))
buf = io.BytesIO()
field.crop((1610, 330, 2710, 880)).save(buf, "JPEG", quality=84)
data["field"] = "data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode()
mask = Image.new("L", (crate.width * 4, crate.height * 4))
ImageDraw.Draw(mask).polygon([(48, 48), (152, 40), (166, 60), (164, 210), (190, 218), (190, 318), (56, 318), (50, 220), (40, 210)], fill=255)
crate = crate.convert("RGBA")
crate.putalpha(mask.resize(crate.size, Image.LANCZOS))
art["crate"] = tight(crate)
for name, im in art.items():
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    data[name] = "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
src = (TOOLS / "quest-vision-menu-mock.src.html").read_text(encoding="utf-8")
assert src.count("/*ART*/{}") == 1
out = OUT / "quest-vision-menu-mock.html"
out.write_text(src.replace("/*ART*/{}", json.dumps(data)), encoding="utf-8", newline="\n")
sheet = Image.new("RGB", (1200, 420), (60, 72, 48))
x = y = 0
for name in ("bang", "sword", "bag", "gear", "today", "speech", "medal", "shaft", "crate", "item", "face"):
    im = art[name]
    if x + im.width > 1200:
        x, y = 0, y + 260
    sheet.paste(im, (x, y), im)
    x += im.width + 8
sheet.save(OUT / "quest-vision-art.png")
print(out, out.stat().st_size // 1024, "KB")
