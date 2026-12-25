from paint import *
from armour_paint import rings
CX=(163,449,692,930)
R_=dict(front=[(196,82,112),(205,74,117),(225,66,120),(240,66,110),(260,61,101),(270,59,99),(282,54,98),(300,48,96),(310,45,93),(320,46,88),(325,40,84),(340,39,82),(360,39,79),(380,40,73),(387,40,70),(400,38,73),(415,40,75),(430,52,70),(441,62,68)],
 back=[(196,500,530),(205,496,535),(225,492,547),(240,502,550),(260,511,555),(270,512,556),(282,515,559),(300,517,568),(310,519,569),(320,522,568),(325,527,572),(340,527,573),(360,531,572),(380,542,570),(387,540,570),(400,537,570),(415,537,569),(430,542,558),(441,546,552)],
 right=[(196,884,952),(205,880,957),(225,877,962),(240,875,957),(260,880,935),(270,882,935),(282,880,935),(300,872,932),(310,872,930),(320,875,926),(330,882,927),(340,891,932),(360,897,942),(380,909,945),(390,916,950),(400,919,955),(415,917,962),(430,925,957),(441,935,955)])
LR=dict(front=[(440,100,163),(480,98,158),(520,95,148),(545,93,142),(565,94,140),(600,96,136),(620,96,129),(637,92,129),(645,89,130),(652,87,128),(665,76,128),(675,74,126),(685,80,120)],
 back=[(440,449,512),(480,454,514),(520,464,517),(550,477,520),(565,477,522),(600,485,521),(620,490,517),(637,486,522),(652,485,525),(665,487,535),(675,487,535),(685,490,525)],
 right=[(440,880,960),(480,884,955),(520,888,945),(550,890,942),(565,890,940),(600,891,930),(620,892,930),(637,891,932),(645,889,934),(652,889,930),(658,889,938),(665,889,950),(672,888,967),(680,888,979),(687,890,977)])
def flip(m):
    o={}
    for v,t in m.items(): c={"front":2*CX[0],"back":2*CX[1],"right":CX[2]+CX[3]}[v]; o["left" if v=="right" else v]=[(y,c-b,c-a) for y,a,b in t]
    return o
MARKS=dict(cx=CX,sole=687,eye=137,floor=40,snap=9,
clone=[(196,296,232,350,-90,0),(196,350,250,470,-104,0),(388,330,408,452,28,20)],
torso=dict(yoke=236,sure=400,front=[(160,132,194),(175,122,204),(190,112,214),(205,108,218),(230,108,218),(250,107,218),(275,102,224),(300,101,224),(320,104,226),(345,103,227)],
 back=[(160,420,478),(175,408,490),(190,398,500),(205,395,503),(230,395,508),(250,392,512),(275,388,515),(300,390,514),(320,392,511),(345,391,510)]),
belly=dict(sure=400,left=[(160,650,728),(205,644,732),(250,639,735),(300,638,735),(345,636,735)],right=[(160,894,972),(205,890,978),(250,887,983),(300,887,984),(345,887,986)]),
armR=dict(yoke=236,**R_),armL=dict(yoke=236,**flip(R_)),
skirt=dict(sure=600,front=[(325,104,226),(345,102,228),(370,97,231),(400,92,236),(440,86,242),(480,80,248),(520,75,251),(545,73,253)],back=[(325,392,511),(345,390,511),(370,384,516),(400,378,520),(440,372,527),(480,367,534),(520,362,540),(545,360,542)],
 hem_front=[(73,532),(82,540),(100,546),(138,555),(189,556),(215,548),(240,538),(253,532)],hem_back=[(360,530),(380,538),(410,543),(440,551),(458,552),(480,548),(515,540),(542,530)]),
skirtside=dict(left=[(325,637,735),(345,635,736),(370,635,740),(400,633,745),(440,632,750),(480,631,754),(520,630,757),(545,629,758)]),
mail=dict(front=[(340,146,180),(400,146,180),(480,146,180)]),
legR=dict(ankle=640,**LR),legL=dict(ankle=640,**flip(LR)))
IRON=(0.62,0.62,0.64)
def grey(q,P): return step(0.10,0.045,q.max(1)-q.min(1))*step(0.05,0.14,q.mean(1))      # where the photograph shows steel
def chain(dark=1.0):
    def f(P,N,uv):
        r=rings(uv[:,0]/1.13,uv[:,1]/1.13,0.0125); return (np.array([0.34,0.34,0.35])*dark)[None]*(0.30+0.75*r)[:,None]
    return f
def surcoat(p,plain=False):
    """the red and charcoal coat with the struck crown, the mail under it, belts"""
    R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); rng=np.random.default_rng(12); armhole=lambda x: (lambda M,p:np.abs(R(M)[:,0])-(x+0.034*step(1.47,1.38,R(M)[:,1])))
    steel=lambda q,P: 0.10+0.62*grey(q,P)*(p.row(P[:,1])<232); met=lambda q,P: 0.85*grey(q,P)*(p.row(P[:,1])<232)
    c=shell(p,"surcoat","torso",[armhole(0.165 if p.b.sex=="male" else 0.122),lambda M,p:row(M,p)-338,lambda M,p:M["hw"]-0.35],rounds=26,out=0.013,shine=steel,metal=met,inset=2.5); lip(p,c,0.010)
    rows=[326,336,350,372,400,430,462,494,522,546]; hx=p.half("skirt",p.y(rows))[0]; hz=p.half("skirtside",p.y(rows))[1]*1.08; pl=lambda a,t:0.010*step(0.1,0.9,t)*(np.sin(a*8+1.2+t)+0.6*np.sin(a*14+2))-0.004*step(0.1,0,t)
    for nm,arc in(("skirtL",(3,176)),("skirtR",(-176,-3))):
        g=ring(p,nm,"skirt",rows,26,arc=arc,out=0.012,halves=(hx,hz),shape=pl,raw=True); a=np.linspace(*np.radians(arc),27); t=np.linspace(0,1,len(rows))[:,None]; open_=step(0.18,1.0,t)*(gauss(np.abs(a)-0.05,0.35)*0.055+gauss(np.abs(a)-math.pi+0.05,0.30)*0.030)[None]; g[...,0]+=np.sign(a)[None]*open_; h=ndimage.gaussian_filter1d(rng.normal(0,0.016,27),0.9); g[-1,:,1]+=h; g[-2,:,1]+=h*0.4; grid(p,nm,roll(g,0.006,rows=2),"skirt",facing=None,bones="skirt",shine=0.06)
    g=ring(p,"mailskirt","skirt",[330,360,400,440,478],14,arc=(-40,40),out=0.0,halves=(hx[[0,2,4,5,6]]*0.90,hz[[0,2,4,5,6]]*0.90),raw=True); c=grid(p,"mailskirt",g,"mail",facing=(0,0,1),bones="skirt",shine=0.55,metal=0.6,weave=0.0); c.paint=chain()
    return p
def legs(p,shoe=True):
    R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1])
    for sd,r in((1,"legL"),(-1,"legR")):
        shell(p,"leg"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:350-row(M,p),lambda M,p:row(M,p)-566,lambda M,p:M["both"]-0.3],side=sd,rounds=16,rims=0,out=0.0,slot="cloth",shine=0.05,tone=(0.55,0.55,0.55))
        c=shell(p,"greave"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd+0.002,lambda M,p:546-row(M,p),lambda M,p:row(M,p)-655],side=sd,rounds=16,out=0.004,slot="cloth",shine=0.62,metal=lambda q,P:0.85*grey(q,P),weave=0.0); lip(p,c,0.007); boot(p,"foot"+r[-1],r,sd,slot="cloth",weave=0.0)
def belts(p,over,sword=True):
    ring(p,"belt","torso",[322,325,330,336,339],40,out=0.007,over=over,shape=lambda a,t:np.full(len(a),0.0),bones="trunk",shine=0.35,weave=0.0,slot="cloth")
    band(p,"low",[("front",104,338),("front",140,350),("front",170,362),("front",205,374),("back",386,366),("back",420,352),("back",470,344),("back",510,336)],13,over+["belt"],out=0.008,shine=0.35,bones="trunk",weave=0.0,slot="cloth")
    band(p,"tongue",[("front",138,344),("front",134,372),("front",130,404),("front",130,428)],11,over+["belt","low"],out=0.007,shine=0.35,bones="skirt",weave=0.0,slot="cloth")
def arms(p,plates=True):
    R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1])
    for sd,r in((1,"armL"),(-1,"armR")):
        c=shell(p,"sleeve"+r[-1],r,[lambda M,p,sd=sd:0.135-R(M)[:,0]*sd,lambda M,p:1.35-R(M)[:,1],lambda M,p:row(M,p)-(380 if plates else 384)],side=sd,rounds=14,under=lambda M,sd=sd:-0.002+0.008*step(0.18,0.23,R(M)[:,0]*sd),fade=(150,160),wide=0.80 if plates else 0.86,deep=0.80 if plates else 0.86,slot="cloth",shine=0.5,metal=0.6,weave=0.0); c.paint=chain(); tuck(p,c,"surcoat",0.006,c.armness<0.75)
        shell(p,"glove"+r[-1],r,[lambda M,p:0.6-M["both"],lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:384-row(M,p)],side=sd,rounds=4,out=0.004,shine=(lambda q,P:0.25+0.45*grey(q,P)) if plates else 0.3,metal=(lambda q,P:0.8*grey(q,P)) if plates else 0.0,weave=0.0,slot="cloth",fade=(470,480),tone=None if plates else (0.75,0.62,0.52))
        if not plates: continue
        ab=(middle(c,0),middle(c,2)); st=dict(shine=0.70,metal=lambda q,P:0.35+0.6*grey(q,P),weave=0.0); up={"upperarm_l" if sd>0 else "upperarm_r":0.75,"clavicle_l" if sd>0 else "clavicle_r":0.25}; ua={"upperarm_l" if sd>0 else "upperarm_r":1.0}; la={"lowerarm_l" if sd>0 else "lowerarm_r":1.0}; el={"lowerarm_l" if sd>0 else "lowerarm_r":0.5,"upperarm_l" if sd>0 else "upperarm_r":0.5}
        def plate(nm,rows,bones,flare=0.004,top=None,scale=1.0,k=22):
            h=p.half(r,p.low(r,p.y(rows))); g=ring(p,nm,r,rows,k,out=0.0,power=2.15,about=ab,halves=(h[0]*scale,h[1]*scale),shape=lambda a,t:np.full(len(a),flare*t+0.002),raw=True)
            if top: g=dome_(g,top)
            q=grid(p,nm+r[-1],roll(g,0.007,rows=2),r,"cloth",closed=True,bones=bones,**st); q.side=sd; return q
        plate("pauldron",[186,188,193,201,212,226,240,246],up,0.006,top=(0.12,0.52,0.80,0.95))
        for i in range(3): plate("lame%d"%i,[240+12*i,244+12*i,250+12*i,256+12*i],ua,0.007)
        plate("couter",[281,286,293,301,309,316,321],el,0.004); plate("vambrace",[322,326,340,358,374,386],la,0.001); plate("cuff",[383,388,395,401],{"hand_l" if sd>0 else "hand_r":0.6,"lowerarm_l" if sd>0 else "lowerarm_r":0.4},0.006)
def lord():
    p=Person("odran_valcourt","male",MARKS); s=p.s; rng=np.random.default_rng(5); surcoat(p); legs(p); arms(p); over=["surcoat","skirtL","skirtR"]; belts(p,over)
    # a gorget over the breast, and the chain of his office
    P=np.zeros((9,13,3)); XY=np.zeros((9,13,2))
    for i in range(9):
        for j in range(13):
            u=j/6-1; y=172+(1-abs(u)**1.6)*54*i/8+22*abs(u)**1.4*(1-i/8)*0.3+(206-172)*abs(u)**1.5*(i/8); x=163+u*np.interp(i,[0,8],[26,33]); XY[i,j]=(x,y); P[i,j]=[(x-163)*s,p.y(y),lay(p,(x-163)*s,p.y(y),0.010,["surcoat"])]
    flat(p,"gorget",P,XY,"front",facing=(0,0,1),shine=0.72,metal=0.85,weave=0.0,bones="trunk",slot="cloth")
    for i in range(11):
        u=i/5-1; x=163+u*36; y=214+19*(1-u*u); z=lay(p,(x-163)*s,p.y(y),0.018,["surcoat","gorget"]); hoop(p,"link%d"%i,"front",(x,y),4.6,1.6,z+(0.003 if i%2 else 0),bones="trunk",shine=0.8,metal=0.9,weave=0.0,cols=9,rows=4,slot="cloth",tone=(1.1,0.95,0.6))
    for x in(122,204): z=lay(p,(x-163)*s,p.y(208),0.022,["surcoat","pauldronL","pauldronR"]); ball(p,"brooch%d"%x,"front",(x,208),9.5,z,squash=0.45,bones="trunk",shine=0.7,metal=0.85,weave=0.0,slot="cloth")
    # the wolf's pelt across his shoulders
    a0=38; n=46; ang=np.linspace(a0,360-a0,n+1); T=np.linspace(0,1,9); G=np.zeros((9,n+1,3)); XY=np.zeros((9,n+1,2)); T_=tree(p,["surcoat","pauldronL","pauldronR","gorget","sleeveL","sleeveR"])
    for i,t in enumerate(T):
        for j,a in enumerate(np.radians(ang)):
            f=0.5+0.5*math.cos(a); top,low=172*f+165*(1-f),206*f+236*(1-f)+4*math.sin(2*a)**2; y=top+(low-top)*t; ex=(0.088+0.190*step(0.0,0.75,t))*(1-0.10*(1-abs(math.sin(a)))); ez=0.092+0.075*step(0.0,0.85,t); d=np.array([math.sin(a),0,math.cos(a)]); r=1/math.sqrt((math.sin(a)/ex)**2+(math.cos(a)/ez)**2); o=np.array([0,p.y(y)-0.02,-0.012]); h=T_.ray_cast(Vector(o+d*0.55),Vector(-d),0.55); r=max(r,(0.55-h[3]) if h[0] is not None else 0)+0.016+0.026*math.sin(math.pi*min(t*0.9+0.08,1)); G[i,j]=o+d*r+np.array([0,0.02,0])
            v="back" if math.cos(a)<0.15 else "front"; x_=-math.sin(a)*80*(0.42+0.58*t); XY[i,j]=(449+x_,168+(232-(abs(x_)/84)**1.5*40-168)*t)
    back=np.cos(np.radians(ang))<0.15; XY[:,~back,0]=449-np.sin(np.radians(ang[~back]))[None]*np.linspace(40,78,9)[:,None]; XY[:,~back,1]=np.linspace(170,192,9)[:,None]
    G+=rng.normal(0,0.0035,G.shape); G[-1]+=np.stack([0*ang,rng.normal(-0.006,0.010,n+1),0*ang],1); flat(p,"pelt",roll(G,0.020,rows=2),np.concatenate([XY,XY[-1:]-[0,4],XY[-1:]-[0,8]]),"back",facing=None,shine=0.05,weave=0.0,bump=1.6,bones={"spine_03":0.7,"clavicle_l":0.15,"clavicle_r":0.15},slot="cloth")
    fur=np.sort(p.img[172:226,418:482].reshape(-1,3).astype(float)/255,axis=0); pal=np.stack([fur[int(k*(len(fur)-1))] for k in np.linspace(0.04,0.97,20)]); g_=np.random.default_rng(3).random((256,256)).astype(np.float32)
    def pelt(P,N,uv):
        nz=lambda fu,fv,sh=0.0: sample(g_,np.mod((uv[:,0]+sh)*fu,240)+8,np.mod(uv[:,1]*fv,240)+8)[:,0]
        bend=(nz(22,3.5)-0.5)*0.030+(nz(60,6)-0.5)*0.010; v=0.34*nz(620,9,bend)+0.30*nz(300,8,bend*1.3)+0.22*nz(120,6,bend)+0.30*nz(26,5); v=(v-v.mean())/v.std(); clump=nz(70,7,bend); v=np.clip(0.50+0.20*v+0.16*(clump-0.5)-0.10*step(0.80,1.0,uv[:,1]),0,1); return np.stack([np.interp(v,np.linspace(0,1,20),pal[:,i]) for i in range(3)],1)
    q=next(c for c in p.parts if c.name=="pelt"); q.paint=pelt; q.XY=None; q.bump=2.2
    # and the long torn cloak hanging from it
    n=34; ang=np.linspace(98,262,n+1); rows=[205,225,255,295,340,390,440,490,540,580,600]; G=np.zeros((len(rows),n+1,3)); XY=np.zeros((len(rows),n+1,2)); V=[]; tear=ndimage.gaussian_filter1d(rng.normal(0,0.045,n+1),0.7)
    for i,y in enumerate(rows):
        t=i/(len(rows)-1); hx_=np.interp(y,[205,260,340,600],[0.235,0.270,0.285,0.345]); hz_=np.interp(y,[205,260,340,600],[0.165,0.185,0.205,0.300])
        for j,a in enumerate(np.radians(ang)):
            f=0.022*step(0.1,0.9,t)*math.sin(a*11+0.6)+0.010*step(0.1,0.9,t)*math.sin(a*19+1.5); r=1/math.sqrt((math.sin(a)/hx_)**2+(math.cos(a)/hz_)**2)+f; G[i,j]=[math.sin(a)*r,p.y(y)+(tear[j] if i==len(rows)-1 else tear[j]*0.3 if i==len(rows)-2 else 0),-0.020+math.cos(a)*r]
            u=abs(j/n*2-1); w=(1-u)*3.0; w=abs((w+1)%2-1); lo,hi=(np.interp(y,[205,300,400,500,600],[862,857,847,838,832]),np.interp(y,[205,300,400,500,600],[876,870,876,877,874])); XY[i,j]=(lo+(hi-lo)*w,min(y,592))
        V.append(None)
    c=flat(p,"cloak",G,XY,"left",facing=None,shine=0.05,bones=None,slot="cloak",room=0.7); y=c.P[:,1]; W=np.zeros((len(y),len(p.b.names))); t=np.clip((p.y(215)-y)/(p.y(215)-p.y(600)),0,1); a=step(0.0,0.35,t); b=step(0.30,1.0,t)*0.45; sdx=step(-0.10,0.10,c.P[:,0]); W[:,p.b.i["spine_03"]]=(1-a); W[:,p.b.i["pelvis"]]=a*(1-b); W[:,p.b.i["thigh_l"]]=a*b*sdx; W[:,p.b.i["thigh_r"]]=a*b*(1-sdx); c.W=W
    # the stone of the Law, bolted to his right arm
    c=next(q for q in p.parts if q.name=="vambraceR"); y=362; x0=c.P[np.abs(p.row(c.P[:,1])-y)<9][:,0].min(); ball(p,"stone","right",(922.5,362),15.5,x0-0.001,squash=0.34,bones={"lowerarm_r":1.0},shine=0.5,weave=0.0,slot="stone",cols=16,rows=9,room=1.6); q=p.parts[-1]; m=q.P.mean(0); q.P=m+(q.P-m)*[1,1,0.66]; q.XY=np.stack([922.5+(q.XY[:,0]-922.5)*0.60,q.XY[:,1]],1)
    # the sword of a marshal
    hip=dict(pelvis=0.8,thigh_l=0.2); f=lambda y: np.interp(y,[309,360,580],[0.190,0.235,0.385]); rod(p,"scabbard","left",(676,376),(811,576),9.5,6.0,f(376),f(576),flatten=0.42,n=7,cols=10,bones=hip,shine=0.35,weave=0.0,slot="cloth")
    rod(p,"guard","left",(637,381),(684,347),2.8,2.8,f(364),f(364),bones=hip,shine=0.7,metal=0.9,weave=0.0,slot="hilt"); rod(p,"grip","left",(629,316),(660,358),4.2,5.2,f(316),f(358),bones=hip,shine=0.3,weave=0.0,slot="hilt"); ball(p,"pommel","left",(625,309),8.5,f(309),squash=0.7,bones=hip,shine=0.7,metal=0.9,weave=0.0,slot="hilt")
    crown(p); return p
def crown(p):
    """iron, cut and riveted, seven points: he had it made in a smithy"""
    s=p.s; n=56; G=np.zeros((7,n+1,3)); XY=np.zeros((7,n+1,2))
    for j in range(n+1):
        a=2*math.pi*j/n-math.pi; k=abs(((j/n*7+0.5)%1)-0.5)*2; tip=(1-k)**1.15; d=np.array([math.sin(a),0,math.cos(a)])
        for i,(y,o) in enumerate(((121,0.0),(121,0.0035),(115,0.0040),(108,0.0032),(107.5-1.5*tip,0.0030),(106-8*tip,0.0035),(105.5-15.5*tip,0.0055))):
            rx,rz=0.094,0.113; r=1/math.sqrt((d[0]/rx)**2+(d[2]/rz)**2)+o; G[i,j]=[d[0]*r,p.y(y)-0.002-0.006*math.cos(a),d[2]*r-0.012]; XY[i,j]=(163+math.sin(a)*28,np.clip(y,96,119)) if i<4 else (163+math.sin(a)*28,np.interp(tip,[0,1],[107,100]))
    c=flat(p,"crown",G,XY,"front",closed=True,shine=0.50,metal=0.75,weave=0.0,bones={"Head":1.0},slot="crown",room=1.8,bump=1.4); c.XY=None; g_=np.random.default_rng(9).random((256,256)).astype(np.float32)
    def iron(P,N,uv):
        nz=lambda fu,fv: sample(g_,np.mod(uv[:,0]*fu,240)+8,np.mod(uv[:,1]*fv,240)+8)[:,0]
        a=0.55*nz(60,9)+0.45*nz(150,24); scratch=step(0.80,0.95,nz(230,6)); edge=step(0.90,1.0,uv[:,1])+step(0.16,0.10,uv[:,1]); return (np.array([[0.40,0.40,0.415]])*(0.55+0.75*a)[:,None]+0.10*scratch[:,None]+0.14*edge[:,None])*np.where((nz(17,5)>0.72)[:,None],[1.08,0.92,0.80],1.0)
    c.paint=iron
    for k in range(14):         # its rivets
        a=2*math.pi*(k+0.5)/14; rx,rz=0.0985,0.1175; q=ball(p,"rivet%d"%k,"front",(163+math.sin(a)*28,112.5),2.0,0.0,squash=1.0,shine=0.55,metal=0.75,weave=0.0,bones={"Head":1.0},slot="crown",cols=6,rows=4); m=q.P.mean(0); q.P=(q.P-m)*0.85+np.array([math.sin(a)*rx,p.y(112.5)-0.006*math.cos(a)-0.002,math.cos(a)*rz-0.012]); q.XY=None; q.paint=lambda P,N,uv: np.full((len(P),3),0.46)
    return c
def tree_head(p): return None
def guard(sex="male"):
    m=dict(MARKS); m["clone"]=MARKS["clone"]+[(98,206,228,226,0,96),(98,223,228,242,0,79),(390,156,508,200,0,92),(390,196,508,241,0,62)]; p=Person("odran_valcourt",sex,m); p.name="valcourt_guard"; surcoat(p); arms(p,False); legs(p); belts(p,["surcoat","skirtL","skirtR"]); p.ratio=0.45; return p
if __name__=="__main__":
    for nm,mk in(("odran_valcourt",lord),("valcourt_guard",guard)):
        if len(sys.argv)>1 and sys.argv[1] in("lord","guard") and (sys.argv[1]=="lord")!=(mk is lord): continue
        p=mk(); bake(p); write(p,COSTUMES+nm,slots=mk is lord)
        if "quick" in sys.argv: continue
        show(p,'/tmp/b.jpg',views=("front",40,90,140,180,-90,-40),size=(290,640),photo=False); show(p,'/tmp/d.jpg',top=155,size=(420,460),scale=2.3/p.s,views=("front",40,90,150,-60),photo=False)
