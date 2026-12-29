"""Builds Tools/style-lab/out/range-vision-select-mock.html (git-ignored: it holds the game's icons, read from the
Forever art export): the Range Vision page, icons picked one, a few or all at once, places in pixels. The looks are drawn with our own RangeArt pictures.
python -I Tools/range-vision-select-mock-build.py"""
import base64, io, json, pathlib
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")
OURS = ("chevron_normal_core chevron_normal_rim dot_normal_core reticlehook_normal_core reticlerow2_normal_core reticlerow3_normal_core "
        "reticledot_normal_core wave_normal_core double_normal_core double_normal_rim ring_normal_core ring_glow corner_normal_core "
        "corner_normal_rim arrow_normal_core arrow_normal_rim portraitring_normal_core portraitring_normal_rim portraitdash_normal_core "
        "lineglow").split()
ICONS = {"Fireball": "Spell_Fire_FlameBolt", "Frostbolt": "Spell_Frost_FrostBolt02", "FireBlast": "Spell_Fire_Fireball",
         "ArcaneBlast": "Spell_Arcane_Blast", "FrostNova": "Spell_Frost_FrostNova", "ConeOfCold": "Spell_Frost_Glacier", "Melee": "INV_Sword_04", "bear": "Ability_Hunter_Pet_Bear"}
def data(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
art = {n: data(Image.open(TOOLS.parent / "Textures" / f"RangeArt_{n}.tga").convert("RGBA")) for n in OURS}
for name, file in ICONS.items():
    art[name] = data(Image.open(ART / "ICONS" / (file + ".blp")).convert("RGBA").crop((5, 5, 59, 59)))
art["me"] = data(Image.open(ART / "CHARACTERFRAME/TemporaryPortrait-Female-Gnome.blp").convert("RGBA").resize((64, 64)))
src = (TOOLS / "range-vision-select-mock.src.html").read_text(encoding="utf-8")
assert src.count("/*ART*/{}") == 1
out = TOOLS / "style-lab" / "out" / "range-vision-select-mock.html"
out.write_text(src.replace("/*ART*/{}", json.dumps(art)), encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
