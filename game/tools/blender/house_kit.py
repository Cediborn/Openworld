"""The parts that dress Brickton's houses close up, modelled in Blender for
scripts/house_kit.gd.

    python house_kit.py            (bpy from pip, or: blender -b -P house_kit.py)

Writes assets/sites/house_kit.glb: roof courses (clay tiles, slates, thatch),
ridges, footing stones and their ledge, a worn beam, the window with its shutter
and flower box, the door leaf with its hood, the chimney and a step. The houses
come in 28 sizes, so the game lays these parts over each plain house
(Village._house, which is also what you see from far away).

Every piece has its own origin, given with it below; house_kit.gd repeats the
few measurements it needs. The shapes are stonework.py's.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import stonework
from stonework import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/sites/house_kit.glb")

CLAY = (0.43, 0.155, 0.075)
STRAW = (0.40, 0.30, 0.175)
GREY = (0.66, 0.65, 0.62)          # footing stones
BEAM = (0.80, 0.74, 0.66)
DOOR = (0.86, 0.62, 0.42)
WHITE_PAINT = (1.0, 1.0, 1.0)      # shutters: the game tints them
COURSE = {"Tile": 0.34, "Slate": 0.30, "Thatch": 0.9}      # metres up the slope per course

origins = {}

class At:
    """A flat frame at a piece's own spot: x along, y up, z out."""
    def __init__(self, name):
        origins[name] = (len(origins) * 12.0, 0.0, 0.0)
        self.part = (name, "near")
        self.o = np.array(origins[name])
        self.f = Flat("+z", 0.0)
        self.f.O = self.o.copy()

    def p(self, x, y, z):
        return self.o + V3(x, y, z)


# ---------- Roof courses: 1 m along the ridge (x), their lower edge at z = 0, up the slope to -z, y out of the roof ----------

def tiles():
    """Clay pantiles: rounded, each a little off its neighbours."""
    for k in range(3):
        a = At("Tile%d" % k)
        n, l = 4, COURSE["Tile"] + 0.06
        for i in range(n):
            x0, w = -0.5 + i / n, 1.0 / n
            lift, slip = rnd.uniform(0.0, 0.016), rnd.uniform(-0.018, 0.018)
            c = mul(CLAY, rnd.uniform(0.72, 1.2))
            if rnd.random() < 0.15:
                c = mix(c, (0.23, 0.19, 0.12), 0.45)      # a mossed one
            arc = [(0.0, 0.012), (0.2, 0.075), (0.5, 0.098), (0.78, 0.07), (1.0, 0.012)]
            pts, ns, cs = [], [], []
            for z, hh, t in ((slip + 0.03, 0.022 + lift, 1.12), (slip + 0.03 - l, 0.0, 0.5)):
                for u, h in arc:
                    pts.append(a.p(x0 + u * w, h + hh, z))
                    ns.append(unit(V3((u - 0.5) * 1.7, 1.0, 0.12)))
                    cs.append(mul(c, t * (0.62 + 0.38 * (h / 0.098))))
            add(a.part, "paint", pts, ns, cs, [(j, j + 1, j + 6, j + 5) for j in range(4)])
            lip = [a.p(x0 + u * w, h + 0.022 + lift, slip + 0.03) for u, h in arc] + [a.p(x0 + u * w, max(h - 0.03, 0.0) + 0.004 + lift, slip + 0.03) for u, h in arc]
            add(a.part, "paint", lip, [V3(0, -0.1, 1)] * 10, [mul(c, 0.8)] * 5 + [mul(c, 0.35)] * 5, [(j, j + 1, j + 6, j + 5) for j in range(4)])


def slate_course():
    for k in range(3):
        a = At("Slate%d" % k)
        n, l = 4, COURSE["Slate"] + 0.1
        for i in range(n):
            x0, x1 = -0.5 + i / n + 0.004, -0.5 + (i + 1) / n - 0.004
            s, lift = rnd.uniform(-0.02, 0.02), rnd.uniform(0.0, 0.01)
            t = rnd.uniform(0.78, 1.0)
            c = mul(rnd.choice([(0.92, 0.96, 1.0), (1.0, 1.0, 1.0), (0.88, 0.94, 0.95), (1.0, 0.95, 0.9)]), t)
            q = [a.p(x0, 0.034 + lift, 0.03 + s), a.p(x1, 0.034 + lift, 0.03 + s + rnd.uniform(-0.008, 0.008)), a.p(x1, 0.006, 0.03 - l), a.p(x0, 0.006, 0.03 - l)]
            u0 = rnd.random() * 3
            uv = [(u0 + x0, 0), (u0 + x1, 0), (u0 + x1, l), (u0 + x0, l)]
            quad(a.part, "slate", q, [c, c, mul(c, 0.8), mul(c, 0.8)], uv, V3(0, 1, 0))
            quad(a.part, "slate", [a.p(x0, 0.0, 0.03 + s), a.p(x1, 0.0, 0.03 + s), q[1], q[0]], mul(c, 0.6), [(0, 0)] * 4, V3(0, 0, 1))


def thatch_course():
    """Combed straw: a thick rounded course with a ragged edge."""
    for k in range(3):
        a = At("Thatch%d" % k)
        n, l = 12, COURSE["Thatch"] + 0.16
        rows = ((0.05, 0.0, 0.62), (0.07, 0.05, 0.95), (0.0, 0.10, 1.08), (-0.35, 0.09, 1.0), (-l, 0.03, 0.9))
        pts, ns, cs = [], [], []
        rag = [rnd.uniform(-0.04, 0.04) for _ in range(n + 1)]
        rag[0] = rag[-1] = 0.0
        shade = [rnd.uniform(0.82, 1.1) for _ in range(n + 1)]
        shade[-1] = shade[0] = 0.95
        for j, (z, y, t) in enumerate(rows):
            for i in range(n + 1):
                r_ = rag[i] * (1.0 if j < 3 else 0.2)
                pts.append(a.p(-0.5 + i / n, y + abs(r_) * 0.3, z + r_))
                ns.append(unit(V3((shade[i] - 0.95) * 1.2, [0.0, 0.5, 1.0, 1.0, 1.0][j], [1.0, 0.8, 0.3, 0.05, 0.05][j])))
                cs.append(mul(STRAW, t * shade[i]))
        add(a.part, "straw", pts, ns, cs, [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(4) for i in range(n)])


def ridges():
    """Half-round ridge tiles, 0.5 m each along z, sitting astride the ridge at y = 0."""
    for name, slot, c in (("RidgeTile", "paint", CLAY), ("RidgeSlate", "metal", mul(LEAD, 1.5)), ("RidgeThatch", "straw", mul(STRAW, 0.9))):
        a = At(name)
        r = 0.24 if name == "RidgeThatch" else 0.16
        n = 6
        for z0, z1, g in ((-0.27, 0.24, 0.0), (0.2, 0.27, 0.018)):      # the tile and its collar
            if g and name == "RidgeThatch":
                continue
            pts, ns, cs = [], [], []
            for z in (z0, z1):
                for k in range(n + 1):
                    t = math.pi * (k / n) * 1.16 - math.pi * 0.08
                    d = V3(math.cos(t), math.sin(t), 0)
                    pts.append(a.p(0, 0.0, z) + d * (r + g))
                    ns.append(d)
                    cs.append(mul(c, (0.7 + 0.35 * max(0.0, math.sin(t))) * (1.05 if z == z1 else 0.85)))
            add(a.part, slot, pts, ns, cs, [(k, k + 1, n + k + 2, n + k + 1) for k in range(n)])
            for z, s in ((z0, -1), (z1, 1)):
                ring = [a.p(0, 0.0, z) + V3(math.cos(math.pi * k / n), math.sin(math.pi * k / n), 0) * (r + g) for k in range(n + 1)]
                add(a.part, slot, ring, [V3(0, 0, s)] * (n + 1), [mul(c, 0.5)] * (n + 1), [tuple(range(n + 1))])


# ---------- Walls ----------

def footing():
    """1 m of footing: x along the wall, its face at z = 0, its top at y = 0, down to -1.1."""
    for k in range(3):
        a = At("Foot%d" % k)
        stones(a.part, a.f, -0.5, 0.5, -1.1, -0.02, course=0.27, length=0.44, base=GREY, proud=0.055, vary=0.8)
    a = At("FootTop")       # the ledge the wall stands back from: worn slabs
    for x0, x1 in ((-0.5, -0.02), (-0.02, 0.5)):
        block(a.part, "ashlar", a.p((x0 + x1) / 2, 0.005, -0.07), (x1 - x0 - 0.012, 0.09, 0.32), mul(GREY, rnd.uniform(1.1, 1.35)), b=0.028)
    a = At("FootCorner")
    y = -1.1
    while y < -0.05:
        h = min(rnd.uniform(0.24, 0.32), -0.02 - y)
        s = rnd.uniform(0.2, 0.3)
        block(a.part, "ashlar", a.p(0.06 - s / 2, y + h / 2, 0.06 - (0.5 - s) / 2), (s, h - 0.012, 0.5 - s), mul(GREY, rnd.uniform(1.0, 1.3)), b=0.025)
        y += h


def beam_unit():
    """A worn baulk filling a 1 m cube, scaled by the game: hewn, not sawn, so its faces wander."""
    a = At("Beam")
    n = 3
    for ax in range(3):
        o = [k for k in range(3) if k != ax]
        for sg in (-1, 1):
            pts, ns, cs = [], [], []
            for j in range(3):
                for i in range(n + 1):
                    p = np.zeros(3)
                    u, v = i / n * 2 - 1, j - 1.0
                    p[ax] = sg * (0.5 - (0.035 if j != 1 or i in (0, n) else 0.0) + 0.012 * math.sin(i * 4.1 + ax * 1.7 + sg))
                    p[o[0]], p[o[1]] = u * 0.5, v * 0.5
                    q = np.zeros(3)
                    q[ax] = sg      # (straight out: MultiMesh stretches normals along with the beam)
                    pts.append(a.o + p)
                    ns.append(q)
                    cs.append(mul(BEAM, (0.78 if j != 1 else 1.0) * rnd.uniform(0.86, 1.08)))
            w = n + 1
            add(a.part, "timber", pts, ns, cs, [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(2) for i in range(n)])


def window():
    """Origin: the middle of the opening (0.9 x 1.1) on the wall's face, +z outwards."""
    a = At("Window")
    f, part = a.f, a.part
    w, h = 0.45, 0.55
    for s in (-1, 1):
        pad(part, "timber", f, rect(*sorted((s * (w - 0.02), s * (w + 0.12)))[:1], -h - 0.06, sorted((s * (w - 0.02), s * (w + 0.12)))[1], h + 0.06), 0.0, 0.15, 0.02, mul(BEAM, rnd.uniform(0.85, 1.0)), mul(BEAM, 0.5))
    pad(part, "timber", f, rect(-w - 0.16, h - 0.01, w + 0.16, h + 0.15), 0.0, 0.18, 0.025, BEAM, mul(BEAM, 0.5))
    mould(part, "timber", f, -w - 0.17, w + 0.17, [(0.0, -h - 0.16), (0.2, -h - 0.13), (0.24, -h - 0.04), (0.0, -h + 0.01)], mul(BEAM, 0.95))
    pad(part, "timber", f, rect(-0.04, -h, 0.04, h), 0.06, 0.135, 0.012, BEAM, mul(BEAM, 0.5))
    pad(part, "timber", f, rect(-w, 0.12, w, 0.19), 0.06, 0.13, 0.012, BEAM, mul(BEAM, 0.5))
    for s in (-1, 1):       # each casement: a thin sash and leaded diamonds
        x0, x1 = sorted((s * 0.04, s * w))
        for q in (rect(x0, -h, x0 + 0.035, h), rect(x1 - 0.035, -h, x1, h), rect(x0, -h, x1, -h + 0.035), rect(x0, h - 0.035, x1, h)):
            pad(part, "timber", f, q, 0.06, 0.1, 0.008, mul(BEAM, 0.8), mul(BEAM, 0.4))
        cx = (x0 + x1) / 2
        for i in range(-3, 4):
            for d in (-1, 1):
                p0, p1 = np.array((cx + i * 0.16 - d * 0.6, -0.6 * 1.25)), np.array((cx + i * 0.16 + d * 0.6, 0.6 * 1.25))
                t = p1 - p0     # clip to the casement
                lo, hi = 0.0, 1.0
                for ax, (mn, mx) in enumerate(((x0 + 0.03, x1 - 0.03), (-h + 0.03, h - 0.03))):
                    ta, tb = sorted(((mn - p0[ax]) / t[ax], (mx - p0[ax]) / t[ax]))
                    lo, hi = max(lo, ta), min(hi, tb)
                if hi - lo < 0.03:
                    continue
                q0, q1 = p0 + t * lo, p0 + t * hi
                n_ = np.array((-t[1], t[0])) / np.hypot(*t) * 0.007
                quad(part, "metal", [f.p(*(q0 - n_), 0.068), f.p(*(q1 - n_), 0.068), f.p(*(q1 + n_), 0.068), f.p(*(q0 + n_), 0.068)], LEAD, n=V3(0, 0, 1))


def shutter():
    """Origin: its own middle; 0.46 x 1.12, planks on ledges with strap hinges."""
    a = At("Shutter")
    for z in (-1, 1):
        f = Flat("+z" if z > 0 else "-z", 0.0)
        f.O = a.o.copy()
        xs = [-0.245, -0.12, 0.005, 0.125, 0.245]
        for x0, x1 in zip(xs, xs[1:]):
            pad(a.part, "paint", f, rect(x0, -0.575 + rnd.uniform(0, 0.012), x1, 0.575 - rnd.uniform(0, 0.012)), 0.0, 0.034, 0.008, mul(WHITE_PAINT, rnd.uniform(0.72, 1.0)), (0.3, 0.3, 0.3))
        for y in (-0.4, 0.4):
            pad(a.part, "paint", f, rect(-0.235, y - 0.05, 0.235, y + 0.05), 0.03, 0.058, 0.012, (0.85, 0.85, 0.85), (0.35, 0.35, 0.35))
            if z > 0:
                pad(a.part, "metal", f, rect(-0.24, y - 0.016, 0.16, y + 0.016), 0.055, 0.067, 0.006, IRON)


def flower_box():
    """Origin as the window's."""
    a = At("FlowerBox")
    block(a.part, "timber", a.p(0, -0.79, 0.2), (0.98, 0.22, 0.27), mul(BEAM, 0.8), b=0.02)
    for x in (-0.36, 0.36):
        block(a.part, "timber", a.p(x, -0.92, 0.12), (0.06, 0.16, 0.2), mul(BEAM, 0.65), b=0.012)
    for k in range(46):     # leaves
        p = a.p(rnd.uniform(-0.5, 0.5), -0.68 + rnd.uniform(0, 0.09), 0.2 + rnd.uniform(-0.11, 0.15))
        d = unit(V3(rnd.uniform(-1, 1), rnd.uniform(0.3, 1.2), rnd.uniform(-0.5, 1.2)))
        s = unit(np.cross(d, V3(rnd.random(), 0.2, rnd.random()))) * rnd.uniform(0.025, 0.045)
        l = rnd.uniform(0.09, 0.17)
        c = mul((0.12, 0.23, 0.06), rnd.uniform(0.7, 1.5))
        n_ = unit(np.cross(s, d))
        n_ = n_ if n_[1] + n_[2] > 0 else -n_
        for sg in (1, -1):
            add(a.part, "paint", [p, p + d * l * 0.5 - s, p + d * l, p + d * l * 0.5 + s], [unit(n_ + UP * 0.5) * 1.0] * 4 if sg > 0 else [unit(-n_ + UP * 0.5)] * 4, [mul(c, 0.5), c, mul(c, 1.3), c], [(0, 1, 2, 3)])
    for k in range(17):
        p = a.p(rnd.uniform(-0.48, 0.48), -0.55 + rnd.uniform(-0.05, 0.1), 0.24 + rnd.uniform(-0.1, 0.14))
        c = rnd.choice([(0.72, 0.06, 0.08), (0.85, 0.5, 0.08), (0.85, 0.82, 0.8), (0.42, 0.14, 0.55), (0.8, 0.25, 0.36)])
        nn = unit(V3(rnd.uniform(-0.4, 0.4), 0.8, 0.7))
        u_ = unit(np.cross(nn, V3(1, 0, 0.2)))
        v_ = np.cross(nn, u_)
        r_ = rnd.uniform(0.032, 0.052)
        ring = [p + (u_ * math.cos(math.tau * i / 6) + v_ * math.sin(math.tau * i / 6)) * r_ * (1.0 if i % 2 else 0.72) + nn * (0.012 if i % 2 else 0.0) for i in range(6)]
        add(a.part, "paint", [p + nn * 0.014] + ring, [nn] * 7, [mul(c, 0.5)] + [c] * 6, [(0, 1 + i, 1 + (i + 1) % 6) for i in range(6)])


def door():
    """Origin: the hinge's foot (Village._door); the leaf runs along +x, 1.17 x 2.21, both faces planked."""
    a = At("Door")
    w, h = 1.17, 2.21
    for z in (-1, 1):
        f = Flat("+z" if z > 0 else "-z", 0.0)
        f.O = a.o.copy()
        for k in range(6):
            x0, x1 = w * k / 6, w * (k + 1) / 6
            q = rect(x0, 0.01, x1, h - 0.01) if z > 0 else rect(-x1, 0.01, -x0, h - 0.01)
            c = mul(DOOR, rnd.uniform(0.72, 1.06))
            pad(a.part, "timber", f, q, 0.0, 0.062, 0.012, c, mul(c, 0.4))
        for y in (0.45, h - 0.46):
            q = rect(0.02, y - 0.045, w * 0.86, y + 0.045) if z > 0 else rect(-w * 0.86, y - 0.045, -0.02, y + 0.045)
            pad(a.part, "metal", f, q, 0.055, 0.076, 0.01, IRON)
            for k in range(5):
                x = (0.12 + 0.2 * k) * z
                pad(a.part, "metal", f, rect(x - 0.02, y - 0.02, x + 0.02, y + 0.02), 0.07, 0.092, 0.012, mul(IRON, 1.5))
        c = (w - 0.15) * z
        for k in range(10):      # a ring handle on its plate
            t0, t1 = math.tau * k / 10, math.tau * (k + 1) / 10
            pad(a.part, "metal", f, [(c + 0.055 * math.cos(t0), 1.02 + 0.055 * math.sin(t0)), (c + 0.08 * math.cos(t0), 1.02 + 0.08 * math.sin(t0)), (c + 0.08 * math.cos(t1), 1.02 + 0.08 * math.sin(t1)), (c + 0.055 * math.cos(t1), 1.02 + 0.055 * math.sin(t1))], 0.07, 0.1, 0.006, mul(IRON, 1.6))
        pad(a.part, "metal", f, rect(c - 0.05, 1.03, c + 0.05, 1.15), 0.055, 0.08, 0.01, IRON)


def door_frame():
    """Origin: the middle of the threshold on the wall's outer face, at floor level; +z outwards."""
    a = At("DoorFrame")
    f = a.f
    for s in (-1, 1):
        x = sorted((s * 0.585, s * 0.78))
        pad(a.part, "timber", f, rect(x[0], -0.02, x[1], 2.3), -0.1, 0.16, 0.025, BEAM, mul(BEAM, 0.5))
    pad(a.part, "timber", f, [(-0.86, 2.2), (0.86, 2.2), (0.8, 2.47), (-0.8, 2.47)], -0.1, 0.18, 0.03, BEAM, mul(BEAM, 0.5))
    block(a.part, "ashlar", a.p(0, -0.02, 0.06), (1.5, 0.09, 0.5), mul(GREY, 1.3), b=0.03)


def hood():
    """A little tiled roof on brackets over the door. Origin: the wall's outer face above the door's middle, at floor level."""
    a = At("Hood")
    y0, reach, half, rise = 2.62, 0.95, 1.05, 0.62
    for s in (-1, 1):
        x = s * 0.82
        block(a.part, "timber", a.p(x, y0 - 0.32, 0.07), (0.13, 0.86, 0.13), BEAM, b=0.015)
        block(a.part, "timber", a.p(x, y0 + 0.02, reach / 2), (0.12, 0.13, reach), BEAM, b=0.015)
        t = unit(V3(0, 0.62, 0.62))
        block(a.part, "timber", a.p(x, y0 - 0.32, 0.36), (0.1, 0.1, 0.84), mul(BEAM, 0.85), axes=(V3(1, 0, 0), np.cross(t, V3(1, 0, 0)), t), b=0.015)
        # its slope: boards under, tiles over
        d = unit(V3(s * half, -rise, 0))
        nn = unit(V3(s * rise, half, 0))
        l = math.hypot(half, rise)
        e = a.p(0, y0 + 0.1 + rise, reach / 2 + 0.02)
        block(a.part, "timber", e + d * l / 2, (l, 0.05, reach + 0.12), mul(BEAM, 0.7), axes=(d, nn, np.cross(d, nn)), b=0.01)
        rows, cols = 4, 4
        for j in range(rows):
            for i in range(cols):
                z0 = -reach / 2 - 0.08 + (reach + 0.16) * i / cols
                z1 = z0 + (reach + 0.16) / cols
                t1 = l * (j + 1) / rows + 0.04
                t0 = l * j / rows - 0.03
                c = mul(CLAY, rnd.uniform(0.72, 1.2))
                pts, ns, cs = [], [], []
                for tt, up, k_ in ((t1, 0.055, 1.1), (max(t0, 0.0), 0.03, 0.5)):
                    for u, h in ((0.0, 0.01), (0.25, 0.055), (0.5, 0.07), (0.75, 0.055), (1.0, 0.01)):
                        pts.append(e + d * tt + nn * (up + h) + V3(0, 0, z0 + (z1 - z0) * u))
                        ns.append(unit(nn + V3(0, 0, (u - 0.5) * 1.6)))
                        cs.append(mul(c, k_ * (0.62 + 0.38 * h / 0.07)))
                add(a.part, "paint", pts, ns, cs, [(q, q + 1, q + 6, q + 5) for q in range(4)])
                lip = pts[:5] + [p - nn * 0.04 for p in pts[:5]]
                add(a.part, "paint", lip, [d] * 10, [mul(c, 0.75)] * 5 + [mul(c, 0.3)] * 5, [(q, q + 1, q + 6, q + 5) for q in range(4)])
    for k in range(3):      # its ridge
        z = reach / 2 + 0.02 + (k - 1) * (reach + 0.1) / 3
        lathe_z(a.part, "paint", a.p(0, y0 + 0.13 + rise, z), 0.11, (reach + 0.1) / 3 * 0.53, mul(CLAY, rnd.uniform(0.85, 1.1)))
    tri = [a.p(-half + 0.12, y0 + 0.08, reach - 0.02), a.p(half - 0.12, y0 + 0.08, reach - 0.02), a.p(0, y0 + 0.02 + rise, reach - 0.02)]
    add(a.part, "timber", tri, [V3(0, 0, 1)] * 3, [mul(BEAM, 0.75)] * 3, [(0, 1, 2)])


def lathe_z(part, slot, c, r, half, col):
    """A half-round bar along z."""
    n = 5
    pts, ns, cs = [], [], []
    for z in (-half, half):
        for k in range(n + 1):
            d = V3(math.cos(math.pi * k / n), math.sin(math.pi * k / n), 0)
            pts.append(c + d * r + V3(0, 0, z))
            ns.append(d)
            cs.append(mul(col, 0.6 + 0.45 * d[1]))
    add(part, slot, pts, ns, cs, [(k, k + 1, n + k + 2, n + k + 1) for k in range(n)])
    for z, s in ((-half, -1), (half, 1)):
        add(part, slot, [c + V3(math.cos(math.pi * k / n), math.sin(math.pi * k / n), 0) * r + V3(0, 0, z) for k in range(n + 1)], [V3(0, 0, s)] * (n + 1), [mul(col, 0.5)] * (n + 1), [tuple(range(n + 1))])


def chimney():
    """Origin: the middle of the plain stack (0.7 x 2.2 x 0.7)."""
    a = At("Chimney")
    for face in ("+z", "-z", "+x", "-x"):
        f = Flat(face, 0.36)
        f.O = f.O + a.o
        stones(a.part, f, -0.36, 0.36, -1.15, 0.98, course=0.23, length=0.36, quoins=(True, True), base=GREY, proud=0.05, vary=0.9)
        mould(a.part, "ashlar", f, -0.5, 0.5, [(0.0, 0.95), (0.1, 0.99), (0.15, 1.08), (0.15, 1.18), (-0.4, 1.25)], mul(GREY, 1.35), False)
    for s in (-0.16, 0.16):
        lathe(a.part, "paint", a.o[0] + s, 0.0, [(0.115, 1.2), (0.095, 1.5), (0.125, 1.53), (0.125, 1.6), (0.08, 1.6), (0.07, 1.3)], 9, mul(CLAY, 0.9))


def slab():
    """A worn stone slab filling a 1 m cube, scaled by the game (steps)."""
    a = At("Slab")
    block(a.part, "ashlar", a.p(0, 0, 0), (1.0, 1.0, 1.0), mul(GREY, 1.25), b=0.05)


def graves():
    """Headstones, their foot at the origin: a round-headed one with a cross, and a shouldered one."""
    for k in range(2):
        a = At("Grave%d" % k)
        w, h, t = (0.33, 0.95, 0.07) if k == 0 else (0.36, 0.85, 0.08)
        if k == 0:
            out = [(-w, -0.3), (w, -0.3), (w, h - w)] + [(w * math.cos(q), h - w + w * math.sin(q)) for q in [math.pi * i / 10 for i in range(1, 10)]] + [(-w, h - w)]
        else:
            out = [(-w, -0.3), (w, -0.3), (w, h - 0.2), (w - 0.09, h - 0.2), (w - 0.09, h - 0.1), (0.14, h - 0.06), (0, h + 0.04), (-0.14, h - 0.06), (-w + 0.09, h - 0.1), (-w + 0.09, h - 0.2), (-w, h - 0.2)]
        c = mul(GREY, 1.1 if k == 0 else 0.85)
        for s in (-1, 1):
            for e, d, f_ in ((1.0, t, 0.55), (0.93, t + 0.02, 1.0)):     # the face stands a little proud of its worn edge
                add(a.part, "ashlar", [a.p(x * e, y * e, s * d) for x, y in out], [V3(0, 0, s)] * len(out), [mul(c, f_)] * len(out), [tuple(range(len(out)))])
        for (x0, y0), (x1, y1) in zip(out, out[1:] + out[:1]):
            quad(a.part, "ashlar", [a.p(x0, y0, t), a.p(x1, y1, t), a.p(x1, y1, -t), a.p(x0, y0, -t)], mul(c, 0.75), n=unit(V3(y1 - y0, x0 - x1, 0)))
        if k == 0:
            block(a.part, "ashlar", a.p(0, 0.52, t + 0.02), (0.07, 0.42, 0.05), mul(c, 1.2), b=0.012)
            block(a.part, "ashlar", a.p(0, 0.6, t + 0.02), (0.27, 0.07, 0.05), mul(c, 1.2), b=0.012)
        else:
            for j in range(3):
                block(a.part, "ashlar", a.p(0, 0.56 - j * 0.11, t + 0.015), (0.42 - 0.08 * j, 0.03, 0.02), mul(c, 0.4), b=0.004)


def weather(chunk, slot, v, n, c):
    if slot != "ashlar" or not chunk.startswith(("Foot", "Grave")):
        return c
    damp = 1 - (step(-0.9, -0.2, v[:, 1]) if chunk.startswith("Foot") else step(0.0, 0.7, v[:, 1]))
    return c * (1 - damp[:, None] * 0.5) + c * np.array((0.5, 0.58, 0.36)) * damp[:, None] * 0.5


if __name__ == "__main__":
    for make in (tiles, slate_course, thatch_course, ridges, footing, beam_unit, window, shutter, flower_box, door, door_frame, hood, chimney, slab, graves):
        make()
    finish(OUT, weather, [], {"ashlar": 0.5, "paint": 0.7, "timber": 0.6, "slate": 0.8, "straw": 0.7}, origins)
