"""grid.py <picture> x0 x1 y0 y1 k <out> [step]"""
import sys,cv2
im=cv2.imread(sys.argv[1]); x0,x1,y0,y1=map(int,sys.argv[2:6]); k=float(sys.argv[6]); st=int(sys.argv[8]) if len(sys.argv)>8 else 20
c=cv2.resize(im[y0:y1,x0:x1],None,fx=k,fy=k,interpolation=cv2.INTER_CUBIC)
for x in range((x0//st+1)*st,x1,st): X=int((x-x0)*k); cv2.line(c,(X,0),(X,c.shape[0]),(0,200,255) if x%100==0 else (150,150,150),1); cv2.putText(c,str(x),(X+2,11),0,0.4,(0,0,255),1)
for y in range((y0//st+1)*st,y1,st): Y=int((y-y0)*k); cv2.line(c,(0,Y),(c.shape[1],Y),(0,200,255) if y%100==0 else (150,150,150),1); cv2.putText(c,str(y),(2,Y-2),0,0.4,(0,0,255),1)
cv2.imwrite(sys.argv[7],c,[1,88])
