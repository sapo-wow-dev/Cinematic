"""Builds Tools/style-lab/out/buff-own-times-mock.html buff-groups-mock.html buff-fights-mock.html buff-castable-mock.html and buff-list-mock.html (git-ignored: they hold the game's art): Buff
running out with a time of its own for each buff on Always, with groups, in fights, and only if you can cast it. The window around it is the Menu Lab's own drawing of the page.
python -I Tools/buff-own-times-mock-build.py"""
import base64, io, json, pathlib
from PIL import Image, ImageFilter
TOOLS = pathlib.Path(__file__).resolve().parent
ICONS = pathlib.Path("C:/Program Files (x86)/World of Warcraft/_forever_/BlizzardInterfaceArt/Interface/Icons")
def uri(im, kind="PNG"):
    buf = io.BytesIO()
    im.convert("RGB").save(buf, kind)
    return f"data:image/{kind.lower()};base64," + base64.b64encode(buf.getvalue()).decode()
page = Image.open(TOOLS / "style-lab/out/buff-running-out-mock.png").convert("RGB")
stage = page.crop((250, 127, 808, 304))
patch = stage.crop((484, 2, 520, 42)).transpose(Image.Transpose.FLIP_LEFT_RIGHT)  # (the lab's own icon off: drawn live)
mask = Image.new("L", patch.size, 0)
mask.paste(255, (4, 5, 32, 35))
stage.paste(patch, (520, 2), mask.filter(ImageFilter.GaussianBlur(2)))
data = {"stage": uri(stage), "row": uri(page.crop((250, 317, 808, 360)))}
page.paste(page.getpixel((860, 400)), (245, 120, 830, 610))  # (the page's own part: drawn live)
data["win"] = uri(page)
files = {p.stem.lower(): p for p in ICONS.glob("*.blp")}
for key, name in {"mark": "spell_nature_regeneration", "shield": "spell_holy_powerwordshield", "ice": "spell_ice_lament",
                  "shout": "ability_warrior_battleshout", "renew": "spell_holy_renew", "ward": "spell_holy_excorcism",
                  "light": "spell_nature_lightningshield", "water": "ability_shaman_watershield", "earth": "spell_nature_skinofearth",
                  "deadly": "ability_rogue_dualweild", "instant": "ability_poisons", "cripple": "ability_poisonsting",
                  "thorns": "spell_nature_thorns", "intellect": "spell_holy_magicalsentry"}.items():
    data[key] = uri(Image.open(files[name]).convert("RGB").crop((5, 5, 59, 59)))
font = base64.b64encode((TOOLS.parent / "Fonts/Marcellus-Regular.ttf").read_bytes()).decode()
for page in ("buff-own-times-mock", "buff-groups-mock", "buff-fights-mock", "buff-castable-mock", "buff-list-mock"):
    src = (TOOLS / (page + ".src.html")).read_text(encoding="utf-8")
    for mark, text in (("/*FONT*/", "@font-face{font-family:Marcellus;src:url(data:font/ttf;base64,%s)}" % font), ("/*DATA*/null", json.dumps(data))):
        assert src.count(mark) == 1, mark
        src = src.replace(mark, text)
    out = TOOLS / "style-lab/out" / (page + ".html")
    out.write_text(src, encoding="utf-8", newline="\n")
    print(out, out.stat().st_size // 1024, "KB")
