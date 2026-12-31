"""The Druid's moving parts, as a preview: the moon's glow, the leaf on top, the two vines under the ring, the purple gem's glow.
Everything here is one Blizzard animation a part:
  LEAF   one FlipBook of 32 pictures (its tip bending, 8 s a round) on a texture turned about its stem (Rotation)
  VINES  one picture each, grown up and down from where it hangs (Scale, y only) and turned a hair (Rotation); under the frame
  MOON, GEM  one picture each, added light (blend ADD), faded (Alpha)
The user, 2026-12-29: only the leaf seemed to move: the vines swung under a pixel at the game's size, so they swing and the lights glow more now.
The user, 2026-12-31: the vines still seemed not to move (they rested half the time and more, Tools/theme-motion.py): uneven swings one after the
other now, no long rest. Their pictures are drawn at the first key (0, and -3.3 degrees): keep it, or make them again.
The user, 2026-12-28: slower, more sporadic. So each part has its own uneven keys with quiet stretches, 24 s a round
(in the game the rounds may differ in length, so the parts never line up the same way twice).
frame(sec) draws the whole frame, half size, colors times alpha. python druid.py writes the map of what moves and the look pictures."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
ROOT=HERE; Q=.5; LOOP=24.; N=32; BEND=8.
raw=np.asarray(Image.open(ROOT+'Media/druid_frame.png').convert('RGBA')).astype(np.float32)/255
H,W=raw.shape[:2]; PRE=np.dstack([raw[...,:3]*raw[...,3:],raw[...,3]]); Y,X=np.mgrid[:H,:W].astype(np.float32); A=raw[...,3]
half=lambda p:p.reshape(H//2,2,W//2,2,-1).mean((1,3)).astype(np.float32)
def poly(p):
    m=Image.new('L',(W,H)); ImageDraw.Draw(m).polygon(p,fill=255); return np.asarray(m)>0
sm=lambda x:x*x*(3-2*x)
def keys(k,t):
    """The value at t, eased in and out between the keys (time, value), as the game's animations do."""
    t%=k[-1][0]
    for (a,u),(b,v) in zip(k,k[1:]):
        if a<=t<=b: return u+(v-u)*(.5-.5*np.cos(np.pi*(t-a)/(b-a)))
SOLID=A>.5; BASE=PRE.copy()

# --- vines: outline, where each hangs, its stretch, its turn (degrees), how late it is
VINE={'left':([(299,850),(321,853),(326,864),(332,873),(338,880),(341,892),(356,912),(356,970),(270,970),(270,905),(294,888),(298,866)],(311,853),0.1213,12.,0.),
      'right':([(470,850),(492,847),(497,856),(508,864),(532,866),(532,930),(456,930),(456,884),(466,862)],(481,848),0.1711,17.,0.)}
BOUNCE={'left':[(0,0),(2.1,-1.35),(4.1,0.45),(6.4,-1.15),(8.3,0.1),(10.3,-1.55),(12.6,0.35),(14.9,-1.1),(16.8,0.2),(19,-1.5),(21.4,0.05),(22.7,-0.65),(24,0)],
        'right':[(0,-0.194),(1.9,1.156),(3.7,-0.494),(5.8,1.006),(7.6,-0.294),(9.5,1.406),(11.7,-0.244),(13.5,1.106),(15.4,-0.594),(17.6,1.056),(19.4,-0.194),(21.5,1.356),(24,-0.194)]}
PIECE={}; MOVES={}
for n,(p,*_) in VINE.items():
    T=poly(p)&SOLID; lab,c=nd.label(T); T=lab==1+np.argmax(nd.sum(T,lab,range(1,c+1)))
    dT,dL=nd.distance_transform_edt(~T),nd.distance_transform_edt(~(SOLID&~T))
    # its soft shadow is shared out by which is nearer, so no line shows
    w=np.where(T,1,np.where(SOLID,0,sm(np.clip(dL/(dT+dL+1e-6),0,1))*sm(np.clip((60-dT)/40,0,1)))).astype(np.float32)
    lap=nd.binary_dilation(T,iterations=5)&SOLID          # (a little more of the picture behind the leaves, so no gap opens)
    PIECE[n]=half(PRE*np.maximum(w,lap)[...,None]); BASE=BASE*(1-w)[...,None]; MOVES[n]=T

# --- the leaf on top: its paint and dark edge; the wood behind is carried on under it
G=(raw[...,1]>raw[...,0]*1.12)&(raw[...,1]>raw[...,2]*1.5)&poly([(396,62),(440,110),(442,150),(424,190),(420,211),(396,211),(384,190),(352,150),(352,120)])&SOLID
lab,c=nd.label(nd.binary_closing(G,iterations=2)); G=nd.binary_fill_holes(lab==1+np.argmax(nd.sum(G,lab,range(1,c+1))))
SKY=poly([(330,40),(460,40),(460,160),(436,163),(429,171),(366,171),(357,163),(330,160)])
LEAF=(nd.binary_dilation(G,iterations=2)|(SKY&SOLID))&SOLID; WOOD=SOLID&~LEAF
dT,dL=nd.distance_transform_edt(~LEAF),nd.distance_transform_edt(~WOOD)
w=np.where(LEAF,1,np.where(SOLID,0,sm(np.clip(dL/(dT+dL+1e-6),0,1))*sm(np.clip((60-dT)/40,0,1)))).astype(np.float32)
soft=np.where(SOLID&~SKY,np.clip(nd.gaussian_filter(LEAF.astype(np.float32),.8)*1.3,0,1)*nd.binary_dilation(LEAF,iterations=1),w)
LP=PRE*np.where(LEAF&SKY,1,soft)[...,None]
BASE=BASE*(1-np.where(LEAF,1,np.where(SOLID,0,w)))[...,None]; MOVES['leaf']=LEAF
for y in range(160,214):          # (each row of what was behind it: from the paint on its left to the paint on its right)
    x=np.where(LEAF[y])[0]
    if len(x): a,b=x.min()-2,x.max()+2; k=np.linspace(0,1,b-a+1)[:,None]; BASE[y,a:b+1]=BASE[y,a]*(1-k)+BASE[y,b]*k
RX,RY=402,203; LONG=132.
SWAY=[(0,-1),(3.2,1),(5.2,6.5),(7.9,1.5),(9.9,3.5),(13,-1.5),(16.6,.5),(18.7,8),(20.4,4),(21.8,5.2),(24,-1)]   # (degrees; + is to the right)
B=np.s_[40:216,320:484]; BH=np.s_[20:108,160:242]
def bend(k):
    """One of the leaf's 32 pictures: turned more the farther from the stem, its tip late, its blade a little narrower as it turns."""
    a=2*np.pi*k/N; u,v=(X-RX)[B],(Y-RY)[B]; r=np.hypot(u,v)/LONG; t=np.radians(4.5*r**1.5*(np.sin(a-1.6*r)+.35*np.sin(2*a-2.4*r)))
    x,y=u*np.cos(t)+v*np.sin(t),v*np.cos(t)-u*np.sin(t); mid=-6*np.clip(-y/LONG,0,1); x=mid+(x-mid)/(1-.07*np.clip(-y/60,0,1)*(.5+.5*np.sin(a-1)))
    p=np.dstack([nd.map_coordinates(LP[...,i],[y+RY,x+RX],order=1) for i in range(4)]); h,w=p.shape[:2]; return p.reshape(h//2,2,w//2,2,4).mean((1,3))
LEAVES=[bend(k) for k in range(N)]
def turned(p,off,pivot,deg,grow=1.):
    """A half-size piece turned about a point (full-size pixels), after being grown up and down from it."""
    a=np.radians(deg); h,w=p.shape[:2]; yy,xx=np.mgrid[:h,:w].astype(np.float32); u,v=xx+off[1]+.5-pivot[0]*Q,yy+off[0]+.5-pivot[1]*Q
    x,y=u*np.cos(a)+v*np.sin(a),(v*np.cos(a)-u*np.sin(a))/grow; c=[y+pivot[1]*Q-.5-off[0],x+pivot[0]*Q-.5-off[1]]
    return np.dstack([nd.map_coordinates(p[...,i],c,order=1) for i in range(4)])

# --- the two lights (added)
MOON=(raw.min(-1)*0+raw[...,2]>.38)&(raw[...,0]>.6)&(raw[...,1]>.5)&(np.hypot(X-396,Y-287)<78)&(Y>214)
lab,c=nd.label(nd.binary_closing(MOON,iterations=2)); MOON=nd.binary_fill_holes(lab==1+np.argmax(nd.sum(MOON,lab,range(1,c+1))))
g=lambda m,s:nd.gaussian_filter(m.astype(np.float32),s); near=lambda x,y,a,b:sm(np.clip((b-np.hypot(X-x,Y-y))/(b-a),0,1))
halo=(.75*g(MOON,7)+1.25*g(MOON,18)+.8*g(MOON,34))*near(396,287,55,118)
# (what's added is less where the painting is already light, so the moon never burns out to plain white)
LIGHT=(halo*(1.15-1.0*g(MOON,1.2))+g(MOON,1.2)*.34)[...,None]*np.array([.5,.78,1.15])*(1-raw[...,:3])*np.clip(g(A,2),0,1)[...,None]
JX,JY,JR=354,750,29; d=np.hypot(X-JX,Y-JY); GEM=d<JR
blade=np.clip((JR+1-d)/3,0,1); core=np.exp(-((X-JX+2)**2+(Y-JY-7)**2)/(2*15.**2))
aura=np.exp(-np.clip(d-JR+4,0,None)**2/(2*17.**2))*near(JX,JY,36,84)*np.clip(g(A,3),0,1)
SHINE=(blade*(.18+.5*core))[...,None]*np.array([.85,.42,1.])+(blade*.30)[...,None]*raw[...,:3]+(aura*(1-blade)*.75)[...,None]*np.array([.62,.22,1.])
LIGHT,SHINE=half(LIGHT),half(SHINE); CUT=BASE.copy(); BASE=half(BASE); OLD=half(PRE)
GLOWS={'moon':[(0,.1),(4.8,.9),(9.4,.2),(11.6,.35),(14,.1),(18.4,1),(24,.1)],
       'gem':[(0,.3),(2.8,.08),(6.6,.08),(9.8,1),(12.6,.3),(14.8,.55),(18.6,.08),(21.6,.8),(24,.3)]}
VB={'left':np.s_[410:505,112:216],'right':np.s_[410:490,196:298]}
def frame(sec):
    p=BASE.copy()
    for n,(_,at,k,deg,late) in VINE.items():
        z=VB[n]; q=turned(PIECE[n][z],(z[0].start,z[1].start),at,deg*keys(BOUNCE[n],sec-late-.5),1+k*keys(BOUNCE[n],sec-late)); p[z]=p[z]+q*(1-p[z][...,3:])
    q=turned(LEAVES[int(sec/BEND*N+1e-6)%N],(20,160),(RX,RY),keys(SWAY,sec)); p[BH]=q+p[BH]*(1-q[...,3:])
    # (added light: a texture with ADD changes no alpha)
    p[...,:3]+=LIGHT*keys(GLOWS['moon'],sec)+SHINE*keys(GLOWS['gem'],sec); return p
