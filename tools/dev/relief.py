import numpy as np, cv2, json, sys
RES=1025
h=np.fromfile('/home/claude/openworld/game/data/height.bin',dtype=np.float32).reshape(RES,RES)
m=np.fromfile('/home/claude/openworld/game/data/mask.bin',dtype=np.uint8).reshape(RES,RES,2)
b=np.fromfile('/home/claude/openworld/game/data/biome.bin',dtype=np.uint8).reshape(RES,RES,4)
j0=(560+1024)//2; j1=RES; i0=0; i1=(-440+1024)//2
q=h[j0:j1,i0:i1]
gy,gx=np.gradient(q,2.0)
n=np.dstack([-gx,-gy,np.ones_like(q)]); n/=np.linalg.norm(n,axis=2,keepdims=True)
L=np.array([-0.5,-0.6,0.62]); s=np.clip((n@L),0,1)
base=np.zeros(q.shape+(3,)); sn=b[j0:j1,i0:i1,0:1]/255.0
base[:]=(70,130,90); base=base*(1-sn)+np.array((245,240,235))*sn
steep=(n[...,2:3]<0.72); base=np.where(steep,np.array((120,125,135)),base)
img=(base*(0.25+0.85*s[...,None])).clip(0,255).astype(np.uint8)
img[m[j0:j1,i0:i1,0]>120]=(60,110,160)
k=3
img=cv2.resize(img,None,fx=k,fy=k,interpolation=cv2.INTER_CUBIC)
d=json.load(open('/home/claude/openworld/game/data/tsukimi.json'))
import math
c=d['center'];yaw=d['yaw'];ax=(math.cos(yaw),-math.sin(yaw));az=(math.sin(yaw),math.cos(yaw))
def W(x,z): return c[0]+x*ax[0]+z*az[0], c[1]+x*ax[1]+z*az[1]
def px(x,z): return int(((x+1024)/2-i0)*k),int(((z+1024)/2-j0)*k)
lev=d['level']
Q=cv2.resize(q,None,fx=k,fy=k,interpolation=cv2.INTER_LINEAR)
ang=np.arange(0)
YY,XX=np.mgrid[0:Q.shape[0],0:Q.shape[1]]
wx=(XX/k+i0)*2-1024; wz=(YY/k+j0)*2-1024
lx=(wx-c[0])*ax[0]+(wz-c[1])*ax[1]; lz=(wx-c[0])*az[0]+(wz-c[1])*az[1]
inl=np.zeros(Q.shape,bool)
for l in d['lake']: inl|=((lx-l[0])**2+(lz-l[1])**2)<(l[2]*1.1)**2
img[(Q<lev)&inl]=(110,80,40)
for lv in range(0,340,10):
    cs,_=cv2.findContours((Q>lv).astype(np.uint8),cv2.RETR_LIST,cv2.CHAIN_APPROX_NONE)
    cv2.drawContours(img,cs,-1,(40,40,40) if lv%50 else (0,0,200),1)
for (x,z),t in [((0,0),'lake'),((22,-99),'temple'),((-3,114),'pass'),((-9,60),'village')]:
    p=px(*W(x,z)); cv2.circle(img,p,3,(0,0,255),-1); cv2.putText(img,t,(p[0]+5,p[1]),cv2.FONT_HERSHEY_SIMPLEX,0.45,(0,0,255),1)
cv2.imwrite('/tmp/tsu.png',img); print(img.shape, 'min over valley', q.min())
# profile along the pass
def at(x,z):
    X,Z=W(x,z); i=int(round((X+1024)/2)); j=int(round((Z+1024)/2)); return float(h[j,i])
print('along z at x=0:',[(z,round(at(0,z),1)) for z in range(140,-160,-12)])
print('stair:',[(z,round(at(22,z),1)) for z in range(-40,-120,-6)])
