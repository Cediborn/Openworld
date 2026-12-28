#!/bin/bash
# Makes a fresh workspace ready to work on NAMAROTH: Godot, Blender (as a Python module), the renderer phones use,
# the downloaded materials, and these tools as ~/tools. About ten minutes the first time; safe to run again.
#
#   git clone https://github.com/Cediborn/openworld /home/claude/openworld      (the scripts expect it there)
#   cd /home/claude/openworld && git checkout <branch> && bash tools/dev/setup.sh
set -u
REPO=${REPO:-/home/claude/openworld}      # (another place only to try this script out)
cd "$REPO" || { echo "clone the repo to $REPO first"; exit 1; }
say() { echo "== $*"; }

[ -e ~/tools ] && [ ! -L ~/tools ] || ln -sfn "$REPO/tools/dev" ~/tools
chmod +x tools/dev/*.sh tools/dev/*.py

if [ ! -x ~/godot/godot ]; then
  say "Godot 4.5.1"
  mkdir -p ~/godot && curl -sSL -o ~/godot/g.zip https://github.com/godotengine/godot/releases/download/4.5.1-stable/Godot_v4.5.1-stable_linux.x86_64.zip &&
    (cd ~/godot && unzip -qo g.zip && mv -f Godot_v4.5.1-stable_linux.x86_64 godot && chmod +x godot)
fi

if ! command -v xvfb-run >/dev/null || [ ! -f /usr/share/vulkan/icd.d/lvp_icd.json ]; then
  say "a screen nobody sees, and Vulkan in software (for pictures)"
  (apt-get update -qq && apt-get install -y -qq xvfb mesa-vulkan-drivers libgl1 libvulkan1) >/dev/null 2>&1 || say "could not install them: no pictures, but tests run"
fi

python3 -c "import numpy, scipy, cv2, PIL" 2>/dev/null || { say "Python packages"; pip install -q --break-system-packages numpy scipy opencv-python-headless pillow; }

if [ ! -x ~/bpyenv/bin/python ]; then
  say "Blender 5.3 as a Python module (models, heads, clothes)"
  python3 -m venv ~/bpyenv && ~/bpyenv/bin/pip install -q bpy==5.3.1 numpy scipy opencv-python-headless pillow ai-edge-litert==2.5.0 xatlas pyfqmr scikit-image
fi

if [ ! -d game/assets/vendor/polyhaven/models ]; then
  say "the downloaded materials (branch assets)"
  mkdir -p game/assets/vendor && git fetch -q --depth 1 origin assets && git archive FETCH_HEAD polyhaven | tar -x -C game/assets/vendor
  rm -f game/assets/vendor/polyhaven/models/jacaranda_tree/*.gltf
fi
mkdir -p /tmp/heads /tmp/ud1

say "first import (some minutes), then everything is read once"
cp tools/dev/all_tests.txt /tmp/all_tests.txt
DIR=$REPO ~/tools/reimport.sh 20
say "ready: ~/tools/run_one.sh, snap_test.sh, folk.sh, shot.sh; see tools/dev/README.md"
