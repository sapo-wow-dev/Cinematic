"""Builds Tools/style-lab/out/heal-vision-menu-mock.html (git-ignored: it holds the game's art, read from the Forever
art export): the Heal Vision page as one simple page, in Craft Vision's style.
python -I Tools/heal-vision-menu-mock-build.py"""
import base64, io, json, pathlib, struct
from PIL import Image, ImageChops
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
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


roles = blp("LFGFrame/UI-LFG-ICON-PORTRAITROLES")
marks = blp("RaidFrame/Raid-FrameHighlights")  # (the game's own outlines for a raid frame: aggro, then target)
icon = lambda name: blp("ICONS/" + name).crop((5, 5, 59, 59))
art = {
    "fill": uri(blp("RaidFrame/RaidFrameHpFill")),
    "tank": uri(roles.crop((0, 22, 19, 41))), "healer": uri(roles.crop((20, 1, 39, 20))), "dps": uri(roles.crop((20, 22, 39, 41))),
    "pet": uri(icon("Ability_Hunter_BeastCall")), "group": uri(icon("INV_Misc_GroupNeedMore")), "others": uri(icon("INV_Misc_GroupLooking")),
    "crit": uri(ImageChops.multiply(marks.crop((1, 1, 71, 35)), Image.new("RGBA", (70, 34), (255, 60, 45, 255)))), "target": uri(marks.crop((1, 37, 71, 71))),
    "ready": uri(blp("RaidFrame/ReadyCheck-Ready")), "debuff": uri(blp("RaidFrame/Raid-Icon-DebuffMagic")),
}
# (The game's own font can't be carried here: shown in Marcellus, which the addon ships.)
font = TTFont(TOOLS.parent / "Fonts" / "Marcellus-Regular.ttf")
cut = subset.Subsetter(subset.Options())
cut.populate(unicodes=[*range(32, 127), 0x2013, 0x2019, 0x203A, 0x2039, 0x2212])
cut.subset(font)
buf = io.BytesIO()
font.save(buf)
face = "@font-face{font-family:Game;src:url(data:font/ttf;base64,%s)}" % base64.b64encode(buf.getvalue()).decode()
src = (TOOLS / "heal-vision-menu-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONT*/", face), ("/*ART*/{}", json.dumps(art))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab" / "out" / "heal-vision-menu-mock.html"
out.parent.mkdir(exist_ok=True)
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
