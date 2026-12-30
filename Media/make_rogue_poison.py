"""The Rogue frame's poison (Themes 2.0): one drip that swells, stretches, lets go and springs back, and the drop that falls off it.
From the repo root: python Media/make_rogue_poison.py       (then make_class_art.py rogue, which calls Cut below)
Textures/RoguePoison.tga (512x512), ...Small, ...Tiny: 32 pictures, 8 across and 4 down, a loop; the three drips share it, each at its
  own place in it. Textures/RoguePoisonDrop.tga (4x8): as small as it's drawn.
It prints the numbers in points, for Style/Class/ClassFrames.lua. Dev copy only (.pkgmeta).
"""
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

from make_warrior_fire import ROOT, Save

N, CW, CH = 32, 64, 128                       # pictures; a cell, in rogue_frame.png's pixels
LET, ROOTY = .72, 12                          # where in its round a drip lets go; its root in the cell
LIFE = .75                                    # seconds a drop falls
# The painted drips, still ones, as outlines: the two lower blades', the upper left one's.
CUT = {'A': [(110, 832), (137, 832), (139, 906), (105, 906)], 'B': [(641, 832), (667, 832), (670, 903), (636, 903)],
       'C': [(34, 350), (41, 350), (65, 377), (65, 413), (34, 413)]}
# A drip: its root x, y; size; seconds a round; its place in it at the start; how far its drop falls.
DRIPS = [(123.5, 822, 1, 4, 0, 105), (653.5, 822, 1, 4, 2.3, 105), (51, 352, .86, 6, 3.4, 95)]
# Two short painted drips let a drop go too: from x, y; size; seconds a round; when; how far.
SMALL = [(157.5, 846, .72, 12, 1.9, 85), (629, 842, .72, 12, 8.1, 85)]


def Cut(art):
    """The three painted drips off; where they hung, the goo's dark edge and soft shadow made anew."""
    m = Image.new('L', (art.shape[1], art.shape[0]))
    for p in CUT.values():
        ImageDraw.Draw(m).polygon(p, fill=255)
    m = np.asarray(m) > 0
    a = art[..., 3]
    paint = nd.binary_opening((a > .9) & (art[..., :3].max(-1) > .2) & ~m)          # the painted part that stays
    zone, z = nd.binary_dilation(m, iterations=9), np.s_[330:940, 0:720]
    near = nd.distance_transform_edt(~paint[z])
    soft = (a[z] < .4) & ~m[z] & (near > 6)                                         # shadow only

    def blur(q):
        return nd.gaussian_filter(q.astype(float), 9)
    shade = np.clip(blur(a[z] * soft) / np.maximum(blur(soft), 1e-4) * (blur(soft) > 1e-3), 0, .4)
    inside, out = m[z], art[z].copy()
    out[..., 3] = np.where(inside, np.maximum(np.clip((5.6 - near) / 1.4, 0, 1), shade), out[..., 3])
    out[..., :3] = np.where(inside[..., None], .02, out[..., :3])
    # (The cut's own rim: old outline bits beside it that lead nowhere.)
    rim = zone[z] & ~inside & (art[z][..., :3].max(-1) < .2) & (near > 5)
    out[..., 3] = np.where(rim, np.minimum(out[..., 3], shade), out[..., 3])
    art[z] = out
    return art


def ease(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


RAMP = ([0, .22, .55, .85, 1], ((40, 96, 122, 170, 214), (74, 150, 190, 226, 246), (4, 6, 8, 30, 96)))


def paint(f, spot):
    """Green goo from a depth (0 its edge) and a light spot. Premultiplied."""
    a = np.clip(f + .5, 0, 1)
    core = np.clip(np.clip(f / 7.5, 0, 1) * .8 + spot, 0, 1)
    c = np.dstack([np.interp(core, RAMP[0], q) for q in RAMP[1]]) / 255
    return np.dstack([c * a[..., None], a])


def edge(p, k=.85):
    """The art's dark edge round it."""
    al = p[..., 3]
    e = np.clip(nd.gaussian_filter(nd.grey_dilation(al, size=(5, 5)), 1.), 0, 1) * k
    return np.dstack([p[..., :3] + .02 * (e * (1 - al))[..., None], al + e * (1 - al)]).astype(np.float32)


def drip(k, ss=3):
    """One picture of a drip: it swells, stretches, lets go at LET, springs back."""
    t = k / N
    yy, xx = np.mgrid[:CH * ss, :CW * ss] / ss
    x, d = xx - CW / 2, yy - ROOTY
    if t < LET:
        g = ease(t / LET) ** 1.25
        L, R, neck, pinch = 24 + 58 * g, 5.2 + 3.9 * ease(t / LET * 1.2), 5 - 2.6 * g, ease((t - LET + .12) / .12)
    else:
        b = (t - LET) / (1 - LET)
        L, R, neck, pinch = 24 + 34 * np.exp(-5 * b) * np.cos(7 * b), 3.2 + 2 * ease(b), 4.2 + .8 * b, 0
    r = neck + 4.2 * np.exp(-np.clip(d - 4, 0, None) / 6)
    r = r * (1 - .72 * pinch * np.exp(-((d - (L - R * 2.1)) / 9) ** 2))
    f = np.where((d < L) & (d >= -6), r - np.abs(x), -9)
    f = np.minimum(f, d + 7)
    by = d - L
    bead = R - np.hypot(x, np.where(by < 0, by * .72, by))
    h = np.clip(.5 + .5 * (bead - f) / 5, 0, 1)
    f = f * (1 - h) + bead * h + 5 * h * (1 - h) * .55                               # run into each other
    spot = np.exp(-((x + R * .32) / 1.9) ** 2 - ((by - R * .05) / 3.1) ** 2) + .35 * np.exp(-((x + 1.2) / 1.3) ** 2) * np.clip(d / 12, 0, 1) * (d < L - R)
    p = paint(f, spot).reshape(CH, ss, CW, ss, 4).mean((1, 3)) * ease((np.arange(CH) - 2) / 17)[:, None, None]
    w = np.clip((np.arange(CH) - ROOTY - 6) / 8, 0, 1)[:, None, None]
    return (p * (1 - w) + edge(p) * w).astype(np.float32)


def drop(ss=6):
    """The drop, 16x32."""
    yy, xx = np.mgrid[:32 * ss, :16 * ss] / ss
    x, y, R = xx - 8, yy - 20, 5.6
    f = np.where(y > 0, R - np.hypot(x, y), (R * np.clip(1 + y / 15, 0, 1) ** .8 - np.abs(x)) * .9)
    return edge(paint(f * 1.2, np.exp(-((x + 1.8) / 1.7) ** 2 - ((y - .5) / 2.6) ** 2)).reshape(32, ss, 16, ss, 4).mean((1, 3)), .7)


if __name__ == '__main__':
    from make_class_art import LEFT, PX, S, TOP, at
    cells = [drip(k) for k in range(N)]
    for c in cells:
        assert max(c[:, :1, 3].max(), c[:, -1:, 3].max(), c[:1, :, 3].max(), c[-1:, :, 3].max()) < .03, 'a drip touches its cell'
    Save(cells, 'RoguePoison')
    p = drop().reshape(8, 4, 4, 4, 4).mean((1, 3))
    a = p[..., 3:]
    c = np.where(a > .02, p[..., :3] / np.maximum(a, .02), np.array([96, 150, 6]) / 255)     # (green in the clear corners too: they're blended in)
    Image.fromarray((np.clip(np.dstack([c, a]), 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(ROOT, 'Textures', 'RoguePoisonDrop.tga'), compression=None)
    pt = S / PX

    def fall(x, y, size, far):
        u, v = at(x / PX + LEFT, y / PX + TOP)
        return '"RoguePoisonDrop", %.1f, %.1f, 0, %.1f, %.1f, %.1f' % (u, v, -far * pt, 20 * size * pt, 40 * size * pt)
    for x, y, s, per, st, far in DRIPS:
        a = at((x - CW / 2 * s) / PX + LEFT, (y - ROOTY * s) / PX + TOP)
        print('{ "RoguePoison", { %.2f, %.2f, %.2f, %.2f }, %g, %g, { %s, %.2f, 0, 1 } },' % (*a, CW * s * pt, CH * s * pt, per, st, fall(x, y + 80 * s, s, far), LET * per + LIFE))
    for x, y, s, per, st, far in SMALL:
        print('{ %s, %g, %.2f, 1 },' % (fall(x, y, s, far), per, (per - LIFE - st) % per))
