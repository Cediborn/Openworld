"""Jagat Soneri, royal treasurer of Kesargarh, from the user's own sheet (production/qa/reference/act3/soneri.jpg): a
long coat of cream and gold brocade with a stand-up collar, a wide dark red sash with a folded paper in it, white
trousers, slippers with curled toes, and three gold rings to a hand.   python soneri.py [quick]"""
from paint import *
MARKS=dict(cx=(161,441.5,692.5,922.5),sole=715,eye=123,floor=60,big=SHEETS+'../act3/soneri.jpg',
clone=[(182,282,222,322,-52,0),(194,352,232,384,-66,18),(664,396,714,462,-32,64),(900,400,952,462,40,60),(196,286,232,318,-60,-2)],
torso=dict(yoke=196,sure=192,front=[(150,140,184),(160,138,186),(170,120,202),(180,104,218),(190,95,227),(200,91,230),(220,90,231),(240,91,232),(260,93,231),(280,94,230),(290,93,230),(300,90,231),(312,91,231),(320,90,232),(350,90,233),(362,90,232)],
 back=[(150,418,466),(160,411,472),(168,401,481),(180,384,498),(190,375,508),(200,371,512),(220,370,513),(240,370,514),(260,372,512),(280,372,511),(300,372,512),(312,372,512),(350,370,514),(362,369,515)]),
belly=dict(sure=400,left=[(178,674,742),(190,673,751),(200,668,756),(210,662,759),(220,656,762),(240,646,763),(260,638,762),(280,632,760),(300,628,753),(312,626,750),(320,624,751),(340,622,751),(350,624,751),(362,626,752)],
 right=[(178,874,938),(190,863,939),(200,857,941),(210,853,948),(220,851,955),(240,849,963),(260,851,971),(280,854,979),(300,858,984),(312,862,986),(320,861,990),(340,860,992),(350,860,990),(362,861,988)]),
collar=dict(sure=400,front=[(156,138,186),(162,137,187),(170,131,191),(180,131,191),(194,138,184)],back=[(150,418,465),(160,411,472),(169,407,476)],
 left=[(150,712,730),(160,695,733),(170,684,735),(180,673,742),(194,673,752)],right=[(150,885,900),(160,881,920),(170,877,932),(180,870,939),(194,862,939)]),
armR=dict(yoke=256,front=[(192,75,79),(200,73,80),(210,70,82),(220,66,85),(230,63,88),(240,60,90),(260,55,93),(280,50,94),(290,48,94),(300,45,90),(310,43,89),(320,42,86),(330,41,83),(340,40,81),(350,38,79),(360,37,76),(370,37,74),(380,37,73),(390,37,72),(399,37,71)],
 back=[(192,522,528),(200,523,531),(210,522,535),(220,520,539),(240,515,545),(260,513,549),(280,512,554),(300,514,558),(310,516,560),(320,519,561),(340,524,563),(360,528,564),(380,531,565),(399,533,565)],
 right=[(192,863,914),(200,857,917),(210,853,920),(220,851,922),(240,850,924),(260,851,922),(280,855,920),(300,860,916),(310,863,915),(320,866,918),(330,870,921),(340,873,923),(350,876,925),(360,880,928),(370,883,931),(380,886,935),(390,890,938),(399,894,939)]),
armL=dict(yoke=256,front=[(192,243,247),(200,241,250),(210,239,253),(220,237,256),(240,233,262),(260,231,268),(280,230,272),(300,232,277),(310,233,278),(320,237,279),(340,241,282),(360,246,284),(380,249,284),(399,250,285)],
 back=[(192,354,360),(200,351,360),(210,349,361),(220,346,363),(240,340,368),(260,335,371),(280,331,372),(300,327,371),(310,325,369),(320,324,366),(340,321,361),(360,320,358),(380,320,356),(399,319,354)],
 left=[(192,708,752),(200,703,756),(210,698,758),(220,695,760),(240,692,760),(260,693,759),(280,695,757),(300,697,752),(310,697,750),(320,695,747),(330,692,745),(340,689,742),(350,687,738),(360,683,735),(370,680,730),(380,677,726),(390,675,721),(399,674,717)]),
skirt=dict(sure=436,front=[(340,90,232),(356,90,232),(380,86,235),(400,82,239),(420,81,241),(440,79,243),(460,77,245),(480,75,247),(500,73,249),(520,71,250),(540,69,252),(574,70,252)],
 back=[(340,370,514),(352,370,514),(370,366,518),(400,363,522),(420,361,524),(450,359,527),(480,357,529),(520,354,532),(550,351,535),(574,351,535)],
 left=[(340,624,751),(356,626,752),(370,625,757),(400,623,761),(440,621,763),(480,619,765),(520,617,769),(550,615,771),(574,615,770)],
 right=[(340,860,990),(356,860,988),(370,855,989),(400,851,990),(440,850,992),(480,848,994),(520,846,996),(550,844,998),(574,844,997)],
 hem_front=[(68,553),(72,556),(85,561),(100,566),(130,572),(160,576),(175,576),(200,571),(235,564),(249,556),(253,553)],hem_back=[(351,556),(380,565),(443,569),(505,565),(534,556)],
 hem_left=[(615,561),(640,568),(680,571),(712,570),(726,570),(745,567),(765,560),(771,551)],hem_right=[(844,553),(860,564),(887,568),(939,571),(990,564),(998,554)]),
legR=dict(ankle=668,sure=560,front=[(400,92,158),(540,93,146),(572,93,142),(600,94,139),(620,95,138),(640,97,136),(650,97,134),(660,97,136),(670,99,133),(678,101,129),(690,93,131),(700,82,129),(710,80,118),(715,83,114)],
 back=[(400,448,512),(540,460,512),(575,463,512),(600,465,511),(620,466,509),(640,465,509),(655,464,509),(670,466,508),(680,466,508),(690,472,517),(700,473,521),(710,473,516)],
 right=[(400,858,940),(540,866,926),(575,869,919),(590,867,915),(610,867,910),(630,868,908),(650,869,909),(660,870,910),(670,870,912),(680,870,914),(686,869,923),(690,867,925),(695,866,937),(700,866,952),(705,865,962),(710,865,964),(714,871,960)]),
legL=dict(ankle=668,sure=560,front=[(400,164,230),(540,176,229),(572,180,228),(600,183,227),(620,184,226),(640,188,225),(650,186,224),(660,186,224),(670,189,222),(678,193,221),(690,190,228),(700,191,237),(710,201,240),(715,206,236)],
 back=[(400,370,434),(540,372,422),(575,373,420),(600,373,417),(620,374,417),(640,374,418),(655,373,419),(670,376,417),(680,375,416),(690,370,412),(700,366,411),(710,369,411)],
 left=[(400,668,750),(540,683,742),(575,690,740),(590,694,742),(610,699,742),(630,701,741),(650,700,740),(660,699,739),(670,697,739),(680,695,739),(686,686,740),(690,684,742),(695,672,743),(700,657,743),(705,647,744),(710,645,744),(714,649,738)]))
GOLD=(0.78,0.58,0.26)
def finger_ring(p,name,bone,nxt,t,r,wide,stone=None):
    """a gold band round a finger, between two of its joints; perhaps with a stone on the back of it"""
    a,b=p.J[bone],p.J[nxt]; c=a+(b-a)*t; d=(b-a)/np.linalg.norm(b-a); out=np.array([math.copysign(1.0,c[0]),0.0,0.15]); u=out-d*(out@d); u/=np.linalg.norm(u); v=np.cross(d,u); n,m=14,6; P=np.zeros((m+1,n+1,3))
    for i in range(m+1):
        f=2*math.pi*i/m
        for j in range(n+1):
            g=2*math.pi*j/n; R=r+0.0011*math.cos(f)+(0.0016*max(0,math.cos(g))**6); P[i,j]=c+(u*math.cos(g)+v*math.sin(g))*R+d*wide*0.5*math.sin(f)*(1+0.7*max(0,math.cos(g))**4)
    W=rigid(p,(m+1)*(n+1),**{bone:1.0}); q=grid(p,name,P,None,"arms",W=W,facing=None,shine=0.9,metal=1.0,weave=0.0); q=q or p.parts[-1]; q.paint=lambda P_,N,uv: np.tile(np.array(GOLD),(len(P_),1)); q.room=1.5
    if stone:
        s=np.zeros((5,9,3))
        for i in range(5):
            for j in range(9): f=math.pi/2*i/4; g=2*math.pi*j/8; s[i,j]=c+u*(r+0.0014+0.0026*math.sin(f))+(d*math.cos(g)+v*math.sin(g))*0.0036*math.cos(f)
        q=grid(p,name+"_stone",s,None,"arms",W=rigid(p,45,**{bone:1.0}),facing=tuple(u),shine=1.0,weave=0.0); q=q or p.parts[-1]; q.paint=lambda P_,N,uv: np.tile(np.array(stone),(len(P_),1)); q.room=1.5
def paper(p,name,corners,view,over,out,n=(8,7)):
    """a folded paper, told by its four corners in the photograph (from its upper left, round)"""
    a,b,c,d=[np.array(q,float) for q in corners]; r,k=n; P=np.zeros((r,k,3)); XY=np.zeros((r,k,2))
    for i in range(r):
        for j in range(k): u,v=j/(k-1),i/(r-1); q=(a*(1-u)+b*u)*(1-v)+(d*(1-u)+c*u)*v; XY[i,j]=q; x=(q[0]-p.cx[view])*p.s; P[i,j]=[x,p.y(q[1]),lay(p,x,p.y(q[1]),out,over)]
    P[:,:,2]=ndimage.gaussian_filter(P[:,:,2],(2.0,2.0),mode="nearest"); m=np.pad(XY,((1,1),(1,1),(0,0)),mode="edge"); edge=np.pad(P,((1,1),(1,1),(0,0)),mode="edge"); edge[[0,-1],:,2]-=0.006; edge[:,[0,-1],2]-=0.006
    flat(p,name,edge,m,view,facing=(0,0,1),shine=0.10,bones="trunk",weave=0.0)
def hook(p,f,name,s_,line,end,colour,**k):
    """the curled toe of a slipper: line [(column in the left view, row, half its thickness)], end: the column where the last f ends"""
    from tailor import _outward
    s=p.s; tip=f.P[np.argmax(f.P[:,2])]; x0,z0=tip[0],f.P[:,2].max(); L_=np.array(line,float); n=17
    u=np.linspace(0,len(L_)-1,n); D=np.stack([np.interp(u,np.arange(len(L_)),L_[:,k_]) for k_ in range(3)],1); D=ndimage.gaussian_filter1d(D,0.9,axis=0,mode="nearest"); C=np.stack([z0+(end-D[:,0])*s,p.y(D[:,1])],1); T=np.gradient(C,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True); Q=np.zeros((n,9,3))
    for i in range(n):
        w=D[i,2]*s
        for j in range(9): b_=2*math.pi*j/8; Q[i,j]=[x0+math.sin(b_)*w*1.15,C[i,1]+math.cos(b_)*w*T[i,0],C[i,0]-math.cos(b_)*w*T[i,1]]
    W=np.zeros((n*9,len(p.b.names))); W[:,p.b.i["ball"+s_]]=1; q=grid(p,name,Q,None,k.pop("slot","feet"),W=W,facing=None,weave=0.0,**k); q.F=q.F if _outward(q.P,q.F,Q) else q.F[:,::-1]; q.paint=lambda P_,N,uv: np.array(colour)*(0.70+0.35*np.clip(N[:,1]*0.5+0.5,0,1))[:,None]; return q
def make():
    p=Person("soneri","male",MARKS); R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); s=p.s
    hands(p,396,[(46,404,66,418),(256,402,274,416),(672,406,690,424),(908,412,934,426)],shine=0.35,weave=0.0,slot="arms")
    hands(p,lambda M: np.maximum(655-p.row(M["P"][:,1]),p.row(M["P"][:,1])-702)*0.01,[(46,404,66,418),(256,402,274,416),(672,406,690,424),(908,412,934,426)],name="ankles",shine=0.35,weave=0.0,slot="feet")
    # the coat: buttoned all the way, sleeves and body of one piece
    c0=jacket(p,"coat",[lambda M,p:np.where(M["both"]>0.6,row(M,p)-392,row(M,p)-352),lambda M,p:M["hw"]-0.80],rounds=22,out=0.010,fade=(100,110),shine=0.30,inset=2.5)
    over_neck(p,c0,depth=0.007,throat=-20)
    # he is broader than the body under his clothes: the sleeves hang further out, down to the elbow
    arm=lambda e: c0.W[:,[i for i,n in enumerate(p.b.names) if n.endswith(e) and any(k in n for k in("upperarm","lowerarm","hand"))]].sum(1); aw=arm("_l")-arm("_r"); r_=p.row(c0.P[:,1]); Q=c0.P.copy(); Q[:,0]+=0.026*np.sign(aw)*step(0.0,0.55,np.abs(aw))*step(384,290,r_)
    # and they are full from the shoulder on: round over the joint, and nowhere thinner than a sleeve is wide
    for sd,s_ in((1,"_l"),(-1,"_r")):
        a_,b_=p.J["upperarm"+s_]+np.array([-0.010*sd,-0.012,0]),p.J["lowerarm"+s_]+np.array([0.020*sd,0,0]); d_=b_-a_; T_=(Q-a_)@d_/(d_@d_); t_=np.clip(T_,0.0,1.0); e_=Q-a_-t_[:,None]*d_; l_=np.linalg.norm(e_,axis=1); want=np.interp(t_,[0,0.3,1.0],[0.056,0.062,0.056]); on=step(0.01,0.12,aw*sd)*(T_<1.02); Q=Q+e_*((np.maximum(want/np.maximum(l_,0.02),1.0)-1)*on)[:,None]
    ease=step(0.01,0.10,np.abs(aw))*step(0.999,0.90,np.abs(aw)); S=smooth(Q,c0.F,c0.key,10,rims=0); c0.P=Q+(S-Q)*ease[:,None]
    arm_=lambda sd: Cloth("a",c0.P,c0.F[((p.arm[1] if sd>0 else p.arm[-1])[p.near.query(c0.P)[1]][c0.F]>0.7).all(1)])
    for sd,r in((1,"armL"),(-1,"armR")):
        a=arm_(sd); g=ring(p,"cuff"+r[-1],r,[374,376,383,390,396,399],20,out=0.0,about=(middle(a,0),middle(a,2)),shape=lambda a_,t:np.full(len(a_),0.0035),raw=True); grid(p,"cuff"+r[-1],roll(g,0.012),r,"arms",closed=True,shine=0.40).side=sd
    neckband(p,"collar",(178,150),(197,174),cols=40,arc=(4,356),off=(0.007,0.013),most=0.040,n=6,thick=0.005,shine=0.40,weave=1.0,bones={"neck_01":0.35,"spine_03":0.65})
    # trousers, gathered at the ankle, a strip of ankle, the slippers
    for sd,r in((1,"legL"),(-1,"legR")):
        s_="_l" if sd>0 else "_r"
        shell(p,"leg"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:345-row(M,p),lambda M,p:row(M,p)-677,lambda M,p:M["both"]-0.3],side=sd,rounds=16,rims=0,out=0.004,slot="legs",shine=0.08)
        c=next(q for q in p.parts if q.name=="leg"+r[-1]); lip(p,c,0.008)
        boot(p,"foot"+r[-1],r,sd,top=0.066,slot="feet",weave=0.0,shine=0.35,wide=1.05); f=p.parts[-1]
        # the toe goes on, up and over, like a hook
        hook(p,f,"toe"+r[-1],s_,[(664,710,6.2),(655,709.5,5.2),(647,707,4.2),(641,702.5,3.2),(638.2,697.5,2.5),(639.6,693.6,2.0),(643.6,692.6,1.7),(647.0,694.6,1.5),(647.6,697.6,1.3)],646,(0.47,0.30,0.115),shine=0.35)
    # the coat's skirts
    rows=[340,352,368,386,408,432,458,484,510,534,556,573]; pl=lambda a,t:0.006*step(0.15,1.0,t)*(np.sin(a*7+0.6+t)+0.5*np.sin(a*13+2))-0.004*step(0.08,0,t); Y=p.y(rows); g=ring(p,"skirts","skirt",rows,56,out=0.004,shape=pl,power=2.25,raw=True)
    a=np.linspace(-math.pi,math.pi,57); low=np.interp(np.abs(a),[0,0.6,1.3,1.75,2.3,math.pi],[576,571,566,564,566,569]); g[-1,:,1]=p.y(low); g[-2,:,1]=p.y(low-17); grid(p,"skirts",roll(g,0.007,rows=2),"skirt",facing=None,closed=True,bones="skirt",shine=0.28)
    # the sash, wound three times round, and the paper in it
    rs=np.array([311,314,320,327,334,341,348,355,359],float); Y=p.y(rs); wind=lambda a,t:0.012*np.sin(math.pi*np.clip(t*0.96+0.02,0,1))**0.45+0.0022*np.sin(t*15+0.7*np.sin(a))+0.0012*np.sin(t*31+a*1.0)
    g=ring(p,"sash","torso",rs,48,out=0.003,over=["coat","skirts"],halves=(p.half("torso",Y)[0],p.half("belly",Y)[1]),shape=wind,raw=True); g=drape(p,g,(318,361),(311,351)); grid(p,"sash",roll(g,0.010),"sash",closed=True,bones="trunk",shine=0.10,views=("front","back"))
    paper(p,"paper",[(187,296),(213,286),(218,322),(191,326)],"front",["coat"],0.007); paper(p,"paper2",[(197,354),(225,350),(230,372),(208,381)],"front",["skirts","sash"],0.005)
    for y in(200,221,243,266,289): z=lay(p,(163-161)*s,p.y(y),0.001,["coat"]); ball(p,"button%d"%y,"front",(163.5,y+0.5),3.9,z,squash=0.62,shine=0.75,metal=0.8,weave=0.0,bones="trunk")
    for sd,s_ in((1,"_l"),(-1,"_r")):
        finger_ring(p,"ringA"+s_,"index_01"+s_,"index_02"+s_,0.55,0.0098,0.0052); finger_ring(p,"ringB"+s_,"ring_01"+s_,"ring_02"+s_,0.52,0.0092,0.0050,stone=(0.34,0.03,0.04)); finger_ring(p,"ringC"+s_,"middle_01"+s_,"middle_02"+s_,0.52,0.0098,0.0044)
    return p
MARKS["sash"]=dict(sure=400,front=[(312,91,231),(330,90,232),(350,90,233),(362,91,232)],back=[(308,372,512),(320,371,512),(340,370,513),(352,370,513)],left=[(308,625,751),(330,622,751),(350,624,750),(362,626,750)],right=[(308,861,989),(330,860,991),(350,860,990),(362,862,988)])
if __name__=="__main__":
    p=make(); bake(p,2048); write(p,COSTUMES+"soneri")
    if "quick" in sys.argv: sys.exit()
    show(p,'/tmp/a.jpg',size=(330,720)); show(p,'/tmp/d.jpg',top=140,size=(420,460),scale=2.2/p.s,views=("front",40,90,150,180),photo=False); show(p,'/tmp/c.jpg',top=560,size=(420,420),scale=2.4/p.s,views=("front",40,90,150,180),photo=False)
