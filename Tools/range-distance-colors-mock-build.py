"""Builds Tools/style-lab/out/range-distance-colors-mock.html (git-ignored: it holds the game's icons, read from the
Forever art export): Range Vision > Nameplate > Distance, a color for each range.
python -I Tools/range-distance-colors-mock-build.py"""
import base64, io, json, pathlib
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")
ICONS = {"Melee": "INV_Sword_04", "FireBlast": "Spell_Fire_Fireball", "Frostbolt": "Spell_Frost_FrostBolt02",
         "Fireball": "Spell_Fire_FlameBolt", "Scorch": "Spell_Fire_SoulBurn", "bear": "Ability_Hunter_Pet_Bear"}
def data(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
art = {name: data(Image.open(ART / "ICONS" / (file + ".blp")).convert("RGBA").crop((5, 5, 59, 59))) for name, file in ICONS.items()}
art["me"] = data(Image.open(ART / "CHARACTERFRAME/TemporaryPortrait-Female-Gnome.blp").convert("RGBA").resize((64, 64)))
src = (TOOLS / "range-distance-colors-mock.src.html").read_text(encoding="utf-8")
assert src.count("/*ART*/{}") == 1
out = TOOLS / "style-lab" / "out" / "range-distance-colors-mock.html"
out.write_text(src.replace("/*ART*/{}", json.dumps(art)), encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
