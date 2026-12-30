"""Builds Tools/style-lab/out/theme-sets-mock.html (git-ignored: it holds game art): Style with The game's, Class and Basic, and the theme builder.
Class art, its boxes and what moves are read from the addon itself (Textures/, Style/Class/ClassFrames.lua, Style/Class/ClassKit.lua); the Basic looks and
their pictures are Tools/style-one-page-mock-build.py's. From the repo root: python -X utf8 Tools/theme-sets-mock-build.py   (--page: art made before)"""
import base64, io, json, os, re, sys
from concurrent.futures import ThreadPoolExecutor
OUT = 'Tools/style-lab/out/'
CACHE = OUT + 'theme-sets-art.json'
WOW = 'C:/Program Files (x86)/World of Warcraft/_forever_/'
ORDER = 'warrior paladin hunter rogue priest shaman mage warlock druid deathknight monk demonhunter evoker'.split()
TITLE = {'deathknight': 'Death Knight', 'demonhunter': 'Demon Hunter'}


def art():
    import lupa
    from PIL import Image, ImageDraw
    sys.path.insert(0, OUT + 'theme-verdicts')
    from blp import load
    game = lambda p: load(WOW + 'BlizzardInterfaceArt/Interface/' + p)

    def uri(im, q=86):
        b = io.BytesIO()
        im.save(b, 'WEBP', quality=q, method=3)
        return 'data:image/webp;base64,' + base64.b64encode(b.getvalue()).decode()

    pool = ThreadPoolExecutor(6)

    def tga(name, wide=None):  # (a promise: said() waits for them all)
        return pool.submit(picture, name, wide)

    def picture(name, wide):
        im = Image.open('Textures/' + name + '.tga').convert('RGBA')
        if wide and im.width > wide:
            im = im.resize((wide, round(im.height * wide / im.width)), Image.LANCZOS)
        return uri(im)

    # The numbers, from the addon's own tables.
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    text = open('Style/Class/ClassFrames.lua', encoding='utf8').read()
    tables = text[text.index('local PIECES = {}'):text.index('local Units = ')]
    names = ','.join(k.upper() for k in ORDER)
    looks, pieces = lua.execute('local function Place() end ' + re.split(r'\nlocal function ', tables)[0] + '\nreturn {' + names + '},PIECES')
    kit = open('Style/Class/ClassKit.lua', encoding='utf8').read()
    kits = lua.execute('return ' + kit[kit.index('local LOOKS = ') + 14:kit.index('\n}\n', kit.index('local LOOKS = ')) + 2])

    def plain(t):
        if lupa.lua_type(t) != 'table':
            return t
        keys = list(t.keys())
        if keys and all(isinstance(k, int) for k in keys):
            return [plain(t[i]) for i in range(1, len(keys) + 1)]
        d = {str(k): plain(v) for k, v in t.items() if not isinstance(k, int)}
        d['n'] = [plain(t[i]) for i in range(1, 1 + sum(isinstance(k, int) for k in keys))]
        return d
    classes, moving = [], {}
    for i, key in enumerate(ORDER, 1):
        look, k = plain(looks[i]), plain(kits[key])
        file = look['holes'][:-5]
        moves = look.get('moves') or {'flames': [], 'bits': []}
        for name in ('n', 'loop'):
            moves.setdefault(name, 0)
        moves['pieces'] = plain(pieces[key]) if pieces[key] else []
        if isinstance(moves['pieces'], dict):
            moves['mask'] = moves['pieces'].get('mask')
            moves['pieces'] = moves['pieces']['n']
        for name in set(re.findall(r'"(' + file + r'\w+)"', json.dumps(moves))):
            moving[name] = tga(name, 512)
        classes.append(dict(key=key, name=TITLE.get(key, key.title()), look={n: look.get(n) for n in ('art', 'health', 'power', 'name', 'level', 'face', 'faceAt', 'aim', 'tile')},
                            kit=k, moves=moves, art=tga(file + 'FrameSmall'), aim=tga(file + 'TargetSmall'), small=tga(file + 'Little'),
                            ring=tga(file + 'MapRing', 400), zone=tga(file + 'ZonePanel'), cast=tga(file + 'CastBar', 512), end=tga(file + 'BarEnd')))
    src = Image.open(WOW + 'Screenshots/WoWScrnShot_122926_080956.png').convert('RGB')

    def disc(x, y, r):
        im = src.crop((x - r, y - r, x + r, y + r)).convert('RGBA')
        m = Image.new('L', (r * 8, r * 8), 0)
        ImageDraw.Draw(m).ellipse((0, 0, r * 8 - 1, r * 8 - 1), fill=255)
        im.putalpha(m.resize(im.size, Image.BOX))
        return uri(im, 92)

    def icon(name):
        im = game('ICONS/' + name + '.BLP').convert('RGB')
        k = round(im.width * .07)
        return uri(im.crop((k, k, im.width - k, im.width - k)).resize((80, 80), Image.LANCZOS))
    # The game's own frame as WoW Forever draws it (its art isn't in the export): a real target frame, its words and face painted out.
    def cut(level):
        z = 4
        im = src.crop((2100, 1035, 2345, 1135)).convert('RGBA')
        big = Image.new('L', (im.width * z, im.height * z), 0)
        d = ImageDraw.Draw(big)
        disc_ = lambda x, y, r: ((x - r) * z, (y - r) * z, (x + r) * z, (y + r) * z)
        if not level:  # (the ring's covered corner, from its other side)
            for y in range(50, 90):
                for x in range(196, 236):
                    if (x - 219.5) ** 2 + (y - 73.2) ** 2 < 20 ** 2:
                        im.putpixel((x, y), im.getpixel((round(389.4 - x), y)))
        ink = ImageDraw.Draw(im)
        for box in ((9, 16, 152, 34), (9, 39, 152, 53), (9, 58, 152, 68)):
            ink.rectangle(box, fill=(19, 17, 16))
        d.rounded_rectangle((6 * z, 13.5 * z, 170 * z, 70 * z), 2 * z, fill=255)
        d.ellipse(disc_(194.7, 43.8, 37.5), fill=255)
        if level:
            d.ellipse(disc_(219.5, 73.2, 17.8), fill=255)
            ink.ellipse((206.5, 60.2, 232.5, 86.2), fill=(27, 20, 15))
        im.putalpha(big.resize(im.size, Image.BOX))
        return uri(im, 95)
    bar = game('HUD/UIActionBar2xc60.BLP')
    castbar = game('CastingBar/UICastingBar2x.BLP')
    g = dict(frame=cut(True), little=cut(False), rim=uri(bar.crop((2, 692, 90, 780))),
             castframe=uri(castbar.crop((423, 3, 847, 28))), end=uri(bar.crop((18, 8, 480, 282)).resize((308, 183), Image.LANCZOS)),
             map=disc(3288, 188, 119), sun=disc(3352, 85, 21), plus=disc(3411, 166, 17), track=disc(3186, 269, 16),
             zone=uri(src.crop((3203, 3, 3374, 28))), health=tga('ClassHealthFill'), power=tga('ClassPowerFill'),
             elite=tga('CreatureEliteSmall'), strip=tga('CreatureStrip'),
             thrall=icon('Achievement_Leader_ Thrall'), sylvanas=icon('Achievement_Leader_Sylvanas'), beast=icon('Ability_Hunter_Pet_Wolf'), gnoll=icon('INV_Misc_Head_Gnoll_01'), cairne=icon('Achievement_Leader_Cairne Bloodhoof'),
             icons=[icon(n) for n in ('Spell_Fire_FlameBolt', 'Spell_Frost_FrostBolt02', 'Spell_Fire_Fireball02', 'Spell_Frost_IceStorm', 'Spell_Nature_Lightning', 'Spell_Holy_HolyBolt')])
    json.dump(dict(classes=classes, moving=moving, game=g), open(CACHE, 'w'), default=lambda promise: promise.result())


if '--page' not in sys.argv:
    art()
font = re.search(r'@font-face\{font-family:MarcellusHere;src:url\([^)]*\)\}', open(OUT + 'action-bars-one-page-mock.html', encoding='utf8').read())[0]
data = json.load(open(CACHE))
data['basic'] = json.load(open(OUT + 'style-one-page/art.json'))
page = open('Tools/theme-sets-mock.src.html', encoding='utf8').read().replace('/*FONT*/', font).replace('/*DATA*/', json.dumps(data).replace('</', '<\\/'))
open(OUT + 'theme-sets-mock.html', 'w', encoding='utf8').write(page)
print('page', len(page), 'moving', len(data['moving']))
