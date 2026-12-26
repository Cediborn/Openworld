#!/usr/bin/env python3
"""Views in the places of act 3, in the places' own (Blender) metres:
  at.py court "in:3;1.8;-17;0;4;17;10.5" ["hall:..."] [-- more place_shot.gd arguments]  -> /tmp/a.jpg
A view: name:eye x;height over the place's ground;y;look x;height;y;hour. Env: RES, WAIT (seconds), OUT, V=mobile for the phone's renderer.
In --stand= use the same metres: who;x;y;degrees;clip[;size], with the place's own turn added."""
import math, os, subprocess, sys
P = {"court": (600.7, 312.94, 2.82743, 9.0), "foundry": (633.2, 93.2, 5.96902, 9.0), "bazaar": (675.5, 90.0, 2.82743, 9.0), "fort": (635.31, 206.42, 2.82743, 9.0), "jharna": (830.0, -165.0, 0.25, 6.6)}
place = sys.argv[1]
X, Z, r, Y = P[place]
def w(x, y):
    z = -y
    return X + x * math.cos(r) + z * math.sin(r), Z - x * math.sin(r) + z * math.cos(r)
views, more = [], []
a = sys.argv[2:]
if "--" in a:
    more = a[a.index("--") + 1:]; a = a[:a.index("--")]
for v in a:
    n, s = v.split(":"); q = [float(t) for t in s.split(";")]
    e, l = w(q[0], q[2]), w(q[3], q[5])
    views.append("@%s:%.2f;%.2f;%.2f;%.2f;%.2f;%.2f;%s" % (n, e[0], Y + q[1], e[1], l[0], Y + q[4], l[1], q[6]))
if __name__ == "__main__":
    for i, m in enumerate(more):
        if m.startswith("--stand="):
            out = []
            for e in m[8:].split("|"):
                q = e.split(";"); p = w(float(q[1]), float(q[2]))
                out.append(";".join([q[0], "%.2f" % p[0], "%.2f" % p[1], "%.1f" % (float(q[3]) + math.degrees(r))] + q[4:]))
            more[i] = "--stand=" + "|".join(out)
    out = os.environ.get("OUT", "/tmp/at")
    subprocess.run("rm -rf %s; mkdir -p %s" % (out, out), shell=True)
    env = dict(os.environ, RES=os.environ.get("RES", "1280x720"), TMO=os.environ.get("TMO", "590"), UD="/tmp/ud_x")
    if os.environ.get("V") != "mobile":
        env["R"] = "gl"
    subprocess.run([os.path.expanduser("~/tools/shot.sh"), "place_shot.gd", "/tmp/at.log", out, "--mobile", "--sharp", "--wait=" + os.environ.get("WAIT", "5")] + more + [",".join(views)], env=env)
    import cv2, numpy as np
    im = [cv2.imread(os.path.join(out, v.split(":")[0] + ".png")) for v in views]
    im = [i for i in im if i is not None]
    n = 1 if len(im) < 3 else 2
    if len(im) % n: im.append(np.zeros_like(im[0]))
    s = np.vstack([np.hstack(im[i:i + n]) for i in range(0, len(im), n)])
    k = min(1.0, 1500 / s.shape[1]) if n > 1 else min(1.0, 1000 / s.shape[1])
    cv2.imwrite("/tmp/a.jpg", cv2.resize(s, None, fx=k, fy=k, interpolation=cv2.INTER_AREA), [1, 88])
