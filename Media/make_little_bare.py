"""The classes' small frames with no emblem: a creature's in your target's target (the user, 2026-12-31: a creature read as a Druid).

    python Media/make_little_bare.py [Druid ...]      (from the repo root; numpy, Pillow)

Out of the finished ones in Textures (<Class>Little, Tiny, SD, Holes): the emblem's corner is the ring's upper left one turned over, blended in
over two points. <Class>LittleBare, ...Tiny, ...SD, ...Holes. A class's small frame made again: this again after it."""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pack_textures import pack

TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Textures')
CLASSES = 'Warrior Paladin Hunter Rogue Priest Shaman Mage Warlock Druid DeathKnight Monk DemonHunter Evoker'.split()
W, H, MIDDLE = 136, 60, 28.5       # points: the picture, the ring's middle
RIGHT, TOP, SOFT = 28.0, 32.0, 2   # (the corner: left of and under these, all of the emblem in it)


def bare(name, end):
    a = np.asarray(Image.open(os.path.join(TEX, name + 'Little' + end + '.tga')).convert('RGBA'), np.float32) / 255
    h, w = a.shape[:2]
    x, y = (np.arange(w) + .5) / w * W, (np.arange(h) + .5) / h * H
    a = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    row = (2 * MIDDLE - y) / H * h - .5                      # (each row's twin over the ring's middle)
    low = np.floor(row).astype(int)
    part = (row - low)[:, None, None]
    get = lambda r: np.where(((r >= 0) & (r < h))[:, None, None], a[np.clip(r, 0, h - 1)], 0)
    twin = get(low) * (1 - part) + get(low + 1) * part
    m = (np.clip((RIGHT - x) / SOFT + 1, 0, 1)[None] * np.clip((y - TOP) / SOFT + 1, 0, 1)[:, None])[..., None]
    out = a * (1 - m) + twin * m
    al = out[..., 3:]
    rgb = np.where(al > 1 / 255, out[..., :3] / np.maximum(al, 1 / 255), 0)
    return Image.fromarray((np.clip(np.dstack([rgb, al]), 0, 1) * 255 + .5).astype(np.uint8), 'RGBA')


if __name__ == '__main__':
    kb = 0
    for name in sys.argv[1:] or CLASSES:
        for end in ('', 'Tiny', 'SD', 'Holes'):
            path = os.path.join(TEX, name + 'LittleBare' + end + '.tga')
            bare(name, end).save(path, compression=None)
            _, after, wrong = pack(path)
            assert not wrong, (path, wrong)
            kb += after / 1024
    print('%.0f KB' % kb)
