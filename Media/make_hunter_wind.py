"""The Hunter frame's wind (Themes 2.0): the arrow swings from its ring, the red eyes glow. All its fur is still (the user, 2026-12-29).
From the repo root: python Media/make_hunter_wind.py       (then make_class_art.py hunter, which calls Cut below)
Textures/HunterArrow.tga (64x256), ...Small, ...Tiny: the painted arrow, turned by the game. HunterEyes.tga (256x128), ...Small, ...Tiny.
It prints the numbers in points, for Style/Class/ClassFrames.lua. Dev copy only (.pkgmeta).
"""
import os

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
W, H = 1536, 1024                             # hunter_frame.png's size
SIZES = (('', 1, 0), ('Small', 2, 40), ('Tiny', 4, 70))     # (sharpened as the frame's own pictures are)
Y, X = np.mgrid[:H, :W].astype(np.float32)
PIVOT, ARROW = (393, 814), (340, 618, 446, 1010)            # what the arrow hangs from; its box, that in its very middle (the game turns a picture about it)
# The arrow's swing, seconds and degrees (+ to the right). The picture is made at the first, the game turns it from there.
SWING = [(0, -1.5), (1.4, 6), (2.8, -2.5), (4.1, 4.2), (5.5, -2), (6.8, 2.2), (8, -1.5)]
EYES = (268, 270, 524, 398)


def shares(pre):
    """What the arrow takes of the picture, and what the still one keeps. Paint overlaps a little; shadow is shared out, so no line shows."""
    solid = nd.binary_dilation(pre[..., 3] > .85)
    x0, y0, x1, y1 = 352, 834, 446, 1003
    m = ((X >= x0) & (X < x1) & (Y >= y0) & (Y < y1)).astype(float)
    soft = nd.gaussian_filter(m * np.clip((Y - y0) / 26, 0, 1), 4) * (Y >= y0)
    takes = np.where(solid, m * np.clip((Y - y0) / 6, 0, 1), soft)
    keep = 1 - np.where(solid, m * np.clip((Y - y0 - 8) / 2, 0, 1), soft)
    return keep, takes


def Cut(art):
    """The arrow off the still picture."""
    art[..., 3] *= shares(np.dstack([art[..., :3] * art[..., 3:], art[..., 3]]))[0].astype(np.float32)
    return art


def turned(p, deg, box):
    """The arrow turned about what it hangs from, in its box."""
    x0, y0, x1, y1 = box
    a = np.radians(deg)
    yy, xx = np.mgrid[y0:y1, x0:x1] + .5
    u, v = xx - PIVOT[0], yy - PIVOT[1]
    c = [PIVOT[1] + v * np.cos(a) + u * np.sin(a) - .5, PIVOT[0] + u * np.cos(a) - v * np.sin(a) - .5]
    return np.dstack([nd.map_coordinates(p[..., j], c, order=1) for j in range(4)])


def eyes(art):
    """A red haze over the bone, a hot middle, from the painted eyes' own red."""
    r, g, b = art[..., 0], art[..., 1], art[..., 2]
    e = ((r > .55) & (r > 2.2 * g) & (r > 2 * b) & (Y > 312) & (Y < 362) & (((X > 325) & (X < 360)) | ((X > 436) & (X < 468)))).astype(float)

    def blur(s):
        q = nd.gaussian_filter(e, s)
        return q / q.max()
    haze, heat = np.clip(.62 * blur(13) + .33 * blur(26), 0, 1), np.clip(blur(4) ** 1.3, 0, 1)
    a = np.clip(np.maximum(haze, heat * .95), 0, 1)
    x0, y0, x1, y1 = EYES                     # (to nothing at the box's edge)
    a = a * np.clip(np.minimum(np.minimum(X - x0, x1 - 1 - X), np.minimum(Y - y0, y1 - 1 - Y)) / 24, 0, 1)
    c = np.dstack([np.interp(heat, [0, .5, 1], q) for q in ((235, 255, 255), (20, 52, 190), (8, 22, 110))]) / 255
    return np.dstack([c * a[..., None], a])[y0:y1, x0:x1]


def shrunk(p, w, h, sharp, clear):
    p = np.dstack([np.asarray(Image.fromarray(p[..., j].astype(np.float32)).resize((w, h), Image.LANCZOS)) for j in range(4)])
    a = np.clip(p[..., 3:], 0, 1)
    c = np.where(a > 1 / 255, np.clip(p[..., :3] / np.maximum(a, 1 / 255), 0, 1), np.array(clear) / 255)
    im = Image.fromarray((np.dstack([c, a]) * 255 + .5).astype(np.uint8), 'RGBA')
    if sharp:
        c = im.convert('RGB').filter(ImageFilter.UnsharpMask(.8, sharp, 0))
        c.putalpha(im.getchannel('A'))
        im = c
    return im


def Save(cells, name, w, h, across=1, clear=(0, 0, 0), sharpen=True):
    for suffix, by, sharp in SIZES:
        cw, ch = w // by, h // by
        sheet = Image.new('RGBA', (cw * across, ch * (len(cells) // across)))
        for i, c in enumerate(cells):
            sheet.paste(shrunk(c, cw, ch, sharp if sharpen else 0, clear), (i % across * cw, i // across * ch))
        sheet.save(os.path.join(ROOT, 'Textures', name + suffix + '.tga'), compression=None)


if __name__ == '__main__':
    from make_class_art import LEFT, PX, S, TOP, at
    art = np.asarray(Image.open(os.path.join(HERE, 'hunter_frame.png')).convert('RGBA')).astype(np.float32) / 255
    pre = np.dstack([art[..., :3] * art[..., 3:], art[..., 3]])
    keep, takes = shares(pre)
    pt = S / PX

    def box(q):
        return '{ %.2f, %.2f, %.2f, %.2f }' % (*at(q[0] / PX + LEFT, q[1] / PX + TOP), (q[2] - q[0]) * pt, (q[3] - q[1]) * pt)
    arrow = turned(pre * takes[..., None], SWING[0][1], ARROW)
    Save([arrow], 'HunterArrow', 64, 256)
    print('{ "HunterArrow", %s, 8, swing = { %s } },' % (box(ARROW),
          ', '.join('{ %g, %g }' % (round(b[0] - a[0], 2), round(b[1] - a[1], 2)) for a, b in zip(SWING, SWING[1:]))))
    Save([eyes(art)], 'HunterEyes', 256, 128, clear=(235, 20, 8), sharpen=False)
    print('{ "HunterEyes", %s, 4, glow = 0.12 },' % box(EYES))
