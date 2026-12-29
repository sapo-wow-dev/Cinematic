"""Themes 2.0's class frames, all 13: the user's own designs (2026-12-28), as the layers the game needs. Media/<class>_frame.png is each picture: made by the user with an image tool from our size guide, then cut out by us, its dark
edge and shadow, a little stronger colors. The Evoker's and the Hunter's snouts are shortened, off your face.
From the repo root: python Media/make_class_art.py [class ...]      (all of them without one)
Textures/<Class>Frame.tga (1024x512), <Class>FrameSmall.tga (512x256) and <Class>FrameTiny.tga (256x128): the frame, clear where
  the face and the two bars go; the game takes the one nearer its size on screen (Dev/ThemesTwoWarrior.lua).
Textures/<Class>Holes.tga (512x256): those three holes in white, a hair wider: what's behind the frame is cut to it.
The bars' fill is Textures/WarriorFill.tga (make_warrior_art.py).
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

    # What the texture holds: the art and its shadow, a pixel or two of nothing round it.
    y, x = np.where(pic[..., 3] > .02)
    box = (max(x.min() - 3, 0), max(y.min() - 3, 0), min(x.max() + 4, art.shape[1]), min(y.max() + 4, art.shape[0]))
    box = tuple(float(n) for n in box)
    name = TITLE.get(key, key.capitalize())
    tga(pic, (1024, 512), name + 'Frame', box)
    tga(pic, (512, 256), name + 'FrameSmall', box, 40)
    tga(pic, (256, 128), name + 'FrameTiny', box, 70)
    wide = (nd.distance_transform_edt(~holes) < 5).astype(np.float32)
    tga(np.dstack([wide] * 4), (512, 256), name + 'Holes', box)

    print(key, 'art', at(box[0] / PX + LEFT, box[1] / PX + TOP), round((box[2] - box[0]) / PX * S, 2), round((box[3] - box[1]) / PX * S, 2))
    for k, m in list(hole.items()) + [('level', level)]:
        y, x = np.where(m)
        x0, x1, y0, y1 = x.min() / PX + LEFT, (x.max() + 1) / PX + LEFT, y.min() / PX + TOP, (y.max() + 1) / PX + TOP
        print(' ', k, at(x0, y0), round((x1 - x0) * S, 2), round((y1 - y0) * S, 2))


if __name__ == '__main__':
    for key in sys.argv[1:] or GROUND:
        make(key)
