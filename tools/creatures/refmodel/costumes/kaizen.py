from paint import *
MARKS=dict(cx=(159,439.5,693,924),sole=702,eye=131,floor=50,
torso=dict(yoke=216,sure=400,front=[(172,132,188),(180,122,197),(190,108,210),(200,100,219),(216,97,222),(250,97,222),(280,97,222),(300,97,222),(320,98,221),(334,99,219),(346,96,222),(360,96,223)],
 back=[(172,412,468),(180,402,478),(190,389,491),(200,381,499),(216,377,503),(250,377,503),(280,377,503),(300,377,502),(320,378,500),(334,380,497),(346,380,499),(360,378,500)]),
belly=dict(sure=400,left=[(190,672,727),(200,664,735),(216,656,741),(240,648,742),(260,643,743),(280,640,743),(300,638,742),(320,638,740),(340,639,737),(360,640,737)],right=[(190,890,945),(200,882,953),(216,876,961),(240,874,969),(260,874,974),(280,874,977),(300,875,979),(320,877,979),(340,880,978),(360,880,977)]),
armR=dict(yoke=216,sure=400,front=[(196,86,97),(204,80,98),(216,74,98),(240,64,98),(260,58,98),(280,51,98),(300,44,98),(320,38,98),(334,34,98),(342,31,95),(351,30,92),(360,29,90),(370,29,88),(380,29,86)],
 back=[(196,503,511),(204,502,518),(216,502,525),(240,502,535),(260,502,541),(280,502,547),(300,502,553),(320,501,559),(334,501,563),(342,503,566),(351,505,568),(360,507,568),(370,509,568),(380,511,568)],
 right=[(196,886,925),(210,878,931),(230,874,935),(250,873,936),(270,874,934),(290,875,934),(310,877,935),(330,879,938),(345,882,941),(355,883,943),(364,884,943),(380,884,943)]),
armL=dict(yoke=216,sure=400,front=[(196,221,232),(204,221,238),(216,221,245),(240,221,254),(260,221,260),(280,221,267),(300,221,273),(320,221,279),(334,222,284),(342,224,287),(351,227,289),(360,229,289),(370,231,289),(380,233,289)],
 back=[(196,367,377),(204,361,377),(216,354,377),(240,344,377),(260,338,377),(280,332,377),(300,327,377),(320,320,377),(334,315,377),(342,313,376),(351,311,374),(360,311,372),(370,311,370),(380,311,368)],
 left=[(196,690,728),(210,684,736),(230,680,741),(250,679,742),(270,681,743),(290,682,742),(310,680,740),(330,677,738),(345,673,735),(355,671,734),(364,671,733),(380,671,732)]),
collar=dict(sure=400,front=[(158,142,176),(166,137,181),(174,130,189),(182,131,188),(190,134,184)],back=[(158,420,460),(166,417,463),(174,411,469),(182,411,469),(190,414,466)],left=[(158,693,713),(166,689,717),(174,683,721),(182,684,720),(190,687,718)],right=[(158,900,921),(166,896,926),(174,893,932),(182,894,931),(190,896,928)]),
legR=dict(ankle=652,front=[(350,96,159),(380,91,159),(400,87,159),(420,84,159),(440,83,159),(460,80,159),(480,77,158),(500,74,155),(520,72,153),(535,69,152),(543,71,152),(551,76,149),(558,85,141),(563,86,131),(580,84,131),(600,88,127),(620,89,122),(640,90,118),(655,89,119),(668,86,120),(680,76,120),(690,69,118),(698,68,111),(702,74,105)],
 back=[(350,440,500),(380,440,505),(400,440,509),(420,440,512),(440,440,514),(460,440,516),(480,441,519),(500,443,521),(520,445,525),(535,446,529),(543,448,528),(551,452,521),(558,462,514),(563,467,513),(580,468,514),(600,470,512),(620,475,511),(640,479,509),(655,478,509),(670,477,520),(685,478,526),(695,480,522),(702,487,503)],
 right=[(350,884,975),(380,873,977),(400,873,977),(440,873,977),(480,875,977),(500,876,976),(520,873,973),(535,870,969),(543,871,966),(551,876,959),(558,884,949),(563,885,942),(580,881,937),(600,883,931),(620,886,925),(640,888,922),(655,889,922),(666,881,926),(675,880,936),(685,880,955),(692,881,970),(698,884,970),(702,893,965)]),
legL=dict(ankle=652,front=[(350,159,222),(380,159,227),(400,159,231),(420,159,234),(440,159,235),(460,159,238),(480,160,240),(500,163,242),(520,164,245),(535,165,248),(543,166,247),(551,169,240),(558,177,234),(563,186,233),(580,187,232),(600,191,232),(620,196,231),(640,199,229),(655,198,230),(668,199,232),(680,198,241),(690,200,250),(698,203,250),(702,212,245)],
 back=[(350,379,440),(380,374,440),(400,369,440),(420,366,440),(440,365,440),(460,363,440),(480,360,439),(500,357,436),(520,353,434),(535,349,433),(543,351,431),(551,357,427),(558,365,418),(563,366,411),(580,366,411),(600,367,409),(620,369,404),(640,370,400),(655,369,399),(670,356,400),(685,353,401),(695,358,400),(702,377,396)],
 left=[(350,640,736),(380,641,742),(400,641,742),(440,641,741),(480,643,741),(500,644,740),(520,647,742),(535,650,745),(543,652,744),(551,656,739),(558,665,733),(563,674,732),(580,680,735),(600,688,734),(620,692,731),(640,695,731),(655,697,731),(666,692,736),(675,682,737),(685,655,737),(690,648,737),(697,647,736),(702,650,733)]))
def mirrored(im,rect,w,h,seed=2):
    """a big piece of cloth out of a small plain one"""
    x0,y0,x1,y1=rect; t=im[y0:y1,x0:x1].astype(np.float32); t=np.concatenate([t,t[:,::-1]],1); t=np.concatenate([t,t[::-1]],0); t=np.tile(t,(h//t.shape[0]+1,w//t.shape[1]+1,1))[:h,:w]; g=np.random.default_rng(seed); low=cv2.resize(g.normal(1,0.05,(5,5)).astype(np.float32),(w,h),interpolation=cv2.INTER_CUBIC)[...,None]; return np.clip(t*low,0,255)
def paste(p,x0,y0,x1,y1,patch,soft=6):
    m=np.zeros((y1-y0,x1-x0),np.float32); m[soft//2:-(soft//2),soft//2:-(soft//2)]=1; m=cv2.GaussianBlur(m,(0,0),soft/2.5)[...,None]
    for im in(p.clean,p.img): im[y0:y1,x0:x1]=np.clip(patch*m+im[y0:y1,x0:x1]*(1-m),0,255).astype(np.uint8)
def make():
    p=Person("kaizen","male",MARKS); R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); s=p.s; rng=np.random.default_rng(5)
    # what hangs in front of the clothes is painted over: it is made as pieces of its own
    raw=p.img.copy(); p.raw0=raw
    for x0,y0,x1,y1,dx,dy in [(168,268,190,292,22,2),(176,284,200,306,21,0),(186,300,212,322,-24,-4),(190,314,222,340,-34,-6),(76,350,114,418,2,72),(214,362,242,414,-22,72),(140,360,184,414,2,60),(208,360,222,412,-16,64)]: p._clone(x0,y0,x1,y1,dx,dy)
    p.img[:]=p.clean
    blue=mirrored(raw,(62,246,92,332),148,178); paste(p,366,152,514,330,blue); cloth_=mirrored(raw,(62,246,92,332),220,200)
    def unstraw(im):
        for x0,x1,y1 in((340,540,340),(724,800,340),(808,886,340),(30,111,204),(207,290,204)):
            a=raw[146:y1,x0:x1].astype(int); m=((a[...,0]-a[...,2]>14)&(a.max(2)>36)).astype(np.uint8); m=cv2.morphologyEx(m,cv2.MORPH_OPEN,np.ones((2,2),np.uint8)); m=cv2.dilate(m,np.ones((9,9),np.uint8)).astype(np.float32); m=cv2.GaussianBlur(m,(0,0),1.6)[...,None]
            q=im[146:y1,x0:x1]; q[:]=np.clip(cloth_[:q.shape[0],:q.shape[1]]*m+q*(1-m),0,255).astype(np.uint8)
    unstraw(p.clean); unstraw(p.img)
    for x0,y0,x1,y1,dx,dy in [(654,354,732,446,4,88),(698,366,750,450,-26,86),(904,356,966,446,2,86),(890,372,924,432,46,64),(640,306,670,348,14,-46)]: p._clone(x0,y0,x1,y1,dx,dy)
    p.img[:]=p.clean
    def hem(M,p):
        """the wide sleeve's end: lower at the inside and behind"""
        r=row(M,p); o=np.zeros(len(r))
        for sd,k in((1,"_l"),(-1,"_r")):
            a,b=p.J["lowerarm"+k],p.J["hand"+k]; t=(M["P"][:,1]-a[1])/(b[1]-a[1]); cx,cz=a[0]+(b[0]-a[0])*t,a[2]+(b[2]-a[2])*t; m=M["P"][:,0]*sd>0; o=np.where(m,-12*np.clip((np.abs(M["P"][:,0])-np.abs(cx))/0.042,-1,1)-7*np.clip((M["P"][:,2]-cz)/0.042,-1,1),o)
        return r-(364+o)
    hands(p,lambda M:np.maximum((322-p.row(M["P"][:,1]))*0.01,0.6-M["both"]),[(52,366,66,394),(250,372,266,392)],shine=0.35,weave=0.0)
    c0=jacket(p,"coat",[lambda M,p:np.where(M["both"]>0.6,hem(M,p),row(M,p)-352),throat],rounds=22,out=0.006,fade=(196,232),shine=0.06,inset=2.0)
    m0=len(c0.P); lip(p,c0,0.018); c0.subs=[(q,np.r_[w,w[c0.twin[1]]]) for q,w in c0.subs]
    over_neck(p,c0,left=[(192,180),(184,204),(170,232)],right=[(127,180),(135,205),(146,236)])
    # the collar, crossed left over right, and the shirt's edge inside it
    c0.tone=bare_throat(p,184,(154,186,164,196)); eri(p,"collar",c0,(172,157),[(192,180),(184,204),(170,232),(152,266),(134,302),(119,338)],[(127,180),(135,205),(146,236),(160,264),(172,288)],14,strip(raw,[(184,206),(170,232),(153,264)],14,170,26),shine=0.06)
    # hakama, tied under the knee; shins wrapped; straw sandals
    for sd,r in((1,"legL"),(-1,"legR")):
        c=shell(p,"hakama"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:350-row(M,p),lambda M,p:row(M,p)-561,lambda M,p:M["both"]-0.3],side=sd,rounds=20,rims=0,out=0.002,slot="legs",shine=0.05)
        shell(p,"shin"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd+0.002,lambda M,p:548-row(M,p),lambda M,p:row(M,p)-664],side=sd,rounds=10,out=0.001,slot="feet",shine=0.06); boot(p,"foot"+r[-1],r,sd,slot="feet",weave=0.0,shine=0.18)
    # the belt, its knot, and what hangs from it
    over=["coat","hakamaL","hakamaR"]; g=ring(p,"obi","torso",[334,335,340,346,352,358,362,363],40,out=0.007,over=over,shape=lambda a,t:0.004*np.sin(t*19)*np.sin(np.pi*np.clip(t,0,1))+0.003*np.sin(a*3+t*6),bones="trunk",shine=0.08)
    z=lay(p,0.0,p.y(357),0.006,["obi"]); q=box(p,"knot","front",(138,348,182,367),(0.0,p.y(357),z),0,(0.120,0.050,0.034),n=(6,16),bones="trunk",shine=0.08); 
    band(p,"end1",[("front",171,361),("front",174,384),("front",176,410)],8,over+["obi"],out=0.009,cols=2,bones="skirt",shine=0.08,weave=1.0); band(p,"end2",[("front",212,362),("front",215,384),("front",217,406)],6,over+["obi"],out=0.009,cols=2,bones="skirt",shine=0.08,weave=1.0)
    hip=dict(pelvis=0.8,thigh_r=0.2); q=box(p,"pouch","front",(77,366,112,413),((94-159)*s-0.012,p.y(389),0.085),-38,(0.108,0.150,0.090),n=(10,20),top=0.42,edge=0.12,bones=hip,shine=0.06)
    band(p,"pouchneck",[("front",92,342),("front",96,356),("front",94,372)],9,over+["obi","pouch"],out=0.006,cols=2,bones="trunk",shine=0.08,weave=1.0)
    # the sword through the belt: what stays, and what comes away when he draws it
    hipl=dict(pelvis=0.85,thigh_l=0.15); f=lambda x:np.interp(x,[590,650,803],[0.050,0.142,0.318])
    rod(p,"scabbard","left",(655,336),(803,490),6.0,5.2,f(655),f(803),flatten=0.62,n=9,cols=10,bones=hipl,shine=0.55,weave=0.0)
    rod(p,"grip","left",(589,281),(645,327),5.4,5.0,f(589),f(645),flatten=0.72,n=7,cols=10,slot="hilt",bones=hipl,shine=0.25,weave=0.0); rod(p,"guard","left",(646,328),(651,332),13.0,13.0,f(646),f(651),n=2,cols=16,slot="hilt",bones=hipl,shine=0.6,metal=0.85,weave=0.0)
    # the straw hat on his back, and its cord
    N,C=11,34; P=np.zeros((N*2-1,C+1,3)); XY=np.zeros((N*2-1,C+1,2)); zr,za=(693-746)*s,(693-783)*s; rr=80*s; cy=p.y(234); tilt=math.radians(-3)
    for i in range(N*2-1):
        k=i/(N-1) if i<N else 1-(i-N+1)/(N-1); inner=i>=N
        for j in range(C+1):
            a=2*math.pi*j/C; r=max(k,0.015); wob=1+0.012*math.sin(a*5)*k; x=math.sin(a)*rr*r*wob; y=math.cos(a)*rr*r*wob; z=za+(zr-za)*k**0.92+(0.011 if inner else 0.0)*(0.3+0.7*(1-k)); P[i,j]=[x,cy+y*math.cos(tilt)-z*0,z+y*math.sin(tilt)]; XY[i,j]=(439.5-x/s*0.975,237-y/s*0.975)
    h=flat(p,"hat",P,XY,"back",slot="hat",facing=None,bones={"spine_03":1.0},shine=0.10,weave=0.0); h.own=None; hat=(raw[150:324,350:530].astype(np.float32)/255); uv=np.stack([(XY[...,0]-350)/180,(XY[...,1]-150)/174],2).reshape(-1,2); dark=np.repeat((np.arange(N*2-1)>=N),C+1)
    def straw(P_,N_,uv_,hat=hat,grid_=XY.reshape(N*2-1,C+1,2)):
        i=np.clip(uv_[:,1]*(N*2-2),0,N*2-2); j=np.clip(uv_[:,0]*C,0,C); u=ndimage.map_coordinates(grid_[...,0],[i,j],order=1); v=ndimage.map_coordinates(grid_[...,1],[i,j],order=1); q=sample(hat,u-350,v-150); return q*np.where(i>N-1+0.3,0.55,1.0)[:,None]
    h.paint=straw
    for k,(a,b) in enumerate((((112,186),(156,207)),((206,186),(162,207)))): band(p,"cord%d"%k,[("front",*a),("front",(a[0]+b[0])/2,(a[1]+b[1])/2+3),("front",*b)],3.4,["coat","collar"],out=0.007,cols=2,slot="hat",bones="trunk",shine=0.1,weave=0.0)
    for k,(a,b) in enumerate((((157,206),(151,231)),((162,206),(169,229)))): band(p,"cordend%d"%k,[("front",*a),("front",*b)],3.6,["coat","collar"],out=0.006,cols=2,slot="hat",bones="trunk",shine=0.1,weave=0.0)
    p.img[:]=raw; unstraw(p.img)        # (sleeves and what is tied on are painted from this one)
    # his hair, tied up: a loop and some strands that got away
    pal=hair_colours(p,[(134,84,184,100),(668,86,706,110)],warm=-1.0,view_img=raw)*np.array([1.0,0.97,0.94]); bun(p,pal)
    for c in p.parts:
        if c.slot not in("hilt","hat"): c.slot="cloth"
    return p
def tube(path,r,sides=6,flat_=0.75):
    L=np.array(path,float); D=np.gradient(L,axis=0); D/=np.maximum(np.linalg.norm(D,axis=1,keepdims=True),1e-9); up=np.array([0.31,0.12,0.94]); A=np.cross(D,up); A/=np.linalg.norm(A,axis=1,keepdims=True); B=np.cross(A,D); q=np.linspace(0,2*np.pi,sides+1); r=np.asarray(r,float); return L[:,None]+A[:,None]*np.cos(q)[None,:,None]*r[:,None,None]+B[:,None]*np.sin(q)[None,:,None]*r[:,None,None]*flat_
def bun(p,pal):
    from scipy.interpolate import PchipInterpolator as Pc
    H=lambda n: rigid(p,n,Head=1.0); g=np.random.default_rng(3); y=lambda r:p.y(r); z=lambda c:(693-c)*p.s; k=0
    def lock(pts,r,sides=6,n=12,f=0.75):
        nonlocal k; t=np.linspace(0,1,len(pts)); T=np.linspace(0,1,n); Q=np.stack([Pc(t,np.array(pts,float)[:,i])(T) for i in range(3)],1); P=tube(Q,np.interp(T,np.linspace(0,1,len(r)),r),sides,f); strand(p,"lock%d"%k,P,pal,"hair",H(P.shape[0]*P.shape[1]),11+k,shine=0.42,weave=0.0); k+=1
    ty,tz=y(97),z(713)
    # out from the tie, up and over, and back in under itself
    # a full knot: one turn round, and a second inside it
    for dx,w in((-0.021,0.017),(0.0,0.021),(0.021,0.017)):
        lock([(dx*0.35,ty-0.012,tz+0.020),(dx*0.6,ty+0.018,tz-0.012),(dx*1.1,y(82),z(722)),(dx*1.2,y(85),z(732)),(dx*1.05,y(95),z(734)),(dx*0.7,y(102),z(727)),(dx*0.3,y(99),z(719))],[0.010,0.014,w,w*1.05,w,w*0.85,0.008],7,16,0.9)
        lock([(dx*0.5,y(97),z(715)),(dx*0.8,y(89),z(719)),(dx,y(88),z(726)),(dx,y(95),z(728)),(dx*0.6,y(97),z(721))],[0.010,w*0.95,w*0.95,w*0.9,0.008],6,10,0.95)
    lock([(-0.024,ty-0.010,tz+0.006),(-0.010,ty+0.012,tz-0.002),(0.012,ty+0.012,tz-0.002),(0.024,ty-0.008,tz+0.006)],[0.006,0.0075,0.0075,0.006],6,8,1.0)      # what it is tied with
    for a in [((0.004,y(88),z(716)),(0.010,y(82),z(714)),(0.018,y(82),z(709))),((-0.006,y(86),z(722)),(-0.012,y(81),z(727)),(-0.019,y(83),z(733))),((0.012,y(100),z(720)),(0.020,y(112),z(724)),(0.024,y(124),z(729))),((-0.012,y(102),z(719)),(-0.022,y(115),z(723)),(-0.028,y(130),z(730))),((0.0,y(104),z(722)),(0.004,y(114),z(728)),(-0.004,y(118),z(736))),((0.018,y(86),z(733)),(0.026,y(94),z(740)),(0.030,y(104),z(740))),((-0.018,y(88),z(734)),(-0.026,y(97),z(740)),(-0.030,y(107),z(738)))]:
        lock(a,[0.0032,0.0022,0.0004],5,7)
    for sd in(1,-1):            # strands at the temples, on his cheek, and at the nape
        lock(beside(p,sd,[(58,99,0.001),(60,108,0.003),(64,120,0.004),(68,133,0.006),(72,146,0.010)]),[0.0022,0.0026,0.0022,0.0016,0.0004],5,12); lock(beside(p,sd,[(84,96,0.001),(80,112,0.004),(80,128,0.007),(82,142,0.010),(84,154,0.012)]),[0.0030,0.0036,0.0030,0.0018,0.0004],5,12)
        lock([(sd*0.040,y(143),z(712)),(sd*0.046,y(156),z(720)),(sd*0.044,y(168),z(719))],[0.0065,0.0042,0.0006],5,8)
if __name__=="__main__":
    p=make(); bake(p); write(p,COSTUMES+"kaizen",slots=True)
    if "quick" in sys.argv: sys.exit()
    show(p,'/tmp/a.jpg',top=60,size=(300,400),scale=1.15/p.s,views=("front",40,90,180)); show(p,'/tmp/b.jpg',views=("front",40,90,140,180,-90,-40),size=(300,660),photo=False)
