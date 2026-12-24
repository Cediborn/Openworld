import sys, os, json, paths
import numpy as np, cv2, faces, r3d
from PIL import Image
from scipy.spatial import cKDTree
import fithead as fh, bakehead as bh, hairshell as hs, dress as dr, bake2, eyes as ey_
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
"kaizen":(0.20,0.13,0.09),"kage":(0.19,0.125,0.09),"hisato":(0.21,0.14,0.10),"isolde":(0.42,0.50,0.46)}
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
    c=np.array(IRIS[n]) if n in IRIS else np.clip(np.median(np.vstack(cols),0)*1.55+0.02,0,1)
    S=256; yy,xx=np.mgrid[0:S,0:S]; x=(xx+0.5)/S-0.496; y=(yy+0.5)/S-0.501; r=np.hypot(x,y); a=np.arctan2(y,x); rng=np.random.default_rng(4)
    white=np.array([0.60,0.575,0.55]); im=np.ones((S,S,3))*white
    red=np.clip((r-iris_uv*1.25)/0.10,0,1)[...,None]; im=im*(1-red*0.45)+np.array([0.62,0.33,0.29])*red*0.45
    t=r/iris_uv; fib=np.interp(np.mod(a,2*np.pi)*40/np.pi,np.arange(81),np.r_[rng.random(80),0][:81])*0.5+0.5*np.interp(np.mod(a,2*np.pi)*90/np.pi,np.arange(181),rng.random(181)); fib=0.72+0.5*fib
    iris=c[None,None]*fib[...,None]*(1.15-0.35*t[...,None]); warm=np.clip(1-np.abs(t-0.45)/0.22,0,1)[...,None]; iris=iris*(1-0.35*warm)+np.array([0.42,0.27,0.13])*0.35*warm
    ring=np.clip((t-0.80)/0.2,0,1)[...,None]; iris=iris*(1-0.72*ring); pup=np.clip((0.40-t)/0.05,0,1)[...,None]; iris=iris*(1-pup)+0.012*pup
    k=np.clip((1.02-t)/0.05,0,1)[...,None]; im=im*(1-k)+iris*k
    shade=np.clip(0.55+(y+0.055)/0.085,0.42,1.0)[...,None]; im=im*shade      # under the upper lid
    return (np.clip(im,0,1)*255).astype(np.uint8), c
def write(n):
    import armour_paint as ap
    model=fh.MODEL[n]; r=bake2.bake(n); H=r["w"]["H"]; Q,F0=r["head"]; uvn=r["newuv"]
    top=max(uvn[np.unique(F0),1].max(),0.5); Hpx=int(np.ceil((top*1024+4)/32)*32); k=1024/Hpx
    body=skinweights(model); W=[body[i] for i in H["idx"]]
    u,inv=np.unique(F0,return_inverse=True); f=inv.reshape(-1,3); key=np.unique(H["P"].round(5),axis=0,return_inverse=True)[1].ravel(); N=r["smoothN"](Q,H["F"],key)
    flip=lambda uv: np.stack([uv[:,0],uv[:,1]*k],1)
    M={n+"_head":(Q[u],N[u],flip(uvn[u]),f,[W[i] for i in u])}
    # the hair: once divided is enough for the outline
    d=dr.dress(n,times=1); g=bh.islands(F0,len(Q)); ids=np.unique(F0); uvd=np.zeros_like(d["uv0"])
    for i in np.unique(g[ids]):
        p=ids[g[ids]==i]; X=np.linalg.lstsq(np.hstack([H["UV"][p],np.ones((len(p),1))]),uvn[p],rcond=None)[0]; s=d["isl"]==i; uvd[s]=np.hstack([d["uv0"][s],np.ones((s.sum(),1))])@X
    fh_=d["F"][(d["W"][d["F"]]>0.001).any(1)]; Nd=d["smoothN"](d["Pd"],d["F"],d["key"]); u,inv=np.unique(fh_,return_inverse=True); near=cKDTree(H["P"]).query(d["base"][u])[1]
    M[n+"_hair"]=(d["Pd"][u]+Nd[u]*0.0004,Nd[u],flip(uvd[u]),inv.reshape(-1,3),[W[i] for i in near])
    P,En,Euv,Ef=ey_.load(model); P=P.copy()
    for sd in (-1,1): P[P[:,0]*sd>0]+=r["w"]["eyemove"][sd]
    M[n+"_eyes"]=(P,En,Euv,Ef,[{"Head":1.0}]*len(P))
    ap.Kit(model).write(OUT+n+".glb",M); open(OUT+n+".glb.import","w").write(ap.IMPORT) if not os.path.exists(OUT+n+".glb.import") else None
    img=(np.clip(r["img"][:Hpx],0,1)*255).astype(np.uint8); Image.fromarray(img).save(OUT+n+".jpg",quality=93,subsampling=0)
    nr=r["nrm"][:Hpx]; Image.fromarray(((nr*0.5+0.5)*255).astype(np.uint8)).save(OUT+n+"_normal.png")
    e,c=eye_picture(n,0.088 if model=="male" else 0.084); Image.fromarray(e).save(OUT+n+"_eye.png")
    print(n,"sheet",1024,"x",Hpx,"tris",{k_:len(v[3]) for k_,v in M.items()},"iris",c.round(2)); return r
if __name__=="__main__":
    for n in sys.argv[1:] or list(hs.NAPE): write(n)
