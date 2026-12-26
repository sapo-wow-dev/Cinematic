"""Builds Tools/atmosphere-demos-mock.html: a demo for each Atmosphere row, drawn with our own textures.
python -I Tools/atmosphere-demos-mock-build.py"""
import base64, io, json, pathlib
from PIL import Image
ROOT = pathlib.Path(__file__).resolve().parent.parent
art = {}
for name in ("Vignette", "Focus", "Frost", "RainDrops", "RainStreaks"):
    im = Image.open(ROOT / "Textures" / (name + ".tga")).convert("RGBA")
    buf = io.BytesIO()
    im.save(buf, "WEBP", quality=86, method=6)
    art[name] = "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode()
src = (ROOT / "Tools" / "atmosphere-demos-mock.src.html").read_text(encoding="utf-8")
assert src.count("/*ART*/{}") == 1
out = ROOT / "Tools" / "atmosphere-demos-mock.html"
out.write_text(src.replace("/*ART*/{}", json.dumps(art)), encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
