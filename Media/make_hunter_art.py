"""Themes 2.0's Hunter: the user's own design (2026-12-28, "Add the brighter one") as the layers the game needs.
Media/hunter_frame.png is that picture: made by the user with an image tool from our size guide, then cut out by us, given its
dark edge and shadow, richer green and leather, and lighter wood and horn. From the repo root: python Media/make_hunter_art.py
Textures/HunterFrame.tga (1024x512), HunterFrameSmall.tga (512x256) and HunterFrameTiny.tga (256x128): the frame, clear where the
  face and the two bars go; the game takes the one nearer its size on screen (Dev/ThemesTwoWarrior.lua).
Textures/HunterHoles.tga (512x256): those three holes in white, a hair wider: what's behind the frame is cut to it.
The bars' fill is the Warrior's. It prints the boxes in points, for the Lua's numbers. Dev copy only (.pkgmeta).
"""
import os

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
# The picture is a piece of the class frames' shared canvas (portrait's middle at 600, 665): its left, top and pixels a unit.
LEFT, TOP, PX = 600 - 322 * 1984 / 1248, 665 - 440 * 1984 / 1248, 1536 / 1984
CX, CY, S = 600., 665., .1203                 # S: points a unit, as the Warrior's
BOX = (138, 210, 2050, 1206)                 # what the texture holds: the art and its shadow (230 x 120 points, so 256 x 128 is near one to one)
HOLES = {'face': (600, 667), 'health': (1400, 620), 'power': (1400, 757)}

art = np.asarray(Image.open(os.path.join(HERE, 'hunter_frame.png')).convert('RGBA')).astype(np.float32) / 255
lab, _ = nd.label(art[..., 3] < .5)
hole = {k: lab == lab[int((y - TOP) * PX), int((x - LEFT) * PX)] for k, (x, y) in HOLES.items()}
level = lab == lab[int((869 - TOP) * PX), int((394 - LEFT) * PX)]
holes = np.logical_or.reduce(list(hole.values()))
assert len({m.sum() for m in hole.values()} | {level.sum()}) == 4, 'two holes run together'

# The level's own ground: dark leather in the bone ring.
under = nd.binary_dilation(level, iterations=3)
v, u = np.mgrid[:art.shape[0], :art.shape[1]].astype(np.float32)
far = np.clip(np.hypot(u / PX + LEFT - 382, v / PX + TOP - 851) / 95, 0, 1)[..., None]
stone = np.array((.23, .18, .13)) * (1 - far) + np.array((.08, .06, .045)) * far
a = art[..., 3:]
out = np.where(under[..., None], a + (1 - a), a)
rgb = np.where(under[..., None], art[..., :3] * a + stone * (1 - a), art[..., :3])


def tga(a, size, name, sharp=0):
    """The box of BOX at a size, colors weighed by their alpha so nothing hidden bleeds into an edge."""
    pre = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    box = tuple(v * PX for v in (BOX[0] - LEFT, BOX[1] - TOP, BOX[2] - LEFT, BOX[3] - TOP))
    p = np.dstack([np.asarray(Image.fromarray(pre[..., i].astype(np.float32)).resize(size, Image.LANCZOS, box=box)) for i in range(4)])
    al = np.clip(p[..., 3:], 0, 1)
    c = np.clip(p[..., :3] / np.maximum(al, 1 / 255), 0, 1) * (al > 1 / 255)
    im = Image.fromarray((np.dstack([c, al]) * 255 + .5).astype(np.uint8), 'RGBA')
    if sharp:
        c = im.convert('RGB').filter(ImageFilter.UnsharpMask(.8, sharp, 0))
        c.putalpha(im.getchannel('A'))
        im = c
    im.save(os.path.join(ROOT, 'Textures', name + '.tga'), compression=None)


pic = np.dstack([rgb, out])
tga(pic, (1024, 512), 'HunterFrame')
tga(pic, (512, 256), 'HunterFrameSmall', 40)
tga(pic, (256, 128), 'HunterFrameTiny', 70)
wide = (nd.distance_transform_edt(~holes) < 5).astype(np.float32)
tga(np.dstack([wide] * 4), (512, 256), 'HunterHoles')


def at(x, y):
    return round(54 + (x - CX) * S, 2), round(49 + (y - CY) * S, 2)


print('frame', at(*BOX[:2]), round((BOX[2] - BOX[0]) * S, 2), round((BOX[3] - BOX[1]) * S, 2))
for k, m in hole.items():
    y, x = np.where(m)
    x0, x1, y0, y1 = x.min() / PX + LEFT, (x.max() + 1) / PX + LEFT, y.min() / PX + TOP, (y.max() + 1) / PX + TOP
    print(k, at(x0, y0), round((x1 - x0) * S, 2), round((y1 - y0) * S, 2))
print('name', at(890, 472), 'level', at(394, 869))
