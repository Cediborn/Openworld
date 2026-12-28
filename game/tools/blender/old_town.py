"""The first Kwaeso, long left to the forest (act 4), from the owner's own pictures (production/qa/reference/act4/
old_town.jpg, stool_house.jpg): the stool house, red clay under a thatched roof between the roots of the great
silk-cotton tree, and what is left of the houses round it: broken walls of red earth with carved panels in them.

    python old_town.py [--look]   (bpy) -> assets/sites/old_town.glb, data/sites/old_town.json
    python old_town.py --stools   -> assets/sites/stools.glb: three stools, no two alike

The tree itself, and everything green, is made by old_tree.py, which reads where the walls end from old_town.json.
In Blender: the door looks towards -Y (the game's +Z, where the path comes from), the tree stands at (0, 14), the open
ground before the house is round (0, -8). Author: Claude (NAMAROTH).
"""
import json
import math
import os
import random
import sys

import bpy
from mathutils import Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import site_kit as K  # noqa: E402
import jharna as J  # noqa: E402
import bazaar as Z  # noqa: E402
import weighing_court as W  # noqa: E402

GAME = J.GAME
R = random.Random(41)
TREE = (0.0, 14.0)
HX, Y0, Y1 = 4.15, 2.4, 9.9            # the stool house: half its width inside, its front and its back
FLOOR, WALL, RIDGE, T = 0.18, 2.75, 5.35, 0.36
EAVE = 1.05
DOOR = 1.36
FERNS = []                             # [x, y, z, how wide]: where something has taken root (old_tree.py)
VINES = []                             # [x, y, z, yaw, how far down]


def materials():
    W.materials()
    for name, col, scale in (("Earth", (0.42, 0.20, 0.11), 3.0), ("EarthFloor", (0.36, 0.19, 0.12), 3.0), ("Relief", (0.42, 0.20, 0.11), 1.0), ("Thatch", (0.36, 0.27, 0.16), 1.6), ("Under", (0.24, 0.17, 0.10), 1.6),
                             ("Cane", (0.40, 0.29, 0.17), 1.0), ("OldWood", (0.26, 0.16, 0.10), 1.0), ("Pot", (0.45, 0.24, 0.15), 1.0)):
        K.mat(name, None, col, 0.95, scale=scale)


# ------------------------------------------------------------------ earth

def relief(S, at, u, up, n, size, k):
    """Carved panel k (0..7) at `at` (its middle), u along the wall, n out of it."""
    c, r = k % 4, k // 4
    a, b = c / 4 + 0.004, (c + 1) / 4 - 0.004
    v1, v0 = 1 - r / 4 - 0.004, 1 - (r + 1) / 4 + 0.004
    at, u, up, n = Vector(at), Vector(u), Vector(up), Vector(n)
    h = size / 2
    d = 0.022
    P = lambda s, t, q=d: tuple(at + u * h * s + up * h * t + n * q)
    S.face("Relief", [P(-1, -1), P(1, -1), P(1, 1), P(-1, 1)], hint=tuple(n), uvs=[(a, v0), (b, v0), (b, v1), (a, v1)], smooth=True)
    for s0, t0, s1, t1, w in ((-1, -1, 1, -1, -up), (1, -1, 1, 1, u), (1, 1, -1, 1, up), (-1, 1, -1, -1, -u)):        # its edge
        S.face("Earth", [P(s0, t0, -0.02), P(s1, t1, -0.02), P(s1, t1), P(s0, t0)], hint=tuple(w))


def lump(p, k=1.0, s=0.0):
    return noise.noise(Vector((p[0] * k + s, p[1] * k - s, p[2] * k + 2 * s)))


def ruin(S, a, b, tops, t=0.52, panels=(), seed=0, ferns=0.8):
    """A wall of earth that the rain has been eating. tops: heights along it. panels: (metres along, height, size, which, side)."""
    a, b = Vector((*a, 0)), Vector((*b, 0))
    L = (b - a).length
    u = (b - a) / L
    n = Vector((-u.y, u.x, 0))
    nu, nz = max(4, int(L / 0.26)), 9

    def top(d):
        q = max(0.0, min(0.9999, d / L)) * (len(tops) - 1)
        i = int(q)
        f = q - i
        f = f * f * (3 - 2 * f)
        return max(0.15, tops[i] * (1 - f) + tops[i + 1] * f + 0.20 * lump((d, seed, 0), 2.3) + 0.10 * lump((d, seed, 5), 6.0))

    def P(i, j, s):
        d = L * i / nu
        h = top(d)
        z = -0.35 + (h + 0.35) * j / nz
        up = max(0.0, z) / max(h, 0.5)
        thick = t / 2 * (1 - 0.30 * up ** 2) * (1 - 0.16 * math.exp(-max(0.0, z) / 0.22))      # washed out at the foot, thin at the top
        e = min(d, L - d)
        thick *= 0.55 + 0.45 * min(1.0, e / 0.35)
        w = a + u * (d + (0.16 * lump((i * 3.1, z, seed), 1.7) if i in (0, nu) else 0.0)) + n * s * (thick + 0.055 * lump((d, z, s * 9 + seed), 1.6) + 0.022 * lump((d, z, s * 5 + seed), 5.5))
        return (w.x, w.y, z)
    for s in (-1, 1):
        for i in range(nu):
            for j in range(nz):
                q = [P(i, j, s), P(i + 1, j, s), P(i + 1, j + 1, s), P(i, j + 1, s)]
                S.face("Earth", q, hint=tuple(n * s), smooth=True, uvs=[((a + u * 0).x * 0.31 + L * (i + x) / nu / 3.0 + s * 0.37, q[k][2] / 3.0) for k, x in enumerate((0, 1, 1, 0))])
    for i in range(nu):
        S.face("Earth", [P(i, nz, -1), P(i + 1, nz, -1), P(i + 1, nz, 1), P(i, nz, 1)], hint=(0, 0, 1))
    for i in (0, nu):
        for j in range(nz):
            S.face("Earth", [P(i, j, -1), P(i, j, 1), P(i, j + 1, 1), P(i, j + 1, -1)], hint=tuple(u * (1 if i else -1)))
    yaw = math.atan2(u.y, u.x)
    m = max(1, round(L / 1.2))
    for i in range(m):
        d = L * (i + 0.5) / m
        h = min(top(d - 0.3), top(d), top(d + 0.3))
        c = a + u * d
        S.collide((c.x, c.y, h / 2), (L / m, t, h), yaw)
    for d, z, size, k, s in panels:
        c = a + u * d + n * s * (t / 2 * 0.97)
        relief(S, (c.x, c.y, z), tuple(u * s * -1), (0, 0, 1), tuple(n * s), size, k)
    d = R.uniform(0.1, 0.5)
    while d < L:
        c = a + u * d + n * R.uniform(-0.1, 0.1)
        if R.random() < ferns:
            FERNS.append([round(c.x, 2), round(c.y, 2), round(top(d) - 0.06, 2), round(R.uniform(0.6, 1.1), 2)])
        if R.random() < ferns * 0.55:
            s = R.choice((-1, 1))
            VINES.append([round(c.x + n.x * s * t * 0.5, 2), round(c.y + n.y * s * t * 0.5, 2), round(top(d), 2), round(math.atan2(n.y * s, n.x * s), 2), round(R.uniform(0.5, 1.0) * top(d), 2)])
        d += R.uniform(0.45, 0.95)
    for _ in range(int(L * 1.6)):          # what has come off it
        s = R.uniform(0.10, 0.34)
        c = a + u * R.uniform(-0.3, L + 0.3) + n * R.choice((-1, 1)) * (t / 2 + abs(R.gauss(0.1, 0.45)))
        clod(S, (c.x, c.y, s * 0.22), s)


def clod(S, c, s):
    """A lump of old wall."""
    yaw, f = R.uniform(0, 3.1), [R.uniform(0.7, 1.3), R.uniform(0.6, 1.1), R.uniform(0.45, 0.8)]
    pts = []
    for q in ((-1, -1, -1), (1, -1, -1), (1, 1, -1), (-1, 1, -1), (-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)):
        k = 0.72 if q[2] > 0 else 1.0
        p = Vector((q[0] * f[0] * k, q[1] * f[1] * k, q[2] * f[2])) * s * 0.5 * R.uniform(0.82, 1.15)
        pts.append((c[0] + p.x * math.cos(yaw) - p.y * math.sin(yaw), c[1] + p.x * math.sin(yaw) + p.y * math.cos(yaw), c[2] + p.z))
    for f_ in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)):
        q = [Vector(pts[i]) for i in f_]
        m = sum(q, Vector()) / 4
        S.face("Earth", [tuple(p) for p in q], hint=tuple(m - Vector(c)))


def houses(S):
    """What is left of the houses round the open ground."""
    S.chunk("ruins")
    # two stand close by the way in, as in the picture
    ruin(S, (-13.8, -9.2), (-9.6, -12.4), (1.2, 3.1, 3.5, 3.3), panels=((2.2, 1.75, 0.92, 0, 1), (3.3, 1.75, 0.92, 4, 1), (3.0, 1.7, 0.92, 7, -1)), seed=1)
    ruin(S, (-13.9, -9.0), (-16.2, -5.2), (1.3, 2.4, 0.8), panels=((1.6, 1.3, 0.8, 3, -1),), seed=2)
    ruin(S, (9.8, -12.6), (14.0, -9.4), (3.4, 3.6, 2.9, 1.4), panels=((1.0, 1.8, 0.92, 1, 1), (2.1, 1.8, 0.92, 5, 1), (1.4, 1.7, 0.92, 2, -1)), seed=3)
    ruin(S, (14.2, -9.2), (16.6, -4.6), (1.2, 2.6, 1.9, 0.5), panels=((2.4, 1.25, 0.8, 6, 1),), seed=4)
    # a house on the left, one on the right, further back
    ruin(S, (-19.5, 0.4), (-14.2, 1.4), (0.6, 2.6, 3.0, 2.7, 1.0), panels=((2.6, 1.55, 0.9, 2, -1), (3.8, 1.55, 0.9, 0, -1)), seed=5)
    ruin(S, (-14.0, 1.6), (-14.8, 6.8), (2.2, 3.1, 2.8, 1.6), panels=((1.5, 1.6, 0.9, 7, -1), (2.7, 1.6, 0.9, 4, -1), (3.9, 1.5, 0.9, 1, -1)), seed=6)
    ruin(S, (-20.2, 6.0), (-19.6, 0.8), (0.5, 1.6, 2.2, 0.7), seed=7)
    ruin(S, (14.4, 1.2), (19.8, 0.2), (1.4, 2.9, 3.2, 2.0, 0.5), panels=((1.6, 1.6, 0.9, 5, -1), (2.8, 1.6, 0.9, 3, -1)), seed=8)
    ruin(S, (14.8, 7.0), (14.2, 1.4), (1.0, 2.6, 3.2, 2.4), panels=((2.0, 1.6, 0.9, 6, -1), (3.4, 1.6, 0.9, 0, -1)), seed=9)
    ruin(S, (20.2, 1.0), (21.0, 5.6), (0.6, 1.9, 0.9), seed=10)
    # low ones, nearly gone, and one alone in the trees
    ruin(S, (-20.6, -14.0), (-16.4, -17.6), (0.5, 1.7, 1.1, 0.4), seed=11)
    ruin(S, (16.6, -18.0), (21.0, -15.0), (0.4, 1.3, 2.1, 0.6), panels=((3.0, 1.0, 0.7, 2, -1),), seed=12)
    ruin(S, (-22.0, 12.0), (-19.0, 16.4), (0.6, 2.4, 2.9, 1.1), panels=((2.6, 1.4, 0.9, 5, -1),), seed=13)
    ruin(S, (19.4, 17.0), (22.6, 12.4), (0.8, 2.6, 2.2, 0.5), panels=((2.4, 1.4, 0.9, 1, -1),), seed=14)


# ------------------------------------------------------------------ the stool house

def clay_wall(S, a, b, z0, z1, side, holes=()):
    """A whole wall of the house, a little uneven. side: which way is out (+1: left of a->b). holes: [(from, to, height)]."""
    a, b = Vector((*a, 0)), Vector((*b, 0))
    L = (b - a).length
    u = (b - a) / L
    n = Vector((-u.y, u.x, 0)) * side
    cuts = sorted({0.0, L} | {q for h in holes for q in h[:2]})
    xs = []
    for p, q in zip(cuts[:-1], cuts[1:]):
        m = max(1, round((q - p) / 0.55))
        xs += [p + (q - p) * i / m for i in range(m)]
    xs.append(L)
    zs = sorted({z0 + (z1 - z0) * j / 6 for j in range(7)} | {z0 + h[2] for h in holes})

    def P(d, z, s):
        hole = any(abs(d - q) < 1e-6 for h in holes for q in h[:2]) or d in (0.0, L)
        off = T / 2 + (0 if hole else 0.030 * lump((d, z, s * 7 + a.x + a.y), 0.9) + 0.012 * lump((d, z, s * 3), 3.4)) + 0.05 * math.exp(-(z - z0) / 0.18) * (s > 0)
        w = a + u * d + n * s * off
        return (w.x, w.y, z)
    for d0, d1 in zip(xs[:-1], xs[1:]):
        for za, zb in zip(zs[:-1], zs[1:]):
            if any(h[0] - 1e-6 <= d0 and d1 <= h[1] + 1e-6 and zb <= z0 + h[2] + 1e-6 for h in holes):
                continue
            for s in (-1, 1):
                S.chunk("house" if s > 0 else "room_inside")
                S.face("Earth", [P(d0, za, s), P(d1, za, s), P(d1, zb, s), P(d0, zb, s)], hint=tuple(n * s), smooth=True, uvs=[((d + a.x * 0.7) / 3.0 + 0.3 * s, z / 3.0) for d, z in ((d0, za), (d1, za), (d1, zb), (d0, zb))])
    S.chunk("house")
    for h in holes:
        for q, w in ((h[0], u), (h[1], -u)):
            S.face("Earth", [P(q, z0, -1), P(q, z0, 1), P(q, z0 + h[2], 1), P(q, z0 + h[2], -1)], hint=tuple(w))
        S.face("Earth", [P(h[0], z0 + h[2], -1), P(h[1], z0 + h[2], -1), P(h[1], z0 + h[2], 1), P(h[0], z0 + h[2], 1)], hint=(0, 0, -1))
    yaw = math.atan2(u.y, u.x)
    last = 0.0
    for h in list(holes) + [(L, L, 0)]:
        if h[0] - last > 0.05:
            c = a + u * (last + h[0]) / 2
            S.collide((c.x, c.y, (z0 + z1) / 2), (h[0] - last, T, z1 - z0), yaw)
        if h[2]:
            c = a + u * (h[0] + h[1]) / 2
            S.collide((c.x, c.y, (z0 + h[2] + z1) / 2), (h[1] - h[0], T, z1 - z0 - h[2]), yaw)
        last = h[1]


def courses(S, P, n, hint, wide, seed):
    """Thatch in courses, each hanging over the one below with a ragged edge. P(t, s, lift): t 0..1 along it, s 0..1 from the ridge down."""
    r = random.Random(seed)
    m = max(8, int(wide / 0.13))
    for c in range(n):
        s0, s1 = max(0.0, (c - 0.35) / n), (c + 1.0) / n
        for i in range(m):
            t0, t1 = i / m, (i + 1) / m
            tip = s1 + r.uniform(-0.10, 0.34) / n
            tip2 = s1 + r.uniform(-0.10, 0.34) / n
            up = 0.05 + r.uniform(0.0, 0.05)
            a, b = P(t0, s0, 0.015), P(t1, s0, 0.015)
            q, w = P(t1, (s0 + s1) / 2, 0.055), P(t0, (s0 + s1) / 2, 0.055)
            e = r.uniform(-0.25, 0.25) / m
            d, f = P(t1 + e, tip, up), P(t0 + e, tip2, up)
            L = (Vector(f) - Vector(a)).length
            uv = lambda t, v: (t * wide / 1.6 + c * 0.37, 1 - v / 1.6 - c * 0.21)
            S.face("Thatch", [a, b, q, w], hint=hint, smooth=False, uvs=[uv(t0, 0), uv(t1, 0), uv(t1, L / 2), uv(t0, L / 2)])
            S.face("Thatch", [w, q, d, f], hint=hint, smooth=False, uvs=[uv(t0, L / 2), uv(t1, L / 2), uv(t1, L), uv(t0, L)])


def cane(S, a, b, r=0.05, seg=7, knots=True):
    """A pole of bamboo, thicker at its joints."""
    a, b = Vector(a), Vector(b)
    S.tube("Cane", a, b, r, seg)
    if knots:
        L = (b - a).length
        n = int(L / 0.42)
        d = (b - a) / L
        for i in range(1, n + 1):
            p = a + d * (i * L / (n + 1))
            S.tube("Cane", p - d * 0.014, p + d * 0.014, r * 1.14, seg)


def roof(S):
    ex = HX + T + EAVE                          # how far the eaves are out
    slope = (RIDGE - WALL - FLOOR) / (HX + T / 2)
    low = RIDGE - slope * ex
    yf, yb = Y0 - 1.15, Y1 + 0.85
    sag = lambda y: 0.10 * math.sin(math.pi * (y - yf) / (yb - yf))
    nz = 1 / math.hypot(1, slope)
    for s in (-1, 1):
        S.chunk("roof")

        def P(t, q, lift, s=s):
            y = yf + (yb - yf) * t
            x = ex * q
            return (s * (x + lift * slope * nz), y, RIDGE - slope * x - sag(y) + lift * nz + 0.03)
        courses(S, P, 9, (s, 0, 1), yb - yf, 7 + s)
        S.chunk("roof_inside")                  # from below: straw on battens on rafters
        for i in range(10):
            for j in range(5):
                q = [P(i / 10, j / 5, -0.06), P((i + 1) / 10, j / 5, -0.06), P((i + 1) / 10, (j + 1) / 5, -0.06), P(i / 10, (j + 1) / 5, -0.06)]
                S.face("Under", q, hint=(-s, 0, -1), uvs=[((v[1]) / 1.6, abs(v[0]) * 1.2 / 1.6) for v in q])
        for i in range(9):
            t = (i + 0.5) / 9
            cane(S, P(t, 0.0, -0.13), P(t, 0.99, -0.13), 0.048, 6)
        for j in range(1, 8):
            cane(S, P(0.02, j / 8, -0.085), P(0.98, j / 8, -0.085), 0.020, 4, False)
    S.chunk("roof")
    # the ridge: bundles laid over it and tied down
    m = 26
    for i in range(m):
        y0, y1 = yf - 0.05 + (yb - yf + 0.1) * i / m, yf - 0.05 + (yb - yf + 0.1) * (i + 1) / m
        zz = RIDGE - sag((y0 + y1) / 2)
        for s in (-1, 1):
            d = R.uniform(0.50, 0.72)
            S.face("Thatch", [(0, y0, zz + 0.17), (0, y1, zz + 0.17), (s * d, y1, zz + 0.16 - d * slope * 0.97), (s * d, y0, zz + 0.16 - d * slope * 0.97)], hint=(s, 0, 1), uvs=[(y0 / 1.6, 1), (y1 / 1.6, 1), (y1 / 1.6, 0.55), (y0 / 1.6, 0.55)])
    for s in (-1, 1):
        cane(S, (s * 0.40, yf - 0.1, RIDGE + 0.17 - 0.40 * slope - 0.03), (s * 0.40, yb + 0.1, RIDGE + 0.17 - 0.40 * slope - 0.03), 0.032, 6)
    for i in range(6):
        y = yf + 0.4 + (yb - yf - 0.8) * i / 5
        cane(S, (-0.55, y, RIDGE - 0.55 * slope + 0.22), (0.34, y + 0.06, RIDGE + 0.42), 0.026, 5, False)
        cane(S, (0.55, y + 0.05, RIDGE - 0.55 * slope + 0.22), (-0.34, y, RIDGE + 0.42), 0.026, 5, False)
    # the beams
    S.chunk("roof_inside")
    cane(S, (0, yf + 0.1, RIDGE - 0.16), (0, yb - 0.1, RIDGE - 0.16), 0.085, 8)
    top = WALL + FLOOR + 0.05
    for y in (Y0 + 1.9, (Y0 + Y1) / 2 + 0.1, Y1 - 1.9):
        cane(S, (-HX - T * 0.6, y, top), (HX + T * 0.6, y, top), 0.085, 8)
        cane(S, (0, y, top), (0, y, RIDGE - 0.2), 0.065, 7)
        for s in (-1, 1):
            cane(S, (0, y, top + 0.35), (s * HX * 0.52, y, top + (RIDGE - top) * 0.44), 0.045, 6)
    for s in (-1, 1):
        cane(S, (s * (HX + 0.02), Y0, top - 0.04), (s * (HX + 0.02), Y1, top - 0.04), 0.075, 7)
    # the gables: canes, close together; under the front one a little roof of its own over the door
    S.chunk("roof")
    for y, side in ((Y0 - 0.02, -1), (Y1 + 0.02, 1)):
        k = 34
        for i in range(k):
            x = -HX + 2 * HX * (i + 0.5) / k
            z1 = RIDGE - slope * abs(x) - 0.10
            if z1 > top + 0.05:
                S.tube("Cane", (x, y, top - 0.12), (x, y, z1), 0.062, 5)
        S.face("Dark", [(-HX, y - 0.05 * side, top - 0.1), (HX, y - 0.05 * side, top - 0.1), (0, y - 0.05 * side, RIDGE - 0.12)], hint=(0, side, 0))
        S.face("Dark", [(-HX, y - 0.06 * side, top - 0.1), (HX, y - 0.06 * side, top - 0.1), (0, y - 0.06 * side, RIDGE - 0.12)], hint=(0, -side, 0))
    w = HX * 0.86
    courses(S, lambda t, q, lift: (-w * (1 + 0.10 * q) + 2 * w * (1 + 0.10 * q) * t, Y0 - 0.10 - 1.35 * q - lift * 0.6, 3.72 - 1.02 * q + lift * 0.8), 5, (0, -1, 1), 2 * w, 3)
    for i in range(9):
        x = -w + 2 * w * i / 8
        cane(S, (x, Y0 - 0.1, 3.62), (x * 1.08, Y0 - 1.40, 2.66), 0.036, 5, False)
    cane(S, (-w * 1.1, Y0 - 1.18, 2.78), (w * 1.1, Y0 - 1.18, 2.78), 0.055, 7)
    for x in (-w * 0.98, -1.30, 1.30, w * 0.98):       # its posts
        S.tube("OldWood", (x, Y0 - 1.18, 0.0), (x, Y0 - 1.18, 2.78), 0.075, 8)
        S.collide((x, Y0 - 1.18, 1.4), (0.16, 0.16, 2.8))
    # the roof is solid, so that nobody's eye goes through it
    a = math.atan(slope)
    for s in (-1, 1):
        c = Vector((s * ex / 2, (yf + yb) / 2, RIDGE - slope * ex / 2 + 0.02))
        S.collide(tuple(c), (yb - yf, math.hypot(ex, slope * ex), 0.12), math.pi / 2 * -s, -a)


def stool_house(S):
    S.chunk("house")
    # the ground it stands on
    S.box("EarthFloor", (0, (Y0 + Y1) / 2, FLOOR / 2 - 0.15), (2 * HX + T, Y1 - Y0 + T, FLOOR + 0.3), collide=True)
    S.floor(0, (Y0 + Y1) / 2, 2 * HX + T, Y1 - Y0 + T, FLOOR)
    S.box("EarthFloor", (0, Y0 - 0.62, FLOOR / 2 - 0.19), (2 * HX + 0.2, 1.2, FLOOR + 0.18), collide=True)
    S.floor(0, Y0 - 0.62, 2 * HX + 0.2, 1.2, FLOOR - 0.10)
    x0, x1, z0, z1 = -HX - T / 2, HX + T / 2, FLOOR, FLOOR + WALL
    mid = (x1 - x0) / 2
    clay_wall(S, (x0, Y0), (x1, Y0), z0, z1, -1, [(mid - DOOR / 2, mid + DOOR / 2, 2.12)])
    clay_wall(S, (x1, Y0), (x1, Y1), z0, z1, -1)
    clay_wall(S, (x1, Y1), (x0, Y1), z0, z1, -1)
    clay_wall(S, (x0, Y1), (x0, Y0), z0, z1, -1)
    # carved panels: outside either side of the door and along the sides, inside in two groups as in the picture
    o = T / 2 + 0.035
    for x, k in ((-3.35, 0), (-2.35, 4), (2.35, 7), (3.35, 1)):
        relief(S, (x, Y0 - o, z0 + 0.62), (1, 0, 0), (0, 0, 1), (0, -1, 0), 0.86, k)
    for i, y in enumerate((3.6, 4.8, 6.0, 7.2, 8.4)):
        for s in (-1, 1):
            relief(S, (s * (HX + T / 2 + o), y, z0 + 1.30), (0, s, 0), (0, 0, 1), (s, 0, 0), 0.95, (i * 3 + (s > 0)) % 8)
    S.chunk("room_inside")
    for i, (x, z, sz, k) in enumerate(((-3.1, 1.85, 0.74, 3), (-2.22, 1.85, 0.74, 6), (-3.1, 1.02, 0.74, 7), (-2.22, 1.02, 0.74, 0), (2.22, 1.85, 0.74, 5), (3.1, 1.85, 0.74, 2), (2.22, 1.02, 0.74, 1), (3.1, 1.02, 0.74, 4))):
        relief(S, (x, Y0 + o, z0 + z), (-1, 0, 0), (0, 0, 1), (0, 1, 0), sz, k)
    for i, x in enumerate((-2.7, -1.75, 1.75, 2.7)):
        relief(S, (x, Y1 - o, z0 + 1.55), (1, 0, 0), (0, 0, 1), (0, -1, 0), 0.88, (2, 1, 3, 5)[i])
    relief(S, (0, Y1 - o, z0 + 1.62), (1, 0, 0), (0, 0, 1), (0, -1, 0), 1.45, 4)
    for s in (-1, 1):
        for i, y in enumerate((4.0, 4.95, 7.35, 8.3)):
            relief(S, (s * (HX + T / 2 - o), y, z0 + 1.45), (0, -s, 0), (0, 0, 1), (-s, 0, 0), 0.86, (i * 2 + (3 if s > 0 else 0)) % 8)
    # the door: two leaves of planks, standing open
    S.chunk("house")
    for s in (-1, 1):
        S.box("OldWood", (s * (DOOR / 2 + 0.03), Y0 - 0.02, z0 + 1.08), (0.10, T + 0.10, 2.20), collide=False)
        h = Vector((s * (DOOR / 2 - 0.02), Y0 + T / 2 + 0.02, 0))
        a = math.radians(72)
        d = Vector((s * math.cos(a) * 0.98, math.sin(a), 0)).normalized()
        n = Vector((-d.y, d.x, 0))
        for i in range(3):
            c = h + d * (0.11 + 0.22 * i)
            S.box("OldWood", (c.x, c.y, z0 + 1.03 + 0.01 * i), (0.212, 0.045, 2.02), math.atan2(d.y, d.x), collide=False)
        for z in (0.45, 1.65):
            c = h + d * 0.33 + n * 0.035
            S.box("OldWood", (c.x, c.y, z0 + z), (0.60, 0.04, 0.09), math.atan2(d.y, d.x), collide=False)
        c = h + d * 0.33
        S.collide((c.x, c.y, z0 + 1.03), (0.66, 0.06, 2.06), math.atan2(d.y, d.x))
    S.box("OldWood", (0, Y0 - 0.02, z0 + 2.19), (DOOR + 0.32, T + 0.12, 0.12), collide=False)
    # canes in front of the upper half of the front, as in the picture
    for i in range(46):
        x = -HX + 0.05 + (2 * HX - 0.1) * i / 45
        if abs(x) > DOOR / 2 + 0.16:
            S.tube("Cane", (x, Y0 - T / 2 - 0.075, z0 + 1.22), (x + R.uniform(-0.03, 0.03), Y0 - T / 2 - 0.075, z1 - 0.05), 0.045, 5)
    for s in (-1, 1):
        for z in (1.34, 2.35):
            cane(S, (s * (DOOR / 2 + 0.12), Y0 - T / 2 - 0.13, z0 + z), (s * HX, Y0 - T / 2 - 0.13, z0 + z), 0.030, 5, False)
    roof(S)


def figure(S, x, y, h, yaw=0.0):
    """A carved post with a face, at the door."""
    prof = [(0.13, 0), (0.15, 0.05), (0.12, 0.10), (0.115, 0.30), (0.15, 0.38), (0.115, 0.46), (0.12, 0.58), (0.085, 0.64), (0.115, 0.70), (0.13, 0.80), (0.125, 0.92), (0.07, 0.99), (0.0, 1.0)]
    S.lathe("OldWood", [(r * h, z * h) for r, z in prof], (x, y, 0), segs=10)
    f = Vector((math.sin(yaw), -math.cos(yaw), 0))
    u = Vector((math.cos(yaw), math.sin(yaw), 0))
    c = Vector((x, y, 0.82 * h)) + f * 0.115 * h
    S.box("OldWood", tuple(c), (0.028 * h, 0.05 * h, 0.13 * h), yaw, collide=False)
    for s in (-1, 1):
        e = Vector((x, y, 0.85 * h)) + f * 0.112 * h + u * s * 0.052 * h
        S.box("Dark", tuple(e), (0.045 * h, 0.03 * h, 0.016 * h), yaw, collide=False)
    S.box("Dark", tuple(Vector((x, y, 0.745 * h)) + f * 0.108 * h), (0.055 * h, 0.03 * h, 0.018 * h), yaw, collide=False)
    S.collide((x, y, h / 2), (0.26 * h, 0.26 * h, h))


def gourd(S, x, y, z, s):
    S.lathe("dye_gourd", [(0, 0), (0.10, 0.02), (0.145, 0.10), (0.13, 0.19), (0.06, 0.26), (0.065, 0.33), (0.045, 0.41), (0.02, 0.48), (0, 0.49)] if s > 0 else [], (x, y, z), segs=11) if s == 1 else \
        S.lathe("dye_gourd", [(r * s, q * s) for r, q in ((0, 0), (0.10, 0.02), (0.145, 0.10), (0.13, 0.19), (0.06, 0.26), (0.065, 0.33), (0.045, 0.41), (0.02, 0.48), (0, 0.49))], (x, y, z), segs=11)


def bowl(S, x, y, z, s):
    S.lathe("Clay", [(0.0, 0.0), (0.10 * s, 0.0), (0.21 * s, 0.10 * s), (0.22 * s, 0.17 * s), (0.20 * s, 0.17 * s), (0.10 * s, 0.05 * s), (0, 0.04 * s)], (x, y, z), segs=12)


def things(S):
    S.chunk("things")
    for x, h in ((-1.02, 0.92), (1.02, 0.98), (1.42, 0.66)):
        figure(S, x, Y0 - 1.55 + 0.1 * (h < 0.7), h, 0.1 * x)
    for x, y, s in ((-1.75, 0.95, 1.15), (-2.35, 1.10, 0.85), (2.1, 0.95, 1.25), (2.75, 1.2, 0.9), (-3.6, 1.2, 1.35), (6.8, -1.6, 1.3), (-7.2, -2.2, 1.2)):
        J.jar(S, x, y, 0.0, s)
    J.jar(S, 7.5, -1.0, 0.0, 1.1, down=True)
    bowl(S, -1.45, 0.55, 0.0, 1.0)
    # two fires on the ground before it, in bowls on three stones
    for s in (-1, 1):
        x, y = s * 5.2, -0.6
        for i in range(3):
            a = 2.1 * i + 0.4
            clod(S, (x + 0.26 * math.cos(a), y + 0.26 * math.sin(a), 0.09), 0.26)
        S.lathe("Clay", [(0.0, 0.16), (0.22, 0.17), (0.40, 0.33), (0.42, 0.42), (0.38, 0.42), (0.22, 0.27), (0.0, 0.25)], (x, y, 0), segs=14)
        S.lathe("Coals", [(0.30, 0.33), (0.18, 0.37), (0.0, 0.39)], (x, y, 0), segs=9)
        S.collide((x, y, 0.22), (0.7, 0.7, 0.44))
        S.light((x, y, 1.1), 13.0)
    S.chunk("room_inside")
    z = FLOOR
    for x, y, s in ((-3.75, 9.3, 1.5), (-3.2, 9.45, 1.0), (3.75, 9.35, 1.4), (3.72, 8.5, 1.05), (-3.8, 3.0, 1.1), (3.75, 3.1, 1.25), (0.9, 9.5, 1.2)):
        J.jar(S, x, y, z, s)
    gourd(S, -2.7, 9.4, z, 1.1)
    gourd(S, -3.75, 8.7, z, 0.9)
    gourd(S, 3.1, 9.5, z, 0.8)
    gourd(S, 0.42, 6.9, z, 0.75)
    bowl(S, 0.0, 6.6, z, 0.85)
    bowl(S, -0.38, 5.9, z, 0.7)
    for x, y, r in ((3.7, 4.2, 0.34), (3.65, 4.95, 0.28), (-3.7, 4.3, 0.30)):
        Z.basket(S, x, y, z, r)
    for i in range(3):                       # a stack of trays against the wall, a basket on a peg
        S.lathe("dye_wicker", [(0.0, 0.0), (0.42 - 0.05 * i, 0.02), (0.46 - 0.05 * i, 0.07), (0.44 - 0.05 * i, 0.07), (0.38 - 0.05 * i, 0.035), (0, 0.03)], (2.5, 9.35, z + 0.05 * i), segs=14)
    S.lathe("dye_wicker", [(0.0, 0.0), (0.16, 0.06), (0.22, 0.22), (0.20, 0.36), (0.18, 0.36), (0.0, 0.10)], (-HX + 0.25, 6.2, z + 1.25), segs=12)
    # light in the evening: a lamp in the hall
    S.light((0, 6.2, 2.2), 9.0)
    S.lathe("Clay", [(0.0, 0.0), (0.09, 0.01), (0.12, 0.05), (0.07, 0.06), (0.0, 0.05)], (0.0, 9.0, z), segs=10)


# ------------------------------------------------------------------ the stools

def plate(S, m, shape, y0, y1, hint_y=True):
    """A flat piece cut out along `shape` [(x, z)], standing between y0 and y1."""
    c = Vector((sum(p[0] for p in shape) / len(shape), 0, sum(p[1] for p in shape) / len(shape)))
    from mathutils.geometry import tessellate_polygon
    tri = tessellate_polygon([[Vector((p[0], p[1], 0)) for p in shape]])
    for t in tri:
        for y, n in ((y0, -1), (y1, 1)):
            S.face(m, [(shape[i][0], y, shape[i][1]) for i in t], hint=(0, n, 0))
    area = sum(shape[i][0] * shape[(i + 1) % len(shape)][1] - shape[(i + 1) % len(shape)][0] * shape[i][1] for i in range(len(shape)))
    for i in range(len(shape)):
        a, b = shape[i], shape[(i + 1) % len(shape)]
        n = Vector((b[1] - a[1], 0, a[0] - b[0])) * (1 if area > 0 else -1)
        S.face(m, [(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1])], hint=tuple(n))


def ring_plate(S, m, c, r0, r1, y0, y1, a0=0.0, a1=2 * math.pi, n=18, teeth=0.0):
    """A flat ring (or part of one) standing upright, its outer edge notched."""
    P = lambda r, a, y: (c[0] + r * math.cos(a), y, c[1] + r * math.sin(a))
    for i in range(n):
        a, b = a0 + (a1 - a0) * i / n, a0 + (a1 - a0) * (i + 1) / n
        ra = r1 + (teeth if i % 2 else 0.0)
        rb = r1 + (teeth if i % 2 else 0.0)
        for y, s in ((y0, -1), (y1, 1)):
            S.face(m, [P(r0, a, y), P(ra, a, y), P(rb, b, y), P(r0, b, y)], hint=(0, s, 0))
        q = (math.cos((a + b) / 2), 0, math.sin((a + b) / 2))
        S.face(m, [P(ra, a, y0), P(rb, b, y0), P(rb, b, y1), P(ra, a, y1)], hint=q)
        S.face(m, [P(r0, a, y0), P(r0, b, y0), P(r0, b, y1), P(r0, a, y1)], hint=(-q[0], 0, -q[2]))
        if teeth:
            for t in (a, b):
                S.face(m, [P(r1, t, y0), P(r1 + teeth, t, y0), P(r1 + teeth, t, y1), P(r1, t, y1)])


def stool(S, name, kind):
    """0.66 m wide, 0.46 m high: a flat foot, a carved middle, a seat like a new moon on its back."""
    S.chunk(name)
    m = "OldWood"
    W2, D2, H = 0.33, 0.155, 0.46
    # the foot
    n = 10
    for i in range(n):
        x0, x1 = -W2 * 0.86 + 2 * W2 * 0.86 * i / n, -W2 * 0.86 + 2 * W2 * 0.86 * (i + 1) / n
        f = lambda x: 0.045 + 0.018 * (abs(x) / W2) ** 2
        S.face(m, [(x0, -D2, f(x0)), (x1, -D2, f(x1)), (x1, D2, f(x1)), (x0, D2, f(x0))], hint=(0, 0, 1))
        S.face(m, [(x0, -D2, 0.0), (x1, -D2, 0.0), (x1, D2, 0.0), (x0, D2, 0.0)], hint=(0, 0, -1))
        for s in (-1, 1):
            S.face(m, [(x0, s * D2, 0), (x1, s * D2, 0), (x1, s * D2, f(x1)), (x0, s * D2, f(x0))], hint=(0, s, 0))
    for s in (-1, 1):
        x = s * W2 * 0.86
        S.face(m, [(x, -D2, 0), (x, D2, 0), (x, D2, 0.061), (x, -D2, 0.061)], hint=(s, 0, 0))
    # the seat
    n, k = 16, 4
    zt = lambda x, y: H - 0.075 + 0.115 * (abs(x) / W2) ** 2.1 - 0.010 * math.cos(y / D2 * 1.4)
    wide = lambda x: D2 * (1.06 - 0.10 * (abs(x) / W2) ** 3)
    for i in range(n):
        x0, x1 = -W2 + 2 * W2 * i / n, -W2 + 2 * W2 * (i + 1) / n
        for j in range(k):
            v0, v1 = -1 + 2 * j / k, -1 + 2 * (j + 1) / k
            for s, off in ((1, 0.0), (-1, -0.040)):
                S.face(m, [(x, wide(x) * v, zt(x, wide(x) * v) + off) for x, v in ((x0, v0), (x1, v0), (x1, v1), (x0, v1))], hint=(0, 0, s), smooth=True)
        for s in (-1, 1):
            S.face(m, [(x0, s * wide(x0), zt(x0, D2) - 0.040), (x1, s * wide(x1), zt(x1, D2) - 0.040), (x1, s * wide(x1), zt(x1, D2)), (x0, s * wide(x0), zt(x0, D2))], hint=(0, s, 0))
    for s in (-1, 1):
        x = s * W2
        S.face(m, [(x, -wide(x), zt(x, D2) - 0.04), (x, wide(x), zt(x, D2) - 0.04), (x, wide(x), zt(x, D2)), (x, -wide(x), zt(x, D2))], hint=(s, 0, 0))
    lo, hi = 0.045, H - 0.110
    c = (lo + hi) / 2
    if kind == 0:           # two half moons with notched backs, a ring with a knot in it between them
        for s in (-1, 1):
            a = 0.0 if s > 0 else math.pi
            for y in (-0.105, 0.065):
                ring_plate(S, m, (s * 0.055, c), 0.130, 0.170, y, y + 0.045, a - 1.32, a + 1.32, 16, 0.013)
        for y in (-0.05, 0.02):
            ring_plate(S, m, (0, c), 0.062, 0.092, y, y + 0.03, 0, 2 * math.pi, 16)
        for t in (0.785, 2.356):
            d = Vector((math.cos(t), 0, math.sin(t)))
            S.tube(m, tuple(Vector((0, 0, c)) - d * 0.15), tuple(Vector((0, 0, c)) + d * 0.15), 0.017, 6)
        for s in (-1, 1):
            S.box(m, (0, 0, (lo + 0.02) if s < 0 else hi), (0.10, 0.13, 0.06), collide=False)
    elif kind == 1:         # four carved posts and one in the middle, pierced
        for x in (-0.205, 0.205):
            for y in (-0.095, 0.095):
                S.lathe(m, [(0.030, lo), (0.034, lo + 0.05), (0.022, lo + 0.08), (0.034, c - 0.03), (0.024, c), (0.034, c + 0.03), (0.022, hi - 0.08), (0.034, hi - 0.03), (0.030, hi + 0.06)], (x, y, 0), segs=8)
        for y in (-0.055, 0.02):
            plate(S, m, [(-0.09, lo), (0.09, lo), (0.055, c - 0.05), (0.095, c), (0.055, c + 0.05), (0.09, hi), (-0.09, hi), (-0.055, c + 0.05), (-0.095, c), (-0.055, c - 0.05)], y, y + 0.035)
    else:                   # crossed ribbons, and a post under each end
        for y in (-0.11, 0.07):
            for s in (-1, 1):
                pts = []
                for i in range(13):
                    t = i / 12
                    pts.append((s * (-0.20 + 0.40 * t) + 0.0, lo + (hi - lo + 0.03) * (0.5 - 0.5 * math.cos(math.pi * t))))
                for p, q in zip(pts[:-1], pts[1:]):
                    d = Vector((q[0] - p[0], 0, q[1] - p[1])).normalized()
                    w = Vector((-d.z, 0, d.x)) * 0.024
                    A = [Vector((p[0], 0, p[1])) - w, Vector((q[0], 0, q[1])) - w, Vector((q[0], 0, q[1])) + w, Vector((p[0], 0, p[1])) + w]
                    for yy, f in ((y, -1), (y + 0.04, 1)):
                        S.face(m, [(v.x, yy, v.z) for v in A], hint=(0, f, 0))
                    for u, v, f in ((A[0], A[1], -w), (A[3], A[2], w)):
                        S.face(m, [(u.x, y, u.z), (v.x, y, v.z), (v.x, y + 0.04, v.z), (u.x, y + 0.04, u.z)], hint=tuple(f))
        for s in (-1, 1):
            ring_plate(S, m, (s * 0.115, c), 0.028, 0.062, -0.10, 0.10, 0, 2 * math.pi, 12)
            S.box(m, (s * 0.235, 0, c + 0.02), (0.030, 0.22, hi - lo + 0.05), collide=False)


def paint(obs):
    """Shade in every corner, on what is round as if it were round."""
    for o in obs:
        K.weld_smooth(o)
        o.data.update()
    Z.paint(obs, 0.60, (1.0, 0.98, 0.95), True)


def main():
    if "--stools" in sys.argv:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        materials()
        S = Z.Bazaar("stools")
        for i in range(3):
            stool(S, "Stool" + "ABC"[i], i)
        K.export(S, os.path.join(GAME, "assets", "sites", "stools.glb"), "/tmp/stools.json", {}, weld=True, after=lambda o: J.shade(o, 0.45, (1, 1, 1)))
        return
    bpy.ops.wm.read_factory_settings(use_empty=True)
    Z.DYE["gourd"] = (0.42, 0.24, 0.09)
    materials()
    S = Z.Bazaar("old_town")
    stool_house(S)
    things(S)
    houses(S)
    for ch in S.chunks.values():           # smooth pots: no grain of stone on them
        if "Clay" in ch.parts:
            ch.parts["Pot"] = ch.parts.pop("Clay")
    for n, p in {"door": (0, Y0 - 1.9, 0.0), "in": (0, Y0 + 1.0, FLOOR), "ring": (0, (Y0 + Y1) / 2, FLOOR), "back": (0, Y1 - 0.8, FLOOR), "ground": (0, -8.0, 0.0), "tree": (*TREE, 0.0)}.items():
        S.spot(n, p)
    K.export(S, os.path.join(GAME, "assets", "sites", "old_town.glb"), os.path.join(GAME, "data", "sites", "old_town.json"),
             {"size": [60.0, 60.0], "dress": "sandstone", "flames": [[s * 5.2, 0.40, 0.6, 0.55] for s in (-1, 1)], "ferns": FERNS, "vines": VINES}, weld=True, after=paint)


if __name__ == "__main__":
    main()
