"""Builds Tools/vitals-vision-menu-mock.html: the Vitals Vision page mock. Its picture is drawn with the proposed art
(Tools/vitals-lab/out/art: run make_art.py first) and themes (vitals-lab/proposal.lua), by LowHealth.lua's sums.
python -I Tools/vitals-vision-menu-mock-build.py"""
import base64, io, json, pathlib, re, sys
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS / "vitals-lab"))
import lab
data = lab.load("forever", True)
menu, order = {}, []
for e in data["menu"]:
    if not e["retail"]:
        key = "prowl" if (e["token"], e["spec"]) == ("DRUID", "Feral") else e["key"]
        menu.setdefault(e["class"], []).append([e["spec"], key])
themes, art = {}, set()
for key in {k for l in menu.values() for _, k in l}:
    t = data["themes"][key]
    look = {**data["db"], **(t.get("look") or {})}
    themes[key] = {k: t.get(k) for k in ("name", "edge", "body", "glow", "shadow", "flash", "heat")}
    themes[key].update(glowAlpha=t.get("glowAlpha") or 1, swirl=t.get("swirl") or [], look={
        "reach": look["lowHealthReach"], "dark": look["lowHealthDark"], "alpha": look["lowHealthBloodAlpha"],
        "art": look["lowHealthBloodReach"], "swirl": look["lowHealthSwirlAlpha"]})
    art |= {t["edge"], t["edge"] + "Glow", "Heat2", "Vortex"} | {s["tex"] for s in t.get("swirl") or []}
images = {}
for name in sorted(art):
    im = lab.ours(name, True)
    if im.width > 256:
        im = im.resize((384, 384 * im.height // im.width) if im.width > im.height else (256, 256), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "WEBP", quality=82, method=6)
    images[name] = "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode()
pages = re.findall(r'\{ "([^"]+)", [^\n]*section = "Combat"', (TOOLS.parent / "Options.lua").read_text(encoding="utf-8"))
tree = "".join('<div class="l3 %s">%s</div>' % ("sel" if p == "Vitals Vision" else "w", p) for p in pages)
src = (TOOLS / "vitals-vision-menu-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*ART*/{}", json.dumps(images)), ("/*THEMES*/{}", json.dumps(themes)),
                   ("/*MENU*/[]", json.dumps(list(menu.items()))), ("/*TREE*/", tree)):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "vitals-vision-menu-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB;", len(themes), "themes; pages:", ", ".join(pages))
