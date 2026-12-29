"""The Shaman's frame moving: the rocks float, the lava in the shoulders glows, the gems light in turn, small lightning on the tusks. Only a preview.
In the game: a FlipBook of 32 pictures per big rock (its chain bends with it), a moved picture per loose rock,
a glow picture faded per gem, and BOLTS still pictures per tusk, each faded in and out at its own times in one 12 s round."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
import os,time
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
from scipy.sparse import coo_matrix
from scipy.sparse.linalg import spsolve
ROOT=HERE; Q=.5; T=2*np.pi; LOOP=12.; N=32; STEP=.04
raw=np.asarray(Image.open(ROOT+'Media/shaman_frame.png').convert('RGBA')).astype(np.float32)/255
FULL=np.dstack([raw[...,:3]*raw[...,3:],raw[...,3]]); raw=raw[:,:768]; PRE=FULL[:,:768]; H,W=raw.shape[:2]   # (nothing right of the ring moves)
Y,X=np.mgrid[:H,:W].astype(np.float32); AL=raw[...,3]
half=lambda p:p.reshape(p.shape[0]//2,2,p.shape[1]//2,2,-1).mean((1,3))
def poly(p):
    m=Image.new('L',(W,H)); ImageDraw.Draw(m).polygon([tuple(q) for q in p],fill=255); return np.asarray(m)>0
T0=time.time(); clock=lambda n:os.environ.get('CLOCK') and print(n,round(time.time()-T0,1))
# ---- the rocks
def spread(one,nil,box):
    """1 on the rock, 0 on what stays still, evenly between: so nothing tears."""
    x0,y0,x1,y1=box; o,z=one[y0:y1,x0:x1],nil[y0:y1,x0:x1].copy(); z[[0,-1]]=1; z[:,[0,-1]]=1; z&=~o
    h,w=o.shape; n=h*w; i=np.arange(n).reshape(h,w); f=(~(o|z)); fi=i[f]; r=[np.arange(n)]; c=[np.arange(n)]; v=[np.ones(n)]
    for d in (1,-1,w,-w): r.append(fi); c.append(fi+d); v.append(np.full(len(fi),-.25))
    s=spsolve(coo_matrix((np.concatenate(v),(np.concatenate(r),np.concatenate(c)))).tocsc(),o.ravel().astype(float)); return s.reshape(h,w).astype(np.float32)
c2a=lambda q:[(80+x/3.077,80+y/3.077) for x,y in q]; mir=lambda q:[(788-x,y) for x,y in q]
ROCK=c2a([(35,480),(35,200),(120,115),(280,80),(405,90),(398,190),(356,330),(318,362),(250,345),(212,395),(205,428),(130,460)])
NECK=c2a([(200,424),(208,388),(250,336),(318,352),(352,338),(366,385),(397,420),(385,475),(345,502),(290,470),(250,478),(232,468),(203,462)])   # the chain and rock that bend between the two
grow=lambda m,n:nd.binary_dilation(m,iterations=n)
r2a=lambda q:[(500+x/3.077,80+y/3.077) for x,y in q]
LOOSE=[poly(q) for q in (c2a([(405,20),(470,20),(515,75),(500,140),(480,190),(430,190),(405,110)]),c2a([(65,560),(105,520),(165,516),(200,525),(203,560),(165,618),(70,612)]),
       r2a([(440,472),(540,466),(575,520),(572,570),(558,625),(500,608),(442,592)]))]
# (The user, 2026-12-29: "shoulders arent animated": the rocks rose under 2 pixels on the screen. Three times that now, the chips twice.)
# name, what moves, what may not, box, seconds a round, start, up (art px), lean (degrees), smooth?
solid=AL>.7
PART=[('left',poly(ROCK),poly(ROCK)|poly(NECK),(84,56,250,262),6.,.10,28,3,False),
      ('right',poly(mir(ROCK)),poly(mir(ROCK))|poly(mir(NECK)),(538,56,704,262),6.,.62,27,-3,False),
      ('chip top',LOOSE[0],LOOSE[0],(194,46,266,160),4.,.35,20,9,True),
      ('chip left',LOOSE[1],LOOSE[1],(84,212,160,296),4.,.80,13,-8,True),
      ('chip right',LOOSE[2],LOOSE[2],(628,198,704,296),3.,.15,13,8,True)]
# each piece its own layer; what's left stays put. (Paint is cut sharp, the soft shadow is shared out softly.)
BASE=PRE.copy(); LAYER=[]
def edge(h,w,k=5):   # 0 at the sides of a piece's box, so its shadow has no cut
    y,x=np.mgrid[:h,:w]; return np.clip(np.minimum(np.minimum(x,w-1-x),np.minimum(y,h-1-y))/k,0,1)
def owner(m,box):   # what is nearer to this piece's paint than to anything else's is its own (outline and shadow too)
    a,b,c,d=box; z=np.s_[b-20:d+20,a-20:c+20]; core=AL[z]>.95; m=nd.binary_closing(m[z],iterations=3); o=np.zeros_like(solid)
    o[z]=m|(~core&(nd.distance_transform_edt(~(core&m))<nd.distance_transform_edt(~(core&~m)))); return o
PART=[(n,m,owner(own,box),box,*q) for n,m,own,box,*q in PART]
for n,m,own,(a,b,c,d),*_ in PART:
    soft=edge(d-b,c-a)*nd.gaussian_filter(own[b:d,a:c].astype(np.float32),2.5); t=np.where(AL[b:d,a:c]>.95,own[b:d,a:c],soft)[...,None]; LAYER.append(BASE[b:d,a:c]*t); BASE[b:d,a:c]*=1-t
def fields():
    o=[]
    for n,m,own,(a,b,c,d),*_ in PART:
        if n.startswith('chip'): o.append(np.ones((d-b,c-a),np.float32))
        else: o.append(spread(m,solid&~own,(a,b,c,d)))
    return o
FIELD=fields()
ROCKBOX=(80,20,710,300)
def bend(t):
    x0,y0,x1,y1=ROCKBOX; o=BASE[y0:y1,x0:x1].copy()
    for (n,m,_,(a,b,c,d),sec,ph,up,lean,smooth),f,l,(px,py) in zip(PART,FIELD,LAYER,MID):
        s=(t/sec)%1; s=s if smooth else np.floor(s*N+1e-6)/N; s=T*(s+ph)
        g=np.radians(lean)*np.sin(s+1.1); x,y=X[b:d,a:c],Y[b:d,a:c]; dy=f*(-up*(.45-.55*np.cos(s))+g*(x-px)); dx=-f*g*(y-py)
        p=np.dstack([nd.map_coordinates(l[...,i],[y-b-dy,x-a-dx],order=1) for i in range(4)]); z=o[b-y0:d-y0,a-x0:c-x0]; z[:]=p+z*(1-p[...,3:])
    return o.reshape((y1-y0)//2,2,(x1-x0)//2,2,4).mean((1,3))
MID=[(np.nonzero(p[1])[1].mean(),np.nonzero(p[1])[0].mean()) for p in PART]
clock('rocks')
# ---- the lava in the shoulders: its cracks sink to a dark ember, a glow runs up through them and lights the stone beside them (the copper stays)
LAVA=4.; _c=np.where(AL[...,None]>.05,BASE[...,:3]/np.maximum(BASE[...,3:],.05),0); _r=_c[...,0]; _b=_c[...,2]; _s=(_c.max(2)-_c.min(2))/np.maximum(_c.max(2),.02)
HOT=np.clip((_r-.70)*5,0,1)*np.clip((_r-_b-.42)*5,0,1)*np.clip(_s*5-3.4,0,1)*(BASE[...,3]>.8)
CRACK=[[(146,280),(164,276),(228,316),(222,352),(180,352),(146,300)],[(108,362),(134,362),(134,406),(104,406)]]; SHOULDER=[]
for side in (0,1):
    m=np.zeros_like(solid)
    for p in CRACK: m|=poly(mir(p) if side else p)
    h=HOT*m; ys,xs=np.nonzero(h>.2); a,b,c,d=(xs.min()-30)//2*2,(ys.min()-30)//2*2,(xs.max()+32)//2*2,(ys.max()+32)//2*2; z=np.s_[b:d,a:c]; h=nd.gaussian_filter(h[z],.7)
    w=np.clip(nd.gaussian_filter(nd.binary_dilation(h>.2,iterations=17).astype(np.float32),4)*1.04-.02,0,1)*np.clip((Y[z]-263)/6,0,1)*BASE[z][...,3]   # (its light ends under the rock)
    SHOULDER.append(((a,b,c,d),h,_c[z],w[...,None],Y[z]))
def lava(side,k):
    """Picture k of 32: colors times alpha. (0 is bright: what shows with Animation off. The right one runs .9 s ahead.)"""
    _,h,col,w,y=SHOULDER[side]; s=k/32+.35+(.22 if side else 0); v=.5-.5*np.cos(T*s); at=457-((s+.12)%1)*252; band=np.exp(-((y-at)/21)**2)
    heat=np.clip(.05+.5*v+.85*band,0,1.25)[...,None]; ember=col*np.array([.36,.13,.12]); on=np.clip(heat,0,1); H=h[...,None]
    lit=ember+(np.clip(col*1.08+np.array([0,.07,.02]),0,1)-ember)*on+np.array([.25,.34,.24])*np.clip(heat-.72,0,1)*1.3; q=col*(1-H)+np.clip(lit,0,1)*H
    near=nd.gaussian_filter(h*heat[...,0],4.5)[...,None]+nd.gaussian_filter(h*heat[...,0],12)[...,None]*1.5
    return np.dstack([np.clip(q+near*np.array([1,.36,.06])*.95*(1-H),0,1)*w,w]).astype(np.float32)
# ---- the gems: middle, radius, color of the glow, when each one lights (seconds)
GEM=[((124,492),21,(1,.86,.25),(.6,6.9)),((123,576),21,(1,.45,.08),(3.4,9.9)),((582,692),23,(.62,.68,.95),(2.0,8.3)),((516,750),23,(.25,.6,1),(4.7,11.1)),((393,789),25,(1,.72,.15),(5.8,.0))]
RISE,FALL=.45,1.15
def lit(t,ts):
    v=0
    for a in ts:
        if a==0: continue
        d=(t-a)%LOOP
        if d<RISE: v=max(v,.5-.5*np.cos(np.pi*d/RISE))
        elif d<RISE+FALL: v=max(v,.5+.5*np.cos(np.pi*(d-RISE)/FALL))
    return v
GLOW=[]
for (x,y),r,col,_ in GEM:
    d=np.hypot(X-x,Y-y); dia=y==789; e=d if not dia else (np.abs(X-x)/30+np.abs(Y-y)/45)*r; d=d if not dia else np.hypot((X-x)*1.25,(Y-y)*.85)
    inside=np.clip((r-e)/3+.5,0,1); halo=np.exp(-(np.clip(d-r*.6,0,None)/(r*.75))**2)*np.clip((r*3-d)/r,0,1); c=np.array(col,np.float32)
    # the stone itself brighter in its own color, a soft light round it (added light, so nothing is painted over)
    stone=inside[...,None]*(raw[...,:3]*.3+c*.28+np.clip(1-e/(r*.7),0,1)[...,None]*.18); add=np.maximum(stone,halo[...,None]*c*.42)*np.clip(AL,0,1)[...,None]
    h=half(add); y0,x0=int(y*Q-r*1.7),int(x*Q-r*1.7); s=int(r*3.4); GLOW.append((np.s_[y0:y0+s,x0:x0+s],h[y0:y0+s,x0:x0+s].astype(np.float32)))
clock('gems')
# ---- lightning on the tusks
TUSK={'right':[(424,848),(475,829),(530,799),(582,760),(624,716),(650,680),(680,662)],
      'left':[(82,664),(106,695),(122,728),(146,765),(182,790),(240,809),(300,833),(346,849)]}
ringoff=(np.hypot(X-236,Y-695)>88)&(np.hypot(X-582,Y-692)>37)&(np.hypot(X-516,Y-750)>37)&(np.hypot(X-397,Y-543)>214)&~((np.abs(X-175)+np.abs(Y-760))<24)&~((np.abs(X-296)+np.abs(Y-760))<24)
FREE=nd.gaussian_filter(ringoff.astype(np.float32),1.2)
VY,VX=np.s_[620:900],np.s_[40:740]; AV=AL[VY,VX,None]; FV=FREE[VY,VX,None]
def bolt(path,a,b,seed):
    g=np.random.default_rng(seed); p=np.array(path,float); L=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]; at=lambda s:np.array([np.interp(s,L,p[:,0]),np.interp(s,L,p[:,1])])
    s=a*L[-1]; pts=[]
    while s<b*L[-1]:
        q,w=at(s),at(min(s+4,L[-1]))-at(s-4); n=np.array([-w[1],w[0]])/np.hypot(*w); wide=np.interp(min(s,L[-1]-s) if path is TUSK['left'] else s,[0,60,200],[2,7,13]); pts.append(q+n*g.uniform(-1,1)*wide); s+=g.uniform(11,22)
    im=Image.new('L',(W*2,H*2)); d=ImageDraw.Draw(im); P=[tuple(2*v) for v in pts]; d.line(P,fill=255,width=7,joint='curve')
    k=g.integers(1,max(2,len(pts)-2)); q=pts[k]; w=pts[min(k+1,len(pts)-1)]-q; ang=np.arctan2(w[1],w[0])+g.choice([-1,1])*.7; f=[q]
    for _ in range(2): ang+=g.uniform(-.5,.5); f.append(f[-1]+np.array([np.cos(ang),np.sin(ang)])*g.uniform(9,14))
    d.line([tuple(2*v) for v in f],fill=170,width=4,joint='curve')
    c=(np.asarray(im.resize((W,H),Image.BOX)).astype(np.float32)/255)[VY,VX]; near=nd.gaussian_filter(c,4); far=nd.gaussian_filter(c,13)
    l=(c[...,None]*np.array([.85,.95,1])+np.clip(near*1.9,0,1)[...,None]*np.array([.22,.5,.95])+np.clip(far*3.2,0,1)[...,None]*np.array([.08,.22,.4])*AV)*FV
    h=np.zeros((H//2,W//2,3),np.float32); h[310:450,20:370]=l.reshape(140,2,350,2,3).mean((1,3)); ys,xs=np.nonzero(h.max(-1)>.004); z=np.s_[ys.min():ys.max()+1,xs.min():xs.max()+1]; return z,h[z]
BOLT={'right':[bolt(TUSK['right'],a,b,s) for a,b,s in ((.02,.42,1),(.05,.5,12),(.4,.95,3),(.3,.75,4),(.62,1,5))],
      'left':[bolt(TUSK['left'],a,b,s) for a,b,s in ((.5,.98,6),(.55,1,7),(.0,.36,8),(.02,.4,9),(.3,.75,10))]}
clock('bolts')
# when (seconds), which: a flash is one picture for .04 to .08 s, then often a second one, fading
# (The user, 2026-12-28: infrequent. Three strikes in the 12 s round, unevenly apart.)
STRIKE={'right':[(1.6,0,1),(9.2,3,2)],'left':[(6.0,3,4)]}   # when, first arc, second arc
FLASH={s:[(round(t/STEP)+d,i if d<3 else j,a) for t,i,j in q for d,a in ((0,.8),(1,.55),(3,.9),(4,.45),(5,.18))] for s,q in STRIKE.items()}
OLD=half(FULL).astype(np.float32)
def frame(t):
    p=OLD.copy(); x0,y0,x1,y1=[v//2 for v in ROCKBOX]; p[y0:y1,x0:x1]=bend(t)
    for side in (0,1):
        l=half(lava(side,int(t/LAVA%1*32+1e-6))); a,b,c,d=[v//2 for v in SHOULDER[side][0]]; q=p[b:d,a:c]; q[:]=l+q*(1-l[...,3:])
    for (z,g),(_,_,_,ts) in zip(GLOW,GEM):
        v=lit(t,ts)
        if v: p[z][...,:3]+=g*v
    k=int(round(t/STEP))
    for s in FLASH:
        for f,i,a in FLASH[s]:
            if f==k: z,b=BOLT[s][i]; p[z][...,:3]+=b*a
    np.clip(p,0,1,p); return p
