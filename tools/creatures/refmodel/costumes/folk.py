"""What plain people wear: cut like Rowan's, Elara's, Aldric's and the Valcourt guard's clothes, left grey where there is cloth so
that the game can dye it (costume shader): no two of them need look alike.
  folk_m, folk_w   shirt, vest, trousers and boots, for men and for women      dye_a the vest    dye_b the trousers  dye_c the shirt
  folk_f           a blouse under a laced bodice, a skirt; an apron            dye_a the bodice  dye_b the skirt     dye_c the blouse
  folk_coat        a long coat over a waistcoat, a scarf                       dye_a the coat    dye_b the waistcoat dye_c the scarf
  folk_guard(_w)   a surcoat over mail, for men and for women                  dye_a the coat    dye_b the trousers
Run:  python folk.py [id ...] [quick]            Author: Claude (NAMAROTH)."""
from paint import *
import rowan, elara, aldric, odran
CODE={"a":1.0,"b":0.75,"c":0.5}; SKIN=0.125          # (skin takes the colour of whoever wears it)
NECK=("shirt","bodice","coat","waistcoat")          # where skin shows at the neck of a piece
LAB=lambda q: cv2.cvtColor(np.clip(q,0,1).astype(np.float32)[None],cv2.COLOR_RGB2LAB)[0]
REF={"shirt":84,"tail":66,"cuff":62}          # how light a piece's own cloth is among all that its photograph shows (per cent; much of a shirt is under the vest)
def dye(p,c,code,pale=None,flat=0.85):
    """grey, with a mark of which dye it takes. pale: (lightness, code) of a lighter cloth that shows in the same piece"""
    keep={}
    old=getattr(c,"tone",None)
    def tone(q,P,N):
        if old is not None: q=old(q,P,N) if callable(old) else q*np.array(old)
        L=LAB(q); sk=getattr(p,"skin",None); skin=step(15,9,np.linalg.norm((L-LAB(np.float32(sk)[None])[0])*[0.40,1.3,1.0],axis=1))*(P[:,1]>p.y(230))*(P[:,2]>p.J["neck_01"][2])*(np.abs(P[:,0])<(0.088 if c.name=="shirt" else 0.13)) if sk is not None and c.name in NECK else np.zeros(len(q)); g=q@np.array([0.30,0.59,0.11])
        if c.name=="shirt" and sk is not None:          # (a shirt open at the neck: what the photograph has there is laced over, so the opening is drawn)
            j=p.J["neck_01"]; t=np.clip((P[:,1]-(j[1]-0.115))/0.125,0,1); skin=((P[:,2]>j[2])&(np.abs(P[:,0])<0.060*t**0.75+0.0025*np.sin(P[:,1]*260))&(t>0.02)).astype(float)
        two=np.zeros(len(q),bool) if pale is None else (g>pale[0]); out=np.zeros(len(q))
        for m in(two,~two):
            m_=m&(skin<0.5)
            if m_.sum()>50: out[m]=np.clip(0.5*(g[m]/np.percentile(g[m_],REF.get(c.name.rstrip("LR"),50)))**flat,0.13,0.88)
        w=np.where(two,CODE[pale[1]] if pale else 0,CODE[code]); keep["w"]=np.where(skin>0.45,SKIN,w); s=(skin>0.45)[:,None]
        if s.any(): q=np.array(p.skin)[None]*np.clip(g/max(np.median(g[skin>0.45]),1e-3),0.55,1.25)[:,None]**0.8          # (one even skin, that another can be made of)
        return np.where(s,q,out[:,None].repeat(3,1))
    c.tone=tone; c.weave=lambda q,P: keep["w"]
def mend(p,lines,width,about=None,beside=0):
    """takes straps, chains and the like out of the photographs: lines [[(x, y), ...], ...]. about: the column of the middle of
    their back (or front): what the other side of it shows is put there first. beside: so many pixels to the left and right there is the same cloth"""
    m=np.zeros(p.img.shape[:2],np.uint8)
    for l in lines: cv2.polylines(m,[np.array(l,np.int32)],False,255,width)
    if about:
        yy,xx=np.where(m>0); x2=np.clip(2*about-xx,0,m.shape[1]-1); ok=m[yy,x2]==0; soft=cv2.GaussianBlur((m>0).astype(np.float32),(0,0),1.5)
        for im in(p.img,p.clean):
            A=cv2.GaussianBlur(im.astype(np.float32),(0,0),14); f=im.copy().astype(np.float32); f[yy[ok],xx[ok]]=np.clip(im[yy[ok],x2[ok]].astype(np.float32),0,255); im[:]=f.astype(np.uint8)
        m[yy[ok],xx[ok]]=0
    if beside:
        soft=cv2.GaussianBlur(cv2.dilate(m,np.ones((5,5),np.uint8)).astype(np.float32)/255,(0,0),2.0)[...,None]
        for im in(p.img,p.clean):
            f=im.astype(np.float32); low=cv2.GaussianBlur(f*(m[...,None]==0),(0,0),13)/np.maximum(cv2.GaussianBlur((m==0).astype(np.float32),(0,0),13),1e-3)[...,None]; best=np.zeros_like(f); w=np.zeros(m.shape,np.float32)
            for dx in(beside,-beside,int(beside*1.6),-int(beside*1.6)):
                M_=np.float32([[1,0,dx],[0,1,0]]); q=cv2.warpAffine(f-low,M_,(m.shape[1],m.shape[0])); k=1-cv2.warpAffine(m,M_,(m.shape[1],m.shape[0]),borderValue=255).astype(np.float32)/255; take=(k>0.5)&(w<0.5); best[take]=q[take]; w[take]=1
            im[:]=np.clip(f*(1-soft)+(low+best)*soft,0,255).astype(np.uint8)
        return
    for im in(p.img,p.clean): im[:]=cv2.inpaint(im,m,5,cv2.INPAINT_TELEA)
def leave(p,*names):
    p.parts=[c for c in p.parts if c.name not in names]
    for c in p.parts:          # what isn't dyed says so
        if not callable(getattr(c,"weave",None)): c.weave=SKIN if c.name=="hands" else 0.0 if getattr(c,"weave",1.0)<0.05 else 0.25
def settle(p,name,over,gap=0.010,reach=0.035):
    """draws a piece in wherever it comes too near what is worn over it (fewer triangles make both of them coarser)"""
    c=next(q for q in p.parts if q.name==name); o=next(q for q in p.parts if q.name==over); T=BVHTree.FromPolygons([Vector(v) for v in o.P],o.F.tolist()); key=weld(c.P); first=np.unique(key,return_index=True)[1]; N=normals(c.P,c.F,key); mv=np.zeros((key.max()+1,3))
    for k,i in enumerate(first):
        q,n,_,d=T.find_nearest(Vector(c.P[i])); 
        if q is None or d>reach: continue
        n=np.array(n); n=n if n@N[i]>0 else -n; inside=(np.array(q)-c.P[i])@n
        if inside<gap: mv[k]=-n*(gap-inside)
    c.P=c.P+mv[key]
def apron(p,under_,rows,width,out=0.011):
    """tied round the waist: linen, a piece of its own for those who wear one"""
    P=np.zeros((13,17,3)); XY=np.zeros((13,17,2)); T=tree(p,under_); s=p.s; cx=p.cx["front"]
    for i,r in enumerate(np.linspace(rows[0],rows[1],13)):
        for j in range(17):
            u=2*j/16-1; x=np.interp(i,[0,2,12],width)*u*s; y=float(p.y(r))+0.012*u*u*(i>11); h=T.ray_cast(Vector((x,y,0.8)),Vector((0,0,-1)),1.4)[0]; P[i,j]=[x,y,(h.z if h else 0.10)+out+0.004*math.sin(j*1.1+0.6*math.sin(i*0.3))*np.interp(i,[0,5],[0.15,1])]; XY[i,j]=(cx,r)
    P[:,:,2]=np.maximum(P[:,:,2],ndimage.gaussian_filter(P[:,:,2],(1.6,1.0))); g=np.random.default_rng(6); A=g.random((64,256)).astype(np.float32)
    def linen(P_,N_,uv): n=sample(A,np.mod(uv[:,0]*3,1)*220+16,uv[:,1]*30+16,cv2.INTER_CUBIC)[:,0]-0.5; v=1-0.045*np.sin(uv[:,0]*26+5*n)*(0.2+0.8*uv[:,1])+0.10*n+0.05*(g.random(len(P_))-0.5)-0.18*step(0.7,1.0,uv[:,1])*(0.5+n); return np.array([0.66,0.61,0.52])*np.clip(v,0.4,1.2)[:,None]
    c=flat(p,"apron",P,XY,"front",slot="apron",facing=(0,0,1),bones="skirt",shine=0.04,weave=0.25); c.paint=linen
    c=ring(p,"aprontie","torso",[rows[0]-3,rows[0]-2,rows[0]+1,rows[0]+4,rows[0]+5],40,out=0.005,over=[*under_,"apron"],slot="apron",shape=lambda a,t:0.002*np.sin(np.pi*t),bones="trunk",shine=0.05,weave=0.25); c.paint=linen
def by(p,rule,**k):
    for c in p.parts:
        for names,code in rule.items():
            if c.name in names.split() or any(c.name==n+sd for n in names.split() for sd in "LR"): dye(p,c,code,**k)
def folk_m(sex="male"):
    p=rowan.make(sex); leave(p,"sheath","hilt"); by(p,{"vest":"a","leg":"b","shirt sleeve cuff tail":"c"})
    for c in p.parts:
        if c.name[:3]=="leg": c.F=c.F[c.P[c.F].mean(1)[:,1]<p.y(384)]
    settle(p,"shirt","vest"); under=["shirt","tail","vest","belt","legL","legR"]; satchel(p,[*under,"sleeveL","sleeveR"]); apron(p,under,(350,530),(30,46,54),0.030); p.ratio=0.6
    for c in p.parts: c.worn=c.slot if c.slot!="apron" else None; c.slot={"Vest":"vest"}.get(c.slot,c.slot if c.slot in("apron","satchel") else "pouch" if c.name=="pouch" else "cloth")
    return p
def folk_f():
    p=elara.make(); leave(p,"strap","bag","pouch","mortar","pestle","tongue",*[c.name for c in p.parts if c.name.startswith("plait")])
    mend(p,[[(188,112),(197,150),(200,190),(202,225),(204,268)]],34,160); mend(p,[[(106,164),(128,199),(150,236),(184,284),(216,330)]],23,160); mend(p,[[(393,347),(404,318),(420,284),(440,245),(458,208),(477,167)]],19,432); mend(p,[[(152,150),(156,170),(161,190),(166,172),(170,150)],[(161,190),(161,216)]],8)
    for c in p.parts:
        if c.name=="bodice": dye(p,c,"a",pale=(0.57,"c"))
    by(p,{"skirt":"b","sleeve cuff":"c"}); satchel(p,["bodice","skirt","belt","sleeveL","sleeveR"]); apron(p,["bodice","skirt","belt"],(322,530),(32,50,62),0.013); p.ratio=0.55
    for c in p.parts: c.slot=c.slot if c.slot in("apron","satchel") else "cloth"
    return p
def folk_coat():
    p=aldric.make(); leave(p,"strapA","strapB","bagL","bagR","maps","glass"); mend(p,[[(368,350),(372,342),(398,302),(426,262),(458,215),(484,178)],[(474,350),(470,342),(446,296),(426,262),(396,214),(372,178)],[(196,178),(176,212),(156,248),(132,288),(108,326),(90,350)],[(130,188),(146,232),(158,258),(180,294),(204,330),(226,358)]],21,beside=30); by(p,{"coat cuff skirts":"a","waistcoat points":"b","scarf scarf_end":"c"}); p.ratio=0.55
    for c in p.parts:          # nobody sees the seat of his trousers, and it comes through the coat
        if c.name[:3]=="leg": m=c.P[c.F].mean(1); c.F=c.F[~((m[:,1]>p.y(500))&(m[:,2]<0.012))]
    satchel(p,["coat","waistcoat","skirts","belt","scarf"])
    for c in p.parts: c.slot="satchel" if c.slot=="satchel" else "cloth"
    return p
def folk_guard(sex="male"):
    """a surcoat of two shades of one colour over mail: nobody's crown on it"""
    p=odran.guard(sex); X,Y=np.meshgrid(np.arange(96,226),np.arange(150,322)); t=np.abs(np.mod(Y-318,144)-72); edge=np.minimum(step(150,162,Y),step(321,316,Y))*np.minimum(step(96,104,X),step(225,217,X))
    for im in(p.img,p.clean):
        back=cv2.GaussianBlur(im,(0,0),0.4).astype(np.float32); q=cv2.remap(back,(506-(X-96)*(506-386)/130).astype(np.float32),(244+t).astype(np.float32),cv2.INTER_LINEAR); f=im[150:322,96:226].astype(np.float32); im[150:322,96:226]=np.clip(f*(1-edge[...,None])+q*edge[...,None],0,255).astype(np.uint8)
    for c in p.parts:
        if c.name=="surcoat": c.shine,c.metal=0.06,0.0
    leave(p); by(p,{"surcoat skirt":"a","leg":"b"}); p.ratio=0.5
    for c in p.parts: c.slot="cloth"
    return p
def neckline(p,round_=2.6):
    """one smooth edge between the skin at the neck and the cloth, and nothing left on the skin of what hung there in the photograph"""
    size=p.tex.shape[0]; zone=np.zeros((size,size),np.uint8)
    for c in p.parts:
        if c.name in NECK: zone|=(raster.uvfill(c.at,c.F,size)[0]>=0).astype(np.uint8)
    hand=zone==0; code=p.mask[...,2]; is_=lambda v: np.abs(code-v)<0.01          # (hand: everything that isn't the neck's own pieces)
    s=is_(SKIN)&~hand; E=lambda n: cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(n,n))
    if s.sum()<400: return
    b=cv2.morphologyEx(cv2.copyMakeBorder(s.astype(np.uint8),40,40,40,40,cv2.BORDER_REPLICATE),cv2.MORPH_CLOSE,E(21)); b=ndimage.binary_fill_holes(b); b=cv2.morphologyEx(b.astype(np.uint8),cv2.MORPH_OPEN,E(9)); b=cv2.GaussianBlur(b.astype(np.float32),(0,0),round_)[40:-40,40:-40]>0.5; b&=~hand
    lab,n=ndimage.label(b); area=np.bincount(lab.ravel(),minlength=n+1); b&=area[lab]>500
    soft=lambda im,w,sg: cv2.GaussianBlur(im*w[...,None],(0,0),sg)/np.maximum(cv2.GaussianBlur(w,(0,0),sg),1e-3)[...,None]
    new=b&~s; gone=s&~b; W=(s&b).astype(np.float32)
    even=soft(p.tex,W,7); p.tex[new]=even[new]; p.mask[new]=[0.25,0.0,SKIN]; calm=cv2.GaussianBlur(p.nrm.astype(np.float32),(0,0),4); near_=cv2.dilate(new.astype(np.uint8),E(5))>0; p.nrm[near_&b]=calm[near_&b]
    # Round it, lace and bodice are told apart in one line too.
    band=(cv2.dilate(b.astype(np.uint8),E(41))>0)&~b&~hand; cloth=band&(is_(1.0)|is_(0.5)|gone)
    if cloth.any():
        ia=cv2.GaussianBlur((is_(1.0)&cloth).astype(np.float32),(0,0),3.2); ic=cv2.GaussianBlur((is_(0.5)&cloth).astype(np.float32),(0,0),3.2); want=np.where(ic>ia*1.15,0.5,1.0)
        for v in(1.0,0.5):
            have=cloth&is_(v)&(want==v)
            if have.sum()<20: want[cloth]=1.5-v; continue
            q=soft(p.tex,have.astype(np.float32),4); t=cloth&(want==v)&~have; p.tex[t]=np.where(q[t].sum(1,keepdims=True)>0.05,q[t],p.tex[t])
        p.mask[cloth,2]=want[cloth]; p.mask[gone,0]=0.12; p.mask[gone,1]=0
MAKE=dict(folk_m=folk_m,folk_w=lambda: folk_m("female"),folk_f=folk_f,folk_coat=folk_coat,folk_guard=folk_guard,folk_guard_w=lambda: folk_guard("female"))
def dyed(p,a,b_,c_):
    """for looking at: the sheet as the game's shader would dye it"""
    lin=lambda q: np.where(q<=0.04045,q/12.92,((q+0.055)/1.055)**2.4); m=p.mask[...,2]; D=np.zeros_like(p.tex); D[:]=1/4.6
    for lo,d in((0.375,c_),(0.625,b_),(0.875,a)): D[m>lo]=lin(np.array(d,float))
    q=lin(p.tex)*np.where((m>0.375)[...,None],D*4.6,1); p.tex=np.where(q<=0.0031308,q*12.92,1.055*np.maximum(q,1e-9)**(1/2.4)-0.055)
if __name__=="__main__":
    for who in [a for a in sys.argv[1:] if a!="quick"] or list(MAKE):
        p=MAKE[who](); p.name=who; bake(p); neckline(p); write(p,COSTUMES+who,slots=True)
        if any(getattr(c,"worn",None) for c in p.parts):          # the same in pieces, for somebody who puts armour on over it (the hero)
            p.name=who+"_parts"; all_=p.parts; p.parts=[c for c in all_ if getattr(c,"worn",None)]; r_,p.ratio=p.ratio,0.75; keep=[(c,c.slot) for c in p.parts]
            for c in p.parts: c.slot=c.worn
            write(p,COSTUMES+p.name,slots=True,pictures=False); p.name,p.parts,p.ratio=who,all_,r_
            for c,s_ in keep: c.slot=s_
        if "quick" in sys.argv: continue
        dyed(p,*{"folk_m":((0.36,0.24,0.15),(0.30,0.31,0.33),(0.66,0.60,0.48)),"folk_f":((0.45,0.20,0.18),(0.27,0.34,0.42),(0.72,0.67,0.58)),"folk_coat":((0.30,0.27,0.22),(0.42,0.30,0.18),(0.50,0.24,0.20))}.get(who,((0.36,0.24,0.15),(0.30,0.31,0.33),(0.66,0.60,0.48)))); show(p,'/tmp/b_%s.jpg'%who,views=("front",40,90,140,180,-90,-40),size=(280,640),photo=False)
