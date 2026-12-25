"""Builds Tools/style-lab/out/action-bars-one-page-mock.html (git-ignored: it holds the game's art): Action Bars > Style
as one page, the way Unit Frames, Nameplate Style and Name Style are. The window's CSS is taken from
names-one-page-mock.src.html, the buttons' places from the game's ActionButtonTemplate.xml and MainActionBar.xml, our
masks and rings from Textures/Action*. Places on the game's sheets are read off them by eye (the export has no atlas list).
python -I Tools/action-bars-one-page-mock-build.py"""
import base64, io, json, pathlib, re, struct
from PIL import Image
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")


def blp(name):
    data = (ART / (name + ".blp")).read_bytes()
    if data[8] == 3:  # (plain BGRA: Pillow can't read these)
        w, h = struct.unpack("<II", data[12:20])
        start = struct.unpack("<I", data[20:24])[0]
        return Image.frombytes("RGBA", (w, h), data[start:start + w * h * 4], "raw", "BGRA")
    return Image.open(ART / (name + ".blp")).convert("RGBA")


def uri(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


def cut(sheet, x, y, w, h):
    return sheet.crop((x, y, x + w, y + h))


def divider(top, bottom):
    """A divider as tall as a button (90 at 2x): its two ends, the stem between them drawn out."""
    made = Image.new("RGBA", (24, 90))
    stem = top.crop((0, top.height - 4, 24, top.height - 3)).resize((24, 90 - top.height - bottom.height + 4))
    made.paste(stem, (0, top.height - 2))
    made.paste(top.crop((0, 0, 24, top.height - 2)), (0, 0))
    made.paste(bottom.crop((0, 2, 24, bottom.height)), (0, 90 - bottom.height + 2))
    return made


# The game's bar art at 2x: retail's sheet (it's in Forever's files too) and Forever's own.
retail, forever = blp("HUD/UIActionBar2x"), blp("HUD/UIActionBar2xc60")
img = {
    "slot_r": cut(retail, 362, 212, 122, 122), "slot_f": cut(forever, 4, 568, 122, 121),
    "frame_r": cut(retail, 357, 648, 92, 90), "frame_f": cut(forever, 0, 691, 92, 90),
    "capL_r": cut(retail, 0, 208, 350, 328), "capR_r": cut(retail, 0, 544, 350, 328),
    "capL_f": cut(forever, 0, 0, 480, 282), "capR_f": cut(forever, 480, 0, 480, 282),
    "div_r": divider(cut(retail, 420, 832, 24, 30), cut(retail, 393, 832, 24, 32)),
    "div_f": divider(cut(forever, 990, 164, 24, 32), cut(forever, 964, 164, 24, 32)),
    "up": cut(retail, 359, 834, 34, 28), "down": cut(retail, 462, 605, 34, 28),
    "band_r": cut(blp("HUD/UIActionBarFrame2x"), 4, 4, 104, 106),
}
# Forever's band is bronze in the game, and isn't in the export: the gray one in its buttons' frame color.
r, g, b, a = img["band_r"].split()
img["band_f"] = Image.merge("RGBA", (r.point(lambda v: min(255, int(v * 1.26))), g.point(lambda v: int(v * 1.14)), b.point(lambda v: int(v * 1.03)), a))
img = {k: uri(im) for k, im in img.items()}
for n, icon in enumerate(("Spell_Fire_FlameBolt", "Spell_Frost_FrostBolt02", "Spell_Fire_Fireball02", "Spell_Fire_SelfDestruct", "Spell_Frost_FrostNova",
                          "Spell_Frost_IceShock", "Spell_Nature_Polymorph", "Spell_Arcane_Blink", "Spell_Frost_IceStorm", "Spell_Holy_MagicalSentry")):
    img["icon%d" % n] = uri(blp("Icons/" + icon))
for name in ["BevelMask", "RoundMask"] + [kind + str(n) for kind in ("BevelRing", "Ring") for n in range(1, 11)]:
    img[name] = uri(Image.open(ROOT / ("Textures/Action%s.tga" % name)).convert("RGBA"))
# The shapes not in the addon yet, made as Media/make_action_bevel.py makes the cut square's: a mask and ten rings.
N, SCALE = 128, 128 / 41
SOFT, HALF, ROUNDED = SCALE, 64 - SCALE / 2, 10 * SCALE


def past(shape, x, y):
    """How far (texture pixels) a point is outside the shape; negative: inside."""
    ax, ay = abs(x + 0.5 - 64), abs(y + 0.5 - 64)
    if shape == "Hex":  # (a point at the top and the bottom)
        return max(ax, ax * 0.5 + ay * 0.8660254) - HALF * 0.8660254
    if shape == "Square":
        return max(ax, ay) - HALF
    qx, qy = ax - HALF + ROUNDED, ay - HALF + ROUNDED
    return (max(qx, 0) ** 2 + max(qy, 0) ** 2) ** 0.5 + min(max(qx, qy), 0) - ROUNDED


for shape in ("Square", "Rounded", "Hex"):
    far = [past(shape, x, y) for y in range(N) for x in range(N)]
    for size in range(11):  # (0: the mask)
        im = Image.new("RGBA", (N, N))
        im.putdata([(255, 255, 255, round(255 * min(1, max(0, 0.5 - (max(d, -size * SCALE - d) if size else d) / SOFT)))) for d in far])
        img[shape + ("Ring%d" % size if size else "Mask")] = uri(im)
font = TTFont(ROOT / "Fonts/Marcellus-Regular.ttf")
cutter = subset.Subsetter(subset.Options())
cutter.populate(unicodes=[*range(32, 127), 0xBB, 0x2013, 0x2019, *range(0xC0, 0x180)])
cutter.subset(font)
buf = io.BytesIO()
font.save(buf)
face = "@font-face{font-family:MarcellusHere;src:url(data:font/ttf;base64,%s)}" % base64.b64encode(buf.getvalue()).decode()
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / "action-bars-one-page-mock.src.html").read_text(encoding="utf-8")
# The addon's own translations of the words the page uses; one it hasn't stays English, as in the game.
words = set(re.findall(r'"((?:[^"\\\n]|\\.)*)"', src)) | {w.replace("&amp;", "&") for w in re.findall(r">([^<>{}$`]+)</", src)}
langs = {}
for file in sorted((ROOT / "Locales").glob("????.lua")):
    found = dict(re.findall(r'^L\["((?:[^"\\]|\\.)+)"\] = "((?:[^"\\]|\\.)*)"', file.read_text(encoding="utf-8"), re.M))
    langs[file.stem] = {w: found[w] for w in sorted(words) if w in found}
for mark, text in (("/*FONTS*/", face), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps({"img": img, "langs": langs}, ensure_ascii=False))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/action-bars-one-page-mock.html"
out.parent.mkdir(exist_ok=True)
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
