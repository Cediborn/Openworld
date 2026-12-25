import sys, paths
import numpy as np, cv2, r3d, raster, faces, prof
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
import fithead as fh, bakehead as bh
step=bh.step
# side panel: the row under which the hair ends at the nape; and how the hair is worn
NAPE={"rowan":436,"elara":372,"aldric":322,"odran_valcourt":360,"maelis_caldor":392,"kaizen":372,"kage":322,"isolde":384,"hisato":383}
# which way it is combed: out from a crown so many degrees up at the back, or in to where it is tied
POLE={"rowan":("from",62),"aldric":("from",70),"odran_valcourt":("from",66),"elara":("to",(0.035,1.575,-0.075)),"maelis_caldor":("to",(0.0,1.585,-0.085)),
"kaizen":("to",(0.0,1.800,-0.105)),"kage":("to",(0.0,1.690,-0.115)),"isolde":("to",(-0.045,1.555,-0.085)),"hisato":("to",(0.0,1.795,-0.115))}
# what hangs or stands off the head in the side panel (buns, tails, loops): left out of the outline, made as pieces of their own
OFF={"kaizen":[(0,0,252,200),(0,200,205,400)],"kage":[(0,236,246,560)],"hisato":[(0,0,224,215),(280,0,352,88)]}
HAND={"isolde":[(492,143),(482,134),(451,121),(425,129),(410,150),(400,181),(379,228),(353,259),(312,277),(275,279),(249,300),(256,336),(270,367),(262,386),(176,386),(166,330),(163,280),(166,233),(178,185),(203,133),(231,88),(262,66),(311,54),(360,54),(410,72),(455,98),(480,118)]}
OVAL=[10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
BROW=[70,63,105,66,107,9,336,296,334,293,300]
def lab(im): return cv2.cvtColor(im.astype(np.float32)/255,cv2.COLOR_RGB2LAB)
def masks(w,n):
    """where the hair is in the two photographs, 0..1"""
    f,p,L=w["front"],w["side"],w["L"]; Lf,Lp=lab(f),lab(p); cf=faces.cutout(f); cp=w["smask"]
    d=np.linalg.norm(L[263,:2]-L[33,:2]); cx=int(L[168,0])
    crown=np.where(cf[:,cx-10:cx+10].any(1))[0].min()
    band=Lf[int(crown+0.06*d):int(crown+0.22*d), int(cx-0.35*d):int(cx+0.35*d)].reshape(-1,3)
    # the side of the head, over the ear, too
    S=fh.SIDE[n]; ex,ey=S[0]; side=Lp[int(ey-0.45*d):int(ey-0.12*d), int(ex-0.3*d):int(ex+0.25*d)].reshape(-1,3)
    hair=np.vstack([band,side]); sk=[]
    for i in (9,50,280,205,425,6,151 if n in ("elara","maelis_caldor","aldric","odran_valcourt","kage","isolde","hisato") else 9): 
        x,y=L[i,:2].astype(int); sk.append(Lf[y-5:y+6,x-5:x+6].reshape(-1,3))
    skin=np.vstack(sk)
    def model(s): 
        m=np.median(s,0); C=np.cov((s-m).T)+np.diag([30,6,6]); return m,np.linalg.inv(C),np.log(np.linalg.det(C))
    A,B=model(hair),model(skin)
    def prob(I):
        q=[]
        for m,Ci,ld in (A,B): e=I-m; q.append(np.einsum('ijk,kl,ijl->ij',e,Ci,e)+ld)
        return 1/(1+np.exp(np.clip(0.5*(q[0]-q[1]),-30,30)))
    hf=prob(Lf)*cf; hp=prob(Lp)*cp
    # inside the oval of the face, under the brows, nothing is head hair
    H,W=f.shape[:2]; face=np.zeros((H,W),np.uint8); cv2.fillPoly(face,[L[OVAL,:2].astype(np.int32)],1)
    yy,xx=np.mgrid[0:H,0:W]; br=L[BROW,:2]; o=np.argsort(br[:,0]); by=np.interp(xx[0],br[o,0],br[o,1]); inside=(face>0)&(yy>by[None]-0.10*d); hf[inside]=0
    hf[yy>L[132,1]]=0
    # side: in front of the ear only above the brow, and a strip of sideburn
    row=S[4][1]-0.30*d; hp[(xx>S[3][0]+0.16*d)&(yy>row)]=0; hp[(xx>S[3][0]-0.02*d)&(yy>S[3][1])]=0
    ear=((xx-(S[0][0]+S[1][0]+S[2][0]*0.6)/2.6)/(0.17*d))**2+((yy-(S[0][1]+S[1][1])/2)/((S[1][1]-S[0][1])*0.56))**2<1; hp[ear]=0
    hp[yy>NAPE[n]]=0
    for x0,y0,x1,y1 in OFF.get(n,()): hp[y0:y1,x0:x1]=0
    if n in HAND: hp=np.zeros_like(hp); u=np.zeros(hp.shape,np.uint8); cv2.fillPoly(u,[np.array(HAND[n],np.int32)],1); hp[:]=u
    k=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5)); out=[]
    for m in (hf,hp):
        b=(m>0.5).astype(np.uint8); b=cv2.morphologyEx(b,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(13,13))); b=cv2.morphologyEx(b,cv2.MORPH_OPEN,k)
        lb,nn=ndimage.label(b); 
        if nn>1: s=ndimage.sum(b,lb,range(1,nn+1)); b=np.isin(lb,1+np.where(s>0.08*s.max())[0])
        out.append(cv2.GaussianBlur(b.astype(np.float32),(0,0),2.0))
    return out
if __name__=="__main__":
    rows=[]
    for n in sys.argv[1:] or list(NAPE):
        w=fh.warp(n,False); a,b=masks(w,n); o=[]
        for im,m in ((w["front"],a),(w["side"],b)):
            t=im.astype(np.float32); t=t*(1-0.55*m[...,None])+np.array([0,255,60])*0.55*m[...,None]; o.append(t.astype(np.uint8)[:560])
        rows.append(np.hstack(o))
    m=max(r.shape[1] for r in rows); rows=[np.pad(r,((0,0),(0,m-r.shape[1]),(0,0))) for r in rows]
    if len(rows)%2: rows.append(rows[0]*0)
    Image.fromarray(np.vstack([np.hstack(rows[i:i+2]) for i in range(0,len(rows),2)])).resize((1344,840 if len(rows)>4 else 560)).save('/tmp/a.jpg',quality=85)
