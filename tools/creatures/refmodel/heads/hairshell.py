import sys, paths
import numpy as np, cv2, r3d, raster, faces, prof
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
import fithead as fh, bakehead as bh
step=bh.step
# side panel: the row under which the hair ends at the nape; and how the hair is worn
NAPE={"rowan":436,"elara":372,"aldric":322,"odran_valcourt":360,"maelis_caldor":392,"kaizen":372,"kage":322,"isolde":384,"hisato":383,"shiori":430}
# which way it is combed: out from a crown so many degrees up at the back, or in to where it is tied
POLE={"rowan":("from",62),"aldric":("from",70),"odran_valcourt":("from",66),"elara":("to",(0.035,1.575,-0.075)),"maelis_caldor":("to",(0.0,1.585,-0.085)),
"kaizen":("to",(0.0,1.800,-0.105)),"kage":("to",(0.0,1.690,-0.115)),"isolde":("to",(-0.045,1.555,-0.085)),"hisato":("to",(0.0,1.795,-0.115)),"shiori":("to",(0.0,1.690,-0.100))}
NAPE.update(hero=404,male_lead=425,villager_man=407,noble=394,red_guard=362,brannoc=388,rook=388,varo=373,iron_lotus=364,haldor=330,kessa=394,mei_lin=360,female_lead=400,villager_woman=382)
POLE.update(hero=("from",62),male_lead=("from",62),villager_man=("from",62),noble=("from",66),red_guard=("from",64),brannoc=("from",66),rook=("from",62),varo=("from",66),haldor=("from",66),
iron_lotus=("to",(0.0,1.775,-0.075)),kessa=("to",(0.0,1.600,-0.090)),mei_lin=("to",(0.0,1.745,-0.085)),female_lead=("to",(0.0,1.650,-0.096)),villager_woman=("to",(0.0,1.600,-0.100)))
# what hangs or stands off the head in the side panel (buns, tails, loops): left out of the outline, made as pieces of their own
OFF={"kaizen":[(0,0,252,200),(0,200,205,400)],"kage":[(0,236,246,560)],"hisato":[(0,0,224,215),(280,0,352,88)]}
HAND={"isolde":[(492,143),(482,134),(451,121),(425,129),(410,150),(400,181),(379,228),(353,259),(312,277),(275,279),(249,300),(256,336),(270,367),(262,386),(176,386),(166,330),(163,280),(166,233),(178,185),(203,133),(231,88),(262,66),(311,54),(360,54),(410,72),(455,98),(480,118)],
"shiori":[(489,186),(491,165),(484,140),(471,112),(455,91),(436,76),(415,69),(390,67),(365,70),(345,76),(315,90),(285,107),(262,117),(236,128),(205,141),(180,165),(165,200),(157,235),(149,258),(138,280),(133,305),(134,335),(142,365),(160,392),(185,412),(210,425),(228,431),(236,424),(240,400),(246,380),(252,365),(253,340),(252,320),(256,309),(266,301),(285,302),(302,310),(313,335),(322,344),(343,325),(357,304),(367,275),(386,250),(411,228),(440,205),(466,190)]}
# where the top of their hair is in the front panel, when something stands on it (a comb)
CROWN={"shiori":70}
NAPE.update(osei=372,asare=404,vaelith_child=430); POLE.update(osei=("from",70),asare=("from",70),vaelith_child=("from",64))
OFF.update(iron_lotus=[(0,0,183,186),(0,186,100,225)],kessa=[(0,190,108,480),(0,345,126,480)],mei_lin=[(0,0,119,480),(119,90,143,183)],female_lead=[(0,275,108,480),(108,320,126,480)],villager_woman=[(0,322,108,480)])
HAND["villager_woman"]=[(374,142),(376,160),(372,184),(352,176),(330,184),(312,205),(296,236),(280,266),(258,296),(238,316),(231,290),(224,270),(208,280),(192,295),(182,312),(178,340),(166,364),(150,380),(134,362),(112,345),(82,320),(52,300),(42,260),(44,230),(72,190),(102,145),(132,115),(167,95),(207,87),(262,92),(312,105),(347,122)]
NAPE["vaelith_man"]=360; POLE["vaelith_man"]=("from",62)
# Jagat Soneri wears a turban: cloth, as far as its edge
NAPE["boadu"]=338; POLE["boadu"]=("from",66)
NAPE["soneri"]=365; POLE["soneri"]=("from",40); HAND["soneri"]=[(487, 201), (493, 157), (485, 112), (465, 70), (429, 56), (371, 59), (309, 63), (262, 78), (215, 112), (184, 151), (165, 193), (154, 219), (138, 245), (134, 277), (143, 313), (165, 342), (194, 360), (215, 360), (262, 339), (304, 316), (351, 292), (392, 274), (434, 243), (465, 219)]
OVAL=[10,338,297,332,284,251,389,356,454,323,361,288,397,365,379,378,400,377,152,148,176,149,150,136,172,58,132,93,234,127,162,21,54,103,67,109]
BROW=[70,63,105,66,107,9,336,296,334,293,300]
def lab(im): return cv2.cvtColor(im.astype(np.float32)/255,cv2.COLOR_RGB2LAB)
def masks(w,n):
    """where the hair is in the two photographs, 0..1"""
    f,p,L=w["front"],w["side"],w["L"]; Lf,Lp=lab(f),lab(p); cf=faces.cutout(f); cp=w["smask"]
    d=np.linalg.norm(L[263,:2]-L[33,:2]); cx=int(L[168,0])
    crown=CROWN.get(n) or np.where(cf[:,cx-10:cx+10].any(1))[0].min()
    band=Lf[int(crown+0.06*d):int(crown+0.22*d), int(cx-0.35*d):int(cx+0.35*d)].reshape(-1,3)
    # the side of the head, over the ear, too
    S=fh.SIDE[n]; ex,ey=S[0]; side=Lp[int(ey-0.45*d):int(ey-0.12*d), int(ex-0.3*d):int(ex+0.25*d)].reshape(-1,3)
    hair=np.vstack([band,side]); sk=[]
    for i in (9,50,280,205,425,6,151 if n in prof.FOLK_IDS or prof.SAME.get(n,n) in ("osei","asare","boadu") or prof.SAME.get(n,n) in ("elara","maelis_caldor","aldric","odran_valcourt","kage","isolde","hisato","shiori") else 9): 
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
    # a lock by itself on a forehead is painted there; it isn't raised (it would be a smudge that floats)
    b=(hf>0.5).astype(np.uint8); w_=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(int(0.13*d)|1,)*2); o_=cv2.morphologyEx(cv2.copyMakeBorder(b,40,40,40,40,cv2.BORDER_REPLICATE),cv2.MORPH_OPEN,w_)[40:-40,40:-40]; mid_=(np.abs(xx-cx)<0.62*d)&(yy>crown+0.22*d); hf=np.where(mid_&(o_==0),0,hf)
    for m in (hf,hp):
        w_=75 if prof.SAME.get(n,n)=="villager_woman" else 13; b=(m>0.5).astype(np.uint8); b=cv2.copyMakeBorder(b,80,80,80,80,cv2.BORDER_CONSTANT); b=cv2.morphologyEx(b,cv2.MORPH_CLOSE,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(w_,w_)))[80:-80,80:-80].copy(); b=cv2.morphologyEx(b,cv2.MORPH_OPEN,k)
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
