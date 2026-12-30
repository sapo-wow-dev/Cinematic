"""The Death Knight frame's frost (Themes 2.0): two moving curls of cold off the horns, torn mist that sinks off the ice, a flake.
From the repo root: python Media/make_deathknight_frost.py       (then make_class_art.py deathknight, which calls Cut below)
Textures/DeathKnightFrostLeft.tga and ...Right.tga (512x512), ...Small, ...Tiny: 32 pictures, 8 across and 4 down, a loop;
  the right one is mirrored and 14 pictures ahead. DeathKnightMist1.tga, DeathKnightMist2.tga (32x16): white, tinted in the game.
Textures/DeathKnightFlake.tga (4x4): as small as it's drawn.
It prints the numbers in points, for Style/Class/ClassFrames.lua. Dev copy only (.pkgmeta).
"""
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

from make_warrior_fire import ROOT, Save

N, CW, CH = 32, 80, 160                       # pictures; a cell, in deathknight_frame.png's pixels
T = 2 * np.pi
# The painted curls, still ones, as outlines:
CUT={'L':[(192,222),(248,222),(248,250),(242,267),(239,283),(242,286),(242,306),(236,305),(222,299),(206,293),(192,285)],
     'R':[(604,222),(654,218),(654,292),(632,299),(620,302),(611,309),(607,306),(607,289),(610,284),(606,270)]}


def Cut(art):
    """The painted curls off the horns; the moving ones start where they did."""
    m = Image.new('L', (art.shape[1], art.shape[0]))
    for p in CUT.values():
        ImageDraw.Draw(m).polygon(p, fill=255)
    k = nd.gaussian_filter(np.asarray(m) / 255., .7)
    art[..., 3] *= 1 - np.clip(k * 1.6 - .3, 0, 1)
    return art


def wisp(k,ss=2):
    """One picture of a cold curl: from the root (56,140 in its cell) out to the side, up, and off."""
    t=k/N; s=np.linspace(0,1,150)
    e=s-.09*(1-np.exp(-s/.09))
    x=56-31*np.sin(np.pi*s**.62)**1.0*(1-.35*s)-2*s+s**1.2*(15*np.sin(T*(1.0*s-t))+5*np.sin(T*(1.9*s-2*t)+1))
    y=140-e*138
    w=8.8*(.62+.38*np.clip(s/.16,0,1))*np.clip(1-s,0,1)**.75*(1+.3*np.sin(T*(1.6*s-t))*np.clip(s*3,0,1))
    gap=np.exp(-((((s-t*.9-.1+.5)%1-.5)/.06)**2)); w=w*(1-.97*gap*np.clip((s-.42)/.15,0,1))      # a piece lets go and rises
    yy,xx=np.mgrid[:CH*ss,:CW*ss]/ss; f=np.full(xx.shape,-9.); at=np.zeros(xx.shape)
    for i in range(len(s)):
        if w[i]<.35: continue
        v=(1-np.hypot(xx-x[i],yy-y[i])/w[i])*w[i]; b=v>f; f[b]=v[b]; at[b]=s[i]
    a=np.clip(f/2.2+.45,0,1)*np.clip((1.02-at)/.6,0,1)**.6*(.9+.1*np.sin(T*(2*at-t)+xx*.3))
    core=np.clip(f/6.5,0,1)+.12*np.sin(T*(3*at-2*t)+xx*.25)
    c=np.dstack([np.interp(core,[0,.3,.65,1],q) for q in ((84,132,176,226),(178,212,228,246),(222,234,240,250))])/255
    p=np.dstack([c*a[...,None],a]).reshape(CH,ss,CW,ss,4).mean((1,3)); al=p[...,3]
    e=np.clip(nd.gaussian_filter(nd.grey_dilation(al,size=(4,4)),1.1),0,1)*.6; A=al+e*(1-al)
    return np.dstack([p[...,:3]+.02*(e*(1-al))[...,None],A]).astype(np.float32)
def puff(seed):
    """A torn scrap of mist, 64x32, white: the color comes from the tint."""
    r=np.random.default_rng(seed); y,x=np.mgrid[:32,:64]+.5
    n=sum(nd.zoom(r.random((4*2**i,6*2**i)),(32/(4*2**i),64/(6*2**i)),order=3)[:32,:64]*.55**i for i in range(3)); n=(n-n.min())/(n.max()-n.min())
    d=np.hypot((x-32)/30,(y-16-4*np.sin(x/64*T+seed))/11); return np.clip((1-d)*1.6,0,1)**1.1*np.clip(n*1.5-.05,0,1)


# Mist: from x, y; goes dx, dy; wide, high (at its middle size); seconds a round; its place in it; strongest; which.
PUFFS=[(372,768,-26,34,120,58,3.6,0,.95,0),(455,790,6,34,140,60,3.6,.9,.85,1),(510,775,30,38,150,62,3.6,1.8,.95,0),(560,745,40,36,120,54,3.6,2.7,.85,1),(420,790,-16,44,140,56,7.2,2.2,.8,1),(500,785,18,46,150,58,7.2,5.6,.8,0),
       (256,292,-34,-40,70,40,7.2,1.8,.45,0),(594,292,34,-42,70,40,7.2,5.2,.45,1)]
FLAKES=[(372,775,-14,85,3.6,.3),(495,800,8,80,7.2,1.9),(550,765,18,90,3.6,2.3),(600,725,14,80,7.2,5)]


if __name__ == '__main__':
    from make_class_art import LEFT, PX, S, TOP, at
    cells = [wisp(k) for k in range(N)]
    for c in cells:
        assert max(c[:, :1, 3].max(), c[:, -1:, 3].max(), c[:1, :, 3].max(), c[-1:, :, 3].max()) < .03, 'a curl touches its cell'
    Save(cells, 'DeathKnightFrostLeft')
    Save([cells[(k + 14) % N][:, ::-1] for k in range(N)], 'DeathKnightFrostRight')

    def White(a, name):
        Image.fromarray((np.dstack([np.ones_like(a)] * 3 + [a]) * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(ROOT, 'Textures', name + '.tga'), compression=None)
    for i, seed in ((1, 3), (2, 8)):
        White(np.clip(puff(seed).reshape(16, 2, 32, 2).mean((1, 3)), 0, 1), 'DeathKnightMist%d' % i)
    y, x = np.mgrid[:4, :4] + .5
    White(np.clip(1.9 - np.hypot(x - 2, y - 2), 0, 1), 'DeathKnightFlake')
    pt = S / PX
    for x in (242 - 56, 607 + 56 - CW):
        print('curl', at(x / PX + LEFT, (296 - 140) / PX + TOP), round(CW * pt, 2), round(CH * pt, 2))
    for x, y, dx, dy, w, h, per, st, top, i in PUFFS:
        a = at(x / PX + LEFT, y / PX + TOP)
        print('{ "DeathKnightMist%d", %.1f, %.1f, %.1f, %.1f, %.1f, %.1f, %.1f, %.1f, %.2f },' % (i + 1, *a, dx * pt, -dy * pt, w * pt, h * pt, per, (per - 3.4 - st) % per, top))
    for x, y, dx, dy, per, st in FLAKES:
        a = at(x / PX + LEFT, y / PX + TOP)
        print('{ "DeathKnightFlake", %.1f, %.1f, %.1f, %.1f, 2.6, 2.6, %.1f, %.1f, 0.95 },' % (*a, dx * pt, -dy * pt, per, (per - 2.2 - st) % per))
