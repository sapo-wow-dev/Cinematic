"""The five gems round the crystal: which pixels are theirs, and a glow for each, in its own color. One picture a gem, the game fades it (Alpha)."""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
ROOT=HERE
import os; os.environ.setdefault('OPENBLAS_NUM_THREADS','2')
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
raw=np.asarray(Image.open(ROOT+'Media/evoker_frame.png').convert('RGBA')).astype(np.float32)/255
H,W=raw.shape[:2]; R,G,B=raw[...,0],raw[...,1],raw[...,2]; Y,X=np.mgrid[:H,:W]
half=lambda p:p.reshape(H//2,2,W//2,2,-1).mean((1,3)).astype(np.float32)
def of(m,x,y):
    """The one patch at a spot, its holes filled."""
    l,n=nd.label(m); d=np.hypot(X-x,Y-y); d[~m]=1e9; return nd.binary_fill_holes(l==l[np.unravel_index(d.argmin(),d.shape)])
box=lambda x,y,r:(abs(X-x)<r)&(abs(Y-y)<r)
_c=Image.new('L',(W,H)); ImageDraw.Draw(_c).polygon([(326+x/3.571,225+y/3.571) for x,y in ((195,160),(250,212),(305,160),(338,180),(322,250),(388,268),(388,322),(322,335),(342,432),(300,450),(250,402),(200,450),(162,432),(180,335),(112,322),(112,268),(180,250),(168,180))],fill=255)
CRYSTAL=np.asarray(_c)>0
# middle; its paint; the glow's color
GEMS={'red':((396,257),(R>2.2*G)&(R>2.2*B)&(R>.2),(1,.10,.05)),'blue':((354,284),(B>1.5*R)&(B>1.5*G)&(B>.2),(.10,.34,1)),
 'green':((437,283),(G>1.5*R)&(G>1.4*B)&(G>.15),(.08,.95,.22)),'purple':((354,334),(R>1.35*G)&(B>1.35*G)&(R>.15),(.78,.12,1)),'orange':((437,333),(R>1.9*G)&(R>1.9*B)&(R>.25),(1,.34,.05))}
MASK={}; PIC={}
for n,((x,y),m,c) in GEMS.items():
    g=of(nd.binary_opening(m&box(x,y,20),iterations=1),x,y); MASK[n]=g; s=nd.gaussian_filter(g.astype(np.float32),.8)
    lum=raw[...,:3].max(-1); hot=np.clip((lum-.45)/.5,0,1)*s                                            # its own facets, lit from inside
    halo=nd.gaussian_filter(g.astype(np.float32),8); halo=halo/halo.max()*.85*(1-nd.gaussian_filter(CRYSTAL.astype(np.float32),1.2))*~CRYSTAL*np.clip((34-np.hypot(X-x,Y-y))/12,0,1)
    body=s*.88; a=np.maximum(body,halo)*raw[...,3]
    k=(hot*.7)[...,None]; col=np.clip(np.array(c)*(.72+.5*lum[...,None]),0,1)*(1-k)+k; q=np.where(s[...,None]>halo[...,None],col,np.array(c)); PIC[n]=np.clip(1.7*half(np.dstack([q*a[...,None],a])),0,1)      # (1.7: seen at the frame's real size, the user, 2026-12-29)
