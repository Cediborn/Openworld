#!/bin/bash
# beast.sh <species> [shots] [more options]: an animal from all round, in /tmp/a.jpg
cd /home/claude/openworld; S=${2:-side,front,back,face,walk,run}; rm -rf /tmp/beast; mkdir -p /tmp/beast; rm -f /tmp/a.jpg
RES=960x640 TMO=500 UD=/tmp/ud_beast ~/tools/shot.sh beast_shot.gd /tmp/beast.log $1 /tmp/beast shots=$S "${@:3}" | grep -v "^shot"; grep "^size" /tmp/beast.log
~/bpyenv/bin/python - $S <<'P'
import cv2,numpy as np,sys
o=[cv2.imread('/tmp/beast/%s.png'%s) for s in sys.argv[1].split(',')]; o=[cv2.resize(x,(720,480)) for x in o if x is not None]
while len(o)%3: o.append(o[0]*0)
cv2.imwrite('/tmp/a.jpg',np.vstack([np.hstack(o[i:i+3]) for i in range(0,len(o),3)]),[1,88])
P
