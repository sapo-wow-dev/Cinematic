"""Builds the crafting-animations mock WITH the game's own textures, read from
the interface art export (never copied into the repo): the template
Tools/crafting-professions-mock.html has no art; this writes
Tools/style-lab/out/crafting-professions-mock.html (out/ is git-ignored) with
the textures and the scene screenshot embedded. Run: python -I Tools/crafting-mock-build.py"""
import base64, io, os, sys
from PIL import Image
B = r"C:\Program Files (x86)\World of Warcraft\_forever_\BlizzardInterfaceArt\Interface"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX = {"star": "Cooldown/star4.blp", "burst": "Cooldown/starburst.blp", "ping": "Cooldown/ping4.blp"}

def uri(im, fmt="PNG"):
    buf = io.BytesIO(); im.save(buf, fmt)
    return "data:image/%s;base64,%s" % (fmt.lower(), base64.b64encode(buf.getvalue()).decode())

def main():
    out = {}
    for k, p in TEX.items():
        out[k] = uri(Image.open(os.path.join(B, *p.split("/"))).convert("RGBA"))
    # the rune sheet: 6 x 6 cells, keep the lit glyphs
    sheet = Image.open(os.path.join(B, "Artifacts", "ArtifactRunes.BLP")).convert("RGBA")
    cell, ox, oy, runes = 78, 6, 8, []
    for r in range(6):
        for c in range(6):
            g = sheet.crop((ox + c * cell, oy + r * cell, ox + (c + 1) * cell, oy + (r + 1) * cell))
            px = list(g.convert("RGB").getdata())
            bright = sum(1 for (R, G, Bl) in px if R > 200 and G > 160) / len(px)
            if bright > .02:
                runes.append(uri(g.resize((64, 64))))
    out["runes"] = runes
    scene = open(os.path.join(ROOT, "Tools", "features", "img", "crafting-scene.webp"), "rb").read()
    scene_uri = "data:image/webp;base64," + base64.b64encode(scene).decode()
    import json
    html = open(os.path.join(ROOT, "Tools", "crafting-professions-mock.html"), encoding="utf-8").read()
    html = html.replace("/*TEX*/{}", json.dumps(out)).replace("url(features/img/crafting-scene.webp)", "url(%s)" % scene_uri)
    dest = os.path.join(ROOT, "Tools", "style-lab", "out", "crafting-professions-mock.html")
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    open(dest, "w", encoding="utf-8").write(html)
    print("wrote", dest, len(html) // 1024, "KB;", len(runes), "rune glyphs")
    # the Craft Vision page mock: the same drawing code (helpers + the eight looks)
    tpl = open(os.path.join(ROOT, "Tools", "crafting-professions-mock.html"), encoding="utf-8").read()
    a, b = tpl.index("const $=id=>"), tpl.index("const tiles=")
    page = open(os.path.join(ROOT, "Tools", "craft-vision-page-mock.html"), encoding="utf-8").read()
    page = page.replace("/*TEX*/{}", json.dumps(out)).replace("/*ENGINE*/", tpl[a:b])
    page = page.replace("url(features/img/crafting-scene.webp)", "url(%s)" % scene_uri)
    dest2 = os.path.join(ROOT, "Tools", "style-lab", "out", "craft-vision-page-mock.html")
    open(dest2, "w", encoding="utf-8").write(page)
    print("wrote", dest2, len(page) // 1024, "KB")

main()
