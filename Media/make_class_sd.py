"""The class looks' SD pictures, out of their HD ones in Textures: <name>SD.tga beside <name>.tga (Style/Class/ClassSet.lua, Theme Look).

    python -I Media/make_class_sd.py [shaman] [creature]

Each is brought down to DOTS dots a point of its size on screen, its light and dark put back, in STEPS steps of each color, then spread softly
over a file of the smallest size: the game reads it straight, and it takes a quarter of the memory. The masks (Holes) are shared.
A new class: a line in SETS, with each picture's size in points as Style/Class/ClassKit.lua and Style/Class/ClassFrames.lua have it."""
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
    Paladin=dict(
        Frame=(232.77, 138.76, (256, 128), (.242, .170, .098, .149)), Target=(214.85, 83.9, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(223.4, 224.3, (256, 256)), MapSquare=(226.2, 225.9, (256, 256)),
        ZonePanel=(182.2, 30.3, (256, 64)), CastBar=(231.6, 45.5, (256, 64)), BarEnd=(117.3, 88.4, (128, 128)),
        Halo1=(62.16, 40.71, (64, 64)), Halo2=(63.4, 39.78, (64, 64)), Eyes=(42.27, 22.38, (64, 32)),
        GlintLeft=(17.09, 34.19, (128, 128)), GlintRight=(17.09, 34.19, (128, 128)), Shimmer=(109.39, 109.39, (1024, 512))),
    Hunter=dict(
        Frame=(236.81, 139.69, (256, 128), (.253, .32, .08, .15)), Target=(208.7, 77.38, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(223.4, 225.9, (256, 256)), MapSquare=(229.3, 228.7, (256, 256)),
        ZonePanel=(179.1, 29.3, (256, 64)), CastBar=(252.5, 51.6, (256, 64)), BarEnd=(95, 107.2, (128, 128)),
        Arrow=(16.47, 60.91, (32, 64)), Eyes=(39.78, 19.89, (64, 32))),
    DemonHunter=dict(
        Frame=(229.82, 152.44, (256, 128), (.266, .285, .08, .15)), Target=(207.74, 82.94, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(223.4, 232.1, (256, 256)), MapSquare=(239, 238.4, (256, 256)),
        ZonePanel=(175.7, 27.1, (256, 64)), CastBar=(247.4, 44, (256, 64)), BarEnd=(109.5, 124.8, (128, 128)),
        FireLeft=(22.38, 44.75, (256, 256)), FireRight=(22.38, 44.75, (256, 256)), Eyes=(24.86, 13.05, (32, 16)),
        GlintLow=(38.54, 77.07, (256, 256)), GlintLeft=(21.13, 42.27, (128, 128)), GlintRight=(15.54, 31.08, (128, 128))),
    Evoker=dict(
        Frame=(229.82, 128.66, (256, 128), (.257, .19, .08, .15)), Target=(216.58, 80.26, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(227.1, 226.5, (256, 256)), MapSquare=(228.7, 228.4, (256, 256)),
        ZonePanel=(190.3, 33.1, (256, 64)), CastBar=(250.7, 48.3, (256, 64)), BarEnd=(120.5, 100.6, (128, 128)),
        Mouth=(16.16, 14.61, (16, 16)), EmberCool=(16, 16, (16, 16)), EmberHot=(16, 16, (16, 16)),
        GemRed=(11.19, 11.19, (16, 16)), GemBlue=(10.88, 11.19, (16, 16)), GemGreen=(10.88, 11.5, (16, 16)),
        GemPurple=(10.57, 11.19, (16, 16)), GemOrange=(10.88, 10.88, (16, 16))),
    Mage=dict(
        Frame=(233.55, 111.26, (256, 128)), Target=(221.27, 82.2, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(223.4, 233.4, (256, 256)), MapSquare=(231.2, 237.1, (256, 256)),
        ZonePanel=(183.1, 29.6, (256, 64)), CastBar=(248.4, 46.8, (256, 64)), BarEnd=(107.6, 92.9, (128, 128)),
        Rune1=(5.28, 59.36, (8, 64)), Rune2=(4.66, 60.29, (8, 64)), Rune3=(4.35, 59.67, (8, 64)), Rune4=(4.66, 58.11, (8, 64)),
        Rune5=(4.35, 47.86, (8, 64)), Rune6=(4.66, 44.44, (8, 32)), Rune7=(4.66, 14.61, (8, 16)), Rune8=(6.53, 8.39, (8, 8)),
        Rune9=(5.28, 12.43, (8, 16)), Rune10=(5.28, 13.98, (8, 16)), Rune11=(5.28, 14.3, (8, 16)), Rune12=(5.28, 13.36, (8, 16)),
        Rune13=(5.59, 11.81, (8, 16)), CrystalLeft=(11.81, 17.09, (16, 16)), GlowLeft=(16.47, 22.69, (16, 32)), CrystalBelow=(9.63, 9.94, (8, 8)),
        GlowBelow=(9.63, 10.88, (8, 8)), CrystalDot=(8.08, 6.84, (8, 8)), GlowDot=(9.32, 9.63, (8, 8)), CrystalRight=(12.74, 14.92, (16, 16)),
        GlowRight=(16.16, 22.07, (16, 16)), CrystalChip=(9.01, 8.39, (8, 8)), GlowChip=(9.32, 10.88, (8, 8)), Spark1=(12.43, 12.43, (16, 16)),
        Spark2=(12.43, 12.43, (16, 16)), Spark3=(12.43, 12.43, (16, 16)), Spark4=(12.43, 12.43, (16, 16)), Spark5=(12.43, 12.43, (16, 16)),
        Spark6=(12.43, 12.43, (16, 16)), Spark7=(12.43, 12.43, (16, 16))),
    DeathKnight=dict(
        Frame=(229.97, 104.27, (256, 128), (.265, .34, .075, .18)), Target=(210.82, 78.34, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(224, 227.8, (256, 256)), MapSquare=(225.9, 229.6, (256, 256)),
        ZonePanel=(184.7, 32.1, (256, 64)), CastBar=(229.8, 52.7, (256, 64)), BarEnd=(84.1, 113.3, (128, 128)),
        FrostLeft=(12.43, 24.86, (128, 128)), FrostRight=(12.43, 24.86, (128, 128))),       # (its mist and flakes are coarse as they are)
    Priest=dict(
        Frame=(226.24, 141.4, (256, 128), (.263, .22, .08, .15)), Target=(211.78, 81.6, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(224, 224.6, (256, 256)), MapSquare=(226.2, 226.5, (256, 256)),
        ZonePanel=(182.8, 27.1, (256, 64)), CastBar=(234.4, 42.9, (256, 64)), BarEnd=(97.6, 121.2, (128, 128)),
        TasselLeft=(15.54, 42.89, (16, 64)), TasselRight=(18.02, 57.8, (32, 64)),
        Glow=(48.48, 28.59, (64, 32)), Mote=(11.19, 11.19, (16, 16))),
    Monk=dict(
        Frame=(233.55, 110.48, (256, 128), (.261, .253, .08, .15)), Target=(223.13, 80.49, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(223.4, 225, (256, 256)), MapSquare=(226.2, 226.8, (256, 256)),
        ZonePanel=(181, 27.1, (256, 64)), CastBar=(252.5, 50.1, (256, 64)), BarEnd=(113.4, 85.7, (128, 128)),
        FeathersLeft=(53.45, 60.91, (512, 256)), FeathersLeftRest=(53.45, 60.91, (64, 64)),
        FeathersRight=(45.99, 41.33, (512, 128)), FeathersRightRest=(45.99, 41.33, (64, 32)),
        TasselLeft=(16.16, 91.99, (16, 128)), TasselLow=(22.38, 58.43, (32, 64)),
        MistA=(59.05, 59.05, (64, 64)), MistB=(59.05, 59.05, (64, 64)), MistC=(90.12, 90.12, (128, 128))),
    Rogue=dict(
        Frame=(226.71, 125.24, (256, 128), (.26, .19, .08, .15)), Target=(219.25, 82.82, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(223.7, 226.2, (256, 256)), MapSquare=(226.5, 229.3, (256, 256)),
        ZonePanel=(181, 29.6, (256, 64)), CastBar=(254.6, 62.4, (256, 64)), BarEnd=(91.9, 110.9, (128, 128)),
        Poison=(9.94, 19.89, (128, 128))),       # (its drop is coarse as it is)
    Warrior=dict(
        Frame=(237.43, 141.09, (256, 128), (.252, .327, .07, .13)), Target=(226.09, 80.03, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(226.5, 225, (256, 256)), MapSquare=(228.4, 227.1, (256, 256)),
        ZonePanel=(186.9, 28.4, (256, 64)), CastBar=(230.3, 45.5, (256, 64)), BarEnd=(120.2, 113.4, (128, 128)),
        FireLeft=(14.92, 29.83, (128, 128)), FireRight=(14.92, 29.83, (128, 128))),       # (its spark is coarse as it is)
    Warlock=dict(
        Frame=(235.26, 109.86, (256, 128), (.258, .16, .08, .15)), Target=(219.46, 87.55, (256, 128)),
        Little=(136, 60, (128, 64), (.129, .703, .062, .14)),
        MapRing=(225.3, 227.8, (256, 256)), MapSquare=(227.4, 232.8, (256, 256)),
        ZonePanel=(179.7, 27.1, (256, 64)), CastBar=(245.1, 43.2, (256, 64)), BarEnd=(79, 95.8, (128, 128)),
        Eyeball=(22.38, 18.65, (32, 32)), Iris=(22.38, 18.65, (32, 32)), Pupil=(22.38, 18.65, (32, 32)), Blink=(22.38, 18.65, (256, 128)),
        GlowEyes=(31.7, 18.96, (32, 16)), GlowLeft=(13.67, 30.15, (16, 32)), GlowRight=(17.71, 42.27, (16, 32)), CrackLight=(13.98, 19.58, (16, 16)),
        EyeFireLeft=(16.16, 19.89, (128, 128)), EyeFireRight=(16.16, 19.89, (128, 128)), FlareLeft=(16.16, 19.89, (128, 128)), FlareRight=(16.16, 19.89, (128, 128)),
        CrackFireLeft=(6.06, 12.12, (64, 64)), CrackFireRight=(6.06, 12.12, (64, 64))),
    # (No class's: they go with whichever is on. The face: the dragon's head.)
    Creature=dict(
        Normal=(228.54, 105.57, (256, 128)), Little=(136, 60, (128, 64)),
        **{rank: (228.54, 105.57, (256, 128), (.585, .16, .085, .17)) for rank in ('Rare', 'RareElite', 'Elite')}))
# A line for each class: its sheets (8 by 4 pictures); what is laid over the art, ending softly in it (its edge isn't made hard); what is light added
# over the art (only coarser). By name, or how the name begins.
SHEETS = dict(
    Monk=('FeathersLeft', 'FeathersRight'),
    Warrior=('FireLeft', 'FireRight'),
    DeathKnight=('FrostLeft', 'FrostRight'),
    DemonHunter=('FireLeft', 'FireRight', 'GlintLow', 'GlintLeft', 'GlintRight'),
    Shaman=('RockLeft', 'RockRight', 'LavaLeft', 'LavaRight'),
    Druid=('Leaf',),
    Paladin=('GlintLeft', 'GlintRight', 'Shimmer'),
    Warlock=('Blink', 'EyeFireLeft', 'EyeFireRight', 'FlareLeft', 'FlareRight', 'CrackFireLeft', 'CrackFireRight'),
    Rogue=('Poison',),
)
SOFT = dict(
    Warrior=('Fire',),
    DeathKnight=('Frost',),
    DemonHunter=('Fire', 'Glint', 'Eyes'),
    Shaman=('Lava',),
    Paladin=('Glint', 'Shimmer', 'Eyes'),
    Warlock=('EyeFire', 'Flare', 'CrackFire'),
    Rogue=('Poison',),
)
GLOWS = dict(
    Monk=('Mist',),
    Priest=('Glow', 'Mote'),
    Mage=('Rune', 'Glow', 'Spark'),      # (the runes' slices fade into each other: made harder, their seams show)
    Hunter=('Eyes',),
    Evoker=('Gem', 'Ember', 'Mouth'),
    Shaman=('Gem', 'Bolt'),
    Druid=('Gem', 'Moon'),
    Paladin=('Halo',),
    Warlock=('Glow', 'CrackLight', 'Iris'),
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
