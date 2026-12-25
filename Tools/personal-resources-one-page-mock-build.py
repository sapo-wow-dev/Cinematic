"""Builds Tools/style-lab/out/personal-resources-one-page-mock.html (git-ignored: it holds the game's art): Personal
Resources > Style as one page, the way Unit Frames' mock is. The window's CSS is names-one-page-mock.src.html's; the bars
and combo points are cut from the game's own sheets, at the places Blizzard_PersonalResourceDisplay.xml gives them.
python -I Tools/personal-resources-one-page-mock-build.py [another mock's name: fades-to-row-mock]"""
import base64, io, json, pathlib, re, struct, sys
from PIL import Image
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")
NAME = sys.argv[1] if len(sys.argv) > 1 else "personal-resources-one-page-mock"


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


bars, combo = blp("HUD/UICooldownManager2x"), blp("HUD/UIRogueComboPoints2x")
frames, cast = blp("HUD/UIUnitFrame2x"), blp("CastingBar/UICastingBar2x")
# (Our mana bar's own fill is the player frame's mana art: PersonalMana.lua's ManaAtlas.)
img = {"manaArt": uri(frames.crop((388, 570, 634, 588))), "gameBar": uri(bars.crop((174, 40, 424, 60))), "gameBack": uri(bars.crop((174, 0, 434, 36))),
       "comboOn": uri(combo.crop((590, 0, 634, 42))), "comboOff": uri(combo.crop((590, 126, 634, 168))),
       "comboRed": uri(combo.crop((592, 196, 622, 228)))}
# WoW Forever draws the outline and the rings in a warmer metal than the exported sheet (a game shot of 2026-12-23,
# 061053): the sheet's gray taken to the color measured there.
def warm(im, by):
    r, g, b, a = im.split()
    return Image.merge("RGBA", [c.point(lambda v, m=m: min(255, int(v * m))) for c, m in zip((r, g, b), by)] + [a])


img["gameBackForever"] = uri(warm(bars.crop((174, 0, 434, 36)), (1.43, 1.23, 1.13)))
druid = blp("HUD/UIDruidComboPoints2x")
img["druidRingForever"] = uri(warm(druid.crop((417, 171, 461, 215)), (0.92, 0.77, 0.6)))
img["druidRing"], img["druidRed"] = uri(druid.crop((417, 171, 461, 215))), uri(druid.crop((462, 194, 494, 226)))
# Holy power, three of five: the holder with the lit runes laid on its dark ones (each middle on that one's middle).
holy = blp("HUD/UIPaladinHolyPower2x")
holder = holy.crop((16, 891, 289, 948))
for lit, dark in (((948, 426, 984, 464), (36, 8, 60, 52)), ((948, 602, 988, 638), (84, 8, 108, 52)), ((646, 828, 682, 864), (134, 8, 158, 52))):
    rune = holy.crop(lit)
    core = rune.getchannel("A").point(lambda v: 255 if v > 200 else 0).getbbox()
    part = holder.crop(dark)
    black = Image.eval(part.convert("L"), lambda v: 255 if v < 14 else 0).getbbox()
    at = [dark[i] + (black[i] + black[i + 2]) // 2 - (core[i] + core[i + 2]) // 2 for i in (0, 1)]
    holder.alpha_composite(rune, tuple(at))
img["holy"] = uri(holder)
for key, y in (("comboOn", 0), ("comboOff", 126)):
    img[key + "Forever"] = uri(warm(combo.crop((590, y, 634, y + 42)), (0.92, 0.77, 0.6)))
grey, castGrey = uri(frames.crop((1144, 414, 1392, 456))), uri(cast.crop((0, 239, 420, 263)))
# Every bar texture the lists have (StylePages.lua's TEXTURES); the game's atlases drawn with their gray twins.
textures = [["", "Default"], ["game", "The game's"]]
block = re.search(r"\nlocal TEXTURES = \{(.*?)\n\}", (ROOT / "Style/StylePages.lua").read_text(encoding="utf-8"), re.S).group(1)
for key, name, path, rest in re.findall(r'\{ "(\w+)", "([^"]+)", (?:OURS \.\. )?"([^"]+)"([^\n]*)', block):
    textures.append([key, name])
    if key == "flat":
        continue
    twin = re.search(r'twin = OURS \.\. "(\w+)"', rest)
    if key == "platemodern":
        img["bar" + key] = img["gameBar"]
    elif "atlas" in rest:
        img["bar" + key] = castGrey if key in ("castbar", "channelbar") else grey
    elif "\\" in path:
        img["bar" + key] = uri(blp(path.replace("\\\\", "/").replace("Interface/", "")))
    else:
        img["bar" + key] = uri(Image.open(ROOT / ("Textures/Bars/%s.tga" % path)).convert("RGBA"))
        if twin:  # (full color on health, its gray twin on the others: ns.SetBarTexture)
            img["twin" + key] = uri(Image.open(ROOT / ("Textures/Bars/%s.tga" % twin.group(1))).convert("RGBA"))
font = TTFont(ROOT / "Fonts" / (re.search(r'\{ "marcellus", "[^"]+", "([^"]+)" \}',
                                         (ROOT / "Style/StyleFonts.lua").read_text(encoding="utf-8")).group(1) + ".ttf"))
cut = subset.Subsetter(subset.Options())
cut.populate(unicodes=[*range(32, 127), 0xBB, 0x2013, 0x2019, *range(0xC0, 0x180)])
cut.subset(font)
buf = io.BytesIO()
font.save(buf)
face = "@font-face{font-family:MarcellusHere;src:url(data:font/ttf;base64,%s)}" % base64.b64encode(buf.getvalue()).decode()
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / (NAME + ".src.html")).read_text(encoding="utf-8")
# The addon's own translations of the words the page uses. One it hasn't: a draft here, to see how long it gets.
DRAFT = {"deDE": {"Mana bar": "Manaleiste", "Health gradient": "Gesundheitsverlauf", "Health fades to": "Gesundheit blendet zu"},
         "frFR": {"Mana bar": "Barre de mana", "Health gradient": "Dégradé de la vie", "Health fades to": "La vie se fond vers"},
         "ruRU": {"Mana bar": "Полоса маны", "Health gradient": "Градиент здоровья", "Health fades to": "Здоровье переходит в"}}
words = set(re.findall(r'"((?:[^"\\\n]|\\.)+)"', src)) | set(re.findall(r">([^<>{}$`]+)</", src)) | {n for _, n in textures}
langs = {}
for file in sorted((ROOT / "Locales").glob("????.lua")):
    found = dict(re.findall(r'^L\["((?:[^"\\]|\\.)+)"\] = "((?:[^"\\]|\\.)*)"', file.read_text(encoding="utf-8"), re.M))
    langs[file.stem] = {**DRAFT.get(file.stem, {}), **{w: found[w] for w in sorted(words) if w in found}}
data = json.dumps({"img": img, "tex": textures, "langs": langs}, ensure_ascii=False)
for mark, text in (("/*FONTS*/", face), ("/*WINDOW*/", css), ("/*DATA*/{}", data)):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out" / (NAME + ".html")
out.parent.mkdir(exist_ok=True)
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
