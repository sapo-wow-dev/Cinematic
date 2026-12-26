"""Builds Tools/style-lab/out/overview-one-page-mock.html (git-ignored: it holds the game's icons, read from the
Forever art export) from Tools/overview-one-page-mock.src.html.
python -I Tools/overview-one-page-mock-build.py"""
import base64, io, json, pathlib, struct
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")
ICONS = {
    "units": "INV_Misc_Head_Human_01", "party": "INV_Misc_GroupNeedMore", "bars": "Ability_DualWield", "pad": "INV_Gizmo_01",
    "buffs": "Spell_Holy_WordFortitude", "cdm": "Spell_Nature_TimeStop", "swing": "INV_Sword_04", "ctext": "Ability_Warrior_Riposte",
    "plates": "Ability_Hunter_SniperShot", "names": "INV_Misc_Note_02", "chat": "INV_Scroll_03", "map": "INV_Misc_Map_01",
    "timers": "INV_Misc_PocketWatch_01", "bag": "INV_Misc_Bag_07", "gear": "INV_Misc_Gear_01", "shoulder": "INV_Shoulder_02",
    "auto": "Spell_Holy_MindVision", "quick": "Ability_Whirlwind", "controls": "INV_Misc_Gear_08", "tint": "INV_Misc_Gem_Variety_02",
    "letter": "Spell_Shadow_ShadesOfDarkness", "weather": "Spell_Frost_IceStorm", "fx": "Spell_Shadow_DetectInvisibility",
    "gfx": "INV_Misc_Gem_Pearl_04", "audio": "INV_Misc_Drum_01", "heal": "Spell_Holy_FlashHeal", "damage": "Ability_Warrior_Rampage",
    "vitals": "Spell_Shadow_LifeDrain02", "range": "INV_Misc_Spyglass_03", "quest": "INV_Misc_Head_Dragon_01", "roll": "INV_Misc_Dice_01",
    "death": "INV_Misc_Bone_HumanSkull_01", "tele": "Spell_Arcane_TeleportStormWind", "emote": "Spell_Holy_PrayerOfFortitude",
    "card": "INV_Misc_Book_09", "craft": "Trade_Alchemy"}
files = {p.stem.lower(): p for d in ("ICONS", "Icons") if (ART / d).is_dir() for p in (ART / d).glob("*.blp")}
found = {k: files.get(v.lower()) for k, v in ICONS.items()}
found["prd"], found["quests"] = TOOLS.parent / "Textures/PersonalResources.tga", TOOLS.parent / "Textures/QuestTracker.tga"
found["mouse"] = next(ART.glob("[Cc][Uu][Rr][Ss][Oo][Rr]/[Pp]oint.blp"), None)


def load(path):
    data = path.read_bytes()
    if path.suffix.lower() == ".blp" and data[8] == 1 and data[9] == 1:  # (a palette with 1-bit alpha: Pillow drops it)
        w, h = struct.unpack("<II", data[12:20])
        at, pal = struct.unpack("<I", data[20:24])[0], data[148:1172]
        bits = data[at + w * h:]
        px = b"".join(bytes((pal[i * 4 + 2], pal[i * 4 + 1], pal[i * 4], 255 * (bits[n // 8] >> n % 8 & 1)))
                      for n, i in enumerate(data[at:at + w * h]))
        return Image.frombytes("RGBA", (w, h), px)
    return Image.open(path).convert("RGBA")


out, missing = {}, []
for key, path in found.items():
    if not path or not path.is_file():
        missing.append(key)
        continue
    im = load(path).resize((44, 44), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    out[key] = "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
src = (TOOLS / "overview-one-page-mock.src.html").read_text(encoding="utf-8")
assert "/*ICONS*/{}" in src
to = TOOLS / "style-lab" / "out" / "overview-one-page-mock.html"
to.write_text(src.replace("/*ICONS*/{}", json.dumps(out)), encoding="utf-8")
print(to, len(out), "icons, missing:", missing)
