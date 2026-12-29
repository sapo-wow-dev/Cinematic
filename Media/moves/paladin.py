"""The Paladin's moving parts: a glint along the metal of both swords (not the leather grip), and a holy light (lion's eyes, halo behind the head).
In the game: the glint = one FlipBook of 32 pictures per sword (ADD, over the art), played once per LOOP, blank at both ends;
the eyes = one still picture (BLEND, over the art), always on; the halo = two still pictures (BLEND, UNDER the art),
always on, their Alphas trading places once per LOOP. The painting itself is never changed."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
import io,base64,sys
import numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy import ndimage as nd
from concurrent.futures import ThreadPoolExecutor
ROOT=HERE; Q=.5; T=2*np.pi; LOOP=12.; N=32
RUN=1.5; START={'left':2.2,'right':3.0}     # (the glint: how long it runs, when each sword starts)
raw=np.asarray(Image.open(ROOT+'Media/paladin_frame.png').convert('RGBA')).astype(np.float32)/255
H,W=raw.shape[:2]; PRE=np.dstack([raw[...,:3]*raw[...,3:],raw[...,3]]); Y,X=np.mgrid[:H,:W].astype(np.float32)
def poly(p,blur=0):
    m=Image.new('L',(W,H)); ImageDraw.Draw(m).polygon(p,fill=255); m=np.asarray(m)/255.; return nd.gaussian_filter(m,blur) if blur else m
half=lambda p:p.reshape(H//2,2,W//2,2,-1).mean((1,3)).astype(np.float32)
smooth=lambda x:np.clip(x,0,1)**2*(3-2*np.clip(x,0,1))
OLD=half(PRE); lum=raw[...,:3].max(-1)
# The swords: what shows of each (up to the plates in front), the pommel's top, the grip's foot, the box its pictures fill (1:2).
SWORD={'left':([(136,124),(180,124),(180,160),(188,232),(214,231),(197,256),(167,273),(145,285),(139,262),(112,274),(100,254),(114,240),(146,234),(142,170)],(158,128),(167,238),(104,96,214,316)),
       'right':([(610,124),(652,124),(648,170),(644,234),(674,238),(690,254),(676,272),(648,264),(645,286),(620,272),(596,257),(576,231),(602,232),(612,160)],(631,128),(622,238),(578,96,688,316))}
PAINT=raw[...,3]>.9; MASK={}; WAY={}; LEATHER={}
for n,(p,(ax,ay),(bx,by),box) in SWORD.items():
    m=poly(p)*PAINT*smooth((lum-.16)/.22); MASK[n]=nd.gaussian_filter(m,.6)*(poly(p)>0)
    L=np.hypot(bx-ax,by-ay); ux,uy=(bx-ax)/L,(by-ay)/L; v=(X-ax)*ux+(Y-ay)*uy; q=(X-ax)*-uy+(Y-ay)*ux
    # (the user, 2026-12-28: the grip is leather, so it doesn't shine: metal only)
    leather=(v<L+10)&(raw[...,2]>raw[...,0]+.02)&(poly(p)>0)|(v>42)&(v<L-14); LEATHER[n]=leather&(poly(p)>0)
    MASK[n]*=1-np.clip(nd.gaussian_filter(nd.binary_dilation(leather,iterations=2).astype(np.float32),.8)*1.6,0,1)
    # down the grip a little aslant, then out along the crossguard both ways and into the blade
    k=smooth((v-L+16)/16); WAY[n]=(1-k)*(v+.35*q)+k*(L+np.abs(q)+.9*np.maximum(v-L,0))
END=215.; TINT=np.array([1,.93,.72])
cut=lambda p:p.reshape(p.shape[0]//2,2,p.shape[1]//2,2,-1).mean((1,3)).astype(np.float32)
def glint(n,x):
    """The glint alone (light to add) in its sword's box, x of the way through; nothing at 0 and 1."""
    x0,y0,x1,y1=SWORD[n][3]; z=np.s_[y0:y1,x0:x1]; c=-34+(END+34)*x; d=WAY[n][z]-c
    b=np.exp(-(d/9)**2)+.3*np.exp(-(np.where(d<0,d/30,d/14))**2); b=b*smooth(x/.06)*smooth((1-x)/.12)
    return cut((MASK[n][z]*b)[...,None]*(.6*raw[z][...,:3]+.55*TINT*(.3+.7*lum[z][...,None])))
FLIP={n:list(ThreadPoolExecutor(2).map(lambda k:glint(n,k/(N-1)),range(N))) for n in SWORD}
# The eyes: a warm haze over the silver, a bright middle.
e=((raw[...,0]>.85)&(raw[...,1]>.6)&(raw[...,2]<.5)&(Y>190)&(Y<220)&(((X>314)&(X<362))|((X>430)&(X<478)))).astype(np.float32)
g_=lambda s:(lambda q:q/q.max())(nd.gaussian_filter(e,s))
hz=np.clip(.62*g_(9)+.30*g_(22),0,1); hot=np.clip(g_(3),0,1); ea=raw[...,3]*np.clip(np.maximum(hz,.8*hot),0,1)
EYES=half(np.dstack([ea[...,None]*np.dstack([np.interp(hot,[0,.5,1],q) for q in ((1,1,1),(.72,.84,.97),(.16,.32,.72))]),ea]))
# The halo: a round light behind the head, its beams of two lengths; gone before the portrait's hole and the swords' feet.
HX,HY=397,232; R=np.hypot(X-HX,Y-HY); A=np.arctan2(X-HX,HY-Y); low=smooth((1.95-np.abs(A))/.7)
def halo(ph):
    beam=(.5+.5*np.cos(A*18+ph))**1.5*(.7+.3*np.cos(A*7+ph)); reach=34+26*beam; out=np.maximum(R-88,0)
    a=(.62+.38*beam)*np.exp(-(out/reach)**1.7)*low*smooth((215-R)/60)
    return half(np.dstack([a[...,None]*np.dstack([np.interp(out,[0,30,80],q) for q in ((1,1,1),(.86,.76,.62),(.42,.26,.10))]),a]))
HALO=[halo(0),halo(np.pi)]
# (the user, 2026-12-28: the glow stays on. Only its beams change places, slowly; together they stay as bright.)
def eyes(sec): return .9
def rays(sec): c=.32*np.cos(T*sec/LOOP); return .85*(.5+c),.85*(.5-c)
# (the user, 2026-12-28: light shimmers off the main part of the frame every now and then, the shield too)
# One FlipBook of 32 pictures (ADD, over the art), 128x256 each, over the box SBOX: a soft band of light crossing the metal from the
# upper left to the lower right. Metal only: no cloth, no holes, nothing on the name bar; a third as strong on the lion's face; most on the shield.
SBOX=(40,130,744,834); SSTART,SRUN=6.6,1.9; z=np.s_[SBOX[1]:SBOX[3],SBOX[0]:SBOX[2]]
cloth=nd.binary_dilation(nd.binary_opening((raw[...,2]>raw[...,0]*1.12+.02)&(Y>690),iterations=1),iterations=3)
SHIELD=poly([(346,722),(394,698),(442,722),(438,772),(394,812),(350,772)]); FACE=poly([(272,190),(330,150),(466,150),(522,190),(512,262),(462,290),(470,385),(397,402),(322,385),(334,290),(282,262)],8)
diamond=poly([(236,590),(346,698),(236,808),(126,698)]); ring=(np.hypot(X-395,Y-545)<232)
ok=(raw[...,3]>.95)&(lum>.2)&((Y<690)|(SHIELD>0)|(diamond>0)|(ring&~cloth))&~(cloth&(SHIELD==0)&(diamond==0))
for n in SWORD: ok&=~((poly(SWORD[n][0])>0)&(Y<285))
METAL=nd.gaussian_filter(nd.binary_erosion(ok,iterations=4).astype(np.float32),1.5)*(1-.68*FACE)*(1+.5*SHIELD)*smooth((735-X)/70)
SWAY=(.8*(X-40)+.6*(Y-130))[z]; SCOL=(METAL*smooth((lum-.15)/.5))[z][...,None]*(.55*raw[z][...,:3]+.3*TINT*lum[z][...,None])
def shimmer(x):
    d=SWAY-(-110+(SWAY.max()+220)*x); b=(np.exp(-(d/42)**2)+.3*np.exp(-((d+75)/22)**2))*smooth(x/.05)*smooth((1-x)/.05)
    im=SCOL*b[...,None]; return im if BIG else np.dstack([np.asarray(Image.fromarray(im[...,i]).resize((128,256),Image.BOX).resize((352,352),Image.BILINEAR)) for i in range(3)])
SCOL=SCOL.astype(np.float32); BIG=False; SHEET=[shimmer(np.float32(k/(N-1))) for k in range(N)]
def frame(sec):
    p=OLD.copy(); u=np.zeros_like(p)
    for h,k in zip(HALO,rays(sec)): q=h*k; u=q+u*(1-q[...,3:])
    p+=u*(1-p[...,3:]); q=EYES*eyes(sec); p=q+p*(1-q[...,3:])
    for n in SWORD:
        x=(sec%LOOP-START[n])/RUN
        x0,y0,x1,y1=(v//2 for v in SWORD[n][3])
        if 0<=x<1: p[y0:y1,x0:x1,:3]+=FLIP[n][int(x*N)]
    x=(sec%LOOP-SSTART)/SRUN
    if 0<=x<1: p[65:417,20:372,:3]+=SHEET[int(x*N)]
    p[...,:3]=np.minimum(p[...,:3],1); return p
