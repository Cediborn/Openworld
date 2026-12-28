import sys, paths
import numpy as np, base, r3d, lm, cv2
from PIL import Image
from scipy.spatial import cKDTree
SC=3000.0; W,Hh=900,900
_b={}
def basemarks(model):
    if model in _b: return _b[model]
    H=base.head(model); ey=H["eyes"]; c=np.array([0,ey[:,1].mean()-0.03,0.0])
    im,t,b,uv=r3d.shot(H["P"],H["F"],H["N"],"front",(W,Hh),c,SC,uv=H["UV"],tex=np.clip(H["tex"]*1.25,0,1),amb=0.6)
    # eyeballs drawn in, so that the finder sees eyes
    im=im.copy()
    for s in (-1,1):
        e=ey[ey[:,0]*s>0]; ce=e.mean(0); 
        cx=W/2+(ce[0]-c[0])*SC; cy=Hh/2-(ce[1]-c[1])*SC
        r=0.0062*SC
        yy,xx=np.mgrid[0:Hh,0:W]; d=np.hypot(xx-cx,yy-cy)
        # only through the eye opening: where the skin there lies behind the ball's front
        z=np.full((Hh,W),np.nan); ys,xs=np.where(t>=0); tt=H["F"][t[ys,xs]]; z[ys,xs]=np.einsum('nk,nk->n',b[ys,xs],H["P"][tt][:,:,2])
        R=0.0155; rr=R*R-((xx-cx)/SC)**2-((yy-cy)/SC)**2; ball=np.where(rr>0,ce[2]-0.0*R+np.sqrt(np.maximum(rr,0))-0.0,np.nan)
        zc=e[:,2].min(); ball=np.where(rr>0,zc+np.sqrt(np.maximum(rr,0)),-1)
        op=(rr>0)&(ball>z)
        im[op]=(225,220,215); im[op&(d<r)]=(90,60,40); im[op&(d<r*0.45)]=(15,10,10)
    a=c; le=(W/2+(ey[ey[:,0]<0].mean(0)[0])*SC, Hh/2-(ey[ey[:,0]<0].mean(0)[1]-c[1])*SC); re=(W/2+(ey[ey[:,0]>0].mean(0)[0])*SC, le[1])
    L,conf=lm.run(im,le,re)
    # on the skin
    P=H["P"]; X=np.zeros((468,3))
    ys,xs=np.where(t>=0); tree=cKDTree(np.stack([xs+0.5,ys+0.5],1)); d,i=tree.query(L[:,:2])
    tt=H["F"][t[ys[i],xs[i]]]; X=np.einsum('nk,nkj->nj',b[ys[i],xs[i]],P[tt])
    H.update(L=L,X=X,img=im,centre=c,conf=conf); _b[model]=H
    return H
if __name__=="__main__":
    o=[]
    for m in ("male","female"):
        H=basemarks(m); im=H["img"].copy()
        for p in H["L"]: cv2.circle(im,(int(p[0]),int(p[1])),2,(0,255,0),-1)
        print(m,H["conf"], np.abs(H["X"][:,0]).max()); o.append(im)
    Image.fromarray(np.hstack(o)).save('/tmp/a.jpg',quality=85)
