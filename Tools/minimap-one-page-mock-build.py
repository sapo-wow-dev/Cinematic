"""Builds Tools/style-lab/out/minimap-one-page-mock.html (git-ignored: it holds the game's art): Minimap > Style as one
page, the way Unit Frames, Nameplate Style and Name Style are. The window's CSS and the fonts come from
names-one-page-mock.src.html and Fonts/, the theme colors from Style/StyleThemes.lua, words from Locales/.
Retail's ring, buttons and calendar are the game's sheets (the art export). WoW Forever's bronze ones aren't in that
export: they're cut out of our own test run's screenshots (/cine debug minimapsquare, 2026-12-10), kept beside the page.
python -I Tools/minimap-one-page-mock-build.py"""
import base64, io, json, pathlib, re, struct
from PIL import Image, ImageChops, ImageDraw
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
WOW = pathlib.Path("C:/Program Files (x86)/World of Warcraft")
ART = WOW / "_forever_/BlizzardInterfaceArt/Interface"
OUT = TOOLS / "style-lab/out"
KEPT = OUT / "minimap-mock-art"
KEPT.mkdir(parents=True, exist_ok=True)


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


def corner(client, shot, w, h):
    """A screenshot's top right corner: from the copy kept beside the page once it has been cut."""
    kept = KEPT / (shot + ".png")
    if not kept.exists():
        im = Image.open(WOW / client / "Screenshots" / ("WoWScrnShot_%s.png" % shot)).convert("RGB")
        im.crop((im.width - w, 0, im.width, h)).save(kept)
    return Image.open(kept).convert("RGBA")


def shape(size, draw):
    """An alpha mask, drawn at 4x."""
    big = Image.new("L", (size[0] * 4, size[1] * 4), 0)
    draw(ImageDraw.Draw(big))
    return big.resize(size, Image.LANCZOS)


def disc(d, x, y, r, fill=255):
    d.ellipse([4 * v for v in (x - r, y - r, x + r, y + r)], fill=fill)


def masked(im, mask):
    im = im.copy()
    im.putalpha(ImageChops.multiply(im.getchannel("A"), mask))
    return im


def gray(im, lift=1.0):
    """Its gray twin, for a tint (the game's SetDesaturated); lift: the ring's copy added over itself (RING_LIFT)."""
    g = im.convert("L").point(lambda v: min(255, round(v * lift)))
    return Image.merge("RGBA", (g, g, g, im.getchannel("A")))


img = {}
# ---- WoW Forever: 1.2 screen pixels to a unit; the minimap's middle at MID
rnd, sqr = corner("_forever_", "121026_152511", 395, 380), corner("_forever_", "121026_152544", 395, 380)
MID, S = (242.5, 187.5), 1.2
near = lambda x, y, c, r: (x - c[0]) ** 2 + (y - c[1]) ** 2 < r * r
DIAL, ADDON, ADDON_SQ = (309.4, 84.4), (124.75, 241.9), (112, 248)
# the map, the addon's button on its edge painted over with the map just above it
px = sqr.load()
for y in range(225, 272):
    for x in range(124, 135):
        if near(x, y, ADDON_SQ, 20):
            px[x, y] = px[x + 1, y - 44]
img["map"] = uri(sqr.crop((124, 69, 362, 307)))
# the ring, whole: what's under the dial and the addon's button is the other side's, mirrored
ring = rnd.copy()
src, dst = rnd.load(), ring.load()
for y in range(ring.height):
    for x in range(ring.width):
        if near(x, y, DIAL, 27) or near(x, y, ADDON, 20):
            dst[x, y] = src[min(394, round(2 * MID[0] - x)), y]


def ringed(d):
    disc(d, *MID, 124.3)
    d.polygon([4 * v for v in (243.2, 51.5, 262, 73, 224.5, 73)], fill=255)
    disc(d, *MID, 113.6, 0)
    d.polygon([4 * v for v in (243.2, 51.5, 258, 73, 228.5, 73)], fill=255)


box = (112, 48, 373, 318)
cut = masked(ring, shape(ring.size, ringed)).crop(box)
img["ring"], img["ringG"] = uri(cut), uri(gray(cut, 1.28))
place = {"ring": [(box[0] - MID[0]) / S, (box[1] - MID[1]) / S, (box[2] - box[0]) / S, (box[3] - box[1]) / S]}


def button(name, im, c, r, inner, mid, scale):
    """A round button: its picture and its ring apart, for the ring's tint."""
    b = tuple(round(v) for v in (c[0] - r - 2, c[1] - r - 2, c[0] + r + 2, c[1] + r + 2))
    part = im.crop(b)
    at = (c[0] - b[0], c[1] - b[1])
    img[name] = uri(masked(part, shape(part.size, lambda d: disc(d, *at, r))))

    def edge(d):
        disc(d, *at, r)
        disc(d, *at, inner, 0)
    img[name + "G"] = uri(gray(masked(part, shape(part.size, edge))))
    place[name] = [(b[0] - mid[0]) / scale, (b[1] - mid[1]) / scale, (b[2] - b[0]) / scale, (b[3] - b[1]) / scale]


button("dial", rnd, DIAL, 20.2, 16.6, MID, S)
# the row over it, off a shot on a dark ground (1.15 pixels to a unit), its clock painted over
head = corner("_forever_", "122126_132212", 275, 60)
px = head.load()
for x in range(165, 207):
    for y in range(8, 21):
        px[x, y] = px[100, y]


def boxed(name, im, b, x, y, k, band=None):
    part = im.crop(b)
    w, h = part.size
    part = masked(part, shape((w, h), lambda d: d.rounded_rectangle((2, 2, 4 * w - 3, 4 * h - 3), 14, fill=255)))
    img[name] = uri(part)
    place[name] = [x, y, w / k, h / k]
    if band:
        def frame(d):
            d.rounded_rectangle((2, 2, 4 * w - 3, 4 * h - 3), 14, fill=255)
            if band < 1:
                d.rounded_rectangle((4 * w * band, 4 * h * band, 4 * w * (1 - band), 4 * h * (1 - band)), 8, fill=0)
        img[name + "G"] = uri(gray(masked(im.crop(b), shape((w, h), frame))))


ROW = -153.5  # (its top, from the map's middle)
boxed("tracking", head, (10, 2, 34, 26), -96.5, ROW, 1.15, 0.17)
boxed("zone", head, (35, 2, 210, 26), -75, ROW, 1.15)
boxed("calendar", head, (212, 2, 235, 26), 79, ROW, 1.15, 0.17)
boxed("count", head, (213, 29, 235, 49), 79.5, ROW + 23.5, 1.15, 1)
# ---- an addon's button (ours): the game's round border, off its file
border = blp("Minimap/minimap-trackingborder")
face = Image.new("RGBA", (124, 124))
icon = blp("ICONS/INV_Misc_Spyglass_03")
icon = icon.crop(tuple(round(icon.width * v) for v in (0.08, 0.08, 0.92, 0.92))).resize((72, 72), Image.LANCZOS)
face.alpha_composite(blp("Minimap/UI-Minimap-Background").resize((96, 96), Image.LANCZOS), (14, 14))
face.alpha_composite(icon, (26, 26))
rim = Image.new("RGBA", (124, 124))
rim.paste(border.resize((200, 200), Image.LANCZOS).crop((0, 0, 124, 124)))
face.alpha_composite(rim)
img["addon"], img["addonG"] = uri(face), uri(gray(rim))
# ---- retail: 0.98 pixels to a unit
real = corner("_retail_", "121226_151756", 320, 250)
RMID = (207, 142.5)
px = real.load()
for y in range(195, 240):
    for x in range(108, 150):
        if x + y > 0 and abs(x - 128.75) + abs(y - 217.5) < 22:
            px[x, y] = px[x + 24, y - 34]
img["mapR"] = uri(real.crop((110, 46, 304, 240)))
sheet = blp("HUD/UIMinimap2x")
cut = sheet.crop((2, 63, 432, 515))
img["ringR"], img["ringRG"] = uri(cut), uri(gray(cut, 1.28))
img["box"] = uri(sheet.crop((442, 403, 480, 439)))
img["boxG"] = uri(gray(sheet.crop((442, 403, 480, 439))))
img["glass"] = uri(sheet.crop((117, 519, 148, 549)))
img["plus"], img["minus"] = uri(sheet.crop((2, 554, 30, 580))), uri(sheet.crop((182, 520, 211, 532)))
img["calendarR"] = uri(blp("HUD/UICalendar").crop((116, 0, 135, 18)))
img["shade"] = uri(Image.open(ROOT / "Textures/Themes/Shapes/MinimapRimShade.tga").convert("RGBA"))
# ---- the themes: ring color, and the zone bar as the theme's panel (nine pieces, corners 8 of 128's quarter)
lua = (ROOT / "Style/StyleThemes.lua").read_text(encoding="utf-8")
rgb = lambda s: [float(v) for v in re.findall(r"[\d.]+", s)[:3]]
one = lambda k, s: re.search(r"\b%s = (\{[^}]*\}|\"\w+\"|[\d.]+)" % k, s)


def tinted(im, c, a=1.0):
    r, g, b, alpha = im.split()
    return Image.merge("RGBA", [ch.point(lambda v, m=m: round(v * m)) for ch, m in zip((r, g, b), c)] + [alpha.point(lambda v: round(v * a))])


def panel(info, w, h):
    kind, c, e = one("stylePanel", info), rgb(one("panel", info).group(1)), rgb(one("line", info).group(1))
    alpha = one("panelAlpha", info)
    alpha = float(alpha.group(1)) if alpha else 1
    out = Image.new("RGBA", (w * 2, h * 2))
    if not kind:
        ImageDraw.Draw(out).rectangle((0, 0, w * 2 - 1, h * 2 - 1), fill=tuple(round(255 * v) for v in c + [alpha]), outline=tuple(round(255 * v) for v in e + [1]), width=2)
        return out
    name = kind.group(1).strip('"').capitalize()
    xs, ys = (0, 16, w * 2 - 16, w * 2), (0, 16, h * 2 - 16, h * 2)
    for art, color, a in (("Panel" + name, c, alpha), ("Panel" + name + "Edge", e, 1)):
        im, q = tinted(Image.open(ROOT / ("Textures/Themes/Shapes/%s.tga" % art)).convert("RGBA"), color, a), (0, 32, 96, 128)
        layer = Image.new("RGBA", out.size)
        for i in range(3):
            for j in range(3):
                size = (xs[i + 1] - xs[i], ys[j + 1] - ys[j])
                if min(size) <= 0:  # (retail's bar is two corners high)
                    continue
                layer.paste(im.crop((q[i], q[j], q[i + 1], q[j + 1])).resize(size, Image.LANCZOS), (xs[i], ys[j]))
        out.alpha_composite(layer)
    return out


themes = [["game", "The game's", None]]
for info in re.split(r"\n\tTheme\(\{", lua)[1:]:
    info = info.split("\n\t}),")[0]
    key, name = re.search(r'key = "(\w+)", name = "([^"]+)"', info).groups()
    c = rgb(one("ornament", info).group(1))
    lift = min(1.25, 1 / max(c))  # (Brighter)
    hexed = lambda c: "#" + "".join("%02x" % min(255, round(255 * v)) for v in c)
    themes.append([key, name, hexed(c), hexed([v * lift for v in c])])
    img["zone_" + key] = uri(panel(info, 146, 23))
    img["zoneR_" + key] = uri(panel(info, 175, 16))
assert len(themes) == 17, len(themes)
# ---- the font the window's drawn in, the window's CSS, the words
font = TTFont(ROOT / "Fonts/Marcellus-Regular.ttf")
sub = subset.Subsetter(subset.Options())
sub.populate(unicodes=[*range(32, 127), 0xBB, 0x2013, 0x2019, *range(0xC0, 0x180)])
sub.subset(font)
buf = io.BytesIO()
font.save(buf)
fonts = "@font-face{font-family:MarcellusHere;src:url(data:font/ttf;base64,%s)}" % base64.b64encode(buf.getvalue()).decode()
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / "minimap-one-page-mock.src.html").read_text(encoding="utf-8")
words = set(re.findall(r'"((?:[^"\\\n]|\\.)+)"', src)) | set(re.findall(r">([^<>{}$`]+)</", src)) | {t[1] for t in themes}
langs, missing = {}, {}
for file in sorted((ROOT / "Locales").glob("????.lua")):
    found = dict(re.findall(r'^L\["((?:[^"\\]|\\.)+)"\] = "((?:[^"\\]|\\.)*)"', file.read_text(encoding="utf-8"), re.M))
    langs[file.stem] = {w: found[w] for w in sorted(words) if w in found}
data = {"img": img, "place": place, "themes": themes, "langs": langs}
for mark, text in (("/*FONTS*/", fonts), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps(data, ensure_ascii=False))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = OUT / "minimap-one-page-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
