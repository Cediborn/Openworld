"""The man at the supper table (Vaelith at forty-odd): a black wool coat to the knee with velvet lapels, collar and cuffs
worked in grey thread, a figured waistcoat, a black silk cravat, gloves, tall boots with a strap.
python vaelith_man.py [quick]"""
from paint import *
from kaizen import mirrored,paste
from kesar import full
def across(m,c):
    """the other side of him: what is told of his right told of his left (front and back about their middles, side for side)"""
    o={}
    for v,t in m.items():
        if not isinstance(t,list): o[v]=t; continue
        o["left" if v=="right" else v]=[(y,c[v]-b,c[v]-a) for y,a,b in t]
    return o
ABOUT=dict(front=309,back=846,right=1611)
ARM=dict(yoke=184,front=[(176,72,92),(190,67,90),(210,63,88),(230,59,87),(250,56,87),(270,52,88),(290,48,87),(310,46,84),(330,43,81),(350,42,76),(362,41,76),(380,40,75),(394,40,74),(404,45,74),(414,44,75),(426,49,72),(436,56,72),(444,62,71)],
 back=[(176,487,508),(190,488,511),(210,489,516),(230,489,520),(250,488,524),(270,487,527),(290,490,531),(310,494,533),(330,498,535),(350,502,535),(362,502,537),(380,504,537),(394,505,537),(404,503,532),(414,503,533),(426,507,527),(436,508,521),(444,506,511)],
 right=[(176,885,930),(190,876,934),(210,871,936),(230,870,936),(250,873,934),(270,877,930),(290,880,930),(310,884,933),(330,890,938),(350,898,944),(362,901,946),(380,907,951),(394,913,953),(404,922,956),(414,924,960),(426,929,962),(436,934,961),(444,939,959)])
LEG=dict(ankle=664,sure=600,front=[(330,92,154),(420,93,154),(470,96,150),(510,97,142),(545,96,136),(560,92,135),(575,91,133),(590,90,131),(605,90,130),(620,91,128),(635,92,126),(650,93,126),(665,93,124),(680,88,126),(695,79,125),(706,74,117),(714,75,111)],
 back=[(330,423,488),(420,423,488),(470,426,487),(510,434,488),(545,441,490),(575,447,491),(590,448,491),(605,449,490),(620,450,489),(635,452,488),(650,454,487),(665,454,487),(680,455,496),(695,454,500),(710,451,484)],
 right=[(330,880,965),(420,882,958),(470,884,950),(510,885,945),(545,884,941),(575,883,938),(590,883,934),(605,884,931),(620,886,930),(635,887,930),(650,887,932),(660,887,935),(668,886,942),(676,884,950),(684,883,958),(692,883,970),(700,884,981),(706,884,987),(712,886,985)])
# the top of a sleeve is wider than what shows of it beside the coat: how wide (row, front, side)
ROUND=[(170,42,48),(200,42,50),(230,38,50),(250,37,50),(270,40,50),(290,41,48)]
MARKS=dict(cx=(154.5,423,673.5,937.5),sole=714,eye=102.5,floor=50,snap=4,down=80,keep=("armR","armL"),
torso=dict(yoke=180,front=[(150,123,186),(158,113,196),(166,95,214),(174,82,227),(200,82,227),(230,83,226),(250,86,223),(264,89,220),(280,91,218),(300,91,218),(320,90,219),(330,88,221),(340,86,223),(354,86,223)],
 back=[(150,391,456),(158,378,468),(166,360,486),(174,348,498),(200,350,496),(230,355,492),(250,358,489),(264,360,487),(280,361,486),(300,362,485),(320,360,486),(330,357,489),(340,355,492),(354,355,491)]),
belly=dict(left=[(150,660,717),(160,664,723),(170,654,730),(180,650,735),(200,644,740),(220,636,742),(240,630,740),(260,625,737),(270,624,736),(290,627,733),(310,628,731),(330,627,733),(354,630,738)],
 right=[(150,895,951),(160,889,949),(170,882,957),(180,877,961),(200,871,967),(220,869,975),(240,871,981),(260,875,986),(270,876,988),(290,879,984),(310,880,984),(330,879,984),(354,875,982)]),
collar=dict(sure=200,front=[(136,130,179),(146,125,184),(156,121,188),(166,112,197)],back=[(130,397,450),(140,395,452),(150,391,456),(160,385,462)],
 left=[(134,689,713),(142,672,715),(150,661,717),(160,662,721)],right=[(134,897,923),(142,896,940),(150,895,950),(160,890,949)]),
skirt=dict(front=[(326,89,220),(340,86,223),(360,85,224),(380,82,227),(410,78,231),(455,73,236),(485,69,240),(515,66,243),(545,62,247),(560,61,248),(578,60,249)],
 back=[(326,358,488),(340,355,492),(360,354,493),(380,351,496),(410,347,499),(455,342,505),(485,338,509),(515,335,512),(545,331,516),(578,328,519)],
 left=[(326,628,733),(340,627,735),(360,631,739),(380,631,742),(410,632,745),(455,633,750),(500,633,754),(545,633,759),(576,633,759)],right=[(326,878,983),(340,877,984),(360,873,982),(380,870,982),(410,866,980),(455,862,979),(500,858,979),(545,853,979),(576,852,979)]),
armR=ARM,armL=across(ARM,ABOUT),legR=LEG,legL=across(LEG,ABOUT))
SILK=np.array([0.055,0.053,0.062]); PEWTER=lambda P_,N_,uv: np.array([0.40,0.39,0.38])*(0.7+0.5*np.clip(N_[:,2]*0.6+N_[:,1]*0.5,0,1))[:,None]
def cloth(q,plain):
    """skin among the cloth is painted over"""
    return np.where(((q[:,0]>q[:,2]*1.18)&(q.max(1)>0.13))[:,None],np.array(plain),q)
def padded(p,c,line,start=48):
    """tailored shoulders: the bones let a lowered arm's shoulder fall in; here it goes out to the line of the photograph
    [(row, columns from the middle)]"""
    L=np.array(line,float); r=p.row(c.P[:,1]); x=np.abs(c.P[:,0])/p.s; rr=np.arange(L[0,0]-4,L[-1,0]+4); far=np.array([x[np.abs(r-y)<3.5].max(initial=start+4) for y in rr]); far=ndimage.gaussian_filter1d(far,3,mode="nearest"); cur=np.interp(r,rr,far); want=np.interp(r,L[:,0],L[:,1]); on=step(L[0,0]-3,L[0,0]+4,r)*step(L[-1,0]+2,L[-1,0]-16,r)
    t=np.clip((x-start)/np.maximum(cur-start,4),0,1.1); c.P[:,0]+=np.sign(c.P[:,0])*np.maximum(want-cur,0)*t**1.3*on*p.s; k=step(start-6,start+6,x)*on*(np.abs(r-(L[0,0]+L[-1,0])/2)<60); S=smooth(c.P,c.F,c.key,6,rims=0); c.P=c.P+(S-c.P)*k[:,None]
def make():
    p=Person("vaelith_man","male",MARKS); R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); s=p.s; raw=p.img.copy(); J=p.J; wrist=float(p.row(J["hand_l"][1])); print("wrist at row",round(wrist),"shoulder",round(float(p.row(J["upperarm_l"][1]))),"head",round(float(p.row(J["Head"][1]))),"ankle",round(float(p.row(J["foot_l"][1]))))
    # sleeve, cuff and hand, off the coat's sides
    wool=mirrored(raw,(905,430,925,560),90,250,8); paste(p,640,346,722,452,wool[:106,:82]); paste(p,889,346,971,452,wool[:106,:82]); paste(p,889,200,936,352,wool[60:212,:47]); paste(p,675,200,722,352,wool[60:212,:47])
    # waistcoat and shirt, as the open coat shows them
    c=shell(p,"waistcoat","torso",[lambda M,p:np.abs(R(M)[:,0])-0.15,lambda M,p:-M["P"][:,2]-0.02,lambda M,p:row(M,p)-350,lambda M,p:M["hw"]-0.16],rounds=24,out=0.002,shine=0.20,plain=True)
    # trousers, the boots' shafts and feet
    for sd,r in((1,"legL"),(-1,"legR")):
        c=shell(p,"leg"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:326-row(M,p),lambda M,p:row(M,p)-580,lambda M,p:M["both"]-0.3],side=sd,rounds=18,rims=0,out=0.002,slot="legs",shine=0.05)
        c=shell(p,"shaft"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd+0.002,lambda M,p:560-row(M,p),lambda M,p:row(M,p)-676],side=sd,rounds=18,out=0.007,slot="feet",shine=0.42,weave=0.0); lip(p,c,0.007)
        boot(p,"foot"+r[-1],r,sd,slot="feet",weave=0.0,shine=0.42)
    # the coat, open in front
    P=[(150,126),(166,129),(200,130),(240,130),(264,129),(290,127),(320,125),(356,121)]; Q=[(y,309-x) for y,x in P]
    narrow={r:p.m[r] for r in("armR","armL")}
    for r,v in(("armR","right"),("armL","left")):
        m=copy.deepcopy(p.m[r]); w=np.array(ROUND,float)
        for k,j in(("front",1),("back",1),(v,2)): t=np.array(m[k],float); mid=(t[:,1]+t[:,2])/2; h=np.where(t[:,0]<=290,np.maximum(np.interp(t[:,0],w[:,0],w[:,j]),t[:,2]-t[:,1]),t[:,2]-t[:,1])/2; m[k]=[(y,q-e,q+e) for y,q,e in zip(t[:,0],mid,h)]
        p.m[r]=m
    c0=jacket(p,"coat",[panels(p,P,Q),lambda M,p:np.where(M["both"]>0.6,row(M,p)-(wrist-8),row(M,p)-346),lambda M,p:M["hw"]-0.36],rounds=24,out=0.012,fade=(196,226),shine=0.06,inset=2.5,weave=0.9); over_neck(p,c0,depth=0.007,throat=-20); full(p,c0,0.0,(0.058,0.059,0.054)); p.m.update(narrow); padded(p,c0,[(164,62),(170,78),(176,85),(190,88),(200,90),(215,93),(232,97),(246,100)])
    w_=next(q for q in p.parts if q.name=="waistcoat"); tuck(p,w_,"coat",0.006)
    # points of the waistcoat
    G=np.zeros((5,17,3)); XY=np.zeros((5,17,2))
    for i in range(5):
        for j in range(17): x=118+73*j/16; low=np.interp(x,[118,137,154.5,170,191],[350,361,343,361,350]); y=326+(low-326)*i/4; XY[i,j]=(x,y); G[i,j]=[(x-154.5)*s,p.y(y),lay(p,(x-154.5)*s,p.y(y),0.004,["waistcoat","legL","legR"])]
    z_=ndimage.maximum_filter(G[:,:,2],(3,5)); G[:,:,2]=ndimage.gaussian_filter(z_,(1.5,2.0))+0.004; flat(p,"points",G,XY,"front",facing=(0,0,1),shine=0.20,bones="trunk")
    # the coat's skirts, pleated behind
    rows=[330,342,358,380,408,440,474,508,542,566,582]; pl=lambda a,t:0.008*step(0.1,0.9,t)*(np.abs(a)>1.9)*np.sin(a*13)+0.005*step(0.15,1,t)*np.sin(a*5+1)-0.004*step(0.08,0,t); g=ring(p,"skirts","skirt",rows,56,arc=(29,331),out=0.006,shape=pl,over=["coat"],raw=True); a=np.linspace(29,331,57); low=np.interp(np.abs(a-180),[0,60,110,151],[590,585,581,590]); g[-1,:,1]=p.y(low); g[-2,:,1]=p.y(low-16)
    c=grid(p,"skirts",roll(g,0.007,rows=2),"skirt",facing=None,bones="skirt",shine=0.06,weave=0.9)
    # lapels of velvet
    for nm,m in(("lapelR",lambda x:x),("lapelL",lambda x:309-x)):
        ys=(168,178,188,204,222,242,264); xo=(116,104,95,103,111,119,128); xi=(131,132,132,132,132,132,132); G=np.zeros((12,7,3)); XY=np.zeros((12,7,2))
        for i,y in enumerate(np.linspace(168,264,12)):
            a_,b_=np.interp(y,ys,xo),np.interp(y,ys,xi)
            for j in range(7): x=m(a_+(b_-a_)*j/6); XY[i,j]=(x,y); G[i,j]=[(x-154.5)*s,p.y(y),lay(p,(x-154.5)*s,p.y(y),0.0,["coat","waistcoat"])]
        G[:,:,2]=np.maximum(ndimage.gaussian_filter(G[:,:,2],(1.0,1.0),mode="nearest"),G[:,:,2])+0.007; flat(p,nm,G,XY,"front",facing=(0,0,1),shine=0.16,weave=0.2,bones="trunk")
    # the high collar, black silk in it, the cravat
    neckband(p,"collar",(140,131),(170,166),cols=40,arc=(38,322),off=(0.024,0.026),most=0.040,n=8,thick=0.007,shine=0.16,weave=0.2,views=("back","left","right"),bones={"neck_01":0.45,"spine_03":0.55}); k_=p.parts[-1]; k_.tone=lambda q,P_,N_: cloth(q,(0.075,0.075,0.085))
    silk=lambda f: (lambda P_,N_,uv: SILK*(0.75+0.65*np.clip(np.sin(uv[:,1]*f)*0.5+0.5,0,1))[:,None]*(0.8+0.5*np.clip(N_[:,2]+0.3*N_[:,1],0,1))[:,None])
    # (under all of them, so that no skin looks out between two)
    neckband(p,"under",(152,146),(186,178),cols=40,arc=(-14,374),off=(0.014,0.034),most=0.10,n=9,thick=0.002,shine=0.20,weave=0.1,region=None,near=3); p.parts[-1].paint=silk(3)          # (it moves as the skin beneath it does)
    neckband(p,"linen",(149,141),(166,162),cols=40,arc=(-14,374),off=(0.016,0.032),most=0.030,n=5,thick=0.004,shine=0.30,weave=0.1,region=None,bones={"neck_01":0.6,"spine_03":0.4}); p.parts[-1].paint=silk(5)
    neckband(p,"tied",(156,151),(170,164),cols=40,arc=(-14,374),off=(0.024,0.036),most=0.026,n=5,thick=0.005,shine=0.42,weave=0.1,region=None,bones={"neck_01":0.45,"spine_03":0.55}); p.parts[-1].paint=silk(12)
    G=np.zeros((10,11,3)); XY=np.zeros((10,11,2))
    for i in range(10):
        t=i/9; y=164+t*56
        for j in range(11): u=j/5-1; w=np.interp(t,[0,0.15,0.35,0.6,1],[8,10,20,15,3]); x=154.5+u*w; XY[i,j]=(x,y); G[i,j]=[(x-154.5)*s,p.y(y),lay(p,(x-154.5)*s,p.y(y),0.0,["waistcoat"])]
    G[:,:,2]=G[:,:,2].max(1,keepdims=True)*0.5+G[:,:,2]*0.5+(0.012*np.linspace(1,0.5,10))[:,None]+0.005*np.cos(np.linspace(-1,1,11)*5.0)[None]*np.linspace(1,0.3,10)[:,None]; flat(p,"cravat",G,XY,"front",facing=(0,0,1),shine=0.42,weave=0.1,bones={"spine_03":1.0}); box(p,"knot","front",(145,163,164,177),(0.0,p.y(168.5),float(G[0,5,2])+0.006),0,(0.052,0.040,0.028),n=(6,14),bones={"spine_03":0.75,"neck_01":0.25},shine=0.42,weave=0.1)
    # velvet cuffs, turned back
    arm_=lambda sd: Cloth("a",c0.P,c0.F[((p.arm[1] if sd>0 else p.arm[-1])[p.near.query(c0.P)[1]][c0.F]>0.7).all(1)]); end=min(wrist+2,398)
    for sd,r in((1,"armL"),(-1,"armR")):
        a=arm_(sd); rr=np.linspace(end-42,end,7); g=ring(p,"cuff"+r[-1],r,list(rr),24,out=0.0,about=(middle(a,0),middle(a,2)),shape=lambda a_,t:np.full(len(a_),0.006+0.005*(1-t)),raw=True); c=grid(p,"cuff"+r[-1],roll(g,0.012),r,"arms",closed=True,shine=0.14,weave=0.2); c.side=sd; c.slip=390-end; lo=g[0]; hi=g[0]+(np.array([lo[:,0].mean(),0,lo[:,2].mean()])*[1,0,1]+np.array([0,lo[:,1].mean(),0])-g[0])*[0.22,0,0.22]; q=grid(p,"cufftop"+r[-1],np.stack([hi,lo]),r,"arms",closed=True,facing=(0,1,0),shine=0.06,weave=0.6); q=q or p.parts[-1]; q.side=sd; q.paint=lambda P_,N_,uv: np.tile([0.10,0.10,0.11],(len(P_),1))
        # gloves
        c=shell(p,"glove"+r[-1],r,[lambda M,p:0.6-M["both"],lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:(end-16)-row(M,p)],side=sd,rounds=2,out=0.0025,shine=0.40,weave=0.0,slot="arms",fade=(900,910)); hide=np.array([0.150,0.145,0.150]); c.paint=lambda P_,N_,uv: hide*(0.70+0.55*np.clip(N_[:,1]*0.5+N_[:,2]*0.35+0.4,0,1))[:,None]
    # buttons of pewter
    for x,y in((114,273.5),(113,299),(111.5,324)):
        for x_ in(x,309-x): z=lay(p,(x_-154.5)*s,p.y(y),0.002,["coat","skirts"]); c=ball(p,"button%d_%d"%(x_,y),"front",(x_,y),4.0,z,squash=0.55,shine=0.8,metal=0.9,weave=0.0,bones="trunk"); c.paint=PEWTER
    for y in(230,250.5,271,291.5,312.5,333): z=lay(p,0.0,p.y(y),0.002,["waistcoat","points"]); c=ball(p,"small%d"%y,"front",(154.5,y),2.6,z,squash=0.55,cols=8,rows=5,shine=0.8,metal=0.9,weave=0.0,bones="trunk"); c.paint=PEWTER
    z=float(G[3,5,2])+0.003; c=ball(p,"pin","front",(154.5,183),2.2,z,squash=0.6,cols=8,rows=5,shine=0.9,metal=0.9,weave=0.0,bones={"spine_03":1.0}); c.paint=PEWTER
    for x in(396,450): z=lay(p,-(x-423)*s,p.y(323),0.002,["coat","skirts"],-1); c=ball(p,"behind%d"%x,"back",(x,323),4.4,z,squash=0.55,shine=0.8,metal=0.9,weave=0.0,bones="trunk"); c.paint=PEWTER
    for c in p.parts:       # (black, but not a hole in the picture; and what the photographs show there of his neck is not cloth)
        if c.name in("coat","skirts","waistcoat","points","lapelR","lapelL","cuffL","cuffR"): c.tone=lambda q,P_,N_: cloth(q,(0.115,0.115,0.125))*1.30
        elif c.name[:3] in("leg","sha","foo"): c.tone=lambda q,P_,N_: q*1.25
    p.ratio=0.85
    for c in p.parts: c.slot="cloth"
    return p
if __name__=="__main__":
    p=make(); bake(p); write(p,COSTUMES+"vaelith_man",slots=True)
    if "quick" in sys.argv: sys.exit()
    show(p,'/tmp/a.jpg',top=40,size=(300,400),scale=1.15/p.s,views=("front",40,90,180)); show(p,'/tmp/b.jpg',views=("front",40,90,140,180,-90,-40),size=(300,720),photo=False)
