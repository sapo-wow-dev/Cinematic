"""The Evoker's embers (Themes 2.0), a moving preview: they come off the dragon mask, drift up, cool and fade.
The game can play all of it with its own animations: an ember is two pictures on one spot (hot over cool), each with
Translation (up and aside, steady), two more for the sway (IN_OUT), Scale and Alpha. The mouth: one picture, Alpha.
Places and sizes in evoker_frame.png's pixels (.1865 of a screen pixel each). preview.py makes the page."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
import os; os.environ.setdefault('OPENBLAS_NUM_THREADS','2')
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
ROOT=HERE; Q=.5; LOOP=12.
raw=np.asarray(Image.open(ROOT+'Media/evoker_frame.png').convert('RGBA')).astype(np.float32)/255
H,W=raw.shape[:2]; Y,X=np.mgrid[:H,:W].astype(np.float32); half=lambda p:p.reshape(H//2,2,W//2,2,-1).mean((1,3)).astype(np.float32)
OLD=half(np.dstack([raw[...,:3]*raw[...,3:],raw[...,3]]))
# from x,y; aside, up; sway; size; seconds a round (12 closes every one); when it starts; how long it lives; its strongest
EMBERS=[
 # out of the mouth's corners, round the jaw and up between horn and wing (never over the crystal); small in the mouth, they grow as they come out
 (356,394, -118,192, -14, 21, 6, 0.0,4.6,1.), (437,394, 115,198, 14, 18, 6, 2.7,4.8,1.),
 (359,393, -128,142,  -8, 14,12, 7.4,4.2,.95),(434,394, 124,142,   8, 15,12, 9.0,4.2,.95),
 # off the brow, up between crest and horns (these six 1.45 times as big as first drawn, to be seen at the frame's real size: the user, 2026-12-29)
 (328,218,  -8,156,  13, 27.5, 6, 1.6,4.4,1.), (465,218,   8,162, -13, 30.5, 6, 4.4,4.6,1.),
 (318,212,   10,120, -10, 19,12, 5.0,3.8,.9),
 # off the crest's own edges
 (366,176,  -20,132, -10, 23,12, 2.2,4.0,1.), (432,170,   20,138,  11, 24.5,12, 8.3,4.2,1.),
 (399,104,   10, 84,   9, 20.5,12,10.9,3.6,.95)]
def soft(core,rim,halo):
    """A small glowing bit: a slightly long, uneven grain with a soft glow round it. Premultiplied, 48 square, the grain a third of it."""
    y,x=(np.mgrid[:48,:48]+.5-24)/24; a=np.arctan2(y,x); r=np.hypot(x*1.18,y*.88); grain=np.clip((.33-r*(1+.07*np.sin(2*a+1)+.05*np.sin(5*a)))/.12,0,1); g=np.clip(1-r/.98,0,1)**1.9*halo
    k=np.clip(1-r/.34,0,1)[...,None]**.8; a=np.maximum(grain,g); c=np.array(rim)*(1-k)+np.array(core)*k; return np.dstack([c*a[...,None],a]).astype(np.float32)
HOT=soft((1,.92,.50),(1,.52,.07),.62); COOL=soft((1,.36,.06),(.88,.13,.03),.46)
ease=lambda x:(lambda v:v*v*(3-2*v))(np.clip(x,0,1))
def draw(dst,img,cx,cy,w,alpha,turn=0.):
    if alpha<=.002: return
    cx,cy,w=cx*Q,cy*Q,w*Q; x0,y0,x1,y1=int(cx-w/2)-1,max(0,int(cy-w/2)-1),int(cx+w/2)+2,int(cy+w/2)+2
    yy,xx=np.mgrid[y0:y1,x0:x1]+.5; n=img.shape[0]; u,v=(xx-cx)/w*n,(yy-cy)/w*n; co=[v*np.cos(turn)-u*np.sin(turn)+n/2-.5,u*np.cos(turn)+v*np.sin(turn)+n/2-.5]
    p=np.dstack([nd.map_coordinates(img[...,i],co,order=1) for i in range(4)])*alpha; d=dst[y0:y1,x0:x1]; d[:]=p+d*(1-p[...,3:])
def ember(e,sec):
    """Where an ember is now: x, y, width of its picture, how strong, how hot. None: it waits."""
    x,y,dx,up,sway,size,per,st,life,top=e; u=((sec-st)%per)/life
    if u>=1: return None
    s=ease(u/.5) if u<.5 else 1-ease((u-.5)/.5)
    return x+dx*u+sway*s, y-up*u, size*2.5*((.72+.55*u) if y>300 else (1.5-.55*u)), top*np.clip(u/.07,0,1)*np.clip((1-u)/.3,0,1), 1-np.clip((u-.25)/.5,0,1)
# the mouth: its red paint warms, nothing outside it
red=((raw[...,0]>.18)&(raw[...,0]>2.6*raw[...,1])&(raw[...,0]>2.6*raw[...,2])&(X>345)&(X<447)&(Y>352)&(Y<432)).astype(np.float32)
red=nd.binary_opening(red>0,iterations=1).astype(np.float32); m=nd.gaussian_filter(red,2.2)
deep=np.clip((Y-352)/60,0,1); a=np.clip(m*(.35+.65*deep),0,1)*raw[...,3]
MOUTH=half(np.dstack([a*1.,a*(.30+.16*deep),a*.05,a]))
# the gems: each glows at its own uneven times, seldom two at once: when, how long, how strong (the game: a glow's Alpha up and down
# after a wait, each gem its own round, 9 to 14 s, all different, so it never repeats as a whole; here 12 s, so the page can loop)
import gems
GLOWS={'red':[(1.1,2.2,1.),(6.9,1.7,.8)],'blue':[(3.6,2.0,1.),(9.3,2.3,.9)],'green':[(0.2,1.7,.8),(5.2,2.4,1.)],'purple':[(2.4,1.8,.85),(8.1,2.2,1.)],'orange':[(4.5,1.7,.85),(10.4,2.3,1.)]}
def shine(n,sec):
    k=0.
    for st,long,top in GLOWS[n]:
        u=((sec-st)%LOOP)/long
        if u<1: k=max(k,top*(ease(u/.38) if u<.38 else 1-ease((u-.38)/.62)))
    return k
def warm(sec): return .08+.34*(.5-.5*np.cos(2*np.pi*sec/6))
def frame(sec):
    p=OLD.copy(); z=np.s_[165:225,165:230]; q=MOUTH[z]*warm(sec); p[z]=q+p[z]*(1-q[...,3:])
    for n in GLOWS:
        k=shine(n,sec)
        if k>0: z=np.s_[100:195,150:245]; q=gems.PIC[n][z]*k; p[z]=q+p[z]*(1-q[...,3:])
    for i,e in enumerate(EMBERS):
        n=ember(e,sec)
        if n: x,y,w,k,hot=n; draw(p,COOL,x,y,w,k,i*1.1); draw(p,HOT,x,y,w,k*hot,i*1.1)
    return p
KEEP={'crystal':gems.CRYSTAL,'name bar and numbers':[(575,360),(1480,320),(1480,670),(610,670)],'face':None}
def check():
    """What moves in the whole loop, and that the crystal, face, name and numbers don't."""
    d=np.zeros((H//2,W//2),np.float32); n=[]
    for k in range(150):
        s=LOOP*k/150; d=np.maximum(d,np.abs(frame(s)-OLD).max(-1)); n.append(sum(1 for e in EMBERS if (ember(e,s) or (0,0,0,0,0))[3]>.25))
    y,x=np.mgrid[:H//2,:W//2]*2+1; lab,_=nd.label(OLD[...,3]<.5); face=lab==lab[300,212]
    for name,p in KEEP.items():
        if name=='crystal': z=p[1::2,1::2]&p[::2,::2]&p[1::2,::2]&p[::2,1::2]
        elif p: z=Image.new('L',(W,H)); ImageDraw.Draw(z).polygon(p,fill=255); z=np.asarray(z)[1::2,1::2]>0
        else: z=face
        print(name,'most change',round(float(d[z].max()),4)); assert d[z].max()<.004,name
    for q in gems.PIC.values(): assert abs(q.sum()-q[100:195,150:245].sum())<1e-3
    assert MOUTH[:165].max()<.003 and MOUTH[225:].max()<.003 and MOUTH[:,:165].max()<.003 and MOUTH[:,230:].max()<.003
    ys,xs=np.where(d>.004); print('moves within x',xs.min()*2,xs.max()*2,'y',ys.min()*2,ys.max()*2,'| embers seen at once',min(n),'-',max(n),'mean',round(np.mean(n),1))
    assert ys.min()>2; assert np.abs(frame(0)-frame(LOOP)).max()<1e-4
    o=OLD[...,:3]*.45+.08; o[d>.004]=o[d>.004]*.4+np.array((.1,.9,.3))*.6; Image.fromarray((np.clip(o,0,1)*255).astype(np.uint8)).save('moves.png')
