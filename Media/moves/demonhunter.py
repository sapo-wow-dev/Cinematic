"""The Demon Hunter frame's moving parts (preview): fel fire on the two big horns, a glint along the four blades.
Coordinates are Media/demonhunter_frame.png's pixels. Everything is a FlipBook: 32 pictures, 8 across, 4 down, cells 1:2 (64x128).
  FIRE[horn]    box, 32 pictures, one round = FIRELOOP seconds, always playing
  GLINT[blade]  box, 32 pictures, played once from START for LONG seconds each LOOP, empty in the first and last picture
  EYES          one still picture over both eyes (box EYEBOX), its alpha rising and falling: pulse(), one round = 4 seconds
The painting itself is never changed: all of it lies on top of it."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from concurrent.futures import ThreadPoolExecutor
ROOT=HERE; Q=.5; T=2*np.pi; N=32; LOOP=8.; FIRELOOP=LOOP/3
raw=np.asarray(Image.open(ROOT+'Media/demonhunter_frame.png').convert('RGBA')).astype(np.float32)/255
H,W=raw.shape[:2]; PRE=np.dstack([raw[...,:3]*raw[...,3:],raw[...,3]]); OLD=PRE.reshape(H//2,2,W//2,2,4).mean((1,3))
def cut(a,b):
    """a (over the whole art) in box b, zeros past the art's edge"""
    x0,y0,w,h=b; o=np.zeros((h,w)+a.shape[2:],np.float32); u,v=max(0,-y0),max(0,-x0); q=a[max(y0,0):y0+h,max(x0,0):x0+w]; o[u:u+q.shape[0],v:v+q.shape[1]]=q; return o
def smooth(a,b,x): x=np.clip((x-a)/(b-a),0,1); return x*x*(3-2*x)

# ---- fire: where it's rooted (x, y), the way the horn runs there towards its tip, length, width, how strong
FIREBOX={'left':(202,-2,144,288),'right':(442,8,144,288)}
ROOTS={'left':[(302,58,-.35,-1,58,11.5,1),(312,72,-.25,-1,52,12,1),(322,84,0,-1,46,10,1),(328,98,.1,-1,46,10,1),(325,114,.3,-1,42,9.5,.95),(315,130,.45,-1,38,9,.9),(300,150,.5,-1,38,9,.85),(294,174,.25,-1,30,7.5,.6),
               (306,84,-.35,-1,34,8.5,.85),(287,106,-.05,-1,38,9.5,.8),(262,122,.05,-1,34,9,.65),(231,152,.1,-1,34,8.5,.55),(210,190,.1,-1,30,7.5,.4)],
       'right':[(474,77,.4,-1,58,11.5,1),(463,88,.25,-1,52,12,1),(454,100,.05,-1,46,10,1),(450,114,-.1,-1,44,10,1),(456,130,-.3,-1,40,9.5,.95),(465,148,-.45,-1,38,9,.85),(480,168,-.5,-1,34,8.5,.75),(488,190,-.25,-1,28,7,.5),
                (476,106,.3,-1,34,8.5,.85),(498,118,.05,-1,38,9.5,.8),(524,136,-.05,-1,34,9,.65),(552,162,-.1,-1,34,8.5,.55),(574,200,-.1,-1,30,7.5,.4)]}
RAMP=np.array([[0,58,112,0],[.18,104,172,0],[.38,168,226,0],[.6,222,250,10],[.8,246,255,70],[1,255,255,190]],float)
def fire(side,k,ss=1):
    """One picture: small tongues that leave the horn's edge and its ridges, lean along it, let go and burn out."""
    x0,y0,w,h=FIREBOX[side]; t=k/N; Y,X=(np.mgrid[:h*ss,:w*ss]+.5)/ss; X=X+x0; Y=Y+y0
    X=X+1.6*np.sin(T*(Y/31+t)+X/17)+.9*np.sin(T*(Y/15+2*t)+X/9); F=np.full(X.shape,-9.,np.float32); HOT=np.zeros(X.shape,np.float32); glow=np.zeros(X.shape,np.float32)
    rng=np.random.default_rng(11 if side=='left' else 29)
    for (px,py,dx,dy,L,wd,st) in ROOTS[side]:
        p0=rng.random()
        for j in range(3 if st>.9 else 2 if st>.7 else 1):       # (low on the horn one tongue comes and goes)
            many=3 if st>.9 else 2 if st>.7 else 1; r=(t+p0+j/many+rng.uniform(-.1,.1))%1; big=rng.uniform(.6,1.2); sway=rng.uniform(-1,1); wob=rng.random()
            env=np.sin(np.pi*r**.75)**(.85 if many>1 else 1.6); n=np.hypot(dx,dy); ux,uy=dx/n,dy/n
            off=L*.75*np.clip(r-.42,0,1)**1.25; ln=L*big*env*(1-.35*r); size=wd*.62*env*(1-.45*r)*(.75+.25*st)
            if size<.35: continue
            for u in np.linspace(0,1,13):
                a=off+u*ln; bend=np.clip(a/L,0,1.4)      # (along the horn first, then straight up)
                cx=px+ux*a*(1-.55*bend)+sway*5*bend**1.5+3.4*np.sin(T*(1.1*u-t+wob))*bend; cy=py+3-a*(.8+.2*bend)
                rr=size*(.35+.65*smooth(0,.22,u))*(1-u)**.75+.15; e=int(rr+6); i,l=int(cy-y0),int(cx-x0); z=np.s_[max(0,i-e):max(0,i+e),max(0,l-e):max(0,l+e)]
                f=rr-np.hypot(X[z]-cx,Y[z]-cy); np.maximum(F[z],f,out=F[z]); np.maximum(HOT[z],np.clip(f/max(rr,1),0,1)*np.clip(rr/4.2,0,1)*(1-.55*u)*(1-.4*r),out=HOT[z])
        g=.62+.22*np.sin(T*(t+p0))+.1*np.sin(T*(2*t+p0*3)); glow+=st**1.6*g*np.exp(-((X-px)**2+(Y-py+7)**2)/(2*13.**2))
    a=np.clip(F*1.1+.55,0,1); heat=np.clip(.2+1.05*HOT,0,1); heat=heat*.6+.4*(np.floor(heat*5)+np.clip((heat*5%1)*4,0,1))/5     # brush steps, like the paint
    fade=1-.5*smooth(120,255,Y); a=a*fade*(.62+.38*np.clip(HOT*2.4,0,1)); c=np.dstack([np.interp(heat,RAMP[:,0],RAMP[:,i]) for i in (1,2,3)])/255
    q=np.clip(glow,0,1)*.17; gc=np.array([140,215,0])/255                                                                         # their light on the horn
    A=a+q*(1-a); P=np.dstack([c*a[...,None]+gc*(q*(1-a))[...,None],A]); u=np.minimum.reduce([X*0+np.mgrid[:h*ss,:w*ss][1]/ss,w-np.mgrid[:h*ss,:w*ss][1]/ss,np.mgrid[:h*ss,:w*ss][0]/ss,h-np.mgrid[:h*ss,:w*ss][0]/ss]); P*=smooth(0,9,u)[...,None]
    return P.reshape(h,ss,w,ss,4).mean((1,3)).astype(np.float32)

# ---- glint: the sharp edge it runs along, where the blade may be lit, its box, when, how long, and the point that sparks
BLADES={'low':([(288,911),(262,908),(230,902),(200,890),(172,872),(146,848),(118,818),(100,790),(88,762),(74,728),(66,698),(61,668)],[(50,655),(108,600),(130,600),(128,680),(150,770),(225,870),(200,790),(215,790),(300,905),(296,922),(230,920),(120,850)],(52,520,204*1+44,496),.5,1.15,(284,909)),
        'left':([(117,414),(96,399),(72,378),(52,352),(33,330),(17,319),(15,300),(18,268),(25,238),(38,210),(56,186),(79,169)],[(5,160),(90,160),(78,215),(70,245),(80,290),(110,318),(160,325),(150,345),(170,362),(122,375),(122,425),(100,415),(5,330)],(-16,160,136,272),1.55,1.1,(78,171)),
        'right':([(700,177),(716,186),(731,206),(745,232),(753,256),(758,284),(760,308),(756,326),(740,338),(733,351)],[(692,170),(770,240),(770,335),(745,352),(630,352),(650,325),(700,300),(712,250),(705,215)],(676,164,100,200),2.5,.95,(702,179)),
        'end':([(1450,438),(1466,422),(1480,400),(1489,376),(1493,348),(1492,326),(1488,307)],[(1335,385),(1395,372),(1440,355),(1485,300),(1500,300),(1500,400),(1452,448),(1415,405),(1340,415)],(1396,284,108,216),3.35,.85,(1489,310))}
START={n:v[3] for n,v in BLADES.items()}; LONG={n:v[4] for n,v in BLADES.items()}; GLINTBOX={n:v[2] for n,v in BLADES.items()}
def blade(n):
    """The blade's own green paint, how far along its edge each pixel lies, and how far in from it."""
    path,area,box,*_=BLADES[n]; m=Image.new('L',(W,H)); ImageDraw.Draw(m).polygon(area,fill=255); r,g,b,al=[raw[...,i] for i in range(4)]
    m=(np.asarray(m)>0)&(al>.9)&(g>.3)&(g>r*.92)&(g>b*1.25); m=nd.binary_opening(nd.binary_closing(m,iterations=2),iterations=1); m=cut(nd.gaussian_filter(m.astype(np.float32),.8),box)
    p=np.array(path,float); q=np.concatenate([[0],np.cumsum(np.hypot(*np.diff(p,axis=0).T))]); s=np.arange(0,q[-1],1.5); px,py=[nd.gaussian_filter1d(np.interp(s,q,p[:,i]),4,mode='nearest') for i in (0,1)]
    x0,y0,w,h=box; Y,X=np.mgrid[:h,:w].astype(np.float32); d,i=cKDTree(np.c_[px,py]).query(np.dstack([X+x0,Y+y0])); return m,nd.gaussian_filter(s[i],2.5),d,q[-1],X+x0,Y+y0
PART={n:blade(n) for n in BLADES}
def glint(n,k):
    """One picture: a short white gleam on the edge, a softer one across the blade behind it, a spark as it passes the point."""
    m,s,d,L,X,Y=PART[n]; t=k/(N-1); at=-46+(L+92)*(t+.06*np.sin(T*t)); sx,sy=BLADES[n][5]; u=s+.55*d-at
    edge=np.exp(-(u/17)**2)*np.exp(-(d/13)**2); wide=.62*np.exp(-(u/25)**2)*np.exp(-(d/42)**2); tail=.38*np.exp(-(u/48)**2)*np.exp(-(d/20)**2)
    a=np.clip(edge*1.05+wide+tail*(1-edge),0,.97)*m; halo=.24*np.exp(-((s-at)/20)**2)*np.exp(-(d/11)**2)*(1-m)
    tip=L if np.hypot(sx-BLADES[n][0][0][0],sy-BLADES[n][0][0][1])>40 else 0; z=np.exp(-((at-tip)/24)**2); x,y=np.abs(X-sx),np.abs(Y-sy)
    star=np.clip(np.maximum(np.exp(-(y/2.4)**2-(x/11)**2),np.exp(-(x/2.4)**2-(y/15)**2))+.8*np.exp(-(x*x+y*y)/22),0,1)*z
    _,_,w,h=BLADES[n][2]; y,x=np.mgrid[:h,:w]; a=a*smooth(2,26,w-x); halo=halo*smooth(0,8,np.minimum.reduce([x,y,w-x,h-y]))      # (nothing stops at the box's side)
    e=smooth(0,1,k)*smooth(0,1,N-1-k); A=1-(1-a)*(1-halo)*(1-star); c=np.ones(3)*np.array([1,1,.9]); g=np.array([.86,1,.35]); mix=np.clip(np.maximum(a*1.25,star),0,1)[...,None]
    return (np.dstack([(c*mix+g*(1-mix))*A[...,None],A])*e).astype(np.float32)

def seen(cell):
    """Through the game's 64x128 cell, at the preview's half size: as blurred as it will be there."""
    h,w=cell.shape[:2]; f=lambda a,z:np.dstack([np.asarray(Image.fromarray(a[...,i]).resize(z,Image.LANCZOS if z==(64,128) else Image.BILINEAR)) for i in range(4)]); return np.clip(f(f(cell,(64,128)),(w//2,h//2)),0,1)
FIRE={n:[seen(fire(n,k)) for k in range(N)] for n in FIREBOX}; GLINT={n:[seen(glint(n,k)) for k in range(N)] for n in BLADES}
# ---- eyes: a green haze round each, a pale middle
EYEBOX=(316,298,160,84); r_,g_,b_=[raw[...,i] for i in range(3)]; Y_,X_=np.mgrid[:H,:W]
eye=((g_>.3)&(g_>1.2*r_)&(g_>1.3*b_)&(Y_>322)&(Y_<356)&(((X_>340)&(X_<384))|((X_>412)&(X_<452)))).astype(float); assert 150<eye.sum()<1600,eye.sum()
blur=lambda s:(lambda q:q/q.max())(nd.gaussian_filter(eye,s))
haze=np.clip(.6*blur(9)+.22*blur(17),0,1); heat=np.clip(blur(3.5)**1.4,0,1); ea=np.clip(np.maximum(haze,heat*.9),0,1)*smooth(0,14,np.minimum.reduce([X_-316,475-X_,Y_-298,381-Y_]))
EYES=np.dstack([np.dstack([np.interp(heat,[0,.5,1],q) for q in ((120,170,240),(230,255,255),(0,30,150))])/255*ea[...,None],ea]); EYES=cut(EYES.reshape(H//2,2,W//2,2,4).mean((1,3)).astype(np.float32),[v//2 for v in EYEBOX])
def pulse(sec): return .1+.9*(.5-.5*np.cos(T*sec/4))**1.3
def lay(p,q,box):
    x,y=box[0]//2,box[1]//2; u,v=max(0,-y),max(0,-x); q=q[u:,v:]; y,x=max(y,0),max(x,0); d=p[y:y+q.shape[0],x:x+q.shape[1]]; q=q[:d.shape[0],:d.shape[1]]; d[:]=q+d*(1-q[...,3:])
def frame(sec):
    p=OLD.copy(); sec=sec%LOOP; k=int(sec/FIRELOOP*N+1e-6)%N
    lay(p,FIRE['left'][k],FIREBOX['left']); lay(p,FIRE['right'][(k+13)%N],FIREBOX['right'])
    lay(p,EYES*pulse(sec),EYEBOX)
    for n in BLADES:
        t=(sec-START[n])/LONG[n]
        if 0<=t<1: lay(p,GLINT[n][int(t*N)],GLINTBOX[n])
    return p
