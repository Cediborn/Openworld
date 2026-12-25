"""The game's body in numbers: skin, bones, weights; and how to stand it as the photographs stand."""
import sys, json, paths
import numpy as np, faces
CHAR=faces.CHAR
class Bones: pass
_c={}
def load(sex):
    if sex in _c: return _c[sex]
    b=Bones(); d=faces.load_body(sex); b.P,b.N,b.UV,b.F,b.hw,b.tex,b.eyes=d["P"].astype(float),d["N"].astype(float),d["UV"].astype(float),d["F"].astype(int),d["hw"],d["tex"],d["eyes"]
    path=CHAR/f"Superhero_{'Male' if sex=='male' else 'Female'}_FullBody.gltf"; g=json.loads(path.read_text()); buf=(path.parent/g["buffers"][0]["uri"]).read_bytes()
    def acc(i):
        a=g["accessors"][i]; bv=g["bufferViews"][a["bufferView"]]; n={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]; dt={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8}[a["componentType"]]
        off=bv.get("byteOffset",0)+a.get("byteOffset",0); return np.frombuffer(buf,dt,a["count"]*n,off).reshape(-1,n)
    node=next(n for n in g["nodes"] if "mesh" in n and n["name"].lower().startswith("superhero")); sk=g["skins"][node["skin"]]; at=g["meshes"][node["mesh"]]["primitives"][0]["attributes"]
    b.names=[g["nodes"][j]["name"] for j in sk["joints"]]; J=acc(at["JOINTS_0"]).astype(int); W=acc(at["WEIGHTS_0"]).astype(float)
    b.W=np.zeros((len(b.P),len(b.names))); np.add.at(b.W,(np.arange(len(b.P))[:,None],J),W); b.W/=np.maximum(b.W.sum(1,keepdims=True),1e-9)
    par={c:i for i,n in enumerate(g["nodes"]) for c in n.get("children",[])}; loc={}
    ibm=acc(sk["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1); 
    # rest places, in the axes of the mesh as faces.load_body gives it
    M=np.linalg.inv(ibm); mw=faces._node_world(g,g["nodes"].index(node),par); b.J=np.array([(mw@m)[:3,3] for m in M]) if False else np.array([m[:3,3] for m in M])
    b.parent=[]
    for j in sk["joints"]:
        p=par.get(j); 
        while p is not None and p not in sk["joints"]: p=par.get(p)
        b.parent.append(sk["joints"].index(p) if p is not None else -1)
    b.at={n:b.J[i] for i,n in enumerate(b.names)}; b.i={n:i for i,n in enumerate(b.names)}; b.sex=sex; _c[sex]=b; return b
def rot(axis,deg):
    a=np.radians(deg); c,s=np.cos(a),np.sin(a); x,y,z=np.array(axis,float)/np.linalg.norm(axis)
    return np.array([[c+x*x*(1-c),x*y*(1-c)-z*s,x*z*(1-c)+y*s],[y*x*(1-c)+z*s,c+y*y*(1-c),y*z*(1-c)-x*s],[z*x*(1-c)-y*s,z*y*(1-c)+x*s,c+z*z*(1-c)]])
def frames(b,turn):
    """turn: {bone: 3x3 about its own joint, in the world's axes}. Returns (R, t) per bone."""
    R=[None]*len(b.names); T=[None]*len(b.names)
    def do(i):
        if R[i] is not None: return
        p=b.parent[i]
        if p<0: r0,t0=np.eye(3),np.zeros(3)
        else: do(p); r0,t0=R[p],T[p]
        q=turn.get(b.names[i]); j=b.J[i]
        r1=r0 if q is None else r0@q; R[i]=r1; T[i]=(r0@j+t0)-r1@j
    for i in range(len(b.names)): do(i)
    return np.array(R),np.array(T)
def skin(P,W,fr): R,T=fr; return np.einsum('nb,nbk->nk',W,np.einsum('bkj,nj->nbk',R,P)+T[None])
def arms_down(b,down=78,bend=6,fwd=0):
    t={}
    for s,k in (("_l",-1),("_r",1)):
        t["upperarm"+s]=rot((0,1,0),0)@rot((0,0,1),k*down); t["lowerarm"+s]=rot((0,1,0),k*bend)
    return t
if __name__=="__main__":
    for m in ("male","female"):
        b=load(m); print(m,{k:b.at[k].round(3).tolist() for k in ("pelvis","spine_01","spine_02","spine_03","neck_01","Head","clavicle_l","upperarm_l","lowerarm_l","hand_l","thigh_l","calf_l","foot_l","ball_l")})
        print(b.names)
