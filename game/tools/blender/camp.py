"""The camp by the dry river (act 3), where whoever isn't out with you waits: an awning of dyed cloth on poles with
carpets and cushions under it, a low tent, logs round the fire, a pot on its tripod, wood, water skins, a saddle.

    python camp.py     (bpy) -> assets/sites/camp.glb       The fire is at 0, the awning towards +Y. Author: Claude (NAMAROTH).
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
import weighing_court as W  # noqa: E402

GAME = J.GAME
R = random.Random(5)


def cloth(S, dyes, P, n, m, thick=False):
    """A sheet whose points are P(u, v), 0..1 both ways, in stripes along u."""
    for i in range(n):
        for j in range(m):
            q = [Vector(P(a, b)) for a, b in ((i / n, j / m), ((i + 1) / n, j / m), ((i + 1) / n, (j + 1) / m), (i / n, (j + 1) / m))]
            c = (q[1] - q[0]).cross(q[3] - q[0])
            S.face("dye_" + dyes[i * len(dyes) * 2 // n % len(dyes)], [tuple(p) for p in q], hint=tuple(c if c.z > 0 else -c), smooth=True)


def awning(S):
    S.chunk("awning")
    x0, x1, y0, y1 = -2.9, 2.9, 2.9, 6.3
    top = lambda u, v: (x0 + (x1 - x0) * u, y0 + (y1 - y0) * v, 2.25 + 0.45 * math.sin(math.pi * min(1.0, v * 1.15)) - 0.20 * math.sin(math.pi * 3 * u) ** 2 * (0.35 + 0.65 * math.sin(math.pi * v)) - 0.35 * v)
    cloth(S, ("crimson", "cream", "indigo", "cream"), top, 24, 10)
    # the edge in front hangs down in points, the back comes down to the ground
    for i in range(12):
        a, b = i / 12, (i + 1) / 12
        p, q = Vector(top(a, 0)), Vector(top(b, 0))
        S.face("dye_marigold" if i % 2 else "dye_crimson", [tuple(p), tuple(q), ((p.x + q.x) / 2, p.y - 0.03, (p.z + q.z) / 2 - 0.30)], hint=(0, -1, 0))
    back = lambda u, v: (x0 + (x1 - x0) * u, y1 + 0.55 * v + 0.05 * math.sin(u * 40), Vector(top(u, 1)).z * (1 - v) + 0.02)
    cloth(S, ("crimson", "cream", "indigo", "cream"), back, 24, 5)
    for x in (x0, 0.0, x1):
        for y in (y0, y1):
            h = top((x - x0) / (x1 - x0), (y - y0) / (y1 - y0))[2]
            S.tube("Wood", (x, y, 0), (x, y, h + 0.12), 0.040, 7)
            S.lathe("Brass", [(0, 0), (0.05, 0.04), (0.02, 0.12), (0, 0.18)], (x, y, h + 0.10), segs=8)
            if x:
                s = 1 if x > 0 else -1
                S.tube("dye_sack", (x, y, h + 0.02), (x + s * 1.1, y + (-0.5 if y == y0 else 0.5), 0.02), 0.010, 4)
                S.tube("Wood", (x + s * 1.1, y + (-0.5 if y == y0 else 0.5), 0.14), (x + s * 1.02, y + (-0.45 if y == y0 else 0.45), -0.1), 0.022, 5)
    # under it
    for k, (x, y, w, d, m, a) in enumerate(((-1.35, 4.5, 2.5, 1.7, "CarpetA", 0.06), (1.35, 4.6, 2.4, 1.6, "CarpetB", -0.09), (0.0, 5.5, 2.2, 1.3, "CarpetA", 0.4))):
        c, s = math.cos(a), math.sin(a)
        S.face(m, [(x + u * c - v * s, y + u * s + v * c, 0.025 + 0.012 * k) for u, v in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))], hint=(0, 0, 1), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
    for x, y, d, a in ((-2.2, 5.7, "saffron", 0.3), (-1.6, 5.8, "turquoise", -0.2), (1.7, 5.7, "pink", 0.1), (2.3, 5.4, "blue", 0.9), (0.4, 5.9, "marigold", 0.0)):
        n = 10
        for i in range(n):
            for j in range(4):
                f = lambda t, h: (x + 0.30 * abs(math.cos(t)) ** 0.7 * math.copysign(1, math.cos(t)) * math.cos(h) ** 0.5, y + 0.24 * abs(math.sin(t)) ** 0.7 * math.copysign(1, math.sin(t)) * math.cos(h) ** 0.5, 0.14 + 0.12 * math.sin(h))
                t0, t1 = 2 * math.pi * i / n + a, 2 * math.pi * (i + 1) / n + a
                h0, h1 = -math.pi / 2 + math.pi * j / 4, -math.pi / 2 + math.pi * (j + 1) / 4
                h0, h1 = max(h0, -1.55), min(h1, 1.55)
                S.face("dye_" + d, [f(t0, h0), f(t1, h0), f(t1, h1), f(t0, h1)], hint=(math.cos((t0 + t1) / 2) * math.cos((h0 + h1) / 2), math.sin((t0 + t1) / 2) * math.cos((h0 + h1) / 2), math.sin((h0 + h1) / 2)), smooth=True)
    S.box("Wood", (2.35, 4.2, 0.24), (0.55, 0.85, 0.48), 0.2)
    for q in (-0.3, 0.3):
        S.box("Brass", (2.35 - 0.2 * q, 4.2 + q, 0.245), (0.575, 0.05, 0.50), 0.2, collide=False)
    for i in range(3):
        J.jar(S, -2.45 + 0.42 * i, 3.5 + 0.1 * (i % 2), 0.0, 0.75 + 0.15 * i)
    Z.lamp(S, -1.0, 4.4, 2.42, 0.5)
    Z.lamp(S, 1.0, 4.4, 2.42, 0.5)


def low_tent(S):
    S.chunk("low_tent")
    c, a = Vector((-4.6, -0.6, 0)), 0.35
    u, v = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
    H, L, W_ = 1.45, 2.6, 1.15
    for s in (-1, 1):
        def side(p, q, s=s):
            sag = 0.10 * math.sin(math.pi * p) * math.sin(math.pi * q)
            z = H * (1 - q) - 0.06 * math.sin(math.pi * p) * (1 - q)
            return tuple(c + u * (L * (p - 0.5)) + v * s * (W_ * q - sag * 0.8) + Vector((0, 0, z - sag)))
        cloth(S, ("sack", "wicker"), side, 14, 6)
    for e in (-1, 1):
        q = c + u * (L / 2 * e)
        S.tube("Wood", tuple(q), tuple(q + Vector((0, 0, H + 0.12))), 0.035, 6)
        S.tube("dye_sack", tuple(q + Vector((0, 0, H))), tuple(q + u * e * 1.0 + Vector((0, 0, 0.02))), 0.010, 4)
        if e < 0:       # shut behind
            S.face("dye_sack", [tuple(q + v * W_), tuple(q - v * W_), tuple(q + Vector((0, 0, H)))], hint=tuple(-u))
    S.face("CarpetB", [tuple(c + u * a_ + v * b_ + Vector((0, 0, 0.03))) for a_, b_ in ((-1.1, -0.6), (1.5, -0.6), (1.5, 0.6), (-1.1, 0.6))], hint=(0, 0, 1), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
    S.collide((c.x, c.y, 0.5), (L, 1.8, 1.0), a)


def fire(S):
    S.chunk("hearth")
    for i in range(11):
        a = 2 * math.pi * i / 11 + R.uniform(-0.1, 0.1)
        S.box("Stone", (0.52 * math.cos(a), 0.52 * math.sin(a), 0.07), (0.24, 0.17, R.uniform(0.15, 0.22)), a + 1.57, R.uniform(-0.2, 0.2), collide=False)
    for i in range(7):
        a = 2 * math.pi * i / 7
        S.tube("Dark", (0.34 * math.cos(a), 0.34 * math.sin(a), 0.04), (0.03 * math.cos(a), 0.03 * math.sin(a), 0.24), 0.040, 6, caps=True)
    top = Vector((0, 0, 1.62))
    for i in range(3):
        a = 2 * math.pi * i / 3 + 0.5
        S.tube("Wood", (0.80 * math.cos(a), 0.80 * math.sin(a), 0), tuple(top + Vector((-0.08 * math.cos(a), -0.08 * math.sin(a), 0.10))), 0.026, 6)
    S.tube("Iron", (0, 0, 1.58), (0, 0, 0.98), 0.010, 4)
    S.lathe("Iron", [(0.0, 0.52), (0.13, 0.54), (0.215, 0.66), (0.225, 0.78), (0.19, 0.87), (0.205, 0.90), (0.18, 0.90), (0.17, 0.80), (0.0, 0.79)], (0, 0, 0), segs=16)
    for q in (-1, 1):
        S.tube("Iron", (0.19 * q, 0, 0.89), (0.0, 0, 1.06), 0.008, 4)
    # logs to sit on
    for x, y, a, L in ((-1.95, 0.55, 1.35, 1.7), (1.95, 0.45, -1.30, 1.6), (0.1, 2.05, 0.06, 1.5)):
        d = Vector((math.cos(a), math.sin(a), 0))
        p, q = Vector((x, y, 0.20)) - d * L / 2, Vector((x, y, 0.20)) + d * L / 2
        S.tube("Wood", tuple(p), tuple(q), 0.205, 10, caps=True)
        S.collide((x, y, 0.20), (L, 0.40, 0.42), a)
    # wood for the night, water skins, a saddle on a rail
    for i in range(13):
        S.tube("Wood", (3.3 + R.uniform(-0.04, 0.04), -1.5 + 0.17 * (i % 5) + 0.08 * (i // 5 % 2), 0.07 + 0.13 * (i // 5)), (4.2 + R.uniform(-0.1, 0.1), -1.5 + 0.17 * (i % 5) + 0.08 * (i // 5 % 2), 0.07 + 0.13 * (i // 5)), 0.065, 6, caps=True)
    S.collide((3.75, -1.15, 0.2), (1.0, 0.9, 0.4))
    x = 4.4
    for y in (0.6, 2.4):
        S.tube("Wood", (x, y, 0), (x, y, 1.12), 0.045, 6)
    S.tube("Wood", (x, 0.35, 1.05), (x, 2.65, 1.05), 0.040, 6)
    S.collide((x, 1.5, 0.55), (0.14, 2.2, 1.1))
    for i, y in enumerate((0.9, 1.25)):
        S.lathe("dye_wicker", [(0, -0.62), (0.10, -0.58), (0.15, -0.42), (0.12, -0.20), (0.04, -0.08), (0.05, -0.02), (0, 0)], (x, y, 1.02), segs=10)
    for i in range(9):                              # a blanket and a saddle over it
        t0, t1 = math.pi * i / 9, math.pi * (i + 1) / 9
        f = lambda t, r: (x + r * math.cos(t), 0, 1.02 + r * 1.2 * math.sin(t) - (0.0))
        for r, y0, y1, m in ((0.19, 1.55, 2.30, "dye_crimson"), (0.235, 1.68, 2.16, "dye_wicker")):
            a, b = f(t0, r), f(t1, r)
            S.face(m, [(a[0], y0, a[2]), (b[0], y0, b[2]), (b[0], y1, b[2]), (a[0], y1, a[2])], hint=(math.cos((t0 + t1) / 2), 0, math.sin((t0 + t1) / 2)), smooth=True)
    for s in (-1, 1):
        S.face("dye_crimson", [(x + s * 0.19, 1.55, 1.02), (x + s * 0.19, 2.30, 1.02), (x + s * 0.23, 2.30, 0.62), (x + s * 0.23, 1.55, 0.62)], hint=(s, 0, 0))
        S.lathe("Brass", [(0.07, -0.012), (0.085, 0.0), (0.07, 0.012)], (x + s * 0.29, 1.92, 0.50), segs=12)
        S.tube("dye_wicker", (x + s * 0.24, 1.92, 1.0), (x + s * 0.29, 1.92, 0.56), 0.012, 4)
    Z.sack(S, 3.2, 3.2, 0.0, 1.0, "turmeric")
    Z.sack(S, 3.6, 3.35, 0.0, 0.9, "salt")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    W.materials()
    S = Z.Bazaar("camp")
    awning(S)
    low_tent(S)
    fire(S)
    K.export(S, os.path.join(GAME, "assets", "sites", "camp.glb"), os.path.join(GAME, "data", "sites", "camp.json"), {"size": [11.0, 13.0], "dress": "sandstone"}, weld=True, after=Z.paint)


if __name__ == "__main__":
    main()
