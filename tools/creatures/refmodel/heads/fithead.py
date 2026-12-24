import sys, paths
import numpy as np, cv2, r3d, lm, prof, fit
from PIL import Image
from scipy.interpolate import RBFInterpolator
from scipy.spatial import cKDTree
MODEL={"rowan":"male","elara":"female","kaizen":"male","osei":"male","asare":"male","aldric":"male","vaelith_man":"male","vaelith_restored":"male","odran_valcourt":"male","maelis_caldor":"female",
"kage":"male","isolde":"female","hisato":"male"}
# side marks, panel px, facing right: ear top, ear bottom, ear rear, tragus, outer eye corner, mouth corner; and the
# row above which the outline is hair
SIDE={"rowan":((277,269),(307,375),(252,305),(303,330),(432,299),(452,417),236),
"elara":((322,238),(336,305),(303,260),(342,277),(442,250),(455,339),208),
"aldric":((292,231),(313,317),(268,257),(313,282),(418,249),(422,341),152),
"odran_valcourt":((280,240),(310,341),(256,270),(309,295),(437,265),(450,379),158),
"maelis_caldor":((296,251),(321,341),(268,275),(323,300),(451,267),(472,381),236),
"kaizen":((317,264),(335,358),(293,295),(340,314),(451,295),(468,402),262),
"kage":((303,219),(332,306),(282,241),(326,251),(435,231),(451,340),232),
"isolde":((275,277),(298,354),(250,303),(299,305),(426,266),(443,377),240),
"hisato":((288,256),(319,370),(261,298),(316,305),(427,285),(453,409),262)}
# how many degrees the "side" view is turned towards us (0: a true profile)
TURN={"kage":21,"isolde":11,"hisato":17}
# the same marks on the base heads: metres above the eye line, depth
EAR={"male":((0.0165,-0.013),(-0.049,-0.004),(-0.007,-0.032),(-0.014,0.001)),
"female":((0.014,-0.028),(-0.047,-0.014),(-0.009,-0.0435),(-0.014,-0.011))}
MID=[10,151,9,8,168,6,197,195,5,4,1,2,164,0,17,18,200,199,175,152]
def pairs(L):
    X=L[:,:2]-np.array([L[MID,0].mean(),0]); t=cKDTree(X); d,i=t.query(X*np.array([-1,1])); return i
def tps(A,D,X,smooth=0.0,neighbors=None):
    A,ui=np.unique(np.asarray(A).round(6),axis=0,return_index=True)
    return RBFInterpolator(A,np.asarray(D)[ui],kernel='thin_plate_spline',smoothing=smooth,neighbors=neighbors)(X)
def solve(n, verbose=True, sym=0.6):
    H=fit.basemarks(MODEL[n]); B=H["X"]; LB=H["L"]; eye=H["eyes"][:,1].mean()
    f,p,k=prof.panel(n); a,b=prof.EYES[n]
    L,conf=lm.run(f,(a[0]*k,a[1]*k),(b[0]*k,b[1]*k),passes=6); pr=pairs(LB)
    eb0=B[[33,133]].mean(0); eb1=B[[263,362]].mean(0); e0=L[[33,133],:2].mean(0); e1=L[[263,362],:2].mean(0)
    s=np.linalg.norm(eb1-eb0)/np.linalg.norm(e1-e0); mid=(e0+e1)/2; ang=np.arctan2(e1[1]-e0[1],e1[0]-e0[0])
    R=np.array([[np.cos(ang),np.sin(ang)],[-np.sin(ang),np.cos(ang)]]); ey=(eb0[1]+eb1[1])/2
    q=(L[:,:2]-mid)@R.T*s; T=np.zeros((468,3)); T[:,0]=q[:,0]; T[:,1]=ey-q[:,1]
    M=T.copy(); M[:,0]=-T[pr,0]; M[:,1]=T[pr,1]; T[:,:2]=T[:,:2]*(1-sym/2)+M[:,:2]*sym/2
    zb=-LB[:,2]/fit.SC; z=-L[:,2]*s; zs=(z+z[pr])/2; zbs=(zb+zb[pr])/2
    fb=np.polyfit(zbs,B[:,2],1); Z=np.polyval(fb,zs)+B[:,2]-np.polyval(fb,zbs)
    m,x=prof.silhouette(p); xs=x.astype(float)
    ft=L[4,1]*0.5+L[1,1]*0.5; r=np.arange(int(ft)-45,int(ft)+45); tip=r[np.argmax(xs[r])]; off=tip-ft
    nose_z=Z[[1,4]].mean(); S=SIDE[n]
    tc,ts=np.cos(np.radians(TURN.get(n,0))),np.sin(np.radians(TURN.get(n,0)))
    depth=lambda xpx,lat=0.0: nose_z+((xpx-xs[tip])*s+lat*ts)/tc
    high=lambda ypx: ey-(ypx-off-mid[1])*s
    pts=[]; val=[]
    for mm in MID:
        if mm in (152,175): continue
        yy=L[mm,1]+off
        if yy<S[6]: continue
        want=depth(np.interp(yy,np.arange(len(xs)),xs)); pts.append((0.0,T[mm,1])); val.append(want-Z[mm])
    for (px,py),(l1,l2),w in ((S[4],(33,263),0.0),(S[5],(61,291),0.0),(S[3],(234,454),0.006)):
        want=depth(px,abs(T[l1,0]))+w; pts.append((abs(T[l1,0]),(T[l1,1]+T[l2,1])/2)); val.append(want-(Z[l1]+Z[l2])/2)
    pts=np.array(pts); val=np.array(val)
    # both sides alike
    A=np.vstack([pts,pts[pts[:,0]>0]*[-1,1]]); V=np.concatenate([val,val[pts[:,0]>0]])
    dz=tps(A,V[:,None],T[:,:2],smooth=3e-6)[:,0]; T[:,2]=Z+np.clip(dz,-0.03,0.03)
    ear=[(high(py),depth(px,0.078)) for px,py in S[:4]]
    if verbose: print(n,"conf %.0f"%conf,"mm/px %.3f"%(s*1000),"off %.1f"%off,"move mean %.1f max %.1f mm"%(np.linalg.norm(T-B,axis=1).mean()*1000,np.linalg.norm(T-B,axis=1).max()*1000),
        "mid dz",(val[:-3]*1000).round(0),"eye %.0f mouth %.0f ear %.0f"%tuple(val[-3:]*1000), "eye row %.0f vs side"%(L[33,1]+off), S[4][1], "mouth %.0f"%(L[61,1]+off), S[5][1])
    return dict(turn=(tc,ts),H=H,L=L,T=T,s=s,mid=mid,R=R,front=f,side=p,smask=m,xs=xs,tip=tip,nose_z=nose_z,off=off,ear=ear,ey=ey)
def warp(n, verbose=True):
    w=solve(n,verbose); H=w["H"]; T=w["T"]; P=H["P"].copy(); hw=H["hw"]; B=H["X"]
    A=[]; D=[]
    use=[]
    for i in range(468):
        if all(np.linalg.norm(B[i]-B[j])>0.0022 for j in use): use.append(i)
    A.append(B[use]); D.append((T-B)[use])
    # ears: the mark on the mesh is the nearest vertex to it, both sides
    for (dy,z),(ty,tz) in zip(EAR[MODEL[n]],w["ear"]):
        c=np.where((P[:,0]<-0.07))[0]; i=c[np.argmin(np.hypot(P[c,1]-w["ey"]-dy,P[c,2]-z))]
        d=np.array([0,ty-P[i,1],tz-P[i,2]]); 
        for sd in (1,-1): A.append((P[i]*[sd,1,1])[None]); D.append(d[None])
        if verbose: print("   ear",(d*1000).round(1), end="")
    if verbose: print()
    # the back of the skull, the nape and the collar stay where they are
    tr=cKDTree(B); d,_=tr.query(P); still=((P[:,2]<-0.06)&(np.abs(P[:,0])<0.075))|(hw<0.6)|((P[:,1]>w["ey"]+0.085)&(P[:,2]<0.0)); idx=np.where(still)[0][::2]
    A.append(P[idx]); D.append(np.zeros((len(idx),3)))
    mv=tps(np.vstack(A),np.vstack(D),P,smooth=2e-6,neighbors=120)
    fade=np.clip((hw-0.55)/0.4,0,1); fade=fade*fade*(3-2*fade); Q=P+mv*fade[:,None]
    ey=H["eyes"].copy(); lid={-1:[33,133,159,145],1:[263,362,386,374]}; w["eyemove"]={}
    for sd in (-1,1):
        mv_=np.array([0,0,(T-B)[lid[sd],2].mean()]); w["eyemove"][sd]=mv_; ey[H["eyes"][:,0]*sd>0]+=mv_
    if verbose: print("   eyes forward %.1f %.1f mm"%(w["eyemove"][-1][2]*1000,w["eyemove"][1][2]*1000))
    for sd in (-1,1):
        e=ey[ey[:,0]*sd>0]; c=(e.min(0)+e.max(0))/2; r=(e.max(0)-e.min(0)).max()/2+0.0006
        v=Q-c; dd=np.linalg.norm(v,axis=1); near=(dd<r)&(dd>1e-6)&(v[:,2]>0); Q[near]=c+v[near]/dd[near,None]*r
    w["Q"]=Q; return w
def sheet(ids,out):
    rows=[]
    for n in ids:
        w=warp(n); H=w["H"]; N=r3d.normals(w["Q"],H["F"]); c=np.array([0,H["eyes"][:,1].mean()-0.035,0.0]); r=[]
        for v in ("front","side",35):
            im,t,_,_=r3d.shot(w["Q"],H["F"],N,v,(400,440),c,1500); r.append(im)
        f=w["front"]; g=w["s"]*1500; cy=w["mid"][1]+0.035/w["s"]
        A=np.array([[g,0,200-w["mid"][0]*g],[0,g,220-cy*g]]); r.insert(1,cv2.warpAffine(f,A,(400,440),flags=cv2.INTER_AREA,borderValue=(220,220,220)))
        A=np.array([[g,0,200+w["nose_z"]*1500-w["xs"][w["tip"]]*g],[0,g,220-(cy+w["off"])*g]]); ph=cv2.warpAffine(w["side"],A,(400,440),flags=cv2.INTER_AREA,borderValue=(220,220,220)); r.insert(3,ph)
        r.insert(4,(ph*0.5+r[2]*0.5).astype(np.uint8)); rows.append(np.hstack(r))
    Image.fromarray(np.vstack(rows)).save(out,quality=88)
if __name__=="__main__": sheet(sys.argv[1:] or ["rowan","elara","aldric","odran_valcourt","maelis_caldor"],'/tmp/a.jpg')
