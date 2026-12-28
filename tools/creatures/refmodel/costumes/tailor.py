"""Clothes cut from a character sheet. A person's sheet shows them from the front, the back and both sides; the
game's body, stood the way they stand, lies over those photographs almost exactly. So clothes are made in that pose:
shells (the body's own skin, smoothed and let out to the outline in the photographs), rings (skirts, belts, cuffs,
coat tails) and things (bags, buckles), each painted from the photographs it is seen in, then stood back up in the
game's rest pose, on the game's own bones."""
import sys, os, paths
import numpy as np, cv2, math
from PIL import Image
from scipy import ndimage, sparse
from scipy.spatial import cKDTree
import bpy, logging; logging.disable(logging.INFO)
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import body, r3d, raster, faces
SHEETS=paths.SHEETS
VIEWS=("front","back","left","right")
def step(a,b,x):
    t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)
def gauss(x,w): return np.exp(-(np.asarray(x,float)/w)**2)
def sample(img,u,v,how=cv2.INTER_CUBIC):
    n=len(u); w=4096; h=-(-n//w); a=np.zeros(w*h,np.float32); b=a.copy(); a[:n]=u; b[:n]=v
    r=cv2.remap(img,a.reshape(h,w),b.reshape(h,w),how,borderMode=cv2.BORDER_REPLICATE); return r.reshape(w*h,-1)[:n]

class Cloth:
    """A piece: points, triangles, bone weights, and how each point is told to the photographs."""
    def __init__(self,name,P,F,W=None,uv=None,size=None,region=None,slot="body",mat="cloth",views=None,**k):
        self.name,self.P,self.F,self.W,self.uv,self.size,self.region,self.slot,self.mat,self.views=name,np.asarray(P,float),np.asarray(F,int),W,uv,size,region,slot,mat,views; self.__dict__.update(k)

class Person:
    def __init__(self,name,sex,marks):
        import copy; self.name,self.b,self.m=name,body.load(sex),copy.deepcopy(marks); marks=self.m; b=self.b; self.cx=dict(zip(VIEWS,marks["cx"])); self.sole=marks["sole"]; self.s=b.eyes[:,1].mean()/(marks["sole"]-marks["eye"])
        self.img=np.asarray(Image.open(SHEETS+name+'.jpg').convert('RGB')).copy(); self.cut=self._figure()
        self.fr=body.frames(b,body.arms_down(b,marks.get("down",79),marks.get("bend",6))); self.Q=body.skin(b.P,b.W,self.fr); R,T=self.fr
        self.J={n:R[i]@b.J[i]+T[i] for n,i in b.i.items()}; self.parts=[]; self.fits={}; self.near=cKDTree(self.Q)
        self.clean=self.img.copy(); self._snap()
        for x0,y0,x1,y1,dx,dy in marks.get("clone",[]): self._clone(x0,y0,x1,y1,dx,dy)
        if marks.get("big"):        # the same photograph at its full size, to paint from: (patched, as it is)
            small,raw=self.clean,np.asarray(Image.open(marks["big"]).convert('RGB')).copy(); k=raw.shape[1]/self.img.shape[1]; self.clean=raw.copy()
            for c in marks.get("clone",[]): self._clone(*[int(round(v*k)) for v in c],soft=13)
            self.big=(self.clean,raw); self.clean=small
        arm=[i for n,i in b.i.items() if n.endswith("_l") and any(k in n for k in("upperarm","lowerarm","hand","index","middle","ring","pinky","thumb"))]; arr=[b.i[b.names[i][:-2]+"_r"] for i in arm]
        self.arm={1:b.W[:,arm].sum(1),-1:b.W[:,arr].sum(1)}
    def _figure(self):
        """the figures: without the grey seen between an arm and a side, or the shadows round their feet"""
        m=faces.cutout(self.img); a=self.img.astype(int); lum,chroma=a.mean(2),a.max(2)-a.min(2); g=(a.min(2)>182)&(chroma<14); rows=np.arange(a.shape[0])[:,None]
        g|=(rows>self.sole-self.m.get("floor",62))&(lum>118)&(chroma<13); lab,n=ndimage.label(g)
        if n: z=ndimage.sum(g,lab,range(1,n+1)); m=m&~ndimage.binary_dilation(np.isin(lab,1+np.where(z>5)[0]),iterations=1)
        return ndimage.binary_opening(m,iterations=1)
    def _snap(self):
        """the marks were read off a grid by eye: each is moved to the edge that is really there"""
        L=cv2.GaussianBlur(cv2.cvtColor(self.img,cv2.COLOR_RGB2LAB).astype(np.float32),(0,0),1.0); far=self.m.get("snap",12)
        for reg,m in self.m.items():
            if not isinstance(m,dict): continue
            for v in VIEWS:
                t=m.get(v)
                if not t or reg in self.m.get("keep",()): continue
                new=[]
                for y,a,b in t:
                    r=int(round(np.clip(y,0,self.img.shape[0]-1))); q=[]
                    if y<m.get("sure",0) or ("leg" in reg and self.sole-58<y<self.sole-8 and v in("left","right")): new.append((y,a,b)); continue
                    for x,sg in((a,1),(b,-1)):        # sg: which way is inside
                        best=None; xi=int(round(x))
                        for d in range(-far,far+1):
                            u=xi+d
                            if u<3 or u>self.img.shape[1]-4: continue
                            inside,outside=self.cut[r,u+(1 if sg>0 else -1)],self.cut[r,u-(1 if sg>0 else -1)]
                            if inside and not outside and (best is None or abs(d)<abs(best)): best=d
                        if best is None:              # no grey beside it: the sharpest change of colour close by
                            k=min(7,far); e=[np.linalg.norm(L[max(r-1,0):r+2,min(xi+d+2,self.img.shape[1]-1)].mean(0)-L[max(r-1,0):r+2,max(xi+d-2,0)].mean(0))*math.exp(-(d/6)**2) for d in range(-k,k+1)]; best=int(np.argmax(e))-k if max(e)>14 else 0
                        q.append(xi+best)
                    new.append((y,*q))
                u=np.array(new,float)
                for c in(1,2):                        # one stray reading among its neighbours is put right
                    d=u[:,c]-np.array(t,float)[:,c]; u[:,c]=np.array(t,float)[:,c]+ndimage.median_filter(d,3,mode="nearest")
                m[v]=[tuple(q) for q in u]
    def _clone(self,x0,y0,x1,y1,dx,dy,soft=7):
        """paints a place over with cloth from (dx, dy) further on, edges feathered"""
        h,w=y1-y0,x1-x0; src=self.clean[y0+dy:y1+dy,x0+dx:x1+dx].astype(np.float32); m=np.zeros((h,w),np.float32); m[soft//2:h-soft//2,soft//2:w-soft//2]=1; m=cv2.GaussianBlur(m,(0,0),soft/2.5)[...,None]; self.clean[y0:y1,x0:x1]=np.clip(src*m+self.clean[y0:y1,x0:x1]*(1-m),0,255).astype(np.uint8)
    def eyes_at(self):
        """the middle between the eyes, in the photographs' pose"""
        i=self.b.i["Head"]; R,T=self.fr; return R[i]@self.b.eyes.mean(0)+T[i]
    # metres <-> pixels
    def y(self,row): return (self.sole-np.asarray(row,float))*self.s
    def row(self,Y): return self.sole-np.asarray(Y,float)/self.s
    def low(self,region,Y):
        region="armR" if region=="armL" and self.m.get("mirror") else region; k,a=self.m[region].get("yoke"),self.m[region].get("ankle"); Y=np.asarray(Y,float); Y=np.minimum(Y,self.y(k)) if k else Y; return np.maximum(Y,self.y(a)) if a else Y
    def ext(self,region,view,Y):
        """where the piece's edges are in a photograph at height Y: (toward -x or -z in the model, toward +x or +z), pixels"""
        t=np.array(self.m[region][view],float); r=self.row(Y); a,b=np.interp(r,t[:,0],t[:,1]),np.interp(r,t[:,0],t[:,2])
        return (a,b) if view in("front","right") else (b,a)
    def half(self,region,Y):
        """half width and half depth of the piece itself, metres (left and right taken alike)"""
        region="armR" if region=="armL" and self.m.get("mirror") else region
        o=[]
        for vs in(("front","back"),("left","right")):
            q=[np.abs(np.subtract(*self.ext(region,v,Y)))*self.s/2 for v in vs if v in self.m[region]]; o.append(np.mean(q,0) if q else None)
        return o

# ---------------------------------------------------------------- meshes
def clip(M,f):
    """keeps the part of M (dict of per-vertex arrays + F) where f<=0, cutting triangles where f is 0"""
    F=M["F"]; keys=[k for k in M if k!="F"]; X={k:[M[k]] for k in keys}; n=len(f); cut={}; new=[]; out=[]
    ins=f<=0
    def mid(a,b):
        k=(a,b) if a<b else (b,a)
        if k not in cut: cut[k]=n+len(new); t=f[k[0]]/(f[k[0]]-f[k[1]]); new.append((k[0],k[1],t))
        return cut[k]
    for t in F:
        i=[bool(ins[v]) for v in t]; c=sum(i)
        if c==3: out.append(list(t))
        elif c==1:
            k=i.index(True); a,b,d=t[k],t[(k+1)%3],t[(k+2)%3]; out.append([a,mid(a,b),mid(a,d)])
        elif c==2:
            k=i.index(False); a,b,d=t[k],t[(k+1)%3],t[(k+2)%3]; p,q=mid(a,b),mid(a,d); out+=[[p,b,d],[p,d,q]]
    if new:
        A=np.array([q[0] for q in new]); B=np.array([q[1] for q in new]); T=np.array([q[2] for q in new])
        for k in keys: t=T.reshape((-1,)+(1,)*(M[k].ndim-1)); X[k].append(M[k][A]*(1-t)+M[k][B]*t)
    F2=np.array(out).reshape(-1,3); R={k:np.concatenate(X[k]) for k in keys}; u,inv=np.unique(F2,return_inverse=True); R={k:v[u] for k,v in R.items()}; R["F"]=inv.reshape(-1,3); return R
def weld(P): return np.unique(np.round(P,5),axis=0,return_inverse=True)[1].ravel()
def smooth(P,F,k,times,hold=None,lam=0.5,rims=4):
    """evens out the surface; hold: 1 where a point must stay"""
    n=k.max()+1; e=np.vstack([k[F[:,[0,1]]],k[F[:,[1,2]]],k[F[:,[2,0]]]]); e=np.vstack([e,e[:,::-1]]); A=sparse.coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(n,n)).tocsr(); A.data[:]=1; d=np.asarray(A.sum(1)).ravel(); U=np.zeros((n,3)); U[k]=P; h=np.zeros(n); 
    if hold is not None: np.maximum.at(h,k,hold)
    # an open edge evens out along itself only
    E=np.sort(np.vstack([k[F[:,[0,1]]],k[F[:,[1,2]]],k[F[:,[2,0]]]]),1); u,c=np.unique(E,axis=0,return_counts=True); rim=u[c==1]; onrim=np.zeros(n,bool); onrim[rim.ravel()]=True
    B=sparse.coo_matrix((np.ones(2*len(rim)),(np.r_[rim[:,0],rim[:,1]],np.r_[rim[:,1],rim[:,0]])),shape=(n,n)).tocsr(); db=np.maximum(np.asarray(B.sum(1)).ravel(),1)
    for i in range(times):
        V=A@U/np.maximum(d,1)[:,None]; V[onrim]=(B@U/db[:,None])[onrim] if i<rims else U[onrim]; U=U+(V-U)*lam*(1-h)[:,None]
    return U[k]
def normals(P,F,k=None):
    k=weld(P) if k is None else k; U=np.zeros((k.max()+1,3)); U[k]=P; return r3d.normals(U,k[F])[k]
def extents(P,F,Y,ax,n=6):
    """least and greatest of the mesh along axis ax at heights Y"""
    b=np.linspace(0,1,n); A=[]
    for i in b:
        for j in b:
            if i+j<=1: A.append((1-i-j,i,j))
    q=np.concatenate([a*P[F[:,0]]+b_*P[F[:,1]]+c*P[F[:,2]] for a,b_,c in A]); g=np.linspace(q[:,1].min(),q[:,1].max(),160); lo=np.full(160,np.inf); hi=np.full(160,-np.inf); i=np.clip(np.round((q[:,1]-g[0])/(g[1]-g[0])).astype(int),0,159); np.minimum.at(lo,i,q[:,ax]); np.maximum.at(hi,i,q[:,ax]); ok=np.isfinite(lo); lo=np.interp(g,g[ok],lo[ok]); hi=np.interp(g,g[ok],hi[ok])
    lo,hi=ndimage.minimum_filter1d(lo,3),ndimage.maximum_filter1d(hi,3); st=g[1]-g[0]
    # an edge that isn't quite level leaves the last rows half empty: they take the width a little further in
    if 160*st<0.045: lo[:],hi[:]=lo.min(),hi.max()
    else:
        e=min(int(0.016/st)+1,60); lo[:e]=np.minimum(lo[:e],lo[e]); hi[:e]=np.maximum(hi[:e],hi[e]); lo[-e:]=np.minimum(lo[-e:],lo[-e-1]); hi[-e:]=np.maximum(hi[-e:],hi[-e-1])
    return np.interp(Y,g,ndimage.gaussian_filter1d(lo,1.2)),np.interp(Y,g,ndimage.gaussian_filter1d(hi,1.2))

def shell(p,name,region,keep,side=0,rounds=12,rims=4,out=0.004,under=None,slot="body",fade=None,wide=1.0,deep=1.0,**k):
    """a garment on the body itself. keep: fields (functions of the resting body) that are <= 0 where the garment is.
    fade: rows between which it comes to take the photographs' outline (none above the first, all of it below the second)"""
    b=p.b; M=dict(P=p.Q.copy(),R=b.P.copy(),UV=b.UV.copy(),W=b.W.copy(),hw=np.asarray(b.hw,float),arm=(p.arm[1] if side>=0 else p.arm[-1]).copy(),both=p.arm[1]+p.arm[-1],F=b.F)
    for f in keep: M=clip(M,f(M,p))
    M["F"]=M["F"][(M["R"][M["F"]][:,:,1]<b.J[b.i["Head"]][1]+0.045).any(1)]          # (the tip of an ear hangs on no bone of the head's, and is no cloth)
    key=weld(M["R"]); N0=normals(M["P"],M["F"],key); P=smooth(M["P"],M["F"],key,rounds,rims=rims); P=P+normals(P,M["F"],key)*(out if under is None else under(M)[:,None])
    if region:
        L=p.low(region,P[:,1]); fc=M["F"]; g=np.ones(len(P))
        if side:            # an arm's outline is the arm's alone, not that of the shoulder it grows out of
            sel=(M["arm"][fc]>0.55).all(1) if "arm" in region else np.ones(len(fc),bool); g=step(0.30,0.75,M["arm"]) if "arm" in region else g; fc=fc[sel]
        x0,x1=extents(P,fc,L,0); z0,z1=extents(P,fc,L,2); hx,hz=p.half(region,L); cx,cz=(x0+x1)/2,(z0+z1)/2; q=P.copy()
        if side and "arm" in region and "torso" in p.fits:      # where it grows out of the shoulder it follows the body's clothes
            Y_,kx,kz,mz=p.fits["torso"]; q0=P.copy(); q0[:,0]=P[:,0]*np.interp(P[:,1],Y_,kx); mz=np.interp(P[:,1],Y_,mz); q0[:,2]=mz+(P[:,2]-mz)*np.interp(P[:,1],Y_,kz); P=q0+(P-q0)*step(0.15,0.85,M["arm"])[:,None]; q=P.copy()
        if fade: g=g*step(fade[0],fade[1],p.row(P[:,1]))
        if side==0: cx=cx*0
        if hx is not None: q[:,0]=cx+(P[:,0]-cx)*hx*wide/np.maximum((x1-x0)/2,1e-3)
        if hz is not None: q[:,2]=cz+(P[:,2]-cz)*hz*deep/np.maximum((z1-z0)/2,1e-3)
        P=P+(q-P)*g[:,None]
        if side==0:
            Y_=np.linspace(P[:,1].min(),P[:,1].max(),80); L_=p.low(region,Y_); a0,a1=extents(M["P"],fc,L_,0); b0,b1=extents(M["P"],fc,L_,2); h0,h1=p.half(region,L_); f=step(fade[0],fade[1],p.row(Y_)) if fade else np.ones(80); p.fits[region]=(Y_,1+(h0*wide/np.maximum((a1-a0)/2,1e-3)-1)*f,1+((h1*deep/np.maximum((b1-b0)/2,1e-3) if h1 is not None else 1.0)-1)*f,(b0+b1)/2)
    c=Cloth(name,P,M["F"],M["W"],M["UV"],None,region,slot,**k); c.key=key; c.side=side; c.R=M["R"]; c.armness=M["arm"] if side and region and "arm" in region else None; p.parts.append(c); return c
def tuck(p,c,over,depth=0.005,only=None):
    """pushes a piece's points in under another piece lying over it"""
    T=tree(p,[over]); n=0
    for i,v in enumerate(c.P):
        if only is not None and not only[i]: continue
        h,nr,_,d=T.find_nearest(Vector(v),0.07)
        if h is None: continue
        e=v-np.array(h); a=e@np.array(nr)
        if a>-depth and abs(a)>0.80*d-0.0008: c.P[i]=np.array(h)-np.array(nr)*depth; n+=1
    return n
def clear(p,c,depth=0.003,rows=None):
    """keeps a piece outside the skin it lies on (round the neck, where the head's own skin shows)"""
    b=p.b; T=BVHTree.FromPolygons([Vector(x) for x in p.Q],b.F.tolist())
    for i,v in enumerate(c.P):
        if rows and not rows[0]<p.row(v[1])<rows[1]: continue
        h,nr,_,d=T.find_nearest(Vector(v),0.05)
        if h is not None and (v-np.array(h))@np.array(nr)<depth: c.P[i]=np.array(h)+np.array(nr)*depth
def hug(p,c,edge,near=0.004,over=0.055,high=0.0):
    """the edge of an armhole lies close on the shoulder: edge is where it is (metres from the middle, at rest)"""
    b=p.b; T=BVHTree.FromPolygons([Vector(x) for x in p.Q],b.F.tolist())
    for i,v in enumerate(c.P):
        x,y=abs(c.R[i,0]),c.R[i,1]
        if y<high or x<edge-over: continue
        h,nr,_,d=T.find_nearest(Vector(v),0.12)
        if h is None: continue
        a=(v-np.array(h))@np.array(nr); far=near+0.03*(1-float(step(edge-over,edge-0.012,x)))
        if a>far: c.P[i]=v-np.array(nr)*(a-far)
def still(p,c,share=0.35):
    """a sleeveless thing stays on the trunk: only a share of the arms' pull reaches its edges"""
    W=c.W.copy(); arm=[i for i,n in enumerate(p.b.names) if any(q in n for q in("upperarm","lowerarm","hand"))]; a=W[:,arm].sum(1); W[:,arm]*=share
    for s_,sg in(("_l",1),("_r",-1)): m=c.P[:,0]*sg>0; W[m,p.b.i["clavicle"+s_]]+=a[m]*(1-share)
    c.W=W/W.sum(1,keepdims=True)
def over_(p,c,under,height=0.003,only=None):
    """keeps a piece above another piece it is sewn over"""
    T=tree(p,[under])
    for i,v in enumerate(c.P):
        if only is not None and not only[i]: continue
        h,nr,_,d=T.find_nearest(Vector(v),0.05)
        if h is None: continue
        a=(v-np.array(h))@np.array(nr)
        if a<height and abs(a)>0.8*d-0.0008: c.P[i]=np.array(h)+np.array(nr)*height
def lip(p,c,deep):
    """cloth has a thickness: every open edge of a shell is turned in towards the body"""
    k=c.key; e=np.vstack([c.F[:,[0,1]],c.F[:,[1,2]],c.F[:,[2,0]]]); ke=np.sort(k[e],1); u,inv,n=np.unique(ke,axis=0,return_inverse=True,return_counts=True); inv=inv.ravel(); rim=e[n[inv]==1]
    N=normals(c.P,c.F,k); v,ix=np.unique(rim,return_inverse=True); ix=ix.reshape(-1,2); m=len(c.P); add=c.P[v]-N[v]*deep; c.P=np.vstack([c.P,c.P[v],add]); c.W=np.vstack([c.W,c.W[v],c.W[v]]); c.uv=np.vstack([c.uv,c.uv[v],c.uv[v]]); a,b=ix[:,0],ix[:,1]; q=len(v); c.F=np.vstack([c.F,np.stack([m+b,m+a,m+q+a],1),np.stack([m+b,m+q+a,m+q+b],1)])
    c.twin=(m,np.r_[v,v]); c.key=np.r_[k,k.max()+1+k[v],2*k.max()+2+k[v]]; c.key=np.unique(c.key,return_inverse=True)[1].ravel()
    if c.armness is not None: c.armness=np.r_[c.armness,c.armness[v],c.armness[v]]
    return c
def jacket(p,name,keep,rounds=16,out=0.006,fade=(196,232),slot="body",wide=1.0,deep=1.0,**k):
    """a garment with sleeves, all of one piece: trunk and arms each take their own outline, and run into each other at the
    shoulder. Regions torso, armL and armR"""
    b=p.b; M=dict(P=p.Q.copy(),R=b.P.copy(),UV=b.UV.copy(),W=b.W.copy(),hw=np.asarray(b.hw,float),L=p.arm[1].copy(),S=p.arm[-1].copy(),both=p.arm[1]+p.arm[-1],arm=p.arm[1]+p.arm[-1],F=b.F)
    for f in keep: M=clip(M,f(M,p))
    M["F"]=M["F"][(M["R"][M["F"]][:,:,1]<b.J[b.i["Head"]][1]+0.045).any(1)]
    F=M["F"]; key=weld(M["R"]); P=smooth(M["P"],F,key,rounds); P=P+normals(P,F,key)*(out(M)[:,None] if callable(out) else out); Q=P.copy(); subs=[]
    for region,side,a in(("torso",0,1-M["both"]),("armL",1,M["L"]),("armR",-1,M["S"])):
        fc=F[(a[F]>0.55).all(1)]; L=p.low(region,P[:,1]); x0,x1=extents(P,fc,L,0); z0,z1=extents(P,fc,L,2); hx,hz=p.half(region,L); hz=p.half("belly",L)[1] if region=="torso" and "belly" in p.m else hz; cx,cz=(x0+x1)/2*(1 if side else 0),(z0+z1)/2; w=step(0.30,0.72,a) if side else 1-step(0.28,0.70,M["both"]); g=w*(step(fade[0],fade[1],p.row(P[:,1])) if side else 1.0); d=np.zeros_like(P)
        if hx is not None: d[:,0]=(P[:,0]-cx)*(hx*wide/np.maximum((x1-x0)/2,1e-3)-1)
        if hz is not None: d[:,2]=(P[:,2]-cz)*(hz*deep/np.maximum((z1-z0)/2,1e-3)-1)
        Q=Q+d*g[:,None]; subs.append((region,side,fc,w))
    Q=Q+(smooth(Q,F,key,3,rims=0)-Q)*step(0.02,0.3,M["both"])[:,None]*step(0.98,0.7,M["both"])[:,None]
    y0=p.J["upperarm_l"][1]; z=step(-0.16,-0.10,Q[:,1]-y0)*step(0.10,0.05,Q[:,1]-y0)*step(0.05,0.35,M["both"])      # the shoulder's fold, eased out
    Q=Q+(smooth(Q,F,key,28,rims=0)-Q)*z[:,None]
    c=Cloth(name,Q,F,M["W"],M["UV"],None,None,slot,**k); c.key=key; c.side=0; c.R=M["R"]; c.armness=None; c.subs=[]
    for region,side,fc,w in subs: q=Cloth(name,Q,fc,None,None,None,region,slot,**k); q.side=side; q.armness=None; c.subs.append((q,w))
    p.parts.append(c); return c
def tree(p,only=None):
    V=[];F=[];n=0
    for c in p.parts:
        if only and c.name not in only: continue
        f=c.F if not getattr(c,"subs",None) else c.subs[0][0].F       # of a coat, only the trunk: belts do not go round the arms
        V+=[Vector(x) for x in c.P]; F+=(f+n).tolist(); n+=len(c.P)
    return BVHTree.FromPolygons(V,F)
def middle(c,ax=0):
    """a piece's own middle line: Y -> x or z"""
    def f(Y): a,b=extents(c.P,c.F,Y,ax); return (a+b)/2
    return f
def ring(p,name,region,rows,cols,out=0.004,arc=(-180,180),over=None,shape=None,power=2.0,grow=None,about=None,slot="body",halves=None,**k):
    """a sheet round the body: rows are photograph rows from the top edge to the lower. over: names of the pieces it lies
    on (rays find them); shape(angle, t) -> metres further out; arc in degrees, 0 in front, + toward her left"""
    closed=arc[1]-arc[0]>=360; q=np.radians(np.linspace(arc[0],arc[1],cols+1)); rows=np.asarray(rows,float); Y=p.y(rows); hx,hz=halves or p.half(region,Y); 
    if hz is None: hz=hx*0.72
    cx=about[0](Y) if about and about[0] else np.zeros(len(Y)); cz=about[1](Y) if about and about[1] else np.zeros(len(Y)); T=tree(p,over) if over else None; P=np.zeros((len(rows),cols+1,3)); t=(rows-rows[0])/max(rows[-1]-rows[0],1e-6)
    for i,y in enumerate(Y):
        sx,cs=np.sin(q),np.cos(q); r=(np.abs(sx/hx[i])**power+np.abs(cs/hz[i])**power)**(-1/power); o=np.array([cx[i],y,cz[i]]); 
        if T is not None:
            for j in range(cols+1):
                d=Vector((sx[j],0,cs[j])); h=T.ray_cast(Vector(o)+d*0.6,-d,0.6); 
                if h[0] is not None: r[j]=max(r[j] if grow is None else 0.0,0.6-h[3])
        P[i]=np.stack([cx[i]+sx*r,np.full(cols+1,y),cz[i]+cs*r],1)
        P[i]+=np.stack([sx,0*sx,cs],1)*(out+(shape(q,t[i]) if shape else 0.0))[...,None] if np.ndim(out) or shape else np.stack([sx,0*sx,cs],1)*out
    if k.pop("raw",False): return P
    return grid(p,name,P,region,slot,closed=closed,**k)
def bust(p,who=None):
    """their own head as the game has it (heads/<id>.glb), standing as the photographs stand. Returns a tree of its skin and
    hair; p.skull keeps it. Clothes and loose hair are laid on this, not on the game's plain body"""
    if getattr(p,"skull",None) is not None: return p.skull
    import json,struct
    if not os.path.exists(paths.GAME+'assets/character/heads/'+(who or p.name)+'.glb'):          # nobody in particular: the body's plain head
        f=p.b.F[(np.asarray(p.b.hw)[p.b.F]>0.22).all(1)]; u,i=np.unique(f,return_inverse=True); p.skullP,p.skullF=p.Q[u],i.reshape(-1,3); p.skull=BVHTree.FromPolygons([Vector(x) for x in p.skullP],p.skullF.tolist()); return p.skull
    raw=open(paths.GAME+'assets/character/heads/'+(who or p.name)+'.glb','rb').read(); n=struct.unpack('<I',raw[12:16])[0]; g=json.loads(raw[20:20+n]); buf=raw[28+n:]
    def acc(i):
        a=g["accessors"][i]; bv=g["bufferViews"][a["bufferView"]]; k={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]; dt={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8}[a["componentType"]]; return np.frombuffer(buf,dt,a["count"]*k,bv.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
    V=[];F=[];m=0
    for nd in g["nodes"]:
        if "mesh" not in nd or nd["name"].endswith("_eyes"): continue
        names=[g["nodes"][j]["name"] for j in g["skins"][nd["skin"]]["joints"]]
        for pr in g["meshes"][nd["mesh"]]["primitives"]:
            P=acc(pr["attributes"]["POSITION"]).astype(float); J=acc(pr["attributes"]["JOINTS_0"]).astype(int); w=acc(pr["attributes"]["WEIGHTS_0"]).astype(float); W=np.zeros((len(P),len(p.b.names)))
            for k in range(4): np.add.at(W,(np.arange(len(P)),[p.b.i[names[j]] for j in J[:,k]]),w[:,k])
            W/=np.maximum(W.sum(1,keepdims=True),1e-9); V.append(body.skin(P,W,p.fr)); F.append(acc(pr["indices"]).astype(int).reshape(-1,3)+m); m+=len(P)
    p.skullP,p.skullF=np.vstack(V),np.vstack(F); p.skull=BVHTree.FromPolygons([Vector(x) for x in p.skullP],p.skullF.tolist()); return p.skull
def throat(M,p):
    """where a coat ends at the neck; in front, where it is only skin painted on it, it goes on up under the neck"""
    g=np.degrees(np.abs(np.arctan2(M["R"][:,0],M["R"][:,2]-p.b.J[p.b.i["neck_01"]][2]))); return M["hw"]-(0.42+0.30*(1-step(58,74,g)))
def over_neck(p,c,depth=0.008,spread=5,throat=56,left=None,right=None):
    """a coat's neck lies outside their own neck and shoulders; the push runs out softly into the cloth round it. Within
    throat degrees of the front it is bare skin painted on the coat: that lies under the neck instead, so no edge shows"""
    T=bust(p); d=np.zeros((len(c.P),3)); low=p.skullP[:,1].min()-0.02; zc=p.J["neck_01"][2]
    for i,v in enumerate(c.P):
        if v[1]<low: continue
        h,nr,_,_=T.find_nearest(Vector(v),0.06)
        if h is None: continue
        a=(v-np.array(h))@np.array(nr); g=abs(math.degrees(math.atan2(v[0],v[2]-zc))); w=float(step(throat,throat+14,g))
        if left and v[2]>zc:
            r=float(p.row(v[1])); x=p.cx["front"]+v[0]/p.s; L,R=np.array(left,float),np.array(right,float)
            if r>min(L[0,1],R[0,1])-4: w=max(w,float(step(1.0,5.0,max(x-np.interp(r,L[:,1],L[:,0]),np.interp(r,R[:,1],R[:,0])-x))))
        if w<1 and a<0.014: d[i]=np.array(nr)*((-0.0045-a)*(1-w)+max(depth-a,0)*w)
        elif a<depth: d[i]=np.array(nr)*(depth-a)
    k=c.key; n=k.max()+1; e=np.vstack([c.F[:,[0,1]],c.F[:,[1,2]],c.F[:,[2,0]]]); a,b=k[e[:,0]],k[e[:,1]]; D=np.zeros((n,3)); np.maximum.at(D,k,np.linalg.norm(d,axis=1)[:,None]*0); cnt=np.bincount(k,minlength=n)[:,None]; np.add.at(D,k,d); D/=np.maximum(cnt,1); base=np.linalg.norm(D,axis=1); X=D.copy()
    for _ in range(spread):
        S=np.zeros_like(X); m=np.zeros(n); np.add.at(S,a,X[b]); np.add.at(m,a,1); np.add.at(S,b,X[a]); np.add.at(m,b,1); S/=np.maximum(m,1)[:,None]; l=np.linalg.norm(S,axis=1); X=np.where((base>1e-6)[:,None]&(l<base)[:,None],D,S)
    c.P=c.P+X[k]
    if getattr(c,"twin",None):          # the turned-in edge of the cloth: none where there is only skin
        m,v=c.twin; q=len(v)//2; g=np.degrees(np.abs(np.arctan2(c.P[v[:q],0],c.P[v[:q],2]-zc))); hit=np.where((g<throat+10)&(c.P[v[:q],1]>low))[0]; c.P[m+q+hit]=c.P[v[hit]]
def on_head(p,pts,gap=0.002,pull=0.05):
    """strands of loose hair lie on the head: every place that is off it, or in it, is brought to its skin or hair"""
    T=bust(p); o=[]
    for q in pts:
        h,nr,_,d=T.find_nearest(Vector(q),pull)
        o.append(tuple(q) if h is None else tuple(np.array(h)+np.array(nr)*gap))
    return o
def beside(p,side,places,gap=0.003):
    """places on the side of the head: [(degrees from the nose, row, how far off it)] -> points; side 1 is their left"""
    T=bust(p); a,b=p.J["neck_01"],p.J["Head"]; o=[]
    for q in places:
        g,r=math.radians(q[0]),q[1]; y=float(p.y(r)); z=float(np.interp(y,[a[1],b[1],b[1]+0.10],[a[2],b[2],b[2]+0.012])); d=Vector((side*math.sin(g),0,math.cos(g))); c=Vector((0,y,z)); h=T.ray_cast(c+d*0.25,-d,0.25); r_=0.25-h[3] if h[0] is not None else 0.075; o.append(tuple(c+d*(r_+(q[2] if len(q)>2 else gap))))
    return o
def neckband(p,name,top,low,cols=34,arc=(34,326),off=(0.009,0.013),most=0.030,n=6,thick=0.006,region="collar",with_head=True,**k):
    """a kimono's collar: it stands round the neck and is open in front. top, low: the rows of its edges, (in front, behind);
    off: how far it stands off the skin at either edge; most: how much wider than its top it may get (over the shoulders)"""
    T=bust(p) if with_head else BVHTree.FromPolygons([Vector(x) for x in p.Q],p.b.F.tolist()); q=np.radians(np.linspace(arc[0],arc[1],cols+1)); P=np.zeros((n,cols+1,3)); a,b=p.J["neck_01"],p.J["Head"]
    for j,g in enumerate(q):
        w=(0.5+0.5*math.cos(g))**1.3; y0,y1=(p.y(e[0]*w+e[1]*(1-w)) for e in(top,low)); d=Vector((math.sin(g),0,math.cos(g))); r0=None
        for i in range(n):
            t=i/(n-1); y=y0+(y1-y0)*t; z=np.interp(y,[a[1],b[1]],[a[2],b[2]]); o=Vector((0,y,z)); h=T.ray_cast(o+d*0.16,-d,0.16); r=0.16-h[3] if h[0] is not None else (r0 or 0.06); r0=r if r0 is None else r0; r=min(r,r0+most*t)+(off[0]+(off[1]-off[0])*t)*(1-0.55*w); P[i,j]=[d.x*r,y,z+d.z*r]
    for i in range(n): r=np.linalg.norm(P[i,:,[0,2]],axis=0)
    P=ndimage.gaussian_filter1d(P,1.2,axis=1,mode="nearest"); return grid(p,name,roll(P,thick),region,k.pop("slot","body"),facing=None,**k)
def eri(p,name,coat,top,left,right,width=14,cloth=None,over=(),arc=(56,304),cols=32,off=0.007,wide=0.024,lift=0.005,out=0.005,slot="body",whole=False,**k):
    """a kimono's collar, all of one band: down the front from their left, up round the neck, and down on their right, the
    left lying over the right. top: the rows of its upper edge at the neck (in front, behind). left, right: [(column, row)]
    along its middle in the front photograph, from the top; width in pixels. cloth: strip() for the part round the neck"""
    T=bust(p); a,b=p.J["neck_01"],p.J["Head"]; zc=a[2]; m=coat.twin[0] if getattr(coat,"twin",None) else len(coat.P); F=coat.F[(coat.F<m).all(1)]; key=coat.key; N=normals(coat.P,coat.F,key); R_=9
    e=np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]); u,inv,n=np.unique(np.sort(key[e],1),axis=0,return_inverse=True,return_counts=True); v=np.unique(e[n[inv.ravel()]==1]); v=v[(coat.P[v,1]>a[1]-0.09)&(np.abs(coat.P[v,0])<0.16)]
    g=np.degrees(np.arctan2(coat.P[v,0],coat.P[v,2]-zc))%360; o=np.argsort(g); g=g[o]; gg=np.r_[g-360,g,g+360]; fine=np.arange(-90,450,2.0); at=lambda A: np.stack([ndimage.gaussian_filter1d(np.interp(fine,gg,np.tile(A[:,c],3)),2.5) for c in range(3)],1); RR,MM=at(coat.P[v][o]),at(N[v][o])
    gv=np.degrees(np.arctan2(coat.P[v,0],coat.P[v,2]-zc))%360; even=np.stack([np.interp(gv,fine,RR[:,c]) for c in range(3)],1); shift=(even-coat.P[v])*((gv>48)&(gv<312))[:,None]; coat.P[v]+=shift          # the coat's edge runs smoothly under it
    if getattr(coat,"twin",None): m_,tw=coat.twin; where={int(x):i for i,x in enumerate(v)}; hit=np.array([where.get(int(x),-1) for x in tw]); ok=hit>=0; coat.P[m_+np.where(ok)[0]]+=shift[hit[ok]]
    skin=BVHTree.FromPolygons([Vector(x) for x in coat.P],F.tolist()); cols_=[]
    for d in np.linspace(arc[0],arc[1],cols+1):
        r=np.radians(d); w=(0.5+0.5*math.cos(r))**1.3; dv=np.array([math.sin(r),0,math.cos(r)]); edge=np.array([np.interp(d,fine,RR[:,c]) for c in range(3)]); nr=np.array([np.interp(d,fine,MM[:,c]) for c in range(3)]); nr/=np.linalg.norm(nr)
        y=max(float(p.y(top[0]*w+top[1]*(1-w))),edge[1]+0.010); z=np.interp(y,[a[1],b[1]],[a[2],b[2]]); h=T.ray_cast(Vector((0,y,z))+Vector(dv)*0.16,-Vector(dv),0.16); rr=(0.16-h[3] if h[0] is not None else 0.06)+off; U=np.array([dv[0]*rr,y,z+dv[2]*rr])
        E=edge+nr*lift; t=dv*0.75+np.array([0,-0.66,0]); t-=nr*(t@nr); t/=np.linalg.norm(t); L=edge+t*wide; h=skin.find_nearest(Vector(L),0.05); L=(np.array(h[0])+np.array(h[1])*lift*0.8) if h[0] is not None else L+nr*lift; B1,B2=U+(E-U)*0.75,E+(L-E)*0.10
        cols_.append([(1-q)**3*U+3*(1-q)**2*q*B1+3*(1-q)*q**2*B2+q**3*L for q in np.linspace(0,1,R_)])
    ring_=np.array(cols_); smooth_=ndimage.gaussian_filter1d(ring_,2.4,axis=0,mode="nearest"); ring_=ring_+(smooth_-ring_)*np.linspace(0.15,1,R_)[None,:,None]; T2=tree(p,[coat.name,*over]) if over else skin; front=lambda x,y:T2.ray_cast(Vector(((x-p.cx["front"])*p.s,float(p.y(y)),0.8)),Vector((0,0,-1)),1.4)[0]
    def lap(line,sg,o_):
        L=np.array(line,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(L,axis=0),axis=1))]; n=max(int(d[-1]/7),2)+1; t=np.linspace(0,d[-1],n); x,y=np.interp(t,d,L[:,0]),np.interp(t,d,L[:,1]); x,y=ndimage.gaussian_filter1d(x,1.0,mode="nearest"),ndimage.gaussian_filter1d(y,1.0,mode="nearest"); dx,dy=np.gradient(x),np.gradient(y); l=np.hypot(dx,dy); nx,ny=-dy/l*sg,dx/l*sg; P=np.full((n,R_,3),np.nan); X=np.zeros((n,R_,2))
        for i in range(n):
            for j,q in enumerate(np.linspace(0.5,-0.5,R_)):
                px,py=x[i]+nx[i]*q*width,y[i]+ny[i]*q*width; h=front(px,py); X[i,j]=(px,py)
                if h is not None: P[i,j]=np.array(h)+[0,0,o_]
        for j in range(R_):
            for c in range(3): ok=np.isfinite(P[:,j,c]); P[:,j,c]=np.interp(np.arange(n),np.where(ok)[0],P[ok,j,c])
        return ndimage.gaussian_filter1d(P,1.0,axis=0,mode="nearest"),X
    (LP,LX),(RP,RX)=lap(left,1,out+0.004),lap(right,-1,out)
    def join(A,B,n=4): return np.array([(1-t)*A+t*B for t in np.linspace(0,1,n+2)[1:-1]])          # A, B: the two columns it runs between
    J1,J2=join(LP[0],ring_[0]),join(ring_[-1],RP[0]); P=np.concatenate([LP[::-1],J1,ring_,J2,RP]); n1,n2=len(LP),len(J1); ring0,ring1=n1+n2,n1+n2+len(ring_); f=np.arange(len(P)); own=step(n1-0.5,ring0-0.5,f)*step(ring1+n2+0.5,ring1+0.5,f)
    soft=ndimage.gaussian_filter1d(P,1.6,axis=0,mode="nearest"); near=np.exp(-(np.minimum(abs(f-(n1+n2/2)),abs(f-(ring1+n2/2)))/4.0)**2)[:,None,None]; P=P+(soft-P)*near
    for i in range(max(n1-3,0),len(P)-len(RP)+3):         # never under the coat or the neck
        for j in range(R_):
            for tr_,gap in((skin,0.0035),(T,0.0035)):
                h,nr,_,d=tr_.find_nearest(Vector(P[i,j]),0.03)
                if h is not None and (P[i,j]-np.array(h))@np.array(nr)<gap and d<0.02: P[i,j]=np.array(h)+np.array(nr)*gap
    along=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P[:,R_//2],axis=0),axis=1))]; along/=along[-1]; bound=own if not whole else np.ones(len(P))
    P=ndimage.gaussian_filter1d(P,0.7,axis=0,mode="nearest"); X=np.concatenate([LX[::-1],np.repeat(LX[:1],n2+len(ring_)//2,0),np.repeat(RX[:1],len(ring_)-len(ring_)//2+n2,0),RX])
    G=P.transpose(1,0,2); d_=G[-1]-G[-2]; d_/=np.maximum(np.linalg.norm(d_,axis=1,keepdims=True),1e-6); e_=G[0]-G[1]; e_/=np.maximum(np.linalg.norm(e_,axis=1,keepdims=True),1e-6)
    def under(A): q=[(skin.find_nearest(Vector(x),0.06),T.find_nearest(Vector(x),0.06)) for x in A]; return np.array([(-np.array((h if h[0] is not None and (t[0] is None or h[3]<t[3]) else t)[1]) if (h[0] is not None or t[0] is not None) else np.array([0,0,-1.0])) for h,t in q])
    G=np.concatenate([(G[0]+e_*0.001+under(G[0])*0.005)[None],G,(G[-1]+d_*0.001+under(G[-1])*0.005)[None]]); c=grid(p,name,G,None,slot,facing=(0,0,1) if False else None,**k); X=X.transpose(1,0,2); X=np.concatenate([X[:1],X,X[-1:]]); rows,cs=G.shape[:2]
    w=np.repeat(own[None],rows,0).ravel()[:,None]; c.W=carried(p,c.P,"trunk")*(1-w)+rigid(p,len(c.P),spine_03=0.7,neck_01=0.3)*w
    n_=np.cross(c.P[c.F[:,1]]-c.P[c.F[:,0]],c.P[c.F[:,2]]-c.P[c.F[:,0]]); mid=c.P[c.F].mean(1); c.F=c.F[:,::-1] if (n_*(mid-np.array([0,a[1]-0.10,zc-0.02]))).sum()<0 else c.F
    raw=p.img.astype(np.float32)/255
    def paint(P_,N_,uv):
        i=np.clip(uv[:,1]*(rows-1),0,rows-1); j=np.clip(uv[:,0]*(cs-1),0,cs-1); q=sample(raw,ndimage.map_coordinates(X[...,0],[i,j],order=1),ndimage.map_coordinates(X[...,1],[i,j],order=1)); w=np.interp(j,np.arange(cs),bound)[:,None]
        z=sample(cloth,(np.interp(j,np.arange(cs),along) if whole else np.clip((j-ring0)/max(ring1-ring0,1),0,1))*(cloth.shape[1]-1),uv[:,1]*(cloth.shape[0]-1)); return q*(1-w)+z*w
    c.paint=paint; return c
def strip(img,line,width,w,h):
    """a sewn band out of a photograph, laid out straight: line [(x, y)] along its middle; w x h: the size wanted. It is
    turned back on itself until it is long enough. 0..1"""
    L=np.array(line,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(L,axis=0),axis=1))]; n=int(d[-1]); t=np.arange(n)+0.5; x,y=np.interp(t,d,L[:,0]),np.interp(t,d,L[:,1]); dx,dy=np.gradient(x),np.gradient(y); l=np.hypot(dx,dy); nx,ny=-dy/l,dx/l; o=(np.linspace(0,1,h)-0.5)*width
    q=cv2.remap(img.astype(np.float32)/255,(x[None]+nx[None]*o[:,None]).astype(np.float32),(y[None]+ny[None]*o[:,None]).astype(np.float32),cv2.INTER_CUBIC); r=[q,q[:,::-1]]; return np.clip(np.concatenate([r[i%2] for i in range(w//n+1)],1)[:,:w],0,1)
def bare_throat(p,row,rect,soft=8):
    """the skin painted on a coat above this row in front is plain skin (the photograph has the chin's shadow there).
    rect: where their bare chest is. Goes to a coat's tone="""
    x0,y0,x1,y1=rect; c=np.median(p.img[y0:y1,x0:x1].reshape(-1,3),0)/255; z=p.J["neck_01"][2]
    def f(q,P,N): g=np.degrees(np.abs(np.arctan2(P[:,0],P[:,2]-z))); w=(step(row+soft,row,p.row(P[:,1]))*step(42,34,g))[:,None]; return q*(1-w)+c*w
    return f
def drape(p,G,front,back):
    """bends a ring so that it hangs lower in front: rows from top to lower edge there, and behind"""
    n,c=G.shape[:2]; a=np.linspace(-math.pi,math.pi,c); w=(0.5+0.5*np.cos(a))**1.3; t=np.linspace(0,1,n)[:,None]; G=G.copy(); G[...,1]=p.y((front[0]+(front[1]-front[0])*t)*w+(back[0]+(back[1]-back[0])*t)*(1-w)); return G
def roll(P,thick,lip=0.6,rows=3):
    """turns a sheet's lower edge under: the cloth has a thickness. P (rows, cols, 3) round a middle line"""
    c=P.mean(1,keepdims=True); e=P[-1:]; d=(e-c[-1:])*[1,0,1]; d/=np.maximum(np.linalg.norm(d,axis=2,keepdims=True),1e-6); add=[]
    for i in range(1,rows+1): a=math.pi*i/rows; add.append(e-d*thick*(1-math.cos(a))/2+np.array([0,-math.sin(a)*thick*lip,0]))
    return np.concatenate([P]+add)
def band(p,name,line,width,over,out=0.004,cols=2,slot="extra",W=None,mat="leather",thick=0.003,**k):
    """a strap laid over the pieces beneath. line: [(view, x, y), ...] along its middle in the photographs, in order"""
    T=tree(p,over); C=[]; X=[]; D=[]
    pts=[]
    for (v,x,y),(v2,x2,y2) in zip(line[:-1],line[1:]):
        if v!=v2: pts.append((v,x,y,None)); continue
        n=max(1,int(np.hypot(x2-x,y2-y)/7)); pts+=[(v,x+(x2-x)*i/n,y+(y2-y)*i/n,(x2-x,y2-y)) for i in range(n)]
    pts.append((*line[-1],None)); rows=[]
    for i,(v,x,y,d) in enumerate(pts):
        same=[q for q in(pts[max(i-1,0)],pts[min(i+1,len(pts)-1)]) if q[0]==v]; dx,dy=(same[-1][1]-same[0][1],same[-1][2]-same[0][2]) if len(same)==2 and same[0]!=same[1] else (d or (0,1)); l=math.hypot(dx,dy) or 1; nx,ny=-dy/l,dx/l
        if v=="back": nx,ny=-nx,-ny
        r=[]
        for j in range(cols+1):
            a=(j/cols-0.5)*width; px,py=x+nx*a,y+ny*a; Yv=p.y(py); 
            if v in("front","back"): sg=1 if v=="front" else -1; o=np.array([(px-p.cx[v])*p.s*sg,Yv,sg*0.8]); q=np.array([0,0,-sg])
            else: sg=1 if v=="left" else -1; o=np.array([sg*0.8,Yv,(p.cx[v]-px)*p.s*sg]); q=np.array([-sg,0,0])
            h=T.ray_cast(Vector(o),Vector(q),1.4); r.append((np.array(h[0]) if h[0] is not None else None,-q.astype(float),px,py,v))
        rows.append(r)
    P=np.full((len(rows),cols+1,3),np.nan); XY=np.zeros((len(rows),cols+1,2)); V=[]
    for i,r in enumerate(rows):
        for j,(h,q,px,py,v) in enumerate(r):
            if h is not None: P[i,j]=h+q*out
            XY[i,j]=(px,py)
        V.append(r[0][4])
    for j in range(cols+1):        # where a ray found nothing the strap carries straight on
        for c in range(3): ok=np.isfinite(P[:,j,c]); P[:,j,c]=np.interp(np.arange(len(P)),np.where(ok)[0],P[ok,j,c])
    P=ndimage.gaussian_filter1d(P,k.pop("ease",1.0),axis=0,mode="nearest"); c=grid(p,name,P,None,slot,W=W,mat=mat,facing=None,**k); c.XY=XY.reshape(-1,2); c.V=np.repeat(V,cols+1)
    o=np.repeat(np.array([r[0][1] for r in rows]),cols+1,0); n_=np.cross(c.P[c.F[:,1]]-c.P[c.F[:,0]],c.P[c.F[:,2]]-c.P[c.F[:,0]])      # its face is the side that whoever looks at the photograph sees
    if (n_*o[c.F].mean(1)).sum()<0: c.F=c.F[:,::-1]
    return c
def box(p,name,view,rect,at,yaw,size,slot="extra",bulge=0.18,tilt=0.0,W=None,n=(9,22),top=0.80,edge=0.10,**k):
    """a bag: its face painted from rect (x0, y0, x1, y1) in a photograph, its sides from a strip `edge` in from the
    face's left; at: its middle in metres; yaw: which way the face looks (0 forward, 90 her left); size (width, height, depth)"""
    w,h,d=size; R=body.rot((0,1,0),yaw)@body.rot((1,0,0),tilt); r,c=n; P=np.zeros((r+4,c+1,3)); XY=np.zeros((r+4,c+1,2)); x0,y0,x1,y1=rect; tt=np.linspace(0,1,r)
    v=np.r_[0.015,0.0,tt*0.94+0.03,1,0.985]; k_=np.r_[0.02,0.60,np.interp(tt,[0,0.10,0.30,0.80,0.93,1],[top,top+0.10,1,1,0.95,0.84]),0.62,0.02]; dk=np.r_[0.02,0.40,np.interp(tt,[0,0.12,0.45,0.85,1],[0.62,0.82,1,1,0.78]),0.42,0.02]
    for i in range(r+4):
        for j in range(c+1):
            a=2*math.pi*j/c-math.pi/2; e=0.55; ca,sa=math.cos(a),math.sin(a); X=np.sign(ca)*abs(ca)**e; Z=np.sign(sa)*abs(sa)**e       # a rounded oblong, face at a=90
            P[i,j]=np.array([X*w/2*k_[i],(0.5-v[i])*h,Z*d/2*dk[i]*(1+bulge*(1-X*X)*math.sin(math.pi*min(max(v[i],0.05),0.95)))])
            fx=0.5+0.5*X*k_[i]*0.96 if sa>0.25 else edge+0.05*(1+Z); XY[i,j]=(x0+(x1-x0)*np.clip(fx,0.02,0.98),y0+(y1-y0)*np.clip(v[i],0.015,0.985))
    P=P@R.T+np.asarray(at,float); return flat(p,name,P,XY,view,slot,closed=True,W=W,**k)
def hands(p,cut,rects,side=0,name="hands",slot="arms",room=1.7,warm=(0.90,0.82,0.79),want=None,**k):
    """the skin that shows below the sleeves: the body's own, in the colour the photographs give it.
    cut: field of the resting body, <= 0 where skin shows; rects: places in the photograph that are plain skin"""
    b=p.b; M=dict(P=p.Q.copy(),R=b.P.copy(),UV=b.UV.copy(),W=b.W.copy(),hw=np.asarray(b.hw,float),F=b.F); M["both"]=p.arm[1]+p.arm[-1]; M=clip(M,cut(M) if callable(cut) else np.maximum((cut-p.row(M["P"][:,1]))*0.01,0.6-M["both"])); c=Cloth(name,M["P"],M["F"],M["W"],M["UV"],None,None,slot,**k); c.key=weld(M["R"]); c.side=0; c.room=room; T=b.tex.astype(np.float32); T=T/255 if T.max()>2 else T
    S=T.shape[0]; px=lambda u: T[np.clip((u[:,1]*S).astype(int),0,S-1),np.clip((u[:,0]*S).astype(int),0,S-1)]; q=np.concatenate([p.img[y0:y1,x0:x1][p.cut[y0:y1,x0:x1]] for x0,y0,x1,y1 in rects]).astype(float); q=q[q.max(1)-q.min(1)>18] if want is None else q; want=np.median(q,0)/255*np.array(warm) if want is None else np.array(want); have=np.median(px(M["UV"]),0); p.tone=want/np.maximum(have,1e-3); p.skin=want/np.array(warm); c.base=T; c.gain=p.tone; p.parts.append(c); print(p.name,"skin",want.round(2),"gain",p.tone.round(2)); return c
def boot(p,name,region,side,top=0.118,shine=0.28,heel=(0.018,0.32),slot="feet",n=22,m=13,wide=1.0,**k):
    """the foot of a boot: a last with a sole and a heel, its outline from the side and front photographs"""
    b=p.b; v="left" if side>0 else "right"; t=np.array(p.m[region][v],float); sg=-1 if v=="left" else 1; cx=p.cx[v]; front=t[:,1] if v=="left" else t[:,2]; back=t[:,2] if v=="left" else t[:,1]; J=p.J["foot_l" if side>0 else "foot_r"]
    h=p.y(t[:,0]); low=h<0.17; front,back,h=front[low],back[low],h[low]; low=h<0.17; zf=(front-cx)*sg*p.s; zb=(back-cx)*sg*p.s; toe,hl=zf[low].max(),zb[low].min(); own=p.Q[(np.abs(p.Q[:,0]-J[0])<0.07)&(p.Q[:,1]<0.05)][:,2]; shift=(own.max()+own.min())/2-(toe+hl)/2; L=(toe-hl)*(0.93 if b.sex=="male" else 0.90)
    f=p.m[region].get("front"); w=np.interp(p.row(0.03),[q[0] for q in f],[q[2]-q[1] for q in f])*p.s/2*wide*0.94 if f else 0.047
    u=np.r_[0,0.015,0.05,np.linspace(0.10,0.90,n-6),0.955,0.985,1.0]; o=np.argsort(zf); prof=lambda z: np.interp(z,zf[o],h[o])*1.03            # height of the instep over each place along the foot
    P=np.zeros((len(u),m+1,3)); 
    for i,x in enumerate(u):
        z=hl+L*x; hw=w*np.interp(x,[0,0.02,0.10,0.28,0.45,0.68,0.84,0.93,0.98,1],[0.30,0.52,0.72,0.74,0.80,1.0,0.90,0.66,0.40,0.16]); up=min(max(prof(z),0.012),top) if x>0.34 else top; up=up*np.interp(x,[0,0.02,0.06,0.10,1],[0.55,0.80,0.95,1,1]); up=max(up,0.040*np.interp(x,[0.86,0.95,1],[1,0.86,0.5])); sole=0.0
        cxm=J[0]+0.006*side*np.interp(x,[0,0.5,0.8,1],[0,0,1,0.2])
        for j in range(m+1):        # over the top from sole edge to sole edge
            a=math.pi*j/m; e=0.62; X=-math.cos(a); Y=max(0.0,math.sin(a))**e; out=1.0+0.07*(j in(0,m)); P[i,j]=[cxm+np.sign(X)*abs(X)**0.72*hw*out,sole+Y*up,z+shift]
    e0,e1=P[:1].copy(),P[-1:].copy(); e0[...,1]=e1[...,1]=0; P=np.concatenate([e0,P,e1]); u=np.r_[u[0],u,u[-1]]; P=P[:, ::-1] if side<0 else P; W=np.zeros((P.shape[0]*P.shape[1],len(b.names))); s_="_l" if side>0 else "_r"; r=np.repeat(step(0.55,0.72,u),m+1); W[:,b.i["ball"+s_]]=r; W[:,b.i["foot"+s_]]=1-r; ok=W.sum(1)>0
    c=grid(p,name,P,region,slot,W=W,facing=(0,1,0),shine=shine,**k); c.side=side; c.shift=shift; c.armness=None; return c
def braid(p,name,line,turns,r0,r1,palette,W=None,slot="hair",n=46,sides=6,seed=3,tail=0.055,**k):
    """three strands plaited along a line [(x, y, z), ...] (metres), thinning from r0 to r1, tied off, a tuft below the tie.
    Painted with hair colours of its own: palette (dark to light, n x 3)"""
    L=np.array(line,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(L,axis=0),axis=1))]; t=np.linspace(0,1,n); from scipy.interpolate import PchipInterpolator as Pc
    C=np.stack([Pc(d/d[-1],L[:,i])(t) for i in range(3)],1); D=np.gradient(C,axis=0); D/=np.linalg.norm(D,axis=1,keepdims=True); up=np.array([0.0,0.15,1.0]); A=np.cross(D,up); A/=np.linalg.norm(A,axis=1,keepdims=True); B=np.cross(A,D); R=r0+(r1-r0)*t**1.3; R=R*(0.80+0.20*step(0.0,0.06,t)); out=[]
    for s in range(3):
        f=2*math.pi*(turns*t+s/3); c=C+A*(np.sin(f)*R*0.62)[:,None]+B*(np.sin(2*f)*R*0.36)[:,None]; T=np.gradient(c,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True); a=np.cross(T,B); a/=np.linalg.norm(a,axis=1,keepdims=True); b=np.cross(a,T); q=np.linspace(0,2*np.pi,sides+1); P=c[:,None]+a[:,None]*(np.cos(q)*0.60)[None,:,None]*R[:,None,None]+b[:,None]*(np.sin(q)*0.50)[None,:,None]*R[:,None,None]
        out.append(strand(p,"%s%d"%(name,s),P,palette,slot,W,seed+s,**k))
    e=C[-1]; v=D[-1]; q=np.linspace(0,2*np.pi,sides+2); m=8; u=np.linspace(0,1,m); w=r1*np.interp(u,[0,0.12,0.45,0.8,1],[0.62,0.95,1.15,0.72,0.06]); P=(e+v*0.0)[None,None]+(v[None]*u[:,None]*tail)[:,None]+(A[-1][None,None]*np.cos(q)[None,:,None]+B[-1][None,None]*np.sin(q)[None,:,None]*0.7)*w[:,None,None]; out.append(strand(p,name+"_tail",P,palette,slot,W,seed+7,**k)); return out
def strand(p,name,P,palette,slot,W,seed,**k):
    """a tube of hair: P (along, round, 3)"""
    c=grid(p,name,P,None,slot,W=W,facing=None,**k); r,s=P.shape[:2]; c.F=c.F if _outward(c.P,c.F,P) else c.F[:,::-1]; g=np.random.default_rng(seed); w,h=c.size; tex=np.zeros((r*6,96),np.float32)
    for f,a in((1.0,0.30),(0.45,0.34),(0.18,0.36)): tex+=a*cv2.resize(g.random((max(3,int(r*0.35*f)+2),max(4,int(96*f)))).astype(np.float32),(96,r*6),interpolation=cv2.INTER_CUBIC)
    tex=(tex-tex.mean())/tex.std(); round_=np.cos((np.linspace(0,2*np.pi,96)-np.pi/2))[None]; v=np.clip(0.50+tex*0.17+0.10*round_,0,1); pal=np.asarray(palette,float); c.own=np.stack([np.interp(v,np.linspace(0,1,len(pal)),pal[:,i]) for i in range(3)],2).astype(np.float32); return c
def _outward(X,F,P):
    n=np.cross(X[F[:,1]]-X[F[:,0]],X[F[:,2]]-X[F[:,0]]); m=X[F].mean(1); c=P[:,:-1].mean(1); o=m-c[cKDTree(c).query(m)[1]]; return (n*o).sum()>0
def hair_colours(p,rects,n=24,view_img=None,warm=0.10):
    """a person's hair from dark to light, out of places in the photograph"""
    im=p.img if view_img is None else view_img; q=np.concatenate([im[y0:y1,x0:x1].reshape(-1,3) for x0,y0,x1,y1 in rects]).astype(np.float32)/255; q=q[(q[:,0]-q[:,2]>warm)&(q.mean(1)<0.62)]; o=np.argsort(q.mean(1)); a=np.linspace(0.03,0.97,n); w=max(20,len(o)//40); return np.stack([q[o[max(0,int(i*len(o))-w):int(i*len(o))+w]].mean(0) for i in a])
def lay(p,x,y,out=0.0,over=None,from_=1):
    """depth of the clothes at (x metres, y metres), seen from in front (1) or behind (-1)"""
    h=tree(p,over).ray_cast(Vector((x,y,from_*0.8)),Vector((0,0,-from_)),1.6); return (h[0].z if h[0] is not None else 0.0)+from_*out
def lathe(p,name,view,prof,at,slot="extra",cols=18,W=None,axis=None,**k):
    """something turned: prof [(row, half width)] in a photograph, about column x; at: (x column, depth z)"""
    x,z=at; prof=np.array(prof,float); P=np.zeros((len(prof),cols+1,3)); XY=np.zeros((len(prof),cols+1,2)); sg=1 if view=="front" else -1
    for i,(y,r) in enumerate(prof):
        for j in range(cols+1):
            a=2*math.pi*j/cols; P[i,j]=[(x-p.cx[view])*p.s*sg+math.sin(a)*r*p.s,p.y(y),z+math.cos(a)*r*p.s]; XY[i,j]=(x+math.sin(a)*r*0.93*(1 if view=="front" else 1),y)
    return flat(p,name,P,XY,view,slot,closed=True,W=W,**k)
def rod(p,name,view,a,b,r0,r1,da,db,slot="extra",cols=8,W=None,flatten=1.0,n=5,**k):
    """a straight thing between two places in a photograph (columns, rows); radii in pixels; da, db: how far each end is
    toward whoever looks, metres (z for front and back, sideways for left and right); flatten: its thickness to its width"""
    a,b=np.array(a,float),np.array(b,float); P=np.zeros((n+2,cols+1,3)); XY=np.zeros((n+2,cols+1,2)); d=(b-a)/np.linalg.norm(b-a); q=np.array([-d[1],d[0]]); sg=1 if view in("front","right") else -1
    for i in range(n+2):
        t=np.clip((i-1)/(n-1),0,1); c=a+(b-a)*t; r=(r0+(r1-r0)*t)*(0.05 if i in(0,n+1) else 1); dep=da+(db-da)*t
        for j in range(cols+1):
            w=2*math.pi*j/cols; x,y=c+q*math.sin(w)*r; h=(x-p.cx[view])*p.s*sg; o=math.cos(w)*r*p.s*flatten; P[i,j]=[h,p.y(y),dep+o] if view in("front","back") else [dep+o,p.y(y),h]; XY[i,j]=c+q*math.sin(w)*r*0.86
    return flat(p,name,P,XY,view,slot,W=W,facing=None,**k)
def ball(p,name,view,c,r,dep,slot="extra",W=None,cols=10,rows=6,squash=1.0,**k):
    """a knob: middle (column, row), radius in pixels"""
    P=np.zeros((rows,cols+1,3)); XY=np.zeros((rows,cols+1,2)); sg=1 if view in("front","right") else -1
    for i in range(rows):
        f=math.pi*i/(rows-1)
        for j in range(cols+1):
            w=2*math.pi*j/cols; u,v,o=math.sin(f)*math.sin(w)*r,-math.cos(f)*r,math.sin(f)*math.cos(w)*r*p.s*squash; h=(c[0]+u-p.cx[view])*p.s*sg; y=p.y(c[1]+v); P[i,j]=[h,y,dep+o] if view in("front","back") else [dep+o,y,h]; XY[i,j]=(c[0]+u*0.8,c[1]+v*0.8)
    return flat(p,name,P,XY,view,slot,closed=True,W=W,**k)
def panels(p,left,right,zmin=-0.02):
    """for a coat or a vest that is open down the front: a field that cuts the opening. left, right: [(row, column)] of
    the two edges in the front photograph"""
    l,q=np.array(left,float),np.array(right,float)
    def f(M,p_):
        r=p.row(M["P"][:,1]); x=p.cx["front"]+M["P"][:,0]/p.s; a=np.interp(r,l[:,0],l[:,1]); b=np.interp(r,q[:,0],q[:,1]); return np.where(M["P"][:,2]>zmin,np.minimum(x-a,b-x),-9.0)
    return f
def hoop(p,name,view,c,r,thick,dep,slot="extra",W=None,cols=16,rows=6,**k):
    """a ring: middle (column, row) and radius in a photograph, its wire's half thickness in pixels"""
    P=np.zeros((rows+1,cols+1,3)); XY=np.zeros((rows+1,cols+1,2)); sg=1 if view in("front","right") else -1
    for i in range(rows+1):
        f=2*math.pi*i/rows
        for j in range(cols+1): w=2*math.pi*j/cols; R=r+math.cos(f)*thick; x,y=c[0]+math.sin(w)*R,c[1]-math.cos(w)*R; P[i,j]=[(x-p.cx[view])*p.s*sg,p.y(y),dep+math.sin(f)*thick*p.s]; XY[i,j]=(c[0]+math.sin(w)*r,c[1]-math.cos(w)*r)
    c_=flat(p,name,P,XY,view,slot,W=W,facing=(0,0,1),**k); return c_
def dome_(G,first=(0.10,0.55,0.86)):
    """closes a ring's top over: its first rows drawn in to the middle"""
    G=G.copy(); c=G.mean(1,keepdims=True)
    for i,k in enumerate(first): G[i]=c[i]+(G[i]-c[i])*[k,1,k]
    return G
def rigid(p,n,**w):
    W=np.zeros((n,len(p.b.names))); 
    for k,v in w.items(): W[:,p.b.i[k]]=v
    return W
def flat(p,name,P,XY,view,slot="extra",**k):
    """a sheet whose every point is told where in which photograph it is painted from"""
    c=grid(p,name,P,None,slot,**k); c.XY=np.asarray(XY,float).reshape(-1,2); c.V=np.repeat(view,len(c.P)); return c
def grid(p,name,P,region,slot="body",closed=False,W=None,**k):
    r,c=P.shape[:2]; ii=np.arange(r*c).reshape(r,c); a,b,d,e=ii[:-1,:-1].ravel(),ii[:-1,1:].ravel(),ii[1:,1:].ravel(),ii[1:,:-1].ravel(); F=np.concatenate([np.stack([a,d,b],1),np.stack([a,e,d],1)])
    w=np.linalg.norm(np.diff(P,axis=1),axis=2).sum(1).max(); h=np.linalg.norm(np.diff(P,axis=0),axis=2).sum(0).max(); u,v=np.meshgrid(np.linspace(0,1,c),np.linspace(0,1,r)); X=P.reshape(-1,3).copy()
    # outward: away from the piece's middle line
    n=np.cross(X[F[:,1]]-X[F[:,0]],X[F[:,2]]-X[F[:,0]]); m=X[F].mean(1); o=m-np.array([0,0,X[:,2].mean()]) if closed else k.pop("facing",None); 
    if o is None: o=m-X.mean(0)
    elif not closed: o=np.broadcast_to(np.asarray(o,float),m.shape)
    if (n*(o*[1,0,1] if closed else o)).sum()<0: F=F[:,::-1]
    if closed: X[ii[:,-1]]=X[ii[:,0]]
    p_=Cloth(name,X,F,W,np.stack([u.ravel(),v.ravel()],1),(w,h),region,slot,**k); p_.key=weld(X); p_.side=0; p.parts.append(p_); return p_

# ---------------------------------------------------------------- bones
def carried(p,P,kind=None,k=6):
    """bone weights at places in the photographs' pose: what the skin nearest moves with; skirts swing with the thighs"""
    b=p.b; T,ix=p.near,None
    if kind=="trunk":           # a hand hanging by the hip has no say
        if not hasattr(p,"body_only"): ix=np.where(p.arm[1]+p.arm[-1]<0.35)[0]; p.body_only=(cKDTree(p.Q[ix]),ix)
        T,ix=p.body_only
    d,i=T.query(P,k=k); i=i if ix is None else ix[i]; w=1/(d+0.004); w/=w.sum(1,keepdims=True); W=np.einsum('nk,nkb->nb',w,b.W[i])
    if kind=="trunk":
        ban=[j for j,n in enumerate(b.names) if any(q in n for q in("upperarm","lowerarm","hand","index","middle","ring","pinky","thumb","clavicle"))]; W[:,ban]=0; s=W.sum(1,keepdims=True); W=np.where(s>1e-3,W/np.maximum(s,1e-3),np.eye(len(b.names))[b.i["spine_02"]])
    if kind=="skirt":
        z0,z1=p.J["pelvis"][1]+0.05,p.J["calf_l"][1]; t=np.clip((z0-P[:,1])/(z0-z1),0,1); leg=0.82*step(0.05,0.75,t); side=step(-0.075,0.075,P[:,0]); W=np.zeros((len(P),len(b.names))); W[:,b.i["pelvis"]]=1-leg; W[:,b.i["thigh_l"]]=leg*side; W[:,b.i["thigh_r"]]=leg*(1-side)
    return W
def stand(p,P,W):
    """from the photographs' pose back to the game's rest pose"""
    R,T=p.fr; A=np.einsum('nb,bkj->nkj',W,R); t=W@T; return np.linalg.solve(A,(P-t)[...,None])[...,0], A
