"""Builds Tools/style-lab/out/damage-vision-menu-mock.html (gitignored: it holds the game's own art, read from the
Forever art export): the Damage Vision page in three layouts and eight types.
python -I Tools/damage-vision-menu-mock-build.py"""
import base64, io, json, pathlib
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")
P = "UNITPOWERBARALT/"
PIECES = {  # name: (file, the part of it used, or None for all)
    "gold": ("Challenges/challenges-gold.blp", None), "silver": ("Challenges/challenges-silver.blp", None),
    "bronze": ("Challenges/challenges-bronze.blp", None), "copper": ("Challenges/challenges-copper.blp", None),
    "glow": ("Challenges/challenges-metalglow.blp", None), "crown": ("GROUPFRAME/UI-Group-LeaderIcon.blp", None),
    "me": ("CHARACTERFRAME/TemporaryPortrait-Female-NightElf.blp", None),
    "classes": ("TARGETINGFRAME/UI-Classes-Circles.blp", None), "bar": ("TARGETINGFRAME/UI-StatusBar.blp", None),
    "spark": ("CastingBar/UI-CastingBar-Spark.blp", None), "ring": (P + "WowUI_Circular_Frame.blp", None),
    "orb": (P + "Generic1_Circular_Fill.blp", None), "laurel": ("PVPFrame/PvPHonorSystem.BLP", (655, 20, 883, 215)),
    "panel": ("Widgets/DragonridingWidgets.BLP", (0, 0, 364, 43)),  # (its flags have the panel baked in)
    "swords": ("Widgets/worldstateuitextures.BLP", (64, 0, 102, 36)),
    "strip": ("LevelUp/BossBanner.BLP", (50, 228, 396, 294)), "line": ("LevelUp/LEVELUPTEX.BLP", (0, 11, 418, 18)),
    "up": ("LevelUp/LEVELUPTEX.BLP", (370, 20, 400, 52)),
    "fGold": (P + "WowUI_Horizontal_Frame.blp", None), "fBronze": (P + "MetalBronze_Horizontal_Frame.blp", None),
    "fSteel": (P + "MetalEternium_Horizontal_Frame.blp", None), "fStone": (P + "StoneDesign_Horizontal_Frame.blp", None),
}
art = {}
for name, (file, box) in PIECES.items():
    im = Image.open(ART / file).convert("RGBA")
    if box:
        im = im.crop(box)
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    art[name] = "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
src = (TOOLS / "damage-vision-menu-mock.src.html").read_text(encoding="utf-8")
assert src.count("/*ART*/{}") == 1
out = TOOLS / "style-lab" / "out" / "damage-vision-menu-mock.html"
out.write_text(src.replace("/*ART*/{}", json.dumps(art)), encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
