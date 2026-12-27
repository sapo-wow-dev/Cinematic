"""Builds Tools/style-lab/out/backups-window-mock.html (git-ignored: it holds the game's art): the Backups window in the
settings pages' look. The font and the place behind it come from the built Why mock (why-one-page-mock-build.py first).
python -I Tools/backups-window-mock-build.py"""
import base64, io, json, pathlib, re
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/Icons")
ICONS = {"gear": "INV_Misc_Gear_01", "bolt": "Spell_Holy_HolyBolt", "fire": "Spell_Fire_FlameBolt",
         "mind": "Spell_Holy_MindVision"}


def icon(name):
    file = next(p for p in (ART / (name + ".blp"), ART / (name.upper() + ".BLP")) if p.exists())
    im = Image.open(file).convert("RGB")
    cut = round(im.width * 0.07)  # (the game's edge cut off, as the Profile page does)
    im = im.crop((cut, cut, im.width - cut, im.height - cut)).resize((56, 56))
    buf = io.BytesIO()
    im.save(buf, "PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


why = (TOOLS / "style-lab/out/why-one-page-mock.html").read_text(encoding="utf-8")
face = re.search(r"@font-face\{.*?\)\}", why, re.S).group(0)
data = json.JSONDecoder().raw_decode(why[why.index('{"scene"'):])[0]
data["icons"] = {key: icon(name) for key, name in ICONS.items()}
src = (TOOLS / "backups-window-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONT*/", face), ("/*DATA*/{}", json.dumps(data))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/backups-window-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
