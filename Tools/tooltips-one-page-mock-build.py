"""Builds Tools/style-lab/out/tooltips-one-page-mock.html (git-ignored: it holds the game's art): Tooltips > Style as one
page, the way Nameplate Style, Name Style and the Unit Frames mock are. The window's CSS is names-one-page-mock.src.html's.
python -I Tools/tooltips-one-page-mock-build.py"""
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


# The game's edge (TooltipDefaultLayout), its pieces put together as one 27 x 27 picture, 9 pixels a piece. Places read
# off the two sheets: bottom and top edge, then the corners, down the first; left and right edge on the second.
flat, tall = blp("Tooltips/UIFrameTooltip"), blp("Tooltips/UIFrameTooltipVertical")
edge = Image.new("RGBA", (27, 27))
for spot, sheet, x, y in (((0, 0), flat, 0, 36), ((9, 0), flat, 0, 9), ((18, 0), flat, 0, 45), ((0, 9), tall, 0, 0),
                          ((18, 9), tall, 9, 0), ((0, 18), flat, 0, 18), ((9, 18), flat, 0, 0), ((18, 18), flat, 0, 27)):
    edge.paste(sheet.crop((x, y, x + 9, y + 9)), spot)
img = {"edge": uri(edge), "bargame": uri(blp("TargetingFrame/UI-TargetingFrame-BarFill"))}
# Every bar texture the lists have (StylePages.lua's TEXTURES); the game's own atlases as their gray twin.
unit = blp("HUD/UIUnitFrame2x").crop((1144, 414, 1392, 456))
textures = [["", "Default"], ["game", "The game's"]]
block = re.search(r"\nlocal TEXTURES = \{(.*?)\n\}", (ROOT / "Style/StylePages.lua").read_text(encoding="utf-8"), re.S).group(1)
for key, name, path, rest in re.findall(r'\{ "(\w+)", "([^"]+)", (?:OURS \.\. )?"([^"]+)"([^\n]*)', block):
    textures.append([key, name])
    if key == "flat":
        continue
    twin = re.search(r'twin = OURS \.\. "(\w+)"', rest)
    if "atlas" in rest:
        im = unit
    elif "\\" in path:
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
src = (TOOLS / "tooltips-one-page-mock.src.html").read_text(encoding="utf-8")
# The addon's own translations of the words the page uses; one it hasn't stays English, as in the game.
words = set(re.findall(r'"((?:[^"\\\n]|\\.)*)"', src)) | set(re.findall(r">([^<>{}$`]+)</", src)) | {n for _, n in textures + fonts}
langs = {}
for file in sorted((ROOT / "Locales").glob("????.lua")):
    found = dict(re.findall(r'^L\["((?:[^"\\]|\\.)+)"\] = "((?:[^"\\]|\\.)*)"', file.read_text(encoding="utf-8"), re.M))
    langs[file.stem] = {w: found[w] for w in sorted(words) if w in found}
for mark, text in (("/*FONTS*/", "\n".join(faces)), ("/*WINDOW*/", css),
                   ("/*DATA*/{}", json.dumps({"img": img, "tex": textures, "fonts": fonts, "langs": langs}, ensure_ascii=False))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/tooltips-one-page-mock.html"
out.parent.mkdir(exist_ok=True)
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
