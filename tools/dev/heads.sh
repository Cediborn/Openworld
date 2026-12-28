#!/bin/bash
# heads.sh <id> ... : makes their heads again and photographs them close by with the phone's renderer (/tmp/a.jpg)
cd /home/claude/openworld/tools/creatures/refmodel/heads
if [ -z "$ONLY" ]; then echo "$@" | tr " " "\n" | xargs -P2 -I{} sh -c "~/bpyenv/bin/python export.py {} 2>&1 | grep \"strands:\\|rror\\|line\" | tail -4"; ~/tools/reimport.sh 14; fi
cd /home/claude/openworld/game; W=$(echo "$@" | tr ' ' ','); rm -f /tmp/hd/*
RES=2160x972 TMO=580 UD=/tmp/ud_pv ~/tools/shot.sh portrait.gd /tmp/hd.log /tmp/hd --mobile --sharp who:$W shots=${SHOTS:-face,back} $MORE 2>&1 | grep "ERROR" | tail -8
python3 - $# ${SHOTS:-face,back} <<'PY'
import cv2,numpy as np,sys
n=int(sys.argv[1]); rows=[]
for s in sys.argv[2].split(','):
    o=[]
    for i in range(n):
        im=cv2.imread('/tmp/hd/%s_%d.png'%(s,i)); h=im.shape[0]; bg=im[:,:10].mean((0,1)); w=560 if s in('face','side','back') else 760; x0=(2160-w)//2+(40 if s=='face' else 0); y0={'face':90,'side':120,'back':120}.get(s,60); o.append(cv2.resize(im[y0:y0+w,x0:x0+w],(640,640),interpolation=cv2.INTER_CUBIC))
    rows.append(np.hstack(o))
cv2.imwrite('/tmp/a.jpg',np.vstack(rows),[cv2.IMWRITE_JPEG_QUALITY,91])
PY
