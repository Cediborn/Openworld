#!/bin/bash
# snap_ref.sh <label> <git ref> [parallel] < list: tests what is committed at a ref, in a copy
L=$1; R=$2; P=${3:-2}; S=/tmp/snap_$L; rm -rf $S; mkdir -p $S /tmp/log_$L; rm -f /tmp/log_$L/*
git -C /home/claude/openworld archive $R game production | tar -x -C $S
mkdir -p $S/game/assets/vendor; ln -s /home/claude/openworld/game/assets/vendor/polyhaven $S/game/assets/vendor/polyhaven
cp -a /home/claude/openworld/game/.godot $S/game/ ; cd $S/game; timeout 900 ~/godot/godot --headless --path . --import >/tmp/log_$L/import.txt 2>&1
xargs -d '\n' -P $P -I{} ~/tools/run_one.sh "{}" $L
echo DONE >> /tmp/log_$L/RESULTS
