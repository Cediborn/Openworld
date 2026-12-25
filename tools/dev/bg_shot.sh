#!/bin/bash
# bg_shot.sh <name> <tool args...>: place_shot in the background, without the far towns; pictures in /tmp/<name>
N=$1; shift
rm -rf /tmp/$N; LO=${LO:-'--leave-out=The Vermilion Keep,Hanakawa,Kwaeso,Kesargarh,Swanmere Castle,Valcourt Palace,Whitecrest Castle,travellers'}
MEM=/tmp/$N.mem TMO=${TMO:-1200} setsid nohup ~/tools/shot.sh place_shot.gd /tmp/$N.log /tmp/$N --mobile --wait=${WAIT:-6} "$LO" "$@" > /tmp/$N.out 2>&1 &
