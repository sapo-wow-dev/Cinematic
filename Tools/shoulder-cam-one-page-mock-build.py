"""Builds Tools/style-lab/out/shoulder-cam-one-page-mock.html (git-ignored: it holds the game's art): Shoulder Cam as one
page, no tabs. The window's CSS and the art (you, the field) come from the Quest Vision mock: build that first.
Checks that every saved setting on today's page has a place in the mock.
python -I Tools/shoulder-cam-one-page-mock-build.py"""
import json, pathlib, re
TOOLS = pathlib.Path(__file__).resolve().parent
OUT = TOOLS / "style-lab" / "out"
css = re.search(r"<style>(.*?)</style>", (TOOLS / "quest-vision-menu-mock.src.html").read_text(encoding="utf-8"), re.S)[1]
built = (OUT / "quest-vision-menu-mock.html").read_text(encoding="utf-8")
art = {n: re.search(r'"%s":\s*"(data:image/[^"]+)"' % n, built)[1] for n in ("you", "field")}
combat = (OUT / "combat-text-one-page-mock.html").read_text(encoding="utf-8")
icons = re.findall(r'"(Spell_\w+)":\s*"(data:image/[^"]+)"', combat)[:8]
for i, (_, data) in enumerate(icons):
    art["i%d" % i] = data
src = (TOOLS / "shoulder-cam-one-page-mock.src.html").read_text(encoding="utf-8")
lua = (TOOLS.parent / "Camera/ShoulderCam.lua").read_text(encoding="utf-8")
page = lua[lua.index("local canvas, content = kit.CreateScrollPage()", lua.index("Wheel Zoom\"]")):]
# (The Controls page's, and a dev test: not this page's.)
NOT_HERE = re.compile(r"Talk|Target|Esc|MultiQuest|SoftGlide|Noticed")
for key in sorted(set(re.findall(r'"(shoulderCam[A-Z]\w+)"', page))):
    if not NOT_HERE.search(key) and key not in src:
        print("not in the mock:", key)
for mark, text in (("/*CSS*/", css), ("/*ART*/{}", json.dumps(art))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = OUT / "shoulder-cam-one-page-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
