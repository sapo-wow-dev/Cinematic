"""Builds Tools/style-lab/out/tooltip-parts-mock.html (git-ignored: it holds the game's art): Tooltips > Parts with one
picker a part in place of the two chip lists. The window's CSS is names-one-page-mock.src.html's.
python -I Tools/tooltip-parts-mock-build.py"""
import base64, io, json, pathlib, re, struct
from PIL import Image
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/Glues/LoadingScreens")

# The forest behind the page's picture (UI/CardKit.lua's cut of it).
b = (ART / "LoadScreenEnviroment.blp").read_bytes()
enc, alpha, kind = b[8], b[9], b[10]
w, h = struct.unpack_from("<II", b, 12)
at, size = struct.unpack_from("<I", b, 20)[0], struct.unpack_from("<I", b, 84)[0]
assert b[:4] == b"BLP2" and enc == 2, "not a block-packed BLP2"
woods = Image.frombytes("RGBA", (w, h), b[at:at + size], "bcn", 1 if alpha <= 1 else 3 if kind == 7 else 2).convert("RGB")
woods = woods.crop((int(w * .004), int(h * .245), int(w * .996), int(h * .795))).resize((1222, 688))
buf = io.BytesIO()
woods.save(buf, "WEBP", quality=80)
woods = "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode()

font = TTFont(next((ROOT / "Fonts").glob("Marcellus-*.ttf")))
cut = subset.Subsetter(subset.Options())
cut.populate(unicodes=[*range(32, 127), 0x2013, 0x2019, 0x2022, *range(0xC0, 0x180)])
cut.subset(font)
buf = io.BytesIO()
font.save(buf)
face = "@font-face{font-family:MarcellusHere;src:url(data:font/ttf;base64,%s)}" % base64.b64encode(buf.getvalue()).decode()
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / "tooltip-parts-mock.src.html").read_text(encoding="utf-8")
# The addon's own translations of the words the page uses; one it hasn't stays English, as in the game.
words = set(re.findall(r'"((?:[^"\\\n]|\\.)*)"', src)) | set(re.findall(r">([^<>{}$`]+)</", src))
langs = {}
for file in sorted((ROOT / "Locales").glob("????.lua")):
    found = dict(re.findall(r'^L\["((?:[^"\\]|\\.)+)"\] = "((?:[^"\\]|\\.)*)"', file.read_text(encoding="utf-8"), re.M))
    langs[file.stem] = {x: found[x] for x in sorted(words) if x in found}
for mark, text in (("/*FONTS*/", face), ("/*WINDOW*/", css), ("/*WOODS*/", woods),
                   ("/*DATA*/{}", json.dumps(langs, ensure_ascii=False))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/tooltip-parts-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
print("not in German yet:", sorted(x for x in ("Class and type", "Faction", "Friendly players", "Friendly NPCs", "Enemies", "Only at first",
                                               "Right away", "Mixed", "Quests", "Level", "sec", "After hovering for") if x not in langs["deDE"]))
