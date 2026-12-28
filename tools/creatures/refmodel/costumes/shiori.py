"""Shiori, Lord Hisato's granddaughter: a plum kimono with white blossoms, a gold sash tied in a drum behind, and her hair put
up in a roll with a wooden comb. Everything from her own sheet (shiori.jpg, and shiori_head.jpg for the hair and the comb)."""
from paint import *
from kaizen import tube,paste
from kimono import hem,wrapped,locks,hair_of
mir=lambda t,cx: [(y,2*cx-b,2*cx-a) for y,a,b in t]
ARM_F=[(186,92,100),(192,84,99),(200,76,98),(210,70,96),(220,64,92),(235,56,86),(250,46,82),(265,42,82),(280,37,83),(300,32,83),(320,26,83),(340,20,82),(360,14,80),(376,11,79),(384,13,78),(392,38,77)]
ARM_B=[(186,1246,1254),(192,1248,1262),(200,1250,1272),(210,1254,1277),(220,1258,1283),(235,1262,1291),(250,1263,1300),(265,1262,1304),(280,1262,1309),(300,1262,1315),(320,1262,1320),(340,1262,1325),(360,1263,1329),(376,1264,1331),(384,1265,1328),(392,1266,1310)]
ARM_R=[(186,884,925),(200,880,936),(215,878,942),(235,877,945),(250,878,947),(280,880,950),(300,881,951),(330,881,953),(350,878,955),(370,873,956),(388,869,955),(396,871,952)]
MARKS=dict(cx=(142,1200,683,916),sole=726,eye=116,mirror=True,
clone=[(616,368,732,474,0,108),(870,368,986,474,0,108)],          # (her hands and sleeves hang before the skirt in the side views)
torso=dict(yoke=205,sure=276,front=[(158,121,163),(166,114,168),(176,104,180),(184,97,187),(192,88,196),(200,90,195),(215,88,197),(235,88,197),(255,87,198),(278,85,200),(300,84,201),(330,84,201),(348,83,202),(367,81,204)],
 back=[(158,1178,1223),(166,1172,1229),(176,1162,1240),(184,1155,1247),(192,1146,1256),(200,1147,1254),(215,1146,1255),(235,1146,1255),(255,1145,1256),(278,1143,1258),(300,1142,1259),(348,1142,1259),(367,1140,1262)]),
belly=dict(left=[(176,656,722),(190,648,722),(205,645,723),(220,639,725),(240,633,726),(260,628,726),(278,625,726),(300,621,726),(330,621,726),(348,621,726),(367,620,727)],right=[(176,880,944),(190,878,952),(205,877,955),(220,876,961),(240,875,967),(260,875,973),(278,875,978),(300,875,981),(348,875,981),(367,874,981)]),
armR=dict(yoke=205,front=ARM_F,back=ARM_B,right=ARM_R),armL=dict(yoke=205,front=ARM_F,back=ARM_B,right=ARM_R),
bagR=dict(front=[(300,40,82),(340,34,82),(380,34,79),(395,50,78),(410,60,77),(425,60,76),(441,64,72)],back=[(300,1262,1304),(340,1262,1310),(380,1264,1310),(395,1266,1292),(410,1266,1284),(425,1268,1283),(441,1273,1280)],right=[(300,881,950),(340,879,954),(380,870,953),(396,872,950),(410,884,944),(425,896,934),(446,908,922)]),
skirt=dict(front=[(367,80,205),(380,77,208),(400,75,210),(430,74,212),(460,74,212),(500,76,212),(540,78,211),(580,78,210),(620,76,210),(650,74,209),(672,73,208)],back=[(367,1140,1262),(400,1134,1268),(440,1131,1268),(500,1132,1266),(560,1134,1266),(620,1135,1267),(660,1135,1268),(680,1137,1262)],
 left=[(367,621,726),(400,622,727),(440,623,726),(500,622,726),(560,622,726),(620,622,726),(660,622,725),(680,630,722)],right=[(367,874,982),(400,876,980),(440,877,980),(500,878,981),(560,879,981),(620,878,981),(660,877,980),(680,884,972)],
 hem_front=[(73,673),(90,676),(140,680),(190,678),(209,674)],hem_back=[(1136,674),(1160,683),(1200,687),(1240,685),(1262,674)],hem_left=[(622,666),(640,681),(680,687),(715,685),(727,677)],hem_right=[(878,681),(900,685),(940,685),(970,681),(981,668)]),
legR=dict(ankle=692,front=[(640,104,136),(680,104,136),(690,104,135),(700,99,136),(708,95,136),(716,95,137),(724,97,137)],back=[(640,1212,1240),(680,1212,1240),(690,1210,1240),(700,1208,1243),(708,1207,1247),(716,1208,1248),(724,1210,1247)],right=[(640,902,936),(690,900,938),(700,888,960),(706,886,975),(712,885,985),(718,885,990),(724,887,990)]),
legL=dict(ankle=692,front=[(640,148,180),(680,148,180),(690,149,180),(700,148,186),(708,148,190),(716,147,191),(724,148,189)],back=[(640,1160,1188),(680,1160,1188),(690,1160,1190),(700,1157,1192),(708,1153,1193),(716,1152,1192),(724,1153,1190)],left=[(640,664,698),(690,660,700),(700,640,712),(706,625,714),(712,614,715),(718,610,715),(724,612,713)]))
def make():
    p=Person("shiori","female",MARKS); s=p.s; R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); raw=(filled(p,p.img)).astype(np.float32); full=(p.clean.astype(np.float32)/255)
    hands(p,lambda M:np.maximum((372-p.row(M["P"][:,1]))*0.01,0.6-M["both"]),[(128,88,156,98),(128,152,156,162)],shine=0.35,weave=0.0)
    # the upper part with its sleeves, and what of a sleeve hangs under the arm
    c0=jacket(p,"coat",[lambda M,p:np.where(M["both"]>0.6,hem(386,10,7)(M,p),row(M,p)-330),throat],rounds=24,out=0.006,fade=(184,214),shine=0.10,inset=2.0); lip(p,c0,0.018); c0.subs=[(q,np.r_[w,w[c0.twin[1]]]) for q,w in c0.subs]
    L1,R1=[(168,170),(161,198),(147,231),(126,262),(116,278)],[(116,170),(124,194),(134,214),(143,228)]; L0,R0=[(163,168),(157,184),(149,202),(143,215)],[(121,168),(128,186),(136,204),(142,216)]; tp0=(161,150); top=(164,152); over_neck(p,c0,left=L1[:3],right=R1[:3]); skin_=np.array(p.skin); zc=p.J["neck_01"][2]
    def bare(q,P,N):          # what the lapels leave open is skin
        r=p.row(P[:,1]); x=p.cx["front"]+P[:,0]/s; l_,r_=np.array(L1,float),np.array(R1,float); w=step(-1,-4,np.maximum(x-np.interp(r,l_[:,1],l_[:,0]),np.interp(r,r_[:,1],r_[:,0])-x))*(P[:,2]>zc)*(r<228)*np.where(r<178,step(44,36,np.degrees(np.abs(np.arctan2(P[:,0],P[:,2]-zc)))),1.0); return q*(1-w[:,None])+skin_*w[:,None]*0.96
    c0.tone=bare; silk=strip(p.img,[(170,176),(163,200),(150,230),(130,262),(120,276)],16,170,26).astype(np.float32); pink=strip(p.img,[(161,176),(154,190),(147,204)],6,60,12).astype(np.float32); pink=cv2.resize(pink,(170,26),interpolation=cv2.INTER_LINEAR); smooth_=lambda a: cv2.GaussianBlur(np.concatenate([a,a[:,::-1],a],1),(0,0),sigmaX=7,sigmaY=0.7)
    eri(p,"undercollar",c0,tp0,L0,R0,9,smooth_(pink),off=0.0045,wide=0.004,lift=0.002,out=0.003,shine=0.12,weave=0.4,whole=True)
    eri(p,"collar",c0,top,L1,R1,19,smooth_(silk),over=["undercollar"],lift=0.007,off=0.011,out=0.005,shine=0.10,whole=True)
    arm_=lambda sd: Cloth("a",c0.P,c0.F[((p.arm[1] if sd>0 else p.arm[-1])[p.near.query(c0.P)[1]][c0.F]>0.7).all(1)])
    for sd,nm in((1,"L"),(-1,"R")):
        rr=np.array([322,334,350,366,380,392,404,416,428,438,444]); f=np.array([(r,np.interp(r,[322,350,380,396,410,425,444],[61,58,58,65,68,68,68]),np.interp(r,[322,350,380,396,410,425,444],[9,12,12,10,8,7,3]),np.interp(r,[322,350,380,396,410,425,444],[916,914,911,910,913,915,915]),np.interp(r,[322,350,380,396,410,425,444],[30,36,41,39,30,19,5])) for r in rr]); Y=p.y(f[:,0]); X=(f[:,1]-142)*s*(-sd); Z=(f[:,3]-916)*s
        g=ring(p,"bag"+nm,"bagR",list(rr),26,out=0.0,about=(lambda Y_,X=X: X,lambda Y_,Z=Z: Z),halves=(f[:,2]*s,f[:,4]*s),power=2.6,shape=lambda a,t:0.0025*np.sin(a*3+t*6),raw=True); c=grid(p,"bag"+nm,g,"bagR","body",closed=True,bones={"lowerarm_l" if sd>0 else "lowerarm_r":0.75,"upperarm_l" if sd>0 else "upperarm_r":0.25},shine=0.10); c.side=-1 if sd<0 else 0; c.src=None
        if sd>0: c.paint=(lambda P,N,uv,c=c: look_up(p,mirror_of(c),P*[-1,1,1],N*[-1,1,1],raw))
        else: c.paint=(lambda P,N,uv,c=c: look_up(p,plainly(c),P,N,raw))
    # the skirt, all one piece, wrapped left over right
    rows=[338,346,356,370,390,418,455,500,545,590,630,660,682]; c=wrapped(p,"skirt",rows,cols=56,out=0.004,under=30,edge=(-6,-16),shine=0.09)
    # the fold of cloth under the sash, the sash, its pink edge, its cord and the drum behind
    over=["coat","skirt"]; ring(p,"tuckfold","torso",[343,345,350,357,363,366,367],44,out=0.010,over=over,shape=lambda a,t:0.004*np.sin(np.pi*np.clip(t*0.9+0.1,0,1)),bones="trunk",shine=0.09)
    ring(p,"sash","torso",[284,285,292,302,315,328,340,347,348],48,out=0.013,over=over,shape=lambda a,t:0.0035*np.sin(np.pi*np.clip(t,0,1)),bones="trunk",shine=0.42,weave=0.35,inset=3.0)
    ring(p,"sashedge","torso",[277,278,281,284,287],44,out=0.010,over=over,shape=lambda a,t:0.003*np.sin(np.pi*t)+0.002*np.sin(a*5),bones="trunk",shine=0.15)
    ring(p,"cord","torso",[312,313,316,319,320],44,out=0.004,over=["sash"],shape=lambda a,t:0.0035*np.sin(np.pi*t),bones="trunk",shine=0.25); z=lay(p,0.0,p.y(316),0.006,["sash"]); box(p,"cordknot","front",(134,308,152,325),(0.0,p.y(316),z),0,(0.036,0.030,0.016),n=(5,10),bones="trunk",shine=0.25)
    z=lay(p,0.0,p.y(312),0.004,["sash"],-1); box(p,"drum","back",(1143,264,1257,357),(0.0,p.y(310),z-0.030),180,(0.300,0.245,0.076),n=(12,26),top=0.95,edge=0.10,bones={"spine_01":0.35,"spine_02":0.65},shine=0.42,weave=0.35)
    P=np.zeros((5,13,3)); XY=np.zeros((5,13,2)); T=tree(p,["coat","skirt","sash","tuckfold"])
    for i,r in enumerate(np.linspace(350,383,5)):
        for j in range(13): u=2*j/12-1; x=-u*0.143; y=float(p.y(r)); h=T.ray_cast(Vector((x,y,-0.8)),Vector((0,0,1)),1.4)[0]; P[i,j]=[x,y,(h.z if h else -0.12)-0.012]; XY[i,j]=(1200+u*52,r-1)
    flat(p,"drumtail",P,XY,"back",facing=(0,0,-1),bones="trunk",shine=0.42,weave=0.35)
    # white split-toed socks in straw sandals
    for sd,r in((1,"legL"),(-1,"legR")):
        boot(p,"foot"+r[-1],r,sd,slot="feet",weave=0.25,shine=0.03); c=shell(p,"tabi"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd+0.002,lambda M,p:650-row(M,p),lambda M,p:row(M,p)-698],side=sd,rounds=6,out=0.001,slot="feet",shine=0.03,weave=0.25); c.paint=lambda P,N,uv: np.tile([0.80,0.79,0.78],(len(P),1))*(0.88+0.12*np.sin(P[:,1]*60+P[:,0]*40))[:,None]
    knot(p); p.ratio=0.72
    for c in p.parts: c.slot="cloth"
    return p
def mirror_of(c):
    d=copy.copy(c); d.P=c.P*[-1,1,1]; d.region="bagR"; d.side=-1; d.paint=None; return d
def plainly(c):
    d=copy.copy(c); d.paint=None; return d
def knot(p):
    """her hair, gathered at the back of the crown into one roll, a second loop of it under that, and the comb before it"""
    hd=np.asarray(Image.open(SHEETS+'shiori_head.jpg').convert('RGB')).astype(np.float32)/255; pal=hair_of(hd,[(920,110,1000,200),(1130,120,1190,180),(1080,260,1180,380)]); e=p.eyes_at(); m=0.0005656; at=lambda x,y,dx=0.0:(dx,e[1]+(297.65-y)*m,e[2]+0.0115+(x-448)*m); lock=locks(p,pal,31)
    n=11
    for k in range(n):          # the roll: up from the tie, over and down behind
        u=2*k/(n-1)-1; q=1-0.30*u*u; dx=u*0.047; c=(212,104); f=lambda a,r: at(c[0]+math.cos(math.radians(a))*r*q*1.02,c[1]-math.sin(math.radians(a))*r*q,dx*(1+0.10*math.sin(math.radians(a))))
        lock([f(-30,40),f(10,47),f(50,51),f(90,52),f(130,53),f(170,52),f(210,48),f(250,42),f(285,34)],[0.0062,0.0074,0.0078,0.0078,0.0078,0.0078,0.0076,0.0070,0.0055],6,20,1.25)
    lock([at(212,108,-0.050),at(212,103,-0.02),at(212,103,0.02),at(212,108,0.050)],[0.014,0.0270,0.0270,0.014],12,12,1.0)
    n=10
    for k in range(n):          # the loop under it
        u=2*k/(n-1)-1; q=1-0.32*u*u; dx=u*0.041; c=(140,195); f=lambda a,r: at(c[0]+math.cos(math.radians(a))*r*q,c[1]-math.sin(math.radians(a))*r*q*1.42,dx)
        lock([f(40,40),f(75,38),f(110,38),f(150,38),f(190,38),f(230,38),f(265,38),f(300,40)],[0.0058,0.0070,0.0074,0.0074,0.0074,0.0074,0.0070,0.0056],6,18,1.25)
    lock([at(150,196,-0.043),at(148,194,-0.016),at(148,194,0.016),at(150,196,0.043)],[0.014,0.0265,0.0265,0.014],12,12,1.0)
    lock([at(182,150,-0.046),at(178,146,0.0),at(182,150,0.046)],[0.0075,0.0085,0.0075],6,14,0.9)          # what ties them
    # the comb: a bent slip of wood, with the teeth in her hair
    A,B=13,7; P=np.zeros((2*B,A,3)); XY=np.zeros((2*B,A,2)); wide=0.0525
    for i in range(2*B):
        t=(i if i<B else 2*B-1-i)/(B-1); th=0.0021*(1 if i<B else -1)
        for j in range(A): u=2*j/(A-1)-1; hi=(0.0400-0.0185*u*u)*(1-t)+0.0; lo=-0.0010; y=lo+(hi-lo)*1.0 if False else (0.0400-0.0190*u*u)*(1-t); bend=-0.0165*u*u; b=np.array(at(290,104)); P[i,j]=[u*wide,b[1]+y*0.86-0.012*u*u,b[2]+y*0.52+bend+th]; XY[i,j]=(336+u*89,44+20*u*u+t*(104-44-20*u*u))
    img=hd; c=grid(p,"comb",P[::-1],None,"body",facing=None,bones={"Head":1.0},shine=0.45,weave=0.0); XYr=XY[::-1]; h_=2*B-1; w_=A-1
    c.paint=lambda P_,N_,uv: sample(img,ndimage.map_coordinates(XYr[...,0],[uv[:,1]*h_,uv[:,0]*w_],order=1),ndimage.map_coordinates(XYr[...,1],[uv[:,1]*h_,uv[:,0]*w_],order=1))
if __name__=="__main__":
    p=make(); bake(p); write(p,COSTUMES+"shiori",slots=True)
    if "quick" not in sys.argv: show(p,'/tmp/b.jpg',views=("front",90,180,-90),size=(280,700),photo=True); show(p,'/tmp/a.jpg',top=60,size=(420,470),scale=1.9/p.s,views=("front",40,90,150,180),photo=False)
