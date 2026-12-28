"""The great silk-cotton tree of the first Kwaeso (act 4), as old as the world, and the green that has grown over the
broken walls round it, from the owner's picture (production/qa/reference/act4/old_town.jpg). Its roots stand out from the
bole like walls and run on over the ground; the stool house sits between the two in front. One low bough is broad enough
to walk on: a liana hangs from its end.

    python old_tree.py [--look]     (after old_town.py, whose walls it reads from data/sites/old_town.json)
writes  assets/vegetation/old_tree.glb    OldTree_near, _lite (bark, leaves), Creepers (leaves of the silk-cotton tree),
                                          Ferns (broad leaves), all in the site's own (game) frame
        data/sites/old_tree.json          what is solid of it, the bough, the liana, and the ends of the boughs
Author: Claude (NAMAROTH).
"""
import json
import math
import os
import random
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import south_trees as S
from east_trees import cell4, sheet, sky
from trees import OUT, UP, Mesh, fresh, limb, path, render, unit

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "data", "sites")
AT = np.array((0.0, 0.0, -14.0))          # where it stands in the site
TOP = 12.3                                 # where the bole divides: a floor you can stand on
rnd = random.Random(77)
V = lambda *p: np.array(p, float)


def girth(y):
    """The bole's radius without its folds."""
    return 2.35 + 1.15 * math.exp(-max(0.0, y) / 2.4) + 0.25 * math.exp(-((y - 11.2) / 1.4) ** 2)


# The two roots beside the house come round its corners; the others run straight out. Points from the tree's middle.
FRONT = [((1.7, 10.4, 1.3), 0.45), ((2.5, 7.6, 1.8), 0.72), ((3.7, 5.0, 2.3), 0.86), ((5.2, 3.0, 3.6), 0.84), ((6.3, 1.75, 6.0), 0.72), ((6.9, 1.02, 8.9), 0.56), ((7.7, 0.55, 11.9), 0.42), ((9.1, 0.22, 14.6), 0.27), ((10.2, -0.12, 17.2), 0.10)]
FORKS = [(4, [(8.6, 0.72, 6.6), (11.2, 0.34, 7.6), (13.4, 0.10, 7.2), (15.2, -0.15, 8.4)], 0.40), (5, [(8.9, 0.42, 10.2), (10.9, 0.18, 12.0), (13.0, -0.12, 12.6)], 0.30), (6, [(6.6, 0.26, 13.6), (5.0, 0.12, 15.0), (3.9, -0.12, 16.0)], 0.24), (7, [(10.9, 0.12, 14.2), (12.4, -0.12, 15.2)], 0.15)]


def roots():
    """[(points, radii, whether it is a wall under it)]"""
    out = []
    for s in (1, -1):
        wob = lambda p, k: V(s * p[0] * (1 + 0.05 * math.sin(k * 2.1 + s)), p[1], p[2] + 0.35 * math.sin(k * 1.7 + 2 * s) * (k > 4))
        P = [wob(p, k) for k, (p, _) in enumerate(FRONT)]
        out.append((P, [r for _, r in FRONT], True))
        for k, (i, pts, r) in enumerate(FORKS):
            q = [P[i]] + [wob(p, 5 + k + j * 0.6) for j, p in enumerate(pts)]
            out.append((q, list(np.linspace(r, 0.06, len(q)) ** 0.9 * r ** 0.1), False))
    for n, deg in enumerate((92, 128, 164, 200, 236, 270)):
        a0 = math.radians(deg) + rnd.uniform(-0.08, 0.08)
        far = rnd.uniform(13.5, 18.0)
        bend, ph = rnd.uniform(0.10, 0.22) * rnd.choice((-1, 1)), rnd.uniform(0, 6)
        P, rr = [], []
        for t, y, r in ((0.10, 10.2, 0.45), (0.145, 7.4, 0.72), (0.21, 4.8, 0.86), (0.30, 2.8, 0.84), (0.41, 1.55, 0.72), (0.53, 0.88, 0.56), (0.66, 0.48, 0.41), (0.82, 0.18, 0.26), (1.0, -0.15, 0.09)):
            a = a0 + bend * max(0.0, t - 0.25) * 2.2 + 0.07 * math.sin(t * 9 + ph) * (t > 0.3)
            P.append(V(math.sin(a) * far * t, y, math.cos(a) * far * t))
            rr.append(r * rnd.uniform(0.9, 1.1))
        out.append((P, rr, True))
        for i, side in ((4, 1), (5, -1), (6, 1)):
            q = [P[i]]
            d = unit((P[i + 1] - P[i - 1]) * (1, 0, 1))
            w = V(-d[2], 0, d[0]) * side
            for j in range(1, 4):
                q.append(P[i] * (1, 0, 1) + d * 1.5 * j * (1 - 0.1 * j) + w * (0.85 * j + 0.35 * math.sin(j * 1.9 + ph)) + UP * (P[i][1] * (0.55, 0.22, -0.12)[j - 1] - (0.12 if j == 3 else 0)))
            out.append((q, list(np.linspace(rr[i] * 0.62, 0.06, 4)), False))
    return out


def dense(P, r, n):
    """The same line in more points (Catmull-Rom), and its thickness."""
    P, r = [np.asarray(p, float) for p in P], list(r)
    Q = [2 * P[0] - P[1]] + P + [2 * P[-1] - P[-2]]
    pts, rr = [], []
    for i in range(len(P) - 1):
        a, b, c, d = Q[i:i + 4]
        for k in range(n):
            t = k / n
            pts.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
            rr.append(r[i] * (1 - t) + r[i + 1] * t)
    return np.array(pts + [P[-1]]), np.array(rr + [r[-1]])


def fin(m, P, r, light):
    """The wall under a root, from its back down to the ground and in to the bole."""
    keep = [i for i in range(len(P)) if P[i][1] > 0.75]
    P, r = P[keep], r[keep]
    rows = 6
    for s in (-1, 1):
        o = len(m.v)
        run = 0.0
        v, nn, cc, uv, f = [], [], [], [], []
        for i, p in enumerate(P):
            d = unit((P[min(i + 1, len(P) - 1)] - P[max(0, i - 1)]) * (1, 0, 1))
            w = V(-d[2], 0, d[0]) * s
            if i:
                run += float(np.linalg.norm((p - P[i - 1]) * (1, 0, 1)))
            for j in range(rows + 1):
                q = j / rows
                y = -0.3 + (p[1] + 0.3) * q
                off = r[i] * (0.80 + 0.45 * (1 - q) ** 3 + 0.10 * math.sin(y * 2.3 + i))
                v.append(p * (1, 0, 1) + UP * y + w * off)
                nn.append(unit(w + UP * 0.12))
                cc.append((light(v[-1]), 0.35 * (1 - q) + 0.15, 0.0))
                uv.append((run / 1.6 + 0.3 * s, y / 1.7))
        n = rows + 1
        for i in range(len(P) - 1):
            for j in range(rows):
                q = (i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1)
                a, b, c = (np.array(v[q[k]]) for k in (0, 1, 3))
                f.append(q if np.cross(b - a, c - a) @ nn[q[0]] > 0 else q[::-1])
        m.add(v, nn, cc, uv, f, 0)


LIMBS = [(20, 0.92, 21.0, 27.5), (72, 1.00, 22.0, 25.0), (118, 0.88, 19.0, 29.0), (166, 0.98, 21.0, 26.5), (214, 0.92, 20.0, 30.0), (262, 0.95, 22.0, 25.5), (318, 1.02, 23.0, 26.0)]
WALK = [(0.0, 0.0, 0.0)]


def boughs(lite):
    """The seven that go up, the two that go out low, and what grows out of them: [(points, radii)], the leaves' pads."""
    r2 = random.Random(5)
    out, pads, low = [], [], []

    def ray(deg, rho, y):
        a = math.radians(deg)
        return V(math.sin(a) * rho, y, math.cos(a) * rho)

    def pad(c, k=1.0):
        pads.append((c + UP * 0.5, r2.uniform(2.7, 3.6) * k, r2.uniform(1.15, 1.55) * k))

    def twig(p, d, L, r0, depth):
        d = unit(d)
        end = p + d * L + UP * L * 0.12
        q = path(p, end, d + UP * 0.35, 4, 0.10, r2)
        out.append((q, r0 * (1 - 0.72 * np.linspace(0, 1, len(q)))))
        pad(q[-1], 0.92 if depth else 1.0)
        if depth == 0:
            for s in (-1, 1):
                w = V(-d[2], 0, d[0]) * s
                twig(q[2], d * 0.6 + w * 0.9 + UP * r2.uniform(-0.05, 0.5), L * r2.uniform(0.55, 0.75), r0 * 0.5, 1)
    for deg, r, far, high in LIMBS:
        P = [ray(deg, 1.25, 9.6), ray(deg + 2, 1.75, 12.2), ray(deg + 5, 3.5, 16.0), ray(deg + 2, 7.2, 20.2), ray(deg - 6, 12.2, high - 2.5), ray(deg - 2, 17.0, high - 0.6), ray(deg + 5, far, high - 0.4)]
        q, rr = dense(P, [r * 0.8, r, r * 0.84, r * 0.62, r * 0.42, r * 0.25, r * 0.09], 1 if lite else 3)
        out.append((q, rr))
        pad(P[-1])
        for i, t in ((3, 0.62), (4, 0.5), (4, 0.95), (5, 0.6)):
            a = P[i] + (P[min(i + 1, 6)] - P[i]) * (t - 0.5)
            d = unit((P[i] - P[i - 1]) * (1, 0.4, 1))
            for s in (-1, 1):
                w = V(-d[2], 0, d[0]) * s
                twig(a, d * 0.55 + w + UP * r2.uniform(0.1, 0.9), r2.uniform(4.0, 5.6) * (1.0 if i < 5 else 0.7), r * (0.34 if i == 3 else 0.24), 0 if (i < 5 and t < 0.9) else 1)
    # out low: the one on the left can be walked on
    for deg, pts, r in ((-76, ((1.6, 9.9), (4.5, 10.45), (8.5, 10.6), (12.4, 10.5), (16.5, 11.7), (21.0, 14.2)), (1.0, 0.92, 0.80, 0.64, 0.38, 0.12)),
                        (64, ((1.6, 10.6), (4.4, 11.9), (8.2, 13.0), (12.4, 13.4), (17.0, 14.8), (21.5, 17.0)), (0.95, 0.80, 0.62, 0.46, 0.28, 0.10))):
        P = [ray(deg + 3 * math.sin(k * 1.7), rho, y) for k, (rho, y) in enumerate(pts)]
        q, rr = dense(P, r, 1 if lite else 4)
        out.append((q, rr))
        low.append(P)
        pad(P[-1])
        for i in (4,) if deg < 0 else (3, 4):
            d = unit((P[i] - P[i - 1]) * (1, 0.3, 1))
            for s in (-1, 1):
                w = V(-d[2], 0, d[0]) * s
                twig(P[i], d * 0.7 + w + UP * 0.35, r2.uniform(3.6, 5.0), r[i] * 0.55, 0)
    return out, pads, low


def tree(lite):
    m = Mesh()
    B, pads, low = boughs(lite)
    high = [p for p in pads]

    def light(p):
        return min(1.0, 0.34 + 0.58 * min(1.0, sky(np.asarray(p, float) + UP * 0.3, high, 0.16, 18)))
    R = roots()
    folds = [math.atan2(P[0][2], P[0][0]) for P, _, w in R if w]
    # the bole, folded where its roots begin, and flat on top where it divides
    ys = [-0.5, 0.4, 2.4, 5.0, 8.0, 10.6, TOP - 0.35, TOP] if lite else [-0.5, 0.0, 0.8, 1.8, 3.0, 4.4, 6.0, 7.6, 9.2, 10.6, 11.6, TOP - 0.25, TOP]
    sides = 18 if lite else 40
    pts = np.array([(0.0, y, 0.0) for y in ys])
    a = unit(np.cross(pts[1] - pts[0], (0.31, 0.17, 0.93)))
    b = np.cross(unit(pts[1] - pts[0]), a)
    rows = []
    for y in ys:
        row = []
        for k in range(sides):
            th = math.tau * k / sides
            d = a * math.cos(th) + b * math.sin(th)
            at = math.atan2(d[2], d[0])
            near = max(math.exp(-(((at - f + math.pi) % math.tau - math.pi) / 0.20) ** 2) for f in folds)
            row.append(girth(y) * (0.93 + 0.17 * near + 0.03 * math.sin(5 * at + y)) * (0.90 if y == TOP else 1.0))
        rows.append(row)
    limb(m, pts, np.array(rows), sides, [light((0, y, girth(y) + 0.5)) for y in ys], 0.5, around=9)
    cap = [V(math.cos(math.tau * k / sides), 0, math.sin(math.tau * k / sides)) * girth(TOP) * 0.90 + UP * TOP for k in range(sides)]
    m.add([V(0, TOP - 0.10, 0)] + cap, [UP] * (sides + 1), [(0.62, 0.95, 0)] * (sides + 1), [(p[0] / 1.7, p[2] / 1.7) for p in [V(0, 0, 0)] + cap], [(0, 1 + (k + 1) % sides, 1 + k) for k in range(sides)], 0)
    for P, r, wall in R:
        q, rr = dense(P, r, (2 if wall else 1) if lite else 4)
        limb(m, q, rr, 6 if lite else (11 if wall else 7), [light(p + UP * r_) for p, r_ in zip(q, rr)], 0.95)
        if wall:
            fin(m, q, rr, light)
    for q, rr in B:
        big = rr[0] > 0.45
        limb(m, q, rr, (7 if big else 4) if lite else (12 if big else 6), [light(p) for p in q], 0.75 if big else 0.4)
    # lianas
    r3 = random.Random(9)
    for i in range(10 if lite else 26):
        q, rr = B[r3.randrange(len(B))]
        k = r3.randrange(len(q) // 2, len(q))
        p = q[k]
        if p[1] < 9 or (abs(p[0]) < 6 and p[2] > 0):
            continue
        L = r3.uniform(4.0, p[1] - 1.2)
        side = V(r3.uniform(-0.6, 0.6), 0, r3.uniform(-0.6, 0.6))
        pts = np.array([p - UP * L * t + side * math.sin(t * 3.0) for t in np.linspace(0, 1, 4 if lite else 8)])
        limb(m, pts, np.linspace(0.05, 0.025, len(pts)), 3 if lite else 5, 0.6, 0.2)
    # leaves
    mid = V(0, 17.0, 0)

    def normals(q):
        c, r, h = min(pads, key=lambda e: float(np.linalg.norm((q - e[0]) / (e[1], e[2], e[1]))))
        return unit(unit((q - c) / (r, h, r)) * 0.75 + UP * 0.35 + unit(q - mid) * 0.35)
    spots = []
    r4 = random.Random(13)
    for c, r, h in pads:
        cnt = round((4.2 if lite else 9.5) * r * r / 9.0)
        off = r4.uniform(0, 6)
        for i in range(cnt):
            y = 1 - 1.5 * (i + 0.5) / cnt
            q = math.sqrt(max(0.0, 1 - y * y))
            t = i * 2.399963 + off
            d = V(math.cos(t) * q, y, math.sin(t) * q)
            spots.append((c + d * (r, h, r) * r4.uniform(0.6, 1.0), unit(d * (1, 1.3, 1) + UP * 0.4 + V(*[r4.uniform(-0.35, 0.35) for _ in range(3)]))))
    lit = np.array([sky(p + n * 0.3, pads, 0.30, 20) for p, n in spots])
    lit = np.clip(lit / np.percentile(lit, 88), 0, 1) ** 0.9
    for (p, n), l in zip(spots, lit):
        size = r4.uniform(3.3, 4.2) if lite else r4.uniform(2.2, 2.9)
        sheet(m, p, n, (r4.uniform(-1, 1), 0.1, r4.uniform(-1, 1)), size, size, cell4(r4.randrange(4), r4, True), float(l), r4.random(), normals, 0.5, 0.0 if lite else 0.15)
    return m, R, B, low


# ---------- What has grown over the walls ----------

def green():
    site = json.load(open(os.path.join(DATA, "old_town.json")))
    ferns, creep = Mesh(), Mesh()
    r = random.Random(21)

    def tuft(x, y, z, w, cells, lean=None):
        """Leaves springing from one place."""
        at = V(x, z, -y)

        def normals(q):
            return unit(unit(q - at + UP * 0.1) * 0.6 + UP * 0.7)
        n = 3 if w < 0.8 else 4
        t0 = r.uniform(0, 3.14)
        for i in range(n):
            t = t0 + math.pi * i / n + r.uniform(-0.2, 0.2)
            along = unit(UP + V(r.uniform(-0.3, 0.3), 0, r.uniform(-0.3, 0.3)) + (lean if lean is not None else 0))
            face = unit(np.cross(along, V(math.cos(t), 0, math.sin(t))))
            s = w * r.uniform(1.0, 1.3)
            S.upright(ferns, at, face, along, s, r.choice(cells), r, r.uniform(0.62, 0.9), normals, 0.6)
    for x, y, z, w in site["ferns"]:
        tuft(x, y, z, w, (2, 2, 2, 0))
    # round the foot of the walls, between the roots, at the edge of the open ground
    for _ in range(300):
        a, d = r.uniform(0, math.tau), 31 * math.sqrt(r.random())
        x, y = d * math.sin(a), d * math.cos(a)
        if math.hypot(x, y + 8.0) < 11.8 or (abs(x) < 5.6 and 0.0 < y < 11.0) or (abs(x) < 3.4 and y < 0) or math.hypot(x, y - 14) < 4.4:
            continue
        near = min((math.hypot(x - f[0], y - f[1]) for f in site["ferns"]), default=9)
        if r.random() < (0.95 if near < 2.2 else 0.34):
            tuft(x, y, -0.05, r.uniform(0.7, 1.35), (2, 2, 0, 1))
    for x, y, z, yaw, L in site["vines"]:
        out = V(math.cos(yaw), 0, -math.sin(yaw))
        at = V(x, z, -y)
        side = np.cross(UP, out)
        n = max(2, int(L / 0.42))
        for i in range(n):
            t = (i + 0.3) / n
            p = at - UP * L * t + out * (0.10 + 0.10 * math.sin(t * math.pi)) + side * 0.22 * math.sin(i * 1.7 + x)
            s = r.uniform(0.62, 0.92) * (1 - 0.35 * t)
            face = unit(out + UP * 0.35 + side * r.uniform(-0.3, 0.3))
            sheet(creep, p, face, unit(UP + side * r.uniform(-1.5, 1.5)), s, s, cell4(r.randrange(4), r, True), r.uniform(0.6, 0.95), r.random(), lambda q, o=out: unit(o + UP * 0.4), 0.05)
    return ferns, creep


def solid(R, B, low):
    """Boxes for what can be stood on and run into, as BlenderSite wants them (c, s, r: pitch and yaw), in the site's frame."""
    col = []

    def along(q, rr, least, wide=1.7, top=0.0):
        for i in range(len(q) - 1):
            a, b = np.asarray(q[i]), np.asarray(q[i + 1])
            r_ = (rr[i] + rr[i + 1]) / 2
            if r_ < least:
                continue
            d = b - a
            L = float(np.linalg.norm(d))
            c = (a + b) / 2 + AT
            yaw = math.atan2(d[0], d[2])
            pitch = -math.asin(d[1] / L)
            col.append({"c": [round(float(v), 3) for v in c], "s": [round(r_ * wide, 3), round(r_ * 1.7, 3), round(L + r_ * 0.5, 3)], "r": [round(pitch, 4), round(yaw, 4)]})
    for P, r, wall in R:
        q, rr = dense(P, r, 1)
        if wall:                       # (its steep upper part stands before the bole: a wall, not something to run up)
            for i in range(len(q) - 1):
                a, b = q[i], q[i + 1]
                if min(a[1], b[1]) > 0.9:
                    d = (b - a) * (1, 0, 1)
                    L = float(np.linalg.norm(d))
                    hh = float(min(a[1], b[1]))
                    c = (a + b) / 2 * (1, 0, 1) + AT + UP * hh / 2
                    col.append({"c": [round(float(v), 3) for v in c], "s": [round((rr[i] + rr[i + 1]) * 0.80, 3), round(hh, 3), round(L + 0.3, 3)], "r": [0.0, round(math.atan2(d[0], d[2]), 4)]})
            along(q[3:], rr[3:], 0.20)
        else:
            along(q, rr, 0.16)
    # the bole, in eight sides, and the floor where it divides
    for k in range(4):
        w = 2 * girth(5) * math.tan(math.pi / 8)
        col.append({"c": [float(AT[0]), TOP / 2 - 0.05, float(AT[2])], "s": [round(w, 3), TOP - 0.1, round(2 * girth(5), 3)], "r": [0.0, round(math.pi / 4 * k, 4)]})
    # the bough on the left
    q, rr = dense(low[0], (1.0, 0.92, 0.80, 0.64, 0.38, 0.12), 3)
    walk = [(p, r_) for p, r_ in zip(q, rr) if np.hypot(p[0], p[2]) < 13.6]
    for (a, ra), (b, rb) in zip(walk[:-1], walk[1:]):
        d = b - a
        L = float(np.linalg.norm(d))
        r_ = (ra + rb) / 2
        c = (a + b) / 2 + AT + UP * (r_ * 0.93 - 0.2)
        yaw, pitch = math.atan2(d[0], d[2]), -math.asin(d[1] / L)
        col.append({"c": [round(float(v), 3) for v in c], "s": [round(max(1.5, r_ * 2), 3), 0.4, round(L + 0.25, 3)], "r": [round(pitch, 4), round(yaw, 4)]})
        side = unit(np.cross(UP, d))
        for s in (-1, 1):               # nobody falls off by accident
            e = c + side * s * (max(1.5, r_ * 2) / 2 + 0.05) + UP * 0.55
            col.append({"c": [round(float(v), 3) for v in e], "s": [0.1, 0.9, round(L + 0.25, 3)], "r": [round(pitch, 4), round(yaw, 4)]})
    return col, [[round(float(v), 3) for v in p + AT + UP * r_ * 0.93] for p, r_ in walk]


def export():
    fresh()
    mats = [bpy.data.materials.new(n) for n in ("bark", "leaf")]
    obs = []
    for lite in (False, True):
        m, R, B, low = tree(lite)
        m.v = [tuple(np.array(p) + AT) for p in m.v]
        print("OldTree", "lite" if lite else "near", m.tris(), "tris; %.1f m tall, %.1f m wide" % (max(p[1] for p in m.v), 2 * max(abs(p[0]) for p in m.v)))
        obs.append(m.object("OldTree" + ("_lite" if lite else "_near"), mats))
    ferns, creep = green()
    for name, m in (("Ferns", ferns), ("Creepers", creep)):
        m.m = [0] * len(m.f)
        print(name, m.tris(), "tris")
        obs.append(m.object(name, [mats[1]]))
    col, walk = solid(R, B, low)
    ends = [[round(float(v), 2) for v in q[-1] + AT] for q, rr in B if rr[0] > 0.45]
    json.dump({"_comment": "Written by tools/blender/old_tree.py: what is solid of the great tree (boxes, as in old_town.json), the bough that can be walked on, the ends of its great boughs. The site's frame.", "colliders": col, "walk": walk, "ends": ends,
               "boughs": [[[round(float(v), 2) for v in p + AT] for p in q] for q, rr in B if rr[0] > 0.45], "top": [0.0, TOP, float(AT[2])], "round": round(girth(TOP) * 0.9, 2)},
              open(os.path.join(DATA, "old_tree.json"), "w"), separators=(",", ":"))
    for o in bpy.context.scene.objects:
        o.select_set(o in obs)
    bpy.ops.export_scene.gltf(filepath=OUT + "old_tree.glb", export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE",
                              export_active_vertex_color_when_no_material=True, export_animations=False, export_tangents=False)
    print("wrote old_tree.glb: %.2f MB, %d boxes" % (os.path.getsize(OUT + "old_tree.glb") / 1e6, len(col)))


if __name__ == "__main__":
    export()
