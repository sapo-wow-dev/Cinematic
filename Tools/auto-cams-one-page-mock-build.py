"""Builds Tools/style-lab/out/auto-cams-one-page-mock.html (git-ignored: it holds the game's icons, read from the
Forever art export): Auto Cams as one page, with Scenes, Triggers and Scripts inside each camera.
python -I Tools/auto-cams-one-page-mock-build.py"""
import base64, io, json, pathlib
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ICONS = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/Icons")
NAMES = {n: n for n in ("Spell_Nature_Sleep", "Spell_Fire_Fire", "Ability_EyeOfTheOwl", "Trade_Fishing",
                        "Ability_Mount_Wyvern_01", "INV_Boots_01", "Ability_Rogue_Sprint", "INV_Misc_Note_01",
                        "INV_Misc_Spyglass_02")}
NAMES["ChatCam"] = "Ability_Warrior_BattleShout"  # (a stand-in: the game uses file 132305, not in the export by name)
art = {}
for key, name in NAMES.items():
    im = Image.open(ICONS / (name + ".blp")).convert("RGB")
    k = int(im.width * .07)
    buf = io.BytesIO()
    im.crop((k, k, im.width - k, im.height - k)).resize((48, 48)).save(buf, "PNG")
    art[key] = "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
page = (TOOLS / "auto-cams-one-page-mock.src.html").read_text(encoding="utf-8")
assert "/*ART*/{}" in page
out = TOOLS / "style-lab" / "out" / "auto-cams-one-page-mock.html"
out.write_text(page.replace("/*ART*/{}", json.dumps(art)), encoding="utf-8")
print(out, round(out.stat().st_size / 1024), "KB")
