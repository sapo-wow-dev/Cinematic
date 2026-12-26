"""Builds Tools/style-lab/out/quest-sense-mock.html (git-ignored: it holds the game's art): Quest Sense's animation, today's
and a stronger one, on the author's own shot, with the addon's textures added as the game adds them.
python -I Tools/quest-sense-mock-build.py"""
import base64, io, pathlib, struct
from PIL import Image, ImageDraw, ImageFilter
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT, OUT = TOOLS.parent, TOOLS / "style-lab" / "out"
GAME = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_")
SHOT = GAME / "Screenshots/WoWScrnShot_122526_172135.png"  # (CineMode on, before Quest Sense: one quest mob, marked)


def ours(name, size=None):
    im = Image.open(ROOT / "Textures" / (name + ".tga")).convert("RGBA")
    return im.resize(size, Image.LANCZOS) if size else im


def tint(im, rgb):  # (as SetVertexColor)
    r, g, b, a = im.split()
    return Image.merge("RGBA", [c.point(lambda v, k=k: int(v * k)) for c, k in zip((r, g, b), rgb)] + [a])


def data(im, kind="PNG"):
    out = io.BytesIO()
    im.save(out, kind, quality=90)
    return "data:image/%s;base64,%s" % (kind.lower(), base64.b64encode(out.getvalue()).decode())


def scene():
    """The shot, its mob there a second time further left and nearer (so two marks can answer the pulse)."""
    im = Image.open(SHOT).convert("RGB")
    box = (876, 572, 1168, 738)
    part = im.crop(box)
    mask = Image.new("L", part.size, 0)
    ImageDraw.Draw(mask).rectangle((8, 13, 278, 47), fill=255)
    ImageDraw.Draw(mask).rectangle((126, 76, 178, 156), fill=255)
    big = 1.25
    size = (round(part.width * big), round(part.height * big))
    im.paste(part.resize(size, Image.LANCZOS), (190, 660), mask.resize(size).filter(ImageFilter.GaussianBlur(3)))
    return im.crop((0, 36, 1920, 1164))


GOLD, PALE = (1, 0.82, 0.275), (1, 0.91, 0.59)
raw = (GAME / "BlizzardInterfaceArt/Interface/Cursor/Crosshair/UIAttackCrosshair2x.blp").read_bytes()  # (plain BGRA: not Pillow's)
w, h = struct.unpack("<II", raw[12:20])
at = struct.unpack("<I", raw[20:24])[0]
sword = Image.frombytes("RGBA", (w, h), raw[at:at + w * h * 4], "raw", "BGRA").crop((0, 0, 125, 124))
images = {
    "scene": data(scene(), "JPEG"),
    "ring": data(tint(ours("CraftRing"), GOLD)), "glow": data(tint(ours("CraftGlow"), GOLD)),
    "flare": data(tint(ours("CraftFlare"), PALE)), "shaft": data(tint(ours("QuestShaft"), GOLD)),
    "coin": data(ours("QuestMedal", (128, 128))), "fill": data(ours("QuestMedalRing", (128, 128))), "sword": data(sword),
}
page = (TOOLS / "quest-sense-mock.src.html").read_text(encoding="utf-8")
for name, uri in images.items():
    page = page.replace("{{%s}}" % name, uri)
(OUT / "quest-sense-mock.html").write_text(page, encoding="utf-8")
print(OUT / "quest-sense-mock.html", round(len(page) / 1e6, 1), "MB")
