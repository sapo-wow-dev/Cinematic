"""Builds Tools/style-lab/out/fighting-friends-mock.html (git-ignored: it holds the game's art): Nameplates & Names with a
line for friendly players who are fighting. Takes the place of cql-fighting-friends-mock.html (the old menu). Font, window
and people from the built names-preview-pick mock (its -build.py first).
python -I Tools/fighting-friends-mock-build.py"""
import json, pathlib, re
TOOLS = pathlib.Path(__file__).resolve().parent
OUT = TOOLS / "style-lab/out"
built = (OUT / "names-preview-pick-mock.html").read_text(encoding="utf-8")
images = json.JSONDecoder().raw_decode(built[built.index("const IMG=") + 10:])[0]
font = re.search(r"@font-face\{font-family:MarcellusHere;.*?\)\}", built).group(0)
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / "fighting-friends-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONTS*/", font), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps(images))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = OUT / "fighting-friends-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
