"""Builds Tools/style-lab/out/range-vision-ideas-mock.html (new Range Vision looks to pick from) and
range-vision-improve-mock.html (today's looks beside improved ones), both moving. Git-ignored: they hold the
game's art, read from the Forever art export. python -I Tools/range-vision-ideas-mock-build.py"""
import base64, io, json, pathlib, struct
from PIL import Image, ImageChops
TOOLS = pathlib.Path(__file__).resolve().parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")
def load(name):
    path = ART / name
    try:
        return Image.open(path).convert("RGBA")
    except Exception:  # (an uncompressed sheet, which Pillow doesn't open)
        b = path.read_bytes()
        assert b[:4] == b"BLP2" and b[8] == 3, name
        w, h = struct.unpack("<II", b[12:20])
        at = struct.unpack("<I", b[20:24])[0]
        return Image.frombuffer("RGBA", (w, h), b[at:at + w * h * 4], "raw", "BGRA", 0, 1)
def white(im):  # (as the game shows it desaturated, ready to tint)
    r, g, b, a = im.split()
    top = ImageChops.lighter(ImageChops.lighter(r, g), b)
    return Image.merge("RGBA", (top, top, top, a))
def light(im):  # (a glow on black, drawn additively: its light is its alpha)
    r, g, b, _ = im.split()
    top = ImageChops.lighter(ImageChops.lighter(r, g), b)
    full = Image.new("L", im.size, 255)
    return Image.merge("RGBA", (full, full, full, top))
def data(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
def tight(im):
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 10 else 0).getbbox())
fx = load("HUD/UIActionBarFXx2.BLP")
icon = lambda f: load("ICONS/" + f + ".blp").crop((5, 5, 59, 59))
ours = lambda n: Image.open(TOOLS.parent / "Textures" / f"RangeArt_{n}.tga").convert("RGBA")
art = {
    "burst": fx.crop((0, 0, 1280, 1536)).resize((640, 768)),
    "loop": fx.crop((1278, 1, 1783, 607)),
    "circle": white(load("SpellShadow/Spell-Shadow-Acceptable.blp")).resize((420, 420)),
    "cone": load("SpellShadow/ConeSplat_Static_90d_30yd.blp").resize((420, 420)),
    "beam": light(load("AnimaChannelingDevice/AnimaChannelingDeviceLineAnima.BLP").crop((652, 0, 781, 512))),
    "claws": load("HUD/UIDruidComboPoints2x.BLP").crop((0, 0, 416, 256)),
    "ring": white(tight(load("Challenges/ChallengeModeRunes.BLP").crop((0, 712, 262, 978)))),
    "corners": white(load("CharacterSelection/TimerunningFXFlipbook.BLP").crop((0, 0, 2025, 1792))).resize((1013, 896)),
    "corner": ours("corner_normal_core"), "rim": ours("corner_normal_rim"),
    "me": load("CHARACTERFRAME/TemporaryPortrait-Female-Gnome.blp").resize((64, 64)),
    "bear": icon("Ability_Hunter_Pet_Bear"), "bolt": icon("Spell_Frost_FrostBolt02"), "sword": icon("INV_Sword_04"),
    "nova": icon("Spell_Frost_Glacier"),
}
npe, cc = load("HELPFRAME/NewPlayerExperienceParts.BLP"), load("Glues/CharacterCreate/CharacterCreate.BLP")
better = {n: ours(n) for n in ("chevron_normal_core chevron_normal_rim dot_normal_core reticlehook_normal_core reticledot_normal_core "
          "reticlerow1_normal_core reticlerow2_normal_core wave_normal_core ring_normal_core corner_normal_core corner_normal_rim "
          "portraitring_normal_core portraitdash_normal_core portraitsweep_normal_core lineglow").split()}
better.update(arrowup=npe.crop((1441, 261, 1505, 325)), arrowglow=npe.crop((1506, 261, 1570, 325)),
              select=cc.crop((279, 258, 515, 494)), cursor=load("Gamepad/GamepadMenus.BLP").crop((35, 133, 78, 203)),
              me=art["me"], bear=art["bear"])
for page, pictures in (("ideas", art), ("improve", better)):
    src = (TOOLS / f"range-vision-{page}-mock.src.html").read_text(encoding="utf-8")
    assert src.count("/*ART*/{}") == 1
    out = TOOLS / "style-lab" / "out" / f"range-vision-{page}-mock.html"
    out.write_text(src.replace("/*ART*/{}", json.dumps({k: data(v) for k, v in pictures.items()})), encoding="utf-8", newline="\n")
    print(out, out.stat().st_size // 1024, "KB")
