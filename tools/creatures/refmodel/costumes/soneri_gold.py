"""Jagat Soneri in the gold he has turned to, from the user's own sheet (production/qa/reference/act3/soneri_gold.jpg):
a breastplate over mail, great shoulder plates, gauntlets, tassets over a dark red skirt, greaves, curled sabatons and a
crowned helmet over his turban; orange light in the cracks of it.   python soneri_gold.py [quick]"""
from soneri import *
from armour_paint import rings
from scipy.interpolate import CubicSpline
BIG=SHEETS+'../act3/soneri_gold.jpg'
CX=(165,456,696.5,923); MIR=CX[2]+CX[3]
def other(t): return [(y,round(MIR-b,1),round(MIR-a,1)) for y,a,b in t]                  # the left view, seen from the right
def flip(t,c): return [(y,round(2*c-b,1),round(2*c-a,1)) for y,a,b in t]
ARM_F=[(236,56,92),(255,53,94),(270,52,94),(290,51,94),(303,47,93),(318,42,90),(330,37.5,86),(345,36.6,81),(360,36.6,79.5),(390,36.6,73.5),(403,36,72),(416,36,72),(428,34,75)]
ARM_L=[(236,700,767),(255,703,766),(270,705,765),(290,706,764.5),(303,705,768),(312,704.5,770),(330,703,767),(348,697,751),(369,691,742),(390,685,726),(405,680.5,719.5),(420,673,716),(440,668,714)]
LEG_F=[(480,94,163),(512,95,159),(530,93,155),(543,93,148),(560,93,147),(572,93,146),(596,92,147),(620,95,140),(644,98,134),(660,97,134),(680,93,137),(692,90,135),(704,81,134),(716,77,125)]
LEG_L=[(480,668,748),(512,669,746),(543,674,745),(560,680,749),(575,687,752),(607,695,754),(628,697,752),(649,698,748),(670,702,748),(685,694,750),(692,686,752),(700,664,752),(708,648,753),(714,651,753),(721,668,753)]
TOR_F=[(180,108,222),(190,99,231),(200,95,235),(240,95,235),(285,95,235),(315,96,234),(333,97,233),(345,95,235)]
TOR_L=[(180,690,744),(190,678,752),(210,668,760),(230,658,766),(250,647,769),(270,640,770),(290,634,770),(310,632,768),(330,634,766),(345,634,766)]
SK_F=[(345,95,235),(356,91,239),(368,91,239),(380,88,243),(404,84,247),(428,79,251),(452,76,255),(468,77,254),(476,80,251),(498,77,254)]
SK_L=[(345,634,766),(356,636,766),(368,637,768),(404,637,775),(428,636,777),(452,635,778),(468,638,777),(476,639,773),(498,638,775)]
back=lambda t: [(y,a+CX[1]-CX[0],b+CX[1]-CX[0]) for y,a,b in t]
MARKS=dict(cx=CX,sole=722,eye=135,floor=60,big=BIG,
# the hand and the forearm hang before the tassets: painted over with the lames beside them
clone=[(722,344,757,398,0,42),(690,344,724,398,33,42),(664,350,692,398,60,42),(690,396,722,474,33,0),(660,396,692,474,64,0),
       (862,344,897,398,0,42),(895,344,929,398,-33,42),(927,350,955,398,-60,42),(897,396,929,474,-33,0),(927,396,959,474,-64,0)],
all=dict(sure=900,front=[(0,0,330),(756,0,330)],back=[(0,312,600),(756,312,600)],left=[(0,622,800),(756,622,800)],right=[(0,828,1005),(756,828,1005)]),
fore=dict(sure=900,front=[(0,0,330),(756,0,330)],back=[(0,312,600),(756,312,600)]),
torso=dict(yoke=190,sure=900,front=TOR_F,back=back(TOR_F),left=TOR_L,right=other(TOR_L)),
plate=dict(yoke=190,sure=900,front=TOR_F,back=back(TOR_F)),
skirt=dict(sure=900,front=SK_F,back=back(SK_F),left=SK_L,right=other(SK_L)),
armR=dict(yoke=250,sure=900,front=ARM_F,back=[(y,2*CX[1]-(b+CX[1]-CX[0]),2*CX[1]-(a+CX[1]-CX[0])) for y,a,b in ARM_F],right=other(ARM_L)),
armL=dict(yoke=250,sure=900,front=flip(ARM_F,CX[0]),back=back(ARM_F),left=ARM_L),
legR=dict(ankle=678,sure=900,front=LEG_F,back=[(y,2*CX[1]-(b+CX[1]-CX[0]),2*CX[1]-(a+CX[1]-CX[0])) for y,a,b in LEG_F],right=other(LEG_L)),
legL=dict(ankle=678,sure=900,front=flip(LEG_F,CX[0]),back=back(LEG_F),left=LEG_L))
MARKS["armL"]["back"]=back(ARM_F); MARKS["armR"]["back"]=flip(back(ARM_F),CX[1]); MARKS["legL"]["back"]=back(LEG_F); MARKS["legR"]["back"]=flip(back(LEG_F),CX[1])
def parts_of(q): r,g,b=np.maximum(q[:,0],0.02),q[:,1],q[:,2]; return r,(r-g)/r,(r-b)/r
def au(q,P=None):
    """how golden a place of the photograph is"""
    r,a,b=parts_of(q); return step(0.44,0.33,a)*step(0.26,0.40,b)*step(0.10,0.22,r)
def hot(q):
    """the light in the cracks: orange, and nearly yellow where it is hottest"""
    r,a,b=parts_of(q); return np.maximum(step(0.34,0.45,a)*step(0.52,0.70,r)*step(0.44,0.58,b),step(0.86,0.95,r)*step(0.50,0.62,b))
FIRE={}          # what one_gold found in the photograph, for the two after it
def shine(q,P): h=FIRE["h"]; return (0.22+0.52*au(q))*(1-h)+h
def metal(q,P): return 0.66*au(q)*(1-FIRE["h"])
def one_gold(q,P,N,all_=0.0):
    """the photograph's lamps left some plates pale and some brown: one metal, its own light and dark a little nearer each other"""
    h=FIRE["h"]=hot(q); l=np.maximum(q@np.array([0.30,0.55,0.15]),0.01); g=np.array([1.24,0.98,0.52]); g=g/(g@np.array([0.30,0.55,0.15])); m=np.maximum.reduce([0.62*au(q),0.9*step(0.45,0.62,q[:,0])*step(0.40,0.30,(q[:,0]-q[:,1])/np.maximum(q[:,0],0.02)),all_*step(0.05,0.12,l)])*(1-h); k=np.where(l>0.40,0.40+(l-0.40)*0.55,l); return q*(1-m)[:,None]+(k[:,None]*g)*m[:,None]
METAL=dict(shine=shine,metal=metal,weave=0.0,tone=one_gold,sharp=7)
def edge(G,d,wrap=False):
    """a plate has a thickness: every rim turned in. G (rows, cols, 3)"""
    c=G.mean((0,1)); gu=np.gradient(G,axis=0); gv=np.gradient(G,axis=1); n=np.cross(gu,gv); n/=np.maximum(np.linalg.norm(n,axis=2,keepdims=True),1e-9); n=-n if (n*(G-c)).sum()<0 else n; I=G-n*d
    if wrap: return np.concatenate([I[:1],G,I[-1:]])
    e=np.pad(G,((1,1),(1,1),(0,0)),mode="edge"); i=np.pad(I,((1,1),(1,1),(0,0)),mode="edge"); e[[0,-1]]=i[[0,-1]]; e[:,[0,-1]]=i[:,[0,-1]]; return e
def patch(ctl,nt,nv):
    """a smooth sheet through controls (along t, across v, 3)"""
    C=np.array(ctl,float); t=np.linspace(-1,1,C.shape[0]); v=np.linspace(0,1,C.shape[1]); A=CubicSpline(t,C,axis=0)(np.linspace(-1,1,nt)); return CubicSpline(v,A,axis=1,bc_type="natural")(np.linspace(0,1,nv))
def gold():
    p=Person("soneri_gold","male",MARKS); s=p.s; R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); X=lambda px: px*s
    bust(p,"soneri"); zc=lambda px: (CX[2]-px)*s
    # breast and back
    armhole=lambda x: (lambda M,p:np.abs(R(M)[:,0])-(x+0.040*step(1.46,1.36,R(M)[:,1])))
    c=shell(p,"cuirass","torso",[armhole(0.158),lambda M,p:row(M,p)-345,lambda M,p:M["hw"]-0.62],rounds=40,out=0.014,inset=2.0,**METAL); c.region="plate"
    a_=np.arctan2(c.P[:,0],c.P[:,2]); f=step(0.02,0.06,c.P[:,2])*step(1.40,1.30,c.P[:,1]); c.P[:,2]+=0.010*np.exp(-np.abs(c.P[:,0])/0.035)*f; lip(p,c,0.012)
    neckband(p,"collar",(181,166),(204,190),cols=44,arc=(12,348),off=(0.012,0.016),most=0.036,n=6,thick=0.005,region="all",bones={"neck_01":0.25,"spine_03":0.75},**METAL)
    q=p.parts[-1]; q.XY=np.stack([CX[1]+25*np.cos(q.uv[:,0]*math.pi*3),168.5+q.uv[:,1]*11.5],1)
    # belt and the plate of the waist
    g=ring(p,"belt","torso",[333,335,338,341,344],44,over=["cuirass"],shape=lambda a,t:np.full(len(a),0.004),raw=True); g=drape(p,g,(345,356),(332,344)); grid(p,"belt",edge(g,0.014,True),"fore",closed=True,plain=True,bones="trunk",shine=0.35,weave=0.0)
    mid=lambda Y: np.full(len(np.atleast_1d(Y)),zc(706)); hs=lambda rows,k=1.0: tuple(h*k for h in p.half("skirt",p.y(rows)))
    # the red skirt, open in front
    rows=[364,376,396,420,444,468,484,499]; pl=lambda a,t:0.006*step(0.2,1.0,t)*(np.sin(a*9+0.6)+0.5*np.sin(a*15+2)); g=ring(p,"skirt","skirt",rows,52,arc=(9,351),out=0.0,halves=hs(rows,0.955),about=(None,mid),shape=pl,power=2.2,raw=True); g[:,[0,-1],0]*=np.linspace(1.0,1.25,len(rows))[:,None]
    grid(p,"skirt",roll(g,0.007,rows=2),"skirt",facing=None,bones="skirt",shine=0.10,metal=lambda q,P:0.5*au(q)*(p.row(P[:,1])>478))
    g=ring(p,"fauld","torso",[343,346,350,356,362],48,over=["cuirass","belt"],shape=lambda a,t:0.004+0.012*t,raw=True); g=drape(p,g,(355,374),(343,359)); c=grid(p,"fauld",edge(g,0.010,True),"fore",closed=True,plain=True,bones="trunk",**METAL)
    # tassets: five lames to a side, five behind
    L_=[(356,380),(377,402),(399,424),(420,445),(440,468)]
    for i,(r0,r1) in enumerate(L_):
        rows=np.array([r0,r0+6,(r0+r1)/2,r1-4,r1]); h=hs(rows,1.0); t0=np.interp(i,[0,4],[17,29])
        for sd in(1,-1):
            arc=(t0,143) if sd>0 else (-143,-t0); g=ring(p,"t","skirt",rows,22,arc=arc,halves=h,about=(None,mid),out=0.002+0.0012*i,power=2.2,shape=lambda a,t:np.full(len(a),0.010*t),raw=True)
            if i==4: w=np.abs(np.linspace(-1,1,23)); g[-1,:,1]+=X(9)*w**2.2; g[-2,:,1]+=X(5)*w**2.2
            q=grid(p,"tasset%d%s"%(i,"LR"[sd<0]),edge(g,0.005),"all",facing=None,plain=True,bones="skirt",**METAL); q.side=sd
        g=ring(p,"t","skirt",rows,14,arc=(149,211),halves=h,about=(None,mid),out=0.003+0.0012*i,power=2.2,shape=lambda a,t:np.full(len(a),0.012*t),raw=True); w=np.abs(np.linspace(-1,1,15)); g[...,1]+=X(9)*(w[None]-0.75)*np.linspace(0.35,1,5)[:,None]
        grid(p,"culet%d"%i,edge(g,0.005),"back_",facing=(0,0,-1),bones="skirt",**METAL); q=p.parts[-1]; q.region="all"; q.plain=True; q.views=("back",)
    # the plate that hangs in the middle
    r=np.array([368,374,382,392,404,416,428,440,450,460,470.5]); w=np.array([17,21,24,27,28.5,28.5,28.5,28.5,27.5,16,1.0]); u=np.linspace(-1,1,11); G=np.zeros((len(r),11,3)); XY=np.zeros((len(r),11,2)); over=["skirt","fauld"]+["tasset%d%s"%(i,k) for i in range(5) for k in "LR"]
    for i in range(len(r)):
        for j in range(11):
            y=r[i]+(4*(1-abs(u[j])) if 0<i<8 else 0); x=165+u[j]*w[i]; XY[i,j]=(x,y); G[i,j]=[X(x-165),p.y(y),0]
    zf=np.array([hs([y])[1][0]+zc(706) for y in r]); G[...,2]=zf[:,None]+0.018-0.020*(np.abs(u)*w[:,None]/28)**2; flat(p,"lappet",edge(G,0.005),np.pad(XY,((1,1),(1,1),(0,0)),mode="edge"),"front",facing=(0,0,1),bones="skirt",**METAL)
    # mail, gauntlets, the plates of the arms
    def mail(P,N,uv): r_=rings(uv[:,0]/1.13,uv[:,1]/1.13,0.0125); return np.array([0.40,0.33,0.22])[None]*(0.25+0.80*r_)[:,None]
    def leather(P,N,uv): return np.array([[0.145,0.105,0.082]])*(0.8+0.4*np.clip(N[:,1]*0.5+0.5,0,1))[:,None]
    for sd,r_ in((1,"armL"),(-1,"armR")):
        k="LR"[sd<0]; s_="_l" if sd>0 else "_r"
        c=shell(p,"mail"+k,r_,[lambda M,p,sd=sd:0.130-R(M)[:,0]*sd,lambda M,p:1.35-R(M)[:,1],lambda M,p:row(M,p)-388],side=sd,rounds=14,under=lambda M,sd=sd:-0.002+0.008*step(0.18,0.23,R(M)[:,0]*sd),fade=(150,160),wide=0.86,deep=0.86,shine=0.45,metal=0.6,weave=0.0,room=0.6); c.paint=mail; tuck(p,c,"cuirass",0.007,c.armness<0.75)
        shell(p,"glove"+k,r_,[lambda M,p:0.6-M["both"],lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:384-row(M,p)],side=sd,rounds=4,out=0.005,fade=(470,480),**dict(METAL,sharp=0))
        ab=(middle(c,0),middle(c,2)); ua={"upperarm"+s_:1.0}; la={"lowerarm"+s_:1.0}; el={"lowerarm"+s_:0.5,"upperarm"+s_:0.5}
        def plate(nm,rows,bones,grow=0.0,flare=0.004,k_=24):
            g=ring(p,nm,r_,rows,k_,out=0.0,power=2.2,about=ab,halves=p.half(r_,p.low(r_,p.y(rows))),shape=lambda a,t:np.full(len(a),flare*t+grow),raw=True); q=grid(p,nm+k,edge(g,0.006,True),r_,closed=True,bones=bones,**METAL); q.side=sd; return q
        plate("vambrace",[332,336,344,356,370,386,398,404],la,0.002,0.0)
        plate("cuff",[396,400,407,415,420],{"hand"+s_:0.7,"lowerarm"+s_:0.3},0.001,0.005)
        plate("couter",[296,301,309,318,327,335],el,0.004,0.002)
        # the cop: a point at the elbow's outer back
        q=p.parts[-1]; a=np.arctan2((q.P[:,0]-ab[0](q.P[:,1]))*sd,q.P[:,2]-ab[1](q.P[:,1])); t=(p.row(q.P[:,1])-315.5)/19.5; b=np.exp(-((np.abs(a)-2.2)/0.9)**2)*np.clip(1-t*t,0,1); q.P[:,0]+=sd*0.012*b; q.P[:,2]-=0.022*b
        for i in range(5):              # lames round the outside of the arm
            r0=236+11.0*i; rows=np.array([r0,r0+4,r0+9,r0+14]); cx_=lambda Y,sd=sd: sd*(0.235+0.10*(p.y(236)-np.asarray(Y))); cz_=lambda Y: np.full(len(np.atleast_1d(Y)),-0.078)
            g=ring(p,"l",r_,rows,20,arc=(90*sd-112,90*sd+112),halves=(np.full(4,0.078),np.full(4,0.094)),about=(cx_,cz_),out=0.0,shape=lambda a,t:np.full(len(a),0.008*t),raw=True); q=grid(p,"lame%d%s"%(i,k),edge(g,0.005),"all",facing=None,plain=True,bones=ua,**METAL); q.side=sd
        # the great shoulder plate: from its front corner over the shoulder to the corner behind; inner rim, crown, outer rim
        z0=-0.074; C=[[(56,250,.128),(61,254,.134),(66,256,.134),(72,255,.128)],
                      [(39,227,.146),(52,232,.160),(74,239,.158),(93,246,.128)],
                      [(48,193,.104),(64,197,.126),(88,210,.124),(107,234,.082)],
                      [(60,171,.000),(74,183,.000),(97,202,.000),(112,228,.000)]]; C=C+[[(x,y,-z) for x,y,z in e] for e in C[2::-1]]
        G=patch(C,31,13); P=np.stack([X(G[...,0])*sd,p.y(G[...,1]),z0+G[...,2]],2); rim=np.exp(-np.linspace(0,1,13)/0.07); up=np.exp(-(np.linspace(-1,1,31)/0.45)**2); P[...,1]+=0.016*rim[None]*up[:,None]
        q=grid(p,"pauldron"+k,edge(P,0.007),"all",facing=None,plain=True,bones={"clavicle"+s_:0.45,"upperarm"+s_:0.35,"spine_03":0.20},**METAL); q.side=sd
    # legs: dark breeches, plate before and round
    for sd,r_ in((1,"legL"),(-1,"legR")):
        k="LR"[sd<0]; s_="_l" if sd>0 else "_r"; j=p.J["calf"+s_]
        c=shell(p,"breeches"+k,r_,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:345-row(M,p),lambda M,p:row(M,p)-577,lambda M,p:M["both"]-0.3],side=sd,rounds=16,rims=0,out=-0.004,shine=0.08,room=0.35); c.paint=lambda P,N,uv: np.array([[0.165,0.110,0.080]])*(0.85+0.10*np.sin(P[:,1]*150+P[:,0]*40)+0.12*np.clip(N[:,1]*0.5+0.5,0,1))[:,None]
        g=shell(p,"shin"+k,r_,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:560-row(M,p),lambda M,p:row(M,p)-700,lambda M,p:M["both"]-0.3],side=sd,rounds=16,out=-0.004,**METAL); ab=(middle(g,0),middle(g,2)); th={"thigh"+s_:1.0}; ca={"calf"+s_:1.0}; p.parts.remove(g); ab2=(middle(c,0),middle(c,2)); m_=lambda i: (lambda Y,i=i: np.where(np.asarray(Y)>p.y(585),ab2[i](Y),ab[i](Y)))
        def leg(nm,top,low,arc,bones,grow,flare=0.0,n=6,cols=24,bulge=0.0):
            """a plate round the front of the leg: its upper and lower edges are rows (in the middle, at its ends)"""
            closed=arc>=360; a=np.radians(np.linspace(-arc/2,arc/2,cols+1)); w=np.abs(a)/np.radians(arc/2); G=np.zeros((n,cols+1,3))
            for i in range(n):
                t=i/(n-1); y=(top[0]+(top[1]-top[0])*w)*(1-t)+(low[0]+(low[1]-low[0])*w)*t; Y=p.y(y); hx,hz=p.half(r_,p.low(r_,Y)); o=grow+flare*t**2+bulge*math.sin(math.pi*t); rr=((np.abs(np.sin(a))/(hx+o))**2.15+(np.abs(np.cos(a))/(hz+o))**2.15)**(-1/2.15); rr=rr+0.006*np.exp(-np.abs(a)/0.20); G[i]=np.stack([m_(0)(Y)+np.sin(a)*rr,Y,m_(2)(Y)+np.cos(a)*rr],1)
            q=grid(p,nm+k,edge(G,0.005,closed),r_,closed=closed,bones=bones,**(dict() if closed else dict(facing=None)),**METAL); q.side=sd; return q
        m_=lambda i: (lambda Y: np.where(np.asarray(Y)>p.y(585),ab2[0 if i==0 else 1](Y),ab[0 if i==0 else 1](Y)))
        leg("cuisse",(470,470),(531,536),215,th,0.003,0.0)
        leg("greave",(566,566),(697,703),360,ca,0.000,0.012,n=11,cols=26)
        leg("knee2",(566,556),(603,585),190,ca,0.006,0.002,n=5)
        leg("poleyn",(518,528),(578,563),205,{"thigh"+s_:0.4,"calf"+s_:0.6},0.010,0.0,n=9,bulge=0.008)
        # the winged disc at the outside of the knee
        T=tree(p,["poleyn"+k,"knee2"+k,"greave"+k]); n=20; G=np.zeros((5,n+1,3)); XY=np.zeros((5,n+1,2)); Zl=zc(724)
        for j_ in range(n+1):
            a=2*math.pi*j_/n; rx=16.5; ry=25; lob=1-0.34*math.exp(-((abs(math.atan2(math.sin(a+math.pi/2),math.cos(a+math.pi/2))))/0.45)**2)
            for i,f in enumerate((0.0,0.45,0.85,1.0,1.0)): du,dv=math.sin(a)*ry*f,math.cos(a)*rx*f*lob; XY[i,j_]=(724-dv,552+du); G[i,j_]=[0,p.y(552+du),Zl+dv*s]; G[i,j_,0]=(0.004*(1-f) if i<4 else -0.006)
        h=T.ray_cast(Vector((j[0]+sd*0.3,p.y(552),Zl)),Vector((-sd,0,0)),0.5); x0=(h[0].x if h[0] is not None else j[0]+sd*0.09)+sd*0.006; G[...,0]=x0+sd*G[...,0]+sd*0.10*np.abs(G[...,2]-Zl)*0.3
        q=flat(p,"wing"+k,G,XY,"left",facing=(sd,0,0),bones={"thigh"+s_:0.4,"calf"+s_:0.6},**METAL)
        boot(p,"sabaton"+k,r_,sd,top=0.075,wide=1.12,**dict(METAL,tone=lambda q,P,N:one_gold(q,P,N,0.95))); f=p.parts[-1]
        hook(p,f,"toe"+k,s_,[(668,712.5,7.0),(659,711.5,6.0),(651,708,4.8),(646.5,703.5,3.5),(645.5,699.5,2.6),(648,697,1.9),(652.5,697.6,1.3)],650,(0.62,0.46,0.20),shine=0.72,metal=0.9)
    helmet(p); return p
def helmet(p):
    """a ribbed dome with a finial, a crown round it that stands up over the brow, and two guards for the cheeks"""
    s=p.s; hd={"Head":1.0}; n=48; A=np.linspace(-math.pi,math.pi,n+1)
    prof=[(39,0.15,-.056),(43,3.2,-.056),(50,7.2,-.056),(53.5,7.2,-.056),(56.5,4.0,-.056),(60,3.6,-.056),(62,8,-.056),(66,12.5,-.055),(69,17.5,-.054),(72,17.8,-.053),(74.5,14,-.052),(77.5,13.5,-.050),(79.5,15.5,-.049),(83,22,-.045),(88,28.5,-.040),(94,33.5,-.035),(101,37.5,-.030),(110,38.6,-.024),(119,38.8,-.020)]
    G=np.zeros((len(prof),n+1,3))
    for i,(y,r,z) in enumerate(prof): k=1.0+0.05*step(80,118,y); rib=1+0.012*np.abs(np.cos(A*9))*step(80,90,y); G[i]=np.stack([np.sin(A)*r*s*rib,np.full(n+1,p.y(y)),z+np.cos(A)*r*s*k*rib],1)
    grid(p,"finial",G[:13],"all",closed=True,plain=True,bones=hd,**METAL); grid(p,"dome",G[12:],"all",closed=True,plain=True,bones=hd,views=("back","left","right"),**METAL)
    top=np.full(n+1,103.0); a=np.abs(A); top-=38*np.clip(1-a/0.62,0,1)**1.25; top-=7*np.exp(-((a-0.62)/0.10)**2)
    for c_,h in((math.pi/2,7),(math.pi,7),(1.15,4),(2.0,4),(2.55,4)): top-=h*np.clip(1-np.abs(a-c_)/0.16,0,1)
    low=120+15*(0.5-0.5*np.cos(A)); T=np.array([0,0.03,0.14,0.32,0.55,0.75,0.90,1.0]); G=np.zeros((len(T),n+1,3))
    for i,t in enumerate(T): y=top+(low-top)*t; o=(40.4+0.8*np.exp(-((t-1)/0.12)**2))*s; G[i]=np.stack([np.sin(A)*o,p.y(y),-.020+np.cos(A)*o*1.05],1)
    grid(p,"crown",edge(G,0.004,True),"all",closed=True,plain=True,bones=hd,**METAL)
    for sd in(1,-1):
        r=np.array([124,130,138,146,154,160,164]); w=np.array([8,8,7.6,7.4,7.4,6,2.5]); u=np.linspace(-1,1,5); G=np.zeros((7,5,3)); XY=np.zeros((7,5,2))
        for i in range(7):
            for j in range(5): x=695.5+u[j]*w[i]-0.02*(r[i]-124); XY[i,j]=(x,r[i]); G[i,j]=[sd*(np.interp(r[i],[124,164],[0.1125,0.0835])+0.002*(1-u[j]**2)),p.y(r[i]),(CX[2]-x)*s]
        flat(p,"guard"+"LR"[sd<0],edge(G,0.004),np.pad(XY,((1,1),(1,1),(0,0)),mode="edge"),"left",facing=(sd,0,0),bones=hd,**METAL)
if __name__=="__main__":
    p=gold(); bake(p,2048)
    h=np.clip((p.mask[...,0]-0.80)/0.18,0,1)*(p.mask[...,1]<0.3); h=np.clip(cv2.GaussianBlur(cv2.dilate(h.astype(np.float32),cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(5,5))),(0,0),1.2)*1.25,0,1); p.mask[...,0]=np.maximum(p.mask[...,0]*(1-h),h); p.mask[...,1]*=1-h       # the cracks a little wider than the camera saw them
    write(p,COSTUMES+"soneri_gold")
    if "quick" in sys.argv: sys.exit()
    show(p,'/tmp/a.jpg',size=(330,720)); show(p,'/tmp/d.jpg',top=20,size=(470,560),scale=1.9/p.s,views=("front",40,90,150,180),photo=False); show(p,'/tmp/c.jpg',top=330,size=(470,560),scale=1.4/p.s,views=("front",40,90,150,180),photo=False)
