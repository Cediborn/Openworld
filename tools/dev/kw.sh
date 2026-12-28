#!/bin/bash
# kw.sh <label> <cols> <width> <views name:x;h;z;lx;lh;lz;hour,...>: pictures of the world as the PC draws it (FLAGS=--mobile: as phones do)
L=$1; C=$2; W=$3; shift 3; rm -rf /tmp/$L
R=${R:-gl} RES=${RES:-1280x720} TMO=${TMO:-590} UD=/tmp/ud_kw ~/tools/shot.sh place_shot.gd /tmp/$L.log /tmp/$L $FLAGS --wait=${WAIT:-6} "$*"
grep -c "SCRIPT ERROR" /tmp/$L.log
python3 ~/tools/sheet.py /tmp/$L.jpg $C $W $(ls -tr /tmp/$L/*.png)
