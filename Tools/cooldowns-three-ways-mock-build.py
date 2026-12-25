"""Builds Tools/style-lab/out/cooldowns-three-ways-mock.html (git-ignored: it holds the game's art): the whole Cooldown
Manager section (Show, CDM, Settings and Style) as one page, scenes first (the layout the user picked of three, 2026-12-25). The window's CSS is taken from
names-one-page-mock.src.html; the icons, their mask, shadow and swipe are the game's (Blizzard_CooldownViewer), the ring's
pieces the addon's own (Textures/CdmRing*). python -I Tools/cooldowns-three-ways-mock-build.py"""
import base64, io, json, pathlib, re, struct
from PIL import Image
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")


def blp(name):
    data = (ART / (name + ".blp")).read_bytes()
    if data[8] == 3:  # (plain BGRA: Pillow can't read these)
        w, h = struct.unpack("<II", data[12:20])
        start = struct.unpack("<I", data[20:24])[0]
        return Image.frombytes("RGBA", (w, h), data[start:start + w * h * 4], "raw", "BGRA")
    return Image.open(ART / (name + ".blp")).convert("RGBA")


def uri(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


img = {name: uri(blp("Icons/" + file)) for name, file in {
    "shield": "Spell_Holy_PowerWordShield", "charges": "Spell_Nature_LightningShield",
    "dot": "Spell_Fire_FlameShock", "chain": "Spell_Nature_ChainLightning", "earth": "Spell_Nature_EarthShock",
    "storm": "Ability_Shaman_Stormstrike", "bolt": "Spell_Nature_Lightning", "ground": "Spell_Nature_GroundingTotem",
    "bind": "Spell_Nature_StrengthOfEarthTotem02", "tremor": "Spell_Nature_TremorTotem", "wolf": "Spell_Nature_SpiritWolf",
    "swift": "Spell_Nature_RavenForm", "flurry": "Ability_GhoulFrenzy", "mastery": "Spell_Nature_WispHeal",
    "water": "Ability_Shaman_WaterShield", "lust": "Spell_Nature_BloodLust", "mana": "Spell_Nature_ManaRegenTotem",
    "frost": "Spell_Frost_FrostShock", "cdm": "Spell_Nature_TimeStop"}.items()}
for i, file in enumerate("""Spell_Fire_SealOfFire Spell_Fire_Volcano Spell_Frost_FrostBrand Spell_Nature_ShamanRage Spell_Fire_SearingTotem
        Spell_Fire_ElementalDevastation Spell_Nature_Cyclone Spell_Nature_EarthQuake Spell_Nature_HealingWaveLesser Spell_Nature_Purge
        Spell_Nature_PoisonCleansingTotem Spell_Nature_AstralRecal Spell_Nature_UnrelentingStorm Spell_Nature_StoneClawTotem
        Spell_Nature_FarSight INV_Spear_04 Spell_Nature_StoneSkinTotem Spell_Nature_Windfury Spell_Fire_FlameTounge
        Spell_Nature_RockBiter Spell_Nature_ElementalShields Spell_Nature_HealingWaveGreater Spell_Fire_TotemOfWrath
        Spell_Nature_SkinofEarth Spell_Nature_MagicImmunity Spell_Nature_GuardianWard""".split()):
    img["x%d" % i] = uri(blp("Icons/" + file))  # (a full setup's spells)
sheet = blp("HUD/UICooldownManager2x")  # (a tracked bar's frame, fill and spark)
for name, box in {"barbg": (176, 3, 432, 28), "barfill": (174, 40, 424, 60), "barpip": (178, 82, 192, 134)}.items():
    img[name] = uri(sheet.crop(box))
strip = Image.open(ROOT / "Textures/CdmIcons.tga").convert("RGBA")  # (each choice's small icon, the addon's own)
for i, name in enumerate(("always", "ready", "recharge", "proc", "never", "combat", "quiet", "add", "missing")):
    img["m_" + name] = uri(strip.crop((i * 32, 0, i * 32 + 32, 32)))
# The shadow over an icon's edge: its darkest line lies on the icon's edge (29 to 145 on the sheet), and the game hangs it
# 9 and 8 px out from a 50 px icon, so this is its piece of the sheet.
img["shadow"] = uri(blp("HUD/UICooldownManager2x").crop((8, 10, 166, 164)))
img["cut"] = uri(blp("HUD/UICooldownManagerMask"))
img["swipe"] = uri(blp("HUD/UI-HUD-CoolDownManager-Icon-Swipe"))
img["round"] = uri(Image.open(ROOT / "Textures/ActionRoundMask.tga").convert("RGBA"))
for n in (3, 4, 8, 12, 24):
    for i in range(1, n + 1):
        img["ring%d_%d" % (n, i)] = uri(Image.open(ROOT / ("Textures/CdmRing%d_%d.tga" % (n, i))).convert("RGBA"))
font = TTFont(ROOT / "Fonts/Marcellus-Regular.ttf")
cut = subset.Subsetter(subset.Options())
cut.populate(unicodes=[*range(32, 127), 0xBB, 0x2013, 0x2019, *range(0xC0, 0x180)])
cut.subset(font)
buf = io.BytesIO()
font.save(buf)
face = "@font-face{font-family:MarcellusHere;src:url(data:font/ttf;base64,%s)}" % base64.b64encode(buf.getvalue()).decode()
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / "cooldowns-three-ways-mock.src.html").read_text(encoding="utf-8")
# The addon's own translations of the words the page uses; one it hasn't stays English, as in the game.
words = set(re.findall(r'"(?=([^"\\\n]+)")', src)) | set(re.findall(r">([^<>{}$`]+)</", src))
words = {w.replace("&amp;", "&") for w in words}
langs = {}
for file in sorted((ROOT / "Locales").glob("????.lua")):
    found = dict(re.findall(r'^L\["((?:[^"\\]|\\.)+)"\] = "((?:[^"\\]|\\.)*)"', file.read_text(encoding="utf-8"), re.M))
    langs[file.stem] = {w: found[w] for w in sorted(words) if w in found}
for mark, text in (("/*FONTS*/", face), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps({"img": img, "langs": langs}, ensure_ascii=False))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/cooldowns-three-ways-mock.html"
out.parent.mkdir(exist_ok=True)
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
