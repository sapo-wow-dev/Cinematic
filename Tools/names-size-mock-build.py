"""Builds Tools/style-lab/out/names-size-mock.html: Name Style > Size and distance, the simpler page and its new preview
(2026-12-29). The window's look is names-one-page-mock.src.html's; the sizes are PlateParts.lua's own sums.
python -I Tools/names-size-mock-build.py"""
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
head = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8").split("</head>")[0]
start, end = head.index("<title>"), head.index('<meta name="viewport"')
head = head[:start] + "<title>Names, size and distance</title>\n" + head[end:]
head = head.replace("/*FONTS*/", face).replace(".page{max-width:945px", ".page{max-width:1130px")
out = TOOLS / "style-lab/out/names-size-mock.html"
out.write_text(head + "</head>\n<body>\n" + (TOOLS / "names-size-mock.src.html").read_text(encoding="utf-8"), encoding="utf-8", newline="\n")
print(out)
