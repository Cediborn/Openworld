import sys, paths
import numpy as np, cv2, r3d, raster, faces, prof
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
import fithead as fh, bakehead as bh, hairshell as hs, dress as dr
step=bh.step; sample=bh.sample; SIZE=1024
# hair whose colour the painted strands take too warm: (how much of its colour is kept, how much lighter)
HUSH={"isolde":(0.30,1.12),"brannoc":(0.35,1.05)}
# a turban is no hair. Whole figure's sheet: the middle of the head seen from behind, the row of the eyes, metres to a pixel
# short curls have no way they are combed: more of what the side photograph shows of them (a piece of it, in its pixels)
CURLS={"boadu":(672+214,128,672+308,212)}
CLOTH={"soneri":("soneri",846.5,241.0,0.00125)}
def cloth(n,P,M,sq,ch,col,seen,ey):
    """Behind, the turban as the picture of his back has it; where nobody looks, the colour next to it in long folds."""
    file,cx,cy,m=CLOTH[n]; im=np.asarray(Image.open(prof.D+file+'.jpg').convert('RGB')).astype(np.float32)/255; im=cv2.resize(im,None,fx=2576/im.shape[1],fy=2576/im.shape[1],interpolation=cv2.INTER_CUBIC)
    im=np.clip(im+0.7*(im-cv2.GaussianBlur(im,(0,0),1.6)),0,1)
    st=np.random.default_rng(5).permutation(np.where(seen)[0])[:5000]; dd,ii=cKDTree(P[st]).query(P,k=60); near=col[st][ii].mean(1)
    fold=np.sin(P[:,1]*150+P[:,0]*60+2.0*np.sin(P[:,0]*38+P[:,2]*30))*0.5+0.5; plain=near*(0.90+0.16*fold**1.5)[:,None]
    u=cx-P[:,0]/m; v=cy+(ey-P[:,1])/m; q=sample(im,u-0.5,v-0.5); isit=(q[:,0]-q[:,2]>0.22)          # (cloth, not the wall and not his neck)
    k=step(0.10,0.50,-M[:,2])*isit; both=(k>0.6)&(sq>0.6)
    if both.sum()>50: q=q*np.clip(np.median(col[both],0)/np.maximum(np.median(q[both],0),0.02),0.7,1.4)
    return sq*(1-k),q*k[:,None]+plain*(1-k)[:,None]
def bake(n):
    r=dr.dress(n); w=r["w"]; H=w["H"]; model=fh.MODEL[n]; ey=w["ey"]; s=w["s"]; L,T=w["L"],w["T"]; F=r["F"]; Pd=r["Pd"]; h=r["h"]
    # the sheet: laid out on the bare head's patches, looked up for the finer mesh through its old coordinates
    HF=H["F"][(H["hw"][H["F"]]>=bh.KEEP).all(1)]; newuv=bh.atlas(H,HF)
    # affine per patch
    g=bh.islands(HF,len(H["UV"])); lab={}; 
    from collections import defaultdict
    A=defaultdict(list)
    for i in np.unique(HF): A[g[i]].append(i)
    uv=np.zeros_like(r["uv0"])
    for k,ids in A.items():
        ids=np.array(ids); M=np.hstack([H["UV"][ids],np.ones((len(ids),1))]); X=np.linalg.lstsq(M,newuv[ids],rcond=None)[0]; sel=r["isl"]==k; uv[sel]=np.hstack([r["uv0"][sel],np.ones((sel.sum(),1))])@X
    N=r["smoothN"](Pd,F,r["key"])
    tid,ba=raster.uvfill(uv,F,SIZE); has=tid>=0; t=F[tid[has]]; b=ba[has]; I=lambda a: np.einsum('nk,nk...->n...',b,a[t])
    P=I(Pd); M=I(N); M/=np.linalg.norm(M,axis=1,keepdims=True); hh=I(h); base=I(r["base"])
    corr=fh.tps(T[:,:2],L[:,:2]-r["lin"](T[:,:2]),Pd[:,:2],smooth=1e-6,neighbors=60); dist=cKDTree(T[:,:2]).query(Pd[:,:2])[0]; corr*=np.clip(1-(dist-0.01)/0.03,0,1)[:,None]*(1-r["W"])[:,None]
    fu=r["lin"](Pd[:,:2])+corr; S=fh.SIDE[n]; ls=r["ls"]
    a=[]; d=[]
    for (px,py),(l1,l2) in ((S[4],(33,263)),(S[5],(61,291))):
        p=np.array([(T[l1,2]+T[l2,2])/2,(T[l1,1]+T[l2,1])/2]); a.append(p); d.append(np.array([px,py])-ls(p[None,0],p[None,1],abs(T[l1,0]))[0])
    Q=w["Q"]
    for (dy,z),(px,py) in zip(fh.EAR[model],S[:4]):
        c=np.where(H["P"][:,0]<-0.07)[0]; i=c[np.argmin(np.hypot(H["P"][c,1]-ey-dy,H["P"][c,2]-z))]; p=Q[i,[2,1]]; a.append(p); d.append(np.array([px,py])-ls(p[None,0],p[None,1],0.078)[0])
    for mm in (6,4,17,200): a.append(T[mm,[2,1]]); d.append(np.zeros(2))
    sc=fh.tps(np.array(a),np.array(d),Pd[:,[2,1]],smooth=1e-6); sc=np.clip(sc,-14,14)*(1-r["W"])[:,None]; tc,ts=w["turn"]; sa_=ls(Pd[:,2],Pd[:,1],-Pd[:,0])+sc; sb_=ls(Pd[:,2],Pd[:,1],Pd[:,0])+sc
    front,side=w["front"],w["side"]; fm=ndimage.distance_transform_edt(faces.cutout(front)); sm=ndimage.distance_transform_edt(w["smask"])
    hh2=step(0.35,0.75,hh); acc=[]; earT=dr.earish(base,ey,model)
    for img,px,depth,mask,ax in ((front,fu,-Pd[:,2],fm,2),(side,sa_,Pd[:,0]*tc-Pd[:,2]*ts,sm,0),(side,sb_,-Pd[:,0]*tc-Pd[:,2]*ts,sm,-1)):
        zb,_=raster.zbuf(np.stack([px[:,0],px[:,1],depth],1),F,img.shape[1],img.shape[0]); p=I(px); dd=I(depth)
        ui=np.clip(p[:,0].astype(int),0,img.shape[1]-1); vi=np.clip(p[:,1].astype(int),0,img.shape[0]-1); ok=(p[:,0]>1)&(p[:,0]<img.shape[1]-2)&(p[:,1]>1)&(p[:,1]<img.shape[0]-2); vis=ok&(dd<=zb[vi,ui]+0.006)
        nn_=M[:,2] if ax==2 else ((-M[:,0] if ax==0 else M[:,0])*tc+M[:,2]*ts); q=(step(0.22,0.62,nn_)*(1-hh2)+step(0.38,0.72,nn_)*hh2) if ax==2 else (step(0.18,0.55,nn_)*(1-hh2)+step(0.10,0.45,nn_)*hh2)
        if ax==2: q=q*(1-0.97*earT)
        acc.append([sample(img.astype(np.float32)/255,p[:,0]-0.5,p[:,1]-0.5),q*vis*np.clip((mask[vi,ui]-3)/5,0,1)])
    def calm(q):
        m=np.zeros((SIZE,SIZE),np.float32); m[has]=q; m[~has]=1.0; m=ndimage.minimum_filter(m,5); m[~has]=0; k_=has.astype(np.float32); return (cv2.GaussianBlur(m,(0,0),2.0)/np.maximum(cv2.GaussianBlur(k_,(0,0),2.0),1e-3))[has]
    wf,wa,wb=calm(acc[0][1]),calm(acc[1][1]),calm(acc[2][1]); f0,sa,sb=acc[0][0],acc[1][0],acc[2][0]
    def even(q,c):          # the side photograph's colour, brought to what the front one says next to here
        g=np.ones((len(P),3))
        for part,share in ((hh2<0.5,1.0),(hh2>=0.5,0.5)):
            both=part&(wf>0.2)&(q>0.2); r_=f0.mean(1)/np.maximum(c.mean(1),0.02); both&=(r_>0.62)&(r_<1.6)
            
            if both.sum()<80: continue
            rat=np.clip(cv2.blur(f0[both].reshape(-1,1,3).astype(np.float32),(1,1)).reshape(-1,3)/np.maximum(c[both],0.02),0.5,2.0); glob=np.median(rat,0); X_=P[both]; o_=np.random.default_rng(3).permutation(len(X_))[:6000]; t_=cKDTree(X_[o_]); idx=np.where(part)[0]; dd_,ii_=t_.query(P[idx],k=min(160,len(o_)))
            loc=np.median(rat[o_][ii_],1); near_=np.exp(-(dd_.mean(1)/0.030)**2)[:,None]; lum_=np.clip(loc.mean(1)/glob.mean(),0.75,1.33)[:,None]; g[idx]=(glob*(lum_*near_+(1-near_)))**share
        return g
    ga,gb=even(wa,sa),even(wb,sb); sa=sa*ga; sb=sb*gb
    k=1-(0.93-0.45*hh2)*wf; ww=np.stack([wf,wa*k,wb*k],1); tot=ww.sum(1); col=(f0*ww[:,:1]+sa*ww[:,1:2]+sb*ww[:,2:3])/np.maximum(tot,1e-6)[:,None]
    # --- hair where neither photograph looks: the side of the head again, folded over
    C=r["C"]; hairy=step(0.35,0.75,hh)
    sq=np.clip(np.maximum(wf*step(0.42,0.78,M[:,2])*step(0.3,0.6,r["hf"][np.clip(I(fu)[:,1].astype(int),0,front.shape[0]-1),np.clip(I(fu)[:,0].astype(int),0,front.shape[1]-1)]),np.maximum(wa,wb)*step(0.30,0.62,np.abs(M[:,0]))),0,1)
    # strands painted along the way the hair is combed: out from the crown, or in to where it is tied
    pole=hs.POLE[n]; ax_=np.array(pole[1])-C if pole[0]=="to" else np.array([0,np.sin(np.radians(pole[1])),-np.cos(np.radians(pole[1]))]); ax_=ax_/np.linalg.norm(ax_)
    e=P-C; Rm=np.linalg.norm(e,axis=1); e/=Rm[:,None]; u_=np.cross(ax_,[1.0,0,0]); u_/=np.linalg.norm(u_); v_=np.cross(ax_,u_); dist=np.arccos(np.clip(e@ax_,-1,1)); turn=np.arctan2(e@v_,e@u_)
    along=dist*0.105; thin=np.clip(np.sin(dist),0.03,1); lev=-np.log2(thin); l0=np.floor(lev); fr=lev-l0
    def noise(f,fl,seed,shift=0.0):
        g_=np.random.default_rng(seed).random((256,1024)).astype(np.float32); o_=[]
        for q_ in (l0,l0+1): o_.append(sample(g_,np.mod((turn*0.105+shift)*f/2**q_,1000)+8,np.mod(along*fl,236)+8,cv2.INTER_CUBIC)[:,0])
        return o_[0]*(1-fr)+o_[1]*fr
    wob=((noise(45,22,1)-0.5)*0.014+(noise(130,30,2)-0.5)*0.006)/thin
    v=0.13*noise(1500,16,3,wob)+0.27*noise(800,14,4,wob)+0.32*noise(330,14,5,wob)+0.28*noise(110,12,6,wob); v=(v-v.mean())/v.std(); v=np.clip(0.5+v*0.155,0,1)
    seen=(hairy>0.9)&(sq>0.7); pc=col[seen]; lu=pc.mean(1); o_=np.argsort(lu); q_=np.linspace(0.04,0.96,24); pal=np.array([pc[o_][int(a*len(o_)):int(a*len(o_))+max(40,len(o_)//50)].mean(0) for a in q_-0.03])
    if n in HUSH: g_,b_=HUSH[n]; pal=np.clip((pal.mean(1,keepdims=True)+(pal-pal.mean(1,keepdims=True))*g_)*b_,0,1)
    ch=np.stack([np.interp(v,np.linspace(0,1,24),ndimage.gaussian_filter1d(pal[:,c],1.2,mode="nearest")) for c in range(3)],1)
    st=np.random.default_rng(5).permutation(np.where(seen)[0])[:5000]; dd_,ii_=cKDTree(P[st]).query(P,k=90); ln=col[st].mean(1)[ii_].mean(1); ch=ch*(np.clip(ln/max(pc.mean(),1e-3),0.6,1.5)**0.75)[:,None]
    # --- plain skin under the jaw, where the photographs show collars
    jaw=[172,136,150,149,176,148,152,377,400,378,379,365,397]; jl=T[jaw]; ja=np.arctan2(jl[:,0],jl[:,2]+0.02); o=np.argsort(ja); aP=np.arctan2(P[:,0],P[:,2]+0.02); jy=np.interp(aP,ja[o],jl[o,1]); marg={"aldric":0.020,"odran_valcourt":0.020,"rowan":0.012}.get(n,0.008)
    ny_=ey-(hs.NAPE[n]-w["off"]-w["mid"][1])*s; jy=np.where(np.abs(aP)>np.abs(ja).max(),np.interp(np.abs(aP),[np.abs(ja).max(),1.9,3.2],[jl[o,1][0],max(w["ear"][1][0],ny_)+0.012,ny_+0.020]),jy)
    above=np.maximum(step(-marg-0.012,-marg,P[:,1]-jy),hairy); 
    ouv=I(r["uv0"]); old=sample(H["tex"].astype(np.float32),ouv[:,0]*H["tex"].shape[1],ouv[:,1]*H["tex"].shape[0],cv2.INTER_LINEAR)
    cheek=(wf>0.7)&(np.abs(np.abs(P[:,0])-0.045)<0.012)&(np.abs(P[:,1]-(ey-0.035))<0.012); skin=np.median(col[cheek],0); ratio=skin/np.maximum(np.median(old[cheek],0),1e-3); lum=old.mean(1)/np.median(old[cheek].mean(1))
    # under the jaw it is always a little darker, and a little redder
    plain=np.clip(skin*np.clip(lum,0.5,1.2)[:,None]**0.7*np.array([0.93,0.91,0.90]),0,1)
    tot2=tot*above; good=(tot2>0.25); gs=good&(hairy<0.1); tree=cKDTree(P[gs][::3]); _,ii=tree.query(P,k=6); near=col[gs][::3][ii].mean(1); neck=step(0.0,0.02,jy-marg-P[:,1]); fill=plain*neck[:,None]+near*(1-neck)[:,None]
    a_=np.clip(tot2/0.35,0,1)[:,None]; skinny=col*a_+fill*(1-a_)
    # skin between the hairs of a fringe, or at a temple, is no hair: the shape stands off the head there, so it is painted as hair
    lab_=lambda q: cv2.cvtColor(np.clip(q,0,1).reshape(-1,1,3).astype(np.float32),cv2.COLOR_RGB2LAB)[:,0]; dw=I(r["W"]); A_=lab_(col[(dw>0.85)&(sq>0.6)&(hairy>0.9)]); B_=lab_(col[(hairy<0.02)&(wf>0.6)&(P[:,1]>ey-0.045)&(np.abs(P[:,0])<0.065)])
    def far_(q,m):
        mu=np.median(m,0); Ci=np.cov((m-mu).T)+np.diag([40,8,8]); e_=q-mu; return np.einsum('ij,jk,ik->i',e_,np.linalg.inv(Ci),e_)+np.log(np.linalg.det(Ci))
    ql=lab_(col); flesh=1/(1+np.exp(np.clip(0.5*(far_(ql,B_)-far_(ql,A_))+0.4,-30,30))); m_=np.zeros((SIZE,SIZE),np.float32); m_[has]=flesh; k_=cv2.GaussianBlur(has.astype(np.float32),(0,0),1.6); flesh=(cv2.GaussianBlur(m_,(0,0),1.6)/np.maximum(k_,1e-3))[has]; sq=sq*(1-step(0.30,0.62,flesh)*(prof.SAME.get(n,n)!="villager_woman"))
    if n in CURLS:
        x0,y0,x1,y1=CURLS[n]; q=np.asarray(Image.open(paths.SHEETS+n+"_head.jpg").convert("RGB")).astype(np.float32)[y0:y1,x0:x1]/255; q=np.clip(q-cv2.GaussianBlur(q,(0,0),14)+q.mean((0,1)),0,1); q=np.hstack([q,q[:,::-1]]); q=np.vstack([q,q[::-1]])
        R_=2*np.sin(np.clip(dist,0,np.pi)/2)*0.105/s; cx_,cy_=np.mod(np.cos(turn)*R_+4000,q.shape[1]-1),np.mod(np.sin(turn)*R_+4000,q.shape[0]-1); many=len(cx_); wide=4096; pad=lambda a: np.pad(a,(0,-many%wide)).reshape(-1,wide).astype(np.float32); ch=cv2.remap(q,pad(cx_),pad(cy_),cv2.INTER_LINEAR).reshape(-1,3)[:many]; sq=sq*step(0.62,0.80,sq)
    if n in CLOTH: sq,ch=cloth(n,P,M,sq,ch,col,seen,ey)
    # hair: the photographs where they see it squarely, the fold elsewhere
    hcol=col*sq[:,None]+ch*(1-sq)[:,None]
    out=np.clip(skinny*(1-hairy)[:,None]+hcol*hairy[:,None],0,1)
    if n in CLOTH:
        low=ey-(hs.NAPE[n]-w["off"]-w["mid"][1])*s; g=step(low-0.048,low-0.014,P[:,1])*step(-0.036,-0.056,P[:,2])*(1-hairy)*(1-earT); th=np.arctan2(P[:,0],-P[:,2]); rg=np.random.default_rng(8).random(4096); tuft=0.5*rg[(np.mod(th*330+P[:,1]*90,4096)).astype(int)]+0.5*rg[(np.mod(th*130+7,4096)).astype(int)]
        out=out*(1-g*0.85)[:,None]+(np.array([0.36,0.345,0.34])*(0.55+0.85*tuft)[:,None])*(g*0.85)[:,None]
    # inside the mouth it is dark, and red: only what lies between the lips and the back of it
    import life; net=life.Net(H["P"],H["F"]); ins=life.mouth_parts(H,net)[1][net.key]; dd_,ii_=cKDTree(H["P"]).query(r["base"]); ins=np.where(dd_<1e-6,ins[ii_],0.0); low_=ins[t].min(1); ins=(np.clip(I(ins)*1.25,0,1)*(low_>0.7))[:,None]; out=out*(1-ins)+np.array([0.115,0.040,0.036])*ins
    # under the jaw the photographs run out in patches: one even skin there
    soft=np.clip(1-tot2/0.9,0,1)*(1-hairy)*step(0.012,-0.012,P[:,1]-jy); sel=np.where(soft>0.02)[0]; src=np.where((hairy<0.05)&(P[:,1]<ey-0.06))[0]
    if len(sel) and len(src)>400:
        src=np.random.default_rng(9).permutation(src)[:9000]; dd_2,ii_2=cKDTree(P[src]).query(P[sel],k=260); wg=np.exp(-(dd_2/0.016)**2)+1e-4; sm=(out[src][ii_2]*wg[...,None]).sum(1)/wg.sum(1,keepdims=True); out[sel]=out[sel]*(1-soft[sel])[:,None]+sm*(0.985+0.03*np.random.default_rng(2).random(len(sel)))[:,None]*soft[sel][:,None]
    r["under"]=np.zeros(len(H["P"])); np.maximum.at(r["under"],ii_[dd_<1e-6],h[dd_<1e-6])
    img=np.zeros((SIZE,SIZE,3),np.float32); img[has]=out; _,ix=ndimage.distance_transform_edt(~has,return_indices=True); img=img[ix[0],ix[1]]
    nf="T_Superhero_%s_Normal.png"%("Male" if model=="male" else "Female"); bn=np.asarray(Image.open(bh.CHAR+nf).convert('RGB')).astype(np.float32)/255*2-1; nb=np.zeros((SIZE,SIZE,3),np.float32); nb[...,2]=1; S0=bn.shape[0]
    q=bn[np.clip((ouv[:,1]*S0).astype(int),0,S0-1),np.clip((ouv[:,0]*S0).astype(int),0,S0-1)]; q=q*(1-hairy)[:,None]+np.array([0,0,1.0])*hairy[:,None]; nb[has]=q; nb=nb[ix[0],ix[1]]
    l=cv2.cvtColor(img,cv2.COLOR_RGB2GRAY); hp=l/np.maximum(cv2.GaussianBlur(l,(0,0),7),0.04); hp=cv2.GaussianBlur(hp,(0,0),0.9); am=np.zeros((SIZE,SIZE),np.float32); am[has]=np.maximum(a_[:,0]*above,hairy); am=cv2.GaussianBlur(am,(0,0),2); gy,gx=np.gradient(hp); k=2.4*am
    nrm=np.dstack([nb[...,0]*0.85-gx*k,nb[...,1]*0.85+gy*k,nb[...,2]]); nrm/=np.linalg.norm(nrm,axis=2,keepdims=True); hm=np.zeros((SIZE,SIZE),np.float32); hm[has]=hairy; hm=hm[ix[0],ix[1]]
    r.update(pal=pal,uv=uv,N=N,img=img,nrm=nrm,hm=hm,skin=skin,ratio=ratio,newuv=newuv,HF=HF); return r
if __name__=="__main__":
    rows=[]
    for n in sys.argv[1:] or list(hs.NAPE):
        r=bake(n); ey=r["w"]["ey"]; c=np.array([0,ey-0.01,0.0]); o=[]
        for v in ("front",35,70,"side",140,180):
            im,_,_,_=r3d.shot(r["Pd"],r["F"],r["N"],v,(400,440),c,1450,uv=r["uv"],tex=r["img"],light=(0.25,0.45,0.85),amb=0.6); o.append(im)
        rows.append(np.hstack(o))
    Image.fromarray(np.vstack(rows)).save('/tmp/a.jpg',quality=86)
