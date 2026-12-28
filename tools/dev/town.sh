#!/bin/bash
# town.sh <town> <id> : that town's people, and one person of the cast below them, as the game dresses them (/tmp/cc.jpg)
cd /home/claude/openworld/game; RES=2560x1440 R=gl ~/tools/shot.sh cast_shot.gd /tmp/c.log /tmp/c_town.png town:$1 Idle; RES=2560x1440 R=gl ~/tools/shot.sh cast_shot.gd /tmp/c.log /tmp/c_$2.png who:$2 Idle; python3 -c "
import cv2,numpy as np
a=cv2.imread('/tmp/c_town.png'); b=cv2.imread('/tmp/c_$2.png'); o=[]
for im in (a,b):
    m=np.abs(im.astype(int)-im[2,2].astype(int)).sum(2)>30; ys=np.where(m.any(1))[0]; o.append(im[max(ys.min()-20,0):ys.max()+20])
cv2.imwrite('/tmp/cc.jpg',cv2.resize(np.vstack(o),None,fx=0.78,fy=0.78,interpolation=cv2.INTER_AREA),[cv2.IMWRITE_JPEG_QUALITY,90])"
