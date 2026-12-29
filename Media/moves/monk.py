"""The feathers and the two tassels, cut off the painting itself. Bottom to top: feathers (bent, a FlipBook of 32 pictures that
plays now and then), the still painting without them, the tassels (one picture each, turned), then the mist (mist.py)."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
from mist import *
from PIL import ImageDraw
Y,X=np.mgrid[:H,:W].astype(np.float32)
def poly(*p):
    m=Image.new('L',(W,H)); [ImageDraw.Draw(m).polygon(q,fill=255) for q in p]; return np.asarray(m)>0
# where feathers may be; the borders run in the black line of what lies over them
LEFT=poly([(323,185),(323,246),(300,249),(260,265),(240,275),(220,287),(200,303),(178,328),(192,341),(210,358),(226,380),(212,392),(203,406),(192,393),(180,383),(170,368),(150,345),(134,326),(121,319),(108,309),(98,296),(88,240),(150,195),(215,175)],
          [(60,350),(78,354),(95,368),(98,385),(110,395),(112,415),(140,420),(158,419),(165,425),(182,443),(184,455),(189,463),(184,482),(179,498),(169,503),(166,531),(60,531),(15,500),(10,370)])
RIGHT=poly([(478,185),(478,246),(500,252),(540,266),(580,286),(600,302),(622,331),(608,340),(590,357),(572,378),(585,393),(594,405),(606,397),(608,393),(622,372),(634,350),(690,349),(692,324),(700,315),(712,300),(728,290),(728,225),(640,185)])
rgb=raw[...,:3]; al=raw[...,3]; lum=rgb.max(-1); sat=(lum-rgb.min(-1))/np.maximum(lum,1e-3); area=LEFT|RIGHT
paint=area&(al>.9)&(lum>.3)&(sat<.42); lab,n=nd.label(paint); sz=nd.sum(paint,lab,range(n+1)); paint=nd.binary_closing(paint&(sz[lab]>150),iterations=3)&area
other=nd.binary_opening((al>.9)&(lum>.3)&~paint)                    # the paint of everything else
FE=area&(paint|((nd.distance_transform_edt(~other)>7)&(nd.distance_transform_edt(~paint)<45)))
def soft(m,s=4): return np.where(al>.85,nd.gaussian_filter(m.astype(np.float32),.6),nd.gaussian_filter(m.astype(np.float32),s))
# the tassels: turning point, outline
HANG={'left':((119,412),poly([(108,414),(127,414),(129,440),(130,480),(130,520),(131,534),(142,548),(146,565),(146,640),(140,700),(70,700),(70,540),(94,534),(95,484),(102,474),(105,440)])),
      'low':((400,772),poly([(366,782),(434,782),(455,800),(475,860),(475,975),(330,975),(330,860),(345,800)]))}
FE&=~(HANG['left'][1]&(Y>425)&~(nd.binary_erosion(paint,iterations=1)&((X>122)|(X<106))))      # (the rope's own black line goes with the rope)
def share(n):
    (px,py),m=HANG[n]; return soft(m&~FE)*(1 if n=='left' else np.clip((Y-776)/8,0,1))
TAKE={n:share(n) for n in HANG}; wf=soft(FE&~HANG['low'][1])
FRONT=PRE*(1-np.clip(wf+sum(TAKE.values()),0,1))[...,None]
for n in HANG: FRONT=np.where((HANG[n][1]&(TAKE[n]>.5))[...,None],PRE*(1-TAKE[n])[...,None],FRONT)
PIECE={n:half(PRE*TAKE[n][...,None]).astype(np.float32) for n in HANG}; CUT=FRONT.copy(); FRONT=half(FRONT).astype(np.float32)
# the feathers go on a little under what covers them: the nearest feather pixel, carried in
d=nd.distance_transform_edt(~FE); iy,ix=nd.distance_transform_edt(~nd.binary_erosion(FE,iterations=4),return_distances=False,return_indices=True); under=(~FE)&(d<26)&(al>.97)
F=PRE*wf[...,None]; fill=PRE[iy,ix]; fill=np.dstack([nd.gaussian_filter(fill[...,i],1.2) for i in range(4)]); k=np.where(under,1.,0.)[...,None]; F=np.where(k>0,fill,F).astype(np.float32)
N=32
def gust(t):
    """How far a feather leans during one gust, 0 to 1 through it: up, a few flutters, and back to rest."""
    t=np.clip(t,0,1); return np.clip(np.sin(np.pi*t),0,1)**1.5*(.45+.55*np.sin(T*2.6*t-.6)*(1-.4*t))
R=np.hypot(X-400,Y-545); A=np.arctan2(X-400,545-Y); far=np.clip((R-225)/175,0,1)**1.4
def bend(k,side):
    """One of the 32 pictures: each feather leans a little after its neighbor, and not quite as far."""
    z=np.s_[170:545,0:345] if side<0 else np.s_[170:420,460:740]; a,f=A[z],far[z]
    late=.16*np.abs(a)/1.6+.035*np.sin(a*11+1); g=gust((k/N-late)/.78)*(1+.35*np.sin(a*7+side)); D=16*f*g*side*-1
    c=[Y[z]-D*np.sin(a),X[z]-D*np.cos(a)]; q=np.dstack([nd.map_coordinates(F[...,i],c,order=1) for i in range(4)])
    o=np.zeros((H,W,4),np.float32); o[z]=q; return half(o).astype(np.float32)
FEATHERS={s:[bend(k,s) for k in range(N)] for s in (-1,1)}
# when it blows, over the 24 s: start, how long. Uneven on purpose, and the right side goes its own way.
GUST={-1:[(.8,4.6),(8.9,3.4),(13.6,5.2),(20.4,3.2)],1:[(1.5,4.0),(7.0,3.2),(14.4,4.4),(19.2,3.6)]}
def picture(side,sec):
    for s,l in GUST[side]:
        if s<=sec<s+l: return int((sec-s)/l*N)
    return 0
# The tassels: (second, degrees) one after the other, eased; a push, then it swings out, never the same twice.
SWING={'left':[(0,.4),(1.3,-.3),(2.4,3.4),(3.5,-2.3),(4.6,1.7),(5.7,-1.0),(6.9,.5),(8.6,-.2),(9.8,2.1),(10.9,-1.4),(12,.7),(13.9,-.5),(15.1,-3.0),(16.2,2.4),(17.3,-1.5),(18.4,.8),(20.6,-.3),(21.7,1.6),(22.8,-.9),(24,.4)],
       'low':[(0,-.4),(1.0,.3),(2.1,-3.2),(3.0,2.3),(3.9,-1.5),(4.8,.8),(6.2,-.3),(7.4,.2),(8.3,2.8),(9.2,-1.9),(10.1,1.1),(11.0,-.5),(13.3,.2),(14.6,2.0),(15.5,-2.9),(16.4,1.8),(17.3,-1.0),(19.1,.4),(20.2,-1.8),(21.1,1.3),(22.0,-.8),(24,-.4)]}
def angle(n,t):
    for (a,u),(b,v) in zip(SWING[n],SWING[n][1:]):
        if a<=t<=b: return u+(v-u)*(.5-.5*np.cos(np.pi*(t-a)/(b-a)))
def painting(sec):
    """The painting at a moment, without the mist (half size, premultiplied)."""
    p=np.zeros((H//2,W//2,4),np.float32)
    for s in (-1,1): p+=FEATHERS[s][picture(s,sec)]
    p=FRONT+p*(1-FRONT[...,3:])
    for n,((px,py),m) in HANG.items():
        y0,y1,x0,x1={'left':(190,375,25,90),'low':(380,495,155,245)}[n]; a=np.radians(-angle(n,sec)); v,u=np.mgrid[y0:y1,x0:x1]+.5; u=u-px*Q; v=v-py*Q
        c=[py*Q+v*np.cos(a)+u*np.sin(a)-.5,px*Q+u*np.cos(a)-v*np.sin(a)-.5]; q=np.dstack([nd.map_coordinates(PIECE[n][...,i],c,order=1) for i in range(4)])
        w=p[y0:y1,x0:x1]; w[:]=q+w*(1-q[...,3:])
    return p
