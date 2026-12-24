"""Builds the Craft Vision polish mock (variance, finishes, cooking, sharper art) WITH the
game's own textures, read from the interface art export (never copied into the repo):
the template Tools/craft-vision-polish-mock.html has no art; this writes
Tools/style-lab/out/craft-vision-polish-mock.html (out/ is git-ignored).
Run: python -I Tools/craft-vision-polish-build.py"""
import base64, io, json, os, struct
from PIL import Image

B = r"C:\Program Files (x86)\World of Warcraft\_forever_\BlizzardInterfaceArt\Interface"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def uri(im, fmt="PNG"):
    buf = io.BytesIO()
    im.save(buf, fmt)
    return "data:image/%s;base64,%s" % (fmt.lower(), base64.b64encode(buf.getvalue()).decode())


def path(rel):
    return os.path.join(B, *rel.split("/"))


def raw(rel):  # BLP encoding 3 = raw BGRA, which Pillow can't open
    d = open(path(rel), "rb").read()
    w, h = struct.unpack("<II", d[12:20])
    o = struct.unpack("<I", d[20:24])[0]
    return Image.frombytes("RGBA", (w, h), d[o:o + w * h * 4], "raw", "BGRA")


def op(rel):
    try:
        return Image.open(path(rel)).convert("RGBA")
    except Exception:
        return raw(rel)


def feather(im):  # a soft round edge so a crop out of a busy sheet has no hard border
    from PIL import ImageDraw, ImageFilter
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).ellipse((im.width * .12, im.height * .12, im.width * .88, im.height * .88), fill=255)
    m = m.filter(ImageFilter.GaussianBlur(im.width * .09))
    im = im.copy()
    im.putalpha(Image.composite(im.split()[3], Image.new("L", im.size, 0), m))
    return im


def main():
    out = {}
    # (what the addon draws today)
    for k, p in {"star": "Cooldown/star4.BLP", "burst": "Cooldown/starburst.BLP", "ping": "Cooldown/ping4.BLP"}.items():
        out[k] = uri(op(p))
    sheet = op("Artifacts/ArtifactRunes.BLP")
    cell, ox, oy, runes = 78, 6, 8, []
    for r in range(6):
        for c in range(6):
            g = sheet.crop((ox + c * cell, oy + r * cell, ox + (c + 1) * cell, oy + (r + 1) * cell))
            px = list(g.convert("RGB").getdata())
            if sum(1 for (R, G, Bl) in px if R > 200 and G > 160) / len(px) > .02:
                runes.append(uri(g.resize((64, 64))))
    out["runes"] = runes
    swirl = op("Animations/PowerSwirlAnimation.BLP")
    gear = raw("Professions/ProfessionsFXGearAugmentation.BLP")
    cast = op("CastingBar/UICastingBarFX.BLP")
    dust = op("Azerite/AzeriteCenterBGParticles.BLP")
    out["spiral"] = uri(swirl.crop((145, 140, 275, 255)))
    out["soft"] = uri(swirl.crop((15, 165, 120, 270)))
    out["smokeA"] = uri(feather(gear.crop((255, 480, 420, 650))))
    out["smokeB"] = uri(feather(gear.crop((205, 640, 385, 815))))
    out["wispA"] = uri(cast.crop((300, 245, 480, 405)))
    out["wispB"] = uri(cast.crop((5, 265, 480, 460)))
    out["wispC"] = uri(cast.crop((60, 395, 225, 485)))
    out["dust"] = uri(dust)

    # (sharper or new pieces: sheets of 256 to 2048 px, shown at 256 to 512)
    G = "Glues/Models/"
    out["flare"] = uri(op(G + "UI_MAINMENU_WARWITHIN/UI_MainMenu_WarWithin_Flare01.blp").resize((512, 512), Image.LANCZOS))
    out["ringedge"] = uri(op(G + "UI_MAINMENU_WARWITHIN/UI_MainMenu_WarWithin_RingEdge01.blp").resize((512, 512), Image.LANCZOS))
    out["swirl2"] = uri(op(G + "UI_MAINMENU_WARWITHIN/UI_MainMenu_WarWithin_PortalSwirl01.blp"))
    soft = op(G + "UI_MAINMENU_Dragonflight/Smoke_Soft_01.blp")  # 512: four puffs
    for i, (x, y) in enumerate([(0, 0), (256, 0), (0, 256), (256, 256)]):
        out["puff%d" % i] = uri(soft.crop((x, y, x + 256, y + 256)))
    sp = op(G + "UI_EARTHEN/8FX_Basic_Spark_Sheet.blp")  # 256: four hot streaks, one per quarter row
    for i in range(4):
        out["streak%d" % i] = uri(sp.crop((0, i * 64, 256, i * 64 + 64)))
    out["fire"] = uri(op(G + "UI_MainMenu_BurningCrusade/Fire1.blp"))
    out["lens"] = uri(op(G + "UI_BloodElf/lensflare.blp"))
    out["halo"] = uri(op(G + "UI_Draenei/draenei_glow.blp").resize((256, 256), Image.LANCZOS))

    # (the crafted item shown at the end: a sample icon for each profession)
    icons = {"Alchemy": "INV_Potion_54", "Cooking": "INV_Misc_Food_15", "Blacksmithing": "INV_Sword_04",
             "Enchanting": "INV_Enchant_EssenceMagicLarge", "Jewelcrafting": "INV_Jewelry_Ring_03",
             "Engineering": "INV_Gizmo_01", "Inscription": "INV_Scroll_03", "Tailoring": "INV_Chest_Cloth_21",
             "Leatherworking": "INV_Chest_Leather_01", "First Aid": "INV_Misc_Bandage_15"}
    out["items"] = {k: uri(op("ICONS/%s.BLP" % v).resize((64, 64), Image.LANCZOS)) for k, v in icons.items()}

    trade = {"Alchemy": "Trade_Alchemy", "Cooking": "INV_Misc_Food_15", "Blacksmithing": "Trade_BlackSmithing",
             "Enchanting": "Trade_Engraving", "Jewelcrafting": "INV_Misc_Gem_01", "Engineering": "Trade_Engineering",
             "Inscription": "INV_Inscription_Tradeskill01", "Tailoring": "Trade_Tailoring",
             "Leatherworking": "Trade_LeatherWorking", "First Aid": "INV_Misc_Bandage_01", "elixir": "INV_Potion_97",
             "flask": "INV_Potion_119", "potion": "INV_Potion_54"}  # (the page's own profession icons, and sample items)
    for k, f in (("glow", "CraftGlow"), ("stitch", "CraftStitch"), ("oflare", "CraftFlare"), ("oring", "CraftRing"), ("stitch2", "CraftStitch2"), ("stitch3", "CraftStitch3"),
                 ("stitch4", "CraftStitch4"), ("dial0", "CraftDial0"), ("dial1", "CraftDial1")):
        out[k] = uri(Image.open(os.path.join(ROOT, "Textures", f + ".tga")).convert("RGBA"))  # (ours, as the addon draws them)
    out["trade"] = {k: uri(op("ICONS/%s.BLP" % v).resize((64, 64), Image.LANCZOS)) for k, v in trade.items()}
    scene = open(os.path.join(ROOT, "Tools", "features", "img", "crafting-scene.webp"), "rb").read()
    # (the quality mock only needs a few of the pieces)
    keep = ("star", "burst", "ringedge", "flare", "streak0", "items")
    for i in range(2):  # (our own smooth fog puffs, from Textures/)
        out["fog%d" % i] = uri(Image.open(os.path.join(ROOT, "Textures", "CraftFog%d.tga" % i)).convert("RGBA"))
    fog = ("spiral", "ringedge", "puff0", "puff1", "puff2", "puff3", "fog0", "fog1")
    out["streak"] = uri(Image.open(os.path.join(ROOT, "Textures", "CraftStreak.tga")).convert("RGBA"))
    three = ("spiral", "star", "burst", "ping", "dust", "fog0", "fog1", "streak")
    for name, pieces in (("craft-vision-polish-mock.html", None), ("craft-vision-quality-mock.html", keep),
                         ("craft-vision-alchemy-fog-mock.html", fog), ("craft-vision-three-looks-mock.html", three),
                         ("craft-vision-quality-base-mock.html", ("star", "flare", "ringedge", "spiral", "fog0", "fog1")),
                         ("craft-vision-menu-v2-mock.html", ("trade",)),
                         ("craft-vision-clear-center-mock.html", ("spiral", "star", "ping", "burst", "wispB", "fog0", "fog1",
                                                                   "streak", "soft", "glow", "stitch", "stitch2", "stitch3", "stitch4", "oflare", "runes")),
                         ("craft-vision-engineering-mock.html", ("spiral", "star", "burst", "dial0", "dial1")),
                         ("craft-vision-three-redo-mock.html", ("star", "burst", "ping", "soft", "glow", "streak", "fog0", "fog1",
                                                                "stitch3", "stitch4", "runes")),
                         ("craft-vision-redo2-mock.html", ("star", "burst", "ping", "soft", "glow", "streak", "fog0", "fog1",
                                                          "stitch4", "runes")),
                         ("craft-vision-hammer-mock.html", ("star", "burst", "ping", "glow", "fog0", "fog1", "stitch3", "stitch4", "runes")),
                         ("craft-vision-skillup-mock.html", ("star", "burst", "ping", "glow", "items", "trade")),
                         ("craft-vision-multi-mock.html", ("star", "burst", "ping", "glow", "items"))):
        html = open(os.path.join(ROOT, "Tools", name), encoding="utf-8").read()
        data = out if pieces is None else {k: v for k, v in out.items() if k in pieces}
        html = html.replace("/*TEX*/{}", json.dumps(data))
        html = html.replace("url(features/img/crafting-scene.webp)",
                            "url(data:image/webp;base64,%s)" % base64.b64encode(scene).decode())
        dest = os.path.join(ROOT, "Tools", "style-lab", "out", name)
        os.makedirs(os.path.dirname(dest), exist_ok=True)
        open(dest, "w", encoding="utf-8").write(html)
        print("wrote", dest, len(html) // 1024, "KB")


main()
