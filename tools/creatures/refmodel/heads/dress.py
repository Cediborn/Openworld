import sys, paths
import numpy as np, cv2, r3d, raster, faces, prof
from PIL import Image
from scipy import ndimage
import scipy.sparse.csgraph
from scipy.spatial import cKDTree
import fithead as fh, bakehead as bh, hairshell as hs
step=bh.step
SHORN={"osei","asare","boadu"}         # short all round: behind, everything above the nape is hair
def earish(P0,ey,model):
    """1 on the ears (base head's own measures)"""
    c={"male":(-0.0125,-0.016),"female":(-0.027,-0.016)}[model]; q=((P0[:,2]-c[0])/0.0225)**2+((P0[:,1]-ey-c[1])/0.0375)**2
    return (q<1)&(np.abs(P0[:,0])>0.0715)
def outline(mask,cx,cy,s,a0,a1,flip=1):
    """how far the mask reaches from (cx, cy) px, by angle (degrees from +x, up is positive); metres"""
    ang=np.arange(a0,a1+1); r=np.zeros(len(ang)); rr=np.arange(0,420,0.5)
    for i,a in enumerate(ang):
        t=np.radians(a); x=(cx+flip*np.cos(t)*rr).astype(int); y=(cy-np.sin(t)*rr).astype(int); ok=(x>=0)&(x<mask.shape[1])&(y>=0)&(y<mask.shape[0])
        v=np.zeros(len(rr),bool); v[ok]=mask[y[ok],x[ok]]>0.5; r[i]=rr[v].max()*s if v.any() else np.nan
    return ang,r
def subdivide(P,F,which,*extra):
    """splits the chosen triangles in four; returns P, F, and the extras carried along"""
    X=np.hstack([P]+[e.reshape(len(P),-1) for e in extra]); nP=len(P); edges={}; new=[]; out=[list(t) for t in F[~which]]
    def mid(a,b):
        k=(a,b) if a<b else (b,a)
        if k not in edges: edges[k]=nP+len(new); new.append((X[a]+X[b])/2)
        return edges[k]
    for a,b,c in F[which]:
        d,e,f=mid(a,b),mid(b,c),mid(c,a); out+=[[a,d,f],[d,b,e],[f,e,c],[d,e,f]]
    X=np.vstack([X,np.array(new)]) if new else X; k=P.shape[1]; res=[X[:,:3]]; i=3
    for e in extra: w=e.reshape(nP,-1).shape[1]; res.append(X[:,i:i+w] if e.ndim>1 else X[:,i]); i+=w
    flag=np.zeros(len(out),bool); flag[(~which).sum():]=True
    return res[0],np.array(out),flag,*res[1:]
def dress(n,times=2,reach=0.024):
    w=fh.warp(n,False); H=w["H"]; model=fh.MODEL[n]; Q=w["Q"]; P0=H["P"]; ey=w["ey"]; s=w["s"]; F0=H["F"][(H["hw"][H["F"]]>=bh.KEEP).all(1)]
    hf,hp=hs.masks(w,n); key=np.unique(P0.round(5),axis=0,return_inverse=True)[1].ravel()
    def smoothN(P,F,k):
        U=np.zeros((k.max()+1,3)); U[k]=P; return r3d.normals(U,k[F])[k]
    N=smoothN(Q,H["F"],key)
    # is this vertex under hair? what each photograph says, by how squarely it sees it
    lin=lambda X: ((X-[0,ey])*[1,-1]/s)@w["R"]+w["mid"]; S=fh.SIDE[n]; tip=w["tip"]; xs=w["xs"]; off=w["off"]
    tc,ts=w["turn"]; ls=lambda Z,Y,lat=0.0: np.stack([xs[tip]+((Z-w["nose_z"])*tc-lat*ts)/s, w["mid"][1]+off+(ey-Y)/s],1)
    def look(m,p): 
        x=np.clip(p[:,0].astype(int),0,m.shape[1]-1); y=np.clip(p[:,1].astype(int),0,m.shape[0]-1); return m[y,x]
    nape_y=ey-(hs.NAPE[n]-off-w["mid"][1])*s
    def hairy(P,N,P0):
        a=look(hf,lin(P[:,:2])); b=look(hp,ls(P[:,2],P[:,1],np.abs(P[:,0]))); wa=step(0.15,0.6,N[:,2]); wb=step(0.15,0.6,np.abs(N[:,0])); back=(P[:,1]>nape_y).astype(float); wc=step(0.0,0.5,-N[:,2])+0.35*step(0.3,0.8,N[:,1])*(P[:,2]<0.05)+1e-3
        h=(a*wa+b*wb*(1-0.6*wa)+back*wc*(1-wb*0.7))/(wa+wb*(1-0.6*wa)+wc*(1-wb*0.7)); h=np.maximum(h,back*step(-0.015,-0.045,P[:,2])) if n in hs.HAND or n in SHORN else h; h[earish(P0,ey,model)]=0; h[(P0[:,2]>0.022)&(P0[:,1]<ey+0.012)&(np.abs(P0[:,0])<0.058)]=0; return h      # (no hair grows in an eye, a mouth or a nose, however dark it is there)
    h=hairy(Q,N,P0); which=(h[F0]>0.12).any(1)
    P1,F1,flag,uv0,hw,base,keyf=Q,F0,None,H["UV"],H["hw"],P0,None
    isl=bh.islands(F0,len(Q)).astype(float); extra=[H["UV"],H["hw"],P0,isl]
    P,F=Q,F0; fl=which
    for k in range(times):
        P,F,fl,*extra=subdivide(P,F,fl,*extra)
    uv,hw,base,isl=extra
    # unused vertices go
    u,inv=np.unique(F,return_inverse=True); F=inv.reshape(-1,3); P,uv,hw,base,isl=P[u],uv[u],hw[u],base[u],isl[u].round().astype(int)
    key=np.unique(base.round(5),axis=0,return_inverse=True)[1].ravel(); N=smoothN(P,F,key); h=hairy(P,N,base)
    U=np.zeros(key.max()+1); np.add.at(U,key,h); U/=np.bincount(key); h=U[key]
    # a freckle or a shadow is no hair: only what hangs together with the rest of it
    from scipy import sparse; T_=key[F]; e_=np.vstack([T_[:,[0,1]],T_[:,[1,2]],T_[:,[2,0]]]); on=U>=0.3; e_=e_[on[e_].all(1)]; nk=key.max()+1; g_=sparse.csgraph.connected_components(sparse.coo_matrix((np.ones(len(e_)),(e_[:,0],e_[:,1])),shape=(nk,nk)),directed=False)[1]; sz=np.bincount(g_[on],minlength=g_.max()+1); keep=sz[g_]>0.05*sz.max(); h=h*(keep[key]|~on[key])
    # what the hair's outline is, all round
    cy=ey+0.030; fc=lin(np.array([[0.0,cy]]))[0]; zf,zb=0.0,0.0
    row=int(ls(np.array([0.0]),np.array([cy]))[0,1]); m=np.where(hp[row]>0.5)[0]; cz=-0.012; sc=ls(np.array([cz]),np.array([cy]))[0]
    full=hp.copy() if n in hs.HAND else np.maximum(hp,(w["smask"]*1.0)*(np.arange(hp.shape[0])[:,None]<row))
    for x0_,y0_,x1_,y1_ in hs.OFF.get(n,()): full[y0_:y1_,x0_:x1_]=0
    aF,rR=outline(hf,fc[0],fc[1],s,-25,90,1); _,rL=outline(hf,fc[0],fc[1],s,-25,90,-1); aS,rS=outline(full,sc[0],sc[1],s,0,230)
    def clean(r,sg): 
        ok=~np.isnan(r); r=np.interp(np.arange(len(r)),np.where(ok)[0],r[ok]); return ndimage.gaussian_filter1d(ndimage.median_filter(r,7,mode="nearest"),sg,mode="nearest")
    rR,rL,rS=clean(rR,3),clean(rL,3),clean(rS,2.5)
    C=np.array([0,cy,cz]); d=P-C; r0=np.linalg.norm(d,axis=1); e=d/r0[:,None]; el=np.degrees(np.arcsin(np.clip(e[:,1],-1,1))); az=np.arctan2(e[:,0],e[:,2])
    a=np.where(np.cos(az)>0,np.interp(np.clip(el,0,90),aS,rS),np.interp(180-el,aS,rS)); c=np.where(e[:,0]>0,np.interp(el,aF,rR),np.interp(el,aF,rL)); p_=2.3
    rt=(np.abs(np.cos(az))**p_/a**p_+np.abs(np.sin(az))**p_/c**p_)**(-1/p_); top=np.interp(90,aS,rS); 
    # from the hairline up to its full depth
    bare=h<0.5; tr=cKDTree(P[bare]); D=tr.query(P)[0]*(h>=0.5); W=step(0.0,reach,D)
    grow=np.maximum(rt-r0,0.0015*W)*W; grow=np.clip(grow,0,{"kaizen":0.030,"kage":0.027,"soneri":0.100,"osei":0.011,"vaelith_man":0.026}.get(n,0.06)); Pd=P+e*grow[:,None]
    print(n,"hair %.0f mm deep at most, %.0f in the middle"%(grow.max()*1000,np.median(grow[W>0.9])*1000),"tris",len(F),"under hair",(h[F]>=0.5).any(1).sum())
    return dict(w=w,isl=isl,P=P,Pd=Pd,F=F,uv0=uv,hw=hw,base=base,key=key,h=h,W=W,hf=hf,hp=hp,lin=lin,ls=ls,C=C,smoothN=smoothN,head=(Q,F0),el=el,az=az)
if __name__=="__main__":
    rows=[]
    for n in sys.argv[1:] or list(hs.NAPE):
        r=dress(n); w=r["w"]; ey=w["ey"]; c=np.array([0,ey-0.01,0.0]); N=r["smoothN"](r["Pd"],r["F"],r["key"]); col=np.where(r["h"][:,None]>=0.5,np.array([[0.55,0.42,0.3]]),np.array([[0.8,0.72,0.66]])); o=[]
        for v in ("front",35,"side",150,180):
            im,_,_,_=r3d.shot(r["Pd"],r["F"],N,v,(400,440),c,1450,col=col); o.append(im)
        f=w["front"]; g=w["s"]*1450; cy=w["mid"][1]+0.01/w["s"]; A=np.array([[g,0,200-w["mid"][0]*g],[0,g,220-cy*g]]); o.insert(1,cv2.warpAffine(f,A,(400,440),flags=cv2.INTER_AREA,borderValue=(220,220,220)))
        A=np.array([[g,0,200+w["nose_z"]*1450-w["xs"][w["tip"]]*g],[0,g,220-(cy+w["off"])*g]]); o.insert(4,cv2.warpAffine(w["side"],A,(400,440),flags=cv2.INTER_AREA,borderValue=(220,220,220)))
        rows.append(np.hstack(o))
    Image.fromarray(np.vstack(rows)).save('/tmp/a.jpg',quality=86)
