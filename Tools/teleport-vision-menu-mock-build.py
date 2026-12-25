"""Builds Tools/teleport-vision-menu-mock.html: the Teleport Vision page mock, its portal drawn with our own textures
(Textures/LowHealth, half size) by the sums of Atmosphere/TeleportVision.lua's Update.
python -I Tools/teleport-vision-menu-mock-build.py"""
import base64, io, json, pathlib
from PIL import Image
ROOT = pathlib.Path(__file__).resolve().parent.parent
art = {}
for name in ("Ring", "RingShade", "Swirl", "Vortex", "Mote", "GlowGlow"):
    im = Image.open(ROOT / "Textures" / "LowHealth" / (name + ".tga")).convert("RGBA")
    if im.width > 256:
        im = im.resize((256, 256 * im.height // im.width), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "PNG", optimize=True)
    art[name] = "data:image/png;base64," + base64.b64encode(buf.getvalue()).decode()
src = (ROOT / "Tools" / "teleport-vision-menu-mock.src.html").read_text(encoding="utf-8")
out = ROOT / "Tools" / "teleport-vision-menu-mock.html"
out.write_text(src.replace("/*ART*/{}", json.dumps(art)), encoding="utf-8", newline="\n")
print(out, out.stat().st_size // 1024, "KB")
