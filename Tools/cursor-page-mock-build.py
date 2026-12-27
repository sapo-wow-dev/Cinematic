"""Builds Tools/style-lab/out/cursor-page-mock.html (git-ignored: it holds the game's art): the Cursor page with no
warning screen. The art and font come from the built Interface mock (show-one-page-mock-build.py first).
python -I Tools/cursor-page-mock-build.py"""
import json, pathlib, re
TOOLS = pathlib.Path(__file__).resolve().parent
built = (TOOLS / "style-lab/out/show-one-page-mock.html").read_text(encoding="utf-8")
img = json.JSONDecoder().raw_decode(built[built.index('{"img"'):])[0]["img"]
face = re.search(r"@font-face\{.*?\)\}", built, re.S).group(0)
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / "cursor-page-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONTS*/", face), ("/*WINDOW*/", css),
                   ("/*DATA*/{}", json.dumps({"scene": img["atworld"], "cursors": img["cursors"]}))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/cursor-page-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
