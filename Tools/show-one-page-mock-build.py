"""Builds Tools/style-lab/out/show-one-page-mock.html (git-ignored: it holds the game's art): the Interface pages' Show and
Show Advanced tabs as one list, every page that has them. The window's CSS is taken
from names-one-page-mock.src.html, the minimap from the built minimap mock (minimap-one-page-mock-build.py first), the places behind the picture from UI/CardKit.lua's PREVIEW_SCENES.
python -I Tools/show-one-page-mock-build.py"""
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
    if data[8] == 1 and data[9] in (1, 8):  # (palette with its see-through apart: Pillow leaves that out)
        w, h = struct.unpack("<II", data[12:20])
        start, pal, n = struct.unpack("<I", data[20:24])[0], data[148:1172], w * h
        clear = data[start + n:]
        out = bytearray()
        for i in range(n):
            c = data[start + i] * 4
            out += bytes((pal[c + 2], pal[c + 1], pal[c], clear[i] if data[9] == 8 else 255 * (clear[i // 8] >> i % 8 & 1)))
        return Image.frombytes("RGBA", (w, h), bytes(out))
    return Image.open(ART / (name + ".blp")).convert("RGBA")


def uri(im, kind="PNG"):
    buf = io.BytesIO()
    if kind == "JPEG":
        im.convert("RGB").save(buf, "JPEG", quality=82)
    else:
        im.save(buf, "PNG", optimize=True)
    return "data:image/%s;base64,%s" % (kind.lower(), base64.b64encode(buf.getvalue()).decode())


sheet = blp("HUD/UIUnitFrame2x")
PIECES = {"artPlayer": (0, 85, 198, 71), "artTarget": (0, 225, 194, 68), "artSmall": (557.5, 156.5, 120, 49),
          "health": (445, 207, 124, 21), "mana": (194, 285, 123, 9), "strip": (444, 231, 133, 15), "circle": (194, 295, 28, 28)}
img = {k: uri(sheet.crop(tuple(int(2 * v) for v in (x, y, x + w, y + h)))) for k, (x, y, w, h) in PIECES.items()}
target = sheet.crop((0, 450, 388, 586))
target.paste((0, 0, 0, 0), (382, 0, 388, 136))  # (the next piece on the sheet)
img["artTarget"] = uri(target)
for unit, face in {"PLAYER": "TemporaryPortrait-Male-Orc", "TARGET": "TemporaryPortrait-Monster", "FOCUS": "TemporaryPortrait-Female-Human",
                   "PET": "TEMPORARYPORTRAIT-PET", "PARTY": "TemporaryPortrait-Male-Human", "FOE1": "TemporaryPortrait-Male-Orc",
                   "FOE2": "TemporaryPortrait-Male-KulTiran", "NEUT": "TemporaryPortrait-Male-Goblin", "ELF": "TemporaryPortrait-Female-NightElf",
                   "DWARF": "TemporaryPortrait-Male-Dwarf"}.items():
    img["face" + unit] = uri(blp("CharacterFrame/" + face).resize((96, 96), Image.LANCZOS))
cast = blp("CastingBar/UICastingBar2x")
for name, (x, y, w, h) in {"fillcast": (0, 360, 420, 24), "castFrame": (423, 3, 424, 25), "castBack": (3, 187, 418, 28)}.items():
    img[name] = uri(cast.crop((x, y, x + w, y + h)))
ICONS = ["Ability_Warrior_Charge", "Ability_Warrior_Sunder", "Ability_ThunderClap", "Ability_Warrior_BattleShout", "Spell_Nature_Lightning",
         "Spell_Fire_FlameBolt", "Spell_Holy_PowerWordShield", "Spell_Nature_HealingTouch", "Ability_Rogue_Sprint", "INV_Misc_Bandage_08",
         "INV_Potion_54", "Ability_Mount_RidingHorse"]
img["icons"] = []
for icon in ICONS:
    try:
        img["icons"].append(uri(blp("Icons/" + icon).resize((40, 40), Image.LANCZOS)))
    except FileNotFoundError:
        print("no icon", icon)
for name, file in {"pvp": "TargetingFrame/UI-PVP-Horde", "marker": "TargetingFrame/UI-RaidTargetingIcon_8", "leader": "GroupFrame/UI-Group-LeaderIcon"}.items():
    im = blp(file)
    img[name] = uri(im.crop(im.getbbox()).resize((40, 40), Image.LANCZOS))
classes = blp("TargetingFrame/UI-Classes-Circles")
img["class1"], img["class2"] = uri(classes.crop((0, 0, 64, 64)).resize((32, 32), Image.LANCZOS)), uri(classes.crop((0, 128, 64, 192)).resize((32, 32), Image.LANCZOS))
img["tank"] = uri(blp("LFGFrame/UI-LFG-ICON-PORTRAITROLES").crop((0, 22, 19, 41)).resize((32, 32), Image.LANCZOS))
img["elite"] = uri(blp("TargetingFrame/Nameplates").crop((3, 3, 78, 78)).resize((40, 40), Image.LANCZOS))
kit = (ROOT / "UI/CardKit.lua").read_text(encoding="utf-8")
SHAPE = 611 / 178
for key, name in {"world": "forest", "city": "monastery", "instance": "dungeon", "fight": "arathi"}.items():
    file, l, r, t, b = re.search(name + r' = \{ "([^"]+)", ([\d.]+), ([\d.]+), ([\d.]+), ([\d.]+) \}', kit).groups()
    im = blp("Glues/LoadingScreens/" + file.replace("\\\\", "/"))
    l, r, t, b = float(l), float(r), float(t), float(b)
    tall = (r - l) * 16 / 9 / SHAPE  # (as ns.PreviewScene cuts it: never stretched)
    top = max(t, min(b - tall, t + (b - t) * .55 - tall / 2))
    im = im.crop((int(l * im.width), int(top * im.height), int(r * im.width), int((top + tall) * im.height)))
    img["at" + key] = uri(im.resize((917, 267), Image.LANCZOS), "JPEG")
built = (TOOLS / "style-lab/out/minimap-one-page-mock.html").read_text(encoding="utf-8")
mini = json.JSONDecoder().raw_decode(built[built.index('{"img"'):])[0]["img"]
for name, key in {"Map": "map", "Ring": "ring", "Dial": "dial", "Tracking": "tracking", "Calendar": "calendar", "Zone": "zone"}.items():
    img["mini" + name] = mini[key]
micro = blp("HUD/UIMicroMenu2x")
for i, (x, y) in enumerate([(0, 180), (66, 12), (132, 12), (198, 180), (462, 96), (594, 180)]):
    img["micro%d" % i] = uri(micro.crop((x, y, x + 66, y + 68)).resize((33, 34), Image.LANCZOS))
img["digit3"] = uri(blp("Timer/BigTimerNumbers").crop((768, 0, 1024, 170)).resize((128, 85), Image.LANCZOS))
img["trackHead"] = uri(blp("QuestFrame/QuestTracker2x").crop((16, 248, 570, 316)))
gear = blp("Durability/UI-Durability-Icons")
img["gearHead"], img["gearChest"], img["gearFeet"] = uri(gear.crop((2, 0, 18, 18))), uri(gear.crop((62, 0, 88, 18))), uri(gear.crop((92, 20, 124, 48)))
img["cursors"] = {n: uri(blp("Cursor/" + n).resize((32, 32), Image.LANCZOS)) for n in (
    "Point", "UnableItem", "Attack", "Buy", "Cast", "Crosshairs", "GatherHerbs", "Inspect", "Interact", "LootAll", "Mail", "Mine", "Pickup", "Speak")}
img["groups"] = {k: uri(blp("Icons/" + f).resize((40, 40), Image.LANCZOS)) for k, f in {
    "bars": "INV_Sword_04", "side": "Ability_Warrior_DefensiveStance", "bars68": "Ability_DualWield", "player": "INV_Misc_Head_Human_01",
    "prd": "Spell_Nature_Rejuvenation", "target": "Ability_Hunter_SniperShot", "raid": "Spell_Holy_PrayerOfFortitude",
    "party": "Spell_Holy_PrayerOfHealing02", "manager": "Ability_Warrior_RallyingCry", "minimap": "INV_Misc_Map_01",
    "buffs": "Spell_Holy_WordFortitude", "quests": "INV_Misc_Note_01", "pad": "INV_Gizmo_01", "chat": "INV_Scroll_03",
    "cooldowns": "INV_Misc_PocketWatch_01", "new": "INV_Misc_QuestionMark", "gear": "INV_Misc_Gear_01", "gem": "INV_Misc_Gem_Emerald_01"}.items()}
img["quill"] = uri(Image.open(ROOT / "Textures/Quill.tga").convert("RGBA"))

font = TTFont(ROOT / "Fonts/Marcellus-Regular.ttf")
cut = subset.Subsetter(subset.Options())
cut.populate(unicodes=[*range(32, 127), 0xB7, 0xBB, 0x2013, 0x2019, *range(0xC0, 0x180)])
cut.subset(font)
buf = io.BytesIO()
font.save(buf)
face = "@font-face{font-family:MarcellusHere;src:url(data:font/ttf;base64,%s)}" % base64.b64encode(buf.getvalue()).decode()
names = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", names, re.S).group(1)
src = (TOOLS / "show-one-page-mock.src.html").read_text(encoding="utf-8")
# The addon's own translations of the words the page uses; one it hasn't stays English, as in the game.
words = set(re.findall(r'"((?:[^"\\\n]|\\.)+)"', src)) | set(re.findall(r">([^<>{}$`]+)</", src))
langs = {}
OBJECTIVE = {"deDE": "Zielverfolgung", "esES": "Seguimiento de objetivos", "frFR": "Suivi d'objectifs", "itIT": "Tracciamento obiettivi", "koKR": "목표 추적기",
             "ptBR": "Rastreador de objetivos", "ruRU": "Трекер целей", "zhCN": "目标追踪器", "zhTW": "目標追蹤器"}
for file in sorted((ROOT / "Locales").glob("????.lua")):
    found = dict(re.findall(r'^L\["((?:[^"\\]|\\.)+)"\] = "((?:[^"\\]|\\.)*)"', file.read_text(encoding="utf-8"), re.M))
    # (Objective tracker, the game's own name, 2026-12-26: Quest tracker in the addon till it's renamed there. Its name from the
    # EnhanceQoL line, the longer texts still with today's words: their widths.)
    for w in words:
        old = w.replace("Objective Tracker", "Quest Tracker").replace("Objective tracker", "Quest tracker").replace("objective tracker", "quest tracker")
        if old != w and old in found:
            found[w] = OBJECTIVE[file.stem] if w.lower() == "objective tracker" else found[old]
    langs[file.stem] = {w: found[w] for w in sorted(words) if w in found}
for mark, text in (("/*FONTS*/", face), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps({"img": img, "langs": langs}, ensure_ascii=False))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/show-one-page-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
