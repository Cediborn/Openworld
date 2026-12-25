import sys, paths
import numpy as np, cv2, r3d, raster, faces, prof
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
import fithead as fh
CHAR=paths.GAME+'assets/character/'
SIZE=1024
KEEP=0.15
def step(a,b,x):
    t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def islands(F,n):
    par=np.arange(n)
    def f(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    for t in F:
        a,b,c=f(t[0]),f(t[1]),f(t[2]); par[b]=a; par[f(c)]=a
    return np.array([f(i) for i in range(n)])
def atlas(H,F):
    """the face gets most of the sheet; every patch keeps its direction, so normal maps still fit"""
    UV=H["UV"]; g=islands(F,len(UV)); ids,cnt=np.unique(g[F[:,0]],return_counts=True)
    out=np.zeros_like(UV); spots=[]
    big=ids[np.argsort(-cnt)]
    k={}
    place=[]
    for r,i in enumerate(big):
        m=g==i; lo,hi=UV[m].min(0),UV[m].max(0); w,h=hi-lo; place.append((i,m,lo,w,h))
    face=place[0]; s=0.63/face[3]; out[face[1]]=(UV[face[1]]-face[2])*s+0.004; fh_=face[4]*s
    # the two sides of the head, the neck, and scraps
    x=0.642; y=0.004; rowh=0
    sides=[p for p in place[1:] if 0.1<p[3]<0.16 and p[4]>0.12]; rest=[p for p in place[1:] if all(p[0]!=q[0] for q in sides)]
    ss=(1-x-0.012)/sum(p[3] for p in sides)
    for p in sides:
        out[p[1]]=(UV[p[1]]-p[2])*ss+[x,y]; x+=p[3]*ss+0.004; rowh=max(rowh,p[4]*ss)
    y+=rowh+0.006; x=0.642
    for p in rest:
        q=min(0.35/p[3],1.0); 
        if x+p[3]*q>0.998: x=0.642; y+=rowh2+0.006
        out[p[1]]=(UV[p[1]]-p[2])*q+[x,y]; x+=p[3]*q+0.006; rowh2=p[4]*q
    return out
def sample(img,u,v,how=cv2.INTER_CUBIC):
    n=len(u); w=4096; h=-(-n//w); a=np.zeros(w*h,np.float32); b=a.copy(); a[:n]=u; b[:n]=v
    return cv2.remap(img,a.reshape(h,w),b.reshape(h,w),how,borderMode=cv2.BORDER_REPLICATE).reshape(w*h,-1)[:n]
def bake(n):
    w=fh.warp(n,False); H=w["H"]; Q=w["Q"]; hw=H["hw"]; F=H["F"][(hw[H["F"]]>=KEEP).all(1)]
    # normals across the seams of the patches
    key=np.unique(H["P"].round(5),axis=0,return_inverse=True)[1].ravel(); PF=key[H["F"]]; U=np.zeros((key.max()+1,3)); U[key]=Q
    N=r3d.normals(U,PF)[key]
    s,mid,R,L,T=w["s"],w["mid"],w["R"],w["L"],w["T"]
    uv=atlas(H,F); tid,ba=raster.uvfill(uv,F,SIZE); has=tid>=0; t=F[tid[has]]; b=ba[has]
    P=np.einsum('nk,nkj->nj',b,Q[t]); M=np.einsum('nk,nkj->nj',b,N[t]); M/=np.linalg.norm(M,axis=1,keepdims=True); hwt=np.einsum('nk,nk->n',b,hw[t])
    # where every vertex is in the front photograph: exactly on the landmarks, smoothly between
    lin=lambda X: ((X-[0,w["ey"]])*[1,-1]/s)@R+mid
    corr=fh.tps(T[:,:2],L[:,:2]-lin(T[:,:2]),Q[:,:2],smooth=1e-6,neighbors=60)
    dist=cKDTree(T[:,:2]).query(Q[:,:2])[0]; corr*=np.clip(1-(dist-0.01)/0.03,0,1)[:,None]
    fu=lin(Q[:,:2])+corr
    # and in the side one
    S=fh.SIDE[n]; xs=w["xs"]; tip=w["tip"]; off=w["off"]
    ls=lambda X: np.stack([xs[tip]+(X[:,0]-w["nose_z"])/s, mid[1]+off+(w["ey"]-X[:,1])/s],1)
    a=[]; d=[]
    for (px,py),(l1,l2) in ((S[4],(33,263)),(S[5],(61,291))):
        p=np.array([(T[l1,2]+T[l2,2])/2,(T[l1,1]+T[l2,1])/2]); a.append(p); d.append(np.array([px,py])-ls(p[None])[0])
    Pq=Q
    for (dy,z),(px,py) in zip(fh.EAR[fh.MODEL[n]],S[:4]):
        c=np.where(H["P"][:,0]<-0.07)[0]; i=c[np.argmin(np.hypot(H["P"][c,1]-w["ey"]-dy,H["P"][c,2]-z))]; p=Q[i,[2,1]]; a.append(p); d.append(np.array([px,py])-ls(p[None])[0])
    for mm in (6,4,17,200): a.append(T[mm,[2,1]]); d.append(np.zeros(2))
    sc=fh.tps(np.array(a),np.array(d),Q[:,[2,1]],smooth=1e-6); sc=np.clip(sc,-14,14); su=ls(Q[:,[2,1]])+sc
    front,side=w["front"],w["side"]; fm=ndimage.distance_transform_edt(faces.cutout(front)); sm=ndimage.distance_transform_edt(w["smask"])
    acc=[]
    for img,px,depth,mask,ax in ((front,fu,-Q[:,2],fm,2),(side,su,Q[:,0],sm,0),(side,su,-Q[:,0],sm,-1)):
        zb,_=raster.zbuf(np.stack([px[:,0],px[:,1],depth],1),H["F"],img.shape[1],img.shape[0])
        p=np.einsum('nk,nkj->nj',b,px[t]); dd=np.einsum('nk,nk->n',b,depth[t]); ui=np.clip(p[:,0].astype(int),0,img.shape[1]-1); vi=np.clip(p[:,1].astype(int),0,img.shape[0]-1)
        ok=(p[:,0]>1)&(p[:,0]<img.shape[1]-2)&(p[:,1]>1)&(p[:,1]<img.shape[0]-2); vis=ok&(dd<=zb[vi,ui]+0.006)
        nn=M[:,2] if ax==2 else (-M[:,0] if ax==0 else M[:,0])
        q=step(0.22,0.62,nn) if ax==2 else step(0.18,0.55,nn)
        q=q*vis*np.clip((mask[vi,ui]-3)/5,0,1); acc.append([sample(img.astype(np.float32)/255,p[:,0]-0.5,p[:,1]-0.5),q])
    # one light for both photographs
    wf,wa,wb=acc[0][1],acc[1][1],acc[2][1]; both=(wf>0.3)&(wa>0.3); g=np.ones(3)
    if both.sum()>50: g=np.clip(np.median(acc[0][0][both],0)/np.maximum(np.median(acc[1][0][both],0),1e-3),0.75,1.35)
    front_only=wf; k=1-0.93*wf
    ww=np.stack([wf,wa*k,wb*k],1); tot=ww.sum(1)
    col=(acc[0][0]*ww[:,:1]+acc[1][0]*g*ww[:,1:2]+acc[2][0]*g*ww[:,2:3])/np.maximum(tot,1e-6)[:,None]
    # below the jaw the photographs show collars: plain skin there
    jaw=[172,136,150,149,176,148,152,377,400,378,379,365,397]; jl=T[jaw]; az=np.arctan2(jl[:,0],jl[:,2]+0.02); o=np.argsort(az)
    azP=np.arctan2(P[:,0],P[:,2]+0.02); jy=np.interp(azP,az[o],jl[o,1]); marg={"aldric":0.020,"odran_valcourt":0.020,"rowan":0.012}.get(n,0.008)
    jy=np.where(np.abs(azP)>np.abs(az).max(),np.interp(np.abs(azP),[np.abs(az).max(),2.0,3.2],[jl[o,1][0],w["ear"][1][0]-0.004,w["ear"][1][0]-0.012]),jy)
    above=step(-marg-0.012,-marg,P[:,1]-jy); tot=tot*above
    ouv=np.einsum('nk,nkj->nj',b,H["UV"][t]); old=sample(H["tex"].astype(np.float32),ouv[:,0]*H["tex"].shape[1],ouv[:,1]*H["tex"].shape[0],cv2.INTER_LINEAR)
    cheek=(wf>0.7)&(np.abs(np.abs(P[:,0])-0.045)<0.012)&(np.abs(P[:,1]-(w["ey"]-0.035))<0.012); skin=np.median(col[cheek],0); ratio=skin/np.maximum(np.median(old[cheek],0),1e-3)
    good=tot>0.25; tree=cKDTree(P[good][::3]); dd,ii=tree.query(P,k=6); near=col[good][::3][ii].mean(1)
    plain=np.clip(old*ratio,0,1)
    neck=step(0.0,0.02,jy-marg-P[:,1])           # 1 = well below the jaw: skin; else what is nearest
    fill=plain*neck[:,None]+near*(1-neck)[:,None]
    a_=np.clip(tot/0.35,0,1)[:,None]; out=col*a_+fill*(1-a_)
    img=np.zeros((SIZE,SIZE,3),np.float32); img[has]=np.clip(out,0,1)
    # bleed over the seams
    _,ix=ndimage.distance_transform_edt(~has,return_indices=True); img=img[ix[0],ix[1]]
    # normals: the sculpt's own, and the lines and hairs the photographs show
    nf="T_Superhero_%s_Normal.png"%("Male" if fh.MODEL[n]=="male" else "Female"); bn=np.asarray(Image.open(CHAR+nf).convert('RGB')).astype(np.float32)/255*2-1
    nb=np.zeros((SIZE,SIZE,3),np.float32); nb[...,2]=1; S0=bn.shape[0]; ou=np.einsum('nk,nkj->nj',b,H["UV"][t]); nb[has]=bn[np.clip((ou[:,1]*S0).astype(int),0,S0-1),np.clip((ou[:,0]*S0).astype(int),0,S0-1)]
    nb=nb[ix[0],ix[1]]
    lum=cv2.cvtColor(img,cv2.COLOR_RGB2GRAY); hp=lum/np.maximum(cv2.GaussianBlur(lum,(0,0),7),0.04); hp=cv2.GaussianBlur(hp,(0,0),0.9)
    am=np.zeros((SIZE,SIZE),np.float32); am[has]=a_[:,0]*above; am=cv2.GaussianBlur(am,(0,0),2)
    gy,gx=np.gradient(hp); k=2.6*am; nn=np.dstack([nb[...,0]*0.85-gx*k,nb[...,1]*0.85+gy*k,nb[...,2]]); nn/=np.linalg.norm(nn,axis=2,keepdims=True)
    return dict(w=w,uv=uv,F=F,N=N,Q=Q,img=img,nrm=nn,skin=skin,ratio=ratio)
if __name__=="__main__":
    rows=[]
    for n in sys.argv[1:] or ["rowan","elara","aldric","odran_valcourt","maelis_caldor"]:
        r=bake(n); H=r["w"]["H"]; c=np.array([0,H["eyes"][:,1].mean()-0.03,0.0]); o=[cv2.resize(r["img"],(480,480),interpolation=cv2.INTER_AREA)*255]
        for v in ("front",30,60,"side"):
            im,_,_,_=r3d.shot(r["Q"],r["F"],r["N"],v,(420,480),c,1700,uv=r["uv"],tex=r["img"],light=(0.25,0.35,0.9),amb=0.62); o.append(im)
        rows.append(np.hstack(o).astype(np.uint8)); print(n,"skin",r["skin"].round(3))
    Image.fromarray(np.vstack(rows)).save('/tmp/a.jpg',quality=88)
