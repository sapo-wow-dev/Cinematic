"""Which pixels are runes on the Mage's pages: the pink ones and the brown ink ones. python runes.py draws runes.png"""
import os as _os
HERE=_os.path.dirname(_os.path.dirname(_os.path.dirname(_os.path.abspath(__file__)))).replace('\\','/')+'/'
ROOT=HERE
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
raw=np.asarray(Image.open(ROOT+'Media/mage_frame.png').convert('RGBA')).astype(np.float32)/255; H,W=raw.shape[:2]
def poly(p):
    m=Image.new('L',(W,H)); ImageDraw.Draw(m).polygon(p,fill=255); return np.asarray(m)>0
# where the runes are written, clear of the pages' cracks, the ring and the gold
PINK=[(122,352),(180,352),(180,440),(177,462),(122,468)],[(131,680),(145,676),(145,712),(131,714)],[(560,326),(652,322),(652,358),(585,362),(562,356)]
INK=[(168,360),(207,360),(204,368),(196,378),(191,388),(190,412),(188,425),(185,430),(180,442),(174,446),(174,420),(168,415)],\
    [(129,494),(163,494),(162,520),(161,560),(163,590),(168,608),(172,626),(168,632),(158,641),(150,648),(129,648)],\
    [(590,374),(613,372),(613,394),(600,394),(592,385)],[(621,366),(636,366),(633,371),(621,383)]
r,g,b=raw[...,0],raw[...,1],raw[...,2]; lum=raw[...,:3].mean(-1); z=np.s_[330:730,100:680]
FAINT=poly([(174,425),(188,425),(184,436),(180,443),(174,443)])|poly([(159,606),(173,606),(173,628),(159,628)])      # (in the ring's shadow)
pink=np.any([poly(p) for p in PINK],0)&(b>g+.06)&(b>.5)
# ink = a thin dark stroke: darker than the paper beside it whichever way you look; the ring's long shadow isn't, along itself
def line(deg,n=23):
    k=np.zeros((n,n),bool); t=np.linspace(-(n//2),n//2,4*n); k[np.rint(n//2+t*np.sin(np.radians(deg))).astype(int),np.rint(n//2+t*np.cos(np.radians(deg))).astype(int)]=1; return k
dark=np.zeros((H,W)); sm=nd.gaussian_filter(lum[z],.5); dark[z]=np.min([nd.grey_closing(sm,footprint=line(d)) for d in (45,60,75,90,105,120,135)],0)-sm
loc=lum.copy(); loc[z]=nd.percentile_filter(lum[z],70,size=25)
ink=np.any([poly(p) for p in INK],0)&~nd.binary_dilation(pink,iterations=3)&(dark>np.where(FAINT,.026,.055))
stroke=pink&(lum-nd.gaussian_filter(lum,4)>.012)&(lum>.62); page=pink|ink
l,n=nd.label(ink,np.ones((3,3))); ink&=np.isin(l,1+np.nonzero(nd.sum(ink,l,range(1,n+1))>=5)[0])
