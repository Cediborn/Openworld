"""Osei of Kwaeso, the twin who shoots first: a leather vest over kente, its tails behind and at his left, crossed straps,
three strings of beads, wound forearms, a knife, a quiver, a bag, patched trousers tied in at the ankle, sandals; and his long
rifle on his back (slot "rifle": the game takes it off when he has it in his hands).   python osei.py [quick]"""
from paint import *
from kaizen import tube,mirrored,paste
from asare import chain,bare
import copy, asare
MARKS=copy.deepcopy(asare.MARKS); MARKS.pop("belly"); MARKS.update(sole=720,eye=113.5,floor=52,
vest=dict(yoke=212,front=[(160,132,188),(168,120,201),(176,102,216),(184,90,231),(192,91,231),(200,92,230),(216,94,228),(232,95,227),(248,96,226),(264,96,225),(280,95,225),(296,97,221),(312,100,221),(322,100,221),(332,100,221),(348,98,224)],
 back=[(160,408,466),(168,390,482),(176,374,498),(184,364,508),(200,365,506),(216,367,504),(232,369,503),(248,370,502),(264,372,501),(280,372,500),(296,375,498),(312,374,498),(322,376,496),(332,376,496),(348,374,499)],
 left=[(172,668,722),(180,664,730),(190,660,734),(200,655,737),(216,648,740),(232,642,742),(248,640,742),(264,636,740),(280,634,738),(296,632,733),(312,631,729),(322,631,727),(332,634,726),(348,632,728)],
 right=[(172,886,940),(180,880,945),(190,876,950),(200,871,955),(216,868,961),(232,867,967),(248,867,970),(264,869,974),(280,871,976),(296,875,978),(312,878,979),(322,882,979),(332,883,977),(348,884,979)]),
skirt=dict(front=[(340,98,223),(356,98,226),(366,99,227),(380,97,229),(400,94,232),(422,90,233)],back=[(340,374,498),(356,372,502),(366,370,503),(380,369,504),(400,367,504),(422,364,506)],
 left=[(340,632,726),(356,630,729),(366,630,732),(380,630,735),(400,629,738),(414,628,741),(422,628,738)],right=[(340,882,979),(356,878,980),(366,875,980),(380,872,980),(400,868,981),(414,866,981),(422,869,981)]),
armR=dict(yoke=212,front=[(200,75,84),(216,69,86),(232,68,92),(248,65,96),(264,60,96),(280,58,91),(296,52,85),(312,47,82),(328,43,79),(344,41,76),(360,40,69),(376,38,63),(384,37,63),(392,36,62)],back=[(200,514,523),(216,512,529),(232,508,530),(248,502,533),(264,502,537),(280,506,538),(296,511,544),(312,513,548),(328,517,553),(344,520,555),(360,525,555),(376,532,556),(392,533,558)],
 right=[(200,877,931),(216,874,937),(240,880,925),(260,880,922),(280,880,920),(300,884,917),(320,886,921),(328,889,926),(340,891,928),(360,898,935),(380,908,940),(395,914,944)]),
armL=dict(yoke=212,front=[(200,240,246),(216,238,253),(232,233,253),(248,227,255),(264,225,259),(280,229,262),(296,235,267),(312,237,271),(328,240,276),(344,243,277),(360,249,277),(376,255,279),(384,256,279),(392,255,280)],back=[(200,349,356),(216,344,361),(232,343,366),(248,339,370),(264,335,371),(280,333,366),(296,328,361),(312,324,358),(328,320,355),(344,319,352),(360,319,347),(376,318,343),(392,317,342)],
 left=[(200,681,728),(216,676,733),(240,680,731),(260,685,731),(280,688,729),(300,692,726),(320,688,726),(328,684,722),(340,680,719),(360,672,712),(380,664,702),(395,661,693)]),
legR=dict(ankle=668,front=[(350,98,160),(400,92,160),(424,88,160),(440,87,160),(460,87,158),(472,88,155),(488,86,152),(504,86,147),(520,88,144),(536,86,139),(552,86,134),(568,83,134),(584,82,135),(600,84,133),(616,80,131),(628,84,128),(636,89,123),(648,90,120),(664,90,120),(676,84,120),(690,78,121),(700,66,120),(712,64,109),(720,74,100)],
 back=[(350,437,500),(424,437,506),(440,438,508),(460,440,508),(472,442,508),(488,444,509),(504,449,508),(520,452,507),(536,456,507),(552,461,509),(568,460,512),(584,461,513),(600,461,512),(616,467,514),(628,466,512),(636,472,508),(648,475,507),(664,478,507),(680,478,511),(696,476,525),(712,475,510)],
 right=[(350,883,979),(400,880,975),(424,882,972),(440,887,967),(456,888,965),(472,889,963),(488,889,961),(504,892,959),(520,888,958),(536,888,954),(552,883,948),(568,880,941),(584,879,939),(600,878,937),(616,881,935),(626,878,931),(636,883,928),(648,884,927),(664,884,926),(676,882,932),(690,880,948),(700,879,962),(712,878,980),(719,884,978)]),
legL=dict(ankle=668,front=[(350,160,224),(400,160,230),(424,160,233),(440,160,234),(460,162,235),(472,167,235),(488,169,234),(504,174,235),(520,176,232),(536,180,234),(552,185,233),(568,185,235),(584,185,237),(600,187,236),(616,189,239),(628,192,236),(636,197,231),(648,199,229),(664,200,231),(676,200,236),(690,199,243),(700,198,252),(712,211,255),(720,220,247)],
 back=[(350,376,437),(424,364,437),(440,364,436),(460,363,434),(472,364,430),(488,362,427),(504,363,423),(520,364,420),(536,364,415),(552,362,411),(568,360,410),(584,358,411),(600,360,409),(616,356,404),(628,360,405),(636,363,400),(648,364,396),(664,364,394),(680,360,393),(696,347,395),(712,361,395)],
 left=[(350,630,726),(400,636,730),(424,640,725),(440,642,721),(456,644,721),(472,646,719),(488,650,718),(504,652,717),(520,654,721),(536,657,720),(552,662,726),(568,669,728),(584,671,729),(600,673,729),(616,675,729),(626,680,731),(636,685,727),(648,688,725),(664,687,725),(676,682,728),(690,664,730),(700,652,731),(712,628,731),(719,632,725)]))
RIFLE=[(341,104,15,0),(345,113,21,0),(356,138,17.5,0),(368,157,12.5,0),(378,171,8.5,0),(389,187,8.0,0),(402,205,9.5,0),(417,229,10,0),(432,255,8.8,0),(450,290,8.2,0),(468,325,8.0,0),(486,362,7.4,0),(503,400,6.8,0),(513,424,6.6,0),(521,445,5.2,0),(531,480,4.6,0)]
def make():
    p=Person("osei","male",MARKS); R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); s=p.s; raw=p.img.copy(); p.raw0=raw; rng=np.random.default_rng(6)
    # cloth and leather where his arms and his things hang before them
    hide=mirrored(raw,(378,227,408,260),130,240,3); tail=mirrored(raw,(398,374,440,416),130,60,4); belt=mirrored(raw,(404,330,440,373),120,43,5)
    for y in range(166,408,12):          # the rifle, off his back
        x=int(np.interp(y+7,[c[1] for c in RIFLE],[c[0] for c in RIFLE])); w_=36 if y<246 else 22; a,b=max(x-w_,366),min(x+w_,505); q=hide[(y-166)%200:] if y<322 else belt[min(max(y-330,0),27):] if y<362 else tail[(y-362)%40:]; paste(p,a,y-2,b,y+14,q[:16,:b-a])
    paste(p,352,372,396,421,tail[:49,:44]); paste(p,352,330,396,373,belt[:43,:44]); paste(p,440,330,506,373,belt[:43,:66]); paste(p,440,374,507,421,tail[:47,:67])
    paste(p,678,190,742,328,hide[:138,:64]); paste(p,866,190,942,328,hide[:138,:76]); paste(p,640,330,734,373,belt[:43,:94]); paste(p,876,330,950,373,belt[:43,:74]); paste(p,640,374,744,421,tail[:47,:104]); paste(p,864,374,952,421,tail[:47,:88])
    for x0,y0,x1,y1,dx,dy in [(122,368,142,426,22,0),(188,378,203,424,14,0),(206,374,222,424,-16,0),(220,374,240,424,-16,0),(218,424,240,474,-26,0),(82,424,100,478,18,0),(122,424,142,452,-24,0),(190,424,203,464,16,0),(672,421,702,494,24,0),(644,421,676,494,27,0),(902,421,964,484,0,62)]: p._clone(x0,y0,x1,y1,dx,dy)
    p.img[330:373,206:226]=p.img[330:373,180:200]; p.clean[330:373,206:226]=p.clean[330:373,180:200]
    bare(p,[(48,280,76,320),(244,280,266,320)],lambda M: 0.10-M["both"])
    # kente, and the vest over it
    fray=lambda M: 0.0020*np.sin(M["R"][:,2]*260)+0.0015*np.sin(M["R"][:,1]*310); arm_=lambda w,k: (lambda M,p:np.abs(R(M)[:,0])-(w-k*step(1.47,1.37,R(M)[:,1])+fray(M)))
    c=shell(p,"kente","torso",[arm_(0.205,0.022),lambda M,p:row(M,p)-346,lambda M,p:M["hw"]-0.52],rounds=20,under=lambda M:0.008-0.003*step(1.44,1.50,R(M)[:,1]),shine=0.05,inset=2.5); clear(p,c,0.0045,(150,262)); lip(p,c,0.010); still(p,c,0.55)
    open_=panels(p,[(150,132),(190,133),(215,135),(240,134),(270,134),(300,135),(346,135)],[(150,188),(190,187),(215,187),(240,187),(270,186),(300,185),(346,186)])
    v=shell(p,"vest","vest",[lambda M,p:np.abs(R(M)[:,0])-(0.176+0.020*step(1.47,1.38,R(M)[:,1])),open_,lambda M,p:row(M,p)-346,lambda M,p:M["hw"]-0.30],rounds=20,under=lambda M:0.017-0.006*step(0.14,0.18,np.abs(R(M)[:,0]))*step(1.40,1.45,R(M)[:,1]),shine=0.34,inset=3.0,weave=0.0,slot="vest"); clear(p,v,0.008,(140,262)); over_(p,v,"kente",0.005); lip(p,v,0.012); still(p,v,0.55)
    # trousers, tied in under the calf; ankles wound; sandals
    for sd,r in((1,"legL"),(-1,"legR")):
        shell(p,"trouser"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:352-row(M,p),lambda M,p:row(M,p)-633,lambda M,p:M["both"]-0.3],side=sd,rounds=16,rims=0,out=0.003,slot="legs",shine=0.06)
        shell(p,"wound"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd+0.002,lambda M,p:626-row(M,p),lambda M,p:row(M,p)-674],side=sd,rounds=8,out=0.004,slot="feet",shine=0.18,weave=0.4); boot(p,"foot"+r[-1],r,sd,top=0.120,slot="feet",weave=0.0,shine=0.28)
    # below the belt: kente in front, leather at his left and behind
    n=64; over=["kente","vest","trouserL","trouserR"]; g=ring(p,"x","skirt",[343,350,360,372,385,398,410,419],n,out=0.006,over=over,shape=lambda a,t:0.003*np.sin(a*6+0.8)*t+0.003*t,raw=True); g=ndimage.gaussian_filter(g,(0.5,0.8,0),mode=("nearest","wrap","nearest")); g[-1,:,1]+=0.004*np.sin(np.arange(n+1)*2.4); c=grid(p,"tails",roll(g,0.006,rows=1),"skirt",facing=None,closed=True,bones="skirt",shine=lambda q,P: np.where(np.abs(P[:,0])*0+q.max(1)-q.min(1)>0.24,0.06,0.28),weave=0.5)
    # belts: two, one over another, and what is on them
    over=["kente","vest","tails"]; g=ring(p,"x","torso",[326,327,331,337,343,350,357,364,370,371],48,out=0.004,over=over,shape=lambda a,t:0.007*np.sin(np.pi*np.clip(t*0.96+0.02,0,1))**0.4+0.0018*np.sin(t*18),raw=True); grid(p,"belts",roll(g,0.012),"torso",facing=None,closed=True,bones="trunk",shine=0.36,weave=0.0)
    x=(133-160.5)*s; z=lay(p,x,p.y(352),0.004,["belts"]); c=hoop(p,"buckle","front",(133,351),8.0,1.4,z+0.004,bones="trunk",shine=0.6,metal=0.8,weave=0.0); c.paint=lambda P,N,uv: np.array([0.36,0.28,0.16])*(0.8+0.4*np.clip(N[:,2],0,1))[:,None]
    band(p,"tongue",[("front",134,362),("front",131,400),("front",130,446)],12.5,["belts","tails","trouserL","trouserR"],out=0.009,cols=2,bones="skirt",shine=0.35,weave=0.0,slot="cloth")
    ring_=lambda nm,c_,r_: None
    # the straps, crossed on his chest and on his back
    for k,l in enumerate(([("front",101,308),("front",130,279),("front",160,250),("front",186,212),("front",206,176),("front",208,168)],[("front",221,308),("front",190,279),("front",160,250),("front",134,212),("front",114,176),("front",112,168)],[("back",378,308),("back",404,284),("back",430,260),("back",447,236),("back",463,208),("back",480,172)],[("back",496,304),("back",470,280),("back",444,254),("back",420,214),("back",398,178)])):
        band(p,"strap%d"%k,l,10.5,["vest","kente"],out=0.006,cols=2,bones="trunk",shine=0.34,weave=0.0,slot="vest"); c=p.parts[-1]; tex=strip(raw,[(108,302),(130,279),(152,257)],9,120,18).astype(np.float32); c.XY=None; c.paint=lambda P,N,uv,tex=tex: sample(tex,np.mod(uv[:,1]*2.0,1)*119,uv[:,0]*17)
    # wound forearms, beads at the wrist
    for sd,r in((1,"armL"),(-1,"armR")):
        c=shell(p,"bracer"+r[-1],r,[lambda M,p,sd=sd:0.20-R(M)[:,0]*sd,lambda M,p:325-row(M,p),lambda M,p:row(M,p)-385],side=sd,rounds=6,out=0.003,slot="cloth",shine=0.14,weave=0.6,inset=2.5); lip(p,c,0.006)
    wood=[(0.36,0.23,0.13),(0.62,0.42,0.18),(0.74,0.66,0.50),(0.40,0.12,0.10),(0.20,0.28,0.42),(0.28,0.16,0.10),(0.66,0.36,0.14)]
    def round_(name,sd,rw,out,n,r,seed):
        m=p.arm[1 if sd>0 else -1]>0.6; Y=p.y(rw); V=p.Q[m&(np.abs(p.Q[:,1]-Y)<0.012)]; c_=np.array([(V[:,0].max()+V[:,0].min())/2,Y,(V[:,2].max()+V[:,2].min())/2]); h=np.array([(V[:,0].max()-V[:,0].min())/2+out,0,(V[:,2].max()-V[:,2].min())/2+out]); a=np.linspace(0,2*np.pi,25); chain(p,name,[c_+np.array([math.sin(t)*h[0],0.003*math.sin(t*2+seed),math.cos(t)*h[2]]) for t in a],r,n,"extra",wood,seed,bones={"lowerarm_l" if sd>0 else "lowerarm_r":1.0})
    for sd in(1,-1):
        for k,(rw,o) in enumerate(((386,0.006),(392,0.006))): round_("beads%d%d"%(sd,k),sd,rw,o,20,0.0044,k*3+sd+4)
    # three strings of beads round his neck
    T=bust(p)
    def string(name,front,back,r,n,seed,pal):
        L=[]
        for x_,y_ in front: L.append((( x_-160.5)*s,float(p.y(y_)),lay(p,(x_-160.5)*s,float(p.y(y_)),r+0.003,["vest","kente","strap0","strap1"])))
        q0,q1=np.array(L[0]),np.array(L[-1]); c_=np.array([0,0,p.J["neck_01"][2]]); mid=[]
        for t in np.linspace(0,1,9)[1:-1]:
            a0,a1=math.atan2(q1[0],q1[2]-c_[2]),math.atan2(q0[0],q0[2]-c_[2])+2*math.pi; a=a0+(a1-a0)*t; y=float(p.y(back))*math.sin(math.pi*t)+q0[1]*(1-math.sin(math.pi*t)); d=Vector((math.sin(a),0,math.cos(a))); o=Vector((0,y,c_[2])); h=T.ray_cast(o+d*0.25,-d,0.25); h2=tree(p,["vest","kente"]).ray_cast(o+d*0.25,-d,0.25); rr=max([0.25-u[3] for u in(h,h2) if u[0] is not None] or [0.07])+r+0.002; mid.append(tuple(o+d*rr))
        chain(p,name,L+mid+[L[0]],r,n,"vest",pal,seed,bones={"spine_03":1.0})
    string("long",[(131,170),(131,188),(135,208),(143,228),(152,240),(160,245),(168,240),(177,228),(185,208),(189,188),(189,170)],158,0.0062,54,3,wood+[(0.80,0.76,0.66),(0.80,0.76,0.66)])
    string("middle",[(138,168),(139,186),(143,204),(150,218),(160,225),(170,218),(177,204),(181,186),(182,168)],157,0.0046,58,5,[(0.62,0.42,0.18),(0.70,0.52,0.24),(0.45,0.16,0.10),(0.55,0.30,0.12)])
    z=lay(p,0,p.y(246),0.010,["vest","kente","strap0","strap1"]); c=ball(p,"cowrie","front",(160,246),5.6,z,squash=0.6,bones={"spine_03":1.0},slot="vest",shine=0.6,weave=0.0); c.P[:,1]=p.y(246)+(c.P[:,1]-p.y(246))*0.62; c.paint=lambda P,N,uv: np.array([0.82,0.79,0.72])*(1-0.6*np.exp(-((P[:,1]-p.y(246))/0.0014)**2)*(np.abs(P[:,0])<0.011))[:,None]
    # the knife at his left hip
    hip=dict(pelvis=0.75,thigh_l=0.25); zf=lay(p,(224-160.5)*s,p.y(380),0.016,["belts","tails","trouserL"]); p.img[:]=raw
    rod(p,"sheath","front",(224,378),(251,487),10.0,5.5,zf,zf-0.030,flatten=0.42,n=8,cols=10,bones=hip,shine=0.32,weave=0.0); rod(p,"haft","front",(209,337),(221,372),5.0,4.4,zf+0.010,zf+0.002,flatten=0.75,n=7,cols=9,bones=hip,shine=0.5,weave=0.0); rod(p,"guard","front",(214,381),(232,374),2.6,2.6,zf+0.004,zf+0.004,flatten=1.6,n=3,cols=8,bones=hip,shine=0.6,metal=0.7,weave=0.0)
    # the bag behind it
    c=box(p,"bag","back",(355,357,388,404),((436.5-371)*s+0.006,p.y(380),-0.085),148,(0.108,0.140,0.066),tilt=4,edge=0.16,top=0.80,bones=dict(pelvis=0.85,thigh_l=0.15),shine=0.36,weave=0.0)
    # the quiver at his right hip, and its arrows
    hipr=dict(pelvis=0.75,thigh_r=0.25); xq=lambda y: np.interp(y,[380,474],[86,80]); zq=0.052; rod(p,"quiver","front",(86.5,380),(81,473),10.5,8.0,zq,zq+0.026,flatten=0.86,n=9,cols=12,bones=hipr,shine=0.38,weave=0.0)
    for k,(x_,dz) in enumerate(((79,0.010),(84,-0.010),(88.5,0.012),(93,-0.006),(86,0.0))):
        c=rod(p,"shaft%d"%k,"front",(x_+(86.5-x_)*0.5,388),(x_,349+k%3*2),0.9,0.8,zq+dz*0.6,zq+dz,n=3,cols=5,bones=hipr,shine=0.2,weave=0.0)
        for q in(0,1):          # its feathers
            P=np.zeros((5,3,3)); a=(0.4+q*1.6+k*0.7)
            for i,t in enumerate(np.linspace(0,1,5)):
                y=352+k%3*2+t*22; w=0.0085*math.sin(math.pi*min(t*0.8+0.12,1)); ctr=np.array([(x_+(86.5-x_)*0.5*t*0.6-160.5)*s,p.y(y),zq+dz])
                for j in range(3): P[i,j]=ctr+np.array([math.cos(a),0,math.sin(a)])*w*(j-1)
            c=grid(p,"feather%d%d"%(k,q),P,None,"extra",facing=(0,0,1),bones=hipr,shine=0.05,weave=0.0); c.paint=lambda P,N,uv: np.array([0.56,0.49,0.38])*(0.72+0.3*np.abs(np.sin(uv[:,1]*30))*(np.abs(uv[:,0]-0.5)>0.08))[:,None]
    # the rifle on his back
    back=dict(spine_03=0.6,spine_02=0.4); L=np.array(RIFLE,float); n,m=len(L),12; P=np.zeros((n+2,m+1,3)); XY=np.zeros((n+2,m+1,2)); c2=L[:,:2]; D=np.gradient(c2,axis=0); D/=np.linalg.norm(D,axis=1,keepdims=True); zr=min(lay(p,x*s,p.y(y),0.0,["vest","kente","strap2","strap3","belts","tails"],-1) for x,y in((0.0,210),(10,240),(-10,240),(-30,300),(-45,350),(-58,400)))
    for i in range(n+2):
        k=min(max(i-1,0),n-1); x,y,w,_=L[k]; q=np.array([-D[k][1],D[k][0]]); w=w*(0.1 if i in(0,n+1) else 1); th=np.interp(k,[0,4,7,n-1],[0.030,0.024,0.030,0.016])*(0.1 if i in(0,n+1) else 1)
        for j in range(m+1): a=2*math.pi*j/m; X,Y=np.array([x,y])+q*math.sin(a)*w; P[i,j]=[-(X-436.5)*s,p.y(Y),zr-0.024-math.cos(a)*th*0.55-0.010*(k<4)]; XY[i,j]=np.array([x,y])+q*math.sin(a)*w*0.88
    flat(p,"rifle",P,XY,"back",slot="rifle",facing=None,bones=back,shine=0.42,metal=lambda q,P_: np.clip((0.06-(q.max(1)-q.min(1)))/0.05,0,1)*0.7,weave=0.0); c=p.parts[-1]; c.F=c.F if (np.cross(c.P[c.F[:,1]]-c.P[c.F[:,0]],c.P[c.F[:,2]]-c.P[c.F[:,0]])[:,2]*(c.P[c.F][:,:,2].mean(1)-(zr-0.024))).sum()>0 else c.F[:,::-1]
    rod(p,"cock","back",(419,210),(437,197),2.2,1.6,-(zr-0.040) if False else zr-0.040,zr-0.044,n=4,cols=6,slot="rifle",bones=back,shine=0.6,metal=0.8,weave=0.0); rod(p,"pan","back",(426,218),(444,221),2.4,1.0,zr-0.038,zr-0.040,n=4,cols=6,slot="rifle",bones=back,shine=0.6,metal=0.8,weave=0.0); hoop(p,"trigger","back",(394,208),8.0,1.1,zr-0.024,slot="rifle",bones=back,shine=0.6,metal=0.8,weave=0.0)
    p.ratio=0.75; p.img[:]=p.clean
    for c in p.parts: c.slot=c.slot if c.slot=="rifle" else "cloth"
    return p
if __name__=="__main__":
    p=make(); bake(p); write(p,COSTUMES+"osei",slots=True)
    if "quick" in sys.argv: sys.exit()
    show(p,'/tmp/a.jpg',top=60,size=(300,400),scale=1.15/p.s,views=("front",40,90,180)); show(p,'/tmp/b.jpg',views=("front",40,90,140,180,-90,-40),size=(300,660),photo=False)
