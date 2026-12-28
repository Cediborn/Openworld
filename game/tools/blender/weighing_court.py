"""The Weighing Court and the treasury of Kesargarh (act 3): a paved court behind the fort's rear gate where the king is
weighed on his birthday, and at the end of it a treasury cut into a table mountain, with steps along its walls for what
the treasurer keeps there.

    python weighing_court.py [--look]     (bpy) -> assets/sites/weighing_court.glb, data/sites/weighing_court.json
                                                   assets/sites/great_scales.glb (post, beam, pan: they move)
                                                   assets/sites/fire_basket.glb

In Blender: the fort is towards -Y, the mountain towards +Y, the middle of the scales at 0. Its stones are only names
here (scripts/sandstone.gd puts them on).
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
import jharna as J  # noqa: E402
import bazaar as Z  # noqa: E402
from howdah import blind_arch  # noqa: E402

GAME = J.GAME
R = random.Random(31)
IX = 19.0                  # the open court: half its width,
Y0, Y1 = -19.0, 15.5       # and from the fort's end to the treasury's steps
CX = 23.6                  # the cloisters' back wall
FY = 17.4                  # the treasury's front
HX, HY = 15.0, 36.0        # the hall inside: half its width, and its back wall
HH = 8.2                   # and how high it is
CART = -11.0               # where the carts come in, on the -X side
TIER = (2.0, 0.55)         # a step for the gold to stand on: deep, high
TIERS = 4


def cloister(S, side):
    """A flat-roofed walk along the court, an arch to every bay; its roof can be walked on."""
    S.chunk("cloister_%s" % ("w" if side < 0 else "e"))
    z, H, n = 0.30, 4.3, 9
    ya, yb = Y0 + 0.4, Y1 - 0.4
    top = z + H
    xf, xb = side * IX, side * CX
    ys = [ya + (yb - ya) * i / n for i in range(n + 1)]
    cart = [i for i in range(n) if side < 0 and ys[i] < CART < ys[i + 1]]
    mid = (xf + xb) / 2
    # the floor, but for where the carts go through
    for a, b in ([(ya - 0.4, yb + 0.4)] if not cart else [(ya - 0.4, ys[cart[0]] + 0.2), (ys[cart[0] + 1] - 0.2, yb + 0.4)]):
        S.box("Paving", (mid, (a + b) / 2, z / 2 - 0.2), (CX - IX + 0.7, b - a, z + 0.4), faces=["+z", "-x", "+x", "-y", "+y"])
        S.box("Trim", (xf - side * 0.40, (a + b) / 2, z - 0.05), (0.16, b - a, 0.14), collide=False)
        S.floor(mid, (a + b) / 2, CX - IX + 0.7, b - a, z)
    for i, y in enumerate(ys):
        J.pillar(S, xf, y, z, top - 0.95, 0.25, arms=False)
        S.box("Trim", (xf, y, top - 0.80), (0.60, 0.60, 0.32), collide=False)
        S.box("Trim", (xf - side * 0.34, y, top - 0.36), (0.36, 0.22, 0.30), collide=False)
    w = ys[1] - ys[0]
    for i in range(n):
        c = (ys[i] + ys[i + 1]) / 2
        S.arch_panel("Ashlar", (xf, c), math.pi / 2, w - 0.44, 0.44, top - 1.75, top, "cusped", 12)
        S.collide((xf, c, top - 0.35), (0.44, w, 0.7))
        if i in cart:
            S.wall("Ashlar", (xb, ys[i]), (xb, ys[i + 1]), -0.3, top, 0.6, [{"at": w / 2, "w": 3.0, "h": 3.7, "arch": "pointed"}], arch="pointed")
        else:
            S.seg("Ashlar", (xb, ys[i]), (xb, ys[i + 1]), -0.3, top, 0.6)
            blind_arch(S, xb - side * 0.305, c, 0.0 if side < 0 else math.pi, z + 0.35, 1.7, 2.7, window=i % 2 == 0)
        blind_arch(S, xb + side * 0.305, c, math.pi if side < 0 else 0.0, 0.7, 1.7, 2.7, window=i % 2 == 1) if i not in cart else None
    S.slab("Ashlar", min(xf, xb) - 0.3, ya - 0.4, max(xf, xb) + 0.3, yb + 0.4, top + 0.34, 0.34)
    o = 0.85
    f = -side
    S.face("Trim", [(xf, ya - 0.4, top + 0.12), (xf, yb + 0.4, top + 0.12), (xf + f * o, yb + 0.4, top - 0.16), (xf + f * o, ya - 0.4, top - 0.16)], hint=(0, 0, 1))
    S.face("Trim", [(xf, ya - 0.4, top + 0.0), (xf, yb + 0.4, top + 0.0), (xf + f * o, yb + 0.4, top - 0.24), (xf + f * o, ya - 0.4, top - 0.24)], hint=(0, 0, -1))
    S.face("Trim", [(xf + f * o, ya - 0.4, top - 0.24), (xf + f * o, yb + 0.4, top - 0.24), (xf + f * o, yb + 0.4, top - 0.16), (xf + f * o, ya - 0.4, top - 0.16)], hint=(f, 0, 0))
    J.balustrade(S, (xf - f * 0.10, ya - 0.4), (xf - f * 0.10, yb + 0.4), top + 0.34, 0.72, 0.24)
    S.merlons("Ashlar", (xb + side * 0.1, ya - 0.4), (xb + side * 0.1, yb + 0.4), top + 0.34, 0.36, w=0.6, gap=0.35, h=0.95)
    for q in (0.18, 0.5, 0.82):
        Z.kiosk(S, mid, ya + (yb - ya) * q, top + 0.34, 1.15)
    for i in range(1, n, 2):
        S.light((mid, ys[i], top - 0.9), 9.0)
    # what stands about in the shade: chests, jars, rolled carpets
    for k in range(5):
        i = R.choice([q for q in range(n) if q not in cart])
        y = (ys[i] + ys[i + 1]) / 2 + R.uniform(-0.8, 0.8)
        x = xb - side * R.uniform(0.75, 1.1)
        if k % 2 == 0:
            for q in range(3):
                J.jar(S, x - side * 0.1 * q, y - 0.6 + 0.6 * q, z, R.uniform(0.8, 1.2))
        else:
            S.box("Wood", (x, y, z + 0.28), (0.62, 1.05, 0.56), R.uniform(-0.1, 0.1))
            for q in (-0.36, 0.0, 0.36):
                S.box("Brass", (x, y + q, z + 0.285), (0.65, 0.05, 0.59), 0.0, collide=False)


def fort_end(S):
    """Towards the fort's rear gate: a tall arch, and a wall with blind arches on either side of it."""
    S.chunk("fort_end")
    keep = Z.SX
    Z.SX = 0.0
    y = Y0 - 1.4
    Z.arch(S, y)
    Z.SX = keep
    H = 5.0
    for q in (-1, 1):
        a, b = q * 6.2, q * (CX + 0.3)
        S.seg("Ashlar", (a, y), (b, y), -0.3, H, 0.9)
        for zz in (H - 0.55, H):
            S.box("Trim", ((a + b) / 2, y, zz - 0.06), (abs(b - a), 1.12, 0.14), collide=False)
        S.merlons("Ashlar", (min(a, b), y - 0.22), (max(a, b), y - 0.22), H, 0.40, w=0.6, gap=0.35, h=0.95)
        n = 6
        for i in range(n):
            x = a + (b - a) * (i + 0.5) / n
            for s in (-1, 1):
                blind_arch(S, x, y + s * 0.452, s * math.pi / 2, 0.55, 1.75, 3.2, window=(i + (s > 0)) % 2 == 0)
        # the wall goes on to the cloister
        S.seg("Ashlar", (q * CX, y), (q * CX, Y0 + 0.1), -0.3, H, 0.6)


def floor(S):
    """Paving in rings round the scales, a star of darker lines, and the drain that nobody ever needed."""
    S.chunk("floor")
    n = 48
    rings = [2.6, 5.2, 7.8, 10.4, 13.0, 15.6]
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            t0, t1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            P = lambda r, t: (r * math.cos(t), r * math.sin(t) - 0.5, 0.07)
            r = b - 0.16
            S.face("Paving", [P(a, t0), P(r, t0), P(r, t1), P(a, t1)], hint=(0, 0, 1))
            S.face("Trim", [P(r, t0), P(b, t0), P(b, t1), P(r, t1)], hint=(0, 0, 1))
    # under it and out to the walls
    for i in range(8):
        for j in range(8):
            w, d = 2 * (IX + 0.3) / 8, (FY - Y0 + 3.2) / 8
            S.box("Paving", (-IX - 0.3 + w * (i + 0.5), Y0 - 2.6 + d * (j + 0.5), -0.2), (w, d, 0.5), faces=["+z"], collide=False)
    S.floor(0, (Y0 + FY) / 2, 2 * IX, FY - Y0 + 4, 0.07)
    # the way out for the carts, and the first steps outside
    S.box("Paving", (-CX + 1.2, CART + 0.1, -0.21), (CX - IX + 4.5, 3.6, 0.5), faces=["+z", "-x", "-y", "+y"], collide=False)
    # the plinth of the scales
    for r, z0, z1 in ((2.75, 0.0, 0.26), (2.05, 0.26, 0.50), (1.35, 0.50, 0.74)):
        S.prism("Ashlar", (0, 0), r, z0, z1 - 0.06, 12, collide=False)
        S.prism("Trim", (0, 0), r + 0.05, z1 - 0.07, z1, 12, collide=False)
    S.collide((0, 0, 0.13), (4.9, 4.9, 0.26))
    S.collide((0, 0, 0.13), (4.9, 4.9, 0.26), math.pi / 4)
    S.collide((0, 0, 0.36), (2.6, 2.6, 0.72))


def treasury(S):
    """The front: five arches, a storey of closed balconies and blind windows over them, kiosks and a dome on the roof."""
    S.chunk("treasury_front")
    W, H, t = 17.6, 12.4, 1.5
    arches = [(-10.6, 2.6, 4.7), (-5.6, 2.8, 5.1), (0.0, 4.4, 6.7), (5.6, 2.8, 5.1), (10.6, 2.6, 4.7)]
    zf = 0.62                                               # the hall's floor
    S.wall("Ashlar", (-W, FY + t / 2), (W, FY + t / 2), -0.3, 7.9, t, [{"at": x + W, "w": w, "h": h, "z": -0.3, "arch": "cusped"} for x, w, h in arches], arch="cusped")
    S.box("Ashlar", (0, FY + t / 2, (7.9 + H) / 2), (2 * W, t, H - 7.9))
    S.box("Paving", (0, FY + t / 2, zf / 2 - 0.1), (2 * HX - 1.0, t + 0.2, zf + 0.2), faces=["+z", "-y"], collide=True)
    # pillars that stand half out of the wall
    xs = [-W + 0.55, -12.9, -8.1, -3.4, 3.4, 8.1, 12.9, W - 0.55]
    for x in xs:
        J.pillar(S, x, FY - 0.12, 0.0, 7.55, 0.30, arms=False)
        S.box("Trim", (x, FY - 0.25, 7.30), (0.85, 0.55, 0.55), collide=False)
    # frames round the arches
    for x, w, h in arches:
        r = w * 0.5
        S.arch_panel("Trim", (x, FY - 0.03), 0.0, w + 0.55, 0.12, h - r + 0.1, h + 0.55, "cusped", 14)
    # the eave
    for z0, z1, up in ((7.95, 7.45, 1), (7.80, 7.35, -1)):
        S.face("Trim", [(-W, FY, z0), (W, FY, z0), (W + 0.4, FY - 1.35, z1), (-W - 0.4, FY - 1.35, z1)], hint=(0, 0, up))
    S.face("Trim", [(-W - 0.4, FY - 1.35, 7.35), (W + 0.4, FY - 1.35, 7.35), (W + 0.4, FY - 1.35, 7.45), (-W - 0.4, FY - 1.35, 7.45)], hint=(0, -1, 0))
    for i in range(23):
        S.box("Trim", (-W + 0.6 + i * (2 * W - 1.2) / 22, FY - 0.45, 7.44), (0.16, 0.80, 0.26), collide=False)
    # over it: balconies between blind windows
    turn = Turned(S)
    for x in (-10.6, 0.0, 10.6):
        Z.balcony(turn, FY, x, 8.75, 1, 2.6 if x else 3.4, True)
    for i, x in enumerate((-15.4, -7.5, -5.0, -2.9, 2.9, 5.0, 7.5, 15.4)):
        blind_arch(S, x, FY - 0.002, -math.pi / 2, 8.55, 1.5, 2.6, window=i % 2 == 0)
    for z in (8.25, 11.75):
        S.box("Trim", (0, FY - 0.08, z), (2 * W + 0.1, 0.22, 0.18), collide=False)
    S.merlons("Ashlar", (-W, FY + 0.25), (W, FY + 0.25), H, 0.45, w=0.75, gap=0.40, h=1.15)
    # the roof
    S.chunk("treasury_roof")
    S.box("Ashlar", (0, (FY + t + HY) / 2 + 0.3, H - 0.35), (2 * W, HY - FY - t + 0.9, 0.7), faces=["+z", "+y", "-x", "+x"])
    S.floor(0, (FY + HY) / 2, 2 * W, HY - FY, H)
    for q in (-1, 1):
        S.box("Ashlar", (q * (W + HX) / 2 + q * 0.0, (FY + t + HY) / 2 + 0.3, H / 2 - 0.4), (W - HX, HY - FY - t + 0.9, H + 0.4))
        S.merlons("Ashlar", (q * (W - 0.25), FY + 0.4), (q * (W - 0.25), HY + 0.4), H, 0.45, w=0.75, gap=0.40, h=1.15)
    for x in (-12.6, 12.6):
        Z.kiosk(S, x, FY + 3.4, H, 1.9)
    S.prism("Trim", (0, FY + 6.5), 4.3, H, H + 0.5, 16)
    S.lathe("Ashlar", [(3.7, 0), (3.7, 1.0), (4.0, 1.1), (4.15, 1.5), (4.10, 2.3), (3.55, 3.5), (2.5, 4.5), (1.3, 5.2), (0.45, 5.6), (0.30, 5.8)], (0, FY + 6.5, H + 0.5), segs=28)
    S.lathe("Gold", [(0.42, 0), (0.55, 0.15), (0.20, 0.35), (0.38, 0.75), (0.14, 1.1), (0.10, 1.5), (0.0, 2.3)], (0, FY + 6.5, H + 6.2), segs=12)
    S.collide((0, FY + 6.5, H + 1.6), (6.4, 6.4, 3.2))
    # the dais before it: where the auctioneer stands
    S.chunk("dais")
    for w, d, z0, z1 in ((13.0, 4.6, 0.0, 0.21), (12.2, 4.2, 0.21, 0.42), (11.4, 3.8, 0.42, 0.63)):
        y = FY - 0.0 - d / 2
        S.box("Ashlar", (0, y, (z0 + z1) / 2 - 0.05), (w, d, z1 - z0 - 0.02), faces=["-x", "+x", "-y"], collide=False)
        S.box("Trim", (0, y, z1 - 0.035), (w + 0.08, d + 0.04, 0.07), collide=False)
        S.collide((0, y, z1 / 2), (w, d, z1))
        S.floor(0, y, w, d, z1)


class Turned:
    """Lends the bazaar's pieces, which look along x, to a wall that looks along -y."""

    def __init__(self, S):
        self.S = S

    def t(self, p):
        return (p[1], p[0], *p[2:])

    def box(self, m, c, s, yaw=0.0, tilt=0.0, **k):
        self.S.box(m, self.t(c), (s[1], s[0], s[2]), yaw, tilt, **k)

    def lathe(self, m, prof, c=(0, 0, 0), **k):
        self.S.lathe(m, prof, self.t(c), **k)

    def arch_panel(self, m, a, yaw, *r):
        self.S.arch_panel(m, self.t(a), math.pi / 2 - yaw, *r)

    def face(self, m, pts, hint=None, **k):
        self.S.face(m, [self.t(p) for p in pts], hint=self.t(hint), **k)


def hall(S):
    """Inside the rock: steps along three walls, two rows of pillars, light falling in by two holes, and at the end the
    shelves of little papers, one for everything he ever paid for."""
    S.chunk("hall_inside")
    t, zf = 1.5, 0.62
    y0, y1 = FY + t, HY
    S.box("Paving", (0, (y0 + y1) / 2, zf / 2 - 0.2), (2 * HX, y1 - y0, zf + 0.4), faces=["+z"])
    S.floor(0, (y0 + y1) / 2, 2 * HX, y1 - y0, zf)
    top = zf + HH
    holes = [(-1.3, y0 + 3.6, 1.3, y0 + 6.2), (-1.3, y0 + 9.6, 1.3, y0 + 12.2)]
    S.slab("Stone", -HX, y0, HX, y1, top + 0.5, 0.5, holes, floor=False, collide=False, under="Stone")
    for a in holes:                                        # the shafts, up through the roof
        for m, b in (((a[0], a[1]), (a[2], a[1])), ((a[2], a[1]), (a[2], a[3])), ((a[2], a[3]), (a[0], a[3])), ((a[0], a[3]), (a[0], a[1]))):
            S.face("Glow", [(*m, top + 0.45), (*b, top + 0.45), (*b, top + 2.0), (*m, top + 2.0)], hint=((a[0] + a[2]) / 2 - (m[0] + b[0]) / 2, (a[1] + a[3]) / 2 - (m[1] + b[1]) / 2, 0))
        S.face("Glow", [(a[0], a[1], top + 2.0), (a[2], a[1], top + 2.0), (a[2], a[3], top + 2.0), (a[0], a[3], top + 2.0)], hint=(0, 0, -1))
    # the walls
    for q in (-1, 1):
        S.face("Stone", [(q * HX, y0, 0), (q * HX, y1, 0), (q * HX, y1, top), (q * HX, y0, top)], hint=(-q, 0, 0))
        for i in range(5):
            blind_arch(S, q * (HX - 0.01), y0 + 1.8 + i * 3.2, math.pi if q > 0 else 0.0, zf + 3.1, 2.0, 3.4, window=False)
    S.face("Stone", [(-HX, y1, 0), (HX, y1, 0), (HX, y1, top), (-HX, y1, top)], hint=(0, -1, 0))
    S.collide((0, y1 + 0.4, top / 2), (2 * HX, 0.8, top))
    # the front wall from inside, over the arches
    # steps for the gold: left and right, and across the back but for the middle
    d, h = TIER
    for i in range(TIERS):
        for q in (-1, 1):
            a = HX - d * (TIERS - i)
            z1 = zf + h * (i + 1)
            S.box("Ashlar", (q * (a + HX) / 2, (y0 + 1.2 + y1) / 2, (zf + z1) / 2), (HX - a, y1 - y0 - 1.2, z1 - zf), faces=["+z", "-x" if q > 0 else "+x", "-y"], collide=True)
            S.box("Trim", (q * (a - 0.03), (y0 + 1.2 + y1) / 2, z1 - 0.06), (0.10, y1 - y0 - 1.2, 0.12), collide=False)
            S.floor(q * (a + HX) / 2, (y0 + 1.2 + y1) / 2, HX - a, y1 - y0 - 1.2, z1)
    for q in (-1, 1):
        for i in range(4):
            y = y0 + 1.6 + i * 4.3
            J.pillar(S, q * 5.4, y, zf, top, 0.36)
            if i < 3:
                S.arch_panel("Ashlar", (q * 5.4, y + 2.15), math.pi / 2, 3.6, 0.50, top - 2.2, top, "cusped", 12)
    # the wall of papers
    x0, x1, z0 = -4.6, 4.6, zf + 0.25
    S.box("Wood", (0, y1 - 0.28, (z0 + zf + 6.2) / 2), (x1 - x0 + 0.4, 0.56, 5.95), collide=True, faces=["-y", "-x", "+x", "+z"])
    nx, nz = 23, 14
    w, hh = (x1 - x0) / nx, 5.7 / nz
    for i in range(nx):
        for k in range(nz):
            x, z = x0 + w * (i + 0.5), z0 + hh * (k + 0.5)
            if abs(x) < 0.85 and z < zf + 2.6:
                continue
            yy = y1 - 0.565
            S.face("Dark", [(x - w * 0.42, yy, z - hh * 0.40), (x + w * 0.42, yy, z - hh * 0.40), (x + w * 0.42, yy, z + hh * 0.40), (x - w * 0.42, yy, z + hh * 0.40)], hint=(0, -1, 0))
            for q in range(R.randint(2, 4)):                    # rolled and folded papers sticking out
                u, v = x + R.uniform(-0.30, 0.30) * w, z + R.uniform(-0.30, 0.12) * hh
                S.box("dye_salt" if R.random() < 0.8 else "dye_cream", (u, yy - 0.03, v), (R.uniform(0.05, 0.10), 0.10, R.uniform(0.02, 0.05)), 0.0, R.uniform(-0.5, 0.5), collide=False)
    # and in the middle of it a niche, with nothing on its cushion
    S.box("Dark", (0, y1 - 0.62, zf + 1.45), (1.5, 0.10, 2.3), collide=False)
    S.arch_panel("Trim", (0, y1 - 0.70), 0.0, 1.7, 0.16, zf + 1.75, zf + 2.75, "cusped", 10)
    for q in (-1, 1):
        S.box("Trim", (q * 0.80, y1 - 0.70, zf + 0.95), (0.16, 0.16, 1.75), collide=False)
    S.lathe("Trim", [(0.44, 0), (0.44, 0.10), (0.26, 0.22), (0.20, 0.80), (0.34, 0.95), (0.40, 1.02), (0.0, 1.02)], (0, y1 - 1.35, zf), segs=12)
    S.collide((0, y1 - 1.35, zf + 0.5), (0.8, 0.8, 1.0))
    S.lathe("dye_crimson", [(0.0, 0.16), (0.20, 0.14), (0.30, 0.06), (0.26, 0.0)], (0, y1 - 1.35, zf + 1.02), segs=12)
    S.spot("empty", (0, y1 - 1.35, zf + 1.16))
    # lamps
    for y in (y0 + 3.0, y0 + 9.0, y0 + 15.0):
        for q in (-1, 1):
            Z.lamp(S, q * 3.3, y, top - 0.02, 3.2)
            S.lathe("Flame", [(0, 0), (0.05, 0.07), (0.03, 0.15), (0.0, 0.26)], (q * 3.3, y, top - 3.12), segs=6)
        S.light((0, y, top - 3.4), 12.0)


def scales(S):
    """Three pieces that move against each other: the post, the beam (its middle at 0) and a pan on its chains (hung at 0)."""
    S.chunk("Post")
    J.pillar(S, 0, 0, 0.72, 5.9, 0.42, arms=False)
    S.lathe("Brass", [(0.62, 0), (0.62, 0.12), (0.34, 0.25), (0.26, 0.9), (0.40, 1.05), (0.24, 1.2), (0.20, 1.5), (0.30, 1.62), (0.0, 1.70)], (0, 0, 5.85), segs=20)
    for q in (-1, 1):                                          # the fork the beam hangs in
        S.box("Brass", (0, q * 0.26, 7.45), (0.24, 0.08, 1.1), collide=False)
        S.lathe("Brass", [(0.16, 0), (0.18, 0.08), (0.05, 0.22), (0.0, 0.40)], (0, q * 0.26, 7.98), segs=10)
    S.box("Brass", (0, 0, 6.92), (0.26, 0.62, 0.10), collide=False)
    S.chunk("Beam")
    n = 12
    for q in (-1, 1):
        for i in range(n):
            a, b = i / n, (i + 1) / n
            F = lambda t: (q * 4.6 * t, 0.0, 0.26 * math.sin(math.pi * t) - 0.10 * t)
            r0, r1 = 0.15 * (1 - 0.45 * a), 0.15 * (1 - 0.45 * b)
            p0, p1 = Vector(F(a)), Vector(F(b))
            u = (p1 - p0).normalized()
            v = Vector((-u.z, 0, u.x))
            for k in range(8):
                A = lambda p, r, k: tuple(p + v * r * 1.5 * math.cos(k * math.pi / 4) + Vector((0, 1, 0)) * r * math.sin(k * math.pi / 4))
                S.face("Brass", [A(p0, r0, k), A(p1, r1, k), A(p1, r1, k + 1), A(p0, r0, k + 1)], hint=tuple(v * math.cos((k + .5) * math.pi / 4) + Vector((0, 1, 0)) * math.sin((k + .5) * math.pi / 4)), smooth=True)
        S.lathe("Brass", [(0.0, -0.20), (0.16, -0.12), (0.20, 0.0), (0.16, 0.12), (0.07, 0.20), (0.10, 0.30), (0.0, 0.42)], (q * 4.6, 0, -0.10), segs=12)
    S.lathe("Gold", [(0.0, -0.30), (0.26, -0.20), (0.34, 0.0), (0.26, 0.20), (0.12, 0.30), (0.17, 0.44), (0.08, 0.60), (0.0, 0.95)], (0, 0, 0.0), segs=16)
    S.tube("Brass", (0, -0.42, 0), (0, 0.42, 0), 0.07, 10, caps=True)
    S.chunk("Pan")
    L, r = 5.55, 1.30
    S.lathe("Brass", [(0.0, -0.20), (0.70, -0.16), (1.15, -0.06), (r, 0.08), (r + 0.05, 0.14), (r, 0.15), (1.12, 0.0), (0.66, -0.09), (0.0, -0.12)], (0, 0, -L), segs=32)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        S.tube("Brass", (0, 0, -0.42), (r * math.cos(a), r * math.sin(a), -L + 0.12), 0.028, 6)
        S.lathe("Brass", [(0, 0), (0.07, 0.05), (0.05, 0.14), (0, 0.18)], (r * math.cos(a), r * math.sin(a), -L + 0.06), segs=8)
    S.lathe("Brass", [(0.0, 0.06), (0.10, 0.0), (0.13, -0.10), (0.05, -0.20), (0.0, -0.22)], (0, 0, -0.26), segs=10)
    S.tube("Brass", (0, 0, 0), (0, 0, -0.30), 0.035, 6)


def basket(S):
    """A fire basket on three legs, as high as a man's chest: iron straps, coals, and a tray for the ash."""
    S.chunk("Basket")
    n = 12
    for i in range(n):
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        P = lambda r, t, z: (r * math.cos(t), r * math.sin(t), z)
        prof = [(0.20, 0.78), (0.40, 0.88), (0.52, 1.10), (0.56, 1.42)]
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]):
            S.face("Iron", [P(r0, a - 0.075, z0), P(r0, a + 0.075, z0), P(r1, a + 0.06, z1), P(r1, a - 0.06, z1)], hint=(math.cos(a), math.sin(a), -0.3))
            S.face("Iron", [P(r0 - 0.02, a - 0.075, z0), P(r0 - 0.02, a + 0.075, z0), P(r1 - 0.02, a + 0.06, z1), P(r1 - 0.02, a - 0.06, z1)], hint=(-math.cos(a), -math.sin(a), 0.3))
        for r, z in ((0.535, 1.14), (0.575, 1.42)):
            S.tube("Iron", P(r, a, z), P(r, b, z), 0.024, 5)
    S.lathe("Coals", [(0.0, 1.22), (0.20, 1.24), (0.36, 1.18), (0.46, 1.08), (0.40, 0.90), (0.18, 0.80), (0, 0.80)], (0, 0, 0), segs=14)
    S.lathe("Iron", [(0.0, 0.40), (0.42, 0.42), (0.48, 0.47), (0.44, 0.47), (0.0, 0.43)], (0, 0, 0), segs=14)
    for k in range(3):
        a = k * 2 * math.pi / 3 + 0.3
        S.tube("Iron", (0.62 * math.cos(a), 0.62 * math.sin(a), 0), (0.40 * math.cos(a), 0.40 * math.sin(a), 0.92), 0.034, 6)


def materials():
    Z.materials()
    K.mat("Gold", None, (0.86, 0.62, 0.26), 0.35, metal=1.0, scale=1.0)
    K.mat("Glow", None, (1.0, 0.93, 0.78), 1.0, emit=(1.0, 0.90, 0.70))
    K.mat("Iron", None, (0.10, 0.09, 0.09), 0.6, metal=0.6, scale=1.0)
    K.mat("Coals", None, (0.10, 0.03, 0.02), 1.0, emit=(1.0, 0.30, 0.06))


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials()
    if "--parts" not in sys.argv:
        S = Z.Bazaar("weighing_court")
        floor(S)
        fort_end(S)
        cloister(S, -1)
        cloister(S, 1)
        treasury(S)
        hall(S)
        for n, p in {"gate": (0, Y0 - 5.0, 0.0), "in": (0, Y0 + 3.0, 0.07), "scales": (0, 0, 0.74), "dais": (0, FY - 1.9, 0.63), "door": (0, FY + 0.6, 0.62), "hall": (0, FY + 6.5, 0.62), "cart": (-CX - 3.5, CART + 0.1, 0.0)}.items():
            S.spot(n, p)
        K.export(S, os.path.join(GAME, "assets", "sites", "weighing_court.glb"), os.path.join(GAME, "data", "sites", "weighing_court.json"), {"size": [50.0, 62.0], "dress": "sandstone", "lamp": 3.2}, weld=True, after=Z.paint)
        if "--look" in sys.argv:
            look()
        return
    for name, f in (("great_scales", scales), ("fire_basket", basket)):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        materials()
        S = Z.Bazaar(name)
        f(S)
        K.export(S, os.path.join(GAME, "assets", "sites", name + ".glb"), "/tmp/%s.json" % name, {}, weld=True, after=Z.paint)


def look():
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "VERTEX"
    sc.display.shading.show_shadows = True
    sc.render.resolution_x, sc.render.resolution_y = 1000, 560
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    for name, p, q, lens in (("in", (2.0, -17.5, 1.75), (0, 17, 4.6), 22), ("above", (-34, -38, 30), (2, 4, 0), 26), ("hall", (0.5, FY + 1.2, 2.3), (0, HY, 3.4), 18), ("back", (3, 13.0, 2.6), (-3, -20, 2.6), 21)):
        cam.location = p
        cam.rotation_euler = (Vector(q) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        cam.data.clip_end = 300
        sc.render.filepath = "/tmp/court_%s.png" % name
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
