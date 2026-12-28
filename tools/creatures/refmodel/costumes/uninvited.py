"""One of the Uninvited (act 4): somebody nobody called. Torn grey burial cloth, ash-grey skin, and a cracked wooden mask without
eyes where the face should be. He brings his own head (outfit.headless).   python uninvited.py [quick]"""
from kwaeso import *
CF,CB,CL,CRI=151.5,416,682,926
_T=[(150,40),(180,50),(200,54),(220,55),(250,57),(290,53),(320,52.5),(350,61),(380,65),(398,67),(420,67)]; _S=[(150,650,722),(180,646,728),(200,642,729),(220,636,724),(250,637,721),(290,639,717),(320,639,712),(350,631,725),(380,632,729),(398,634,727),(420,636,726)]; back_=lambda t: [(y,CRI-(b-CL),CRI-(a-CL)) for y,a,b in t]
_LG=dict(front=[(390,84,151),(440,86,150),(480,88,146),(520,93,132),(560,89,129),(590,90,130),(622,91,130)],back=[(390,416,484),(440,418,485),(480,421,483),(520,433,475),(560,438,482),(590,440,482),(622,442,478)],right=[(390,892,965),(440,895,960),(480,902,957),(520,903,952),(560,895,942),(590,887,935),(622,887,932)])
HOOD=dict(rows=[49,51,55,62,70,80,90,100,110,120,130,139,146,151],half=[4,12,20,27,31,33.5,34.5,34.5,33,31,26.5,20,12,4],front=[655,651,645,638,632,628,626,626,627,628.5,631,636,642,650],back=[676,686,695,702,707,711,714,714,712,708,700,688,676,664])
MARKS=dict(cx=(CF,CB,CL,CRI),sole=717,eye=100,mirror=False,floor=52,snap=0,keep=("torso","legR","legL","head"),torso=dict(front=mirror_rows(CF,_T),back=mirror_rows(CB,_T),left=_S,right=back_(_S)),legR=_LG,
    legL=dict(front=[(y,2*CF-b,2*CF-a) for y,a,b in _LG["front"]],back=[(y,2*CB-b,2*CB-a) for y,a,b in _LG["back"]],left=[(y,CL-(b-CRI),CL-(a-CRI)) for y,a,b in _LG["right"]]),
    armL=dict(yoke=196,front=[(170,205,222),(185,205,232),(200,206,238),(216,207,242)],back=[(170,345,364),(185,336,362),(200,328,361),(216,324,360)],left=[(170,674,722),(185,668,725),(200,664,727),(216,664,728)]),
    head=dict(front=[(y,CF-w,CF+w) for y,w in zip(HOOD["rows"],HOOD["half"])],back=[(y,CB-w,CB+w) for y,w in zip(HOOD["rows"],HOOD["half"])],left=[(y,a,b) for y,a,b in zip(HOOD["rows"],HOOD["front"],HOOD["back"])],right=[(y,CRI-(b-CL),CRI-(a-CL)) for y,a,b in zip(HOOD["rows"],HOOD["front"],HOOD["back"])]))
def rag(a,seed,n=3): return sum(np.sin(a*k+seed*k)*w for k,w in ((7,0.5),(17,0.7),(31,1.0),(53,0.6)))/1.6
def make():
    p=Person("uninvited","female",copy.deepcopy(MARKS)); s=p.s; raw=p.img.copy(); R=lambda M: M["R"]
    for x0,y0,x1,y1,dx,dy in [(676,214,724,306,-36,0),(658,300,718,392,-22,-90),(642,392,684,472,34,40),(886,176,940,306,38,0),(894,300,950,394,30,0),(924,392,966,474,-26,40)]: p._clone(x0,y0,x1,y1,dx,dy)
    [healed(p,v,b,None,lambda q: q.min(2)>146) for v,b in (('left',(626,165,732,630)),('right',(876,165,982,630)))]; p.skin=None; ang=lambda P: np.arctan2(P[:,0],P[:,2])
    edge=neckline(p,[(-46,150),(-42,164),(-30,166),(-10,192),(0,201),(12,192),(26,172),(30,160),(33,150)],[(-46,150),(-40,163),(-18,178),(0,186),(18,176),(34,163),(38,150)])
    f=skin_at(p,edge,100,602,wide=0.2); bare(p,[(62,250,84,300)],lambda M: np.maximum(np.minimum(np.maximum(f(M),-1),np.where((M["both"]<0.4),(p.row(M["P"][:,1])-edge(M["P"])-9)*0.01,1.0)),(143-p.row(M["P"][:,1]))*0.01),marks=skinned,want=(0.46,0.372,0.340))
    for sd,r in((1,"legL"),(-1,"legR")):
        c=shell(p,"wraps"+r[-1],r,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:(385-p.row(M["P"][:,1]))*0.01,lambda M,p,sd=sd:(p.row(M["P"][:,1])-616-10*rag(np.arctan2(M["P"][:,0]-0.12*sd,M["P"][:,2]),sd+2))*0.01,lambda M,p:M["both"]-0.3],side=sd,rounds=12,rims=0,out=0.004,slot="legs",shine=0.04); clear(p,c,0.004,(540,630)); lip(p,c,0.008)
    c=shell(p,"shroud","torso",[lambda M,p: (edge(M["P"])-p.row(M["P"][:,1]))*0.01,lambda M,p:M["both"]-(0.40+0.05*rag(M["P"][:,1]*60,1)),lambda M,p:(p.row(M["P"][:,1])-396-5*rag(ang(M["P"]),4))*0.01,lambda M,p:M["hw"]-0.6],rounds=30,under=lambda M:0.007+0*M["both"],fade=(172,204),shine=0.04,inset=2.5); r_=p.row(c.P[:,1]); most=np.interp(r_,[165,185,205,235,262,300],[0.2,0.082,0.094,0.100,0.102,0.2]); c.P[:,2]=np.where(c.P[:,2]>most,most+(c.P[:,2]-most)*0.15,c.P[:,2]); lip(p,c,0.010); c.sharp=4
    a=shell(p,"sleeveL","armL",[lambda M,p:0.075-R(M)[:,0],lambda M,p:0.03-M["both"],lambda M,p:(p.row(M["P"][:,1])-214-5*rag(M["P"][:,2]*30,2))*0.01],side=1,rounds=8,under=lambda M:0.011+0*M["both"],fade=(180,200),slot="arms",shine=0.04); tuck(p,a,"shroud",0.003,a.armness<0.5); a.raw=False; a.region="armL";
    O=["shroud","wrapsL","wrapsR"]
    def flap(name,view,hem,top):          # torn cloth hanging before and behind, every column as long as it is on the sheet
        h=np.array(hem,float); n=len(h)*2-1; x=np.interp(np.linspace(0,len(h)-1,n),np.arange(len(h)),h[:,0]); y=np.interp(np.linspace(0,len(h)-1,n),np.arange(len(h)),h[:,1]); y[1::2]-=np.abs(np.diff(h[:,1]))*0.0+9; sg=1 if view=="front" else -1; m=12; P=np.zeros((m,n,3)); XY=np.zeros((m,n,2)); far=0
        for j in range(n):
            far=0
            for i,t in enumerate(np.linspace(0,1,m)):
                yy=top+(y[j]-top)*t; X=(x[j]-p.cx[view])*s*sg; z=lay(p,X,float(p.y(yy)),0.012+0.010*t,O,sg)*sg if yy<600 else 0; far=max(far*0.985,z); P[i,j]=[X,p.y(yy),far*sg+0.006*math.sin(j*1.3+t*2)*t]; XY[i,j]=(x[j],yy)
        c=flat(p,name,P,XY,view,"front" if False else "legs",facing=(0,0,sg),bones="skirt",shine=0.04); c.raw=True; return c
    flap("flap","front",[(120,498),(127,505),(134,518),(140,512),(145,556),(149,580),(154,556),(161,552),(167,538),(172,514),(178,541),(183,500)],384); flap("tail","back",[(370,503),(379,512),(388,500),(398,531),(405,526),(413,556),(421,582),(428,556),(435,516),(443,526),(452,506),(462,500)],384)
    # his head: bound in the same cloth, and the mask before it
    def ell(rows,half,zf,zb,arc,n,grow=0.0):
        q=np.radians(np.linspace(arc[0],arc[1],n+1)); P=np.zeros((len(rows),n+1,3))
        for i,y in enumerate(rows): cz,hz,hx=((CL-zf[i])+(CL-zb[i]))/2*s-0.046,abs(zb[i]-zf[i])/2*s+grow,half[i]*s+grow; e=2.25; r=(np.abs(np.sin(q))**e+np.abs(np.cos(q))**e)**(-1/e); P[i]=np.stack([np.sin(q)*r*hx,np.full(n+1,p.y(y)),cz+np.cos(q)*r*hz],1)
        return P
    rw,hf,fr,bk=[np.array(HOOD[k],float) for k in("rows","half","front","back")]; head=dict(Head=1.0)
    c=grid(p,"hood",ell(rw,hf*0.985,np.maximum(fr,640)+2,bk,(-180,180),36),"head",closed=True,bones=head,shine=0.05); c.sharp=4
    mr=np.array([46.5,48,52,58,66,76,88,100,112,124,134,142,148,150.5]); mh=np.array([5,13,21,27,31.5,34,35.5,35.5,33.5,29.5,24,17,9,3]); mf=np.interp(mr,rw,fr)-1; mb=np.full(len(mr),661.0)
    P=np.zeros((len(mr),25,3)); q=np.radians(np.linspace(-90,90,25))
    for i in range(len(mr)): e=2.2; r=(np.abs(np.sin(q))**e+np.abs(np.cos(q))**e)**(-1/e); P[i]=np.stack([np.sin(q)*r*mh[i]*s,np.full(25,p.y(mr[i])),(CL-mb[i])*s-0.046+np.cos(q)*r*max(mb[i]-mf[i],4)*s],1)
    rim=lambda j,o: np.stack([P[:,j,0]*o[0],P[:,j,1],P[:,j,2]+o[1]],1)[:,None]; P=np.concatenate([rim(0,(0.90,0.004)),rim(0,(0.97,-0.004)),P,rim(-1,(0.97,-0.004)),rim(-1,(0.90,0.004))],1)
    c=grid(p,"mask",P,"head",facing=(0,0,1),bones=head,weave=0.0); c.plain=True; c.dz=-0.046; c.sharp=3; c.shine=lambda q_,P_: np.where((q_[:,2]>q_[:,0]*1.02)&(q_.max(1)-q_.min(1)>0.05),1.0,0.22); c.metal=0.0
    p.ratio=0.8
    for c in p.parts: c.slot="cloth"
    p.img[:]=p.clean; return p
if __name__=="__main__":
    p=make(); p.skin=None; bake(p); write(p,COSTUMES+"uninvited",slots=True)
    if "quick" in sys.argv: sys.exit()
    show(p,'/tmp/a.jpg',top=30,size=(300,400),scale=1.15/p.s,views=("front",40,90,180)); show(p,'/tmp/b.jpg',views=("front",40,90,140,180,-90,-40),size=(300,660),photo=False)
