"""Valcourt Palace's stonework, modelled in Blender for scripts/palace.gd.

    python valcourt.py            (bpy from pip, or: blender -b -P valcourt.py)

Writes assets/sites/valcourt.glb: a French Second Empire palace in fine cream
ashlar. A banded ground storey, tall windows under pediments between pilasters,
bracketed cornices, slate mansards with stone dormers and iron cresting, three
pavilions, a columned portico with its balcony, the forecourt arcade, the rear
wing and the fountain. Colliders, rooms, the conservatory, the fence and the
gardens stay in palace.gd, whose measurements are repeated below: change both.

The shapes are stonework.py's, shared with swanmere.py (the conventions are there).
Local space: +z faces the forecourt; y = 0 is the floor, the ground is at -0.6.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import stonework
from stonework import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/sites/valcourt.glb")

# ---- palace.gd's measurements ----
MW, MD = 68.0, 18.0
PH1, PH2 = 5.5, 5.0
WING = (14.0, -49.0, 26.0, -9.0)        # x0, z0, x1, z1
WH1, WH2 = 4.5, 3.4
ARC_C, ARC_R = (0.0, 22.0), 24.0
GROUND = -0.6
HW, HD = MW / 2, MD / 2
FACE = HD + T / 2                       # the outside of the long walls
PROUD = 0.4                             # how far the pavilions stand forward (palace.gd has their colliders)
PAVS = [(0.0, 8.0, 8.5), (-28.0, 6.0, 7.0), (28.0, 6.0, 7.0)]     # centre x, half width, roof height
TOP = PH1 + PH2                         # the cornice

CREAM_STONE = (0.95, 0.92, 0.86)
BAND = (0.90, 0.86, 0.78)
SHADE = (0.80, 0.76, 0.68)
SASH = (0.86, 0.86, 0.83)
FAR = (1.0, 1.0, 1.0)
ROOF = (0.62, 0.64, 0.68)


# ---------- Classical details ----------

def ashlar(part, f, u0, u1, v0, v1, holes=(), quoins=(False, False)):
    """Fine-jointed cream ashlar."""
    stones(part, f, u0, u1, v0, v1, holes, course=0.52, length=1.15, quoins=quoins, base=mul(CREAM_STONE, 0.97), proud=0.016, vary=0.3)


def banded(part, f, u0, u1, v0, v1, holes=()):
    """The rusticated ground storey: deep-jointed courses of long blocks."""
    stones(part, f, u0, u1, v0, v1, holes, course=0.62, length=1.6, base=BAND, proud=0.075, vary=0.3)


def pilaster(part, f, u, v0, h, w=0.56, d=0.16):
    """A panelled pilaster with a moulded base and a leafy capital."""
    pad(part, "ashlar", f, rect(u - w / 2 - 0.1, v0, u + w / 2 + 0.1, v0 + 0.26), 0.0, d + 0.1, 0.02, PALE)
    pad(part, "ashlar", f, rect(u - w / 2 - 0.05, v0 + 0.26, u + w / 2 + 0.05, v0 + 0.4), 0.0, d + 0.05, 0.03, PALE)
    s0, s1 = v0 + 0.4, v0 + h - 0.62
    pad(part, "ashlar", f, rect(u - w / 2, s0, u + w / 2, s1), 0.0, d, 0.02, CREAM_STONE)
    pad(part, "ashlar", f, rect(u - w / 2 + 0.11, s0 + 0.14, u + w / 2 - 0.11, s1 - 0.14), d - 0.001, d + 0.03, 0.03, PALE, SHADE)
    capital(part, f, u, s1, w, d)


def capital(part, f, u, v, w, d):
    c = v
    pad(part, "ashlar", f, rect(u - w / 2 - 0.03, c, u + w / 2 + 0.03, c + 0.07), 0.0, d + 0.05, 0.015, PALE)
    for k in range(3):      # leaves curling out of the bell
        x = u + (k - 1) * w * 0.34
        pad(part, "ashlar", f, [(x - w * 0.15, c + 0.07), (x + w * 0.15, c + 0.07), (x + w * 0.2, c + 0.36), (x - w * 0.2, c + 0.36)], 0.0, d + 0.10, 0.035, PALE, SHADE)
    for s in (-1, 1):       # volutes
        n = 8
        ring = [(u + s * w * 0.42 + 0.1 * math.cos(math.tau * k / n), c + 0.42 + 0.1 * math.sin(math.tau * k / n)) for k in range(n)]
        for k in range(0, n, 2):
            pad(part, "ashlar", f, [(u + s * w * 0.42, c + 0.42), ring[k], ring[(k + 1) % n], ring[(k + 2) % n]], 0.0, d + 0.16, 0.012, PALE, SHADE)
    pad(part, "ashlar", f, rect(u - w / 2 - 0.12, c + 0.5, u + w / 2 + 0.12, c + 0.62), 0.0, d + 0.14, 0.02, PALE)


def sashes(part, f, u0, u1, v0, v1, d, through, rows=4, cols=2, head=None):
    """Tall white-painted French windows with small panes. head: (springing, points) of an arched top."""
    def top(u):
        if not head:
            return v1
        vs, pts = head
        c = (u0 + u1) / 2
        for (a, x), (b, y) in zip(pts, pts[1:]):
            if c + a - 1e-6 <= u <= c + b + 1e-6:
                return vs + x + (y - x) * (u - c - a) / (b - a)
        return vs
    us = [u0 + (u1 - u0) * k / 8 for k in range(9)] if head else [u0, u1]
    for a, b in zip(us, us[1:]):
        q = [f.p(a, v0, d), f.p(b, v0, d), f.p(b, top(b), d), f.p(a, top(a), d)]
        quad(part, "glass", q, WHITE)
        if through:
            quad(part, "day", [q[1], q[0], q[3], q[2]], WHITE)
    w = u1 - u0
    def bar(a, b, v_a, v_b, t):
        pad(part, "paint", f, rect(a, v_a, b, v_b), d + 0.004, d + t, 0.008, SASH)
        if through:
            x = [f.p(b, v_a, d - t), f.p(a, v_a, d - t), f.p(a, v_b, d - t), f.p(b, v_b, d - t)]
            quad(part, "paint", x, SASH, n=-f.axes((a + b) / 2)[1])
    bar(u0, u0 + 0.06, v0, top(u0 + 0.06), 0.07)
    bar(u1 - 0.06, u1, v0, top(u1 - 0.06), 0.07)
    bar(u0 + w / 2 - 0.055, u0 + w / 2 + 0.055, v0, top(u0 + w / 2), 0.08)
    for k in range(cols * 2):
        if k and k != cols:
            u = u0 + w * k / (cols * 2)
            bar(u - 0.016, u + 0.016, v0, top(u), 0.045)
    for k in range(rows + 1):
        v = v0 + (v1 - v0) * k / rows
        t = 0.07 if k == 0 else (0.05 if k == rows - 1 else 0.018)
        if k == rows:
            if not head:
                bar(u0, u1, v1 - 0.07, v1, 0.07)
            continue
        a, b = u0, u1
        if head and v > head[0]:
            inside = [u0 + w * i / 40 for i in range(41) if top(u0 + w * i / 40) > v]
            a, b = inside[0], inside[-1]
        bar(a, b, v, v + t * 2, 0.06 if t > 0.03 else 0.04)


def window(part, far, f, u, v0, w, h, style, through=True, deep=0.3, inner=T):
    """A dressed window: architrave, sill on brackets, and its crown.
    style: 'key' (arched, keystoned), 'tri', 'seg' (pediments) or 'flat'."""
    u0, u1, v1 = u - w / 2, u + w / 2, v0 + h
    head = None
    if style == "key":
        rise = 0.36
        pts = arch("round", w / 2, rise, 8)
        head = (v1 - rise, pts)
        arch_fill(part, "ashlar", f, u, v1 - rise, pts, v1, 0.05, PALE, 0.05 + deep)
        voussoirs(part, f, u, v1 - rise, pts, 0.36, 0.0, 0.13, PALE, True)
        if through:
            for (a, x), (b, y) in zip(pts, pts[1:]):
                quad(part, "ashlar", [f.p(u + b, v1 - rise + y, -deep - 0.02), f.p(u + a, v1 - rise + x, -deep - 0.02), f.p(u + a, v1, -deep - 0.02), f.p(u + b, v1, -deep - 0.02)], PALE)
        jamb_top = v1 - rise
    else:
        jamb_top = v1
        pad(part, "ashlar", f, rect(u0 - 0.2, v1, u1 + 0.2, v1 + 0.2), 0.0, 0.11, 0.02, PALE)
        mould(part, "ashlar", f, u0 - 0.36, u1 + 0.36, [(0.0, v1 + 0.2), (0.12, v1 + 0.24), (0.26, v1 + 0.36), (0.28, v1 + 0.44), (0.0, v1 + 0.48)], PALE)
        for s in (-1, 1):   # consoles under the cornice
            x = u + s * (w / 2 + 0.2)
            pad(part, "ashlar", f, [(x - 0.07, v1 - 0.34), (x + 0.07, v1 - 0.34), (x + 0.09, v1 + 0.24), (x - 0.09, v1 + 0.24)], 0.0, 0.19, 0.03, PALE, SHADE)
        b = v1 + 0.46
        l = w / 2 + 0.38
        if style == "tri":
            crown = [(-l, 0.0), (0.0, l * 0.46), (l, 0.0)]
        elif style == "seg":
            crown = [(l * math.cos(math.pi * (1 - k / 8)), l * 0.44 * math.sin(math.pi * k / 8)) for k in range(9)]
        else:
            crown = None
        if crown:
            add(part, "ashlar", [f.p(u + x, b + y, 0.08) for x, y in crown], [f.N] * len(crown), [SHADE] * len(crown), [tuple(range(len(crown)))])
            for (xa, ya), (xb, yb) in zip(crown, crown[1:]):
                t = np.array((xb - xa, yb - ya))
                nn = np.array((-t[1], t[0])) / np.hypot(*t) * 0.12
                pad(part, "ashlar", f, [(u + xa, b + ya), (u + xb, b + yb), (u + xb + nn[0], b + yb + nn[1]), (u + xa + nn[0], b + ya + nn[1])], 0.0, 0.3, 0.02, PALE)
                top = [f.p(u + xa + nn[0], b + ya + nn[1], 0), f.p(u + xa + nn[0], b + ya + nn[1], 0.29), f.p(u + xb + nn[0], b + yb + nn[1], 0.29), f.p(u + xb + nn[0], b + yb + nn[1], 0)]
                quad(part, "ashlar", top, mul(PALE, 0.85), n=unit(f.U * nn[0] + UP * nn[1]))
            for a in range(6):    # a boss in the tympanum
                x0, x1 = math.tau * a / 6, math.tau * (a + 1) / 6
                cy = b + l * 0.17
                pad(part, "ashlar", f, [(u, cy), (u + 0.13 * math.cos(x0), cy + 0.13 * math.sin(x0)), (u + 0.13 * math.cos((x0 + x1) / 2), cy + 0.13 * math.sin((x0 + x1) / 2)), (u + 0.13 * math.cos(x1), cy + 0.13 * math.sin(x1))], 0.08, 0.17, 0.01, PALE)
    for s in (-1, 1):
        x = u0 - 0.2 if s < 0 else u1
        pad(part, "ashlar", f, rect(x, v0, x + 0.2, jamb_top), -0.01, 0.11, 0.02, PALE)
        if v0 > 0.5:
            c = u + s * (w / 2 - 0.02)
            pad(part, "ashlar", f, [(c - 0.07, v0 - 0.52), (c + 0.07, v0 - 0.52), (c + 0.08, v0 - 0.16), (c - 0.08, v0 - 0.16)], 0.0, 0.17, 0.03, PALE, SHADE)
    mould(part, "ashlar", f, u0 - 0.3, u1 + 0.3, [(0.0, v0 - 0.18), (0.2, v0 - 0.12), (0.22, v0 - 0.03), (-0.04, v0 + 0.01)], PALE)
    reveal(part, "ashlar", f, u0, v0, u1, jamb_top if head else v1, 0.06, -deep, PALE, not head)
    sashes(part, f, u0, u1, v0, v1, -deep, through, 4 if h > 2.0 else 3, 2, head)
    if through:
        reveal(part, "stone", f, u0, v0, u1, v1, -deep - 0.01, -inner, WHITE)
    quad(far, "glass", [f.p(u0, v0, 0.02), f.p(u1, v0, 0.02), f.p(u1, v1, 0.02), f.p(u0, v1, 0.02)], WHITE)
    if style in ("tri", "seg"):
        add(far, "stone", [f.p(u - w / 2 - 0.4, v1 + 0.3, 0.15), f.p(u + w / 2 + 0.4, v1 + 0.3, 0.15), f.p(u, v1 + 0.85, 0.15)], [f.N] * 3, [FAR] * 3, [(0, 1, 2)])
    return (u0, v0, u1, v1)


def cornice(part, far, f, u0, u1, v, big=True):
    """An entablature: architrave, frieze, dentils, brackets and a deep crown."""
    k = 1.0 if big else 0.55
    mould(part, "ashlar", f, u0, u1, [(0.0, v - 0.1 * k), (0.06 * k, v - 0.06 * k), (0.06 * k, v + 0.08 * k), (0.1 * k, v + 0.12 * k), (0.02, v + 0.14 * k)], PALE)
    mould(part, "ashlar", f, u0, u1, [(0.02, v + 0.4 * k), (0.14 * k, v + 0.44 * k), (0.14 * k, v + 0.56 * k)], PALE)
    crown = [(0.14 * k, v + 0.56 * k), (0.56 * k, v + 0.6 * k), (0.6 * k, v + 0.72 * k), (0.72 * k, v + 0.86 * k), (0.72 * k, v + 0.94 * k), (-0.3, v + 1.0 * k)]
    mould(part, "ashlar", f, u0, u1, crown, PALE)
    quad(part, "ashlar", [f.p(u0, v + 0.12 * k, 0.02), f.p(u1, v + 0.12 * k, 0.02), f.p(u1, v + 0.42 * k, 0.02), f.p(u0, v + 0.42 * k, 0.02)], CREAM_STONE)
    step_ = 0.9 if big else 0.42
    n = max(1, round((u1 - u0) / step_))
    for i in range(n):
        u = u0 + (u1 - u0) * (i + 0.5) / n
        w = 0.17 if big else 0.16
        pad(part, "ashlar", f, [(u - w / 2, v + 0.34 * k), (u + w / 2, v + 0.34 * k), (u + w / 2, v + 0.59 * k), (u - w / 2, v + 0.59 * k)], 0.02, 0.5 * k if big else 0.22, 0.03, PALE, SHADE)
    quad(far, "stone", [f.p(u0, v, 0.1 * k), f.p(u1, v, 0.1 * k), f.p(u1, v + 0.9 * k, 0.68 * k), f.p(u0, v + 0.9 * k, 0.68 * k)], FAR)
    quad(far, "stone", [f.p(u0, v + 0.9 * k, 0.68 * k), f.p(u1, v + 0.9 * k, 0.68 * k), f.p(u1, v + 1.0 * k, -0.3), f.p(u0, v + 1.0 * k, -0.3)], FAR)


def balustrade(part, far, f, u0, u1, v, h=0.95, pitch=0.34):
    """Turned balusters between a plinth and a rail, with posts."""
    mould(part, "ashlar", f, u0, u1, [(0.0, v), (0.0, v + 0.14), (-0.28, v + 0.14), (-0.28, v)], PALE)
    mould(part, "ashlar", f, u0, u1, [(0.03, v + h - 0.15), (0.05, v + h - 0.03), (0.0, v + h), (-0.28, v + h), (-0.33, v + h - 0.03), (-0.31, v + h - 0.15), (0.03, v + h - 0.15)], PALE)
    bays = max(1, round((u1 - u0) / 3.2))
    for b in range(bays + 1):
        u = u0 + (u1 - u0) * b / bays
        block(part, "ashlar", f.p(u, v + h / 2 - 0.02, -0.14), (0.34, h + 0.04, 0.36), PALE, axes=(*[f.axes(u)[0], UP, f.axes(u)[1]],), b=0.02)
    n = max(2, int((u1 - u0) / pitch))
    for k in range(n):
        u = u0 + (u1 - u0) * (k + 0.5) / n
        if min(abs(u - (u0 + (u1 - u0) * b / bays)) for b in range(bays + 1)) < 0.24:
            continue
        c = f.p(u, v, -0.14)
        y = c[1]
        lathe(part, "ashlar", c[0], c[2], [(0.07, y + 0.14), (0.05, y + 0.2), (0.095, y + 0.34), (0.045, y + 0.62), (0.07, y + h - 0.15)], 6, PALE, smooth=True)
    quad(far, "stone", [f.p(u0, v, 0.0), f.p(u1, v, 0.0), f.p(u1, v + h, 0.0), f.p(u0, v + h, 0.0)], mul(FAR, 0.85))
    quad(far, "stone", [f.p(u1, v, -0.28), f.p(u0, v, -0.28), f.p(u0, v + h, -0.28), f.p(u1, v + h, -0.28)], mul(FAR, 0.85))


def urn(part, p, s=1.0):
    x, y, z = p
    lathe(part, "ashlar", x, z, [(a * s, y + b * s) for a, b in [(0.2, 0), (0.2, 0.08), (0.08, 0.14), (0.08, 0.24), (0.26, 0.42), (0.3, 0.62), (0.22, 0.7), (0.27, 0.76), (0.12, 0.86), (0.06, 0.98), (0.1, 1.08), (0.0, 1.2)]], 12, PALE, smooth=True)


def column(part, far, x, z, y0, y1, r=0.4):
    """A fluted column with a base and a leafy capital."""
    block(part, "ashlar", (x, y0 + 0.1, z), (r * 2.7, 0.2, r * 2.7), PALE, b=0.02)
    lathe(part, "ashlar", x, z, [(r * 1.28, y0 + 0.2), (r * 1.32, y0 + 0.27), (r * 1.2, y0 + 0.34), (r * 1.1, y0 + 0.38), (r * 1.16, y0 + 0.44), (r * 1.02, y0 + 0.5)], 18, PALE, smooth=True)
    s0, s1, n = y0 + 0.5, y1 - 0.78, 20
    for k in range(n):      # flutes
        pts, ns, cs = [], [], []
        for j, t in enumerate((0.0, 0.35, 0.7, 1.0)):
            rr = r * (1.0 - 0.15 * t * t)
            for i, (a, cut, c) in enumerate(((0.0, 0.0, 1.0), (0.22, 0.0, 1.0), (0.61, 0.085, 0.62), (1.0, 0.0, 1.0))):
                th = math.tau * (k + a) / n
                d = V3(math.cos(th), 0, math.sin(th))
                pts.append(V3(x, s0 + (s1 - s0) * t, z) + d * rr * (1.0 - cut))
                ns.append(d)
                cs.append(mul(PALE, c))
        add(part, "ashlar", pts, ns, cs, [(4 * j + i, 4 * j + i + 1, 4 * j + i + 5, 4 * j + i + 4) for j in range(3) for i in range(3)])
    top = r * 0.85
    lathe(part, "ashlar", x, z, [(top * 1.12, s1), (top * 1.12, s1 + 0.07), (top, s1 + 0.1), (top * 1.05, s1 + 0.5), (top * 1.35, s1 + 0.62)], 18, SHADE, smooth=True)
    for tier, (m, y, hh, o) in enumerate(((8, s1 + 0.1, 0.26, 0.1), (8, s1 + 0.28, 0.32, 0.16))):
        for k in range(m):
            a = math.tau * (k + tier * 0.5) / m
            f = Flat("+z", 0.0)
            f.N, f.U, f.O = V3(math.cos(a), 0, math.sin(a)), V3(math.sin(a), 0, -math.cos(a)), V3(x, 0, z) + V3(math.cos(a), 0, math.sin(a)) * top * 0.98
            pad(part, "ashlar", f, [(-0.1, y), (0.1, y), (0.12, y + hh), (-0.12, y + hh)], 0.0, o, 0.035, PALE, SHADE)
    block(part, "ashlar", (x, y1 - 0.08, z), (r * 2.7, 0.16, r * 2.7), PALE, b=0.02)
    lathe(far, "stone", x, z, [(r, y0), (r * 0.9, y1)], 9, FAR)


# ---------- Mansard roofs ----------

def mansard(part, far, x0, x1, z0, z1, y, h, inset, bulge=0.0, sides="NSEW", crest=True):
    """Steep slate slopes to a lead flat with iron cresting. bulge: how far they swell (an imperial roof)."""
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    hx, hz = (x1 - x0) / 2, (z1 - z0) / 2
    steps = [k / 6 for k in range(7)]
    prof = [(inset * (t ** (0.72 if not bulge else 1.0)) - bulge * math.sin(math.pi * t), h * t) for t in steps]
    ls = [0.0]
    for a, b in zip(prof, prof[1:]):
        ls.append(ls[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    def at(t):
        for k in range(6):
            if t <= ls[k + 1] + 1e-6:
                q = (t - ls[k]) / (ls[k + 1] - ls[k])
                return prof[k][0] + (prof[k + 1][0] - prof[k][0]) * q, prof[k][1] + (prof[k + 1][1] - prof[k][1]) * q
        return prof[-1]
    for name, face, reach, side, off in (("S", "+z", hz, hx, cx), ("N", "-z", hz, hx, -cx), ("E", "+x", hx, hz, -cz), ("W", "-x", hx, hz, cz)):
        if name not in sides:
            continue
        mid = {"S": cz, "N": -cz, "E": cx, "W": -cx}[name]
        f = Flat(face, mid)
        surf = lambda u, t, f=f, reach=reach, off=off: f.p(u + off, y + at(t)[1], reach - at(t)[0])
        ends = lambda t, side=side: (-(side - at(t)[0]), side - at(t)[0])
        slates(part, surf, ls[-1], ends, 0.34, 1.7)
        slates(far, surf, ls[-1], ends, lod=True, curve=[ls[0], ls[2], ls[4], ls[6]])
    tx, tz = hx - inset, hz - inset
    for pt in (part, far):
        quad(pt, "metal", [V3(cx - tx, y + h, cz + tz), V3(cx + tx, y + h, cz + tz), V3(cx + tx, y + h, cz - tz), V3(cx - tx, y + h, cz - tz)], mul(LEAD, 1.3), n=UP)
    for sx in (-1, 1):      # lead on the hips
        for sz in (-1, 1):
            for k in range(6):
                p = [V3(cx + sx * (hx - prof[j][0]), y + prof[j][1], cz + sz * (hz - prof[j][0])) for j in (k, k + 1)]
                t = unit(p[1] - p[0])
                o = unit(np.cross(t, UP))
                n = np.cross(o, t)
                block(part, "metal", (p[0] + p[1]) / 2 + n * 0.03 * (1 if n[1] > 0 else -1), (float(np.linalg.norm(p[1] - p[0])) + 0.03, 0.1, 0.2), mul(LEAD, 1.25), axes=(t, n, o), b=0.04)
    for face, reach, side, off, m in (("+z", tz, tx, cx, cz), ("-z", tz, tx, -cx, -cz), ("+x", tx, tz, -cz, cx), ("-x", tx, tz, cz, -cx)):
        f = Flat(face, m + reach)
        mould(part, "metal", f, off - side, off + side, [(0.0, y + h - 0.16), (0.14, y + h - 0.12), (0.16, y + h + 0.02), (0.06, y + h + 0.1), (-0.1, y + h + 0.1)], mul(LEAD, 1.2))
        if crest:
            n = max(2, round(side * 2 / 0.5))
            for k in range(n):
                u = off - side + side * 2 * (k + 0.5) / n
                v = y + h + 0.1
                for a in ([(-0.2, 0.0), (0.2, 0.0), (0.2, 0.05), (-0.2, 0.05)], [(-0.025, 0.05), (0.025, 0.05), (0.025, 0.5), (-0.025, 0.5)], [(-0.1, 0.5), (0.0, 0.42), (0.1, 0.5), (0.0, 0.74)], [(-0.2, 0.2), (-0.16, 0.16), (-0.02, 0.34), (-0.05, 0.4)], [(0.2, 0.2), (0.05, 0.4), (0.02, 0.34), (0.16, 0.16)]):
                    q = [f.p(u + x, v + w, 0.0) for x, w in a]
                    quad(part, "metal", q, IRON, n=f.N)
                    quad(part, "metal", [p - f.N * 0.02 for p in q][::-1], IRON, n=-f.N)
            quad(far, "metal", [f.p(off - side, y + h, 0), f.p(off + side, y + h, 0), f.p(off + side, y + h + 0.45, 0), f.p(off - side, y + h + 0.45, 0)], IRON)


def dormer(part, far, f, u, y, w=1.15, h=1.75):
    """A stone dormer on a mansard: an arched window between scrolls, under a curved pediment.
    f: the wall's frame (its depth 0 is where the dormer's face stands)."""
    v1 = y + h
    rise = 0.3
    pts = arch("round", w / 2, rise, 8)
    arch_fill(part, "ashlar", f, u, v1 - rise, pts, v1 + 0.12, 0.0, PALE, 0.2)
    sashes(part, f, u - w / 2, u + w / 2, y + 0.12, v1, -0.14, False, 3, 2, (v1 - rise, pts))
    ww = w + 0.6
    for s in (-1, 1):
        a = sorted((u + s * w / 2, u + s * ww / 2))
        pad(part, "ashlar", f, rect(a[0], y - 0.1, a[1], v1 + 0.12), -0.2, 0.05, 0.02, PALE)
        x = u + s * ww / 2     # a scroll leaning on each side
        sc = [(x, y - 0.1), (x + s * 0.42, y - 0.1), (x + s * 0.3, y + 0.35), (x, y + 1.15)]
        pad(part, "ashlar", f, sc if s > 0 else sc[::-1], -0.2, 0.02, 0.03, PALE, SHADE)
    pad(part, "ashlar", f, rect(u - ww / 2 - 0.06, y - 0.24, u + ww / 2 + 0.06, y + 0.12), -0.2, 0.12, 0.025, PALE)
    b = v1 + 0.12
    l = ww / 2 + 0.14
    mould(part, "ashlar", f, u - l, u + l, [(0.0, b), (0.16, b + 0.04), (0.2, b + 0.14), (0.0, b + 0.18)], PALE)
    cr = [(l * math.cos(math.pi * (1 - k / 8)), 0.46 * math.sin(math.pi * k / 8)) for k in range(9)]
    add(part, "ashlar", [f.p(u + a, b + 0.16 + c, 0.04) for a, c in cr], [f.N] * 9, [SHADE] * 9, [tuple(range(9))])
    for (xa, ya), (xb, yb) in zip(cr, cr[1:]):
        t = np.array((xb - xa, yb - ya))
        nn = np.array((-t[1], t[0])) / np.hypot(*t) * 0.1
        pad(part, "ashlar", f, [(u + xa, b + 0.16 + ya), (u + xb, b + 0.16 + yb), (u + xb + nn[0], b + 0.16 + yb + nn[1]), (u + xa + nn[0], b + 0.16 + ya + nn[1])], 0.0, 0.2, 0.015, PALE)
        for pt, col in ((part, mul(LEAD, 1.4)), (far, mul(LEAD, 1.4))):      # its lead roof, back into the slates
            q = [f.p(u + xa + nn[0], b + 0.16 + ya + nn[1], 0.17), f.p(u + xb + nn[0], b + 0.16 + yb + nn[1], 0.17), f.p(u + xb + nn[0], b + 0.16 + yb + nn[1], -2.6), f.p(u + xa + nn[0], b + 0.16 + ya + nn[1], -2.6)]
            quad(pt, "metal", q, col, n=unit(f.U * nn[0] + UP * nn[1]))
    for s in (-1, 1):
        q = [f.p(u + s * ww / 2, y - 0.2, 0.0), f.p(u + s * ww / 2, y - 0.2, -2.6), f.p(u + s * ww / 2, b + 0.2, -2.6), f.p(u + s * ww / 2, b + 0.2, 0.0)]
        for pt in (part, far):
            quad(pt, "slate", q, mul(ROOF, 1.1), [(0, 0), (2.6, 0), (2.6, h), (0, h)], f.U * s)
    quad(far, "stone", [f.p(u - ww / 2, y - 0.2, 0.0), f.p(u + ww / 2, y - 0.2, 0.0), f.p(u + ww / 2, b + 0.5, 0.0), f.p(u - ww / 2, b + 0.5, 0.0)], FAR)
    quad(far, "glass", [f.p(u - w / 2, y + 0.1, 0.03), f.p(u + w / 2, y + 0.1, 0.03), f.p(u + w / 2, v1, 0.03), f.p(u - w / 2, v1, 0.03)], WHITE)


def stack(part, far, x, z, y0, y1):
    """A panelled chimney."""
    for face, at_, half in (("+z", 0.5, 0.75), ("-z", 0.5, 0.75), ("+x", 0.75, 0.5), ("-x", 0.75, 0.5)):
        f = Flat(face, at_)
        f.O = f.O + V3(x, 0, z)
        ashlar(part, f, -half, half, y0, y1)
        pad(part, "ashlar", f, rect(-half + 0.16, y1 - 1.9, half - 0.16, y1 - 0.5), 0.0, 0.06, 0.04, PALE, SHADE)
        mould(part, "ashlar", f, -half - 0.22, half + 0.22, [(0.0, y1 - 0.3), (0.14, y1 - 0.22), (0.22, y1 - 0.06), (0.22, y1 + 0.06), (-0.5, y1 + 0.16)], PALE, False)
        quad(far, "stone", [f.p(-half, y0, -0.02), f.p(half, y0, -0.02), f.p(half, y1 + 0.1, -0.02), f.p(-half, y1 + 0.1, -0.02)], FAR)
    for s in (-0.4, 0.0, 0.4):
        lathe(part, "paint", x + s, z, [(0.15, y1 + 0.1), (0.12, y1 + 0.6), (0.16, y1 + 0.64), (0.16, y1 + 0.7), (0.09, y1 + 0.7), (0.08, y1 + 0.2)], 8, (0.36, 0.17, 0.1))


# ---------- The main block ----------

def main_block():
    runs = []       # (chunk, face frames...) : the front and back, split at the pavilions
    for name, face, z in (("Front", "+z", 1), ("Back", "-z", -1)):
        f = Flat(face, FACE)
        fp = Flat(face, FACE + PROUD)
        ground_w = {0: [5.6], 28: [25.2, 28.0, 30.8], 15: [11.2, 15.5, 19.8]}
        for cx, hw, far_name in ((0.0, 8.0, "Mid"), (-28.0, 6.0, "West"), (28.0, 6.0, "East"), (-15.0, 7.0, "West"), (15.0, 7.0, "East")):
            pav = abs(cx) != 15.0
            part, far = (name + far_name, "near"), (name + far_name, "far")
            g = fp if pav else f
            u = lambda x: g.u_of(x)
            a, b = sorted((u(cx - hw), u(cx + hw)))
            covered = z < 0 and cx > 10        # the wing stands against the back here
            xs1 = [s * x for x in ground_w[0] for s in (-1, 1)] if cx == 0 else [math.copysign(x, cx) for x in ground_w[int(abs(cx))]]
            xs2 = xs1 + ([0.0, -2.9, 2.9] if cx == 0 else [])
            holes1, holes2 = [], []
            if cx == 0:
                holes1 = [(-1.4, GROUND, 1.4, 4.2)] if z > 0 else []
                if z < 0:
                    xs1 = [-5.6, -2.9, 2.9, 5.6]
            if z < 0 and cx == 15.0:
                holes1 = [tuple(sorted((u(19.1), u(20.9)))[:1]) + (0.0,) + tuple(sorted((u(19.1), u(20.9)))[1:]) + (3.0,)]
            for k, x in enumerate(sorted(xs1)):
                if covered and 13.5 < x < 26.5:
                    continue
                holes1.append(window(part, far, g, u(x), 0.95, 1.4, 3.1, "key", True, 0.3 + (PROUD if pav else 0.0), T + (PROUD if pav else 0.0)))
            for k, x in enumerate(sorted(xs2)):
                if covered and 13.5 < x < 26.5:
                    continue
                door = x == 0.0 and z > 0
                holes2.append(window(part, far, g, u(x), PH1 + (0.5 if door else 0.95), 1.3, 2.85 if door else 2.4, "seg" if k % 2 else "tri", True, 0.3 + (PROUD if pav else 0.0), T + (PROUD if pav else 0.0)))
            # ground storey: plinth, bands; upper storey: smooth ashlar and pilasters
            banded(part, g, a, b, 0.0, PH1 - 0.45, holes1)
            mould(part, "ashlar", g, a, b, [(0.0, GROUND), (0.2, GROUND + 0.02), (0.2, -0.16), (0.1, -0.04), (0.0, 0.0)], SHADE)
            mould(part, "ashlar", g, a, b, [(0.0, PH1 - 0.45), (0.12, PH1 - 0.4), (0.2, PH1 - 0.22), (0.2, PH1 - 0.06), (0.0, PH1 + 0.04)], PALE)
            ashlar(part, g, a, b, PH1 + 0.04, TOP - 0.1, holes2, (pav, pav))
            marks = [cx - hw + 0.36, cx + hw - 0.36] if pav else [9.05, 13.35, 17.65]
            if cx == 0:
                marks += [-1.45, 1.45, -4.25, 4.25]
            elif pav:
                marks += [26.6, 29.4] if cx > 0 else [-26.6, -29.4]
            if not pav:
                marks = [math.copysign(x, cx) for x in marks]
            for x in marks:
                if covered and 13.6 < x < 26.4:
                    continue
                pilaster(part, g, u(x), PH1 + 0.04, TOP - 0.1 - PH1 - 0.04)
            cornice(part, far, g, a - (0.0 if not pav else 0.0), b, TOP - 0.05)
            panel(far, "stone", g, a, b, GROUND, TOP, -0.03, FAR, [h for h in holes1 if h[1] <= 0.0], 99)
            if pav:         # the returns of the pavilion
                for s in (-1, 1):
                    r = Flat("+x" if s > 0 else "-x", cx * s + hw)
                    c = sorted((r.u_of(z * FACE), r.u_of(z * (FACE + PROUD))))
                    for v0, v1, col in ((GROUND, PH1, BAND), (PH1, TOP + 0.9, CREAM_STONE)):
                        quad(part, "ashlar", [r.p(c[0], v0), r.p(c[1], v0), r.p(c[1], v1), r.p(c[0], v1)], col)
                    cornice(part, far, r, c[0], c[1] + 0.0, TOP - 0.05)
                    quad(far, "stone", [r.p(c[0], GROUND), r.p(c[1], GROUND), r.p(c[1], TOP + 0.8), r.p(c[0], TOP + 0.8)], FAR)
        # the rooms' side of the long walls
        part = (name + "Mid", "near")
        ground = [(x, 1.4, 0.95, 3.1) for s in (-1, 1) for x in (s * 5.6, s * 11.2, s * 15.5, s * 19.8, s * 25.2, s * 28.0, s * 30.8)]
        upper = [(x, w, v, h) for (x, w, v, h) in [(s * x, 1.3, PH1 + 0.95, 2.4) for s in (-1, 1) for x in (2.9, 5.6, 11.2, 15.5, 19.8, 25.2, 28.0, 30.8)]] + [(0.0, 1.3, PH1 + (0.5 if z > 0 else 0.95), 2.85 if z > 0 else 2.4)]
        if z < 0:
            ground = [g_ for g_ in ground if not 13.5 < g_[0] < 26.5] + [(s * 2.9, 1.4, 0.95, 3.1) for s in (-1, 1)]
            upper = [g_ for g_ in upper if not 13.5 < g_[0] < 26.5]
        for hs, v0, v1, extra in ((ground, 0.0, PH1, [(-1.4, 0.0, 1.4, 4.2)] if z > 0 else [(*sorted((f.u_of(19.1), f.u_of(20.9)))[:1], 0.0, *sorted((f.u_of(19.1), f.u_of(20.9)))[1:], 3.0)]), (upper, PH1, TOP, [])):
            rects = [(f.u_of(x) - w / 2, v, f.u_of(x) + w / 2, v + h) for x, w, v, h in hs] + list(extra)
            panel(part, "stone", f, -HW + T / 2, HW - T / 2, v0, v1, -T, WHITE, rects, 1.5, inside=True)
            for e in extra:
                reveal(part, "ashlar", f, e[0], e[1], e[2], e[3], 0.1 + PROUD * (z > 0), -T, PALE)
    # ends
    for name, face, s in (("West", "-x", -1), ("East", "+x", 1)):
        part, far = ("Front" + name, "near"), ("Front" + name, "far")
        g = Flat(face, HW + T / 2)
        lim = FACE + PROUD
        holes = [(-1.1, GROUND, 1.1, 3.2)] if s < 0 else []
        for v, h, st in ((0.95, 3.1, "key"), (PH1 + 0.95, 2.4, "tri")):
            for z in ((-7.0, 7.0) if s < 0 and v < 2 else (-5.4, 0.0, 5.4)):
                holes.append(window(part, far, g, z, v, 1.3, h, st, False, 0.3))
        banded(part, g, -lim, lim, 0.0, PH1 - 0.45, holes)
        mould(part, "ashlar", g, -lim, lim, [(0.0, GROUND), (0.2, GROUND + 0.02), (0.2, -0.16), (0.1, -0.04), (0.0, 0.0)], SHADE)
        mould(part, "ashlar", g, -lim, lim, [(0.0, PH1 - 0.45), (0.12, PH1 - 0.4), (0.2, PH1 - 0.22), (0.2, PH1 - 0.06), (0.0, PH1 + 0.04)], PALE)
        ashlar(part, g, -lim, lim, PH1 + 0.04, TOP - 0.1, holes, (True, True))
        for z in (-lim + 0.36, -2.7, 2.7, lim - 0.36):
            pilaster(part, g, z, PH1 + 0.04, TOP - 0.1 - PH1 - 0.04)
        cornice(part, far, g, -lim, lim, TOP - 0.05)
        panel(far, "stone", g, -lim, lim, GROUND, TOP, -0.03, FAR, holes[:1] if s < 0 else [], 99)
        for v0, v1, hs in ((0.0, PH1, holes[:1] if s < 0 else []), (PH1, TOP, [])):
            panel(part, "stone", g, -HD + T / 2, HD - T / 2, v0, v1, -T, WHITE, [(h[0], 0.0, h[2], h[3]) for h in hs], 1.5, inside=True)
        if s < 0:
            reveal(part, "ashlar", g, -1.1, 0.0, 1.1, 3.2, 0.08, -T, PALE)
    # roofs: the long mansard, then the pavilions' taller ones
    y = TOP + 0.9
    e = 0.25
    mansard(("Roof", "near"), ("Roof", "far"), -HW + 5.0, HW - 5.0, -FACE - e, FACE + e, y, 4.4, 2.1, sides="NS")
    for cx, hw, h in PAVS:
        part, far = ("Roof" + ("Mid" if cx == 0 else "West" if cx < 0 else "East"), "near"), ("Roof" + ("Mid" if cx == 0 else "West" if cx < 0 else "East"), "far")
        ext = T / 2 if cx else 0.0
        x0, x1 = cx - hw - (ext if cx < 0 else 0.0) - e, cx + hw + (ext if cx > 0 else 0.0) + e
        mansard(part, far, x0, x1, -FACE - PROUD - e, FACE + PROUD + e, y, h, 3.6 if cx == 0 else 3.0, -0.5 if cx == 0 else 0.0)
        for s in (-1, 1):
            f = Flat("+z" if s > 0 else "-z", FACE + PROUD - 0.1)
            if cx == 0:
                dormer(part, far, f, 0.0, y + 0.35, 1.7, 2.5)
                for x in (-4.4, 4.4):
                    dormer(part, far, f, x, y + 0.3)
            else:
                for x in (-2.4, 2.4):
                    dormer(part, far, f, f.u_of(cx + x), y + 0.3)
        tz = FACE + PROUD + e - (3.6 if cx == 0 else 3.0)
        for s in (-1, 1):
            finial(part, (cx, y + h, s * tz * 0.8), 2.2, cx == 0)
    part, far = ("Roof", "near"), ("Roof", "far")
    for s in (-1, 1):
        f = Flat("+z" if s > 0 else "-z", FACE - 0.1)
        for x in (-19.0, -15.0, -11.0, 11.0, 15.0, 19.0):
            dormer(part, far, f, f.u_of(x), y + 0.3)
    for x in (-21.0, -9.6, 9.6, 21.0):
        stack(part, far, x, -2.0, y + 2.5, y + 7.0)


def portico():
    part, far = ("Portico", "near"), ("Portico", "far")
    z = HD + 3.4
    for x in (-5.4, -2.2, 2.2, 5.4):
        column(part, far, x, z, -0.02, PH1 - 0.3)
        f = Flat("+z", FACE + PROUD)      # its answering pilaster on the wall
        pilaster(part, f, x, 0.0, PH1 - 0.5, 0.6, 0.2)
    front = Flat("+z", z + 0.55)
    cornice(part, far, front, -6.1, 6.1, PH1 - 0.3, False)
    for s in (-1, 1):
        g = Flat("+x" if s > 0 else "-x", 6.1)
        a = sorted((g.u_of(FACE + PROUD), g.u_of(z + 0.55)))
        cornice(part, far, g, a[0], a[1], PH1 - 0.3, False)
        balustrade(part, far, Flat("+x" if s > 0 else "-x", 6.3), a[0], a[1], PH1 + 0.28)
    quad(part, "ashlar", [V3(-6.1, PH1 - 0.32, FACE), V3(6.1, PH1 - 0.32, FACE), V3(6.1, PH1 - 0.32, z + 0.55), V3(-6.1, PH1 - 0.32, z + 0.55)], SHADE, n=-UP)
    for pt, slot in ((part, "ashlar"), (far, "stone")):
        quad(pt, slot, [V3(-6.4, PH1 + 0.29, z + 0.85), V3(6.4, PH1 + 0.29, z + 0.85), V3(6.4, PH1 + 0.29, FACE), V3(-6.4, PH1 + 0.29, FACE)], mul(PALE, 0.8), n=UP)
    balustrade(part, far, Flat("+z", z + 0.75), -6.3, 6.3, PH1 + 0.28)
    for x in (-6.15, 6.15):
        urn(part, (x, PH1 + 1.25, z + 0.6), 0.9)
    # floor and steps
    block(part, "ashlar", (0, -0.31, (FACE + z + 1.0) / 2), (12.6, 0.6, z + 1.0 - FACE), mul(PALE, 0.85), b=0.03)
    for k in range(3):
        block(part, "ashlar", (0, -0.3 - 0.15 * (k + 1), z + 1.0 + 0.2 + 0.4 * k), (12.8 + 0.5 * k, 0.6, 0.42), mul(PALE, 0.88 - 0.03 * k), b=0.03)
    block(far, "stone", (0, -0.35, HD + 2.8), (12.6, 0.6, 5.6), FAR, b=0.0)
    # the great door, standing open: two panelled leaves
    for s in (-1, 1):
        a = s * 0.9
        ax = (V3(math.cos(a), 0, -math.sin(a)), UP, V3(math.sin(a), 0, math.cos(a)))
        c = V3(s * 1.75, 2.05, FACE + PROUD + 0.62)
        block(part, "timber", c, (1.4, 4.1, 0.1), DOOR_OAK, axes=ax, b=0.02)
        for y, h in ((0.75, 1.0), (2.05, 1.3), (3.4, 1.0)):
            for d in (-1, 1):
                block(part, "timber", c + UP * (y - 2.05) + ax[2] * d * 0.05, (1.0, h, 0.06), mul(DOOR_OAK, 0.8), axes=ax, b=0.03)
        lantern(part, (s * 3.8, 2.9, FACE + PROUD + 0.2), V3(0, 0, 1))


# ---------- The rear wing ----------

def wing():
    x0, z0, x1, z1 = WING
    top = WH1 + WH2
    for name, face, at_, lo, hi in (("W", "-x", -x0 + T / 2, z0, -FACE), ("E", "+x", x1 + T / 2, z0, -FACE), ("N", "-z", -z0 + T / 2, x0, x1)):
        part, far = ("Wing" + name, "near"), ("Wing" + name, "far")
        f = Flat(face, at_)
        a, b = sorted((f.u_of(lo), f.u_of(hi)))
        if name == "N":
            a, b = a - T / 2, b + T / 2
        else:
            a, b = (a, b + T / 2) if f.u_of(1) < 0 else (a - T / 2, b)
        holes, ups = [], []
        if name == "N":
            c = f.u_of((x0 + x1) / 2)
            holes.append((c - 0.8, GROUND, c + 0.8, 2.8))
            spots = [c - 3.6, c + 3.6]
            up_at = [c - 3.6, c, c + 3.6]
        else:
            n = 9
            spots = [f.u_of(z0 + 2.4 + 4.35 * k) for k in range(n)]
            spots = [s for s in spots if abs(abs(s) - 29.0) > 1.2]       # (clear of the partition between its rooms)
            up_at = spots
        for u in spots:
            holes.append(window(part, far, f, u, 0.95, 1.15, 2.4, "flat", True))
        for u in up_at:
            ups.append(window(part, far, f, u, WH1 + 0.75, 1.05, 1.7, "flat", False))
        banded(part, f, a, b, 0.0, WH1 - 0.1, holes)
        mould(part, "ashlar", f, a, b, [(0.0, GROUND), (0.16, GROUND + 0.02), (0.16, -0.12), (0.0, 0.0)], SHADE)
        mould(part, "ashlar", f, a, b, [(0.0, WH1 - 0.1), (0.1, WH1 - 0.06), (0.14, WH1 + 0.08), (0.0, WH1 + 0.16)], PALE)
        ashlar(part, f, a, b, WH1 + 0.16, top - 0.05, ups, (True, True))
        cornice(part, far, f, a, b, top - 0.05, False)
        panel(far, "stone", f, a, b, GROUND, top, -0.03, FAR, holes[:1] if name == "N" else [], 99)
        ia, ib = sorted((f.u_of(lo), f.u_of(hi)))
        panel(part, "stone", f, ia, ib, 0, WH1, -T, WHITE, [(max(h[0], ia), max(h[1], 0.0), h[2], h[3]) for h in holes], 1.4, inside=True)
        if name == "N":
            reveal(part, "ashlar", f, holes[0][0], 0.0, holes[0][2], 2.8, 0.08, -T, PALE)
            lantern(part, f.p(c - 1.3, 2.3, 0.05), f.N)
    part, far = ("WingRoof", "near"), ("WingRoof", "far")
    y = top + 0.5
    mansard(part, far, x0 - T / 2 - 0.2, x1 + T / 2 + 0.2, z0 - T / 2 - 0.2, -FACE + 1.5, y, 3.4, 1.9, sides="NEW")
    for s, face, at_ in ((-1, "-x", -x0 + T / 2 - 0.1), (1, "+x", x1 + T / 2 - 0.1)):
        f = Flat(face, at_)
        for z in (-44.0, -37.0, -30.0, -23.0, -16.0):
            dormer(part, far, f, f.u_of(z), y + 0.25, 1.0, 1.35)
    for z in (-40.5, -19.5):
        stack(part, far, x1 - 3.0, z, y + 1.5, y + 5.6)


# ---------- The forecourt arcade and the fountain ----------

def arcade():
    n = 14
    hd = MD / 2
    for k in range(n):
        if k in (n // 2 - 1, n // 2):
            continue
        a0, a1 = math.pi * k / n, math.pi * (k + 1) / n
        p0 = np.array((ARC_C[0] + math.cos(a0) * ARC_R, ARC_C[1] + math.sin(a0) * ARC_R))
        p1 = np.array((ARC_C[0] + math.cos(a1) * ARC_R, ARC_C[1] + math.sin(a1) * ARC_R))
        bay(("ArcE" if k < n // 2 else "ArcW"), p0, p1, True)
    for s in (-1, 1):       # the straight walls back to the house, with blind arches
        p0, p1 = np.array((s * ARC_R, ARC_C[1])), np.array((s * ARC_R, hd + 0.6))
        m = 2
        for j in range(m):
            bay("ArcE" if s > 0 else "ArcW", p0 + (p1 - p0) * j / m, p0 + (p1 - p0) * (j + 1) / m, False)
    for s in (-1, 1):       # posts at the way in
        k = n // 2 - 1 if s > 0 else n // 2 + 1
        a = math.pi * k / n
        x, z = math.cos(a) * ARC_R, ARC_C[1] + math.sin(a) * ARC_R
        part = ("ArcE" if s > 0 else "ArcW", "near")
        yaw = math.pi / 2 - a
        for j in range(8):
            block(part, "ashlar", (x, GROUND + 0.36 + 0.7 * j, z), (1.25, 0.69, 1.25), mul(CREAM_STONE, rnd.uniform(0.9, 1.0)), yaw, 0.04)
        block(part, "ashlar", (x, GROUND + 5.75, z), (1.55, 0.2, 1.55), PALE, yaw, 0.04)
        urn(part, (x, GROUND + 5.85, z), 1.5)


def bay(chunk, p0, p1, open_):
    """One arch of the arcade between two piers, the same on both faces."""
    part, far = (chunk, "near"), (chunk, "far")
    l = float(np.hypot(*(p1 - p0)))
    d = (p1 - p0) / l
    mid = (p0 + p1) / 2
    w = l * 0.55
    rise, spring = w / 2, 3.4 - w / 2 + 0.35 + GROUND
    h = 5.0 + GROUND
    for s in (-1, 1):
        f = Flat("+z", 0.0)
        f.U = V3(d[0], 0, d[1]) * s
        f.N = unit(np.cross(f.U, UP))
        f.O = V3(mid[0], 0, mid[1]) + f.N * T / 2
        pts = arch("round", w / 2, rise, 11)
        crown = spring + rise
        holes = [(-w / 2, GROUND, w / 2, crown)]
        stones(part, f, -l / 2, l / 2, GROUND + 0.35, h - 0.5, holes, course=0.5, length=1.1, base=mul(CREAM_STONE, 0.95), proud=0.02, vary=0.3)
        for e in (-1, 1):
            a = sorted((e * w / 2, e * l / 2))
            mould(part, "ashlar", f, a[0], a[1], [(0.0, GROUND - 0.1), (0.12, GROUND), (0.12, GROUND + 0.26), (0.0, GROUND + 0.36)], SHADE)
            pilaster(part, f, e * (l / 2), GROUND + 0.3, h - 0.5 - GROUND - 0.3, 0.5, 0.13)
            b = sorted((e * w / 2, e * (w / 2 + 0.34)))      # imposts
            mould(part, "ashlar", f, b[0], b[1], [(0.0, spring - 0.2), (0.1, spring - 0.14), (0.14, spring), (0.0, spring + 0.04)], PALE)
        voussoirs(part, f, 0.0, spring, pts, 0.34, 0.0, 0.1, PALE, True)
        arch_fill(part, "ashlar", f, 0.0, spring, pts, crown, 0.02, PALE, T / 2 + 0.02 if open_ else 0.2)
        cornice(part, far, f, -l / 2, l / 2, h - 0.5, False)
        balustrade(part, far, Flat2(f, 0.02), -l / 2 + 0.1, l / 2 - 0.1, h + 0.02, 0.85) if s > 0 else None
        for e in (-1, 1):
            q = [f.p(e * w / 2, GROUND, 0.03), f.p(e * w / 2, GROUND, -T / 2 if open_ else -0.2), f.p(e * w / 2, spring, -T / 2 if open_ else -0.2), f.p(e * w / 2, spring, 0.03)]
            quad(part, "ashlar", q, mul(CREAM_STONE, 0.9), n=-f.U * e)
        if not open_:
            quad(part, "ashlar", [f.p(-w / 2, GROUND, -0.2), f.p(w / 2, GROUND, -0.2), f.p(w / 2, crown, -0.2), f.p(-w / 2, crown, -0.2)], mul(CREAM_STONE, 0.75))
        low = arch("round", w / 2, rise, 6)
        panel(far, "stone", f, -l / 2, l / 2, GROUND, h, -0.03, FAR, holes if open_ else [], 99)
        if open_:
            arch_fill(far, "stone", f, 0.0, spring, low, crown, -0.03, FAR)
    top = [V3(mid[0], h + 0.03, mid[1]) + V3(d[0], 0, d[1]) * a * l / 2 + f.N * b * 0.55 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    quad(part, "ashlar", top, mul(PALE, 0.8), n=UP)
    quad(far, "stone", top, FAR, n=UP)
    urn(part, (p0[0], h + 0.9, p0[1]), 0.8)


def Flat2(f, d):
    """The same wall plane, d further out."""
    g = Flat("+z", 0.0)
    g.U, g.N, g.O = f.U, f.N, f.O + f.N * d - f.N * (T / 2 - 0.14)
    return g


def fountain():
    part, far = ("Fountain", "near"), ("Fountain", "far")
    x, z, y = 0.0, 30.0, GROUND
    lathe(part, "ashlar", x, z, [(4.1, y), (4.1, y + 0.12), (4.0, y + 0.15), (3.5, y + 0.15)], 32, SHADE)
    lathe(part, "ashlar", x, z, [(3.55, y + 0.1), (3.55, y + 0.24), (3.42, y + 0.34), (3.36, y + 0.62), (3.5, y + 0.74), (3.58, y + 0.86), (3.56, y + 0.94), (3.14, y + 0.96), (3.1, y + 0.4)], 32, PALE)
    for k in range(16):
        a = math.tau * k / 16
        f = Round(x, z, 3.37, a)
        pad(part, "ashlar", f, rect(-0.5, y + 0.4, 0.5, y + 0.64), 0.0, 0.06, 0.03, PALE, SHADE)
    lathe(part, "ashlar", x, z, [(1.1, y + 0.4), (1.1, y + 0.95), (0.8, y + 1.05), (0.42, y + 1.2), (0.36, y + 1.5), (0.55, y + 1.85), (0.42, y + 2.1), (0.5, y + 2.2), (1.2, y + 2.36), (1.72, y + 2.6), (1.78, y + 2.72), (1.74, y + 2.8), (1.6, y + 2.8), (1.1, y + 2.62), (0.3, y + 2.58)], 26, PALE, smooth=True)
    lathe(part, "ashlar", x, z, [(0.4, y + 2.6), (0.24, y + 2.8), (0.2, y + 3.1), (0.32, y + 3.35), (0.24, y + 3.5), (0.6, y + 3.64), (0.82, y + 3.8), (0.84, y + 3.88), (0.74, y + 3.88), (0.2, y + 3.74)], 20, PALE, smooth=True)
    lathe(part, "metal", x, z, [(0.14, y + 3.74), (0.1, y + 3.95), (0.2, y + 4.1), (0.26, y + 4.3), (0.16, y + 4.48), (0.05, y + 4.6), (0.12, y + 4.72), (0.0, y + 4.95)], 14, GILT, smooth=True)
    for r, yy, n in ((3.12, y + 0.82, 32), (1.62, y + 2.74, 22), (0.76, y + 3.84, 16)):
        add(part, "water", [V3(x + r * math.cos(math.tau * k / n), yy, z + r * math.sin(math.tau * k / n)) for k in range(n)], [UP] * n, [WHITE] * n, [tuple(range(n))])
    lathe(far, "stone", x, z, [(3.55, y), (3.55, y + 0.94), (3.1, y + 0.94), (3.1, y + 0.8), (0.4, y + 0.8), (0.4, y + 2.3), (1.75, y + 2.75), (0.3, y + 2.75), (0.25, y + 3.5), (0.8, y + 3.85), (0.0, y + 4.5)], 12, FAR)
    for px, pz in ((-9, 18), (9, 18), (-14, 36), (14, 36)):
        lathe(part, "metal", px, pz, [(0.26, y), (0.26, y + 0.14), (0.16, y + 0.26), (0.08, y + 0.4), (0.06, y + 1.5), (0.1, y + 1.56), (0.06, y + 1.62), (0.045, y + 3.0), (0.15, y + 3.06), (0.0, y + 3.07)], 8, IRON, smooth=True)
        block(part, "lantern", (px, y + 3.32, pz), (0.28, 0.46, 0.28), WHITE, b=0.01)
        for a in (-1, 1):
            for b in (-1, 1):
                block(part, "metal", (px + a * 0.16, y + 3.32, pz + b * 0.16), (0.03, 0.52, 0.03), IRON, b=0.004)
        lathe(part, "metal", px, pz, [(0.29, y + 3.56), (0.23, y + 3.64), (0.06, y + 3.82), (0.0, y + 3.98)], 8, IRON)


def garden():
    """Clipped hedges along the drive, cones and flower beds on the lawns."""
    part, far = ("Garden", "near"), ("Garden", "far")
    for s in (-1, 1):
        clipped(part, (s * 5.5, GROUND + 0.5, 51.5), (1.2, 1.0, 9.0), flowers=20)
        block(far, "leaf", (s * 5.5, GROUND + 0.5, 51.5), (1.2, 1.0, 9.0), (0.45, 0.58, 0.3), b=0.0)
        for k in range(6):
            x = s * (ARC_R + 8.0 + k * 6.0)
            clipped(part, (x, GROUND, 30.0), 0.85, cone=2.7, ball=True, flowers=0)
            lathe(far, "leaf", x, 30.0, [(0.85, GROUND), (0.0, GROUND + 2.6)], 7, (0.45, 0.58, 0.3))
            clipped(part, (x, GROUND + 0.2, 34.0), (2.4, 0.4, 1.4), flowers=46)
            for a, b, w, d in ((0, 0.78, 2.7, 0.16), (0, -0.78, 2.7, 0.16), (1.28, 0, 0.16, 1.4), (-1.28, 0, 0.16, 1.4)):     # stone edging
                block(part, "ashlar", (x + a, GROUND + 0.1, 34.0 + b), (w, 0.26, d), mul(PALE, 0.9), b=0.03)


# ---------- Rooms, weathering ----------

def room_of(p):
    """The room a point of an outside wall's inner side belongs to (palace.gd, _room_defs)."""
    x, y, z = p
    if not -0.05 < y < TOP + 0.01:
        return None
    if abs(x) < HW + 0.07 and abs(z) < HD + 0.07:
        name = "Foyer" if abs(x) < 9 else ("Ball" if x < 0 else "Dining") if abs(x) < 24 else ("Library" if x < 0 else "Audience")
        return ("Upper" if y > PH1 else "") + name
    x0, z0, x1, z1 = WING
    if x0 - 0.07 < x < x1 + 0.07 and z0 - 0.07 < z < -FACE and y < WH1 + 0.01:
        return "Kitchen" if z > -29 else "Servants"
    return None


def weather(chunk, slot, v, n, c):
    """Rain under the cornices and sills, damp at the foot, a little green on the ledges."""
    if slot != "ashlar":
        return c
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    along = x + z * 1.013
    wall_ = np.abs(n[:, 1]) < 0.5
    k = 0.90 + 0.13 * noise(along * 2.1, y * 0.2, 1) * wall_ + 0.07 * ~wall_ + 0.05 * noise(along * 0.4, y * 0.4, 2)
    c = c * np.minimum(k, 1.08)[:, None]
    damp = (1 - step(-0.7, 0.35 + 0.7 * noise(along * 0.7, y * 0, 5), y)) * wall_ * 0.4
    up = step(0.4, 0.9, n[:, 1]) * step(0.5, 0.8, noise(x * 1.3, z * 1.3 + y, 6)) * 0.4
    for m in (damp, up):
        c = c * (1 - m[:, None]) + c * np.array((0.55, 0.62, 0.40)) * m[:, None]
    return c


if __name__ == "__main__":
    stonework.room_of, stonework.IN_CHUNKS, stonework.CUTS = room_of, ("Front", "Back", "Wing"), [9.0, 24.0, 29.0]
    main_block()
    portico()
    wing()
    arcade()
    fountain()
    garden()
    finish(OUT, weather, [(-70, -58, 70, 58, GROUND), (-HW, -HD, HW, HD, 0.0), (-HW, -HD, HW, HD, PH1), (-HW, -HD, HW, HD, TOP), (WING[0], WING[1], WING[2], WING[3], 0.0)], {"ashlar": 0.55, "slate": 0.6, "paint": 0.6})
