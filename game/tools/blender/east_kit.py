"""The parts that dress the Vermilion Keep and Hanakawa close up, modelled in
Blender for scripts/house_kit.gd (laid by Fortress._piece and Hanakawa).

    python east_kit.py            (bpy from pip, or: blender -b -P east_kit.py)

Writes assets/sites/east_kit.glb: roof tiles in rolls and pans, their round eave
ends, ridges and ridge ends, bracket sets, painted column heads and lotus feet, a
lattice door, a marble railing, a wall coping, a stone lantern, a shop lattice and
a storehouse's plaster lattice. Pieces are white where the game tints them.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import stonework
from stonework import *
from house_kit import At, origins

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/sites/east_kit.glb")

W = (0.92, 0.92, 0.92)
RED = (0.36, 0.045, 0.03)
TEAL = (0.02, 0.15, 0.13)
DEEP = (0.02, 0.05, 0.20)
GILD = (0.72, 0.42, 0.10)
MARBLE = (0.80, 0.80, 0.78)
COURSE = 0.75       # metres of slope a tile piece covers


def box(a, slot, c, s, col, axes=None):
    """A plain box: six faces, a little darker underneath."""
    ax = axes or (V3(1, 0, 0), UP, V3(0, 0, 1))
    c = a.p(*c)
    for i in range(3):
        j, k = (i + 1) % 3, (i + 2) % 3
        for sg in (-1, 1):
            n = ax[i] * sg
            q = [c + n * s[i] / 2 + ax[j] * s[j] / 2 * u + ax[k] * s[k] / 2 * v for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            quad(a.part, slot, q, mul(col, 0.6 if n[1] < -0.5 else 1.0), n=n)


def kawara():
    """1 m along the eave (x), its lower edge at z = 0, COURSE up the slope to -z, y out of the roof:
    three pans between three rolls."""
    R = 0.062
    for k in range(3):
        a = At("Kawara%d" % k)
        l = COURSE + 0.04
        for i in range(3):
            x0 = -0.5 + i / 3.0
            t = rnd.uniform(0.8, 1.12)
            ring = [(x0 + 0.0, 0.03), (x0 + R * 0.35, R * 1.25), (x0 + R, R * 1.85), (x0 + R * 1.65, R * 1.25), (x0 + R * 2, 0.03), (x0 + 1 / 6.0 + R, 0.004), (x0 + 1 / 3.0, 0.03)]
            for (xa, ya), (xb, yb) in zip(ring, ring[1:]):
                n = unit(V3(ya - yb, xb - xa, 0))
                tone = t * (1.0 if ya > 0.05 or yb > 0.05 else 0.62)
                for s0, s1 in ((0.0, 0.5), (0.5, 1.0)):     # two tiles, the upper tucked under
                    z0, z1 = 0.02 - l * s0, 0.02 - l * s1
                    up, dn = 0.016, 0.0
                    quad(a.part, "glaze", [a.p(xa, ya + up, z0), a.p(xb, yb + up, z0), a.p(xb, yb + dn, z1), a.p(xa, ya + dn, z1)],
                         [mul(W, tone)] * 2 + [mul(W, tone * 0.55)] * 2, n=n)
            cap = [a.p(x, y + 0.016, 0.021) for x, y in ring[:5]] + [a.p(x0 + R, 0.0, 0.021)]
            add(a.part, "glaze", cap, [V3(0, 0, 1)] * 6, [mul(W, 0.4 * t)] * 6, [tuple(range(6))])


def eave_tiles():
    """1 m of eave edge: a round end to each roll and a drip tile to each pan, hanging at z = 0."""
    a = At("KawaraEnd")
    for i in range(3):
        x = -0.5 + i / 3.0 + 0.062
        for r, z, c in ((0.085, 0.045, 0.95), (0.058, 0.06, 0.55), (0.03, 0.07, 1.0)):
            p = [a.p(x + r * math.cos(math.tau * j / 7), 0.05 + r * math.sin(math.tau * j / 7), z) for j in range(7)]
            add(a.part, "glaze", p, [V3(0, 0, 1)] * 7, [mul(W, c)] * 7, [tuple(range(7))])
        rim = [(0.085 * math.cos(math.tau * j / 7), 0.085 * math.sin(math.tau * j / 7)) for j in range(8)]
        for (u0, v0), (u1, v1) in zip(rim, rim[1:]):
            quad(a.part, "glaze", [a.p(x + u0, 0.05 + v0, 0.045), a.p(x + u1, 0.05 + v1, 0.045), a.p(x + u1, 0.05 + v1, -0.05), a.p(x + u0, 0.05 + v0, -0.05)], mul(W, 0.7), n=unit(V3(u0 + u1, v0 + v1, 0)))
        m = x + 1 / 6.0
        p = [a.p(m - 0.1, 0.03, 0.035), a.p(m + 0.1, 0.03, 0.035), a.p(m + 0.07, -0.06, 0.05), a.p(m, -0.11, 0.06), a.p(m - 0.07, -0.06, 0.05)]
        for s in (1, -1):
            add(a.part, "glaze", p, [V3(0, 0, s)] * 5, [mul(W, 0.75 if s > 0 else 0.4)] * 5, [tuple(range(5))])


def ridges():
    """0.5 m of ridge along z, sitting on the roof at y = 0: flat courses under a round cap."""
    a = At("Ridge")
    for j, (w, y0, y1) in enumerate(((0.46, -0.05, 0.12), (0.38, 0.14, 0.22), (0.42, 0.24, 0.31), (0.36, 0.33, 0.39))):
        box(a, "glaze", (0, (y0 + y1) / 2, 0), (w, y1 - y0, 0.5), mul(W, (0.75, 0.9, 0.8, 0.95)[j]))
    n = 6
    for k in range(n):
        t0, t1 = math.pi * k / n, math.pi * (k + 1) / n
        q = [a.p(0.15 * math.cos(t), 0.39 + 0.15 * math.sin(t), z) for t, z in ((t0, 0.25), (t1, 0.25), (t1, -0.25), (t0, -0.25))]
        quad(a.part, "glaze", q, W, n=V3(math.cos((t0 + t1) / 2), math.sin((t0 + t1) / 2), 0))
    lathe(a.part, "glaze", a.o[0], a.o[2], [(0.0, 0.0)], 3, W) if False else None
    ring = [a.p(0.17 * math.cos(math.pi * k / n), 0.39 + 0.17 * math.sin(math.pi * k / n), 0.25) for k in range(n + 1)]
    ring2 = [p - V3(0, 0, 0.07) for p in ring]
    for k in range(n):
        quad(a.part, "glaze", [ring[k], ring[k + 1], ring2[k + 1], ring2[k]], mul(W, 0.8), n=V3(math.cos(math.pi * (k + 0.5) / n), math.sin(math.pi * (k + 0.5) / n), 0))

    # The ridge's end: a cloud scroll curling up and back, its flat sides towards x, standing at the origin, outwards +z.
    a = At("RidgeEnd")
    spine = [(0.12, -0.05), (0.2, 0.3), (0.24, 0.62), (0.18, 0.95), (0.02, 1.18), (-0.17, 1.22), (-0.28, 1.1), (-0.26, 0.96), (-0.15, 0.92)]
    wide = [0.30, 0.30, 0.25, 0.2, 0.16, 0.13, 0.1, 0.08, 0.05]
    L, R_ = [], []
    for k, (z, y) in enumerate(spine):
        z0, y0 = spine[max(0, k - 1)]
        z1, y1 = spine[min(len(spine) - 1, k + 1)]
        t = np.array((z1 - z0, y1 - y0)) / math.hypot(z1 - z0, y1 - y0)
        n = np.array((-t[1], t[0]))
        L.append(np.array((z, y)) + n * wide[k])
        R_.append(np.array((z, y)) - n * wide[k])
    for k in range(len(spine) - 1):
        for s in (-1, 1):
            q = [a.p(s * 0.11, p[1], p[0]) for p in (L[k], L[k + 1], R_[k + 1], R_[k])]
            quad(a.part, "glaze", q, mul(W, 0.85), n=V3(s, 0, 0))
            q = [a.p(s * 0.14, p[1], p[0]) for p in ((L[k] * 0.35 + R_[k] * 0.65), (L[k + 1] * 0.35 + R_[k + 1] * 0.65), R_[k + 1] * 0.95 + L[k + 1] * 0.05, R_[k] * 0.95 + L[k] * 0.05)]
            quad(a.part, "metal", q, GILD, n=V3(s, 0, 0))
        for E, sg in ((L, 1), (R_, -1)):
            e = E[k + 1] - E[k]
            nn = np.array((-e[1], e[0])) * sg
            quad(a.part, "glaze", [a.p(0.11, E[k][1], E[k][0]), a.p(0.11, E[k + 1][1], E[k + 1][0]), a.p(-0.11, E[k + 1][1], E[k + 1][0]), a.p(-0.11, E[k][1], E[k][0])], mul(W, 0.7), n=unit(V3(0, nn[1], nn[0])))
    for s in (-1, 1):
        p = a.p(s * 0.12, 1.02, -0.02)
        add(a.part, "metal", [p + V3(s * 0.04, 0, 0)] + [p + V3(0, 0.07 * math.sin(math.tau * j / 8), 0.07 * math.cos(math.tau * j / 8)) for j in range(8)], [V3(s, 0, 0)] * 9, [GILD] * 9, [(0, 1 + j, 1 + (j + 1) % 8) for j in range(8)])


def bracket():
    """A bracket set: its foot at the origin on the beam, 0.62 high, reaching out along +z."""
    a = At("Bracket")
    def cap(x, y, z, s=0.2, c=GILD):
        box(a, "paint", (x, y, z), (s, 0.09, s), TEAL)
        box(a, "paint", (x, y + 0.06, z), (s * 1.12, 0.035, s * 1.12), c)
    box(a, "paint", (0, 0.06, 0), (0.32, 0.12, 0.32), TEAL)
    box(a, "paint", (0, 0.135, 0), (0.37, 0.03, 0.37), GILD)
    box(a, "paint", (0, 0.2, 0), (1.0, 0.1, 0.12), DEEP)
    box(a, "paint", (0, 0.2, 0.22), (0.12, 0.1, 0.75), TEAL)
    for x in (-0.42, 0.0, 0.42):
        cap(x, 0.295, 0.0)
    cap(0, 0.295, 0.5)
    box(a, "paint", (0, 0.41, 0.0), (1.3, 0.1, 0.12), TEAL)
    box(a, "paint", (0, 0.41, 0.5), (0.9, 0.1, 0.12), DEEP)
    box(a, "paint", (0, 0.41, 0.4), (0.12, 0.1, 1.05), RED)
    for x in (-0.37, 0.37):
        cap(x, 0.5, 0.5)
    cap(0, 0.5, 0.86)
    box(a, "paint", (0, 0.6, 0.5), (1.15, 0.09, 0.14), RED)
    box(a, "paint", (0, 0.6, 0.86), (0.7, 0.09, 0.14), RED)
    for z, w in ((0.565, 0.9), (0.925, 0.5)):       # gold lines on the arms' faces
        quad(a.part, "paint", [a.p(-w / 2, 0.585, z + 0.01), a.p(w / 2, 0.585, z + 0.01), a.p(w / 2, 0.605, z + 0.01), a.p(-w / 2, 0.605, z + 0.01)], GILD, n=V3(0, 0, 1))


def column():
    """The painted head of a column (0.34 radius), hanging from its top at y = 0; its lotus foot standing at y = 0."""
    a = At("ColumnHead")
    prof = [(0.355, -1.15), (0.375, -1.13), (0.375, -1.07), (0.355, -1.05), (0.355, -0.34), (0.375, -0.32), (0.375, -0.26), (0.355, -0.24), (0.36, 0.0)]
    cols = [GILD, GILD, GILD, TEAL, TEAL, GILD, GILD, DEEP, DEEP]
    lathe(a.part, "paint", a.o[0], a.o[2], prof, 14, cols)
    for k in range(7):      # lozenges round it
        t = math.tau * k / 7
        d, u = V3(math.cos(t), 0, math.sin(t)), V3(-math.sin(t), 0, math.cos(t))
        c = a.p(0, -0.7, 0) + d * 0.372
        for s, col, o in ((1.0, GILD, 0.0), (0.72, RED, 0.006), (0.3, GILD, 0.012)):
            quad(a.part, "paint", [c + d * o + u * 0.13 * s, c + d * o + UP * 0.28 * s, c + d * o - u * 0.13 * s, c + d * o - UP * 0.28 * s], col, n=d)
    a = At("ColumnFoot")
    lathe(a.part, "ashlar", a.o[0], a.o[2], [(0.62, 0.0), (0.62, 0.12), (0.54, 0.16), (0.56, 0.22), (0.58, 0.3), (0.5, 0.38), (0.4, 0.42), (0.36, 0.42)], 14, MARBLE)
    for k in range(10):     # petals
        t = math.tau * k / 10
        d, u = V3(math.cos(t), 0, math.sin(t)), V3(-math.sin(t), 0, math.cos(t))
        c = a.o
        q = [c + d * 0.58 + UP * 0.17 - u * 0.13, c + d * 0.58 + UP * 0.17 + u * 0.13, c + d * 0.64 + UP * 0.28 + u * 0.14, c + d * 0.58 + UP * 0.4, c + d * 0.64 + UP * 0.28 - u * 0.14]
        add(a.part, "ashlar", q, [unit(d + UP * 0.3)] * 5, [mul(MARBLE, 0.7)] * 2 + [mul(MARBLE, 1.1), mul(MARBLE, 1.15), mul(MARBLE, 1.1)], [(0, 1, 2, 3), (0, 3, 4)])


def lattice_door():
    """A pair of lattice doors filling a 1 x 1 square (x, y from its foot), facing +z at z = 0: the game stretches it to the bay."""
    a = At("LatticeDoor")
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.012, s * 0.5))
        quad(a.part, "paint", [a.p(x0, 0, 0.01), a.p(x1, 0, 0.01), a.p(x1, 1, 0.01), a.p(x0, 1, 0.01)], (0.05, 0.022, 0.015), n=V3(0, 0, 1))
        for p in ((x0, x0 + 0.05, 0, 1), (x1 - 0.05, x1, 0, 1), (x0, x1, 0, 0.035), (x0, x1, 0.965, 1), (x0, x1, 0.30, 0.335), (x0, x1, 0.36, 0.385)):
            box(a, "paint", ((p[0] + p[1]) / 2, (p[2] + p[3]) / 2, 0.045), (p[1] - p[0], p[3] - p[2], 0.07), RED)
        w = x1 - x0 - 0.1
        box(a, "paint", ((x0 + x1) / 2, 0.1675, 0.03), (w * 0.9, 0.22, 0.05), mul(RED, 0.8))        # the lower panel, with a gilt cartouche
        c = a.p((x0 + x1) / 2, 0.1675, 0.058)
        for e, col in ((1.0, GILD), (0.8, mul(RED, 0.9)), (0.35, GILD)):
            c = c + V3(0, 0, 0.003)
            add(a.part, "paint", [c + V3(math.cos(math.tau * j / 12) * w * 0.36 * e, math.sin(math.tau * j / 12) * 0.085 * e, 0) for j in range(12)], [V3(0, 0, 1)] * 12, [col] * 12, [tuple(range(12))])
        for k in range(1, 5):
            box(a, "paint", (x0 + 0.05 + w * k / 5, 0.675, 0.03), (0.014, 0.58, 0.03), GILD)
        for k in range(1, 9):
            box(a, "paint", ((x0 + x1) / 2, 0.385 + 0.58 * k / 9, 0.028), (w, 0.0075, 0.026), GILD)
        add(a.part, "metal", [a.p(s * 0.045 + 0.018 * math.cos(math.tau * j / 8), 0.46 + 0.012 * math.sin(math.tau * j / 8), 0.09) for j in range(8)], [V3(0, 0, 1)] * 8, [GILD] * 8, [tuple(range(8))])


def railing():
    """A marble post with a lotus bud (origin: its foot), and a 1 m panel between posts (the game stretches x)."""
    a = At("RailPost")
    block(a.part, "ashlar", a.p(0, 0.56, 0), (0.25, 1.14, 0.25), MARBLE, b=0.03)
    lathe(a.part, "ashlar", a.o[0], a.o[2], [(0.11, 1.12), (0.14, 1.16), (0.09, 1.2), (0.15, 1.28), (0.17, 1.38), (0.12, 1.5), (0.0, 1.6)], 8, [mul(MARBLE, k) for k in (0.7, 1, 0.7, 0.95, 1.1, 1.1, 1.1)], smooth=True)
    for s in (-1, 1):
        for f in (Flat("+z" if s > 0 else "-z", 0.0), Flat("+x" if s > 0 else "-x", 0.0)):
            f.O = a.o.copy()
            pad(a.part, "ashlar", f, rect(-0.075, 0.2, 0.075, 0.95), 0.124, 0.135, 0.02, mul(MARBLE, 1.08), mul(MARBLE, 0.5))
    a = At("RailPanel")
    box(a, "ashlar", (0, 0.95, 0), (1.0, 0.16, 0.26), MARBLE)
    box(a, "ashlar", (0, 0.07, 0), (1.0, 0.16, 0.33), mul(MARBLE, 0.95))
    box(a, "ashlar", (0, 0.36, 0), (1.0, 0.44, 0.13), mul(MARBLE, 0.9))
    for x in (-0.3, 0.0, 0.3):      # little vases under the rail
        box(a, "ashlar", (x, 0.64, 0), (0.07, 0.13, 0.11), MARBLE)
        box(a, "ashlar", (x, 0.76, 0), (0.14, 0.12, 0.14), MARBLE)
        box(a, "ashlar", (x, 0.84, 0), (0.22, 0.06, 0.16), MARBLE)
    for s in (-1, 1):
        f = Flat("+z" if s > 0 else "-z", 0.0)
        f.O = a.o.copy()
        pad(a.part, "ashlar", f, rect(-0.4, 0.2, 0.4, 0.52), 0.064, 0.08, 0.02, mul(MARBLE, 1.1), mul(MARBLE, 0.5))
        for u in (-0.2, 0.2):      # cloud scrolls
            for r, v in ((0.1, 0.36),):
                ring = [(-r * math.cos(math.tau * i / 7), r * math.sin(math.tau * i / 7)) for i in range(8)]
                voussoirs(a.part, f, u + (0.06 if v > 0.4 else 0), v - 0.01, ring, 0.02, 0.078, 0.092, mul(MARBLE, 1.1))


def coping():
    """1 m of a wall's tiled coping along x: two short slopes of rolls under a ridge, 1.9 m across; y = 0 at the wall's top."""
    a = At("WallCap")
    for s in (-1, 1):
        n = unit(V3(0, 0.88, s * 0.48))
        for i in range(4):
            x0, x1 = -0.5 + i / 4, -0.5 + (i + 1) / 4
            t = rnd.uniform(0.8, 1.1)
            lo, hi = (0.02, 0.98), (0.5, 0.06)      # (y, |z|) at the eave and at the ridge
            def q(xa, xb, h, col, nn):
                quad(a.part, "glaze", [a.p(xa, lo[0], s * lo[1]) + n * h[0], a.p(xb, lo[0], s * lo[1]) + n * h[1], a.p(xb, hi[0], s * hi[1]) + n * h[1], a.p(xa, hi[0], s * hi[1]) + n * h[0]], [col, col, mul(col, 0.7), mul(col, 0.7)], n=nn)
            q(x0, x0 + 0.06, (0.02, 0.1), mul(W, t), unit(n + V3(-1, 0, 0)))
            q(x0 + 0.06, x0 + 0.12, (0.1, 0.02), mul(W, t), unit(n + V3(1, 0, 0)))
            q(x0 + 0.12, x1, (0.02, 0.02), mul(W, t * 0.6), n)
            add(a.part, "glaze", [a.p(x0 + 0.06 + 0.07 * math.cos(math.tau * j / 8), lo[0] + 0.02 + 0.07 * math.sin(math.tau * j / 8), s * (lo[1] + 0.02)) for j in range(8)], [V3(0, 0, s)] * 8, [mul(W, 0.8)] * 8, [tuple(range(8))])
        quad(a.part, "glaze", [a.p(-0.5, -0.1, s * 0.97), a.p(0.5, -0.1, s * 0.97), a.p(0.5, 0.05, s * 0.97), a.p(-0.5, 0.05, s * 0.97)], mul(W, 0.4), n=V3(0, 0, s))
        quad(a.part, "paint", [a.p(-0.5, -0.1, s * 0.97), a.p(0.5, -0.1, s * 0.97), a.p(0.5, -0.1, s * 0.45), a.p(-0.5, -0.1, s * 0.45)], mul(RED, 0.4), n=-UP)
    box(a, "glaze", (0, 0.52, 0), (1.0, 0.16, 0.3), mul(W, 0.8))
    n = 5
    for k in range(n):
        t0, t1 = math.pi * k / n, math.pi * (k + 1) / n
        quad(a.part, "glaze", [a.p(x, 0.6 + 0.12 * math.sin(t), 0.12 * math.cos(t)) for t, x in ((t0, -0.5), (t1, -0.5), (t1, 0.5), (t0, 0.5))], W, n=V3(0, math.sin((t0 + t1) / 2), math.cos((t0 + t1) / 2)))


def stone_lantern():
    """2.4 m, standing at the origin, its fire box open on four sides (the game's glow shows through)."""
    a = At("StoneLantern")
    x, z = a.o[0], a.o[2]
    g = (0.55, 0.55, 0.52)
    lathe(a.part, "ashlar", x, z, [(0.46, 0.0), (0.46, 0.14), (0.38, 0.2), (0.42, 0.3), (0.24, 0.38), (0.17, 0.42), (0.15, 0.8), (0.18, 0.84), (0.15, 0.88), (0.17, 1.14), (0.36, 1.24), (0.42, 1.3), (0.42, 1.38), (0.0, 1.38)], 8, g)
    for sx in (-1, 1):
        for sz in (-1, 1):
            block(a.part, "ashlar", a.p(sx * 0.25, 1.58, sz * 0.25), (0.12, 0.42, 0.12), g, b=0.015)
    block(a.part, "ashlar", a.p(0, 1.81, 0), (0.66, 0.08, 0.66), g, b=0.015)
    for k in range(6):      # a hipped cap whose corners curl up
        t0, t1 = math.tau * k / 6, math.tau * (k + 1) / 6
        rows = [(0.62, 1.94), (0.42, 1.98), (0.2, 2.12), (0.1, 2.24)]
        for (r0, y0), (r1, y1) in zip(rows, rows[1:]):
            e = 0.07 if r0 > 0.6 else 0.0
            q = [a.p(r0 * math.cos(t0), y0 + e, r0 * math.sin(t0)), a.p(r0 * 0.9 * math.cos((t0 + t1) / 2), y0 - e * 0.3, r0 * 0.9 * math.sin((t0 + t1) / 2)), a.p(r0 * math.cos(t1), y0 + e, r0 * math.sin(t1)), a.p(r1 * math.cos(t1), y1, r1 * math.sin(t1)), a.p(r1 * math.cos(t0), y1, r1 * math.sin(t0))]
            add(a.part, "ashlar", q, [unit(V3(math.cos((t0 + t1) / 2) * 0.5, 1, math.sin((t0 + t1) / 2) * 0.5))] * 5, [g, mul(g, 0.8), g, mul(g, 1.1), mul(g, 1.1)], [(0, 1, 4), (1, 2, 3), (1, 3, 4)])
        add(a.part, "ashlar", [a.p(0.62 * math.cos(t0), 2.01, 0.62 * math.sin(t0)), a.p(0.62 * math.cos(t1), 2.01, 0.62 * math.sin(t1)), a.p(0.0, 1.85, 0.0)], [-UP] * 3, [mul(g, 0.5)] * 3, [(0, 1, 2)])
    lathe(a.part, "ashlar", x, z, [(0.08, 2.22), (0.13, 2.28), (0.14, 2.36), (0.0, 2.5)], 8, g, smooth=True)


def shop_lattice():
    """1 x 1 of a shopfront's upright slats (x, y from its foot), facing +z at z = 0: the game stretches it."""
    a = At("Koshi")
    for k in range(8):
        box(a, "timber", (-0.5 + (k + 0.5) / 8, 0.5, 0.035), (0.055, 1.0, 0.05), mul(W, rnd.uniform(0.6, 0.85)))
    for y, h in ((0.02, 0.05), (0.35, 0.03), (0.68, 0.03), (0.98, 0.05)):
        box(a, "timber", (0, y, 0.05), (1.0, h, 0.07), mul(W, 0.75))


def plaster_lattice():
    """1 m of a storehouse's skirt, 0.95 high, facing +z at z = 0: dark tiles under raised diagonal plaster."""
    a = At("Namako")
    f = a.f
    quad(a.part, "paint", [a.p(-0.5, 0, 0.012), a.p(0.5, 0, 0.012), a.p(0.5, 0.95, 0.012), a.p(-0.5, 0.95, 0.012)], (0.035, 0.037, 0.045), n=V3(0, 0, 1))
    e = 0.5
    for i in range(-3, 4):
        for d in (-1, 1):
            p0, p1 = np.array((i * e - 2 * d, -2.0 + 0.475)), np.array((i * e + 2 * d, 2.0 + 0.475))
            t = p1 - p0
            lo, hi = 0.0, 1.0
            for ax, (mn, mx) in enumerate(((-0.5, 0.5), (0.0, 0.95))):
                ta, tb = sorted(((mn - p0[ax]) / t[ax], (mx - p0[ax]) / t[ax]))
                lo, hi = max(lo, ta), min(hi, tb)
            if hi - lo < 0.01:
                continue
            q0, q1 = p0 + t * lo, p0 + t * hi
            n = np.array((-t[1], t[0])) / np.hypot(*t) * 0.035
            for s in (-1, 1):       # a rounded bead: two slopes
                quad(a.part, "paint", [f.p(*(q0 + n * s), 0.014), f.p(*(q1 + n * s), 0.014), f.p(*q1, 0.045), f.p(*q0, 0.045)], [(0.5, 0.5, 0.48)] * 2 + [(0.85, 0.84, 0.8)] * 2, n=unit(V3(n[0] * s, n[1] * s, 0.03)))
    box(a, "paint", (0, 0.97, 0.03), (1.0, 0.07, 0.08), (0.85, 0.84, 0.8))


if __name__ == "__main__":
    for make in (kawara, eave_tiles, ridges, bracket, column, lattice_door, railing, coping, stone_lantern, shop_lattice, plaster_lattice):
        make()
    finish(OUT, lambda chunk, slot, v, n, c: c, [], {"ashlar": 0.5, "paint": 0.6, "timber": 0.6, "glaze": 0.6}, origins)
