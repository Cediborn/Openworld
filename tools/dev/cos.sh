#!/bin/bash
# cos.sh <file.py> [arg]: makes a costume and puts both sheets of it into /tmp/s.jpg (nothing if it failed)
cd /home/claude/openworld/tools/creatures/refmodel/costumes; rm -f /tmp/a.jpg /tmp/b.jpg /tmp/s.jpg; ~/bpyenv/bin/python "$@" 2>&1 | grep -v "^INFO\|MeshOpt\|^$" | tail -7
[ -f /tmp/b.jpg ] && ~/bpyenv/bin/python - <<'P'
import cv2,numpy as np
a=cv2.imread('/tmp/a.jpg'); c=cv2.imread('/tmp/b.jpg'); w=max(a.shape[1],c.shape[1]); f=lambda x: cv2.copyMakeBorder(x,0,0,0,w-x.shape[1],cv2.BORDER_CONSTANT); cv2.imwrite('/tmp/s.jpg',np.vstack([f(a),f(c)]))
P
