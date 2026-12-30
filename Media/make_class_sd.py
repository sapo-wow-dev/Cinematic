"""The class looks' SD pictures, out of their HD ones in Textures: <name>SD.tga beside <name>.tga (Dev/ClassSet.lua, Theme Look).

    python -I Media/make_class_sd.py [shaman] [creature]

Each is brought down to DOTS dots a point of its size on screen, its light and dark put back, in STEPS steps of each color, then spread softly
over a file of the smallest size: the game reads it straight, and it takes a quarter of the memory. The masks (Holes) are shared.
A new class: a line in SETS, with each picture's size in points as Dev/ThemesTwoKit.lua and Dev/ThemesTwoWarrior.lua have it."""
import os
import sys

import numpy as np
import scipy.ndimage as nd
from PIL import Image

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'Textures')
DOTS, STEPS = .72, 22
FACE = 1.02     # (an animal's face on the frame: its eyes are two dots across, and gone at DOTS)

# name: (points wide, high, file's size[, the face: its middle and half size, in parts of the picture]). sheets: 8 by 4 pictures each.
SETS = dict(
    Shaman=dict(
        Frame=(229.82, 138.29, (256, 128), (.249, .258, .073, .141)),
        Target=(224.64, 74.11, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(225.3, 226.5, (256, 256)), MapSquare=(227.1, 229.3, (256, 256)),
        ZonePanel=(183.1, 30.6, (256, 64)), CastBar=(230, 47.8, (256, 64)), BarEnd=(90.5, 99.8, (128, 128)),
        RockLeft=(25.79, 32.01, (256, 128)), RockRight=(25.79, 32.01, (256, 128)),
        LavaLeft=(28.59, 27.97, (256, 128)), LavaRight=(28.9, 27.66, (256, 128)),
        ChipTop=(11.81, 14.92, (16, 16)), ChipLeft=(10.57, 9.32, (16, 16)), ChipRight=(13.05, 12.12, (16, 16)),
        Gem1=(16.16, 16.78, (16, 16)), Gem2=(16.16, 16.78, (16, 16)), Gem3=(18.02, 18.02, (32, 32)), Gem4=(18.02, 18.02, (32, 32)),
        Gem5=(16.16, 21.44, (16, 32)),
        BoltRight0=(25.17, 17.09, (32, 16)), BoltRight1=(26.11, 18.96, (32, 32)), BoltRight2=(27.35, 28.59, (32, 32)),
        BoltRight3=(25.17, 21.13, (32, 32)), BoltLeft3=(18.65, 24.86, (32, 32)), BoltLeft4=(27.35, 18.65, (32, 32))),
    Druid=dict(
        Frame=(232.77, 129.75, (256, 128)), Target=(210.43, 81.6, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(227.1, 228.4, (256, 256)), MapSquare=(230.6, 232.1, (256, 256)),
        ZonePanel=(185.8, 36.3, (256, 64)), CastBar=(246.1, 52.1, (256, 64)), BarEnd=(149.1, 97.3, (128, 128)),
        Leaf=(25.48, 50.66, (256, 256)), VineLeft=(24.24, 41.64, (32, 64)), VineRight=(24.86, 28.49, (32, 32)),
        Moon=(35.43, 36.05, (32, 32)), Gem=(24.55, 23, (32, 32))),
    Warrior=dict(
        Frame=(237.43, 141.09, (256, 128), (.252, .327, .07, .13)), Target=(226.09, 80.03, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(226.5, 225, (256, 256)), MapSquare=(228.4, 227.1, (256, 256)),
        ZonePanel=(186.9, 28.4, (256, 64)), CastBar=(230.3, 45.5, (256, 64)), BarEnd=(120.2, 113.4, (128, 128)),
        FireLeft=(14.92, 29.83, (128, 128)), FireRight=(14.92, 29.83, (128, 128))),       # (its spark is coarse as it is)
    # (No class's: they go with whichever is on. The face: the dragon's head.)
    Creature=dict(
        Normal=(228.54, 105.57, (256, 128)), Little=(136, 60, (128, 64)),
        **{rank: (228.54, 105.57, (256, 128), (.585, .16, .085, .17)) for rank in ('Rare', 'RareElite', 'Elite')}))
# A line for each class: its sheets (8 by 4 pictures); what is laid over the art, ending softly in it (its edge isn't made hard); what is light added
# over the art (only coarser). By name, or how the name begins.
SHEETS = dict(
    Warrior=('FireLeft', 'FireRight'),
    Shaman=('RockLeft', 'RockRight', 'LavaLeft', 'LavaRight'),
    Druid=('Leaf',),
)
SOFT = dict(
    Warrior=('Fire',),
    Shaman=('Lava',),
)
GLOWS = dict(
    Shaman=('Gem', 'Bolt'),
    Druid=('Gem', 'Moon'),
)
FROM = dict(Target='TargetSmall', Normal='NormalSmall', Rare='RareSmall', RareElite='RareEliteSmall', Elite='EliteSmall')


def sized(a, w, h, how):
    return np.dstack([np.asarray(Image.fromarray(a[..., i].astype(np.float32)).resize((w, h), how)) for i in range(4)]).clip(0, 1)


def coarse(a, w, h, dots, glow, soft=False):
    a = sized(a, max(round(w * dots), 4), max(round(h * dots), 4), Image.BOX)
    if glow:
        return a
    al = a[..., 3:]
    c = np.where(al > .05, a[..., :3] / np.maximum(al, .05), 0)
    at = nd.distance_transform_edt(al[..., 0] < .35, return_distances=False, return_indices=True)
    c = c[at[0], at[1]]                                                                     # (an edge's own color: from just inside it)
    c = (c + (c - np.dstack([nd.gaussian_filter(c[..., i], .9) for i in range(3)])) * .7).clip(0, 1)
    gray = (c @ np.array([.299, .587, .114]))[..., None]
    c = np.round((gray + (c - gray) * 1.14).clip(0, 1) * STEPS) / STEPS
    al = al if soft else np.clip((al - .2) * 1.6, 0, 1)
    return np.dstack([c * al, al])


def one(a, w, h, size, face=None, glow=False, soft=False):
    out = sized(coarse(a, w, h, DOTS, glow, soft), *size, Image.BILINEAR)
    if face:
        fine = sized(coarse(a, w, h, FACE, glow), *size, Image.BILINEAR)
        y, x = np.mgrid[:size[1], :size[0]]
        far = np.hypot(((x + .5) / size[0] - face[0]) / face[2], ((y + .5) / size[1] - face[1]) / face[3])
        m = np.clip(1.6 - far * 1.25, 0, 1)[..., None]
        out = out * (1 - m) + fine * m
    return out


def make(title):
    total = 0
    for name, (w, h, size, *face) in SETS[title].items():
        a = np.asarray(Image.open(os.path.join(HERE, title + FROM.get(name, name) + '.tga')).convert('RGBA'), np.float32) / 255
        a = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
        glow, soft = name.startswith(GLOWS.get(title, ())), name.startswith(SOFT.get(title, ()))
        if name in SHEETS.get(title, ()):
            tall, wide, cell = a.shape[0] // 4, a.shape[1] // 8, (size[0] // 8, size[1] // 4)
            out = np.vstack([np.hstack([one(a[r * tall:(r + 1) * tall, c * wide:(c + 1) * wide], w, h, cell, soft=soft) for c in range(8)]) for r in range(4)])
        else:
            out = one(a, w, h, size, face[0] if face else None, glow)
        al = out[..., 3:]
        c = np.clip(out[..., :3] / np.maximum(al, 1 / 255), 0, 1) * (al > 1 / 255)
        Image.fromarray((np.dstack([c, al]) * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(HERE, title + name + 'SD.tga'), compression=None)
        total += size[0] * size[1] * 4
    print('%s: %d pictures, %.2f MB' % (title, len(SETS[title]), total / 2 ** 20))


if __name__ == '__main__':
    for key in sys.argv[1:] or [title.lower() for title in SETS]:
        make(next(title for title in SETS if title.lower() == key))
