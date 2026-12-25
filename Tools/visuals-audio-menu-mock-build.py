"""Builds Tools/visuals-audio-menu-mock.html: the Visuals and Audio pages' mock, its pictures drawn with our own textures.
python -I Tools/visuals-audio-menu-mock-build.py"""
import base64, io, json, pathlib
from PIL import Image
ROOT = pathlib.Path(__file__).resolve().parent.parent
art = {}
for name in ("LetterboxScene", "Frost", "RainDrops", "RainStreaks", "Vignette", "Focus"):
    im = Image.open(ROOT / ("Tools" if name == "LetterboxScene" else "Textures") / (name + ".tga"))
    buf = io.BytesIO()
    im.save(buf, "WEBP", quality=86, method=6)
    art[name] = "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode()
src = (ROOT / "Tools" / "visuals-audio-menu-mock.src.html").read_text(encoding="utf-8")
assert src.count("/*ART*/{}") == 1
out = ROOT / "Tools" / "visuals-audio-menu-mock.html"
out.write_text(src.replace("/*ART*/{}", json.dumps(art)), encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
