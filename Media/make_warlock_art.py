"""Themes 2.0's Warlock: the user's approved picture (2026-12-27, "purple with green fire") as the layers the game needs.
Media/warlock_frame.png is that picture: painted by an image tool from our own layout, then cut out, regraded and lit by
us. Its gray iron turns violet here (the user's pick, 2026-12-27, "violet iron"). From the repo root:
python Media/make_warlock_art.py
Textures/WarlockFrame.tga (1024x512), WarlockFrameSmall.tga (512x256) and WarlockFrameTiny.tga (256x128): the frame, a
  soft shadow round it, clear where the face and the two bars go. The game draws a big picture small by skipping pixels,
  so the frame takes the one nearer its size on screen (Dev/ThemesTwoWarrior.lua).
Textures/WarlockHoles.tga (512x256): those three holes in white, a hair wider: what's behind the frame is cut to it.
The bars' fill is the Warrior's. It prints the boxes in points, for the Lua's numbers. Dev copy only (.pkgmeta).
"""
import os

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
# The picture is a piece of the class frames' shared canvas (portrait's middle at 600, 665): its left, top and pixels a unit.
LEFT, TOP, PX = 90., -35., 1536 / 1984
CX, CY, S = 600., 665., .1203                 # S: points a unit, as the Warrior's
BOX = (110, 246, 1950, 1166)                  # what the texture holds: exactly 2 to 1, all of the art and its shadow
HOLES = {'face': (600, 667), 'health': (1400, 619), 'power': (1400, 756)}

art = np.asarray(Image.open(os.path.join(HERE, 'warlock_frame.png')).convert('RGBA')).astype(np.float32) / 255
rgb, alpha = art[..., :3], art[..., 3]
lab, _ = nd.label(alpha < .5)
hole = {k: lab == lab[int((y - TOP) * PX), int((x - LEFT) * PX)] for k, (x, y) in HOLES.items()}
holes = np.logical_or.reduce(list(hole.values()))

# Violet iron: the ring, the level's rim and the plate, by their own light and dark. The skull, horns, wing, brass and the
# green cracks keep their colors.
VIOLET = [(0, (4, 2, 8)), (45, (38, 21, 58)), (110, (86, 54, 128)), (190, (154, 116, 200)), (255, (228, 208, 248))]
v, u = np.mgrid[:alpha.shape[0], :alpha.shape[1]].astype(np.float32)
X, Y = u / PX + LEFT, v / PX + TOP
ring, stud = np.hypot(X - 600, Y - 667), np.hypot(X - 394, Y - 870)
skull = np.hypot((X - 600) / 84, (Y - 375) / 105) < 1
plate = (X > 770) & (Y > 428) & (Y < 815) & (ring > 286)
wing = (Y > 812) & (X < 880) & (ring > 291)
iron = ((((ring > 236) & (ring < 292) & ~skull) | plate) & ~wing & (stud >= 92)) | ((stud > 70) & (stud < 92))
iron &= alpha > .02
c = rgb * 255
green, brass = c[..., 1] - np.maximum(c[..., 0], c[..., 2]), c[..., 0] - c[..., 2]
keep = np.clip(1 - np.clip((green - 14) / 24, 0, 1) - np.clip((brass - 34) / 26, 0, 1), 0, 1)
k = (nd.gaussian_filter(iron.astype(np.float32), .8) * keep * iron)[..., None]
light, stops = c.mean(2), [s[0] for s in VIOLET]
rgb = rgb * (1 - k) + np.dstack([np.interp(light, stops, [s[1][i] for s in VIOLET]) for i in range(3)]).astype(np.float32) / 255 * k

shadow = nd.gaussian_filter(np.roll(np.maximum(alpha, holes), 5, 0), 10) * .55 * ~holes
out = alpha + (1 - alpha) * shadow
rgb = rgb * (alpha / np.maximum(out, 1e-4))[..., None]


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
tga(pic, (1024, 512), 'WarlockFrame')
tga(pic, (512, 256), 'WarlockFrameSmall', 40)
tga(pic, (256, 128), 'WarlockFrameTiny', 70)
wide = (nd.distance_transform_edt(~holes) < 5).astype(np.float32)
tga(np.dstack([wide] * 4), (512, 256), 'WarlockHoles')


def at(x, y):
    return round(54 + (x - CX) * S, 2), round(49 + (y - CY) * S, 2)


print('frame', at(*BOX[:2]), round((BOX[2] - BOX[0]) * S, 2), round((BOX[3] - BOX[1]) * S, 2))
for k, m in hole.items():
    y, x = np.where(m)
    x0, x1, y0, y1 = x.min() / PX + LEFT, (x.max() + 1) / PX + LEFT, y.min() / PX + TOP, (y.max() + 1) / PX + TOP
    print(k, at(x0, y0), round((x1 - x0) * S, 2), round((y1 - y0) * S, 2))
print('name', at(930, 489), 'level', at(394, 868))
