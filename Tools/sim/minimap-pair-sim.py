import numpy as np, sys
rng=np.random.default_rng(1)
import os
R=float(os.environ.get('R','15'))
STEP=float(os.environ.get('STEP','12'))
def grid(step,ox,oy,half=70):
    g=np.arange(-half,half+1e-9,step)
    X,Y=np.meshgrid(g+ox,g+oy)
    return np.stack([X.ravel(),Y.ravel()],1)
def one_disc_feasible(pts,heard,rr,tol):
    # exists c with all heard within rr+tol, all unheard outside rr-tol
    H=pts[heard];U=pts[~heard]
    if len(H)==0: return True
    m=H.mean(0)
    cs=np.stack(np.meshgrid(np.arange(m[0]-rr,m[0]+rr,1.0),np.arange(m[1]-rr,m[1]+rr,1.0)),-1).reshape(-1,2)
    ok=(np.linalg.norm(cs[:,None,:]-H[None],axis=2).max(1)<=rr+tol)
    if len(U):
        ok&=(np.linalg.norm(cs[:,None,:]-U[None],axis=2).min(1)>=rr-tol)
    return bool(ok.any())
def trial(d,passes,step,dither,rr_model,tol):
    c=rng.uniform(-6,6,2); a=rng.uniform(0,2*np.pi)
    c1=c+d/2*np.array([np.cos(a),np.sin(a)]);c2=c-d/2*np.array([np.cos(a),np.sin(a)])
    P=[];Hh=[]
    base=rng.uniform(0,step,2)
    offs=[(0,0),(step/2,step/2),(step/2,0),(0,step/2)] if dither else [(0,0)]*passes
    for k in range(passes):
        o=offs[k%len(offs)]
        g=grid(step,base[0]+o[0],base[1]+o[1],half=40)
        h=(np.linalg.norm(g-c1,axis=1)<=R)|(np.linalg.norm(g-c2,axis=1)<=R)
        P.append(g);Hh.append(h)
    P=np.vstack(P);Hh=np.concatenate(Hh)
    return not one_disc_feasible(P,Hh,rr_model,tol)
for rr_model,tol in ((R,2),(R-2,3)):
  print("model radius",rr_model,"tol",tol)
  for passes,dither,label in ((1,False,"1 pass"),(4,False,"4 passes same grid"),(4,True,"4 passes dithered")):
    row=[]
    for d in (0,6,9,12,16,20,26,32):
        n=150
        rate=np.mean([trial(d,passes,STEP,dither,rr_model,tol) for _ in range(n)])
        row.append(f"d{d}:{rate*100:3.0f}%")
    print(f"  {label:20s}"," ".join(row))
