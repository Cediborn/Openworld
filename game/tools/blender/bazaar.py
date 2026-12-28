"""The bazaar before the gate of Kesargarh (act 3), from the user's own picture (production/qa/reference/act3/bazaar.jpg):
one street straight to the fort's gate, stalls under dyed cloth on both sides of it, tall red houses with hanging
balconies behind them, and an old arch at the desert's end.

    python bazaar.py [--look]     (bpy) -> assets/sites/bazaar.glb, data/sites/bazaar.json

In Blender: the street runs along Y, the fort is towards +Y, the ground at 0. Its stones are only names here
(scripts/sandstone.gd puts them on); its cloth, spices and flowers are painted into the corners of one material.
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
from howdah import blind_arch  # noqa: E402

GAME = J.GAME
R = random.Random(23)
SX = 2.25              # the street's middle
SW = 3.9               # and its half width, stall to stall
DYE = {"turquoise": (0.03, 0.34, 0.36), "saffron": (0.80, 0.33, 0.02), "pink": (0.72, 0.05, 0.22), "blue": (0.05, 0.12, 0.42), "crimson": (0.46, 0.02, 0.04), "green": (0.06, 0.24, 0.07),
       "cream": (0.72, 0.62, 0.44), "marigold": (0.92, 0.36, 0.01), "lemon": (0.86, 0.60, 0.05), "turmeric": (0.80, 0.45, 0.02), "chilli": (0.52, 0.035, 0.015), "cumin": (0.30, 0.17, 0.06),
       "indigo": (0.03, 0.04, 0.20), "coriander": (0.36, 0.32, 0.12), "sack": (0.44, 0.31, 0.17), "wicker": (0.34, 0.20, 0.09), "orange": (0.85, 0.27, 0.02), "lime": (0.25, 0.42, 0.05), "purple": (0.20, 0.03, 0.22), "salt": (0.78, 0.76, 0.72)}


def materials():
    J.materials()
    K.mat("Brass", None, (0.72, 0.50, 0.18), 0.4, metal=1.0, scale=1.0)
    K.mat("Dyed", None, (1, 1, 1), 1.0, scale=1.0)
    K.mat("Flame", None, (1.0, 0.6, 0.2), 1.0, emit=(1.0, 0.6, 0.2))
    for n, c in DYE.items():
        K.mat("dye_" + n, None, c, 1.0, scale=1.0)
    for n, a, b, c, seed in (("CarpetA", (0.42, 0.05, 0.05), (0.08, 0.09, 0.22), (0.80, 0.62, 0.36), 3), ("CarpetB", (0.09, 0.11, 0.26), (0.45, 0.08, 0.06), (0.82, 0.70, 0.48), 8)):
        K.mat(n, K.tex_carpet(n, a, b, c, seed), (1, 1, 1), 1.0, scale=1.0, double=True)


class Bazaar(J.Shaded):
    pass


def paint(obs, low=0.55, tint=(1.0, 0.86, 0.76), soft=False):
    """The shade of jharna.py; then every dye goes into the corners of the one cloth."""
    J.shade(obs, low, tint, soft)
    for o in obs:
        me = o.data
        names = [m.name for m in me.materials]
        goods = [i for i, n in enumerate(names) if n in ("Brass", "Clay", "Pot") or n.startswith("Carpet")]
        dyes = {i: DYE[n[4:]] for i, n in enumerate(names) if n.startswith("dye_")}
        col = me.color_attributes["Col"]
        for p in me.polygons:           # what is for sale stands in the light its cloth lets through
            if p.material_index in goods:
                for li in p.loop_indices:
                    g = 0.72 + 0.28 * (col.data[li].color[0] - low) / (1 - low)
                    col.data[li].color = (g, g, g, 1.0)
        if not dyes:
            continue
        me.materials.append(K.MATS["Dyed"])
        one = len(me.materials) - 1
        for p in me.polygons:
            d = dyes.get(p.material_index)
            if d is None:
                continue
            for li in p.loop_indices:
                g = 1.30 * (0.72 + 0.28 * (col.data[li].color[0] - low) / (1 - low))
                col.data[li].color = [min(1.0, g * q) for q in d] + [1.0]
            p.material_index = one


# ------------------------------------------------------------------ goods

def pot(S, x, y, z, s, kind=0):
    """A brass pot: the round water pot, the tall one with a neck, the dish."""
    prof = ([(0.10, 0), (0.24, 0.07), (0.30, 0.20), (0.25, 0.33), (0.13, 0.40), (0.12, 0.44), (0.18, 0.48), (0.15, 0.48)],
            [(0.12, 0), (0.13, 0.03), (0.08, 0.07), (0.22, 0.22), (0.24, 0.32), (0.10, 0.46), (0.08, 0.66), (0.15, 0.72), (0.12, 0.72)],
            [(0.14, 0), (0.30, 0.08), (0.36, 0.13), (0.34, 0.14), (0.24, 0.07), (0.0, 0.05)])[kind]
    S.lathe("Brass", [(r * s, q * s) for r, q in prof], (x, y, z), segs=12)
    return z + prof[-1][1] * s


def heap(S, dye, x, y, z, r, hh):
    """What is sold by the scoop, in a cone."""
    S.lathe("dye_" + dye, [(r, 0), (r * 0.82, hh * 0.30), (r * 0.42, hh * 0.75), (r * 0.12, hh * 0.98), (0, hh)], (x, y, z), segs=12)


def sack(S, x, y, z, s, dye):
    """An open sack with its edge rolled down."""
    S.lathe("dye_sack", [(0.24 * s, 0), (0.31 * s, 0.10 * s), (0.32 * s, 0.34 * s), (0.29 * s, 0.50 * s), (0.34 * s, 0.50 * s), (0.35 * s, 0.58 * s), (0.30 * s, 0.61 * s), (0.27 * s, 0.56 * s)], (x, y, z), segs=12)
    heap(S, dye, x, y, z + 0.54 * s, 0.28 * s, 0.20 * s)


def basket(S, x, y, z, r, fruit=None, n=9):
    S.lathe("dye_wicker", [(r * 0.72, 0), (r, r * 0.52), (r * 1.06, r * 0.56), (r * 0.95, r * 0.56), (r * 0.80, r * 0.36), (0, r * 0.34)], (x, y, z), segs=12)
    if fruit:
        q = r * 0.27
        for i in range(n):
            a, d = i * 2.4, r * 0.72 * math.sqrt(i / n)
            c = (x + math.cos(a) * d, y + math.sin(a) * d, z + r * 0.50 + q * (1.25 - 0.9 * i / n))
            S.lathe("dye_" + fruit, [(0, -q), (q * 0.86, -q * 0.5), (q * 0.86, q * 0.5), (0, q)], c, segs=6)


def garland(S, x, y, z, L, dye="marigold"):
    """Flowers on a string."""
    n = int(L / 0.075)
    for i in range(n):
        r = 0.045 + 0.006 * ((i * 7) % 3)
        S.lathe("dye_" + (dye if i % 6 else "cream"), [(0, -r), (r, 0), (0, r)], (x + 0.008 * math.sin(i), y, z - 0.075 * i), segs=5)


def bolt(S, x, y, z, L, yaw, dye, r=0.075):
    a = Vector((math.cos(yaw), math.sin(yaw), 0)) * L / 2
    S.tube("dye_" + dye, Vector((x, y, z)) - a, Vector((x, y, z)) + a, r, 8, caps=True)


def hung(S, dye, a, b, z0, z1, folds=5, depth=0.06):
    """A cloth hanging from a line between two places."""
    n = folds * 4
    d = Vector((b[0] - a[0], b[1] - a[1], 0))
    m = Vector((-d.y, d.x, 0)).normalized()
    P = [Vector((a[0], a[1], 0)) + d * (i / n) + m * depth * math.sin(i / n * folds * 2 * math.pi) for i in range(n + 1)]
    mat = dye if dye.startswith("Carpet") else "dye_" + dye
    for i in range(n):
        u0, u1 = i / n, (i + 1) / n
        S.face(mat, [(P[i].x, P[i].y, z0), (P[i + 1].x, P[i + 1].y, z0), (P[i + 1].x, P[i + 1].y, z1), (P[i].x, P[i].y, z1)], smooth=not dye.startswith("Carpet"), uvs=[(u0, 0), (u1, 0), (u1, 1), (u0, 1)])


def lamp(S, x, y, z, drop):
    S.tube("Brass", (x, y, z), (x, y, z - drop), 0.008, 4)
    S.lathe("Brass", [(0.0, -0.30), (0.05, -0.27), (0.03, -0.23), (0.13, -0.15), (0.14, -0.04), (0.06, 0.06), (0.02, 0.10), (0.0, 0.12)], (x, y, z - drop), segs=10)


# ------------------------------------------------------------------ a stall

def stall(S, y, side, w, kind, dye, dye2=None):
    """One stall. side: -1 west of the street, +1 east. It stands with its table to the street."""
    x0 = SX + side * SW
    F = lambda u, v: (x0 + side * v, y + u)              # u along the street, v away from it
    yaw = 0.0 if side > 0 else math.pi
    # poles, a little out of true, and the cloth over them
    lean = [R.uniform(-0.10, 0.10) for _ in range(4)]
    front, backz = 2.22 + R.uniform(-0.05, 0.12), 2.95 + R.uniform(-0.1, 0.2)
    c = [(-w / 2, -0.35), (w / 2, -0.35), (w / 2, 2.25), (-w / 2, 2.25)]
    for i, (u, v) in enumerate(c):
        z = front if i < 2 else backz
        S.tube("Wood", (*F(u + lean[i], v - (0.5 if i < 2 else 0.0)), 0.0), (*F(u, v), z - 0.02), 0.042, 6)
    S.tube("Wood", (*F(-w / 2 - 0.1, -0.35), front - 0.07), (*F(w / 2 + 0.1, -0.35), front - 0.07), 0.035, 6)
    S.tube("Wood", (*F(-w / 2 - 0.1, 2.25), backz - 0.07), (*F(w / 2 + 0.1, 2.25), backz - 0.07), 0.035, 6)
    n, m = 8, 6
    sag = R.uniform(0.14, 0.26)

    def A(i, j):
        s, t = i / n, j / m                               # t: 0 at the back, 1 at the front edge that hangs over
        v = 2.35 - 3.25 * t
        z = backz + 0.04 + (front - backz) * min(1.0, t * 3.25 / 2.6) - 0.16 * max(0, t - 0.8) * 5
        return Vector((*F(-w / 2 - 0.14 + (w + 0.28) * s, v), z - sag * math.sin(math.pi * s) * math.sin(math.pi * min(t * 1.2, 1.0)) + 0.012 * math.sin(s * 25 + t * 4)))
    for i in range(n):
        for j in range(m):
            f = [A(i, j), A(i + 1, j), A(i + 1, j + 1), A(i, j + 1)]
            q = dye2 if dye2 and i % 2 else dye
            S.face("dye_" + q, f, hint=(0, 0, 1), smooth=not dye2)
            S.face("dye_" + q, [p - Vector((0, 0, 0.012)) for p in f], hint=(0, 0, -1), smooth=not dye2)
        a, b = A(i, m), A(i + 1, m)                      # its hem
        mid = (a + b) / 2 - Vector((0, 0, 0.26))
        for q in (0, 1):
            S.face("dye_" + (dye2 or "cream"), [a, b, b - Vector((0, 0, 0.17)), mid, a - Vector((0, 0, 0.17))], hint=(-side * (1 - 2 * q), 0, 0))
    # the table
    tz = 0.80
    S.box("Wood", (*F(0, 0.70), tz - 0.03), (1.25, w - 0.25, 0.06))
    for u in (-w / 2 + 0.25, w / 2 - 0.25):
        for v in (0.16, 1.24):
            S.box("Wood", (*F(u, v), tz / 2 - 0.03), (0.08, 0.08, tz - 0.06), collide=False)
    S.collide((*F(0, 0.70), tz / 2), (1.25, w - 0.25, tz))
    if kind != "spice":
        hung(S, R.choice(("crimson", "indigo", "green", "cream")), F(-w / 2 + 0.15, 0.06), F(w / 2 - 0.15, 0.06), 0.06, tz - 0.05, 7, 0.018)
    U = lambda: R.uniform(-w / 2 + 0.35, w / 2 - 0.35)
    if kind == "brass":
        for i in range(9):
            u = -w / 2 + 0.38 + (w - 0.76) * i / 8
            pot(S, *F(u, 0.42 + 0.10 * (i % 2)), tz, R.uniform(0.55, 0.85), i % 3)
            pot(S, *F(u + 0.08, 1.0), tz, R.uniform(0.7, 1.05), (i + 1) % 2)
        for u, k in ((-w / 2 + 0.15, 1.25), (w / 2 - 0.1, 1.1)):
            z = pot(S, *F(u, -0.38), 0.0, k, 0)
            z = pot(S, *F(u, -0.38), z - 0.02, k * 0.8, 0)
            pot(S, *F(u, -0.38), z - 0.02, k * 0.55, 0)
            S.collide((*F(u, -0.38), 0.5), (0.6, 0.6, 1.0))
        for i in range(5):
            lamp(S, *F(-w / 2 + 0.4 + (w - 0.8) * i / 4, -0.30), front, R.uniform(0.18, 0.5))
        hung(S, dye, F(-w / 2 + 0.1, 2.2), F(w / 2 - 0.1, 2.2), 0.3, backz - 0.05, 6, 0.05)
    elif kind == "spice":
        k = ["turmeric", "chilli", "cumin", "coriander", "salt", "marigold", "crimson", "green"]
        R.shuffle(k)
        for i in range(5):
            u = -w / 2 + 0.36 + (w - 0.72) * i / 4
            sack(S, *F(u, -0.42 + 0.06 * (i % 2)), 0.0, R.uniform(0.95, 1.2), k[i])
            S.lathe("Clay", [(0.12, 0), (0.22, 0.09), (0.23, 0.12), (0.18, 0.09)], (*F(u, 0.36), tz), segs=10)
            heap(S, k[(i + 3) % 8], *F(u, 0.36), tz + 0.08, 0.18, 0.15)
            sack(S, *F(u + 0.1, 0.98), tz, 0.62, k[(i + 5) % 8])
        S.collide((*F(0, -0.40), 0.35), (0.75, w - 0.2, 0.7))
        for u in (-w / 2 + 0.05, w / 2 - 0.05):
            garland(S, *F(u, -0.33), front - 0.02, 1.0)
        hung(S, "cream", F(-w / 2 + 0.1, 2.2), F(w / 2 - 0.1, 2.2), 0.3, backz - 0.05, 6, 0.05)
    elif kind == "cloth":
        k = ["pink", "saffron", "turquoise", "blue", "green", "crimson", "purple", "lemon"]
        for r_ in range(4):
            for i in range(6 - r_ % 2):
                bolt(S, *F(-w / 2 + 0.45 + (w - 0.9) * (i + 0.5 * (r_ % 2)) / 5, 0.72), tz + 0.075 + 0.135 * r_, 1.05, 0.0, k[(i * 3 + r_ * 5) % 8])
        for i in range(5):
            u = -w / 2 + 0.12 + (w - 0.24) * i / 5
            hung(S, k[(i * 3 + 1) % 8], F(u, 2.2), F(u + (w - 0.3) / 5 - 0.03, 2.2), R.uniform(0.3, 0.8), backz - 0.05, 2, 0.045)
        for u in (-w / 2 - 0.02, w / 2 + 0.02):
            hung(S, k[R.randrange(8)], F(u, -0.25), F(u, 0.75), 1.15, front - 0.03, 3, 0.03)
    elif kind == "carpet":
        for i in range(2):
            u = -w / 2 + 0.12 + (w - 0.24) * i / 2
            hung(S, "CarpetA" if i else "CarpetB", F(u, 2.18), F(u + (w - 0.3) / 2, 2.18), 0.25, backz - 0.05, 1, 0.02)
        for i in range(3):
            z = tz + 0.03 + 0.05 * i
            c_ = F(0.1 * (i - 1), 0.70)
            a, b = 0.55, w / 2 - 0.45
            S.face("CarpetA" if i % 2 else "CarpetB", [(c_[0] - a, c_[1] - b, z), (c_[0] + a, c_[1] - b, z), (c_[0] + a, c_[1] + b, z), (c_[0] - a, c_[1] + b, z)], hint=(0, 0, 1), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
            S.box("dye_crimson", (*c_, z - 0.027), (1.1, 2 * b, 0.05), collide=False, faces=["-x", "+x", "-y", "+y"])
        for i in range(4):
            u = w / 2 - 0.25 - 0.22 * i
            S.tube("dye_" + ("crimson", "indigo", "cumin", "crimson")[i], (*F(u, -0.30), 0.0), (*F(u + 0.05, 0.02), 1.35 + 0.1 * (i % 3)), 0.10, 8, caps=True)
        S.collide((*F(w / 2 - 0.55, -0.15), 0.6), (0.4, 0.9, 1.2))
    elif kind == "fruit":
        k = ["orange", "lime", "lemon", "crimson", "green", "orange", "purple"]
        for i in range(5):
            basket(S, *F(-w / 2 + 0.42 + (w - 0.84) * i / 4, 0.44), tz, 0.27, k[i], 9)
            basket(S, *F(-w / 2 + 0.42 + (w - 0.84) * i / 4, 1.0), tz + 0.02, 0.27, k[(i + 3) % 7], 9)
        for i in range(3):
            basket(S, *F(-w / 2 + 0.55 + (w - 1.1) * i / 2, -0.40), 0.0, 0.42, k[(i * 2 + 1) % 7], 14)
        S.collide((*F(0, -0.38), 0.25), (0.8, w - 0.3, 0.5))
        hung(S, dye, F(-w / 2 + 0.1, 2.2), F(w / 2 - 0.1, 2.2), 0.3, backz - 0.05, 6, 0.05)
    elif kind == "flowers":
        for i in range(15):
            garland(S, *F(-w / 2 + 0.15 + (w - 0.3) * i / 14, -0.33 if i % 2 else 0.05), front - 0.03, R.uniform(0.55, 1.15), ("marigold", "lemon", "crimson", "marigold")[i % 4])
        for i in range(4):
            basket(S, *F(-w / 2 + 0.5 + (w - 1.0) * i / 3, 0.55), tz, 0.30)
            heap(S, ("marigold", "pink", "lemon", "salt")[i], *F(-w / 2 + 0.5 + (w - 1.0) * i / 3, 0.55), tz + 0.10, 0.26, 0.20)
        hung(S, "green", F(-w / 2 + 0.1, 2.2), F(w / 2 - 0.1, 2.2), 0.3, backz - 0.05, 6, 0.05)
    elif kind == "clay":
        for i in range(6):
            J.jar(S, *F(-w / 2 + 0.4 + (w - 0.8) * i / 5, 0.5), tz, R.uniform(0.45, 0.65))
            J.jar(S, *F(-w / 2 + 0.4 + (w - 0.8) * i / 5, 1.02), tz, R.uniform(0.5, 0.75))
        for i in range(4):
            J.jar(S, *F(-w / 2 + 0.4 + (w - 0.8) * i / 3, -0.35), 0.0, R.uniform(0.9, 1.25))
        hung(S, dye, F(-w / 2 + 0.1, 2.2), F(w / 2 - 0.1, 2.2), 0.3, backz - 0.05, 6, 0.05)
    S.spot("stall_%s_%d" % ("w" if side < 0 else "e", round(y)), (*F(0.0, 1.75), 0.0))
    S.spot("buyer_%s_%d" % ("w" if side < 0 else "e", round(y)), (*F(0.0, -1.35), 0.0))


# ------------------------------------------------------------------ houses

def balcony(S, x, y, z, side, w=2.0, dome=True):
    """A closed balcony hung on brackets, three small arches to the street, an eave, a little dome."""
    d, H = 0.85, 2.15
    X = lambda v: x - side * v                            # out of the wall, over the street
    for k in range(4):                                     # the corbel it stands on, step under step
        q = d * (4 - k) / 4
        S.box("Trim", (X(q / 2), y, z - 0.12 - 0.17 * k), (q, w - 0.22 * k, 0.17), collide=False)
    S.box("Ashlar", (X(d / 2), y, z + 0.02), (d + 0.08, w + 0.10, 0.12), collide=False)
    S.box("Trim", (X(d - 0.05), y, z + 0.42), (0.10, w, 0.70), collide=False)
    for q in (-1, 1):
        S.box("Trim", (X(d / 2), y + q * (w / 2 - 0.05), z + 0.42), (d, 0.10, 0.70), collide=False)
    n = 3
    for i in range(n + 1):
        v = y - w / 2 + 0.08 + (w - 0.16) * i / n
        S.lathe("Trim", [(0.075, 0), (0.05, 0.10), (0.045, 0.7), (0.08, 0.78)], (X(d - 0.06), v, z + 0.76), segs=6)
        if i < n:
            S.arch_panel("Ashlar", (X(d - 0.06), v + (w - 0.16) / n / 2), math.pi / 2, (w - 0.16) / n - 0.05, 0.10, z + 1.35, z + H, "cusped", 8)
    for q in (-1, 1):
        S.arch_panel("Ashlar", (X(d / 2), y + q * (w / 2 - 0.06)), 0.0, d - 0.12, 0.10, z + 1.35, z + H, "cusped", 8)
    S.face("Dark", [(x - side * 0.03, y - w / 2 + 0.15, z + 0.1), (x - side * 0.03, y + w / 2 - 0.15, z + 0.1), (x - side * 0.03, y + w / 2 - 0.15, z + H - 0.05), (x - side * 0.03, y - w / 2 + 0.15, z + H - 0.05)], hint=(-side, 0, 0))
    o = 0.32
    top = [(X(0), y - w / 2 - 0.05), (X(d + 0.05), y - w / 2 - 0.05), (X(d + 0.05), y + w / 2 + 0.05), (X(0), y + w / 2 + 0.05)]
    low = [(X(0), y - w / 2 - o), (X(d + o), y - w / 2 - o), (X(d + o), y + w / 2 + o), (X(0), y + w / 2 + o)]
    for i in range(3):
        S.face("Trim", [(*low[i], z + H - 0.10), (*low[i + 1], z + H - 0.10), (*top[i + 1], z + H + 0.12), (*top[i], z + H + 0.12)], hint=(0, 0, 1))
        S.face("Trim", [(*low[i], z + H - 0.16), (*low[i + 1], z + H - 0.16), (*top[i + 1], z + H + 0.02), (*top[i], z + H + 0.02)], hint=(0, 0, -1))
        S.face("Trim", [(*low[i], z + H - 0.16), (*low[i + 1], z + H - 0.16), (*low[i + 1], z + H - 0.10), (*low[i], z + H - 0.10)], hint=(low[i][0] + low[i + 1][0] - 2 * X(d / 2), low[i][1] + low[i + 1][1] - 2 * y, 0))
    S.box("Ashlar", (X(d / 2), y, z + H + 0.14), (d + 0.1, w + 0.1, 0.10), collide=False)
    if dome:
        r = d * 0.52
        S.lathe("Trim", [(r * 1.05, 0), (r * 1.12, 0.08), (r * 1.10, 0.22), (r * 0.90, 0.42), (r * 0.52, 0.60), (r * 0.18, 0.70), (r * 0.10, 0.76), (0.03, 0.80), (0.05, 0.86), (0.0, 0.98)], (X(d / 2), y, z + H + 0.18), segs=12)


def building(S, name, side, y0, y1, floors, depth=8.5, mat="Ashlar", shops=True):
    """A house on the street: shops in deep arches below, balconies and latticed windows above, teeth along the roof."""
    x = SX + side * (SW + 2.75)
    xb = x + side * depth
    L, fh = y1 - y0, 3.55
    H = fh * floors
    n = max(2, round(L / 3.1))
    t = 0.55
    # the front below: a row of arches, each a shop 2.4 m deep
    ops = [{"at": L * (i + 0.5) / n, "w": 2.05, "h": 2.45, "arch": "cusped"} for i in range(n)]
    S.wall(mat, (x, y0), (x, y1), -0.3, fh, t, [dict(o, h=2.75) for o in ops])
    rx = x + side * 2.6
    S.box(mat, (rx + side * 0.15, (y0 + y1) / 2, fh / 2), (0.3, L, fh))
    for i in range(n + 1):
        y = y0 + L * i / n
        S.box(mat, (x + side * 1.35, min(max(y, y0 + 0.15), y1 - 0.15), fh / 2), (2.4, 0.3, fh))
    S.box("Paving", (x + side * 1.3, (y0 + y1) / 2, 0.06), (3.2, L, 0.12), faces=["+z", "-x", "+x"], collide=True)
    S.box("Stone", (x + side * 1.3, (y0 + y1) / 2, fh - 0.12), (2.6, L, 0.24), faces=["-z"], collide=False)
    # what a shop keeps
    for i in range(n):
        y = y0 + L * (i + 0.5) / n
        q = R.randrange(5)
        if q == 0:
            for k in range(6):
                J.jar(S, x + side * (0.9 + 0.55 * (k % 3)), y - 0.7 + 1.4 * (k // 3), 0.12, R.uniform(0.7, 1.1))
        elif q == 1:
            for k in range(4):
                hung(S, ("pink", "turquoise", "lemon", "crimson", "blue", "green")[(i + k * 2) % 6], (rx - side * 0.12, y - 0.85 + 0.45 * k), (rx - side * 0.12, y - 0.47 + 0.45 * k), 0.4, 2.5, 2, 0.04)
        elif q == 2:
            for k in range(5):
                sack(S, x + side * (0.95 + 0.7 * (k % 2)), y - 0.75 + 0.38 * k, 0.12, R.uniform(0.9, 1.15), ("turmeric", "cumin", "coriander", "salt", "chilli")[k])
        elif q == 3:
            for zz in (0.75, 1.35, 1.95):
                S.box("Wood", (rx - side * 0.25, y, zz), (0.42, 1.8, 0.05), collide=False)
                for k in range(5):
                    pot(S, rx - side * 0.25, y - 0.72 + 0.36 * k, zz + 0.03, R.uniform(0.5, 0.72), (k + int(zz * 4)) % 3)
        else:
            hung(S, "CarpetA" if i % 2 else "CarpetB", (rx - side * 0.08, y - 0.8), (rx - side * 0.08, y + 0.8), 0.35, 2.6, 1, 0.01)
    # the body behind and above
    S.box(mat, ((rx + side * 0.3 + xb) / 2, (y0 + y1) / 2, H / 2 - 0.1), (abs(xb - rx) - 0.3, L, H + 0.2))
    S.box(mat, ((x - side * t / 2 + rx + side * 0.35) / 2, (y0 + y1) / 2, (fh + H) / 2), (abs(rx - x) + 0.35 + t / 2, L, H - fh))
    face = x - side * t / 2
    for f in range(1, floors + 1):
        z = fh * f
        S.box("Trim", (face - side * 0.07, (y0 + y1) / 2, z - 0.10), (0.16, L + 0.10, 0.16), collide=False)
        S.box("Trim", (face - side * 0.12, (y0 + y1) / 2, z + 0.04), (0.26, L + 0.16, 0.10), collide=False)
    look = 0.0 if side < 0 else math.pi
    for f in range(1, floors):
        z = fh * f
        for i in range(n):
            y = y0 + L * (i + 0.5) / n
            if (i + f + (side > 0)) % 2 == 0:
                balcony(S, face, y, z + 0.62, side, 2.0, f == floors - 1 or R.random() < 0.4)
            else:
                blind_arch(S, face - side * 0.002, y, look, z + 0.35, 1.45, 2.35, window=True)
    # the gable walls: a window or two
    for yy, a in ((y0 - 0.002, -math.pi / 2), (y1 + 0.002, math.pi / 2)):
        for f in range(1, floors):
            blind_arch(S, (x + xb) / 2, yy, a, fh * f + 0.35, 1.4, 2.3, window=True)
    # the roof
    c = [(face, y0), (xb, y0), (xb, y1), (face, y1)]
    for i in range(4):
        a, b = c[i], c[(i + 1) % 4]
        S.merlons(mat, a, b, H + 0.1, 0.34, w=0.52, gap=0.30, h=0.72)
    S.floor((rx + xb) / 2, (y0 + y1) / 2, abs(xb - rx), L, H + 0.1)
    S.floor(x + side * 1.3, (y0 + y1) / 2, 3.2, L, 0.12)
    # somebody lives behind every second shop: where they go in, and where they are then
    for i in range(0, n, 2):
        y = y0 + L * (i + 0.5) / n
        S.spot("home_%s_%d" % (name, i), (x - side * 0.9, y, 0.0))
        S.spot("inside_%s_%d" % (name, i), (x + side * 1.35, y, 0.12))


def kiosk(S, x, y, z, r=1.25):
    """An open pavilion on a roof: four pillars, an eave, a ribbed dome."""
    for q in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        S.lathe("Trim", [(0.17, 0), (0.17, 0.14), (0.10, 0.22), (0.09, 1.55), (0.17, 1.72), (0.17, 1.8)], (x + q[0] * r * 0.72, y + q[1] * r * 0.72, z), segs=8)
    S.box("Ashlar", (x, y, z + 1.92), (r * 2, r * 2, 0.24), collide=False)
    S.lathe("Trim", [(r * 1.42, 1.84), (r * 1.40, 1.90), (r * 0.98, 2.06)], (x, y, z), segs=4, smooth=False, phase=math.pi / 4)
    S.lathe("Trim", [(r * 1.42, 1.84), (r * 0.9, 1.90)], (x, y, z), segs=4, smooth=False, phase=math.pi / 4, inward=True)
    S.lathe("Ashlar", [(r * 0.86, 2.04), (r * 0.94, 2.30), (r * 0.84, 2.62), (r * 0.52, 2.95), (r * 0.16, 3.12), (0.05, 3.18), (0.08, 3.28), (0.02, 3.36), (0.0, 3.6)], (x, y, z), segs=16)


def arch(S, y):
    """The old arch at the desert's end of the street."""
    w, t, H = 2 * (SW + 2.4), 2.2, 7.4
    o, zs = 4.6, 3.1
    x0, x1 = SX - w / 2, SX + w / 2
    for a, b in ((x0, SX - o / 2), (SX + o / 2, x1)):
        S.box("Ashlar", ((a + b) / 2, y, H / 2 - 0.2), (b - a, t, H + 0.4))
    S.arch_panel("Ashlar", (SX, y), 0.0, o, t, zs, H, "pointed", 14)
    S.collide((SX, y, (6.1 + H) / 2), (o, t, H - 6.1))
    S.box("Ashlar", (SX, y, H + 0.02), (w, t, 0.04), collide=False, faces=["+z"])
    for q in (-1, 1):
        yy = y + q * (t / 2 + 0.04)
        S.arch_panel("Trim", (SX, yy), 0.0, o + 0.5, 0.10, zs - 0.0, zs + 3.35, "pointed", 14)
        for z in (3.0, 6.55):
            S.box("Trim", (SX, y + q * (t / 2 + 0.08), z if z > 4 else -9), (w + 0.2, 0.18, 0.20), collide=False)
        for k in (-1, 1):
            blind_arch(S, SX + k * (o / 2 + 0.98), y + q * (t / 2 + 0.002), q * math.pi / 2, 0.5, 1.15, 2.1, window=False)
            blind_arch(S, SX + k * (o / 2 + 0.98), y + q * (t / 2 + 0.002), q * math.pi / 2, 3.35, 1.15, 2.1, window=True)
        S.merlons("Ashlar", (x0, y + q * (t / 2 - 0.18)), (x1, y + q * (t / 2 - 0.18)), H, 0.36, w=0.55, gap=0.30, h=0.85)
    for k in (-1, 1):
        kiosk(S, SX + k * (w / 2 - 1.1), y, H, 0.95)


def street(S):
    S.chunk("street")
    # worn paving down the middle, and what stands about
    for i in range(11):
        y0, y1 = -24.5 + 4.75 * i, -24.5 + 4.75 * (i + 1)
        S.box("Paving", (SX, (y0 + y1) / 2, -0.21), (2 * SW - 0.6, y1 - y0, 0.5), faces=["+z", "-x", "+x"], collide=False)
    S.floor(SX, 1.5, 2 * SW - 0.6, 52, 0.04)
    x, y = SX + 1.9, -2.6                                  # a brazier in the way, as there always is
    S.lathe("Dark", [(0.10, 0.52), (0.30, 0.60), (0.36, 0.80), (0.33, 0.80), (0.26, 0.64), (0, 0.62)], (x, y, 0), segs=12)
    for k in range(3):
        a = k * 2.094
        S.tube("Dark", (x + 0.30 * math.cos(a), y + 0.30 * math.sin(a), 0), (x + 0.12 * math.cos(a), y + 0.12 * math.sin(a), 0.60), 0.022, 5)
    S.collide((x, y, 0.4), (0.7, 0.7, 0.8))
    S.spot("brazier", (x, y, 0.8))
    for x, y, k in ((SX - 3.2, -14.2, 0), (SX + 3.3, 9.9, 1), (SX - 3.3, 21.0, 0)):
        for i in range(4):
            a = i * 1.7 + k
            J.jar(S, x + 0.42 * math.cos(a), y + 0.42 * math.sin(a), 0.0, R.uniform(0.8, 1.2))


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    S = Bazaar("bazaar")
    materials()
    street(S)
    S.chunk("arch")
    arch(S, -25.6)
    rows = {-1: ((-23.2, -12.6, 2), (-11.2, 0.6, 3), (2.0, 11.6, 2), (13.0, 25.0, 3)), 1: ((-23.2, -10.4, 3), (-9.0, 0.8, 2), (2.2, 14.2, 3), (15.6, 25.0, 2))}
    for side, row in rows.items():
        for i, (a, b, f) in enumerate(row):
            S.chunk("houses_%s%d" % ("w" if side < 0 else "e", i))
            building(S, "%s%d" % ("w" if side < 0 else "e", i), side, a, b, f, 8.0 + (i % 2) * 1.2)
            if f == 3:
                kiosk(S, SX + side * (SW + 2.75 + 2.0), (a + b) / 2, 3.55 * f + 0.1, 1.3)
    w = ((-19.5, "brass", "turquoise", None), (-15.6, "cloth", "saffron", None), (-9.4, "fruit", "blue", "cream"), (-5.4, "spice", "pink", None), (-1.4, "carpet", "crimson", None), (4.4, "flowers", "green", "cream"), (8.6, "brass", "saffron", None), (15.0, "clay", "turquoise", None), (19.0, "cloth", "pink", "cream"), (22.9, "spice", "blue", None))
    e = ((-20.2, "spice", "pink", None), (-16.2, "brass", "blue", None), (-12.3, "carpet", "saffron", None), (-6.8, "flowers", "saffron", "crimson"), (-2.6, "clay", "green", None), (4.2, "cloth", "turquoise", None), (8.2, "spice", "saffron", None), (12.3, "fruit", "crimson", "cream"), (17.6, "brass", "pink", None), (21.8, "carpet", "blue", None))
    for side, row in ((-1, w), (1, e)):
        for i, (y, kind, dye, dye2) in enumerate(row):
            S.chunk("stalls_%s%d" % ("w" if side < 0 else "e", i // 4))
            stall(S, y, side, 3.35, kind, dye, dye2)
    # lamps on ropes over the street
    S.chunk("street")
    for y in (-17.0, -5.0, 7.5, 19.5):
        rope = lambda t: Vector((SX + 6.5 * (2 * t - 1), y + 0.5 * (2 * t - 1), 5.15 - 1.0 * math.sin(math.pi * t)))
        for i in range(10):
            S.tube("Wood", rope(i / 10), rope((i + 1) / 10), 0.014, 4)
        for t in (0.36, 0.50, 0.64):
            q = rope(t)
            lamp(S, q.x, q.y, q.z, 0.42)
            S.lathe("Flame", [(0, 0), (0.035, 0.05), (0.02, 0.11), (0.0, 0.19)], (q.x, q.y, q.z - 0.34), segs=6)
        S.light((SX, y, 3.75), 13.0)
    S.spot("gate_out", (SX, -31.0, 0.0))
    S.spot("middle", (SX, 0.0, 0.0))
    S.spot("fort_end", (SX, 26.0, 0.0))
    out = K.export(S, os.path.join(GAME, "assets", "sites", "bazaar.glb"), os.path.join(GAME, "data", "sites", "bazaar.json"), {"size": [48.0, 62.0], "dress": "sandstone", "lamp": 4.5}, weld=True, after=paint)
    if "--look" in sys.argv:
        look(out)


def look(obs):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "VERTEX"
    sc.display.shading.show_shadows = True
    sc.render.resolution_x, sc.render.resolution_y = 1100, 620
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    for name, p, q, lens in (("street", (SX + 0.4, -19.0, 1.75), (SX - 0.2, 6, 2.6), 21), ("out", (SX + 3, -44, 3.0), (SX, -20, 4.5), 24), ("above", (-26, -34, 24), (3, 0, 0), 26), ("stall", (SX + 0.6, -21.5, 1.6), (SX - 4.6, -17.6, 1.1), 24)):
        cam.location = p
        cam.rotation_euler = (Vector(q) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        cam.data.clip_end = 300
        sc.render.filepath = "/tmp/bazaar_%s.png" % name
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
