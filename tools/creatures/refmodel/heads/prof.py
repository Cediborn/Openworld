import sys, paths
import numpy as np, cv2, faces
from PIL import Image, ImageDraw
from scipy import ndimage
D=paths.SHEETS
EYES={"rowan": ((152, 153), (208, 153)), "elara": ((168, 128), (215, 128)),"kaizen": ((149, 152), (203, 152)), "osei": ((160, 148), (205, 148)),"asare": ((149, 151), (205, 151)), "aldric": ((170, 127), (215, 127)),"vaelith_man": ((161.5, 129.5), (207.8, 129.5)), "vaelith_restored": ((160, 121), (206, 121)),
"odran_valcourt":((148.4,136.5),(202,136.5)),"maelis_caldor":((147,139),(202,139)),
"kage":((149.3,121.8),(202.8,121.8)),"isolde":((144.6,135.9),(202,135.9)),"hisato":((145.9,145.2),(204.1,145.2)),"shiori":((143.2,159.4),(204.2,159.4))}
# sheets of three panels (front, half way, side), all of them facing left: the people who aren't in the story
FOLK={"hero":"Adventurer in Leather Jacket","male_lead":"Male Protagonist in Grey Shirt","female_lead":"Female Protagonist in Grey Shirt","villager_man":"Villager Man in Brown Vest","villager_woman":"Villager Woman in Headscarf",
"noble":"Nobleman in Embroidered Coat","red_guard":"Red Guard Soldier","brannoc":"Old Brannoc","haldor":"Haldor the Ox","iron_lotus":"Iron Lotus","kessa":"Kessa Vane","mei_lin":"Mei Lin the Swift","rook":"Rook the Dockhand","varo":"Corporal Ansel Varo"}
EYES.update({"hero":((97.5,150),(135,150)),"male_lead":((97,157),(136,157)),"female_lead":((98.5,155),(135,155)),"villager_man":((95,150),(133,150)),"villager_woman":((95,138),(133,138)),"noble":((95,149),(133,149)),"red_guard":((96,147),(131,147)),
"brannoc":((95,145),(135,145)),"haldor":((95,143),(134,143)),"iron_lotus":((107,148),(143,148)),"kessa":((96,145),(134,145)),"mei_lin":((103,143),(141,143)),"rook":((96,146),(138,146)),"varo":((93,152),(133,152))})
LEFT={"elara","odran_valcourt","maelis_caldor","kage","isolde","hisato","shiori"}
FOLK_IDS=set(FOLK)
SAME={}          # people who have somebody else's photographs (mix.py)
EYES["vaelith_child"]=((151,159),(199,159))
EYES["boadu"]=((152.2,122.1),(205.3,122.1))
EYES["soneri"]=((147.6,150.8),(201.9,150.8))
def panel(n):
    n=SAME.get(n,n)
    if n in FOLK: im=np.asarray(Image.open(D+'../creatures/'+FOLK[n]+' (Head Reference).jpg').convert('RGB')); h=im.shape[1]//3; return np.ascontiguousarray(im[:,:h]),np.ascontiguousarray(im[:,2*h:][:,::-1]),im.shape[1]/700
    im=np.asarray(Image.open(D+n+'_head.jpg').convert('RGB')); h=im.shape[1]//2
    f=np.ascontiguousarray(im[:, :h]); p=im[:, h:]
    if n in LEFT: p=p[:, ::-1]
    return f, np.ascontiguousarray(p), im.shape[1]/700
def silhouette(p, it=4):
    m=faces.cutout(p); m=ndimage.binary_opening(m,iterations=it)
    lab,n=ndimage.label(m); 
    if n>1:
        s=ndimage.sum(m,lab,range(1,n+1)); m=lab==1+np.argmax(s)
    x=np.array([np.where(r)[0].max() if r.any() else -1 for r in m]); return m,x
if __name__=="__main__":
    rows=[]
    for n in EYES:
        f,p,k=panel(n); m,x=silhouette(p); q=p.copy()
        for y,v in enumerate(x):
            if v>0: q[y,max(0,v-1):v+2]=(255,0,0)
        im=Image.fromarray(q); d=ImageDraw.Draw(im)
        for g in range(0,q.shape[1],50): d.line((g,0,g,q.shape[0]),fill=(0,120,255) if g%100==0 else (170,200,255)); d.text((g+2,2),str(g),fill=(0,0,0))
        for g in range(0,q.shape[0],50): d.line((0,g,q.shape[1],g),fill=(0,120,255) if g%100==0 else (170,200,255)); d.text((2,g+2),str(g),fill=(0,0,0))
        d.text((300,10),n,fill=(255,0,0)); rows.append(np.asarray(im))
    h=max(r.shape[0] for r in rows); rows=[np.pad(r,((0,h-r.shape[0]),(0,0),(0,0))) for r in rows]
    Image.fromarray(np.vstack([np.hstack(rows[:3]),np.hstack(rows[3:6])])).save('/tmp/a.jpg',quality=85)
    Image.fromarray(np.vstack([np.hstack(rows[6:8]),np.hstack(rows[8:10])])).save('/tmp/b.jpg',quality=85)
