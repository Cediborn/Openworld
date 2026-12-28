import sys, os, json, paths
import numpy as np, cv2, faces, r3d
from PIL import Image
from scipy.spatial import cKDTree
import fithead as fh, bakehead as bh, hairshell as hs, dress as dr, bake2, eyes as ey_, life, strands, tied
OUT=paths.GAME+'assets/character/heads/'; os.makedirs(OUT,exist_ok=True)
def skinweights(model):
    path=faces.CHAR/f"Superhero_{'Male' if model=='male' else 'Female'}_FullBody.gltf"; g=json.loads(path.read_text()); buf=(path.parent/g["buffers"][0]["uri"]).read_bytes()
    def acc(i):
        a=g["accessors"][i]; bv=g["bufferViews"][a["bufferView"]]; n={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]; dt={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8}[a["componentType"]]
        off=bv.get("byteOffset",0)+a.get("byteOffset",0); return np.frombuffer(buf,dt,a["count"]*n,off).reshape(-1,n)
    node=next(n for n in g["nodes"] if "mesh" in n and n["name"].lower().startswith("superhero")); pr=g["meshes"][node["mesh"]]["primitives"][0]["attributes"]; J=acc(pr["JOINTS_0"]).astype(int); W=acc(pr["WEIGHTS_0"]).astype(float); names=[g["nodes"][j]["name"] for j in g["skins"][node["skin"]]["joints"]]
    return [{names[j]:w for j,w in zip(a,b) if w>0.01} for a,b in zip(J,W)]
# the colours of their eyes, by eye: the photographs are too small to tell
IRIS={"elara":(0.36,0.40,0.26),"maelis_caldor":(0.38,0.45,0.36),"odran_valcourt":(0.36,0.45,0.55),"aldric":(0.36,0.26,0.18),"rowan":(0.38,0.29,0.17),
"hero":(0.34,0.36,0.30),"male_lead":(0.36,0.40,0.38),"female_lead":(0.36,0.42,0.42),"villager_man":(0.38,0.42,0.40),"villager_woman":(0.34,0.36,0.30),"noble":(0.32,0.24,0.15),"red_guard":(0.34,0.34,0.26),"brannoc":(0.38,0.44,0.48),"haldor":(0.36,0.44,0.50),"rook":(0.32,0.24,0.15),"varo":(0.34,0.34,0.27),"iron_lotus":(0.20,0.13,0.09),"osei":(0.17,0.10,0.07),"asare":(0.17,0.10,0.07),"vaelith_child":(0.36,0.40,0.42),"kessa":(0.34,0.44,0.30),"mei_lin":(0.20,0.13,0.09),
"osei":(0.19,0.115,0.075),"asare":(0.17,0.105,0.07),"vaelith_child":(0.40,0.47,0.38),"vaelith_man":(0.54,0.60,0.45),"boadu":(0.20,0.13,0.09),"soneri":(0.24,0.15,0.09),"kaizen":(0.20,0.13,0.09),"kage":(0.19,0.125,0.09),"hisato":(0.21,0.14,0.10),"isolde":(0.42,0.50,0.46),"shiori":(0.19,0.125,0.095)}
def eye_picture(n,iris_uv):
    """an eye ball's sheet: the iris in the colour it has in the photograph, veins, the shade of the lid"""
    w=fh.solve(n,False); f=w["front"].astype(np.float32)/255; L=w["L"]; cols=[]
    d=np.linalg.norm(L[263,:2]-L[33,:2]); r=d*0.060
    for a,b,u,l in ((33,133,159,145),(263,362,386,374)):
        c=L[[a,b,u,l],:2].mean(0); g=cv2.cvtColor(f,cv2.COLOR_RGB2GRAY); best=None
        for dy in np.arange(-3,3.1,1):          # the iris: the darkest disc near the middle of the opening
            for dx in np.arange(-6,6.1,1):
                yy,xx=np.mgrid[int(c[1]+dy-r):int(c[1]+dy+r)+1,int(c[0]+dx-r):int(c[0]+dx+r)+1]; m=np.hypot(xx-c[0]-dx,yy-c[1]-dy)<r*0.8; v=g[yy,xx][m].mean()
                if best is None or v<best[0]: best=(v,c[0]+dx,c[1]+dy)
        _,cx,cy=best; yy,xx=np.mgrid[int(cy-r):int(cy+r)+1,int(cx-r):int(cx+r)+1]; q=np.hypot(xx-cx,yy-cy); m=(q>r*0.45)&(q<r*0.85)&(yy>cy-r*0.35); cols.append(f[yy,xx][m])
    c=np.array(IRIS[fh.prof.SAME.get(n,n)]) if fh.prof.SAME.get(n,n) in IRIS else np.clip(np.median(np.vstack(cols),0)*1.55+0.02,0,1)
    import mix
    if mix.PEOPLE.get(n,{}).get("iris"): c=np.array(mix.PEOPLE[n]["iris"])
    S=256; yy,xx=np.mgrid[0:S,0:S]; x=(xx+0.5)/S-0.496; y=(yy+0.5)/S-0.501; r=np.hypot(x,y); a=np.arctan2(y,x); rng=np.random.default_rng(4)
    white=np.array([0.66,0.635,0.61]); im=np.ones((S,S,3))*white
    red=np.clip((r-iris_uv*1.25)/0.10,0,1)[...,None]; im=im*(1-red*0.45)+np.array([0.62,0.33,0.29])*red*0.45
    t=r/iris_uv; fib=np.interp(np.mod(a,2*np.pi)*40/np.pi,np.arange(81),np.r_[rng.random(80),0][:81])*0.5+0.5*np.interp(np.mod(a,2*np.pi)*90/np.pi,np.arange(181),rng.random(181)); fib=0.72+0.5*fib
    iris=c[None,None]*0.72*fib[...,None]*(1.15-0.35*t[...,None]); warm=np.clip(1-np.abs(t-0.45)/0.22,0,1)[...,None]; iris=iris*(1-0.35*warm)+np.array([0.42,0.27,0.13])*0.35*warm
    ring=np.clip((t-0.80)/0.2,0,1)[...,None]; iris=iris*(1-0.72*ring); pup=np.clip((0.40-t)/0.05,0,1)[...,None]; iris=iris*(1-pup)+0.012*pup
    k=np.clip((1.02-t)/0.05,0,1)[...,None]; im=im*(1-k)+iris*k
    shade=np.clip(0.55+(y+0.055)/0.085,0.42,1.0)[...,None]; im=im*shade      # under the upper lid
    return (np.clip(im,0,1)*255).astype(np.uint8), c
def write(n):
    import armour_paint as ap, mix, firm
    model=fh.MODEL[n]; r=bake2.bake(n); mix.tone(n,r); w=r["w"]; H=w["H"]; Q,F0=r["head"]; uvn=r["newuv"]
    top=max(uvn[np.unique(F0),1].max(),0.5); Hpx=int(np.ceil((top*1024+4)/32)*32); k=1024/Hpx
    body=skinweights(model); W=[firm.hold(body[i]) for i in H["idx"]]; bones=sorted({b for d in W for b in d}); at={b:i for i,b in enumerate(bones)}; Wm=np.zeros((len(W),len(bones)))
    for i,d in enumerate(W):
        for b,x in d.items(): Wm[i,at[b]]=x
    back=lambda M: [{bones[j]:float(x) for j,x in enumerate(q) if x>0.01} for q in M/np.maximum(M.sum(1,keepdims=True),1e-9)]
    rows0=Hpx; Hpx+=tied.BAND if tied.has(n) else 0; k=1024/Hpx          # (hair that is tied up is painted from a band under the rest)
    flip=lambda uv: np.stack([uv[:,0],uv[:,1]*k],1)
    # the skin: split in four where it is seen, with everything it can do
    D=life.shapes(w); key=w["net"].key; N0=r["smoothN"](Q,H["F"],key); seen=(r["under"][F0]<0.6).any(1); P2,F2,U2,W2,*M2=life.split(Q,N0,F0[seen],uvn,Wm,*[D[x] for x in life.SHAPES]); F2=np.vstack([F2,F0[~seen]]); u,inv=np.unique(F2,return_inverse=True); f=inv.reshape(-1,3); P2,U2,W2=P2[u],U2[u],W2[u]; M2=[m[u] for m in M2];
    for sd in (-1,1):          # no eye shows through its own lids
        L=w["lids"][sd]; v=P2-L["c"]; dd=np.linalg.norm(v,axis=1); m=(dd<L["r"]+0.0010)&(v[:,2]>0.22*L["r"]); P2[m]=L["c"]+v[m]/dd[m,None]*(L["r"]+0.0010)
    k2=life.weld(P2); N2=life.smooth_normals(P2,f,k2)
    morphs={x:(m,life.smooth_normals(P2+m,f,k2)-N2) for x,m in zip(life.SHAPES,M2)}
    M={n+"_head":(P2,N2,flip(U2),f,back(W2),{"morphs":morphs})}
    # the hair: once divided is enough for the outline
    d=dr.dress(n,times=1); g=bh.islands(F0,len(Q)); ids=np.unique(F0); uvd=np.zeros_like(d["uv0"])
    for i in np.unique(g[ids]):
        p=ids[g[ids]==i]; X=np.linalg.lstsq(np.hstack([H["UV"][p],np.ones((len(p),1))]),uvn[p],rcond=None)[0]; s=d["isl"]==i; uvd[s]=np.hstack([d["uv0"][s],np.ones((s.sum(),1))])@X
    fh_=d["F"][(d["W"][d["F"]]>0.001).any(1)]; Nd=d["smoothN"](d["Pd"],d["F"],d["key"]); u,inv=np.unique(fh_,return_inverse=True); near=cKDTree(H["P"]).query(d["base"][u])[1]
    hh=np.clip(d["h"][u],0,1)
    if n in dr.SHORN:          # (on dark skin a hairline that is half lit as hair shows as a pale band)
        k_=dr.step(0.38,0.62,d["h"][u])[:,None]; Nb=d["smoothN"](d["P"],d["F"],d["key"])[u]; Nd=Nd.copy(); Nd[u]=Nb*(1-k_)+Nd[u]*k_; Nd[u]/=np.maximum(np.linalg.norm(Nd[u],axis=1,keepdims=True),1e-9); hh=k_[:,0]
    if fh.prof.SAME.get(n,n)=="villager_woman":          # (what the game dyes of it is the scarf, not the hair that shows under it)
        t_=r["img"][np.clip((uvd[u][:,1]*1024).astype(int),0,1023),np.clip((uvd[u][:,0]*1024).astype(int),0,1023)]; hh=hh*np.clip((t_.min(1)-0.40)/0.10,0,1)
    sink=np.interp(d["h"][u],[0.10,0.42],[-0.0011,0.0004]); M[n+"_hair"]=(d["Pd"][u]+Nd[u]*sink[:,None],Nd[u],flip(uvd[u]),inv.reshape(-1,3),[W[i] for i in near],{"color":np.stack([hh,hh,hh,np.ones(len(hh))],1)})      # (its edge is skin yet, and is lit as skin)
    P,En,Euv,Ef=ey_.load(model); P=P.copy()
    for sd in (-1,1): P[P[:,0]*sd>0]+=w["eyemove"][sd]
    Euv=Euv.copy(); k_=P[:,0]<0; Euv[k_,0]=2*0.496-Euv[k_,0]      # (the base model's right eye wears its picture mirrored: it would turn the other way)
    M[n+"_eyes"]=(P,En,Euv,Ef,[{"Head":1.0}]*len(P))
    # lashes and hair in strands: both off the one sheet (strands.png)
    dark=np.array([0.012,0.009,0.008]) if fh.prof.SAME.get(n,n) not in ("isolde","hisato","aldric","brannoc","boadu") else np.array([0.10,0.09,0.08]); w["blink_k"]=None; lp,lu,lf,lb=life.lashes(w,model); a,b=strands.LASH_UP,strands.LASH_LOW; upper=lu[:,0]<=1.0; bx=np.where(upper[:,None],[a],[b]).astype(float); luv=np.stack([(bx[:,0]+(lu[:,0]%1.0001)*bx[:,2])/strands.W,(bx[:,1]+(1-lu[:,1])*(bx[:,3]-2)+1)/strands.H],1); ln=np.tile([0,0.2,0.98],(len(lp),1))
    M[n+"_lashes"]=(lp,ln,luv,lf,[{"Head":1.0}]*len(lp),{"color":np.tile([*dark,0.0],(len(lp),1)),"morphs":{"blink":(lb,np.zeros_like(lb))}})
    tp,tc,tf,tj=life.teeth(w); tn=np.stack([tp[:,0]*18,np.zeros(len(tp)),np.ones(len(tp))],1); tn/=np.linalg.norm(tn,axis=1,keepdims=True); M[n+"_teeth"]=(tp,tn,np.zeros((len(tp),2)),tf,[{"Head":1.0}]*len(tp),{"color":tc,"morphs":{"open":(tj,np.zeros_like(tj))}})
    if n not in strands.NONE: sp,sn,su,sf,sc,sw=strands.grow(n,r,W); M[n+"_strands"]=(sp,sn,su,sf,sw,{"color":sc})
    if tied.has(n):
        (tp_,tn_,tu_,tf_),more=tied.make(n,r,rows0,Hpx); a=M[n+"_hair"]; q=len(a[0]); M[n+"_hair"]=(np.vstack([a[0],tp_]),np.vstack([a[1],tn_]),np.vstack([a[2],tu_]),np.vstack([a[3],tf_+q]),a[4]+tied.weights(tp_,w["ey"]),{"color":np.vstack([a[5]["color"],np.ones((len(tp_),4))])})
        if more and n+"_strands" in M: a=M[n+"_strands"]; q=len(a[0]); M[n+"_strands"]=(np.vstack([a[0],more[0]]),np.vstack([a[1],more[1]]),np.vstack([a[2],more[2]]),np.vstack([a[3],more[3]+q]),a[4]+tied.weights(more[0],w["ey"]),{"color":np.vstack([a[5]["color"],more[4]])})
    ap.Kit(model).write(OUT+n+".glb",M); open(OUT+n+".glb.import","w").write(ap.IMPORT) if not os.path.exists(OUT+n+".glb.import") else None
    sheet=np.clip(r["img"][:rows0],0,1); nr=r["nrm"][:rows0]
    if tied.has(n): cl=np.median(r["img"][(r["hm"]>0.95)&(r["img"].mean(2)>0.5)],0) if n in tied.SCARF else None; sheet=np.vstack([sheet,tied.band(n,r["pal"],cl)]); nr=np.vstack([nr,np.tile(np.array([0,0,1.0],np.float32),(tied.BAND,1024,1))])
    img=(sheet*255).astype(np.uint8); Image.fromarray(img).save(OUT+n+".jpg",quality=93,subsampling=0)
    Image.fromarray(((nr*0.5+0.5)*255).astype(np.uint8)).save(OUT+n+"_normal.png")
    e,c=eye_picture(n,0.088 if model=="male" else 0.084); Image.fromarray(e).save(OUT+n+"_eye.png")
    os.makedirs('/tmp/heads',exist_ok=True); l=mix.lin(r["pal"]); json.dump({"model":model,"skin":[round(float(x),3) for x in r["skin"]],"hair":[round(float(x),4) for x in l.mean(0)]},open('/tmp/heads/%s.json'%n,'w'))
    print(n,"sheet",1024,"x",Hpx,"tris",{k_:len(v[3]) for k_,v in M.items()},"iris",c.round(2)); return r
def index():
    """heads.json: what the game wants to know about each head: whose body it goes on, the colour of its skin (sRGB) and of its hair (as light)"""
    p=OUT+"heads.json"; d=json.load(open(p)) if os.path.exists(p) else {}
    for f in sorted(x for x in os.listdir('/tmp/heads') if x.endswith('.json')): d[f[:-5]]=json.load(open('/tmp/heads/'+f))
    open(p,"w").write("{\n"+",\n".join(' "%s": %s'%(k,json.dumps(d[k])) for k in sorted(d))+"\n}\n"); print(len(d),"heads in heads.json")
if __name__=="__main__":
    import mix; mix.register()
    if sys.argv[1:]==["index"]: index(); sys.exit()
    for n in sys.argv[1:] or list(hs.NAPE): write(n)
