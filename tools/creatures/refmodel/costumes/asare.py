"""Asare of Kwaeso, the twin who asks first: a patched kente tunic without sleeves, a cloth wound round his hips and tied,
trousers to the calf, bare feet, a necklace of teeth, beads, three claw marks on his shoulder, and one plait behind his left
ear.   python asare.py [quick]"""
from paint import *
from kaizen import tube
MARKS=dict(cx=(160.5,436.5,677,932),sole=719,eye=114.5,floor=52,snap=5,
torso=dict(yoke=212,front=[(160,136,184),(166,124,196),(172,110,211),(180,98,223),(185,80,243),(192,80,243),(200,84,239),(216,88,234),(232,92,229),(248,96,226),(264,97,225),(280,97,224),(296,96,224),(312,94,228),(320,97,225),(326,101,220),(332,101,221),(345,98,224),(356,98,224),(364,97,225)],
 back=[(160,412,463),(166,398,476),(172,385,492),(180,368,506),(186,352,520),(200,356,516),(216,361,512),(232,366,508),(248,371,503),(264,372,502),(280,372,499),(296,374,501),(312,370,503),(320,373,500),(326,378,496),(345,373,500),(356,373,500),(364,369,502)]),
belly=dict(left=[(172,670,722),(180,668,728),(190,664,734),(200,656,738),(216,648,741),(232,641,742),(248,637,741),(264,635,740),(280,633,739),(296,632,738),(312,630,735),(320,631,730),(328,631,723),(345,630,728),(356,629,731),(364,630,735)],
 right=[(172,888,940),(180,880,941),(190,874,947),(200,870,955),(216,867,961),(232,865,969),(248,866,972),(264,868,973),(280,869,975),(296,870,977),(312,873,979),(320,878,979),(328,885,978),(345,881,980),(356,875,979),(364,873,978)]),
skirt=dict(front=[(350,99,223),(366,97,226),(380,95,230),(400,92,232),(420,89,235),(440,88,236),(470,87,236),(505,87,236)],back=[(350,374,499),(366,368,503),(380,365,505),(400,361,506),(420,360,506),(440,359,508),(470,360,509),(505,362,511)],
 left=[(350,630,729),(366,630,736),(380,628,738),(400,628,739),(420,628,737),(440,630,734),(470,638,730),(505,648,722)],right=[(350,877,980),(366,872,978),(380,870,981),(400,870,981),(420,872,980),(440,874,979),(470,884,972),(505,889,962)]),
armR=dict(yoke=212,front=[(200,75,84),(216,69,86),(232,67,92),(248,65,96),(264,60,96),(280,58,91),(296,52,85),(312,47,82),(328,44,79),(344,43,74),(360,42,67),(376,41,61),(392,37,61)],back=[(200,514,523),(216,512,529),(232,508,530),(248,502,533),(264,502,537),(280,506,538),(296,511,543),(312,513,548),(328,517,551),(344,521,553),(360,528,553),(376,534,554),(392,534,557)],
 right=[(200,877,931),(216,874,937),(240,880,925),(260,880,922),(280,880,920),(300,884,917),(320,886,921),(340,893,927),(360,902,932),(380,912,938),(395,916,943)]),
armL=dict(yoke=212,front=[(200,240,246),(216,238,253),(232,233,253),(248,227,255),(264,225,259),(280,229,262),(296,234,267),(312,237,271),(328,240,274),(344,244,275),(360,251,276),(376,256,277),(392,257,280)],back=[(200,349,356),(216,344,361),(232,342,366),(248,339,370),(264,335,371),(280,333,366),(296,328,361),(312,324,358),(328,322,355),(344,320,351),(360,321,345),(376,320,341),(392,318,342)],
 left=[(200,681,728),(216,676,733),(240,680,731),(260,685,731),(280,688,729),(300,692,726),(320,688,725),(340,682,718),(360,676,711),(380,670,697),(395,662,694)]),
legR=dict(ankle=664,front=[(350,98,160),(400,90,160),(440,88,160),(460,87,160),(480,86,158),(500,86,154),(520,88,145),(536,87,141),(552,86,137),(568,84,135),(584,83,134),(600,82,135),(608,85,132),(616,90,122),(632,92,120),(648,94,117),(664,92,118),(680,90,116),(696,77,119),(712,66,105),(719,76,100)],
 back=[(350,437,500),(400,437,506),(440,437,509),(460,437,509),(480,442,511),(500,449,511),(520,452,508),(536,455,510),(552,459,510),(568,461,512),(584,461,513),(600,461,514),(608,464,511),(616,470,507),(632,475,505),(648,478,504),(664,476,505),(680,478,505),(696,479,522),(712,479,503)],
 right=[(350,878,979),(400,874,978),(440,882,972),(472,888,964),(488,889,962),(504,889,961),(520,889,959),(536,887,956),(552,883,950),(568,880,946),(584,878,943),(600,878,939),(608,880,936),(616,885,931),(632,887,929),(648,888,931),(664,886,930),(680,884,936),(690,882,948),(700,881,960),(712,886,977),(718,900,977)]),
legL=dict(ankle=664,front=[(350,161,224),(400,161,231),(440,161,236),(460,161,235),(480,163,235),(500,170,235),(520,176,232),(536,179,233),(552,184,233),(568,185,235),(584,186,236),(600,185,237),(608,188,235),(616,197,229),(632,200,227),(648,203,225),(664,202,226),(680,202,229),(696,201,243),(712,213,252),(719,218,245)],
 back=[(350,376,437),(400,361,437),(440,359,437),(460,359,437),(480,361,434),(500,362,426),(520,363,420),(536,363,417),(552,361,412),(568,359,411),(584,358,411),(600,357,410),(608,361,407),(616,364,402),(632,365,396),(648,367,393),(664,368,393),(680,366,393),(696,349,392),(712,368,391)],
 left=[(350,630,729),(400,630,739),(440,640,733),(472,648,725),(488,650,721),(504,651,720),(520,653,721),(536,657,723),(552,662,726),(568,667,729),(584,671,730),(600,674,731),(608,677,729),(616,681,725),(632,682,723),(648,680,722),(664,682,723),(680,676,724),(690,664,727),(700,652,728),(712,631,721),(718,634,712)]))
HEM=[(-180,460),(-160,458),(-140,448),(-120,424),(-104,412),(-90,408),(-78,418),(-66,436),(-52,440),(-34,441),(-20,446),(0,452),(20,448),(38,452),(56,462),(75,456),(90,462),(105,468),(130,470),(150,469),(180,460)]
def chain(p,name,line,r,n,slot,colours,seed=1,bones=None,W=None):
    """beads on a cord: line = places in metres; colours: [(r, g, b)], taken by turns"""
    from scipy.interpolate import PchipInterpolator as Pc
    L=np.array(line,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(L,axis=0),axis=1))]; T=np.linspace(0,1,n*3+1); C=np.stack([Pc(d/d[-1],L[:,i])(T) for i in range(3)],1); g=np.random.default_rng(seed); R=np.full(len(T),r*0.45); R[1::3]=r; R[2::3]=r; P=tube(C,R,6,1.0); kind=g.integers(0,len(colours),n+1)
    c=grid(p,name,P,None,slot,W=W,facing=None,**({"bones":bones} if bones else {}),shine=0.35,weave=0.0,bump=0.4); c.F=c.F if _out(c,P) else c.F[:,::-1]; pal=np.array(colours,float); m=len(T)-1
    c.paint=lambda P_,N_,uv: pal[kind[np.clip((uv[:,1]*m/3).astype(int),0,n)]]*(0.80+0.28*np.clip(N_[:,1],-1,1))[:,None]*np.where(np.abs((uv[:,1]*m/3)%1-0.5)<0.40,1.0,0.35)[:,None]; return c
def _out(c,P):
    import tailor; return tailor._outward(c.P,c.F,P)
def bare(p,rects,cut,marks=None,want=None):
    """arms and feet as they are: the body's own skin"""
    c=hands(p,cut,rects,shine=0.33,weave=0.0,room=1.35,want=want)
    if marks: c.tone=marks
    return c
def make():
    p=Person("asare","male",MARKS); R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); s=p.s; rng=np.random.default_rng(7); raw=p.img.copy(); p.raw0=raw
    # what hangs before the cloth is made as pieces: painted over here
    for x0,y0,x1,y1,dx,dy in [(152,226,168,262,0,38),(136,210,150,248,0,36),(172,210,188,246,0,36),(203,342,226,402,-34,14),
        (680,250,717,336,-38,0),(700,250,734,336,-58,0),(672,194,734,252,0,57),(680,328,718,366,-36,0),(676,366,705,464,30,0),(646,376,680,464,29,0),(636,366,664,404,30,4),      # his arm and hand, from the left
        (905,250,942,336,36,0),(874,250,908,336,68,0),(874,194,942,252,0,57),(884,328,922,366,38,0),(915,340,934,366,20,0),(902,356,936,408,-32,0),(916,404,960,464,0,62),(932,372,958,406,-30,0)]: p._clone(x0,y0,x1,y1,dx,dy)
    marks=[((707,202),(697,209),(689,220)),((714,204),(701,216),(690,233)),((718,211),(706,222),(697,239)),((718,220),(710,229),(704,241))]
    def claws(q,P,N):          # four lines of ochre on his left shoulder
        x=p.cx["left"]-P[:,2]/s; y=p.row(P[:,1]); k=np.zeros(len(P))
        for m in marks:
            t=np.linspace(0,1,24); X=np.interp(t,[0,0.5,1],[c[0] for c in m]); Y=np.interp(t,[0,0.5,1],[c[1] for c in m]); d,j=cKDTree(np.stack([X,Y],1)).query(np.stack([x,y],1)); w=1.5*np.sin(np.pi*np.clip(t[j]*0.9+0.08,0,1))**0.6; k=np.maximum(k,step(w+0.7,w-0.3,d))
        k=k*(P[:,0]>0.1)*step(0.0,0.3,N[:,0]); return q*(1-0.85*k[:,None])+np.array([0.66,0.50,0.33])*0.85*k[:,None]
    shin=lambda M: np.maximum(600-p.row(M["P"][:,1]),M["both"]-0.3)*0.01
    bare(p,[(48,310,76,350),(244,300,266,350),(96,622,114,650)],lambda M: np.minimum(0.10-M["both"],np.where(M["both"]<0.3,shin(M),1.0)),claws)
    # the tunic, frayed at the shoulders
    fray=lambda M: 0.0020*np.sin(M["R"][:,2]*260)+0.0015*np.sin(M["R"][:,1]*310)
    c0=shell(p,"tunic","torso",[lambda M,p:np.abs(R(M)[:,0])-(0.205-0.022*step(1.47,1.37,R(M)[:,1])+fray(M)),lambda M,p:row(M,p)-346,lambda M,p:M["hw"]-0.52],rounds=20,under=lambda M:0.010-0.004*step(1.44,1.50,R(M)[:,1]),shine=0.05,inset=2.5); clear(p,c0,0.0045,(150,262)); lip(p,c0,0.010); still(p,c0,0.55)
    # trousers to the calf
    for sd,r in((1,"legL"),(-1,"legR")):
        c=shell(p,"trouser"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:352-row(M,p),lambda M,p:row(M,p)-(609+3*np.sin(np.arctan2(M["P"][:,0]-0.12*sd,M["P"][:,2])*9)),lambda M,p:M["both"]-0.3],side=sd,rounds=16,rims=0,out=0.003,slot="legs",shine=0.05); lip(p,c,0.012)
    # the cloth round his hips, in one piece; its lower edge as it hangs, fringed
    n=72; q=np.linspace(-180,180,n+1); hem=np.interp(q,[h[0] for h in HEM],[h[1] for h in HEM]); rows=np.linspace(0,1,9); over=["tunic","trouserL","trouserR"]; P=np.zeros((9,n+1,3))
    for i,t in enumerate(rows):
        yy=350+(hem-350)*t; g=[ring(p,"x","skirt",[y,y+1],n,out=0.006,over=over,shape=lambda a,t_,t=t:0.0035*np.sin(a*7+1.3)*t+0.004*t,raw=True)[0] for y in np.unique(np.round(yy))]; u=np.unique(np.round(yy)); ix=np.searchsorted(u,np.round(yy)); P[i]=np.array([g[ix[j]][j] for j in range(n+1)]); P[i,:,1]=p.y(yy)
    P[...,[0,2]]=ndimage.gaussian_filter(P[...,[0,2]],(0.6,1.0,0),mode=("nearest","wrap","nearest")); c=grid(p,"cloth",roll(P,0.004,rows=1),"skirt",facing=None,closed=True,bones="skirt",shine=0.05)
    m=60; T=tree(p,["cloth"]); F_=np.zeros((2,m*2+1,3))          # the fringe
    for j in range(m*2+1):
        a=-180+360*j/(m*2); h=np.interp(a,[h[0] for h in HEM],[h[1] for h in HEM]); k=(a+180)/360*n; i0=int(min(k,n-1)); e=P[-1,i0]*(1-(k-i0))+P[-1,i0+1]*(k-i0); F_[0,j]=e+[0,0.004,0]; F_[1,j]=e-[0,(0.004 if j%2 else 0.016+0.010*rng.random()),0]
    c=grid(p,"fringe",F_,"skirt",facing=None,closed=True,bones="skirt",shine=0.05); c.paint=lambda P_,N_,uv: np.array([0.46,0.36,0.24])*(0.75+0.35*np.sin(uv[:,0]*700))[:,None]
    # its end, thrown over in front
    Y=np.linspace(357,503,14); X=np.linspace(-35,35,9); Z=np.array([[lay(p,x*s,p.y(y),0.0,["cloth","tunic","trouserL","trouserR"]) for x in X] for y in Y]); zr=np.maximum.accumulate(np.maximum(Z.max(1)-0.006,Z[0].max()*0.8)*np.linspace(1,0.97,14)); P=np.zeros((14,9,3)); XY=np.zeros((14,9,2))
    for i,y in enumerate(Y):
        for j,x in enumerate(X): P[i,j]=[x*s,p.y(y)-(0.004*(j%2) if i==13 else 0),zr[i]+0.007-(x*s)**2*2.4+0.004*math.sin(j*1.9+0.6)*i/13]; XY[i,j]=(160.5+x*0.97,min(y,499))
    c=flat(p,"flap",roll(P,0.004,rows=1),np.concatenate([XY,XY[-1:]],0) if len(roll(P,0.004,rows=1))==15 else XY,"front",facing=(0,0,1),bones="skirt",shine=0.05,weave=1.0)
    # the sash: wound three times, a knot at his right, an end
    over=["tunic","cloth","flap"]; T_=[324,325,330,336,342,348,354,360,363,364]; g=ring(p,"x","torso",T_,48,out=0.004,over=over,shape=lambda a,t:0.008*np.sin(np.pi*np.clip(t*0.96+0.02,0,1))**0.5+0.0022*np.sin(t*20+0.9*np.sin(a+0.5)),raw=True); grid(p,"sash",roll(g,0.012),"torso",facing=None,closed=True,bones="trunk",shine=0.06)
    x=(119-160.5)*s; z=lay(p,x,p.y(352),0.006,["sash"]); box(p,"knot","front",(110,342,130,366),(x,p.y(353),z),-28,(0.056,0.064,0.040),n=(6,14),bones="trunk",shine=0.05)
    band(p,"end",[("front",124,362),("front",122,400),("front",118,452)],15,["sash","cloth","flap"],out=0.010,cols=3,bones="skirt",shine=0.05,weave=1.0,slot="cloth")
    # the pouch at his right hip; two seed pods at his left
    box(p,"pouch","front",(72,352,97,405),((83-160.5)*s-0.004,p.y(380),0.030),-62,(0.105,0.150,0.060),tilt=-4,edge=0.16,top=0.62,bones=dict(pelvis=0.8,thigh_r=0.2),shine=0.10,weave=0.6)
    for k,(x_,y_,r_) in enumerate(((211,390,7.5),(222,383,5.5))):
        z=lay(p,(x_-160.5)*s,p.y(y_),0.012,["cloth","tunic"]); c=ball(p,"pod%d"%k,"front",(x_,y_),r_,z,squash=0.8,bones=dict(pelvis=0.6,thigh_l=0.4),shine=0.25,weave=0.0); c.P[:,1]=p.y(y_)+(c.P[:,1]-p.y(y_))*1.25
        band(p,"string%d"%k,[("front",212,350),("front",(212+x_)/2,366),("front",x_,y_-5)],2.4,["cloth","sash"],out=0.007,cols=1,bones="trunk",shine=0.1,weave=0.0)
    # the necklace: a cord, four teeth, a carved piece of horn
    band(p,"cord",[("front",137,165),("front",141,190),("front",147,210),("front",153,222),("front",160,227),("front",168,222),("front",174,210),("front",180,190),("front",184,165)],2.6,["tunic"],out=0.005,cols=2,bones="trunk",shine=0.15,weave=0.0); p.parts[-1].paint=lambda P_,N_,uv: np.tile([0.20,0.13,0.09],(len(P_),1))
    bone_=lambda dark: (lambda P_,N_,uv: np.array([0.74,0.65,0.50])*(0.72+0.34*np.clip(N_[:,1]*0.5+0.6,0,1)-dark*0.25*np.exp(-((uv[:,1]-0.08)/0.10)**2))[:,None])
    for k,(a,b,r0) in enumerate((((150,216),(138,223),3.0),((150,228),(143,246),3.4),((173,216),(185,223),3.0),((171,228),(179,245),3.4))):
        z=lay(p,(b[0]-160.5)*s,p.y(b[1]),0.010,["tunic"]); z0=lay(p,(a[0]-160.5)*s,p.y(a[1]),0.010,["tunic"]); c=rod(p,"tooth%d"%k,"front",a,b,r0,0.7,z0,z,bones={"spine_03":1.0},shine=0.4,weave=0.0,n=4,cols=6); c.paint=bone_(1.0)
    z=lay(p,0.0,p.y(250),0.012,["tunic"]); c=rod(p,"horn","front",(161,232),(161,259),3.4,4.6,lay(p,0,p.y(232),0.010,["tunic"]),z,bones={"spine_03":1.0},shine=0.35,weave=0.0,n=6,cols=8); c.paint=lambda P_,N_,uv: np.array([0.52,0.43,0.31])*(0.8+0.25*np.sin(uv[:,1]*40))[:,None]
    # beads at his wrists and ankles
    wood=[(0.36,0.23,0.13),(0.55,0.40,0.22),(0.70,0.60,0.42),(0.28,0.16,0.10),(0.62,0.33,0.16)]
    def round_(name,region,sd,rw,out,n,r,bn,seed):
        c=next(q for q in p.parts if q.name=="hands"); m=(p.arm[1 if sd>0 else -1]>0.6) if "arm" in region else (p.Q[:,0]*sd>0)&(p.arm[1]+p.arm[-1]<0.3); Y=p.y(rw); V=p.Q[m&(np.abs(p.Q[:,1]-Y)<0.012)]; c_=np.array([(V[:,0].max()+V[:,0].min())/2,Y,(V[:,2].max()+V[:,2].min())/2]); h=np.array([(V[:,0].max()-V[:,0].min())/2+out,0,(V[:,2].max()-V[:,2].min())/2+out]); a=np.linspace(0,2*np.pi,25); chain(p,name,[c_+np.array([math.sin(t)*h[0],0.004*math.sin(t*2+seed),math.cos(t)*h[2]]) for t in a],r,n,"extra",wood,seed,bones={bn:1.0})
    for k,(rw,o) in enumerate(((380,0.004),(387,0.004),(393,0.005))): round_("wristL%d"%k,"armL",1,rw,o,20,0.0042,"lowerarm_l",k+3)
    round_("wristR","armR",-1,389,0.004,20,0.0042,"lowerarm_r",9)
    for k,rw in enumerate((658,664)): round_("ankleR%d"%k,"leg",-1,rw,0.004,24,0.0042,"calf_r",k+11)
    round_("ankleL","leg",1,660,0.004,24,0.0042,"calf_l",14)
    # one plait behind his left ear, with beads in it
    line=beside(p,1,[(112,94,0.002),(116,106,0.004),(114,122,0.007),(110,138,0.010)]); q_=np.array(line[-1]); line=[tuple(v) for v in line]+[tuple(q_+[0.001,-0.020,0.003]),tuple(q_+[0.002,-0.044,0.008])]; dark=np.array([[0.020,0.016,0.014],[0.045,0.036,0.030],[0.075,0.060,0.050]]); braid(p,"plait",line,7,0.0052,0.0036,dark,W=rigid(p,46*7,Head=1.0),n=46,seed=5,tail=0.026,shine=0.3,weave=0.0)
    for c in p.parts:
        if c.name=="plait_tail": c.W=rigid(p,len(c.P),Head=1.0)
    for k,t in enumerate((0.62,0.70,0.79)):
        q=np.array(line[3])*(1-(t-0.6)/0.2)+np.array(line[4])*((t-0.6)/0.2) if t<0.8 else np.array(line[4]); P_=np.array([[q+np.array([math.sin(f)*math.sin(w),-math.cos(f)*0.9,math.sin(f)*math.cos(w)])*0.0072 for w in np.linspace(0,2*np.pi,9)] for f in np.linspace(0,np.pi,6)]); c=grid(p,"bead%d"%k,P_,None,"hair",facing=None,W=rigid(p,54,Head=1.0),shine=0.4,weave=0.0); c.F=c.F if _out(c,P_) else c.F[:,::-1]; col=[(0.66,0.50,0.28),(0.36,0.20,0.11),(0.72,0.62,0.42)][k]; c.paint=lambda P1,N1,uv,col=col: np.tile(col,(len(P1),1))
    p.ratio=0.7
    for c in p.parts: c.slot="cloth"
    return p
if __name__=="__main__":
    p=make(); bake(p); write(p,COSTUMES+"asare",slots=True)
    if "quick" in sys.argv: sys.exit()
    show(p,'/tmp/a.jpg',top=60,size=(300,400),scale=1.15/p.s,views=("front",40,90,180)); show(p,'/tmp/b.jpg',views=("front",40,90,140,180,-90,-40),size=(300,660),photo=False)
