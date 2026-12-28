"""Heads for the rest of the world: one person's photographs on a face that leans towards somebody else's, with another skin or
another hair. register() makes such a person known everywhere under a name of their own.
Author: Claude (NAMAROTH)."""
import numpy as np
import prof, fithead as fh, hairshell as hs, strands, tied, bake2
# id: base     whose photographs
#     toward   [(id, how far)] of the same sex: the shape of the face goes that much of the way to theirs
#     like     [(id, how much)] of any: what sets that face apart from the usual man's is added to this one
#     skin     the colour of a cheek (sRGB), or nothing
#     hair     (how much of its own colour is kept, colour it goes to, how light) for hair and brows, or nothing
#     iris     the colour of the eyes, if not those of the photographs
#     knot, tail, plait: how it is tied
DARK=(0.47,0.315,0.24); DEEP=(0.42,0.28,0.21); BROWN=(0.52,0.36,0.265); BLACK=(0.0,(0.075,0.065,0.062),1.0); NIGHT=(0.18,0.115,0.08)
PEOPLE={
"mira":dict(base="kessa",toward=[("elara",0.60)],hair=(0.0,(0.70,0.54,0.31),1.0)),
"folk_oldman":dict(base="aldric",toward=[("brannoc",0.55)]),
"folk_man2":dict(base="hero",toward=[("villager_man",0.35),("rook",0.25)]),
"folk_woman2":dict(base="kessa",toward=[("female_lead",0.50)],hair=(0.0,(0.33,0.21,0.13),1.0)),
"folk_woman3":dict(base="maelis_caldor",toward=[("villager_woman",0.50)],hair=(0.25,(0.25,0.17,0.12),1.0),knot=0.034),
"folk_oldwoman":dict(base="isolde",toward=[("villager_woman",0.45)],knot=0.033),
"folk_boy":dict(base="vaelith_child",toward=[("rowan",0.22)],hair=(0.4,(0.36,0.25,0.16),1.25)),
"folk_girl":dict(base="elara",like=[("vaelith_child",0.75)],hair=(0.3,(0.40,0.27,0.16),1.1),tail=True),
"east_man2":dict(base="kaizen",toward=[("iron_lotus",0.45)],knot=0.030),
"east_oldman":dict(base="hisato",toward=[("kage",0.45)],knot=0.026),
"east_woman2":dict(base="shiori",toward=[("mei_lin",0.50)],knot=0.038),
"east_man3":dict(base="villager_man",toward=[("kage",0.60)],skin=(0.66,0.47,0.36),hair=(0.0,(0.13,0.12,0.115),1.0),iris=NIGHT),
"east_woman3":dict(base="villager_woman",toward=[("shiori",0.60)],skin=(0.70,0.51,0.40),iris=NIGHT),
"east_oldwoman":dict(base="isolde",toward=[("shiori",0.60)],skin=(0.73,0.55,0.45),knot=0.033,iris=NIGHT),
"east_boy":dict(base="vaelith_child",like=[("shiori",0.55)],skin=(0.80,0.61,0.50),hair=BLACK,iris=NIGHT),
"kwaeso_man1":dict(base="asare",toward=[("rook",0.35)]),
"kwaeso_man2":dict(base="osei",toward=[("varo",0.35)]),
"kwaeso_man3":dict(base="varo",like=[("asare",0.85)],skin=DEEP,hair=BLACK,iris=NIGHT),
"kwaeso_woman1":dict(base="female_lead",like=[("osei",0.85)],skin=DARK,hair=BLACK,knot=0.036,iris=NIGHT),
"kwaeso_woman2":dict(base="kessa",like=[("asare",0.85)],skin=DEEP,hair=BLACK,iris=NIGHT),
"kwaeso_woman3":dict(base="villager_woman",like=[("osei",0.75)],skin=DARK,iris=NIGHT),
"kwaeso_oldman":dict(base="brannoc",like=[("asare",0.70)],skin=DEEP,iris=NIGHT),
"nana_asare":dict(base="boadu",toward=[("asare",0.62),("brannoc",0.12)],skin=(0.44,0.30,0.235)),
"kwaeso_oldwoman":dict(base="isolde",like=[("asare",0.75)],skin=DEEP,knot=0.033,iris=NIGHT),
"kesar_man":dict(base="noble",toward=[("iron_lotus",0.25)],like=[("osei",0.25)],skin=BROWN,hair=BLACK,iris=NIGHT),
"kesar_woman":dict(base="mei_lin",like=[("osei",0.35)],toward=[("elara",0.35)],skin=BROWN,hair=BLACK,iris=NIGHT),
}
USUAL=("rowan","male_lead","noble","rook","varo","hero")
_done=False
def register():
    global _done
    if _done: return
    _done=True
    for n,q in PEOPLE.items():
        b=q["base"]; prof.SAME[n]=b
        for d in (prof.EYES,fh.SIDE,fh.MODEL,fh.TURN,hs.NAPE,hs.POLE,hs.OFF,hs.HAND,hs.CROWN,bake2.HUSH,tied.TAIL,tied.KNOT,tied.PLAIT):
            if b in d: d[n]=d[b]
        for s in (strands.PARTED,strands.BACK,strands.NONE,tied.SCARF,prof.FOLK_IDS):
            if b in s: s.add(n)
        if "knot" in q: tied.KNOT[n]=q["knot"]; tied.TAIL.pop(n,None); tied.PLAIT.pop(n,None)
        if q.get("tail"): tied.TAIL[n]=tied.TAIL["female_lead"]
_T={}
def marks(n):
    if n not in _T: _T[n]=fh.solve(n,False)["T"]
    return _T[n]
def shape(n,w):
    """moves the marks of a face (w["T"]) the way PEOPLE says; the photographs stay where they were"""
    q=PEOPLE.get(n)
    if q is None: return
    T=w["T"].copy(); base=T.copy()
    for m,k in q.get("toward",()): T+=k*(marks(m)-base)
    if q.get("like"):
        mean=np.mean([marks(m) for m in USUAL],0)
        for m,k in q["like"]:
            d=marks(m)-mean; d[:,1]-=d[[33,133,263,362],1].mean()        # (a woman's eyes lie lower on her body than a man's: only the face counts)
            T+=k*d*(0.93 if fh.MODEL[n]=="female" else 1.0)
    w["T"]=T; w["nose_z"]=T[[1,4],2].mean()
def lin(q): q=np.asarray(q,float); return np.where(q<=0.04045,q/12.92,((q+0.055)/1.055)**2.4)
def srgb(q): return np.where(q<=0.0031308,q*12.92,1.055*np.maximum(q,1e-9)**(1/2.4)-0.055)
def tone(n,r):
    """another skin, other hair: on the finished sheet (r["img"], r["pal"])"""
    q=PEOPLE.get(n)
    if q is None: return
    img=lin(np.clip(r["img"],0,1)); hm=np.clip(r["hm"],0,1)[...,None]
    if q.get("skin"):
        want=lin(q["skin"]); have=lin(r["skin"]); k=want/np.maximum(have,1e-3); L=img.mean(2,keepdims=True)/have.mean(); lips=np.clip((img[...,:1]/np.maximum(img[...,1:2],1e-3))/(have[0]/have[1])-1.12,0,0.5)*2        # (lips stay a little redder, and lose less)
        g=k*(1+0.30*lips); dark=np.clip(L/0.45,0,1); out=img*(g*dark+(1-dark)*np.maximum(g,0.6)); out*=np.clip(L,0.3,3)**0.12; img=out*(1-hm)+img*hm; r["skin"]=np.array(q["skin"])
    if q.get("hair"):
        keep,to,light=q["hair"]; to=lin(to)*light; pal=lin(r["pal"]); m=pal.mean(0); lum=lambda c: c.mean(-1,keepdims=True)
        def dye(c): return (c*keep*(to.mean()/max(m.mean(),1e-4))+(1-keep)*lum(c)/max(m.mean(),1e-4)*to) if keep<1 else c
        img=dye(img)*hm+img*(1-hm); r["pal"]=np.clip(srgb(dye(pal)),0,1)
    r["img"]=np.clip(srgb(np.clip(img,0,1)),0,1).astype(np.float32)
