"""Builds Tools/style-lab/out/death-vision-menu-mock.html (git-ignored: it holds the game's own art, read from the
Forever art export): the Death Vision page as one simple page. The dark is drawn with our own Vignette by the sums of
Atmosphere/DeathVision.lua's ApplyDeathScreen.
python -I Tools/death-vision-menu-mock-build.py"""
import base64, io, json, pathlib
from PIL import Image
ROOT = pathlib.Path(__file__).resolve().parent.parent
GAME = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface")
def url(im, kind="PNG", **how):
    buf = io.BytesIO()
    im.save(buf, kind, **how)
    return "data:image/%s;base64,%s" % (kind.lower(), base64.b64encode(buf.getvalue()).decode())
# The scene: a loading screen's painting, without its frame and logo (squeezed square in the file: 16:9 in the game).
scene = Image.open(GAME / "Glues/LOADINGSCREENS/LoadScreenGilneasBG2.blp").convert("RGB")
w, h = scene.size
scene = scene.crop((int(w * .004), int(h * .277), int(w * .996), int(h * .845))).resize((1120, 380), Image.LANCZOS)
art = {"Scene": url(scene, "JPEG", quality=88)}
for name in ("Vignette", "Wasted"):
    art[name] = url(Image.open(ROOT / "Textures" / (name + ".tga")).convert("RGBA"), optimize=True)
src = (ROOT / "Tools" / "death-vision-menu-mock.src.html").read_text(encoding="utf-8")
out = ROOT / "Tools" / "style-lab" / "out" / "death-vision-menu-mock.html"
out.write_text(src.replace("/*ART*/{}", json.dumps(art)), encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
