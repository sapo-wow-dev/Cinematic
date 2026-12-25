"""Builds Tools/style-lab/out/raid-frames-one-page-mock.html (git-ignored: it holds the game's art): Party & Raid > Style
as one page, the way Nameplate Style, Name Style and Unit Frames are. The window's CSS is taken from
names-one-page-mock.src.html; the approach is unit-frames-one-page-mock-build.py's.
python -I Tools/raid-frames-one-page-mock-build.py"""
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


# The game's own fill on these frames (atlas RaidFrame-Hp-Fill: gray, tinted by the game).
img = {"fill": uri(blp("RaidFrame/RaidFrameHpFill"))}
# Every bar texture the lists have (StylePages.lua's TEXTURES); the game's atlases drawn with their gray twins.
sheet = blp("HUD/UIUnitFrame2x")
cast = blp("CastingBar/UICastingBar2x")
textures = [["", "Default"], ["game", "The game's"]]
block = re.search(r"\nlocal TEXTURES = \{(.*?)\n\}", (ROOT / "Style/StylePages.lua").read_text(encoding="utf-8"), re.S).group(1)
for key, name, path, rest in re.findall(r'\{ "(\w+)", "([^"]+)", (?:OURS \.\. )?"([^"]+)"([^\n]*)', block):
    textures.append([key, name])
    if key == "flat":
        continue
    if "atlas" in rest:
        img["bar" + key] = uri(cast.crop((0, 239, 420, 263)) if "bar" in key else sheet.crop((1144, 414, 1392, 456)))
        continue
    twin = re.search(r'twin = OURS \.\. "(\w+)"', rest)
    if "\\" in path:
        im = blp(path.replace("\\\\", "/").replace("Interface/", ""))
    else:
        im = Image.open(ROOT / ("Textures/Bars/%s.tga" % (twin.group(1) if twin else path))).convert("RGBA")
    img["bar" + key] = uri(im)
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
src = (TOOLS / "raid-frames-one-page-mock.src.html").read_text(encoding="utf-8")
# The addon's own translations of the words the page uses; one it hasn't stays English, as in the game.
words = set(re.findall(r'"((?:[^"\\\n]|\\.)+)"', src)) | {w.replace("&amp;", "&") for w in re.findall(r">([^<>{}$`]+)</", src)} | {n for _, n in textures + fonts}
langs = {}
for file in sorted((ROOT / "Locales").glob("????.lua")):
    found = dict(re.findall(r'^L\["((?:[^"\\]|\\.)+)"\] = "((?:[^"\\]|\\.)*)"', file.read_text(encoding="utf-8"), re.M))
    langs[file.stem] = {w: found[w] for w in sorted(words) if w in found}
data = {"img": img, "tex": textures, "fonts": fonts, "langs": langs}
for mark, text in (("/*FONTS*/", "\n".join(faces)), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps(data, ensure_ascii=False))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/raid-frames-one-page-mock.html"
out.parent.mkdir(exist_ok=True)
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
