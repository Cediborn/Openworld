import sys, paths
import numpy as np, json, faces
CHAR=faces.CHAR
def load(model):
    path=CHAR/f"Superhero_{'Male' if model=='male' else 'Female'}_FullBody.gltf"; g=json.loads(path.read_text()); buf=(path.parent/g["buffers"][0]["uri"]).read_bytes()
    def acc(i):
        a=g["accessors"][i]; bv=g["bufferViews"][a["bufferView"]]; n={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]; dt={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8}[a["componentType"]]
        off=bv.get("byteOffset",0)+a.get("byteOffset",0); return np.frombuffer(buf,dt,a["count"]*n,off).reshape(-1,n)
    par={}
    for i,n in enumerate(g["nodes"]):
        for c in n.get("children",[]): par[c]=i
    en=next(i for i,n in enumerate(g["nodes"]) if "mesh" in n and n["name"]=="Eyes"); W=faces._node_world(g,en,par); pr=g["meshes"][g["nodes"][en]["mesh"]]["primitives"][0]; at=pr["attributes"]
    P=acc(at["POSITION"]).astype(float)@W[:3,:3].T+W[:3,3]; N=acc(at["NORMAL"]).astype(float)@W[:3,:3].T; UV=acc(at["TEXCOORD_0"]).astype(float); F=acc(pr["indices"]).astype(int).reshape(-1,3)
    return P,N/np.linalg.norm(N,axis=1,keepdims=True),UV,F
if __name__=="__main__":
    for m in ("male","female"):
        P,N,UV,F=load(m); print(m,len(P),len(F))
        for sd in (-1,1):
            k=P[:,0]*sd>0; p,u=P[k],UV[k]; c=(p.min(0)+p.max(0))/2; r=(p.max(0)-p.min(0))/2; print(" centre",c.round(4),"r",r.round(4))
            d=np.hypot(u[:,0]-.5,u[:,1]-.5); f=p[:,2]>c[2]; o=np.argsort(d[f])[:1]; i=np.where(f)[0][o][0]; print("  uv centre vertex at",(p[i]-c).round(4),"uv",u[i])
            for t in (0.03,0.07,0.105,0.15,0.2,0.3):
                j=np.where(f&(np.abs(d-t)<0.02))[0]; 
                if len(j): print("   uv r %.3f -> mm %.2f"%(d[j].mean(),(np.hypot(p[j,0]-p[i,0],p[j,1]-p[i,1])*1000).mean()), end="")
            print()
