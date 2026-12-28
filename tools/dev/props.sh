#!/bin/bash
# props.sh <statues/a.glb,sites/b.glb> [gold=1 dist=7 gap=3 high=1.6 aim=1 turn=30]: things in the studio, a picture in /tmp/a.jpg
cd /home/claude/openworld/game; rm -rf /tmp/pr; mkdir -p /tmp/pr; W=$1; shift
RES=${RES:-1440x810} TMO=590 UD=/tmp/ud_pr ~/tools/shot.sh portrait.gd /tmp/pr.log /tmp/pr --mobile --sharp prop:$W shots=row "$@" 2>&1 | grep "ERROR" | tail -5
python3 -c "import cv2; cv2.imwrite('/tmp/a.jpg',cv2.imread('/tmp/pr/row.png'),[1,90])"
