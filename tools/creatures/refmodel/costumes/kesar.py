"""Clothes of Kesargarh for people who have no full-length sheet, painted with the cloth of Kage's photographs like
kimono.py's, and dyed by the game (costume shader: dye_a, dye_b, dye_c).
  kesar_m   a long tunic to the knee (a), white trousers (b), a sash and a placket (c), slippers; and, for those who have
            them among their accessories, a waistcoat and a shawl (c)
  kesar_w   a blouse with short sleeves (b), a wide skirt and the long end of it over the left shoulder (a), borders (c);
            and a veil over her hair (a)
  turban    (assets/character/turban.glb, _albedo, _normal) two turbans for anybody's head: Soneri's own, in grey
python kesar.py [kesar_m|kesar_w|turban ...]"""
from paint import *
from kimono import K,k,grey,draped,sym,kage
def slim(sx,up,el,wr,w): return lambda r: (np.interp(r,sx,(up,el,wr)),np.interp(r,sx,w))
def marks(sex):
    m=dict(K); m["mirror"]=True; m["cx"]=(162,1180.5,694,918); m["keep"]=("torso","belly","armR","armL","legR","legL","skirt")
    rows=[190,205,220,240,262,282,305,330,350,366,372]
    if sex=="male":
        for r in("torso","belly","legR","legL"): m[r]=k[r]
        f=slim((196,282,365),76,93,108,(16.5,15,12.5)); z=slim((196,282,365),23,26,14,(23,20,15))
        s_=[(322,63),(345,65),(370,68),(400,71),(440,74),(480,77),(520,79),(540,80)]; e=[(322,56,48),(345,57,50),(370,58,51),(400,59,52),(440,60,54),(480,61,56),(520,62,57),(540,62,58)]
    else:
        w=[(152,22),(160,28),(168,36),(178,44),(190,49),(205,51),(230,50),(260,45),(285,41),(305,41),(325,46),(345,52),(362,54)]; m["torso"]=dict(yoke=205,front=sym(162,w),back=sym(1180.5,w)); d=[(170,-26,28),(180,-32,34),(195,-37,39),(210,-39,43),(230,-38,47),(250,-36,46),(270,-34,39),(290,-34,36),(310,-37,37),(330,-42,39),(345,-46,41),(362,-49,42)]
        m["belly"]=dict(left=[(y,694-f_,694-b) for y,b,f_ in d],right=[(y,918+b,918+f_) for y,b,f_ in d]); f=slim((196,281,368),56,72,89,(16,13,10)); z=slim((196,281,368),20,21,9,(19,15,11)); m["legR"],m["legL"]=k["legR"],k["legL"]
        s_=[(312,43),(330,49),(350,54),(390,58),(440,63),(500,70),(560,78),(620,86),(680,93)]; e=[(312,37,36),(330,43,39),(350,48,42),(390,51,46),(440,54,52),(500,59,59),(560,66,67),(620,73,75),(680,79,81)]
    m["armR"]=dict(yoke=215,front=[(r,162-f(r)[0]-f(r)[1],162-f(r)[0]+f(r)[1]) for r in rows],back=[(r,1180.5+f(r)[0]-f(r)[1],1180.5+f(r)[0]+f(r)[1]) for r in rows],right=[(r,918-z(r)[0]-z(r)[1],918-z(r)[0]+z(r)[1]) for r in rows]); m["armL"]=m["armR"]; m["trunk"]=dict(m["torso"],**{v:m["belly"][v] for v in("left","right") if v in m["belly"]})
    m["skirt"]=dict(front=sym(162,s_),back=sym(1180.5,s_),left=[(y,694-f_,694+b) for y,b,f_ in e],right=[(y,918-b,918+f_) for y,b,f_ in e]); return m
def woven(p,seed,deep,border=None,stripes=0.0,lengthways=False):
    """draped cloth with a border: (metres from its edge, 'v' its lower edge, 'u' both long edges). Returns painter and dye code"""
    f=draped(p,seed,deep,False); g=np.random.default_rng(seed+50); A=cv2.GaussianBlur(np.tile(g.random((64,64)).astype(np.float32),(3,3)),(0,0),1.4)[64:128,64:128]; A=(A-A.mean())/A.std(); keep={}
    def paint(P,N,uv):
        q=f(P,N,uv)[:,0] if not lengthways else np.clip(0.5*(1+0.20*np.sin(uv[:,0]*2*np.pi*5+0.9*np.sin(uv[:,1]*5))+0.10*np.sin(uv[:,0]*2*np.pi*11+1.0+1.3*np.sin(uv[:,1]*7)))+0.012*(g.random(len(P))-0.5),0.16,0.84); on=np.zeros(len(P),bool)
        if border:
            w,how=border; e=(P[:,1]-P[:,1].min()) if how=="v" else np.minimum(uv[:,0],1-uv[:,0]); on=e<w; u=uv[:,0]*(60 if how=="v" else 3)+uv[:,1]*(0 if how=="v" else 34); fig=np.sin(u*2*np.pi)*np.sin(np.clip(e/w,0,1)*np.pi*2); q=np.where(on,np.clip(q*1.15+0.10*(fig>0.25)-0.06*(np.abs(e/w-0.94)<0.05),0.2,0.9),q); q=np.where(~on&(e<w*1.7)&(np.abs(e/w-1.4)<0.07),q*1.2,q)
        if stripes: s=uv[:,1]*stripes%1; q=np.where((s<0.10)&~on,q*0.80,q)
        keep["on"]=on; return q[:,None].repeat(3,1)
    return paint,keep
def shirt(p,seed,deep=0.16):
    """thin cloth on a body: soft hollows, creases that run round the elbows and down from the armpits"""
    g=np.random.default_rng(seed); vol=ndimage.gaussian_filter(g.random((40,40,40)),1.3,mode="wrap"); vol=(vol-vol.mean())/vol.std(); n3=lambda P,f: ndimage.map_coordinates(vol,[np.mod(P[:,i]*f[i],40) for i in range(3)],order=1,mode="wrap")
    el=np.stack([p.J["lowerarm_l"],p.J["lowerarm_r"]]); pit=np.stack([p.J["upperarm_l"],p.J["upperarm_r"]])-[0,0.09,0]
    def f(P,N,uv):
        a=n3(P,(34,26,34)); b=n3(P,(90,60,90)); v=0.10*a+0.035*b; de=np.min([np.linalg.norm(P-e,axis=1) for e in el],0); v+=0.16*np.exp(-(de/0.075)**2)*np.sin(P[:,1]*150+5*a); dp=np.min([np.linalg.norm((P-e)*[1,0.6,1],axis=1) for e in pit],0); v+=0.13*np.exp(-(dp/0.085)**2)*np.sin((np.abs(P[:,0])*1.2+P[:,1])*95+3*a); low=np.exp(-((P[:,1]-p.y(330))/0.07)**2)*(np.abs(P[:,0])<0.2); v+=0.10*low*np.sin(np.arctan2(P[:,0],P[:,2])*26+2*a); return np.clip(0.5*(1+deep/0.16*v)+0.010*(g.random(len(P))-0.5),0.2,0.8)[:,None].repeat(3,1)
    return f
def ankles(p): R_=[(34,392,50,416)]; hands(p,lambda M: np.maximum(648-p.row(M["P"][:,1]),p.row(M["P"][:,1])-694)*0.01,R_,name="ankles",shine=0.3,weave=0.125,slot="feet",want=p.flesh[0]); p.skin,p.parts[-1].gain=p.flesh
def coded(c,paint,keep,code,edge=0.5): c.paint=paint; c.weave=lambda q,P: np.where(keep["on"],edge,code); return c
def full(p,c0,shift,want,top=205):
    """sleeves that are round over the shoulder (see soneri.py): nowhere thinner than a sleeve is wide"""
    arm=lambda e: c0.W[:,[i for i,n in enumerate(p.b.names) if n.endswith(e) and any(q in n for q in("upperarm","lowerarm","hand"))]].sum(1); aw=arm("_l")-arm("_r"); Q=c0.P.copy(); Q[:,0]+=shift*np.sign(aw)*step(0.0,0.55,np.abs(aw))*step(384,290,p.row(c0.P[:,1]))
    for sd,s_ in((1,"_l"),(-1,"_r")):
        a_,b_=p.J["upperarm"+s_]+np.array([-0.012*sd,-0.012,0]),p.J["lowerarm"+s_]+np.array([shift*0.8*sd,0,0]); d_=b_-a_; T_=(Q-a_)@d_/(d_@d_); t_=np.clip(T_,0.0,1.0); e_=Q-a_-t_[:,None]*d_; l_=np.linalg.norm(e_,axis=1); on=step(0.01,0.12,aw*sd)*(T_<1.02); Q=Q+e_*((np.maximum(np.interp(t_,[0,0.3,1.0],want)/np.maximum(l_,0.02),1.0)-1)*on)[:,None]
    ease=step(0.01,0.10,np.abs(aw))*step(0.999,0.90,np.abs(aw)); S=smooth(Q,c0.F,c0.key,10,rims=0); c0.P=Q+(S-Q)*ease[:,None]
def shoes(p,colour=(0.40,0.23,0.11)):
    for sd,r in((1,"legL"),(-1,"legR")):
        f=boot(p,"foot"+r[-1],r,sd,top=0.062,slot="feet",weave=0.25,shine=0.25,bump=0.3); jx=p.J["foot_l" if sd>0 else "foot_r"][0]; toe,heel=f.P[:,2].max(),f.P[:,2].min(); m=(f.P[:,2]-heel)/(toe-heel); f.P[:,1]+=0.020*step(0.88,1.0,m)
        def leather(P,N,uv,jx=jx,toe=toe,heel=heel):
            t=(P[:,2]-heel)/(toe-heel); q=np.array(colour)*(0.78+0.30*np.clip(N[:,1],0,1)+0.05*np.sin(P[:,2]*300))[:,None]; seam=np.exp(-(((P[:,0]-jx)*1.0)/0.0022)**2)*(t>0.45)*(N[:,1]>0.1)+np.exp(-((t-0.52)/0.012)**2)*(N[:,1]>-0.2); q=q+np.array([0.35,0.24,0.08])*0.6*seam[:,None]; s=step(0.014,0.010,P[:,1])[:,None]; return np.clip(q*(1-s)+0.10*s,0,1)
        f.paint=leather
def base(who,sex,cut):
    p=Person("kage",sex,marks(sex)); p.name=who; kage.cleaned(p); hands(p,lambda M:np.maximum((cut-p.row(M["P"][:,1]))*0.01,0.6-M["both"]),[(34,392,50,416)],shine=0.35,weave=0.125); p.flesh=(p.skin.copy(),p.parts[-1].gain.copy()); grey(p); return p
def kesar_m():
    p=base("kesar_m","male",352); s=p.s; R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1])
    c0=jacket(p,"tunic",[lambda M,p:np.where(M["both"]>0.6,row(M,p)-360,row(M,p)-336),lambda M,p:M["hw"]-0.62],rounds=24,out=0.008,fade=(150,170),shine=0.05,inset=2.0,weave=1.0); over_neck(p,c0,depth=0.006,throat=-20); full(p,c0,0.002,(0.050,0.049,0.044)); lip(p,c0,0.014); c0.subs=[(q,np.r_[w,w[c0.twin[1]]]) for q,w in c0.subs]
    c0.paint=shirt(p,3)
    for sd,r in((1,"legL"),(-1,"legR")):
        c=shell(p,"trouser"+r[-1],None,[lambda M,p,sd=sd:-R(M)[:,0]*sd,lambda M,p:345-row(M,p),lambda M,p:row(M,p)-683,lambda M,p:M["both"]-0.3],side=sd,rounds=22,rims=0,out=0.016,slot="legs",shine=0.05,weave=0.75); lip(p,c,0.010); f_=draped(p,5,0.16,False)
        def legging(P,N,uv,f_=f_): r_=p.row(P[:,1]); q=f_(P,N,uv)[:,0]; q*=1+0.12*np.sin(r_*0.9+3*np.sin(np.arctan2(P[:,0],P[:,2])*2))*step(590,650,r_); return q[:,None].repeat(3,1)
        c.paint=legging
    # the tunic's skirts, slit at either side
    rows=[330,340,358,382,410,440,470,500,522,536]
    for nm,arc in(("front",(-91,91)),("back",(89,271))):
        g=ring(p,"x","skirt",rows,30,arc=arc,out=0.010 if nm=="front" else 0.004,power=2.2,shape=lambda a,t:0.007*step(0.15,1.0,t)*(np.sin(a*7+0.6+t)+0.5*np.sin(a*13+2)),raw=True); c=grid(p,"skirts_"+nm,roll(g,0.006,rows=2),"skirt",facing=None,bones="skirt",shine=0.05); coded(c,*woven(p,11,0.30,(0.035,"v")),1.0)
    over=["tunic","skirts_front","skirts_back"]; T=np.array([318,319,325,333,341,349,355,356],float)
    c=ring(p,"sash","torso",T,44,out=0.004,over=over,shape=lambda a,t:0.009*np.sin(np.pi*np.clip(t*0.96+0.02,0,1))**0.5+0.0018*np.sin(t*17+0.7*np.sin(a)),bones="trunk",shine=0.08,closed=True) if False else None
    g=ring(p,"x","torso",T,44,out=0.004,over=over,shape=lambda a,t:0.009*np.sin(np.pi*np.clip(t*0.96+0.02,0,1))**0.5+0.0018*np.sin(t*17+0.7*np.sin(a)),raw=True); c=grid(p,"sash",roll(g,0.010),"torso",closed=True,bones="trunk",shine=0.08,weave=0.5)
    def wound(P,N,uv): v=0.5*(1+0.20*np.sin(uv[:,1]*30+1.4*np.sin(uv[:,0]*12))+0.08*np.sin(uv[:,1]*66+uv[:,0]*20)); return np.clip(v,0.2,0.8)[:,None].repeat(3,1)
    c.paint=wound
    # the ends of the sash, hanging at his left
    P=np.zeros((9,5,3)); Z=[lay(p,(0.105+0.028*(j/4-0.5)),float(p.y(y)),0.012,["sash","skirts_front"]) for y in np.linspace(344,440,9) for j in range(5)]; Z=np.array(Z).reshape(9,5)
    for i,y in enumerate(np.linspace(344,440,9)):
        for j in range(5): u=j/4-0.5; P[i,j]=[0.100+u*np.interp(i,[0,2,8],[0.026,0.040,0.062])+0.006*i/8,p.y(y),max(Z[i,j],Z[:i+1,j].max()-0.004*i)+0.005*math.cos(u*9)]
    coded(grid(p,"sash_end",roll(P,0.004,rows=1),None,facing=(0,0,1),bones="skirt",shine=0.08),*woven(p,21,0.2,None,lengthways=True),0.5)
    neckband(p,"collar",(176,150),(190,166),cols=36,arc=(8,352),off=(0.007,0.011),most=0.034,n=5,thick=0.004,shine=0.08,weave=0.5,region=None,bones={"neck_01":0.35,"spine_03":0.65}); p.parts[-1].paint=lambda P,N,uv: np.clip(0.52+0.08*np.sign(np.sin(uv[:,0]*260))*(np.abs(uv[:,1]-0.4)<0.22),0,1)[:,None].repeat(3,1)
    band(p,"placket",[("front",162,199),("front",162,296)],7.5,["tunic"],out=0.0025,cols=2,slot="cloth",shine=0.08,weave=0.5,bones="trunk"); p.parts[-1].XY=None; p.parts[-1].paint=lambda P,N,uv: np.clip(0.50+0.10*(np.abs((P[:,1]*30)%1-0.5)<0.16)*(np.abs(P[:,0])<0.004)-0.10*(np.abs(np.abs(P[:,0])-0.0085)<0.0012),0,1)[:,None].repeat(3,1)
    # what some of them have besides
    c=shell(p,"waistcoat","trunk",[lambda M,p:np.abs(R(M)[:,0])-(0.158+0.036*step(1.46,1.36,R(M)[:,1])),lambda M,p:row(M,p)-346,lambda M,p:M["hw"]-0.50,lambda M,p:np.where(R(M)[:,2]>0.0,0.030+0.035*step(1.30,1.45,R(M)[:,1])-np.abs(R(M)[:,0]),-1.0)],rounds=22,out=0.019,slot="waistcoat",shine=0.10,weave=0.5); c.paint=shirt(p,6,0.10); over_(p,c,"tunic",0.007); lip(p,c,0.010)
    line=[("front",196,360),("front",200,300),("front",203,240),("front",198,196),("front",192,180),("back",1150,180),("back",1146,215),("back",1146,270),("back",1150,340),("back",1152,400)]
    band(p,"shawl",line,34,["tunic","waistcoat","sash","skirts_front","skirts_back"],out=0.012,cols=9,slot="shawl",shine=0.06,bones="trunk"); c=p.parts[-1]; over_(p,c,"tunic",0.010); over_(p,c,"sash",0.008); c.XY=None; coded(c,*woven(p,31,0.2,(0.07,"u"),stripes=9.0,lengthways=True),1.0,0.5)
    ankles(p); shoes(p); p.ratio=0.55; pieces(p,("waistcoat","shawl")); return p
def kesar_w():
    p=base("kesar_w","female",272); s=p.s; R=lambda M: M["R"]; row=lambda M,p: p.row(M["P"][:,1])
    c0=jacket(p,"blouse",[lambda M,p:np.where(M["both"]>0.6,row(M,p)-280,row(M,p)-312),lambda M,p:M["hw"]-0.45],rounds=24,out=0.005,fade=(150,170),shine=0.08,inset=2.0,weave=0.75); over_neck(p,c0,depth=0.004,throat=-20); full(p,c0,0.004,(0.046,0.046,0.041)); lip(p,c0,0.012); c0.subs=[(q,np.r_[w,w[c0.twin[1]]]) for q,w in c0.subs]
    c0.paint=shirt(p,4,0.12)
    sk=np.array(p.skin); zc=p.J["neck_01"][2]
    def neck(q,P,N): r=p.row(P[:,1]); w=(r<np.interp(np.abs(P[:,0]),[0,0.05,0.085,0.12],[214,206,186,160]))*(P[:,2]>zc-0.01); keep_w["w"]=np.where(w,0.125,0.75); return np.where(w[:,None],sk*(0.96+0.0*q),q)
    keep_w={}; c0.tone=neck; c0.weave=lambda q,P: keep_w["w"]
    band(p,"hemL",[("front",162+82,277),("front",162+60,280)],7,["blouse"],out=0.002,cols=2) if False else None
    rows=[308,314,326,344,370,405,445,490,535,580,620,655,680]
    g=ring(p,"x","skirt",rows,72,out=0.004,power=2.15,shape=lambda a,t:step(0.06,0.8,t)*(0.011*np.sin(a*17+0.5*np.sin(a*3))+0.005*np.sin(a*29+1.0)),raw=True); c=grid(p,"skirt",roll(g,0.006,rows=2),"skirt",facing=None,closed=True,bones="skirt",shine=0.07); coded(c,*woven(p,7,0.34,(0.085,"v")),1.0)
    g=ring(p,"x","torso",[300,301,306,314,322,328,329],44,out=0.004,over=["blouse","skirt"],shape=lambda a,t:0.006*np.sin(np.pi*t)**0.5+0.0014*np.sin(t*15+a),raw=True); c=grid(p,"waist",roll(g,0.008),"torso",closed=True,bones="trunk",shine=0.10); coded(c,*woven(p,9,0.1,(0.012,"v")),1.0)
    line=[("front",116,352),("front",124,326),("front",142,294),("front",163,258),("front",184,222),("front",196,194),("front",198,181),("back",1146,181),("back",1143,205),("back",1144,255),("back",1146,320),("back",1149,390),("back",1151,440)]
    band(p,"end",line,40,["blouse","skirt","waist"],out=0.011,cols=11,slot="body",shine=0.08,bones="trunk"); c=p.parts[-1]; c.XY=None; coded(c,*woven(p,33,0.2,(0.10,"u"),lengthways=True),1.0,0.5)
    i=len(c.P)//12; q=c.P.reshape(i,12,3); mid=q.mean(1,keepdims=True); t=np.linspace(0,1,i); near=np.exp(-((t-0.52)/0.10)**2)[:,None,None]; q=mid+(q-mid)*(1-0.35*near); q=ndimage.gaussian_filter1d(q,1.0,axis=0,mode="nearest"); u=np.linspace(-0.5,0.5,12)[None]; q[...,2]+=np.sign(mid[...,2])*0.004*np.sin(u*2*np.pi*3)*step(0.0,0.2,t)[:,None]; c.P=q.reshape(-1,3); [over_(p,c,o_,0.007) for o_ in("blouse","waist","skirt")]
    # over her hair, and down on her shoulders
    who=p.name; T=bust(p,"kesar_woman"); body_=tree(p,["blouse","end"]); h0=p.J["Head"]+np.array([0,0.085,0.0]); n,m=34,22; G=np.zeros((m,n+1,3)); ang=np.radians(np.linspace(62,298,n+1))
    hit=lambda o,d,far: max([far-x[3] for x in(t_.ray_cast(Vector(o+d*far),Vector(-d),far) for t_ in(T,body_)) if x[0] is not None] or [0.0])
    for j,a in enumerate(ang):
        d0=np.array([math.sin(a),0,math.cos(a)]); r_=0
        for i in range(m):
            if i<11:
                e=math.radians(90-9.0*i); d=np.array([d0[0]*math.cos(e),math.sin(e),d0[2]*math.cos(e)]); r=hit(h0,d,0.40)+0.011; G[i,j]=h0+d*max(r,0.10)
            else:
                y=h0[1]-0.030*(i-10); o=np.array([0,y,h0[2]-0.02*step(11,16,i)]); r=hit(o,d0,0.45)+0.010+0.010*step(11,18,i); back_=np.clip(-math.cos(a),0,1); prev=np.linalg.norm((G[i-1,j]-[0,0,o[2]])*[1,0,1]); r=max(r,prev-0.006+0.003*back_); G[i,j]=o+d0*r
    G=ndimage.gaussian_filter(G,(0.9,1.0,0),mode="nearest"); G[0]=G[0].mean(0); a_=ang[None]; t=np.linspace(0,1,m)[:,None]; G[...,0]+=np.sin(a_)*0.006*np.sin(a_*13)*step(0.45,1.0,t); G[...,2]+=np.cos(a_)*0.006*np.sin(a_*13)*step(0.45,1.0,t); G[-1,:,1]-=0.05*np.clip(-np.cos(ang),0,1)
    c=grid(p,"veil",roll(G,0.004,rows=1),None,"veil",facing=None,shine=0.07); coded(c,*woven(p,41,0.12,(0.055,"u"),lengthways=False),1.0,0.5); y=c.P[:,1]; w=step(h0[1]-0.05,h0[1]-0.26,y); W=np.zeros((len(y),len(p.b.names))); W[:,p.b.i["Head"]]=1-w; W[:,p.b.i["spine_03"]]=w; c.W=W; c.F=c.F if (np.cross(c.P[c.F[:,1]]-c.P[c.F[:,0]],c.P[c.F[:,2]]-c.P[c.F[:,0]])*(c.P[c.F].mean(1)-h0)).sum()>0 else c.F[:,::-1]
    ankles(p); shoes(p,(0.46,0.28,0.13)); p.ratio=0.6; pieces(p,("veil",)); return p
def pieces(p,own):
    for c in p.parts: c.slot=c.slot if c.slot in own else "cloth"
def turban():
    """Soneri's turban off his head and grey, a hand larger, for other people's; and a wider one with its end down the back"""
    import json,struct,bpy; H=paths.GAME+'assets/character/heads/soneri'; raw=open(H+'.glb','rb').read(); n=struct.unpack('<I',raw[12:16])[0]; g=json.loads(raw[20:20+n]); buf=raw[28+n:]
    def acc(i):
        a=g["accessors"][i]; bv=g["bufferViews"][a["bufferView"]]; q={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]; dt={5126:np.float32,5123:np.uint16,5125:np.uint32,5121:np.uint8}[a["componentType"]]; return np.frombuffer(buf,dt,a["count"]*q,bv.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,q)
    nd=next(q for q in g["nodes"] if q["name"]=="soneri_hair"); pr=g["meshes"][nd["mesh"]]["primitives"][0]; P,uv,F=acc(pr["attributes"]["POSITION"]).astype(float),acc(pr["attributes"]["TEXCOORD_0"]).astype(float),acc(pr["indices"]).astype(int).reshape(-1,3); b=body.load("male"); J=b.J[b.i["Head"]]
    img=np.asarray(Image.open(H+'.jpg').convert('RGB')).astype(np.float32)/255; nrm=np.asarray(Image.open(H+'_normal.png').convert('RGB')); l=img@np.array([0.3,0.59,0.11],np.float32); wool=((img[...,0]-img[...,2])>0.22).astype(np.float32); B=cv2.GaussianBlur(l*wool,(0,0),22)/np.maximum(cv2.GaussianBlur(wool,(0,0),22),1e-3); v=np.where(wool>0,np.clip(0.80*(l/np.maximum(B,0.05))**0.9,0.30,1.0),0.55); v=cv2.GaussianBlur(v.astype(np.float32),(0,0),0.6)
    out=paths.GAME+'assets/character/turban'; Image.fromarray((np.dstack([v]*3)*255).astype(np.uint8)).save(out+'_albedo.png'); Image.fromarray(nrm).save(out+'_normal.png'); bpy.ops.wm.read_factory_settings(use_empty=True); mt=bpy.data.materials.new("Cloth"); obs=[]
    def add(name,P,F,uv):
        me=bpy.data.meshes.new(name); me.from_pydata([(x,-z,y) for x,y,z in P],[],F.tolist()); u=me.uv_layers.new(name="UVMap"); 
        for li,l_ in enumerate(me.loops): u.data[li].uv=(uv[l_.vertex_index,0],1-uv[l_.vertex_index,1])
        for q in me.polygons: q.use_smooth=True
        me.materials.append(mt); o=bpy.data.objects.new(name,me); bpy.context.collection.objects.link(o); obs.append(o)
    c=np.array([0,1.735,-0.012]); keep=(P[F][:,:,1].min(1)>1.69-0.03*0); F1=F
    Q=c+(P-c)*[1.065,1.055,1.075]; add("Turban",Q-J,F1,uv); a=np.arctan2(P[:,0],P[:,2]-c[2]); y=(P[:,1]-1.70)/0.14; swell=np.sin(np.pi*np.clip(y,0,1)); W_=c+(P-c)*[1.065,1.0,1.075]; W_[:,[0,2]]+=np.stack([np.sin(a),np.cos(a)],1)*(0.026*swell*(1+0.25*np.sin(a*3+y*6)))[:,None]; W_[:,1]+=0.010*swell*np.sin(a*2+0.5)
    n_,k_=len(W_),11; S=np.zeros((k_,4,3)); back=W_[np.argmin(W_[:,2]+0.4*np.abs(W_[:,1]-1.735))]
    for i in range(k_):
        for j in range(4): u=j/3-0.5; S[i,j]=[back[0]+0.03+u*(0.045+0.030*i/(k_-1))+0.004*math.sin(i*0.9),1.740-0.040*i,back[2]+0.006-0.012*min(i,2)-0.004*i*(i<4)-0.028*step(3,6,i)+0.006*math.cos(u*7+i)]
    ii=np.arange(k_*4).reshape(k_,4)+n_; f=np.concatenate([np.stack([ii[:-1,:-1].ravel(),ii[1:,:-1].ravel(),ii[:-1,1:].ravel()],1),np.stack([ii[:-1,1:].ravel(),ii[1:,:-1].ravel(),ii[1:,1:].ravel()],1)]); f=np.concatenate([f,f[:,::-1]]); su=np.stack([0.20+0.10*np.tile(np.linspace(0,1,4),k_),0.13+0.035*np.repeat(np.linspace(0,1,k_),4)],1)
    add("Safa",np.vstack([W_,S.reshape(-1,3)])-J,np.vstack([F1,f]),np.vstack([uv,su])); 
    for o in obs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out+'.glb',export_format="GLB",use_selection=True,export_yup=True,export_materials="PLACEHOLDER"); print("turban",len(P),len(F1))
if __name__=="__main__":
    for who in [a for a in sys.argv[1:] if a!="quick"] or ["kesar_m","kesar_w","turban"]:
        if who=="turban": turban(); continue
        # (its dyes are marked already, so bake() need not look for skin)
        p=dict(kesar_m=kesar_m,kesar_w=kesar_w)[who](); p.skin=None; bake(p); write(p,COSTUMES+who,slots=True)
        if "quick" not in sys.argv: show(p,'/tmp/%s.jpg'%who,views=("front",40,90,140,180,-90),size=(300,700),photo=False)
