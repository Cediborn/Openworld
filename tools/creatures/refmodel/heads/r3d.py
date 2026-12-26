import sys, paths
import numpy as np, raster
def normals(P,F):
    n=np.zeros_like(P); fn=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]])
    for k in range(3): np.add.at(n,F[:,k],fn)
    return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)
def shot(P,F,N,view,size,centre,scale,col=None,uv=None,tex=None,light=(0.35,0.5,0.8),bg=0.85,amb=0.45):
    """view: 'front' (+z towards us), 'side' (facing right: +z to the right), or yaw degrees."""
    if view=='front': yaw=0.0
    elif view=='side': yaw=-90.0
    else: yaw=float(view)
    a=np.radians(yaw); R=np.array([[np.cos(a),0,-np.sin(a)],[0,1,0],[np.sin(a),0,np.cos(a)]])
    Q=(P-centre)@R.T; M=N@R.T
    W,H=size
    u=W/2+Q[:,0]*scale; v=H/2-Q[:,1]*scale; d=-Q[:,2]
    z,t=raster.zbuf(np.stack([u,v,d],1),F,W,H)
    img=np.full((H,W,3),bg,np.float32); ys,xs=np.where(t>=0); tt=F[t[ys,xs]]
    A=np.stack([u[tt],v[tt]],-1); p=np.stack([xs+0.5,ys+0.5],1)
    v0=A[:,1]-A[:,0]; v1=A[:,2]-A[:,0]; v2=p-A[:,0]; den=v0[:,0]*v1[:,1]-v1[:,0]*v0[:,1]; den=np.where(np.abs(den)<1e-9,1e-9,den)
    b=(v2[:,0]*v1[:,1]-v1[:,0]*v2[:,1])/den; c=(v0[:,0]*v2[:,1]-v2[:,0]*v0[:,1])/den; w=np.stack([1-b-c,b,c],1)
    n=np.einsum('nk,nkj->nj',w,M[tt]); n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
    L=np.array(light,float); L/=np.linalg.norm(L); sh=amb+(1-amb)*np.clip(n@L,0,1)
    if tex is not None:
        q=np.einsum('nk,nkj->nj',w,uv[tt]); S=tex.shape[0]
        c3=tex[np.clip((q[:,1]*S).astype(int),0,S-1),np.clip((q[:,0]*S).astype(int),0,S-1)]
    elif col is not None: c3=np.einsum('nk,nkj->nj',w,col[tt])
    else: c3=np.full((len(ys),3),0.75)
    img[ys,xs]=c3*sh[:,None]
    bary=np.zeros((H,W,3),np.float32); bary[ys,xs]=w
    return (np.clip(img,0,1)*255).astype(np.uint8), t, bary, np.stack([u,v],1)
