"""What is tied up, or hangs: a tail, a knot, a plait, the ends of a headscarf. Closed tubes, painted from a band of strands of
their own along the foot of the head's sheet (they belong to the hair's mesh), with see-through strips over them.
Author: Claude (NAMAROTH)."""
import math, paths
import numpy as np, cv2
from scipy.interpolate import PchipInterpolator as Pc
import hairshell as hs, strands as st
BAND=64                     # rows added to the sheet
HAIR=(6,4,500,56); TIE=(520,8,60,48); CLOTH=(600,4,416,56)     # x, y in the band, width, height
TAIL={"female_lead":([(0,0,0),(0,0.004,-0.022),(0,-0.012,-0.042),(0,-0.055,-0.052),(0,-0.110,-0.045),(0,-0.160,-0.034)],[0.013,0.023,0.029,0.031,0.026,0.010]),
"mei_lin":([(0,0,0),(0,0.018,-0.026),(0,0.010,-0.054),(0,-0.035,-0.074),(0,-0.110,-0.076),(0,-0.190,-0.066),(0,-0.255,-0.056)],[0.012,0.020,0.027,0.029,0.027,0.021,0.008])}
KNOT={"iron_lotus":0.033}
PLAIT={"kessa":([(0,0.010,0.006),(0,-0.040,-0.012),(0,-0.095,-0.022),(0,-0.170,-0.030),(0,-0.250,-0.030),(0,-0.330,-0.022)],0.0205)}
SCARF={"villager_woman"}
LOCS={"osei":84}             # short locs, so many
def has(n): return n in TAIL or n in KNOT or n in PLAIT or n in SCARF or n in LOCS
def band(n,pal,cloth=None):
    """the strip of strands (dark to light out of pal), of what ties them, and of cloth; sRGB 0..1"""
    g=np.random.default_rng(17); out=np.zeros((BAND,1024,3),np.float32)+pal[8]
    def grain(w,h,rows):
        a=np.zeros((h,w),np.float32)
        for f,k in rows: a+=k*cv2.resize(g.random((max(2,int(h*f)),max(3,w//70))).astype(np.float32),(w,h),interpolation=cv2.INTER_CUBIC)
        a=(a-a.mean())/a.std(); return np.clip(0.5+a*0.19,0,1)
    v=grain(512,BAND,((0.95,0.42),(0.5,0.34),(0.2,0.24))); x=np.linspace(0,1,len(pal)); out[:,:512]=np.stack([np.interp(v,x,pal[:,c]) for c in range(3)],2)
    out[:,512:592]=np.array([0.16,0.10,0.07])*(0.7+0.6*grain(80,BAND,((0.4,1.0),)))[...,None]
    if cloth is not None: w=0.5*g.random((BAND,432)).astype(np.float32)+0.5*np.repeat(g.random((BAND,216)).astype(np.float32),2,1); f=grain(432,BAND,((0.10,0.7),(0.25,0.3))); out[:,592:]=cloth*(0.70+0.34*f+0.12*(w-0.5))[...,None]
    return np.clip(out,0,1)
def tube(pts,radii,sides=8,n=None,flat=1.0,twist=0.0):
    pts=np.array(pts,float); n=n or max(6,3*len(pts)); t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))]; t/=t[-1]; T=np.linspace(0,1,n); Q=np.stack([Pc(t,pts[:,i])(T) for i in range(3)],1); r=np.interp(T,np.linspace(0,1,len(radii)),radii)
    D=np.gradient(Q,axis=0); D/=np.maximum(np.linalg.norm(D,axis=1,keepdims=True),1e-9); a=np.cross(D[0],[1.0,0.02,0]); a/=np.linalg.norm(a); A=[a]
    for i in range(1,n): a=A[-1]-D[i]*(A[-1]@D[i]); A.append(a/np.linalg.norm(a))
    A=np.array(A); B=np.cross(D,A); q=np.linspace(0,2*np.pi,sides+1)[None]+T[:,None]*twist; return Q[:,None]+(A[:,None]*np.cos(q)[...,None]+B[:,None]*np.sin(q)[...,None]*flat)*r[:,None,None],Q,r,A,B
class Bits:
    def __init__(s): s.P,s.N,s.U,s.F,s.C=[],[],[],[],[]; s.m=0
    def add(s,P,where,rows0,Hpx,flip=False,off=0.0):
        """P (along, round, 3); where: which part of the band it is painted from"""
        r,c=P.shape[:2]; x0,y0,w,h=where; du=np.gradient(P,axis=0); dv=np.gradient(P,axis=1); N=np.cross(dv,du); N/=np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-9); mid=P.mean(1,keepdims=True)
        if ((P-mid)*N).sum()<0: N=-N; turned=True
        else: turned=False
        uu,vv=np.meshgrid(np.linspace(0,1,c),np.linspace(0,1,r)); X=x0+(np.clip(off+vv*(1-off),0,1) if not flip else 1-np.clip(off+vv*(1-off),0,1))*w; Y=rows0+y0+(1-np.abs(uu*2-1))*h
        i=np.arange(r*c).reshape(r,c); a,b,d,e=i[:-1,:-1].ravel(),i[:-1,1:].ravel(),i[1:,1:].ravel(),i[1:,:-1].ravel(); F=np.vstack([np.stack([a,b,d],1),np.stack([a,d,e],1)]); F=F if turned else F[:,::-1]
        fn=np.cross(P.reshape(-1,3)[F[:,1]]-P.reshape(-1,3)[F[:,0]],P.reshape(-1,3)[F[:,2]]-P.reshape(-1,3)[F[:,0]]); 
        if (fn*N.reshape(-1,3)[F[:,0]]).sum()<0: F=F[:,::-1]
        s.P.append(P.reshape(-1,3)); s.N.append(N.reshape(-1,3)); s.U.append(np.stack([X.ravel()/1024,Y.ravel()/Hpx],1)); s.F.append(F+s.m); s.m+=r*c
    def done(s): return np.vstack(s.P),np.vstack(s.N),np.vstack(s.U),np.vstack(s.F)
class Strips:
    def __init__(s): s.V,s.N,s.U,s.F,s.C=[],[],[],[],[]; s.m=0
    def add(s,Q,Nr,width,cell,col,flip):
        k=len(Q); d=np.gradient(Q,axis=0); d/=np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-9); sd=np.cross(Nr,d); sd/=np.maximum(np.linalg.norm(sd,axis=1,keepdims=True),1e-9); x0=cell*st.CELL+3.5; x1=x0+st.CELL-3
        for i in range(k):
            t=i/(k-1); hw=width/2*(0.8+0.3*math.sin(math.pi*t))
            for sg in(-1,1): s.V.append(Q[i]+sd[i]*sg*hw); s.N.append(Nr[i]); s.U.append(((x0 if (sg<0)!=flip else x1)/st.W,(5+t*(st.LONG-3))/st.H)); s.C.append((*col,1.0))
            if i<k-1: a=s.m+2*i; s.F+=[(a,a+1,a+3),(a,a+3,a+2)]
        s.m+=2*k
def weights(P,ey):
    y=P[:,1]; h=hs.step(ey-0.085,ey-0.045,y); k=hs.step(ey-0.140,ey-0.075,y)*(1-h); return [{b:float(v) for b,v in (("Head",a),("neck_01",b_),("spine_03",1-a-b_)) if v>0.01} for a,b_ in zip(h,k)]
def make(n,r,rows0,Hpx):
    """r: bake2.bake's result; rows0: the band's first row in the sheet. Returns the tubes (P, N, UV, F) and the strips (V, N, UV, F, colours)"""
    from mathutils import Vector; from mathutils.bvhtree import BVHTree
    roots=[]; g=np.random.default_rng(29); C=r["C"]; tree=BVHTree.FromPolygons([Vector(x) for x in r["Pd"]],r["F"].tolist()); to=np.array(hs.POLE[n][1])-C; to/=np.linalg.norm(to)
    hit=tree.ray_cast(Vector(C+to*0.30),Vector(-to),0.4)[0]; B=np.array(hit) if hit is not None else np.array(hs.POLE[n][1]); b,s=Bits(),Strips(); pal=r["pal"]; lin=np.where(pal<=0.04045,pal/12.92,((pal+0.055)/1.055)**2.4); shade=lambda: lin[int(g.integers(9,21))]*g.uniform(0.85,1.1)
    def bundle(line,radii,locks=9,cards=46):
        P,Q,rr,A,Bn=tube(np.array(line)+B-to*0.004,np.array(radii)*0.86,10,18); b.add(P,HAIR,rows0,Hpx)
        for k in range(locks):
            a=2*np.pi*(k+g.uniform(-0.3,0.3))/locks; t0=g.uniform(0.02,0.12); t1=g.uniform(0.90,1.08); T=np.linspace(t0,min(t1,1.0),9); idx=T*(len(Q)-1); at=lambda M: np.stack([np.interp(idx,np.arange(len(Q)),M[:,i]) for i in range(3)],1); R_=np.interp(idx,np.arange(len(Q)),rr); w=g.uniform(-0.25,0.25); an=a+w*T; q=at(Q)+(at(A)*np.cos(an)[:,None]+at(Bn)*np.sin(an)[:,None])*(R_*0.74)[:,None]
            if t1>1: q[-1]+=(q[-1]-q[-2])*(t1-1)*8
            b.add(tube(q,[0.0035,0.0085,0.0100,0.0095,0.0075,0.0012],6,12)[0],HAIR,rows0,Hpx,flip=g.random()<0.5,off=g.uniform(0,0.4))
        for k in range(cards):
            a=g.uniform(0,2*np.pi); t0=g.uniform(0.0,0.35); t1=min(1.12,t0+g.uniform(0.45,0.8)); T=np.linspace(t0,t1,5); idx=np.clip(T,0,1)*(len(Q)-1); at=lambda M: np.stack([np.interp(idx,np.arange(len(Q)),M[:,i]) for i in range(3)],1); R_=np.interp(idx,np.arange(len(Q)),rr); an=a+g.uniform(-0.2,0.2)*T; nr=at(A)*np.cos(an)[:,None]+at(Bn)*np.sin(an)[:,None]; q=at(Q)+nr*(R_*1.16+0.0025+0.004*np.sin(np.pi*(T-t0)/(t1-t0)))[:,None]
            if t1>1: q[-1]+=(q[-1]-q[-2])*(t1-1)*2.5
            s.add(q,nr,g.uniform(0.016,0.026),int(g.choice(st.CELLS["full"]+st.CELLS["thin"])),shade(),g.random()<0.5)
    if n in LOCS:              # they come out all over the top, stand off a little and fall away from the crown
        crown=np.array([0,math.sin(math.radians(72)),-math.cos(math.radians(72))]); m=LOCS[n]; made=0; k=0; near=r["Pd"]; hair=r["h"]
        while made<m and k<150:
            z=1-(k+0.5)/150*0.84; a=k*2.399963; k+=1; q=np.array([math.sqrt(max(0,1-z*z))*math.cos(a),z,math.sqrt(max(0,1-z*z))*math.sin(a)]); hit=tree.ray_cast(Vector(C+q*0.30),Vector(-q),0.4)[0]
            if hit is None: continue
            p=np.array(hit); i=int(np.argmin(np.linalg.norm(near-p,axis=1)))
            if hair[i]<0.8 or q[1]<0.22+0.16*max(0,q[2]): continue
            if any(np.linalg.norm(p-o)<0.0125 for o in roots): continue
            roots.append(p); made+=1; e=q; t=e*(crown@e)-crown; t/=max(np.linalg.norm(t),1e-6); t=t+np.cross(e,t)*g.uniform(-0.45,0.45); down=np.array([0,-1.0,0]); L=g.uniform(0.85,1.18)*(0.052 if q[2]<0.55 else 0.040); up=g.uniform(0.010,0.018)
            line=[p-e*0.003,p+e*up*0.8+t*L*0.16,p+e*up*1.15+t*L*0.48,p+e*up*0.80+t*L*0.80+down*0.004,p+e*up*0.25+t*L*1.0+down*0.013]; r0=g.uniform(0.0040,0.0050); rad=[r0*0.9]+[r0*(1.08 if j%2 else 0.90) for j in range(7)]+[r0*0.35]; b.add(tube(line,rad,5,9)[0],HAIR,rows0,Hpx,flip=g.random()<0.5,off=g.uniform(0,0.6))
    if n in TAIL:
        line,rad=TAIL[n]; bundle(line,rad); d=np.array(line[1])-np.array(line[0]); d/=np.linalg.norm(d); a=np.cross(d,[1,0,0]); q=np.linspace(0,2*np.pi,15); ring=np.array([B+d*0.004+(np.array([1,0,0])*np.cos(x)+a*np.sin(x))*0.0150 for x in q]); T=np.zeros((15,7,3))
        for i in range(15):
            o=ring[i]-B-d*0.004; o/=np.linalg.norm(o)
            for j in range(7): u=2*np.pi*j/6; T[i,j]=ring[i]+o*math.cos(u)*0.0034+d*math.sin(u)*0.0062
        b.add(T,TIE,rows0,Hpx)
    if n in KNOT:
        R=KNOT[n]; c=B+to*(R*0.86)+np.array([0,0.006,0]); u=np.cross(to,[1.0,0,0]); u/=np.linalg.norm(u); x=np.array([1.0,0,0]); 
        P=np.array([[c+(to*math.cos(a)+(x*math.cos(q)+u*math.sin(q))*math.sin(a))*R*0.80 for q in np.linspace(0,2*np.pi,13)] for a in np.linspace(0.02,np.pi-0.02,9)]); b.add(P,HAIR,rows0,Hpx)
        for k,(tilt,phase,rl,rt) in enumerate(((0.10,0.3,0.60,0.44),(0.75,1.9,0.58,0.42),(-0.70,4.0,0.58,0.42),(1.35,5.2,0.52,0.40))):          # turns of it, one over another
            ax=to*math.cos(tilt)+x*math.sin(tilt); e1=np.cross(ax,u); e1/=np.linalg.norm(e1); e2=np.cross(ax,e1); T=np.linspace(0,1,14); a=phase+T*5.2; q=c+(e1[None]*np.cos(a)[:,None]+e2[None]*np.sin(a)[:,None])*(R*rl)+ax[None]*(np.sin(a*0.5+k)[:,None]*R*0.18); b.add(tube(q,[R*rt*0.45,R*rt,R*rt*1.05,R*rt,R*rt*0.5],8,20)[0],HAIR,rows0,Hpx,flip=k%2==0,off=0.12*k)
        for k in range(34):
            v=g.normal(size=3); v/=np.linalg.norm(v); w=np.cross(v,g.normal(size=3)); w/=np.linalg.norm(w); T=np.linspace(-0.55,0.55,5); nr=np.array([v*math.cos(t)+w*math.sin(t) for t in T]); s.add(c+nr*R*g.uniform(1.03,1.12),nr,g.uniform(0.014,0.022),int(g.choice(st.CELLS["full"]+st.CELLS["thin"])),shade(),g.random()<0.5)
        for k in range(7):          # ends that wouldn't go in
            v=g.normal(size=3); v[1]=abs(v[1]); v/=np.linalg.norm(v); w=np.cross(v,g.normal(size=3)); w/=np.linalg.norm(w); T=np.linspace(0,1,5); q=np.array([c+v*R*(0.95+0.55*t)+w*R*1.1*t*t for t in T]); s.add(q,np.tile(np.cross(v,w),(5,1)),0.013,int(st.CELLS["loose"][0]),shade(),False)
    if n in PLAIT:
        line,R=PLAIT[n]; pts=np.array(line)+B; t=np.linspace(0,1,len(pts)); T=np.linspace(0,1,54); Q=np.stack([Pc(t,pts[:,i])(T) for i in range(3)],1); L=np.linalg.norm(np.diff(Q,axis=0),axis=1).sum(); D=np.gradient(Q,axis=0); D/=np.linalg.norm(D,axis=1,keepdims=True); X=np.array([1.0,0,0]); Bk=np.cross(D,X); Bk/=np.linalg.norm(Bk,axis=1,keepdims=True); turns=L/0.062; fat=np.interp(T,[0,0.08,0.75,0.93,1],[0.70,1.0,0.86,0.62,0.5])
        for k in range(3):
            a=2*np.pi*(turns*T+k/3); q=Q+X*(np.sin(a)*R*0.52*fat)[:,None]+Bk*(np.sin(2*a)*R*0.30*fat)[:,None]; b.add(tube(q[:51],R*0.56*fat[:51],8,60)[0],HAIR,rows0,Hpx,flip=k==1,off=0.0)
        e=Q[-4]; dn=D[-4]
        for k in range(6): a=2*np.pi*k/6; o=(X*math.cos(a)+Bk[-4]*math.sin(a)); q=[e+o*0.004,e+dn*0.022+o*0.009,e+dn*0.045+o*0.009,e+dn*0.070+o*0.004]; b.add(tube(q,[0.0045,0.0078,0.0060,0.0008],6,9)[0],HAIR,rows0,Hpx,flip=k%2==0,off=0.5)
        P=np.array([[e-dn*0.004+dn*0.010*j+(X*math.cos(x)+Bk[-4]*math.sin(x))*0.0112 for x in np.linspace(0,2*np.pi,11)] for j in range(3)]); b.add(P,TIE,rows0,Hpx)
        for k in range(20):
            i0=int(g.integers(0,34)); idx=np.arange(i0,i0+15,3); a=g.uniform(0,2*np.pi); nr=X*math.cos(a)+Bk[idx]*math.sin(a); s.add(Q[idx]+nr*(R*1.04*fat[idx])[:,None],nr,0.013,int(g.choice(st.CELLS["thin"]+st.CELLS["loose"])),shade(),g.random()<0.5)
    if n in SCARF:          # the knot at the nape, and its two ends
        c=B+np.array([0,-0.004,-0.004])
        for k,(a,rl) in enumerate(((0.3,0.013),(2.1,0.012),(4.0,0.012))): T=np.linspace(0,1,9); q=c+np.stack([np.cos(a+T*3.4)*rl,np.sin(a+T*3.4)*rl*0.8,-0.004+0.006*np.sin(T*3+k)],1); b.add(tube(q,[0.004,0.0085,0.0090,0.0080,0.004],7,12)[0],CLOTH,rows0,Hpx)
        for sg,ln in ((1,0.090),(-1,0.076)):
            m=12; P=np.zeros((m,9,3))
            for i in range(m):
                t=i/(m-1); w=0.006+0.019*math.sin(min(t*1.15,1)*math.pi*0.55); w*=1-max(0,(t-0.72)/0.28)**1.5*0.93; ctr=c+np.array([sg*(0.006+0.026*t),-ln*t-0.002,-0.006-0.016*math.sin(t*2.6)])
                for j in range(9): u=2*np.pi*j/8; P[i,j]=ctr+np.array([math.cos(u)*w,0,math.sin(u)*0.0036+0.004*math.sin(u*2+t*5)*t])
            b.add(P,CLOTH,rows0,Hpx,flip=sg>0,off=0.3)
    return b.done(),((np.array(s.V),np.array(s.N),np.array(s.U),np.array(s.F),np.array(s.C)) if s.m else None)
