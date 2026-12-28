"""Auntie Yaa's yard at Kwaeso (act 4), and what the dead left behind.

    python kin_yard.py            (bpy) -> assets/sites/kin_yard.glb, data/sites/kin_yard.json: the long low table with supper on
                                  it, the fire with the soup, the mortar for the fufu, jars, a rack of pepper drying
    python kin_yard.py --things   -> assets/sites/kin_things.glb: Pipe, Comb, Net, Snare, Hat, Ladle, Stick, Goat (as they lie
                                  in a hand), Stone (of Kinship), DrumTall, DrumPair, DrumSmall, NetPoles, Grave
    --look: a picture of either in /tmp/kin.png

The table stands at (4.4, 0), the fire at (-4.0, 0.4); -Y looks at the round hall, +Y at the twins' house. The stools
round the table are the game's (stools.glb, scripts/kin_yard.gd). Author: Claude (NAMAROTH).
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
import old_town as O  # noqa: E402

GAME = J.GAME
R = random.Random(12)
TX, TY = 4.4, 0.0
FX, FY = -4.0, 0.4
Z.DYE.update({"gourd": (0.42, 0.24, 0.09), "soup": (0.52, 0.22, 0.05), "fufu": (0.86, 0.76, 0.52), "plantain": (0.72, 0.40, 0.08), "pepper": (0.55, 0.05, 0.02), "leaf": (0.10, 0.20, 0.05),
              "cord": (0.52, 0.42, 0.26), "hide": (0.74, 0.62, 0.44), "strap": (0.20, 0.11, 0.06), "bone": (0.80, 0.74, 0.60), "felt": (0.24, 0.17, 0.12), "ash": (0.40, 0.38, 0.36),
              "red": (0.44, 0.05, 0.03), "goldc": (0.70, 0.45, 0.08), "green": (0.05, 0.22, 0.10), "white": (0.82, 0.80, 0.74), "stone": (0.10, 0.34, 0.20), "shell_a": (0.62, 0.36, 0.22), "shell_b": (0.86, 0.76, 0.62), "shell_in": (0.86, 0.46, 0.42)})


def plank(S, x0, x1, y0, y1, z, th, seed):
    """A board that was cut with an adze: no edge of it quite straight."""
    r = random.Random(seed)
    n = 9
    e0 = [y0 + r.uniform(-0.012, 0.012) for _ in range(n + 1)]
    e1 = [y1 + r.uniform(-0.012, 0.012) for _ in range(n + 1)]
    up = [z + r.uniform(-0.004, 0.004) for _ in range(n + 1)]
    for i in range(n):
        a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
        uv = lambda x, y: (x * 0.55 + seed * 0.37, y * 1.4 + seed * 0.21)
        S.face("OldWood", [(a, e0[i], up[i]), (b, e0[i + 1], up[i + 1]), (b, e1[i + 1], up[i + 1]), (a, e1[i], up[i])], hint=(0, 0, 1), uvs=[uv(a, e0[i]), uv(b, e0[i]), uv(b, e1[i]), uv(a, e1[i])])
        for e, s in ((e0, -1), (e1, 1)):
            S.face("OldWood", [(a, e[i], up[i] - th), (b, e[i + 1], up[i + 1] - th), (b, e[i + 1], up[i + 1]), (a, e[i], up[i])], hint=(0, s, 0))
        S.face("OldWood", [(a, y0, z - th), (b, y0, z - th), (b, y1, z - th), (a, y1, z - th)], hint=(0, 0, -1))
    for x, s, k in ((x0, -1, 0), (x1, 1, n)):
        S.face("OldWood", [(x, e0[k], up[k] - th), (x, e1[k], up[k] - th), (x, e1[k], up[k]), (x, e0[k], up[k])], hint=(s, 0, 0))


def mound(S, m, x, y, z, r, h, seed=0, n=12):
    """Something heaped, or a ball of it (fufu)."""
    rr = random.Random(seed)
    w = [1 + rr.uniform(-0.06, 0.06) for _ in range(n)]
    ring = lambda k: [(x + r * math.cos(k * math.pi / 8) ** 0.8 * w[i] * math.cos(2 * math.pi * i / n), y + r * math.cos(k * math.pi / 8) ** 0.8 * w[i] * math.sin(2 * math.pi * i / n), z + h * math.sin(k * math.pi / 8)) for i in range(n)]
    rows = [ring(k) for k in range(4)]
    for k in range(3):
        for i in range(n):
            j = (i + 1) % n
            a = 2 * math.pi * (i + 0.5) / n
            S.face(m, [rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i]], hint=(math.cos(a), math.sin(a), 0.5 + k * 0.4), smooth=True)
    for i in range(n):
        S.face(m, [rows[3][i], rows[3][(i + 1) % n], (x, y, z + h)], hint=(0, 0, 1), smooth=True)


def soup(S, x, y, z, s, with_fufu=True):
    O.bowl(S, x, y, z, s)
    S.lathe("dye_soup", [(0.165 * s, 0.125 * s), (0.0, 0.130 * s)], (x, y, z), segs=12)
    if with_fufu:
        mound(S, "dye_fufu", x + 0.03 * s, y, z + 0.115 * s, 0.095 * s, 0.075 * s, int(x * 90))
    for i in range(3):
        a = R.uniform(0, 6.28)
        S.box("dye_leaf", (x + 0.12 * s * math.cos(a), y + 0.12 * s * math.sin(a), z + 0.135 * s), (0.035, 0.018, 0.006), a, collide=False)


def table(S):
    S.chunk("table")
    h, L, w = 0.66, 2.7, 1.02
    for i in range(4):
        y0 = TY - w / 2 + w * i / 4
        plank(S, TX - L / 2 + R.uniform(-0.04, 0.04), TX + L / 2 + R.uniform(-0.04, 0.04), y0 + 0.006, y0 + w / 4 - 0.006, h, 0.045, 3 + i)
    for sx in (-1, 1):
        x = TX + sx * (L / 2 - 0.34)
        S.box("OldWood", (x, TY, h - 0.075), (0.11, w - 0.06, 0.07), 0.0, collide=False)
        for sy in (-1, 1):
            S.lathe("OldWood", [(0.050, 0), (0.058, 0.06), (0.042, 0.13), (0.050, 0.28), (0.064, 0.44), (0.046, 0.55), (0.052, h - 0.04)], (x, TY + sy * (w / 2 - 0.13), 0), segs=9)
    S.collide((TX, TY, h / 2), (L, w, h))
    seats = [(-0.86, -1), (0.0, -1), (0.86, -1), (-0.86, 1), (0.0, 1), (0.86, 1)]
    for i, (dx, sy) in enumerate(seats):
        soup(S, TX + dx, TY + sy * 0.32, h, 0.78)
    soup(S, TX + 1.12, TY + 0.02, h, 0.82)
    S.lathe("Pot", [(0.0, 0.0), (0.12, 0.0), (0.20, 0.08), (0.21, 0.17), (0.17, 0.24), (0.185, 0.27), (0.165, 0.27), (0.15, 0.22), (0.0, 0.21)], (TX - 0.30, TY, h), segs=16)
    S.lathe("dye_soup", [(0.155, 0.225), (0, 0.232)], (TX - 0.30, TY, h), segs=14)
    S.lathe("dye_wicker", [(0.0, 0.0), (0.20, 0.0), (0.27, 0.05), (0.255, 0.055), (0.19, 0.018), (0, 0.016)], (TX + 0.34, TY + 0.02, h), segs=16)
    for i in range(11):            # plantain, fried
        a, r = R.uniform(0, 6.28), R.uniform(0.02, 0.17)
        S.box("dye_plantain", (TX + 0.34 + r * math.cos(a), TY + 0.02 + r * math.sin(a), h + 0.035 + 0.012 * (i % 3)), (0.075, 0.036, 0.022), a * 1.7, R.uniform(-0.3, 0.3), collide=False)
    O.gourd(S, TX - 1.08, TY + 0.02, h, 0.62)
    for x, y in ((TX - 0.66, TY - 0.05), (TX - 0.52, TY + 0.20), (TX + 0.70, TY - 0.10)):
        S.lathe("dye_gourd", [(0.0, 0.0), (0.035, 0.004), (0.052, 0.035), (0.050, 0.055), (0.045, 0.055), (0.030, 0.012), (0, 0.010)], (x, y, h), segs=10)


def fire(S):
    S.chunk("fire")
    for i in range(3):
        a = 2.094 * i + 0.5
        O.clod(S, (FX + 0.36 * math.cos(a), FY + 0.36 * math.sin(a), 0.13), 0.36)
    for i in range(6):
        a = 2 * math.pi * i / 6 + 0.2
        S.tube("Dark", (FX + 0.75 * math.cos(a), FY + 0.75 * math.sin(a), 0.05), (FX + 0.06 * math.cos(a), FY + 0.06 * math.sin(a), 0.10), 0.034, 6, caps=True)
        S.tube("OldWood", (FX + 1.05 * math.cos(a), FY + 1.05 * math.sin(a), 0.045), (FX + 0.70 * math.cos(a), FY + 0.70 * math.sin(a), 0.055), 0.036, 6, caps=True)
    S.lathe("Coals", [(0.24, 0.02), (0.14, 0.07), (0, 0.08)], (FX, FY, 0), segs=9)
    S.lathe("Dark", [(0.0, 0.27), (0.20, 0.28), (0.345, 0.40), (0.375, 0.55), (0.32, 0.70), (0.25, 0.76), (0.285, 0.81), (0.255, 0.81), (0.22, 0.75), (0.0, 0.72)], (FX, FY, 0), segs=18)
    S.lathe("dye_soup", [(0.235, 0.735), (0, 0.745)], (FX, FY, 0), segs=14)
    S.tube("OldWood", (FX + 0.10, FY - 0.02, 0.70), (FX + 0.36, FY - 0.16, 1.22), 0.014, 6)          # the spoon in it
    S.collide((FX, FY, 0.4), (0.8, 0.8, 0.8))
    S.light((FX, FY, 1.2), 12.0)
    # the mortar and its long pestle: fufu
    x, y = FX - 1.75, FY + 1.25
    S.lathe("OldWood", [(0.0, 0.0), (0.27, 0.0), (0.285, 0.06), (0.20, 0.13), (0.19, 0.20), (0.30, 0.34), (0.345, 0.50), (0.335, 0.56), (0.30, 0.56), (0.24, 0.42), (0.0, 0.36)], (x, y, 0), segs=16)
    mound(S, "dye_fufu", x, y, 0.37, 0.19, 0.09, 4)
    S.tube("OldWood", (x + 0.05, y - 0.02, 0.42), (x + 0.62, y + 0.34, 1.95), 0.036, 8, caps=True)
    S.collide((x, y, 0.3), (0.62, 0.62, 0.6))
    # wood
    for i in range(14):
        zz = 0.06 + 0.115 * (i // 5)
        yy = FY + 1.9 + 0.13 * (i % 5) + 0.06 * (i // 5 % 2)
        S.tube("OldWood", (FX - 0.55 + R.uniform(-0.05, 0.05), yy, zz), (FX + 0.45 + R.uniform(-0.08, 0.08), yy, zz), 0.056, 6, caps=True)
    S.collide((FX - 0.05, FY + 2.15, 0.2), (1.1, 0.75, 0.4))


def round_about(S):
    S.chunk("round_about")
    # light over the table: three bowls of oil on forked poles
    for x, y in ((TX - 2.3, TY + 1.9), (TX + 2.6, TY + 1.75), (TX + 0.2, TY - 2.45)):
        S.tube("OldWood", (x, y, -0.3), (x + 0.03, y, 1.86), 0.036, 7)
        for s in (-1, 0, 1):
            a = 2.094 * s + 0.4
            S.tube("OldWood", (x + 0.03, y, 1.72), (x + 0.03 + 0.13 * math.cos(a), y + 0.13 * math.sin(a), 1.95), 0.016, 5)
        S.lathe("Clay", [(0.0, 1.90), (0.07, 1.90), (0.15, 1.96), (0.155, 2.01), (0.135, 2.01), (0.07, 1.945), (0.0, 1.94)], (x + 0.03, y, 0), segs=14)
        S.collide((x, y, 1.0), (0.12, 0.12, 2.0))
    for x, y, s in ((-6.3, 2.3, 1.45), (-5.6, 2.75, 1.05), (7.5, 2.3, 1.35), (6.9, 2.75, 0.95)):
        J.jar(S, x, y, 0.0, s)
        S.collide((x, y, 0.35 * s), (0.5 * s, 0.5 * s, 0.7 * s))
    O.gourd(S, -6.75, 1.5, 0.0, 1.1)
    O.gourd(S, -6.6, 1.15, 0.0, 0.8)
    for x, y, r, g in ((-6.0, 0.9, 0.34, "dye_pepper"), (7.6, 1.45, 0.38, "dye_plantain"), (7.0, 1.85, 0.30, "dye_fufu")):
        Z.basket(S, x, y, 0.0, r)
        mound(S, g, x, y, r * 0.42, r * 0.80, r * 0.42, int(x * 10))
    # a rack: cassava and pepper drying on a mat, out of the goats' reach
    x0, x1, y0, y1, h = -8.0, -5.7, -2.7, -1.7, 1.02
    for x in (x0, (x0 + x1) / 2, x1):
        for y in (y0, y1):
            O.cane(S, (x, y, 0), (x + R.uniform(-0.03, 0.03), y, h + 0.02), 0.032)
    for y in (y0, y1):
        O.cane(S, (x0 - 0.12, y, h), (x1 + 0.12, y, h + 0.01), 0.028)
    for i in range(20):
        x = x0 + (x1 - x0) * (i + 0.5) / 20
        S.tube("Cane", (x, y0 - 0.09, h + 0.035), (x, y1 + 0.09, h + 0.035), 0.017, 5)
    S.face("dye_wicker", [(x0 + 0.05, y0, h + 0.056), (x1 - 0.05, y0, h + 0.056), (x1 - 0.05, y1, h + 0.056), (x0 + 0.05, y1, h + 0.056)], hint=(0, 0, 1))
    for i in range(90):
        x, y = R.uniform(x0 + 0.12, x1 - 0.12), R.uniform(y0 + 0.06, y1 - 0.06)
        S.box("dye_pepper" if x < -6.75 else "dye_white", (x, y, h + 0.068), (0.075, 0.026, 0.02) if x < -6.75 else (0.09, 0.045, 0.02), R.uniform(0, 3.1), R.uniform(-0.2, 0.2), collide=False)
    S.collide(((x0 + x1) / 2, (y0 + y1) / 2, h / 2), (x1 - x0, y1 - y0, h))
    # a mat for the children, by the fire
    c, a = Vector((-2.0, -1.9, 0)), 0.22
    u, v = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
    for i in range(12):
        p, q = -0.95 + 1.9 * i / 12, -0.95 + 1.9 * (i + 1) / 12
        S.face("dye_" + ("wicker" if i % 4 else "red"), [tuple(c + u * p + v * -0.6 + Vector((0, 0, 0.022))), tuple(c + u * q + v * -0.6 + Vector((0, 0, 0.022))), tuple(c + u * q + v * 0.6 + Vector((0, 0, 0.022))), tuple(c + u * p + v * 0.6 + Vector((0, 0, 0.022)))], hint=(0, 0, 1))


# ------------------------------------------------------------------ what they left behind (each round 0, as it lies in a hand)

def wrap(S, m, a, b, r, turns, thick=0.004):
    """Thread wound round a stick."""
    a, b = Vector(a), Vector(b)
    for i in range(turns):
        p = a.lerp(b, (i + 0.5) / turns)
        d = (b - a).normalized() * thick
        S.tube(m, tuple(p - d), tuple(p + d), r, 9)


def pipe(S):
    S.chunk("Pipe")
    S.lathe("Pot", [(0.0, 0.0), (0.014, 0.002), (0.021, 0.014), (0.022, 0.036), (0.025, 0.048), (0.019, 0.048), (0.015, 0.018), (0, 0.016)], (0.0, 0.0, 0.0), segs=14)
    S.lathe("Dark", [(0.016, 0.040), (0, 0.041)], (0, 0, 0), segs=10)
    pts = [Vector((0, 0.012, 0.012)), Vector((0, 0.05, 0.010)), Vector((0, 0.11, 0.018)), Vector((0, 0.17, 0.036)), Vector((0, 0.20, 0.050))]
    for i in range(4):
        S.tube("OldWood", tuple(pts[i]), tuple(pts[i + 1]), 0.0075 - 0.0008 * i, 8)
    wrap(S, "dye_red", (0, 0.045, 0.0105), (0, 0.062, 0.0120), 0.0092, 4, 0.0018)
    S.tube("dye_bone", tuple(pts[4] - (pts[4] - pts[3]).normalized() * 0.012), tuple(pts[4]), 0.0058, 8, caps=True)


def comb(S):
    S.chunk("Comb")
    n = 9
    for i in range(n):
        x = -0.040 + 0.080 * i / (n - 1)
        S.tube("OldWood", (x, 0, 0.0), (x * 0.92, 0, 0.094), 0.0030, 6)
        S.lathe("OldWood", [(0.0030, 0.0), (0.0022, -0.014), (0.0, -0.022)], (x, 0, 0.0), segs=6)
    O.plate(S, "OldWood", [(-0.044, 0.088), (0.044, 0.088), (0.048, 0.106), (0.040, 0.128), (0.022, 0.134), (0.017, 0.150), (-0.017, 0.150), (-0.022, 0.134), (-0.040, 0.128), (-0.048, 0.106)], -0.006, 0.006)
    O.ring_plate(S, "OldWood", (0, 0.166), 0.008, 0.021, -0.005, 0.005, n=16)              # a head to hold it by
    for s in (-1, 1):
        O.ring_plate(S, "dye_bone", (0.026 * s, 0.110), 0.0, 0.0055, -0.0075, 0.0075, n=10)
    O.ring_plate(S, "dye_bone", (0.0, 0.112), 0.0, 0.0075, -0.0075, 0.0075, n=10)


def net(S):
    S.chunk("Net")
    for k in range(3):               # a roll of net under your arm
        for i in range(15):
            a, b = 2 * math.pi * i / 15, 2 * math.pi * (i + 1) / 15
            r = 0.105 - 0.012 * k
            y = -0.02 + 0.045 * k
            S.tube("dye_cord", (r * math.cos(a), y + 0.012 * math.sin(3 * a), r * math.sin(a)), (r * math.cos(b), y + 0.012 * math.sin(3 * b), r * math.sin(b)), 0.024, 6)
    for i in range(16):
        a = 2 * math.pi * i / 16 + 0.1
        S.tube("dye_cord", (0.115 * math.cos(a), -0.05, 0.115 * math.sin(a)), (0.10 * math.cos(a + 0.5), 0.10, 0.10 * math.sin(a + 0.5)), 0.004, 4)
    O.plate(S, "dye_bone", [(0.03, -0.17), (0.044, -0.155), (0.044, -0.08), (0.036, -0.05), (0.028, -0.08), (0.028, -0.155)], 0.055, 0.061)    # the needle, still in it
    S.tube("dye_cord", (0.036, 0.058, -0.09), (0.07, 0.03, 0.0), 0.0024, 4)


def snare(S):
    S.chunk("Snare")
    for i in range(20):
        a, b = 2 * math.pi * i / 20, 2 * math.pi * (i + 1) / 20
        for k, r in enumerate((0.085, 0.078, 0.072)):
            S.tube("dye_cord", (r * math.cos(a), 0.012 * k, r * math.sin(a)), (r * math.cos(b), 0.012 * k, r * math.sin(b)), 0.0045, 5)
    wrap(S, "dye_cord", (0.055, 0.012, -0.055), (0.075, 0.012, -0.075), 0.016, 4, 0.004)
    S.tube("OldWood", (0.05, 0.012, -0.10), (0.05, 0.012, 0.09), 0.009, 7, caps=True)
    S.lathe("OldWood", [(0.009, 0.0), (0.0, 0.03)], (0.05, 0.012, 0.09), segs=7)


def hat(S):
    S.chunk("Hat")
    S.lathe("dye_felt", [(0.0, 0.125), (0.05, 0.122), (0.078, 0.105), (0.092, 0.05), (0.098, 0.010), (0.135, 0.002), (0.175, 0.010), (0.176, 0.004), (0.135, -0.005), (0.094, 0.0), (0.086, 0.05), (0.07, 0.098), (0.0, 0.114)], (0, 0, 0), segs=26)
    S.lathe("dye_goldc", [(0.0985, 0.014), (0.0975, 0.034)], (0, 0, 0), segs=26)


def ladle(S):
    S.chunk("Ladle")
    S.lathe("dye_gourd", [(0.0, -0.034), (0.030, -0.028), (0.046, -0.008), (0.050, 0.012), (0.046, 0.012), (0.041, -0.006), (0.026, -0.022), (0, -0.027)], (0, 0, 0), segs=16)
    pts = [Vector((0, 0.046, 0.008)), Vector((0, 0.10, 0.022)), Vector((0, 0.18, 0.050)), Vector((0, 0.27, 0.090)), Vector((0, 0.32, 0.118))]
    for i in range(4):
        S.tube("dye_gourd", tuple(pts[i]), tuple(pts[i + 1]), 0.0095 - 0.0009 * i, 8, caps=(i == 3))


def stick(S):
    S.chunk("Stick")
    pts = [Vector((0, 0, -0.78)), Vector((0.012, 0, -0.45)), Vector((-0.006, 0, -0.15)), Vector((0.004, 0, 0.06))]
    for i in range(3):
        S.tube("OldWood", tuple(pts[i]), tuple(pts[i + 1]), 0.013 + 0.0014 * i, 9)
    S.lathe("Iron", [(0, 0), (0.015, 0.004), (0.015, 0.045)], (0, 0, -0.79), segs=9)
    S.lathe("OldWood", [(0.017, 0.0), (0.024, 0.012), (0.019, 0.026), (0.026, 0.044), (0.027, 0.070), (0.018, 0.088), (0.0, 0.094)], (0.004, 0, 0.055), segs=12)
    for z in (0.02, 0.035):
        S.lathe("Brass", [(0.0178, -0.004), (0.0195, 0.0), (0.0178, 0.004)], (0.003, 0, z), segs=12)


def goat(S):
    """Afia's little brother's. It has three legs."""
    S.chunk("Goat")
    O.plate(S, "OldWood", [(-0.050, 0.052), (-0.044, 0.082), (0.028, 0.086), (0.040, 0.100), (0.046, 0.122), (0.060, 0.130), (0.088, 0.112), (0.090, 0.102), (0.066, 0.096), (0.058, 0.074), (0.050, 0.050), (0.0, 0.046)], -0.016, 0.016)
    for x, y in ((-0.038, -0.010), (-0.038, 0.010), (0.038, 0.010)):
        S.tube("OldWood", (x, y, 0.056), (x * 1.08, y * 1.15, 0.0), 0.0072, 6, caps=True)
    S.tube("OldWood", (0.038, -0.010, 0.056), (0.0395, -0.0106, 0.041), 0.0072, 6, caps=True)      # (broken off, and rubbed smooth since)
    for s in (-1, 1):
        S.tube("dye_bone", (0.055, 0.007 * s, 0.128), (0.034, 0.014 * s, 0.150), 0.0036, 6, caps=True)
        S.box("Dark", (0.070, 0.0165 * s, 0.117), (0.006, 0.002, 0.006), 0, collide=False)
    S.tube("OldWood", (-0.047, 0, 0.078), (-0.058, 0, 0.090), 0.004, 5, caps=True)
    wrap(S, "dye_red", (0.046, 0, 0.092), (0.043, 0, 0.098), 0.0195, 2, 0.0024)


def kin_stone(S):
    """The stone of Kinship: two halves grown together, with a thread of gold where they meet."""
    S.chunk("Stone")
    for s in (-1, 1):
        n, m = 14, 9
        P = lambda i, j: (s * 0.011 + 0.023 * math.sin(math.pi * j / m) * math.cos(2 * math.pi * i / n) * (1.0 if s * math.cos(2 * math.pi * i / n) > 0 else 0.55),
                          0.017 * math.sin(math.pi * j / m) * math.sin(2 * math.pi * i / n), -0.027 * math.cos(math.pi * j / m) + 0.004 * s)
        for i in range(n):
            for j in range(m):
                q = [P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)]
                c = Vector([sum(p[k] for p in q) / 4 for k in range(3)]) - Vector((s * 0.011, 0, 0.004 * s))
                S.face("dye_stone", q, hint=tuple(c), smooth=True)
    for i in range(18):
        a, b = 2 * math.pi * i / 18, 2 * math.pi * (i + 1) / 18
        S.tube("Brass", (0.0015 * math.sin(3 * a), 0.0155 * math.cos(a), 0.0240 * math.sin(a)), (0.0015 * math.sin(3 * b), 0.0155 * math.cos(b), 0.0240 * math.sin(b)), 0.0016, 5)


def drum(S, x, y, h, r0, r1, mat="OldWood", foot=True, pegs=8, tilt=0.0):
    """A drum of one piece of wood, the skin held by pegs and cord."""
    top = h
    prof = [(r1 * 0.72, 0.0), (r1 * 0.75, 0.03), (r1 * 0.46, h * 0.16), (r1 * 0.44, h * 0.30), (r1 * 0.86, h * 0.48), (r1 * 1.02, h * 0.66), (r1, h * 0.86), (r0, top)] if foot else [(0.0, 0.0), (r1 * 0.6, 0.0), (r1, h * 0.4), (r0, top)]
    S.lathe(mat, prof, (x, y, 0), segs=20)
    S.lathe("dye_hide", [(r0 * 1.03, top - 0.05), (r0 * 1.045, top - 0.008), (r0 * 0.98, top + 0.004), (0, top + 0.004)], (x, y, 0), segs=20)
    for z, m in ((h * 0.40, "dye_red"), (h * 0.44, "dye_goldc"), (h * 0.58, "dye_green")):
        k = z / h
        rr = r1 * (0.44 + (0.86 - 0.44) * max(0.0, min(1.0, (k - 0.30) / 0.18))) if k < 0.48 else r1 * (0.86 + 0.16 * (k - 0.48) / 0.18)
        if foot:
            S.lathe(m, [(rr * 1.015, -0.012), (rr * 1.05, 0.0), (rr * 1.03, 0.012)], (x, y, z), segs=20)
    for i in range(pegs):
        a = 2 * math.pi * (i + 0.5) / pegs
        c, s = math.cos(a), math.sin(a)
        S.tube("OldWood", (x + c * r0 * 0.98, y + s * r0 * 0.98, top - 0.13), (x + c * r0 * 1.24, y + s * r0 * 1.24, top - 0.055), 0.011, 6, caps=True)
        S.tube("dye_cord", (x + c * r0 * 1.10, y + s * r0 * 1.10, top - 0.095), (x + c * r0 * 1.045, y + s * r0 * 1.045, top - 0.01), 0.0045, 4)


def drums(S):
    S.chunk("DrumTall")
    drum(S, 0, 0, 1.02, 0.165, 0.185)
    S.chunk("DrumPair")
    drum(S, -0.24, 0, 0.92, 0.195, 0.225)
    drum(S, 0.24, 0.02, 0.96, 0.18, 0.21)
    S.chunk("DrumSmall")          # under the arm: it talks
    S.lathe("OldWood", [(0.095, 0.0), (0.085, 0.05), (0.036, 0.15), (0.036, 0.19), (0.085, 0.29), (0.095, 0.34)], (0, 0, 0), segs=16)
    for z, t in ((0.0, -0.004), (0.34, 0.004)):
        S.lathe("dye_hide", [(0.099, 0.0), (0.099, t), (0.0, t * 1.2)] if t > 0 else [(0.0, t * 1.2), (0.099, t), (0.099, 0.0)], (0, 0, z), segs=16)
    for i in range(14):
        a = 2 * math.pi * i / 14
        for z0, z1 in ((0.0, 0.17), (0.17, 0.34)):
            r0, r1 = (0.098, 0.058) if z0 == 0.0 else (0.058, 0.098)
            S.tube("dye_cord", (r0 * math.cos(a), r0 * math.sin(a), z0), (r1 * math.cos(a + 0.2), r1 * math.sin(a + 0.2), z1), 0.0026, 4)


def lamp_pole(S):
    """A bowl of oil on a forked pole, as they put them out at night in the old town (the yard's own are in round_about)."""
    S.chunk("LampPole")
    S.tube("OldWood", (0, 0, -0.3), (0.03, 0, 1.76), 0.038, 7)
    for s in (-1, 0, 1):
        a = 2.094 * s + 0.4
        S.tube("OldWood", (0.03, 0, 1.62), (0.03 + 0.13 * math.cos(a), 0.13 * math.sin(a), 1.85), 0.016, 5)
    S.lathe("Clay", [(0.0, 1.80), (0.07, 1.80), (0.15, 1.86), (0.155, 1.91), (0.135, 1.91), (0.07, 1.845), (0.0, 1.84)], (0.03, 0, 0), segs=14)


def net_poles(S):
    """Kwesi's net, hung up to be finished in the morning."""
    S.chunk("NetPoles")
    for x in (-1.45, 1.45):
        S.tube("OldWood", (x, 0, -0.4), (x * 1.02, 0.03, 1.78), 0.040, 8, caps=True)
        S.tube("OldWood", (x * 1.02, 0.03, 1.60), (x * 1.10, 0.05, 1.86), 0.022, 6, caps=True)
    P = lambda u, v: (-1.45 + 2.9 * u, 0.02 + 0.13 * math.sin(math.pi * u) * math.sin(math.pi * v) + 0.05 * math.sin(u * 9) * v, 1.62 - 0.20 * math.sin(math.pi * u) - (1.18 - 0.22 * math.sin(math.pi * u) + 0.10 * math.sin(u * 11)) * v)
    nu, nv = 26, 11
    for i in range(nu):
        for j in range(nv):
            old = i < 14
            q = P(i / nu, j / nv)
            for di in (-1, 1):
                if 0 <= i + di <= nu and (old or j < 7 + (i * 5) % 3):
                    S.tube("dye_cord" if not old else "dye_strap", q, P((i + di * 0.5 + (0.5 if di > 0 else -0.5) * 0) / nu if False else (i + di) / nu, (j + 1) / nv), 0.0035, 3)
    for i in range(24):
        S.tube("dye_cord", P(i / 24, 0), P((i + 1) / 24, 0), 0.009, 5)
    for i in range(9):
        S.lathe("dye_ash", [(0, -0.03), (0.022, 0), (0, 0.03)], P((i + 0.5) / 18, 1.0), segs=6)
    q = P(0.90, 0.62)
    O.plate(S, "dye_bone", [(q[0] - 0.012, q[2] - 0.17), (q[0] + 0.012, q[2] - 0.17), (q[0] + 0.012, q[2] - 0.03), (q[0], q[2]), (q[0] - 0.012, q[2] - 0.03)], q[1] - 0.004, q[1] + 0.004)


def grave(S):
    S.chunk("Grave")
    mound(S, "Earth", 0, 0, -0.03, 0.62, 0.24, 5, 16)
    for i in range(17):
        a = 2 * math.pi * i / 17
        r = random.Random(i)
        s = r.uniform(0.13, 0.19)
        S.lathe("dye_white", [(0.0, -0.05), (s * 0.55, -0.03), (s * 0.62, s * 0.18), (s * 0.40, s * 0.46), (0, s * 0.54)], (1.02 * math.cos(a) * r.uniform(0.96, 1.04), 0.80 * math.sin(a), 0), segs=7, phase=r.uniform(0, 3))
    S.lathe("dye_gourd", [(0.0, 0.0), (0.05, 0.004), (0.075, 0.05), (0.072, 0.075), (0.064, 0.075), (0.045, 0.018), (0, 0.014)], (0.42, -0.36, 0.13), segs=12)
    S.lathe("dye_white", [(0.066, 0.058), (0, 0.060)], (0.42, -0.36, 0.13), segs=10)


def supper_mat(S):
    """Boadu's supper: a mat on the ground, five bowls, and the big pot in the middle."""
    S.chunk("SupperMat")
    n = 14
    for i in range(n):
        p, q = -1.02 + 2.04 * i / n, -1.02 + 2.04 * (i + 1) / n
        S.face("dye_" + ("wicker" if i % 4 else "green"), [(p, -0.95, 0.03), (q, -0.95, 0.03), (q, 0.95, 0.03), (p, 0.95, 0.03)], hint=(0, 0, 1))
    S.lathe("Dark", [(0.0, 0.03), (0.15, 0.035), (0.25, 0.13), (0.27, 0.23), (0.22, 0.33), (0.24, 0.36), (0.21, 0.36), (0.18, 0.31), (0.0, 0.29)], (0, 0, 0), segs=18)
    S.lathe("dye_soup", [(0.19, 0.305), (0, 0.312)], (0, 0, 0), segs=14)
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.35
        soup(S, 0.66 * math.sin(a), -0.66 * math.cos(a), 0.03, 0.85)
    O.gourd(S, 0.42, 0.40, 0.03, 0.75)


def shell(S):
    """A sea snail's house as long as your hand. It lies on its side; the sea is a day away."""
    S.chunk("Shell")
    n, m = 84, 12
    turns = 5.2 * 2 * math.pi
    P = {}
    for i in range(n + 1):
        a = turns * i / n
        k = math.exp(0.155 * (a - turns))                    # 1 at the mouth, next to nothing at the tip
        lip = 1.0 + 0.55 * max(0.0, (i / n - 0.90) / 0.10) ** 2
        knob = 1.0 + 0.16 * max(0.0, math.cos(a * 4.0)) ** 6
        for j in range(m + 1):
            b = 2 * math.pi * j / m
            r = 0.034 * k * (1.0 + 0.95 * math.cos(b) * lip * (knob if math.cos(b) > 0.2 else 1.0))
            z = 0.082 * k * (1.0 + 0.0) + 0.040 * k * math.sin(b) * (1.7 if math.sin(b) < 0 and i > n * 0.8 else 1.0)
            P[i, j] = (z - 0.05, r * math.cos(a), r * math.sin(a))
    for i in range(n):
        for j in range(m):
            q = [P[i, j], P[i + 1, j], P[i + 1, j + 1], P[i, j + 1]]
            b = 2 * math.pi * (j + 0.5) / m
            a = turns * (i + 0.5) / n
            band_ = (i // 5) % 2
            S.face("dye_shell_in" if i > n - 5 and math.cos(b) < 0.45 else ("dye_shell_a" if band_ and math.cos(b) > -0.2 else "dye_shell_b"), q,
                   hint=(math.sin(b), math.cos(b) * math.cos(a), math.cos(b) * math.sin(a)), smooth=True)


def smooth_pots(S):
    for ch in S.chunks.values():
        if "Clay" in ch.parts:
            if "Pot" in ch.parts:
                v, f, u, s = ch.parts["Pot"]
                v2, f2, u2, s2 = ch.parts.pop("Clay")
                b = len(v)
                v.extend(v2)
                f.extend([[i + b for i in q] for q in f2])
                u.extend(u2)
                s.extend(s2)
            else:
                ch.parts["Pot"] = ch.parts.pop("Clay")


def look(obs, small):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "VERTEX"
    sc.display.shading.show_cavity = True
    sc.render.resolution_x, sc.render.resolution_y = 1500, 900
    cam = bpy.data.objects.new("C", bpy.data.cameras.new("C"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    if small:
        for i, o in enumerate(obs):
            big = max(o.dimensions)
            o.scale = [0.85 / big] * 3
            c = sum((Vector(v) for v in o.bound_box), Vector()) / 8 * (0.85 / big)
            o.location = Vector(((i % 5) * 1.1, 0, -(i // 5) * 1.1)) - c
        cam.location, cam.rotation_euler = (3.4, -7.0, 0.6), (math.radians(76), 0, math.radians(10))
        cam.data.lens = 42
    else:
        cam.location, cam.rotation_euler = (1.5, -12.0, 5.0), (math.radians(68), 0, math.radians(5))
        cam.data.lens = 34
    sc.render.filepath = "/tmp/kin.png"
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    O.materials()
    small = "--things" in sys.argv
    if small:
        S = Z.Bazaar("kin_things")
        for f in (pipe, comb, net, snare, hat, ladle, stick, goat, kin_stone, drums, lamp_pole, net_poles, grave, supper_mat, shell):
            f(S)
        smooth_pots(S)
        obs = K.export(S, os.path.join(GAME, "assets", "sites", "kin_things.glb"), "/tmp/kin_things.json", {}, weld=True, after=lambda o: (O.paint(o)))
    else:
        S = Z.Bazaar("kin_yard")
        table(S)
        fire(S)
        round_about(S)
        smooth_pots(S)
        obs = K.export(S, os.path.join(GAME, "assets", "sites", "kin_yard.glb"), os.path.join(GAME, "data", "sites", "kin_yard.json"), {"size": [18.0, 8.0], "dress": "sandstone"}, weld=True, after=O.paint)
    if "--look" in sys.argv:
        look(obs, small)


if __name__ == "__main__":
    main()
