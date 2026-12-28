"""The trees of the Eastern Isles, modelled in Blender for scripts/trees.gd: red pines, bamboo,
bare winter trees, and the willows of Tsukimi.

    python east_trees.py [leaves] [trees] [far] [willows]      (bpy from pip; everything if nothing is named)

leaves   assets/vegetation/pine_tufts.png, bamboo_sprays.png, winter_twigs.png, willow_strands.png,
         bamboo_culm.png and _normal.png: every needle and leaf modelled, rendered from above
trees    assets/vegetation/trees_east.glb: PineA/B/C, BambooA/B/C (a clump of culms each) and
         BareA/B/C, as _near and _lite; surfaces and colours as in trees.py. COLOR of bark:
         blue = how far up the red of a pine's bark has come
far      assets/vegetation/trees_east_far.png and _normal.png, as in trees.py, nine rows
willows  assets/vegetation/willows.glb: WillowA/B, _near and _lite, with a third surface: the
         lights at the ends of the strands (COLOR blue = which light, from 0 to 1)
Pictures: production/qa/reference/act2/01, 04 and production/qa/reference/trees (A). Author: Claude (NAMAROTH).
"""
import math
import os
import random
import sys

import bpy
import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import trees as T
from trees import EDGE_ON, OUT, PH, UP, Mesh, bleed, flat_material, frame, fresh, limb, path, render, stick, trunk, unit

NAMES = ["PineA", "PineB", "PineC", "BambooA", "BambooB", "BambooC", "BareA", "BareB", "BareC"]
BARKS = {"Pine": PH + "textures/bark_brown_02/albedo.jpg", "Bamboo": OUT + "bamboo_culm.png",
         "Bare": PH + "models/jacaranda_tree/textures/jacaranda_tree_branches_diff_1k.jpg",
         "Willow": PH + "textures/bark_brown_02/albedo.jpg"}
LEAVES = {"Pine": OUT + "pine_tufts.png", "Bamboo": OUT + "bamboo_sprays.png", "Bare": OUT + "winter_twigs.png", "Willow": OUT + "willow_strands.png"}


# ---------- Needles, leaves and twigs ----------

def pine_pad(seed):
    """A cushion of a red pine's foliage from above, 1.1 m across: tufts of long needles along twigs that spread
    like fingers, with the sky between them. (A round cushion turns into one big leaf as soon as you step back.)"""
    rnd = random.Random(seed)
    m = Mesh()
    spots = []
    many = rnd.randint(8, 9)
    turn = rnd.uniform(0, math.tau)
    for i in range(many):
        a = turn + math.tau * (i + rnd.uniform(-0.22, 0.22)) / many
        far = 0.455 * (rnd.uniform(0.86, 1.0) if i % 2 == 0 else rnd.uniform(0.56, 0.80))
        bend = rnd.uniform(-0.5, 0.5)
        s, k = 0.07 if i % 3 == 0 else 0.13, rnd.choice((-1, 1))
        while s <= far + 0.001:
            b = a + bend * (s / 0.5) ** 2
            d, e = np.array((math.cos(b), 0, math.sin(b))), np.array((-math.sin(b), 0, math.cos(b)))
            wide = 0.0 if s > far - 0.05 else k * rnd.uniform(0.018, 0.050) * min(1.0, s / 0.2)
            q = d * s + e * wide
            q[1] = 0.10 * (1 - (s / 0.5) ** 2) + rnd.uniform(-0.08, 0.03)
            if all(np.linalg.norm((q - o) * (1, 0.3, 1)) > 0.058 for o in spots):
                spots.append(q)
            s += rnd.uniform(0.062, 0.080)
            k = -k
    seen = [np.array((rnd.uniform(-0.04, 0.04), -0.20, rnd.uniform(-0.04, 0.04)))]
    v, n, c, f = [], [], [], []
    for p in sorted(spots, key=lambda q: math.hypot(q[0], q[2])):
        low = p + np.array((0, -0.05, 0))
        near = min(seen, key=lambda q: float(np.linalg.norm(q - low)) + (0.0 if np.linalg.norm(q[[0, 2]]) < np.linalg.norm(p[[0, 2]]) else 0.5))
        mid = (near + low) / 2 + np.array((rnd.uniform(-0.02, 0.02), -0.015, rnd.uniform(-0.02, 0.02)))
        stick(m, [near, mid, low, p], 0.0060, 0.0030, (0.16, 0.085, 0.045))
        seen.append(low)
        out = unit(p * (1, 0, 1) * 0.9 + UP * 0.55 + np.array((rnd.uniform(-0.15, 0.15), 0, rnd.uniform(-0.15, 0.15))))
        side = unit(np.cross(out, (0.2, 0.3, 0.9)))
        lift = np.cross(side, out)
        tone = rnd.uniform(0.74, 1.24)
        for _ in range(rnd.randint(96, 128)):
            a, lean = rnd.random() * math.tau, rnd.uniform(-0.12, 1.15)
            d = unit((side * math.cos(a) + lift * math.sin(a)) * math.cos(lean) + out * math.sin(lean))
            L = rnd.uniform(0.062, 0.100)
            w = unit(np.cross(d, UP + side * rnd.uniform(-0.5, 0.5))) * 0.00150
            o = len(v)
            b = p + d * 0.004
            v.extend([b - w, b + w, b + d * L + w * 0.35, b + d * L - w * 0.35])
            n.extend([UP] * 4)
            k = tone * rnd.uniform(0.72, 1.22)
            base = np.array((0.066, 0.118, 0.040)) * k
            c.extend([tuple(base * 1.12)] * 2 + [tuple(base * (1.36, 1.30, 1.12))] * 2)
            f.append((o, o + 1, o + 2, o + 3))
    m.add(v, n, c, [(0, 0)] * len(v), f, 0)
    return m


def blade(mesh, at, way, up, L, wide, col, rnd, droop=0.25):
    """One narrow leaf, folded along its rib, hanging at the tip."""
    T_ = unit(way)
    S = unit(np.cross(T_, up))
    N = np.cross(S, T_)
    n = 7
    v, c, f = [], [], []
    for i in range(n):
        t = i / (n - 1)
        w = wide * 0.5 * max(0.05, math.sin(math.pi * min(1.0, t * 0.93 + 0.07) ** 0.62)) * (1 - 0.25 * t)
        o = np.asarray(at) + T_ * (t * L) - UP * (droop * L * t * t)
        for s in (-1, 0, 1):
            v.append(o + S * (w * s) + N * (0.22 * w * abs(s)))
            c.append(np.array(col) * (1.22 if s == 0 else 0.97) * (0.86 + 0.24 * t))
    for i in range(n - 1):
        for s in (0, 1):
            a = i * 3 + s
            f.append((a, a + 1, a + 4, a + 3))
    mesh.add(v, [N] * len(v), c, [(0, 0)] * len(v), f, 0)


def bamboo_spray(seed):
    """The end of a bamboo's branch, 2.1 m across, seen from the side: twigs with fans of narrow leaves that hang."""
    rnd = random.Random(seed)
    m = Mesh()
    wood = (0.17, 0.20, 0.060)

    def fan(p, d, n, tone):
        for i in range(n):
            a = math.radians((i - (n - 1) / 2) * rnd.uniform(24, 34) + rnd.uniform(-9, 9))
            e = np.array((d[0] * math.cos(a) - d[2] * math.sin(a), rnd.uniform(-0.45, 0.45), d[0] * math.sin(a) + d[2] * math.cos(a)))
            e = unit(e + np.array((0, 0, -0.42)))
            k = tone * rnd.uniform(0.78, 1.25)
            old = rnd.random() < 0.09
            col = np.array((0.36, 0.29, 0.075) if old else (0.118, 0.205, 0.042)) * k
            L = rnd.uniform(0.105, 0.165)
            S = unit(np.cross(e, np.array((0.0, 1.0, 0.0)) + np.array([rnd.uniform(-0.7, 0.7) for _ in range(3)])))
            w = 0.0102 * rnd.uniform(0.85, 1.2)
            v, c, f = [], [], []
            for g in range(6):
                t = g / 5
                h = w * max(0.06, math.sin(math.pi * min(1.0, t * 0.92 + 0.08) ** 0.66))
                o = p + e * (t * L) + np.array((0, 0, -0.16 * L * t * t))
                v += [o - S * h, o, o + S * h]
                c += [col * 0.94, col * 1.28, col * 1.03]
            for g in range(5):
                for s in (0, 1):
                    f.append((g * 3 + s, g * 3 + s + 1, g * 3 + s + 4, g * 3 + s + 3))
            m.add(v, [UP] * len(v), c, [(0, 0)] * len(v), f, 0)

    for lean, L in ((rnd.uniform(24, 32), rnd.uniform(1.30, 1.50)), (rnd.uniform(-4, 6), rnd.uniform(1.62, 1.76)), (rnd.uniform(-32, -22), rnd.uniform(1.40, 1.58))):
        lean = math.radians(lean)
        way = np.array((math.cos(lean), 0, math.sin(lean)))
        bend = rnd.uniform(0.02, 0.12)

        def axis(t):
            return np.array((-1.03, 0.0, 0.12)) + way * L * t + np.array((0, 0.05 * math.sin(t * 5 + lean * 9), bend * math.sin(math.pi * t) - 0.26 * t * t))
        stick(m, [axis(t) for t in np.linspace(0, 1, 10)], 0.0070, 0.0026, wood)
        t, s = rnd.uniform(0.16, 0.24), rnd.choice((-1, 1))
        while t < 0.95:
            a = axis(t)
            d = unit(way * rnd.uniform(0.6, 1.0) + np.array((0, rnd.uniform(-0.4, 0.4), s * rnd.uniform(0.3, 0.75))))
            reach = rnd.uniform(0.20, 0.40) * (1.15 - 0.55 * t)
            b = a + d * reach + np.array((0, 0, -0.10 * reach))
            stick(m, [a, (a + b) / 2 + np.array((0, 0, 0.012)), b], 0.0034, 0.0020, wood, 4)
            tone = rnd.uniform(0.74, 1.22)
            fan(a + (b - a) * 0.42, unit(b - a), 2, tone)
            fan(a + (b - a) * 0.70, unit(b - a), 3, tone)
            fan(b, unit(b - a), rnd.randint(4, 6), tone)
            t += rnd.uniform(0.050, 0.078)
            s = -s
        fan(axis(1.0), unit(axis(1.0) - axis(0.9)), 5, 1.0)
    return m


def winter_twig(seed):
    """Bare twigs in a fan, 1.2 m across, growing from the left edge of the picture; rime on them."""
    rnd = random.Random(seed)
    m = Mesh()

    def grow(p, d, L, r, depth):
        n = 5
        pts = [p]
        e = np.array(d, float)
        for i in range(n):
            e = unit(e + np.array((rnd.uniform(-0.16, 0.16), rnd.uniform(-0.12, 0.12), rnd.uniform(-0.16, 0.18))))
            pts.append(pts[-1] + e * L / n)
        k = rnd.uniform(0.85, 1.2)
        frost = 0.16 + 0.13 * depth
        col = (np.array((0.190, 0.140, 0.108)) * (1 - frost) + np.array((0.70, 0.72, 0.76)) * frost) * k
        stick(m, pts, r, max(0.0019, r * 0.55), tuple(col), 4)
        if depth >= 4:
            return
        for i in range(1, n + 1):
            for s in (-1, 1):
                if rnd.random() < (0.78 if depth < 3 else 0.42):
                    a = math.radians(rnd.uniform(24, 52)) * s
                    q = np.array((e[0] * math.cos(a) - e[2] * math.sin(a), e[1] + rnd.uniform(-0.3, 0.3), e[0] * math.sin(a) + e[2] * math.cos(a)))
                    grow(pts[i], unit(q), L * rnd.uniform(0.36, 0.60) * (1.15 - 0.1 * i), max(0.0019, r * 0.62), depth + 1)
    for s in (-0.20, 0.22, 0.0):
        grow(np.array((-0.58, 0, s * 0.35)), unit(np.array((1.0, 0.0, s * 1.9))), rnd.uniform(0.62, 0.86), 0.0056, 1)
    return m


def willow_strand(seed):
    """A curtain of hanging willow twigs, 0.7 m wide and 2.8 m long, their leaves turned to straw."""
    rnd = random.Random(seed)
    m = Mesh()
    for i in range(12):
        x0 = (i + 0.5) / 12 * 0.62 - 0.31 + rnd.uniform(-0.02, 0.02)
        L = rnd.uniform(1.75, 2.72) * (1.0 if i % 2 else 0.93)
        p1, p2, a1 = rnd.uniform(0, 6), rnd.uniform(0, 6), rnd.uniform(0.012, 0.034)
        y0 = rnd.uniform(-0.08, 0.08)

        def at(s):
            return np.array((x0 + a1 * math.sin(s * 2.6 + p1) * min(1, s), y0 + a1 * math.sin(s * 3.1 + p2), 1.39 - s))
        stick(m, [at(L * k / 14) for k in range(15)], 0.0030, 0.0013, (0.25, 0.155, 0.062), 4)
        s, side = 0.05, 1
        tone = rnd.uniform(0.80, 1.18)
        while s < L:
            p = at(s)
            old = rnd.random()
            col = (np.array((0.47, 0.300, 0.105)) * (1 - old * 0.5) + np.array((0.31, 0.27, 0.080)) * old * 0.5) * tone * rnd.uniform(0.80, 1.22)
            e = unit(np.array((side * rnd.uniform(0.25, 0.8), rnd.uniform(-0.5, 0.5), -1.0)))
            S = unit(np.cross(e, np.array((0.0, 1.0, 0.0)) + np.array([rnd.uniform(-0.8, 0.8) for _ in range(3)])))
            l, w = rnd.uniform(0.050, 0.082), 0.0052
            v, c, f = [], [], []
            for g in range(5):
                t = g / 4
                h = w * max(0.08, math.sin(math.pi * min(1.0, t * 0.9 + 0.1) ** 0.7))
                o = p + e * (t * l)
                v += [o - S * h, o + S * h]
                c += [col * 0.92, col * 1.12]
            for g in range(4):
                f.append((g * 2, g * 2 + 1, g * 2 + 3, g * 2 + 2))
            m.add(v, [UP] * len(v), c, [(0, 0)] * len(v), f, 0)
            s += rnd.uniform(0.016, 0.027)
            side = -side
    return m


def side_view(cam, x, z, wide):
    """Looks along the y axis: the picture's up is z."""
    cam.data.ortho_scale = wide
    cam.location = (x, -5, z)
    cam.rotation_euler = (math.pi / 2, 0, 0)


class Flat(Mesh):
    """A Mesh whose points are Blender's already (z up): the pictures seen from the side."""
    def object(self, name, mats, facing=False):
        self.v = [(p[0], p[2], -p[1]) for p in self.v]
        self.n = [(p[0], p[2], -p[1]) for p in self.n]
        return super().object(name, mats, facing)


def as_flat(m):
    f = Flat()
    f.v, f.n, f.c, f.uv, f.f, f.m = m.v, m.n, m.c, m.uv, m.f, m.m
    return f


def culm():
    """The skin of a bamboo culm, once round and one joint long: green, streaked, a pale ring of bloom under the joint."""
    h, w = 512, 256
    rnd = np.random.default_rng(3)
    y = np.linspace(0, 1, h)[:, None]
    streak = cv2.GaussianBlur(rnd.normal(0, 1, (h, w)).astype(np.float32), (1, 0) if False else (3, 301), 0)
    streak = streak / np.abs(streak).max()
    fine = cv2.GaussianBlur(rnd.normal(0, 1, (h, w)).astype(np.float32), (1, 41), 0)
    fine = fine / np.abs(fine).max()
    base = np.array((0.36, 0.45, 0.17))[None, None] * (1 + 0.16 * streak[..., None] + 0.10 * fine[..., None])
    warm = np.clip(streak * 1.6, 0, 1)[..., None] * 0.35
    base = base * (1 - warm) + np.array((0.56, 0.53, 0.24)) * warm
    bloom = np.exp(-((y - 0.075) / 0.035) ** 2)[..., None]
    base = base * (1 - 0.62 * bloom) + np.array((0.72, 0.76, 0.66)) * 0.62 * bloom
    ring = np.exp(-((y - 0.018) / 0.011) ** 2)[..., None]
    base = base * (1 - 0.72 * ring) + np.array((0.20, 0.17, 0.10)) * 0.72 * ring
    old = np.exp(-((y - 0.985) / 0.02) ** 2)[..., None]
    base = base * (1 - 0.35 * old) + np.array((0.30, 0.30, 0.14)) * 0.35 * old
    cv2.imwrite(OUT + "bamboo_culm.png", (base[..., ::-1].clip(0, 1) * 255).astype(np.uint8))
    lump = (0.9 * np.exp(-((y - 0.018) / 0.012) ** 2) + 0.55 * np.exp(-((y - 0.050) / 0.010) ** 2)) * np.ones((1, w)) + 0.02 * streak
    gy = np.gradient(lump, axis=0) * 12
    gx = np.gradient(lump, axis=1) * 12
    n = np.dstack([-gx, gy, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    cv2.imwrite(OUT + "bamboo_culm_normal.png", ((n * 0.5 + 0.5)[..., ::-1] * 255).astype(np.uint8))


def leaves(which=("pine", "bamboo", "twig", "willow", "culm")):
    if "culm" in which:
        culm()
    for key, make, wide, seed, png in (("pine", pine_pad, 1.10, 310, "pine_tufts.png"), ("bamboo", bamboo_spray, 2.10, 320, "bamboo_sprays.png"), ("twig", winter_twig, 1.20, 330, "winter_twigs.png")):
        if key not in which:
            continue
        sheet = np.zeros((1024, 1024, 4), np.uint8)
        for k in range(4):
            sc, cam = fresh()
            m = make(seed + k)
            if key == "pine":
                m.object("P", [flat_material("L")])
                cam.data.ortho_scale = wide
                cam.location = (0, 0, 5)
            else:
                as_flat(m).object("P", [flat_material("L")])
                side_view(cam, 0, 0, wide)
            sheet[(k // 2) * 512:(k // 2) * 512 + 512, (k % 2) * 512:(k % 2) * 512 + 512] = render(sc, "/tmp/eleaf.png", 512, 512, 48)
        cv2.imwrite(OUT + png, bleed(sheet))
    if "willow" in which:
        sheet = np.zeros((1024, 1024, 4), np.uint8)
        for k in range(4):
            sc, cam = fresh()
            as_flat(willow_strand(340 + k)).object("P", [flat_material("L")])
            side_view(cam, 0, 0, 2.8)
            sheet[:, k * 256:k * 256 + 256] = render(sc, "/tmp/eleaf.png", 256, 1024, 48)
        cv2.imwrite(OUT + "willow_strands.png", bleed(sheet))


# ---------- Light through flat cushions ----------

def sky(p, pads, k=1.1, rays=36):
    """How much of the sky reaches p through cushions of leaves: (centre, half width, half height)."""
    got = tot = 0.0
    for i in range(rays):
        y = (i + 0.5) / rays
        a = i * 2.399963
        d = np.array((math.sqrt(1 - y * y) * math.cos(a), y, math.sqrt(1 - y * y) * math.sin(a)))
        thick = 0.0
        for c, r, h in pads:
            o = (p - c) / (r, h, r)
            e = d / np.array((r, h, r))
            A, B, C = float(e @ e), float(o @ e), float(o @ o) - 1.0
            q = B * B - A * C
            if q > 0:
                s = math.sqrt(q)
                thick += max(0.0, (-B + s) / A) - max(0.0, (-B - s) / A)
        w = 0.35 + 0.65 * y
        got += w * math.exp(-k * thick)
        tot += w
    return got / tot


def sheet(mesh, at, n, along, wide, long, uv, light, number, normals, sway, bow=0.0, mat=1):
    """One picture of leaves: along = the way its picture's right-hand side points. uv = (u0, v0, u1, v1), v down."""
    n = unit(n)
    a = unit(np.asarray(along) - n * (np.asarray(along) @ n))
    b = np.cross(n, a)
    u0, v0, u1, v1 = uv
    cols = (0.0, 0.5, 1.0) if bow else (0.0, 1.0)
    v, nn, cc, tx = [], [], [], []
    for t in (0.0, 1.0):
        for s in cols:
            q = at + a * (s - 0.5) * long + b * (t - 0.5) * wide
            if bow:
                q = q + n * bow * (0.55 if s == 0.5 else -0.45)
            v.append(q)
            nn.append(normals(q))
            cc.append((light, sway(s, t) if callable(sway) else sway, number))
            tx.append((u0 + (u1 - u0) * s, 1 - (v0 + (v1 - v0) * t)))
    w = len(cols)
    mesh.add(v, nn, cc, tx, [(i, i + 1, i + 1 + w, i + w) for i in range(w - 1)], mat)


def cell4(k, rnd, turn=False):
    """One of the four pictures on a sheet, mirrored or not."""
    u0, v0 = 0.5 * (k % 2), 0.5 * (k // 2)
    e = 0.004
    q = [u0 + e, v0 + e, u0 + 0.5 - e, v0 + 0.5 - e]
    if rnd.random() < 0.5:
        q[1], q[3] = q[3], q[1]
    if turn and rnd.random() < 0.5:
        q[0], q[2] = q[2], q[0]
    return tuple(q)


# ---------- Red pines ----------

PINES = {    # height, radius, how it bends, where the crown starts (share of the height), limbs
    "PineA": dict(seed=61, h=14.5, r=0.235, bend=1.15, crown=0.50, limbs=9, spread=3.5),
    "PineB": dict(seed=77, h=16.5, r=0.215, bend=0.55, crown=0.58, limbs=8, spread=2.7),
    "PineC": dict(seed=94, h=9.5, r=0.250, bend=1.9, crown=0.36, limbs=9, spread=3.9),
}


def red_pine(name, lite):
    k = PINES[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    H = k["h"]
    p1, p2, way = rnd.uniform(0, 6), rnd.uniform(0, 6), rnd.uniform(0, math.tau)

    def bole(y):
        t = max(0.0, y) / H
        s = k["bend"] * (math.sin(t * 3.0 + 0.2) * 0.62 + 0.34 * math.sin(t * 7.2 + p1)) - k["bend"] * 0.62 * math.sin(0.2) - k["bend"] * 0.34 * math.sin(p1)
        q = 0.38 * k["bend"] * (math.sin(t * 5.6 + p2) - math.sin(p2))
        return np.array((math.cos(way) * s - math.sin(way) * q, y, math.sin(way) * s + math.cos(way) * q))

    # Cushions of needles at the ends of the limbs, and the flat top.
    pads, limbs = [], []
    n = k["limbs"]
    for i in range(n):
        t = i / (n - 1)
        y = H * (k["crown"] + (0.90 - k["crown"]) * t ** 0.9) + rnd.uniform(-0.25, 0.25)
        a = i * 2.399963 + rnd.uniform(-0.45, 0.45) + p1
        reach = k["spread"] * (1.0 - 0.52 * t) * rnd.uniform(0.78, 1.12)
        base = bole(y)
        d = np.array((math.cos(a), 0, math.sin(a)))
        end = base + d * reach + UP * (rnd.uniform(0.15, 0.55) + 0.5 * t - 0.35 * (1 - t))
        r = (1.42 - 0.30 * t) * rnd.uniform(0.88, 1.14)
        pads.append((end, r, 0.40))
        limbs.append((base - UP * 0.35, end - UP * 0.28, y, t))
        if reach > 2.0:      # one nearer in, to one side
            s = np.array((-d[2], 0, d[0])) * rnd.choice((-1, 1))
            q = base + d * reach * 0.52 + s * rnd.uniform(0.7, 1.15) + UP * rnd.uniform(0.15, 0.55)
            pads.append((q, r * 0.74, 0.34))
            limbs.append((base + (end - base) * 0.38 - UP * 0.10, q - UP * 0.24, y, -1.0))
    top = bole(H * 0.955)
    for i in range(4):
        a = i * math.tau / 4 + rnd.uniform(-0.4, 0.4)
        e = 0.0 if i == 0 else rnd.uniform(0.75, 1.15)
        pads.append((top + np.array((math.cos(a) * e, rnd.uniform(-0.25, 0.25) + (0.38 if i == 0 else -0.1), math.sin(a) * e)), rnd.uniform(1.0, 1.25), 0.42))
        limbs.append((bole(H * (0.86 + 0.02 * i)), pads[-1][0] - UP * 0.25, H, -1.0))
    ys = np.array([-0.45, 0.0, 0.3, 1.2, 0.25 * H, 0.45 * H, 0.65 * H, 0.82 * H, 0.94 * H] if lite else
                  [-0.45, 0.0, 0.14, 0.4, 0.9, 1.6] + [H * q for q in (0.18, 0.27, 0.36, 0.45, 0.54, 0.63, 0.72, 0.81, 0.89, 0.95)])
    pts = np.array([bole(y) for y in ys])
    rad = [k["r"] * (1 - 0.80 * (max(0.0, y) / H) ** 1.25) for y in ys]
    lit = [min(1.0, 0.42 + 0.62 * sky(p + np.array((0.4, 0, 0)), pads)) for p in pts]
    start = len(m.v)
    trunk(m, pts, rad, 7 if lite else 12, lit, rnd, 0.55, 4)

    def redden(a, b):
        for j in range(a, b):
            y = m.v[j][1] / H
            red = min(1.0, max(0.0, (y - 0.16) / 0.34))
            m.c[j] = (m.c[j][0], m.c[j][1] * (1 - red), red)
    redden(start, len(m.v))
    start = len(m.v)
    for base, end, y, t in limbs:
        r0 = (0.085 - 0.035 * max(t, 0.35)) * (k["r"] / 0.23) * (0.62 if t < 0 else 1.0)
        L = float(np.linalg.norm(end - base))
        out = unit((end - base) * (1, 0, 1)) + UP * rnd.uniform(0.05, 0.6)
        steps = 3 if lite else 6
        q = path(base, end, out, steps, 0.075, rnd)
        limb(m, q, r0 * (1 - 0.72 * np.linspace(0, 1, steps + 1)), 4 if lite else 6, [min(1.0, 0.35 + 0.65 * sky(p, pads)) for p in q], 0.0)
        if not lite and L > 1.4:
            for _ in range(3):
                s = rnd.randint(steps // 2, steps)
                b = end + np.array((rnd.uniform(-0.8, 0.8), rnd.uniform(0.0, 0.3), rnd.uniform(-0.8, 0.8)))
                limb(m, path(q[s], b, unit(b - q[s]) + UP * 0.3, 3, 0.08, rnd), [r0 * 0.34, r0 * 0.25, r0 * 0.17, r0 * 0.08], 4, 0.55, 0.0)
    redden(start, len(m.v))
    mid = sum((c for c, _, _ in pads), np.zeros(3)) / len(pads)

    def normals(q):
        c, r, h = min(pads, key=lambda e: float(np.linalg.norm((q - e[0]) / (e[1], e[2] * 2.2, e[1]))))
        return unit(unit((q - c) / (r, h * 1.6, r)) * 0.6 + UP * 0.75 + unit((q - mid) * (1, 0.3, 1)) * 0.25)
    spots = []
    for c, r, h in pads:
        cnt = max(4, round((4.2 if lite else 10.0) * r * r + 1))
        off = rnd.uniform(0, 6)
        for i in range(cnt):
            q = math.sqrt((i + 0.35) / cnt)
            a = i * 2.399963 + off
            d = np.array((math.cos(a) * q, 0, math.sin(a) * q))
            p = c + d * r * (0.62 if lite else 0.80) + UP * (h * (1 - q * q) * 0.75 + rnd.uniform(-0.10, 0.10))
            spots.append((p, unit(UP * (1.15 if lite else 0.95) + d * 0.85 + np.array((rnd.uniform(-0.3, 0.3), 0, rnd.uniform(-0.3, 0.3))))))
        if not lite:             # the underside, seen from below: a sheet or two standing on edge
            for i in range(3):
                a = off + i * 2.1
                spots.append((c + np.array((math.cos(a), 0, math.sin(a))) * r * 0.35 - UP * h * 0.15, unit(np.array((math.cos(a + 1.5), 0.45, math.sin(a + 1.5))))))
    light = np.array([sky(p + n * 0.22, pads) for p, n in spots])
    light = np.clip(light / np.percentile(light, 90), 0, 1) ** 1.15
    for (p, n), l in zip(spots, light):
        size = rnd.uniform(1.70, 2.10) if lite else rnd.uniform(1.22, 1.58)
        along = (rnd.uniform(-1, 1), 0, rnd.uniform(-1, 1))
        sheet(m, p, n, along, size, size, cell4(rnd.randrange(4), rnd, True), float(l), rnd.random(), normals, 0.75, 0.0 if lite else 0.20)
    return m


# ---------- Bamboo ----------

CLUMPS = {   # how many culms, how far apart, how tall, how they lean
    "BambooA": dict(seed=131, n=8, wide=1.9, h=(10.0, 13.0), lean=2.6),
    "BambooB": dict(seed=147, n=7, wide=1.8, h=(11.5, 14.5), lean=2.2),
    "BambooC": dict(seed=163, n=9, wide=1.8, h=(6.5, 9.5), lean=2.4),
}


def bamboo(name, lite):
    k = CLUMPS[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    culms = []
    for i in range(k["n"]):
        a = i * 2.399963 + rnd.uniform(-0.4, 0.4)
        q = k["wide"] * math.sqrt((i + 0.4) / k["n"])
        foot = np.array((math.cos(a) * q, 0, math.sin(a) * q))
        b = a + rnd.uniform(-1.0, 1.0)
        culms.append((foot, np.array((math.cos(b), 0, math.sin(b))), rnd.uniform(*k["h"]), k["lean"] * rnd.uniform(0.6, 1.5), rnd.uniform(0.040, 0.054)))

    def at(c, t):
        foot, d, h, lean, _ = c
        return foot + d * lean * (0.18 * t + 0.82 * t ** 3.2) + UP * h * (t - 0.055 * t ** 5)
    # The leaves stand round the upper two thirds; how much light gets in goes by how deep and how high.
    top = max(c[2] for c in culms)
    clouds = [(at(c, q), 1.05, 1.5) for c in culms for q in (0.55, 0.78, 0.95)]
    for c in culms:
        ts = np.linspace(0, 1, 6 if lite else 13)
        pts = np.array([at(c, t) for t in ts])
        pts[0] -= UP * 0.3
        rad = c[4] * (1 - 0.80 * ts ** 1.6)
        lit = [min(1.0, 0.34 + 0.66 * max(sky(p, clouds, 0.55), 0.25 + 0.4 * (1 - t))) for p, t in zip(pts, ts)]
        start = len(m.v)
        limb(m, pts, rad, 3 if lite else 6, lit, 0.0, around=1)
        for j in range(start, len(m.v)):          # one joint every 0.36 m, closer together at the foot
            u, v = m.uv[j]
            m.uv[j] = (u, v * 1.7 / 0.38)
            m.c[j] = (m.c[j][0], 0.0, 0.0)
    mid = sum((at(c, 0.8) for c in culms), np.zeros(3)) / len(culms)

    def normals(q):
        return unit(unit((q - mid) * (1, 0.35, 1)) * 0.8 + UP * 0.55)
    spots = []
    for c in culms:
        cnt = 10 if lite else 25
        off = rnd.uniform(0, 6)
        for i in range(cnt):
            t = 0.34 + 0.65 * ((i + rnd.uniform(0.1, 0.9)) / cnt) ** 0.80
            a = off + i * 2.399963
            d = np.array((math.cos(a), 0, math.sin(a)))
            size = (2.35 if lite else 1.72) * rnd.uniform(0.84, 1.14) * (1.0 - 0.30 * max(0.0, t - 0.75) / 0.25)
            p = at(c, t)
            drop = rnd.uniform(-0.62, 0.05) + 0.3 * (1 - t)
            along = unit(d + UP * drop)
            side = unit(np.cross(along, UP))
            face = unit(np.cross(side, along) + side * rnd.uniform(-0.9, 0.9))
            spots.append((p + along * size * 0.44, face, along, size, t))
    light = np.array([sky(p + unit((p - mid) * (1, 0.2, 1)) * 0.2, clouds, 0.62) * (0.55 + 0.45 * p[1] / top) for p, *_ in spots])
    light = np.clip(light / np.percentile(light, 90), 0, 1)
    for (p, face, along, size, t), l in zip(spots, light):
        u = cell4(rnd.randrange(4), rnd)
        if u[1] > u[3]:
            u = (u[0], u[3], u[2], u[1])
        sheet(m, p, face, along, size, size, u, float(l), rnd.random(), normals, lambda s, _t: 0.45 + 0.55 * s, 0.0 if lite else 0.10)
    return m


# ---------- Bare trees ----------

BARES = {
    "BareA": dict(seed=201, h=10.5, r=0.17, fork=3.2, n=6, wide=2.5),
    "BareB": dict(seed=218, h=8.6, r=0.15, fork=2.0, n=7, wide=2.8),
    "BareC": dict(seed=239, h=12.0, r=0.19, fork=4.4, n=6, wide=2.2),
}


def bare(name, lite):
    k = BARES[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    H = k["h"]
    p1, p2 = rnd.uniform(0, 6), rnd.uniform(0, 6)

    def bole(y):
        t = max(0.0, y) / H
        return np.array((0.45 * t * math.sin(y * 0.7 + p1), y, 0.45 * t * math.sin(y * 0.6 + p2)))
    ys = [-0.4, 0.0, 0.3, 1.2, k["fork"], 0.62 * H, 0.86 * H] if lite else [-0.4, 0.0, 0.14, 0.4, 1.0, 0.6 * k["fork"], k["fork"], 0.45 * H, 0.58 * H, 0.72 * H, 0.86 * H, 0.95 * H]
    ys = sorted(ys)
    trunk(m, np.array([bole(y) for y in ys]), [k["r"] * max(0.10, 1 - 0.92 * max(0.0, y) / H) for y in ys], 6 if lite else 9, 0.9, rnd, 0.5, 4)
    ends = []

    def bough(a, b, r, depth):
        n = 3 if lite else 5
        q = path(a, b, unit(b - a) + UP * rnd.uniform(-0.1, 0.5), n, 0.07, rnd)
        limb(m, q, r * (1 - 0.70 * np.linspace(0, 1, n + 1)), 4 if lite else 5, 0.92, 0.0)
        L = float(np.linalg.norm(b - a))
        ends.append((q[-1], unit(q[-1] - q[-2]), L))
        ends.append((q[n // 2 + 1], unit(q[n // 2 + 1] - q[n // 2] + np.array((rnd.uniform(-0.6, 0.6), 0.1, rnd.uniform(-0.6, 0.6)))), L * 0.8))
        if depth < 2:
            for i in range(2 if lite else 3):
                s = rnd.randint(n // 2, n - 1)
                d = unit(unit(b - a) * 0.8 + np.array((rnd.uniform(-1, 1), rnd.uniform(-0.05, 0.9), rnd.uniform(-1, 1))))
                bough(q[s], q[s] + d * L * rnd.uniform(0.42, 0.66), r * 0.52, depth + 1)
    for i in range(k["n"]):
        t = i / (k["n"] - 1)
        y = k["fork"] + (0.86 * H - k["fork"]) * t * 0.9
        a = i * 2.399963 + p1
        d = np.array((math.cos(a), 0, math.sin(a)))
        reach = k["wide"] * (1 - 0.55 * t) * rnd.uniform(0.85, 1.15)
        bough(bole(y), bole(y) + d * reach + UP * reach * rnd.uniform(0.75, 1.25), k["r"] * (0.46 - 0.20 * t), 1)
    ends.append((bole(0.95 * H), UP, 1.4))
    mid = bole(H * 0.65)

    def normals(q):
        return unit(unit(q - mid) * 0.7 + UP * 0.5)
    for p, d, L in ends:
        for j in range(2 if not lite else 1):
            size = rnd.uniform(1.45, 1.85) * (1.28 if lite else 1.0)
            along = unit(d + UP * 0.18 + np.array([rnd.uniform(-0.25, 0.25) for _ in range(3)]))
            face = unit(np.cross(along, unit(np.array([rnd.uniform(-1, 1), rnd.uniform(-0.3, 0.3), rnd.uniform(-1, 1)]))))
            u = cell4(rnd.randrange(4), rnd)
            sheet(m, p + along * size * 0.42, face, along, size, size, u, 1.0, rnd.random(), normals, lambda s, _t: 0.25 + 0.4 * s)
    return m


# ---------- The willows of Tsukimi ----------

WILLOWS = {
    "WillowA": dict(seed=401, r=0.46, fork=2.2, h=7.6, limbs=9, wide=3.7, lean=1.0),
    "WillowB": dict(seed=433, r=0.30, fork=1.7, h=5.6, limbs=8, wide=2.6, lean=-0.8),
}


def willow(name, lite):
    k = WILLOWS[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    H = k["h"]
    p1, p2 = rnd.uniform(0, 6), rnd.uniform(0, 6)

    def bole(y):
        t = max(0.0, y) / H
        return np.array((k["lean"] * (t ** 0.8) + 0.24 * math.sin(y * 1.25 + p1) * min(1, y), y, 0.26 * math.sin(y * 1.05 + p2) * min(1, y)))
    f = k["fork"]
    ys = [-0.5, 0.0, 0.3, 0.9, f, f * 1.5, H * 0.86] if lite else [-0.5, 0.0, 0.14, 0.34, 0.65, 1.1, 0.75 * f, f, f * 1.25, f * 1.6, H * 0.72, H * 0.88]
    ys = sorted(ys)
    trunk(m, np.array([bole(y) for y in ys]), [k["r"] * (1 - 0.30 * min(1, max(0, y) / f)) * (1.0 if y <= f else max(0.16, 0.72 * (1 - (y - f) / (H - f)) ** 0.8)) for y in ys], 8 if lite else 14, 0.80, rnd, 0.95, 5)
    lines = []          # the boughs the strands hang from

    def bough(a, d, reach, rise, r, depth):
        """Up and out, then over in an arch."""
        n = 4 if lite else 8
        q = []
        wob = np.array((-d[2], 0, d[0])) * rnd.uniform(-0.25, 0.25)
        for i in range(n + 1):
            t = i / n
            q.append(a + d * reach * (t ** 0.86) + UP * (rise * math.sin(min(1.0, t * 1.18) * math.pi * 0.5) - reach * 0.42 * max(0.0, t - 0.52) ** 1.5 * 2.6) + wob * reach * math.sin(t * math.pi * 1.4))
        q = np.array(q)
        limb(m, q, r * (1 - 0.80 * np.linspace(0, 1, n + 1) ** 0.85) + 0.010, 5 if lite else 7, 0.78, 0.1)
        lines.append((q, reach))
        if depth < (2 if not lite else 1):
            for i in range(3):
                s = rnd.randint(max(1, n // 3), n - 2)
                e = unit(d + np.array((-d[2], 0, d[0])) * rnd.choice((-1, 1)) * rnd.uniform(0.6, 1.3))
                bough(q[s], e, reach * rnd.uniform(0.42, 0.62), rise * rnd.uniform(0.18, 0.42), r * 0.42, depth + 1)
    n = k["limbs"]
    for i in range(n):
        t = i / (n - 1)
        a = i * 2.399963 + p1
        y = f * 0.92 + (H * 0.80 - f) * t * 0.85
        bough(bole(y), np.array((math.cos(a), 0, math.sin(a))), k["wide"] * (1 - 0.42 * t) * rnd.uniform(0.86, 1.12), (H - y) * rnd.uniform(0.62, 0.95), k["r"] * (0.36 - 0.14 * t), 1)
    mid = np.array((bole(H * 0.6)[0], H * 0.55, bole(H * 0.6)[2]))
    wide = max(float(np.hypot(*(q[-1] - mid)[[0, 2]])) for q, _ in lines)

    def normals(q):
        return unit(unit((q - mid) * (1, 0.4, 1)) * 0.85 + UP * 0.42)
    # Curtains of strands: hung along every bough like washing on a line, longest at its end, and
    # others across it, so that the crown is full from every side. None goes through the ground.
    tips = []

    def curtain(p0, p1, L, l, steps):
        u0 = rnd.randrange(4) * 0.25 + 0.002
        cut = rnd.uniform(0.0, 0.12)
        u = (u0, u0 + 0.246) if rnd.random() < 0.5 else (u0 + 0.246, u0)
        side = p1 - p0
        face = unit(np.cross(UP, side))
        num, swing = rnd.random(), rnd.uniform(-0.16, 0.16)
        v, nn, cc, tx = [], [], [], []
        for g in range(steps + 1):
            t = g / steps
            for h in (0.0, 1.0):
                o = p0 + side * (0.5 + (h - 0.5) * (1 - 0.22 * t)) - UP * L * t + face * swing * math.sin(t * 2.6)
                v.append(o)
                nn.append(normals(o))
                cc.append((min(1.0, l * (0.80 + 0.26 * t)), t, num))
                tx.append((u[0] + (u[1] - u[0]) * h, 1 - (cut + (min(1.0, cut + L / 2.8) - cut) * t)))
        m.add(v, nn, cc, tx, [(g * 2, g * 2 + 1, g * 2 + 3, g * 2 + 2) for g in range(steps)], 1)
        tips.append(p0 + side * rnd.uniform(0.25, 0.75) - UP * L * rnd.uniform(0.72, 0.95))
    full = 3.2 if name == "WillowA" else 2.5
    for q, reach in lines:
        along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])

        def on(d):
            j = min(int(np.searchsorted(along, d, side="right")) - 1, len(q) - 2)
            f_ = (d - along[j]) / max(along[j + 1] - along[j], 1e-6)
            return q[j] + (q[j + 1] - q[j]) * min(1.0, f_)
        wide_one = 1.05 if lite else 0.66
        x = along[-1] * rnd.uniform(0.10, 0.22)
        while x < along[-1] - 0.15:
            e = min(along[-1], x + wide_one * rnd.uniform(0.85, 1.15))
            p0, p1 = on(x), on(e)
            t = e / along[-1]
            for across in ((0, 1) if lite else (0, 1, 1)):
                a0, a1 = p0, p1
                if across:
                    c = p0 + (p1 - p0) * rnd.random()
                    d = unit((p1 - p0) * (1, 0, 1))
                    a = rnd.uniform(0.7, 2.4)
                    d = np.array((d[0] * math.cos(a) - d[2] * math.sin(a), rnd.uniform(-0.1, 0.1), d[0] * math.sin(a) + d[2] * math.cos(a))) * wide_one * 0.5
                    a0, a1 = c - d, c + d
                L = min(min(a0[1], a1[1]) - rnd.uniform(0.25, 1.2), full * (0.42 + 0.58 * t) * rnd.uniform(0.62, 1.05))
                if L < 0.45:
                    continue
                deep = float(np.hypot(*((a0 + a1) / 2 - mid)[[0, 2]])) / wide
                curtain(a0 + UP * 0.03, a1 + UP * 0.03, L, 0.50 + 0.50 * min(1.0, deep * 1.2), 1 if lite else 3)
            x = e
    # A light at the end of many a strand: three small squares through each other, all lit from inside.
    rnd.shuffle(tips)
    tips = tips[:26 if lite else 44]
    for i, p in enumerate(tips):
        s = 0.055
        for a in (0.0, math.pi / 2):
            d = np.array((math.cos(a), 0, math.sin(a))) * s
            v = [p - d - UP * s * 1.3, p + d - UP * s * 1.3, p + d + UP * s * 1.3, p - d + UP * s * 1.3]
            m.add(v, [np.cross(UP, unit(d))] * 4, [(1.0, 1.0, (i + 0.5) / len(tips))] * 4, [(0, 0), (1, 0), (1, 1), (0, 1)], [(0, 1, 2, 3)], 2)
    return m


# ---------- Everything together ----------

def build(name, lite):
    return {"Pine": red_pine, "Bamboo": bamboo, "Bare": bare, "Willow": willow}[name.rstrip("ABC")](name, lite)


def painted(kind, what):
    """The two materials for pictures made here; a pine's bark goes red as it goes up."""
    mats = [T.picture_material("B", BARKS[kind], True, what), T.picture_material("L", LEAVES[kind], False, what)]
    if kind == "Pine" and what == "colour":
        t = mats[0].node_tree
        e = next(n for n in t.nodes if n.type == "EMISSION")
        src = e.inputs[0].links[0].from_socket
        a = t.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        sp = t.nodes.new("ShaderNodeSeparateColor")
        mul = t.nodes.new("ShaderNodeMix")
        mul.data_type = "RGBA"
        mul.blend_type = "MULTIPLY"
        mul.inputs[7].default_value = (*PINE_RED, 1.0)
        t.links.new(a.outputs[0], sp.inputs[0])
        t.links.new(sp.outputs[2], mul.inputs[0])
        t.links.new(src, mul.inputs[6])
        t.links.new(mul.outputs[2], e.inputs[0])
    return mats


PINE_RED = (2.1, 1.05, 0.62)     # what the grey-brown bark is multiplied by where it has turned (Trees.PINE_RED)


def far(file="trees_east_far"):
    px = 256
    look, face = np.zeros((px * len(NAMES), px * 8, 4), np.uint8), np.zeros((px * len(NAMES), px * 8, 4), np.uint8)
    for j, name in enumerate(NAMES):
        kind = name[:-1]
        for page, what in ((look, "colour"), (face, "normal")):
            sc, cam = fresh()
            if what == "normal":
                sc.view_settings.view_transform = "Raw"
            m = build(name, False)
            m.object(name, painted(kind, what), True)
            side, low = frame(m)
            sc.cycles.max_bounces = 0
            sc.cycles.transparent_max_bounces = 24
            cam.data.ortho_scale = side
            for k in range(8):
                a = math.tau * k / 8
                cam.location = (math.sin(a) * 60, -math.cos(a) * 60, low + side / 2)
                cam.rotation_euler = (math.pi / 2, 0, a)
                page[j * px:(j + 1) * px, k * px:(k + 1) * px] = render(sc, "/tmp/efar.png", px, px, 24)
    cv2.imwrite(OUT + file + ".png", bleed(look, 24))
    cv2.imwrite(OUT + file + "_normal.png", bleed(face, 24)[..., :3])


def export(names, glb, surfaces, squares):
    fresh()
    mats = [bpy.data.materials.new(n) for n in surfaces]
    obs = []
    for j, name in enumerate(names):
        for lite in (False, True):
            m = build(name, lite)
            obs.append(m.object(name + ("_lite" if lite else "_near"), mats))
            print(name, "lite" if lite else "near", m.tris(), "tris; %.1f m tall, %.1f m wide" % (max(p[1] for p in m.v), 2 * max(math.hypot(p[0], p[2]) for p in m.v)))
            if not lite:
                side, low = frame(m)
        if squares:
            q = Mesh()
            v0, v1 = 1 - (j + 1) / len(names), 1 - j / len(names)
            q.add([(-side / 2, low, 0), (side / 2, low, 0), (side / 2, low + side, 0), (-side / 2, low + side, 0)], [(0, 0, 1)] * 4, [(1, 1, 1)] * 4, [(0, v0), (0.125, v0), (0.125, v1), (0, v1)], [(0, 1, 2, 3)], 1)
            obs.append(q.object(name + "_far", mats))
    for o in bpy.context.scene.objects:
        o.select_set(o in obs)
    bpy.ops.export_scene.gltf(filepath=OUT + glb, export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE",
                              export_active_vertex_color_when_no_material=True, export_animations=False, export_tangents=False)
    print("wrote %s: %.2f MB" % (glb, os.path.getsize(OUT + glb) / 1e6))


def preview(names, file="/tmp/east_trees.png", gap=9.0, lens=45, snow=False, eye=6.0):
    """Some of them in the sun, near and lite, for looking at while working."""
    sc, cam = fresh()
    sc.render.film_transparent = False
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.70, 0.95, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    sun = bpy.data.lights.new("S", "SUN")
    sun.energy, sun.angle = 4.0, 0.02
    so = bpy.data.objects.new("S", sun)
    so.rotation_euler = (math.radians(48), 0, math.radians(35))
    sc.collection.objects.link(so)
    bpy.ops.mesh.primitive_plane_add(size=400)
    g = bpy.data.materials.new("G")
    g.use_nodes = True
    g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.7, 0.72, 0.76, 1) if snow else (0.09, 0.15, 0.04, 1)
    bpy.context.object.data.materials.append(g)
    x = 0.0
    for name in names:
        kind = name[:-1]
        mats = painted(kind, "colour")
        for m in mats:       # lit, not painted
            t = m.node_tree
            e = next(n for n in t.nodes if n.type == "EMISSION")
            d = t.nodes.new("ShaderNodeBsdfDiffuse")
            t.links.new(e.inputs[0].links[0].from_socket, d.inputs[0])
            for l in list(e.outputs[0].links):
                t.links.new(d.outputs[0], l.to_socket)
        glow = bpy.data.materials.new("Glow")
        glow.use_nodes = True
        glow.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (1, 0.6, 0.2, 1)
        glow.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 3
        for lite, z in ((False, 0), (True, 14)):
            ob = build(name, lite).object(name, mats + [glow])
            ob.location = (x, z, 0)
        x += gap
    cam.data.type = "PERSP"
    cam.data.lens = lens
    d = (x + 4) * lens / 36 * 1.0
    cam.location = (x / 2 - gap / 2, -d, eye)
    cam.rotation_euler = (math.radians(90), 0, 0)
    sc.cycles.transparent_max_bounces = 24
    render(sc, file, 1800, 760, 20)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("-")] or ["leaves", "trees", "far", "willows"]
    for w in want:
        if w == "leaves":
            leaves()
        elif w.startswith("leaves:"):
            leaves(w.split(":")[1].split(","))
        elif w.startswith("preview:"):
            preview(w.split(":")[1].split(","))
        elif w == "trees":
            export(NAMES, "trees_east.glb", ("bark", "leaf"), True)
        elif w == "far":
            far()
        elif w == "willows":
            export(["WillowA", "WillowB"], "willows.glb", ("bark", "leaf", "light"), False)


if __name__ == "__main__":
    main()
