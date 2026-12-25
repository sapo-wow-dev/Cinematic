"""Builds Tools/style-lab/out/names-one-page-mock.html (git-ignored: it holds game icons): the Name Style page as one page, the way Nameplate Style is (PlatePage.lua).
The brackets default is read from the addon, the fonts are ours, cut to the letters the page uses.
python -I Tools/names-one-page-mock-build.py"""
import base64, io, json, pathlib, re, struct
from PIL import Image
from fontTools import subset
from fontTools.ttLib import TTFont
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
core = "\n".join(p.read_text(encoding="utf-8") for p in (ROOT / "Core.lua", ROOT / "Plates/PlateGuild.lua"))
def default(key):
    return re.search(r"DEFAULTS\.%s = (\w+)" % key, core).group(1) == "true"
brackets = "never" if not default("nameServiceBrackets") else "always" if default("nameServiceBracketsWithName") else "alone"
# The icons PlateGuild's SERVICE_ICONS gives each title, from the game's art export (never copied into the repo).
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")
def icon(name, crop=None):
    im = Image.open(ART / (name + ".blp")).convert("RGBA")
    if name.startswith("Cursor/"):  # (a palette picture: Pillow drops its alpha, kept after the pixels)
        data = (ART / (name + ".blp")).read_bytes()
        start = struct.unpack("<I", data[20:24])[0] + im.width * im.height
        im.putalpha(Image.frombytes("L", im.size, data[start:start + im.width * im.height]))
    buf = io.BytesIO()
    (im.crop(crop) if crop else im).save(buf, "PNG")
    return "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
icons = {"Service" + kind: icon("Minimap/Tracking/" + file) for kind, file in (("Repair", "Repair"), ("Trainer", "Class"),
         ("Flight", "FlightMaster"), ("Inn", "Innkeeper"), ("Bank", "Banker"), ("Stable", "StableMaster"))}
icons.update(ServiceVendor=icon("Cursor/Buy"), ServiceProfession=icon("Icons/Trade_Fishing", (5, 5, 59, 59)))
icons["ServiceOther"] = icons["ServiceVendor"]  # (its sample, General Supplies, is a shop's title)
faces = []
for family, file in {"MarcellusHere": "Marcellus-Regular", "Almendra": "Almendra-Bold", "Barlow": "BarlowCondensed-Medium",
                     "Outfit": "Outfit-Medium", "Philosopher": "Philosopher-Regular", "Rajdhani": "Rajdhani-SemiBold"}.items():
    font = TTFont(ROOT / "Fonts" / (file + ".ttf"))
    cut = subset.Subsetter(subset.Options())
    cut.populate(unicodes=[*range(32, 127), 0xBB, 0x2013, 0x2019])
    cut.subset(font)
    buf = io.BytesIO()
    font.save(buf)
    faces.append("@font-face{font-family:%s;src:url(data:font/ttf;base64,%s)}" % (family, base64.b64encode(buf.getvalue()).decode()))
src = (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONTS*/", "\n".join(faces)), ("/*DATA*/{}", json.dumps({"brackets": brackets, "icons": icons}))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/names-one-page-mock.html"
out.parent.mkdir(exist_ok=True)
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB", brackets)
