"""Old stone places of the Western Crowns, carved in Blender.

  den.glb      the wolves' den: slabs of limestone fallen against the foot of the hill, dark
               underneath, moss on their backs
  barrow.glb   the Old Barrow, piece by piece: jambs, lintel and the carved door slab, the dry
               stone wings; inside, uprights (plain, ringed, written on), courses, cap stones,
               a pillar, a bier, the seal, flagstones; and what is left of the dead
  den_*.png, barrow_*.png   their sheets: colour (alpha: what is carved, or cracked) and normals

How: every stone is a distance field, bent and chipped by noise, meshed fine; Blender bakes it
on to a light model (see hart_ring.py, whose tools these are).
Run (Blender's Python module):  python wild_places.py [den barrow] [--picture]
Author: Claude (NAMAROTH).
"""
import math
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from hart_ring import bake, band, box_sd, bpy, fbm, granite, mesh_of, mix, noise, np, raster, rings, sculpt, simplify, smooth, spiral, step, strokes, subdivide, to_blender, unwrap, upright  # noqa: E402
import cv2  # noqa: E402
from scipy import ndimage  # noqa: E402

OUT = os.path.join(HERE, "../../assets/sites/crowns/")


# ---------- Shapes ----------

def turn(yaw=0.0, pitch=0.0, roll=0.0):
    c, s = math.cos(yaw), math.sin(yaw)
    Y = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    c, s = math.cos(pitch), math.sin(pitch)
    X = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    c, s = math.cos(roll), math.sin(roll)
    Z = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
    return Y @ X @ Z


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def rough(p, s, seed, big=0.07, mid=0.03, freq=1.1):
    q = p.reshape(-1, 3)
    return s + big * fbm(q, freq, 20 + seed, 3).reshape(s.shape) + mid * fbm(q, freq * 3.1, 24 + seed, 3).reshape(s.shape)


def hewn(p, w, h, d, seed, r=0.10, big=0.05, mid=0.022, taper=0.0, y0=None, lean=0.0):
    """An upright block standing on y = 0 (or y0), roughly squared."""
    y0 = 0.0 if y0 is None else y0
    f = np.clip((p[..., 1] - y0) / h, 0, 1)
    k = 1.0 - taper * f
    q = np.stack([(p[..., 0] - lean * f) / k, p[..., 1] - y0 - h / 2, p[..., 2] / (1 - taper * 0.6 * f)], -1)
    return rough(p, box_sd(q, (w / 2, h / 2, d / 2), r), seed, big, mid)


def rock(p, c, half, R, seed, r=0.35, big=0.16, mid=0.055, ledge=0.05):
    """A fallen block of bedded limestone: ledges run round it, its corners are knocked off."""
    q = (p - np.asarray(c)) @ R
    s = box_sd(q, half, min(r, min(half) * 0.9))
    flat = q.reshape(-1, 3)
    n1 = fbm(flat, 0.75, 40 + seed, 4).reshape(s.shape)
    n2 = fbm(flat, 2.6, 45 + seed, 3).reshape(s.shape)
    lay = q[..., 1] * 1.55 + 0.45 * n1 + seed * 0.37
    e = lay - np.floor(lay)
    s = s + big * n1 + mid * n2 + ledge * (step(0.0, 0.16, e) * step(1.0, 0.75, e) * -1.0 + 0.5)
    for i in range(3):          # flat breaks across the corners
        g = np.random.default_rng(seed * 10 + i).normal(0, 1, 3)
        g /= np.linalg.norm(g)
        reach = float(np.abs(g) @ np.asarray(half))
        s = np.maximum(s, q @ g - reach * 0.80 + 0.03 * n2)
    return s


def den(p):
    U = [
        ((-3.25, 0.9, -1.7), (1.45, 1.95, 2.3), turn(0.26, 0.05, -0.14)),
        ((3.05, 0.65, -1.6), (1.3, 1.75, 2.1), turn(-0.32, 0.04, 0.17)),
        ((0.2, 1.0, -5.2), (3.7, 2.3, 1.5), turn(0.06, 0, 0.04)),
        ((0.15, 2.45, -1.55), (4.0, 0.55, 2.75), turn(0.10, -0.13, 0.055)),
        ((-1.6, 3.45, -2.7), (1.9, 0.75, 1.6), turn(0.55, -0.06, 0.12)),
        ((1.9, 3.15, -3.4), (1.5, 0.75, 1.35), turn(-0.62, 0.08, -0.10)),
        ((-4.75, 0.35, 1.15), (0.95, 0.85, 0.8), turn(0.7, 0.2, 0.1)),
        ((4.35, 0.05, 1.35), (0.8, 0.62, 0.7), turn(-0.4, -0.1, 0.3)),
        ((2.75, -0.25, 2.15), (0.42, 0.42, 0.46), turn(0.9, 0.3, 0.2)),
        ((-5.7, 1.6, -2.7), (0.8, 2.3, 1.9), turn(0.12, 0.0, 0.33)),
        ((-2.9, -0.3, 2.35), (0.36, 0.36, 0.42), turn(0.2, 0.1, 0.5)),
    ]
    s = None
    for i, (c, h, R) in enumerate(U):
        d = rock(p, c, h, R, i + 1, r=0.32 if min(h) > 0.5 else 0.18, big=0.16 if min(h) > 0.5 else 0.06)
        s = d if s is None else smin(s, d, 0.05)
    # The hollow under them, high enough for a wolf and a stooping man.
    q = p - np.array([0.1, 0.42, -1.2])
    q = np.stack([q[..., 0] / (1.0 - 0.10 * np.clip(-q[..., 2], 0, 4) * 0.6), q[..., 1] - 0.10 * np.clip(q[..., 2], -3, 3), q[..., 2]], -1)
    hole = box_sd(q, (1.85, 1.28, 3.2), 0.75) + 0.10 * fbm(p.reshape(-1, 3), 1.3, 70, 3).reshape(s.shape)
    return np.maximum(s, -hole)


def wing(p):
    """Dry stone falling away from the door: courses of long blocks, each its own."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    s = np.full(x.shape, 9.0)
    r = np.random.default_rng(5)
    yy, row = -0.55, 0
    while yy < 3.3:
        h = r.uniform(0.27, 0.40)
        reach = 5.6 * (1 - max(0.0, yy + h * 0.5) / 4.6) ** 0.85 + r.uniform(-0.32, 0.30)
        xx = -0.05 + r.uniform(-0.12, 0.0)
        while xx < reach - 0.15:
            w = min(r.uniform(0.55, 1.25), reach - xx + 0.1)
            c = np.array([xx + w / 2, yy + h / 2, r.uniform(-0.05, 0.05) - 0.10 * row * 0.55])
            near = (np.abs(x - c[0]) < w) & (np.abs(y - c[1]) < h * 1.6)
            R = turn(r.uniform(-0.05, 0.05), r.uniform(-0.04, 0.04), r.uniform(-0.035, 0.035))
            q = (p[near] - c) @ R
            d = box_sd(q, (w / 2 - 0.012, h / 2 - 0.008, r.uniform(0.40, 0.50)), 0.075)
            s[near] = np.minimum(s[near], d)
            xx += w
        yy += h
        row += 1
    # rubble and earth packed behind the faces, so there are no holes through it
    top = np.interp(x, [0, 5.4], [2.9, -0.2])
    core = np.maximum.reduce([z - 0.20 + 0.175 * np.clip(y + 0.4, 0, 4), -z - 0.62, y - top, x - 5.2, -x - 0.02, -y - 0.5])
    return rough(p, np.minimum(s, core), 11, 0.022, 0.016, 1.7)


def course(p, seed):
    """Two metres of dry stone, one course high."""
    r = np.random.default_rng(seed)
    s = np.full(p.shape[:-1], 9.0)
    x = -1.0
    while x < 0.98:
        w = min(r.uniform(0.32, 0.66), 1.0 - x)
        if 1.0 - x - w < 0.2:
            w = 1.0 - x
        c = np.array([x + w / 2, 0.17 + r.uniform(-0.008, 0.008), r.uniform(-0.035, 0.035)])
        d = box_sd((p - c) @ turn(r.uniform(-0.06, 0.06), 0, r.uniform(-0.03, 0.03)), (w / 2 - 0.008, 0.165 + r.uniform(-0.02, 0.004), 0.25), 0.06)
        s = np.minimum(s, d)
        x += w
    return rough(p, s, seed, 0.02, 0.014, 1.9)


def bier(p):
    top = box_sd(p - np.array([0, 0.62, 0]), (0.58, 0.13, 1.16), 0.07)
    feet = np.minimum(box_sd(p - np.array([0, 0.26, -0.78]), (0.44, 0.30, 0.22), 0.06), box_sd(p - np.array([0, 0.26, 0.78]), (0.44, 0.30, 0.22), 0.06))
    back = box_sd(p - np.array([0.05, 0.24, 0]), (0.36, 0.27, 0.9), 0.05)
    # a hollow worn where a head lay
    dip = np.linalg.norm((p - np.array([0, 0.86, -0.82])) / (0.24, 0.17, 0.2), axis=-1) - 1
    return rough(p, np.maximum(np.minimum(np.minimum(top, feet), back), -dip * 0.15), 31, 0.022, 0.014, 1.8)


def seal(p):
    """The seal: a five-sided stone, taller than it is safe to look at."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    f = np.clip(y / 1.7, 0, 1)
    r = 0.47 - 0.13 * f
    a = np.arctan2(z, x)
    k = (a / (2 * math.pi) * 5 + 0.25) % 1.0 - 0.5
    d = np.hypot(x, z) * np.cos(k * 2 * math.pi / 5) - r
    s = np.maximum(d, np.maximum(y - 1.66 - 0.16 * np.cos(a - 0.6) * np.hypot(x, z) / 0.4, -y - 0.12))
    return rough(p, s, 51, 0.022, 0.012, 2.2)


def skull(p):
    """A man's, or near enough: it lies on y = 0 facing +z, 0.23 long."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    ell = lambda c, r: (np.linalg.norm((p - np.asarray(c)) / np.asarray(r), axis=-1) - 1) * min(r)
    s = smin(ell((0, 0.118, -0.022), (0.074, 0.080, 0.094)), ell((0, 0.105, 0.036), (0.060, 0.062, 0.056)), 0.03)
    face = box_sd(p - np.array([0, 0.062, 0.062]), (0.043, 0.050, 0.030), 0.022)
    s = smin(s, face, 0.022)
    for e in (-1, 1):
        s = smin(s, ell((e * 0.056, 0.078, 0.052), (0.014, 0.012, 0.028)), 0.012)       # cheekbones
        s = np.maximum(s, -ell((e * 0.030, 0.094, 0.090), (0.0195, 0.0175, 0.030)))     # eyes
        s = np.maximum(s, -ell((e * 0.066, 0.080, 0.010), (0.016, 0.018, 0.022)))
    s = np.maximum(s, -ell((0, 0.066, 0.096), (0.0115, 0.017, 0.020)))                  # nose
    jaw = np.maximum(box_sd(p - np.array([0, 0.019, 0.048]), (0.040, 0.017, 0.040), 0.014), -box_sd(p - np.array([0, 0.02, 0.030]), (0.024, 0.03, 0.042), 0.01))
    s = np.minimum(s, jaw)
    teeth = np.maximum(np.abs(y - 0.0335) - 0.0015, np.abs(z - 0.085) - 0.02)
    s = np.maximum(s, -np.maximum(teeth, np.abs(x) - 0.03))
    return s + 0.0012 * fbm(p.reshape(-1, 3), 30, 61, 2).reshape(s.shape)


def bone(p):
    """A long bone along x, 0.40 m, lying on y = 0."""
    x, y, z = p[..., 0], p[..., 1] - 0.026, p[..., 2] - 0.012 * np.cos(p[..., 0] * 7)
    s = np.maximum(np.hypot(y, z) - 0.0125 - 0.004 * (x / 0.18) ** 2, np.abs(x) - 0.175)
    for e in (-1, 1):
        for o in (-1, 1):
            s = smin(s, np.linalg.norm(np.stack([x - e * 0.180, y - 0.002, z - o * 0.013], -1), axis=-1) - 0.0185, 0.012)
    return s


def flag(p):
    """Three metres square of floor: worn slabs that do not quite meet."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    r = np.random.default_rng(9)
    s = y + 0.03
    for (x0, z0, x1, z1) in ((-1.5, -1.5, 0.1, -0.4), (0.1, -1.5, 1.5, -0.65), (-1.5, -0.4, -0.45, 0.75), (-0.45, -0.4, 0.62, 0.45), (0.62, -0.65, 1.5, 0.55), (-1.5, 0.75, 0.0, 1.5), (0.0, 0.45, 0.62, 1.5), (0.62, 0.55, 1.5, 1.5), (-0.45, 0.45, 0.0, 0.75), (0.1, -0.65, 0.62, -0.4)):
        c = np.array([(x0 + x1) / 2, -0.10 + r.uniform(-0.012, 0.010), (z0 + z1) / 2])
        s = np.minimum(s, box_sd((p - c) @ turn(0, r.uniform(-0.010, 0.010), r.uniform(-0.010, 0.010)), ((x1 - x0) / 2 - 0.014, 0.10, (z1 - z0) / 2 - 0.014), 0.035))
    return rough(p, s, 41, 0.012, 0.010, 1.6)


# ---------- What is cut into them ----------

def glyphs(L):
    """Several carvings laid over one another: [(line 0..1, where 0..1)] -> how deep."""
    g = 0.0
    for line, on in L:
        g = np.maximum(g, (1 - np.asarray(line, float)) * np.asarray(on, float))
    return g


def crack(u, v, path, w, seed):
    """A crack that wanders from point to point, thinning out."""
    d = np.full(len(u), 9.0)
    r = np.random.default_rng(seed)
    P = [np.asarray(path[0], float)]
    for a, b in zip(path, path[1:]):
        a, b = np.asarray(a, float), np.asarray(b, float)
        n = max(2, int(np.linalg.norm(b - a) / 0.09))
        for i in range(1, n + 1):
            P.append(a + (b - a) * i / n + (r.normal(0, 0.022, 2) if i < n else 0))
    m = len(P) - 1
    for i, (a, b) in enumerate(zip(P, P[1:])):
        t = np.clip(((u - a[0]) * (b - a)[0] + (v - a[1]) * (b - a)[1]) / max(1e-9, float((b - a) @ (b - a))), 0, 1)
        q = np.hypot(u - a[0] - t * (b - a)[0], v - a[1] - t * (b - a)[1]) / (1.0 - 0.62 * (i + t) / m)
        d = np.minimum(d, q)
    return 1 - step(w * 0.45, w, d)


def eye(x, y, s):
    """The Wardens' sign: an eye in a broken circle."""
    r, a = np.hypot(x, y), np.arctan2(y, x)
    ring_ = (np.abs(r - s) < 0.030) & ~((a > 0.55) & (a < 1.15))
    lid = np.minimum(np.abs(np.hypot(x, y + s * 0.62) - s * 0.92), np.abs(np.hypot(x, y - s * 0.62) - s * 0.92)) < 0.018
    lid &= (np.abs(x) < s * 0.70) & (np.abs(y) < s * 0.34)
    pupil = r < s * 0.16
    return (ring_ | lid | pupil) * 1.0


def stroke(x, y, pts, w):
    """1 within w of a line through pts."""
    d = np.full(len(x), 9.0)
    for a, b in zip(pts, pts[1:]):
        a, b = np.asarray(a, float), np.asarray(b, float)
        l = max(1e-9, float((b - a) @ (b - a)))
        t = np.clip(((x - a[0]) * (b - a)[0] + (y - a[1]) * (b - a)[1]) / l, 0, 1)
        d = np.minimum(d, np.hypot(x - a[0] - t * (b - a)[0], y - a[1] - t * (b - a)[1]))
    return 1 - step(w * 0.6, w, d)


def sign(which, x, y):
    """The signs of the five who swore, two hands high."""
    w = 0.030
    arc = lambda r, a0, a1, cx=0.0, cy=0.0, n=20: [(cx + r * math.cos(a0 + (a1 - a0) * i / n), cy + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]
    L = {
        "crown": [[(-0.25, -0.20), (0.25, -0.20)], [(-0.25, -0.12), (0.25, -0.12)], [(-0.25, -0.12), (-0.29, 0.20), (-0.13, 0.02), (0.0, 0.27), (0.13, 0.02), (0.29, 0.20), (0.25, -0.12)]],
        "blade": [[(0.0, -0.32), (0.0, -0.17)], [(-0.17, -0.15), (-0.08, -0.17), (0.08, -0.17), (0.17, -0.15)], [(-0.045, -0.15), (-0.045, 0.24), (0.0, 0.34), (0.045, 0.24), (0.045, -0.15)]],
        "coin": [arc(0.29, 0, math.tau, n=40), arc(0.215, 0, math.tau, n=36), [(-0.085, -0.085), (0.085, -0.085), (0.085, 0.085), (-0.085, 0.085), (-0.085, -0.085)]],
        "drum": [[(-0.22, 0.26), (0.22, 0.26)], arc(0.22, math.pi, math.tau, 0, 0.26 + 0.0, 14)[:0] or [(-0.22, 0.26), (-0.07, 0.0), (-0.18, -0.26)], [(0.22, 0.26), (0.07, 0.0), (0.18, -0.26)], [(-0.18, -0.26), (0.18, -0.26)], [(-0.12, 0.26), (0.03, 0.0), (-0.10, -0.26)], [(0.12, 0.26), (-0.03, 0.0), (0.10, -0.26)]],
        "wave": [[(-0.30 + 0.60 * i / 24, -0.20 + 0.035 * math.sin(i / 24 * math.tau * 2)) for i in range(25)], arc(0.27, math.pi * 1.02, math.pi * 0.10, 0.03, -0.12), arc(0.15, math.pi * 0.10, -math.pi * 0.95, 0.142, -0.036), arc(0.075, -math.pi * 0.95, -math.pi * 2.3, 0.07, -0.06)],
    }[which]
    g = np.zeros(len(x))
    for pts in L:
        g = np.maximum(g, stroke(x, y, pts, w))
    # a line of cup marks under it, as many as its place in the oath
    n = {"crown": 1, "blade": 2, "coin": 3, "drum": 4, "wave": 5}[which]
    for i in range(n):
        g = np.maximum(g, 1 - step(0.022, 0.032, np.hypot(x - (i - (n - 1) / 2) * 0.095, y + 0.47)))
    return g


def cut(name, v, n):
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    front = step(0.55, 0.8, n[:, 2])
    if name == "Jamb":
        return glyphs([band(x, y, 3.05, 0.16, 0.44), upright(x, y, 0.0, 0.15, 0.75, 2.7)]) * front
    if name == "Lintel":
        zig = np.abs(y - 0.52 - 0.20 * (np.abs(((x / 0.62) % 1.0) - 0.5) * 4 - 1)) < 0.026
        away = np.abs(x) > 0.66
        return np.maximum(eye(x, y - 0.52, 0.36), zig * away * (np.abs(x) < 2.55)) * front
    if name == "Door":
        P = [spiral(x + 0.62, y - 1.95, 0.56, 3.4), spiral(-(x - 0.62), y - 1.95, 0.56, 3.4), spiral(x - 0.02, y - 1.02, 0.52, 3.2), band(x, y, 0.28, 0.13, 1.38), band(x, y, 2.78, 0.12, 1.38)]
        g = glyphs(P) * 0.75
        g = np.maximum(g, crack(x, y, [(0.42, 3.05), (0.20, 2.45), (0.36, 1.75), (0.10, 1.25), (0.30, 0.62), (0.16, 0.0)], 0.036, 9))
        g = np.maximum(g, crack(x, y, [(0.36, 1.75), (0.85, 1.45), (1.30, 1.55)], 0.022, 4))
        g = np.maximum(g, crack(x, y, [(0.10, 1.25), (-0.45, 1.05), (-0.95, 0.70), (-1.35, 0.75)], 0.022, 6))
        return g * front
    if name.startswith("Sign"):
        return sign(name[4:].lower(), x, y - 0.98) * front
    if name == "FlagCracked":
        up = step(0.6, 0.85, n[:, 1])
        g = crack(x, z, [(-1.42, 0.12), (-0.8, -0.10), (-0.2, 0.16), (0.35, -0.12), (0.9, 0.10), (1.42, -0.06)], 0.060, 12)
        for path, w, k in (([(-0.8, -0.10), (-0.95, -0.55), (-0.7, -0.95)], 0.034, 3), ([(-0.2, 0.16), (-0.32, 0.55), (-0.05, 0.85)], 0.034, 5), ([(0.35, -0.12), (0.50, -0.50), (0.32, -0.80)], 0.036, 7), ([(0.9, 0.10), (0.78, 0.48), (1.02, 0.80)], 0.030, 8), ([(-0.95, -0.55), (-1.3, -0.62)], 0.022, 2)):
            g = np.maximum(g, crack(x, z, path, w, k))
        return g * up
    if name == "OrthoB":
        return glyphs([rings(x, y, -0.18, 1.78, 0.30), rings(x, y, 0.24, 1.26, 0.22), rings(x, y, -0.16, 0.80, 0.18)]) * front
    if name == "OrthoC":
        return glyphs([strokes(x, y, -0.32, 0.5, 2.2, 7), strokes(x, y, 0.30, 0.8, 2.3, 12), spiral(x - 0.02, y - 1.5, 0.22)]) * front
    if name == "Pillar":
        out = np.zeros(len(x))
        for nx, nz in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            side = step(0.6, 0.85, n[:, 0] * nx + n[:, 2] * nz)
            u = x * nz - z * nx
            out = np.maximum(out, glyphs([band(u, y, 2.55, 0.14, 0.29), band(u, y, 1.0, 0.10, 0.29)]) * side)
        return out
    if name == "Bier":
        side = step(0.6, 0.85, np.abs(n[:, 0]))
        return glyphs([band(z, y, 0.62, 0.085, 1.02)]) * side
    if name == "Seal":      # cracked from head to foot, and a sign on every side
        a = np.arctan2(z, x)
        u = a * 0.42
        g = np.zeros(len(x))
        for path, w in (([(-0.35, 1.72), (-0.18, 1.2), (-0.42, 0.75), (-0.2, 0.3), (-0.3, -0.1)], 0.040), ([(-0.18, 1.2), (0.25, 0.98), (0.55, 1.1), (0.8, 0.85)], 0.026), ([(-0.42, 0.75), (-0.85, 0.6), (-1.1, 0.72)], 0.024), ([(0.55, 1.1), (0.7, 1.5)], 0.018), ([(-0.2, 0.3), (0.3, 0.2), (0.6, 0.35)], 0.022), ([(0.95, 1.7), (1.05, 1.1), (0.9, 0.55), (1.1, 0.0)], 0.028)):
            g = np.maximum(g, crack(u, y, path, w, int(abs(path[0][0]) * 100) + 3))
        return g
    return np.zeros(len(x))


# ---------- Colour ----------

def limestone(p, n, ao, seed):
    """Warm grey, bedded, streaked where water runs, mossed on its back; black in the hollow."""
    base = mix(np.array([0.36, 0.335, 0.285]), np.array([0.56, 0.525, 0.455]), step(-0.5, 0.55, fbm(p, 0.9, seed, 4)))
    lay = fbm(p * (0.25, 2.6, 0.25), 1.0, seed + 3, 3)
    base = mix(base, base * np.array([0.74, 0.70, 0.66]), step(0.05, 0.5, lay) * 0.7)
    fl = noise(p, 42, seed + 5)
    base = base * (0.80 + 0.40 * fl)[:, None]
    wet = step(0.0, 0.6, fbm(p * (2.4, 0.22, 2.4), 1.3, seed + 7, 3)) * step(0.55, 0.1, np.abs(n[:, 1]))
    base = mix(base, base * np.array([0.46, 0.45, 0.42]), wet * 0.75)
    li = step(0.25, 0.42, fbm(p, 2.6, seed + 9, 4)) * step(0.35, 0.6, noise(p, 13, seed + 10))
    base = mix(base, np.array([0.66, 0.655, 0.56]) * (0.8 + 0.4 * fl)[:, None], li * 0.55)
    li2 = step(0.40, 0.55, fbm(p, 3.1, seed + 12, 3)) * step(0.4, 0.7, noise(p, 17, seed + 13))
    base = mix(base, np.array([0.60, 0.42, 0.16]) * (0.75 + 0.5 * fl)[:, None], li2 * 0.5)
    moss = step(0.25, 0.80, n[:, 1] + 0.50 * fbm(p, 1.5, seed + 15, 3)) + step(0.9, 0.0, p[:, 1] + 0.45 * fbm(p, 1.2, seed + 16, 3)) * 0.7
    moss = np.clip(moss, 0, 1) * step(0.22, 0.50, noise(p, 7, seed + 17) + 0.25)
    hole = step(-0.4, -2.6, p[:, 2]) * step(2.1, 1.7, np.abs(p[:, 0])) * step(1.95, 1.7, p[:, 1])
    moss *= 1 - hole
    base = mix(base, mix(np.array([0.105, 0.145, 0.040]), np.array([0.235, 0.290, 0.080]), noise(p, 26, seed + 18)), moss * 0.92)
    base = base * (1 - 0.88 * hole)[:, None]
    return base * (0.38 + 0.62 * np.clip(ao * 1.15, 0, 1))[:, None], moss


def bones(p, ao, seed):
    c = mix(np.array([0.50, 0.42, 0.29]), np.array([0.74, 0.68, 0.54]), step(-0.4, 0.5, fbm(p, 14, seed, 3)))
    c = mix(c, np.array([0.28, 0.20, 0.12]), step(0.75, 0.35, ao) * 0.8)
    return c * (0.35 + 0.65 * ao)[:, None], np.zeros(len(p))


def sheltered(p, n, ao, groove, seed):
    """The barrow's inside: the same granite, with no rain, no moss, and two thousand years of dust and soot."""
    c, _ = granite(p + (0, 6.0, 0), n * (1, 0.0, 1), ao, groove, seed)
    dust = step(0.35, 0.9, n[:, 1]) * (0.5 + 0.5 * noise(p, 5, seed + 21))
    c = mix(c * np.array([0.92, 0.88, 0.84]), np.array([0.40, 0.35, 0.28]), dust * 0.55)
    return c, np.zeros(len(p))


# ---------- Together ----------

def fine(spec, t0):
    name, fn, lo, hi, vox, tris, twice = spec[:7]
    v, f = mesh_of(fn, lo, hi, vox)
    for _ in range(twice):
        v, f = subdivide(v, f)
    v = smooth(v, f, 1)
    n = sculpt.normals(v, f)
    g = cut(name, v, n)
    size = max(np.array(hi) - np.array(lo))
    deep = 0.0 if size < 0.6 else (0.034 if name == "Seal" else 0.026)
    k = min(1.0, vox / 0.03)
    d = (0.010 * fbm(v, 9, 30, 4) + 0.006 * fbm(v, 34, 34, 3)) * (0.12 if size < 0.6 else k) - deep * g * (0.6 + 0.4 * step(-0.3, 0.3, fbm(v, 2.2, 70, 3)))
    if name == "Den":
        d = 0.030 * fbm(v, 4.5, 30, 4) + 0.012 * fbm(v, 19, 34, 3)
    hv = v + n * d[:, None]
    lv, lf = simplify(hv, f, tris)
    keep = spec[7] if len(spec) > 7 else None
    if keep:        # sides that nobody will ever see
        c = lv[lf]
        fn_ = np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0])
        fn_ /= np.maximum(np.linalg.norm(fn_, axis=1, keepdims=True), 1e-9)
        lf = lf[keep(c.mean(1), fn_)]
        use = np.unique(lf)
        back = np.zeros(len(lv), int)
        back[use] = np.arange(len(use))
        lv, lf = lv[use], back[lf]
    print("%s: %d fine points, %d triangles, %.0f s" % (name, len(hv), len(lf), time.time() - t0), flush=True)
    return dict(name=name, hv=hv, hf=f, lv=lv, lf=lf, groove=g)


def mural(w=1024, h=512):
    """Five figures, hands raised round a small light, in earth colours on old lime plaster."""
    img = np.full((h, w, 3), (150, 176, 188), np.uint8)       # (cv2: blue first)
    def P(pts):
        return np.array([[int(x * 8), int(y * 8)] for x, y in pts], np.int32)
    blob = lambda pts, c: cv2.fillPoly(img, [P(pts)], c, cv2.LINE_AA, 3)
    line = lambda pts, c, t: cv2.polylines(img, [P(pts)], False, c, t, cv2.LINE_AA, 3)
    for y in (26, h - 40):      # borders: a running wave above, chevrons below
        line([(x, y + 9 * math.sin(x / 15.0)) for x in range(0, w + 8, 4)] if y < 99 else [(x, y + (14 if (x // 24) % 2 else -8)) for x in range(0, w + 24, 24)], (38, 58, 118), 7)
    line([(0, h - 14), (w, h - 14)], (30, 34, 40), 5)
    cx, cy = w / 2, 150
    for k in range(18):         # the light and its rays
        a = k / 18 * math.tau
        line([(cx + math.cos(a) * 34, cy + math.sin(a) * 34), (cx + math.cos(a) * (56 + 10 * (k % 2)), cy + math.sin(a) * (56 + 10 * (k % 2)))], (40, 130, 205), 5)
    cv2.circle(img, (int(cx * 8), int(cy * 8)), 24 * 8, (52, 160, 226), -1, cv2.LINE_AA, 3)
    cols = [(34, 42, 124), (98, 70, 44), (30, 112, 168), (32, 60, 92), (104, 92, 40)]
    for k in range(5):
        x = w * (0.13 + 0.185 * k)
        c = cols[k]
        s = 1.0 + 0.05 * math.sin(k * 2.2)
        base = h - 64
        turn_ = (cx - x) / w
        blob([(x - 34 * s, base), (x + 34 * s, base), (x + 22 * s, base - 120 * s), (x + 27 * s, base - 178 * s), (x - 27 * s, base - 178 * s), (x - 22 * s, base - 120 * s)], c)
        cv2.circle(img, (int((x + turn_ * 14) * 8), int((base - 206 * s) * 8)), int(21 * s * 8), c, -1, cv2.LINE_AA, 3)
        for e in (-1, 1):       # both hands up, towards the light
            hand = (x + e * 46 * s + turn_ * 46, base - (262 + 12 * math.cos(k * 1.3 + e)) * s)
            line([(x + e * 24 * s, base - 170 * s), (x + e * 48 * s, base - 206 * s), hand], c, 13)
            for f in range(-1, 2):
                line([hand, (hand[0] + f * 7 + turn_ * 6, hand[1] - 14)], c, 4)
        q = {0: [(-15, 0), (-17, -20), (-7, -10), (0, -23), (7, -10), (17, -20), (15, 0)], 1: [(0, 4), (0, -30)], 2: [(math.cos(i) * 11, -12 + math.sin(i) * 11) for i in np.linspace(0, math.tau, 14)], 3: [(-10, -22), (10, -22), (-8, 0), (8, 0), (-10, -22)], 4: [(-16, -8), (-8, -18), (0, -8), (8, -18), (16, -8)]}[k]
        line([(x + a, base - 74 * s + b) for a, b in q], (150, 176, 188), 5)     # each one's sign, on the breast
        line([(x - 36 * s, base - 26), (x + 36 * s, base - 26)], (150, 176, 188), 3)
    f = img.astype(np.float32) / 255.0
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    p = np.stack([xx.ravel() / 128, np.zeros(w * h, np.float32), yy.ravel() / 128], 1)
    n1, n2, n3 = (fbm(p, q, 400 + i, 4).reshape(h, w).astype(np.float32) for i, q in enumerate((0.8, 2.4, 9.0)))
    # brushed on by hand, so its edges wander; and it has been there two thousand years
    f = cv2.remap(f, xx + 5 * n2 + 2 * n3, yy + 5 * n1 + 2 * n3, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
    f *= (0.80 + 0.24 * n1 + 0.16 * n3)[..., None]
    soot = step(0.55, 1.0, yy / h) * 0.35 + step(0.2, 0.7, n1 + 0.4 * n2) * 0.35
    f *= (1 - soot * 0.55)[..., None]
    gone = step(0.30, 0.36, n2 * 0.7 + n1 * 0.5 + 0.18 * n3 + 0.30 * step(0.9, 1.0, np.abs(xx / w * 2 - 1)) + 0.25 * step(0.86, 1.0, np.abs(yy / h * 2 - 1)))
    a = 1 - gone
    lip = np.clip(cv2.GaussianBlur(a, (0, 0), 3) - a, 0, 1)
    f *= (1 - 0.8 * np.clip(cv2.GaussianBlur(1 - a, (0, 0), 2.5), 0, 1) * a)[..., None]
    cv2.imwrite(OUT + "barrow_mural.png", (np.dstack([np.clip(f, 0, 1), a]) * 255 + 0.5).astype(np.uint8))


def build(out, specs, size, paint, ao, cage, mirrored=()):
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    made, x = [], 0.0
    for s in specs:
        k = fine(s, t0)
        w = k["hv"][:, 0].max() - k["hv"][:, 0].min()
        k["at"] = x - k["hv"][:, 0].min()
        x += w + 1.5
        made.append(k)
    maps = unwrap([(k["lv"], k["lf"]) for k in made], size, 5)
    off = np.cumsum([0] + [len(k["hv"]) for k in made])
    HV = np.concatenate([k["hv"] + (k["at"], 0, 0) for k in made])
    HF = np.concatenate([k["hf"] + o for k, o in zip(made, off)])
    G = np.concatenate([k["groove"] for k in made])
    hi = to_blender("high", HV, HF, {"Col": np.ones((len(HV), 3)), "Glow": np.repeat(G[:, None], 3, 1)})
    LV, LF, UV = [], [], []
    o = 0
    for k, (vm, lf, uv) in zip(made, maps):
        k["v"], k["f"], k["uv"] = k["lv"][vm], lf, uv
        k["n"] = sculpt.normals(k["lv"], k["lf"])[vm]
        LV.append(k["v"] + (k["at"], 0, 0))
        LF.append(lf + o)
        UV.append(uv)
        o += len(vm)
    LV, LF, UV = map(np.concatenate, (LV, LF, UV))
    keep = "/tmp/%s_bake.npz" % out
    if "--again" in sys.argv and os.path.exists(keep):
        z = np.load(keep)
        shade, nrm, gl = z["shade"], z["nrm"], z["gl"]
    else:
        shade, nrm, gl = bake(hi, LV, LF, UV, size, ao=ao, cage=cage, glow_size=size)
        np.savez(keep, shade=shade, nrm=nrm, gl=gl)
    print("baked, %.0f s" % (time.time() - t0), flush=True)
    img = np.zeros((size, size, 3), np.float32)
    has_all = np.zeros((size, size), bool)
    for i, k in enumerate(made):
        tid, bary = raster.uvfill(k["uv"], k["f"], size)
        has = tid >= 0
        P = np.einsum("nk,nkj->nj", bary[has], k["v"][k["f"][tid[has]]])
        N = np.einsum("nk,nkj->nj", bary[has], k["n"][k["f"][tid[has]]])
        img[has], moss = paint(k["name"], P, N, shade[has][:, 0], gl[has][:, 0], i)
        gl[has] *= (1 - 0.5 * moss)[:, None]
        has_all |= has
    _, ix = ndimage.distance_transform_edt(~has_all, return_indices=True)
    img, nrm, gl = img[ix[0], ix[1]], nrm[ix[0], ix[1]], gl[ix[0], ix[1]]
    a = np.clip(cv2.GaussianBlur(gl[..., 0], (0, 0), 0.8), 0, 1)
    cv2.imwrite(OUT + out + "_albedo.png", (np.dstack([np.clip(img, 0, 1)[..., ::-1], a]) * 255 + 0.5).astype(np.uint8))
    cv2.imwrite(OUT + out + "_normal.png", (np.clip(nrm, 0, 1)[..., ::-1] * 255 + 0.5).astype(np.uint8))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new(out)
    total = 0
    for k in made:
        for name, m in [(k["name"], 1.0)] + ([(k["name"] + "R", -1.0)] if k["name"] in mirrored else []):
            v, n, f = k["v"] * (m, 1, 1), k["n"] * (m, 1, 1), k["f"] if m > 0 else k["f"][:, ::-1]
            ob = to_blender(name, v, f)
            u = ob.data.uv_layers.new(name="UVMap")
            q = k["uv"][f.ravel()].copy()
            q[:, 1] = 1 - q[:, 1]
            u.data.foreach_set("uv", q.astype(np.float32).ravel())
            n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
            ob.data.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1).astype(np.float32).tolist())
            ob.data.materials.append(mat)
            ob.select_set(True)
            total += len(f)
    bpy.ops.export_scene.gltf(filepath=OUT + out + ".glb", export_format="GLB", use_selection=True, export_yup=True, export_materials="EXPORT", export_image_format="NONE", export_tangents=False)
    print("%s.glb: %d triangles, %d KB, %.0f s" % (out, total, os.path.getsize(OUT + out + ".glb") // 1024, time.time() - t0), flush=True)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("-")] or ["den", "barrow"]
    os.makedirs(OUT, exist_ok=True)
    if "den" in want:
        seen = lambda c, n: ~((c[:, 1] < -0.55) & (n[:, 1] < 0.2)) & (c[:, 1] > -0.95)
        build("den", [("Den", den, (-7.6, -1.1, -7.4), (6.0, 5.0, 3.4), 0.075, 8600, 1, seen)], 2048,
              lambda name, P, N, ao, g, i: limestone(P, N, ao, 200), 0.9, 0.12)
    if "barrow" in want:
        front = lambda c, n: n[:, 2] > -0.75         # what stands against a wall
        under = lambda c, n: n[:, 1] < 0.8           # what lies on top of them
        S = [
            ("Jamb", lambda p: hewn(p, 1.05, 4.0, 1.1, 1, 0.16, 0.07, 0.03, taper=0.12, y0=-0.4), (-0.8, -0.6, -0.8), (0.8, 3.8, 0.8), 0.030, 520, 1, lambda c, n: c[:, 1] > -0.32),
            ("Lintel", lambda p: rough(p, box_sd(np.stack([p[..., 0], p[..., 1] - 0.52 + 0.012 * p[..., 0] ** 2, p[..., 2]], -1), (2.85, 0.50, 0.70), 0.15), 3, 0.075, 0.03), (-3.1, -0.25, -0.95), (3.1, 1.3, 0.95), 0.036, 760, 1),
            ("Door", lambda p: hewn(p, 3.1, 3.05, 0.40, 5, 0.11, 0.035, 0.018), (-1.75, -0.2, -0.4), (1.75, 3.25, 0.4), 0.030, 520, 1),
            ("Wing", wing, (-0.3, -0.75, -0.9), (5.9, 3.6, 0.75), 0.036, 2300, 1, front),
            ("OrthoA", lambda p: hewn(p, 1.36, 2.50, 0.40, 7, 0.12, 0.06, 0.028, taper=0.10), (-0.85, -0.15, -0.4), (0.85, 2.7, 0.4), 0.030, 240, 1, front),
            ("OrthoB", lambda p: hewn(p, 1.18, 2.36, 0.38, 9, 0.12, 0.05, 0.024, taper=0.16), (-0.75, -0.15, -0.4), (0.75, 2.6, 0.4), 0.028, 240, 1, front),
            ("OrthoC", lambda p: hewn(p, 1.48, 2.62, 0.42, 13, 0.13, 0.055, 0.024, taper=0.06, lean=0.05), (-0.95, -0.15, -0.4), (0.95, 2.85, 0.4), 0.030, 260, 1, front),
            ("CourseA", lambda p: course(p, 3), (-1.08, -0.05, -0.36), (1.08, 0.42, 0.36), 0.020, 240, 0, lambda c, n: (n[:, 2] > -0.6)),
            ("CourseB", lambda p: course(p, 8), (-1.08, -0.05, -0.36), (1.08, 0.42, 0.36), 0.020, 240, 0, lambda c, n: (n[:, 2] > -0.6)),
            ("CapA", lambda p: rough(p, box_sd(p, (2.0, 0.20, 0.74), 0.10), 15, 0.07, 0.03), (-2.2, -0.4, -1.0), (2.2, 0.4, 1.0), 0.032, 230, 1, under),
            ("CapB", lambda p: rough(p, box_sd(p @ turn(0.03, 0, 0.012), (2.0, 0.23, 0.66), 0.12), 17, 0.08, 0.03), (-2.2, -0.45, -1.0), (2.2, 0.45, 1.0), 0.032, 230, 1, under),
            ("Pillar", lambda p: hewn(p, 0.74, 4.0, 0.70, 19, 0.12, 0.05, 0.024, taper=0.10), (-0.6, -0.15, -0.6), (0.6, 4.2, 0.6), 0.030, 460, 1),
            ("Bier", bier, (-0.75, -0.12, -1.3), (0.75, 0.9, 1.3), 0.026, 480, 1, lambda c, n: c[:, 1] > 0.0),
            ("Seal", seal, (-0.65, -0.2, -0.65), (0.65, 1.95, 0.65), 0.020, 620, 1),
            ("Flag", flag, (-1.5, -0.16, -1.5), (1.5, 0.08, 1.5), 0.026, 240, 0, lambda c, n: (n[:, 1] > 0.2) & (c[:, 1] > -0.08)),
            ("FlagCracked", flag, (-1.5, -0.16, -1.5), (1.5, 0.08, 1.5), 0.020, 260, 1, lambda c, n: (n[:, 1] > 0.2) & (c[:, 1] > -0.08)),
            *[("Sign" + k, (lambda sd, le: lambda p: hewn(p, 0.92, 1.62, 0.36, sd, 0.12, 0.045, 0.02, taper=0.14, lean=le))(sd, le), (-0.6, -0.15, -0.35), (0.6, 1.85, 0.35), 0.022, 240, 1, lambda c, n: (n[:, 1] > -0.8) & (c[:, 1] > -0.02)) for k, sd, le in (("Crown", 71, 0.03), ("Blade", 73, -0.02), ("Coin", 75, 0.0), ("Drum", 77, 0.02), ("Wave", 79, -0.03))],
            ("Skull", skull, (-0.10, -0.012, -0.135), (0.10, 0.22, 0.125), 0.0042, 420, 0),
            ("Bone", bone, (-0.22, -0.01, -0.06), (0.22, 0.07, 0.07), 0.0042, 110, 0),
        ]
        outside = ("Jamb", "Lintel", "Door", "Wing")

        def paint(name, P, N, ao, g, i):
            if name in ("Skull", "Bone"):
                return bones(P, ao, 300)
            if name in outside:
                return granite(P + (i * 9.0, 0, 0), N, ao, g, 210)
            return sheltered(P + (i * 9.0, 0, 0), N, ao, g, 240)
        mural()
        build("barrow", S, 2048, paint, 0.35, 0.05, mirrored=("Wing",))


if __name__ == "__main__":
    main()
