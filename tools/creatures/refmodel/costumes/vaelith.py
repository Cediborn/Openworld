"""The boy on the last step of the well (Vaelith, who says nothing of his name): a velvet coat with silver thread, a figured
waistcoat, a stand-up collar and a dark cravat, long trousers. The sheet gives him shoes; the story takes them off: nothing
grows where his bare feet have been.   python vaelith.py [quick]"""
from paint import *
from asare import bare
from kaizen import mirrored,paste
from kesar import full
MARKS=dict(cx=(157.5,415.5,670,938),sole=717,eye=145,floor=52,snap=5,down=80,
torso=dict(yoke=222,front=[(200,121,192),(208,108,208),(216,92,223),(240,91,223),(280,92,222),(320,92,221),(340,93,220),(356,92,222),(376,88,226)],back=[(200,378,451),(208,366,464),(216,352,478),(240,350,481),(280,350,481),(320,351,480),(340,355,477),(356,352,479),(376,349,483)]),
belly=dict(left=[(200,661,714),(216,652,723),(232,644,729),(248,639,732),(264,633,734),(280,627,733),(300,625,732),(320,625,731),(340,624,730),(356,624,731),(376,624,735)],right=[(200,895,949),(216,886,955),(232,879,963),(248,876,968),(264,874,975),(280,875,981),(300,876,983),(320,878,983),(340,879,984),(356,877,984),(376,872,985)]),
collar=dict(front=[(180,133,180),(190,127,187),(200,121,192),(212,116,198)],back=[(180,392,437),(190,385,444),(200,378,451),(212,366,462)],left=[(180,682,712),(190,672,714),(200,663,714),(212,658,717)],right=[(180,897,925),(190,895,938),(200,895,947),(212,892,951)]),
skirt=dict(front=[(350,92,222),(372,88,226),(400,85,229),(430,81,233),(460,78,237),(490,73,240),(514,72,241)],back=[(350,352,479),(372,349,483),(400,346,486),(430,342,490),(460,338,493),(490,333,497),(514,331,499)],
 left=[(350,624,731),(372,624,734),(400,624,739),(430,624,743),(460,624,746),(490,624,751),(514,626,750)],right=[(350,877,984),(372,872,986),(400,868,984),(430,865,984),(460,862,983),(490,858,983),(514,860,982)]),
armR=dict(yoke=226,front=[(224,80,92),(240,75,92),(264,71,92),(280,68,92),(296,65,92),(312,62,92),(328,59,92),(344,57,92),(360,55,91),(376,54,89),(384,52,89),(400,52,87),(418,53,85)],back=[(224,481,490),(240,481,496),(264,481,502),(280,481,505),(296,481,508),(312,481,511),(328,480,513),(344,478,516),(360,481,517),(376,483,518),(384,483,520),(400,485,520),(418,487,520)],
 right=[(224,886,921),(240,882,928),(264,882,931),(280,883,932),(300,884,931),(320,886,930),(340,889,932),(360,895,937),(376,900,941),(388,902,946),(400,906,949),(418,911,951)]),
armL=dict(yoke=226,front=[(224,222,234),(240,222,239),(264,222,243),(280,222,246),(296,222,249),(312,222,252),(328,222,254),(344,221,256),(360,222,258),(376,224,259),(384,225,261),(400,227,261),(418,229,261)],back=[(224,340,350),(240,333,350),(264,327,350),(280,324,350),(296,322,350),(312,319,350),(328,317,352),(344,315,353),(360,313,350),(376,313,349),(384,311,348),(400,311,346),(418,311,344)],
 left=[(224,688,722),(240,680,728),(264,679,729),(280,678,728),(300,677,726),(320,677,722),(340,675,718),(360,671,713),(376,667,707),(388,664,706),(400,661,704),(418,659,698)]),
legR=dict(ankle=668,front=[(350,92,158),(420,92,158),(470,95,157),(500,95,150),(520,95,148),(536,96,146),(552,97,144),(568,96,141),(584,95,140),(616,94,141),(632,95,140),(648,95,138),(666,97,135),(680,92,133)],back=[(350,416,479),(470,416,478),(500,418,477),(520,422,476),(536,424,476),(552,426,476),(568,429,476),(584,431,476),(616,431,477),(648,432,476),(666,435,475),(680,440,480)],
 right=[(350,888,970),(470,889,958),(520,890,955),(536,892,953),(552,888,950),(568,887,947),(584,885,943),(616,885,942),(632,884,942),(648,885,944),(666,885,945),(680,885,951)]),
legL=dict(ankle=668,front=[(350,158,222),(420,158,222),(470,158,219),(500,162,218),(520,164,217),(536,166,216),(552,168,216),(568,172,216),(584,172,217),(616,172,218),(632,173,218),(648,175,217),(666,178,215),(680,180,221)],back=[(350,352,416),(470,353,416),(500,354,412),(520,354,407),(536,354,406),(552,354,404),(568,354,401),(584,353,399),(616,352,399),(648,354,398),(666,355,395),(680,350,389)],
 left=[(350,640,722),(470,648,720),(520,652,718),(536,654,717),(552,658,719),(568,661,721),(584,664,723),(616,665,724),(632,666,724),(648,665,723),(666,666,723),(680,658,724)]))
BIG=1.27
LINEN=np.array([0.78,0.75,0.68])
def make():
    p=Person("vaelith_child","male",MARKS); R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1]); s=p.s; raw=p.img.copy(); wrist=float(p.row(p.J["hand_l"][1])); end=min(wrist+4,408); print("wrist at row",round(wrist))
    # sleeve and hand, off the coat's sides
    for x0,y0,x1,y1,dx,dy in [(676,226,732,300,0,0),(666,330,718,382,-26,0),(890,330,938,382,42,0)]: p._clone(x0,y0,x1,y1,dx,dy) if dx or dy else None
    # in the game his head is larger for his body than a man's (Cast.BOY "big_head"): so are his chin and the top of his neck
    bust(p); J_=p.J["Head"]; w=step(J_[1]-0.055,J_[1]+0.010,p.skullP[:,1])[:,None]; p.skullP=J_+(p.skullP-J_)*(1+(BIG-1)*w); p.skull=BVHTree.FromPolygons([Vector(x) for x in p.skullP],p.skullF.tolist())
    velvet=mirrored(raw,(708,436,727,492),80,110,8); paste(p,646,378,714,474,velvet[:96,:68]); paste(p,894,378,960,474,velvet[:96,:66])
    foot=lambda M: np.maximum(655-p.row(M["P"][:,1]),M["both"]-0.3)*0.01
    bare(p,[(62,424,78,440),(244,424,258,440)],lambda M: np.minimum(np.maximum((end-10-p.row(M["P"][:,1]))*0.01,0.6-M["both"]),foot(M)))
    # waistcoat, shirt and cravat, as the open coat shows them
    c=shell(p,"waistcoat","torso",[lambda M,p:np.abs(R(M)[:,0])-0.15,lambda M,p:-M["P"][:,2]-0.02,lambda M,p:row(M,p)-372,lambda M,p:M["hw"]-0.16],rounds=24,out=0.002,shine=0.14,plain=True); c.region="torso"
    for sd,r in((1,"legL"),(-1,"legR")):
        c=shell(p,"leg"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:352-row(M,p),lambda M,p:row(M,p)-671,lambda M,p:M["both"]-0.3],side=sd,rounds=18,rims=0,out=0.003,slot="legs",shine=0.05); lip(p,c,0.010)
    P=[(196,127),(218,130),(250,131),(290,131),(340,127),(378,123)]; Q=[(196,186),(218,184),(250,182),(290,183),(340,186),(378,190)]
    NAVY=np.array([0.060,0.075,0.125]); c0=jacket(p,"coat",[panels(p,P,Q),lambda M,p:np.where(M["both"]>0.6,row(M,p)-end,row(M,p)-366),lambda M,p:M["hw"]-0.36],rounds=24,out=0.012,fade=(222,250),shine=0.10,inset=3.0,weave=0.35); over_neck(p,c0,depth=0.007,throat=-20); full(p,c0,0.0,(0.050,0.049,0.046)); c0.tone=lambda q,P_,N_: np.where(((q[:,0]>q[:,2]*1.12)&(q.max(1)>0.30)&(p.row(P_[:,1])<222))[:,None],NAVY,q)
    # points of the waistcoat, the sash and its end
    G=np.zeros((5,15,3)); XY=np.zeros((5,15,2))
    for i in range(5):
        for j in range(15): x=122+70*j/14; low=np.interp(x,[122,139,157,174,192],[384,392,374,392,384]); y=352+(low-352)*i/4; XY[i,j]=(x,y); G[i,j]=[(x-157.5)*s,p.y(y),lay(p,(x-157.5)*s,p.y(y),0.004,["waistcoat","legL","legR"])]
    z_=ndimage.maximum_filter(G[:,:,2],(3,5)); G[:,:,2]=ndimage.gaussian_filter(z_,(1.5,2.0))+0.004; flat(p,"points",G,XY,"front",facing=(0,0,1),shine=0.14,bones="trunk")
    G=np.zeros((6,15,3)); XY=np.zeros((6,15,2))
    for i in range(6):
        for j in range(15): x=120+76*j/14; y=343+21*i/5; XY[i,j]=(x,y); G[i,j]=[(x-157.5)*s,p.y(y),lay(p,(x-157.5)*s,p.y(y),0.007+0.003*math.sin(i*1.9),["waistcoat","points"])]
    G[:,:,2]=ndimage.gaussian_filter(G[:,:,2],(0.5,1.5)); flat(p,"sash",G,XY,"front",facing=(0,0,1),shine=0.18,bones="trunk"); z=float(G[3,10,2]); c=hoop(p,"buckle","front",(178,355.5),6.4,1.7,z+0.004,bones="trunk",shine=0.8,metal=0.9,weave=0.0); c.paint=lambda P_,N_,uv: np.array([0.46,0.46,0.45])*(0.75+0.4*np.clip(N_[:,2]+0.4*N_[:,1],0,1))[:,None]
    band(p,"sash_end",[("front",181,362),("front",184,400),("front",187,446)],11,["waistcoat","points","sash","legL","legR"],out=0.007,cols=2,bones="skirt",shine=0.16,slot="cloth")
    # the coat's skirts, open in front, pleated behind
    rows=[354,364,380,400,424,450,476,498,510]; pl=lambda a,t:0.007*step(0.1,0.9,t)*(np.abs(a)>1.6)*np.sin(a*15)+0.004*step(0.15,1,t)*np.sin(a*5+1)-0.004*step(0.08,0,t); g=ring(p,"skirts","skirt",rows,52,arc=(33,327),out=0.006,shape=pl,over=["coat"],raw=True); a=np.linspace(33,327,53); low=np.interp(np.abs(a-180),[0,60,110,147],[501,503,508,513]); g[-1,:,1]=p.y(low); g[-2,:,1]=p.y(low-13); grid(p,"skirts",roll(g,0.007,rows=2),"skirt",facing=None,bones="skirt",shine=0.10,weave=0.35)
    # its turned-back collar points
    for nm,ys,xo,xi in(("lapelR",(217,229,250,270,290),(126,98,108,119,130),(131,132,132,132,132)),("lapelL",(217,229,250,270,290),(187,216,206,196,184),(183,182,182,182,182))):
        G=np.zeros((9,6,3)); XY=np.zeros((9,6,2))
        for i,y in enumerate(np.linspace(217,290,9)):
            a,b=np.interp(y,ys,xo),np.interp(y,ys,xi)
            for j in range(6): x=a+(b-a)*j/5; XY[i,j]=(x,y); G[i,j]=[(x-157.5)*s,p.y(y),lay(p,(x-157.5)*s,p.y(y),0.0,["coat","waistcoat"])]
        G[:,:,2]=np.maximum(ndimage.gaussian_filter(G[:,:,2],(1.0,1.0),mode="nearest"),G[:,:,2])+0.006; flat(p,nm,G,XY,"front",facing=(0,0,1),shine=0.12,weave=0.3,bones="trunk")
    # the coat's collar, the shirt's in it, the cravat
    neckband(p,"collar",(192,177),(214,200),cols=36,arc=(42,318),off=(0.019,0.022),most=0.032,n=6,thick=0.006,shine=0.12,weave=0.3,views=("back","left","right"),bones={"neck_01":0.4,"spine_03":0.6}); k_=p.parts[-1]; navy=np.array([0.060,0.075,0.125]); k_.tone=lambda q,P_,N_: np.where((q[:,0]>q[:,2]*1.25)[:,None],navy,q)       # (what the photographs show there of his neck is not the collar)
    neckband(p,"linen",(187,182),(209,204),cols=40,arc=(9,351),off=(0.009,0.011),most=0.026,n=5,thick=0.004,shine=0.08,weave=0.8,region=None,bones={"neck_01":0.55,"spine_03":0.45}); p.parts[-1].paint=lambda P_,N_,uv: LINEN*(0.86+0.14*np.clip(N_[:,2],-1,1))[:,None]
    neckband(p,"tied",(203,196),(212,206),cols=40,arc=(0,360),off=(0.015,0.016),most=0.020,n=4,thick=0.005,shine=0.30,weave=0.3,region=None,bones={"neck_01":0.4,"spine_03":0.6}); silk=np.array([0.085,0.065,0.10]); p.parts[-1].paint=lambda P_,N_,uv: silk*(0.8+0.5*np.abs(np.sin(uv[:,1]*9)))[:,None]
    G=np.zeros((7,9,3)); XY=np.zeros((7,9,2))
    for i in range(7):
        t=i/6; y=211+t*37
        for j in range(9): u=j/4-1; w=np.interp(t,[0,0.18,0.5,1],[6,8,17,12]); x=157.5+u*w; XY[i,j]=(x,min(y,247)); G[i,j]=[(x-157.5)*s,p.y(y),lay(p,(x-157.5)*s,p.y(y),0.0,["waistcoat"])]
    G[:,:,2]=G[:,:,2].max(1,keepdims=True)*0.6+G[:,:,2]*0.4+0.012+0.004*np.cos(np.linspace(-1,1,9)*3.0)[None]; flat(p,"cravat",G,XY,"front",facing=(0,0,1),shine=0.28,weave=0.2,bones={"spine_03":1.0}); box(p,"knot","front",(149,208,167,221),(0.0,p.y(213.5),float(G[0,4,2])+0.008),0,(0.050,0.036,0.026),n=(5,12),bones={"spine_03":0.8,"neck_01":0.2},shine=0.28,weave=0.2)
    # turned-back cuffs with silver thread, a finger of linen under each
    arm_=lambda sd: Cloth("a",c0.P,c0.F[((p.arm[1] if sd>0 else p.arm[-1])[p.near.query(c0.P)[1]][c0.F]>0.7).all(1)])
    for sd,r in((1,"armL"),(-1,"armR")):
        a=arm_(sd); rr=np.linspace(end-32,end+1,6); g=ring(p,"cuff"+r[-1],r,list(rr),20,out=0.0,about=(middle(a,0),middle(a,2)),shape=lambda a_,t:np.full(len(a_),0.005+0.003*(1-t)),raw=True); c=grid(p,"cuff"+r[-1],roll(g,0.010),r,"arms",closed=True,shine=0.12,weave=0.3); c.side=sd; c.slip=380-(end-32)
        g=ring(p,"x",r,[end-6,end-2,end+3,end+6],18,out=0.0,about=(middle(a,0),middle(a,2)),shape=lambda a_,t:np.full(len(a_),-0.003),raw=True); c=grid(p,"wristband"+r[-1],roll(g,0.004,rows=1),r,"arms",closed=True,shine=0.08,weave=0.8); c.side=sd; c.paint=lambda P_,N_,uv: np.tile(LINEN*0.95,(len(P_),1))
    # silver buttons
    pewter=lambda P_,N_,uv: np.array([0.42,0.41,0.39])*(0.7+0.5*np.clip(N_[:,2]*0.6+N_[:,1]*0.5,0,1))[:,None]
    for x,y in((124.5,301),(122,319),(119.5,338),(117.5,357)): z=max(lay(p,(x-d_-157.5)*s,p.y(y),0.002,["coat","skirts"]) for d_ in(1,4,8,12)); c=ball(p,"button%d"%y,"front",(x,y),3.4,z,squash=0.55,shine=0.8,metal=0.9,weave=0.0,bones="trunk"); c.paint=pewter
    for y in(276,297,317,338): z=lay(p,0.0,p.y(y),0.002,["waistcoat"]); c=ball(p,"small%d"%y,"front",(157.5,y),2.5,z,squash=0.55,cols=8,rows=5,shine=0.8,metal=0.9,weave=0.0,bones="trunk"); c.paint=pewter
    for x in(381,446): z=lay(p,-(x-415.5)*s,p.y(352),0.002,["coat","skirts"],-1); c=ball(p,"behind%d"%x,"back",(x,352),4.0,z,squash=0.55,shine=0.8,metal=0.9,weave=0.0,bones="trunk"); c.paint=pewter
    p.ratio=0.72
    for c in p.parts: c.slot="cloth"
    return p
if __name__=="__main__":
    p=make(); bake(p); write(p,COSTUMES+"vaelith_child",slots=True)
    if "quick" in sys.argv: sys.exit()
    show(p,'/tmp/a.jpg',top=60,size=(300,400),scale=1.15/p.s,views=("front",40,90,180)); show(p,'/tmp/b.jpg',views=("front",40,90,140,180,-90,-40),size=(300,660),photo=False)
