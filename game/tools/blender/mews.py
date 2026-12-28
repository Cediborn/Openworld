"""The Old Mews: the last king's falconer's hide in the hills above Whitecrest, modelled in
Blender for scripts/old_mews.gd (HouseKit.piece):

  Mews       a low hut of field stone, half sunk in the bank behind it, under a thatch gone green;
             the crowned tree of Caldor over its door, with somebody's chisel through it; and an
             open lean-to at its right hand where the birds sit out of the wind, on a long rail
  MewsTree   the stone over its door: the crowned tree of Caldor
  MewsBlock  a turned block on a spike: where a falcon stands when the weather is good
  MewsBath   the birds' stone bath
  MewsPole   a tall pole with an iron falcon turning on it

    python mews.py            (bpy from pip, or: blender -b -P mews.py)

Writes assets/sites/mews_kit.glb. Everything is laid stone by stone and board by board with
farm_kit.py's and stonework.py's tools. Origins are given with each piece; y = 0 is the ground.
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
from farm_kit import HAY, IRON_, WARM, XF, baulk, boards, bucket, emit, heap, level, plank, rod, strap, thatch, turned, turned_ring

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/sites/mews_kit.glb")
MW, MD, T = 7.4, 4.8, 0.52          # outside measures of the hut (x, z), and how thick its walls are
EAVE, RIDGE = 2.28, 4.35
DOOR = (-2.35, 0.0, -1.27, 1.96)    # in the +z wall: u0, v0, u1, v1
WIN = (0.15, 0.98, 2.85, 1.98)
SIDE = 4.3                          # the lean-to runs from the hut's +x wall this far

# Caldor's crowned tree, for the lintel: trunk, branches, crown.
TREE = [(-0.08, -0.5), (0.08, -0.5), (0.06, -0.18), (0.26, -0.24), (0.45, -0.10), (0.52, 0.12), (0.40, 0.30), (0.22, 0.36), (0.26, 0.40), (0.30, 0.66),
        (0.15, 0.52), (0.0, 0.74), (-0.15, 0.52), (-0.30, 0.66), (-0.26, 0.40), (-0.22, 0.36), (-0.40, 0.30), (-0.52, 0.12), (-0.45, -0.10), (-0.26, -0.24), (-0.06, -0.18)]


def mews():
    """Origin: the middle of the hut's floor; the door looks to +z. The solid parts are OldMews's."""
    a = At("Mews")
    p, o = a.part, a.o
    hw, hd = MW / 2, MD / 2
    F = {}
    for face, at in (("+z", hd), ("-z", hd), ("+x", hw), ("-x", hw)):
        F[face] = Flat(face, at)
        F[face].O = F[face].O + o
    base = mul(GREY, 1.02)
    # Walls, outside and in. The stones run down into the bank.
    for face in ("+z", "-z", "+x", "-x"):
        h = hw if face[1] == "z" else hd
        holes = [DOOR, WIN] if face == "+z" else []
        stones(p, F[face], -h, h, -1.0, EAVE, holes=holes, course=0.27, length=0.55, base=base, proud=0.075, vary=1.0)
        q = Flat({"+z": "-z", "-z": "+z", "+x": "-x", "-x": "+x"}[face], 0.0)
        q.O = o + F[face].N * ((hd if face[1] == "z" else hw) - T)
        mirrored = [(-b[2], b[1], -b[0], b[3]) for b in holes]
        stones(p, q, -h + T, h - T, -0.05, EAVE + 0.1, holes=mirrored, course=0.31, length=0.62, base=mul(base, 0.92), proud=0.03, vary=0.7)
    f = F["+z"]
    for b in (DOOR, WIN):
        reveal(p, "ashlar", f, b[0], b[1], b[2], b[3], 0.03, -T - 0.02, mul(base, 0.95), head=False)
        l, n = b[2] - b[0] + 0.62, 3
        for k in range(n):          # hewn lintels, side by side through the wall
            baulk(p, f.p(b[0] - 0.31, b[3] + 0.095, 0.03 - T * (k + 0.35) / n), f.p(b[2] + 0.31, b[3] + 0.095, 0.03 - T * (k + 0.35) / n), T / n - 0.01, 0.19, face=(0, 0, 1), wane=0.01)
    # The step up and the sill.
    block(p, "ashlar", f.p((DOOR[0] + DOOR[2]) / 2, -0.10, 0.18), (1.5, 0.2, 0.62), mul(GREY, 1.2), b=0.04)
    block(p, "ashlar", f.p((DOOR[0] + DOOR[2]) / 2 + 0.06, -0.31, 0.56), (1.8, 0.24, 0.66), mul(GREY, 1.08), b=0.05)
    block(p, "ashlar", f.p((DOOR[0] + DOOR[2]) / 2, -0.03, -T / 2), (1.12, 0.1, T + 0.05), mul(GREY, 1.1), b=0.02)
    block(p, "ashlar", f.p((WIN[0] + WIN[2]) / 2, WIN[1] - 0.05, -T / 2 + 0.07), (WIN[2] - WIN[0] + 0.24, 0.11, T + 0.16), mul(GREY, 1.25), b=0.03)
    # The stone over the door: the crowned tree, and a chisel's work across it.
    c = f.p((DOOR[0] + DOOR[2]) / 2, 2.4, 0.045)
    turned(0.0, c)
    level()
    # Bars for the birds' window, upright, so that no feather catches.
    for k in range(9):
        u = WIN[0] + (WIN[2] - WIN[0]) * (k + 0.5) / 9
        rod(p, "oak", [f.p(u, WIN[1] - 0.02, -0.2), f.p(u + rnd.uniform(-0.01, 0.01), WIN[3] + 0.04, -0.2)], 0.022, mul(WARM, rnd.uniform(0.85, 1.05)), 6)
    # Its shutter, one long board flap propped open with a stick.
    turned(0.0, f.p((WIN[0] + WIN[2]) / 2, WIN[3] + 0.10, 0.10), -math.radians(62.0))
    g = Flat("+z", 0.0)
    line = lambda y: (lambda _u: y)
    boards(p, "grey", g, -1.42, 1.42, line(-1.06), line(0.0), t=0.03, d=0.0, col=(1.0, 0.95, 0.88), width=(0.2, 0.3), segs=1, rag=0.02)
    for y in (-0.2, -0.86):
        plank(p, "oak", V3(-1.36, y, 0.032), V3(1.36, y, 0.032), 0.11, 0.032, (0, 0, 1), WARM, segs=2)
    level()
    rod(p, "oak", [f.p(1.95, WIN[1] + 0.02, 0.10), f.p(1.99, WIN[3] - 0.34, 0.94)], 0.02, mul(WARM, 0.9), 6)
    # The door: planks, standing half open.
    turned(math.radians(-68.0), f.p(DOOR[0] + 0.03, 0.03, -T + 0.12))
    boards(p, "board", g, 0.0, 1.03, line(0.02), line(1.88), t=0.036, col=(0.92, 0.86, 0.78), width=(0.19, 0.27), segs=2, rag=0.02)
    for y in (0.34, 1.5):
        plank(p, "oak", V3(0.03, y, -0.036), V3(1.0, y, -0.036), 0.13, 0.034, (0, 0, -1), WARM, segs=1)
        strap(p, V3(0.0, y, 0.024), V3(0.74, y, 0.024), 0.05, 0.012, (0, 0, 1))
    rod(p, "metal", [V3(0.9, 0.92, 0.03), V3(0.9, 0.96, 0.08), V3(0.9, 1.1, 0.08), V3(0.9, 1.14, 0.03)], 0.011, mul(IRON_, 1.6), 6)
    level()
    # The gables over the stone: weathered boards, lapped.
    rise = RIDGE - EAVE
    for face in ("+x", "-x"):
        q = F[face]
        y = EAVE + 0.02
        while y < RIDGE - 0.3:
            h = rnd.uniform(0.2, 0.26)
            half = hd * (1 - (y + h * 0.5 - EAVE) / rise) + 0.03
            if half > 0.12:
                plank(p, "board", q.p(-half, y + h / 2, 0.03 + rnd.uniform(-0.004, 0.004)), q.p(half, y + h / 2, 0.03), h + 0.05, 0.028, q.N + UP * 0.1, mul((0.9, 0.86, 0.8), rnd.uniform(0.7, 1.02)), segs=max(1, round(half)), edge=0.005, back=0.0)
            y += h
    # Roof timbers, showing under the eaves and inside.
    for s in (-1, 1):
        baulk(p, o + V3(-hw - 0.3, EAVE + 0.06, s * (hd - 0.24)), o + V3(hw + 0.3, EAVE + 0.06, s * (hd - 0.24)), 0.17, face=(0, 0, 1))
        for i in range(9):
            x = -hw + 0.12 + (MW - 0.24) * i / 8
            sl = math.atan2(rise, hd)
            e = V3(x + rnd.uniform(-0.03, 0.03), EAVE + 0.10 - 0.44 * math.sin(sl), s * (hd + 0.44 * math.cos(sl)))
            plank(p, "oak", o + e, o + V3(x, RIDGE - 0.02, s * 0.03), 0.085, 0.09, (1, 0, 0), mul(WARM, rnd.uniform(0.7, 0.95)), segs=2, edge=0.012, wane=0.007)
    for x in (-1.3, 1.3):
        baulk(p, o + V3(x, EAVE + 0.17, -hd + 0.1), o + V3(x, EAVE + 0.17, hd - 0.1), 0.17, face=(1, 0, 0), wane=0.012)
    XF[1] = V3(0, 0, 0) + o * V3(0, 1, 1)
    thatch(p, o[0] - hw - 0.42, o[0] + hw + 0.42, EAVE + 0.16, RIDGE + 0.05, hd, 0.52, 0.34, sag=0.17)
    level()
    # A stone chimney at the bank end, not quite straight.
    for k in range(9):
        y = 2.2 + 0.29 * k
        for (dx, dz, wx, wz) in ((-0.21, 0.0, 0.26, 0.66), (0.21, 0.0, 0.26, 0.66), (0.0, 0.27, 0.30, 0.2), (0.0, -0.27, 0.30, 0.2)):
            block(p, "ashlar", o + V3(-hw + 0.42 + dx + 0.012 * k * 0.6, y, -0.5 + dz), (wx + rnd.uniform(-0.03, 0.03), 0.27, wz + rnd.uniform(-0.03, 0.03)), stone_tone(base, 0.9), yaw=rnd.uniform(-0.05, 0.05), b=0.03)
    for (dx, dz) in ((-0.17, 0), (0.17, 0)):
        block(p, "ashlar", o + V3(-hw + 0.49 + dx, 4.84, -0.5), (0.36, 0.09, 0.78), mul(GREY, 1.15), yaw=rnd.uniform(-0.04, 0.04), b=0.03)
    # ---------- The lean-to ----------
    x0, x1, zf, zb = hw + 0.02, hw + SIDE, 1.75, -1.55
    posts = [(x1 - 0.12, zf), (x1 - 0.12, zb), ((x0 + x1) / 2 + 0.1, zf), (x0 + 0.12, zf)]
    for (x, z) in posts:
        baulk(p, o + V3(x, -0.6, z), o + V3(x + rnd.uniform(-0.03, 0.03), 2.0 if z > 0 else 2.42, z), 0.15, face=(0, 0, 1), wane=0.014)
        block(p, "ashlar", o + V3(x, -0.42, z), (0.4, 0.3, 0.4), mul(GREY, 1.1), yaw=rnd.uniform(-0.3, 0.3), b=0.05)
    baulk(p, o + V3(x0 - 0.05, 2.04, zf), o + V3(x1 + 0.25, 2.0, zf), 0.15, face=(0, 0, 1), wane=0.012)
    baulk(p, o + V3(x0 - 0.05, 2.46, zb), o + V3(x1 + 0.25, 2.44, zb), 0.15, face=(0, 0, 1), wane=0.012)
    for i in range(7):
        x = x0 + 0.1 + (x1 - x0 + 0.05) * i / 6
        plank(p, "oak", o + V3(x, 1.98, zf + 0.42), o + V3(x + rnd.uniform(-0.04, 0.04), 2.58, zb - 0.35), 0.08, 0.075, (1, 0, 0), mul(WARM, rnd.uniform(0.75, 0.95)), segs=2, edge=0.012, wane=0.008)
    # Its roof: long split boards with turf creeping over the back edge.
    x = x0 - 0.02
    while x < x1 + 0.32:
        w = min(rnd.uniform(0.2, 0.32), x1 + 0.34 - x)
        for lift, sc in ((0.055, 0.82), (0.085, 1.0)):
            xx = x + (0.0 if lift > 0.06 else w * 0.5)
            plank(p, "grey", o + V3(xx + w / 2, 1.99 + lift, zf + 0.5 + rnd.uniform(-0.05, 0.05)), o + V3(xx + w / 2, 2.62 + lift, zb - 0.42), w - 0.008, 0.026, (0, 1, 0.15), mul((0.66, 0.63, 0.58), sc * rnd.uniform(0.62, 1.05)), segs=6, edge=0.006, back=0.0)
        x += w
    # Its back: wattle boards against the wind.
    q = Flat("+z", zb)
    q.O = q.O + o
    boards(p, "grey", q, x0 + 0.02, x1 - 0.04, line(-0.5), line(2.4), t=0.03, d=0.06, col=(0.95, 0.9, 0.84), width=(0.17, 0.27), segs=2)
    # The rail the birds sit on, padded, with a cloth hung from it so that nobody swings under.
    baulk(p, o + V3(x0 + 0.25, 1.28, -0.35), o + V3(x1 - 0.3, 1.28, -0.35), 0.10, face=(0, 0, 1), wane=0.004)
    for xx in (x0 + 0.5, x1 - 0.55):
        baulk(p, o + V3(xx, -0.55, -0.35), o + V3(xx, 1.24, -0.35), 0.10, face=(0, 0, 1), wane=0.006)
    n = 26
    top, bot = [], []
    for i in range(n + 1):
        u = i / n
        xx = x0 + 0.62 + (x1 - x0 - 1.3) * u
        top.append(o + V3(xx, 1.23, -0.35 + 0.012 * math.sin(i * 1.7)))
        bot.append(o + V3(xx + 0.01 * math.sin(i), 0.62 + 0.03 * math.sin(i * 0.9) + rnd.uniform(-0.012, 0.012), -0.35 + 0.05 * math.sin(i * 1.35)))
    for i in range(n):
        nn = unit(np.cross(top[i + 1] - top[i], bot[i] - top[i]))
        shade = 0.82 + 0.18 * math.sin(i * 1.35 + 0.8)
        cc = [mul((0.36, 0.33, 0.27), shade), mul((0.36, 0.33, 0.27), shade), mul((0.27, 0.245, 0.2), shade), mul((0.27, 0.245, 0.2), shade)]
        add(p, "cloth", [top[i], top[i + 1], bot[i + 1], bot[i]], [-nn] * 4, cc, [(0, 1, 2, 3)])
    # Under the roof: a bench along the wall with a lantern, gloves, a tub and a bucket.
    plank(p, "board", o + V3(x0 + 0.3, 0.46, 1.12), o + V3(x0 + 1.75, 0.46, 1.16), 0.36, 0.05, (0, 1, 0), mul((0.95, 0.9, 0.82), 0.95), segs=2)
    for xx in (x0 + 0.5, x0 + 1.55):
        plank(p, "oak", o + V3(xx, -0.3, 1.14), o + V3(xx, 0.44, 1.14), 0.3, 0.05, (1, 0, 0), WARM, segs=1)
    bucket(p, o + V3(x1 - 0.65, -0.03, 0.95))
    return a


def tree_stone():
    """The stone over the door, on its own so that it can be set as the hut's keystone. Origin: its middle, on the wall's face."""
    a = At("MewsTree")
    f = Flat("+z", 0.0)
    f.O = a.o.copy()
    p = a.part
    dark, pale = mul(GREY, 0.42), mul(GREY, 1.75)
    block(p, "ashlar", f.p(0, 0, 0.0), (1.06, 0.72, 0.2), mul(GREY, 1.2), b=0.04)
    n = 28                      # a round field cut back into it, with a raised rim
    ring_ = [(math.cos(math.tau * k / n), math.sin(math.tau * k / n)) for k in range(n)]
    add(p, "ashlar", [f.p(0.285 * x, 0.285 * y, 0.104) for x, y in ring_], [f.N] * n, [dark] * n, [tuple(range(n))])
    for (r0, d0), (r1, d1), c in (((0.335, 0.10), (0.325, 0.135), mul(GREY, 0.9)), ((0.325, 0.135), (0.297, 0.135), mul(GREY, 1.45)), ((0.297, 0.135), (0.284, 0.104), mul(GREY, 0.55))):
        pts, ns, cs, fc = [], [], [], []
        for k, (x, y) in enumerate(ring_):
            pts += [f.p(r0 * x, r0 * y, d0), f.p(r1 * x, r1 * y, d1)]
            m = unit(V3(x, y, 0) * (d1 - d0) + V3(0, 0, 1) * (r0 - r1))
            ns += [m, m]
            cs += [c, c]
            j = (k + 1) % n
            fc.append((2 * k, 2 * j, 2 * j + 1, 2 * k + 1))
        add(p, "ashlar", pts, ns, cs, fc)
    carving(p, f, 0.0, -0.035, 0.40, 0.10, 0.145, pale, TREE)
    for (x0, y0, x1, y1, w) in ((-0.23, 0.17, 0.20, -0.17, 0.017), (-0.15, 0.22, 0.24, -0.09, 0.012), (-0.25, 0.04, 0.05, -0.22, 0.014)):      # somebody meant to cut it off
        d = V3(x1 - x0, y1 - y0, 0)
        l = float(np.linalg.norm(d))
        for t0, t1, k in ((0.0, 0.38, 1.0), (0.41, 0.66, 0.8), (0.70, 1.0, 0.65)):
            c0 = V3(x0, y0, 0) + d * (t0 + t1) / 2
            block(p, "ashlar", f.p(c0[0], c0[1], 0.142), (l * (t1 - t0), w * k, 0.012), mul(GREY, 0.22), axes=(unit(d), unit(V3(-d[1], d[0], 0)), V3(0, 0, 1)), b=0.003)


def perch():
    """Origin: the ground under it."""
    a = At("MewsBlock")
    p, o = a.part, a.o
    XF[1] = o
    turned_ring(p, "oak", [(0.0, 0.16), (0.055, 0.17), (0.075, 0.24), (0.115, 0.36), (0.128, 0.42), (0.128, 0.455), (0.118, 0.47), (0.0, 0.47)], 14, mul(WARM, 1.05), "y", vary=0.10)
    turned_ring(p, "hay", [(0.0, 0.468), (0.112, 0.47), (0.118, 0.485), (0.10, 0.505), (0.0, 0.51)], 14, (0.33, 0.40, 0.17), "y", vary=0.2)
    rod(p, "metal", [V3(0, -0.2, 0), V3(0, 0.18, 0)], 0.014, mul(IRON_, 1.4), 6)
    rod(p, "metal", [V3(0.034 * math.cos(t), 0.12, 0.034 * math.sin(t)) for t in [math.tau * k / 10 for k in range(11)]], 0.006, mul(IRON_, 1.8), 5)
    level()


def bath():
    """Origin: the ground at its middle; the water is the game's."""
    a = At("MewsBath")
    p, o = a.part, a.o
    prof = [(0.0, -0.1), (0.46, -0.1), (0.53, 0.02), (0.56, 0.15), (0.54, 0.185), (0.485, 0.19), (0.45, 0.165), (0.36, 0.09), (0.0, 0.07)]
    n = 22
    pts, ns, cs, faces = [], [], [], []
    for j in range(n):
        t = math.tau * j / n
        w = 1.0 + 0.035 * math.sin(3 * t + 0.6) + 0.02 * math.sin(7 * t)
        for i, (r, y) in enumerate(prof):
            pts.append(o + V3(r * w * math.cos(t) * 1.25, y + 0.008 * math.sin(5 * t + i), r * w * math.sin(t)))
            q0, q1 = prof[max(i - 1, 0)], prof[min(i + 1, len(prof) - 1)]
            d = (q1[0] - q0[0], q1[1] - q0[1])
            ns.append(unit(V3(d[1] * math.cos(t), -d[0], d[1] * math.sin(t))))
            cs.append(mul(GREY, (0.62 if i > 5 else 1.05) * rnd.uniform(0.94, 1.05)))
    m = len(prof)
    for j in range(n):
        k = (j + 1) % n
        for i in range(m - 1):
            faces.append((j * m + i, k * m + i, k * m + i + 1, j * m + i + 1))
    add(p, "ashlar", pts, ns, cs, faces)


def pole():
    """Origin: the ground at its foot. An iron falcon turns on top of it."""
    a = At("MewsPole")
    p, o = a.part, a.o
    pts = [V3(0, -0.7, 0), V3(0.02, 1.2, 0.01), V3(-0.01, 2.8, 0.02), V3(0.03, 4.3, -0.01), V3(0.02, 5.6, 0)]
    XF[1] = o
    for q0, q1, r in zip(pts, pts[1:], (0.072, 0.062, 0.052, 0.042)):
        rod(p, "oak", [q0, q1], r, mul(WARM, 0.9), 8)
    for k in range(5):
        t = 2.4 * k
        c = V3(0.22 * math.cos(t), 0.02, 0.22 * math.sin(t))
        level()
        block(p, "ashlar", o + c, (0.3, 0.26, 0.24), stone_tone(GREY, 0.9), yaw=t, b=0.05)
        XF[1] = o
    rod(p, "metal", [V3(0.02, 5.55, 0), V3(0.02, 6.05, 0)], 0.012, mul(IRON_, 1.5), 6)
    # The falcon, stooping: cut out of plate.
    shape = [(-0.40, 0.02), (-0.20, 0.07), (-0.06, 0.10), (-0.02, 0.24), (0.08, 0.36), (0.20, 0.42), (0.12, 0.26), (0.14, 0.12), (0.24, 0.10), (0.33, 0.115), (0.40, 0.07), (0.34, 0.03), (0.22, 0.0),
             (0.06, -0.05), (-0.10, -0.05), (-0.24, -0.06), (-0.44, -0.12), (-0.36, -0.04)]
    from mathutils.geometry import tessellate_polygon
    from mathutils import Vector
    tris = tessellate_polygon([[Vector((x, y, 0)) for x, y in shape]])
    for s in (-1, 1):
        q = [V3(0.02 + x * 1.15, 6.06 + y * 1.15, s * 0.006) for x, y in shape]
        emit(p, "metal", q, [V3(0, 0, s)] * len(q), [mul(IRON_, 1.7)] * len(q), [tuple(t) for t in tris])
    level()


def weather(chunk, slot, v, n, c):
    """Moss on the thatch's shoulders and the north side, damp and green at the foot of the stones."""
    o = np.array(origins[chunk])
    y = v[:, 1] - o[1]
    if slot == "ashlar":
        damp = 1 - step(0.05, 1.0, y)
        k = np.clip(noise(v[:, 0] * 1.3 + 2.0, v[:, 2] * 1.3 + y, 5) * 1.6 - 0.55, 0, 1) * (0.35 + 0.65 * damp)
        c = c * (1 - damp[:, None] * 0.25)
        return c * (1 - k[:, None] * 0.6) + np.array((0.20, 0.27, 0.10)) * k[:, None] * 0.6
    if slot == "grey":
        k = np.clip(noise(v[:, 0] * 1.5, v[:, 2] * 1.5 + y, 9) * 2.0 - 0.72, 0, 1) * step(0.3, 0.8, n[:, 1])
        return c * (1 - k[:, None] * 0.6) + np.array((0.19, 0.25, 0.09)) * k[:, None] * 0.6
    if slot == "thatch":
        up = step(0.2, 0.7, n[:, 1])
        k = np.clip(noise(v[:, 0] * 0.6 + 1.1, (v[:, 2] + y) * 0.65, 7) * 1.9 - 0.45, 0, 1) * up
        k = np.clip(k + 0.35 * up * step(0.0, 2.2, -(v[:, 2] - o[2])), 0, 1)      # the side to the hill is greener
        c = c * (1 - 0.22 * np.clip(noise(v[:, 0] * 2.3, y * 0.35, 11) * 1.5 - 0.45, 0, 1) * up)[:, None]
        return c * (1 - k[:, None] * 0.8) + np.array((0.15, 0.215, 0.075)) * k[:, None] * 0.8
    return c


if __name__ == "__main__":
    for make in (mews, tree_stone, perch, bath, pole):
        make()
    finish(OUT, weather, [(o[0] - 8, o[2] - 8, o[0] + 9, o[2] + 8, -0.02) for o in origins.values()], {"ashlar": 0.45, "oak": 0.42, "board": 0.42, "grey": 0.45, "hay": 0.6, "thatch": 0.45, "cloth": 0.5}, origins, uv_slots=("oak", "board", "grey", "hay", "thatch"))
