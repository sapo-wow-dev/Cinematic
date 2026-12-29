"""The Priest frame's halo glow and motes (Themes 2.0), as the game can play it. Positions are priest_frame.png's pixels.
GLOW:  one still picture, blend mode ADD, only its Alpha goes up and down (GLOWLOOP seconds).
MOTES: one tiny picture each (normal blend), its own group: moved up and a little to the sides, faded in and out, then waits;
       comes back every LOOP seconds. (In the game the rounds can differ, so they never line up.)
TASSEL: each cut off the still picture and turned a little about the top of its cord (Rotation, IN_OUT between uneven steps)."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
ROOT=HERE; T=2*np.pi; LOOP=12.; GLOWLOOP=6.
raw=np.asarray(Image.open(ROOT+'Media/priest_frame.png').convert('RGBA')).astype(np.float32)/255
H,W=raw.shape[:2]; PRE=np.dstack([raw[...,:3]*raw[...,3:],raw[...,3]]); Y,X=np.mgrid[:H,:W].astype(np.float32)
half=lambda p:p.reshape(H//2,2,W//2,2,-1).mean((1,3))
HX,HY=394,102                                           # the halo's middle
box=(X>325)&(X<463)&(Y>76)&(Y<126)
gold=(box&(raw[...,3]>.5)&(raw[...,0]>.5)&(raw[...,0]>1.3*raw[...,2])).astype(np.float32)
soft=nd.gaussian_filter(gold,1.2)
bloom=lambda s:(lambda q:q/q.max())(nd.gaussian_filter(gold,s))
air=np.clip(.55*bloom(10)+.50*bloom(30)-.02,0,1)        # (the floor off, so it ends at nothing: no box)
lum=raw[...,:3].mean(-1)
# the light that falls on what's under it: the painted stone itself, warmer; gone above the blindfold
far=np.hypot((X-HX)/185,(Y-HY)/96); fall=np.clip(1-far,0,1)**1.1*np.clip((Y-118)/14,0,1)*np.clip((200-Y)/34,0,1)*raw[...,3]
lit=fall*np.clip(lum*1.5-.18,0,1)
GLOW=soft[...,None]*np.array([.30,.27,.16])+air[...,None]*(1-.55*soft[...,None])*np.array([1.,.72,.26])*.75*(1-.55*np.clip((Y-126)/20,0,1)*raw[...,3])[...,None]+lit[...,None]*np.array([.72,.50,.17])
GLOW=half(GLOW).astype(np.float32)
def pulse(sec): x=.5-.5*np.cos(T*sec/GLOWLOOP); return .15+.85*x
# Motes: from x, y; how far up; to the side; seconds it's seen; when it starts; size; strongest
MOTES=[(300,150,118,-16,5.0, .0,1.0,.95),(560,176,130, 18,5.4,1.1,.85,.9),(118,262,130, 14,5.6,2.0,.9,.85),(345,118,96, -10,4.6,3.0,.75,.9),
       (655,262,135,-16,5.6,3.9,1.0,.9),(232,186,128, 16,5.2,4.9,.8,.9),(486,150,112, 14,5.0,5.8,1.0,.95),(66,330,130,-10,5.6,6.6,.8,.8),
       (440,112,90,  12,4.6,7.5,.8,.9),(178,214,135,-14,5.4,8.4,1.0,.9),(604,222,130, 12,5.4,9.5,.8,.9),(262,150,120, 10,5.0,10.6,.75,.85)]
smooth=lambda x:(lambda v:.5-.5*np.cos(np.pi*v))(np.clip(x,0,1))
def motes(sec):
    for x,y,up,side,d,at,size,top in MOTES:
        q=((sec-at)%LOOP)/d
        if q<1: yield x+side*smooth(q/.5)-.8*side*smooth((q-.5)/.5), y-up*q, size, top*smooth(q/.25)*(1-smooth((q-.5)/.5))
def mote(p,x,y,size,a):
    """One bit of light: a warm white middle, gold round it."""
    x/=2; y/=2; n=18; x0,y0=int(x)-n,int(y)-n; ys,xs=slice(max(y0,0),y0+2*n),slice(max(x0,0),x0+2*n)
    d=p[ys,xs]; yy,xx=np.mgrid[ys.start:ys.start+d.shape[0],xs.start:xs.start+d.shape[1]]+.5; r=np.hypot(xx-x,yy-y)/size
    core=np.clip(1.15*np.exp(-(r/3.7)**2)-.02,0,1); al=np.clip(core+.5*np.clip(1-r/15,0,1)**2*(1-core),0,1); c=np.dstack([np.interp(core,[0,1],q) for q in ((1,1),(.74,.93),(.22,.62))])
    al=(al*a)[...,None]; d[...,:3]=c*al+d[...,:3]*(1-al); d[...,3:]=al+d[...,3:]*(1-al)
OLD=half(PRE).astype(np.float32)
# Tassels: where it turns, the outline it's cut in, where the cut starts, and its swing (seconds, degrees; + is to the right).
# (The user, 2026-12-29: less often. Two short sways that die down in 24 s, still in between.)
SWAYLOOP=24.
TASSEL={'left':((209,780),[(160,780),(224,780),(224,788),(245,788),(245,868),(232,892),(232,925),(160,925)],780,[(0,0),(1,0),(1.9,2.6),(3.2,-3.6),(4.5,2.2),(5.8,-.9),(7,0),(14.5,0),(15.4,-1.8),(16.7,2),(18,-.8),(19,0),(24,0)]),
        'right':((579,744),[(564,744),(630,744),(630,925),(556,925),(556,892),(543,868),(543,761),(562,761),(562,757),(564,757)],744,[(0,0),(8.5,0),(9.6,-2),(11.2,3),(12.8,-1.9),(14.4,.8),(15.6,0),(20,0),(21,1.4),(22.5,-1.2),(23.6,0),(24,0)])}
def angle(n,sec):
    t=sec%SWAYLOOP; K=TASSEL[n][3]
    for (a,u),(b,v) in zip(K,K[1:]):
        if a<=t<=b: return u+(v-u)*(.5-.5*np.cos(np.pi*(t-a)/(b-a)))
STILL=PRE.copy(); PIECE={}; solid=nd.binary_dilation(PRE[...,3]>.85)
for n,(_,o,y0,_) in TASSEL.items():
    m=Image.new('L',(W,H)); ImageDraw.Draw(m).polygon(o,fill=255); m=np.asarray(m)/255.
    # (paint: the piece starts over a little of the still cord; shadow: shared out softly, so no line shows)
    ms=nd.gaussian_filter(m,4)*np.clip((Y-y0)/26,0,1)
    PIECE[n]=half(PRE*np.where(solid,m*np.clip((Y-y0)/6,0,1),ms)[...,None]).astype(np.float32); STILL*=(1-np.where(solid,m*np.clip((Y-y0-8)/2,0,1),ms))[...,None]
CUT=STILL.copy(); STILL=half(STILL).astype(np.float32)
def turn(p,n,deg):
    (px,py),o,*_=TASSEL[n]; a=np.radians(deg); px/=2; py/=2; x0=min(q[0] for q in o)//2-12; x1=max(q[0] for q in o)//2+12; y0,y1=int(py)-4,470
    yy,xx=np.mgrid[y0:y1,x0:x1]+.5; u,v=xx-px,yy-py; c=[py+v*np.cos(a)+u*np.sin(a)-.5,px+u*np.cos(a)-v*np.sin(a)-.5]
    q=np.dstack([nd.map_coordinates(PIECE[n][...,i],c,order=1) for i in range(4)]); d=p[y0:y1,x0:x1]; d[:]=q+d*(1-q[...,3:])
def frame(sec):
    p=STILL.copy(); [turn(p,n,angle(n,sec)) for n in TASSEL]; p[...,:3]+=GLOW*pulse(sec)            # (ADD: nothing is covered)
    for m in motes(sec): mote(p,*m)
    return p
