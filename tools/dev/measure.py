"""measure.py <sheet> [step]: a character sheet's outlines: for every row the runs of figure in each of its first four views; and grids to look at (/tmp/ms/<n>.jpg)"""
import sys,cv2,numpy as np
sys.path[:0]=['/home/claude/openworld/tools/creatures/refmodel/heads','/home/claude/openworld/tools/creatures/refmodel/costumes','/home/claude/openworld/tools/creatures/refmodel']
import faces
from scipy import ndimage
f=sys.argv[1]; st=int(sys.argv[2]) if len(sys.argv)>2 else 20
im=cv2.imread(f); rgb=im[...,::-1].copy(); m=ndimage.binary_opening(faces.cutout(rgb),iterations=1); col=m.sum(0)>6; lab,n=ndimage.label(ndimage.binary_closing(col,iterations=3)); S=[s[0] for s in ndimage.find_objects(lab) if s[0].stop-s[0].start>50]
print("figures",[(s.start,s.stop) for s in S]); rows=np.where(m.any(1))[0]; print("rows",rows.min(),rows.max())
for y in range(rows.min()//st*st,rows.max()+1,st):
    o=[]
    for s in S[:4]:
        r=m[y,s.start:s.stop]; l,k=ndimage.label(r); o.append(' '.join('%d-%d'%(q[0].start+s.start,q[0].stop+s.start-1) for q in ndimage.find_objects(l) if q[0].stop-q[0].start>3))
    print(y,' | '.join(o))
while len(S)<4: S.append(S[-1])
for i in range(2):
    a,b=S[i*2],S[i*2+1]; x0,x1=max(a.start-15,0),b.stop+15; c=cv2.resize(im[:,x0:x1],None,fx=3,fy=3,interpolation=cv2.INTER_CUBIC)
    for x in range((x0//20+1)*20,x1,20): cv2.line(c,((x-x0)*3,0),((x-x0)*3,c.shape[0]),(0,200,255) if x%100==0 else (120,120,120),1); cv2.putText(c,str(x),((x-x0)*3+2,12),0,0.4,(0,0,255),1)
    for y in range(0,im.shape[0],20): cv2.line(c,(0,y*3),(c.shape[1],y*3),(0,200,255) if y%100==0 else (120,120,120),1); cv2.putText(c,str(y),(2,y*3-2),0,0.45,(0,0,255),1)
    for j,(p,q) in enumerate(((20,390),(380,750))): cv2.imwrite('/tmp/ms/%d%d.jpg'%(i,j),c[p*3:q*3],[1,88])
