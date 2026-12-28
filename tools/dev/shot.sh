#!/bin/bash
# shot.sh <tool.gd> <log> args...: runs one of tools/*.gd with the renderer phones use (Vulkan "mobile", in software)
# MEM=<file> logs the game's memory every 5 s; R=gl uses the old GL renderer instead (less memory)
T=$1; LOG=$2; shift 2
export MALLOC_ARENA_MAX=${ARENAS:-1} MALLOC_TRIM_THRESHOLD_=131072
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json XDG_DATA_HOME=${UD:-/tmp/udV}
RM="--rendering-method mobile"; [ "$R" = gl ] && RM="--rendering-driver opengl3"
cd ${DIR:-/home/claude/openworld}/game
timeout ${TMO:-1500} xvfb-run -a -s "-screen 0 1280x720x24" ~/godot/godot $RM --resolution ${RES:-1280x720} --path . -s res://tools/$T -- "$@" > $LOG 2>&1 &
W=$!
if [ -n "$MEM" ]; then : > $MEM; while kill -0 $W 2>/dev/null; do ps -eo rss,etimes,args | grep "tools/$T" | grep -v "grep\|xvfb\|timeout" | awk '{printf "%s s  %d MB\n",$2,$1/1024}' | tail -1 >> $MEM; sleep 5; done; fi
wait $W
grep "shot \|pull\|SCRIPT ERROR\|SHADER ERROR\|shard at" -A2 $LOG | grep -v "ALSA\|^--" | head -40
