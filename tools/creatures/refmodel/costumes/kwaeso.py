"""The people of Kwaeso, from the owner's sheets: a woman in a fitted top and a long skirt of kente, a man in a striped smock
with a cloth over his shoulder.   python kwaeso.py [kwaeso_w kwaeso_m] [quick]"""
from ntoma import *
BEADS=[(0.70,0.52,0.20),(0.62,0.42,0.14),(0.26,0.32,0.46),(0.72,0.66,0.52),(0.55,0.30,0.12),(0.20,0.36,0.36)]
WOMAN=dict(cx=(150.5,410.5,680,929),sole=713,eye=119,mirror=True,floor=52,snap=5,
  clone=[(104,160,198,224,0,69),(366,160,456,193,0,69),(122,216,182,252,0,69),(634,378,694,476,0,139),(910,378,976,476,0,139),(212,394,234,470,0,139),(70,394,84,470,0,139),(332,394,342,470,0,139),(478,394,490,470,0,139)],
  torso=dict(front=[(190,96,205),(220,88,213),(240,91,211),(260,94,209),(280,95,207),(300,95,205),(320,91,209),(340,84,217),(360,81,221),(378,80,221)],back=[(190,356,465),(220,346,475),(240,350,473),(260,353,472),(280,356,469),(300,357,467),(320,355,468),(340,347,479),(360,341,483),(378,339,483)]),
  torso_z=dict(left=[(190,652,718),(220,633,727),(240,625,728),(260,625,727),(280,626,724),(300,627,718),(320,625,715),(340,623,725),(360,621,733),(378,621,735)]),
  skirt=dict(front=[(360,82,219),(380,80,221),(400,80,223),(440,78,225),(480,79,225),(560,80,226),(640,80,226),(668,81,225)],back=[(360,341,482),(380,340,483),(440,337,484),(500,338,484),(640,339,483),(668,341,482)],
    left=[(360,624,732),(400,627,736),(440,628,734),(480,628,733),(560,629,733),(640,630,736),(668,632,735)],right=[(360,878,986),(400,872,982),(440,874,982),(480,876,982),(560,877,983),(640,875,981),(668,878,979)]),
  armR=dict(yoke=212,front=[(188,84,96),(200,75,96),(220,65,94),(240,59,94),(258,55,92),(268,56,91)],back=[(188,464,476),(200,466,486),(220,470,496),(240,471,502),(258,471,508),(268,472,507)],right=[(188,906,930),(200,900,936),(220,894,944),(240,892,942),(258,894,940),(268,896,938)]))
def base(who,sex,M,rects,cut,want):
    p=Person(who,sex,M); bare(p,rects,cut,want=want); tucked(p,p.parts[-1]); p.parts[-1].weave=0.125; return p
def kwaeso_w():
    M=copy.deepcopy(WOMAN); p=None; NECK=((-0.2,-0.120,-0.108,-0.092,-0.048,0,0.048,0.092,0.108,0.120,0.2),(150,150,183,203,219,220,219,203,183,150,150)); BACK=((-0.2,-0.120,-0.104,-0.05,0,0.05,0.104,0.120,0.2),(150,150,184,189,190,189,184,150,150))
    row_=lambda p,P: np.where(P[:,2]>0.0,np.interp(P[:,0],*NECK),np.interp(P[:,0],*BACK)); R=lambda M: M["R"]
    q=lambda P_: None
    def skin(M): P=M["P"]; p=skin.p; row=p.row(P[:,1]); arm=np.where(M["both"]>0.5,248-row,1.0); chest=np.where((np.abs(P[:,0])<0.13)&(M["both"]<0.4),(row-row_(p,P)-9),1.0); shin=np.where(M["both"]<0.3,630-row,1.0); return np.maximum(np.minimum(np.minimum(arm,chest),shin)*0.01,M["hw"]-0.34)
    p=Person("kwaeso_w","female",M); skin.p=p; bare(p,[(62,276,88,320),(124,180,176,205)],skin,want=(0.47,0.285,0.20)); tucked(p,p.parts[-1]); p.parts[-1].weave=0.125
    dep=np.array(M["torso_z"]["left"],float)
    p.m["torso"]["left"]=[tuple(q_) for q_ in dep]; p.m["torso"]["right"]=[(y,929-(b-680),929+(680-a)) for y,a,b in dep]
    c=shell(p,"top","torso",[lambda M,p: (row_(p,M["P"])-p.row(M["P"][:,1]))*0.01,lambda M,p:M["both"]-0.62,lambda M,p:(p.row(M["P"][:,1])-376)*0.01,lambda M,p:M["hw"]-0.55],rounds=14,under=lambda M:0.0065-0.0025*step(0.10,0.15,np.abs(M["R"][:,0])),fade=(196,236),shine=0.08,inset=5); c.views=("front","back"); clear(p,c,0.004,(180,374)); lip(p,c,0.010)
    for sd,r in((1,"armL"),(-1,"armR")):
        a=shell(p,"sleeve"+r[-1],r,[lambda M,p,sd=sd:0.118-R(M)[:,0]*sd,lambda M,p:(1.30-R(M)[:,1])-0.0 if False else 0.3-M["both"],lambda M,p,sd=sd:(p.row(M["P"][:,1])-(262-(np.abs(M["P"][:,0])-0.20)*40))*0.01],side=sd,rounds=8,under=lambda M:0.007+0*M["both"],fade=(196,228),slot="arms",shine=0.08); tuck(p,a,"top",0.004,a.armness<0.55); lip(p,a,0.010)
    rows=[360,372,384,400,420,440,480,520,560,600,640,664]; z0=hips(p,[366])[0]*0.7; P=ring(p,"x","skirt",rows,56,out=0.001,over=["top"],about=(None,lambda Y:np.full(len(Y),z0)),shape=lambda a,t:-0.008*step(0.05,0,t)+0.0025*np.sin(a*5+1)*t,raw=True); A=np.linspace(-math.pi,math.pi,57); P[-1,:,1]=p.y(667-9*np.abs(np.sin(A))**3); P=tidy(p,P,3); c=grid(p,"skirt",roll(P,0.006,rows=2),"skirt",closed=True,bones="skirt",shine=0.08); c.sharp=7
    sandals(p,(0.36,0.19,0.10)); necklace(p,[(180,182),(178,203),(172,220),(164,234),(151,241),(138,234),(129,220),(124,203),(122,182)],166,0.0066,60,BEADS,["top","hands"])
    for sd in(1,-1):
        for k,(rw,o) in enumerate(((0.018,0.004),(0.006,0.005))): bracelet(p,sd,rw,o,0.0046,19,BEADS,k*3+sd+4)
    return p
def flipped(p,dst,src,y0,y1,x0,x1,soft=5):
    """columns x0..x1 of one figure painted from the other half of it, or from another view: x -> dst+src-x"""
    a,b=dst+src-x1,dst+src-x0; q=p.clean[y0:y1,int(a)+1:int(b)+1][:,::-1].astype(np.float32); w=q.shape[1]; m=np.zeros((y1-y0,w),np.float32); m[soft//2:-(soft//2),soft//2:-(soft//2)]=1; m=cv2.GaussianBlur(m,(0,0),soft/2.5)[...,None]; o=p.clean[y0:y1,int(x0):int(x0)+w].astype(np.float32); p.clean[y0:y1,int(x0):int(x0)+w]=np.clip(q*m+o*(1-m),0,255).astype(np.uint8)
_R=[(190,895,938),(220,872,948),(240,866,966),(260,864,975),(280,862,981),(300,861,985),(320,856,987),(340,853,993),(380,847,1002),(400,845,1010),(425,842,1013),(440,845,1008)]
_L=[(440,882,970),(460,881,969),(500,884,966),(540,883,962),(560,883,956),(580,884,948),(597,889,942)]
over=lambda t: [(y,683-(b-926),683-(a-926)) for y,a,b in t]
_LR=dict(front=[(440,80,152),(480,79,154),(500,77,149),(520,76,146),(540,76,143),(560,76,140),(580,76,139),(597,80,135)],back=[(440,427,504),(480,427,502),(500,428,502),(520,432,502),(540,436,503),(560,440,503),(580,442,503),(597,446,500)],right=_L)
_LL=dict(front=[(y,305-b,305-a) for y,a,b in _LR["front"]],back=[(y,851-b,851-a) for y,a,b in _LR["back"]],left=over(_L))
_ARM=dict(yoke=205,front=[(188,80,98),(205,62,96),(222,45,93),(240,46,90),(260,50,87),(280,55,84)],back=[(188,480,498),(205,482,516),(222,485,533),(240,488,532),(260,491,528),(280,494,523)],right=[(188,894,932),(205,876,934),(222,870,939),(240,872,938),(260,876,935),(280,878,934)])
MAN=dict(cx=(152.5,425.6,683,926),sole=714,eye=122,mirror=True,floor=52,snap=0,keep=("torso","armR","legR","legL"),
  torso=dict(front=[(190,88,217),(220,82,223),(260,82,223),(290,83,222),(310,83,222),(340,79,226),(370,72,233),(400,69,238),(425,70,238),(440,73,234)],back=[(190,362,489),(220,356,495),(260,355,496),(300,355,496),(340,351,500),(380,345,506),(400,344,507),(440,345,506)],right=_R,left=over(_R)),armR=_ARM,legR=_LR,legL=_LL)
def neckline(p,front,back):
    """rows of a garment's upper edge in front and behind: [(columns from the middle, row)]; none outside them"""
    f,b=np.array(front,float),np.array(back,float); g=lambda t,x: np.where((x<t[0,0]*p.s)|(x>t[-1,0]*p.s),100.0,np.interp(x,t[:,0]*p.s,t[:,1])); return lambda P: np.where(P[:,2]>0.0,g(f,P[:,0]),g(b,P[:,0]))
def skin_at(p,edge,sleeve,shin,gap=9,wide=0.13):
    """the bare places: arms under the sleeve's row, the neck above the edge, legs under a row"""
    def f(M):
        P=M["P"]; row=p.row(P[:,1]); arm=np.where(M["both"]>0.5,sleeve-row,1.0); chest=np.where((np.abs(P[:,0])<wide)&(M["both"]<0.4),row-edge(P)-gap,1.0); leg=np.where(M["both"]<0.3,shin-row,1.0); return np.maximum(np.minimum(np.minimum(arm,chest),leg)*0.01,M["hw"]-0.34)
    return f
def kwaeso_m():
    p=Person("kwaeso_m","male",copy.deepcopy(MAN)); s=p.s; raw=p.img.copy(); R=lambda M: M["R"]
    # the arm off his side, then one side for both; the half of him under the cloth from the half that shows
    for x0,y0,x1,y1,dx,dy in [(904,250,944,400,42,0),(872,262,908,400,70,0),(900,396,966,442,48,-6),(922,438,970,480,0,44)]: p._clone(x0,y0,x1,y1,dx,dy)
    brown=lambda q: ((q[...,0]-q[...,2])>6)|(q.min(2)>196)
    for v,b in(("front",(40,150,160,302)),("front",(60,396,250,446)),("back",(420,150,536,302)),("back",(332,396,522,452)),("right",(858,165,952,300)),("right",(836,392,1022,450))): healed(p,v,b,None,brown)
    flipped(p,683,926,160,600,596,772); flipped(p,152.5,152.5,150,450,153,264); flipped(p,425.6,425.6,150,450,332,425)
    edge=neckline(p,[(-30,150),(-27,173),(-14,192),(-9,197),(0,228),(9,197),(14,192),(27,173),(30,150)],[(-36,150),(-33,172),(0,174),(33,172),(36,150)])
    bare(p,[(60,290,78,330),(100,600,122,640)],skin_at(p,edge,232,570,gap=12,wide=0.085),want=(0.40,0.245,0.175)); tucked(p,p.parts[-1]); p.parts[-1].weave=0.125
    for sd,r in((1,"legL"),(-1,"legR")):
        c=shell(p,"trouser"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:(400-p.row(M["P"][:,1]))*0.01,lambda M,p:(p.row(M["P"][:,1])-594)*0.01,lambda M,p:M["both"]-0.3],side=sd,rounds=14,rims=0,out=0.004,slot="legs",shine=0.05); lip(p,c,0.012)
    c=shell(p,"smock","torso",[lambda M,p: (edge(M["P"])-p.row(M["P"][:,1]))*0.01,lambda M,p:M["both"]-0.72,lambda M,p:(p.row(M["P"][:,1])-322)*0.01,lambda M,p:M["hw"]-0.55],rounds=18,under=lambda M:0.008-0.002*step(0.10,0.15,np.abs(M["R"][:,0])),fade=(205,262),shine=0.05,inset=2.5); clear(p,c,0.005,(180,320))
    for sd,r in((1,"armL"),(-1,"armR")):
        a=shell(p,"sleeve"+r[-1],r,[lambda M,p,sd=sd:0.125-R(M)[:,0]*sd,lambda M,p:0.22-M["both"],lambda M,p:(p.row(M["P"][:,1])-(277-np.clip((np.abs(M["P"][:,0])/p.s-70),0,60)*0.85))*0.01],side=sd,rounds=10,under=lambda M:0.010+0*M["both"],fade=(192,214),slot="arms",shine=0.05); tuck(p,a,"smock",0.004,a.armness<0.6); lip(p,a,0.014); a.raw=False
    rows=[314,320,328,338,350,365,382,400,418,432,440]; P=ring(p,"x","torso",rows,72,out=0.002,over=["smock"],shape=lambda a,t:-0.007*step(0.06,0,t)+0.010*step(0.02,0.8,t)*(np.sin(a*17+0.8)+0.4*np.sin(a*29+2)),raw=True); A=np.linspace(-math.pi,math.pi,73); P[-1,:,1]=p.y(438+3*np.sin(A*5)-4*np.cos(A)); P[:,-1]=P[:,0]; grid(p,"skirt",roll(P,0.006,rows=2),"torso",closed=True,bones="skirt",shine=0.05)
    sandals(p,(0.36,0.19,0.10))
    for sd in(1,-1): bracelet(p,sd,0.010,0.005,0.0062,17,[(0.70,0.52,0.24),(0.62,0.42,0.16),(0.74,0.62,0.38),(0.30,0.40,0.40)],sd+4)
    for c in p.parts:
        if c.name in("smock","skirt"): c.sharp=5
    p.img[:]=raw; ln=[("front",192,349),("front",197,315),("front",201,280),("front",206,240),("front",210,205),("front",212,182),("back",369,182),("back",374,205),("back",380,240),("back",387,280),("back",396,315),("back",402,349)]
    k=len(p.parts); band(p,"shawl",ln,52,["smock","skirt","sleeveL"],out=0.021,cols=6,thick=0.012,shine=0.06,weave=1.0,bones="trunk",slot="shawl",mat="cloth"); q=p.parts[-1]; q.raw=True
    return p
_NR=[(190,896,936),(220,870,962),(260,865,977),(300,866,987),(325,875,987),(345,876,987),(360,875,985),(380,860,992),(400,852,1000),(430,842,1007),(442,843,1005)]; _NT=[(190,64),(220,68),(260,68),(290,68),(310,70),(325,68),(345,62),(360,66),(380,77),(400,83),(430,88),(442,87)]
_NL=[(440,876,972),(460,880,970),(500,883,968),(540,883,964),(560,884,957),(585,884,945),(600,890,936)]; turn=lambda t: [(y,682-(b-925),682-(a-925)) for y,a,b in t]
_NLR=dict(front=[(440,78,152),(460,78,152),(500,77,150),(520,77,142),(540,76,138),(560,76,136),(585,75,136),(600,80,133)],back=[(440,425,500),(460,425,500),(500,426,500),(520,432,501),(540,439,502),(560,442,502),(585,443,504),(600,446,500)],right=_NL)
_NA=dict(yoke=208,front=[(188,80,96),(208,57,94),(230,41,92),(245,45,90),(262,52,88),(277,58,86)],back=[(188,481,497),(208,483,520),(230,485,536),(245,487,532),(262,489,525),(277,491,519)],right=[(188,896,928),(208,880,932),(230,874,936),(245,872,937),(262,873,936),(277,876,934)])
NANA=dict(cx=(152.5,425,682,925),sole=712,eye=123,mirror=True,floor=52,snap=0,keep=("torso","armR","legR","legL"),torso=dict(front=mirror_rows(152.5,_NT),back=mirror_rows(425,_NT),right=_NR,left=turn(_NR)),armR=_NA,legR=_NLR,
    legL=dict(front=[(y,305-b,305-a) for y,a,b in _NLR["front"]],back=[(y,850-b,850-a) for y,a,b in _NLR["back"]],left=turn(_NL)))
def nana_asare():
    p=Person("nana_asare","male",copy.deepcopy(NANA)); s=p.s; raw=p.img.copy(); R=lambda M: M["R"]
    for x0,y0,x1,y1,dx,dy in [(872,236,930,336,58,0),(884,326,954,402,56,0),(920,396,966,478,-54,-8),(676,236,736,336,-52,0),(660,326,722,402,-44,0),(636,396,686,478,54,-8)]: p._clone(x0,y0,x1,y1,dx,dy)
    pale=lambda q: q.min(2)>132
    for v,b in(("left",(600,180,770,600)),("right",(836,180,1012,600))): healed(p,v,b,None,pale)
    edge=neckline(p,[(-31,150),(-28,175),(-12,197),(-8,199),(0,230),(8,199),(12,197),(28,175),(31,150)],[(-34,150),(-31,172),(0,176),(31,172),(34,150)])
    dark=lambda q: (q.mean(2)<66)|(q.min(2)>120)
    for v,b in(("front",(38,190,86,296)),("front",(218,190,268,296)),("back",(310,190,356,296)),("back",(494,190,542,296)),("front",(118,165,190,232))): healed(p,v,b,None,dark)
    bare(p,[(56,290,78,330),(98,610,118,650)],skin_at(p,edge,236,574,gap=12,wide=0.085),want=(0.33,0.200,0.145)); tucked(p,p.parts[-1])
    for sd,r in((1,"legL"),(-1,"legR")):
        c=shell(p,"trouser"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:(400-p.row(M["P"][:,1]))*0.01,lambda M,p:(p.row(M["P"][:,1])-598)*0.01,lambda M,p:M["both"]-0.3],side=sd,rounds=14,rims=0,out=0.004,slot="legs",shine=0.05); lip(p,c,0.012)
    c=shell(p,"smock","torso",[lambda M,p: (edge(M["P"])-p.row(M["P"][:,1]))*0.01,lambda M,p:M["both"]-0.72,lambda M,p:(p.row(M["P"][:,1])-350)*0.01,lambda M,p:M["hw"]-0.55],rounds=18,under=lambda M:0.008-0.002*step(0.10,0.15,np.abs(M["R"][:,0])),fade=(205,262),shine=0.05,inset=2.5); clear(p,c,0.005,(180,350))
    for sd,r in((1,"armL"),(-1,"armR")):
        a=shell(p,"sleeve"+r[-1],r,[lambda M,p,sd=sd:0.125-R(M)[:,0]*sd,lambda M,p:0.22-M["both"],lambda M,p:(p.row(M["P"][:,1])-(279-np.clip((np.abs(M["P"][:,0])/p.s-68),0,60)*0.95))*0.01],side=sd,rounds=10,under=lambda M:0.010+0*M["both"],fade=(192,214),slot="arms",shine=0.05); tuck(p,a,"smock",0.004,a.armness<0.6); lip(p,a,0.014); a.raw=False
    rows=[343,349,356,365,378,392,406,420,432,441]; P=ring(p,"x","torso",rows,72,out=0.002,over=["smock"],shape=lambda a,t:-0.004*step(0.06,0,t)+0.011*step(0.02,0.8,t)*(np.sin(a*15+0.8)+0.4*np.sin(a*26+2)),raw=True); A=np.linspace(-math.pi,math.pi,73); P[-1,:,1]=p.y(439+3*np.sin(A*5)); P[:,-1]=P[:,0]; grid(p,"skirt",roll(P,0.006,rows=2),"torso",closed=True,bones="skirt",shine=0.05)
    for c in p.parts:
        if c.name in("smock","skirt"): c.sharp=4
    leather=lambda P,N,uv: np.array([0.20,0.115,0.075])*(0.80+0.30*np.clip(N[:,1],-1,1)+0.10*np.sin(P[:,0]*310+P[:,2]*270))[:,None]*(1-0.35*(np.abs(uv[:,1]-0.5)>0.42))[:,None]
    b=ring(p,"belt","torso",[343,346,350,355,360,364,367],48,out=0.006,over=["smock","skirt"],shape=lambda a,t:0.003*np.sin(np.pi*np.clip(t,0,1)),bones="trunk",shine=0.35,weave=0.0); b.paint=leather
    hip=lambda sd: dict(pelvis=0.8,**{"thigh_l" if sd>0 else "thigh_r":0.2}); O=["smock","skirt","belt"]
    for sd,rect in((-1,(80,354,109,404)),(1,(205,355,235,401))): x=((rect[0]+rect[2])/2-152.5)*s; box(p,"pouch%d"%sd,"front",rect,(x,p.y(379),lay(p,x,p.y(372),0.020,O)),sd*28,(0.072,0.125,0.050),tilt=-4,edge=0.12,bones=hip(sd),shine=0.32,weave=0.0)
    chest=dict(spine_03=0.6,spine_02=0.4)
    for n,view,rect,y,sz in (("charm0","front",(142,261,164,292),277,(0.056,0.080,0.022)),("charm1","front",(95,217,107,239),228,(0.031,0.058,0.018)),("charm2","front",(206,204,218,226),215,(0.031,0.058,0.018)),("charm3","front",(108,306,120,331),319,(0.031,0.060,0.018)),("charm4","front",(189,300,200,325),313,(0.029,0.060,0.018)),
        ("charm5","back",(419,253,440,280),267,(0.056,0.074,0.022)),("charm6","back",(368,226,381,248),238,(0.033,0.058,0.018)),("charm7","back",(477,196,490,218),207,(0.033,0.058,0.018)),("charm8","back",(420,197,433,217),207,(0.033,0.052,0.018))):
        sg=1 if view=="front" else -1; x=((rect[0]+rect[2])/2-p.cx[view])*s*sg; box(p,n,view,rect,(x,p.y(y),lay(p,x,p.y(y),0.010,["smock"],sg)),0 if sg>0 else 180,sz,edge=0.14,bones=chest,shine=0.3,weave=0.0)
    sandals(p,(0.36,0.19,0.10))
    for sd in(1,-1):
        for k,h in enumerate((0.022,0.010,-0.002)): bracelet(p,sd,h,0.004,0.0046,20,[(0.30,0.18,0.10),(0.36,0.22,0.12),(0.24,0.14,0.09),(0.56,0.44,0.26)],k*3+sd+4)
    p.skin=None; return p
_W=[(225,60),(250,63),(280,65),(300,69),(320,67),(340,71),(360,75),(400,79),(440,81),(480,84),(540,86),(570,85)]; _U=[(530,78),(600,78),(657,78)]
SERWAA=dict(cx=(157.5,426.7,684,922),sole=701,eye=125,mirror=True,floor=52,snap=0,keep=("skirt","under"),
  skirt=dict(front=mirror_rows(157.5,_W),back=mirror_rows(426.7,_W),left=[(225,640,740),(260,623,741),(280,616,740),(300,616,738),(320,611,732),(340,611,741),(360,614,747),(400,616,750),(480,618,747),(540,619,743),(570,620,743)],
    right=[(225,862,960),(260,862,981),(280,864,986),(300,867,991),(320,866,993),(340,858,992),(380,852,991),(440,856,990),(500,858,992),(540,861,993),(570,861,992)]),
  under=dict(front=mirror_rows(157.5,_U),back=mirror_rows(426.7,_U),left=[(530,626,741),(657,626,741)],right=[(530,862,988),(657,862,988)]))
def serwaa():
    p=Person("serwaa","female",copy.deepcopy(SERWAA)); s=p.s; solid(p,["skirt"],(229,566)); solid(p,["under"],(555,656))
    for x0,y0,x1,y1,dx,dy in [(120,224,150,270,-27,0),(148,224,172,270,46,0),(168,224,196,270,26,0),(66,376,92,482,28,0),(224,376,252,482,-30,0),(332,376,352,470,24,0),(496,376,520,470,-26,0),(680,236,736,334,-54,0),(664,326,732,404,-54,0),(642,396,690,482,46,0),
        (862,236,922,334,60,0),(908,326,950,404,42,0),(876,326,914,404,72,0),(914,394,964,482,-56,0)]: p._clone(x0,y0,x1,y1,dx,dy)
    top=[(-180,255),(-130,254),(-90,246),(-50,234),(0,229),(50,234),(90,246),(130,254),(180,255)]; edge=lambda P: np.interp(np.degrees(np.arctan2(P[:,0],P[:,2])),*zip(*top))
    bare(p,[(66,250,86,300)],skin_at(p,edge,100,628,gap=14,wide=0.3),marks=skinned,want=(0.42,0.235,0.165)); tucked(p,p.parts[-1]); p.parts[-1].weave=0.0
    beneath(p); roll_=lambda y,at,w: math.exp(-((y-at)/w)**2)
    wound(p,"slip",[(-180,530),(180,530)],[(-180,656),(-90,655),(0,654),(40,657),(60,645),(120,652),(180,656)],["under"],region="under",rows=9,wave=lambda a,t,y: 0.003*math.sin(a*7+1)*t,shine=0.06)
    c=wound(p,"cloth",top,[(-180,567),(-90,565),(0,565),(35,559),(62,545),(85,541),(110,551),(140,563),(180,567)],["under"],rows=30,cols=80,wave=lambda a,t,y: 0.006*roll_(y,326,9)-0.004*roll_(y,313,6)+0.003*math.sin(a*8+1.3)*t+0.010*t**3*math.exp(-((math.degrees(a)-72)/22)**2),waist=(345,400),shine=0.06); drop(p,"under"); c.sharp=5; c.slip=5
    sandals(p,(0.33,0.27,0.18)); white=[(0.80,0.78,0.71),(0.86,0.84,0.78),(0.74,0.71,0.63)]
    necklace(p,[(190,190),(189,205),(184,222),(176,236),(158,243),(139,235),(130,222),(126,205),(125,190)],172,0.0060,64,white,["cloth","hands"],3,"beads1"); necklace(p,[(193,190),(193,210),(189,232),(179,252),(159,263),(139,253),(128,232),(123,210),(122,190)],175,0.0064,70,white,["cloth","hands"],5,"beads2")
    for sd in(1,-1):
        for k,h in enumerate((0.018,0.005)): bracelet(p,sd,h,0.004+0.001*k,0.0052,18,white,k*3+sd+4)
    return p
# ---------------------------------------------------------------- the cloth round a head
WRAPS=dict(headwrap=("kwaeso_w",(150.5,410.5,680,929),119,713,(676,128),39.5,[(641.7,91.7),(652,80),(653,70),(659,65),(667,62),(677,66),(699,64),(714,68),(729,79),(739,91.7),(741.7,103),(739,116.7),(732,128),(729,137),(728,144),(720,151),(707,154),(700.7,151)]),
    headwrap_white=("serwaa",(157.5,426.7,684,922),125,701,(686,134),39.0,[(649.5,95.6),(656,87),(658,76),(670,70.6),(679,75),(694,76),(712,80),(730,93),(743,109),(745,122),(737,137),(731,149),(722,157),(710,158),(704,151)]))
def headwrap(name):
    """a cloth tied round the head, from the photographs of the side: bent over from ear to ear. A piece of its own, on the Head bone"""
    import bpy; from scipy.interpolate import PchipInterpolator as Pc
    who,cx,eye,sole,C,wide,K=WRAPS[name]; rowsF=[(eye-62,8),(eye-54,18),(eye-48,27),(eye-38,37),(eye-26,42),(eye-12,43.5),(eye,41),(eye+12,37),(eye+24,30),(eye+36,22)]
    M=dict(cx=cx,sole=sole,eye=eye,floor=52,snap=0,wrap=dict(front=mirror_rows(cx[0],rowsF),back=mirror_rows(cx[1],rowsF),left=[(eye-60,cx[2]-20,cx[2]+40),(eye-40,cx[2]-32,cx[2]+52),(eye-15,cx[2]-20,cx[2]+61),(eye+10,cx[2]-6,cx[2]+58),(eye+36,cx[2]+18,cx[2]+46)],right=[(eye-60,cx[3]-40,cx[3]+20),(eye-40,cx[3]-52,cx[3]+32),(eye-15,cx[3]-61,cx[3]+20),(eye+10,cx[3]-58,cx[3]+6),(eye+36,cx[3]-46,cx[3]-18)]),torso=dict(front=[(0,0,1),(900,0,1)]))
    p=Person(who,"female",M); s=p.s; p.name=name; name.endswith("white") and solid(p,["wrap"],(int(eye-52),int(eye+30))); k=np.array(K,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(k,axis=0),axis=1))]; n=46; t=np.linspace(0,1,n+1); X,Y=Pc(d/d[-1],k[:,0])(t),Pc(d/d[-1],k[:,1])(t); m=22; P=np.zeros((2*m+1,n+1,3)); skull=skin_tree(p,np.asarray(p.b.hw)>0.6); ear=29.0
    for i in range(2*m+1):
        u=(i-m)/m; f=math.cos(abs(u)*math.pi/2)**0.85
        for j in range(n+1):
            g=math.sin(math.pi*t[j])**0.6; dw=(wide-ear)*1.25*g; x=math.sin(abs(u)*math.pi/2)**0.95*(ear+dw*4*f*(1-f)+(wide-ear)*0.2*g*f); P[i,j]=[np.sign(u)*x*s,p.y(C[1]+(Y[j]-C[1])*f),(cx[2]-(C[0]+(X[j]-C[0])*f))*s]
            a=math.atan2(P[i,j,1]-p.y(C[1]),P[i,j,2]); P[i,j]*=[1,1,1]
    c0=np.array([0,float(p.y(C[1]-12)),(cx[2]-C[0]-6)*s]); w=np.linspace(0,1,2*m+1)
    for i in range(2*m+1):           # folds that run round it from ear to ear
        for j in range(n+1): o=P[i,j]-c0; P[i,j]+=o/max(np.linalg.norm(o),1e-6)*0.0032*math.sin(t[j]*2*math.pi*7+2.2*math.sin(w[i]*math.pi))*math.sin(math.pi*w[i])*math.sin(math.pi*t[j])**0.3
    P=off(P,skull,0.006,1)
    for i in range(2*m+1):           # its front edge lies on her forehead and temples
        for j in range(9):
            h=skull.find_nearest(Vector(P[i,j]),0.3); w_=(1-j/9)**1.5; q=np.array(h[0])+np.array(h[1])*(0.009+0.0045*j); P[i,j]=P[i,j]*(1-w_)+q*w_
    P[:,:10]=ndimage.gaussian_filter(P,(1.2,0.8,0),mode="nearest")[:,:10]; P=off(P,skull,0.005,1); front=P[:,:1]+(c0-P[:,:1])*0.10-[0,0,0.004]; back=P[:,-1:]+(c0-P[:,-1:])*0.12; P=np.concatenate([front,P,back],1); W=rigid(p,P.shape[0]*P.shape[1],Head=1.0); p.parts=[]; c=grid(p,"wrap",P,"wrap",W=W,facing=(0,1,0)); T=c.P[c.F]; N=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); c.F=c.F[:,::-1] if (N*(T.mean(1)-c0)).sum()<0 else c.F; c.plain=True; c.sharp=4; c.shine=0.08; p.skin=None
    yy,xx=np.mgrid[0:p.clean.shape[0],0:p.clean.shape[1]]; fy=eye+9; face=((xx-cx[0])/(33.0))**2+((yy-fy)/41.0)**2<1; p.clean[face]=(255,0,255)          # her face is no cloth
    bad=(lambda q: (q.max(2)-q.min(2)>38)|(q.mean(2)<96)) if name.endswith("white") else (lambda q: (q[...,1]/np.maximum(q[...,0],1)<0.66)&(q.mean(2)>70)&(q[...,2]/np.maximum(q[...,0],1)>0.42)|(q[...,2]>q[...,0]*0.95)&(q[...,1]<60)); [healed(p,v,b,None,bad) for v,b in(("front",(int(cx[0]-50),int(eye-66),int(cx[0]+50),int(eye+34))),("back",(int(cx[1]-50),int(eye-66),int(cx[1]+50),int(eye+40))),("left",(int(cx[2]-46),int(eye-62),int(cx[2]+66),int(eye+42))),("right",(int(cx[3]-66),int(eye-62),int(cx[3]+46),int(eye+42))))]
    bake(p,512); R,_=stand(p,c.P,c.W); b=p.b; J=b.J[b.i["Head"]]; out=paths.GAME+"assets/character/"+name; Image.fromarray((np.clip(p.tex,0,1)*255).astype(np.uint8)).save(out+"_albedo.png"); Image.fromarray(((p.nrm*0.5+0.5)*255).astype(np.uint8)).save(out+"_normal.png"); Image.fromarray((np.clip(p.mask,0,1)*255).astype(np.uint8)).save(out+"_mask.png")
    bpy.ops.wm.read_factory_settings(use_empty=True); mt=bpy.data.materials.new("Cloth"); me=bpy.data.meshes.new("Headwrap"); Q=R-J; me.from_pydata([(x,-z,y) for x,y,z in Q],[],c.F.tolist()); u=me.uv_layers.new(name="UVMap")
    for li,l_ in enumerate(me.loops): u.data[li].uv=(c.at[l_.vertex_index,0],1-c.at[l_.vertex_index,1])
    for q in me.polygons: q.use_smooth=True
    me.materials.append(mt); o=bpy.data.objects.new("Headwrap",me); bpy.context.collection.objects.link(o); o.select_set(True); bpy.ops.export_scene.gltf(filepath=out+".glb",export_format="GLB",use_selection=True,export_yup=True,export_materials="PLACEHOLDER"); print(name,len(c.P),len(c.F)); show(p,"/tmp/%s.jpg"%name,top=int(eye-75),size=(300,300),scale=2.3/p.s*0.9,views=("front",40,90,180,-90),photo=True)
if __name__=="__main__":
    for who in [a for a in sys.argv[1:] if a!="quick"] or ["kwaeso_w","kwaeso_m","nana_asare","serwaa","headwrap","headwrap_white"]:
        if who in WRAPS: headwrap(who); continue
        p=globals()[who](); p.skin=None; p.ratio=0.8
        for c in p.parts: c.slot="cloth" if c.slot!="shawl" else "shawl"
        bake(p); write(p,COSTUMES+who,slots=True)
        if "quick" not in sys.argv: show(p,'/tmp/a.jpg',top=60,size=(300,400),scale=1.15/p.s,views=("front",40,90,180)); show(p,'/tmp/b.jpg',views=("front",40,90,140,180,-90,-40),size=(300,660),photo=False)
