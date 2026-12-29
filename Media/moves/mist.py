"""The Monk frame's jade mist, a preview: three still pictures that only turn (Rotation) and breathe (Alpha).
A thin curls and B soft haze turn round the paw medallion; C is two trails that turn round the portrait ring.
All clockwise. The painting itself never changes. One round of everything = LOOP seconds."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
ROOT=HERE; Q=.5; T=2*np.pi; LOOP=24.
raw=np.asarray(Image.open(ROOT+'Media/monk_frame.png').convert('RGBA')).astype(np.float32)/255
H,W=raw.shape[:2]; PRE=np.dstack([raw[...,:3]*raw[...,3:],raw[...,3]])
half=lambda p:p.reshape(H//2,2,W//2,2,-1).mean((1,3)); OLD=half(PRE)
PAW=(400,305); RING=(400,545)                      # the turning points, in monk_frame.png's pixels
LOW,MID,TOP=(44,146,98),(104,216,156),(196,252,220)

def noise(n,seed,size,sm):
    a=nd.gaussian_filter(np.random.default_rng(seed).standard_normal((n,n)),sm*n/size); return a/a.std()
def path(a0,ln,r0,r1,curl):
    """The middle line of one trail, tail to head; curl: how big the small roll at its head is (0: none)."""
    s=np.linspace(0,1,int(ln*1.6)); a=np.radians(a0+ln*s); r=r0+(r1-r0)*s**1.6+4*np.sin(T*1.3*s+a0); x,y=r*np.cos(a),r*np.sin(a)
    if curl:
        h=np.arctan2(y[-1]-y[-4],x[-1]-x[-4]); t=np.linspace(0,1,70)[1:]; q=curl*(1-.8*t); d=h-np.radians(430)*t
        st=q*np.radians(430)/70; x=np.r_[x,x[-1]+np.cumsum(st*np.cos(d))]; y=np.r_[y,y[-1]+np.cumsum(st*np.sin(d))]
    return x,y
def mist(size,strands,seed,haze):
    """Strands: start (degrees, clockwise from 3 o'clock), length (degrees), radius at tail and head, widest, strongest, roll.
    Each is a thin bright thread in a soft body, thin at both ends, a little torn."""
    n=size//2; c=np.arange(n)*2+1-size/2; d=np.zeros((n,n)); core=d.copy()
    wx,wy=(4*noise(n,seed+i,size,20) for i in (0,1)); X,Y=c[None]+wx,c[:,None]+wy
    for a0,ln,r0,r1,w,k,curl in strands:
        px,py=path(a0,ln,r0,r1,curl); s=np.linspace(0,1,len(px))
        w_=w*np.clip(s/.5,0,1)**.7*np.clip((1-s)/.45,0,1)**(.45 if curl else .8); k_=k*np.clip(s/.45,0,1)**1.2*np.clip((1-s)/.3,0,1)**.7
        b=np.zeros((n,n)); e=b.copy()
        for u,v,ww,kk in zip(px,py,w_,k_):
            if ww<.6: continue
            m=3*ww+14; i=np.s_[max(int((v-m+size/2)/2),0):int((v+m+size/2)/2)+1,max(int((u-m+size/2)/2),0):int((u+m+size/2)/2)+1]
            q=(X[i]-u)**2+(Y[i]-v)**2; b[i]=np.maximum(b[i],kk*np.exp(-q/(2*ww*ww))); e[i]=np.maximum(e[i],kk*np.exp(-q/(2*(ww*.34+1)**2)))
        d=1-(1-d)*(1-b*haze); core=1-(1-core)*(1-e)
    tear=np.clip(.85+.25*noise(n,seed+5,size,10),.3,1.15); d=np.clip(d*tear,0,1); core=np.clip(core*tear,0,1)
    a=np.clip(1-(1-d*.7)*(1-core*.7),0,1); h=np.clip(.25*d+.8*core,0,1)
    c=np.dstack([np.interp(h,[0,.45,1],v) for v in zip(LOW,MID,TOP)])/255
    e=max(a[0].max(),a[-1].max(),a[:,0].max(),a[:,-1].max()); assert e<.02,('it touches its edge',e)
    return np.dstack([c*a[...,None],a]).astype(np.float32)
# name: turning point, picture, seconds a turn, degrees at 0, weakest and strongest, seconds a breath, its place in it
L={'A':(PAW,mist(380,[(0,190,84,124,11,1.,19),(140,150,92,136,9,.9,15),(262,130,80,118,9,.9,0)],3,.75),12,0,.8,1,12,.0),
   'B':(PAW,mist(380,[(30,190,96,132,19,.8,0),(215,150,84,126,17,.75,0)],11,.8),24,0,.5,.85,8,.4),
   'C':(RING,mist(580,[(0,105,196,216,14,1.,20),(28,75,214,190,9,.8,0),(182,100,208,196,13,.95,18),(205,95,188,218,8,.8,0)],21,.75),24,-60,.8,1,12,.5)}
def alpha(n,sec): lo,hi,per,ph=L[n][4:]; return lo+(hi-lo)*(.5-.5*np.cos(T*(sec/per-ph)))
# One still, soft mask over all three (a MaskTexture): off the level number, the face, the name and most of the paw.
Z=np.s_[60:420,50:350]; yy,xx=(v[Z]*2+1. for v in np.mgrid[:H//2,:W//2])
def soft(d,r,w): v=np.clip((d-r)/w,0,1); return v*v*(3-2*v)
MASK=soft(np.hypot(xx-237,yy-697),78,40)*(.15+.85*soft(np.hypot(xx-400,yy-545),112,55))*(.35+.65*soft(np.hypot(xx-400,yy-305),48,34))*(1-soft(xx,608,34)*(yy>335)*(yy<450))*(1-soft(xx,630,34)*(yy>=450))
def frame(sec):
    """The moving mist alone at a moment, over nothing (half size, premultiplied)."""
    p=np.zeros(xx.shape+(4,),np.float32)
    for n in 'CBA':
        (cx,cy),im,per,a0=L[n][:4]; a=np.radians(a0+360*sec/per); m=im.shape[0]/2; u,v=(xx-cx)*Q,(yy-cy)*Q
        c=[v*np.cos(a)-u*np.sin(a)+m-.5,u*np.cos(a)+v*np.sin(a)+m-.5]
        q=np.dstack([nd.map_coordinates(im[...,i],c,order=1) for i in range(4)])*(alpha(n,sec)*MASK)[...,None]
        p=q+p*(1-q[...,3:])
    o=np.zeros((H//2,W//2,4),np.float32); o[Z]=p; return o
