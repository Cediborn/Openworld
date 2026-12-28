"""Paints the pieces from the photographs, lays them on one sheet, and writes them for the game."""
from tailor import *
import copy
import armour_paint as ap, os
COSTUMES=paths.GAME+'assets/character/costumes/'
def islands(F,n):
    par=np.arange(n)
    def f(a):
        while par[a]!=a: par[a]=par[par[a]]; a=par[a]
        return a
    for t in F:
        a,b,c=f(t[0]),f(t[1]),f(t[2]); par[b]=a; par[f(c)]=a
    return np.array([f(i) for i in range(n)])
def lay_out(p,size):
    """every piece's place on the sheet, by its real size. Sets c.at: texture coordinates 0..1"""
    items={}; how={}
    for ci,c in enumerate(p.parts):
        if getattr(c,"share",None): continue
        k=getattr(c,"room",1.0)
        if c.size: items[(ci,-1)]=(max(c.size[0]*k,0.01),max(c.size[1]*k,0.01)); how[(ci,-1)]=(slice(None),np.zeros(2),np.ones(2)); continue
        F_=c.F if not getattr(c,'twin',None) else c.F[(c.F<c.twin[0]).all(1)]
        g=islands(F_,len(c.P)); a3=np.linalg.norm(np.cross(c.P[F_[:,1]]-c.P[F_[:,0]],c.P[F_[:,2]]-c.P[F_[:,0]]),axis=1); e1,e2=c.uv[F_[:,1]]-c.uv[F_[:,0]],c.uv[F_[:,2]]-c.uv[F_[:,0]]; au=np.abs(e1[:,0]*e2[:,1]-e1[:,1]*e2[:,0])
        for i in np.unique(g[F_[:,0]]):
            f=g[F_[:,0]]==i; m=np.unique(F_[f]); 
            if a3[f].sum()<1e-8: continue
            sc=math.sqrt(a3[f].sum()/max(au[f].sum(),1e-12))*k; lo,hi=c.uv[m].min(0),c.uv[m].max(0); items[(ci,int(i))]=tuple(np.maximum((hi-lo)*sc,0.006)); how[(ci,int(i))]=(m,lo,hi-lo)
    at,dens=ap.pack(items,size,3); print(p.name,"%d patches, %.0f pixels a metre"%(len(items),dens))
    for (ci,i),(x,y,w,h) in at.items():
        c=p.parts[ci]; m,lo,sz=how[(ci,i)]; 
        if not hasattr(c,"at"): c.at=np.zeros((len(c.P),2))
        c.at[m]=np.stack([(x+0.5+(c.uv[m,0]-lo[0])/max(sz[0],1e-9)*(w-1))/size,(y+0.5+(c.uv[m,1]-lo[1])/max(sz[1],1e-9)*(h-1))/size],1)
    for c in p.parts:
        if getattr(c,"twin",None): c.at[c.twin[0]:]=c.at[c.twin[1]]
        if getattr(c,"share",None): c.at=c.share.at.copy()
    return dens
def filled(p,clean):
    """the photographs with the grey behind the figure replaced by the figure's own edge"""
    m=ndimage.binary_erosion(p.cut,iterations=3)
    if clean.shape[:2]!=m.shape: m=cv2.resize(m.astype(np.uint8),clean.shape[1::-1],interpolation=cv2.INTER_NEAREST)>0       # a photograph larger than the marks were read in
    ix=ndimage.distance_transform_edt(~m,return_distances=False,return_indices=True); return clean[ix[0],ix[1]].astype(np.float32)/255
def look_up(p,c,P,N,photo,lam=0.22):
    """colour of places on a piece, from every photograph that sees them"""
    if c.region=="armL" and p.m.get("mirror"):        # the left arm is busy in the photographs: the right one stands in for it
        d=copy.copy(c); d.P=c.P*[-1,1,1]; d.region="armR"; d.side=-1; return look_up(p,d,P*[-1,1,1],N*[-1,1,1],photo,lam)
    row=p.row(P[:,1])+getattr(c,"slip",0); L=p.low(c.region,P[:,1]) if not getattr(c,'shift',None) else P[:,1]; fc=c.F[(c.armness[c.F]>0.55).all(1)] if getattr(c,'armness',None) is not None else c.F; X0=extents(c.P,fc,L,0); Z0=extents(c.P,fc,L,2); src=getattr(c,"src",None); reg=p.m[src[0] if src else c.region]; col=np.zeros((len(P),3)); tot=np.zeros(len(P)); base={"front":N[:,2],"back":-N[:,2],"left":N[:,0],"right":-N[:,0]}; views=[v for v in(c.views or VIEWS) if v in reg]; back_up=np.zeros((len(P),3)); bt=np.zeros(len(P))
    if c.side and "left" in views and "right" in views: views.remove("right" if c.side>0 else "left")
    if src: row=np.interp(row,src[1],src[2])          # cut to one shape, painted from another: (region in the photographs, its own rows, theirs)
    for v in views:
        a,b=(X0 if v in("front","back") else Z0); t=np.clip((P[:,0 if v in("front","back") else 2]-a)/np.maximum(b-a,1e-4),0,1); t=0.5+0.5*((1-lam)*(2*t-1)+lam*np.arcsin(np.clip(2*t-1,-1,1))*2/np.pi)
        pa,pb=p.ext(c.region,v,L) if not src else p.ext(src[0],v,p.y(np.interp(p.row(L),src[1],src[2]))); ins=getattr(c,"inset",1.6); lo,hi=np.minimum(pa,pb)+ins,np.maximum(pa,pb)-ins; x=np.clip(pa+t*(pb-pa),lo,np.maximum(hi,lo))
        if getattr(c,"plain",False): x=p.cx[v]+(P[:,0] if v in("front","back") else P[:,2]-getattr(c,"dz",0.0))*(1 if v in("front","right") else -1)/p.s
        dy=p.m.get("dy",{}).get(v,0); r=row+dy; hem=reg.get("hem_"+v)
        if hem is not None: h=np.array(hem,float); r=np.minimum(r,np.interp(x,h[:,0],h[:,1])-2.5)
        if getattr(c,"shift",None) is not None and v in("left","right"):      # the top of a boot: never above its own outline
            T_=np.array([t for t in reg[v] if p.y(t[0])<0.17],float); e=T_[:,1] if v=="left" else T_[:,2]; o=np.argsort(e); r=np.maximum(r,np.where((x<e.max())&(x>e.min()),np.interp(x,e[o],T_[o,0]),0)+4)
        K=photo.shape[1]/p.img.shape[1]; q=sample(photo,x*K,r*K); n=base[v];
        if getattr(c,"shift",None) is not None and v in("front","back"): n=n-0.25
        side_free=not({"left","right"}&set(views)); w=step(0.12,0.62,n) if not side_free else step(-0.05,0.35,n)
        f=reg.get("fade_"+v)
        if f: w=w*step(f[0],f[1],row)
        k=np.maximum(n,0)+0.03
        if getattr(c,"sharp",0): k=((k+0.12)/0.3)**c.sharp; w=k          # one photograph or the other, hardly ever both: chased metal
        k=k*(step(f[0],f[1],row) if f else 1.0); col+=q*w[:,None]; tot+=w; back_up+=q*k[:,None]; bt+=k
    a=(np.clip(tot/0.35,0,1) if not getattr(c,"sharp",0) else np.ones(len(tot)))[:,None]; return col/np.maximum(tot,1e-9)[:,None]*a+back_up/np.maximum(bt,1e-6)[:,None]*(1-a)
def bake(p,size=1024,bump=2.2):
    lay_out(p,size); photo=filled(p,p.big[0] if getattr(p,'big',None) else p.clean); raw=filled(p,p.big[1] if getattr(p,'big',None) else p.img); K=photo.shape[1]/p.img.shape[1]; img=np.zeros((size,size,3),np.float32); has=np.zeros((size,size),bool); mask=np.zeros((size,size,3),np.float32); mask[...,0]=0.2; hold=np.ones((size,size),np.float32); skinned=[]
    for c in p.parts:
        c.N=normals(c.P,c.F,getattr(c,"key",None))
        if getattr(c,"share",None): continue
        tid,ba=raster.uvfill(c.at,c.F,size); m=tid>=0; t=c.F[tid[m]]; b=ba[m]; I=lambda a: np.einsum('nk,nk...->n...',b,a[t]); P,N=I(c.P),I(c.N); N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
        if getattr(c,"base",None) is not None: u=I(c.uv); S_=c.base.shape[0]; q=np.clip(sample(c.base,u[:,0]*S_,u[:,1]*S_,cv2.INTER_LINEAR)*c.gain,0,1); skinned.append((m,u))
        elif getattr(c,"paint",None): q=c.paint(P,N,I(c.uv))
        elif getattr(c,"own",None) is not None: x=I(c.at_own if getattr(c,"at_own",None) is not None else c.uv); q=sample(c.own,x[:,0]*(c.own.shape[1]-1),x[:,1]*(c.own.shape[0]-1))
        elif getattr(c,"subs",None):
            q=np.zeros((len(P),3)); ww=np.zeros(len(P))
            for sb,w_ in c.subs: sb.P=c.P; w=np.maximum(I(w_),0)+1e-5; q+=look_up(p,sb,P,N,raw if "arm" in sb.region else photo)*w[:,None]; ww+=w
            q/=ww[:,None]
        elif getattr(c,"XY",None) is not None: x=I(c.XY); q=sample(photo if not getattr(c,"raw",True) else raw,x[:,0]*K,x[:,1]*K)
        else: q=look_up(p,c,P,N,raw if getattr(c,'raw',"arm" in (c.region or "")) else photo)
        if getattr(c,"tone",None) is not None: q=c.tone(q,P,N) if callable(c.tone) else q*np.array(c.tone)
        if getattr(c,"shade",None): q=q*c.shade(P,N)[:,None]
        img[m]=np.clip(q,0,1); has|=m; s=getattr(c,"shine",0.12); g=getattr(c,"metal",0.0); mask[m,0]=s(q,P) if callable(s) else s; mask[m,1]=g(q,P) if callable(g) else g; w_=c.weave(q,P) if callable(getattr(c,"weave",None)) else np.full(len(P),float(getattr(c,"weave",1.0)))
        if w_.any() and getattr(p,"skin",None) is not None:        # no threads on bare skin
            L_=cv2.cvtColor(np.clip(q,0,1).astype(np.float32)[None],cv2.COLOR_RGB2LAB)[0]; k_=cv2.cvtColor(np.float32(p.skin)[None,None],cv2.COLOR_RGB2LAB)[0,0]; w_=np.where((w_>0.1)&(w_<0.3),w_,w_*step(9,20,np.linalg.norm((L_-k_)*[0.45,1.3,1.0],axis=1)))          # (0.125 says that it is skin, 0.25 that it keeps its colour: folk.py)
        mask[m,2]=w_; hold[m]=getattr(c,"bump",1.0)
    ix=ndimage.distance_transform_edt(~has,return_distances=False,return_indices=True); img=img[ix[0],ix[1]]; mask=mask[ix[0],ix[1]]; hold=hold[ix[0],ix[1]]
    l=cv2.cvtColor(img,cv2.COLOR_RGB2GRAY); hp=l/np.maximum(cv2.GaussianBlur(l,(0,0),8),0.03); hp=cv2.GaussianBlur(np.clip(hp,0.4,1.7),(0,0),0.8); gy,gx=np.gradient(hp); k=bump*hold; nr=np.dstack([-gx*k,gy*k,np.ones_like(gx)]); nr/=np.linalg.norm(nr,axis=2,keepdims=True)
    if skinned:             # hands keep the body's own creases and nails
        bn=np.asarray(Image.open(str(body.CHAR/("T_Superhero_%s_Normal.png"%("Male" if p.b.sex=="male" else "Female")))).convert('RGB')).astype(np.float32)/255*2-1; S_=bn.shape[0]
        for m,u in skinned: nr[m]=sample(bn,u[:,0]*S_,u[:,1]*S_,cv2.INTER_LINEAR)
    p.tex=img; p.nrm=nr; p.mask=mask; return p
def satchel(p,over,wide=1.0,lay=0.0045):
    """a bag at the left hip, on a strap across the body: a piece of its own, for those who carry one. (The bag is Elara's.)"""
    J=p.J; low=J["pelvis"][1]; up=J["upperarm_l"][1]-low; w=abs(J["upperarm_l"][0])/0.17*wide; g=np.random.default_rng(3); A=g.random((64,256)).astype(np.float32)
    pts=[("back",0.168,-0.02),("back",0.100,0.25),("back",0.020,0.52),("back",-0.055,0.78),("back",-0.086,0.97),("back",-0.095,1.05),("back",-0.096,1.12),("front",-0.097,1.12),("front",-0.096,1.04),("front",-0.086,0.95),("front",-0.050,0.78),("front",0.022,0.52),("front",0.098,0.25),("front",0.160,-0.02)]
    def hide(P,N,uv): n=sample(A,np.mod(uv[:,1]*6,1)*220+16,uv[:,0]*30+16,cv2.INTER_CUBIC)[:,0]-0.5; e=np.minimum(uv[:,0],1-uv[:,0]); return np.array([0.300,0.175,0.100])*(0.95+0.30*n-0.30*step(0.16,0.0,e)+0.10*step(0.10,0.16,e)*step(0.24,0.18,e))[:,None]
    c=band(p,"satchelstrap",[(v,p.cx[v]+(x if v=="front" else -x)*w/p.s,float(p.row(low+y*up))) for v,x,y in pts],0.036/p.s,over,out=lay,ease=0.5,bones="trunk",slot="satchel"); c=c or p.parts[-1]; c.paint=hide; c.shine=0.35; c.weave=0.25
    r=(704,340,771,424); b=box(p,"satchelbag","left",r,(0.228*w,low+0.02,-0.070),82,(0.205,0.240,0.082),tilt=-5,edge=0.05,bones=dict(pelvis=0.8,thigh_l=0.2),slot="satchel") or p.parts[-1]
    T=tree(p,over); h=T.ray_cast(Vector((0.8,low-0.02,-0.070)),Vector((-1,0,0)),1.4)[0]          # (it hangs on what is worn, not in it)
    if h: b.P=b.P+np.array([h.x+0.036-0.228*w,0,0])
    b.own=np.asarray(Image.open(SHEETS+"elara.jpg").convert("RGB")).astype(np.float32)[r[1]:r[3],r[0]:r[2]]/255; b.at_own=np.stack([(b.XY[:,0]-r[0])/(r[2]-r[0]),(b.XY[:,1]-r[1])/(r[3]-r[1])],1); b.shine=0.3; b.weave=0.25
def show(p,out,views=("front",35,90,180,-90),scale=None,size=(330,720),top=None,photo=True,bg=0.86):
    """beside the photographs, in their own pose"""
    P=np.concatenate([c.P for c in p.parts]); N=np.concatenate([c.N for c in p.parts]); U=np.concatenate([c.at for c in p.parts]); F=[];n=0
    for c in p.parts: F.append(c.F+n); n+=len(c.P)
    F=np.concatenate(F); tex=np.clip(p.tex,0,1)**1.0; sc=scale or 1/p.s; o=[]; cy=p.y(top+size[1]/2/(sc*p.s)) if top is not None else 0.92
    b=p.b; hands=np.zeros(0,int); heads=np.where(b.hw[b.F].min(1)>0.4)[0]; bare=b.F[np.r_[hands,heads]]; P=np.vstack([P,p.Q]); N=np.vstack([N,normals(p.Q,b.F)]); U=np.vstack([U,np.zeros((len(p.Q),2))]); n0=n; col=None
    for v in views:
        im,t,ba,uv=r3d.shot(P,np.vstack([F,bare+n0]),N,v,size,np.array([0,cy,0.02]),sc,uv=U,tex=tex,light=(0.3,0.6,0.75),amb=0.72,bg=bg); sk=t>=len(F); im[sk]=(im[sk]*0+np.array([205,160,138])).astype(np.uint8); o.append(im)
        if photo and v in("front",180,90,-90):
            w={"front":"front",180:"back",90:"left",-90:"right"}[v]; k=sc*p.s; c0=p.cx[w]; A=np.array([[k,0,size[0]/2-c0*k],[0,k,size[1]/2-p.row(cy)*k]]); o.append(cv2.warpAffine(p.img,A,size,flags=cv2.INTER_CUBIC,borderValue=(220,220,220)))
    Image.fromarray(np.hstack(o)).save(out,quality=88)
TEX='''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
process/fix_alpha_border=true
process/size_limit=0
detect_3d/compress_to=0
'''
def thin(V,N,U,F,W,ratio):
    """the same surface with fewer triangles (Blender's decimate), texture places and bone weights carried along"""
    import bpy
    key=weld(V); n=key.max()+1; first=np.zeros(n,int); first[key]=np.arange(len(V)); me=bpy.data.meshes.new("t"); T=key[F]; ok=(T[:,0]!=T[:,1])&(T[:,1]!=T[:,2])&(T[:,0]!=T[:,2]); T,F=T[ok],F[ok]; me.from_pydata(V[first].tolist(),[],T.tolist()); 
    lay=me.uv_layers.new(name="u"); co=np.zeros(len(me.loops)*2,np.float32)
    want={}
    for t,f in zip(T,F): want.setdefault(tuple(sorted(t.tolist())),dict(zip(t.tolist(),f.tolist())))
    for q in me.polygons:
        m=want[tuple(sorted(q.vertices))]
        for li,v in zip(q.loop_indices,q.vertices): co[2*li:2*li+2]=U[m[v]]
    lay.data.foreach_set("uv",co); ob=bpy.data.objects.new("t",me); bpy.context.scene.collection.objects.link(ob); used=np.where(W.max(0)>0.02)[0]; gs={j:ob.vertex_groups.new(name=str(j)) for j in used}; Wf=W[first]
    for j in used:
        for i in np.where(Wf[:,j]>0.01)[0]: gs[j].add([int(i)],float(Wf[i,j]),"REPLACE")
    mod=ob.modifiers.new("d","DECIMATE"); mod.ratio=ratio; dg=bpy.context.evaluated_depsgraph_get(); ev=ob.evaluated_get(dg); m2=ev.to_mesh(); m2.calc_loop_triangles(); P=np.array([v.co[:] for v in m2.vertices]); W2=np.zeros((len(P),W.shape[1]))
    for v in m2.vertices:
        for g in v.groups: W2[v.index,used[g.group]]=g.weight
    W2/=np.maximum(W2.sum(1,keepdims=True),1e-6); uv=np.array([d.uv[:] for d in m2.uv_layers[0].data]); tl=np.array([t.loops[:] for t in m2.loop_triangles]); lv=np.array([l.vertex_index for l in m2.loops]); q=np.concatenate([lv[:,None],np.round(uv*4096)],1); _,ix,inv=np.unique(q,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); F2=inv[tl]; V2=P[lv[ix]]; U2=uv[ix]; W2=W2[lv[ix]]; N2=normals(V2,F2,weld(V2)); near=cKDTree(V).query(V2)[1]; bad=(N2*N[near]).sum(1)<-0.2; N2[bad]*=-1; ev.to_mesh_clear(); bpy.data.objects.remove(ob); bpy.data.meshes.remove(me); return V2,N2,U2,F2,W2
def upright(V,N,F):
    """no normal of nothing (a phone paints black round it): such a point takes that of its largest face"""
    n=np.linalg.norm(N,axis=1); bad=~(n>0.5)
    if not bad.any(): return N
    c=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); a=np.linalg.norm(c,axis=1); o=np.argsort(a); best=np.tile([0,1.0,0],(len(V),1))
    for k in range(3): best[F[o,k]]=c[o]/np.maximum(a[o],1e-12)[:,None]
    print("   %d points had no normal"%bad.sum()); return np.where(bad[:,None],best,N)
def write(p,path,bare=True,slots=False,pictures=True):
    """the pieces stood up in the game's rest pose. bare: the skin that shows (forearms, hands), cut at p.sleeve"""
    b=p.b; M={}; groups={}
    for c in p.parts: groups.setdefault(c.slot if slots else "cloth",[]).append(c)
    for g,cs in groups.items():
        V=[];N=[];U=[];F=[];W=[];n=0
        for c in cs:
            w=c.W if c.W is not None else (rigid(p,len(c.P),**c.bones) if isinstance(getattr(c,"bones",None),dict) else carried(p,c.P,getattr(c,"bones",None),getattr(c,"near",6))); w=w/w.sum(1,keepdims=True); R,A=stand(p,c.P,w); m=np.linalg.solve(A,c.N[...,None])[...,0]; m/=np.maximum(np.linalg.norm(m,axis=1,keepdims=True),1e-9); V.append(R);N.append(m);U.append(c.at);F.append(c.F+n);W.append(w);n+=len(R)
        M[p.name+"_"+g]=tuple(np.concatenate(x) for x in(V,N,U,F,W))
        if getattr(p,"ratio",None): M[p.name+"_"+g]=thin(*M[p.name+"_"+g],p.ratio)
        V_,N_,U_,F_,W_=M[p.name+"_"+g]; M[p.name+"_"+g]=(V_,upright(V_,N_,F_),U_,F_,W_)
    names=b.names; out={}
    for k,(V,N,U,F,W) in M.items():
        out[k]=(V,N,U,F,[{names[j]:float(x) for j,x in enumerate(r) if x>0.02} for r in W]); print("  ",k,len(V),"points",len(F),"triangles")
    ap.Kit(b.sex).write(path+".glb",out); import os
    if not os.path.exists(path+".glb.import"): open(path+".glb.import","w").write(ap.IMPORT)
    if not pictures: return
    for e in(".jpg","_normal.png","_mask.png"):
        if not os.path.exists(path+e+".import"): open(path+e+".import","w").write(TEX)
    Image.fromarray((np.clip(p.tex,0,1)*255).astype(np.uint8)).save(path+".jpg",quality=93,subsampling=0); Image.fromarray(((p.nrm*0.5+0.5)*255).astype(np.uint8)).save(path+"_normal.png"); Image.fromarray((np.clip(p.mask,0,1)*255).astype(np.uint8)).save(path+"_mask.png")
