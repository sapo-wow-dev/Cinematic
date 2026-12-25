"""Builds Tools/style-lab/out/nameplate-distance-mock.html: the Nameplates page with the distance settings of
Tools/plate-distance-ladder-plan.md. The window's CSS is names-one-page-mock.src.html's. No game art in it.
python -I Tools/nameplate-distance-mock-build.py"""
import base64, io, pathlib, re
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
lua = (TOOLS.parent / "Style/StyleFonts.lua").read_text(encoding="utf-8")
file = re.search(r'\{ "marcellus", "[^"]+", "([A-Za-z-]+)" \}', lua).group(1)
font = TTFont(TOOLS.parent / "Fonts" / (file + ".ttf"))
cut = subset.Subsetter(subset.Options())
cut.populate(unicodes=range(32, 127))
cut.subset(font)
buf = io.BytesIO()
font.save(buf)
face = "@font-face{font-family:MarcellusHere;src:url(data:font/ttf;base64,%s)}" % base64.b64encode(buf.getvalue()).decode()
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / "nameplate-distance-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONTS*/", face), ("/*WINDOW*/", css)):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/nameplate-distance-mock.html"
out.parent.mkdir(exist_ok=True)
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
