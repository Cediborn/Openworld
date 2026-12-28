"""The crow-man of Tsukimi's valley: a body like a man's, a crow's head, talons, and the feathers where they grow. Cut from
the user's own sheet (production/qa/reference/act2/08_crow_man.jpg) onto the game's skeleton, so he moves as people move."""
from paint import *
import tailor
from kaizen import tube
SHEET=str(paths.REPO)+'/production/qa/reference/act2/'
L=lambda t: [(y,1627-b,1627-a) for y,a,b in t]          # the right-hand view is the left one mirrored
M_=lambda t,c: [(y,2*c-b,2*c-a) for y,a,b in t]
SIDE=[(175,644,742),(190,646,752),(210,648,760),(230,650,765),(250,655,764),(270,656,762),(290,659,760),(310,664,757),(330,666,755),(350,665,752),(370,664,748),(385,662,746)]
ARMF=[(190,75,100),(205,64,98),(225,60,97),(245,58,96),(265,55,95),(285,47,88),(305,40,80),(325,36,76),(345,33,68),(365,30,58),(385,28,52),(402,27,52)]
ARMB=[(190,1250,1272),(205,1252,1282),(225,1253,1284),(245,1254,1286),(265,1254,1290),(285,1262,1296),(305,1270,1304),(325,1277,1310),(345,1286,1314),(365,1293,1318),(385,1296,1322),(402,1297,1324)]
ARMS=[(190,688,752),(210,684,758),(230,684,762),(250,686,760),(270,692,756),(290,698,750),(310,697,742),(330,686,730),(350,676,716),(370,664,702),(390,654,692),(402,648,688)]
LEGF=[(350,99,156),(370,93,156),(390,89,156),(410,86,150),(430,84,144),(450,82,138),(470,83,134),(485,84,131),(500,85,128),(515,85,126),(530,88,124),(545,94,121),(560,95,123),(572,95,123),(585,95,120),(600,96,116),(620,96,113),(640,93,113),(652,91,114),(676,88,117)]
LEGB=[(350,1190,1250),(370,1190,1255),(390,1190,1258),(410,1193,1261),(430,1200,1262),(450,1206,1263),(470,1210,1262),(485,1214,1260),(500,1218,1260),(515,1220,1260),(530,1222,1257),(545,1226,1253),(560,1223,1252),(572,1223,1252),(585,1225,1251),(600,1228,1248),(620,1231,1247),(640,1233,1249),(652,1233,1251),(676,1230,1254)]
LEGS=[(350,663,751),(370,662,748),(390,660,745),(410,658,738),(430,655,730),(450,654,722),(470,655,712),(485,653,702),(500,651,702),(510,655,711),(520,662,718),(530,672,726),(540,683,734),(550,693,742),(560,704,746),(572,711,748),(585,710,745),(600,708,736),(620,703,727),(640,698,722),(652,695,722),(676,690,722)]
MARKS=dict(cx=(156,1190,712,915),sole=684,eye=132,floor=36,keep=("torso","belly","armR","armL","legR","legL"),
 torso=dict(yoke=262,front=[(175,108,205),(190,100,212),(205,97,215),(230,97,215),(262,97,216),(280,100,213),(300,104,208),(320,105,206),(335,104,207),(350,99,211),(365,96,214),(385,91,219)],back=[(175,1140,1240),(190,1131,1248),(205,1128,1252),(262,1128,1252),(280,1131,1249),(300,1135,1245),(320,1136,1243),(335,1135,1245),(350,1130,1250),(365,1127,1253),(385,1122,1258)],left=SIDE,right=L(SIDE)),
 belly=dict(left=SIDE,right=L(SIDE)),
 armR=dict(yoke=225,front=ARMF,back=ARMB,right=L(ARMS)),armL=dict(yoke=225,front=M_(ARMF,156),back=M_(ARMB,1190),left=ARMS),
 legR=dict(front=LEGF,back=LEGB,right=L(LEGS)),legL=dict(front=M_(LEGF,156),back=M_(LEGB,1190),left=LEGS))
HEAD=[(99,660,674,9),(101.5,646,684,18),(106,632,692,26),(112,622,699,31),(119,613,703,34),(127,610,707,36),(135,609,711,38),(143,610,714,40),(151,612,718,41),(160,617,723,43),(170,624,731,47),(181,629,740,53),(193,634,749,62),(206,641,757,74)]      # row, front, back (left view), half width
BEAK=[(614,121,163,25),(606,130,165,23),(598,133.5,166.5,20),(590,136,167.5,17),(582,141,168.5,13.5),(574,147,169.5,10),(567,153,170.2,7),(560,160,171,4.2),(555.5,167,172.5,2.0),(554,171,172.8,0.6)]             # column, top, bottom, half width
def make():
    tailor.SHEETS=SHEET; p=Person("08_crow_man","male",MARKS); p.name="crow_man"; s=p.s; R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); raw=p.img.copy(); rng=np.random.default_rng(4); im=raw.astype(np.float32)/255
    Z=lambda c:(712-c)*s
    # hands: a man's, in his own colour, with claws
    hands(p,lambda M:np.maximum((388-p.row(M["P"][:,1]))*0.01,0.6-M["both"]),[(34,405,48,440)],want=(0.235,0.215,0.225),shine=0.30,weave=0.0)
    for sd,k in((1,"_l"),(-1,"_r")):
        for f in("thumb","index","middle","ring","pinky"):
            a,b=p.J[f+"_02"+k],p.J[f+"_03"+k]; d=(b-a)/np.linalg.norm(b-a); n=np.array([0,0,1.0]) if f!="thumb" else np.array([-sd*1.0,0,0]); n-=d*(n@d); tip=b+d*0.024; P=tube([tip-d*0.014,tip,tip+d*0.018-n*0.002,tip+d*0.034-n*0.011,tip+d*0.043-n*0.021],[0.0068,0.0080,0.0062,0.0034,0.0004],6,0.9); c=strand(p,"claw"+f+k,P,np.array([[0.05,0.045,0.05],[0.12,0.11,0.115],[0.26,0.25,0.25]]),"cloth",rigid(p,P.shape[0]*P.shape[1],**{f+"_03"+k:1.0}),5,shine=0.5,weave=0.0)
    c0=jacket(p,"skin",[lambda M,p:np.where(M["both"]>0.6,row(M,p)-398,row(M,p)-392),lambda M,p:M["hw"]-0.30],rounds=8,out=0.002,fade=(196,235),shine=0.16,weave=0.0,inset=2.5)
    mid=np.array([(y,(a+b)/2) for y,a,b in LEGS])
    for sd,r in((1,"legL"),(-1,"legR")):
        c=shell(p,"leg"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:352-row(M,p),lambda M,p:row(M,p)-671,lambda M,p:M["both"]-0.3],side=sd,rounds=10,rims=0,out=0.001,shine=0.18,weave=0.0,inset=2.0); rr=p.row(c.P[:,1]); z0=np.interp(rr,[392,430],[0,1]); own=(extents(c.P,c.F,c.P[:,1],2)); own=(own[0]+own[1])/2; c.P[:,2]+=(Z(np.interp(rr,mid[:,0],mid[:,1]))-own)*z0
        # talons: three before, one behind
        k="_l" if sd>0 else "_r"; J=p.J["foot"+k]; J=np.array([(p.J["calf"+k][0]+0*J[0]) if False else J[0],0.0,Z(708)]); toe=lambda deg,l,w:(math.sin(math.radians(deg))*sd,math.cos(math.radians(deg)),l,w)
        for i,(dx,dz,l,w) in enumerate((toe(-14,0.150,0.020),toe(16,0.175,0.022),toe(48,0.150,0.019),toe(172,0.105,0.018))):
            f=lambda t,y:(J[0]+dx*l*t,y,J[2]+dz*l*t); P=tube([f(0.0,0.080),f(0.16,0.056),f(0.40,0.040),f(0.62,0.036),f(0.84,0.024),f(1.0,0.017)],[0.026,0.026,w,w*1.02,w*0.86,w*0.60],8,0.92); W=np.zeros((P.shape[0]*P.shape[1],len(p.b.names))); t=np.repeat(np.linspace(0,1,P.shape[0]),P.shape[1]); q=np.clip((t-0.35)/0.3,0,1)*(1 if i<3 else 0); W[:,p.b.i["ball"+k]]=q; W[:,p.b.i["foot"+k]]=1-q
            pal=np.array([[0.09,0.085,0.09],[0.20,0.185,0.185],[0.33,0.31,0.30]]); c=strand(p,"toe%d%s"%(i,k),P,pal,"cloth",W,20+i,shine=0.25,weave=0.0); h_=c.own.shape[0]; c.own=c.own*(0.75+0.25*np.sin(np.linspace(0,60,h_)))[:,None,None].astype(np.float32)
            P=tube([f(0.94,0.020),f(1.04,0.024),f(1.18,0.020),f(1.30,0.003)],[w*0.52,w*0.55,w*0.36,0.0006],6,0.9); W=rigid(p,P.shape[0]*P.shape[1],**{("ball" if i<3 else "foot")+k:1.0}); strand(p,"claw%d%s"%(i,k),P,np.array([[0.04,0.04,0.045],[0.12,0.115,0.12],[0.30,0.29,0.29]]),"cloth",W,40+i,shine=0.55,weave=0.0)
    # the head, rings from the crown down to where the neck's feathers end; then the beak; then the eyes
    H=np.array(HEAD,float); rows=np.interp(np.linspace(0,1,24),np.linspace(0,1,len(H)),H[:,0]); C=36; P=np.zeros((len(rows),C+1,3)); q=np.linspace(-np.pi,np.pi,C+1)
    for i,r in enumerate(rows):
        a,b,w=(np.interp(r,H[:,0],H[:,j]) for j in(1,2,3)); zc,hz=Z((a+b)/2),(b-a)/2*s; e=2.15; rad=(np.abs(np.sin(q)/(w*s))**e+np.abs(np.cos(q)/hz)**e)**(-1/e); jag=0.005*max(0,(r-150)/60)*(np.sin(q*11+r)+0.6*np.sin(q*17+r*0.7)); P[i]=np.stack([np.sin(q)*(rad+jag),np.full(C+1,float(p.y(r))),zc+np.cos(q)*(rad+jag)],1)
    P=np.concatenate([P[:1]*0+P[:1].mean(1,keepdims=True)+[0,0.002,0],P]); c=grid(p,"head",P,None,"cloth",closed=True,shine=0.20,weave=0.0); y=c.P[:,1]; h=step(p.y(196),p.y(158),y); n=step(p.y(212),p.y(182),y)*(1-h); W=np.zeros((len(y),len(p.b.names))); W[:,p.b.i["Head"]]=h; W[:,p.b.i["neck_01"]]=n; W[:,p.b.i["spine_03"]]=1-h-n; c.W=W
    fill=filled(p,raw)
    def plumage(P_,N_,uv):
        r=p.row(P_[:,1]); col=np.zeros((len(P_),3)); tot=np.zeros(len(P_)); 
        for v,n_,x in(("front",N_[:,2],156+P_[:,0]/s),("back",-N_[:,2],1190-P_[:,0]/s),("left",N_[:,0],712-P_[:,2]/s),("right",-N_[:,0],915+P_[:,2]/s)):
            w=np.clip((n_-0.20)/0.5,0,1)**1.5; w=w*np.where(v=="front",(r>176)|(r<118),1.0) if v=="front" else w; col+=sample(fill,x,r)*w[:,None]; tot+=w
        side=sample(fill,712-P_[:,2]/s,r); a=np.clip(tot/0.3,0,1)[:,None]; return col/np.maximum(tot,1e-6)[:,None]*a+side*(1-a)
    c.paint=plumage
    B=np.array(BEAK,float); t=np.linspace(0,1,18); bx=np.interp(t,np.linspace(0,1,len(B)),B[:,0]); C=18; P=np.zeros((len(t),C+1,3)); XY=np.zeros((len(t),C+1,2)); q=np.linspace(-np.pi/2,1.5*np.pi,C+1)
    for i,x in enumerate(bx):
        o=np.argsort(B[:,0]); a,b,w=(np.interp(x,B[o,0],B[o,j]) for j in(1,2,3)); m,hh=(a+b)/2,(b-a)/2; sx,sy=np.cos(q),np.sin(q); ridge=np.where(sy>0,np.abs(sx)**1.25,np.abs(sx)**0.9)*np.sign(sx); P[i]=np.stack([ridge*w*s,np.array(p.y(m-sy*hh)),np.full(C+1,Z(x))],1); XY[i]=np.stack([np.clip(x+0*sy,555.5,612),m-sy*hh*0.93],1)
    c=flat(p,"beak",P,XY,"left",facing=None,bones=dict(Head=1.0),shine=0.50,weave=0.0); c.F=c.F if (np.cross(c.P[c.F[:,1]]-c.P[c.F[:,0]],c.P[c.F[:,2]]-c.P[c.F[:,0]])*(c.P[c.F].mean(1)-np.array([0,float(p.y(150)),0])*[0,1,0]-np.array([0,0,1.0])*c.P[c.F].mean(1)[:,2:3])).sum()>0 else c.F[:,::-1]
    for sd in(1,-1):
        i=np.interp(130,H[:,0],H[:,3])*s; e=ball(p,"eye%d"%sd,"left" if sd>0 else "right",(634 if sd>0 else 993,131.5),6.2,sd*(i*0.83),squash=0.85,bones=dict(Head=1.0),shine=0.85,weave=0.0); e.paint=(lambda P_,N_,uv,sd=sd:(lambda d:np.where((d<0.35)[:,None],np.array([[0.80,0.82,0.86]]),np.where((d<0.62)[:,None],np.array([[0.62,0.65,0.72]]),np.array([[0.10,0.10,0.12]]))))(np.hypot((712-P_[:,2]/s) - 634,p.row(P_[:,1])-131.5)/6.2))
    feathers(p,rng,Z)
    # the cord with the names on it
    line=[("front",111,178),("front",117,206),("front",128,222),("front",142,232),("front",156,236),("front",170,232),("front",184,222),("front",195,206),("front",201,178)]; k=["skin","head"]; band(p,"necklace",line,4.2,k,out=0.012,cols=2,bones="trunk",shine=0.08,weave=0.0)
    for i,(x0,y0,x1,y1) in enumerate(((121,230,138,261),(147,243,166,281),(171,231,188,262))): z=lay(p,((x0+x1)/2-156)*s,p.y((y0+y1)/2),0.014,k); box(p,"tag%d"%i,"front",(x0,y0,x1,y1),(((x0+x1)/2-156)*s,p.y((y0+y1)/2),z),0,((x1-x0)*s,(y1-y0)*s,0.013),n=(5,14),bulge=0.0,top=1.0,edge=0.03,bones="trunk",shine=0.10,weave=0.0)
    p.img[:]=raw; p.ratio=0.55
    for c in p.parts: c.slot="cloth"
    return p
def vane(seed):
    """one feather, from quill to tip: blue-black, its barbs, its shaft"""
    g=np.random.default_rng(seed); h,w=96,24; y,x=np.mgrid[0:h,0:w]; u=(x+0.5)/w*2-1; t=y/h; b=cv2.GaussianBlur(g.random((h,w)).astype(np.float32),(0,0),0.8); barb=0.5+0.5*np.sin((y+np.abs(u)*w*0.55)*1.5+g.random()*6); v=0.085+0.055*barb*(b*1.5)+0.03*np.abs(u); im=np.stack([v*0.98,v*1.0,v*1.16],2); sheen=np.exp(-((u-0.35)/0.3)**2)*np.exp(-((t-0.55)/0.3)**2)*0.10; im+=sheen[...,None]*np.array([0.40,0.62,0.95]); shaft=np.exp(-(u/0.07)**2)*(1-t)**0.5; im+=shaft[...,None]*0.10; return np.clip(im,0,1).astype(np.float32)
def feathers(p,rng,Z):
    s=p.s; T=tree(p,["skin","legL","legR","head"]); own=[vane(i) for i in range(4)]; n=[0]
    skin=next(c for c in p.parts if c.name=="skin"); TS=BVHTree.FromPolygons([Vector(x) for x in skin.P],skin.F.tolist())
    def one(root,d,up,l,w,W,curl=0.10,lift=0.004):
        d=np.array(d,float); d/=np.linalg.norm(d); d+=rng.normal(0,0.085,3); d/=np.linalg.norm(d); l*=rng.uniform(0.84,1.14); up=np.array(up,float); up-=d*(up@d); up/=np.linalg.norm(up); sd=np.cross(d,up); P=np.zeros((6,3,3)); t=np.array([0,0.14,0.38,0.64,0.86,1.0]); wd=np.array([0.30,0.72,1.0,0.94,0.62,0.04])*w/2
        for i in range(6):
            c=np.array(root)+d*l*t[i]+up*(lift+curl*l*(t[i]**2)*0.6-0.0*l)
            for j,q in enumerate((-1,0,1)): P[i,j]=c+sd*wd[i]*q+up*(0.10*wd[i]*(q==0))
        c=grid(p,"feather%d"%n[0],P,None,"cloth",W=np.repeat(W[None],18,0),facing=tuple(up),shine=0.30,weave=0.0); c.own=own[n[0]%4]; c.room=0.55; n[0]+=1
    w_=lambda **k: rigid(p,1,**k)[0]
    def at(o,d,t=TS):          # where the body is, looked at from outside
        h=t.ray_cast(Vector(np.array(o)+np.array(d)*0.6),-Vector(d),0.6); return (np.array(h[0]),np.array(h[1])) if h[0] is not None else (np.array(o,float),np.array(d,float))
    for sd,k in((1,"_l"),(-1,"_r")):
        a,b=p.J["lowerarm"+k],p.J["hand"+k]
        for row_,(m,l0,l1,wd,tilt) in enumerate(((10,0.215,0.125,0.046,0.0),(9,0.130,0.085,0.040,0.35))):          # along the forearm, like a wing
            for i in range(m):
                t=i/(m-1); c=a+(b-a)*(0.02+0.90*t); o=np.array([sd*0.35,0.0,-1.0]); o/=np.linalg.norm(o); r,nr=at(c+o*0.0,o); d=np.array([sd*(0.20+0.25*tilt),-0.55-0.75*t,-1.0+0.55*t]); one(r-o*0.008,d,np.array([sd*1.0,0.1,-0.15]),l0+(l1-l0)*t,wd,w_(**{"lowerarm"+k:1.0}),curl=0.05,lift=0.002+0.006*row_)
        a,b=p.J["upperarm"+k],p.J["lowerarm"+k]
        for r_ in range(4):          # over the shoulder
            for i in range(7):
                g=math.radians(-95+190*(i+0.5*(r_%2))/6.5); t=0.02+0.17*r_; c=a+(b-a)*t+np.array([0,0.02,0]); o=np.array([sd*math.cos(g)*0.9,0.55-0.17*r_,math.sin(g)]); o/=np.linalg.norm(o); r,nr=at(c,o); one(r,np.array([sd*0.30,-1.0,o[2]*0.10]),nr,0.105+0.012*rng.random(),0.046,w_(**{"upperarm"+k:0.62,"clavicle"+k:0.38}) if r_<2 else w_(**{"upperarm"+k:0.9,"clavicle"+k:0.1}),curl=0.14)
        for r_ in range(4):          # the thighs
            for i in range(5):
                a_=p.J["thigh"+k]; g=math.radians(-80+160*(i+0.5*(r_%2))/4.5); y=float(p.y(378+26*r_)); o=np.array([sd*math.cos(g),0.0,math.sin(g)]); c=np.array([a_[0],y,Z(np.interp(378+26*r_,[350,430,470],[706,694,684]))]); h=T.ray_cast(Vector(c+o*0.4),-Vector(o),0.4); 
                if h[0] is None: continue
                one(np.array(h[0]),np.array([sd*0.16,-1.0,-0.10]),np.array(h[1]),0.115,0.050,w_(**{"thigh"+k:1.0}),curl=0.12)
    for r_ in range(6):          # down the back
        for i in range(7):
            x=(i-3+0.5*(r_%2))*0.047; y=float(p.y(188+24*r_)); r,nr=at((x,y,-0.02),(0,0,-1)); 
            if abs(x)<0.155: one(r,np.array([x*0.35,-1.0,-0.05]),nr,0.115,0.054,w_(spine_03=1.0) if r_<3 else w_(spine_02=0.6,spine_01=0.4),curl=0.10)
    for r_ in range(3):          # the ruff
        m=15
        for i in range(m):
            g=2*math.pi*(i+0.5*(r_%2))/m; y=float(p.y(176+15*r_)); o=np.array([math.sin(g),0.0,math.cos(g)]); c=np.array([0,y,Z(np.interp(176+15*r_,[170,200],[678,694]))]); h=T.ray_cast(Vector(c+o*0.5),-Vector(o),0.5)
            if h[0] is None: continue
            one(np.array(h[0]),np.array([o[0]*0.45,-1.0,o[2]*0.45]),o,0.110,0.046,w_(neck_01=0.75,spine_03=0.25) if r_==0 else w_(neck_01=0.35,spine_03=0.65),curl=0.10)
    r0=float(p.y(388))          # the tail
    for i in range(9):
        x=(i-4)*0.021; g=(i-4)/4; one((x,r0+0.02,Z(738)+0.012*abs(g)),(g*0.28,-1.0,-0.40),(0,0.35,-1.0),0.47-0.09*abs(g),0.062,w_(pelvis=1.0),curl=0.03,lift=0.002*(i%2))
    for i in range(7): x=(i-3)*0.034; r,nr=at((x,float(p.y(368)),-0.02),(0,0,-1)); one(r,(x*1.2,-1.0,-0.16),nr,0.17,0.062,w_(pelvis=1.0),curl=0.05)
if __name__=="__main__":
    p=make(); bake(p,bump=2.6); write(p,COSTUMES+"crow_man",slots=True)
    if "quick" in sys.argv: sys.exit()
    show(p,'/tmp/b.jpg',views=("front",40,90,140,180,-90,-40),size=(300,680),photo=False)
