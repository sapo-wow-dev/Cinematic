"""Builds Tools/style-lab/out/combat-text-one-page-mock.html (git-ignored: it holds the game's art): Combat Text and
Text on You as one page each, the way Nameplate Style, Name Style and the Unit Frames mock are. The window's CSS is
taken from names-one-page-mock.src.html. The texts, their looks and moves are written in the .src.html by hand from
Style/CombatTextTexts.lua, CombatTextStyle.lua and SelfTextStyle.lua; this checks the names still match.
The plate, the mob, the friend and you come from the author's own game screenshots (missing: drawn plain, said so).
python -I Tools/combat-text-one-page-mock-build.py; with combat-text-no-tabs-mock after it, the page without its tabs;
with text-on-you-own-page-mock, Text on You as its own line in Interface."""
import base64, io, json, pathlib, re, struct, sys
from PIL import Image, ImageDraw, ImageFilter
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
MOCK = sys.argv[1] if len(sys.argv) > 1 else "combat-text-one-page-mock"
ROOT = TOOLS.parent
GAME = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_")
ART = GAME / "BlizzardInterfaceArt/Interface"


def blp(name):
    data = (ART / (name + ".blp")).read_bytes()
    if data[8] == 3:  # (plain BGRA: Pillow can't read these)
        w, h = struct.unpack("<II", data[12:20])
        start = struct.unpack("<I", data[20:24])[0]
        return Image.frombytes("RGBA", (w, h), data[start:start + w * h * 4], "raw", "BGRA")
    if data[8] == 1 and data[9] == 1:  # (a palette with 1-bit alpha: Pillow drops it)
        w, h = struct.unpack("<II", data[12:20])
        at, pal = struct.unpack("<I", data[20:24])[0], data[148:1172]
        bits = data[at + w * h:]
        return Image.frombytes("RGBA", (w, h), b"".join(
            bytes((pal[i * 4 + 2], pal[i * 4 + 1], pal[i * 4], 255 * (bits[n // 8] >> n % 8 & 1)))
            for n, i in enumerate(data[at:at + w * h])))
    return Image.open(ART / (name + ".blp")).convert("RGBA")


def uri(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


img = {"skull": uri(blp("TARGETINGFRAME/UI-RaidTargetingIcon_8"))}


def shot(name):
    path = GAME / "Screenshots" / ("WoWScrnShot_" + name + ".png")
    if path.exists():
        return Image.open(path).convert("RGB")
    print("missing:", path.name, "(drawn plain)")
    return None


# The plate as the built Nameplate Style page draws it: its bar and level box, 1:1. Friendly: the same bar in green.
plates = shot("122526_000505")
if plates:
    bar = plates.crop((924, 362, 1214, 387)).convert("RGBA")
    img["plate"] = uri(bar)
    r, g, b, a = bar.split()
    cut = bar.copy()
    cut.paste(Image.merge("RGBA", (g, r, b, a)).crop((0, 0, 244, 25)), (0, 0))
    img["plateFriendly"] = uri(cut)
# You from behind, cut out of a shot by hand (its places: a quarter of these numbers, from 840, 540).
you = shot("122226_092039")
if you:
    OUTLINE = [(408, 126), (470, 122), (520, 92), (570, 112), (600, 170), (606, 260), (600, 320), (626, 378), (660, 420), (740, 446),
               (800, 510), (824, 620), (862, 720), (872, 790), (910, 860), (906, 940), (890, 1030), (892, 1140), (780, 1196),
               (828, 1110), (826, 1066), (768, 1076), (782, 990), (736, 870), (742, 810), (690, 730), (690, 840), (664, 900),
               (706, 1060), (706, 1180), (690, 1280), (500, 1280), (500, 1120), (450, 1120), (425, 1280), (276, 1280), (256, 1130),
               (262, 1010), (280, 930), (250, 870), (240, 780), (222, 830), (228, 890), (190, 970), (216, 1050), (160, 1040),
               (150, 1080), (198, 1172), (110, 1140), (80, 1080), (82, 1010), (60, 870), (66, 810), (96, 770), (108, 710), (140, 640),
               (142, 560), (170, 490), (240, 438), (300, 405), (340, 388), (376, 310), (386, 250), (380, 170)]
    body = you.crop((840, 540, 1100, 860))
    for y in range(122, 170):  # (a glowing dot of the test the shot is from: the strip under it in its place)
        for x in range(108, 133):
            if (x - 120) ** 2 + (y - 145) ** 2 < 26 ** 2:
                body.putpixel((x, y), body.getpixel((x, 172 + (170 - y) // 3)))
    big = Image.new("L", (1040, 1280))
    ImageDraw.Draw(big).polygon(OUTLINE, fill=255)
    body.putalpha(big.resize(body.size, Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.6)))
    img["you"] = uri(body)



def cutout(name, left, top, outline, height):
    """A figure out of a shot, by hand: its outline at four times the shot's size, from left, top."""
    im = shot(name)
    if not im:
        return None
    w = max(x for x, _ in outline) // 4 + 2
    body = im.crop((left, top, left + w, top + height))
    mask = Image.new("L", (w * 4, height * 4))
    ImageDraw.Draw(mask).polygon(outline, fill=255)
    body.putalpha(mask.resize(body.size, Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.6)))
    return body.crop(body.getbbox())


# The mob you hit and the friend you heal (the page: two of the game's own models).
foe = cutout("122126_131042", 2080, 60, [
    (590, 520), (598, 503), (625, 492), (650, 472), (680, 470), (692, 474), (700, 448), (722, 430), (724, 446), (712, 472), (708, 484),
    (722, 508), (716, 526), (700, 552), (702, 572), (716, 570), (714, 584), (726, 594), (752, 612), (776, 640), (786, 676), (796, 700),
    (808, 745), (808, 780), (836, 812), (862, 842), (872, 862), (884, 836), (870, 790), (858, 720), (846, 660), (850, 620), (880, 590),
    (950, 570), (1012, 586), (1030, 640), (1030, 760), (1000, 800), (952, 814), (924, 870), (902, 912), (918, 970), (908, 1016),
    (862, 1044), (850, 1096), (858, 1130), (822, 1164), (766, 1132), (802, 1090), (822, 1010), (800, 1000), (762, 980), (728, 950),
    (716, 1010), (694, 1060), (700, 1090), (734, 1130), (728, 1190), (692, 1250), (694, 1300), (726, 1378), (704, 1398), (600, 1380),
    (560, 1330), (542, 1248), (566, 1206), (508, 1184), (498, 1220), (464, 1270), (470, 1296), (506, 1326), (540, 1326), (540, 1348),
    (504, 1380), (326, 1360), (350, 1280), (360, 1180), (392, 1150), (362, 1100), (320, 1096), (290, 1070), (256, 1040), (248, 960),
    (234, 850), (246, 800), (290, 730), (346, 696), (370, 650), (404, 612), (470, 598), (520, 566)], 360)
if foe:
    img["foe"] = uri(foe)
friend = cutout("122426_105714", 1288, 683, [
    (428, 500), (426, 462), (404, 430), (386, 380), (384, 330), (402, 296), (440, 274), (480, 268), (520, 280), (550, 310), (556, 350),
    (544, 400), (518, 446), (514, 500), (560, 520), (582, 540), (600, 480), (648, 330), (654, 300), (650, 256), (690, 250), (724, 254),
    (752, 298), (720, 345), (700, 390), (650, 500), (628, 552), (660, 576), (676, 620), (690, 700), (716, 780), (730, 846), (760, 880),
    (775, 900), (240, 900), (268, 846), (280, 760), (290, 680), (286, 620), (304, 578), (350, 550), (384, 516)], 225)
if friend:
    img["friend"] = uri(friend)

src = (TOOLS / (MOCK + ".src.html")).read_text(encoding="utf-8")
for name in set(re.findall(r'"((?:Spell|INV|Ability)_\w+)"', src)):
    img[name] = uri(blp("ICONS/" + name).resize((32, 32), Image.LANCZOS))
for name in set(re.findall(r'"tex:(\w+)"', src)):  # (the addon's own pictures, and the game's pointer)
    img["tex:" + name] = uri(Image.open(ROOT / "Textures" / (name + ".tga")).convert("RGBA").resize((44, 44), Image.LANCZOS))
if '"cursor:Point"' in src:
    img["cursor:Point"] = uri(blp("CURSOR/Point"))

# The names in the page, still the addon's?
texts = (ROOT / "Style/CombatTextTexts.lua").read_text(encoding="utf-8")
for node, _, label in re.findall(r'\{ id = "(\w+)", (parent = "\w+", )?label = "([^"]+)"', texts):
    if node != "all" and '%s:["%s"' % (node, label) not in src:
        print("not in the mock as the addon has it:", node, label)
selves = (ROOT / "Style/SelfTextStyle.lua").read_text(encoding="utf-8")
for node, label in re.findall(r'\{ id = "(\w+)", label = L\["([^"]+)"\]', selves):
    if '%s:["%s"' % (node, label) not in src:
        print("not in the mock as the addon has it:", node, label)

# Every font the lists have (StyleFonts.lua). The game's own can't be carried here: shown in Marcellus.
faces, fonts = [], [["game", "The game's"]]
lua = (ROOT / "Style/StyleFonts.lua").read_text(encoding="utf-8")
fonts += [[k, n] for k, n in re.findall(r'\{ "(\w+)", "([^"]+)", "Fonts', lua)]
ours = re.findall(r'\{ "(\w+)", "([^"]+)", "([A-Z][A-Za-z]+-[A-Za-z]+)" \}', lua)
fonts += [[k, n] for k, n, _ in ours]
for key, _, file in ours:
    font = TTFont(ROOT / "Fonts" / (file + ".ttf"))
    cut = subset.Subsetter(subset.Options())
    cut.populate(unicodes=[*range(32, 127), 0xBB, 0x2013, 0x2019, *range(0xC0, 0x180)])
    cut.subset(font)
    buf = io.BytesIO()
    font.save(buf)
    faces.append("@font-face{font-family:%s;src:url(data:font/ttf;base64,%s)}"
                 % ("MarcellusHere" if key == "marcellus" else "f" + key, base64.b64encode(buf.getvalue()).decode()))
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
# The addon's own translations of the words the page uses; one it hasn't stays English, as in the game.
words = set(re.findall(r'"((?:[^"\\\n]|\\.)+)"', src)) | set(re.findall(r">([^<>{}$`]+)</", src)) | {n for _, n in fonts}
langs = {}
for file in sorted((ROOT / "Locales").glob("????.lua")):
    found = dict(re.findall(r'^L\["((?:[^"\\]|\\.)+)"\] = "((?:[^"\\]|\\.)*)"', file.read_text(encoding="utf-8"), re.M))
    langs[file.stem] = {w: found[w] for w in sorted(words) if w in found}
data = json.dumps({"img": img, "fonts": fonts, "langs": langs}, ensure_ascii=False)
for mark, text in (("/*FONTS*/", "\n".join(faces)), ("/*WINDOW*/", css), ("/*DATA*/{}", data)):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out" / (MOCK + ".html")
out.parent.mkdir(exist_ok=True)
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
