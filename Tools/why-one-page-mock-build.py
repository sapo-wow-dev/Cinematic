"""Builds Tools/style-lab/out/why-one-page-mock.html (git-ignored: it holds the game's art): the /cine why window as a
picture of the screen over one list. The place behind it is one of UI/CardKit.lua's PREVIEW_SCENES.
python -I Tools/why-one-page-mock-build.py"""
import base64, io, json, pathlib, re, struct
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/Glues/LoadingScreens")

kit = (ROOT / "UI/CardKit.lua").read_text(encoding="utf-8")
file, *box = re.search(r'\barathi = \{ "([^"]+)", ([\d.]+), ([\d.]+), ([\d.]+), ([\d.]+) \}', kit).groups()
left, right, top, bottom = map(float, box)
data = (ART / (file + ".blp")).read_bytes()
if data[8] == 3:  # (plain BGRA: Pillow can't read these)
    w, h = struct.unpack("<II", data[12:20])
    at = struct.unpack("<I", data[20:24])[0]
    im = Image.frombytes("RGBA", (w, h), data[at:at + w * h * 4], "raw", "BGRA")
else:
    im = Image.open(io.BytesIO(data)).convert("RGBA")
im = im.crop((int(left * im.width), int(top * im.height), int(right * im.width), int(bottom * im.height)))
buf = io.BytesIO()
im.resize((1240, 720), Image.LANCZOS).convert("RGB").save(buf, "JPEG", quality=80)
scene = "data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode()
font = base64.b64encode((ROOT / "Fonts/Marcellus-Regular.ttf").read_bytes()).decode()
src = (TOOLS / "why-one-page-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONT*/", "@font-face{font-family:MarcellusHere;src:url(data:font/ttf;base64,%s)}" % font),
                   ("/*DATA*/{}", json.dumps({"scene": scene}))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/why-one-page-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
