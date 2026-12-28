"""Builds Tools/style-lab/out/dungeon-cleared-mock.html (git-ignored: it holds the game's art): the Dungeon cleared card today,
the new one and film credits, at the banner's real sizes (Visions/CombatVision.lua's Setup).
python -I Tools/dungeon-cleared-mock-build.py"""
import base64, io, json, pathlib, re, struct
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/Glues/LoadingScreens")
data = (ART / "LoadScreenDungeon.blp").read_bytes()
if data[8] == 3:  # (plain BGRA: Pillow can't read these)
    w, h = struct.unpack("<II", data[12:20])
    at = struct.unpack("<I", data[20:24])[0]
    im = Image.frombytes("RGBA", (w, h), data[at:at + w * h * 4], "raw", "BGRA")
else:
    im = Image.open(io.BytesIO(data)).convert("RGBA")
box = (.42, .25, .97, .80)  # (the painting alone, no logo or border; the file is square for a 16:9 picture)
im = im.crop(tuple(int(v * (im.height if i % 2 else im.width)) for i, v in enumerate(box)))
buf = io.BytesIO()
im.resize((1280, 720), Image.LANCZOS).convert("RGB").save(buf, "JPEG", quality=82)
emote = (TOOLS / "emote-vision-menu-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONT\*/\n(.*?)</style>", emote, re.S)[1]
font = base64.b64encode((TOOLS.parent / "Fonts/Marcellus-Regular.ttf").read_bytes()).decode()
src = (TOOLS / "dungeon-cleared-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*WINDOW*/", "@font-face{font-family:Marcellus;src:url(data:font/ttf;base64,%s)}\n%s" % (font, css)),
                   ("/*DATA*/null", json.dumps("data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode()))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/dungeon-cleared-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
