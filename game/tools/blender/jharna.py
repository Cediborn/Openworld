"""Jharna, the town round the great stepped well that went dry in one night (act 3), from the user's own two pictures
(production/qa/reference/act3/jharna_above.jpg, jharna_below.jpg). The well is a square pit, 22 m deep: ledge under
ledge on three sides, joined by pairs of small flights that meet at the top, and on the fourth side five storeys of
pillared galleries. Round it a paved rim with two arcades, and twenty flat-roofed houses of red stone and mud, some
of them fallen in, with the sand blown up against them.

    python jharna.py            (bpy)  -> assets/sites/jharna.glb, data/sites/jharna.json
    python jharna.py --look     also /tmp/jharna_*.png

The ground has a hole for it (data/desert.json "well"). In Blender: the well's middle at 0, the ground at 0, the
galleries towards +X, the road comes in from -X. Its materials are only names here: scripts/sandstone.gd puts them on.
Author: Claude (NAMAROTH).
"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import site_kit as K  # noqa: E402
from howdah import blind_arch, moulding  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
HALF, STEP, TH, TIERS = 19.0, 1.25, 2.2, 10       # the opening's half, a ledge's width, a tier's height
FX = 10.0                                          # the galleries' front
BX = 17.4                                          # and their back wall
DEEP = TH * TIERS
RUN, FW, LAND = 2.30, 0.78, 0.80                   # a small flight: how long, how wide, and the stone where two meet
PITCH = 2 * RUN + LAND + 0.55
UPS = 6.2                                          # where the galleries' stairs begin, either side of the middle
EDGE = 24.0                                        # the paved rim's outer half
R = random.Random(11)

h = lambda j: HALF - STEP * j                      # half the pit below tier j


def materials():
    for name, col, scale in (("Ashlar", (0.60, 0.38, 0.29), 3.0), ("Stone", (0.58, 0.38, 0.29), 3.0), ("Trim", (0.66, 0.44, 0.34), 3.0), ("Mud", (0.66, 0.46, 0.32), 4.0), ("Paving", (0.60, 0.40, 0.30), 3.0),
                             ("Sand", (0.74, 0.55, 0.38), 3.0), ("Wood", (0.26, 0.18, 0.13), 1.2), ("Dark", (0.06, 0.045, 0.04), 2.0), ("Breach", (0.55, 0.25, 0.95), 1.0),
                             ("Clay", (0.52, 0.27, 0.17), 1.0), ("Cloth", (0.52, 0.34, 0.16), 1.0)):
        K.mat(name, None, col, 0.9, scale=scale, emit=col if name == "Breach" else None)


# ------------------------------------------------------------------ the well

def flight(S, p, along, inward, z0, z1, mat="Ashlar"):
    """A small flight against the wall: its foot at p (on the wall's line, 2D), going along, standing on the ledge."""
    n = 10
    rise, run = (z1 - z0) / n, RUN / n
    A = lambda t, w, z: (p[0] + along[0] * t + inward[0] * w, p[1] + along[1] * t + inward[1] * w, z)
    side = [A(0, FW, z0)]
    for i in range(n):
        t0, t1, z = run * i, run * (i + 1), z0 + rise * (i + 1)
        S.face(mat, [A(t0, 0, z - rise), A(t0, FW, z - rise), A(t0, FW, z), A(t0, 0, z)], hint=(-along[0], -along[1], 0))
        S.face("Trim", [A(t0, 0, z), A(t0, FW, z), A(t1, FW, z), A(t1, 0, z)], hint=(0, 0, 1))
        side += [A(t0, FW, z), A(t1, FW, z)]
    side.append(A(RUN, FW, z0))
    S.face(mat, side, hint=(inward[0], inward[1], 0))
    p_ = math.atan2(z1 - z0, RUN)
    L, th = math.hypot(RUN, z1 - z0), 0.4
    m = Vector(A(RUN / 2, FW / 2, (z0 + z1) / 2)) + Vector((along[0] * math.sin(p_), along[1] * math.sin(p_), -math.cos(p_))) * th / 2
    S.collide(m, (FW, L, th), math.atan2(along[1], along[0]) - math.pi / 2, p_)


def pair(S, c, along, inward, z0, z1):
    """Two flights that meet: c is the middle, on the wall's line."""
    for s in (-1, 1):
        d = (along[0] * s, along[1] * s)
        foot = (c[0] + d[0] * (RUN + LAND / 2), c[1] + d[1] * (RUN + LAND / 2))
        flight(S, foot, (-d[0], -d[1]), inward, z0, z1)
    m = (c[0] + inward[0] * FW / 2, c[1] + inward[1] * FW / 2)
    yaw = math.atan2(along[1], along[0])
    S.box("Ashlar", (m[0], m[1], (z0 + z1) / 2), (LAND, FW, z1 - z0), yaw)
    # a niche for a lamp under it
    q = (c[0] + inward[0] * (FW + 0.004), c[1] + inward[1] * (FW + 0.004))
    S.face("Dark", [(q[0] - along[0] * w, q[1] - along[1] * w, z0 + z) for w, z in ((-0.17, 0.55), (0.17, 0.55), (0.17, 0.95), (0.0, 1.16), (-0.17, 0.95))], hint=(inward[0], inward[1], 0))


def ledges(S):
    sides = (("well_w", (-1, 0), (0, 1)), ("well_n", (0, 1), (1, 0)), ("well_s", (0, -1), (1, 0)))
    for name, out, along in sides:
        S.chunk(name)
        inward = (-out[0], -out[1])
        for j in range(1, TIERS + 1):
            top, low = -TH * j, -TH * (j + 1) - 0.1 if j < TIERS else -DEEP - 1.2
            a, b = h(j), h(j - 1) + 0.45                    # this ledge, from its edge back under the one above
            if out[0]:
                c, s = (out[0] * (a + b) / 2, 0.0), (b - a, 2 * h(j - 1))
            else:
                x0, x1 = -h(j), FX
                c, s = ((x0 + x1) / 2, out[1] * (a + b) / 2), (x1 - x0, b - a)
            if j < TIERS:
                S.box("Ashlar", (*c, (top + low) / 2), (*s, top - low), faces=["+z", {(-1, 0): "+x", (0, 1): "-y", (0, -1): "+y"}[out]])
                e = (out[0] * (a - 0.03), out[1] * (a - 0.03))
                if out[0]:
                    S.box("Trim", (e[0], 0, top - 0.07), (0.10, 2 * h(j), 0.14), collide=False)
                else:
                    S.box("Trim", (c[0], e[1], top - 0.07), (s[0], 0.10, 0.14), collide=False)
            # its flights: up to the ledge above
            w = h(j - 1)
            if out[0]:
                free, mid = w - 1.55 - PITCH / 2, 0.0
                n = int(free // PITCH) if j % 2 else int((free - PITCH / 2) // PITCH + 1) - 0.5
                k = -n
                while k <= n + 1e-6:
                    pair(S, (-w, k * PITCH), along, inward, -TH * j, -TH * (j - 1))
                    k += 1
            else:
                x = FX - 0.9 - (PITCH - 0.55) / 2 - (0 if j % 2 else PITCH / 2)
                while x - (PITCH - 0.55) / 2 > -w + 1.55:
                    pair(S, (x, out[1] * w), along, inward, -TH * j, -TH * (j - 1))
                    x -= PITCH
    # the bottom, where the water stood
    S.chunk("well_bottom")
    b = h(TIERS)
    S.box("Paving", ((-b + FX) / 2 - 0.6, 0, -DEEP - 0.6), (FX + b + STEP + 1.0, 2 * b + 2 * STEP + 1.0, 1.2), faces=["+z"])
    S.floor((-b + FX) / 2, 0, FX + b, 2 * b, -DEEP)


def cracks(S, rnd):
    """The Breach has been here: violet light in the lowest stones."""
    S.chunk("cracks")

    def crack(x, y, a, L, w, z, deep=0):
        n = max(3, int(L / 0.55))
        pts = [(x, y)]
        for i in range(n):
            a += rnd.uniform(-0.7, 0.7)
            x, y = x + math.cos(a) * L / n, y + math.sin(a) * L / n
            pts.append((x, y))
            if deep < 2 and rnd.random() < 0.30:
                crack(x, y, a + rnd.choice((-1, 1)) * rnd.uniform(0.6, 1.2), L * 0.42, w * 0.6, z, deep + 1)
        for i in range(n):
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            d = math.hypot(x1 - x0, y1 - y0)
            nx, ny = -(y1 - y0) / d, (x1 - x0) / d
            w0, w1 = w * (1 - i / n) * (0.6 + 0.8 * ((i * 7) % 5) / 5 + 0.1), w * (1 - (i + 1) / n) * (0.6 + 0.8 * ((i * 7 + 7) % 5) / 5 + 0.1)
            S.face("Breach", [(x0 - nx * w0, y0 - ny * w0, z), (x0 + nx * w0, y0 + ny * w0, z), (x1 + nx * w1, y1 + ny * w1, z), (x1 - nx * w1, y1 - ny * w1, z)], hint=(0, 0, 1))
    z = -DEEP + 0.012
    for x, y, a, L, w in ((1.5, 0.4, 2.4, 6.5, 0.085), (1.5, 0.4, 0.2, 5.5, 0.075), (1.5, 0.4, -1.5, 5.0, 0.07), (-1.5, 3.2, 1.2, 3.0, 0.05), (5.5, -2.0, -0.6, 3.6, 0.05), (-3.0, -2.5, 3.6, 2.8, 0.045)):
        crack(x, y, a, L, w, z)
    for (x, y, a, L), j in (((-h(9) - 0.2, 1.8, 1.45, 3.0), 9), ((-2.0, -h(9) - 0.35, 0.05, 3.6), 9), ((3.6, h(9) + 0.4, 3.0, 3.2), 9), ((-h(8) - 0.2, -3.0, -1.6, 2.4), 8)):
        crack(x, y, a, L, 0.035, -TH * j + 0.012, 1)


# ------------------------------------------------------------------ the galleries

def pillar(S, x, y, z0, z1, r=0.23, yaw=0.0, arms=True):
    """Square at its foot, eight-sided above, ringed, with a square head and four stone arms under the beam."""
    H = z1 - z0
    S.box("Trim", (x, y, z0 + 0.20), (r * 2.7, r * 2.7, 0.40), yaw, collide=False, faces=["+z", "-x", "+x", "-y", "+y"])
    S.box("Ashlar", (x, y, z0 + 0.40 + H * 0.13), (r * 2.1, r * 2.1, H * 0.26), yaw, collide=False, faces=["-x", "+x", "-y", "+y"])
    a = z0 + 0.40 + H * 0.26
    b = z1 - 0.62
    S.lathe("Ashlar", [(r * 1.22, 0), (r * 1.30, 0.05), (r * 1.02, 0.12), (r * 0.94, (b - a) * 0.52), (r * 1.16, (b - a) * 0.54), (r * 1.16, (b - a) * 0.58), (r * 0.92, (b - a) * 0.60), (r * 0.88, b - a - 0.10), (r * 1.25, b - a)], (x, y, a), segs=8, smooth=False, phase=math.pi / 8 + yaw)
    S.box("Trim", (x, y, b + 0.10), (r * 2.6, r * 2.6, 0.20), yaw, collide=False)
    if arms:
        for q in (0, math.pi / 2):
            S.box("Trim", (x, y, b + 0.31), (r * 5.4, r * 1.5, 0.22), yaw + q, collide=False)
            S.box("Trim", (x, y, b + 0.52), (r * 7.4, r * 1.7, 0.20), yaw + q, collide=False)
    S.collide((x, y, (z0 + z1) / 2), (r * 2.5, r * 2.5, H), yaw)


def balustrade(S, a, b, z, hh=0.86, t=0.26):
    """A solid stone parapet, moulded along its top and foot, a carved panel between every pair of little posts."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dy)
    if L < 0.5:
        return
    yaw = math.atan2(dy, dx)
    S.seg("Ashlar", a, b, z, z + hh, t)
    S.seg("Trim", a, b, z + hh, z + hh + 0.12, t + 0.14, collide=False)
    S.seg("Trim", a, b, z + 0.02, z + 0.12, t + 0.10, collide=False)
    n = max(1, round(L / 0.95))
    nx, ny = -dy / L, dx / L
    for i in range(n):
        u = (i + 0.5) / n
        c = (a[0] + dx * u, a[1] + dy * u)
        for s in (-1, 1):
            S.box("Trim", (c[0] + nx * s * (t / 2 + 0.01), c[1] + ny * s * (t / 2 + 0.01), z + 0.49), (L / n - 0.26, 0.05, 0.42), yaw, collide=False)


def galleries(S):
    """Five storeys, each as wide as the pit is there. Their floors lie level with every second ledge."""
    lift = [0.0] * 6
    for k in range(5, 0, -1):
        z0, z1 = -2 * TH * k, -2 * TH * (k - 1)
        low = z0 + (0.60 if k == 5 else 0.0)                    # (three broad steps up from the well's bottom)
        W = h(2 * k - 1)
        S.chunk("gallery_%d" % k)
        ceil = z1 - 0.55
        # floor, with the hole for the stair that comes up through it (k = 5 has none)
        s = 1 if k % 2 else -1                                  # which way the stair from this floor up runs
        sy0, L = -s * UPS, 2 * TH / math.tan(math.radians(40))
        holes = []
        if k < 5:
            t = -s                                              # the one from below runs the other way
            y1 = -t * UPS + t * L
            y0 = y1 - t * 3.6
            holes = [(BX - 1.95, min(y0, y1), BX - 0.05, max(y0, y1))]
            S.slab("Paving", FX - 0.35, -W, BX, W, low, 0.55, holes)
            S.box("Trim", (FX - 0.40, 0, low - 0.20), (0.20, 2 * W, 0.24), collide=False)
            (hx0, hy0, hx1, hy1), = holes
            S.seg("Ashlar", (hx0 - 0.1, hy0), (hx0 - 0.1, hy1), low, low + 0.75, 0.2)
            e = hy0 if t > 0 else hy1
            S.seg("Ashlar", (hx0, e - t * 0.1), (hx1, e - t * 0.1), low, low + 0.75, 0.2)
        else:
            S.box("Paving", ((FX + BX) / 2, 0, low - 0.9), (BX - FX, 2 * W, 1.8))
            S.floor((FX + BX) / 2, 0, BX - FX, 2 * W, low)
            for i in range(3):
                S.box("Trim", (FX - 0.3 * (2 - i) - 0.15, 0, -DEEP + 0.1 * (i + 1) - 0.1), (0.3, 2 * W, 0.2 * (i + 1)), collide=False)
            p_ = math.atan2(0.6, 0.9)
            S.collide((FX - 0.45 + 0.15 * math.sin(p_), 0, -DEEP + 0.3 - 0.15 * math.cos(p_)), (2 * W, math.hypot(0.9, 0.6), 0.3), -math.pi / 2, p_)
        # walls: behind, at both ends, and the blind ones on either side of the opening, down to the pit's slope
        S.seg("Ashlar", (BX + 0.3, -W - 0.6), (BX + 0.3, W + 0.6), z0 - 0.1, z1, 0.6)
        for q in (-1, 1):
            S.seg("Ashlar", (FX, q * (W + 0.3)), (BX, q * (W + 0.3)), z0 - 0.1, z1, 0.6)
            S.box("Ashlar", (FX + 0.3, q * (W + HALF + 1.2) / 2, (z0 + z1) / 2), (0.6, HALF + 1.2 - W, z1 - z0), faces=["-x"])
        # pillars in two rows, beams over them
        m = max(2, 2 * round(W / 3.0) // 2 * 2 // 2)
        ys = [-W + 0.9 + (2 * W - 1.8) * i / (2 * m - 1) for i in range(2 * m)]
        for x, front in ((FX + 0.30, True), (FX + 3.55, False)):
            for y in ys:
                pillar(S, x, y, low, ceil, 0.24 if front else 0.22)
            S.box("Trim", (x, 0, ceil + 0.16), (0.42, 2 * W, 0.36), collide=False)
        for y in ys:
            S.box("Ashlar", ((FX + BX) / 2, y, ceil + 0.20), (BX - FX, 0.30, 0.28), collide=False, faces=["-z", "-y", "+y"])
        if k < 5:
            for i in range(1, 2 * m - 2):
                balustrade(S, (FX - 0.10, ys[i]), (FX - 0.10, ys[i + 1]), low)
            for q in (-1, 1):                                    # (where the ledge comes in there is none)
                a, b = ys[1] if q < 0 else ys[-2], q * h(2 * k)
                balustrade(S, (FX - 0.10, min(a, b)), (FX - 0.10, max(a, b)), low)
        moulding_strip(S, z1, W)
        # niches in the back wall
        S.chunk("gallery_%d_inside" % k)
        for i in range(2 * m - 1):
            y = (ys[i] + ys[i + 1]) / 2
            if abs(y) > 5.6 or k == 5:
                blind_arch(S, BX - 0.005, y, math.pi, low + 0.25, 1.5, 2.6, window=(i + k) % 3 == 0)
        for i, (x, y) in enumerate(((BX - 0.5, W - 0.7), (FX + 5.4, -W + 0.6), (FX + 1.1, -W + 0.7))):
            if (i + k) % 2:
                jar(S, x, y, low, 0.9 + 0.2 * i, i == 1)
        # the stair to the floor above, along the back wall
        S.chunk("gallery_%d" % k)
        n, run = 20, L / 20
        high = z1 if k > 1 else 0.10            # (the hall on the rim lies a hand higher)
        up = high - low
        for i in range(n):
            y = sy0 + s * run * (i + 0.5)
            top = low + up * (i + 1) / n
            S.box("Trim", (BX - 1.0, y, (low + top) / 2), (1.7, run, top - low), collide=False, faces=["+z", "-x", "-y" if s > 0 else "+y"])
        p_ = math.atan2(up, L)
        c = Vector((BX - 1.0, sy0 + s * L / 2, (low + high) / 2)) + Vector((0, s * math.sin(p_), -math.cos(p_))) * 0.2
        S.collide(c, (1.7, math.hypot(up, L), 0.4), 0.0 if s > 0 else math.pi, p_)
        S.spot("gallery_%d" % k, (FX + 1.8, 0, low))
        for i, y in enumerate((-W + 1.9, 0.0, W - 1.9)):
            S.room("gallery %d %s" % (k, "south middle north".split()[i]), (FX + 1.9, y, low), -k)


def moulding_strip(S, z, W):
    """The band along the front of a floor."""
    S.box("Trim", (FX - 0.02, 0, z - 0.62), (0.12, 2 * W, 0.10), collide=False)


def jar(S, x, y, z, s=1.0, down=False):
    prof = [(0.0, 0.0), (0.13, 0.01), (0.25, 0.14), (0.28, 0.28), (0.22, 0.42), (0.11, 0.50), (0.14, 0.56), (0.12, 0.56), (0.09, 0.50)]
    if not down:
        S.lathe("Clay", [(r * s, q * s) for r, q in prof], (x, y, z), segs=12)
        S.collide((x, y, z + 0.28 * s), (0.42 * s, 0.42 * s, 0.56 * s))
        return
    # lying on its side
    a = R.uniform(0, 6.28)
    u, v = Vector((math.cos(a), math.sin(a), 0.0)), Vector((-math.sin(a), math.cos(a), 0.0))
    n = 12
    c = Vector((x, y, z + 0.27 * s))
    ring = [[c + u * (q - 0.28) * s + (v * math.cos(2 * math.pi * i / n) + Vector((0, 0, 1)) * math.sin(2 * math.pi * i / n)) * r * s for i in range(n)] for r, q in prof[1:]]
    for i in range(len(ring) - 1):
        for j in range(n):
            f = [ring[i][j], ring[i][(j + 1) % n], ring[i + 1][(j + 1) % n], ring[i + 1][j]]
            S.face("Clay", f, hint=(f[0] + f[2]) / 2 - (c + u * (prof[i + 1][1] - 0.28) * s), smooth=True)


# ------------------------------------------------------------------ the rim

def rim(S):
    S.chunk("rim")
    z = 0.10
    e = 21.4
    for x0, y0, x1, y1 in ((-EDGE, -EDGE, -HALF, EDGE), (-HALF, HALF, BX + 0.6, EDGE), (-HALF, -EDGE, BX + 0.6, -HALF), (BX + 0.6, -EDGE, EDGE + 1, EDGE)):
        S.box("Paving", ((x0 + x1) / 2, (y0 + y1) / 2, z - 0.45), (x1 - x0, y1 - y0, 0.9), faces=["+z"])
        S.floor((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, z)
    # the pit's first drop, down to the first ledge
    for c, s, f in (((-(HALF + 1.2), 0), (2.4, 2 * HALF + 4.8), "+x"), ((-4.5, HALF + 1.2), (2 * HALF - 9 + 0.0 + 4.0, 2.4), "-y"), ((-4.5, -(HALF + 1.2)), (2 * HALF - 9 + 4.0, 2.4), "+y")):
        S.box("Ashlar", (*c, -1.2 + 0.09), (*s, 2.4), faces=[f])
    for a, b in (((-HALF + 0.05, -HALF), (-HALF + 0.05, HALF)), ((-HALF, HALF - 0.05), (FX, HALF - 0.05)), ((-HALF, -HALF + 0.05), (FX, -HALF + 0.05))):
        S.seg("Trim", a, b, z - 0.16, z + 0.02, 0.5, collide=False)
    # its outer edge: a low broad wall with gaps where the streets come in, a course gone here and there
    line = EDGE - 0.45
    runs = (((-line, -line), (-line, -6.5)), ((-line, 7.5), (-line, line)), ((-line, line), (-14, line)), ((9.5, line), (15, line)), ((-line, -line), (-15, -line)), ((8.5, -line), (14, -line)), ((21, line), (line + 1, line)), ((21, -line), (line + 1, -line)))
    for a, b in runs:
        L = math.dist(a, b)
        n = max(1, round(L / 1.6))
        for i in range(n):
            u0, u1 = i / n, (i + 1) / n
            p, q = [(a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u) for u in (u0, u1)]
            hh = 0.95 - 0.28 * (R.random() < 0.3) - 0.25 * (R.random() < 0.15)
            S.seg("Stone", p, q, z - 0.2, z + hh, 0.85)
            if hh > 0.9:
                S.seg("Trim", p, q, z + hh, z + hh + 0.09, 1.0, collide=False)


def colonnade(S, x0, x1, y0, y1, face, z, H, bays, broken=(), deep_rows=1, back=True, kind="cusped"):
    """A flat-roofed arcade along x: arches on the side it faces (-1 or +1 in y), a wall behind, stone roof and eave."""
    yf, yb = (y0, y1) if face < 0 else (y1, y0)
    n = bays
    xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
    top = z + H
    whole = [i for i in range(n) if i not in broken]
    for i, x in enumerate(xs):
        gone = (i in broken or i == n) and (i - 1 in broken or i == 0)
        if gone:
            q = R.uniform(0.5, 1.6)
            S.box("Trim", (x, yf, z + 0.2), (0.62, 0.62, 0.4))
            S.box("Ashlar", (x, yf, z + 0.4 + q / 2), (0.48, 0.48, q))
        else:
            pillar(S, x, yf, z, top - 0.95, 0.23, arms=False)
            S.box("Trim", (x, yf, top - 0.80), (0.56, 0.56, 0.32), collide=False)
    for i in whole:
        c = ((xs[i] + xs[i + 1]) / 2, yf)
        S.arch_panel("Ashlar", c, 0.0, xs[1] - xs[0] - 0.42, 0.42, top - 1.55, top, kind, 12)
        S.collide((*c, top - 0.35), (xs[1] - xs[0], 0.42, 0.7))
        S.slab("Ashlar", xs[i], min(y0, y1) - 0.0, xs[i + 1], max(y0, y1), top + 0.32, 0.32)
        o = 0.75
        S.face("Trim", [(xs[i], yf, top + 0.10), (xs[i + 1], yf, top + 0.10), (xs[i + 1], yf + face * o, top - 0.16), (xs[i], yf + face * o, top - 0.16)], hint=(0, 0, 1))
        S.face("Trim", [(xs[i], yf, top - 0.02), (xs[i + 1], yf, top - 0.02), (xs[i + 1], yf + face * o, top - 0.24), (xs[i], yf + face * o, top - 0.24)], hint=(0, 0, -1))
        S.face("Trim", [(xs[i], yf + face * o, top - 0.24), (xs[i + 1], yf + face * o, top - 0.24), (xs[i + 1], yf + face * o, top - 0.16), (xs[i], yf + face * o, top - 0.16)], hint=(0, face, 0))
        for k in range(3):
            x = xs[i] + (xs[i + 1] - xs[i]) * (k + 0.5) / 3
            S.box("Trim", (x, yf + face * 0.26, top - 0.14), (0.12, 0.42, 0.20), collide=False)
        S.seg("Stone", (xs[i], yf + face * 0.02), (xs[i + 1], yf + face * 0.02), top + 0.32, top + 0.72 - 0.2 * (R.random() < 0.3), 0.34)
    if back:
        for i in range(n):
            t = top if i in whole else z + R.uniform(0.8, 2.3)
            S.seg("Ashlar", (xs[i], yb), (xs[i + 1], yb), z - 0.1, t, 0.5)
            if i in whole and i % 2 == 0:
                blind_arch(S, (xs[i] + xs[i + 1]) / 2, yb + face * 0.255, math.copysign(math.pi / 2, face), z + 0.3, 1.5, 2.2, window=True)
    return xs


def pavilion(S):
    """Over the galleries, on the rim: a hall of pillars that is open to the well, with a wing at either end."""
    S.chunk("pavilion")
    z, H = 0.10, 4.1
    y0, y1 = -HALF + 0.3, HALF - 0.3
    n = 12
    ys = [y0 + (y1 - y0) * i / n for i in range(n + 1)]
    top = z + H
    # the floor over the topmost gallery, with the hole its stair comes up through
    L = 2 * TH / math.tan(math.radians(40))
    s = 1
    a, b = -s * UPS + s * L, -s * UPS + s * (L - 3.6)
    hole = (BX - 1.95, min(a, b), BX - 0.05, max(a, b))
    S.slab("Paving", FX - 0.35, -HALF, BX + 0.6, HALF, z, 0.65, [hole])
    S.box("Trim", (FX - 0.42, 0, z - 0.14), (0.24, 2 * HALF, 0.30), collide=False)
    S.seg("Ashlar", (hole[0] - 0.1, hole[1]), (hole[0] - 0.1, hole[3]), z, z + 0.75, 0.2)
    S.seg("Ashlar", (hole[0], hole[1] - 0.1), (hole[2], hole[1] - 0.1), z, z + 0.75, 0.2)
    for i, y in enumerate(ys):
        pillar(S, FX + 0.45, y, z, top - 0.95, 0.24, arms=False)
        S.box("Trim", (FX + 0.45, y, top - 0.80), (0.58, 0.58, 0.32), collide=False)
        if 0 < i < n and i % 2 == 0 and abs(y) > 2.0:
            pillar(S, FX + 3.9, y, z, top - 0.05, 0.22)
    for i in range(n):
        c, w = (ys[i] + ys[i + 1]) / 2, ys[1] - ys[0]
        S.arch_panel("Ashlar", (FX + 0.45, c), math.pi / 2, w - 0.42, 0.42, top - 1.55, top, "cusped", 12)
        S.collide((FX + 0.45, c, top - 0.35), (0.42, w, 0.7))
        if i not in (0, 5, 6, 11):
            balustrade(S, (FX - 0.05, ys[i] + 0.3), (FX - 0.05, ys[i + 1] - 0.3), z, 0.62, 0.22)
        door = i in (2, 9)
        t = top - (0.0 if i not in (10, 11) else R.uniform(0.6, 1.6))
        S.wall("Ashlar", (BX + 0.3, ys[i]), (BX + 0.3, ys[i + 1]), z - 0.1, top, 0.6, [{"at": w / 2, "w": 1.5, "h": 2.2}] if door else [], arch="cusped")
        if not door:
            blind_arch(S, BX - 0.005, c, math.pi, z + 0.3, 1.5, 2.4, window=i % 2 == 0)
            blind_arch(S, BX + 0.605, c, 0.0, z + 0.3, 1.5, 2.4, window=i % 2 == 1)
    fallen = (15.4, 6.5)
    S.slab("Ashlar", FX + 0.2, y0 - 0.3, BX + 0.6, y1 + 0.3, top + 0.32, 0.32, [(FX + 4.1, ys[10] + 0.2, BX + 0.1, y1 - 0.4)])
    for q, m in ((-1, FX + 0.2), (1, BX + 0.6)):
        o = 0.8
        for za, zb, up in ((top + 0.12, top - 0.16, 1), (top - 0.0, top - 0.24, -1)):
            S.face("Trim", [(m, y0 - 0.3, za), (m, y1 + 0.3, za), (m + q * o, y1 + 0.3, zb), (m + q * o, y0 - 0.3, zb)], hint=(0, 0, up))
        S.face("Trim", [(m + q * o, y0 - 0.3, top - 0.24), (m + q * o, y1 + 0.3, top - 0.24), (m + q * o, y1 + 0.3, top - 0.16), (m + q * o, y0 - 0.3, top - 0.16)], hint=(q, 0, 0))
        for i in range(36):
            S.box("Trim", (m + q * 0.24, y0 + (y1 - y0) * (i + 0.5) / 36, top - 0.13), (0.42, 0.12, 0.20), collide=False)
    for a, b in (((FX + 0.35, y0 - 0.15), (FX + 0.35, y1 + 0.15)), ((BX + 0.45, y0 - 0.15), (BX + 0.45, ys[10])), ((FX + 0.35, y0 - 0.15), (BX + 0.45, y0 - 0.15))):
        S.seg("Stone", a, b, top + 0.32, top + 0.78, 0.34)
    for i, x in enumerate((FX + 0.45, FX + 4.0)):
        for y in (y0, y1):
            if i:
                pillar(S, x, y, z, top - 0.05, 0.22)
    rubble(S, FX + 5.8, (ys[10] + y1) / 2, z, 1.7, 14)


def arcades(S):
    S.chunk("arcade_n")
    colonnade(S, -9.5, 5.9, 19.9, 23.6, -1, 0.10, 3.5, 5)
    S.chunk("arcade_s")
    colonnade(S, -10.0, 5.4, -23.6, -19.9, 1, 0.10, 3.5, 5, broken=(0, 1))
    rubble(S, -7.0, -21.6, 0.1, 2.2, 22)


def rubble(S, x, y, z, r, n):
    """Stones that fell: big ones underneath, all of them lying as they fell."""
    for i in range(n):
        a, d = R.uniform(0, 6.283), r * math.sqrt(R.random())
        s = R.uniform(0.22, 0.62) * (1.25 - 0.6 * d / r)
        c = (x + math.cos(a) * d, y + math.sin(a) * d, z + s * 0.24 + 0.30 * max(0, 1 - d / r) * R.random())
        S.box(R.choice(("Ashlar", "Stone", "Stone")), c, (s * R.uniform(1.0, 1.7), s, s * R.uniform(0.5, 0.8)), R.uniform(0, 3.14), R.uniform(-0.35, 0.35), collide=s > 0.42)


# ------------------------------------------------------------------ the houses

class Frame:
    """A house's own corner: x along its front, y into it."""

    def __init__(self, x, y, yaw):
        self.x, self.y, self.yaw = x, y, yaw
        self.c, self.s = math.cos(yaw), math.sin(yaw)

    def __call__(self, u, v):
        return (self.x + u * self.c - v * self.s, self.y + u * self.s + v * self.c)


def ragged(S, mat, a, b, z0, tops, t, gaps=()):
    """A wall that has come down to a broken line. tops: heights along it; gaps: [(from, to)] metres, doorways."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dy)
    ux, uy = dx / L, dy / L
    nx, ny = -uy * t / 2, ux * t / 2
    n = len(tops) - 1
    yaw = math.atan2(dy, dx)
    P = lambda d, s, z: (a[0] + ux * d + nx * s, a[1] + uy * d + ny * s, z)
    for i in range(n):
        d0, d1 = L * i / n, L * (i + 1) / n
        if any(g0 < (d0 + d1) / 2 < g1 for g0, g1 in gaps):
            continue
        z1, z2 = z0 + tops[i], z0 + tops[i + 1]
        for s in (-1, 1):
            S.face(mat, [P(d0, s, z0 - 0.4), P(d1, s, z0 - 0.4), P(d1, s, z2), P(d0, s, z1)], hint=(nx * s, ny * s, 0))
        S.face(mat, [P(d0, -1, z1), P(d1, -1, z2), P(d1, 1, z2), P(d0, 1, z1)], hint=(0, 0, 1))
        for d, k, z in ((d0, i == 0 or any(abs(g1 - d0) < L / n for _, g1 in gaps), z1), (d1, i == n - 1 or any(abs(g0 - d1) < L / n for g0, _ in gaps), z2)):
            if k:
                S.face(mat, [P(d, -1, z0 - 0.4), P(d, 1, z0 - 0.4), P(d, 1, z), P(d, -1, z)], hint=(ux * (1 if d == d1 else -1), uy * (1 if d == d1 else -1), 0))
        m = P((d0 + d1) / 2, 0, 0)
        hh = (tops[i] + tops[i + 1]) / 2
        S.collide((m[0], m[1], z0 + hh / 2), (L / n, t, hh), yaw)


def broken_line(n, hi, lo):
    v = [R.uniform(lo, hi) for _ in range(n + 1)]
    v = [(v[max(0, i - 1)] + 2 * v[i] + v[min(n, i + 1)]) / 4 + R.uniform(-0.12, 0.12) for i in range(n + 1)]
    return v


def house(S, name, x, y, yaw, w, d, hh, ruin=False, up=None, stair=False, mat="Stone", shade=False):
    """One flat-roofed house. (x, y) is its middle; it opens to its own -v side. up: (w, d, h) of a room on the roof."""
    f = Frame(x, y, yaw)
    t = 0.46
    a, b, c, e = f(-w / 2, -d / 2), f(w / 2, -d / 2), f(w / 2, d / 2), f(-w / 2, d / 2)
    z = 0.0
    door = w * R.uniform(0.30, 0.42)
    S.spot("door_" + name, (*f(door - w / 2, -d / 2 - 1.2), 0.0))
    if ruin:
        n = lambda L: max(3, round(L / 0.95))
        ragged(S, mat, a, b, z, broken_line(n(w), hh * 0.95, hh * 0.35), t, [(door - 0.6, door + 0.6)])
        ragged(S, mat, b, c, z, broken_line(n(d), hh, hh * 0.30), t)
        ragged(S, mat, c, e, z, broken_line(n(w), hh, hh * 0.55), t)
        ragged(S, mat, e, a, z, broken_line(n(d), hh * 0.9, hh * 0.25), t)
        rubble(S, *f(w * 0.12, d * 0.1), 0.05, min(w, d) * 0.34, 16)
        for i in range(3):          # beams that came down with the roof
            p, q = f(-w * 0.36 + i * w * 0.3, -d * 0.30), f(-w * 0.30 + i * w * 0.27, d * 0.46)
            S.tube("Wood", (*p, 0.15 + 0.2 * i), (*q, hh * R.uniform(0.55, 0.8)), 0.085, 6)
        drift(S, *f(w * 0.30, d * 0.26), w * 0.24, d * 0.24, 0.8, yaw)
        return f
    win = lambda at: {"at": at, "w": 0.62, "h": 0.80, "sill": 1.35, "arch": "flat"}
    par = 0.55
    top = z + hh
    frame = "Trim" if mat != "Mud" else None
    S.wall(mat, a, b, z - 0.4, top + par, t, [{"at": door, "w": 1.10, "h": 2.05 + 0.4, "arch": "flat"}] + ([dict(win(w * 0.76), sill=1.75)] if w > 6 else []), trim=None)
    if stair:           # (the parapet is open where its stair arrives)
        land = 0.3 + top / math.tan(math.radians(40)) + 0.5
        S.wall(mat, b, c, z - 0.4, top, t, [])
        for v0, v1 in ((0.0, land - 0.5), (land + 0.5, d)):
            p, q = f(w / 2, -d / 2 + v0), f(w / 2, -d / 2 + v1)
            S.seg(mat, p, q, top, top + par, t)
            S.seg("Trim" if frame else mat, p, q, top + par, top + par + 0.10, t + 0.12, collide=False)
        S.box("Mud", (*f(w / 2, -d / 2 + land), top - 0.02), (t + 0.1, 1.0, 0.05), yaw, faces=["+z"])
    else:
        S.wall(mat, b, c, z - 0.4, top + par, t, [dict(win(d * 0.5), sill=1.75)] if d > 6 else [])
    S.wall(mat, c, e, z - 0.4, top + par - (0.35 if R.random() < 0.4 else 0), t, [dict(win(w * 0.35), sill=1.75)])
    S.wall(mat, e, a, z - 0.4, top + par, t, [])
    lintel = f(door - w / 2, -d / 2 - t / 2 - 0.02)
    S.box("Trim" if frame else "Wood", (*lintel, 2.16), (1.55, 0.14, 0.20), yaw, collide=False)
    for q in (-1, 1):
        if frame:
            S.box("Trim", (*f(door - w / 2 + q * 0.65, -d / 2 - t / 2 - 0.02), 1.03), (0.18, 0.12, 2.06), yaw, collide=False)
    # the roof, on beams whose ends stand out of the wall
    S.box("Mud", (x, y, top - 0.13), (w - t, d - t, 0.26), yaw, faces=["+z", "-z"])
    S.floor(x, y, w - t, d - t, top, yaw)
    n = max(3, int(w / 0.95))
    for i in range(n):
        u = -w / 2 + w * (i + 0.5) / n
        p, q = f(u, -d / 2 - 0.42), f(u, d / 2 - 0.1)
        S.tube("Wood", (*p, top - 0.36), (*q, top - 0.36), 0.075, 6)
        S.disc_at(p, top - 0.36, 0.075, yaw) if hasattr(S, "disc_at") else None
    S.box("Mud", (x, y, 0.02), (w - t, d - t, 0.08), yaw, faces=["+z"])
    S.floor(x, y, w - t, d - t, 0.06, yaw)
    # cornice
    for p, q in ((a, b), (e, a)) if stair else ((a, b), (b, c), (e, a)):
        S.seg("Trim" if frame else mat, p, q, top + par, top + par + 0.10, t + 0.12, collide=False)
    if up:
        uw, ud, uh = up
        g = Frame(*f((w / 2 - uw / 2) * (-1 if stair else 1), d / 2 - ud / 2), yaw)      # (not where the stair arrives)
        A, B, C, E = g(-uw / 2, -ud / 2), g(uw / 2, -ud / 2), g(uw / 2, ud / 2), g(-uw / 2, ud / 2)
        t2 = top + uh
        S.wall(mat, A, B, top, t2 + 0.45, t, [{"at": uw * 0.35, "w": 1.0, "h": 2.0, "arch": "flat"}, dict(win(uw * 0.76), sill=1.1)])
        S.wall(mat, B, C, top, t2 + 0.45, t, [win(ud * 0.5)])
        S.wall(mat, C, E, top, t2 + 0.45, t, [])
        S.wall(mat, E, A, top, t2 + 0.45, t, [win(ud * 0.5)])
        S.box("Mud", (g.x, g.y, t2 - 0.1), (uw - t, ud - t, 0.24), yaw, faces=["+z", "-z"])
        for p, q in ((A, B), (B, C), (C, E), (E, A)):
            S.seg("Trim" if frame else mat, p, q, t2 + 0.45, t2 + 0.55, t + 0.12, collide=False)
        for i in range(max(2, int(uw / 0.95))):
            u = -uw / 2 + 0.5 + i * 0.95
            S.tube("Wood", (*g(u, -ud / 2 - 0.40), t2 - 0.30), (*g(u, ud / 2 - 0.1), t2 - 0.30), 0.07, 6)
    if stair:           # up the side to the roof
        L = top / math.tan(math.radians(40))
        n = max(4, round(top / 0.22))
        for i in range(n):
            v, zt = -d / 2 + 0.3 + L * (i + 0.5) / n, top * (i + 1) / n
            S.box(mat, (*f(w / 2 + t / 2 + 0.45, v), (zt - 0.4) / 2), (0.9, L / n, zt + 0.4), yaw, collide=False, faces=["+z", "+x", "-y", "+y"])
        p_ = math.atan2(top, L)
        m = f(w / 2 + t / 2 + 0.45, -d / 2 + 0.3 + L / 2 + math.sin(p_) * 0.2)
        S.collide((*m, top / 2 - math.cos(p_) * 0.2), (0.9, math.hypot(L, top), 0.4), yaw, p_)
        S.box(mat, (*f(w / 2 + t / 2 + 0.45, -d / 2 + 0.3 + L + 0.5), top / 2 - 0.2), (0.9, 1.0, top + 0.4), yaw, faces=["+z", "+x", "-y", "+y"])
    if shade:           # a cloth on two poles before the door
        p = [f(door - w / 2 - 1.5, -d / 2 - t / 2), f(door - w / 2 + 1.7, -d / 2 - t / 2), f(door - w / 2 + 1.6, -d / 2 - 2.4), f(door - w / 2 - 1.4, -d / 2 - 2.4)]
        for q in p[2:]:
            S.tube("Wood", (*q, -0.2), (*q, 2.25), 0.05, 6)
        k = 6
        for i in range(k):
            for j in range(k):
                def at(u, v):
                    x_ = (p[0][0] * (1 - u) + p[1][0] * u) * (1 - v) + (p[3][0] * (1 - u) + p[2][0] * u) * v
                    y_ = (p[0][1] * (1 - u) + p[1][1] * u) * (1 - v) + (p[3][1] * (1 - u) + p[2][1] * u) * v
                    return (x_, y_, 2.65 - 0.42 * v - 0.30 * math.sin(math.pi * u) * math.sin(math.pi * (0.15 + 0.7 * v)))
                S.face("Cloth", [at(i / k, j / k), at((i + 1) / k, j / k), at((i + 1) / k, (j + 1) / k), at(i / k, (j + 1) / k)], hint=(0, 0, 1), smooth=True)
    S.room(name, (*f(-w * 0.08, -d * 0.24), 0.06))
    S.room(name + " roof", (*f(w * (0.05 if up else -0.28), -d * (0.33 if up else 0.24)), top), 1)
    if up:
        S.room(name + " upper room", (*g(0.0, 0.0), top), 1)
    # inside: a bench of mud, a hearth, jars, a niche
    S_name = S.cur.name
    S.chunk("town_inside")
    S.box("Mud", (*f(-w / 2 + 0.75, d * 0.12), 0.25), (0.95, d * 0.55, 0.50), yaw)
    q = f(w / 2 - 0.9, d / 2 - 0.9)
    S.box("Stone", (*q, 0.20), (0.9, 0.7, 0.34), yaw)
    S.box("Dark", (*q, 0.38), (0.55, 0.40, 0.02), yaw, collide=False)
    for i in range(R.randint(1, 3)):
        jar(S, *f(w / 2 - 0.65 - 0.62 * i, -d / 2 + 0.8 + 0.1 * i), 0.06, R.uniform(0.7, 1.15), R.random() < 0.35)
    if w > 7:
        S.box(mat, (*f(w * 0.12, d * 0.12), hh / 2 - 0.1), (t * 0.7, d * 0.55, hh - 0.3), yaw)
    S.chunk(S_name)
    return f


def drift(S, x, y, rx, ry, hh, yaw=0.0, z=0.0, n=10):
    """Sand the wind has left: high on one side, thin at its edge."""
    c, s = math.cos(yaw), math.sin(yaw)
    P = []
    ph = R.uniform(0, 6.28)
    for i in range(n + 1):
        row = []
        for j in range(n * 2):
            a = math.pi * j / n
            k = i / n
            wob = 1 + 0.14 * math.sin(a * 2 + ph) + 0.08 * math.sin(a * 5 + ph * 2)
            u, v = math.cos(a) * rx * k * wob, math.sin(a) * ry * k * wob
            q = hh * (math.cos(math.pi * k) * 0.5 + 0.5) ** 1.25 * (1 + 0.10 * math.sin(a * 3 + ph)) - 0.06 * k
            row.append((x + u * c - v * s, y + u * s + v * c, z + q))
        P.append(row)
    m = n * 2
    for i in range(n):
        for j in range(m):
            f = [P[i][j], P[i + 1][j], P[i + 1][(j + 1) % m], P[i][(j + 1) % m]]
            S.face("Sand", f[1:] if i == 0 else f, hint=(0, 0, 1), smooth=True)


def town(S):
    #        name   x    y    yaw   w    d    h
    S.chunk("town_e")
    e = math.pi / 2          # (opens towards the west: its own -v side looks to -x)
    house(S, "e1", 32.5, -17, -e + 0.08, 9.0, 7.5, 3.3, stair=True)
    house(S, "e2", 33.5, -5.5, -e - 0.04, 10.0, 8.0, 3.6, up=(5.6, 5.0, 2.8), stair=True)
    house(S, "e3", 32.8, 7.0, -e + 0.05, 9.5, 7.0, 3.4, mat="Mud", shade=True)
    house(S, "e4", 33.4, 18.5, -e - 0.10, 8.5, 8.0, 3.2, ruin=True)
    house(S, "e5", 45.5, -11.5, -e + 0.2, 8.0, 7.0, 3.2, mat="Mud")
    house(S, "e6", 45.0, 1.5, -e - 0.12, 9.0, 7.5, 3.5, up=(4.5, 5.0, 2.7))
    house(S, "e7", 45.2, 14.5, -e + 0.06, 8.0, 7.0, 3.1, ruin=True, mat="Mud")
    S.chunk("town_n")
    house(S, "n1", -13.5, 33.0, 0.06, 9.5, 7.5, 3.4, up=(5.0, 4.6, 2.8), stair=True)
    house(S, "n2", -1.5, 34.0, -0.05, 9.0, 8.0, 3.3, mat="Mud", shade=True)
    house(S, "n3", 10.5, 33.2, 0.08, 8.5, 7.5, 3.5, ruin=True)
    house(S, "n4", -9.0, 46.0, -0.08, 9.0, 7.0, 3.2)
    house(S, "n5", 5.0, 46.5, 0.10, 9.5, 7.0, 3.3, mat="Mud", ruin=True)
    S.chunk("town_s")
    w = math.pi
    house(S, "s1", -15.5, -33.5, w + 0.05, 9.0, 7.5, 3.3, ruin=True)
    house(S, "s2", -3.5, -34.0, w - 0.07, 9.5, 8.0, 3.5, up=(5.4, 5.0, 2.7), stair=True, shade=True)
    house(S, "s3", 9.0, -33.0, w + 0.10, 8.5, 7.0, 3.2, mat="Mud")
    house(S, "s4", 21.5, -33.5, w - 0.12, 8.5, 8.0, 3.4)
    house(S, "s5", 2.0, -46.0, w + 0.04, 10.0, 7.0, 3.2, mat="Mud", ruin=True)
    S.chunk("town_w")
    house(S, "w1", -35.0, 17.0, e + 0.10, 9.0, 7.5, 3.3, mat="Mud", stair=True)
    house(S, "w2", -34.5, -15.0, e - 0.06, 9.5, 7.5, 3.5, shade=True)
    house(S, "w3", -45.5, -20.0, e + 0.18, 8.0, 7.0, 3.2, ruin=True)
    house(S, "w4", -46.0, 22.0, e - 0.15, 8.0, 7.0, 3.1, ruin=True, mat="Mud")
    towers(S)


def towers(S):
    """A square watch tower that still stands, and a round one that has lost its top."""
    S.chunk("tower_n")
    x, y, w, H = 25.5, 32.0, 5.2, 9.6
    t = 0.7
    a, b, c, e = (x - w / 2, y - w / 2), (x + w / 2, y - w / 2), (x + w / 2, y + w / 2), (x - w / 2, y + w / 2)
    slit = lambda z: {"at": w / 2, "w": 0.35, "h": 1.0, "sill": z, "arch": "flat"}
    S.wall("Ashlar", a, b, -0.4, H, t, [{"at": w / 2, "w": 1.2, "h": 2.7, "arch": "pointed"}], arch="pointed")
    for p, q in ((b, c), (c, e), (e, a)):
        S.wall("Ashlar", p, q, -0.4, H, t, [slit(5.8)])
    S.slab("Ashlar", a[0], a[1], c[0], c[1], H, 0.35)
    for z in (3.4, H - 0.4):
        for p, q in ((a, b), (b, c), (c, e), (e, a)):
            S.seg("Trim", p, q, z, z + 0.22, t + 0.24, collide=False)
    for p, q in ((a, b), (b, c), (c, e), (e, a)):
        S.merlons("Ashlar", p, q, H, 0.45, w=0.62, gap=0.42, h=0.8)
    S.chunk("tower_w")
    x, y = -31.0, 31.5
    n = 20
    tops = [6.8 + 1.5 * math.sin(i * 0.9) + R.uniform(-0.5, 0.6) - (3.0 if i in (3, 4, 5, 6) else 0.0) for i in range(n)]
    gap = 14
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        z1, z2 = tops[i], tops[(i + 1) % n]
        zb = 2.3 if i == gap else -0.4
        P = lambda a, r, z: (x + math.cos(a) * r, y + math.sin(a) * r, z)
        r0 = lambda z: 3.3 - 0.05 * z
        m = Vector((math.cos((a0 + a1) / 2), math.sin((a0 + a1) / 2), 0))
        S.face("Stone", [P(a0, r0(0), zb), P(a1, r0(0), zb), P(a1, r0(z2), z2), P(a0, r0(z1), z1)], hint=m)
        S.face("Stone", [P(a0, 2.5, zb), P(a1, 2.5, zb), P(a1, 2.5, z2), P(a0, 2.5, z1)], hint=-m)
        S.face("Stone", [P(a0, r0(z1), z1), P(a1, r0(z2), z2), P(a1, 2.5, z2), P(a0, 2.5, z1)], hint=(0, 0, 1))
        if i == gap:
            S.face("Stone", [P(a0, 3.3, zb), P(a1, 3.3, zb), P(a1, 2.5, zb), P(a0, 2.5, zb)], hint=(0, 0, -1))
        for g, aa in ((gap - 1, a1), (gap + 1, a0)):
            if i == g:
                S.face("Stone", [P(aa, 3.3, -0.4), P(aa, 2.5, -0.4), P(aa, 2.5, 2.3), P(aa, 3.3, 2.3)], hint=Vector((-m.y, m.x, 0)) * (1 if g < gap else -1))
        hh = (z1 + z2) / 2
        mid = P((a0 + a1) / 2, 2.88, 0)
        lo = 2.3 if i == gap else 0.0
        S.collide((mid[0], mid[1], (lo + hh) / 2), (2 * math.pi * 2.9 / n + 0.08, 0.72, hh - lo), (a0 + a1) / 2 + math.pi / 2)
    rubble(S, x - 1.2, y - 4.4, 0.0, 1.9, 18)
    rubble(S, x + 0.3, y + 0.3, 0.0, 1.5, 10)
    drift(S, x + 2.8, y - 3.6, 3.4, 2.2, 1.0, 0.5)


def sands(S):
    S.chunk("sands")
    for x, y, rx, ry, hh, yaw in ((-24.6, -15.5, 1.9, 6.0, 1.15, 0.05), (-20.5, -21.0, 4.8, 3.2, 0.75, 0.3), (-24.4, 16.5, 1.7, 5.0, 0.9, -0.08), (-30.0, -14.5, 2.0, 5.2, 1.0, 0.0),
                                  (-14.0, 28.8, 5.0, 1.6, 0.85, 0.08), (27.0, 8.0, 2.0, 5.0, 0.9, 0.05), (27.4, -16.0, 1.8, 4.0, 0.7, -0.1), (11.5, -28.9, 5.0, 1.7, 0.95, 0.1), (-39.5, 21.5, 2.2, 4.0, 1.0, 0.1),
                                  (39.6, 4.0, 1.4, 4.0, 0.7, 0.0), (1.0, 40.5, 4.0, 1.6, 0.8, 0.0), (-4.0, -40.5, 5.0, 1.7, 0.9, 0.0), (27.8, 26.5, 3.0, 2.0, 0.8, 0.4)):
        drift(S, x, y, rx, ry, hh, yaw)
    # it has begun to run down the well too
    for x, y, rx, ry, hh, z, yaw in ((-18.35, -13.0, 0.62, 3.4, 0.55, -TH, 0.0), (-17.2, -11.0, 0.58, 2.6, 0.42, -2 * TH, 0.0), (-13.0, -18.35, 3.4, 0.62, 0.60, -TH, 0.0), (-9.5, -17.15, 2.6, 0.58, 0.40, -2 * TH, 0.0), (-15.9, 12.4, 0.55, 2.2, 0.40, -3 * TH, 0.0),
                                     (-5.2, -5.0, 1.6, 1.8, 0.36, -DEEP, 0.4), (6.5, 5.2, 2.2, 1.3, 0.30, -DEEP, 0.1)):
        drift(S, x, y, rx, ry, hh, yaw, z, 7)
    for i in range(26):          # loose stones on the ledges and at the bottom
        j = R.randint(2, 10)
        if R.random() < 0.5:
            p = (-(h(j) + 0.28), R.uniform(-h(j), h(j)))
        else:
            p = (R.uniform(-h(j), FX - 1), R.choice((-1, 1)) * (h(j) + 0.28))
        s = R.uniform(0.12, 0.28)
        S.box("Stone", (*p, -TH * j + s * 0.3), (s * 1.5, s, s * 0.8), R.uniform(0, 3), R.uniform(-0.2, 0.2), collide=False)


class Shaded(K.Site):
    """A site whose large faces are cut up, so that shade can be painted on their corners."""

    def face(self, material, pts, hint=None, smooth=False, uvs=None):
        if len(pts) == 4 and uvs is None and not smooth and material not in ("Dark", "Breach"):
            a, b, c, d = [Vector(p) for p in pts]
            n = math.ceil(max((b - a).length, (c - d).length) / 2.4)
            m = math.ceil(max((d - a).length, (c - b).length) / 2.4)
            if n * m > 1:
                P = lambda u, v: (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v
                for i in range(n):
                    for j in range(m):
                        super().face(material, [P(i / n, j / m), P((i + 1) / n, j / m), P((i + 1) / n, (j + 1) / m), P(i / n, (j + 1) / m)], hint)
                return
        super().face(material, pts, hint, smooth, uvs)


def shade(obs, low=0.50, tint=(1.0, 0.94, 0.83), soft=False):
    """Paints into every corner how much sky it sees: phones have no other way to know that a gallery is dim."""
    from mathutils.bvhtree import BVHTree
    V, F = [], []
    for o in obs:
        if o.name in ("cracks", "sands"):
            continue
        k = len(V)
        V += [v.co.copy() for v in o.data.vertices]
        F += [tuple(i + k for i in p.vertices) for p in o.data.polygons]
    ground = 60.0
    k = len(V)          # the ground round the town
    for x0, y0, x1, y1 in ((-ground, -ground, -EDGE, ground), (EDGE, -ground, ground, ground), (-EDGE, EDGE, EDGE, ground), (-EDGE, -ground, EDGE, -EDGE)):
        V += [Vector(p) for p in ((x0, y0, 0), (x1, y0, 0), (x1, y1, 0), (x0, y1, 0))]
        F.append(tuple(range(len(V) - 4, len(V))))
    T = BVHTree.FromPolygons(V, F)
    rays = []
    for i in range(18):         # towards the light: the denser the more it looks up
        t = (i + 0.5) / 18
        a = i * 2.399963
        r = math.sqrt(t)
        rays.append(Vector((r * math.cos(a), r * math.sin(a), math.sqrt(1 - t))))
    done = {}
    far = 9.0
    up = Vector((0, 0, 1))
    for o in obs:
        me = o.data
        col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        me.color_attributes.active_color = col
        for p in me.polygons:
            n = p.normal
            mid = p.center
            q = n.to_track_quat("Z", "X")
            for li in p.loop_indices:
                v = me.vertices[me.loops[li].vertex_index].co
                if soft and p.use_smooth:       # (a round thing is lit by which way its corner faces, not each of its faces)
                    n = me.vertices[me.loops[li].vertex_index].normal
                    q = n.to_track_quat("Z", "X")
                key = (round(v.x, 2), round(v.y, 2), round(v.z, 2), round(n.x, 1), round(n.y, 1), round(n.z, 1))
                if key not in done:
                    at = v + (mid - v) * 0.06 + n * 0.02
                    s = 0.0
                    for d in rays:
                        w = q @ d
                        h = T.ray_cast(at, w, far)
                        s += (1.0 if h[0] is None else 0.75 * (h[3] / far) ** 0.8) * (0.72 + 0.28 * w.z)
                    done[key] = max(0.0, min(1.0, s / len(rays) / 0.80))
                a = done[key]
                g = low + (1.0 - low) * a ** 1.1
                col.data[li].color = (g * tint[0], g * tint[1], g * tint[2], 1.0)      # (browner than the stone of the fort: thirst and dust)
    print("shaded", len(done), "corners")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    S = Shaded("jharna")
    materials()
    rim(S)
    ledges(S)
    galleries(S)
    pavilion(S)
    arcades(S)
    town(S)
    sands(S)
    cracks(S, random.Random(4))
    S.spot("gate_out", (-34.0, 1.6, 0.0))
    S.spot("rim", (-21.5, 1.6, 0.1))
    for n, q in (("rim west", (-21.5, 1.6, 0.1)), ("rim north", (-14.0, 21.5, 0.1)), ("arcade north", (-1.0, 21.9, 0.1)), ("arcade south", (0.5, -21.9, 0.1)), ("pavilion", (FX + 2.2, 3.0, 0.1)),
                 ("pavilion south", (FX + 2.2, -11.0, 0.1)), ("behind the pavilion", (21.0, 0.0, 0.1)), ("the bottom", (0.0, -1.0, -DEEP))):
        S.room(n, q)
    S.spot("bottom", (0.0, 0.0, -DEEP))
    S.spot("last_step", (-h(10) + 0.6, 0.0, -DEEP))
    for j in (3, 6, 9):
        S.spot("ledge_%d" % j, (-h(j) - 0.35, 0.0 if j % 2 == 0 else PITCH / 2, -TH * j))
    for p, r in (((1.5, 0.4, -DEEP + 1.1), 13.0), ((-h(9), 1.2, -TH * 9 + 0.8), 7.0)):          # nobody lights a lamp here any more
        S.light(p, r)
        S.lights[-1].append("8c50ff")
    out = K.export(S, os.path.join(GAME, "assets", "sites", "jharna.glb"), os.path.join(GAME, "data", "sites", "jharna.json"), {"size": [112.0, 112.0], "dress": "sandstone"}, weld=True, after=shade)
    if "--look" in sys.argv:
        look(out)


def look(obs):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.show_shadows = True
    sc.display.shading.show_cavity = True
    sc.display.shading.color_type = "MATERIAL"
    for m in bpy.data.materials:
        c = m.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value if m.node_tree else (0.6, 0.4, 0.3, 1)
        m.diffuse_color = tuple(c)
    sc.render.resolution_x, sc.render.resolution_y = 1100, 620
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    for name, p, q, lens in (("above", (-46, -14, 34), (2, 0, -6), 24), ("below", (-5.2, 0.0, -20.2), (12, 0, -12.5), 16), ("rim", (-21, -8, 1.8), (10, 4, -8), 20), ("street", (26, 27, 2.0), (30, -5, 2), 22)):
        cam.location = p
        cam.rotation_euler = (Vector(q) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        cam.data.clip_end = 400
        sc.render.filepath = "/tmp/jharna_%s.png" % name
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
