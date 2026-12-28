#!/bin/bash
# bake the land afresh from the committed files, then draw the map of the corner
cd /home/claude/openworld/game
git checkout -q data/height.bin data/biome.bin data/mask.bin
export XDG_DATA_HOME=$(mktemp -d)
timeout 550 ~/godot/godot --headless --path . -s res://tools/bake_world.gd 2>&1 | grep -v "^$" | grep -v "Godot Engine"
python3 ~/tools/relief.py
