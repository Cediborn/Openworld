#!/bin/bash
# look.sh <who> <label> [shots]: a person in the studio, big pictures side by side in /tmp/a.jpg
S=${3:-full,face,side,back,talk}; ~/tools/folk.sh who:$1 $S $2 hour=11 | grep -i "error"
~/bpyenv/bin/python - $2 $S <<'P'
import cv2,numpy as np,glob,sys
o=[]
for s in sys.argv[2].split(','):
    for f in sorted(glob.glob('/tmp/%s/%s_*.png'%(sys.argv[1],s))):
        im=cv2.imread(f); h,w=im.shape[:2]; im=im[:, w//2-int(h*.36):w//2+int(h*.36)] if s!='full' else im[int(h*.10):int(h*.92),w//2-int(h*.27):w//2+int(h*.27)]; o.append(cv2.resize(im,(int(im.shape[1]*640/im.shape[0]),640)))
r=[np.hstack(o[i:i+4]) for i in range(0,len(o),4)]; W=max(x.shape[1] for x in r); cv2.imwrite('/tmp/a.jpg',np.vstack([cv2.copyMakeBorder(x,0,0,0,W-x.shape[1],cv2.BORDER_CONSTANT) for x in r]))
P
