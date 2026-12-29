"""Your target's and focus's class frames: plain, only the ring, the bars' frame, the name strip and the level's plate (the user, 2026-12-29: all the art
was too much there). Each is rebuilt from clean stretches of its own painting, Media/<class>_frame.png; make_class_art.py target writes them, flipped.
make(key, ground) -> the picture (1024x1536x4, 0..1), its holes, the name's room (from, to, middle: pixels), all as on your own frame's side.
"""
import os

import numpy as np
from PIL import Image
from scipy import ndimage as nd
HERE = os.path.dirname(os.path.abspath(__file__))
H,W=1024,1536
v,u=np.mgrid[:H,:W].astype(np.float32)
# c: the ring's middle and inner radius; band: how far out it goes; put: (from, to, source from, source to) degrees, back and forth;
# T, M, B: clean columns of the name strip, the line between the bars, the bottom rail; y: health and power's rows, lip: the strip's top rail ends; up: that rail that much higher (a strip too thin for a name).
K=dict(
 warrior=dict(c=(394.8,542.9,180.6),band=48,put=[(110,362,68,1)],T=(705,900),M=(700,1250),B=(640,1240),lip=366),
 paladin=dict(c=(394.1,542.1,183.),band=46,put=[(70,160,68,8),(216,324,216,162)],T=(760,1330),M=(650,1380),B=(770,1380),lip=344),
 priest=dict(c=(393.7,541.7,183.1),band=31,put=[(110,162,110,60),(214,324,214,162)],T=(770,1170),M=(650,1380),B=(650,1370),lip=372),
 evoker=dict(c=(394.3,541.7,178.7),band=53,put=[(108,160,108,60),(236,304,236,165)],T=(800,1170),M=(650,1400),B=(650,1390),lip=374),
 shaman=dict(c=(393.7,541.5,182.1),band=31,put=[(20,162,18,-16),(246,299,246,165)],T=(840,1300),M=(790,1380),B=(870,1360),lip=370,up=14),
 mage=dict(c=(393.9,542.3,182.9),band=47,put=[(108,162,108,60),(243,297,60,107)],T=(750,1300),M=(650,1390),B=(760,1340),lip=374),
 druid=dict(c=(395.1,542.9,180.4),band=48,put=[(36,362,36,1)],T=(770,1250),M=(650,1380),B=(930,1370),lip=360),
 monk=dict(c=(398.7,547.,164.7),band=69,put=[(63,78,117,102),(76,104,166,194),(102,115,63,76),(108,162,63,74),(243,260,75,62),(256,284,166,194),(281,299,62,75)],T=(800,1290),M=(690,1370),B=(885,1140),lip=360,y=(442,566,585,650)),
 warlock=dict(c=(394.1,538.7,180.5),band=44,put=[(18,162,160,200),(198,322,198,160)],T=(800,1040),M=(720,1380),B=(850,1240),lip=346,low=669),
 hunter=dict(c=(394.3,541.5,182.2),band=40,put=[(108,162,108,64),(243,299,197,241)],T=(925,1130),M=(650,1390),B=(780,1240),lip=352),
 rogue=dict(c=(395.1,541.5,180.2),band=43,put=[(36,62,36,8),(110,162,8,36),(172,192,36,8),(222,318,186,200),(342,366,188,200)],blend=4,T=(840,1170),M=(650,1380),B=(730,1380),lip=354),
 deathknight=dict(c=(423.7,543.8,161.3),band=46,put=[(0,360,10,24)],T=(700,1060),M=(700,1230),B=(650,1200),lip=362,y=(456,567,583,643)),
 demonhunter=dict(c=(396.8,541.4,180.8),band=44,put=[(76,310,76,8)],T=(800,1230),M=(650,1380),B=(650,1380),lip=364))
RIGHT=1402
LV=(235.,699.)
def plate(k):
    x,y=u-LV[0],v-LV[1]; r,t=np.hypot(x,y),np.degrees(np.arctan2(y,x))
    poly=lambda n,R:r*np.cos(np.radians((t+90)%(360/n)-180/n))<R*np.cos(np.pi/n)
    if k=='paladin': return (abs(x)+abs(y)<111)|(r<78)
    if k=='evoker': return poly(8,93)
    if k=='mage': return poly(6,93)
    if k=='shaman': return (r<78)|(abs(abs(x)-60)+abs(abs(y)-61)<21)
    if k=='warlock': return (r<75)|((np.minimum(abs(x),abs(y))<(112-r)*.32)&(r<112))
    if k=='deathknight': return (u>152)&(u<331)&(v>610)&(v<789)
    if k=='demonhunter': return r<79+9*np.clip(1-abs((t+22.5)%45-22.5)/9,0,1)
    return r<dict(warrior=91,priest=78,druid=88,monk=83,hunter=81,rogue=84)[k]
def rounded(m,n=13):
    """A hole with its corners rounded, n pixels."""
    return m&(nd.distance_transform_edt(~(nd.distance_transform_edt(m)>n))<=n)
def pong(t,n): t=np.mod(t,2*n); return np.where(t<n,t,2*n-t)
def soft(mask,s=1.): return nd.gaussian_filter(mask.astype(np.float32),s)
def over(top,bot): return top+bot*(1-top[...,3:])
def ink(mask,wide=6,shade=.55):
    """The dark line round a part and its small shadow."""
    d=nd.distance_transform_edt(~mask); a=np.clip(wide+.5-d,0,1)*.94
    a=np.maximum(a,np.clip(1-(d-wide)/12,0,1)*shade*.5)
    o=np.zeros(mask.shape+(4,),np.float32); o[...,:3]=np.array([.035,.03,.04])*a[...,None]; o[...,3]=a
    return o
def make(k, ground):
    q=K[k]; a=np.asarray(Image.open(os.path.join(HERE, k+'_frame.png')).convert('RGBA')).astype(np.float32)/255
    pre=np.dstack([a[...,:3]*a[...,3:],a[...,3]])
    cx,cy,R=q['c']; h0,h1,p0,p1=q.get('y',(442,570,580,645))
    r,t=np.hypot(u-cx,v-cy),np.degrees(np.arctan2(v-cy,u-cx))%360
    # The ring.
    zone=(r>R-14)&(r<R+q['band']+10); yy,xx=np.where(zone); rr,tt=r[zone],t[zone]
    def take(deg):
        g=np.radians(deg); return np.stack([nd.map_coordinates(pre[...,i],[cy+rr*np.sin(g),cx+rr*np.cos(g)],order=1) for i in range(4)],1)
    ring=take(tt)
    for d0,d1,s0,s1 in q['put']:
        whole=d1-d0>=359.9
        w=(tt-d0)%360; inside=w<=d1-d0
        s=s0+np.sign(s1-s0)*pong(w,abs(s1-s0))
        e=1. if whole else np.clip(np.minimum(w,d1-d0-w)/q.get('blend',1.6),0,1)
        e=(e*inside)[:,None]; ring=ring*(1-e)+take(s)*e
    layer=np.zeros((H,W,4),np.float32); layer[yy,xx]=ring
    edge=np.clip(R+q['band']-r+.5,0,1)*np.clip(r-(R-3)+.5,0,1)
    layer*=edge[...,None]; rm=(r<R+q['band'])&(r>R-2)
    ring=over(layer,ink(rm))
    # The bars' frame: clean columns back and forth, the bottom rail turned up the right side.
    def cols(x,rng): return rng[0]+pong(x-rng[0],rng[1]-rng[0])
    def pick(y,x): return np.stack([nd.map_coordinates(pre[...,i],[y,x],order=1) for i in range(4)],-1)
    bars=np.zeros((H,W,4),np.float32)
    mid=(h1+p0)//2
    for lo,hi,rng in ((290,h0+30,q['T']),(h1-30,p0+30,q['M']),(p1-30,780,q['B'])): bars[lo:hi]=pick(v[lo:hi],cols(u[lo:hi],rng))
    up=q.get('up',0); lip=q['lip']-up
    if up: cut=q['lip']+14; bars[290-up:cut-up]=bars[290:cut].copy(); bars[cut-up:cut]=bars[cut:cut+up][::-1].copy()
    clean=lambda y,rng:np.median(pre[y,rng[0]:rng[1],3])
    low=max(y for y in range(p1,770) if clean(y,q['B'])>.9); top=min(y for y in range(300,h0) if clean(y,q['T'])>.9)-up
    low=q.get('low',low); wide,high=low-p1,lip-top
    # (a rail up the side from the bottom one)
    side=(u>RIGHT-1)&(v>290)&(v<790); d=u-RIGHT
    corner=np.where(v>p1,d>=v-p1,np.where(v<lip,d/wide>=(lip-v)/high,True))
    m=side&corner; y,x=np.where(m)
    bars[side&(d>wide+24)]=0; bars[v<top-7]=0
    bars[y,x]=np.stack([nd.map_coordinates(pre[...,i],[p1+d[m],cols(v[m]+400,q['B'])],order=1) for i in range(4)],-1)
    bars[(u>RIGHT+wide+7)|(v>low+7)]=0
    if 'low' in q: cut=(v>=low-2)|(u>=RIGHT+wide-2); bars[cut]=0
    box=lambda y0,y1:(u<RIGHT)&(v>=y0)&(v<y1)&(u>cx)
    out=r>R+q['band']+4
    holes={'health':box(h0,h1)&out,'power':box(p0,p1)&out,'face':r<R-2}
    
    for n in ('health','power'): holes[n]=rounded(holes[n])
    for n,(y0,y1) in (('health',(h0,h1)),('power',(p0,p1))):
        full=box(y0,y1)&out; bars[full]=0; crn=full&~holes[n]; bars[crn]=(.03,.03,.035,1)
    bars*=np.clip(u-cx,0,1)[...,None]*(r>R+8)[...,None]
    solid=(bars[...,3]>.6)|((u>cx)&(u<RIGHT+2)&(v>h0-4)&(v<p1+4)); bars=over(bars,ink(solid)*((u>cx)[...,None]))
    if k=='warlock':            # (the game's fire is green)
        hot=np.clip((ring[...,0]-ring[...,2]-.22)/.2,0,1)[...,None]; ring=ring*(1-hot)+ring[...,[2,0,1,3]]*np.array([1.1,1.,.55,1.])*hot
    pic=over(ring,bars)
    # The level's plate on top; the Rogue's bottle off his.
    for n in ('health','power','face'): pic[holes[n]]=0
    pm=plate(k); lay=pre.copy(); lr,lt=np.hypot(u-LV[0],v-LV[1]),np.degrees(np.arctan2(v-LV[1],u-LV[0]))%360
    if k=='rogue':
        z=pm&(lt>178)&(lt<268); s=np.radians(178+(lt[z]-178)*0-(lt[z]-178)); lay[z]=np.stack([nd.map_coordinates(pre[...,i],[LV[1]+lr[z]*np.sin(s),LV[0]+lr[z]*np.cos(s)],order=1) for i in range(4)],-1)
    lab,_=nd.label(lay[...,3]<.5); lh=lab==lab[int(LV[1]),int(LV[0])]; holes['level']=lh&(lr<92)
    far=np.clip(lr/95,0,1)[...,None]; g=np.array(ground[0])*(1-far)+np.array(ground[1])*far
    lay=lay*soft(pm,.8)[...,None]
    under=np.dstack([g*1.,np.ones((H,W))])*soft(nd.binary_dilation(holes['level'],iterations=3)&pm,.8)[...,None]
    pic=over(over(lay,under),over(ink(pm),pic))
    # The name's room: from the ring to the frame's end, a little in from both.
    y=(lip+h0-16)/2; name=(cx+np.sqrt((R+q['band'])**2-(y-cy)**2)+10,RIGHT-10,y)
    a=np.clip(pic,0,1); return np.dstack([np.clip(a[...,:3]/np.maximum(a[...,3:],1/255),0,1),a[...,3]]).astype(np.float32),holes,name
