"""Builds Tools/style-lab/out/chat-style-mock.html (git-ignored: it holds the game's art): Chat > Style as one page.
The window's CSS is names-one-page-mock.src.html's. python -I Tools/chat-style-mock-build.py [a game shot for the ground]"""
import base64, io, json, pathlib, re, struct, sys
from PIL import Image
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/ChatFrame")


def blp(name):
    data = (ART / (name + ".blp")).read_bytes()
    if data[8] == 3:  # (plain BGRA: Pillow can't read these)
        w, h = struct.unpack("<II", data[12:20])
        start = struct.unpack("<I", data[20:24])[0]
        return Image.frombytes("RGBA", (w, h), data[start:start + w * h * 4], "raw", "BGRA")
    return Image.open(ART / (name + ".blp")).convert("RGBA")


def uri(im, kind="PNG"):
    buf = io.BytesIO()
    im.save(buf, kind)
    return "data:image/%s;base64,%s" % (kind.lower(), base64.b64encode(buf.getvalue()).decode())


img = {k + p: uri(blp("ChatFrameTab-%s%s" % (n, p))) for k, n in (("bg", "BG"), ("sel", "Selected")) for p in ("Left", "Mid", "Right")}
if len(sys.argv) > 1:
    img["ground"] = uri(Image.open(sys.argv[1]).convert("RGB").crop((330, 0, 799, 150)).resize((913, 292)), "JPEG")
faces = []
lua = (ROOT / "Style/StyleFonts.lua").read_text(encoding="utf-8")
ours = re.findall(r'\{ "(\w+)", "([^"]+)", "([A-Z][A-Za-z]+-[A-Za-z]+)" \}', lua)
for key, _, file in ours:
    font = TTFont(ROOT / "Fonts" / (file + ".ttf"))
    cut = subset.Subsetter(subset.Options())
    cut.populate(unicodes=[*range(32, 127), 0xBB, 0x2013, 0x2019])
    cut.subset(font)
    buf = io.BytesIO()
    font.save(buf)
    faces.append("@font-face{font-family:%s;src:url(data:font/ttf;base64,%s)}"
                 % ("MarcellusHere" if key == "marcellus" else "f" + key, base64.b64encode(buf.getvalue()).decode()))
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8"), re.S).group(1)
src = (TOOLS / "chat-style-mock.src.html").read_text(encoding="utf-8")
fonts = [["", "The game's"]] + [[k, n] for k, n, _ in ours]
for mark, text in (("/*FONTS*/", "\n".join(faces)), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps({"img": img, "fonts": fonts}))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/chat-style-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB,", len(fonts), "fonts")
