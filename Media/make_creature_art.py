"""Themes 2.0's creature frames for your target and focus: the user's own dragon (2026-12-29: gold for an elite and a boss, silver for a
rare elite, silver without its wing for a rare, none for a normal one) on the Paladin's plain ring and rails (make_class_plain.py), silver ones
for a normal one. Media/creature_elite.png and creature_rare.png are the paintings, on the target's side already (1248x832).
From the repo root: python Media/make_creature_art.py
Textures/Creature{Normal,Rare,RareElite,Elite}{Small,Tiny}.tga (512x256, 256x128): clear where the face, the bars and the name strip go.
Textures/CreatureHoles.tga: the face and bars, one for all. Textures/CreatureStrip.tga (256x32): the name strip, gray, tinted by its side.
It prints the boxes in points, for Style/Class/ClassFrames.lua. Dev copy only (.pkgmeta).
"""
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

import make_class_art as A
import make_class_plain as M

HERE = os.path.dirname(os.path.abspath(__file__))
# The ring's middle, the level's; dark ground under the level's number.
RX, RY, LX, LY = 894.6, 440.4, 1024.6, 568
v, u = np.mgrid[:832, :1248]
r, r2 = np.hypot(u - RX, v - RY), np.hypot(u - LX, v - LY)
painted = lambda n: np.asarray(Image.open(os.path.join(HERE, n)).convert('RGB')).astype(np.float32)
E, RR = painted('creature_elite.png'), painted('creature_rare.png')

pic, holes, name = M.make('paladin', ((.09, .09, .10), (.04, .04, .05)))
A.bevel(pic, holes)


def lay(x):          # (the player's side at 1536 -> the target's at 1248)
    x = np.asarray(x, np.float32)
    f = np.zeros_like(x)
    f[:, :1536 - 39] = x[:, ::-1][:, 39:]
    ch = f[..., None] if f.ndim == 2 else f
    o = np.dstack([np.asarray(Image.fromarray(ch[..., i]).resize((1248, 832), Image.LANCZOS)) for i in range(ch.shape[2])])
    return o if f.ndim == 3 else o[..., 0]


pre = lay(np.dstack([pic[..., :3] * pic[..., 3:], pic[..., 3]])).clip(0, 1)
H = {k: lay(h.astype(np.float32)) > .5 for k, h in holes.items()}


def ring(x, y):
    return np.dstack([nd.map_coordinates(pre[..., i], [y, x], order=1) for i in range(4)])


# Where the Paladin's plate lay on the ring: the ring's own left side, mirrored. The level's ring: the big one, small.
_m = np.clip((112 - r2) / 8, 0, 1)[..., None] * (r <= 188)[..., None]
pre = pre * (1 - _m) + ring(2 * 895.2 - u, v) * _m
_k = 149 / 56.
LR = ring(895.2 - abs(u - LX) * _k, RY + (v - LY) * _k)
LR[(r2 > 71) | (r2 < 55)] = 0


def frame(gold):
    """-> the frame (colors 0..255, alpha 0..255), its strip cut out; the strip's own light and where it is."""
    a = pre[..., 3:]
    c = pre[..., :3] / np.maximum(a, 1 / 255)
    lum = (c @ np.array([.4, .45, .15]))[..., None]
    s = (c[..., 2] > c[..., 0] + .02) & (v > 283) & (v < 358) & (u < 830) & (r > 188) & (a[..., 0] > .5)
    s = nd.gaussian_filter(nd.binary_closing(s, iterations=2).astype(np.float32), .8)
    if not gold:
        g = np.clip((c[..., 0] - c[..., 2] - .03) / .12, 0, 1)[..., None] * (r > 158)[..., None]
        c = c * (1 - g) + (lum * np.array([1.12, 1.14, 1.2])) * g
    al = a * (1 - s[..., None])
    al[(r2 < 108) & (r > 187) & (r2 >= 71)] = 0                # (the Paladin's own level plate off, the round one on)
    al[H['face'] & (r2 > 72)] = 0
    far = np.clip(r2 / 60, 0, 1)[..., None]
    disc = np.clip(60 - r2, 0, 1)[..., None]
    c, al = c.clip(0, 1) * (1 - disc) + (np.array([.12, .11, .11]) * (1 - far) + np.array([.04, .04, .045]) * far) * disc, np.maximum(al * (r2 > 62)[..., None], disc)
    k = LR[..., 3:]
    ink = (np.clip(1 - (r2 - 69) / 6, 0, 1) * .6)[..., None] * (r2 > 60)[..., None]
    c = c * (1 - ink) + .03 * ink
    al = np.maximum(al, ink)
    c = c * (1 - k) + LR[..., :3] / np.maximum(k, 1 / 255) * k
    return np.dstack([c * 255, np.maximum(al * (1 - k), k) * 255]), lum[..., 0], s


def put_on(f, src, m):
    a = f[..., 3:] / 255
    o = m + a * (1 - m)
    return np.dstack([(src * m + f[..., :3] * a * (1 - m)) / np.maximum(o, 1 / 255), o * 255])


_t=Image.new('L',(1248*4,832*4),0); _d=ImageDraw.Draw(_t)       # (the three talons over the ring's gold edge, traced)
for q in ([(838,575.5),(841,585),(841,608),(824,608),(826,590),(832,581)],[(851,574),(858,581),(869,595),(869,608),(852,608),(851,588)],[(871,576),(885,581),(899,588),(905,608),(886,608),(880,587)]): _d.polygon([(x*4,y*4) for x,y in q],fill=255)
talon=np.asarray(_t.resize((1248,832),Image.BOX))>127


def dragon(src,test,least=90):
    """-> its mask and its colors, the painting's gray ground taken out of the edge."""
    lab,n=nd.label(abs(src-182).max(2)<10); sz=nd.sum(lab>0,lab,range(1,n+1)); ground=np.isin(lab,[k+1 for k in range(n) if sz[k]>least]); 
    zone=(u>650)&(v>150)&(r2>70)&~((u<768)&(v>415)&(v<547))&~((r<160)&~talon)
    m=test&zone; m=nd.binary_closing(m,iterations=3); lab,n=nd.label(m); sz=nd.sum(m,lab,range(1,n+1)); m=np.isin(lab,[i+1 for i in range(n) if sz[i]>150])
    lab,n=nd.label(~m); sz=nd.sum(~m,lab,range(1,n+1)); m|=np.isin(lab,[i+1 for i in range(n) if sz[i]<260])      # (bright or gray scales inside)
    near=nd.binary_dilation(ground,iterations=1); m=nd.binary_dilation(m,iterations=2)&zone&~near&~ground
    d=nd.distance_transform_edt(~ground); ix_=nd.distance_transform_edt(d<3.2,return_distances=False,return_indices=True); col=src[ix_[0],ix_[1]]; edge=np.clip((3.6-d)/1.2,0,1)[...,None]
    return nd.gaussian_filter(m.astype(np.float32),.55)[...,None],src*(1-edge)+np.minimum(col,src)*edge


gd, E1 = dragon(E, (E[..., 0] - E[..., 2] > 16) & ~((u < 700) & (v > 288) & (v < 300) & (u < 672)), 6)
rd, R1 = dragon(RR, (RR[..., 2] - RR[..., 0] > 9) & ~((u > 991) & (u < 1018) & (v > 303) & (v < 334)))
AT = [0, .12, .3, .5, .75, 1]
SILVER = np.array([[10, 10, 12], [42, 43, 47], [96, 97, 101], [150, 151, 154], [214, 214, 214], [255, 255, 250]], float)
light = lambda x: (x @ np.array([.4, .45, .15])) / 255
silver = lambda x: np.dstack([np.interp(x, AT, SILVER[:, i]) for i in range(3)])
q = np.sort(light(E1)[gd[..., 0] > .5])
low, high = q[len(q) // 100], q[int(len(q) * .985)]


def at(x, y):                 # (pixels to points, on the target's frame)
    a, b = A.at((1496 - x / .8125) / A.PX + A.LEFT, y / .8125 / A.PX + A.TOP)
    return round(232 - a, 2), b


def flat(x0, x1, y0, y1):
    (a, b), (c, d) = at(x0, y0), at(x1, y1)
    return '{ %s, %s, %s, %s }' % (a, b, round(c - a, 2), round(d - b, 2))


if __name__ == '__main__':
    G, lum, s = frame(True)
    N = frame(False)[0]
    ranks = {'Normal': N, 'Rare': put_on(G, silver(light(R1)), rd), 'RareElite': put_on(G, silver(np.clip((light(E1) - low) / (high - low), 0, 1)), gd), 'Elite': put_on(G, E1, gd)}
    seen = np.maximum.reduce([x[..., 3] for x in ranks.values()]) > 5
    y, x = np.where(seen)
    box = (float(x.min() - 3), float(y.min() - 3), float(x.max() + 4), float(y.max() + 4))
    for n, p in ranks.items():
        A.tga(p / 255, (512, 256), 'Creature' + n + 'Small', box, 40)
        A.tga(p / 255, (256, 128), 'Creature' + n + 'Tiny', box, 70)
    wide = (nd.distance_transform_edt(~(H['health'] | H['power'] | H['face'])) < 4) & (r2 > 65)      # (not behind the level: it showed in a fade)
    A.tga(np.dstack([wide.astype(np.float32)] * 4), (512, 256), 'CreatureHoles', box)
    # The strip: its light where it's seen, its rows' own middle light where the frame lies over it.
    y, x = np.where(s > .02)
    sb = (x.min() - 1, y.min() - 1, x.max() + 2, y.max() + 2)
    cell = lum[sb[1]:sb[3], sb[0]:sb[2]]
    on = s[sb[1]:sb[3], sb[0]:sb[2]] > .95
    rows = np.array([np.median(cell[i][on[i]]) if on[i].sum() > 50 else np.nan for i in range(len(cell))])
    ok = np.isfinite(rows)
    rows = np.interp(np.arange(len(rows)), np.where(ok)[0], rows[ok])
    g = np.clip(np.where(on, cell, rows[:, None]) * 2.6, .35, 1.15) / 1.15
    A.tga(np.dstack([g, g, g, np.ones_like(g)]).astype(np.float32), (256, 32), 'CreatureStrip')
    print('art =', flat(box[0], box[2], box[1], box[3]))
    print('strip =', flat(sb[0], sb[2], sb[1], sb[3]))
    for n in ('health', 'power'):
        y, x = np.where(H[n])
        print(n, '=', flat(x.min(), x.max() + 1, y.min(), y.max() + 1))
    print('level', at(LX, LY), 'face', at(RX, RY), 'name y', at(0, 390 * .8125)[1], 'strip middle', at(0, (sb[1] + sb[3]) / 2)[1], 'snout', at(655, 0)[0])
