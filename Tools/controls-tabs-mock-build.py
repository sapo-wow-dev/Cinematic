"""Builds Tools/style-lab/out/controls-tabs-mock.html (git-ignored: it holds the game's art): the Controls page's Turning,
Sway, Mouse and Wheel tabs in the simple pages' look (UI/CardKit.lua). The window's CSS, the enemy and the NPC come from the
Quest Vision mock and you from shoulder-cam-backdrops.png: both in style-lab/out first.
Checks that every saved setting on today's four tabs has a place in the mock.
python -I Tools/controls-tabs-mock-build.py"""
import base64, collections, io, json, pathlib, re, struct
import numpy as np
from PIL import Image
TOOLS = pathlib.Path(__file__).resolve().parent
ROOT, OUT = TOOLS.parent, TOOLS / "style-lab" / "out"
GAME = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")

def url(im, kind="PNG", **how):
    buf = io.BytesIO()
    im.save(buf, kind, **how)
    return "data:image/%s;base64,%s" % (kind.lower(), base64.b64encode(buf.getvalue()).decode())

def scene():
    """The Shoulder Cam page's place (ns.PREVIEW_SCENES.highlands), its painting only, shown 16:9."""
    b = (GAME / "Glues/LoadingScreens/LoadScreenTwinPeaksBG.blp").read_bytes()
    _, enc, alpha, kind, _, w, h = struct.unpack_from("<IBBBBII", b, 4)
    at, size = struct.unpack_from("<I", b, 20)[0], struct.unpack_from("<I", b, 84)[0]
    im = Image.frombytes("RGBA", (w, h), b[at:at + size], "bcn", 1 if alpha <= 1 else 3 if kind == 7 else 2).convert("RGB")
    im = im.crop((int(w * .004), int(h * .285), int(w * .996), int(h * .815)))
    return im.resize((1800, int(1800 * 9 / 16 * .53 / .992 + .5)), Image.LANCZOS)

def you():
    """Your character, cut out of five shots of it over five places: what never changes is you."""
    b = np.asarray(Image.open(OUT / "shoulder-cam-backdrops.png").convert("RGB")).astype(float)
    shots = np.stack([b[top + 68:top + 185, 205:262] for top in (34, 339, 644, 949, 1254)])
    apart = (shots.max(0) - shots.min(0)).max(2)
    solid, best, seen = apart < 45, [], set()
    for start in zip(*np.nonzero(solid)):  # (the biggest piece: not the odd pixel of ground that matched)
        if start in seen: continue
        piece, todo = [], collections.deque([start])
        seen.add(start)
        while todo:
            y, x = todo.popleft()
            piece.append((y, x))
            for ny in (y - 1, y, y + 1):
                for nx in (x - 1, x, x + 1):
                    if 0 <= ny < solid.shape[0] and 0 <= nx < solid.shape[1] and solid[ny, nx] and (ny, nx) not in seen:
                        seen.add((ny, nx))
                        todo.append((ny, nx))
        best = max(best, piece, key=len)
    keep = np.zeros(solid.shape)
    for y, x in best: keep[y, x] = 1
    im = np.dstack([np.median(shots, 0), keep * np.clip((60 - apart) / 40, 0, 1) * 255]).astype("uint8")
    im = Image.fromarray(im, "RGBA")
    return im.crop(im.getbbox())

quest = (TOOLS / "quest-vision-menu-mock.src.html").read_text(encoding="utf-8")
css = re.search(r"<style>(.*?)</style>", quest, re.S)[1]
built = (OUT / "quest-vision-menu-mock.html").read_text(encoding="utf-8")
art = {n: re.search(r'"%s":\s*"(data:image/[^"]+)"' % n, built)[1] for n in ("foe", "friend", "crate")}
art["you"], art["scene"] = url(you()), url(scene(), "WEBP", quality=82, method=4)
for name in ("PointRing", "PointThing"):
    art[name] = url(Image.open(ROOT / "Textures" / (name + ".tga")).convert("RGBA"))

src = (TOOLS / "controls-tabs-mock.src.html").read_text(encoding="utf-8")
core = (ROOT / "Core.lua").read_text(encoding="utf-8")
mouse = (ROOT / "Camera/MouseLook.lua").read_text(encoding="utf-8")
keys = set(re.findall(r"^\t((?:headSway|wheelZoom|shoulderCam(?:Talk|Target|EscTarget|SoftGlide))\w*) =", core, re.M))
keys |= set(re.findall(r"^DEFAULTS\.(mouseLook\w+) =", mouse, re.M))
missing = sorted(k for k in keys if k not in src)
print(len(keys), "settings,", "missing: " + ", ".join(missing) if missing else "all in the mock")
for mark, text in (("/*CSS*/", css), ("/*ART*/{}", json.dumps(art))):
    assert src.count(mark) == 1, mark
    src = src.replace(mark, text)
out = OUT / "controls-tabs-mock.html"
out.write_text(src, encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
