"""Boadu of Kwaeso, the keeper of the stool: the big mourning cloth, dark red with black bands, wound round him under his right
arm and thrown over his left shoulder; a string of old beads, bare arms, leather sandals.   python boadu.py [quick]"""
from ntoma import *
R_=lambda t: [(y,150-w,150+w) for y,w in t]; B_=lambda t: [(y,423-w,423+w) for y,w in t]
WIDE=[(150,40),(180,56),(205,61),(230,62),(255,63),(290,66),(320,67),(345,68),(390,69),(440,69),(490,67),(545,66),(590,65),(620,62),(660,60)]
DEEP=[(150,34),(180,46),(205,53),(230,57),(255,59),(290,62),(320,63),(345,64),(390,64),(440,64),(490,64),(545,64),(590,64),(620,62),(660,60)]
S_=lambda c,sg: [(y,c-w-3*sg,c+w-3*sg) for y,w in DEEP]
FW=[(150,60),(200,76),(255,82),(300,84),(360,86),(420,88),(480,90),(545,92),(600,94),(660,94)]; FD=[(150,50),(200,64),(255,70),(300,73),(360,77),(420,82),(480,86),(545,90),(600,92),(660,92)]
BODY=dict(front=R_(WIDE),back=B_(WIDE),left=S_(690,1),right=S_(925,-1))
MARKS=dict(cx=(150,423,690,925),sole=714,eye=103,floor=40,keep=("torso","skirt","fall"),torso=BODY,skirt=BODY,
    fall=dict(front=[(y,150-w,150+w) for y,w in FW],back=[(y,423-w,423+w) for y,w in FW],left=[(y,690-w-2,690+w-2) for y,w in FD],right=[(y,925-w+2,925+w+2) for y,w in FD]))
HEM=[(-180,641),(-150,650),(-120,654),(-90,655),(-60,650),(-30,643),(0,636),(28,622),(55,608),(75,602),(90,604),(110,605),(130,611),(155,625),(180,641)]
TOP=[(-180,193),(-168,203),(-150,224),(-130,246),(-112,259),(-95,264),(-75,262),(-55,251),(-35,234),(-15,217),(0,208),(16,195),(26,185),(36,190),(60,214),(90,232),(120,222),(150,196),(165,184),(180,193)]
def make():
    p=Person("boadu","male",MARKS); s=p.s; raw=p.img.copy()
    # his arms and hands, painted over with the cloth beside them: in front, behind, from the left and from the right
    for x0,y0,x1,y1,dx,dy in [(224,258,270,470,-40,0),(306,268,347,452,40,0),
        (640,392,706,472,0,80),(646,310,738,394,0,162),(676,205,738,314,0,190),
        (906,382,968,467,0,86),(870,300,966,386,0,168),(868,205,934,304,62,26)]: p._clone(x0,y0,x1,y1,dx,dy)
    for v,b,sh in(("front",(84,140,186,262),(-14,50)),("back",(396,140,500,268),(-8,84)),("left",(620,140,700,240),(14,60)),("right",(862,140,990,275),(20,90))): healed(p,v,b,sh)
    skinny=lambda M: np.maximum(560-p.row(M["P"][:,1]),M["both"]-0.3)*0.01
    def above(M):           # the skin over the cloth's edge
        P=M["P"]; a=np.degrees(np.arctan2(P[:,0],P[:,2]-0.0)); return p.y(np.interp(a,*zip(*TOP))+22)-P[:,1]
    bare(p,[(45,200,62,250),(60,190,80,215),(98,665,122,680)],lambda M: np.maximum(np.maximum(np.minimum(np.minimum(0.10-M["both"],np.where(M["both"]<0.3,skinny(M),1.0)),above(M)),M["hw"]-0.34),np.minimum(M["P"][:,0]-0.09,M["P"][:,1]-p.y(204))),want=(0.320,0.188,0.135)); c=p.parts[-1]; tucked(p,c)
    # wound round him, and the end of it over his left shoulder
    beneath(p); wave=lambda a,t,y: 0.0045*math.sin(a*6+1.1+t*1.2)*t+0.003*math.sin(a*11+0.4)*t+0.020*t**4*math.exp(-((math.degrees(a)-55)/28)**2)+0.010*t**4*math.exp(-((math.degrees(a)-150)/25)**2)
    wound(p,"wrap",TOP,HEM,["under"],wave=wave,shine=0.05)
    thrown(p,"fall",{"front":((150,300,580),(30,24,16)),"back":((150,300,580),(196,188,176))},{"front":((280,340,600),(84,88,76)),"back":((280,340,600),(118,114,112))},{"front":(573,576,582,590,597),"back":(579,577,575,574,566)},["wrap"],shine=0.05); drop(p,"under")
    sandals(p); p.img[:]=raw
    # old beads on a string
    T=bust(p); L=[]
    for x_,y_ in((178,150),(178,165),(175,190),(171,207),(164,221),(156,228),(149,230),(142,226),(135,217),(128,203),(125,189),(122,170),(121,152)): L.append(((x_-150)*s,float(p.y(y_)),max(lay(p,(x_-150)*s,float(p.y(y_)),0.009,["wrap","hands"]),0.0)))
    L=L[::-1]; q0,q1=np.array(L[0]),np.array(L[-1]); c_=np.array([0,0,p.J["neck_01"][2]]); mid=[]
    for t in np.linspace(0,1,9)[1:-1]:
        a0,a1=math.atan2(q1[0],q1[2]-c_[2]),math.atan2(q0[0],q0[2]-c_[2])+2*math.pi; a=a0+(a1-a0)*t; y=float(p.y(147))*math.sin(math.pi*t)+q0[1]*(1-math.sin(math.pi*t)); d=Vector((math.sin(a),0,math.cos(a))); o=Vector((0,y,c_[2])); h=[u.ray_cast(o+d*0.25,-d,0.25) for u in(T,tree(p,["wrap","hands"]))]; rr=max([0.25-u[3] for u in h if u[0] is not None] or [0.07])+0.007; mid.append(tuple(o+d*rr))
    chain(p,"beads",L+mid+[L[0]],0.0070,62,"cloth",[(0.52,0.42,0.28),(0.60,0.50,0.34),(0.42,0.30,0.18),(0.30,0.21,0.14),(0.66,0.58,0.44),(0.46,0.22,0.14)],3,bones={"spine_03":1.0})
    p.ratio=0.75; p.img[:]=p.clean
    for c in p.parts: c.slot="cloth"
    return p
if __name__=="__main__":
    p=make(); bake(p); write(p,COSTUMES+"boadu",slots=True)
    if "quick" in sys.argv: sys.exit()
    show(p,'/tmp/a.jpg',top=60,size=(300,400),scale=1.15/p.s,views=("front",40,90,180)); show(p,'/tmp/b.jpg',views=("front",40,90,140,180,-90,-40),size=(300,660),photo=False)
