"""Reachability check for a Blender-built site, from its colliders alone (no game needed).
Grids the site at 0.5 m; a cell can be stood on at each collider top (or the ground) with 1.8 m
of headroom for a 0.3 m-radius walker; neighbours join when the step is small (0.15 m, or 0.4 m on
a ramp). Walks from the site's gate and reports every room that cannot be reached.
  python3 check_site.py game/data/sites/red_fort.json [start_spot]"""
import json, sys, math, os
import numpy as np
from collections import deque

CELL, R, HEAD, STEP, RAMP = float(os.environ.get("CELL", "0.5")), 0.3, 1.75, 0.16, 0.42

site = json.load(open(sys.argv[1]))
start = sys.argv[2] if len(sys.argv) > 2 else "gate_out"
cols = site["colliders"]
w, d = site["size"]
x0, z0 = -w / 2 - 20, -d / 2 - 20
nx, nz = int((w + 40) / CELL), int((d + 40) / CELL)
gx = x0 + (np.arange(nx) + 0.5) * CELL
gz = z0 + (np.arange(nz) + 0.5) * CELL
X, Z = np.meshgrid(gx, gz, indexing="ij")

surfaces = [[[0.0] for _ in range(nz)] for _ in range(nx)]
ramp = set()
boxes = []
for c in cols:
    (cx, cy, cz), (sx, sy, sz), (p, yaw) = c["c"], c["s"], c["r"]
    # local axes in game space: Basis.from_euler((p, yaw, 0)) YXZ = Ry(yaw) * Rx(p)
    cyw, syw, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(p), math.sin(p)
    ax = np.array([cyw, 0, -syw])
    ay = np.array([syw * sp, cp, cyw * sp])
    az = np.array([syw * cp, -sp, cyw * cp])
    boxes.append((np.array([cx, cy, cz]), np.array([sx, sy, sz]) / 2, ax, ay, az))
    hx = abs(ax[0]) * sx / 2 + abs(ay[0]) * sy / 2 + abs(az[0]) * sz / 2
    hz = abs(ax[2]) * sx / 2 + abs(ay[2]) * sy / 2 + abs(az[2]) * sz / 2
    i0, i1 = max(0, int((cx - hx - x0) / CELL)), min(nx - 1, int((cx + hx - x0) / CELL))
    j0, j1 = max(0, int((cz - hz - z0) / CELL)), min(nz - 1, int((cz + hz - z0) / CELL))
    if i1 < i0 or j1 < j0:
        continue
    px, pz = X[i0:i1 + 1, j0:j1 + 1] - cx, Z[i0:i1 + 1, j0:j1 + 1] - cz
    # top face: points with local x, z inside and on the +y face: solve for height along world y
    # local coords of (px, h, pz): lx = ax.(p), lz = az.(p); ly = ay.(p). On top face ly = sy/2.
    # p = (px, h - cy, pz): ly = ay0*px + ay1*(h - cy) + ay2*pz = sy/2 -> h
    if abs(ay[1]) < 0.3:
        continue
    h = cy + (sy / 2 - ay[0] * px - ay[2] * pz) / ay[1]
    lx = ax[0] * px + ax[1] * (h - cy) + ax[2] * pz
    lz = az[0] * px + az[1] * (h - cy) + az[2] * pz
    ok = (np.abs(lx) <= sx / 2) & (np.abs(lz) <= sz / 2)
    for (i, j) in zip(*np.nonzero(ok)):
        surfaces[i0 + i][j0 + j].append(float(h[i, j]))
        if abs(p) > 0.05:
            ramp.add((i0 + i, j0 + j, round(float(h[i, j]), 2)))

# headroom: inflate every box by R and test points on the walker's axis
B_c = np.array([b[0] for b in boxes]); B_h = np.array([b[1] for b in boxes])
B_ax = np.array([b[2] for b in boxes]); B_ay = np.array([b[3] for b in boxes]); B_az = np.array([b[4] for b in boxes])


def clear(x, h, z):
    for dy in (0.5, 1.1, HEAD):      # from knee height up: the capsule steps over small lips
        p = np.array([x, h + dy, z]) - B_c
        lx = np.abs((p * B_ax).sum(1)); ly = np.abs((p * B_ay).sum(1)); lz = np.abs((p * B_az).sum(1))
        inside = (lx < B_h[:, 0] + R) & (ly < B_h[:, 1] + 0.15) & (lz < B_h[:, 2] + R)
        if inside.any():
            return False
    return True


# BFS over (i, j, k) where k indexes the surface list
cache = {}


def ok(i, j, k):
    key = (i, j, k)
    if key not in cache:
        cache[key] = clear(gx[i], surfaces[i][j][k], gz[j])
    return cache[key]


def cell_of(x, z):
    return int((x - x0) / CELL), int((z - z0) / CELL)


def nearest_k(i, j, y):
    hs = surfaces[i][j]
    return min(range(len(hs)), key=lambda k: abs(hs[k] - y))


sp = site["spots"][start]
si, sj = cell_of(sp[0], sp[2])
sk = nearest_k(si, sj, sp[1])
seen = {(si, sj, sk)}
q = deque([(si, sj, sk)])
while q:
    i, j, k = q.popleft()
    h = surfaces[i][j][k]
    for (di, dj) in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        a, b = i + di, j + dj
        if not (0 <= a < nx and 0 <= b < nz):
            continue
        for k2, h2 in enumerate(surfaces[a][b]):
            if (a, b, k2) in seen:
                continue
            lim = RAMP if ((i, j, round(h, 2)) in ramp or (a, b, round(h2, 2)) in ramp) else STEP
            if abs(h2 - h) <= lim and ok(a, b, k2):
                seen.add((a, b, k2))
                q.append((a, b, k2))

reach = {}
for (i, j, k) in seen:
    reach.setdefault((i, j), []).append(surfaces[i][j][k])
bad = 0
targets = [(r["name"], r["c"]) for r in site["rooms"]] + [(n, p) for n, p in site["spots"].items()]
for (name, c) in targets:
    i, j = cell_of(c[0], c[2])
    found = False
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            for h in reach.get((i + di, j + dj), []):
                if abs(h - c[1]) < 0.5:
                    found = True
    if not found:
        bad += 1
        hs = sorted(set(round(v, 2) for v in surfaces[i][j]))
        print("UNREACHED %-34s at %s  surfaces here: %s" % (name, [round(v, 1) for v in c], hs[:8]))
print("%d of %d rooms/spots reached (%d cells walkable)" % (len(targets) - bad, len(targets), len(seen)))
sys.exit(1 if bad else 0)
