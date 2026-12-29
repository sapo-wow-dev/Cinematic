"""Builds Tools/style-lab/out/plate-parts-simple-mock.html: a nameplate line's Parts as All / Custom (2026-12-29).
Sizes and colors are UI/ShowKit.lua's and UI/CardKit.lua's.  python -I Tools/plate-parts-simple-mock-build.py"""
import base64, io, pathlib
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
font = TTFont(TOOLS.parent / "Fonts/Marcellus-Regular.ttf")
cut = subset.Subsetter(subset.Options())
cut.populate(unicodes=range(32, 127))
cut.subset(font)
buf = io.BytesIO()
font.save(buf)
face = "@font-face{font-family:MarcellusHere;src:url(data:font/ttf;base64,%s)}" % base64.b64encode(buf.getvalue()).decode()
out = TOOLS / "style-lab/out/plate-parts-simple-mock.html"
out.write_text((TOOLS / "plate-parts-simple-mock.src.html").read_text(encoding="utf-8").replace("/*FONTS*/", face), encoding="utf-8", newline="\n")
print(out)
