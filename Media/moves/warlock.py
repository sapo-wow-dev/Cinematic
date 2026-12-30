"""The Warlock frame, moving (preview only): green fire in the skull's eyes and the ring's cracks, and the eye at the bottom looks around.
All in Media/warlock_frame.png's pixels (1536x1024); pictures come out at half that. Colors are premultiplied.
What the game would need: the frame's own picture in green with a hole for the eye (LIDS), the eyeball under it (BALL), the iris and the pupil
moved (Translation), two lids moved, one 32-picture flame for the eyes (mirrored for the other) and one for the cracks, glows faded (Alpha)."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
import re,os,io,base64,sys
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy import ndimage as nd
from concurrent.futures import ThreadPoolExecutor
ROOT=HERE; Q=.5; T=2*np.pi; LOOP=24.; N=32
raw=np.asarray(Image.open(ROOT+'Media/warlock_frame.png').convert('RGBA')).astype(np.float32)/255
H,W=raw.shape[:2]; Y,X=np.mgrid[:H,:W].astype(np.float32); pre=lambda c,a:np.dstack([c*a[...,None],a]).astype(np.float32)
half=lambda p:p.reshape(H//2,2,W//2,2,-1).mean((1,3)).astype(np.float32)
sm=lambda x:(lambda v:v*v*(3-2*v))(np.clip(x,0,1))
def poly(p,blur=0):
    m=Image.new('L',(W,H)); ImageDraw.Draw(m).polygon(p,fill=255); m=np.asarray(m,np.float32)/255; return nd.gaussian_filter(m,blur) if blur else m
OLD=half(pre(raw[...,:3],raw[...,3]))

# ---- the painted glow, turned green where it burns (a still picture)
# cracks: hot middle, how far their light reaches, the little flame on them (width, how strong), seconds a round, its place in the round
CRACKS=[(549,425,20,17,.8,4.,.10),(573,466,20,20,.9,4.,.55),(589,524,30,26,1.,4.,.70),(568,618,20,19,.9,4.,.05),
        (217,470,18,17,.8,4.,.30),(201,526,30,26,1.,4.,.35),(210,587,20,19,.9,4.,.80)]
where=poly([(318,310),(352,309),(396,330),(408,330),(452,309),(486,310),(480,328),(470,352),(432,356),(420,364),(384,364),(372,356),(334,352),(324,328)],2)
for x,y,r,*_ in CRACKS: where=np.maximum(where,sm(1.75-np.hypot((X-x),(Y-y)*.8)/r))
R,G,B=raw[...,0],raw[...,1],raw[...,2]
red=np.clip((R-B-.10)/.22,0,1)*np.clip((R-.75*G-.05)/.12,0,1); w=(where*red)[...,None]
fel=np.dstack([.72*G+.10*R,np.minimum(R*.93+.05*G,1),B*.8+.16*G])
ART=raw[...,:3]*(1-w)+fel*w; A=raw[...,3].copy()

# ---- the bottom eye: a hole in the frame, the ball without its pupil behind it, iris and pupil loose, two lids
EX,EY=411.5,749.; z=np.s_[690:810,340:484]; fullX,fullY=X,Y; X,Y=X[z],Y[z]          # (the eye's own small box)
c=raw[z][...,:3]; box=(X>376)&(X<447)&(Y>721)&(Y<778)
lit=box&(c[...,1]>.3)&(c[...,1]>c[...,2]+.14)
hole=nd.binary_fill_holes(nd.binary_closing(lit,iterations=3)); lab,n=nd.label(hole); hole=lab==1+np.argmax(nd.sum(hole,lab,range(1,n+1)))
hole=nd.gaussian_filter(nd.binary_opening(hole,iterations=2).astype(float),2.2)>.47; HOLE=nd.gaussian_filter(hole.astype(float),.7)
pup=hole&(X>401)&(X<422)&(Y>729)&(Y<766)&(nd.binary_fill_holes(nd.binary_closing(np.where(box,c.max(-1)<.42,False)&nd.binary_erosion(hole,iterations=2),iterations=4)))
PUP=nd.gaussian_filter(nd.binary_dilation(pup,iterations=1).astype(float),.8)
wide=nd.binary_dilation(pup,iterations=4)
def spread(src,ok,s):      # paint carried over a gap from the pixels round it
    q=nd.gaussian_filter(ok.astype(float),s); return np.dstack([nd.gaussian_filter(src[...,i]*ok,s) for i in range(3)])/np.maximum(q,1e-6)[...,None]
clean=np.where(wide[...,None],spread(c,hole&~wide,5),c); k=nd.gaussian_filter(wide.astype(float),1.5)[...,None]; clean=clean*(1-k)+spread(clean,hole,2.5)*k
inner=nd.binary_erosion(hole,iterations=3); full=np.where(inner[...,None],clean,spread(clean,inner,4))         # (runs on under the lids)
iris=sm((1-np.hypot((X-EX)/25,(Y-EY)/34))/.45)
edge=hole&(np.abs(X-EX)>19); rim=spread(c,edge&inner,9)*.93                                                # the ball's green at its sides
near=nd.gaussian_filter(nd.binary_dilation(hole,iterations=9).astype(float),1.5)
ball=full*(1-iris[...,None])+rim*iris[...,None]
cut=pre
BALL=cut(ball,near); IRIS=cut(full,iris*near); PUPIL=cut(np.where(PUP[...,None]>.02,np.where(wide[...,None]&~nd.binary_dilation(pup,iterations=1)[...,None],c*.4,c),0),PUP)
skin=np.array([.075,.082,.085]); LX,LY=X,Y
def lid(up):
    """Dark skin with an edge that catches the light, in the brush of the scales round it. Drawn where it's shut."""
    u=(LX-EX)/30; e=761+2.5*(1-u*u) if up else 760+2.5*(1-u*u)
    d=(e-LY) if up else (LY-e); a=np.clip(d+.5,0,1); wide=np.clip(1.15-np.abs(u),0,1)
    if up: line=np.exp(-((d-3)/1.5)**2)*wide*.9+np.exp(-((d-13-3*u*u)/1.7)**2)*np.clip(.75-np.abs(u),0,1)*.55+np.exp(-((d-24-4*u*u)/1.7)**2)*np.clip(.6-np.abs(u),0,1)*.4
    else: line=np.exp(-((d-3)/1.2)**2)*wide*.3
    return pre(skin+line[...,None]*np.array([.36,.40,.25]),a)
UP,LOW=lid(True),lid(False); UPWAY,LOWWAY=47,17
out=~nd.binary_dilation(hole,iterations=4); k=nd.gaussian_filter(nd.binary_dilation(hole,iterations=3).astype(float),.8)[...,None]    # (no green left in the lids' rim)
ART[z]=ART[z]*(1-k)+spread(c,out,3)*k; hA=A.copy(); hA[z]*=1-HOLE; LIDS=pre(ART,hA); X,Y=fullX,fullY
def key(t,ks):
    for (a,u),(b,v) in zip(ks,ks[1:]):
        if a<=t<=b: return u+(v-u)*sm((t-a)/(b-a))
# (one glance each way and one blink in 24 s, the user, 2026-12-29: "less often")
LOOKX=[(0,0),(5,0),(5.3,-9),(6.9,-9),(7.25,0),(18,0),(18.3,8.5),(19.5,8.5),(19.75,6),(20.6,6),(20.95,0),(24,0)]
LOOKY=[(0,0),(18,0),(18.3,-1.5),(19.5,-1.5),(19.75,0),(24,0)]
SHUT=[(0,0),(12.5,0),(12.82,1),(12.96,1),(13.5,0),(24,0)]
def eye(sec):
    dx,dy,s=key(sec,LOOKX),key(sec,LOOKY),key(sec,SHUT); o=np.zeros_like(BALL)
    for p,x,y in ((BALL,0,0),(IRIS,dx*.75,dy*.75),(PUPIL,dx,dy))+(((LOW,0,LOWWAY*(1-s)),(UP,0,-UPWAY*(1-s))) if s>0 else ()):
        q=np.dstack([nd.shift(p[...,i],(y,x),order=1) for i in range(4)]) if x or y else p
        if p is UP and s<1: q[:max(0,int(-y))]=0
        if p is UP or p is LOW: q=q*near[...,None]      # (kept to the eye: a MaskTexture in the game)
        o=q+o*(1-q[...,3:])
    return o

# ---- fire: it rises off the painted shape itself, torn by noise that climbs; 32 pictures, the last leads into the first
rng=np.random.default_rng(11)
def tile(ny,nx):
    a=rng.random((ny,nx)); b=nd.zoom(np.tile(a,(3,3)),(32,32),order=3,mode='grid-wrap',grid_mode=True)[ny*32:2*ny*32,nx*32:2*nx*32]; b-=b.min(); return b/b.max()
BIG,FINE=tile(2,4),tile(5,7)
look=lambda n,y,x:nd.map_coordinates(n,[y*n.shape[0],x*n.shape[1]],order=1,mode='grid-wrap')
FEL=np.array([[0,10,70,14],[.18,22,120,18],[.4,52,190,24],[.62,120,236,38],[.82,196,252,84],[1,240,255,170]],float)
def flame(src,k,tall,lean,wl,thin=0.):
    """src: where it burns (a cell); tall: how far a lick climbs; lean: which way; wl: the size of its tongues."""
    t=k/N; h,wd=src.shape; y,x=np.mgrid[:h,:wd].astype(np.float32); f=np.zeros_like(src)
    for q in np.linspace(0,1,22):
        dx=lean*q+q*wl*(.20*np.sin(T*(1.1*q-t)+x/wl*1.7)+.10*np.sin(T*(2*q-t)+1)); f=np.maximum(f,nd.map_coordinates(src,[y+q*tall,x-dx],order=1)*(1-q)**.8)
    n=.6*look(BIG,y/(tall*1.73)+t,x/(wl*3.4))+.4*look(FINE,y/(tall*2.2)+t,x/(wl*3.6)+.3)
    up=1-np.clip(src*1.5,0,1); g=f*(1-thin*up)+(n-.56)*(.35+1.35*up); a=sm((g-.16)/.20)*np.clip(f*6,0,1)
    heat=np.clip((g-.12)*.95,0,1); heat=heat*.6+.4*(np.floor(heat*6)+np.clip((heat*6%1)*4,0,1))/6
    return pre(np.dstack([np.interp(heat,FEL[:,0],FEL[:,i]) for i in (1,2,3)])/255,a*.95)
# the left eye's cell, 104x128 at EYE0; the other eye is its mirror round x=402, 13 pictures on
EYE0,EYEW=(290,232),104; hot=sm((np.clip(R-B,0,1)*np.clip(R-.35,0,1)*1.6-.25)/.5)*poly([(334,324),(352,322),(372,328),(385,340),(378,349),(352,352),(338,344)],1.)
srcE=nd.gaussian_filter(hot*sm((G-.22)/.4),1.2)[232:360,EYE0[0]:EYE0[0]+EYEW]
up_,in_=np.mgrid[:128,:EYEW]; fade=(np.clip(np.minimum(in_,EYEW-1-in_)/8,0,1)*np.clip((up_-42-np.clip(40-in_,0,40)*.5)/14,0,1))[...,None]
def burn(k,tall,lean):
    """Three torn tongues sweeping out along the brow (the user, 2026-12-29: the first ones could hardly be seen at the frame's real size)."""
    o=np.zeros((128,EYEW,4),np.float32)
    for t_,l_,wl,ph,thin in ((tall*.55,-lean*.35,9,19,.10),(tall*.8,-lean*.75,12,9,.05),(tall,-lean,15,0,.0)): q=flame(srcE,(k+ph)%N,t_,l_,wl,thin); o=q+o*(1-q[...,3:])
    return o*fade
yy,xx=np.mgrid[:96,:48]; srcC=np.clip(1.25-np.hypot((xx-24)/8.5,(yy-80)/6),0,1)
CE=[burn(k,58,34) for k in range(N)]; FLARE=[burn(k,92,56) for k in range(N)]; CC=[flame(srcC,k,50,2,13) for k in range(N)]
# glows: soft light round the eyes, and round the cracks of each side
soft=lambda m,s:(lambda q:q/q.max())(nd.gaussian_filter(m,s))
nose=poly([(384,364),(394,345),(412,345),(420,364)],1)*red; both=np.maximum(hot,hot[:,(804-np.arange(W))%W])
crack=np.zeros((H,W))
for x,y,r,*_ in CRACKS: crack=np.maximum(crack,sm(1.3-np.hypot(X-x,Y-y)/r)*red*np.clip((R-.55)/.3,0,1))
def glow(m,s,k,on):
    m=half(m[...,None])[...,0]; a=np.clip(soft(m,s/2)*k+soft(m,s*1.1)*k*.45,0,1)*half(on[...,None])[...,0]; ys,xs=np.nonzero(a>.002); b=np.s_[ys.min():ys.max()+1,xs.min():xs.max()+1]
    return b,pre(np.zeros(a.shape+(3,))+np.array([.30,.93,.14]),np.clip(a-.002,0,1))[b]
solid=nd.gaussian_filter((raw[...,3]>.6).astype(float),2)
GE=glow(np.maximum(both,nose*.5),7,.5,solid); GL=glow(crack*(X<402),6,.5,np.maximum(solid,.35)); GR=glow(crack*(X>402),6,.5,np.maximum(solid,.35))
def beat(sec,seed,per):    # Alpha steps, uneven like fire, that end where they began
    v=np.random.default_rng(seed).uniform(.25,1,int(per/.48)); u=(sec%per)/per*len(v); i=int(u); f=sm(u-i); return float(v[i%len(v)]*(1-f)+v[(i+1)%len(v)]*f)
# every 12 s a light climbs the cracks, both sides at once, from the winged eye to the skull; then the skull's eyes flare (the user, 2026-12-29)
RUN,RUNAT,RUNSTEP=12.,2.,.38; EYESAT=RUNAT+4*RUNSTEP; TURNS=[3,2,1,0,2,1,0]     # (TURNS: each of CRACKS' place in the row)
v_,u_=(np.mgrid[:64,:64]-31.5)/30; r_=np.hypot(u_,v_); a_=np.clip(np.clip(1-r_,0,1)**1.9*1.25,0,1); q_=np.clip(1-r_*2.2,0,1)[...,None]
LIGHT=pre(np.array([.30,.95,.14])*(1-q_)+np.array([.85,1.,.50])*q_,a_)
RUNS=[(x,y,w,h,RUNAT+n*RUNSTEP,.22,0.,1.1,1.) for (x,y,*_),n in zip(CRACKS,TURNS) for w,h in ([(90,126)] if n==1 else [(71,99)])]+[(x,322,141.6,115.8,EYESAT,.3,.6,1.5,.45) for x in (352,452)]     # middle, size, when, up, stays, down, how strong
def swell(t,at,up,stays,down):
    t=t%RUN-at; return 0. if t<0 else 1-(1-t/up)**2 if t<up else 1. if t<up+stays else (1+np.cos(np.pi*(t-up-stays)/down))/2 if t<up+stays+down else 0.
def over(dst,p,k=1.): dst[:]=p*k+dst*(1-p[...,3:]*k)
def place(dst,cell,x,y,wd,k=1.):   # a cell drawn wd wide with its top left at x, y
    s=cell.shape[1]/(wd*Q); hh=int(cell.shape[0]/s)+2; ww=int(wd*Q)+2; x0,y0=int(x*Q),int(y*Q); b=np.dstack([nd.gaussian_filter(cell[...,i],.4*s) for i in range(4)])
    yy,xx=np.mgrid[:hh,:ww]; q=[(yy+.5+y0-y*Q)*s-.5,(xx+.5+x0-x*Q)*s-.5]; over(dst[y0:y0+hh,x0:x0+ww],np.dstack([nd.map_coordinates(b[...,i],q,order=1) for i in range(4)]),k)
LID2=half(LIDS); ZH=np.s_[345:405,170:242]
def frame(sec,parts='gef'):
    p=np.zeros_like(LID2); e=eye(sec%LOOP) if 'e' in parts else eye(0); e=e.reshape(60,2,72,2,4).mean((1,3)); p[ZH]=e; p=LID2+p*(1-LID2[...,3:]); 
    if 'g' in parts:
        
        for (b,q),seed,per in ((GE,1,6.),(GL,2,6.),(GR,3,4.)): over(p[b],q,beat(sec,seed,per))
    if 'g' in parts:
        for x,y,wd,h,at,up,stays,down,top in RUNS:
            k=swell(sec,at,up,stays,down)*top
            if k>0: c=np.dstack([np.asarray(Image.fromarray(LIGHT[...,i]).resize((int(wd*Q),int(h*Q)),Image.LANCZOS)) for i in range(4)]).clip(0,1); y0,x0=int((y-h/2)*Q),int((x-wd/2)*Q); over(p[y0:y0+c.shape[0],x0:x0+c.shape[1]],c,k)
    if 'f' in parts:
        i=lambda per,ph:int((sec/per+ph)*N+1e-6)%N
        place(p,CE[i(4.,0)],*EYE0,EYEW); place(p,CE[i(4.,13/32)][:,::-1],804-EYE0[0]-EYEW,EYE0[1],EYEW)
        k=swell(sec,EYESAT,.3,.7,1.3)
        if k>0: place(p,FLARE[i(3.,0)],*EYE0,EYEW,k); place(p,FLARE[i(3.,0)][:,::-1],804-EYE0[0]-EYEW,EYE0[1],EYEW,k)
        for x,y,r,wd,st,per,ph in CRACKS: place(p,CC[i(per,ph)] if x>402 else CC[i(per,ph)][:,::-1],x-wd*.75,y-wd*2.5+4,wd*1.5,st)
    return p
STILL=frame(0,'')
