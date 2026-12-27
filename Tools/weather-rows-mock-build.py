"""Builds Tools/style-lab/out/weather-rows-mock.html (git-ignored: it holds the game's art): the Weather page as three
weathers, Rain, Snow and Sandstorm, and + More. The font comes from the built Interface mock (show-one-page-mock-build.py first).
python -I Tools/weather-rows-mock-build.py"""
import base64, io, json, pathlib, re, struct
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
GAME = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/Glues/LoadingScreens")
SCENES = {"Rain": ("LoadscreenThunderkingRaid", .285, .815), "Snow": ("Loadingscreen_ArathiBasinwinter", .305, .845),
          "Sandstorm": ("LoadScreenZulFarrak", .285, .775)}  # ns.PREVIEW_SCENES' cuts


def blp(path):  # (as preview-scenes-mock-build.py's)
    b = path.read_bytes()
    _, enc, alpha, kind, _, w, h = struct.unpack_from("<IBBBBII", b, 4)
    at, size = struct.unpack_from("<I", b, 20)[0], struct.unpack_from("<I", b, 84)[0]
    assert b[:4] == b"BLP2" and enc == 2, path
    return Image.frombytes("RGBA", (w, h), b[at:at + size], "bcn", 1 if alpha <= 1 else 3 if kind == 7 else 2).convert("RGB")


def url(im):
    buf = io.BytesIO()
    im.save(buf, "WEBP", quality=84)
    return "data:image/webp;base64," + base64.b64encode(buf.getvalue()).decode()


def scene(name, top, bottom):  # cut to 560 x 190 as ns.PreviewScene does
    im, left, right = blp(GAME / (name + ".blp")), .004, .996
    own, shape = (right - left) / (bottom - top) * 16 / 9, 560 / 190
    if shape < own:
        half = (right - left) * shape / own / 2
        left, right = .5 - half, .5 + half
    else:
        half, mid = (bottom - top) * own / shape / 2, (top + bottom) / 2
        top, bottom = mid - half, mid + half
    w, h = im.size
    return url(im.crop((round(left * w), round(top * h), round(right * w), round(bottom * h))).resize((1120, 380), Image.LANCZOS))


art = {key: scene(*how) for key, how in SCENES.items()}
for name in ("Frost", "RainDrops", "RainStreaks"):
    art[name] = url(Image.open(TOOLS.parent / "Textures" / (name + ".tga")).convert("RGBA"))
built = (TOOLS / "style-lab/out/show-one-page-mock.html").read_text(encoding="utf-8")
face = re.search(r"@font-face\{.*?\)\}", built, re.S).group(0)
css = re.search(r"<style>\n/\*FONTS\*/\n(.*?)</style>", (TOOLS / "names-one-page-mock.src.html").read_text(encoding="utf-8"), re.S).group(1)
src = (TOOLS / "weather-rows-mock.src.html").read_text(encoding="utf-8")
for mark, text in (("/*FONTS*/", face), ("/*WINDOW*/", css), ("/*DATA*/{}", json.dumps(art))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = TOOLS / "style-lab/out/weather-rows-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
