#!/bin/bash
# snap_test.sh <label> [parallel] < list: copies the working tree and runs tests there
L=$1; P=${2:-2}; S=/tmp/snap_$L; rm -rf $S; mkdir -p $S /tmp/log_$L; rm -f /tmp/log_$L/*
cp -a /home/claude/openworld/game $S/; cp -a /home/claude/openworld/production $S/ 2>/dev/null
cd $S/game; timeout 900 ~/godot/godot --headless --path . --import >/tmp/log_$L/import.txt 2>&1
xargs -d '\n' -P $P -I{} ~/tools/run_one.sh "{}" $L
echo DONE >> /tmp/log_$L/RESULTS
