#!/bin/bash
# folk.sh <what> <shots> <label> [more]: people in the studio with the phone's renderer, a sheet in /tmp/a.jpg. what: npc:a,b | head:a,b | hero:a/b/c | who:a
cd /home/claude/openworld/game; L=${3:-fk}; rm -rf /tmp/$L; mkdir -p /tmp/$L
RES=${RES:-1440x810} TMO=590 UD=/tmp/ud_$L ~/tools/shot.sh portrait.gd /tmp/$L.log /tmp/$L --mobile --sharp $1 shots=$2 $4 $5 2>&1 | grep "ERROR" | tail -5
python3 - $L $2 <<'PY'
import cv2,numpy as np,sys,glob
L,sh=sys.argv[1:3]; rows=[]
for s in sh.split(','):
    if s=="row": continue
    f=sorted(glob.glob('/tmp/%s/%s_*.png'%(L,s)),key=lambda x:int(x.split('_')[-1][:-4])); o=[]
    for p in f:
        im=cv2.imread(p); h,w=im.shape[:2]; k={'face':0.62,'side':0.62,'talk':0.80,'full':0.98,'back':0.62,'far':0.6}.get(s,0.9); a={'full':0.48}.get(s,0.9); H=int(h*k); W=int(H*a); y0={'face':0.09,'side':0.10,'talk':0.06,'full':0.02,'back':0.10}.get(s,0.05); x0=(w-W)//2+(int(0.02*w) if s=='face' else 0); o.append(cv2.resize(im[int(h*y0):int(h*y0)+H,x0:x0+W],(int(420*a),420),interpolation=cv2.INTER_AREA))
    for i in range(0,len(o),6): rows.append(np.hstack(o[i:i+6]))
if 'row' in sh: r=cv2.imread('/tmp/%s/row.png'%L); rows.insert(0,r[int(r.shape[0]*0.2):int(r.shape[0]*0.82)])
W=max(r.shape[1] for r in rows); rows=[np.pad(r,((0,0),(0,W-r.shape[1]),(0,0))) for r in rows]; cv2.imwrite('/tmp/a.jpg',np.vstack(rows),[1,90]); print(np.vstack(rows).shape)
PY
