import sys, paths
import numpy as np, cv2, faces
from PIL import Image, ImageDraw
from scipy import ndimage
D=paths.SHEETS
EYES={"rowan": ((152, 153), (208, 153)), "elara": ((168, 128), (215, 128)),"kaizen": ((149, 152), (203, 152)), "osei": ((160, 148), (205, 148)),"asare": ((149, 151), (205, 151)), "aldric": ((170, 127), (215, 127)),"vaelith_man": ((159, 125), (207, 125)), "vaelith_restored": ((160, 121), (206, 121)),
"odran_valcourt":((148.4,136.5),(202,136.5)),"maelis_caldor":((147,139),(202,139)),
"kage":((149.3,121.8),(202.8,121.8)),"isolde":((144.6,135.9),(202,135.9)),"hisato":((145.9,145.2),(204.1,145.2))}
LEFT={"elara","odran_valcourt","maelis_caldor","kage","isolde","hisato"}
def panel(n):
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
