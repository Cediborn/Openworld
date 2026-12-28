"""The farmyard, modelled in Blender for scripts/house_kit.gd (HouseKit.piece): the barn,
the wagon and its wheel, the well, hay, barrels, crates, benches and the small things that
stand about a yard. Structures.wagon, .well, .hay, .barrel, .crate and .bench use them, so
every town in the world has them too.

    python farm_kit.py            (bpy from pip, or: blender -b -P farm_kit.py)

Writes assets/sites/farm_kit.glb. Every board is one plank of a photograph, laid along its
own grain; beams are hewn, so their faces wander; stones are cut one by one (stonework.py).
Origins are given with each piece; y = 0 is the ground.
Author: Claude (NAMAROTH).
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import stonework
from stonework import *
from house_kit import At, GREY, origins

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/sites/farm_kit.glb")

# The planks of each photograph (pixels of 1024, across the grain) and how many metres of
# wood one length of the picture is.
ROWS = {
    "board": ([(45, 113), (123, 192), (202, 271), (281, 350), (360, 429), (439, 507), (517, 585), (595, 664), (674, 743), (753, 821), (831, 901), (911, 981)], 2.8, "u"),
    "oak": ([(64, 156), (172, 266), (283, 380), (397, 502), (519, 618), (635, 732), (749, 842)], 2.0, "u"),
    "grey": ([(10, 194), (214, 398), (418, 604), (624, 809), (829, 1013)], 1.9, "v"),
}
WARM = (0.80, 0.70, 0.58)
IRON_ = (0.06, 0.055, 0.052)
HAY = (0.62, 0.49, 0.26)
THATCH = (0.44, 0.375, 0.28)

# Everything I add goes through this: a turned and moved frame (doors on their hinges).
XF = [np.eye(3), np.zeros(3)]


def emit(part, slot, pts, ns, cols, faces, uvs=None):
    M, o = XF
    add(part, slot, [M @ np.asarray(p, float) + o for p in pts], [M @ np.asarray(n, float) for n in ns], cols, faces, uvs)


def turned(yaw, at, tilt=0.0):
    """Sets the frame: turned by yaw about y (and leaning by tilt about x), standing at `at`."""
    c, s = math.cos(yaw), math.sin(yaw)
    ct, st = math.cos(tilt), math.sin(tilt)
    XF[0] = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]) @ np.array([[1, 0, 0], [0, ct, -st], [0, st, ct]])
    XF[1] = np.asarray(at, float)


def level():
    XF[0], XF[1] = np.eye(3), np.zeros(3)


# ---------- Wood ----------

def plank(part, slot, a, b, w, t, face, col, segs=1, edge=0.006, wane=0.0, bow=0.0, taper=1.0, caps=True, ends=0.75, back=None):
    """A board from a to b (the middles of its ends), w wide and t thick, its broad side
    looking along `face`. wane: how far a hewn face wanders; bow: how far it bends that way;
    back: how worn the edges of the far side are (as much as the near side's, unless given)."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = float(np.linalg.norm(b - a))
    T = (b - a) / L
    F = np.asarray(face, float)
    F = unit(F - T * float(F @ T))
    S = np.cross(T, F)
    rows, run, way = ROWS[slot]
    r0, r1 = rows[rnd.randrange(len(rows))]
    if rnd.random() < 0.5:
        r0, r1 = r1, r0
    px = (r1 - r0) / max(w, 1e-6)
    u0 = rnd.random()
    dirn = rnd.choice((-1, 1))
    hw, ht = w / 2, t / 2
    c = min(edge, ht * 0.8, hw * 0.4)
    q = c if back is None else back
    ring = [(-hw + c, ht, 0, 1, r0 + c * px), (hw - c, ht, 0, 1, r1 - c * px), (hw, ht - c, 1, 0, r1), (hw, -ht + q, 1, 0, r1 - (t - c - q) * px),
            (hw - q, -ht, 0, -1, r1 - t * px * 0.9), (-hw + q, -ht, 0, -1, r0 + t * px * 0.9), (-hw, -ht + q, -1, 0, r0 + (t - c - q) * px), (-hw, ht - c, -1, 0, r0)]
    if t > w * 0.6:     # a beam: every side gets its own bit of the plank
        mid = (r0 + r1) / 2
        ring = [(s, f, ns_, nf, v) for (s, f, ns_, nf, _), v in zip(ring, (r0 + 2, r1 - 2, r1, r0, r0 + 2, r1 - 2, r1, r0))]
    pts, ns, cs, uv = [], [], [], []
    for i in range(segs + 1):
        f = i / segs
        k = 1.0 + (taper - 1.0) * f
        o = a + T * (L * f) + F * (bow * 4 * f * (1 - f))
        for j, (s, d, ns_, nf, v) in enumerate(ring):
            js, jd = (rnd.uniform(-wane, wane), rnd.uniform(-wane, wane)) if wane else (0.0, 0.0)
            pts.append(o + S * (s * k + js) + F * (d * k + jd))
            ns.append(S * ns_ + F * nf)
            cs.append(mul(col, rnd.uniform(0.94, 1.05) if segs > 1 else 1.0))
            g = u0 + dirn * L * f / run
            uv.append((g, 1 - v / 1024) if way == "u" else (v / 1024, g))
    n = 8
    faces = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(segs) for j in range(n)]
    emit(part, slot, pts, ns, cs, faces, uv)
    if caps:
        for i, s in ((0, -1), (segs, 1)):
            P = pts[i * n:i * n + n]
            v = (r0 + r1) / 2 / 1024
            U = [(u0 + 0.01 * q[0] / max(hw, 1e-6), 1 - v + 0.02 * q[1] / max(ht, 1e-6)) if way == "u" else (v + 0.02 * q[1] / max(ht, 1e-6), u0 + 0.01 * q[0] / max(hw, 1e-6)) for q in ring]
            emit(part, slot, P, [T * s] * n, [mul(col, ends)] * n, [tuple(range(n))], U)


def baulk(part, a, b, w, h=None, face=(0, 0, 1), col=WARM, wane=0.008, slot="oak"):
    """A hewn timber."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = float(np.linalg.norm(b - a))
    plank(part, slot, a, b, w, h or w, face, mul(col, rnd.uniform(0.86, 1.08)), segs=max(1, round(L / 0.85)), edge=0.022, wane=wane)


def boards(part, slot, f, u0, u1, low, high, t=0.03, d=0.0, width=(0.17, 0.27), col=(1, 1, 1), holes=(), vary=(0.72, 1.08), segs=2, rag=0.03):
    """Upright boards side by side over a wall: low(u) to high(u). f: the wall's frame. holes: (u0, v0, u1, v1)."""
    u = u0
    while u < u1 - 0.02:
        w = min(rnd.uniform(*width), u1 - u)
        if u1 - u - w < width[0] * 0.6:
            w = u1 - u
        m = u + w / 2
        a, b = low(m) - rnd.uniform(0, rag), high(m)
        spans = [(a, b)]
        for h in holes:
            if h[0] < m < h[2]:
                spans = [(a, h[1]), (h[3], b)]
        c = mul(col, rnd.uniform(*vary))
        tilt = rnd.uniform(-0.006, 0.006)
        dd = d + rnd.uniform(-0.004, 0.006)
        for p, q in spans:
            if q - p > 0.05:
                plank(part, slot, f.p(m - tilt, p, dd), f.p(m + tilt, q, dd), w - rnd.uniform(0.004, 0.013), t, f.N, c, segs=max(1, min(segs, round((q - p) / 1.0))), edge=0.005, back=0.0)
        u += w


def strap(part, a, b, w, t, face, col=IRON_):
    """A flat iron bar."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    T = unit(b - a)
    F = np.asarray(face, float)
    F = unit(F - T * float(F @ T))
    S = np.cross(T, F)
    P, N, fc = [], [], []
    for s0, f0, s1, f1, n in ((-1, 1, 1, 1, F), (1, 1, 1, -1, S), (1, -1, -1, -1, -F), (-1, -1, -1, 1, -S)):
        k = len(P)
        for e in (a, b):
            P += [e + S * s0 * w / 2 + F * f0 * t / 2, e + S * s1 * w / 2 + F * f1 * t / 2]
            N += [n, n]
        fc.append((k, k + 1, k + 3, k + 2))
    for e, s in ((a, -1), (b, 1)):
        k = len(P)
        P += [e + S * p * w / 2 + F * q * t / 2 for p, q in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        N += [T * s] * 4
        fc.append((k, k + 1, k + 2, k + 3))
    emit(part, "metal", P, N, [col] * len(P), fc)


def rod(part, slot, pts, r, col, n=6, uvrun=1.0):
    """A round bar, rope or stick along points."""
    P = [np.asarray(p, float) for p in pts]
    R = r if isinstance(r, (list, tuple)) else [r] * len(P)
    A = None
    out, ns, cs, uv = [], [], [], []
    run = 0.0
    for i, p in enumerate(P):
        T = unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])
        if A is None:
            A = unit(np.cross(T, (0.31, 0.17, 0.93)))
        A = unit(A - T * float(A @ T))
        B = np.cross(T, A)
        if i:
            run += float(np.linalg.norm(p - P[i - 1]))
        for k in range(n):
            q = math.tau * k / n
            d = A * math.cos(q) + B * math.sin(q)
            out.append(p + d * R[i])
            ns.append(d)
            cs.append(col)
            row = ROWS.get(slot, (((0, 1024),), 1.0, "u"))[0][0]
            v = (row[0] + (row[1] - row[0]) * abs(2 * k / n - 1)) / 1024
            uv.append((run / uvrun, 1 - v))
    faces = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(len(P) - 1) for k in range(n)]
    faces += [tuple(range(n)), tuple(range((len(P) - 1) * n, len(P) * n))]
    # (the caps share their rim's normals: these are thin things)
    emit(part, slot, out, ns, cs, faces, uv)


def turned_ring(part, slot, prof, n, col, axis="x", vary=0.0, joints=0, c=(0, 0, 0)):
    """A profile [(radius, along)] turned about an axis (x or y) through c: rims, hubs, hoops, buckets."""
    ax = V3(1, 0, 0) if axis == "x" else UP
    e1, e2 = (UP, V3(0, 0, 1)) if axis == "x" else (V3(0, 0, 1), V3(1, 0, 0))
    c = np.asarray(c, float)
    rows, run, way = ROWS.get(slot, (((0, 1024),), 1.0, "u"))
    tone = [rnd.uniform(1 - vary, 1 + vary) for _ in range(joints or 1)]
    ro = max(p[0] for p in prof)
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        l = max(1e-6, math.hypot(r1 - r0, y1 - y0))
        nr, ny = (y1 - y0) / l, -(r1 - r0) / l
        row = rows[rnd.randrange(len(rows))]
        for k in range(n):
            t = tone[int(k * len(tone) / n)]
            P, N, U = [], [], []
            for q in (k, k + 1):
                a = math.tau * q / n
                d = e1 * math.cos(a) + e2 * math.sin(a)
                P += [c + d * r0 + ax * y0, c + d * r1 + ax * y1]
                N += [d * nr + ax * ny] * 2
                g = a * ro / run
                U += [(g, 1 - row[0] / 1024), (g, 1 - (row[0] + min(1.0, l / 0.12) * (row[1] - row[0])) / 1024)]
            emit(part, slot, P, N, [mul(col, t)] * 4, [(0, 1, 3, 2)], U)


# ---------- Straw ----------

def tuft(part, p, d, l, w, col):
    """One stray straw."""
    d = unit(np.asarray(d, float))
    s = unit(np.cross(d, (rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))) * w
    n = unit(np.cross(s, d))
    n = n if n[1] > 0 else -n
    droop = UP * -l * 0.18
    emit(part, "hay", [p - s, p + s, p + d * l * 0.6 + s * 0.7 + droop * 0.3, p + d * l + droop, p + d * l * 0.6 - s * 0.7 + droop * 0.3], [unit(n + UP * 0.6)] * 5, [mul(col, 0.7)] * 2 + [col] * 3, [(0, 1, 2, 3, 4)], [(0.1, 0.1), (0.13, 0.1), (0.13, 0.4), (0.115, 0.6), (0.1, 0.4)])


def heap(part, c, r, h, seed, straws, squash=(1.0, 1.0), power=0.62, col=HAY):
    """A heap of hay: a lumpy dome, combed downhill, straws standing off it all over."""
    c = np.asarray(c, float)
    A, B = 24, 9
    P, N, C, U = [], [], [], []
    def at(i, j):
        t = j / B
        a = math.tau * i / A
        q = 1 - t
        lump = 0.10 * math.sin(a * 3 + seed) * q + 0.07 * math.sin(a * 5 + seed * 2.1 + t * 4) + 0.05 * math.sin(a * 9 + t * 11 + seed)
        rr = r * (max(0.0, math.cos(t * math.pi / 2)) ** power) * (1 + lump * (0.4 + 0.6 * q))
        y = h * (max(0.0, math.sin(t * math.pi / 2)) ** 0.95) * (1 + 0.06 * math.sin(a * 2 + seed) * q) + 0.02 * math.sin(a * 13 + j * 2.0)
        return V3(math.cos(a) * rr * squash[0], y - 0.04, math.sin(a) * rr * squash[1])
    for j in range(B + 1):
        for i in range(A + 1):
            p = at(i, j)
            e = 0.02
            du = at(i + e, j) - at(i - e, j)
            dv = at(i, min(j + e, B)) - at(i, j - e)
            n = np.cross(dv, du)
            n = unit(n) if np.linalg.norm(n) > 1e-9 else UP
            if float(n @ (p * V3(1, 0, 1) + UP * h * 0.4)) < 0:
                n = -n
            P.append(c + p)
            N.append(n)
            C.append(mul(col, (0.55 + 0.5 * (j / B) ** 0.6) * (0.92 + 0.14 * math.sin(i * 2.7 + j * 1.9 + seed))))
            U.append((i / A * math.tau * r / 1.1 + 0.05 * math.sin(j * 1.3), j / B * (r + h) / 1.1))
    w = A + 1
    emit(part, "hay", P, N, C, [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(B) for i in range(A)], U)
    for _ in range(straws):
        j = rnd.random() ** 1.3 * B * 0.97
        i = rnd.random() * A
        p = at(i, j)
        out = unit(p * V3(1, 0, 1)) if j < B * 0.9 else unit(V3(rnd.uniform(-1, 1), 0, rnd.uniform(-1, 1)))
        side = np.cross(out, UP)
        d = out * rnd.uniform(0.2, 1.0) + side * rnd.uniform(-1.0, 1.0) + UP * rnd.uniform(-0.45, 0.5)
        tuft(part, c + p * 0.985, d, rnd.uniform(0.12, 0.34), rnd.uniform(0.004, 0.008), mul(col, rnd.uniform(0.75, 1.35)))


def strewn(part, r, col=HAY):
    """Hay trodden into a floor: a thin, ragged mat, and loose straws lying every way over and round it."""
    n = 13
    step = 2.3 * r / (n - 1)
    P, N, C, U, keep = [], [], [], [], {}
    def lie(x, z):
        a = math.atan2(z, x)
        far = math.hypot(x, z) / (r * (1 + 0.20 * math.sin(a * 2 + 0.7) + 0.13 * math.sin(a * 5 + 2.0) + 0.07 * math.sin(a * 9)))
        lump = 0.5 + 0.3 * math.sin(x * 9.1 + z * 4.3) + 0.2 * math.sin(z * 13.7 - x * 6.1)
        return 0.105 * (1 - far ** 2) * (0.55 + 0.45 * lump) + 0.035 - 0.05 * far
    for j in range(n):
        for i in range(n):
            x, z = -1.15 * r + step * i + rnd.uniform(-0.3, 0.3) * step, -1.15 * r + step * j + rnd.uniform(-0.3, 0.3) * step
            y = lie(x, z)
            e = 0.05
            P.append(V3(x, max(y, -0.03), z))
            N.append(unit(V3(-(lie(x + e, z) - lie(x - e, z)) / (2 * e), 1.0, -(lie(x, z + e) - lie(x, z - e)) / (2 * e))))
            C.append(mul(col, rnd.uniform(0.72, 1.05) * (0.7 + 0.3 * min(1.0, max(0.0, y / 0.08)))))
            U.append((x * 0.8 + 0.03 * math.sin(z * 11), z * 0.8 + 0.03 * math.sin(x * 9)))
            keep[(i, j)] = y > -0.02
    faces = [(j * n + i, (j + 1) * n + i, (j + 1) * n + i + 1, j * n + i + 1) for j in range(n - 1) for i in range(n - 1)
             if any(keep[(i + p, j + q)] for p in (0, 1) for q in (0, 1))]
    emit(part, "hay", P, N, C, faces, U)
    for _ in range(230):
        a, f = rnd.random() * math.tau, 1.25 * r * rnd.random() ** 0.6
        x, z = math.cos(a) * f, math.sin(a) * f
        q = rnd.random() * math.tau
        tuft(part, (x, max(lie(x, z), 0.0) + 0.052, z), V3(math.cos(q), rnd.uniform(-0.04, 0.16), math.sin(q)), rnd.uniform(0.14, 0.36), rnd.uniform(0.004, 0.008), mul(col, rnd.uniform(0.8, 1.45)))


def sheaf(part, foot, top, r, col=HAY):
    """A bound sheaf: a waist with a band round it, ears and stalks fanning out at both ends."""
    foot, top = np.asarray(foot, float), np.asarray(top, float)
    T = unit(top - foot)
    A = unit(np.cross(T, (0.3, 0.1, 0.9)))
    B = np.cross(T, A)
    L = float(np.linalg.norm(top - foot))
    n = 10
    prof = [(0.0, 1.05), (0.25, 0.82), (0.52, 0.6), (0.78, 0.9), (0.95, 1.12), (1.0, 0.55)]
    P, N, C, U = [], [], [], []
    for j, (t, k) in enumerate(prof):
        for i in range(n + 1):
            a = math.tau * i / n
            d = A * math.cos(a) + B * math.sin(a)
            P.append(foot + T * L * t + d * r * k * (1 + 0.08 * math.sin(i * 2.6 + j)))
            N.append(unit(d + T * (0.5 if j >= 4 else 0.0)))
            C.append(mul(col, (0.7 if j == 0 else 1.0) * rnd.uniform(0.82, 1.1) * (1.12 if j >= 3 else 1.0)))
            U.append((i / n * 0.9, t * L / 1.1))
    w = n + 1
    emit(part, "hay", P, N, C, [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(len(prof) - 1) for i in range(n)], U)
    for i in range(26):
        a = rnd.random() * math.tau
        d = A * math.cos(a) + B * math.sin(a)
        up = i < 18
        p = foot + T * L * (0.9 if up else 0.06) + d * r * rnd.uniform(0.3, 1.0)
        tuft(part, p, (T if up else -T) * 1.0 + d * rnd.uniform(0.2, 0.8), rnd.uniform(0.12, 0.26), 0.007, mul(col, rnd.uniform(0.9, 1.4)))
    ring = [foot + T * L * 0.52 + (A * math.cos(math.tau * k / 8) + B * math.sin(math.tau * k / 8)) * r * 0.64 for k in range(9)]
    rod(part, "hay", ring, 0.014, mul(col, 0.6), 5)


def thatch(part, x0, x1, eave_y, ridge_y, half, out, thick, sag=0.10, cap=0.62):
    """A thatched roof along x: combed courses, a rounded cut eave, rolled verges, the block
    ridge with its scalloped edge and hazel rods."""
    slope = math.atan2(ridge_y - eave_y, half)
    ca, sa = math.cos(slope), math.sin(slope)
    Ls = half / ca + out
    nx = max(8, round((x1 - x0) / 0.27))
    xs = [x0 + (x1 - x0) * i / nx for i in range(nx + 1)]
    def lie(s, x, q, h):
        """q up the slope from the eave's edge, h out of it."""
        y0, z0 = eave_y - out * sa, half + out * ca
        dip = sag * math.sin(math.pi * (x - x0) / (x1 - x0)) * (q / Ls) + 0.02 * math.sin(x * 1.9 + s) * (q / Ls)
        return V3(x, y0 + q * sa + h * ca - dip, s * (z0 - q * ca + h * sa))
    for s in (-1, 1):
        up = V3(0, ca, s * sa)          # out of the roof
        down = V3(0, -sa, s * ca)       # towards the eave
        prof = [(0.16, 0.0, -up, 0.45), (-0.02, 0.02, unit(down - up), 0.42), (-0.10, 0.45 * thick, down, 0.62), (-0.07, 0.85 * thick, unit(down + up), 0.85), (0.08, thick, up, 1.0)]
        q = 0.9
        while q < Ls - 0.35:
            prof += [(q - 0.03, thick + 0.012, up, 0.98), (q + 0.02, thick + 0.055, unit(up + down * 0.4), 0.80), (q + 0.16, thick + 0.038, up, 1.04)]
            q += 0.92
        prof += [(Ls, thick * 0.9, unit(up + UP), 0.95)]
        P, N, C, U = [], [], [], []
        rag = [rnd.uniform(-0.035, 0.035) for _ in xs]
        tone = [rnd.uniform(0.86, 1.1) for _ in xs]
        ends = [(-0.10, 0.55), (-0.04, 0.85)] + [(None, 1.0)] * (nx + 1) + [(0.04, 0.85), (0.10, 0.55)]
        cols = [(x0 - 0.10, 0.30, 0), (x0 - 0.05, 0.78, 0)] + [(x, 1.0, i) for i, x in enumerate(xs)] + [(x1 + 0.05, 0.78, nx), (x1 + 0.10, 0.30, nx)]
        for x, k, i in cols:
            side = V3(-1 if x < x0 else (1 if x > x1 else 0), 0, 0)
            for j, (qq, h, n, t) in enumerate(prof):
                r_ = rag[i] * (1.0 if 0 < j else 0.3) * (0.6 if j < 5 else 1.0)
                hh = h * k + 0.014 * math.sin(x * 7.3 + j * 2.2) * (1 if j > 3 else 0.3)
                P.append(lie(s, x, qq + r_, hh))
                N.append(unit(n * k + side * (1.3 - k)))
                C.append(mul(THATCH, t * tone[i] * (0.93 + 0.09 * math.sin(x * 3.1 + j))))
                U.append((x / 1.5, qq / 1.5 if j > 2 else 0.05 * j))
        w = len(prof)
        fs = [(i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j) for i in range(len(cols) - 1) for j in range(w - 1)]
        emit(part, "thatch", P, N, C, fs, U)
        for i, d in ((0, -1), (len(cols) - 1, 1)):      # the cut ends at the gables
            q = [P[i * w + j] for j in range(4, w)]
            low = [lie(s, cols[i][0] - d * 0.03, prof[j][0], -0.02) for j in range(4, w)]
            emit(part, "thatch", q + low, [V3(d, 0, 0)] * (2 * len(q)), [mul(THATCH, 0.62)] * len(q) + [mul(THATCH, 0.4)] * len(q), [(k, k + 1, len(q) + k + 1, len(q) + k) for k in range(len(q) - 1)], [(0.1 + 0.02 * (k // len(q)), 0.3 * k) for k in range(2 * len(q))])
        # its underside, seen from the floor of the barn
        P, N, C, U = [], [], [], []
        n = 8
        for i in range(n + 1):
            x = x0 - 0.06 + (x1 - x0 + 0.12) * i / n
            for qq in (0.10, Ls * 0.5, Ls):
                P.append(lie(s, x, qq, 0.0))
                N.append(-up)
                C.append(mul(THATCH, 0.55))
                U.append((x / 1.5, qq / 1.5))
        emit(part, "thatch", P, N, C, [(i * 3 + j, i * 3 + j + 1, (i + 1) * 3 + j + 1, (i + 1) * 3 + j) for i in range(n) for j in range(2)], U)
        # The ridge: a second coat, its lower edge cut into points.
        P, N, C, U = [], [], [], []
        m = nx * 3
        for i in range(m + 1):
            x = x0 - 0.09 + (x1 - x0 + 0.18) * i / m
            tip = cap + 0.17 * (1 - abs(((x - x0) / 0.62) % 1.0 * 2 - 1))
            tn = 0.92 + 0.12 * math.sin(i * 1.7)
            for qq, h, nn, t in ((Ls - tip, thick * 0.98, down, 0.45), (Ls - tip + 0.01, thick + 0.10, unit(down + up), 0.78), (Ls - tip * 0.5, thick + 0.115, up, 1.05), (Ls - 0.02, thick + 0.10, unit(up + UP), 1.02), (Ls + thick * 0.62, thick * 0.99 + 0.02, UP, 0.9)):
                P.append(lie(s, x, qq, h))
                N.append(nn)
                C.append(mul(mix(THATCH, STRAW_CUT, 0.45), t * tn))
                U.append((x / 1.5, qq / 1.5 + 0.3))
        emit(part, "thatch", P, N, C, [(i * 5 + j, i * 5 + j + 1, (i + 1) * 5 + j + 1, (i + 1) * 5 + j) for i in range(m) for j in range(4)], U)
        for qq in (cap * 0.94, cap * 0.38):       # the rods that hold it down
            rod(part, "oak", [lie(s, x0 - 0.05 + (x1 - x0 + 0.1) * k / 14, Ls - qq, thick + 0.125) for k in range(15)], 0.014, (0.55, 0.42, 0.3), 5)
        k = 0
        x = x0
        while x < x1 - 0.3:
            for a, b in ((cap * 0.94, cap * 0.38), (cap * 0.38, cap * 0.94)):
                rod(part, "oak", [lie(s, x, Ls - a, thick + 0.13), lie(s, x + 0.46, Ls - b, thick + 0.13)], 0.011, (0.6, 0.46, 0.32), 4)
            x += 0.46
    # The closed ends of the ridge.
    for x, d in ((x0 - 0.09, -1), (x1 + 0.09, 1)):
        P = [lie(1, x, Ls - cap * 0.6, thick * 0.5), lie(1, x, Ls - cap * 0.6, thick + 0.1), lie(1, x, Ls + thick * 0.62, thick), lie(-1, x, Ls - cap * 0.6, thick + 0.1), lie(-1, x, Ls - cap * 0.6, thick * 0.5)]
        emit(part, "thatch", P, [V3(d, 0, 0)] * 5, [mul(THATCH, 0.6)] * 5, [(0, 1, 2, 3, 4)], [(p[2] / 1.5, p[1] / 1.5) for p in P])
    return lie, Ls


STRAW_CUT = (0.56, 0.47, 0.32)

# ---------- The barn ----------

BW, BD, EAVE, RIDGE = 11.0, 7.5, 3.1, 6.5


def barn():
    """Origin: the middle of its floor; 11 m along x, 7.5 m deep, the doorway in the middle of
    the +z side. Solid parts are BricktonFarm's (scripts/brickton_farm.gd, _lay_barn)."""
    a = At("Barn")
    p, o = a.part, a.o
    hw, hd, bay = BW / 2, BD / 2, BW / 6
    F = {}
    for face, at in (("+z", hd), ("-z", hd), ("+x", hw), ("-x", hw)):
        F[face] = Flat(face, at)
        F[face].O = F[face].O + o
    G = 0.62        # the top of the stone it stands on
    for face, spans in (("+z", [(-hw, -bay - 0.12), (bay + 0.12, hw)]), ("-z", [(-hw, hw)]), ("+x", [(-hd, hd)]), ("-x", [(-hd, hd)])):
        f = F[face]
        for u0, u1 in spans:
            stones(p, f, u0 - 0.1, u1 + 0.1, -0.7, G, course=0.3, length=0.56, base=GREY, proud=0.07, vary=1.0)
            u = u0 - 0.12
            while u < u1 + 0.1:         # flat stones over it
                l = min(rnd.uniform(0.55, 1.0), u1 + 0.12 - u)
                block(p, "ashlar", f.p(u + l / 2, G + 0.02, -0.08), (l - 0.014, 0.10, 0.44) if face in ("+z", "-z") else (0.44, 0.10, l - 0.014), mul(GREY, rnd.uniform(1.05, 1.3)), b=0.028)
                u += l
        # the inner side of it
        for u0, u1 in spans:
            q = Flat({"+z": "-z", "-z": "+z", "+x": "-x", "-x": "+x"}[face], 0.0)
            q.O = o + f.N * ((hd if face[1] == "z" else hw) - 0.34)
            uu = sorted((-u0, -u1))
            stones(p, q, uu[0] + 0.05, uu[1] - 0.05, -0.05, G, course=0.32, length=0.7, base=mul(GREY, 0.8), proud=0.03, vary=0.8)
    # The frame.
    top = G + 0.08
    for x in (-hw + 0.02, -bay, bay, hw - 0.02):
        for z in (-hd + 0.02, hd - 0.02):
            foot = 0.0 if abs(x) < 3 and z > 0 else top
            baulk(p, o + V3(x, foot, z), o + V3(x, EAVE, z), 0.25, face=(0, 0, 1))
        if abs(x) < 3:
            block(p, "ashlar", o + V3(x, -0.05, hd - 0.02), (0.46, 0.22, 0.46), mul(GREY, 1.15), b=0.04)
    for z in (-hd, hd):
        baulk(p, o + V3(-hw - 0.18, EAVE + 0.02, z), o + V3(hw + 0.18, EAVE + 0.02, z), 0.24, face=(0, 0, 1))      # wall plates
        spans = [(-hw, hw)] if z < 0 else [(-hw, -bay), (bay, hw)]
        for x0, x1 in spans:
            baulk(p, o + V3(x0, top + 0.09, z), o + V3(x1, top + 0.09, z), 0.2, face=(0, 0, 1))
    for x in (-hw, hw):
        baulk(p, o + V3(x, top + 0.09, -hd), o + V3(x, top + 0.09, hd), 0.2, face=(1, 0, 0))
    rise, run = RIDGE - EAVE, hd
    sl = math.atan2(rise, run)
    for x in (-hw, -bay, bay, hw):
        baulk(p, o + V3(x, EAVE + 0.16, -hd - 0.1), o + V3(x, EAVE + 0.16, hd + 0.1), 0.24, 0.28, face=(1, 0, 0))         # tie beams
        baulk(p, o + V3(x, EAVE + 0.3, 0), o + V3(x, RIDGE - 0.28, 0), 0.2, face=(1, 0, 0))                               # king posts
        for s in (-1, 1):
            baulk(p, o + V3(x, EAVE + 0.1, s * (hd + 0.02)), o + V3(x, RIDGE - 0.12, s * 0.02), 0.2, 0.18, face=(1, 0, 0))  # principals
            baulk(p, o + V3(x, EAVE + 0.55, 0), o + V3(x, EAVE + rise * 0.52, s * run * 0.46), 0.14, face=(1, 0, 0), wane=0.01)
            # braces from post to tie, bent wood
            z = s * (hd - 0.02)
            q0, q1, q2 = V3(x, 2.05, z), V3(x, 2.62, z - s * 0.18), V3(x, EAVE + 0.05, z - s * 0.72)
            baulk(p, o + q0, o + q1, 0.13, face=(1, 0, 0), wane=0.006)
            baulk(p, o + q1, o + q2, 0.13, face=(1, 0, 0), wane=0.006)
    for s in (-1, 1):       # braces along the front, either side of the doorway
        for x, d in ((-bay, 1), (bay, -1)):
            if s > 0:
                q0, q1, q2 = V3(x, 2.1, hd - 0.02), V3(x + d * 0.2, 2.66, hd - 0.02), V3(x + d * 0.78, EAVE - 0.06, hd - 0.02)
                baulk(p, o + q0, o + q1, 0.14)
                baulk(p, o + q1, o + q2, 0.14)
        for k in (0.34, 0.68):      # purlins
            baulk(p, o + V3(-hw - 0.4, EAVE + rise * k + 0.14, s * run * (1 - k)), o + V3(hw + 0.4, EAVE + rise * k + 0.14, s * run * (1 - k)), 0.15, face=(0, 1, 0))
        for i in range(17):         # rafters, their feet showing under the eave
            x = -hw + BW * i / 16
            if abs(abs(x) - hw) < 0.05 or abs(abs(x) - bay) < 0.1:
                continue
            e = V3(x + rnd.uniform(-0.03, 0.03), EAVE + 0.12 - 0.42 * math.sin(sl), s * (hd + 0.42 * math.cos(sl)))
            plank(p, "oak", o + e, o + V3(x, RIDGE + 0.02, s * 0.03), 0.09, 0.10, (1, 0, 0), mul(WARM, rnd.uniform(0.75, 1.0)), segs=2, edge=0.012, wane=0.006)
    baulk(p, o + V3(-hw - 0.42, RIDGE - 0.02, 0), o + V3(hw + 0.42, RIDGE - 0.02, 0), 0.16, face=(0, 1, 0))
    # Its boards: grey where the weather gets at them.
    pale = (1.0, 0.95, 0.875)
    line = lambda y: (lambda _u: y)
    win = (3.05, 1.35, 4.05, 2.15)      # a hole for the light, in the right-hand bay
    boards(p, "grey", F["+z"], -hw + 0.08, -bay - 0.1, line(top + 0.02), line(EAVE - 0.03), d=0.06, col=pale)
    boards(p, "grey", F["+z"], bay + 0.1, hw - 0.08, line(top + 0.02), line(EAVE - 0.03), d=0.06, col=pale, holes=[win])
    f = F["+z"]
    for v in (win[1] - 0.05, win[3] + 0.05):
        baulk(p, f.p(win[0] - 0.12, v, 0.07), f.p(win[2] + 0.12, v, 0.07), 0.1, face=f.N, wane=0.004)
    for u in (win[0] - 0.05, win[2] + 0.05):
        baulk(p, f.p(u, win[1], 0.07), f.p(u, win[3], 0.07), 0.1, face=f.N, wane=0.004)
    for u in (win[0] + 0.33, win[0] + 0.67):
        baulk(p, f.p(u, win[1], 0.05), f.p(u, win[3], 0.05), 0.05, face=f.N, wane=0.003)
    boards(p, "grey", F["-z"], -hw + 0.08, hw - 0.08, line(top + 0.02), line(EAVE - 0.03), d=0.06, col=pale)
    for face in ("+x", "-x"):
        boards(p, "grey", F[face], -hd + 0.06, hd - 0.06, line(top + 0.02), line(EAVE + 0.05), d=0.06, col=pale)
        # The gable: lapped weatherboards, with the loft's hatch in one.
        f = F[face]
        y = EAVE + 0.04
        while y < RIDGE - 0.35:
            h = rnd.uniform(0.21, 0.26)
            half = run * (1 - (y + h * 0.5 - EAVE) / rise) + 0.05
            spans = [(-half, half)]
            if face == "-x" and y + h > EAVE + 0.55 and y < EAVE + 1.75:
                spans = [(-half, -0.55), (0.55, half)] if half > 0.6 else []
            for u0, u1 in spans:
                m = rnd.uniform(-0.6, 0.6) if u1 - u0 > 3.4 else None
                for c0, c1 in ([(u0, m), (m, u1)] if m is not None else [(u0, u1)]):
                    plank(p, "board", f.p(c0 + 0.003, y + h / 2, 0.075 + rnd.uniform(-0.004, 0.004)), f.p(c1 - 0.003, y + h / 2, 0.075), h + 0.05, 0.026, f.N + UP * 0.10, mul((0.95, 0.91, 0.85), rnd.uniform(0.72, 1.05)), segs=max(1, round((c1 - c0) / 2.0)), edge=0.005, back=0.0)
            y += h
    f = F["-x"]         # the hatch, ajar, and the beam that hoists hay up to it
    for u in (-0.58, 0.58):
        baulk(p, f.p(u, EAVE + 0.45, 0.06), f.p(u, EAVE + 1.85, 0.06), 0.12, face=f.N)
    baulk(p, f.p(-0.66, EAVE + 1.86, 0.06), f.p(0.66, EAVE + 1.86, 0.06), 0.13, face=f.N)
    baulk(p, f.p(-0.66, EAVE + 0.48, 0.06), f.p(0.66, EAVE + 0.48, 0.06), 0.13, face=f.N)
    baulk(p, f.p(0, EAVE + 2.25, -0.6), f.p(0, EAVE + 2.25, 1.25), 0.15, face=(0, 0, 1))
    rod(p, "hay", [f.p(0, EAVE + 2.16, 1.12), f.p(0.01, EAVE + 1.4, 1.12), f.p(-0.015, EAVE + 0.35, 1.13)], 0.017, (0.5, 0.42, 0.3), 6)
    hook = [f.p(0.07 * math.sin(t), EAVE + 0.27 - 0.07 * math.cos(t), 1.13) for t in [k * 0.55 - 2.2 for k in range(8)]]
    rod(p, "metal", [f.p(-0.015, EAVE + 0.36, 1.13)] + hook[::-1], 0.011, IRON_, 5)
    turned(math.radians(-58), f.p(-0.52, EAVE + 0.55, 0.09))
    XF[0] = XF[0] @ np.array([[0, 0, -1], [0, 1, 0], [1, 0, 0]], float)
    g = Flat("+z", 0.0)
    boards(p, "board", g, 0.0, 1.02, line(0.0), line(1.24), d=0.0, col=(0.92, 0.88, 0.8), segs=1, rag=0)
    for y in (0.24, 1.0):
        plank(p, "oak", V3(0.04, y, 0.03), V3(0.98, y, 0.03), 0.1, 0.03, (0, 0, 1), WARM)
    level()
    # The doors: two leaves of six boards, swung right back.
    for s in (-1, 1):
        hinge = o + V3(s * (bay - 0.13), 0.0, hd + 0.13)
        turned(s * math.radians(113.0) if s < 0 else s * math.radians(121.0), hinge, 0.0)
        W, H = bay - 0.16, 2.86
        g = Flat("+z", 0.0)
        us = (-W, 0.0) if s > 0 else (0.0, W)
        boards(p, "board", g, us[0], us[1], line(0.10), line(H), t=0.036, col=(0.96, 0.89, 0.8), width=(0.24, 0.32), segs=2, rag=0.02)
        for y in (0.5, 1.55, 2.55):
            plank(p, "oak", V3(us[0] + 0.03, y, -0.035), V3(us[1] - 0.03, y, -0.035), 0.16, 0.035, (0, 0, -1), mul(WARM, 1.05), segs=2)
        for y0, y1 in ((0.58, 1.47), (1.63, 2.47)):
            e0, e1 = (us[1], us[0]) if s > 0 else (us[0], us[1])
            sg = 1 if e1 > e0 else -1
            plank(p, "oak", V3(e0 + sg * 0.1, y0, -0.036), V3(e1 - sg * 0.1, y1, -0.036), 0.14, 0.033, (0, 0, -1), mul(WARM, 0.95), segs=2)
        for y in (0.5, 2.55):
            e0, e1 = (us[1], us[0]) if s > 0 else (us[0], us[1])
            sg = 1 if e1 > e0 else -1
            strap(p, V3(e0, y, 0.026), V3(e0 + sg * W * 0.72, y, 0.026), 0.065, 0.014, (0, 0, 1))
            for k in range(5):
                rod(p, "metal", [V3(e0 + sg * (0.12 + 0.24 * k), y, 0.03), V3(e0 + sg * (0.12 + 0.24 * k), y, 0.044)], 0.017, mul(IRON_, 1.6), 6)
        level()
    # (the thatch works in its own frame round x and z = 0)
    XF[1] = V3(0, 0, 0) + o * V3(0, 1, 1)
    thatch(p, o[0] - hw - 0.42, o[0] + hw + 0.42, EAVE + 0.2, RIDGE + 0.14, hd, 0.62, 0.36)
    level()
    # Inside: the loft in the left-hand bay, its ladder, a stall and a rack of tools.
    for z in (-2.4, -0.8, 0.8, 2.4):
        baulk(p, o + V3(-hw + 0.1, 2.16, z), o + V3(-bay + 0.02, 2.16, z), 0.15, face=(0, 0, 1))
    baulk(p, o + V3(-bay, 2.16, -hd + 0.1), o + V3(-bay, 2.16, hd - 0.1), 0.2, face=(1, 0, 0))
    z = -hd + 0.16
    while z < hd - 0.2:
        w = min(rnd.uniform(0.2, 0.3), hd - 0.14 - z)
        plank(p, "board", o + V3(-hw + 0.08, 2.255, z + w / 2), o + V3(-bay + 0.12, 2.255 + rnd.uniform(-0.004, 0.006), z + w / 2), w - 0.01, 0.034, (0, 1, 0), mul((1.0, 0.95, 0.88), rnd.uniform(0.7, 1.0)), segs=2)
        z += w
    for dz in (-0.21, 0.21):        # the ladder
        plank(p, "oak", o + V3(-bay + 0.75, 0.0, 0.9 + dz), o + V3(-bay + 0.08, 2.95, 0.9 + dz * 0.92), 0.075, 0.05, (0, 0, 1), WARM, segs=2, edge=0.012)
    for k in range(8):
        t = (k + 0.8) / 8.6
        rod(p, "oak", [o + V3(-bay + 0.75 - 0.67 * t, 2.95 * t, 0.9 - 0.23), o + V3(-bay + 0.75 - 0.67 * t, 2.95 * t, 0.9 + 0.23)], 0.02, WARM, 6)
    for y, h in ((0.35, 0.22), (0.68, 0.24), (1.02, 0.22)):       # the stall in the right-hand bay
        plank(p, "board", o + V3(bay + 0.1, y, -0.35 + rnd.uniform(-0.01, 0.01)), o + V3(hw - 0.2, y + rnd.uniform(-0.02, 0.02), -0.35), h, 0.036, (0, 0, 1), mul((1.0, 0.94, 0.86), rnd.uniform(0.75, 1.0)), segs=2)
    for x in (bay + 0.12, (bay + hw) / 2, hw - 0.24):
        baulk(p, o + V3(x, 0, -0.42), o + V3(x, 1.28, -0.42), 0.11)
    tools(p, o + V3(0, 0, -hd + 0.17))


def tools(p, at):
    """A pitchfork, a wooden rake and a scythe hung on the back wall."""
    ash = (0.95, 0.82, 0.62)
    rod(p, "oak", [at + V3(-1.0, 0.35, 0.02), at + V3(-0.96, 1.98, 0.05)], [0.017, 0.015], ash, 6)
    for k in (-1, 0, 1):
        rod(p, "metal", [at + V3(-0.96, 1.96, 0.05), at + V3(-0.96 + k * 0.07, 2.04, 0.055), at + V3(-0.95 + k * 0.08, 2.4, 0.09)], [0.008, 0.008, 0.004], mul(IRON_, 1.7), 5)
    rod(p, "oak", [at + V3(-0.35, 0.3, 0.02), at + V3(-0.31, 2.1, 0.05)], [0.016, 0.015], ash, 6)
    plank(p, "oak", at + V3(-0.66, 2.14, 0.05), at + V3(0.04, 2.1, 0.05), 0.05, 0.035, (0, 0, 1), ash)
    for k in range(9):
        rod(p, "oak", [at + V3(-0.62 + k * 0.08, 2.13 - k * 0.0045, 0.06), at + V3(-0.62 + k * 0.08, 2.12 - k * 0.0045, 0.15)], [0.007, 0.005], ash, 4)
    snath = [at + V3(0.85, 0.35, 0.04), at + V3(0.9, 0.85, 0.09), at + V3(0.82, 1.4, 0.1), at + V3(0.9, 2.0, 0.05)]
    rod(p, "oak", snath, 0.018, ash, 6)
    for i in (1, 2):
        rod(p, "oak", [snath[i], snath[i] + V3(0.02, 0.02, 0.15)], 0.014, ash, 5)
    P, N = [], []
    for k in range(9):
        t = k / 8
        c = at + V3(0.9 - 0.78 * t, 2.02 + 0.16 * math.sin(t * 1.9), 0.06)
        w = 0.05 * (1 - t) ** 0.7 + 0.002
        P += [c + V3(0, w, 0), c - V3(0, w, 0)]
        N += [V3(0, 0.25, 1), V3(0, -0.25, 1)]
    emit(p, "metal", P, N, [(0.32, 0.32, 0.33), (0.5, 0.5, 0.5)] * 9, [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(8)])


# ---------- The wagon ----------

def wheel():
    """Origin: its middle; the axle runs along x."""
    a = At("Wheel")
    p, o = a.part, a.o
    XF[1] = o
    R = 0.47
    turned_ring(p, "oak", [(R - 0.075, -0.032), (R - 0.075, 0.032), (R, 0.032), (R, -0.032), (R - 0.075, -0.032)][::-1], 20, mul(WARM, 1.05), vary=0.14, joints=5)
    turned_ring(p, "metal", [(R + 0.011, 0.03), (R + 0.011, -0.03)][::-1], 20, mul(IRON_, 1.5))
    for s in (-1, 1):
        turned_ring(p, "metal", [(R - 0.004, s * 0.03), (R + 0.011, s * 0.03)][::-s], 20, IRON_)
    hub = [(0.0, -0.17), (0.062, -0.17), (0.072, -0.13), (0.09, -0.06), (0.09, 0.06), (0.072, 0.13), (0.062, 0.17), (0.0, 0.17)]
    turned_ring(p, "oak", hub, 10, mul(WARM, 0.85))
    for x in (-0.13, 0.13):
        turned_ring(p, "metal", [(0.082, x - 0.014), (0.082, x + 0.014)], 10, IRON_)
    turned_ring(p, "metal", [(0.0, 0.215), (0.024, 0.21), (0.024, 0.165)][::-1], 6, mul(IRON_, 1.4))
    for k in range(10):
        q = math.tau * (k + 0.5) / 10
        d = V3(0, math.cos(q), math.sin(q))
        x = 0.018 if k % 2 else -0.018
        plank(p, "oak", d * 0.075 + V3(x, 0, 0), d * (R - 0.07) + V3(x * 0.2, 0, 0), 0.052, 0.036, (1, 0, 0), mul(WARM, rnd.uniform(0.85, 1.1)), edge=0.01, taper=0.72, caps=False)
    level()


def wagon():
    """Origin: the ground under its middle; it stands along z, its shaft towards -z. Its four
    wheels are the piece Wheel, at (+-0.93, 0.48, +-1.1)."""
    a = At("Wagon")
    p, o = a.part, a.o
    XF[1] = o
    for z in (-1.1, 1.1):
        baulk(p, (-0.84, 0.48, z), (0.84, 0.48, z), 0.12, face=(0, 1, 0), wane=0.004)
        baulk(p, (-0.62, 0.62, z), (0.62, 0.62, z), 0.12, 0.15, face=(0, 1, 0), wane=0.005)
        for s in (-1, 1):
            strap(p, V3(s * 0.3, 0.41, z), V3(s * 0.3, 0.7, z), 0.05, 0.14, (0, 0, 1))
    baulk(p, (0, 0.5, -1.25), (0, 0.5, 1.3), 0.1, face=(0, 1, 0))
    for x in (-0.5, 0.5):
        baulk(p, (x, 0.725, -1.58), (x, 0.725, 1.58), 0.09, 0.07, face=(0, 1, 0), wane=0.004)
    x = -0.78
    while x < 0.77:
        w = min(rnd.uniform(0.19, 0.26), 0.78 - x)
        plank(p, "board", (x + w / 2, 0.785, -1.6 + rnd.uniform(-0.02, 0.02)), (x + w / 2, 0.785, 1.6 + rnd.uniform(-0.02, 0.02)), w - 0.012, 0.034, (0, 1, 0), mul((0.92, 0.88, 0.82), rnd.uniform(0.72, 1.0)), segs=3)
        x += w
    lean = 0.17
    for s in (-1, 1):
        n = V3(s, lean, 0)
        for k, (y, h) in enumerate(((0.92, 0.2), (1.15, 0.18))):
            e = 0.785 + (y - 0.8) * lean
            plank(p, "board", (s * e, y, -1.63), (s * e, y + rnd.uniform(-0.01, 0.01), 1.63), h, 0.03, n, mul((0.96, 0.88, 0.8), rnd.uniform(0.75, 1.0)), segs=3)
        baulk(p, (s * 0.875, 1.27, -1.72), (s * 0.875, 1.27, 1.72), 0.06, face=(0, 1, 0), wane=0.004)
        for z in (-1.35, -0.5, 0.5, 1.35):
            plank(p, "oak", (s * 0.775, 0.7, z), (s * 0.915, 1.33, z), 0.07, 0.05, (s, 0.2, 0), mul(WARM, rnd.uniform(0.8, 1.05)), edge=0.012)
            strap(p, V3(s * 0.83, 0.82, z), V3(s * 0.862, 0.96, z), 0.085, 0.012, (s, 0.2, 0))
    for z, s in ((-1.63, -1), (1.63, 1)):
        for y, h in ((0.92, 0.2), (1.15, 0.18)):
            plank(p, "board", (-0.78 - (y - 0.8) * lean, y, z), (0.78 + (y - 0.8) * lean, y, z), h, 0.03, (0, 0, s), mul((0.94, 0.88, 0.81), rnd.uniform(0.75, 1.0)), segs=2)
        for x in (-0.45, 0.45):
            plank(p, "oak", (x, 0.72, z + s * 0.03), (x, 1.28, z + s * 0.03), 0.07, 0.04, (0, 0, s), WARM, edge=0.01)
    # The shaft, let down to the ground, and the bar the horse pulls on.
    baulk(p, (0, 0.52, -1.1), (0.02, 0.07, -3.35), 0.085, face=(0, 1, 0), wane=0.005)
    baulk(p, (-0.52, 0.37, -1.9), (0.54, 0.37, -1.9), 0.06, face=(0, 1, 0), wane=0.004)
    for s in (-1, 1):
        rod(p, "metal", [V3(s * 0.48, 0.38, -1.92), V3(s * 0.49, 0.33, -2.02), V3(s * 0.48, 0.24, -2.04)], 0.012, IRON_, 5)
    strap(p, V3(0.02, 0.1, -3.2), V3(0.02, 0.06, -3.38), 0.1, 0.1, (0, 1, 0))
    level()


# ---------- The well ----------

def wedge(part, r0, r1, a0, a1, y0, y1, col, b=0.022):
    """One flat stone of a round coping."""
    pts, ns = [], []
    n = 3
    for y, inset, k in ((y0, 0.0, 0.6), (y1 - b, 0.0, 1.0), (y1, b, 1.0)):
        for i in range(n + 1):
            a = a0 + (a1 - a0) * i / n
            d = V3(math.cos(a), 0, math.sin(a))
            t = V3(-math.sin(a), 0, math.cos(a)) * (inset if i == 0 else (-inset if i == n else 0.0))
            for r, s in ((r0 + inset, -1), (r1 - inset, 1)):
                pts.append(d * r + t + UP * y)
                ns.append(unit(d * s * (0.35 if y == y1 else 1.0) + UP * (1.0 if y == y1 else (0.5 if inset == 0 and y > y0 else -0.2))))
    w = (n + 1) * 2
    fs = []
    for j in range(2):
        for i in range(n):
            for e in (0, 1):
                fs.append((j * w + i * 2 + e, j * w + i * 2 + 2 + e, (j + 1) * w + i * 2 + 2 + e, (j + 1) * w + i * 2 + e))
        for i in (0, n):
            fs.append((j * w + i * 2, j * w + i * 2 + 1, (j + 1) * w + i * 2 + 1, (j + 1) * w + i * 2))
    fs += [(2 * w + i * 2, 2 * w + i * 2 + 1, 2 * w + i * 2 + 3, 2 * w + i * 2 + 2) for i in range(n)]
    emit(part, "ashlar", pts, ns, [mul(col, 0.7)] * w + [col] * (2 * w), fs)


def shingles(part, e0, e1, up, n, rows, col=(0.95, 0.92, 0.88)):
    """Split shingles over a slope: its eave from e0 to e1, `up` to the ridge."""
    e0, e1, up = np.asarray(e0, float), np.asarray(e1, float), np.asarray(up, float)
    T = unit(e1 - e0)
    L = float(np.linalg.norm(e1 - e0))
    U = unit(up)
    H = float(np.linalg.norm(up))
    n = unit(np.asarray(n, float))
    course = H / rows
    for j in range(rows):
        x = -rnd.uniform(0.0, 0.08) if j % 2 else 0.0
        while x < L - 0.01:
            w = rnd.uniform(0.11, 0.18)
            x0, x1 = max(0.0, x), min(L, x + w - 0.006)
            if x1 - x0 > 0.02:
                s = rnd.uniform(-0.02, 0.02)
                lo, hi = j * course - 0.03 + s, min(H, (j + 1.6) * course)
                r0, r1 = ROWS["grey"][0][rnd.randrange(5)]
                v0 = rnd.random()
                uu = (r0 / 1024, (r0 + (r1 - r0) * 0.75) / 1024)
                q = [e0 + T * x0 + U * lo + n * 0.034, e0 + T * x1 + U * (lo + rnd.uniform(-0.008, 0.008)) + n * 0.034, e0 + T * x1 + U * hi + n * 0.006, e0 + T * x0 + U * hi + n * 0.006]
                c = mul(col, rnd.uniform(0.7, 1.15))
                emit(part, "grey", q, [n] * 4, [c, c, mul(c, 0.7), mul(c, 0.7)], [(0, 1, 2, 3)], [(uu[0], v0), (uu[1], v0), (uu[1], v0 + 0.25), (uu[0], v0 + 0.25)])
                emit(part, "grey", [q[0] - n * 0.028, q[1] - n * 0.028, q[1], q[0]], [-U] * 4, [mul(c, 0.55)] * 4, [(0, 1, 2, 3)], [(uu[0], v0), (uu[1], v0), (uu[1], v0 + 0.01), (uu[0], v0 + 0.01)])
            x += w


def bucket(part, c, r=0.15, h=0.27):
    c = np.asarray(c, float)
    save = XF[1].copy()
    XF[1] = save + XF[0] @ c
    turned_ring(part, "oak", [(r * 0.8, 0.0), (r, h)], 12, mul(WARM, 0.95), "y", vary=0.16, joints=12)
    turned_ring(part, "oak", [(r, h), (r - 0.018, h), (r * 0.8 - 0.015, 0.03), (0.0, 0.03)], 12, mul(WARM, 0.55), "y", vary=0.1, joints=12)
    for y in (0.045, h - 0.05):
        q = r * 0.8 + r * 0.2 * y / h + 0.004
        turned_ring(part, "metal", [(q, y - 0.012), (q + 0.001, y + 0.012)], 12, IRON_, "y")
    rod(part, "metal", [V3(r * math.cos(t) * 1.03, h - 0.03 + 0.17 * math.sin(t), 0.05 * math.sin(t)) for t in [math.pi * k / 8 for k in range(9)]], 0.006, mul(IRON_, 1.5), 5)
    XF[1] = save


def well():
    """Origin: the ground at its middle; its water is the game's (Structures.well)."""
    a = At("Well")
    p, o = a.part, a.o
    R = 1.04
    rf = Round(o[0], o[2], R)
    rf_len = math.tau * R
    stones(p, rf, 0.0, rf_len, -0.5, 0.74, course=0.25, length=0.42, base=GREY, proud=0.06, vary=1.0)
    lathe(p, "ashlar", o[0], o[2], [(0.76, 0.76), (0.76, -0.6)], 18, [mul(GREY, 0.75), mul(GREY, 0.15)])
    XF[1] = o
    n, a0 = 11, 0.2
    cut = [a0 + math.tau * k / n + rnd.uniform(-0.05, 0.05) for k in range(n)]
    for k in range(n):
        a1 = cut[k + 1] if k + 1 < n else cut[0] + math.tau
        g = 0.008
        wedge(p, 0.72, 1.17 + rnd.uniform(-0.03, 0.03), cut[k] + g, a1 - g, 0.72, 0.87 + rnd.uniform(-0.012, 0.012), mul(GREY, rnd.uniform(1.0, 1.35)))
    for s in (-1, 1):
        baulk(p, (s * 0.98, 0.84, 0), (s * 0.98, 2.42, 0), 0.14, face=(0, 0, 1), wane=0.006)
        for z in (-1, 1):
            baulk(p, (s * 0.98, 1.95, 0.02 * z), (s * 0.98, 2.38, 0.5 * z), 0.08, face=(1, 0, 0), wane=0.004)
            plank(p, "oak", (s * 0.98, 2.36, z * 0.82), (s * 0.98, 2.96, 0.0), 0.10, 0.08, (1, 0, 0), mul(WARM, 0.95), edge=0.012)
        baulk(p, (s * 0.98, 2.42, -0.72), (s * 0.98, 2.42, 0.72), 0.1, face=(0, 1, 0), wane=0.004)
    for z, y in ((0.0, 2.95), (-0.72, 2.45), (0.72, 2.45)):
        baulk(p, (-1.22, y, z), (1.22, y, z), 0.09, face=(0, 1, 0), wane=0.005)
    rise, half = 0.62, 0.92
    for z in (-1, 1):
        up = V3(0, rise, -z * half)
        n_ = unit(V3(0, half, z * rise))
        e = V3(0, 2.42, z * half)
        for k in range(4):      # boards under them
            q = up * ((k + 0.5) / 4)
            plank(p, "board", e + q + V3(-1.3, 0, 0) - n_ * 0.0, e + q + V3(1.3, 0, 0), float(np.linalg.norm(up)) / 4 - 0.006, 0.022, n_, mul((0.9, 0.85, 0.78), rnd.uniform(0.7, 1.0)), segs=2)
        shingles(p, e + V3(-1.34, 0, 0) + n_ * 0.012, e + V3(1.34, 0, 0) + n_ * 0.012, up, n_, 6)
        plank(p, "oak", (-1.35, 3.055, z * 0.05), (1.35, 3.055, z * 0.05), 0.15, 0.022, n_, mul(WARM, 0.8), segs=2)
    # The windlass: a drum with its rope, an iron crank, and the bucket stood on the coping.
    turned_ring(p, "oak", [(0.0, -0.9), (0.075, -0.9), (0.075, 0.9), (0.0, 0.9)], 10, mul(WARM, 1.0), c=(0, 1.62, 0))
    coil = [(0.079, -0.30)]
    for k in range(12):
        coil += [(0.105, -0.29 + k * 0.045), (0.088, -0.268 + k * 0.045)]
    coil += [(0.079, 0.26)]
    turned_ring(p, "hay", coil, 10, (0.62, 0.52, 0.37), c=(0, 1.62, 0))
    rod(p, "metal", [V3(0.86, 1.62, 0), V3(1.16, 1.62, 0), V3(1.17, 1.6, 0.03), V3(1.17, 1.42, 0.24), V3(1.18, 1.4, 0.26), V3(1.42, 1.4, 0.26)], 0.016, mul(IRON_, 1.5), 6)
    rod(p, "oak", [V3(1.2, 1.4, 0.26), V3(1.4, 1.4, 0.26)], 0.024, WARM, 7)
    rod(p, "hay", [V3(0.1, 1.55, 0.09), V3(0.12, 1.3, 0.34), V3(0.16, 1.16, 0.78), V3(0.17, 1.13, 0.93)], 0.015, (0.62, 0.52, 0.37), 6)
    bucket(p, (0.17, 0.87, 0.95))
    level()


# ---------- Hay, barrels, crates and the rest ----------

def hays():
    """Hay: a heap 1.3 m across. Rick: a big one round a pole, 2.7 m. Stook: six sheaves stood together."""
    a = At("Hay")
    XF[1] = a.o
    heap(a.part, (0, 0, 0), 0.72, 0.86, 1.3, 150)
    heap(a.part, (0.55, 0, 0.3), 0.38, 0.3, 4.1, 50)
    a = At("Rick")
    XF[1] = a.o
    heap(a.part, (0, 0, 0), 1.45, 2.35, 2.2, 260, power=0.42)
    rod(a.part, "oak", [V3(0.02, 2.2, 0), V3(0.0, 2.85, 0.02)], [0.05, 0.035], WARM, 7)
    a = At("Stook")
    XF[1] = a.o
    for i in range(6):
        t = (i - 2.5) * 0.27
        z = 0.32 if i % 2 else -0.32
        sheaf(a.part, (t, 0.0, z), (t * 0.75, 0.98, z * 0.12), 0.15)
    a = At("LooseHay")          # what has been dropped on a floor
    XF[1] = a.o
    strewn(a.part, 0.78, mul(HAY, 0.92))
    level()


def barrel_():
    """Barrel: stands on y = 0, 0.95 m high. Its staves bulge; four hoops."""
    a = At("Barrel")
    p = a.part
    XF[1] = a.o
    n = 15
    prof = [(0.300, 0.0), (0.335, 0.17), (0.362, 0.40), (0.362, 0.55), (0.335, 0.78), (0.300, 0.95)]
    rows = ROWS["oak"][0]
    for k in range(n):
        c = mul(WARM, rnd.uniform(0.78, 1.12))
        r0, r1 = rows[rnd.randrange(len(rows))]
        g = rnd.random()
        P, N, C, U = [], [], [], []
        for r, y in prof:
            for t, dr, sh in ((0.0, -0.007, 0.35), (0.10, 0.0, 0.95), (0.90, 0.0, 1.0), (1.0, -0.007, 0.35)):
                q = math.tau * (k + t) / n
                d = V3(math.cos(q), 0, math.sin(q))
                P.append(d * (r + dr) + UP * y)
                N.append(unit(d + UP * (y - 0.475) * 0.3))
                C.append(mul(c, sh))
                U.append((g + y / 2.0, 1 - (r0 + (r1 - r0) * t) / 1024))
        emit(p, "oak", P, N, C, [(j * 4 + i, j * 4 + i + 1, (j + 1) * 4 + i + 1, (j + 1) * 4 + i) for j in range(5) for i in range(3)], U)
    for y0, y1, r0, r1 in ((0.03, 0.075, 0.307, 0.317), (0.21, 0.25, 0.343, 0.35), (0.70, 0.74, 0.35, 0.343), (0.875, 0.92, 0.317, 0.307)):
        turned_ring(p, "metal", [(r0 - 0.004, y0), (r0 + 0.006, y0), (r1 + 0.006, y1), (r1 - 0.004, y1)], n, mul(IRON_, 1.3), "y")
    for y, s in ((0.905, 1), (0.03, -1)):
        turned_ring(p, "oak", [(0.300, 0.95 if s > 0 else 0.0), (0.278, 0.95 if s > 0 else 0.0), (0.278, y)][::s], n, mul(WARM, 0.8), "y")
        for k in range(4):
            z0, z1 = -0.28 + 0.14 * k, -0.28 + 0.14 * (k + 1)
            half = math.sqrt(max(0.0, 0.29 ** 2 - max(min(abs(z0), abs(z1)), 0.0) ** 2))
            plank(p, "oak", (-half, y - 0.015 * s, (z0 + z1) / 2), (half, y - 0.015 * s, (z0 + z1) / 2), 0.136, 0.03, (0, s, 0), mul(WARM, rnd.uniform(0.75, 1.0)), caps=False)
    level()


def crate_():
    """Crate: a 1 m cube standing on y = 0; the game scales it."""
    a = At("Crate")
    p = a.part
    XF[1] = a.o
    e = 0.455
    tone = (0.96, 0.85, 0.73)
    for ax in range(4):
        q = math.pi / 2 * ax
        c, s = math.cos(q), math.sin(q)
        M = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
        n = M @ V3(0, 0, 1)
        for k in range(4):
            y = 0.13 + 0.247 * k
            plank(p, "board", M @ V3(-0.485, y, e), M @ V3(0.485, y, e), 0.226, 0.032, n, mul(tone, rnd.uniform(0.72, 1.05)), segs=1)
        for x in (-0.44, 0.44):
            plank(p, "board", M @ V3(x, 0.0, e + 0.03), M @ V3(x, 1.0, e + 0.03), 0.10, 0.032, n, mul(tone, rnd.uniform(0.65, 0.95)), segs=1)
        plank(p, "board", M @ V3(-0.37, 0.10, e + 0.028), M @ V3(0.37, 0.90, e + 0.028), 0.10, 0.026, n, mul(tone, rnd.uniform(0.65, 0.95)), segs=1)
    for k in range(4):
        z = -0.375 + 0.25 * k
        plank(p, "board", (-0.5, 0.985, z), (0.5, 0.985, z), 0.24, 0.032, (0, 1, 0), mul(tone, rnd.uniform(0.75, 1.05)), segs=1)
    for x in (-0.36, 0.36):
        plank(p, "board", (x, 1.012, -0.5), (x, 1.012, 0.5), 0.10, 0.026, (0, 1, 0), mul(tone, 0.8), segs=1)
    level()


def yard():
    """The small things of the yard."""
    a = At("Bench")     # half a log on splayed legs, 1.8 m
    p = a.part
    XF[1] = a.o
    plank(p, "oak", (-0.9, 0.44, 0), (0.9, 0.44, 0), 0.36, 0.085, (0, 1, 0), mul(WARM, 1.1), segs=5, edge=0.03, wane=0.012)
    for x in (-0.66, 0.66):
        for z in (-0.11, 0.11):
            rod(p, "oak", [V3(x * 1.1, 0.0, z * 1.7), V3(x, 0.42, z)], [0.032, 0.036], mul(WARM, 0.9), 7)
    a = At("Bedroll")   # blankets on straw and a rolled one for the head (towards -z), 0.8 by 1.95 m
    p = a.part
    XF[1] = a.o
    for k in range(60):
        q = rnd.choice((-1, 1))
        tuft(p, V3(q * 0.38, 0.03, rnd.uniform(-0.9, 0.95)), V3(q, rnd.uniform(-0.1, 0.25), rnd.uniform(-1, 1)), rnd.uniform(0.10, 0.24), 0.006, HAY)
    for wide, z0, z1, h0, tone_, seed in ((0.40, -0.93, 0.95, 0.055, 0.62, 1.0), (0.43, -0.42, 0.97, 0.085, 1.0, 2.0)):
        P, N, C = [], [], []
        nu, nv = 10, 14
        def blanket(i, j):
            u, v = i / nu * 2 - 1, j / nv
            e = max(0.0, abs(u) - 0.82) / 0.18
            y = h0 + 0.016 * math.sin(u * 5 + v * 9 + seed) + 0.012 * math.sin(v * 21 + u * 2.4 + seed) - (h0 + 0.01) * e ** 1.6
            return V3(u * wide + 0.012 * math.sin(v * 13 + seed), y, z0 + (z1 - z0) * v + 0.02 * math.sin(u * 6 + seed))
        for j in range(nv + 1):
            for i in range(nu + 1):
                n = np.cross(blanket(i, j + 0.1) - blanket(i, j - 0.1), blanket(i + 0.1, j) - blanket(i - 0.1, j))
                P.append(blanket(i, j))
                N.append(unit(n) * (1 if n[1] >= 0 else -1))
                band = 0.55 if j in (nv - 1, nv - 3) or j in (1,) else 1.0
                C.append(mul((0.92, 0.9, 0.86), tone_ * band * rnd.uniform(0.92, 1.05)))
        emit(p, "wool", P, N, C, [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)])
    P, N, C = [], [], []        # the pillow: a blanket rolled and tied
    for i in range(9):
        x = -0.31 + 0.62 * i / 8
        rr = 0.085 * (1 - 0.18 * (1 if i in (2, 6) else 0)) * (0.86 if i in (0, 8) else 1.0)
        for k in range(11):
            t = math.tau * k / 10
            P.append(V3(x, 0.10 + math.sin(t) * rr * 0.9, -0.76 + math.cos(t) * rr))
            N.append(V3(0, math.sin(t), math.cos(t)))
            C.append(mul((0.8, 0.76, 0.7), (0.5 if i in (2, 6) else 1.0) * (0.92 + 0.08 * math.sin(k * 3.0))))
    emit(p, "wool", P, N, C, [(i * 11 + k, i * 11 + k + 1, (i + 1) * 11 + k + 1, (i + 1) * 11 + k) for i in range(8) for k in range(10)])
    for i, d in ((0, -1), (8, 1)):
        emit(p, "wool", P[i * 11:i * 11 + 10], [V3(d, 0, 0)] * 10, [(0.45, 0.42, 0.38)] * 10, [tuple(range(10))])
    a = At("Bones")     # what is left of somebody's goat, 1.6 m about
    p = a.part
    XF[1] = a.o
    ivory = (0.50, 0.43, 0.31)
    def long_bone(c, yaw, l, r):
        d = V3(math.cos(yaw), rnd.uniform(-0.04, 0.04), math.sin(yaw))
        s_ = V3(-d[2], 0, d[0])
        q = [np.asarray(c, float) + d * l * t + s_ * 0.05 * l * math.sin(t * math.pi) for t in (-0.5, -0.46, -0.38, 0.0, 0.38, 0.46, 0.5)]
        rod(p, "paint", q, [r * 0.9, r * 1.6, r * 0.85, r * 0.75, r * 0.85, r * 1.5, r * 0.9], mul(ivory, rnd.uniform(0.75, 1.0)), 6)
    for c, yw, l, r_ in (((-0.35, 0.02, 0.3), 0.3, 0.27, 0.013), ((0.42, 0.02, 0.35), 2.0, 0.22, 0.011), ((0.1, 0.02, -0.55), 1.1, 0.25, 0.012), ((-0.6, 0.02, -0.2), 2.6, 0.18, 0.010), ((0.65, 0.02, -0.3), 0.6, 0.20, 0.010)):
        long_bone(c, yw, l, r_)
    spine = [V3(-0.42 + 0.075 * k, 0.045 + 0.012 * math.sin(k * 0.8), 0.02 + 0.05 * math.sin(k * 0.45)) for k in range(12)]
    rod(p, "paint", spine, [0.016 + 0.007 * (k % 2) for k in range(12)], mul(ivory, 0.85), 6)
    for k in range(1, 8):       # ribs, half of them standing
        c_ = spine[k + 1]
        for s_ in (-1, 1):
            if (k * 3 + s_) % 5 == 0:
                continue
            h_ = 0.13 * math.sin(0.5 + k * 0.28) if s_ > 0 else 0.03
            rod(p, "paint", [c_, c_ + V3(0.01, h_ * 0.75, s_ * 0.05), c_ + V3(0.02, h_, s_ * 0.13), c_ + V3(0.035, h_ * 0.55, s_ * 0.20)], [0.007, 0.007, 0.006, 0.004], mul(ivory, rnd.uniform(0.7, 0.95)), 4)
    k0 = V3(0.62, 0.0, 0.12)    # its skull, with the horns still on
    prof = [(0.0, 0.026, 0.026, 0.030), (0.045, 0.036, 0.034, 0.036), (0.11, 0.050, 0.045, 0.050), (0.17, 0.066, 0.056, 0.064), (0.23, 0.058, 0.058, 0.070), (0.275, 0.022, 0.026, 0.062)]
    P, N, C = [], [], []
    for x_, w_, h_, y_ in prof:
        for i in range(9):
            q = math.tau * i / 8
            d = V3(0, math.sin(q), math.cos(q))
            eye_ = 0.45 if x_ == 0.17 and i in (1, 3) else 1.0
            P.append(k0 + V3(0.14 - x_, y_ + d[1] * h_ * eye_, d[2] * w_ * (0.8 + 0.2 * eye_)))
            N.append(unit(d + V3(0.25 if x_ < 0.1 else (-0.4 if x_ > 0.22 else 0), 0, 0)))
            C.append(mul(ivory, 0.18 if eye_ < 1 else rnd.uniform(0.82, 1.0)))
    emit(p, "paint", P, N, C, [(j * 9 + i, j * 9 + i + 1, (j + 1) * 9 + i + 1, (j + 1) * 9 + i) for j in range(5) for i in range(8)])
    emit(p, "paint", P[:8], [V3(1, 0, 0)] * 8, [mul(ivory, 0.35)] * 8, [tuple(range(8))])
    for s_ in (-1, 1):
        rod(p, "paint", [k0 + V3(-0.085, 0.115, s_ * 0.026), k0 + V3(-0.12, 0.19, s_ * 0.045), k0 + V3(-0.19, 0.235, s_ * 0.075), k0 + V3(-0.27, 0.225, s_ * 0.11)], [0.018, 0.015, 0.010, 0.003], (0.24, 0.20, 0.15), 6)
    a = At("Herbs")     # a bunch hung up to dry by its stalks (y = 0), 0.42 m long; the game dyes it
    p = a.part
    XF[1] = a.o
    for k in range(9):
        q = k * 2.4
        rod(p, "bark", [V3(0.008 * math.cos(q), 0.03, 0.008 * math.sin(q)), V3(0.03 * math.cos(q), -0.16, 0.03 * math.sin(q))], 0.0035, (0.55, 0.5, 0.35), 3)
    rod(p, "hay", [V3(0.018 * math.cos(math.tau * k / 6), -0.035, 0.018 * math.sin(math.tau * k / 6)) for k in range(7)], 0.006, (0.6, 0.5, 0.35), 4)
    for k in range(46):
        q = k * 2.399
        t = (k + 0.5) / 46
        d = V3(math.cos(q), 0, math.sin(q))
        c_ = d * (0.02 + 0.055 * math.sin(math.pi * (0.12 + 0.8 * t))) + UP * (-0.10 - 0.27 * t)
        way = unit(d * 0.55 - UP + V3(rnd.uniform(-0.3, 0.3), 0, rnd.uniform(-0.3, 0.3)))
        side = unit(np.cross(way, d)) * 0.014
        n_ = unit(d + UP * 0.2)
        l_ = rnd.uniform(0.05, 0.085)
        emit(p, "leaves", [c_, c_ + way * l_ * 0.5 - side, c_ + way * l_, c_ + way * l_ * 0.5 + side], [n_] * 4, [mul((0.95, 0.95, 0.95), rnd.uniform(0.55, 1.0))] * 4, [(0, 1, 2, 3)])
    a = At("Trough")    # 2.6 m of dug-out log on two chocks; its water is the game's (y = 0.42)
    p = a.part
    XF[1] = a.o
    n = 7
    P, N, C, U = [], [], [], []
    ring = [(math.pi + math.pi * k / n) for k in range(n + 1)]
    for i in range(7):
        x = -1.3 + 2.6 * i / 6
        w = 0.33 + 0.02 * math.sin(i * 2.1)
        for t in ring:
            d = V3(0, math.sin(t), math.cos(t))
            P.append(V3(x, 0.47, 0) + d * V3(0, 0.36, w))
            N.append(d)
            C.append(mul(WARM, rnd.uniform(0.6, 0.85)))
            U.append((x / 2.0, 1 - (ROWS["oak"][0][1][0] + (t - math.pi) / math.pi * 94) / 1024))
    w_ = n + 1
    emit(p, "oak", P, N, C, [(i * w_ + j, i * w_ + j + 1, (i + 1) * w_ + j + 1, (i + 1) * w_ + j) for i in range(6) for j in range(n)], U)
    P, N, C, U = [], [], [], []
    for i in range(7):
        x = -1.16 + 2.32 * i / 6
        for t in ring:
            d = V3(0, math.sin(t), math.cos(t))
            P.append(V3(x, 0.47, 0) + d * V3(0, 0.27, 0.25))
            N.append(-d)
            C.append(mul(WARM, 0.42))
            U.append((x / 2.0, 1 - (300 + (t - math.pi) / math.pi * 70) / 1024))
    emit(p, "oak", P, N, C, [(i * w_ + j, i * w_ + j + 1, (i + 1) * w_ + j + 1, (i + 1) * w_ + j) for i in range(6) for j in range(n)], U)
    for s in (-1, 1):
        plank(p, "oak", (-1.3, 0.475, s * 0.292), (1.3, 0.475, s * 0.292), 0.085, 0.025, (0, 1, 0), mul(WARM, 1.0), segs=4, wane=0.004)
        x = s * 1.23
        plank(p, "oak", (x, 0.2, -0.02), (x, 0.485, -0.02), 0.6, 0.14, (s, 0, 0), mul(WARM, 0.9), edge=0.03)
        plank(p, "oak", (s * 1.301, 0.3, -0.3), (s * 1.301, 0.3, 0.3), 0.36, 0.02, (s, 0, 0), mul(WARM, 0.8), edge=0.01)
        baulk(p, (s * 0.8, 0.09, -0.36), (s * 0.8, 0.09, 0.36), 0.18, face=(0, 1, 0))
    a = At("Block")     # the chopping block with its axe
    p = a.part
    XF[1] = a.o
    turned_ring(p, "bark", [(0.34, -0.1), (0.31, 0.10), (0.30, 0.42), (0.295, 0.5)], 12, (0.8, 0.72, 0.62), "y")
    turned_ring(p, "oak", [(0.295, 0.5), (0.2, 0.508), (0.0, 0.512)], 12, (0.98, 0.83, 0.62), "y")
    rod(p, "oak", [V3(0.05, 0.6, 0.0), V3(0.24, 0.78, 0.02), V3(0.46, 1.0, 0.03), V3(0.55, 1.07, 0.03)], [0.016, 0.017, 0.016, 0.02], (0.95, 0.82, 0.62), 7)
    for z in (-1, 1):
        P = [V3(0.13, 0.69, z * 0.02), V3(0.05, 0.62, z * 0.022), V3(-0.09, 0.46, z * 0.003), V3(0.02, 0.44, z * 0.003), V3(0.11, 0.56, z * 0.02)]
        emit(p, "metal", P, [V3(0, 0, z)] * 5, [(0.12, 0.12, 0.13)] * 2 + [(0.42, 0.42, 0.44)] * 2 + [(0.14, 0.14, 0.15)], [(0, 1, 2, 3, 4)])
    a = At("Firewood")  # a split pile between two posts, 1.7 m
    p = a.part
    XF[1] = a.o
    for r in range(5):
        x = -0.78 + (0.07 if r % 2 else 0.0)
        while x < 0.76:
            w = rnd.uniform(0.11, 0.18)
            y = 0.09 + r * 0.145
            L = rnd.uniform(0.40, 0.47)
            k = rnd.randrange(3)
            q = [rnd.uniform(-0.3, 0.3) + math.tau * j / 3 for j in range(3)] if k else [math.tau * j / 6 for j in range(6)]
            P = [V3(x + w / 2 + math.cos(t) * w * 0.52, y + math.sin(t) * 0.075, 0) for t in q]
            for j in range(len(P)):
                u, v = P[j], P[(j + 1) % len(P)]
                nn = unit(V3(v[1] - u[1], u[0] - v[0], 0))
                bark = j == 0 or not k
                c = mul((0.75, 0.68, 0.6) if bark else (0.9, 0.76, 0.56), rnd.uniform(0.75, 1.1))
                emit(p, "bark" if bark else "oak", [u - V3(0, 0, L), v - V3(0, 0, L), v + V3(0, 0, L), u + V3(0, 0, L)], [nn] * 4, [c] * 4, [(0, 1, 2, 3)], [(0, 0.1), (0, 0.18), (0.4, 0.18), (0.4, 0.1)])
            for s in (-1, 1):
                emit(p, "oak", [q_ + V3(0, 0, s * L) for q_ in P], [V3(0, 0, s)] * len(P), [mul((0.98, 0.8, 0.58), rnd.uniform(0.75, 1.02))] * len(P), [tuple(range(len(P)))], [(0.3 + q_[0] * 0.2, 0.3 + q_[1] * 0.2) for q_ in P])
            x += w * 1.02
    for x in (-0.88, 0.88):
        baulk(p, (x, -0.2, 0), (x, 0.95, 0), 0.07, wane=0.005)
    a = At("Scarecrow")
    p = a.part
    XF[1] = a.o
    rod(p, "oak", [V3(0, -0.2, 0), V3(0.02, 1.0, 0), V3(0.0, 2.05, 0)], [0.045, 0.04, 0.03], WARM, 7)
    rod(p, "oak", [V3(-0.82, 1.5, 0.0), V3(0, 1.53, 0.03), V3(0.84, 1.46, 0.0)], 0.026, WARM, 6)
    coat = (0.20, 0.145, 0.10)
    def cloth(prof, n, col, c, sq=0.62, turn=0.0):
        P, N, C = [], [], []
        for j, (r, y) in enumerate(prof):
            for i in range(n + 1):
                q = math.tau * i / n
                f = 1 + 0.12 * math.sin(i * 2.0 + j) * (1 - j / len(prof)) + 0.05 * math.sin(i * 5.0)
                d = V3(math.cos(q), 0, math.sin(q) * sq)
                P.append(np.asarray(c, float) + d * r * f + UP * (y + (0.05 * math.sin(i * 3.7) if j == 0 else 0.0)))
                N.append(unit(V3(math.cos(q), 0.1, math.sin(q) / sq)))
                C.append(mul(col, rnd.uniform(0.7, 1.15)))
        emit(p, "cloth", P, N, C, [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(len(prof) - 1) for i in range(n)])
    cloth([(0.36, 0.78), (0.30, 1.0), (0.24, 1.2), (0.27, 1.45), (0.12, 1.6), (0.07, 1.64)], 14, coat, (0, 0, 0))
    for s in (-1, 1):       # sleeves, hanging
        P, N, C = [], [], []
        for j in range(5):
            t = j / 4
            c = V3(s * (0.2 + 0.58 * t), 1.5 - 0.03 * t, 0.0)
            for i in range(9):
                q = math.tau * i / 8
                r = 0.085 + 0.03 * t
                drop = 0.10 * t * max(0.0, -math.sin(q))
                P.append(c + V3(0, math.sin(q) * r - drop, math.cos(q) * r * 0.8))
                N.append(V3(0, math.sin(q), math.cos(q)))
                C.append(mul(coat, rnd.uniform(0.7, 1.1)))
        emit(p, "cloth", P, N, C, [(j * 9 + i, j * 9 + i + 1, (j + 1) * 9 + i + 1, (j + 1) * 9 + i) for j in range(4) for i in range(8)])
        for _ in range(14):
            tuft(p, V3(s * 0.78, 1.45, rnd.uniform(-0.05, 0.05)), V3(s, rnd.uniform(-0.8, 0.3), rnd.uniform(-0.6, 0.6)), rnd.uniform(0.12, 0.24), 0.006, HAY)
    for _ in range(30):
        q = rnd.random() * math.tau
        tuft(p, V3(math.cos(q) * 0.28, 0.82, math.sin(q) * 0.18), V3(math.cos(q) * 0.4, -1, math.sin(q) * 0.4), rnd.uniform(0.12, 0.26), 0.006, HAY)
    sack = (0.52, 0.42, 0.27)
    turned_ring(p, "cloth", [(0.05, 1.63), (0.11, 1.69), (0.155, 1.80), (0.15, 1.92), (0.09, 2.02), (0.0, 2.05)], 12, sack, "y", vary=0.1, joints=12)
    for x in (-0.055, 0.055):
        rod(p, "cloth", [V3(x, 1.845, 0.140), V3(x + 0.002, 1.842, 0.158)], 0.017, (0.03, 0.025, 0.02), 6)
    rod(p, "cloth", [V3(-0.06, 1.755, 0.145), V3(-0.02, 1.742, 0.156), V3(0.03, 1.745, 0.155), V3(0.065, 1.76, 0.143)], 0.006, (0.05, 0.04, 0.03), 4)
    turned_ring(p, "hay", [(0.36, 1.90), (0.30, 1.945), (0.15, 1.97), (0.135, 2.10), (0.06, 2.17), (0.0, 2.175)], 14, (0.40, 0.31, 0.19), "y", vary=0.08, joints=14)
    turned_ring(p, "hay", [(0.0, 1.93), (0.30, 1.93), (0.36, 1.90)], 14, (0.25, 0.19, 0.12), "y")
    a = At("Basket")    # a withy basket of cabbages
    p = a.part
    XF[1] = a.o
    n = 16
    for j in range(7):      # the weave: over one stake, under the next
        y = 0.03 + j * 0.05
        r = 0.27 + 0.09 * j / 6
        rod(p, "oak", [V3(math.cos(math.tau * k / (2 * n)), 0, math.sin(math.tau * k / (2 * n))) * (r + (0.012 if (k // 2 + j) % 2 else -0.012)) + UP * y for k in range(2 * n + 1)], 0.022, mul((1.0, 0.82, 0.55), rnd.uniform(0.75, 1.05)), 4)
    turned_ring(p, "oak", [(0.0, 0.02), (0.27, 0.02)][::-1], n, mul(WARM, 0.5), "y")
    rod(p, "oak", [V3(math.cos(t) * 0.36, 0.34 + 0.30 * math.sin(t), 0) for t in [math.pi * k / 10 for k in range(11)]], 0.018, (1.0, 0.8, 0.55), 5)
    for q in range(5):
        c = V3(math.cos(q * 1.257) * 0.17, 0.37, math.sin(q * 1.257) * 0.17) if q < 4 else V3(0.01, 0.47, 0.0)
        cabbage(p, c, 0.135)
    a = At("HayRack")   # two leaning frames of rails with hay between them, 1.8 m
    p = a.part
    XF[1] = a.o
    for s in (-1, 1):
        for x in (-0.86, 0.86):
            baulk(p, (x, 0, s * 0.42), (x, 1.15, -s * 0.10), 0.075, face=(1, 0, 0), wane=0.004)
        for y, z in ((0.5, 0.195), (1.12, 0.40)):
            rod(p, "oak", [V3(-0.95, y, s * z), V3(0.95, y + 0.01, s * z)], 0.03, WARM, 6)
        for k in range(10):
            x = -0.78 + k * 0.173
            rod(p, "oak", [V3(x, 0.48, s * 0.19), V3(x, 1.14, s * 0.41)], 0.014, mul(WARM, 1.1), 5)
    heap(p, (0, 0.52, 0), 0.82, 0.62, 2.7, 110, squash=(1.0, 0.34), power=0.4)
    a = At("Sign")      # a board on two posts, 1.7 m; its words are the game's (z = 0.05, y = 1.72)
    p = a.part
    XF[1] = a.o
    for x in (-0.78, 0.78):
        baulk(p, (x, -0.3, -0.03), (x + 0.01, 2.12, -0.03), 0.11, wane=0.006)
    for k, h in ((0, 0.22), (1, 0.21)):
        plank(p, "board", (-0.95, 1.61 + 0.215 * k, 0.03), (0.95, 1.62 + 0.215 * k, 0.03), h, 0.035, (0, 0, 1), mul((0.98, 0.88, 0.75), rnd.uniform(0.9, 1.02)), segs=3)
    level()


def old_things():
    """What stands about in camps and barrows."""
    a = At("Firepit")       # stones round burnt logs, 1.6 m across; the flame is the game's
    p = a.part
    for i in range(10):
        q = math.tau * i / 10 + rnd.uniform(-0.12, 0.12)
        s_ = rnd.uniform(0.85, 1.2)
        t, u = rnd.uniform(-0.25, 0.25), q + rnd.uniform(-0.4, 0.4)
        ax = V3(math.cos(u), t, math.sin(u))
        ax = unit(ax)
        up = unit(UP - ax * float(UP @ ax) + V3(rnd.uniform(-0.15, 0.15), 0, rnd.uniform(-0.15, 0.15)))
        up = unit(up - ax * float(up @ ax))
        block(p, "ashlar", a.p(math.cos(q) * 0.66, 0.085, math.sin(q) * 0.66), (0.24 * s_, 0.24 * s_, 0.33 * s_), mul(GREY, rnd.uniform(0.55, 0.95)), axes=(ax, up, np.cross(ax, up)), b=0.055)
    XF[1] = a.o
    for i in range(6):
        q = math.tau * i / 6 + rnd.uniform(-0.2, 0.2)
        d = V3(math.cos(q), 0, math.sin(q))
        k = rnd.uniform(0.6, 1.0)
        rod(p, "bark", [d * 0.44 * k + UP * 0.05, d * 0.18 * k + UP * 0.20, -d * 0.05 + UP * (0.30 + 0.05 * k)], [0.050, 0.047, 0.030], mul((0.24, 0.21, 0.19), rnd.uniform(0.5, 1.2)), 7)
    P, N, C = [V3(0, 0.055, 0)], [UP], [(0.16, 0.15, 0.145)]
    for i in range(14):
        q = math.tau * i / 14
        P.append(V3(math.cos(q), 0, math.sin(q)) * 0.62 + UP * 0.012)
        N.append(UP)
        C.append((0.07, 0.065, 0.06))
    emit(p, "paint", P, N, C, [(0, 1 + i, 1 + (i + 1) % 14) for i in range(14)])

    a = At("Brazier")       # an iron basket of coals on three feet, 1.05 m; the flame is the game's (y = 1.0)
    p = a.part
    XF[1] = a.o
    turned_ring(p, "metal", [(0.0, 0.80), (0.12, 0.80), (0.24, 0.88), (0.29, 1.01)], 14, mul(IRON_, 1.3), "y")
    turned_ring(p, "metal", [(0.29, 1.01), (0.305, 1.01), (0.305, 1.045), (0.275, 1.045), (0.235, 0.92), (0.0, 0.88)], 14, mul(IRON_, 1.6), "y")
    for i in range(3):
        q = math.tau * i / 3 + 0.4
        d = V3(math.cos(q), 0, math.sin(q))
        rod(p, "metal", [d * 0.33, d * 0.27 + UP * 0.05, d * 0.07 + UP * 0.46, d * 0.17 + UP * 0.78, d * 0.29 + UP * 1.02, d * 0.34 + UP * 1.10], [0.022, 0.017, 0.015, 0.016, 0.014, 0.008], mul(IRON_, 1.5), 6)
    turned_ring(p, "metal", [(0.06, 0.43), (0.10, 0.44), (0.10, 0.49), (0.06, 0.50)], 10, mul(IRON_, 1.5), "y")
    for i in range(13):
        q, d = i * 2.4, 0.03 + 0.17 * math.sqrt(i / 13)
        c_ = V3(math.cos(q) * d, 0.95 + rnd.uniform(-0.01, 0.025), math.sin(q) * d)
        axis = unit(V3(rnd.uniform(-1, 1), rnd.uniform(-0.3, 0.3), rnd.uniform(-1, 1)))
        rod(p, "paint", [c_ - axis * 0.05, c_ + axis * 0.05], [0.034, 0.030], mul((0.10, 0.09, 0.095), rnd.uniform(0.6, 1.5)), 5)

    a = At("Chest")         # 1 m wide, its front towards +z
    p = a.part
    XF[1] = a.o
    dark = (0.62, 0.52, 0.42)
    for z, n in ((0.29, 1), (-0.29, -1)):
        for k in range(3):
            plank(p, "oak", (-0.47, 0.10 + 0.155 * k, z), (0.47, 0.10 + 0.155 * k, z), 0.15, 0.035, (0, 0, n), mul(dark, rnd.uniform(0.75, 1.05)), segs=2)
    for x in (-0.47, 0.47):
        for k in range(3):
            plank(p, "oak", (x, 0.10 + 0.155 * k, -0.27), (x, 0.10 + 0.155 * k, 0.27), 0.15, 0.035, (np.sign(x), 0, 0), mul(dark, rnd.uniform(0.75, 1.05)))
    plank(p, "oak", (-0.46, 0.05, 0), (0.46, 0.05, 0), 0.56, 0.03, (0, 1, 0), mul(dark, 0.6))
    for k in range(7):      # a rounded lid of narrow staves
        q = math.pi * (k + 0.5) / 7
        d = V3(0, math.sin(q) * 0.75, math.cos(q))
        plank(p, "oak", V3(-0.50, 0.49, 0) + d * 0.295, V3(0.50, 0.49, 0) + d * 0.295, 0.135, 0.03, unit(V3(0, math.sin(q) / 0.75, math.cos(q))), mul(dark, rnd.uniform(0.75, 1.05)))
    for x in (-0.485, 0.485):
        P = [V3(x, 0.49, 0)] + [V3(x, 0.49 + math.sin(math.pi * k / 8) * 0.21, math.cos(math.pi * k / 8) * 0.285) for k in range(9)]
        emit(p, "oak", P, [V3(np.sign(x), 0, 0)] * 10, [mul(dark, 0.7)] * 10, [(0, k + 1, k + 2) for k in range(8)], [(0.1 + q[2] * 0.2, 0.6 + q[1] * 0.05) for q in P])
    for x in (-0.33, 0.33):
        for z in (-1, 1):
            strap(p, V3(x, 0.02, z * 0.312), V3(x, 0.49, z * 0.312), 0.07, 0.012, (0, 0, z), mul(IRON_, 1.4))
        arc = [V3(x, 0.49, 0) + V3(0, math.sin(math.pi * k / 8) * 0.237, math.cos(math.pi * k / 8) * 0.314) for k in range(9)]
        for u, v in zip(arc, arc[1:]):
            strap(p, u, v, 0.07, 0.012, unit((u + v) / 2 - V3(x, 0.45, 0)), mul(IRON_, 1.4))
        for k in range(4):
            rod(p, "metal", [V3(x, 0.08 + 0.12 * k, 0.316), V3(x, 0.08 + 0.12 * k, 0.330)], 0.013, mul(IRON_, 2.2), 6)
    strap(p, V3(0, 0.36, 0.316), V3(0, 0.53, 0.316), 0.13, 0.016, (0, 0, 1), mul(IRON_, 1.7))
    rod(p, "metal", [V3(0, 0.43, 0.322), V3(0, 0.43, 0.345)], 0.028, mul(IRON_, 2.4), 8)
    for x in (-1, 1):
        rod(p, "metal", [V3(x * 0.50, 0.34, -0.09), V3(x * 0.535, 0.27, -0.07), V3(x * 0.535, 0.27, 0.07), V3(x * 0.50, 0.34, 0.09)], 0.011, mul(IRON_, 1.6), 5)

    a = At("Satchel")       # a herbalist's bag slumped on the floor
    p = a.part
    XF[1] = a.o
    hide = (0.30, 0.17, 0.09)
    P, N, C = [], [], []
    for j in range(9):
        t = j / 8
        for i in range(17):
            q = math.tau * i / 16
            w_, d_ = 0.215 * (1 - 0.10 * t), 0.10 * (1 - 0.35 * t)
            c_, s_ = math.cos(q), math.sin(q)
            sq = 1.0 / max(abs(c_) ** 4 + abs(s_) ** 4, 1e-6) ** 0.25
            P.append(V3(c_ * w_ * sq * 0.92, 0.30 * t - 0.03 * t * abs(c_), s_ * d_ * sq + 0.03 * t))
            N.append(unit(V3(c_ / w_ * 0.1, 0.12, s_ / d_ * 0.1)))
            C.append(mul(hide, rnd.uniform(0.7, 1.1)))
    emit(p, "wool", P, N, C, [(j * 17 + i, j * 17 + i + 1, (j + 1) * 17 + i + 1, (j + 1) * 17 + i) for j in range(8) for i in range(16)])
    P, N, C = [], [], []        # its flap
    for j in range(6):
        t = j / 5
        for i in range(9):
            u = i / 4 - 1
            P.append(V3(u * 0.205 * (1 - 0.12 * t * t), 0.305 + 0.012 * math.sin(t * 3) - 0.19 * t ** 1.6, -0.035 + 0.155 * math.sin(min(1.0, t * 1.4) * math.pi / 2) + 0.014))
            N.append(unit(V3(0, 1 - t, t + 0.1)))
            C.append(mul(hide, (0.55 if i in (0, 8) or j == 5 else 0.95) * rnd.uniform(0.85, 1.1)))
    emit(p, "wool", P, N, C, [(j * 9 + i, j * 9 + i + 1, (j + 1) * 9 + i + 1, (j + 1) * 9 + i) for j in range(5) for i in range(8)])
    rod(p, "metal", [V3(0, 0.135, 0.133), V3(0, 0.135, 0.146)], 0.022, (0.42, 0.33, 0.16), 8)
    rod(p, "wool", [V3(-0.20, 0.27, 0.02), V3(-0.33, 0.13, 0.05), V3(-0.40, 0.02, 0.10), V3(-0.28, 0.012, 0.24), V3(0.02, 0.012, 0.30), V3(0.30, 0.015, 0.20), V3(0.34, 0.10, 0.08), V3(0.20, 0.27, 0.02)], 0.013, mul(hide, 0.8), 5)
    for k in range(9):          # yarrow, still tied
        rod(p, "bark", [V3(-0.05 + 0.012 * k, 0.29, 0.0), V3(-0.12 + 0.03 * k, 0.42 + rnd.uniform(-0.02, 0.03), -0.03)], 0.003, (0.5, 0.46, 0.3), 3)

    a = At("Lantern")       # iron and horn, 0.34 m
    p = a.part
    XF[1] = a.o
    turned_ring(p, "metal", [(0.0, 0.0), (0.085, 0.0), (0.085, 0.03), (0.07, 0.04), (0.0, 0.04)], 8, mul(IRON_, 1.6), "y")
    turned_ring(p, "metal", [(0.08, 0.22), (0.095, 0.225), (0.03, 0.29), (0.02, 0.31), (0.0, 0.312)], 8, mul(IRON_, 1.6), "y")
    for i in range(8):
        q = math.tau * i / 8
        d = V3(math.cos(q), 0, math.sin(q))
        rod(p, "metal", [d * 0.076 + UP * 0.035, d * 0.079 + UP * 0.225], 0.005, mul(IRON_, 1.6), 4)
    turned_ring(p, "paint", [(0.070, 0.04), (0.072, 0.222)], 8, (0.55, 0.44, 0.24), "y")
    rod(p, "metal", [V3(math.cos(t) * 0.06, 0.30 + 0.09 * math.sin(t), 0) for t in [math.pi * k / 8 for k in range(9)]], 0.005, mul(IRON_, 1.6), 5)

    a = At("Roots")         # hanging through a roof: from y = 0 down, 1.1 m
    p = a.part
    XF[1] = a.o
    def hang(at, l, rr, way, deep):
        P = [np.asarray(at, float)]
        n = max(3, int(l / 0.11))
        w = np.asarray(way, float)
        for i in range(n):
            w = unit(w + V3(rnd.uniform(-0.45, 0.45), -0.28, rnd.uniform(-0.45, 0.45)))
            P.append(P[-1] + w * l / n)
        rod(p, "bark", P, [max(0.0022, rr * (1 - k / n) ** 0.8) for k in range(n + 1)], mul((0.55, 0.45, 0.34), rnd.uniform(0.6, 1.1)), 5 if deep == 0 else 3)
        if deep < 2:
            for k in range(1, n):
                if rnd.random() < (0.55 if deep == 0 else 0.35):
                    hang(P[k], l * rnd.uniform(0.22, 0.5), rr * 0.45, V3(rnd.uniform(-1, 1), -0.5, rnd.uniform(-1, 1)), deep + 1)
    for k in range(6):
        hang((rnd.uniform(-0.5, 0.5), 0.06, rnd.uniform(-0.4, 0.4)), rnd.uniform(0.5, 1.1), rnd.uniform(0.010, 0.024), (rnd.uniform(-0.4, 0.4), -1, rnd.uniform(-0.4, 0.4)), 0)
    level()


def cabbage(p, c, r):
    """A tight heart in loose, veined leaves."""
    green = (0.15, 0.27, 0.075)
    P, N, C = [], [], []
    for j in range(6):
        t = math.pi * j / 5
        for i in range(11):
            q = math.tau * i / 10
            d = V3(math.sin(t) * math.cos(q), math.cos(t), math.sin(t) * math.sin(q))
            P.append(c + d * r * 0.82)
            N.append(d)
            C.append(mul((0.33, 0.45, 0.17), 0.85 + 0.2 * math.sin(i * 2.4 + j)))
    emit(p, "paint", P, N, C, [(j * 11 + i, j * 11 + i + 1, (j + 1) * 11 + i + 1, (j + 1) * 11 + i) for j in range(5) for i in range(10)])
    for k in range(7):
        q = k * 0.9 + rnd.random() * 0.4
        d = V3(math.cos(q), 0, math.sin(q))
        s = np.cross(UP, d)
        P, N, C = [], [], []
        for j in range(4):
            v = j / 3
            for i in range(5):
                u = i / 2 - 1.0
                w = math.sin(math.pi * (0.18 + 0.66 * v)) * 0.78
                b = d * r * (0.72 + 0.34 * v) + UP * r * (-0.75 + 1.45 * v) + s * u * w * r - d * abs(u) ** 2 * 0.28 * r * (1 - v * 0.6) + d * 0.05 * r * math.sin(i * 2.5 + j * 1.7)
                P.append(c + b)
                N.append(unit(d + UP * 0.5 * v + s * u * 0.5))
                C.append(mul(green, (1.7 if i == 2 else 1.0) * rnd.uniform(0.8, 1.15) * (0.7 + 0.5 * v)))
        emit(p, "leaves", P, N, C, [(j * 5 + i, j * 5 + i + 1, (j + 1) * 5 + i + 1, (j + 1) * 5 + i) for j in range(3) for i in range(4)])


def weather(chunk, slot, v, n, c):
    """Damp and moss at the foot of the stones, grime at the foot of the boards, moss on the thatch's shoulders."""
    o = np.array(origins[chunk])
    y = v[:, 1] - o[1]
    if slot == "ashlar" and chunk in ("Barn", "Well"):
        damp = 1 - step(0.0, 0.55, y)
        return c * (1 - damp[:, None] * 0.5) + c * np.array((0.5, 0.58, 0.36)) * damp[:, None] * 0.5
    if slot == "grey" and chunk == "Barn":
        low = (1 - step(0.7, 1.5, y)) * (0.6 + 0.4 * noise(v[:, 0] * 1.4 + v[:, 2], y * 2.0, 3))
        return c * (1 - 0.45 * low[:, None]) + np.array((0.10, 0.12, 0.05)) * 0.35 * low[:, None]
    if slot == "thatch":
        up = step(0.2, 0.7, n[:, 1])
        k = np.clip(noise(v[:, 0] * 0.55 + 3.1, (v[:, 2] + y) * 0.6, 7) * 1.7 - 0.62, 0, 1) * up * (0.35 + 0.65 * (1 - step(3.4, 6.0, y)))
        streak = np.clip(noise(v[:, 0] * 2.3, y * 0.35, 11) * 1.5 - 0.45, 0, 1) * up
        c = c * (1 - 0.30 * streak[:, None])
        return c * (1 - k[:, None] * 0.75) + np.array((0.17, 0.22, 0.085)) * k[:, None] * 0.75
    return c


if __name__ == "__main__":
    for make in (barn, wheel, wagon, well, hays, barrel_, crate_, yard, old_things):
        make()
    finish(OUT, weather, [(o[0] - 7, o[2] - 7, o[0] + 7, o[2] + 7, -0.02) for o in origins.values()], {"ashlar": 0.45, "oak": 0.42, "board": 0.42, "grey": 0.45, "hay": 0.5, "thatch": 0.45, "bark": 0.5, "cloth": 0.5}, origins, uv_slots=("oak", "board", "grey", "hay", "thatch", "bark"))
