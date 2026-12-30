"""The Mage frame's moving parts: five floating crystals that glow from inside, and arcane sparks off the book's runes.
All numbers are in Media/mage_frame.png's pixels (1536x1024) and seconds; every curve is one the game's animations can play:
crystals: Translation there and back, smoothed (IN_OUT) + a glow picture on top (ADD) with its own Alpha there and back;
sparks: one star picture, Translation (OUT) + Alpha in straight steps, + a wait before the next round. No code per frame."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
import numpy as np
from PIL import Image
from scipy import ndimage as nd
ROOT=HERE; Q=.5; T=2*np.pi; LOOP=16.
raw=np.asarray(Image.open(ROOT+'Media/mage_frame.png').convert('RGBA')).astype(np.float32)/255
H,W=raw.shape[:2]; PRE=np.dstack([raw[...,:3]*raw[...,3:],raw[...,3]]); Y,X=np.mgrid[:H,:W].astype(np.float32)
half=lambda p:p.reshape(H//2,2,W//2,2,-1).mean((1,3)).astype(np.float32)
OLD=half(PRE)
# name: a point in it; how far it goes at the top of its float (x, y; it only goes UP from where it's painted: the pages are
# just below); seconds a round; its place in it; the glow's seconds and place; how strong
CRYSTAL={'left':  ((218,275),( 0,-17),5.333,.00, 4.0,.10,1.),
         'below': ((239,315),( 5,-14),5.333,.12, 5.333,.55,.9),
         'dot':   ((273,257),( 1,-13),8.,   .55, 4.0,.62,.9),
         'right': ((560,280),( 0,-17),8.,   .40, 5.333,.35,1.),
         'chip':  ((532,247),(-2,-12),5.333,.70, 4.0,.85,.9)}
ZONE=(180,180,600,345)                          # nothing of the crystals is outside this
lab,_=nd.label(raw[...,3]>.5); lit=(raw[...,:3].max(-1)>.2)&(raw[...,3]>.9)
names=list(CRYSTAL); ids=[lab[p[0][1],p[0][0]] for p in CRYSTAL.values()]
core=lab[300,310]                               # the frame itself
if ids[0]==ids[1] or len(set(ids))<5:           # ('left' and 'below' share their dark outline: told apart by their lit paint)
    l2,_=nd.label(lit); body={n:l2==l2[p[0][1],p[0][0]] for n,p in CRYSTAL.items()}
else: body={n:(lab==i)&lit for n,i in zip(names,ids)}
frame_body=(lab==core)&(raw[...,3]>.9)&~np.any(list(body.values()),0)
# Each pixel shared out by how near it is to each body: the outline goes with its crystal, the soft shadow in soft shares,
# and all the shares put back together are the painting, exactly.
def far(b):                                     # (distances only near the crystals: quick)
    o=np.full(b.shape,999.); z=np.s_[150:400,150:640]; o[z]=nd.distance_transform_edt(~b[z]); return o
d=[np.maximum(far(body[n]),.5)**-5. for n in names]+[(np.maximum(far(frame_body)+3,.5)**-5.)]
tot=sum(d); x0,y0,x1,y1=ZONE; near=nd.gaussian_filter(((X>x0+4)&(X<x1-4)&(Y>y0+4)&(Y<y1)).astype(float),2)
near*=~frame_body; left=1-raw[...,3]
PIECE={}; share=0
for n,q in zip(names,d):
    w=q/tot*near; w[w<.01]=0; share=share+w; a=1-np.maximum(left,1e-4)**w; a=np.where(body[n],raw[...,3],a); PIECE[n]=half(np.dstack([raw[...,:3]*a[...,None],a]))
a=1-np.maximum(left,1e-4)**(1-share); a=np.where(share==0,raw[...,3],a); a[np.any(list(body.values()),0)]=0
CUT=np.dstack([raw[...,:3]*a[...,None],a]); STILL=half(CUT)
# The glow: the crystal's own light part brighter, hottest in its middle, and a soft violet haze round it.
GLOW={}
for n in names:
    b=body[n].astype(float); s=11 if n in('left','right') else 6
    inner=nd.gaussian_filter(b,s*.45)*b; inner=inner/inner.max(); h=nd.gaussian_filter(nd.binary_dilation(body[n],iterations=2).astype(float),s); h/=h.max()
    c=inner[...,None]*(.30*raw[...,:3]**2+np.array([.13,.02,.16]))+(h*(1-b))[...,None]*np.array([.42,.19,.74])
    GLOW[n]=half(np.dstack([c,np.zeros((H,W))]))
def wave(t,per,ph): return .5-.5*np.cos(T*(t/per+ph))
def rise(n,sec): (_,(dx,dy),per,ph,*_)=CRYSTAL[n]; k=wave(sec,per,ph); return dx*k,dy*k
def glow(n,sec): (*_,per,ph,s)=CRYSTAL[n]; return s*(.05+.95*wave(sec,per,ph))
# Sparks: from x,y; drift sideways, up; seconds a round, start, how long it lives; size; color (0 violet .. 1 pink-white)
SPARK=[(140,372,-10,-88,5.333,0.0,3.6,1.0,.8),(160,412, 8,-84,8.,   2.4,4.0,.85,.3),(132,448,-12,-92,5.333,3.0,3.7,.8,.45),
       (152,520,-8,-78,8.,   5.6,3.8,.8,.7),(141,694,-14,-86,8.,   1.0,3.9,.9,.5),
       (600,336, 12,-82,5.333,1.7,3.6,.85,.75),(622,328, 8,-90,8.,  6.0,4.0,.9,.35)]
ALPHA=[(0,0),(.10,1),(.26,.55),(.40,1),(.54,.40),(.68,.85),(.80,.35),(.88,.5),(1,0)]    # twinkling, unlike fire
def star(size,tone,blow=1.):
    """a round light with a small four-pointed glint; premultiplied, 40x40 half pixels"""
    y,x=(np.mgrid[:40,:40]+.5-20)/(size*blow); r=np.hypot(x,y)
    c=np.exp(-(r/1.75)**2); ray=np.exp(-(np.abs(x)/.9)**1.3-(np.abs(y)/5.2)**1.6)+np.exp(-(np.abs(y)/.9)**1.3-(np.abs(x)/3.8)**1.6)
    hot=np.clip(c+.8*ray,0,1); haze=.8*np.exp(-(r/4.2)**2); a=np.clip(np.maximum(hot,haze),0,1)
    edge=np.array([.56,.20,1.]) *(1-tone)+np.array([.86,.34,1.])*tone; mid=np.array([.92,.80,1.])*(1-tone)+np.array([1,.93,1.])*tone
    return np.dstack([(edge+(mid-edge)*(hot**1.7)[...,None])*a[...,None],a])
STAR=[star(1.6*s,t) for *_,s,t in SPARK]
def spark(k,sec):
    x,y,dx,dy,per,st,life,_,_=SPARK[k]; u=((sec-st)%per)/life
    if u>=1: return None
    e=1-(1-u)**1.5; return x+dx*e,y+dy*e,float(np.interp(u,*zip(*ALPHA)))
# Runes (the user, 2026-12-28: all of them glow, and it goes left to right). RUNES: the brown ink ones lit like the painted
# pink ones, always there. RUN: a brighter light through them all, cut in soft upright slices, each with its own Alpha
# (in, out, wait) a little later than the one to its left: the left page first, then the right one.
# Between two lights all of them are a deep purple, like ink, so the light is seen at real size (the user, 2026-12-29: "B, deep purple").
from runes import stroke,ink
ROUND=5.333; UP,DOWN=.35,1.25; ZR=(48,160,336,368)                # ZR: the box they're in, in half pixels
def lit(m,stroke,haze,wide,ka,kb):
    f=nd.gaussian_filter(m.astype(np.float32),.8); f=np.clip(f*1.7,0,1)*ka; h=np.clip(nd.gaussian_filter(m.astype(np.float32),wide)*2.6,0,1)*kb*(1-f)
    return np.dstack([np.array(stroke)*f[...,None]+np.array(haze)*h[...,None],f+h])
page=np.clip(nd.gaussian_filter((raw[...,3]>.95).astype(np.float32),1.5)*2-1,0,1)[...,None]      # (no haze past the paper's edge)
ringy=np.hypot(X-397,Y-543)<229; page=page*(1-nd.gaussian_filter((ringy).astype(np.float32),1.5))[...,None]
hz=lambda p:half(p*page)[ZR[1]:ZR[3],ZR[0]:ZR[2]].astype(np.float32)
LIT=lit(ink,(.90,.70,1.),(.66,.36,.98),3.5,.92,.55); REST=lit(ink|stroke,(.38,.17,.58),(.40,.20,.55),2.5,.95,.22); RUNES=0
for q in (LIT,REST): CUT=q*page+CUT*(1-(q*page)[...,3:]); RUNES=hz(q)+RUNES*(1-hz(q)[...,3:])
full=hz(lit(ink|stroke,(1.,.97,1.),(.47,.10,.93),6.5,1.,1.))
def slices(xa,xb,n,t0,t1):
    xs=(np.arange(ZR[0],ZR[2])*2+1.); c=np.linspace(xa,xb,n); w=np.stack([np.clip(1-np.abs(xs-k)/(c[1]-c[0]),0,1) for k in c])
    w[0][xs<xa]=1 if xa<300 else 0; w[-1][(xs>xb)&(xs<450 if xa<300 else True)]=1; w[0][(xs<xa)&(xs>450)]=1
    return [(full*k[None,:,None],float(t)) for k,t in zip(w,np.linspace(t0,t1,n))]
RUN=slices(126,204,7,0,1.7)+slices(566,642,6,1.95,3.3)
def light(t0,sec):
    u=(sec-t0)%ROUND; return u/UP if u<UP else max(0.,1-(u-UP)/DOWN)
def runes(p,sec):
    d=p[ZR[1]:ZR[3],ZR[0]:ZR[2]]; over(d,RUNES); s=sum(q*light(t,sec) for q,t in RUN if light(t,sec)>0)
    if not np.isscalar(s): over(d,s)
def over(dst,src): dst[:]=src+dst*(1-src[...,3:])
def moved(p,dx,dy,z):
    """the picture shifted by part pixels, blended as the game does (z: a box with room round it)"""
    x0,y0,x1,y1=z; dx*=Q; dy*=Q; i,j=int(np.floor(dx)),int(np.floor(dy)); fx,fy=dx-i,dy-j
    g=lambda a,b:p[y0-a:y1-a,x0-b:x1-b]
    return ((1-fy)*((1-fx)*g(j,i)+fx*g(j,i+1))+fy*((1-fx)*g(j+1,i)+fx*g(j+1,i+1))).astype(np.float32)
def box(n):
    y,x=np.nonzero((PIECE[n][...,3]>.002)|(GLOW[n].max(-1)>.002)); return (x.min()-4,y.min()-13,x.max()+6,y.max()+4)
BOX={n:box(n) for n in names}; STAR=[s.astype(np.float32) for s in STAR]
def frame(sec,parts='cgs'):
    p=STILL.copy(); runes(p,sec)
    for n in names:
        dx,dy=rise(n,sec); Z=BOX[n]; d=p[Z[1]:Z[3],Z[0]:Z[2]]; over(d,moved(PIECE[n],dx,dy,Z))
        if 'g' in parts: d+=moved(GLOW[n],dx,dy,Z)*glow(n,sec)
    if 's' in parts:
        for k in range(len(SPARK)):
            q=spark(k,sec)
            if q:
                cx,cy=q[0]*Q-20,q[1]*Q-20; i,j=int(np.floor(cx)),int(np.floor(cy)); s=nd.shift(STAR[k],(cy-j,cx-i,0),order=1)*q[2]; over(p[j:j+40,i:i+40],s)
    return np.clip(p,0,1)
