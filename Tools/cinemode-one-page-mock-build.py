"""Builds Tools/cinemode-one-page-mock.html: the CineMode settings page's mock, its picture on our own scene texture.
python -I Tools/cinemode-one-page-mock-build.py"""
import base64, io, pathlib
from PIL import Image
ROOT = pathlib.Path(__file__).resolve().parent.parent
buf = io.BytesIO()
Image.open(ROOT / "Textures" / "LetterboxScene.tga").convert("RGB").save(buf, "WEBP", quality=88, method=6)
src = (ROOT / "Tools" / "cinemode-one-page-mock.src.html").read_text(encoding="utf-8")
assert src.count("/*SCENE*/") == 1
out = ROOT / "Tools" / "cinemode-one-page-mock.html"
out.write_text(src.replace("/*SCENE*/", "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode()),
               encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
