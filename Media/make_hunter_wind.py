"""The Hunter frame's wind (Themes 2.0): four tufts of fur bend at their tips, the arrow swings from its ring, the red eyes glow.
From the repo root: python Media/make_hunter_wind.py       (then make_class_art.py hunter, which calls Cut below)
Textures/HunterFur1.tga to 4 (512x512), ...Small, ...Tiny: 32 pictures, 8 across and 4 down, a loop: the painted fur itself, bent.
Textures/HunterArrow.tga (64x256), ...Small, ...Tiny: the painted arrow, turned by the game. HunterEyes.tga (256x128), ...Small, ...Tiny.
It prints the numbers in points, for Dev/ThemesTwoWarrior.lua. Dev copy only (.pkgmeta).
The claws and the fur round the skull and by the name bar stay still (the user, 2026-12-28).
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
N, W, H = 32, 1536, 1024                      # pictures; hunter_frame.png's size
FURLOOP, AMP = 4., 14                         # seconds a round; pixels a tip leans at most
T = 2 * np.pi
SIZES = (('', 1, 0), ('Small', 2, 40), ('Tiny', 4, 70))     # (sharpened as the frame's own pictures are)
Y, X = np.mgrid[:H, :W].astype(np.float32)
R = np.hypot(X - 397, Y - 543)                # from the ring's middle
# Fur: the outline it moves in; where its root is and how long (from the ring's middle); the way it leans; its place in the gust; its box.
FUR = [([(286, 752), (330, 772), (366, 766), (362, 800), (345, 850), (300, 850), (288, 800)], (222, 75), (1, .08), 0., (260, 736, 376, 862)),
       ([(428, 768), (470, 770), (520, 732), (540, 745), (515, 800), (498, 850), (455, 850), (434, 805)], (222, 75), (1, -.08), .14, (418, 720, 550, 862)),
       ([(186, 484), (186, 520), (172, 528), (172, 566), (182, 640), (160, 655), (80, 640), (80, 545), (128, 508), (146, 486)], (217, 60), (.28, -1), -.15, (70, 474, 196, 666)),
       ([(604, 612), (616, 616), (616, 667), (624, 672), (622, 690), (570, 690), (590, 665)], (222, 45), (.8, .6), .3, (560, 602, 640, 700))]
PIVOT, ARROW = (393, 814), (340, 618, 446, 1010)            # what the arrow hangs from; its box, that in its very middle (the game turns a picture about it)
# The arrow's swing, seconds and degrees (+ to the right). The picture is made at the first, the game turns it from there.
SWING = [(0, -1.5), (1.4, 6), (2.8, -2.5), (4.1, 4.2), (5.5, -2), (6.8, 2.2), (8, -1.5)]
EYES = (268, 270, 524, 398)


def outline(p, blur):
    m = Image.new('L', (W, H))
    ImageDraw.Draw(m).polygon(p, fill=255)
    return nd.gaussian_filter(np.asarray(m) / 255., blur) * np.clip((np.hypot(X - 236, Y - 698) - 88) / 6, 0, 1)       # (never the level's ring)


def shares(pre):
    """What each moving piece takes of the picture, and what the still one keeps. Paint overlaps a little; shadow is shared out, so no line shows."""
    solid = nd.binary_dilation(pre[..., 3] > .85)
    keep, takes = np.ones((H, W)), []
    for p, (root, long), *_ in FUR:
        m = outline(p, 3)
        c = np.clip((m - .05) / .45, 0, 1)
        off = np.where(solid, (R > root + .12 * long) & (m > .3), c)
        keep *= 1 - off
        takes.append(c)
    x0, y0, x1, y1 = 352, 834, 446, 1003
    m = ((X >= x0) & (X < x1) & (Y >= y0) & (Y < y1)).astype(float)
    soft = nd.gaussian_filter(m * np.clip((Y - y0) / 26, 0, 1), 4) * (Y >= y0)
    takes.append(np.where(solid, m * np.clip((Y - y0) / 6, 0, 1), soft))
    keep *= 1 - np.where(solid, m * np.clip((Y - y0 - 8) / 2, 0, 1), soft)
    return keep, takes


def Cut(art):
    """The four tufts and the arrow off the still picture."""
    art[..., 3] *= shares(np.dstack([art[..., :3] * art[..., 3:], art[..., 3]]))[0].astype(np.float32)
    return art


def fur(pre, i, take, k):
    """Tuft i in picture k (premultiplied, the whole canvas's size; only its box counts)."""
    p, (root, long), (vx, vy), place, (x0, y0, x1, y1) = FUR[i]
    z = np.s_[y0:y1, x0:x1]
    far = np.clip((R[z] - root) / long, 0, 1)
    a = T * (k / N - place)
    lean = .35 + .6 * np.sin(a - .5 * far) + .3 * np.sin(2 * a + 1 - 1.4 * far)
    d = AMP * outline(p, 3)[z] * far ** 1.3 * lean * (1 + .35 * np.sin((X[z] * vy + Y[z] * vx) / 9) * far)
    c = [Y[z] - d * vy, X[z] - d * vx]
    return np.dstack([nd.map_coordinates(pre[..., j], c, order=1) for j in range(4)]) * take[z][..., None]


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
    for i in range(4):
        cells = [fur(pre, i, takes[i], k) for k in range(N)]
        for c in cells:
            assert max(c[:, :1, 3].max(), c[:, -1:, 3].max(), c[:1, :, 3].max(), c[-1:, :, 3].max()) < .03, 'tuft %d touches its cell' % (i + 1)
        Save(cells, 'HunterFur%d' % (i + 1), 64, 128, 8)
        print('{ "HunterFur%d", %s, 4 },' % (i + 1, box(FUR[i][4])))
    arrow = turned(pre * takes[4][..., None], SWING[0][1], ARROW)
    Save([arrow], 'HunterArrow', 64, 256)
    print('{ "HunterArrow", %s, 8, swing = { %s } },' % (box(ARROW),
          ', '.join('{ %g, %g }' % (round(b[0] - a[0], 2), round(b[1] - a[1], 2)) for a, b in zip(SWING, SWING[1:]))))
    Save([eyes(art)], 'HunterEyes', 256, 128, clear=(235, 20, 8), sharpen=False)
    print('{ "HunterEyes", %s, 4, glow = 0.12 },' % box(EYES))
