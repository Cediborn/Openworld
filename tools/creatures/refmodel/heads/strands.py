"""Hair in strands: some hundreds of thin strips that lie over a head's painted hair, along the way it is combed, with a fine
edge where it grows out of the skin and a few that have come loose. The strips are see-through between the strands; the painted
hair under them is what fills the gaps, so they need no sorting. One sheet of strands (strands.png) serves every head.

Run:  python strands.py sheet            draws game/assets/character/heads/strands.png
      python strands.py <id>             shows them on a head (/tmp/a.jpg)
Author: Claude (NAMAROTH)."""
import sys, paths, math
import numpy as np, cv2
from PIL import Image
from scipy.spatial import cKDTree
from scipy import ndimage
import fithead as fh, hairshell as hs, r3d
W,H=1024,512; CELL=100; LONG=400          # ten cells of strands side by side, root at the top; lashes along the foot
CELLS=dict(full=(0,1,2,3,4),thin=(5,6),edge=(7,8),loose=(9,)); LASH_UP=(4,412,504,64); LASH_LOW=(516,412,504,40); BROW=(516,460,500,48)
def step(a,b,x):
    t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)
# ------------------------------------------------------------------ the sheet
def draw(img,pts,w0,w1,light,Z):
    """one hair as a tapering line; img: (h, w, 2) premultiplied light and cover, Z times as large"""
    n=len(pts); a=np.zeros(img.shape[:2],np.uint8)
    for i in range(n-1):
        t=i/(n-1); w=(w0*(1-t)+w1*t)*min(1.0,0.35+t*7); q=(pts[i]*Z*16).astype(int); r=(pts[i+1]*Z*16).astype(int); k=max(1,int(round(w*Z))); cv2.line(a,tuple(q),tuple(r),int(255*min(1.0,w*Z/k)),k,cv2.LINE_AA,4)
    c=a.astype(np.float32)/255; img[...,0]=img[...,0]*(1-c)+light*c; img[...,1]=img[...,1]*(1-c)+c
def sheet():
    Z=3; rng=np.random.default_rng(11); out=np.zeros((H,W,2),np.float32); out[...,0]=0.55
    def cell(x0,y0,w,h,hairs):
        a=np.zeros((h*Z,w*Z,2),np.float32); a[...,0]=0.55
        for pts,w0,w1,l in hairs: draw(a,pts,w0,w1,l,Z)
        k=a[...,1]; s=cv2.resize(np.dstack([a[...,0]*k,k]),(w,h),interpolation=cv2.INTER_AREA); c=s[...,1]; l=np.where(c>0.004,s[...,0]/np.maximum(c,0.004),0.55); out[y0:y0+h,x0:x0+w]=np.dstack([l,c])
    for i in range(10):
        kind=next(k for k,v in CELLS.items() if i in v); n={"full":150,"thin":62,"edge":46,"loose":7}[kind]; hairs=[]; T=np.linspace(0,1,26); sway=rng.normal(0,1,3); clumps=rng.uniform(0.16,0.84,7)
        for k in range(n):
            u=np.clip(rng.normal(0.5,0.19),0.06,0.94) if kind!="loose" else rng.uniform(0.15,0.85); c=clumps[np.argmin(np.abs(clumps-u))]; end=u+(c-u)*rng.uniform(0.25,0.8)+rng.normal(0,0.02); t0=min(abs(rng.normal(0.0,0.17)),0.5) if kind in("full","thin") else rng.uniform(0,0.16); t1=min(0.99,1-abs(rng.normal(0,0.16))-0.02) if kind!="edge" else rng.uniform(0.45,0.98)
            bow=rng.normal(0,0.012 if kind!="loose" else 0.05); wav=rng.normal(0,0.006 if kind!="loose" else 0.02); ph=rng.uniform(0,6.3); t=t0+(t1-t0)*T; x=u+(end-u)*t**1.4+bow*np.sin(np.pi*t)+wav*np.sin(t*7+ph)+0.018*sway[0]*np.sin(t*2.6+sway[1]); w=rng.uniform(0.75,1.5)*(1.0 if kind in("full","thin") else 0.72)
            hairs.append((np.stack([np.clip(x,0.015,0.985)*CELL,t*(LONG-6)+3],1),w,w*0.35,float(np.clip(rng.normal(0.56,0.14),0.22,0.95))))
        cell(i*CELL+2,4,CELL,LONG,hairs)
        # no strip has a side or an end that can be seen, however far off (where its hairs melt into one grey)
        uu,vv=(np.arange(CELL)+0.5)/CELL,(np.arange(LONG)+0.5)/LONG; edge=0.30 if kind!="loose" else 0.12; out[4:4+LONG,i*CELL+2:i*CELL+2+CELL,1]*=np.minimum(step(0.03,edge,uu)*step(0.97,1-edge,uu),1)[None]*(step(0.0,0.26 if kind!="edge" else 0.34,vv)*step(1.0,0.62,vv))[:,None]*(1.0 if kind!="loose" else 0.8)
    # the lashes: in little bunches, long and curved to the outside; x along the lid, root at the bottom of the strip
    for (x0,y0,w,h),n,up in ((LASH_UP,96,True),(LASH_LOW,46,False)):
        hairs=[]
        for k in range(n):
            u=(k+rng.uniform(-0.3,0.3))/n; b=(round(u*n/4)*4+0.5)/n; ln=(0.70+0.30*rng.random())*(0.75+0.25*math.sin(math.pi*min(u*1.15,1))); T=np.linspace(0,1,9); lean=(0.02+0.030*u)*(1.0 if up else 0.7); x=u+(b-u)*0.65*T**1.5+lean*T**1.7; hairs.append((np.stack([np.clip(x,0.002,0.998)*w,h-1-T*ln*(h-3)],1),1.9 if up else 1.3,0.45,0.5))
        cell(x0,y0,w,h,hairs)
    hairs=[]
    for k in range(230): u=rng.uniform(0.01,0.93); v=rng.uniform(0.15,1.0); T=np.linspace(0,1,7); x=u+0.055*T; y=v-0.42*T*rng.uniform(0.6,1.1)+0.10*T*T; hairs.append((np.stack([np.clip(x,0,1)*BROW[2],np.clip(y,0.02,0.98)*BROW[3]],1),1.25,0.45,float(np.clip(rng.normal(0.5,0.12),0.2,0.9))))
    cell(*BROW,hairs)
    rgba=np.dstack([out[...,0]]*3+[out[...,1]]); path=paths.GAME+'assets/character/heads/strands.png'; Image.fromarray((np.clip(rgba,0,1)*255).astype(np.uint8)).save(path); return rgba
# ------------------------------------------------------------------ on a head
# hair that is parted in the middle and goes down to the sides first
PARTED={"elara","maelis_caldor","isolde"}
# short hair that is combed back off the forehead
BACK={"aldric","odran_valcourt","noble","brannoc"}
# too short, or covered: only what is painted
NONE={"soneri","varo","haldor","villager_woman","asare","osei","boadu"}
def flow(n,r,P,N):
    """which way the hair runs at places on it"""
    pole=hs.POLE[n]; C=r["C"]; ax=np.array(pole[1])-C if pole[0]=="to" else np.array([0,np.sin(np.radians(pole[1])),-np.cos(np.radians(pole[1]))]); ax=ax/np.linalg.norm(ax); e=P-C; e/=np.linalg.norm(e,axis=1,keepdims=True); d=ax-(e@ax)[:,None]*e
    if pole[0]!="to":
        d=-d
        if n in BACK: v=np.stack([0.25*np.sign(P[:,0])*np.clip(np.abs(P[:,0])/0.03,0,1),np.full(len(P),0.30),np.full(len(P),-1.0)],1); q=v-(N*v).sum(1)[:,None]*N; q/=np.maximum(np.linalg.norm(q,axis=1,keepdims=True),1e-6); l=d/np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-6); w=step(0.000,0.055,P[:,2]-C[2])[:,None]; d=l*(1-w)+q*w
    elif pole[1][1]<C[1]+0.03:      # tied low: from the forehead it still goes up and back over the head first, not down the face
        x=np.clip(P[:,0]/0.012,-1,1); v=np.stack([1.15*x,np.full(len(P),-0.12),np.full(len(P),-0.62)],1) if n in PARTED else np.tile([0,0.40,-1.0],(len(P),1)); q=v-(N*v).sum(1)[:,None]*N; q/=np.maximum(np.linalg.norm(q,axis=1,keepdims=True),1e-6); l=d/np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-6); w=step(-0.035,0.025,P[:,2]-C[2])[:,None]; d=l*(1-w)+q*w
    d-=(d*N).sum(1)[:,None]*N; return d/np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-6)
def grow(n,r,weights,seed=7,thick=1.0):
    """r: bake2.bake's result. weights: for each of the head's own points its bones. Returns points, normals, texture places,
    triangles, colours (as light; alpha 1 on a strand that lies on the head, 0 on one that stands off) and bones"""
    from mathutils import Vector; from mathutils.bvhtree import BVHTree
    rng=np.random.default_rng(seed); P,F,h,uv=r["Pd"],r["F"],r["h"],r["uv"]; key=r["key"]; N=r["smoothN"](P,F,key); short=hs.POLE[n][0]=="from"; tree=BVHTree.FromPolygons([Vector(x) for x in P],F.tolist())
    img=r["img"].astype(np.float32); S=img.shape[0]; hm=(r["hm"]>0.9).astype(np.float32); med=np.median(img[hm>0.5].mean(1)); hm=cv2.erode(hm,np.ones((5,5)))*(img.mean(2)<med*2.6); w_=lambda q: cv2.GaussianBlur(img*hm[...,None],(0,0),q)/np.maximum(cv2.GaussianBlur(hm,(0,0),q),1e-3)[...,None]; img=np.where(cv2.GaussianBlur(hm,(0,0),5)[...,None]>0.25,w_(5),w_(22)); lin=np.where(img<=0.04045,img/12.92,((img+0.055)/1.055)**2.4); near=cKDTree(P); base_w=cKDTree(r["w"]["H"]["P"]).query(r["base"])[1]
    A=P[F]; area=np.linalg.norm(np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]),axis=1)/2; hf=h[F].mean(1); hair=area*(hf>=0.5)
    # (a lock that the photograph has by itself on a forehead stays painted: strands on it would be a smudge)
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    _,kk=np.unique(np.round(P*1e5).astype(int),axis=0,return_inverse=True); kk=kk.ravel(); on=np.where(hf>=0.5)[0]; K_=kk[F[on]]; nk=kk.max()+1
    _,lab=connected_components(coo_matrix((np.ones(len(on)*2),(np.r_[K_[:,0],K_[:,1]],np.r_[K_[:,1],K_[:,2]])),shape=(nk,nk)),directed=False)
    part=lab[K_[:,0]]; size=np.bincount(part,weights=area[on]); small=size[part]<0.06*size.sum(); front=A[on].mean(1)[:,2]>r["C"][2]+0.030; alone=np.zeros(len(F),bool); alone[on[small&front]]=True; hair=hair*~alone; lone=np.zeros(nk,bool); lone[K_[small&front].ravel()]=True
    def at(p):
        q,nr,i,_=tree.find_nearest(Vector(p)); q=np.array(q); t=F[i]; a,b,c=P[t]; v0,v1,v2=b-a,c-a,q-a; d00,d01,d11,d20,d21=v0@v0,v0@v1,v1@v1,v2@v0,v2@v1; den=max(d00*d11-d01*d01,1e-14); y=(d11*d20-d01*d21)/den; z=(d00*d21-d01*d20)/den; w=np.array([1-y-z,y,z]); m=w@N[t]; m/=max(np.linalg.norm(m),1e-6); return q,m,float(w@h[t]),w@uv[t],t
    def spots(p,count,gap):
        idx=rng.choice(len(F),size=count*7,p=p/p.sum()); a=np.sqrt(rng.random(len(idx))); b=rng.random(len(idx)); q=(1-a)[:,None]*A[idx,0]+(a*(1-b))[:,None]*A[idx,1]+(a*b)[:,None]*A[idx,2]; keep=[]; grid={}
        for k,x in enumerate(q):
            c=tuple((x/gap).astype(int)); 
            if any(np.sum((q[j]-x)**2)<gap*gap for dx in(-1,0,1) for dy in(-1,0,1) for dz in(-1,0,1) for j in grid.get((c[0]+dx,c[1]+dy,c[2]+dz),())): continue
            grid.setdefault(c,[]).append(k); keep.append(k)
            if len(keep)>=count: break
        return q[keep]
    V,Nn,U,T_,Col,Wb=[],[],[],[],[],[]; m=0; C0=r["C"]; tied=None
    if not short: tied=np.array(hs.POLE[n][1])-C0; tied=tied/np.linalg.norm(tied)
    def strip(p0,length,width,cell,rise,segs=3,lies=1.0,back=0.0,out=0.0,shade=1.0,fade=0.0):
        """out: how far it may run on past the end of the hair"""
        nonlocal m
        q,nr,hh,tuv,t=at(p0); d=flow(n,r,q[None],nr[None])[0]; 
        if back: q,nr,hh,tuv,t=at(q-d*back); d=flow(n,r,q[None],nr[None])[0]
        turn=rng.normal(0,0.10); side=np.cross(nr,d); d=d*math.cos(turn)+side*math.sin(turn); pts=[(q,nr,d,tuv)]; ds=length/segs; over=0.0; first=hh>=0.4 or short        # (short hair never sets out over bare skin)
        for k in range(segs):
            q2,n2,h2,uv2,t2=at(pts[-1][0]+pts[-1][2]*ds+pts[-1][1]*0.001); 
            if h2>=0.4: first=True
            if tied is not None and float((q2-C0)@tied)/max(np.linalg.norm(q2-C0),1e-6)>0.965: break      # (gathered: what comes next is the knot)
            if first and h2<0.35:
                over+=ds
                if over>out or q2[2]>C0[2]+0.040: break      # (none of it lies across a forehead)
            f=flow(n,r,q2[None],n2[None])[0]; d2=f*0.55+pts[-1][2]*0.45; d2-=n2*(d2@n2); l=np.linalg.norm(d2); d2=d2/l if l>1e-6 else pts[-1][2]; pts.append((q2,n2,d2,uv2 if h2>=0.4 else pts[-1][3]))
        if len(pts)<3: return False
        K=len(pts); jit=rng.uniform(0.88,1.12)*shade; cols=[]; flip=rng.random()<0.5; x0=cell*CELL+3.5; x1=x0+CELL-3
        for k,(q,nr,d,tu) in enumerate(pts):
            t=k/(K-1); s=np.cross(nr,d); s/=max(np.linalg.norm(s),1e-6); up=rise(t); o=q+nr*up; hw=width/2*(0.80+0.35*math.sin(math.pi*min(t*1.1,1))); c=lin[int(np.clip(tu[1]*S,0,S-1)),int(np.clip(tu[0]*S,0,S-1))]; cols.append(c)
            wt=weights[base_w[near.query(q)[1]]]
            for j,sg in enumerate((-1,1)): V.append(o+s*sg*hw-nr*0.0006*abs(sg)); Nn.append(nr); U.append((((x0 if (sg<0)!=flip else x1))/W,(5+t*(LONG-3))/H)); Wb.append(wt)
        # the skin's colour is not the hair's: a strand that starts on the forehead takes the colour of where it goes
        cols=np.array(cols); lum=cols.mean(1); ref=cols[max(1,K//2):].mean(0) if back else cols.mean(0); cols=cols*0.86+ref*0.14 if not back else np.repeat(ref[None],K,0)
        for c in cols:
            for _ in range(2): Col.append((*np.clip(c*jit,0,1),lies))
        for k in range(K-1): a_=m+2*k; T_.append((a_,a_+1,a_+3)); T_.append((a_,a_+3,a_+2))
        m+=2*K; return True
    total=hair.sum(); cnt=int(total*1e4*0.78*thick); L0=0.040 if short else 0.060
    laid=0
    for p in spots(hair,cnt,0.0094/math.sqrt(thick)): top=rng.uniform(0.0008,0.0030); laid+=strip(p,L0*rng.uniform(0.75,1.3),rng.uniform(0.018,0.027),int(rng.choice(CELLS["full"])),lambda t,top=top: -0.0002+top*math.sin(math.pi*min(t*0.95+0.04,1))+0.0006*t,out=0.012 if short else 0.004)
    for p in spots(hair,cnt//2,0.0145/math.sqrt(thick)): top=rng.uniform(0.0025,0.0052); laid+=strip(p,L0*rng.uniform(0.8,1.4),rng.uniform(0.016,0.026),int(rng.choice(CELLS["thin"])),lambda t,top=top: 0.0004+top*math.sin(math.pi*min(t,1)),out=0.014 if short else 0.005)
    # where it grows out of the skin
    rim=area*((h[F].max(1)>=0.5)&(h[F].min(1)<0.5)&~lone[kk[F]].any(1)); ed=0
    for p in spots(rim,int(150*thick),0.0042):
        if short and n not in BACK and p[2]>C0[2]+0.055 and abs(p[0])<0.045: continue      # (one tuft by itself on a forehead is a smudge)
        ed+=strip(p,rng.uniform(0.020,0.036),rng.uniform(0.011,0.017),int(rng.choice(CELLS["edge"])),lambda t: 0.0003+0.0016*t,segs=3,back=0.0 if short else rng.uniform(0.001,0.006),out=0.010 if short else 0.0)
    # some that have come loose
    lo=0
    for p in spots(hair,int(34*thick),0.018): top=rng.uniform(0.004,0.010); lo+=strip(p,rng.uniform(0.05,0.085),rng.uniform(0.009,0.015),CELLS["loose"][0],lambda t,top=top: 0.0005+top*math.sin(math.pi*min(t*0.8,1)),segs=5,lies=0.0,out=0.02)
    print(n,"strands: %d laid, %d at the edge, %d loose, %d triangles; hair %.0f cm2"%(laid,ed,lo,len(T_),total*1e4)); return np.array(V),np.array(Nn),np.array(U),np.array(T_),np.array(Col),Wb
if __name__=="__main__":
    if sys.argv[1]=="sheet": a=sheet(); b=np.full(a.shape[:2]+(3,),0.25); c=np.array([0.55,0.36,0.22]); Image.fromarray(((b*(1-a[...,3:])+c*a[...,:3]*1.6*a[...,3:]).clip(0,1)*255).astype(np.uint8)).save('/tmp/a.jpg',quality=90); print("mean cover",a[4:404,:1000,3].mean().round(3)); sys.exit()
