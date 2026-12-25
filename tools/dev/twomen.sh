#!/bin/bash
# twomen.sh <id> ... : cuts the clothes again, imports them, and photographs each person close up in the game (/tmp/cc.jpg)
cd /home/claude/openworld/tools/creatures/refmodel/costumes
[ -z "$ONLY" ] && for w in "$@"; do f=$w.py; [ -f $f ] || f="kimono.py $w"; ~/bpyenv/bin/python $f quick 2>&1 | grep "rror\|line"; done
~/tools/reimport.sh 10; cd /home/claude/openworld/game
for w in "$@"; do RES=2560x1440 R=gl ~/tools/shot.sh cast_shot.gd /tmp/c.log /tmp/c_$w.png who:$w ${ANIM:-Idle} $FACE; done
python3 - "$@" <<'PY'
import cv2,numpy as np,sys,os
o=[]
for w in sys.argv[1:]:
    a=cv2.imread('/tmp/c_%s.png'%w); m=np.abs(a.astype(int)-a[2,2].astype(int)).sum(2)>30; ys=np.where(m.any(1))[0]; a=a[max(ys.min()-40,0):min(ys.max()+20,a.shape[0])]; o.append(a)
h=min(1100,max(a.shape[0] for a in o)); o=[a[:h] for a in o]
cv2.imwrite('/tmp/cc.jpg',cv2.resize(np.vstack(o),None,fx=0.75,fy=0.75,interpolation=cv2.INTER_AREA),[cv2.IMWRITE_JPEG_QUALITY,90])
PY
