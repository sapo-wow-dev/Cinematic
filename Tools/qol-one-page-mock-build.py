"""Builds Tools/style-lab/out/qol-one-page-mock.html (git-ignored: it holds the game's icons): Quality of Life as a row
of Cinematic > Settings, and its page as cards. Icons: the art export (exportInterfaceFiles art).
python -I Tools/qol-one-page-mock-build.py"""
import base64, io, json, pathlib, re
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ART = pathlib.Path(r"C:\Program Files (x86)\World of Warcraft\_forever_\BlizzardInterfaceArt\Interface")
src = (TOOLS / "qol-one-page-mock.src.html").read_text(encoding="utf-8")
names = set(re.findall(r'"((?:INV|Spell|Ability|Trade)_\w+)"', src))
files = {n: ART / "ICONS" / (n + ".blp") for n in names}
files |= {f"m{i}": ART / "TargetingFrame" / f"UI-RaidTargetingIcon_{i}.blp" for i in range(1, 9)}
files["clear"] = ART / "Buttons" / "UI-GroupLoot-Pass-Up.blp"
art = {}
for name, path in sorted(files.items()):
    image = Image.open(path).convert("RGBA")
    if name in names: # (cut as the addon cuts a spell icon: 0.07 off each edge)
        w, h = image.size
        image = image.crop((round(w * .07), round(h * .07), round(w * .93), round(h * .93)))
    buf = io.BytesIO()
    image.resize((68, 68), Image.LANCZOS).save(buf, "WEBP", quality=88)
    art[name] = "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode()
face = base64.b64encode((TOOLS.parent / "Fonts/Marcellus-Regular.ttf").read_bytes()).decode()
for mark, text in (("/*FACE*/", face), ("/*ART*/null", json.dumps(art))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/qol-one-page-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB,", len(art), "icons")
