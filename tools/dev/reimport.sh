#!/bin/bash
# registers new scripts and assets, then checks that everything parses
cd ${DIR:-/home/claude/openworld}/game
XDG_DATA_HOME=/tmp/ud1 timeout 400 ~/godot/godot --headless --path . --import 2>&1 | grep -i "error" | sort | uniq -c | head -8
XDG_DATA_HOME=/tmp/ud1 timeout 200 ~/godot/godot --headless --path . -s ${DIR:-/home/claude/openworld}/tools/dev/parse.gd 2>&1 | grep -v "^Godot\|^$" | grep -i "error\|parsed\|res://" | head -${1:-12}
