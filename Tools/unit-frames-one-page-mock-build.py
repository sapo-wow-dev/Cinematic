"""Builds Tools/style-lab/out/unit-frames-one-page-mock.html (git-ignored: it holds the game's art): Unit Frames > Style
as one page, the way Nameplate Style and Name Style are. The window's CSS is taken from names-one-page-mock.src.html,
where each part of a frame goes from Style/UnitFrameCopy.lua's recipes, the shapes and bars from Textures/.
python -I Tools/unit-frames-one-page-mock-build.py"""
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


# The game's sheet at 2x. Places are in 1x pixels, read off the sheet; an art's corner is where its portrait ring's
# middle lands on the recipe's portrait.
sheet = blp("HUD/UIUnitFrame2x")
PIECES = {
    "artPlayer": (0, 85, 198, 71), "artTarget": (0, 225, 194, 68), "artSmall": (557.5, 156.5, 120, 49),
    "health": (445, 207, 124, 21), "healthGrey": (572, 207, 124, 21), "mana": (194, 285, 123, 9),
    "strip": (444, 231, 133, 15), "circle": (194, 295, 28, 28),
}
img = {k: uri(sheet.crop(tuple(int(2 * v) for v in (x, y, x + w, y + h)))) for k, (x, y, w, h) in PIECES.items()}
target = sheet.crop((0, 450, 388, 586))
target.paste((0, 0, 0, 0), (382, 0, 388, 136))  # (the next piece on the sheet)
img["artTarget"] = uri(target)
FACES = {"PLAYER": "TemporaryPortrait-Male-Orc", "TARGET": "TemporaryPortrait-Monster", "FOCUS": "TemporaryPortrait-Female-Human",
         "PET": "TEMPORARYPORTRAIT-PET", "TOT": "TemporaryPortrait-Male-Orc", "PARTY": "TemporaryPortrait-Male-Human"}
for unit, face in FACES.items():
    img["face" + unit] = uri(blp("CharacterFrame/" + face))
classes = blp("TargetingFrame/UI-Classes-Circles")
q = classes.width // 4
for name, (cx, cy) in {"SHAMAN": (1, 1), "MAGE": (1, 0), "WARRIOR": (0, 0)}.items():
    img["class" + name] = uri(classes.crop((cx * q, cy * q, cx * q + q, cy * q + q)))
for shape in ("Hex", "Diamond", "Arch", "Cut", "Eye", "Octagon", "Shield", "Petal", "Crystal", "Circle"):
    for part in ("Cut", "Ring"):
        img["shape%s%s" % (shape, part)] = uri(Image.open(ROOT / ("Textures/Themes/Shapes/Portrait%s%s.tga" % (shape, part))).convert("RGBA"))
# Every bar texture the lists have (StylePages.lua's TEXTURES); the game's atlases drawn with their gray twins.
cast = blp("CastingBar/UICastingBar2x")
for name, (x, y, w, h) in {"fillcast": (0, 360, 420, 24), "fillchannel": (0, 264, 420, 24), "filllocked": (0, 239, 420, 24),
                           "fillstop": (0, 288, 420, 24), "castFrame": (423, 3, 424, 25), "castBack": (3, 187, 418, 28),
                           "castBox": (0, 0, 420, 57), "shield": (3, 409, 72, 86), "spark": (78, 414, 10, 48)}.items():
    img[name] = uri(cast.crop((x, y, x + w, y + h)))
textures = [["", "Default"], ["game", "The game's"]]
block = re.search(r"\nlocal TEXTURES = \{(.*?)\n\}", (ROOT / "Style/StylePages.lua").read_text(encoding="utf-8"), re.S).group(1)
for key, name, path, rest in re.findall(r'\{ "(\w+)", "([^"]+)", (?:OURS \.\. )?"([^"]+)"([^\n]*)', block):
    textures.append([key, name])
    if key == "flat":
        continue
    if "atlas" in rest:
        img["bar" + key] = img["filllocked" if "bar" in key else "healthGrey"]
        continue
    twin = re.search(r'twin = OURS \.\. "(\w+)"', rest)
    if "\\" in path:
        im = blp(path.replace("\\\\", "/").replace("Interface/", ""))
    else:
        im = Image.open(ROOT / ("Textures/Bars/%s.tga" % (twin.group(1) if twin else path))).convert("RGBA")
    img["bar" + key] = uri(im)
for name, file in {"iconcast": "Spell_Fire_FlameBolt", "iconchannel": "Spell_Shadow_SiphonMana", "iconlocked": "Spell_Shadow_ShadowBolt"}.items():
    img[name] = uri(blp("Icons/" + file))
src_lua = (ROOT / "Style/StyleThemes.lua").read_text(encoding="utf-8")
fit = {k: float(v) for k, v in re.findall(r"(\w+) = ([\d.]+)", re.search(r"PORTRAIT_FIT = \{(.*?)\}", src_lua, re.S).group(1))}
# Every font the lists have (StyleFonts.lua). The game's own can't be carried here: shown in Marcellus.
faces, fonts = [], [["", "Default"], ["game", "The game's"]]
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
src = (TOOLS / "unit-frames-one-page-mock.src.html").read_text(encoding="utf-8")
# The addon's own translations of the words the page uses; one it hasn't stays English, as in the game.
words = set(re.findall(r'"((?:[^"\\\n]|\\.)+)"', src)) | set(re.findall(r">([^<>{}$`]+)</", src)) | {n for _, n in textures + fonts}
langs = {}
for file in sorted((ROOT / "Locales").glob("????.lua")):
    found = dict(re.findall(r'^L\["((?:[^"\\]|\\.)+)"\] = "((?:[^"\\]|\\.)*)"', file.read_text(encoding="utf-8"), re.M))
    langs[file.stem] = {w: found[w] for w in sorted(words) if w in found}
for mark, text in (("/*FONTS*/", "\n".join(faces)), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps({"img": img, "fit": fit, "tex": textures, "fonts": fonts, "langs": langs}, ensure_ascii=False))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/unit-frames-one-page-mock.html"
out.parent.mkdir(exist_ok=True)
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
