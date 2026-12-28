"""The trees of Kwaeso, modelled in Blender for scripts/trees.gd: baobabs on the savanna, the silk-cotton trees of the
dark forest with their walls of roots, and the big-leaved bushes under them. Made with the tools of trees.py and east_trees.py.

    python south_trees.py [leaves] [trees] [far] [preview:BaobabA,...]      (all but the preview if nothing is named)

leaves   assets/vegetation/kapok_leaves.png, broad_leaves.png
trees    assets/vegetation/trees_south.glb: BaobabA/B/C, KapokA/B/C, BroadA/B/C, as _near and _lite
far      assets/vegetation/trees_south_far.png and _normal.png, nine rows
Pictures: production/qa/reference/act4/savanna_river.jpg, old_town.jpg. Author: Claude (NAMAROTH).
"""
import math
import os
import random
import sys

import cv2
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import east_trees as E
from east_trees import as_flat, cell4, sheet, side_view, sky
from trees import OUT, PH, UP, Mesh, bleed, flat_material, fresh, limb, path, render, stick, trunk, unit

E.NAMES = ["BaobabA", "BaobabB", "BaobabC", "KapokA", "KapokB", "KapokC", "BroadA", "BroadB", "BroadC"]
SMOOTH = PH + "models/jacaranda_tree/textures/jacaranda_tree_branches_diff_1k.jpg"
E.BARKS = {"Baobab": OUT + "baobab_bark.jpg", "Kapok": OUT + "kapok_bark.jpg", "Broad": SMOOTH}
E.LEAVES = {"Baobab": OUT + "baobab_twigs.png", "Kapok": OUT + "kapok_leaves.png", "Broad": OUT + "broad_leaves.png"}


# ---------- Leaves ----------

def oval(m, at, way, up, L, w, col, fold=0.18, droop=0.25, steps=5):
    """One leaf with a middle rib: pointed at both ends, folded a little, hanging at the tip."""
    way, S = unit(way), unit(np.cross(way, up))
    N = unit(np.cross(S, way))
    v, cc, f = [], [], []
    for i in range(steps + 1):
        t = i / steps
        half = w * math.sin(math.pi * min(1.0, 0.04 + t * 0.96) ** 0.82) ** 0.9
        c = at + way * L * t - N * L * droop * t * t
        shade = 0.82 + 0.30 * t
        v += [c - S * half + N * half * fold, c, c + S * half + N * half * fold]
        cc += [np.array(col) * shade * 0.94, np.array(col) * shade * 1.30, np.array(col) * shade * 1.06]
    for i in range(steps):
        a = i * 3
        f += [(a, a + 1, a + 4, a + 3), (a + 1, a + 2, a + 5, a + 4)]
    m.add(v, [N] * len(v), cc, [(0, 0)] * len(v), f, 0)


GREENS = [(0.085, 0.150, 0.030), (0.110, 0.185, 0.040), (0.140, 0.215, 0.050), (0.065, 0.120, 0.028)]


def kapok_spray(seed):
    """The end of a bough from above, 1.6 m across: twigs, each with a hand of long leaves."""
    rnd = random.Random(seed)
    m = Mesh()
    for i in range(9):
        a = i * 2.399963 + rnd.uniform(-0.3, 0.3)
        d = np.array((math.cos(a), 0, math.sin(a)))
        r = rnd.uniform(0.18, 0.62)
        end = d * r + UP * rnd.uniform(0.0, 0.12)
        stick(m, [np.zeros(3) - UP * 0.05, d * r * 0.5 + UP * 0.02, end], 0.010, 0.004, (0.10, 0.075, 0.045), 4)
        for j in range(8):
            b = a + rnd.uniform(-2.2, 2.2)
            w = unit(np.array((math.cos(b), rnd.uniform(-0.15, 0.35), math.sin(b))))
            L = rnd.uniform(0.17, 0.27)
            oval(m, end - d * rnd.uniform(0, r * 0.7) + UP * rnd.uniform(0, 0.05), w, UP + np.array((rnd.uniform(-0.4, 0.4), 0, rnd.uniform(-0.4, 0.4))), L, L * rnd.uniform(0.20, 0.27), np.array(rnd.choice(GREENS)) * rnd.uniform(0.85, 1.25))
    return m


def broad_spray(seed, kind):
    """What grows under the great trees, seen from the side, 1.2 m high: 0, 1 a head of broad leaves, 2 a fern, 3 long blades."""
    rnd = random.Random(seed)
    m = Mesh()
    if kind == 2:
        for i in range(9):
            a = math.radians(-78 + 156 * i / 8 + rnd.uniform(-5, 5))
            p, way = np.array((0.0, 0.02, 0.0)), np.array((math.sin(a) * 0.55, math.cos(a) * 0.9 + 0.35, rnd.uniform(-0.2, 0.2)))
            way, L = unit(way), rnd.uniform(0.62, 0.92) * (1 - 0.22 * abs(math.sin(a)))
            pts = []
            for k in range(15):
                pts.append(p.copy())
                p = p + way * L / 14
                way = unit(way + np.array((math.sin(a) * 0.075, -0.085, 0)))
            stick(m, pts, 0.007, 0.002, (0.10, 0.13, 0.03), 4)
            col = np.array(rnd.choice(GREENS)) * rnd.uniform(1.0, 1.4)
            for k in range(2, 14):
                t = k / 14
                w = 0.19 * math.sin(math.pi * (t * 0.86 + 0.14)) ** 0.8
                f = unit(pts[k] - pts[k - 1])
                s = unit(np.cross(f, (0, 0, 1)))
                for sg in (-1, 1):
                    oval(m, pts[k], s * sg + f * 0.45, np.array((0, 0, 1.0)), w, w * 0.16, col, 0.05, 0.10, 3)
    else:
        n = {0: 13, 1: 9, 3: 16}[kind]
        for i in range(n):
            a = math.radians(-74 + 148 * (i + 0.5) / n + rnd.uniform(-8, 8))
            L = rnd.uniform(0.32, 0.47) if kind != 3 else rnd.uniform(0.7, 1.0) * (1 - 0.25 * abs(math.sin(a)))
            low = np.array((math.sin(a) * 0.05, 0.02, rnd.uniform(-0.04, 0.04)))
            stalk = rnd.uniform(0.16, 0.50) if kind != 3 else 0.02
            top = low + np.array((math.sin(a), math.cos(a) * 0.9 + 0.25, rnd.uniform(-0.3, 0.3))) * stalk
            stick(m, [low, (low + top) / 2 + UP * 0.02, top], 0.010, 0.006, (0.09, 0.12, 0.03), 4)
            way = np.array((math.sin(a) * 0.95, math.cos(a) * 0.65 + 0.12, rnd.uniform(-0.25, 0.25)))
            face = np.array((rnd.uniform(-0.35, 0.35), 0.35, 1.0))
            oval(m, top, way, face, L, L * ({0: 0.24, 1: 0.32, 3: 0.055}[kind]), np.array(rnd.choice(GREENS)) * rnd.uniform(0.9, 1.45), 0.12, 0.34, 7)
    return m


def barks():
    """Skins of the great trees: a baobab's is smooth and folded, grey with a breath of rose; a silk-cotton tree's is pale, with lichen."""
    src = cv2.resize(cv2.imread(SMOOTH), (512, 512), interpolation=cv2.INTER_AREA).astype(np.float32)
    grey = src.mean(2)

    def soft(im, sx, sy=0):       # a blur that goes round the edges
        return cv2.GaussianBlur(np.tile(im, (3, 3)), (0, 0), sigmaX=sx, sigmaY=sy or sx)[512:1024, 512:1024]
    fine = (grey - soft(grey, 24)) / 255.0
    rnd = np.random.default_rng(5)

    def cloud(sx, sy, seed):
        n = np.random.default_rng(seed).standard_normal((512, 512)).astype(np.float32)
        n = soft(n, sx, sy)
        return (n - n.mean()) / n.std()
    for name, base, dark, patch, amount in (("baobab_bark", (0.47, 0.385, 0.325), 0.75, (0.36, 0.34, 0.30), 0.35), ("kapok_bark", (0.42, 0.395, 0.330), 0.95, (0.31, 0.34, 0.21), 0.65)):
        streak = cloud(5, 60, 11) * 0.045 + cloud(2, 26, 12) * 0.03        # folds and drips run down it
        rings = cloud(70, 2.2, 13) * 0.022
        v = 1.0 + streak + rings + fine * dark
        t = np.clip(cloud(20, 34, 14) * 0.5 + 0.1, 0, 1)[..., None] * amount
        im = (np.array(base, np.float32) * (1 - t) + np.array(patch, np.float32) * t) * v[..., None]
        cv2.imwrite(OUT + name + ".jpg", np.clip(im[..., ::-1] * 255, 0, 255).astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 90])
        h = soft(v, 0.8)
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 4.0
        gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 4.0
        n = np.stack([-gx, gy, np.ones_like(h)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        cv2.imwrite(OUT + name + "_normal.jpg", ((n * 0.5 + 0.5) * 255)[..., ::-1].astype(np.uint8), [cv2.IMWRITE_JPEG_QUALITY, 92])
    # A baobab in the dry season: the bare twigs of the snow country, in brown, with a few leaves that are not yet gone.
    tw = cv2.imread(OUT + "winter_twigs.png", -1).astype(np.float32)
    lum = tw[..., :3].mean(2, keepdims=True) / 255.0
    tw[..., :3] = np.clip(lum * np.array((0.40, 0.46, 0.53)) * 0.86, 0, 1) * 255
    page = tw.astype(np.uint8)
    solid = np.argwhere(page[..., 3] > 180)
    for _ in range(520):
        y, x = solid[rnd.integers(len(solid))]
        a, L = rnd.uniform(0, 360), rnd.uniform(7, 13)
        c = np.array(((0.13, 0.33, 0.30), (0.10, 0.36, 0.40), (0.12, 0.27, 0.22))[rnd.integers(3)]) * rnd.uniform(0.75, 1.1) * 255
        cv2.ellipse(page, (int(x), int(y)), (int(L), max(3, int(L * 0.38))), a, 0, 360, (*c, 255), -1, cv2.LINE_AA)
    cv2.imwrite(OUT + "baobab_twigs.png", bleed(page))


def leaves(which=("bark", "kapok", "broad")):
    if "bark" in which:
        barks()
    if "kapok" in which:
        page = np.zeros((1024, 1024, 4), np.uint8)
        for k in range(4):
            sc, cam = fresh()
            kapok_spray(910 + k).object("P", [flat_material("L")])
            cam.data.ortho_scale = 1.62
            cam.location = (0, 0, 5)
            page[(k // 2) * 512:(k // 2) * 512 + 512, (k % 2) * 512:(k % 2) * 512 + 512] = render(sc, "/tmp/sleaf.png", 512, 512, 48)
        cv2.imwrite(OUT + "kapok_leaves.png", bleed(page))
    if "broad" in which:
        page = np.zeros((1024, 1024, 4), np.uint8)
        for k in range(4):
            sc, cam = fresh()
            broad_spray(930 + k, k).object("P", [flat_material("L")])
            side_view(cam, 0, 0.72, 1.62)
            page[(k // 2) * 512:(k // 2) * 512 + 512, (k % 2) * 512:(k % 2) * 512 + 512] = render(sc, "/tmp/sleaf.png", 512, 512, 48)
        cv2.imwrite(OUT + "broad_leaves.png", bleed(page))


# ---------- Baobabs ----------

BAOBABS = {      # height, the bole's radius and how high it goes up whole, half the crown's width, boughs
    "BaobabA": dict(seed=1011, h=12.5, r=1.55, fork=4.6, wide=7.6, n=9),
    "BaobabB": dict(seed=1027, h=9.6, r=1.15, fork=3.6, wide=5.6, n=8),
    "BaobabC": dict(seed=1049, h=14.5, r=1.95, fork=5.4, wide=8.6, n=10),
}


def baobab(name, lite):
    """A bole like a tower of melted wax, and on top of it a crown that looks like roots."""
    k = BAOBABS[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    H, R, F = k["h"], k["r"], k["fork"]
    ys = [-0.5, 0.0, 0.35, 1.0, 0.45 * F, 0.72 * F, 0.9 * F, F, F + 0.28 * R, F + 0.5 * R] if not lite else [-0.5, 0.0, 0.6, 0.5 * F, 0.9 * F, F + 0.1 * R, F + 0.45 * R]

    def girth(y):       # swollen in the middle, drawn in under the boughs, round on top
        q = max(0.0, y) / F
        w = 1.10 - 0.10 * min(1.0, q * 4) + 0.06 * math.sin(math.pi * min(1.0, q * 1.2)) - 0.20 * max(0.0, q - 0.45)
        return R * w * (math.sqrt(max(0.02, 1 - ((y - 0.9 * F) / (0.55 * R + 0.1 * F)) ** 2)) if y > 0.9 * F else 1.0)
    r = [girth(y) for y in ys]
    sides = 12 if lite else 26
    ph = [rnd.uniform(0, 6) for _ in range(4)]
    rows = []
    for i, y in enumerate(ys):        # folds run up it, as if several boles had grown into one
        row = []
        for s in range(sides):
            th = math.tau * s / sides
            fold = abs(math.sin(3 * th + ph[0] + 0.35 * math.sin(y * 0.8 + ph[1]) + 0.3 * math.sin(2 * th + ph[3]))) ** 0.55
            foot = math.exp(-max(0.0, y) / 0.55)
            row.append(r[i] * (0.74 + 0.34 * fold + 0.04 * math.sin(7 * th + ph[2])) * (1 + 0.30 * foot * fold))
        rows.append(row)
    limb(m, np.array([(0.0, y, 0.0) for y in ys]), np.array(rows), sides, [0.62 + 0.38 * min(1.0, max(0.0, y) / 2.0) for y in ys], 0.0, around=4)
    ends, dome = [], [(np.array((0, F + (H - F) * 0.45, 0)), k["wide"] * 0.7, (H - F) * 0.5)]

    def bough(a, b, r0, depth, lift):
        n = (3 if lite else 6) if depth == 0 else (2 if lite else 4)
        q = path(a, b, unit((b - a) * (1, 0.35, 1)) + UP * lift, n, 0.075, rnd)
        t = np.linspace(0, 1, n + 1)
        limb(m, q, r0 * (1 - 0.76 * t ** 0.8), (6 if lite else 9) if depth == 0 else (3 if lite else 5), [min(1.0, 0.72 + 0.28 * v) for v in t], 0.0)
        L = float(np.linalg.norm(b - a))
        ends.append((q[-1], unit(q[-1] - q[-2]), depth))
        if depth == 2 or not lite:
            ends.append((q[n // 2 + 1] if n > 2 else q[1], unit(q[-1] - q[0] + np.array((rnd.uniform(-1, 1), 0.4, rnd.uniform(-1, 1))) * L * 0.4), depth))
        if depth < 2:
            for i in range((3 if depth == 0 else 2) if lite else (5 if depth == 0 else 3)):
                s = rnd.randint(max(1, n // 2 - 1), n)
                d = unit(unit(b - a) * 0.75 + np.array((rnd.uniform(-1, 1), rnd.uniform(-0.10, 0.85), rnd.uniform(-1, 1))))
                bough(q[s], q[s] + d * L * rnd.uniform(0.40, 0.62), r0 * (0.42 if depth == 0 else 0.40), depth + 1, 0.25)
    for i in range(k["n"]):
        a = i * 2.399963 + ph[3]
        t = (i + 0.5) / k["n"]
        d = np.array((math.cos(a), 0, math.sin(a)))
        reach = k["wide"] * (0.80 - 0.40 * t) * rnd.uniform(0.9, 1.15)
        at = d * R * 0.40 + UP * (0.86 * F + 0.35 * R * t)
        bough(at, at + d * reach + UP * (H - F) * (0.24 + 0.50 * t) * rnd.uniform(0.9, 1.1), R * (0.40 - 0.13 * t), 0, 0.45)
    mid = np.array((0, F + 0.8, 0))

    def normals(q):
        return unit(unit(q - mid) * 0.7 + UP * 0.55)
    for p, d, depth in ends:
        if depth == 0 or (rnd.random() < 0.28 and not lite):
            continue
        for j in range(1):
            size = rnd.uniform(1.45, 2.0) * (1.25 if lite else 1.0)
            along = unit(d + UP * 0.22 + np.array([rnd.uniform(-0.45, 0.45) for _ in range(3)]))
            face = unit(np.cross(along, unit(np.array([rnd.uniform(-1, 1), rnd.uniform(-0.3, 0.3), rnd.uniform(-1, 1)]))))
            sheet(m, p + along * size * 0.40, face, along, size, size, cell4(rnd.randrange(4), rnd), min(1.0, 0.62 + 0.5 * sky(p, dome, 0.10)), rnd.random(), normals, lambda s, _t: 0.2 + 0.35 * s)
    return m


# ---------- Silk-cotton trees ----------

KAPOKS = {       # height, the bole's radius above the roots, where the crown begins, walls of root, half the crown's width
    "KapokA": dict(seed=1111, h=19.0, r=0.52, foot=0.56, walls=5, wide=5.2),
    "KapokB": dict(seed=1127, h=14.0, r=0.34, foot=0.46, walls=4, wide=4.2),
    "KapokC": dict(seed=1151, h=23.5, r=0.70, foot=0.60, walls=6, wide=6.2),
}


def kapok(name, lite):
    k = KAPOKS[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    H, R = k["h"], k["r"]
    low = H * k["foot"]
    ph = rnd.uniform(0, 6)
    bend = lambda y: np.array((0.55 * R * math.sin(y * 0.22 + ph), y, 0.55 * R * math.sin(y * 0.19 + ph * 2)))
    ys = [-0.5, 0.0, 1.0, 2.6, low * 0.5, low, low + (H - low) * 0.45, H * 0.94] if lite else [-0.5, 0.0, 0.5, 1.2, 2.2, 3.4, low * 0.55, low * 0.8, low, low + (H - low) * 0.3, low + (H - low) * 0.6, H * 0.95]
    walls = k["walls"]
    sides = walls * (2 if lite else 4)
    rows = []
    for y in ys:       # the roots stand out from the bole like walls, higher than a man
        up = max(0.0, y)
        thin = 1 - 0.86 * max(0.0, (y - low * 0.6) / (H - low * 0.6)) ** 0.9
        wall = (3.3 * R + 0.5) * math.exp(-up / (1.05 + R)) ** 1.15
        row = []
        for s in range(sides):
            th = math.tau * s / sides
            w = max(0.0, math.cos(walls * th)) ** 2.2
            row.append(R * thin * (1.0 + 0.05 * math.sin(3 * th + y)) + wall * w)
        rows.append(row)
    limb(m, np.array([bend(y) for y in ys]), np.array(rows), sides, [0.42 + 0.34 * min(1.0, max(0.0, y) / 5.0) for y in ys], 0.75, around=max(2, round(math.tau * R / 0.8)))
    pads = []
    n = {"KapokA": 16, "KapokB": 13, "KapokC": 20}[name]
    mid = bend(low + (H - low) * 0.45)
    for i in range(n):
        t = (i + 0.5) / n
        a = i * 2.399963 + ph
        y = low + (H - low) * (0.10 + 0.86 * t)
        q = math.sqrt(max(0.05, 1 - (max(0.0, t - 0.30) / 0.72) ** 2)) * (0.62 + 0.38 * min(1.0, t / 0.3))
        f = rnd.uniform(0.62, 1.0)
        pads.append((np.array((math.cos(a) * q * k["wide"] * f, y, math.sin(a) * q * k["wide"] * f)), rnd.uniform(1.65, 2.25) * k["wide"] / 5.2, rnd.uniform(0.95, 1.25) * k["wide"] / 5.2))
    domes = pads
    for c, r, h in pads:
        y0 = max(low * 0.86, min(H * 0.86, c[1] - np.linalg.norm(c * (1, 0, 1)) * rnd.uniform(0.35, 0.75)))
        a = bend(y0)
        end = c - UP * h * 0.45
        steps = 3 if lite else 6
        q = path(a, end, unit((end - a) * (1, 0.5, 1)) + UP * 0.4, steps, 0.06, rnd)
        r0 = R * 0.40 * (1 - 0.45 * (y0 - low) / (H - low))
        limb(m, q, r0 * (1 - 0.80 * np.linspace(0, 1, steps + 1)), 4 if lite else 6, [0.45 + 0.4 * min(1.0, sky(p, domes, 0.35)) for p in q], 0.35)
        if not lite:
            for _ in range(2):
                s = rnd.randint(steps // 2, steps - 1)
                b = c + np.array((rnd.uniform(-0.75, 0.75) * r, rnd.uniform(-0.2, 0.4) * h, rnd.uniform(-0.75, 0.75) * r))
                limb(m, path(q[s], b, unit(b - q[s]) + UP * 0.2, 3, 0.1, rnd), [r0 * 0.36, r0 * 0.26, r0 * 0.17, r0 * 0.07], 4, 0.6, 0.0)

    def normals(q):
        c, r, h = min(pads, key=lambda e: float(np.linalg.norm((q - e[0]) / (e[1], e[2], e[1]))))
        return unit(unit((q - c) / (r, h, r)) * 0.8 + UP * 0.35 + unit(q - mid) * 0.35)
    spots = []
    for c, r, h in pads:
        cnt = round((8 if lite else 21) * r * r / 3.4)
        off = rnd.uniform(0, 6)
        for i in range(cnt):
            y = 1 - 1.45 * (i + 0.5) / cnt
            q = math.sqrt(max(0.0, 1 - y * y))
            a = i * 2.399963 + off
            d = np.array((math.cos(a) * q, y, math.sin(a) * q))
            spots.append((c + d * (r, h, r) * rnd.uniform(0.70, 1.0), unit(d * (1, 1.3, 1) + UP * 0.35 + np.array([rnd.uniform(-0.35, 0.35) for _ in range(3)]))))
    light = np.array([sky(p + n_ * 0.25, domes, 0.42) for p, n_ in spots])
    light = np.clip(light / np.percentile(light, 90), 0, 1) ** 0.9
    for (p, n_), l in zip(spots, light):
        size = (rnd.uniform(2.05, 2.6) if lite else rnd.uniform(1.35, 1.8)) * (k["wide"] / 5.2) ** 0.5
        sheet(m, p, n_, (rnd.uniform(-1, 1), 0.1, rnd.uniform(-1, 1)), size, size, cell4(rnd.randrange(4), rnd, True), float(l), rnd.random(), normals, 0.6, 0.0 if lite else 0.16)
    return m


# ---------- What grows under them ----------

def upright(m, at, face, up, size, cell, rnd, light, normals, sway):
    """A picture that grows from its lower edge, standing up: `at` is where it comes out of the ground."""
    up, face = unit(up), unit(face)
    a = unit(np.cross(up, face))
    if np.cross(face, a) @ up > 0:
        a = -a
    u0, v0 = 0.5 * (cell % 2) + 0.004, 0.5 * (cell // 2) + 0.004
    u = (u0, v0, u0 + 0.492, v0 + 0.492) if rnd.random() < 0.5 else (u0 + 0.492, v0, u0, v0 + 0.492)
    sheet(m, at + up * size * 0.47, face, a, size, size, u, light, rnd.random(), normals, lambda _s, t: sway * (1 - t))


BROADS = {       # height, half its width, heads, which leaves
    "BroadA": dict(seed=1211, h=1.9, wide=1.3, n=9, cells=(0, 1, 0)),
    "BroadB": dict(seed=1229, h=1.2, wide=1.2, n=8, cells=(2, 2, 2)),
    "BroadC": dict(seed=1247, h=3.0, wide=1.7, n=12, cells=(1, 0, 3)),
}


def broad(name, lite):
    k = BROADS[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    H, W = k["h"], k["wide"]
    ball = [(np.array((0, H * 0.4, 0)), W * 0.8, H * 0.5)]
    mid = np.array((0, H * 0.15, 0))

    def normals(q):
        return unit(unit(q - mid) * 0.65 + UP * 0.65)
    n = max(5, round(k["n"] * (0.7 if lite else 1.0)))
    for i in range(n):
        q = math.sqrt((i + 0.3) / n)
        a = i * 2.399963 + rnd.uniform(-0.4, 0.4)
        d = np.array((math.cos(a), 0, math.sin(a)))
        foot = d * W * q * (0.72 if name == "BroadB" else 0.35)
        tall = 0.0 if name == "BroadB" else H * (0.62 - 0.34 * q * q) * rnd.uniform(0.75, 1.1)
        head = foot + d * W * q * 0.35 * (tall > 0) + UP * tall
        if tall > 0.2:
            limb(m, path(foot - UP * 0.1, head, d * 0.3 + UP, 2 if lite else 3, 0.05, rnd), np.linspace(0.030, 0.014, 3 if lite else 4) * H / 1.9, 3 if lite else 4, 0.45, 0.4)
        elif i == 0:      # (a stump of a stalk: every tree has a surface of bark)
            limb(m, np.array([(0, -0.1, 0), (0, 0.12, 0)]), [0.03, 0.02], 3, 0.4, 0.4)
        for j in range(2 if lite else 3):
            size = rnd.uniform(0.95, 1.3) * (1.3 if name == "BroadB" else 1.2 * H / 2.2) * (1.15 if lite else 1.0)
            b = a + j * math.pi / (2 if lite else 3) + rnd.uniform(-0.25, 0.25)
            along = unit(UP + d * 0.30 * q + np.array((rnd.uniform(-0.2, 0.2), 0, rnd.uniform(-0.2, 0.2))))
            face = unit(np.cross(along, np.array((math.cos(b), 0, math.sin(b)))))
            upright(m, head, face, along, size, rnd.choice(k["cells"]), rnd, min(1.0, 0.34 + 0.66 * sky(head + UP * 0.3, ball, 0.5)), normals, 0.6)
    return m


E.build = lambda name, lite: {"Baobab": baobab, "Kapok": kapok, "Broad": broad}[name[:-1]](name, lite)


def main():
    for w in [a for a in sys.argv[1:] if not a.startswith("-")] or ["leaves", "trees", "far"]:
        if w.startswith("leaves"):
            leaves(*([w.split(":")[1].split(",")] if ":" in w else []))
        elif w.startswith("preview:"):
            names = w.split(":")[1].split(",")
            E.preview(names, "/tmp/south_trees.png", {"Bro": 3.6, "Bao": 19.0}.get(names[0][:3], 14.0), 45 if names[0][0] == "B" else 32, False, {"Bro": 1.4, "Bao": 6.0}.get(names[0][:3], 10.0))
        elif w == "trees":
            E.export(E.NAMES, "trees_south.glb", ("bark", "leaf"), True)
        elif w == "far":
            E.far("trees_south_far")


if __name__ == "__main__":
    main()
