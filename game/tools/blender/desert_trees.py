"""The trees of Kesargarh's desert, modelled in Blender for scripts/trees.gd: thorn acacias, thorn bushes
and date palms. Made with the tools of trees.py and east_trees.py.

    python desert_trees.py [leaves] [trees] [far] [preview:AcaciaA,...]      (all but the preview if nothing is named)

leaves   assets/vegetation/acacia_sprigs.png, thorn_twigs.png, palm_fronds.png, palm_bark.png and _normal.png
trees    assets/vegetation/trees_desert.glb: AcaciaA/B/C, ThornA/B/C, PalmA/B/C, as _near and _lite
far      assets/vegetation/trees_desert_far.png and _normal.png, nine rows
Picture: production/qa/reference/act3/desert.jpg. Author: Claude (NAMAROTH).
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

E.NAMES = ["AcaciaA", "AcaciaB", "AcaciaC", "ThornA", "ThornB", "ThornC", "PalmA", "PalmB", "PalmC"]
E.BARKS = {"Acacia": PH + "textures/bark_brown_02/albedo.jpg", "Thorn": PH + "models/jacaranda_tree/textures/jacaranda_tree_branches_diff_1k.jpg",
           "Palm": OUT + "palm_bark.png"}
E.LEAVES = {"Acacia": OUT + "acacia_sprigs.png", "Thorn": OUT + "thorn_twigs.png", "Palm": OUT + "palm_fronds.png"}


# ---------- Leaves ----------

def leaflet(m, at, way, up, L, w, col):
    S = unit(np.cross(way, up))
    v = [at - S * w * 0.35, at + S * w * 0.35, at + way * L * 0.5 + S * w, at + way * L * 0.5 - S * w, at + way * L]
    m.add(v, [UP] * 5, [np.array(col) * k for k in (0.9, 0.9, 1.05, 1.05, 1.15)], [(0, 0)] * 5, [(0, 1, 2, 3), (3, 2, 4)], 0)


def acacia_sprig(seed):
    """The end of an acacia's twig from above, 1.2 m across: zigzag twigs, on them small feathers of tiny leaves."""
    rnd = random.Random(seed)
    m = Mesh()
    wood = (0.17, 0.125, 0.085)

    def feather(p, d, tone):
        L = rnd.uniform(0.050, 0.085)
        side = unit(np.cross(d, UP + np.array([rnd.uniform(-0.5, 0.5) for _ in range(3)])))
        k = 7
        for i in range(k):
            t = (i + 0.5) / k
            for s in (-1, 1):
                q = p + d * L * t
                leaflet(m, q, unit(side * s + d * 0.35), UP, 0.0165 * (1.15 - 0.5 * abs(t - 0.4)), 0.0043, np.array((0.150, 0.170, 0.052)) * tone * rnd.uniform(0.8, 1.2))

    def twig(p, d, L, r, depth):
        n = max(3, int(L / 0.045))
        pts, e, z = [p], np.array(d, float), rnd.choice((-1, 1))
        for i in range(n):
            z = -z
            s = np.array((-e[2], 0, e[0]))
            e = unit(np.array(d) * 0.55 + e * 0.6 + s * z * 0.26 + np.array((rnd.uniform(-0.1, 0.1), rnd.uniform(-0.08, 0.08), rnd.uniform(-0.1, 0.1))))
            pts.append(pts[-1] + e * L / n)
        stick(m, pts, r, r * 0.45, wood, 4)
        tone = rnd.uniform(0.74, 1.24)
        for i in range(1, len(pts)):
            f = unit(pts[i] - pts[i - 1])
            s = np.array((-f[2], 0, f[0]))
            if depth > 0:
                for h in (-1, 1):
                    if rnd.random() < 0.86:
                        feather(pts[i], unit(f * rnd.uniform(0.2, 0.9) + s * h * rnd.uniform(0.5, 1.0) + UP * rnd.uniform(-0.3, 0.5)), tone)
            if depth < 2 and i > 1 and rnd.random() < 0.88:
                h = 1 if i % 2 else -1
                twig(pts[i], unit(f * 0.75 + s * h * rnd.uniform(0.6, 1.1)), L * rnd.uniform(0.34, 0.54), r * 0.6, depth + 1)
    turn = rnd.uniform(0, math.tau)
    for i in range(6):
        a = turn + math.tau * (i + rnd.uniform(-0.25, 0.25)) / 6
        twig(np.array((0.0, -0.06, 0.0)), np.array((math.cos(a), 0.06, math.sin(a))), rnd.uniform(0.36, 0.50), 0.0055, 0)
    return m


def thorn_twig(seed, dry):
    """Thorny twigs in a fan, 1.2 m across, growing from the left edge of the picture: grey and bare, or with small leaves."""
    rnd = random.Random(seed)
    m = Mesh()

    def grow(p, d, L, r, depth):
        n = 5
        pts, e = [p], np.array(d, float)
        for i in range(n):
            e = unit(e + np.array((rnd.uniform(-0.20, 0.20), rnd.uniform(-0.12, 0.12), rnd.uniform(-0.18, 0.20))))
            pts.append(pts[-1] + e * L / n)
        k = rnd.uniform(0.8, 1.25)
        stick(m, pts, r, max(0.0018, r * 0.5), tuple(np.array((0.36, 0.275, 0.175) if dry else (0.26, 0.205, 0.140)) * k), 4)
        for i in range(1, n + 1):
            for _ in range(2 if dry else 1 + (rnd.random() < 0.35)):
                q = pts[i - 1] + (pts[i] - pts[i - 1]) * rnd.random()
                a = rnd.random() * math.tau
                f = unit(np.array((math.cos(a), rnd.uniform(-0.5, 0.5), math.sin(a))) + e * 0.4)
                if dry or rnd.random() < 0.25:
                    leaflet(m, q, f, np.array((0, 1.0, 0.1)), 0.022, 0.0012, np.array((0.42, 0.33, 0.21)) * k)
                else:
                    leaflet(m, q, f, np.array((rnd.uniform(-1, 1), 1.0, 0.1)), rnd.uniform(0.024, 0.040), rnd.uniform(0.0065, 0.0105), np.array((0.165, 0.185, 0.066)) * rnd.uniform(0.7, 1.3))
        if depth >= 4:
            return
        for i in range(1, n + 1):
            for s in (-1, 1):
                if rnd.random() < (0.72 if depth < 3 else 0.45):
                    a = math.radians(rnd.uniform(26, 58)) * s
                    q = np.array((e[0] * math.cos(a) - e[2] * math.sin(a), e[1] + rnd.uniform(-0.3, 0.3), e[0] * math.sin(a) + e[2] * math.cos(a)))
                    grow(pts[i], unit(q), L * rnd.uniform(0.36, 0.60) * (1.15 - 0.1 * i), max(0.0018, r * 0.62), depth + 1)
    for s in (-0.24, 0.26, 0.0):
        grow(np.array((-0.58, 0, s * 0.35)), unit(np.array((1.0, 0.0, s * 1.9))), rnd.uniform(0.60, 0.84), 0.0060, 1)
    return m


def palm_frond(seed, dry):
    """A date palm's frond from above, 4 m long and 1 m wide: a stiff rib and some ninety narrow leaves a side."""
    rnd = random.Random(seed)
    m = Mesh()
    rib = (0.42, 0.33, 0.16) if not dry else (0.40, 0.29, 0.16)
    base = np.array((0.150, 0.180, 0.078)) if not dry else np.array((0.40, 0.290, 0.150))

    def axis(t):
        return np.array((4.0 * t - 2.0, 0.0, 0.025 * math.sin(t * 5 + seed)))
    stick(m, [axis(t) for t in np.linspace(0, 0.985, 16)], 0.026, 0.004, rib, 5)
    for s in (-1, 1):
        t = 0.10
        while t < 0.995:
            if dry and rnd.random() < 0.22:
                t += rnd.uniform(0.008, 0.014)
                continue
            reach = 0.47 * min(1.0, 0.25 + (t - 0.08) * 4.2) * (1.0 - 0.50 * t ** 3) * rnd.uniform(0.88, 1.08)
            a = math.radians(rnd.uniform(50, 62) - 30 * t + (rnd.uniform(-16, 16) if dry else 0))
            d = unit(np.array((math.cos(a), rnd.uniform(-0.25, 0.35), s * math.sin(a))))
            k = rnd.uniform(0.70, 1.28)
            S = unit(np.cross(d, UP + np.array((0, 0, rnd.uniform(-0.5, 0.5)))))
            v, c = [], []
            for g in range(5):
                u = g / 4
                w = 0.0125 * max(0.05, math.sin(math.pi * min(1.0, u * 0.86 + 0.14) ** 0.62))
                o = axis(t) + d * reach * u - UP * 0.10 * reach * u * u
                v += [o - S * w, o + S * w]
                c += [base * k * (0.86 + 0.35 * u), base * k * (1.0 + 0.35 * u)]
            m.add(v, [UP] * 10, c, [(0, 0)] * 10, [(g * 2, g * 2 + 1, g * 2 + 3, g * 2 + 2) for g in range(4)], 0)
            t += rnd.uniform(0.0085, 0.0135)
    return m


def palm_bark():
    """Rows of the stumps of old fronds, one over the other like scales."""
    h, w = 512, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    rnd = np.random.default_rng(4)
    tall, col = np.full((h, w), -9.0, np.float32), np.zeros((h, w, 3), np.float32)
    rows, many = 8, 6
    fibre = cv2.GaussianBlur(rnd.normal(0, 1, (h, w)).astype(np.float32), (3, 31), 0)
    fibre /= np.abs(fibre).max()
    for j in range(-1, rows + 1):
        for i in range(-1, many + 1):
            r = np.random.default_rng(((j % rows) * 31 + (i % many)) + 5)
            cx, cy = (i + 0.5 * (j % 2) + r.uniform(-0.06, 0.06)) * w / many, (j + 0.5 + r.uniform(-0.06, 0.06)) * h / rows
            u, v = (xx - cx) / (w / many * 0.62), (yy - cy) / (h / rows * 0.95)
            # a wedge: broad at its foot (below), cut off at the top, leaning outwards towards the cut
            inside = 1 - np.maximum(np.abs(u) * (1.10 - 0.75 * v), np.abs(v))
            lift = 0.55 - 0.65 * v - 0.55 * u * u + 0.10 * fibre + r.uniform(-0.06, 0.06)
            lift = np.where(inside > 0, lift, -9)
            over = lift > tall
            tone = r.uniform(0.72, 1.18)
            face = np.array((0.36, 0.275, 0.200)) * tone
            cut = np.clip((-v - 0.72) * 6, 0, 1)[..., None]
            c = face * (0.80 + 0.35 * fibre[..., None] + 0.25 * np.clip(-v, -1, 1)[..., None]) * (1 - cut) + np.array((0.52, 0.42, 0.30)) * tone * cut
            c = c * np.clip(inside * 9, 0.25, 1)[..., None]
            tall, col = np.where(over, lift, tall), np.where(over[..., None], c, col)
    gap = tall < -5
    col[gap], tall[gap] = (0.10, 0.075, 0.055), -0.3
    cv2.imwrite(OUT + "palm_bark.png", (np.power(col.clip(0, 1), 0.92)[..., ::-1] * 255).astype(np.uint8))
    tall = cv2.GaussianBlur(tall, (0, 0), 1.2)
    gx, gy = np.gradient(tall, axis=1) * 9, np.gradient(tall, axis=0) * 9
    n = np.dstack([-gx, gy, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    cv2.imwrite(OUT + "palm_bark_normal.png", ((n * 0.5 + 0.5)[..., ::-1] * 255).astype(np.uint8))


def leaves(which=("acacia", "thorn", "palm", "bark")):
    if "bark" in which:
        palm_bark()
    for key, make, wide, png in (("acacia", lambda k: acacia_sprig(510 + k), 1.15, "acacia_sprigs.png"), ("thorn", lambda k: thorn_twig(530 + k, k == 3), 1.20, "thorn_twigs.png")):
        if key in which:
            page = np.zeros((1024, 1024, 4), np.uint8)
            for k in range(4):
                sc, cam = fresh()
                m = make(k)
                if key == "acacia":
                    m.object("P", [flat_material("L")])
                    cam.data.ortho_scale = wide
                    cam.location = (0, 0, 5)
                else:
                    as_flat(m).object("P", [flat_material("L")])
                    side_view(cam, 0, 0, wide)
                page[(k // 2) * 512:(k // 2) * 512 + 512, (k % 2) * 512:(k % 2) * 512 + 512] = render(sc, "/tmp/dleaf.png", 512, 512, 48)
            cv2.imwrite(OUT + png, bleed(page))
    if "palm" in which:
        page = np.zeros((1024, 1024, 4), np.uint8)
        for k in range(4):
            sc, cam = fresh()
            palm_frond(550 + k, k == 3).object("P", [flat_material("L")])
            cam.data.ortho_scale = 4.04
            cam.location = (0, 0, 5)
            page[k * 256:k * 256 + 256] = render(sc, "/tmp/dleaf.png", 1024, 256, 48)
        cv2.imwrite(OUT + "palm_fronds.png", bleed(page))


# ---------- Thorn acacias ----------

ACACIAS = {   # height, half the crown's width, how flat it is, stems, where the crown starts
    "AcaciaA": dict(seed=611, h=6.6, wide=3.7, stems=3, foot=0.42, r=0.17, flat=0.62),
    "AcaciaB": dict(seed=628, h=5.2, wide=2.7, stems=2, foot=0.34, r=0.14, flat=0.85),
    "AcaciaC": dict(seed=643, h=8.2, wide=4.6, stems=1, foot=0.55, r=0.25, flat=0.45),
}


def acacia(name, lite):
    """Several crooked stems from one root, a wide crown of flat cushions with the sky showing through."""
    k = ACACIAS[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    H, W = k["h"], k["wide"]
    low = H * k["foot"]
    mid = np.array((0.0, low + (H - low) * 0.30, 0.0))
    up = H - mid[1] - 0.15
    pads = []
    n = {"AcaciaA": 17, "AcaciaB": 13, "AcaciaC": 20}[name]
    for i in range(n):
        y = 1 - 1.18 * (i + 0.5) / n          # from the top down to a little under the middle
        a = i * 2.399963 + rnd.uniform(-0.3, 0.3)
        q = math.sqrt(max(0.0, 1 - y * y)) ** 0.8
        f = rnd.uniform(0.76, 1.02)
        c = mid + np.array((math.cos(a) * q * W * f, y * up * f * (1.0 if y > 0 else 0.7), math.sin(a) * q * W * f))
        pads.append((c, rnd.uniform(0.78, 1.12) * W / 3.6, rnd.uniform(0.24, 0.34)))
    # Stems: from one root, each to a fork, from the fork a bough to every cushion on its side.
    forks = []
    for i in range(k["stems"]):
        a = math.tau * i / k["stems"] + rnd.uniform(-0.4, 0.4) + 0.7
        d = np.array((math.cos(a), 0, math.sin(a)))
        out = (0.24 * W if k["stems"] > 1 else 0.30) * rnd.uniform(0.8, 1.2)
        end = d * out + UP * low * rnd.uniform(0.78, 1.0)
        r = k["r"] * (1.0 if i == 0 else rnd.uniform(0.66, 0.85))
        ts = np.linspace(0, 1, 5 if lite else 10)
        w = np.array((-d[2], 0, d[0]))
        p1 = rnd.uniform(0, 6)
        pts = np.array([d * 0.10 * min(1, k["stems"] - 1) + (end - d * 0.1) * np.array((t ** 1.25, t, t ** 1.25)) + w * 0.13 * math.sin(t * 5.2 + p1) * t for t in ts])
        pts = np.vstack([pts[0] - UP * 0.4, pts])
        rad = np.concatenate([[r * 1.25], r * (1 - 0.34 * ts)])
        lit = [min(1.0, 0.45 + 0.55 * sky(p, pads, 0.7)) for p in pts]
        trunk(m, pts, rad, 6 if lite else 10, lit, rnd, 0.5, 4)
        forks.append((pts[-1], r * 0.66, pts[-3] if not lite else pts[-2]))
    for c, r, h in pads:
        at, rf, under = min(forks, key=lambda q: float(np.linalg.norm((c - q[0]) * (1, 0.3, 1))))
        a = at if rnd.random() < 0.7 else under + (at - under) * rnd.uniform(0.3, 1.0)
        end = c - UP * h * 0.6
        way = unit((end - a) * (1, 0.55, 1)) + UP * rnd.uniform(0.0, 0.5)
        steps = 3 if lite else 6
        q = path(a, end, way, steps, 0.085, rnd)
        r0 = min(rf * 0.72, 0.018 * float(np.linalg.norm(end - a)) + 0.028)
        limb(m, q, r0 * (1 - 0.76 * np.linspace(0, 1, steps + 1)), 4 if lite else 6, [min(1.0, 0.42 + 0.58 * sky(p, pads, 0.7)) for p in q], 0.0)
        if not lite:
            for _ in range(3):
                s = rnd.randint(steps // 2, steps - 1)
                b = c + np.array((rnd.uniform(-0.7, 0.7) * r, rnd.uniform(-0.1, 0.2), rnd.uniform(-0.7, 0.7) * r))
                limb(m, path(q[s], b, unit(b - q[s]) + UP * 0.2, 3, 0.10, rnd), [r0 * 0.40, r0 * 0.30, r0 * 0.20, r0 * 0.09], 4, 0.6, 0.0)

    def normals(q):
        c, r, h = min(pads, key=lambda e: float(np.linalg.norm((q - e[0]) / (e[1], e[2] * 2.2, e[1]))))
        return unit(unit((q - c) / (r, h * 1.8, r)) * 0.45 + UP * 0.6 + unit((q - mid) * (1, 0.8, 1)) * 0.5)
    spots = []
    for c, r, h in pads:
        cnt = max(3, round((3.4 if lite else 8.6) * r * r + 1))
        off = rnd.uniform(0, 6)
        for i in range(cnt):
            q = math.sqrt((i + 0.35) / cnt)
            a = i * 2.399963 + off
            d = np.array((math.cos(a) * q, 0, math.sin(a) * q))
            p = c + d * r * (0.60 if lite else 0.82) + UP * (h * (1 - q * q) * 0.8 + rnd.uniform(-0.12, 0.10))
            spots.append((p, unit(UP * 0.95 + d * 0.9 + np.array((rnd.uniform(-0.45, 0.45), 0, rnd.uniform(-0.45, 0.45))))))
        for i in range(1 if lite else 3):
            a = off + i * 2.1
            spots.append((c + np.array((math.cos(a), 0, math.sin(a))) * r * 0.4 - UP * h * 0.2, unit(np.array((math.cos(a + 1.5), 0.4, math.sin(a + 1.5))))))
    light = np.array([sky(p + n_ * 0.2, pads, 0.75) for p, n_ in spots])
    light = np.clip(light / np.percentile(light, 88), 0, 1)
    for (p, n_), l in zip(spots, light):
        size = (rnd.uniform(1.55, 1.95) if lite else rnd.uniform(1.10, 1.45)) * (W / 3.6) ** 0.5
        sheet(m, p, n_, (rnd.uniform(-1, 1), 0, rnd.uniform(-1, 1)), size, size, cell4(rnd.randrange(4), rnd, True), float(l), rnd.random(), normals, 0.7, 0.0 if lite else 0.14)
    return m


# ---------- Thorn bushes ----------

THORNS = {    # height, half its width, stems, how much of it is dry
    "ThornA": dict(seed=711, h=1.9, wide=1.25, stems=12, dry=0.15),
    "ThornB": dict(seed=726, h=1.3, wide=1.00, stems=11, dry=1.0),
    "ThornC": dict(seed=742, h=2.7, wide=1.45, stems=13, dry=0.05),
}


def thorn(name, lite):
    k = THORNS[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    H, W = k["h"], k["wide"]
    ball = [(np.array((0, H * 0.45, 0)), W * 0.85, H * 0.5)]
    ends = []
    for i in range(k["stems"]):
        a = i * 2.399963 + rnd.uniform(-0.3, 0.3)
        q = math.sqrt((i + 0.4) / k["stems"])
        d = np.array((math.cos(a), 0, math.sin(a)))
        end = d * W * q * 0.72 + UP * H * (0.78 - 0.44 * q ** 2) * rnd.uniform(0.8, 1.1)
        steps = 2 if lite else 4
        p = path(d * 0.07 - UP * 0.12, end, d * 0.4 + UP, steps, 0.09, rnd)
        limb(m, p, (0.020 * H / 1.9 + 0.006) * (1 - 0.7 * np.linspace(0, 1, steps + 1)), 3 if lite else 5, [min(1.0, 0.5 + 0.4 * f) for f in np.linspace(0, 1, steps + 1)], 0.0)
        ends.append((p[-1], unit(p[-1] - p[-2]), q))
        ends.append((p[len(p) // 2], unit(p[-1] - p[0] + np.array((rnd.uniform(-0.6, 0.6), 0, rnd.uniform(-0.6, 0.6)))), q * 0.7))

    def normals(q):
        return unit(unit(q - np.array((0, H * 0.25, 0))) * 0.75 + UP * 0.5)
    for p, d, q in ends:
        for j in range(1 if lite else 2):
            size = rnd.uniform(0.80, 1.05) * (W / 1.2) * (1.25 if lite else 1.0)
            along = unit(d + UP * 0.12 + np.array([rnd.uniform(-0.45, 0.45) for _ in range(3)]))
            face = unit(np.cross(along, unit(np.array((rnd.uniform(-1, 1), rnd.uniform(-0.3, 0.3), rnd.uniform(-1, 1))))))
            c = 3 if rnd.random() < k["dry"] else rnd.randrange(3)
            u0, v0 = 0.5 * (c % 2) + 0.004, 0.5 * (c // 2) + 0.004
            u = (u0, v0, u0 + 0.492, v0 + 0.492) if rnd.random() < 0.5 else (u0, v0 + 0.492, u0 + 0.492, v0)
            at = p + along * size * 0.26
            at[1] = max(at[1], size * 0.22)
            sheet(m, at, face, along, size, size, u, min(1.0, 0.42 + 0.62 * sky(at, ball, 0.5)), rnd.random(), normals, lambda s, _t: 0.2 + 0.45 * s)
    return m


# ---------- Date palms ----------

PALMS = {
    "PalmA": dict(seed=811, h=9.0, r=0.20, bend=1.3, fronds=42, long=3.3),
    "PalmB": dict(seed=829, h=6.2, r=0.21, bend=0.5, fronds=40, long=3.1),
    "PalmC": dict(seed=847, h=11.4, r=0.19, bend=2.3, fronds=42, long=3.2),
}


def palm(name, lite):
    k = PALMS[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    H = k["h"]
    way = rnd.uniform(0, math.tau)

    def bole(y):
        t = max(0.0, y) / H
        s = k["bend"] * (t ** 1.7) - 0.10 * math.sin(t * 6)
        return np.array((math.cos(way) * s, y, math.sin(way) * s))
    ys = np.concatenate([[-0.4], np.linspace(0, H, 5 if lite else 14)])
    start = len(m.v)
    limb(m, np.array([bole(y) for y in ys]), [k["r"] * (1.42 - 0.42 * min(1.0, max(0.0, y) / 0.7) + 0.22 * max(0.0, (y - H + 0.9) / 0.9)) for y in ys], 7 if lite else 12, [1.0 - 0.45 * max(0.0, (y - H + 2.2) / 2.2) for y in ys], 0.0, around=2)
    for j in range(start, len(m.v)):         # the picture goes round twice and is as tall as it is wide
        m.uv[j] = (m.uv[j][0], m.uv[j][1] * 1.7 / 0.62)
    top = bole(H)
    ball = [(top + UP * 0.35, 1.7, 1.2)]
    n = int(k["fronds"] * (0.62 if lite else 1.0))
    segs = 3 if lite else 7
    for i in range(n):
        t = i / (n - 1)                     # 0: the young ones upright in the middle, 1: the old ones that hang
        a = i * 2.399963 + rnd.uniform(-0.12, 0.12)
        d = np.array((math.cos(a), 0, math.sin(a)))
        dry = t > 0.86
        rise = math.radians(82 - 104 * t ** 0.85 + rnd.uniform(-5, 5) - (22 if dry else 0))
        L = k["long"] * rnd.uniform(0.9, 1.08) * (0.72 + 0.28 * min(1.0, t * 3)) * (0.82 if dry else 1.0)
        droop = (1.05 + 0.5 * t) * rnd.uniform(0.8, 1.2)
        half = L * 0.132 * (1.35 if lite else 1.0)
        cell = 3 if dry else rnd.randrange(3)
        num, twist = rnd.random(), rnd.uniform(-0.5, 0.5)
        p, e = top + d * 0.10 + UP * 0.10 * (1 - t), rise
        v, nn, cc, uv = [], [], [], []
        for g in range(segs + 1):
            q = g / segs
            f = d * math.cos(e) + UP * math.sin(e)
            s = np.array((-d[2], 0, d[0]))
            up = unit(np.cross(f, s) if np.cross(f, s)[1] >= 0 else np.cross(s, f))
            tw = twist * q
            s, up = s * math.cos(tw) + up * math.sin(tw), up * math.cos(tw) - s * math.sin(tw)
            light = min(1.0, 0.30 + 0.75 * sky(p + up * 0.2, ball, 0.55) * (0.55 + 0.45 * q))
            for h in (-1, 0, 1):
                o = p + s * half * h + up * half * 0.62 * abs(h)       # (its leaves stand up in a V)
                v.append(o)
                nn.append(unit(up * 0.7 + UP * 0.35 + s * h * 0.25 + d * 0.2))
                cc.append((light * (1.0 if h == 0 else 0.93), q * 0.8, num))
                uv.append((0.01 + 0.98 * q, 1 - (cell + 0.5 + 0.485 * h) * 0.25))
            p = p + f * L / segs
            e -= droop / segs * (0.45 + 1.1 * q)
        m.add(v, nn, cc, uv, [(g * 3 + h, g * 3 + h + 1, g * 3 + h + 4, g * 3 + h + 3) for g in range(segs) for h in (0, 1)], 1)
    return m


E.build = lambda name, lite: {"Acacia": acacia, "Thorn": thorn, "Palm": palm}[name[:-1]](name, lite)


def main():
    for w in [a for a in sys.argv[1:] if not a.startswith("-")] or ["leaves", "trees", "far"]:
        if w.startswith("leaves"):
            leaves(*([w.split(":")[1].split(",")] if ":" in w else []))
        elif w.startswith("preview:"):
            names = w.split(":")[1].split(",")
            E.preview(names, "/tmp/desert_trees.png", 4.5 if names[0].startswith("Thorn") else 9.0, 45)
        elif w == "trees":
            E.export(E.NAMES, "trees_desert.glb", ("bark", "leaf"), True)
        elif w == "far":
            E.far("trees_desert_far")


if __name__ == "__main__":
    main()
