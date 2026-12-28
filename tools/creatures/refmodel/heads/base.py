import sys, paths
import numpy as np, faces, r3d, lm, cv2
from PIL import Image
def head(model):
    b=faces.load_body(model)
    hf=b["F"][(b["hw"][b["F"]]>0.15).all(1)]
    keep,inv=np.unique(hf,return_inverse=True)
    H=dict(P=b["P"][keep],N=b["N"][keep],UV=b["UV"][keep],F=inv.reshape(-1,3),hw=b["hw"][keep],idx=keep,eyes=b["eyes"],tex=b["tex"],model=model,body=b)
    return H
if __name__=="__main__":
    out=[]
    for m in ("male","female"):
        H=head(m); c=np.array([0,1.69 if m=="male" else 1.655,0.0])
        N=H["N"]
        for v in ("front","side",35):
            im,t,b,_=r3d.shot(H["P"],H["F"],N,v,(520,560),c,1750,uv=H["UV"],tex=H["tex"]); out.append(im)
            im,t,b,_=r3d.shot(H["P"],H["F"],N,v,(520,560),c,1750); out.append(im)
    Image.fromarray(np.vstack([np.hstack(out[:6]),np.hstack(out[6:])])).save('/tmp/a.jpg',quality=85)
