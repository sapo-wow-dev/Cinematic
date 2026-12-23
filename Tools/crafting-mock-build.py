"""Builds the crafting-animations mock WITH the game's own textures, read from
the interface art export (never copied into the repo): the template
Tools/crafting-professions-mock.html has no art; this writes
Tools/style-lab/out/crafting-professions-mock.html (out/ is git-ignored) with
the textures and the scene screenshot embedded. Run: python -I Tools/crafting-mock-build.py"""
import base64, io, os, struct, sys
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
    # more of the game's art: crops of four sheets (BLP encoding 3 = raw BGRA, which Pillow can't open)
    def raw(rel):
        d = open(os.path.join(B, *rel.split("/")), "rb").read()
        w, h = struct.unpack("<II", d[12:20]); o = struct.unpack("<I", d[20:24])[0]
        return Image.frombytes("RGBA", (w, h), d[o:o + w * h * 4], "raw", "BGRA")
    def feather(im):  # soft round edge so a crop out of a busy sheet has no hard border
        from PIL import ImageDraw, ImageFilter
        m = Image.new("L", im.size, 0); ImageDraw.Draw(m).ellipse((im.width * .12, im.height * .12, im.width * .88, im.height * .88), fill=255)
        m = m.filter(ImageFilter.GaussianBlur(im.width * .09)); im = im.copy(); im.putalpha(Image.composite(im.split()[3], Image.new("L", im.size, 0), m)); return im
    swirl = Image.open(os.path.join(B, "Animations", "PowerSwirlAnimation.BLP")).convert("RGBA")
    gear = raw("Professions/ProfessionsFXGearAugmentation.BLP")
    cast = Image.open(os.path.join(B, "CastingBar", "UICastingBarFX.BLP")).convert("RGBA")
    dust = Image.open(os.path.join(B, "Azerite", "AzeriteCenterBGParticles.BLP")).convert("RGBA")
    out["spiral"] = uri(swirl.crop((145, 140, 275, 255)))
    out["soft"] = uri(swirl.crop((15, 165, 120, 270)))
    out["smokeA"] = uri(feather(gear.crop((255, 480, 420, 650))))
    out["smokeB"] = uri(feather(gear.crop((205, 640, 385, 815))))
    out["wispA"] = uri(cast.crop((300, 245, 480, 405)))
    out["wispB"] = uri(cast.crop((5, 265, 480, 460)))
    out["wispC"] = uri(cast.crop((60, 395, 225, 485)))
    out["dust"] = uri(dust)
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
    # the Apple-take page mock: the same engine, plus the game's own profession icons
    ICONS = {"Alchemy": "Trade_Alchemy", "Cooking": "INV_Misc_Food_15", "Blacksmithing": "Trade_BlackSmithing",
             "Enchanting": "Trade_Engraving", "Jewelcrafting": "INV_Misc_Gem_01", "Engineering": "Trade_Engineering",
             "Inscription": "INV_Inscription_Tradeskill01", "Tailoring": "Trade_Tailoring",
             "Leatherworking": "Trade_LeatherWorking", "First Aid": "INV_Misc_Bandage_01"}
    icons = {}
    for k, f in ICONS.items():
        p = os.path.join(B, "Icons", f + ".blp")
        if not os.path.exists(p):
            p = os.path.join(B, "Icons", f.upper() + ".BLP")
        icons[k] = uri(Image.open(p).convert("RGB").resize((56, 56)))
    menu = open(os.path.join(ROOT, "Tools", "craft-vision-menu-mock.html"), encoding="utf-8").read()
    menu = menu.replace("/*TEX*/{}", json.dumps(out)).replace("/*ICON*/{}", json.dumps(icons)).replace("/*ENGINE*/", tpl[a:b])
    menu = menu.replace("url(features/img/crafting-scene.webp)", "url(%s)" % scene_uri)
    dest3 = os.path.join(ROOT, "Tools", "style-lab", "out", "craft-vision-menu-mock.html")
    open(dest3, "w", encoding="utf-8").write(menu)
    print("wrote", dest3, len(menu) // 1024, "KB")

main()
