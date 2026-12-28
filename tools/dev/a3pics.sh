#!/bin/bash
# a3pics.sh <part> [pics=01,02 ...]: act 3 as it is played, in pictures -> /tmp/three/*.png and a sheet /tmp/a.jpg
part=$1; shift; rm -rf /tmp/three; mkdir -p /tmp/three
R=${R:-gl} TMO=${TMO:-560} RES=${RES:-1440x648} UD=/tmp/ud_three ~/tools/shot.sh act_three_shot.gd /tmp/three.log --mobile out=/tmp/three only=$part "$@" | grep -v "^ *at:\|GDScript\|^ *\[" | tail -${N:-14}
grep "FAIL" /tmp/three.log
python3 - <<'P'
import cv2,glob,numpy as np
f=sorted(glob.glob('/tmp/three/*.png')); n=len(f)
if n:
    c=2 if n>1 else 1; ims=[]
    for p in f:
        i=cv2.imread(p); i=cv2.resize(i,(1000,int(1000*i.shape[0]/i.shape[1])),interpolation=cv2.INTER_AREA); cv2.putText(i,p.split('/')[-1][:-4],(8,20),0,0.6,(0,255,255),2); ims.append(i)
    while len(ims)%c: ims.append(ims[0]*0)
    cv2.imwrite('/tmp/a.jpg',np.vstack([np.hstack(ims[k:k+c]) for k in range(0,len(ims),c)]),[cv2.IMWRITE_JPEG_QUALITY,88])
print(n,'pictures')
P
