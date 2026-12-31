"""The name panels of the class target frames, gray, tinted by a creature's side (Style/Class/ClassFrames.lua, PANELS).

    python Media/make_side_panels.py [Druid ...]      (from the repo root; numpy, Pillow)

Reads each class's own panel off Textures/<Class>TargetSmall.tga and TargetSD.tga, its grain kept: Textures/<Class>TargetPanel.tga (256x32) and
<Class>TargetPanelSD.tga (128x16), laid over the frame. A class's target art made again: this again after it. Prints each one's box in points.
The small frames' too (a creature in your target's target): off <Class>LittleBare.tga and its SD, LittleBarePanel (128x16) and LittleBarePanelSD
(64x16), one box for all (LITTLE_BOX). After Media/make_little_bare.py."""
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pack_textures import pack

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
TEX = os.path.join(ROOT, 'Textures')
RING, OVER, TOP = (178, 49), 4, 1.25   # (the ring's middle; the mask's finer steps; the lightest the gray goes, PANELS' colors have it back)
# The panel inside its rails, in points: left, top, bottom, then its right end: the ring's outer edge from its middle, or its own corners.
FIT = dict(
    Warrior=(21.8, 22, 30.8, 36.2), Paladin=(21.7, 19.9, 30.5, 36.0), Hunter=(22.7, 21.7, 30.7, 37.4), Rogue=(21.7, 20, 29.9, 35.8),
    Priest=(22.4, 23.2, 31.7, 34.3), Shaman=(22, 21.8, 29.2, [(147, 21.8), (147.3, 22.5), (147.3, 28.6), (146.8, 29.2)]),
    Mage=(21.7, 22.4, 29, [(148.8, 22.4), (147.2, 26), (147.4, 29)]), Warlock=(22.4, 20, 30.9, [(146.4, 20), (146, 23), (147.6, 25.5), (147, 30.9)]),
    Druid=(24.6, 22.1, 31.8, [(134.6, 22.1), (137.2, 25), (139.3, 28), (140, 30.6), (136, 31.8)]), DeathKnight=(22.3, 22.4, 32.9, 37.6),
    Monk=(21.8, 22.7, 29.7, 36.6), DemonHunter=(23.8, 23.1, 31.6, 37.6), Evoker=(22.4, 24.6, 30.7, [(148.4, 24.6), (144.8, 30.7)]))
# The small frames': the strip's top and bottom, the ring's outer edge from its middle; the right rail is the same on all.
LITTLE = dict(
    Warrior=(6.9, 16.4, 23.1), Paladin=(6.7, 15.2, 22.8), Hunter=(7.2, 17.2, 22.1), Rogue=(5.9, 15.6, 22.4), Priest=(5.9, 14.1, 21.6), Shaman=(6.9, 14.2, 21.8),
    Mage=(6.2, 14.1, 22.8), Warlock=(6.4, 14.1, 22.1), Druid=(6.6, 16.4, 23.0), DeathKnight=(7.8, 14.1, 23.4), Monk=(8.3, 15.5, 23.8), DemonHunter=(7.0, 17.1, 22.4),
    Evoker=(6.9, 16.9, 23.4))
LITTLE_ART, LITTLE_BOX, LITTLE_RING, LITTLE_RIGHT = (-8, -5, 136, 60), (35, 5, 83, 13), (23.5, 23.5), 117.2
LUA = open(os.path.join(ROOT, 'Style', 'Class', 'ClassFrames.lua'), encoding='utf-8').read()


def art_of(name):
    m = re.search(r'local %s = \{\s*aim = \{ art = \{ ([^}]+) \}' % name.upper(), LUA)
    return [float(v) for v in m.group(1).split(',')]


def box_of(name):
    left, top, bottom, end = FIT[name]
    if isinstance(end, list):
        right = max(p[0] for p in end)
    else:  # (the ring's edge is furthest right at the panel's top)
        right = RING[0] - max(0, end ** 2 - (RING[1] - top) ** 2) ** .5
    return [round(v, 2) for v in (left - 1, top - 1, right - left + 2, bottom - top + 2)]


def panel(path, art, box, top, bottom, size, inside):
    (ax, ay, aw, ah), (bx, by, bw, bh) = art, box
    im = Image.open(path).convert('RGBA')
    sx, sy = im.width / aw, im.height / ah
    w, h = size[0] * OVER, size[1] * OVER
    a = np.asarray(im.transform((w, h), Image.AFFINE, (bw / w * sx, 0, (bx - ax) * sx, 0, bh / h * sy, (by - ay) * sy), Image.BICUBIC), np.float32)
    px, py = (np.arange(w) + .5) / w * bw + bx, (np.arange(h) + .5) / h * bh + by
    m = inside(px, py[:, None])
    light = a[..., :3] @ np.array([.35, .45, .2]) / 255
    g = np.clip(.92 + (light / np.median(light[m]) - 1) * .45, .3, 1.35)
    g = g * np.interp((py - top) / (bottom - top), [0, .22, .8, 1], [.62, .95, 1.04, .84])[:, None]
    for y in range(h):  # (past the panel's edge its own last gray: no rail and no black drawn into it as it's made smaller)
        on = np.where(m[y])[0]
        if len(on):
            g[y, :on[0]], g[y, on[-1] + 1:] = g[y, on[0]], g[y, on[-1]]
    rows = np.where(m.any(1))[0]
    g[:rows[0]], g[rows[-1] + 1:] = g[rows[0]], g[rows[-1]]
    small = lambda v: v.reshape(size[1], OVER, size[0], OVER).mean((1, 3))
    g, m = np.clip(small(g) / TOP, 0, 1), small(m.astype(np.float32))
    return Image.fromarray((np.dstack([g, g, g, m]) * 255 + .5).astype(np.uint8), 'RGBA')


def big(name, source, size):
    left, top, bottom, end = FIT[name]
    box = box_of(name)

    def inside(px, py):
        if not isinstance(end, list):
            return (px >= left) & (py >= top) & (py <= bottom) & (np.hypot(px - RING[0], py - RING[1]) >= end)
        w, h = len(px), len(py)
        m = Image.new('L', (w, h))
        q = lambda x, y: ((x - box[0]) / box[2] * w, (y - box[1]) / box[3] * h)
        ImageDraw.Draw(m).polygon([q(left, top), *[q(*p) for p in end], q(left, bottom)], fill=1)
        return np.asarray(m) > 0
    return panel(os.path.join(TEX, name + source), art_of(name), box, top, bottom, size, inside)


def little(name, source, size):
    top, bottom, ring = LITTLE[name]
    x, y = LITTLE_RING
    return panel(os.path.join(TEX, name + source), LITTLE_ART, LITTLE_BOX, top, bottom, size,
                 lambda px, py: (px > x) & (px <= LITTLE_RIGHT) & (py >= top) & (py <= bottom) & (np.hypot(px - x, py - y) >= ring))


if __name__ == '__main__':
    for name in sys.argv[1:] or FIT:
        kb = 0
        for draw, source, size, to in (
                (big, 'TargetSmall.tga', (256, 32), 'TargetPanel'), (big, 'TargetSD.tga', (128, 16), 'TargetPanelSD'),
                (little, 'LittleBare.tga', (128, 16), 'LittleBarePanel'), (little, 'LittleBareSD.tga', (64, 16), 'LittleBarePanelSD')):
            path = os.path.join(TEX, name + to + '.tga')
            draw(name, source, size).save(path, compression=None)
            _, after, wrong = pack(path)
            assert not wrong, (path, wrong)
            kb += after / 1024
        print('%-12s panel = { %s }, %.1f KB' % (name, ', '.join('%g' % v for v in box_of(name)), kb))
