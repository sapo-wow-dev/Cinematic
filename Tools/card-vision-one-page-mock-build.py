"""Builds Tools/style-lab/out/card-vision-one-page-mock.html (git-ignored: it holds the game's art): the Card Vision page as
one column, as Craft and Emote Vision. The window's CSS is emote-vision-menu-mock.src.html's, the places behind the
picture UI/CardKit.lua's PREVIEW_SCENES, the looks and what each card starts from Visions/Cards.lua's.
python -I Tools/card-vision-one-page-mock-build.py"""
import base64, io, json, pathlib, re, struct
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
ART = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/Glues/LoadingScreens")


def blp(path):
    data = path.read_bytes()
    if data[8] == 3:  # (plain BGRA: Pillow can't read these)
        w, h = struct.unpack("<II", data[12:20])
        at = struct.unpack("<I", data[20:24])[0]
        return Image.frombytes("RGBA", (w, h), data[at:at + w * h * 4], "raw", "BGRA")
    return Image.open(path).convert("RGBA")


kit = (ROOT / "UI/CardKit.lua").read_text(encoding="utf-8")
SHAPE = 560 / 220
scenes = {}
for name in ("arathi", "dungeon", "forest", "monastery", "winter", "lordaeron"):
    file, *box = re.search(r"\b" + name + r' = \{ "([^"]+)", ([\d.]+), ([\d.]+), ([\d.]+), ([\d.]+) \}', kit).groups()
    left, right, top, bottom = map(float, box)
    im = blp(ART / (file.replace("\\\\", "/") + ".blp"))
    own = (right - left) / (bottom - top) * 16 / 9  # (as ns.PreviewScene cuts it: never stretched, never past the painting)
    if SHAPE < own:
        wide = (right - left) * SHAPE / own
        left, right = (left + right - wide) / 2, (left + right + wide) / 2
    tall = (right - left) * 16 / 9 / SHAPE
    top = (top + bottom - tall) / 2
    im = im.crop((int(left * im.width), int(top * im.height), int(right * im.width), int((top + tall) * im.height)))
    buf = io.BytesIO()
    im.resize((1120, 440), Image.LANCZOS).convert("RGB").save(buf, "JPEG", quality=80)
    scenes[name] = "data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode()

lua = (ROOT / "Visions/Cards.lua").read_text(encoding="utf-8")


def value(text):
    text = text.strip()
    return text.strip('"') if text.startswith('"') else {"true": True, "false": False}.get(text) if text in ("true", "false") else float(text)


def pairs(text):
    return {k: value(v) for k, v in re.findall(r'(\w+) = ("[^"]*"|[-\w.]+)', text)}


part = lua[lua.index("local STYLES = {"):lua.index("ns.CARD_STYLES = STYLES")]
looks = {i: {"name": n, "look": pairs(body)} for i, n, body in re.findall(r'\{ id = "(\w+)", name = "([^"]+)", look = \{(.*?)\} \}', part, re.S)}
bases = pairs(lua[lua.index("local BASES = {"):lua.index("-- (What each started from before")])
bases = {k: v for k, v in bases.items() if isinstance(v, str)}
part = lua[lua.index("local FIELDS = {"):lua.index("ns.CARD_FIELDS = FIELDS")]
base = {k: value(v) for k, v in re.findall(r'\{ "(\w+)", \{[^}]*\}, ("[^"]*"|[-\w.]+) \}', part)}
part = lua[lua.index("local EVENTS = {"):lua.index("ns.CARD_EVENTS = EVENTS")]
events = {i: {"name": n} for i, n in re.findall(r'\{ id = "(\w+)", name = "([^"]+)"', part)}
for chunk in re.split(r'(?=\{ id = ")', part)[1:]:
    each = events[re.match(r'\{ id = "(\w+)"', chunk)[1]]
    for key in ("parent", "needs", "inFight"):
        found = re.search(key + r' = "(\w+)"', chunk)
        if found:
            each[key] = found[1]
part = lua[lua.index("ns.CARD_GROUPS = {"):lua.index("-- The events in the tab's order")]
groups = [[n, re.findall(r'"(\w+)"', ids)] for n, ids in re.findall(r'\{ name = "([^"]+)",(.*?)\}', part, re.S)]
assert set(bases.values()) - {"follow"} <= set(looks)
missing = set(events) - {i for _, ids in groups for i in ids}
assert not missing and set(events) <= set(bases), (missing, set(events) - set(bases))

emote = (TOOLS / "emote-vision-menu-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>\n/\*FONT\*/\n(.*?)</style>", emote, re.S)[1]
font = base64.b64encode((ROOT / "Fonts/Marcellus-Regular.ttf").read_bytes()).decode()
src = (TOOLS / "card-vision-one-page-mock.src.html").read_text(encoding="utf-8")
data = {"scenes": scenes, "looks": looks, "bases": bases, "base": base, "events": events, "groups": groups}
for mark, text in (("/*WINDOW*/", "@font-face{font-family:Marcellus;src:url(data:font/ttf;base64,%s)}\n%s" % (font, css)),
                   ("/*DATA*/null", json.dumps(data, separators=(",", ":")).replace("</", "<\\/"))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/card-vision-one-page-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB;", len(events), "cards,", len(looks), "looks")
