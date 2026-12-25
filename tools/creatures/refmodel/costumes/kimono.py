"""Clothes of the Eastern Isles for people who have no full-length sheet: cut to shapes of their own and painted with the
cloth of Kage's photographs, his dirt and holes left out. kimono_m and kimono_f are plain grey and the game dyes them
(costume shader: dye_a the kimono, dye_b the hakama or apron, dye_c the sash); hisato and isolde have their own colours."""
from paint import *
import kage
from kaizen import mirrored,paste,tube
K={("k_"+r if r in("torso","belly","armR","armL","legR","legL","tabR","tabL") else r):v for r,v in kage.MARKS.items()}
for r in("k_legR","k_legL"): K[r]=dict(K[r],hem_front=[(50,646),(270,646)],hem_back=[(1070,646),(1290,646)],hem_left=[(620,646),(770,646)],hem_right=[(840,646),(985,646)])
K["k_armR"]=dict(K["k_armR"],hem_front=[(28,306),(40,311),(56,316),(70,326),(83,335),(98,325)],hem_back=[(1244,325),(1256,335),(1270,330),(1285,320),(1300,310),(1316,306)],hem_right=[(872,326),(884,320),(896,312),(910,310),(931,310)])
k=kage.MARKS
# a plain wrapped skirt is painted with the back of his hakama, which has the fewest folds; and its sides
K["k_wrap"]=dict(front=[(345,1190,1244),(400,1190,1252),(500,1192,1262),(640,1194,1272)],back=[(345,1190,1244),(400,1190,1252),(500,1192,1262),(640,1194,1272)],left=[(345,644,734),(400,642,746),(500,634,750),(640,634,758)],right=[(345,876,972),(400,864,972),(500,858,974),(640,852,975)])
GEO=("torso","belly","armR","armL","legR","legL","skirt","tabR","tabL")
def sym(cx,rows): return [(y,cx-a,cx+a) for y,a in rows]
def marks(sex,sleeve="long"):
    m=dict(K); m["keep"]=GEO; m["mirror"]=True
    if sex=="male":
        for r in("torso","belly","legR","legL","tabR","tabL"): m[r]=k[r]
        m["armR"]=k["armR"] if sleeve!="long" else dict(yoke=205,front=[(178,91,99),(186,84,99),(196,78,99),(210,70,99),(230,60,99),(250,52,99),(270,43,99),(290,36,99),(310,30,99),(330,25,99),(350,21,98),(372,18,96),(384,17,95)],back=[(178,1246,1256),(186,1246,1262),(196,1246,1268),(210,1246,1275),(230,1246,1284),(250,1246,1291),(270,1246,1299),(290,1245,1306),(310,1244,1312),(330,1245,1317),(350,1246,1321),(372,1248,1324),(384,1249,1325)],
            right=[(178,884,925),(190,872,930),(210,864,932),(230,861,933),(250,860,933),(290,858,934),(330,856,937),(372,854,940),(384,854,940)])
    else:
        w=[(152,22),(160,28),(168,36),(178,45),(190,51),(205,53),(230,52),(260,50),(285,48),(305,47),(325,48),(345,50),(362,51)]; m["torso"]=dict(yoke=205,front=sym(162,w),back=sym(1180.5,w)); d=[(170,-26,28),(180,-32,34),(195,-37,39),(210,-39,42),(230,-39,45),(250,-38,46),(270,-37,44),(290,-37,42),(310,-38,41),(330,-41,41),(345,-44,41),(362,-46,41)]      # behind, in front
        m["belly"]=dict(left=[(y,694-f,694-b) for y,b,f in d],right=[(y,918+b,918+f) for y,b,f in d]); long=sleeve=="long"
        a=[(178,-56,-47),(190,-64,-47),(205,-72,-47),(225,-80,-47),(250,-89,-47),(275,-98,-47),(300,-107,-46),(325,-115,-44),(350,-121,-42),(372,-125,-40),(384,-126,-39)] if long else [(178,-56,-47),(190,-64,-47),(205,-71,-47),(225,-78,-47),(250,-86,-47),(275,-93,-48),(300,-100,-50),(325,-106,-54),(350,-111,-58),(372,-115,-62),(384,-117,-64)]
        m["armR"]=dict(yoke=205,front=[(y,162+p,162+q) for y,p,q in a],back=[(y,1180.5-q,1180.5-p) for y,p,q in a],right=[(178,890,920),(190,880,926),(210,874,930),(230,871,932),(250,870,932),(290,868,933),(330,866,936),(384,864,939)] if long else [(178,890,920),(190,881,925),(210,876,928),(250,874,929),(290,875,929),(330,878,930),(384,882,934)])
        s_=[(318,48),(335,50),(360,53),(390,55),(430,57),(480,59),(540,63),(600,68),(640,72),(668,74)]; e=[(318,40,41),(335,43,42),(360,48,43),(390,50,44),(430,50,45),(480,49,48),(540,51,51),(600,54,54),(640,56,57),(668,58,59)]
        m["skirt"]=dict(front=sym(162,s_),back=sym(1180.5,s_),left=[(y,694-f,694+b) for y,b,f in e],right=[(y,918-b,918+f) for y,b,f in e]); m["legR"],m["legL"]=k["legR"],k["legL"]; m["tabR"],m["tabL"]=k["tabR"],k["tabL"]
    m["armL"]=m["armR"]; m["cx"]=(162,1180.5,694,918); return m
def grey(p,low=664):
    """the cloth alone: every pixel against the light round it, about a middle grey"""
    b=p.clean; b[158:322,95:229]=b[158:322,1114:1248][:,::-1]; b[330:480,162:244]=b[330:480,80:162][:,::-1]; m=p.cut.astype(np.float32); L=cv2.cvtColor(b,cv2.COLOR_RGB2GRAY).astype(np.float32)/255
    for q,s_ in((20,1.0),): B=cv2.GaussianBlur(L*m,(0,0),q)/np.maximum(cv2.GaussianBlur(m,(0,0),q),1e-3)
    g=np.clip(0.5*(L/np.maximum(B,0.02))**0.85,0.18,0.80); g=(g*255).astype(np.uint8)[...,None].repeat(3,2); skin=(b[...,0].astype(int)-b[...,2]>38)
    for im in(p.clean,p.img): im[150:low]=g[150:low]
    return g
def hem(at,out=12,back=9):
    """where a sleeve ends: higher outside and in front"""
    def f(M,p):
        r=p.row(M["P"][:,1]); o=np.zeros(len(r))
        for sd,k_ in((1,"_l"),(-1,"_r")):
            a,b=p.J["lowerarm"+k_],p.J["hand"+k_]; t=(M["P"][:,1]-a[1])/(b[1]-a[1]); cx,cz=a[0]+(b[0]-a[0])*t,a[2]+(b[2]-a[2])*t; m=M["P"][:,0]*sd>0; o=np.where(m,-out*np.clip((np.abs(M["P"][:,0])-np.abs(cx))/0.045,-1,1)-back*np.clip((M["P"][:,2]-cz)/0.045,-1,1),o)
        return r-(at+o)
    return f
def wrapped(p,name,rows,cols=56,out=0.003,under=26,edge=(-8,-30),over_=0.007,**k_):
    """a kimono's skirt, all of one piece: the right side goes under, the left comes across it and ends at an edge in front.
    under, edge: degrees, where the inner edge is and where the outer one runs (at the waist, at the hem); + toward their left"""
    rows=np.asarray(rows,float); Y=p.y(rows); hx,hz=p.half("skirt",Y); P=np.zeros((len(rows),cols+1,3)); t=(rows-rows[0])/(rows[-1]-rows[0]); zc=[0.5*sum((694-a)*p.s for a in(np.interp(r,[q[0] for q in p.m["skirt"]["left"]],[q[1] for q in p.m["skirt"]["left"]]),np.interp(r,[q[0] for q in p.m["skirt"]["left"]],[q[2] for q in p.m["skirt"]["left"]]))) for r in rows]
    for i in range(len(rows)):
        a=np.radians(np.linspace(under,-360+edge[0]+(edge[1]-edge[0])*t[i],cols+1)); g=-np.degrees(a); lap=step(290,335,g); fold=0.0035*step(0.06,0.5,t[i])*(np.sin(a*7+0.8*t[i])+0.6*np.sin(a*12+2.0)); sx,cs=np.sin(a),np.cos(a); r=(np.abs(sx/hx[i])**2.2+np.abs(cs/hz[i])**2.2)**(-1/2.2)+out+over_*lap+fold; r-=0.004*step(24,0,-(g+under)*0+np.abs(g+under)); r=r+0.030*step(0.45,0.92,t[i])*np.clip(-cs,0,1)**1.5;          # (room for her calves)
        P[i]=np.stack([sx*r,np.full(cols+1,Y[i]),zc[i]+cs*r],1)
    P[-1,:,1]+=0.010*step(300,360,-np.degrees(np.radians(np.linspace(under,-360+edge[1],cols+1))))
    return grid(p,name,roll(P,0.006,rows=2),"skirt",facing=None,bones="skirt",openring=True,**k_)
def draped(p,seed=3,deep=0.34,edge=True):
    """plain cloth that hangs: long soft folds from the waist down, a little unevenness, and the weave's own specks. Grey.
    edge: the left side of a kimono lies over the right one, and its hem runs down the front"""
    g=np.random.default_rng(seed); A,B_,C_=(cv2.GaussianBlur(np.tile(g.random((64,64)).astype(np.float32),(3,3)),(0,0),q)[64:128,64:128] for q in(1.6,1.6,1.0)); A,B_,C_=((q-q.mean())/q.std() for q in(A,B_,C_))
    def f(P,N,uv):
        a=np.degrees(np.arctan2(P[:,0],P[:,2])); u=a/360+0.5; y=P[:,1]; n=lambda t,fu,fv: ndimage.map_coordinates(np.pad(t,2,mode="wrap"),[np.mod(y*fv,1)*63+2,np.mod(u*fu,1)*63+2],order=1)
        low=float(p.y(330)); t=np.clip((low-y)/0.60,0,1); w=0.55*n(A,1,0.5)
        fold=np.sin(u*2*np.pi*7+w*1.3+0.6)+0.55*np.sin(u*2*np.pi*13+n(B_,1,0.4)*1.1)+0.30*np.sin(u*2*np.pi*24+w*2)*t; v=1+deep*0.62*fold*(0.18+0.82*t**0.8)+0.012*n(C_,2,1.6)+0.016*n(B_,5,3.0)+0.045*(g.random(len(P))-0.5)
        if edge: at=a+27+5*t; v*=1-0.42*np.exp(-(at/0.75)**2)*step(0,0.05,t)-0.12*np.exp(-((at+2.2)/2.6)**2)*(at<0); v+=0.07*np.exp(-((at-1.7)/1.5)**2)
        hem=y-y.min(); v*=1-0.22*np.exp(-((hem-0.030)/0.0022)**2)-0.10*step(0.012,0.0,hem); return np.clip(0.5*v,0.16,0.84)[:,None].repeat(3,1)
    return f
def kasa(p,**k_):
    """a straw hat worn on the head: Kaizen's, seen from above"""
    img=np.asarray(Image.open(SHEETS+'kaizen.jpg').convert('RGB')).astype(np.float32)[150:324,350:530]/255; e=p.eyes_at(); N,C=8,26; P=np.zeros((2*N-1,C+1,3)); X=np.zeros((2*N-1,C+1,2))
    for i in range(2*N-1):
        t=i/(N-1) if i<N else 1-(i-N+1)/(N-1); r=max(t,0.02)
        for j in range(C+1): a=2*math.pi*j/C; P[i,j]=[math.sin(a)*0.215*r,e[1]+0.190-0.140*r**0.94-(0.010 if i>=N else 0)*(1-0.6*t),e[2]-0.085+math.cos(a)*0.215*r]; X[i,j]=(89.5+math.sin(a)*78*r,87-math.cos(a)*78*r)
    c=grid(p,"kasa",P,None,"kasa",closed=True,bones={"Head":1.0},shine=0.08,weave=0.0,**k_); c.paint=lambda P_,N_,uv: sample(img,ndimage.map_coordinates(X[...,0],[uv[:,1]*(2*N-2),uv[:,0]*C],order=1),ndimage.map_coordinates(X[...,1],[uv[:,1]*(2*N-2),uv[:,0]*C],order=1))*np.where(uv[:,1]*(2*N-2)>N-0.6,0.5,1.0)[:,None]
    band(p,"kasacord",[("left",(694-(e[2]+0.004-0.02)/p.s),float(p.row(e[1]-0.01))),("left",694-(e[2]-0.030)/p.s,float(p.row(e[1]-0.085)))],2.2,["kasa"],out=0.0,cols=1,slot="kasa",bones={"Head":1.0},shine=0.05,weave=0.0) if False else None
    return c
def crest(p,name,at,rad,img,over,view="front",n=9,out=0.0025):
    """a sewn crest: a round patch laid on the cloth. at: (column, row); img: the crest's picture, 0..1"""
    P=np.zeros((n,n,3)); sg=1 if view=="front" else -1; T=tree(p,over)
    for i in range(n):
        for j in range(n):
            u,v=2*j/(n-1)-1,2*i/(n-1)-1; f=math.sqrt(max(1e-9,(u*u+v*v-u*u*v*v)/max(u*u+v*v,1e-9))); u,v=u*f,v*f; x,y=(at[0]-p.cx[view])*p.s*sg+u*rad*p.s*sg,float(p.y(at[1]+v*rad)); h=T.ray_cast(Vector((x,y,0.8*sg)),Vector((0,0,-sg)),1.4); P[i,j]=[x,y,(h[0].z if h[0] is not None else 0)+out*sg]
    c=grid(p,name,P,None,"body",facing=(0,0,sg),bones="trunk",shine=0.10,weave=0.0); q=np.linspace(-1,1,n); U=np.array([[(2*j/(n-1)-1)*math.sqrt(1-(2*i/(n-1)-1)**2/2) for j in range(n)] for i in range(n)]); V=np.array([[(2*i/(n-1)-1)*math.sqrt(1-(2*j/(n-1)-1)**2/2) for j in range(n)] for i in range(n)]); h_,w_=img.shape[:2]
    c.paint=lambda P_,N_,uv: sample(img,(ndimage.map_coordinates(U,[uv[:,1]*(n-1),uv[:,0]*(n-1)],order=1)*0.49+0.5)*(w_-1),(ndimage.map_coordinates(V,[uv[:,1]*(n-1),uv[:,0]*(n-1)],order=1)*0.49+0.5)*(h_-1)); return c
def make(who):
    W=dict(hisato=dict(sex="male",sleeve="long",skin=(0.60,0.44,0.35),dye=((0.165,0.285,0.220),(0.235,0.230,0.215),(0.075,0.075,0.085))),
           kimono_m=dict(sex="male",sleeve="short"),kimono_f=dict(sex="female",sleeve="long"),isolde=dict(sex="female",sleeve="short",skin=(0.70,0.52,0.44),dye=((0.270,0.325,0.395),(0.56,0.52,0.45),(0.36,0.30,0.24))))[who]
    sex=W["sex"]; p=Person("kage",sex,marks(sex,W["sleeve"])); p.name=who; s=p.s; R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); raw=kage.cleaned(p); full=(filled(p,p.clean)).astype(np.float32); long=W["sleeve"]=="long"
    hands(p,lambda M:np.maximum(((340 if long else 306)-p.row(M["P"][:,1]))*0.01,0.6-M["both"]),[(34,392,50,416)],shine=0.35,weave=0.0)
    if "skin" in W: c=p.parts[-1]; f=np.array(W["skin"])/p.skin; c.gain=c.gain*f; p.skin=np.array(W["skin"])
    g=grey(p); dye=W.get("dye"); lin=lambda a: np.asarray(a,float)
    def colour(i,weave):          # its own colour, or grey with a mark of which dye it takes
        return dict(tone=(lambda q,P,N: np.clip(q*2.0,0,1.9)*lin(dye[i])) if dye else None,weave=1.0 if dye else weave)
    A,B,C=colour(0,1.0),colour(1,0.75),colour(2,0.5); seam=strip(cv2.cvtColor(g,cv2.COLOR_GRAY2RGB) if g.ndim==2 else g,[(180,192),(164,222),(146,256),(133,286)],14,170,26); torn=lambda im: im
    seam=strip(raw,[(180,192),(164,222),(146,256),(133,286)],14,170,26); l=seam.mean(2,keepdims=True); seam=np.clip(0.5*(l/cv2.GaussianBlur(l,(0,0),9)[...,None])**0.8,0.2,0.8).repeat(3,2).astype(np.float32); seam=cv2.GaussianBlur(np.concatenate([seam,seam[:,::-1],seam],1),(0,0),sigmaX=9,sigmaY=0.6); female=sex=="female"
    # the upper part, with its sleeves
    at=(374 if long else 338) if not female else (372 if long else 322)
    c0=jacket(p,"coat",[lambda M,p:np.where(M["both"]>0.6,hem(at,14 if long else 8,8)(M,p),row(M,p)-(340 if not female else 316)),throat],rounds=22 if not female else 26,out=0.006,fade=(186,222) if not female else (180,212),shine=0.10 if who=="hisato" else 0.05,inset=2.0,weave=A["weave"]); lip(p,c0,0.018); c0.subs=[(q,np.r_[w,w[c0.twin[1]]]) for q,w in c0.subs]
    for q,_ in c0.subs: q.src=("k_"+q.region,[0,178,at+14,756],[0,178,336,756]) if "arm" in q.region else ("k_torso",[0,756],[0,756])
    if female: L1,R1=[(181,170),(174,190),(163,214),(151,240),(141,262),(134,284)],[(143,170),(150,190),(160,212),(168,230)]; L0,R0=[(176,167),(168,188),(159,208),(159,222)],[(148,167),(156,188),(163,205),(165,216)]; top=(160,147); tp0=(157,144)
    else: L1,R1=[(191,170),(180,192),(164,222),(146,256),(131,290),(120,322)],[(133,170),(145,194),(157,222),(170,250)]; L0,R0=[(184,168),(173,190),(161,213),(157,231)],[(140,168),(151,190),(162,212),(165,226)]; top=(160,145); tp0=(156,141)
    over_neck(p,c0,left=L1[:3],right=R1[:3]); skin_=np.array(p.skin); zc=p.J["neck_01"][2]
    def bare(q,P,N):          # what the lapels leave open is skin
        r=p.row(P[:,1]); x=p.cx["front"]+P[:,0]/s; l_,r_=np.array(L1,float),np.array(R1,float); w=step(-1,-4,np.maximum(x-np.interp(r,l_[:,1],l_[:,0]),np.interp(r,r_[:,1],r_[:,0])-x))*(P[:,2]>zc)*(r<226)*np.where(r<176,step(44,36,np.degrees(np.abs(np.arctan2(P[:,0],P[:,2]-zc)))),1.0); q=A["tone"](q,P,N) if A["tone"] else q; return q*(1-w[:,None])+skin_*w[:,None]*0.96
    c0.tone=bare; inner=dict(hisato=(0.035,0.035,0.045)).get(who,(0.62,0.60,0.55) if who!="isolde" else (0.45,0.44,0.42)); over_in=lambda q,P,N: np.clip(q*2.0,0,1.7)*np.array(inner)
    eri(p,"undercollar",c0,tp0,L0,R0,10,seam,off=0.0045,wide=0.004,lift=0.002,out=0.003,shine=0.08,weave=0.25,tone=over_in,whole=True)
    eri(p,"collar",c0,top,L1,R1,14 if not female else 13,seam,over=["undercollar"],lift=0.007,off=0.010,out=0.005,shine=0.10 if who=="hisato" else 0.05,whole=True,**A)
    if not female:
        for sd,r in((1,"legL"),(-1,"legR")):
            c=shell(p,"hakama"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:345-row(M,p),lambda M,p:row(M,p)-652,lambda M,p:M["both"]-0.3],side=sd,rounds=20,rims=0,out=0.002,slot="legs",shine=0.05,**B); c.src=("k_"+r,[0,756],[0,756]); c=lip(p,c,0.012)
        over=["coat","hakamaL","hakamaR"]; ring(p,"obi","torso",[318,319,325,333,341,350,356,357],40,out=0.007,over=over,shape=lambda a,t:0.004*np.sin(t*17)*np.sin(np.pi*np.clip(t,0,1))+0.003*np.sin(a*3+t*5),bones="trunk",shine=0.08,**C).src=("k_torso",[0,756],[0,756])
        z=lay(p,-6*s,p.y(352),0.006,["obi"]); box(p,"knot","front",(130,341,182,362),(-6*s,p.y(351),z),0,(0.110,0.046,0.032),n=(6,16),bones="trunk",shine=0.08,**C)
    else:
        rows=[322,330,342,358,380,410,450,495,540,585,625,655,666]; c=wrapped(p,"skirt",rows,shine=0.05,**A); f_=draped(p); c.paint=f_
        ob=(268,322) if long else (288,322); rr=np.r_[ob[0],ob[0]+1,np.linspace(ob[0]+7,ob[1]-7,5),ob[1]-1,ob[1]]; over=["coat","skirt"]; ring(p,"obi","torso",rr,44,out=0.010 if long else 0.007,over=over,shape=lambda a,t:0.0045*np.sin(np.pi*np.clip(t,0,1))+0.0015*np.sin(a*3+t*5),bones="trunk",shine=0.10,**C).src=("k_torso",[0,756],[0,756])
        if long:
            ring(p,"cord","torso",[291,292,296,300,301],44,out=0.003,over=["obi"],shape=lambda a,t:0.003*np.sin(np.pi*t),bones="trunk",shine=0.15,weave=0.25,tone=lambda q,P,N:np.clip(q*2,0,1.6)*np.array((0.42,0.10,0.09))).src=("k_torso",[0,756],[0,756])
            z=lay(p,0.0,p.y(292),0.004,["obi"],-1); box(p,"bow","back",(1140,240,1220,300),(0.0,p.y(290),z-0.030),180,(0.215,0.170,0.075),n=(9,22),top=0.9,edge=0.16,bones={"spine_01":0.35,"spine_02":0.65},shine=0.10,**C)
        apron=True
    if who=="isolde" or not dye:           # an apron, tied over the sash (townsfolk: a piece of its own, for those who wear one)
        if True:
            under_=["coat","skirt","obi","cord"] if female else ["coat","hakamaL","hakamaR","obi","knot"]; P=np.zeros((14,17,3)); XY=np.zeros((14,17,2)); T=tree(p,under_)
            for i,r in enumerate(np.linspace(316,566,14)):
                for j in range(17):
                    u=2*j/16-1; w=np.interp(r,[316,360,566],[31,39,43])*u; x=w*s; y=float(p.y(r))+0.010*u*u*(r>540); h=T.ray_cast(Vector((x,y,0.8)),Vector((0,0,-1)),1.4)[0]; P[i,j]=[x,y,(h.z if h else 0.10)+0.010+0.004*math.sin(j*1.1+0.6*math.sin(i*0.3))*np.interp(r,[316,420],[0.15,1])]; XY[i,j]=(1217+w*0.62,np.interp(r,[316,566],[352,560]))
            P[:,:,2]=np.maximum(P[:,:,2],ndimage.gaussian_filter(P[:,:,2],(1.6,1.0))); own_=B if dye else dict(tone=None,weave=0.75); c=flat(p,"apron",P,XY,"back",slot="apron",facing=(0,0,1),bones="skirt",shine=0.04,**own_); c.paint=draped(p,8,0.22,False)
            ring(p,"aprontie","torso",[313,314,318,322,323] if female else [324,325,330,335,336],44,out=0.004,over=[*under_,"apron"],slot="apron",shape=lambda a,t:0.002*np.sin(np.pi*t),bones="trunk",shine=0.05,**own_).src=("k_torso",[0,756],[0,756])
    if who=="kimono_m": kasa(p); satchel(p,["coat","hakamaL","hakamaR","obi","collar","sleeveL","sleeveR"])
    for sd,r in((1,"legL"),(-1,"legR")):
        f=boot(p,"foot"+r[-1],r,sd,slot="feet",weave=0.25,shine=0.02,bump=0.15); f.src=("k_"+r,[0,756],[0,756]); jx=p.J["foot_l" if sd>0 else "foot_r"]; toe=f.P[:,2].max(); heel=f.P[:,2].min()
        def zori(P,N,uv,jx=jx,toe=toe,heel=heel):          # a white sock with a split toe, in a straw sandal with a cord
            sock=np.array([0.84,0.82,0.77] if who!="isolde" else [0.52,0.50,0.47]); t=(P[:,2]-heel)/(toe-heel); x=np.abs(P[:,0]-jx[0]-0.004*np.sign(jx[0])); q=sock*(0.80+0.20*np.clip(N[:,1],0,1))[:,None]*(0.90+0.10*np.sin(P[:,2]*90+P[:,0]*60))[:,None]
            cord=np.exp(-((x-np.clip((0.80-t)*0.115,0,1))/0.0038)**2)*(t>0.52)*(t<0.81)*(N[:,1]>0.1); toe_=np.exp(-((P[:,0]-jx[0]+0.008*np.sign(jx[0]))/0.0016)**2)*(t>0.80); q=q*(1-0.85*cord[:,None])+np.array([0.13,0.10,0.08])*0.85*cord[:,None]; q=q*(1-0.6*toe_[:,None])
            sole=step(0.024,0.019,P[:,1])[:,None]; return q*(1-sole)+np.array([0.44,0.35,0.20])*(0.8+0.2*np.sin(P[:,1]*2400))[:,None]*sole
        f.paint=zori; c=shell(p,"tabi"+r[-1],"tab"+r[-1],[lambda M,p,sd=sd:-R(M)[:,0]*sd+0.002,lambda M,p:(620 if female else 630)-row(M,p),lambda M,p:row(M,p)-676],side=sd,rounds=6,out=0.001,slot="feet",shine=0.02,weave=0.25,bump=0.15); c.paint=zori
    if who=="hisato":
        hd=np.asarray(Image.open(SHEETS+'hisato_head.jpg').convert('RGB')).astype(np.float32)/255; cr=hd[713-34:713+34,143-34:143+34]
        for n_,x,v,r in(("crestR",119,"front",232),("crestL",205,"front",232),("crestB",1180.5,"back",200)): crest(p,n_,(x,r),8.6,cr,["coat"],v)
        pal=hair_of(hd,[(235,96,440,150),(960,100,1100,200)]); topknot(p,pal)
    if who=="isolde":
        hd=np.asarray(Image.open(SHEETS+'isolde_head.jpg').convert('RGB')).astype(np.float32)/255; pal=hair_of(hd,[(260,80,420,120),(930,100,1120,220)]); red=hair_of(hd,[(480,630,520,730),(1000,640,1040,690)]); plait(p,pal,red)
    p.ratio=0.5 if who.startswith("kimono") else None
    for c in p.parts: c.slot=c.slot if not dye and c.slot in("apron","kasa","satchel") else "cloth"
    return p
def hair_of(hd,rects,n=24):
    q=np.concatenate([hd[y0:y1,x0:x1].reshape(-1,3) for x0,y0,x1,y1 in rects]); o=np.argsort(q.mean(1)); return np.stack([q[o[int(len(o)*(0.04+0.90*i/(n-1)))-20:int(len(o)*(0.04+0.90*i/(n-1)))+20]].mean(0) for i in range(n)])*0.92
def locks(p,pal,seed):
    from scipy.interpolate import PchipInterpolator as Pc
    k_=[0]
    def lock(pts,r,sides=6,n=12,f=0.75,W=None):
        t=np.linspace(0,1,len(pts)); T=np.linspace(0,1,n); Q=np.stack([Pc(t,np.array(pts,float)[:,i])(T) for i in range(3)],1); P=tube(Q,np.interp(T,np.linspace(0,1,len(r)),r),sides,f); strand(p,"lock%d"%k_[0],P,pal,"hair",rigid(p,P.shape[0]*P.shape[1],Head=1.0) if W is None else W,seed+k_[0],shine=0.38,weave=0.0); k_[0]+=1
    return lock
def topknot(p,pal):
    """tied behind the crown; the end folded forward over his head, the loop left out behind"""
    e=p.eyes_at(); m=0.000606; at=lambda x,y,dx=0.0:(dx,e[1]+(283-y)*m,e[2]+0.004-(x-880)*m); lock=locks(p,pal,21)
    for dx in(-0.011,0.0,0.011):
        lock([at(1108,128,dx*0.6),at(1135,122,dx),at(1165,112,dx*1.1),at(1190,130,dx*1.1),at(1190,160,dx*1.1),at(1165,178,dx),at(1146,166,dx*0.7),at(1138,146,dx*0.5)],[0.0075,0.0085,0.0095,0.0100,0.0100,0.0095,0.0085,0.0070],6,16,0.9)
    for dx,w in((-0.017,0.0085),(-0.006,0.0100),(0.006,0.0100),(0.017,0.0085)): lock([at(1132,132,dx*0.5),at(1105,112,dx*0.8),at(1070,88,dx),at(1040,70,dx*1.25),at(1020,56,dx*1.4)],[0.0085,w,w*1.05,w*0.95,w*0.55],6,10,0.75)
    lock([at(1126,152,-0.015),at(1124,116,-0.013),at(1124,116,0.013),at(1126,152,0.015)],[0.0045,0.005,0.005,0.0045],6,9,1.0)
def plait(p,pal,red):
    """over her left shoulder; what is left of its old colour at the end"""
    e=p.eyes_at(); T=tree(p,["coat","collar"]); f=lambda x,r,z:(x,float(p.y(r)),z); ch=lambda x,r,o:(x,float(p.y(r)),(lambda h:(h.z if h else 0.05)+o)(T.ray_cast(Vector((x,float(p.y(r)),0.8)),Vector((0,0,-1)),1.4)[0]))
    line=[f(0.024,127,-0.070),f(0.054,136,-0.060),f(0.076,149,-0.034),f(0.084,161,0.008),ch(0.086,176,0.020),ch(0.088,194,0.018),ch(0.090,214,0.016)]
    br=braid(p,"plait",line,4.2,0.0205,0.0125,pal,shine=0.35,weave=0.0,tail=0.085)
    for c in br:
        y=c.P[:,1]; w=np.zeros((len(y),len(p.b.names))); h=step(e[1]-0.085,e[1]-0.045,y); n=step(e[1]-0.140,e[1]-0.075,y)*(1-h); w[:,p.b.i["Head"]]=h; w[:,p.b.i["neck_01"]]=n; w[:,p.b.i["spine_03"]]=1-h-n; c.W=w; o=c.own; r=o.shape[0]
        if c.name.endswith("_tail"): v=np.ones((r,1,1))
        else: v=step(0.45,0.95,np.linspace(0,1,r))[:,None,None]
        g=o.mean(2); lo,hi=np.percentile(g,3),np.percentile(g,97); u=np.clip((g-lo)/(hi-lo),0,1); rd=np.stack([np.interp(u,np.linspace(0,1,len(red)),red[:,i]) for i in range(3)],2); c.own=(o*(1-v)+rd*v).astype(np.float32)
if __name__=="__main__":
    for who in [a for a in sys.argv[1:] if a!="quick"] or ["hisato","kimono_m","kimono_f","isolde"]:
        p=make(who); bake(p); write(p,COSTUMES+who,slots=True); import tuck; tuck.fix(COSTUMES+who+'.glb')
        if "quick" in sys.argv: continue
        show(p,'/tmp/b_%s.jpg'%who,views=("front",40,90,140,180,-90,-40),size=(280,640),photo=False); show(p,'/tmp/a_%s.jpg'%who,top=80,size=(420,470),scale=1.9/p.s,views=("front",40,90,180,-40),photo=False)
