#!/bin/bash
# the trees of Kwaeso in the sun: south.sh [leaves:..] b k u  -> /tmp/a.jpg
cd /home/claude/openworld/game/tools/blender; P=~/bpyenv/bin/python
[ -n "$1" ] && [ "$1" != "-" ] && timeout 400 $P south_trees.py $1 2>&1 | grep -v "^00:\|INFO\|Saved\|^$" | tail -5
shift; L=""
for k in $*; do case $k in b) n=BaobabA,BaobabB,BaobabC;; k) n=KapokA,KapokB,KapokC;; u) n=BroadA,BroadB,BroadC;; esac
timeout 280 $P south_trees.py preview:$n 2>&1 | grep -v "^00:\|INFO\|Saved\|^$" | tail -5; cp /tmp/south_trees.png /tmp/st_$k.png; L="$L$k"; done
$P -c "
import cv2
a=[cv2.resize(cv2.imread('/tmp/st_%s.png'%k),(1200,507),interpolation=cv2.INTER_AREA) for k in '$L']; cv2.imwrite('/tmp/a.jpg',cv2.vconcat(a))"
