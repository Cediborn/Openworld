"""What makes a head live: lids that close over the eye, a jaw that opens and lips that move, brows (blend shapes, worked out on
the fitted head); lashes and teeth; and a skin split finely enough that its outline is round."""
import sys, paths
import numpy as np, r3d
from collections import defaultdict
from scipy.spatial import cKDTree
import fithead as fh
SHAPES=("blink","open","wide","round","smile","brow","frown")
UP={-1:[33,246,161,160,159,158,157,173,133],1:[263,466,388,387,386,385,384,398,362]}
OUTER_UP=[61,185,40,39,37,0,267,269,270,409,291]; OUTER_LOW=[61,146,91,181,84,17,314,405,321,375,291]
INNER_UP=[78,191,80,81,82,13,312,311,310,415,308]; INNER_LOW=[78,95,88,178,87,14,317,402,318,324,308]
BROW={-1:[70,63,105,66,107,46,53,52,65,55],1:[300,293,334,296,336,276,283,282,295,285]}
def step(a,b,x):
    t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)
def weld(P): return np.unique(np.asarray(P).round(5),axis=0,return_inverse=True)[1].ravel()
class Net:
    """the head as one skin: places instead of the sheet's seams"""
    def __init__(self,P,F):
        self.key=weld(P); n=self.key.max()+1; self.first=np.zeros(n,int); self.first[self.key]=np.arange(len(P)); self.T=self.key[F]; self.nb=defaultdict(set)
        for a,b,c in self.T: self.nb[a]|={b,c}; self.nb[b]|={a,c}; self.nb[c]|={a,b}
def eye_rings(H,net):
    """for each eye: the rings of places round it, from the back of its socket out: 1 is the edge of the lids"""
    K=H["P"][net.first]; e=H["eyes"]; out={}
    for sd in (-1,1):
        E=e[e[:,0]*sd>0]; c=(E.min(0)+E.max(0))/2; near=np.where(np.linalg.norm(K-c,axis=1)<0.022)[0]; hub=max(near,key=lambda i:len(net.nb[i])); prev=set(net.nb[hub]); seen={hub}|prev; rings=[prev]
        for _ in range(5):
            nx=set().union(*[net.nb[i] for i in prev])-seen; seen|=nx; rings.append(nx); prev=nx
        out[sd]=(hub,[sorted(r) for r in rings])
    return out
def mouth_parts(H,net):
    """1 on what hangs from the lower jaw, 0 on what doesn't; and how deep inside the mouth a place is (0..1)"""
    K=H["P"][net.first]; Nk=r3d.normals(K,net.T); X=H["X"]; ym=(X[13,1]+X[14,1])/2; lip=max(X[13,2],X[14,2]); box=(np.abs(K[:,0])<0.030)&(np.abs(K[:,1]-ym)<0.012)
    deep=box&(K[:,2]<lip-0.016)&(K[:,2]>lip-0.034); deep_low=np.where(deep)[0]; mid=np.median(K[deep_low,1]) if len(deep_low) else ym
    # from the chin up, over the lower lip and into the mouth as far as its back
    chin=int(np.argmin(np.linalg.norm(K-X[152],axis=1))); up=int(np.argmin(np.linalg.norm(K-X[2],axis=1))); dist={}
    def flood(v0,stop):
        seen={v0}; q=[v0]
        while q:
            v=q.pop()
            for j in net.nb[v]:
                if j in seen or j in stop or abs(K[j,0])>0.0195: continue
                seen.add(j); q.append(j)
        return seen
    back={int(i) for i in deep_low}; lowb={i for i in back if K[i,1]<=mid}; upb=back-lowb
    low=flood(chin,back|{int(i) for i in np.where(K[:,1]>ym+0.012)[0]})|lowb; upper=flood(up,back|{int(i) for i in np.where(K[:,1]<ym-0.012)[0]})|upb; both=low&upper; part=np.full(len(K),-1.0)
    for i in low-both: part[i]=1.0
    for i in upper-both: part[i]=0.0
    inside=np.zeros(len(K)); inside[list(back)]=1.0
    q=np.array(INNER_UP+INNER_LOW); o=np.argsort(np.abs(X[q,0])); lipz=lambda x: np.interp(abs(x),np.abs(X[q[o],0]),X[q[o],2])
    for i in set().union(*[net.nb[j] for j in back])-back if back else (): inside[i]=0.75 if K[i,2]<lipz(K[i,0])-0.0025 and abs(K[i,0])<np.abs(X[[78,308],0]).mean()*0.96 and Nk[i,2]<0.35 else 0.25
    return part,inside
def shapes(w):
    """displacements of the fitted head's own points (w: fithead.warp), by name"""
    H,Q,T=w["H"],w["Q"],w["T"]; F=H["F"]; net=Net(H["P"],F); K=Q[net.first].copy(); N=r3d.normals(K,net.T); out={}; ey=w["ey"]
    # --- the lids: turned about the middle of the eye, so that they stay on it
    D=np.zeros_like(K); rings=eye_rings(H,net); w["lids"]={}; e=H["eyes"]
    for sd in (-1,1):
        E=e[e[:,0]*sd>0]+w["eyemove"][sd]; c=(E.min(0)+E.max(0))/2; r=(E.max(0)-E.min(0)).max()/2; hub,R=rings[sd]; edge=np.array(R[1]); q=K[edge]; inn,outc=edge[np.argmin(q[:,0]*sd)],edge[np.argmax(q[:,0]*sd)]; xi,xo=K[inn,0],K[outc,0]; line=lambda x: np.interp((x-xi)/(xo-xi),[0,1],[K[inn,1],K[outc,1]])
        u=(q[:,0]-xi)/(xo-xi); th=np.arctan2(q[:,1]-c[1],q[:,2]-c[2]); up=q[:,1]>line(q[:,0]); 
        def curve(m):
            uu=np.r_[0,u[m],1]; tt=np.r_[np.arctan2(K[inn,1]-c[1],K[inn,2]-c[2]),th[m],np.arctan2(K[outc,1]-c[1],K[outc,2]-c[2])]; o=np.argsort(uu); return uu[o],tt[o]
        inner=(edge!=inn)&(edge!=outc); cu,cl=curve(up&inner),curve(~up&inner); w["lids"][sd]=dict(c=c,r=r,xi=xi,xo=xo,up=cu,low=cl,edge=edge,over=edge[up|(edge==inn)|(edge==outc)])
        d=K-c; rho=np.hypot(d[:,1],d[:,2]); a=np.arctan2(d[:,1],d[:,2]); U=(K[:,0]-xi)/(xo-xi); uc=np.clip(U,0,1); tU,tL=np.interp(uc,*cu),np.interp(uc,*cl); gap=np.maximum(tU-tL,0); near=(np.linalg.norm(d,axis=1)<0.034)&(d[:,2]>-0.004); near[hub]=False
        side=step(0.009,0.0,np.maximum(-U,U-1)*abs(xo-xi)); mid=(tU+tL)/2; wu=np.where(a>=mid,1-step(0.04,0.40,a-tU),0)*side*near; wl=np.where(a<mid,1-step(0.03,0.40,tL-a),0)*side*near
        b=a-wu*gap*0.93+wl*gap*0.06; rn=np.maximum(np.hypot(rho,d[:,0]),r+0.0011*np.clip(wu*3,0,1)*(wu>0.02)); rh=np.where(wu>0.02,np.sqrt(np.maximum(rn**2-d[:,0]**2,1e-8)),rho); m=(wu>1e-4)|(wl>1e-4); D[m]+=np.stack([np.zeros(len(K)),rh*np.sin(b)-d[:,1],rh*np.cos(b)-d[:,2]],1)[m]
    out["blink"]=D
    # --- the jaw: about the hinge in front of the ears
    part,inside=mouth_parts(H,net); w["inside"]=inside[net.key]; hinge=np.array([0,(T[234,1]+T[454,1])/2-0.004,(w["ear"][3][1])-0.004]); cor=T[[78,308]]; yc=cor[:,1].mean(); W=np.abs(cor[:,0]).mean(); chin=T[152]
    x=np.abs(K[:,0]); wide_=0.002+0.75*np.maximum(x-W*0.92,0); yb=np.interp(x,[0,W,W+0.05],[yc,yc,yc+0.008]); j=step(1,-1,(K[:,1]-yb)/wide_); j=np.where(part>=0,part,j); j=np.where((part>=0)&(x>W*0.80),part+(step(1,-1,(K[:,1]-yb)/wide_)-part)*step(W*0.80,W*1.02,x),j)
    j*=step(hinge[2]-0.012,hinge[2]+0.030,K[:,2])*step(chin[1]-0.058,chin[1]-0.006,K[:,1]+0.45*np.maximum(K[:,2]-chin[2]+0.03,0)*0)*step(0.0,0.02,hinge[1]-K[:,1]+0.004)
    under=(K[:,1]<chin[1]+0.012)&(N[:,1]<-0.2); j=np.where(under,j*step(hinge[2]+0.002,hinge[2]+0.045,K[:,2]),j)
    ang=np.radians(8.5)*j; dy,dz=K[:,1]-hinge[1],K[:,2]-hinge[2]; J=np.stack([np.zeros(len(K)),dy*np.cos(ang)-dz*np.sin(ang)-dy,dz*np.cos(ang)+dy*np.sin(ang)-dz],1); w["jaw"]=(hinge,j)
    # --- what the lips and brows do: said at the points of the face, spread over the skin between them; the lips' two halves apart
    face=((K[:,2]>hinge[2]+0.010)&(K[:,1]>chin[1]-0.03)&(K[:,1]<ey+0.10))
    def spread(moves,fade_low=True):
        d=np.zeros((468,3)); 
        for i,v in moves.items(): d[i]=np.array(v)*1e-3
        o=np.zeros_like(K); lowset=set(OUTER_LOW[1:-1]+INNER_LOW[1:-1]+[17,18,200,199,175,152,83,313,182,406,194,418,201,421,208,428,171,396,148,377,176,400,32,262,204,424,211,431,212,432,106,335,43,273,202,422,16,15,85,315,86,316,87,317,84,314,180,404,179,403,178,402,89,319,88,318,90,320,95,324,77,307,96,325,146,375,91,321,181,405])
        up_=[i for i in range(468) if i not in lowset]; lo_=[i for i in range(468) if i not in set(OUTER_UP[1:-1]+INNER_UP[1:-1]+[11,12,302,72,303,73,268,38,271,41,304,74,272,42,407,183,184,408,164,167,393,165,391,2,97,326,98,327])]
        for ids,m in ((up_,part!=1.0),(lo_,part==1.0)):
            ids=[i for k,i in enumerate(ids) if True]; A=T[ids]; keep=[]; seen=set()
            for k,a in enumerate(A):
                g=tuple((a/0.0016).round().astype(int)); 
                if g in seen: continue
                seen.add(g); keep.append(k)
            m=m&face; o[m]=fh.tps(A[keep],d[np.array(ids)[keep]],K[m],smooth=1e-6,neighbors=60)
        o[part<0]=o[part<0]
        return o*(step(hinge[2]+0.010,hinge[2]+0.035,K[:,2])*step(ey+0.10,ey+0.055,K[:,1]))[:,None]
    def both(m): 
        d={}
        for (l,r),v in m.items(): d[l]=(-v[0],v[1],v[2]); d[r]=v
        return d
    arc=lambda ids: [abs(T[i,0])/W for i in ids]
    def lips(corner,up,low,mid_z,cheek=(0,0,0)):
        d={}
        for ids,v in ((OUTER_UP,up),(INNER_UP,up),(OUTER_LOW,low),(INNER_LOW,low)):
            for i in ids:
                s=min(abs(T[i,0])/np.abs(T[[61,291],0]).mean(),1.0); k=s**2.2; sg=np.sign(T[i,0]) or 0; d[i]=(sg*corner[0]*s,corner[1]*k+v*(1-k),corner[2]*k+mid_z*(1-k))
        for l,r,q in ((205,425,1.0),(50,280,0.7),(187,411,0.8),(207,427,0.8),(216,436,0.8),(212,432,0.4),(206,426,0.6),(92,322,0.8),(165,391,0.4)):
            for i,sg in ((l,-1),(r,1)): d[i]=(sg*cheek[0]*q,cheek[1]*q,cheek[2]*q)
        return d
    out["open"]=J+spread(lips((-1.2,0,-0.3),0.9,0.0,0.2)); out["wide"]=spread(lips((3.6,0.6,-2.2),0.8,-1.3,-0.9,(0.8,0.6,0.3))); out["round"]=spread(lips((-6.2,0.2,1.6),0.4,-0.9,3.4,(-1.2,0,0.4)))
    out["smile"]=spread(lips((3.4,3.1,-2.6),0.4,0.3,-1.1,(0.7,2.4,1.4))); b={}
    for sd in (-1,1):
        for i in BROW[sd]: s=np.clip((abs(T[i,0])-0.010)/0.045,0,1); b[i]=(0,3.6+0.8*np.sin(np.pi*s),0.3)
    for i in (9,108,337,69,299,104,333,151): b[i]=(0,1.8,0.1)
    for i in (225,445,224,444,223,443,222,442,221,441): b[i]=(0,1.0,0.1)
    out["brow"]=spread(b); f={}
    for sd in (-1,1):
        for i in BROW[sd]: s=np.clip((abs(T[i,0])-0.010)/0.045,0,1); f[i]=(-sd*2.2*(1-s)**1.3,-3.0*(1-s)**1.2-0.6*s,0.7*(1-s))
    for i in (9,8): f[i]=(0,-1.2,0.8)
    out["frown"]=spread(f)
    # the lids stay where they are when the brow moves
    for sd in (-1,1):
        hub,R=rings[sd]; still=np.zeros(len(K)); 
        for k,v in enumerate((1,1,1,0.9,0.45,0.1)): still[R[k]]=np.maximum(still[R[k]],v)
        still[hub]=1
        for n in ("open","wide","round","smile","brow","frown"): out[n]=out[n]*(1-still)[:,None]
    w["net"],w["rings"]=net,rings
    return {n:out[n][net.key] for n in SHAPES}
def split(P,N,F,*extra,round_=0.5):
    """every triangle in four; the new points bow out as the normals say, so that edges and outlines are round"""
    X=np.hstack([e.reshape(len(P),-1) for e in extra]) if extra else np.zeros((len(P),0)); nP=len(P); E=np.sort(np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),1); u,inv=np.unique(E,axis=0,return_inverse=True); inv=inv.ravel()+nP; m=len(F); d,e,f=inv[:m],inv[m:2*m],inv[2*m:]
    a,b=u[:,0],u[:,1]; mid=(P[a]+P[b])/2; k=round_*np.clip(((N[a]*N[b]).sum(1)-0.25)/0.45,0,1)[:,None]; mid=mid-k/2*(((mid-P[a])*N[a]).sum(1)[:,None]*N[a]+((mid-P[b])*N[b]).sum(1)[:,None]*N[b])
    P2=np.vstack([P,mid]); X2=np.vstack([X,(X[a]+X[b])/2]); A,B,C=F.T; F2=np.vstack([np.stack(t,1) for t in ((A,d,f),(d,B,e),(f,e,C),(d,e,f))]); o=[]; i=0
    for q in extra: n=int(np.prod(q.shape[1:])) if q.ndim>1 else 1; o.append(X2[:,i:i+n].reshape((-1,)+q.shape[1:])); i+=n
    return (P2,F2,*o)
def smooth_normals(P,F,key):
    U=np.zeros((key.max()+1,3)); U[key]=P; return r3d.normals(U,key[F])[key]
def lashes(w,sex,lower=True):
    """a strip along the edge of each lid. Returns (P, UV, F, D of blink): UV.x along the lid, UV.y from the root out; the
    upper strip has UV.x in 0..1, the lower in 1..2"""
    from scipy.interpolate import PchipInterpolator as Pc
    K=w["Q"][w["net"].first]; V,U,F,B=[],[],[],[]; n=0; D=w["blink_k"]
    for sd in (-1,1):
        L=w["lids"][sd]; c,r=L["c"],L["r"]
        for which in ("up","low") if lower else ("up",):
            uu,tt=L[which]; ids=L["edge"]; q=K[ids]; m=np.linspace(0.04 if which=="up" else 0.22,0.985,26); x=L["xi"]+(L["xo"]-L["xi"])*m; th=Pc(uu,tt)(m); rr=np.sqrt(np.maximum((r+0.0012)**2-(x-c[0])**2,1e-8))
            # as far from the middle of the eye as the lid's edge is there
            near=cKDTree(np.stack([(q[:,0]-L["xi"])/(L["xo"]-L["xi"]),np.arctan2(q[:,1]-c[1],q[:,2]-c[2])*0.6],1)).query(np.stack([m,th*0.6],1))[1]; lift=np.interp(m,[0,0.5,1],[0.0008,0.0004,0.0008]); base=np.hypot(q[near,1]-c[1],q[near,2]-c[2]); rr=np.maximum(rr,0.5*rr+0.5*base)+lift
            long_=np.interp(m,[0,0.15,0.45,0.78,1.0],[0.0025,0.0050,0.0072,0.0082,0.0066] if which=="up" else [0.0012,0.0020,0.0028,0.0032,0.0024])*(1.0 if sex=="female" else 0.72); sg=1 if which=="up" else -1; gap=np.interp(m,L["up"][0],L["up"][1])-np.interp(m,L["low"][0],L["low"][1])
            for i in range(26):
                a=th[i]; out_=np.array([sd*np.interp(m[i],[0,0.5,1],[-0.25,0.10,0.62]),0.0,0.0]); up_=np.array([0,1.0,0]); f_=np.array([0,np.sin(a),np.cos(a)])
                p0=np.array([x[i],c[1]+rr[i]*np.sin(a),c[2]+rr[i]*np.cos(a)]); d0=f_+out_+up_*(-0.10 if which=="up" else -0.35); d0/=np.linalg.norm(d0); d1=f_*0.55+out_+up_*(0.95 if which=="up" else -0.75); d1/=np.linalg.norm(d1)
                for j,t in enumerate((0,0.4,0.75,1.0)):
                    p=p0+long_[i]*(d0*(t-0.5*t*t)+d1*0.5*t*t); V.append(p); U.append((m[i]+(0 if which=="up" else 1),t))
                    # it goes with its lid
                    turn=-gap[i]*0.93 if which=="up" else gap[i]*0.06; dd=p-c; co,si=np.cos(turn),np.sin(turn); B.append(np.array([0,dd[1]*co+dd[2]*si-dd[1],dd[2]*co-dd[1]*si-dd[2]]))
            for i in range(25):
                for j in range(3): a_=n+i*4+j; F+= [(a_,a_+4,a_+5),(a_,a_+5,a_+1)] if sd*sg>0 else [(a_,a_+5,a_+4),(a_,a_+1,a_+5)]
            n+=26*4
    return np.array(V),np.array(U),np.array(F),np.array(B)
def teeth(w):
    """two rows, behind the lips: the upper stays, the lower goes with the jaw. (P, colour, F, part)"""
    T=w["T"]; hinge,_=w["jaw"]; W=np.abs(T[[78,308],0]).mean(); y=(T[13,1]+T[14,1])/2; V,C,F,S=[],[],[],[]; n=0; cols=33; q=np.array(INNER_UP+INNER_LOW); o=np.argsort(np.abs(T[q,0])); lipz=lambda x: np.interp(abs(x),np.maximum.accumulate(np.abs(T[q[o],0])+1e-7*np.arange(len(q))),T[q[o],2])
    for row,(top,bottom,part) in enumerate(((y+0.0062,y+0.0002,0.0),(y-0.0010,y-0.0068,1.0))):
        for i in range(cols):
            s=2*i/(cols-1)-1; x=s*W*0.86; z=lipz(x)-0.0094-0.0050*s*s; k=i%4; gap=1.0 if k==0 else 0.0
            for j,yy in enumerate((top,top*0.45+bottom*0.55,bottom)):
                V.append((x,yy+(0.0008 if (gap and j==(2 if part==0 else 0)) else 0.0)*(1 if part==0 else -1),z-gap*0.0011-(0.0012 if part else 0.0))); shade=(1-0.75*abs(s)**2.0)*(0.62 if gap else 1.0)*(0.9 if part else 1.0)*(1.0 if j else 0.80 if part==0 else 1.0); C.append(np.array([0.74,0.68,0.58,1.0])*[shade,shade,shade,1]); S.append(part)
        for i in range(cols-1):
            for j in range(2): a_=n+i*3+j; F+=[(a_,a_+1,a_+4),(a_,a_+4,a_+3)]
        n+=cols*3
    V=np.array(V,float); S=np.array(S); ang=np.radians(8.5)*S; dy,dz=V[:,1]-hinge[1],V[:,2]-hinge[2]; J=np.stack([np.zeros(len(V)),dy*np.cos(ang)-dz*np.sin(ang)-dy,dz*np.cos(ang)+dy*np.sin(ang)-dz],1)
    return V,np.array(C),np.array(F),J
if __name__=="__main__":
    from PIL import Image; import bake2
    n=sys.argv[1]; r=bake2.bake(n); w=r["w"]; H=w["H"]; D=shapes(w); F=H["F"][(H["hw"][H["F"]]>=0.15).all(1)]; Q=w["Q"]; key=w["net"].key; N=smooth_normals(Q,H["F"],key); uvn=r["newuv"]
    P2,F2,U2,*M=split(Q,N,F,uvn,*[D[k] for k in SHAPES]); D2=dict(zip(SHAPES,M)); k2=weld(P2); ey=w["ey"]; o=[]
    looks=[{},{"blink":1.0},{"blink":0.5},{"open":1.0},{"open":0.5,"wide":0.6},{"open":0.35,"round":1.0},{"smile":1.0},{"brow":1.0},{"frown":1.0}]
    from eyes import load; Pe,En,Eu,Ef=load(fh.MODEL[n]); Pe=Pe.copy()
    for sd in (-1,1): Pe[Pe[:,0]*sd>0]+=w["eyemove"][sd]
    w["blink_k"]=None; lp,lu,lf,lb=lashes(w,fh.MODEL[n]); tp,tc,tf,tj=teeth(w); W_,H_=360,440; tex=r["img"]
    for v in ("front",38):
        row=[]
        for L in looks:
            P=P2+sum((D2[k]*x for k,x in L.items()),np.zeros_like(P2)); Nn=smooth_normals(P,F2,k2); c=np.array([0,ey-0.035,0.0]); im,t,_,_=r3d.shot(P,F2,Nn,v,(W_,H_),c,2000,uv=U2,tex=tex,light=(0.25,0.45,0.85),amb=0.6)
            a=np.radians(0 if v=="front" else v); Rm=np.array([[np.cos(a),0,-np.sin(a)],[0,1,0],[np.sin(a),0,np.cos(a)]])
            import raster
            pr=lambda X: np.stack([W_/2+((X-c)@Rm.T)[:,0]*2000,H_/2-((X-c)@Rm.T)[:,1]*2000,-((X-c)@Rm.T)[:,2]],1)
            zs,_=raster.zbuf(pr(P),F2,W_,H_); im=im.copy()
            for X,f,col in ((tp+tj*L.get("open",0),tf,None),(Pe,Ef,None),(lp+lb*L.get("blink",0),lf,(40,28,24))):
                z,tt=raster.zbuf(pr(X),f,W_,H_); m=(tt>=0)&(z<zs); 
                if col is not None: im[m]=(im[m]*0.45+np.array(col)*0.55).astype(np.uint8)
                elif X is Pe: im[m]=(205,198,192)
                else: im[m]=(np.clip(tc[f[tt[m]]].mean(1)[:,:3],0,1)*255).astype(np.uint8)
                zs=np.where(m,z,zs)
            row.append(im)
        o.append(np.hstack(row))
    Image.fromarray(np.vstack(o)).save('/tmp/a.jpg',quality=88); print(n,len(F),"->",len(F2),"triangles; lashes",len(lf),"teeth",len(tf))
