#!/usr/bin/env python3
"""places of the old town (its own ground: tree at 0,14, door towards -y, open ground round 0,-8) as kw.sh / place_shot wants them.
ot.py shot "name:x;h;y;look x;h;y;hour" ... | ot.py stand "boadu;x;y;facing(0 = at the tree);clip" ..."""
import sys, math
C, R = (511.0, 703.0), -2.601
def w(x, y):
    z = -y
    return C[0] + x * math.cos(R) + z * math.sin(R), C[1] - x * math.sin(R) + z * math.cos(R)
k = sys.argv[1]; out = []
for a in sys.argv[2:]:
    if k == "shot":
        n, s = a.split(":"); v = [float(q) for q in s.split(";")]; e = w(v[0], v[2]); l = w(v[3], v[5])
        out.append("%s:%.2f;%s;%.2f;%.2f;%s;%.2f;%s" % (n, e[0], v[1], e[1], l[0], v[4], l[1], v[6]))
    else:
        q = a.split(";"); p = w(float(q[1]), float(q[2])); out.append("%s;%.2f;%.2f;%.1f;%s" % (q[0], p[0], p[1], math.degrees(R) + 180 + float(q[3]), q[4]))
print(("," if k == "shot" else "|").join(out))
