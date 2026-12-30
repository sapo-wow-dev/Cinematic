"""Themes 2.0's small frames: your pet's, a party member's, a target's target's, drawn from the class paintings (the user, 2026-12-29: 'Add them all').
The class's own ring and rails, small, and one emblem of its painting at the lower left; the plain one (a creature's, a party pet's) silver, no
emblem, its name strip cut out (Textures/CreatureLittleStrip.tga under it, tinted by its side).
From the repo root: python Media/make_little_art.py [class ... creature]
Textures/<Class>Little.tga (256x128), <Class>LittleTiny.tga (128x64), <Class>LittleHoles.tga (128x64: the face and the bars, less what lies over them).
Points are the game's 120x49 frame's; the boxes are in Style/Class/ClassFrames.lua (LITTLE). Dev copy only (.pkgmeta).
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

import make_class_art as A
import make_class_plain as M

Z=16; W,H=136,60; OX,OY=8,5            # pixels a point; the canvas, and where the game's frame starts in it
CX,CY,FACE=23.5,23.5,17.4             # the face
BADGE=.7                              # the emblems' size, of the points in D (the user, 2026-12-29: 'too big')
RIGHT=117.6; Y=[4.6,6.5,17.0,18.9,29.7,31.0,37.5,39.4]     # top, strip, strip's end, health, its end, power, its end, bottom
# One emblem each: its outline (pixels of the painting), or a round one (x, y, radius); how big (points).
D=dict(
 warrior=([(275,150),(300,165),(330,225),(350,195),(395,186),(440,195),(465,225),(490,160),(515,150),(528,200),(515,250),(480,270),(480,395),(430,440),(360,440),(314,395),(314,270),(280,250),(264,200)],20),
 warlock=([(290,250),(340,230),(400,250),(460,230),(510,250),(530,330),(480,400),(450,450),(350,450),(320,400),(270,330)],20),
 druid=((397,285,120),17), monk=((398.6,302,94),17),
 paladin=([(258,150),(300,135),(395,138),(490,135),(535,150),(530,215),(482,262),(490,330),(460,390),(395,408),(335,390),(303,330),(312,262),(264,215)],20),
 mage=([(298,335),(345,285),(394,265),(445,285),(490,335),(450,368),(446,440),(394,475),(342,440),(338,368)],20),
 hunter=([(290,230),(340,238),(395,238),(450,238),(500,230),(495,330),(450,390),(430,460),(365,460),(345,390),(300,330)],20),
 shaman=([(260,185),(310,200),(350,170),(394,150),(440,170),(480,200),(528,185),(500,270),(485,340),(440,400),(430,425),(358,425),(348,400),(303,340),(288,270)],20),
 rogue=([(394,112),(440,136),(494,200),(520,270),(535,385),(470,398),(430,428),(394,444),(358,428),(318,398),(253,385),(268,270),(294,200),(348,136)],20),
 priest=([(318,130),(394,126),(472,130),(484,200),(472,280),(447,338),(394,366),(343,338),(318,280),(304,200)],20),
 evoker=([(262,108),(312,112),(304,200),(394,192),(486,200),(478,112),(530,108),(548,220),(512,300),(502,390),(394,462),(286,390),(276,300),(241,220)],22),
 deathknight=([(424,160),(452,205),(480,186),(504,240),(524,300),(524,400),(504,476),(470,452),(424,466),(378,452),(344,476),(324,400),(324,300),(344,240),(368,186),(396,205)],21),
 demonhunter=([(300,40),(345,70),(338,185),(394,192),(456,185),(448,70),(492,40),(595,180),(590,290),(500,330),(470,425),(394,432),(320,425),(290,330),(200,290),(196,180)],23))
yy,xx=np.mgrid[:H*Z,:W*Z].astype(np.float32); px,py=(xx+.5)/Z-OX,(yy+.5)/Z-OY
over=lambda t,b:t+b*(1-t[...,3:])
samp=lambda p,x,y:np.stack([nd.map_coordinates(p[...,i],[y,x],order=1,cval=0) for i in range(4)],-1)
def small(key,plain=False):
    """-> the picture (premultiplied), what's behind it: the face and the bars, less the ring and the emblem over them."""
    pic,hole,name=M.make(key,A.GROUND[key]); A.bevel(pic,hole)
    pre=np.dstack([pic[...,:3]*pic[...,3:],pic[...,3]]); q=M.K[key]; cx,cy,R=q['c']; h0,h1,p0,p1=q.get('y',(442,570,580,645)); up=q.get('up',0); lip=q['lip']-up
    col=pic[:,1000:1300,3]; a=np.median(col,1); top=min(y for y in range(290,lip) if a[y]>.97 and pic[y,1000:1300,:3].mean()>.12); low=max(y for y in range(p1,780) if a[y]>.97 and pic[y,1000:1300,:3].mean()>.12)+1
    rise=(h0-16) if key not in ('monk',) else h0-16
    # The rails: rows squeezed piece by piece, columns as they are; under the ring.
    old=[top-16,top,lip,rise,h0,h1,p0,p1,low,low+16]; new=[Y[0]-1.8]+Y+[Y[-1]+1.8]
    v=np.interp(py,new,old,left=0,right=1023); s=.155*.85
    side=max((low-p1)/2.1,8.5); u=1402+(px-RIGHT)*np.where(px>RIGHT,side,1/s); m=(px>CX)       # (every side rail 2.1 points)
    bars=samp(pre,u,v)*m[...,None]*((py>new[0])&(py<new[-1])&(px<RIGHT+4))[...,None]
    st=nd.gaussian_filter((((v>lip+1)&(v<rise+1)&(px<RIGHT)&m).astype(np.float32)),2)[...,None]
    # The ring: its own, small; the level's plate off (the other side, mirrored).
    k=FACE/(R-1)*(.93 if q['band']>60 else 1); rx,ry=(px-CX)/k,(py-CY)/k; r=np.hypot(rx,ry); near=np.hypot(cx+rx-M.LV[0],cy+ry-M.LV[1])<128
    ring=samp(pre,cx+np.where(near,-rx,rx),cy+ry); keep=r<R+q['band']+7; ring=ring*np.clip((R+q['band']+7-r)/3+.5,0,1)[...,None]; ring[r<R-3]=0
    if key=='warlock': import make_warlock_art as W_; ring=W_.small_ring(px,py,CX,CY,FACE,samp)
    out=over(ring,np.where((r<R+q['band']-4)[...,None],0,bars))
    round_=(r<R+2)&(r>=0); bars_=(((py>Y[3]-.3)&(py<Y[4]+.3))|((py>Y[5]-.3)&(py<Y[6]+.3)))&(px<RIGHT+.4)&(px>CX)&(r>R+q['band']-4); back=(round_|bars_).astype(np.float32)
    if plain:
        c=out[...,:3]/np.maximum(out[...,3:],1/255); g=np.clip((c[...,0]-c[...,2]-.03)/.12,0,1)[...,None]*(r>R+22)[...,None]; l=(c@np.array([.4,.45,.15]))[...,None]
        out[...,:3]=(c*(1-g)+l*np.array([1.12,1.14,1.2])*g)*out[...,3:]; cut=st*(r>R+q['band'])[...,None]; lum=np.clip((bars[...,:3]@np.array([.4,.45,.15]))[...,None]*2.6,.35,.85); g=st*(r>R+6)[...,None]; small.strip=np.concatenate([np.repeat(lum,3,-1),g],-1); out=out*(1-cut)
    else:
        art=np.asarray(Image.open(os.path.join(A.HERE,key+'_frame.png')).convert('RGBA')).astype(np.float32)/255; art=__import__('make_warlock_art').green_eyes(art) if key=='warlock' else art; shape,big=D[key]; ms=Image.new('L',(1536*2,1024*2),0); dr=ImageDraw.Draw(ms)
        if len(shape)==3: x,y,rr=shape; dr.ellipse([(x-rr)*2,(y-rr)*2,(x+rr)*2,(y+rr)*2],fill=255)
        else: dr.polygon([(x*2,y*2) for x,y in shape],fill=255)
        ms=np.asarray(ms.resize((1536,1024),Image.BOX)).astype(np.float32)/255*(art[...,3]>.6); ms=nd.binary_opening(ms>.5,iterations=2); lab,n=nd.label(ms); ms=lab==1+np.argmax(nd.sum(ms,lab,range(1,n+1)))
        y,x=np.where(ms); x0,x1,y0,y1=x.min(),x.max(),y.min(),y.max(); kk=big*BADGE/max(x1-x0,y1-y0); mx,my=(x0+x1)/2,(y0+y1)/2
        soft=nd.gaussian_filter(ms.astype(np.float32),1.2)[...,None]; ink=np.clip(1.3/kk-nd.distance_transform_edt(~ms)+.5,0,1)[...,None]*.95
        lay=over(np.dstack([art[...,:3]*soft,soft]),np.dstack([np.full(ms.shape+(3,),.03,np.float32)*ink,ink])).astype(np.float32)
        lay=nd.gaussian_filter(lay,(.35/kk/Z*2,)*2+(0,)) if kk*Z<1 else lay
        dx,dy=9.6,37.2; top_=samp(lay,mx+(px-dx)/kk,my+(py-dy)/kk); out=over(top_,out); back=back*(nd.minimum_filter(top_[...,3],9)<.9)
    return out,back

def write(key):
    p,back=small('paladin' if key=='creature' else key,key=='creature')
    a=np.clip(p[...,3],0,1); pic=np.dstack([np.clip(p[...,:3]/np.maximum(p[...,3:],1/255),0,1),a]).astype(np.float32); n=A.TITLE.get(key,key.capitalize())+'Little'
    if key=='creature': st=small.strip; big=np.asarray(Image.open(os.path.join(A.ROOT,'Textures','CreatureStrip.tga')).convert('RGBA')).astype(np.float32)/255; ref=big[big[...,3]>.5][:,:3].mean(); m=st[...,3]>.5; st[...,:3]*=ref/st[m][:,:3].mean(); A.tga(np.clip(st,0,1).astype(np.float32),(256,128),n+'Strip')
    A.tga(pic,(256,128),n,None,50); A.tga(pic,(128,64),n+'Tiny',None,70); A.tga(np.dstack([back]*4).astype(np.float32),(128,64),n+'Holes')


if __name__=='__main__':
    with ProcessPoolExecutor(6) as ex: list(ex.map(write,sys.argv[1:] or list(A.GROUND)+['creature']))
