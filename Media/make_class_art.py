"""Themes 2.0's class frames, all 13: the user's own designs (2026-12-28), as the layers the game needs. Media/<class>_frame.png is each picture: made by the user with an image tool from our size guide, then cut out by us, its dark
edge and shadow, a little stronger colors. The Evoker's and the Hunter's snouts are shortened, off your face.
From the repo root: python Media/make_class_art.py [class ...]      (all of them without one)
Textures/<Class>Frame.tga (1024x512), <Class>FrameSmall.tga (512x256) and <Class>FrameTiny.tga (256x128): the frame, clear where
  the face and the two bars go; the game takes the one nearer its size on screen (Dev/ThemesTwoWarrior.lua).
Textures/<Class>Holes.tga (512x256): those three holes in white, a hair wider: what's behind the frame is cut to it.
Textures/<Class>Target{Small,Tiny,Holes}.tga: your target's and focus's (python Media/make_class_art.py target [class ...]): flipped, still and plain
  (make_class_plain.py), four of them dressed (make_class_dress.py). No big one: past 600 pixels wide the small one is a little soft.
Textures/Class{Health,Power}Fill.tga: the bars' fill (python Media/make_class_art.py fills).
It prints the boxes in points, for the Lua's numbers. Dev copy only (.pkgmeta).
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
# A picture is a piece of the class frames' shared canvas (portrait's middle at 600, 665): its left, top and pixels a unit.
LEFT, TOP, PX = 600 - 322 * 1984 / 1248, 665 - 440 * 1984 / 1248, 1536 / 1984
CX, CY, S = 600., 665., .1203                 # S: points a unit
HOLES = {'face': (600, 667), 'health': (1400, 620), 'power': (1400, 757)}
# The level's own ground, its middle and its edge: dark rock, night cloth, iron, violet, blue steel, plum, moss, night blue, bark, jade, ash, cold iron, fel leather.
GROUND = {'shaman': ((.22, .19, .18), (.08, .07, .065)), 'rogue': ((.17, .16, .22), (.06, .055, .08)),
          'warrior': ((.2, .2, .22), (.07, .07, .075)), 'priest': ((.2, .17, .27), (.07, .06, .1)),
          'paladin': ((.19, .19, .25), (.07, .07, .10)), 'mage': ((.17, .13, .22), (.07, .055, .09)),
          'hunter': ((.17, .2, .16), (.06, .075, .06)), 'evoker': ((.15, .17, .24), (.055, .06, .09)),
          'druid': ((.23, .15, .12), (.09, .055, .045)), 'monk': ((.12, .2, .16), (.045, .075, .06)), 'warlock': ((.2, .15, .17), (.075, .055, .065)),
          'deathknight': ((.16, .18, .23), (.06, .065, .085)), 'demonhunter': ((.17, .18, .13), (.065, .07, .05))}
TITLE = {'deathknight': 'DeathKnight', 'demonhunter': 'DemonHunter'}      # (the others: the key with a capital)


def tga(a, size, name, box=None, sharp=0):
    """The box (pixels) of a at a size, colors weighed by their alpha so nothing hidden bleeds into an edge."""
    pre = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    p = np.dstack([np.asarray(Image.fromarray(pre[..., i].astype(np.float32)).resize(size, Image.LANCZOS, box=box)) for i in range(4)])
    al = np.clip(p[..., 3:], 0, 1)
    c = np.clip(p[..., :3] / np.maximum(al, 1 / 255), 0, 1) * (al > 1 / 255)
    im = Image.fromarray((np.dstack([c, al]) * 255 + .5).astype(np.uint8), 'RGBA')
    if sharp:
        c = im.convert('RGB').filter(ImageFilter.UnsharpMask(.8, sharp, 0))
        c.putalpha(im.getchannel('A'))
        im = c
    im.save(os.path.join(ROOT, 'Textures', name + '.tga'), compression=None)


def at(x, y):
    return round(54 + (x - CX) * S, 2), round(49 + (y - CY) * S, 2)


def bevel(pic, hole):
    """The bars sunk in their frame, as the game's: rounded corners, and a dark edge inside all four sides, painted on the frame over the bar."""
    from make_class_plain import rounded
    for m in (hole['health'], hole['power']):
        o = rounded(m)
        d = nd.distance_transform_edt(o)
        rim = np.where(o, np.clip(.86 * np.clip(1 - (d - 2) / 6, 0, 1) + .34 * np.clip(1 - d / 20, 0, 1), 0, .9), m)
        top = np.where(m, .22 * np.clip(1 - (np.arange(len(m))[:, None] - np.where(m.any(1))[0][0]) / 22, 0, 1), 0)
        rim = (1 - (1 - rim) * (1 - top)) * nd.binary_dilation(m, iterations=2)
        a = pic[..., 3] + rim * (1 - pic[..., 3])
        pic[..., :3] = np.where(m[..., None], (pic[..., :3] * pic[..., 3:] + .012 * (rim * (1 - pic[..., 3]))[..., None]) / np.maximum(a, 1 / 255)[..., None], pic[..., :3])
        pic[..., 3] = np.where(m, a, pic[..., 3])


def fills():
    """The bars' fill, darker at its left end, as the game's: health's own greens, and a gray one tinted by what power it is."""
    t, y = (np.arange(256) + .5) / 256, (np.arange(32) + .5) / 32
    shade = (1.04 - .12 * abs(y - .45))[:, None, None] / 1.04
    green = np.array([.145, .46, .10]) * (1 - t[:, None]) + np.array([.42, .74, .20]) * t[:, None]
    gray = np.repeat((.58 + .42 * t)[:, None], 3, 1)
    for c, name in ((green, 'ClassHealthFill'), (gray, 'ClassPowerFill')):
        a = np.dstack([np.clip(c[None] * shade, 0, 1), np.ones((32, 256))])
        Image.fromarray((a * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(ROOT, 'Textures', name + '.tga'), compression=None)


def target(key):
    from make_class_plain import make as plain
    pic, hole, name = plain(key, GROUND[key]) if key != 'warrior' else __import__('make_warrior_target').frame(GROUND[key])
    bevel(pic, hole)
    from make_class_dress import DRESS, ROOM, dress
    if key in DRESS and key != 'warrior':     # (room for what sticks out at the bars' end)
        pic = np.pad(pic, ((0, 0), (0, ROOM), (0, 0)))
        hole = {k: np.pad(m, ((0, 0), (0, ROOM))) for k, m in hole.items()}
        pic = dress(key, pic[:, ::-1], hole, S / PX)[:, ::-1]
    y, x = np.where(pic[..., 3] > .02)
    w, title = pic.shape[1], TITLE.get(key, key.capitalize())
    box = (float(w - x.max() - 4), float(y.min() - 3), float(w - x.min() + 3), float(y.max() + 4))
    wide = nd.distance_transform_edt(~(hole['health'] | hole['power'] | hole['face'])) < 5
    tga(pic[:, ::-1], (512, 256), title + 'TargetSmall', box, 40)
    tga(pic[:, ::-1], (256, 128), title + 'TargetTiny', box, 70)
    tga(np.dstack([wide[:, ::-1].astype(np.float32)] * 4), (512, 256), title + 'TargetHoles', box)

    def flat(x0, x1, y0, y1):                 # (pixels to points, on the target's side)
        (a, b), (c, d) = at(x0 / PX + LEFT, y0 / PX + TOP), at(x1 / PX + LEFT, y1 / PX + TOP)
        return '{ %s, %s, %s, %s }' % (round(232 - c, 2), b, round(c - a, 2), round(d - b, 2))
    out = ['art = ' + flat(w - box[2], w - box[0], box[1], box[3])]
    for k in ('health', 'power'):
        y, x = np.where(hole[k])
        out.append('%s = %s' % (k, flat(x.min(), x.max() + 1, y.min(), y.max() + 1)))
    a, b = at(name[0] / PX + LEFT, 0)[0], at(name[1] / PX + LEFT, 0)[0]
    print('%s aim = { %s, name = { %s, %s } },' % (key, ', '.join(out), round(232 - (a + b) / 2, 1), round(b - a, 1)))


def make(key):
    art = np.asarray(Image.open(os.path.join(HERE, key + '_frame.png')).convert('RGBA')).astype(np.float32) / 255
    if key == 'warrior':
        from make_warrior_fire import Cut   # (its painted flames off: the game has moving ones)
        art = Cut(art)
    elif key == 'deathknight':
        from make_deathknight_frost import Cut   # (its painted curls off the horns)
        art = Cut(art)
    elif key == 'rogue':
        from make_rogue_poison import Cut   # (its three painted drips off the blades)
        art = Cut(art)
    elif key == 'hunter':
        from make_hunter_wind import Cut   # (its four tufts and the arrow that move)
        art = Cut(art)
    else:
        from make_class_moves import Cut   # (what moves on the other nine)
        art = Cut(key, art)
    lab, _ = nd.label(art[..., 3] < .5)
    hole = {k: lab == lab[int((y - TOP) * PX), int((x - LEFT) * PX)] for k, (x, y) in HOLES.items()}
    level = lab == lab[int((869 - TOP) * PX), int((394 - LEFT) * PX)]
    holes = np.logical_or.reduce(list(hole.values()))
    assert len({m.sum() for m in hole.values()} | {level.sum()}) == 4, key + ': two holes run together'
    assert not any(m[0].any() or m[-1].any() or m[:, 0].any() or m[:, -1].any() for m in list(hole.values()) + [level]), key + ': a hole is open to the outside'

    under = nd.binary_dilation(level, iterations=3)
    v, u = np.mgrid[:art.shape[0], :art.shape[1]].astype(np.float32)
    far = np.clip(np.hypot(u / PX + LEFT - 382, v / PX + TOP - 851) / 95, 0, 1)[..., None]
    ground = np.array(GROUND[key][0]) * (1 - far) + np.array(GROUND[key][1]) * far
    a = art[..., 3:]
    pic = np.dstack([np.where(under[..., None], art[..., :3] * a + ground * (1 - a), art[..., :3]), np.where(under[..., None], 1, a)])

    bevel(pic, hole)
    # What the texture holds: the art and its shadow, a pixel or two of nothing round it.
    y, x = np.where(pic[..., 3] > .02)
    box = (max(x.min() - 3, 0), max(y.min() - 3, 0), min(x.max() + 4, art.shape[1]), min(y.max() + 4, art.shape[0]))
    box = tuple(float(n) for n in box)
    name = TITLE.get(key, key.capitalize())
    wide = (nd.distance_transform_edt(~holes) < 5).astype(np.float32)
    tga(pic, (1024, 512), name + 'Frame', box)
    tga(pic, (512, 256), name + 'FrameSmall', box, 40)
    tga(pic, (256, 128), name + 'FrameTiny', box, 70)
    tga(np.dstack([wide] * 4), (512, 256), name + 'Holes', box)

    print(key, 'art', at(box[0] / PX + LEFT, box[1] / PX + TOP), round((box[2] - box[0]) / PX * S, 2), round((box[3] - box[1]) / PX * S, 2))
    for k, m in list(hole.items()) + [('level', level)]:
        y, x = np.where(m)
        x0, x1, y0, y1 = x.min() / PX + LEFT, (x.max() + 1) / PX + LEFT, y.min() / PX + TOP, (y.max() + 1) / PX + TOP
        print(' ', k, at(x0, y0), round((x1 - x0) * S, 2), round((y1 - y0) * S, 2))


if __name__ == '__main__':
    draw = target if sys.argv[1:2] == ['target'] else make
    if sys.argv[1:] == ['fills']:
        fills()
    else:
        for key in sys.argv[2 if draw is target else 1:] or GROUND:
            draw(key)
