"""The Warrior frame's fire (Themes 2.0): two moving flames and a spark, drawn by us in the painted flames' own colors.
From the repo root: python Media/make_warrior_fire.py       (then make_class_art.py warrior, which calls Cut below)
Textures/WarriorFireLeft.tga and WarriorFireRight.tga (512x512), ...Small (256x256), ...Tiny (128x128): 32 pictures, 8 across
  and 4 down, a loop; the right one is mirrored and 13 pictures ahead, so the two are never in step.
Textures/WarriorSpark.tga (4x4): a soft round spark, as small as it's drawn (16x16 came out as dashes, run q6dc3).
It prints the flames' boxes in points, for Style/Class/ClassFrames.lua. Dev copy only (.pkgmeta).
"""
import os

import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N, CW, CH = 32, 96, 192                       # pictures; a cell, in warrior_frame.png's pixels
BASE = 276                                    # the flames' foot there, and their middles:
MIDDLES = (226, 564)


def Cut(art):
    """The painted flames off the frame, the glow they burn from left: the moving ones' feet cover the cut."""
    y, x = np.mgrid[:art.shape[0], :art.shape[1]]
    for middle, x0, x1 in ((226, 176, 258), (564, 533, 613)):
        keep = np.clip((y - 238 - np.clip(((x - middle) / 30) ** 2 * 18, 0, 20)) / 5, 0, 1)
        off = (x >= x0) & (x < x1) & (y > 105)
        art[..., 3] = np.where(off, art[..., 3] * keep, art[..., 3])
    return art


rng=np.random.default_rng(7)
def tile(ny,nx):              # smooth noise that repeats, so the loop closes
    a=rng.random((ny,nx)); b=nd.zoom(np.tile(a,(3,3)),(32,32),order=3,mode='grid-wrap',grid_mode=True)[ny*32:2*ny*32,nx*32:2*nx*32]
    b-=b.min(); return b/b.max()
BIG,FINE=tile(3,6),tile(5,8)
def look(n,y,x): return nd.map_coordinates(n,[y*n.shape[0],x*n.shape[1]],order=1,mode='grid-wrap')
RAMP=np.array([[0,150,36,6],[.12,214,72,6],[.3,250,104,2],[.5,255,138,0],[.68,255,176,4],[.85,255,214,20],[1,255,244,70]],float)
def cell(k,ss=2):
    t=k/N; T=2*np.pi
    y,x=np.mgrid[:CH*ss,:CW*ss]/ss
    h=(CH-14-y)/150                              # 0 the base, 1 where the painted tip was
    p=np.clip(h,0,1.3)
    cx=48+p*(15*np.sin(T*(1.05*p-t)+.6)+7*np.sin(T*(1.9*p-2*t)))*np.clip(1.25-.35*p,0,1)
    w=30*(.8*np.clip(1-p/.62,0,1)**.8+.27*np.clip(1-p/1.12,0,1)**.55)*(1+.3*np.clip(p*2,0,1)*np.sin(T*(1.7*p-2*t)+1))+.01
    # torn licks: a lobe climbs each side in turn, and lets go near the top
    u=(x-cx)
    lick=np.full(x.shape,-9.)
    for i,(s0,ph) in enumerate(((1,0),(-1,.37),(1,.62),(-1,.85))):
        r=(t+ph)%1; q=.12+.62*r                    # its height now
        size=np.sin(np.pi*r)**.8
        lean=s0*(13+13*r)*size
        d=((p-q)/.17)
        body=np.clip(1-np.abs(d),0,1)
        mid=cx+lean*np.clip(d*.5+.5,0,1)**1.3
        ww=9*size*(1-np.clip(d*.5+.5,0,1))**.7*np.clip(d*3+3,0,1)+.01
        lick=np.maximum(lick,np.where((body>0)&(ww>.4),(1-np.abs(x-mid)/ww)*np.minimum(1,ww/9),-9))
    u=u/w
    n=.55*look(BIG,h*.75-t,x/110)+.45*look(FINE,h*1.1-2*t,x/90+.3)
    f=1-np.abs(u)**1.6+(n-.5)*(.5+1.5*np.clip(p,0,.8))-.12*p
    f=np.maximum(f,lick*.8)
    f=np.where(h<0,f-(h*9)**2,f)
    a=np.clip(f*np.maximum(w,6)/2+.5,0,1)*np.clip((h+.07)/.13,0,1)*np.clip((1.11-h)/.03,0,1)
    heat=np.clip(.16+f*.62*(1.25-.85*p)+(n-.5)*.35,0,1)
    core=np.exp(-((x-cx-5*np.sin(T*(1.6*h-t)))/9)**2-((h-.14)/.24)**2); heat=np.clip(heat*.86+core*.42,0,1)
    heat=heat*.55+.45*(np.floor(heat*6)+np.clip((heat*6%1)*4,0,1))/6     # brush steps, like the paint
    c=np.dstack([np.interp(heat,RAMP[:,0],RAMP[:,i]) for i in (1,2,3)])/255
    a3=np.dstack([c*a[...,None],a])
    a3=a3.reshape(CH,ss,CW,ss,4).mean((1,3))
    # the painted art's dark edge, softer near the base where it sits on the gold
    al=a3[...,3]; hh=(CH-14-np.arange(CH))/150
    edge=np.clip(nd.gaussian_filter(nd.grey_dilation(al,size=(5,5)),1.1),0,1)*(.8*np.clip((hh-.08)/.15,0,1))[:,None]
    A=al+edge*(1-al); return np.dstack([a3[...,:3]+0.02*(edge*(1-al))[...,None],A])   # premultiplied


def Save(cells, name):
    for suffix, w in (('', 64), ('Small', 32), ('Tiny', 16)):
        sheet = np.zeros((4 * 2 * w, 8 * w, 4), np.float32)
        for i, c in enumerate(cells):       # (each cell shrunk alone: nothing of the next one bleeds in)
            p = np.dstack([np.asarray(Image.fromarray(c[..., k].astype(np.float32)).resize((w, 2 * w), Image.LANCZOS)) for k in range(4)])
            y, x = i // 8 * 2 * w, i % 8 * w
            sheet[y:y + 2 * w, x:x + w] = p
        a = np.clip(sheet[..., 3:], 0, 1)
        c = np.clip(sheet[..., :3] / np.maximum(a, 1 / 255), 0, 1) * (a > 1 / 255)
        Image.fromarray((np.dstack([c, a]) * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(ROOT, 'Textures', name + suffix + '.tga'), compression=None)


if __name__ == '__main__':
    from make_class_art import LEFT, PX, S, TOP, at
    cells = [cell(k) for k in range(N)]
    for c in cells:
        assert max(c[:150, :6, 3].max(), c[:150, -6:, 3].max(), c[:2, :, 3].max(), c[-2:, :, 3].max()) < .03, 'a flame touches its cell'
    Save(cells, 'WarriorFireLeft')
    Save([cells[(k + 13) % N][:, ::-1] for k in range(N)], 'WarriorFireRight')
    y, x = np.mgrid[:4, :4] + .5
    r = np.hypot(x - 2, y - 2)
    a = np.clip(1.9 - r, 0, 1)
    c = np.dstack([np.ones_like(r), np.clip(.9 - r * .2, 0, 1), np.clip(.4 - r * .2, 0, 1)])   # (its color in the clear corners too: they're blended in)
    Image.fromarray((np.dstack([c, a]) * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(ROOT, 'Textures', 'WarriorSpark.tga'), compression=None)
    for m in MIDDLES:
        print('flame', at((m - CW / 2) / PX + LEFT, (BASE - CH + 14) / PX + TOP), round(CW / PX * S, 2), round(CH / PX * S, 2))
    for x in (226, 564):
        print('spark from', at(x / PX + LEFT, 150 / PX + TOP), 'up', round(95 / PX * S, 2))
