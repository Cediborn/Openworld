"""What the people of Kwaeso wear, piece by piece: the big cloth thrown over the left shoulder (ntoma), leather sandals,
bare skin down to a line across the chest, and outlines read straight off a sheet."""
from paint import *
from asare import chain,bare
def tucked(p,c,deep=0.0035):
    """bare skin goes in under the edge of the head's own neck"""
    d,i=p.near.query(c.P); h=np.asarray(p.b.hw)[i]; c.P=c.P-normals(c.P,c.F,c.key)*(deep*step(0.10,0.20,h))[:,None]
def edges(img,view_x,rows,far=95):
    """[(row, left edge, right edge)] of whatever is not the grey wall, round column view_x"""
    import faces
    m=ndimage.binary_opening(faces.cutout(img),iterations=1); o=[]
    for y in rows:
        r=np.where(m[y,max(view_x-far,0):view_x+far])[0]; o.append((y,view_x-far+int(r.min()) if view_x>far else int(r.min()),(view_x-far if view_x>far else 0)+int(r.max())))
    return o
def skin_tree(p,where=None):
    f=p.b.F if where is None else p.b.F[where[p.b.F].all(1)]; return BVHTree.FromPolygons([Vector(x) for x in p.Q],f.tolist())
def sandals(p,colour=(0.33,0.27,0.18),sole=(0.17,0.13,0.10),slot="feet",high=0.013):
    """a leather sole and a strap that starts between the toes"""
    T=skin_tree(p); g=np.random.default_rng(4); A=g.random((64,64)).astype(np.float32); A=cv2.GaussianBlur(A,(0,0),1.2)
    hide=lambda c0: lambda P,N,uv: np.array(c0)*(0.72+0.9*(sample(A,np.mod(P[:,0]*900,60)+2,np.mod(P[:,2]*900,60)+2)[:,0]-0.2))[:,None]*(0.75+0.3*np.clip(N[:,1],-0.3,1))[:,None]
    for sd,s_ in((1,"_l"),(-1,"_r")):
        q=p.Q[(p.Q[:,1]<0.035)&(p.Q[:,0]*sd>0)]; c=q.mean(0); c=np.array([(q[:,0].max()+q[:,0].min())/2,0,(q[:,2].max()+q[:,2].min())/2]); n=30; a=np.linspace(0,2*np.pi,n+1); d=np.stack([np.sin(a),np.cos(a)],1); L=q[:,2].max()-q[:,2].min()
        import scipy.spatial as ss
        H=q[:,[0,2]][ss.ConvexHull(q[:,[0,2]]).vertices]; H=c[[0,2]]+(H-c[[0,2]])*(1+0.010/np.linalg.norm(H-c[[0,2]],axis=1,keepdims=True)); r=[]
        for u in d:
            best=0
            for i in range(len(H)):
                A_,B_=H[i]-c[[0,2]],H[(i+1)%len(H)]-c[[0,2]]; M=np.array([u,A_-B_]).T
                if abs(np.linalg.det(M))<1e-9: continue
                t,w=np.linalg.solve(M,A_)
                if t>0 and -1e-6<=w<=1+1e-6: best=max(best,t)
            r.append(best)
        r=np.array(r); r[-1]=r[0]; P=np.zeros((5,n+1,3))
        for i,(k,y) in enumerate(((0.02,high*0.7),(0.90,high),(1.0,high-0.002),(1.0,0.002),(0.94,0.0))): P[i]=np.stack([c[0]+d[:,0]*r*k,np.full(n+1,y),c[2]+d[:,1]*r*k],1)
        ball=lambda P_: step(c[2]+L*0.10,c[2]+L*0.24,P_.reshape(-1,3)[:,2])
        def W(P_): w=np.zeros((P_.reshape(-1,3).shape[0],len(p.b.names))); b=ball(P_); w[:,p.b.i["ball"+s_]]=b; w[:,p.b.i["foot"+s_]]=1-b; return w
        k=grid(p,"sole"+s_,P,None,slot,W=W(P),facing=(0,1,0),shine=0.25,weave=0.0); f=k.F; X=k.P; nn=np.cross(X[f[:,1]]-X[f[:,0]],X[f[:,2]]-X[f[:,0]]); m=X[f].mean(1)-c-[0,high/2,0]; k.F=np.where(((nn*m).sum(1)<0)[:,None],f[:,::-1],f); k.paint=lambda P_,N,uv,h=hide(sole),t=hide(colour): np.where((P_[:,1]>high-0.0035)[:,None],t(P_,N,uv),h(P_,N,uv))
        # the strap: from between the first two toes to both edges of the instep
        toe=c+np.array([-0.012*sd,0,L*0.335]); down=lambda x,z: (lambda h: h[0].y if h[0] is not None else high)(T.ray_cast(Vector((x,0.16,z)),Vector((0,-1,0)),0.3))
        for e,side in enumerate((-1,1)):
            m=13; P=np.zeros((m,5,3)); zb=c[2]+L*(0.02 if side*sd<0 else -0.02); i0=np.argmin(np.abs(np.arctan2(d[:,0],d[:,1])-math.atan2(side*0.9,(zb-c[2])/0.05))); xb=c[0]+side*np.interp(zb,[c[2]-L*0.3,c[2],c[2]+L*0.3],[0.033,0.040,0.046]); J=p.J["foot"+s_]
            for i,t in enumerate(np.linspace(0,1,m)):
                x=toe[0]+(xb-toe[0])*t**0.85; z=toe[2]+(zb-toe[2])*t; w=0.004+0.011*step(0.0,0.45,t); dx,dz=xb-toe[0],zb-toe[2]; l=math.hypot(dx,dz); nx,nz=-dz/l,dx/l
                for j in range(5):
                    o=(j-2)/2; X_,Z_=x+nx*w*o,z+nz*w*o; y=down(X_,Z_); P[i,j]=[X_,max(y,high)+0.0045*(1-o*o*0.75),Z_]
                if i==0: P[i,:,1]=high
            P[1:-1]=ndimage.gaussian_filter(P,(0.8,0.5,0))[1:-1]; P[-1,:,1]=high*0.6; P[-1,:,0]+=side*0.004
            k=grid(p,"strap%s%d"%(s_,e),P,None,slot,W=W(P),facing=(0,1,0),shine=0.3,weave=0.0); k.paint=lambda P_,N,uv,h=hide(np.array(colour)*1.1): h(P_,N,uv)*(1-0.45*step(0.12,0.0,np.minimum(uv[:,0],1-uv[:,0])))[:,None]
def cross(G):          # a closed curve at one height, as angle -> place
    a=np.linspace(-180,180,G.shape[0]); return lambda q: np.stack([np.interp(q,a,G[:,k]) for k in range(3)],-1)
def healed(p,view,box,shift=None,bad=None):
    """what lies over the cloth in a photograph (skin, beads) is painted over with the cloth nearest to it, or
    with the cloth a little further on (shift: columns, rows)"""
    x0,y0,x1,y1=box; q=p.clean[y0:y1,x0:x1].astype(float); lum=q.mean(2); red=(q[...,0]-q[...,1])/np.maximum(q[...,0],1); m=~p.cut[y0:y1,x0:x1]|((red<0.42)&(lum>58)) if bad is None else bad(q)|~p.cut[y0:y1,x0:x1]; m=ndimage.binary_opening(m,iterations=1); m=ndimage.binary_dilation(m,iterations=3)
    if m.all(): return
    i=ndimage.distance_transform_edt(m,return_distances=False,return_indices=True); f=q[i[0],i[1]]; soft=cv2.GaussianBlur(f.astype(np.float32),(0,0),1.2)
    if shift:
        a,b=shift; g=p.clean[y0+b:y1+b,x0+a:x1+a].astype(np.float32); l2=g.mean(2); ok=p.cut[y0+b:y1+b,x0+a:x1+a]&~(((g[...,0]-g[...,1])/np.maximum(g[...,0],1)<0.36)&(l2>62)); ok=cv2.GaussianBlur(ndimage.binary_opening(ok,iterations=2).astype(np.float32),(0,0),1.5)[...,None]; soft=soft*(1-ok)+g*ok
    k=cv2.GaussianBlur(m.astype(np.float32),(0,0),1.0)[...,None]; p.clean[y0:y1,x0:x1]=np.clip(np.where(m[...,None],soft,q)*k+q*(1-k),0,255).astype(np.uint8)
def beneath(p,name="under",arms=False):
    """the body itself as a piece, so that cloth can be laid on it; taken away again with drop()"""
    f=p.b.F if arms else p.b.F[((p.arm[1]+p.arm[-1])[p.b.F]<0.30).all(1)]; c=Cloth(name,p.Q.copy(),f.copy()); p.parts.append(c); return c
def drop(p,*names): p.parts=[c for c in p.parts if c.name not in names]
def off(P,T,gap,times=1,only=None):
    """pushes places out of a skin until they are clear of it"""
    q=P.reshape(-1,3).copy()
    for _ in range(times):
        for i in range(len(q)):
            if only is not None and not only[i]: continue
            h=T.find_nearest(Vector(q[i]),0.12)
            if h[0] is None: continue
            n=np.array(h[1]); d=float((q[i]-np.array(h[0]))@n)
            if d<gap: q[i]=np.array(h[0])+n*gap+(q[i]-np.array(h[0])-n*d)*0.5
    return q.reshape(P.shape)
def wound(p,name,top,hem,over,region="skirt",rows=26,cols=72,out=0.005,wave=None,waist=(330,385),**k):
    """a cloth wound round the body in one piece. top, hem: [(degrees, row)] of its edges, 0 in front, + toward the left"""
    q=np.linspace(-180,180,cols+1); up=np.interp(q,*zip(*top)); dn=np.interp(q,*zip(*hem)); P=np.zeros((rows,cols+1,3)); done={}
    def curve(r):
        if r not in done: done[r]=ring(p,"x",region,[r,r+1],cols,out=out,over=over,raw=True)[0]
        return done[r]
    for i,t in enumerate(np.linspace(0,1,rows)):
        for j in range(cols+1):
            y=up[j]+(dn[j]-up[j])*t; y0=math.floor(y); G=curve(y0)[j]*(1-(y-y0))+curve(y0+1)[j]*(y-y0); G[1]=p.y(y); a=math.radians(q[j]); w=wave(a,t,y) if wave else 0; P[i,j]=G+np.array([math.sin(a),0,math.cos(a)])*w
    P[:,-1]=P[:,0]; P[...,[0,2]]=ndimage.gaussian_filter(P[...,[0,2]],(0.9,0.9,0),mode=("nearest","wrap","nearest")); P[:,-1]=P[:,0]
    T=skin_tree(p,(p.arm[1]+p.arm[-1]<0.3)); lower=(np.linspace(0,1,rows)>0.45)[:,None]*np.ones(cols+1,bool); P=off(P,T,0.011,1,lower.ravel()); P[:,-1]=P[:,0]
    c=np.array([0,0,1.0])*P[0,:,2].mean(); d=(P[:1]-c)*[1,0,1]; d/=np.maximum(np.linalg.norm(d,axis=2,keepdims=True),1e-6); P=np.concatenate([P[:1]-d*0.016-[0,0.006,0],P[:1]-d*0.004+[0,0.002,0],P]); P=roll(P,0.006,rows=2)
    W=carried(p,P.reshape(-1,3),"trunk"); X=P.reshape(-1,3); low=step(float(p.y(waist[0])),float(p.y(waist[1])),X[:,1])[:,None]; W=W*(1-low)+carried(p,X,"skirt")*low; c=grid(p,name,P,region,closed=True,W=W,**k); return c
def thrown(p,name,inner,outer,hem,over,region="fall",at=(222,292),top=((0,0.15,0.35,0.6,0.8,1),(150,152,158,170,186,222)),reach=0.318,near=0.076,cols=14,rows=16,arch=14,out=0.010,folds=0.006,**k):
    """the end of the cloth, thrown over the left shoulder: up the front, over the arm, down the back. inner, outer: (rows,
    degrees) of its edges in front and behind; hem: rows of the lower edge there, inner to outer"""
    tt=np.linspace(0,1,cols+1); ys=np.interp(tt,(0,0.6,1),(at[0],at[0]+(at[1]-at[0])*0.35,at[1])); skin=skin_tree(p,np.asarray(p.b.hw)<0.35); done={}
    def curve(row):
        r=int(round(row))
        if r not in done: done[r]=cross(ring(p,"x",region,[r,r+1],120,out=out,over=over,raw=True)[0])
        return done[r]
    pleat=lambda t,o: math.sin(math.pi*min(1,t*1.08))**0.5*math.sin(t*2*math.pi*3.6+0.8+o)*0.5+0.5*math.sin(math.pi*min(1,t*1.08))**0.5 if 0<t<0.92 else 0.0
    def side(f,sg):
        P=np.zeros((rows+1,cols+1,3))
        for j,t in enumerate(tt):
            h=np.interp(t,np.linspace(0,1,len(hem[f])),hem[f])
            for i,u in enumerate(np.linspace(0,1,rows+1)):
                y=h+(ys[j]-h)*u; a=np.interp(y,inner[f][0],inner[f][1]); b=np.interp(y,outer[f][0],outer[f][1]); q=a+(b-a)*t; y0=math.floor(y); P[i,j]=curve(y0)(q)*(1-(y-y0))+curve(y0+1)(q)*(y-y0); P[i,j,1]=p.y(y)
                n=np.array([P[i,j,0],0,P[i,j,2]]); P[i,j]+=n/max(np.linalg.norm(n),1e-6)*folds*pleat(t,sg*0.6)*np.interp(u,(0,0.5,1),(0.95,0.8,1))
        return P
    A,B=side("front",1),side("back",-1); C=np.zeros((arch-1,cols+1,3))
    for j,t in enumerate(tt):
        f,b=A[-1,j],B[-1,j]; H=float(p.y(np.interp(t,*top)))-(f[1]+b[1])/2; X1=np.interp(t,(0,1),(near,reach)); zc,ha=(f[2]+b[2])/2,(f[2]-b[2])/2
        for i in range(1,arch):
            ph=math.pi*i/arch; x=(f[0]+(b[0]-f[0])*i/arch)*(1-math.sin(ph))+X1*math.sin(ph); yc=f[1]+(b[1]-f[1])*i/arch; o=Vector((x,yc,zc)); d=Vector((0,math.sin(ph),math.cos(ph))); h=skin.ray_cast(o+d*0.6,-d,0.6); r=1/math.sqrt((math.cos(ph)/ha)**2+(math.sin(ph)/H)**2); r=max(r,0.6-h[3]+out) if h[0] is not None else r
            C[i-1,j]=[x,yc+math.sin(ph)*r,zc+math.cos(ph)*r]
    P=np.concatenate([A,C,B[::-1]]); n0,n1=rows-3,rows+arch+3; m=np.ones(len(P)); m[[0,1,-1,-2]]=0
    for _ in range(3):
        S=ndimage.gaussian_filter(P,(1.0,0.7,0),mode="nearest"); P=P+(S-P)*m[:,None,None]*0.8; P[n0:n1]=off(P[n0:n1],skin,out)
    for i in range(rows+1,rows+arch):                 # the pleats run on over the shoulder
        for j,t in enumerate(tt): d=np.array([0,P[i,j,1]-float(p.y(250)),P[i,j,2]-P[[rows,-rows-1],j,2].mean()]); P[i,j]+=d/max(np.linalg.norm(d),1e-6)*folds*pleat(t,0.0)
    X=P.reshape(-1,3); W=carried(p,X,"trunk"); low=step(float(p.y(300)),float(p.y(385)),X[:,1])[:,None]; W=W*(1-low)+carried(p,X,"skirt")*low
    s=(step(0.055,0.14,X[:,0])*step(float(p.y(275)),float(p.y(222)),X[:,1]))[:,None]; W=W*(1-s)+carried(p,X)*s          # over the shoulder it goes where the shoulder goes
    c=grid(p,name,P,region,W=W,facing=(1,0,0),**k); T=c.P[c.F]; n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); m=T.mean(1); d=m-np.array([0.06,0,m[:,2].mean()]); d[:,1]=np.where(m[:,1]>float(p.y(230)),m[:,1]-float(p.y(260)),0); c.F=c.F[:,::-1] if (n*d).sum()<0 else c.F; c.plain=True
    N=normals(c.P,c.F,None); inn=grid(p,name+"_in",P,region,W=W,facing=(1,0,0),shine=0.03); inn.P=c.P-N*0.0055; inn.F=c.F[:,::-1].copy(); inn.share=c          # its inner side, and the edge between the two
    r_,c_=P.shape[:2]; ii=np.arange(r_*c_).reshape(r_,c_); e=np.concatenate([ii[0],ii[1:,-1],ii[-1,::-1][1:],ii[::-1,0][1:]]); E=np.stack([c.P[e],c.P[e]*0.5+inn.P[e]*0.5+(N[e]*0),inn.P[e]]); g=grid(p,name+"_edge",E,region,W=np.concatenate([W[e]]*3),facing=(1,0,0),shine=0.04); g.plain=True
    T=g.P[g.F]; n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); ctr=np.repeat(c.P[ii[r_//2,c_//2]][None],1,0); want=[]
    k0=np.arange(len(e)); mid=P.mean(1)[np.clip(e//c_,0,r_-1)]; side_=(c.P[e]-mid); side_=np.concatenate([side_]*3)[g.F].mean(1); fl=(n*side_).sum(1)<0; g.F=np.where(fl[:,None],g.F[:,::-1],g.F); return c
def necklace(p,front,back,r,n,pal,over,seed=3,name="beads",cx=None,slot="cloth"):
    """beads on a string round the neck: front = places in the front photograph from her left to her right; back: its row behind"""
    s=p.s; cx=cx or p.cx["front"]; T=bust(p); U=tree(p,over); at=lambda x,y,o: (lambda h: (h[0].z if h[0] is not None else 0.0)+o)(U.ray_cast(Vector((x,y,0.8)),Vector((0,0,-1)),1.6))
    L=[((x_-cx)*s,float(p.y(y_)),max(at((x_-cx)*s,float(p.y(y_)),r+0.002),0.0)) for x_,y_ in front][::-1]; q0,q1=np.array(L[0]),np.array(L[-1]); c_=np.array([0,0,p.J["neck_01"][2]]); mid=[]
    for t in np.linspace(0,1,9)[1:-1]:
        a0,a1=math.atan2(q1[0],q1[2]-c_[2]),math.atan2(q0[0],q0[2]-c_[2])+2*math.pi; a=a0+(a1-a0)*t; y=float(p.y(back))*math.sin(math.pi*t)+q0[1]*(1-math.sin(math.pi*t)); d=Vector((math.sin(a),0,math.cos(a))); o=Vector((0,y,c_[2])); h=[u.ray_cast(o+d*0.25,-d,0.25) for u in(T,U)]; rr=max([0.25-u[3] for u in h if u[0] is not None] or [0.07])+r; e=q0 if t>0.5 else q1; w=math.exp(-((1-abs(2*t-1))/0.42)**2); rr=max(rr,rr*(1-w)+math.hypot(e[0],e[2]-c_[2])*w); mid.append(tuple(o+d*rr))
    return chain(p,name,L+mid+[L[0]],r,n,slot,pal,seed,bones={"spine_03":1.0})
def bracelet(p,sd,row,out,r,n,pal,seed=1,slot="cloth"):          # row: metres above the wrist
    m=p.arm[1 if sd>0 else -1]>0.6; Y=p.J["hand_l" if sd>0 else "hand_r"][1]+0.012+row; V=p.Q[m&(np.abs(p.Q[:,1]-Y)<0.012)]; c_=np.array([(V[:,0].max()+V[:,0].min())/2,Y,(V[:,2].max()+V[:,2].min())/2]); h=np.array([(V[:,0].max()-V[:,0].min())/2+out,0,(V[:,2].max()-V[:,2].min())/2+out]); a=np.linspace(0,2*np.pi,25)
    return chain(p,"bracelet%d%d"%(sd,seed),[c_+np.array([math.sin(t)*h[0],0.003*math.sin(t*2+seed),math.cos(t)*h[2]]) for t in a],r,n,slot,pal,seed,bones={"lowerarm_l" if sd>0 else "lowerarm_r":1.0})
def mirror_rows(cx,t): return [(y,cx-a,cx+a) for y,a in t]
def tidy(p,P,rows0,gap=0.008,times=2):
    """a skirt that hangs clear of the legs without showing them"""
    T=skin_tree(p,(p.arm[1]+p.arm[-1]<0.3)); n,c=P.shape[:2]; k=np.repeat(np.arange(n)>=rows0,c)
    for i in range(times):
        P=off(P,T,gap,1,k); P[:,-1]=P[:,0]; S=ndimage.gaussian_filter(P,(0.9,1.6,0),mode=("nearest","wrap","nearest")); P[rows0:]=S[rows0:]*[1,0,1]+P[rows0:]*[0,1,0]; P[:,-1]=P[:,0]
    P=off(P,T,gap*0.6,1,k); P[:,-1]=P[:,0]; return P
def hips(p,rows):
    """where the body's own middle is, back or forward, at these rows"""
    k=(p.arm[1]+p.arm[-1]<0.3); Y=p.Q[k]; o=[]
    for y in p.y(np.asarray(rows,float)): v=Y[np.abs(Y[:,1]-y)<0.015]; o.append((v[:,2].max()+v[:,2].min())/2)
    return np.array(o)
def solid(p,regions,rows):
    """white cloth before a pale wall: the figure is what the outlines say, not what the colours do"""
    for reg in regions:
        for v in VIEWS:
            t=np.array(p.m[reg][v],float); r=np.arange(rows[0],rows[1]); a,b=np.interp(r,t[:,0],t[:,1]),np.interp(r,t[:,0],t[:,2])
            for y,x0,x1 in zip(r,a,b): p.cut[y,int(x0)+1:int(x1)]=True
def skinned(q,P,N):
    """the game's body has something dark on under it: painted over with skin"""
    l=q.mean(1); m=np.median(q[l>np.percentile(l,35)],0); k=step(0.62,0.42,l/max(m.mean(),1e-3))*step(1.12,1.18,P[:,1]); k=k[:,None]; return q*(1-k)+m*k*(0.90+0.12*np.clip(N[:,2:3],-1,1))
