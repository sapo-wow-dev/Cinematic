"""Builds Tools/style-lab/out/inspect-card-mock.html (git-ignored: it holds the game's art): Inspect's card in the Why
window's look. The font and the place behind it come from the built Why mock (why-one-page-mock-build.py first).
python -I Tools/inspect-card-mock-build.py"""
import json, pathlib, re
TOOLS = pathlib.Path(__file__).resolve().parent
why = (TOOLS / "style-lab/out/why-one-page-mock.html").read_text(encoding="utf-8")
face = re.search(r"@font-face\{.*?\)\}", why, re.S).group(0)
data = json.JSONDecoder().raw_decode(why[why.index('{"scene"'):])[0]
src = (TOOLS / "inspect-card-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONT*/", face), ("/*DATA*/{}", json.dumps(data))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/inspect-card-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
