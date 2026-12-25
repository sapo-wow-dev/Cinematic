"""Builds Tools/style-lab/out/emote-vision-menu-mock.html (git-ignored: it holds the game's art, read from the Forever
art export): the Emote Vision page as one simple page. The cards are the addon's own: emote-vision-menu-mock-dump.lua
runs Visions/EmoteVision.lua offline, and the Emote Vision lab's painter draws what it laid out.
python -I Tools/emote-vision-menu-mock-build.py"""
import base64, io, json, pathlib, re, struct, subprocess, sys
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT, OUT = TOOLS.parent, TOOLS / "style-lab" / "out"
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt")


def blp(path):
    data = path.read_bytes()
    if data[8] == 3:  # (plain BGRA: Pillow can't read these)
        w, h = struct.unpack("<II", data[12:20])
        at = struct.unpack("<I", data[20:24])[0]
        return Image.frombytes("RGBA", (w, h), data[at:at + w * h * 4], "raw", "BGRA")
    return Image.open(path).convert("RGBA")


def art(name):  # (an Interface\\... path: ours, else the game's, else None)
    mine = re.match(r"(?i)interface\\addons\\[^\\]+\\(.+)$", name)
    base = ROOT / mine[1].replace("\\", "/") if mine else ART / name.replace("\\", "/")
    for ext in ("", ".tga", ".blp", ".BLP", ".png"):
        path = base.with_name(base.name + ext)
        if path.is_file():
            return blp(path) if path.suffix.lower() == ".blp" else Image.open(path).convert("RGBA")
    return None


def uri(im):
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()


dump = OUT / "emote-vision-menu-mock.json"
run = subprocess.run([sys.executable, "-I", "Tools/offline/run.py", "Tools/emote-vision-menu-mock-dump.lua", "forever",
                      dump.as_posix()], cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
print(run.stdout.strip())
if run.returncode:
    sys.exit(run.stderr)
looks = json.loads(dump.read_text(encoding="utf-8"))["looks"]
cards, names, missing = {}, set(), []
for look in looks:
    cards[look["id"]] = {"name": look["name"], "cases": {c["id"]: {k: c.get(k) for k in ("w", "h", "items", "buttons", "close")}
                                                        for c in look["cases"]}}
    for case in look["cases"]:
        for item in case["items"]:
            names.update(v for v in (item.get(k) for k in ("file", "atlas", "mask", "edge", "bg")) if isinstance(v, str))
assets = {}
for name in sorted(names):
    im = art(name)
    if im is None:
        missing.append(name)
    else:
        assets[name] = uri(im)
cast = art("Interface\\CastingBar\\UICastingBar")
for name, box in {"background": (216, 1, 428, 15), "frame": (2, 33, 214, 47), "pip": (1, 154, 7, 176)}.items():
    assets["ui-castingbar-" + name] = uri(cast.crop(box))
    missing.remove("ui-castingbar-" + name)
classes = blp(ART / "Interface/Glues/CharacterCreate/UI-CharacterCreate-Classes.blp")
for i, name in enumerate(("WARRIOR", "MAGE", "ROGUE", "DRUID", "HUNTER", "SHAMAN", "PRIEST", "WARLOCK", "PALADIN")):
    x, y = i % 4 * 64, i // 4 * 64
    assets["face:" + name] = uri(classes.crop((x + 5, y + 5, x + 59, y + 59)))
for key, icon in {"Buff": "Spell_Holy_WordFortitude", "Dungeon": "INV_Misc_Key_03", "Joined": "INV_Misc_GroupNeedMore", "Boss": "INV_Misc_Bone_HumanSkull_01",
                  "YouLevel": "Spell_Holy_SurgeOfLight", "Campfire": "Spell_Fire_Fire"}.items():
    assets["face:" + key] = uri(art("Interface\\Icons\\" + icon).crop((5, 5, 59, 59)))
assets["red"] = uri(art("Interface\\Buttons\\UI-Panel-Button-Up").crop((0, 0, 80, 22)))
assets["close"] = uri(art("Interface\\Buttons\\UI-Panel-MinimizeButton-Up").crop((6, 7, 25, 25)))

# The emotes, with what each does, from Visions/EmoteVision.lua's own lists.
lua = (ROOT / "Visions" / "EmoteVision.lua").read_text(encoding="utf-8")


def tokens(start):  # (the words of the 'for token in ("..." .. "...")' list after start)
    part = lua[lua.index(start):]
    return " ".join(re.findall(r'"([^"]*)"', part[part.index('("'):part.index(":gmatch")])).split()


moves = tokens("local EMOTE_MOVES, EMOTE_SOUND")
at = lua.index('for token in ("APOLOGIZE APPLAUD')
sound = " ".join(re.findall(r'"([^"]*)"', lua[at:lua.index(":gmatch", at)])).split()
body = tokens("local EMOTE_BODY")
common = re.findall(r'\{ "([A-Z]+)", "([^"]+)" \}', lua[lua.index("local EMOTES = {"):lua.index("local EMOTE_NAMES")])
label = dict(common)
chat = "AGREE AMAZE BLINK BOUNCE CALM CUDDLE DISAPPOINTED DROOL ENCOURAGE EYEBROW FIDGET FROWN GLARE GRIN HIGHFIVE HUG LISTEN LOVE NOD PAT POKE PRAISE PURR SMILE SMIRK SNICKER SNIFF SOOTHE STARE THREATEN TICKLE WELCOME WINK".split()
emotes = [[t, label.get(t) or t.capitalize(), ("b" if t in body else "g" if t in moves else "") + ("s" if t in sound else "")]
          for t in sorted(set(moves) | set(sound) | set(chat) | set(label))]
lab = (TOOLS / "style-lab" / "lab_template.html").read_text(encoding="utf-8")
paint = lab.split("const DATA = /*DATA*/null;", 1)[1].split("\nconst state = ", 1)[0]
# (The game's own two fonts can't be carried here: both shown in Marcellus, which the addon ships.)
font = base64.b64encode((ROOT / "Fonts" / "Marcellus-Regular.ttf").read_bytes()).decode()
src = (TOOLS / "emote-vision-menu-mock.src.html").read_text(encoding="utf-8")
data = {"assets": assets, "cards": cards, "emotes": emotes, "common": [t for t, _ in common]}
for mark, text in (("/*FONT*/", "".join("@font-face{font-family:%s;src:url(data:font/ttf;base64,%s)}" % (n, font) for n in ("Marcellus", "Metamorphous"))), ("/*PAINT*/", paint),
                   ("/*DATA*/null", json.dumps(data, separators=(",", ":")).replace("</", "<\\/"))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = OUT / "emote-vision-menu-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB; no art for:", ", ".join(missing) or "nothing")
