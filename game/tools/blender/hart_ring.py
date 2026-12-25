"""The Hart's Ring: three carved standing stones, the pieces each of them breaks into, and
the round floor in the middle with a place for each of the five oaths.

How: each stone is a rounded slab bent and chipped by noise (a distance field), cut fine,
then carved: braids, spirals and strokes a hand and a half wide. Blender bakes that onto light
models that share one sheet. The carving itself is kept as a mask, so it can light up.
The pieces are cut out of the finished light model along an uneven break, so put back together
they are the stone again, to the last corner; the broken faces share one patch of raw granite.

Run (Blender's Python module):  python hart_ring.py [--picture]
Writes assets/sites/crowns/hart_ring.glb (nodes StoneA, StoneA_0 (the stump), StoneA_1 .. for
A, B and C; Rubble; Floor) and hart_ring_albedo.png (alpha: the carving), hart_ring_normal.png.
Author: Claude (NAMAROTH).
"""
import math
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "../../../tools/creatures/crowns"), os.path.join(HERE, "../../../tools/creatures/refmodel")]
from carve import bake, bpy, braid, fbm, linear, mix, noise, np, picture, spiral, step, subdivide, smooth, to_blender, unwrap  # noqa: E402
import cv2  # noqa: E402
import raster  # noqa: E402
import sculpt  # noqa: E402
from scipy import ndimage  # noqa: E402
from skimage import measure  # noqa: E402

OUT = os.path.join(HERE, "../../assets/sites/crowns/")
SIZE = 2048
VOX = 0.030


def box_sd(p, half, r):
    q = np.abs(p) - (np.asarray(half) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def slab(p, w, h, d, seed, lean=0.0, top=0.0):
    """A menhir: wide at the foot, a slanting head, faces that were never quite flat."""
    x, y, z = p[..., 0].copy(), p[..., 1], p[..., 2].copy()
    f = np.clip(y / h, 0, 1)
    x = x - lean * f ** 2
    k = 1.06 - 0.34 * f ** 1.6 + 0.05 * np.sin(f * 7.0 + seed)
    q = np.stack([x / k, y - h / 2, z / (1.05 - 0.22 * f)], -1)
    s = box_sd(q, (w / 2, h / 2 + 0.25, d / 2), 0.13)
    s = np.maximum(s, y - (h - 0.18) - top * x + 0.25 * (x / w) ** 2)
    flat = p.reshape(-1, 3)
    big = fbm(flat, 1.1, 20 + seed, 3).reshape(s.shape)
    mid = fbm(flat, 3.3, 24 + seed, 3).reshape(s.shape)
    return s + 0.085 * big + 0.030 * mid


def mesh_of(fn, lo, hi, vox=VOX):
    lo, hi = np.array(lo, float), np.array(hi, float)
    n = np.ceil((hi - lo) / vox).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * vox for i in range(3)]
    p = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    v, f, _, _ = measure.marching_cubes(fn(p), 0.0, spacing=(vox,) * 3)
    v = v + lo
    v = smooth(v, f, 2)
    n_ = sculpt.normals(v, f)
    c = (n_ * (v - v.mean(0))).sum(1).mean()
    if c < 0:
        f = f[:, ::-1]
    return v, f


# ---------- What is carved on them: (x, y) on the face -> height of the relief 0..1, and where it applies ----------

def band(x, y, y0, half, w):
    return braid(x / 0.42 + 0.25, (y - y0) / half), (np.abs(y - y0) < half) * step(w, w - 0.06, np.abs(x))


def upright(x, y, x0, half, y0, y1):
    return braid(y / 0.46, (x - x0) / half), (np.abs(x - x0) < half) * step(y0, y0 + 0.05, y) * step(y1, y1 - 0.05, y)


def strokes(x, y, x0, y0, y1, seed):
    """Old writing: strokes across an edge line, in groups."""
    r = np.random.default_rng(seed)
    out = 1 - np.exp(-((x - x0) / 0.016) ** 2) * (y > y0) * (y < y1)
    yy = y0 + 0.08
    while yy < y1 - 0.1:
        side, count = r.integers(3), r.integers(1, 6)
        for _ in range(count):
            a = {0: (0.0, 0.15), 1: (-0.15, 0.0), 2: (-0.13, 0.13)}[int(side)]
            t = np.clip((x - x0 - a[0]) / (a[1] - a[0]), 0, 1)
            d = np.hypot(x - x0 - (a[0] + (a[1] - a[0]) * t), y - (yy + (0.05 * (t - 0.5) if side == 2 else 0)))
            out = np.minimum(out, step(0.010, 0.024, d))
            yy += 0.052
        yy += 0.10
    return out, (np.abs(x - x0) < 0.2) * (y > y0 - 0.04) * (y < y1 + 0.04)


def rings(x, y, cx, cy, r):
    d = np.hypot(x - cx, y - cy)
    k = step(0.10, 0.26, np.abs(((d / r * 3.0) % 1.0) - 0.5) * 2)
    k = np.where(np.abs(np.arctan2(x - cx, -(y - cy))) < 0.10, 0.0, k)      # a channel running out of the cup
    return k, (d < r) * 1.0


def carving(kind, x, y):
    if kind == "A":
        P = [spiral(x + 0.24, y - 3.42, 0.30), spiral(-(x - 0.24), y - 3.30, 0.28), band(x, y, 2.62, 0.17, 0.62), rings(x, y, 0.02, 1.86, 0.34)]
    elif kind == "B":
        P = [upright(x, y, 0.04, 0.17, 1.35, 3.62), rings(x, y, 0.10, 4.10, 0.27)]
    elif kind == "C":
        a = [math.radians(q) for q in (90, 210, 330)]
        P = [spiral(x - 0.33 * math.cos(q), y - 2.42 - 0.33 * math.sin(q), 0.31, 2.2) for q in a] + [strokes(x, y, -0.62, 1.0, 3.2, 4)]
    else:
        return np.ones(len(x)), np.zeros(len(x))
    line, on = np.ones(len(x)), np.zeros(len(x))
    for l, w in P:
        w = np.asarray(w, float)
        line = np.where(w > on, l, line)
        on = np.maximum(on, w)
    return line, on


def floor_height(x, z):
    """The round floor: worn flags in three rings, five cups round a sixth, a braid near the edge."""
    r, a = np.hypot(x, z), np.arctan2(z, x)
    R = 3.35
    edge = R + 0.05 * np.sin(a * 5 + 1) + 0.04 * np.sin(a * 11)
    p = np.stack([x, np.zeros_like(x), z], 1)
    h = 0.34 + 0.022 * fbm(p, 0.8, 90, 3)
    joints = np.ones(len(x))
    for r0 in (1.12, 2.18):
        joints = np.minimum(joints, step(0.012, 0.040, np.abs(r - r0 - 0.02 * np.sin(a * 7 + r0))))
    ring = np.where(r < 1.12, 0, np.where(r < 2.18, 1, 2))
    for k, n, off in ((1, 8, 0.2), (2, 13, 0.45)):
        w = np.abs(((a / (2 * math.pi) * n + off + 0.03 * np.sin(r * 9)) % 1.0) - 0.5) / n * 2 * math.pi * r
        joints = np.where(ring == k, np.minimum(joints, step(0.010, 0.036, np.abs(w))), joints)
        tilt = noise(np.stack([np.floor(a / (2 * math.pi) * n + off + 0.5) * 3.7, np.full(len(x), k * 5.1), np.zeros(len(x))], 1), 1.0, 91) - 0.5
        h = np.where(ring == k, h + 0.07 * tilt, h)
    line, on = np.ones(len(x)), np.zeros(len(x))
    d = np.abs(r - 2.78)
    on = np.maximum(on, (d < 0.17) * 1.0)
    line = np.where(d < 0.17, braid(a / (2 * math.pi) * 40, (r - 2.78) / 0.17), line)
    for i in range(5):
        q = math.radians(90 + 72 * i)
        l, w = rings(x, z, 0.66 * math.cos(q), 0.66 * math.sin(q), 0.26)
        line, on = np.where(w > 0, l, line), np.maximum(on, w)
        cup = np.hypot(x - 0.66 * math.cos(q), z - 0.66 * math.sin(q))
        h -= 0.05 * (1 - step(0.05, 0.12, cup))
    h -= 0.045 * (1 - joints)
    h -= 0.30 * step(edge - 0.16, edge + 0.02, r) ** 2
    return h, line, on, joints, r < edge + 0.06


# ---------- Colour ----------

def granite(p, n, ao, groove, seed, flat=0.0):
    """Grey stone with flecks and lichen, moss where rain lies and at the foot, dirt in the carving.
    flat = 1: a floor people have walked on, where moss only fills the joints and a few corners."""
    base = mix(np.array([0.33, 0.33, 0.315]), np.array([0.47, 0.455, 0.42]), step(-0.5, 0.6, fbm(p, 1.6, seed, 4)))
    fleck = noise(p, 60, seed + 5)
    base = base * (0.82 + 0.36 * fleck)[:, None]
    streak = step(0.1, 0.7, fbm(p * (3.0, 0.35, 3.0), 2.2, seed + 7, 3))
    base = mix(base, base * np.array([0.60, 0.61, 0.60]), streak * 0.7 * step(0.6, 0.1, np.abs(n[:, 1])))
    li = step(0.30, 0.46, fbm(p, 3.4, seed + 9, 4)) * step(0.35, 0.6, noise(p, 17, seed + 10))
    base = mix(base, np.array([0.60, 0.61, 0.50]) * (0.8 + 0.4 * fleck)[:, None], li * 0.75)
    li2 = step(0.42, 0.55, fbm(p, 4.4, seed + 12, 3)) * step(0.4, 0.7, noise(p, 21, seed + 13))
    base = mix(base, np.array([0.58, 0.41, 0.17]) * (0.75 + 0.5 * fleck)[:, None], li2 * 0.6)
    patch = fbm(p, 2.6, seed + 15, 3)
    if flat:
        moss = step(0.78, 0.45, ao) * 0.9 + step(0.20, 0.60, fbm(p, 0.9, seed + 15, 4) + 0.25 * step(1.8, 3.2, np.hypot(p[:, 0] - 9, p[:, 2] - 9)))
    else:
        moss = step(0.15, 0.75, n[:, 1] + 0.55 * patch) + step(1.15, 0.0, p[:, 1] + 0.5 * fbm(p, 1.7, seed + 16, 3)) * 0.8
    moss = np.clip(moss, 0, 1) * step(0.25, 0.55, noise(p, 9, seed + 17) + 0.25)
    base = mix(base, mix(np.array([0.13, 0.17, 0.055]), np.array([0.27, 0.32, 0.10]), noise(p, 34, seed + 18)), moss * 0.88)
    base = mix(base, np.array([0.12, 0.115, 0.095]), groove * 0.62)
    return base * (0.45 + 0.55 * np.clip(ao * 1.15, 0, 1))[:, None], moss


def simplify(v, f, n):
    import pyfqmr
    s = pyfqmr.Simplify()
    s.setMesh(v, f)
    s.simplify_mesh(target_count=n, aggressiveness=6, preserve_border=False, verbose=False)
    a, b, _ = s.getMesh()
    return np.asarray(a, float), np.asarray(b, np.int64)


def clip(P, A, g):
    """Triangles (corner points P, everything else at the corners A) cut where g = 0: the part
    with g < 0, and the edges of the cut, (from, to) in the order the kept side has them."""
    out_p, out_a, edge = [], [], []
    for p, a, q in zip(P, A, g):
        n = (q < 0).sum()
        if n == 3:
            out_p.append(p)
            out_a.append(a)
        if n in (0, 3):
            continue
        poly_p, poly_a, new = [], [], []
        for i in range(3):
            j = (i + 1) % 3
            if q[i] < 0:
                poly_p.append(p[i])
                poly_a.append(a[i])
            if (q[i] < 0) != (q[j] < 0):
                t = q[i] / (q[i] - q[j])
                if q[i] >= 0:           # the same point whichever way the edge is walked
                    t = 1 - q[j] / (q[j] - q[i])
                poly_p.append(p[i] + (p[j] - p[i]) * t)
                poly_a.append(a[i] + (a[j] - a[i]) * t)
                new.append((len(poly_p) - 1, q[i] < 0))
        for i in range(1, len(poly_p) - 1):
            out_p.append(np.array([poly_p[0], poly_p[i], poly_p[i + 1]]))
            out_a.append(np.array([poly_a[0], poly_a[i], poly_a[i + 1]]))
        leave = [i for i, out in new if out][0]
        enter = [i for i, out in new if not out][0]
        edge.append((poly_p[leave], poly_p[enter]))
    return np.array(out_p), np.array(out_a), edge


def shatter(P, U, N, cuts, raw_uv):
    """The stone broken across at each cut (height, slope): stump first, then the pieces above it."""
    from scipy.spatial import Delaunay
    A = np.concatenate([U, N], -1)

    def wave(i, p):
        y0, k = cuts[i]
        q = np.stack([p[..., 0], np.full(p.shape[:-1], i * 3.7), p[..., 2]], -1).reshape(-1, 3)
        return y0 + k * p[..., 0] + (0.17 * fbm(q, 2.4, 50 + i, 3) + 0.05 * fbm(q, 9.0, 55 + i, 2)).reshape(p.shape[:-1])
    for _ in range(1):          # finer near the breaks, so that they can be ragged
        near = np.min([np.abs(P[..., 1] - wave(i, P)).min(1) for i in range(len(cuts))], 0) < 0.09
        big = np.linalg.norm(P - np.roll(P, 1, 1), axis=2).max(1) > 0.13
        k = near & big
        a, b, c = P[k][:, 0], P[k][:, 1], P[k][:, 2]
        aa, ab, ac = A[k][:, 0], A[k][:, 1], A[k][:, 2]
        m = lambda u, w: (u + w) / 2
        P = np.concatenate([P[~k]] + [np.stack(t, 1) for t in ((a, m(a, b), m(a, c)), (m(a, b), b, m(b, c)), (m(a, c), m(b, c), c), (m(a, b), m(b, c), m(a, c)))])
        A = np.concatenate([A[~k]] + [np.stack(t, 1) for t in ((aa, m(aa, ab), m(aa, ac)), (m(aa, ab), ab, m(ab, ac)), (m(aa, ac), m(ab, ac), ac), (m(aa, ab), m(ab, ac), m(aa, ac)))])
    parts = []
    for i in range(len(cuts) + 1):
        p, a = P, A
        caps = []
        if i < len(cuts):
            p, a, e = clip(p, a, p[..., 1] - wave(i, p))
            caps.append((i, 1.0, e))
        if i > 0:
            p, a, e = clip(p, a, wave(i - 1, p) - p[..., 1])
            caps.append((i - 1, -1.0, e))
        T, UV_, NN = [p], [a[..., :2]], [a[..., 2:]]
        for c, up, e in caps:       # the broken face: the outline, and a rough middle
            ring_, left = [e[0][0], e[0][1]], list(e[1:])
            while left:
                j = min(range(len(left)), key=lambda q: np.linalg.norm(left[q][0] - ring_[-1]))
                ring_.append(left.pop(j)[1])
            loop = [ring_[0]]
            for r in ring_[1:]:
                if np.linalg.norm(r - loop[-1]) > 0.004:
                    loop.append(r)
            loop = np.array(loop[:-1] if np.linalg.norm(loop[-1] - loop[0]) < 0.01 else loop)
            outline = loop[:, [0, 2]].astype(np.float32)
            deep = lambda q: np.array([cv2.pointPolygonTest(outline, (float(a_), float(b_)), True) for a_, b_ in q])      # metres inside
            lo, hi = loop.min(0), loop.max(0)
            r = np.random.default_rng(c)
            gx, gz = np.meshgrid(np.arange(lo[0], hi[0], 0.24), np.arange(lo[2], hi[2], 0.24))
            mid = np.stack([gx.ravel(), gz.ravel()], 1) + r.uniform(-0.05, 0.05, (gx.size, 2))
            mid = mid[deep(mid) > 0.06]
            m3 = np.stack([mid[:, 0], np.zeros(len(mid)), mid[:, 1]], 1)
            m3[:, 1] = wave(c, m3) + 0.05 * (noise(m3 * (1, 0, 1), 6.0, 80 + c) - 0.5)
            pts = np.concatenate([loop, m3])
            tri = Delaunay(pts[:, [0, 2]]).simplices
            tri = tri[deep(pts[tri][:, :, [0, 2]].mean(1)) > 0]
            t = pts[tri]
            nn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
            wrong = nn[:, 1] * up < 0
            t[wrong] = t[wrong][:, ::-1]
            nn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
            nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
            T.append(t)
            UV_.append(raw_uv(t[..., 0], t[..., 2]))
            NN.append(np.repeat(nn[:, None], 3, 1))
        parts.append((np.concatenate(T), np.concatenate(UV_), np.concatenate(NN)))
    return parts


def rubble(raw_uv):
    """What lies round a stump: small sharp stones."""
    from scipy.spatial import ConvexHull
    r = np.random.default_rng(6)
    T, U, N = [], [], []
    for i in range(17):
        s = r.uniform(0.07, 0.24)
        c = ConvexHull(r.normal(0, 1, (11, 3)) * (1, 0.7, 0.85))
        a, d = r.uniform(0, 6.28), r.uniform(0.55, 2.1)
        t = c.points[c.simplices] * s + (math.cos(a) * d, s * 0.35, math.sin(a) * d * 0.9)
        mid = t.reshape(-1, 3).mean(0)
        nn = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
        wrong = (nn * (t.mean(1) - mid)).sum(1) < 0
        t[wrong] = t[wrong][:, ::-1]
        nn[wrong] *= -1
        nn /= np.linalg.norm(nn, axis=1, keepdims=True)
        T.append(t)
        u = r.uniform(-0.4, 0.4, 2)
        U.append(raw_uv(t[..., 0] - mid[0] + t[..., 1] * 0.4 + u[0], t[..., 2] - mid[2] + u[1] * 0.6))
        N.append(np.repeat(nn[:, None], 3, 1))
    return np.concatenate(T), np.concatenate(U), np.concatenate(N)


def main():
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    A = lambda p: slab(p, 1.62, 4.55, 0.74, 1, 0.10, 0.35)
    B = lambda p: slab(p, 1.20, 5.10, 0.66, 5, -0.22, -0.55)
    C = lambda p: slab(p, 1.86, 3.95, 0.82, 9, 0.05, 0.12)
    specs = [
        ("StoneA", A, (-1.3, -0.45, -0.8), (1.3, 4.9, 0.8), "A", 1100),
        ("StoneB", B, (-1.2, -0.45, -0.8), (1.1, 5.4, 0.8), "B", 1000),
        ("StoneC", C, (-1.4, -0.45, -0.9), (1.4, 4.3, 0.9), "C", 1100),
    ]
    BREAKS = {"StoneA": [(1.34, 0.35), (2.55, -0.30), (3.55, 0.40)], "StoneB": [(1.10, -0.40), (2.45, 0.32), (3.75, -0.25)], "StoneC": [(1.22, 0.28), (2.52, -0.36)]}
    made = []
    far = 0.0
    for name, fn, lo, hi, kind, tris in specs:
        v, f = mesh_of(fn, lo, hi)
        v, f = subdivide(v, f)
        v = smooth(v, f, 2)
        n = sculpt.normals(v, f)
        line, on = carving(kind, v[:, 0], v[:, 1])
        face = step(0.55, 0.80, n[:, 2])
        groove = (1 - line) * on * face
        worn = 0.55 + 0.45 * step(-0.35, 0.35, fbm(v, 2.2, 70, 3))
        d = 0.012 * fbm(v, 9, 30, 4) + 0.006 * fbm(v, 34, 34, 3) - 0.030 * groove * worn - 0.010 * on * face
        chip = step(0.52, 0.70, noise(v, 3.6, 40)) * step(0.35, 0.75, 1 - np.abs(n).max(1) * 1.0)
        d -= 0.05 * chip
        hv = v + n * d[:, None]
        lv, lf = simplify(hv, f, tris)
        far += 4.0
        made.append(dict(name=name, hv=hv + (far, 0, 0), hf=f, lv=lv, lf=lf, at=far, groove=groove, seed=100))
        print("%s: %d fine points, %d triangles, %.0f s" % (name, len(hv), len(lf), time.time() - t0), flush=True)
    # the floor: cut on circles, so its rim is a clean curve under the grass
    nr, na = 300, 900
    rr = np.linspace(0, 3.44, nr)
    aa = np.arange(na) / na * 2 * math.pi
    r, a_ = np.meshgrid(rr, aa, indexing="ij")
    x, z = (r * np.cos(a_)).ravel(), (r * np.sin(a_)).ravel()
    h, line, on, joints, inside = floor_height(x, z)
    v = np.stack([x, h, z], 1)
    idx = np.arange(nr * na).reshape(nr, na)
    q = np.stack([idx[:-1], idx[1:], np.roll(idx, -1, 1)[1:], np.roll(idx, -1, 1)[:-1]], -1).reshape(-1, 4)
    f = np.concatenate([q[na:, [0, 1, 2]], q[na:, [0, 2, 3]], q[:na, [0, 1, 2]]])
    f[(f < na)] = 0             # one point in the middle
    use = np.unique(f)
    back = np.zeros(nr * na, int)
    back[use] = np.arange(len(use))
    v, f, line, on = v[use], back[f], line[use], on[use]
    n = sculpt.normals(v, f)
    if n[:, 1].mean() < 0:
        f, n = f[:, ::-1], -n
    groove = (1 - line) * on
    hv = v + n * (0.010 * fbm(v, 7, 30, 4) + 0.005 * fbm(v, 30, 34, 3) - 0.026 * groove)[:, None]
    # its light model: the same circles, far fewer of them, without the cuts (those are in the normal map)
    lr = np.array([0, 0.5, 0.86, 1.06, 1.20, 1.66, 2.10, 2.26, 2.60, 2.98, 3.14, 3.27, 3.36, 3.44])
    seg = 44
    la = np.arange(seg) / seg * 2 * math.pi
    r, a_ = np.meshgrid(lr, la, indexing="ij")
    x, z = (r * np.cos(a_)).ravel(), (r * np.sin(a_)).ravel()
    h, _, _, joints, _ = floor_height(x, z)
    lv = np.stack([x, h + 0.045 * (1 - joints), z], 1)[seg - 1:]
    ring_ = lambda i: 1 + (i - 1) * seg + np.arange(seg)
    lf = [np.stack([np.zeros(seg, int), np.roll(ring_(1), -1), ring_(1)], 1)]
    for i in range(1, len(lr) - 1):
        a0, a1, b0, b1 = ring_(i), np.roll(ring_(i), -1), ring_(i + 1), np.roll(ring_(i + 1), -1)
        lf += [np.stack([a0, a1, b1], 1), np.stack([a0, b1, b0], 1)]
    lf = np.concatenate(lf)
    far += 6.0
    made.append(dict(name="Floor", hv=hv + (far, 0, 0), hf=f, lv=lv, lf=lf, at=far, groove=groove, seed=130))
    print("Floor: %d fine points, %d triangles" % (len(hv), len(lf)), flush=True)

    # a patch of raw granite for the broken faces
    g = np.linspace(-0.5, 0.5, 140)
    x, z = np.meshgrid(g * 2.0, g * 1.1, indexing="ij")
    idx = np.arange(140 * 140).reshape(140, 140)
    q = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 4)
    f = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    v = np.stack([x.ravel(), np.zeros(x.size), z.ravel()], 1)
    hv = v + np.stack([np.zeros(len(v)), 0.045 * (np.abs(fbm(v, 5.0, 61, 3)) - 0.2) + 0.012 * fbm(v, 16, 62, 4), np.zeros(len(v))], 1)
    lv = np.array([[-1.0, 0, -0.55], [-1.0, 0, 0.55], [1.0, 0, 0.55], [1.0, 0, -0.55]])
    far += 5.0
    made.append(dict(name="Raw", hv=hv + (far, 0, 0), hf=f, lv=lv, lf=np.array([[0, 1, 2], [0, 2, 3]]), at=far, groove=np.zeros(len(hv)), seed=160))

    maps = unwrap([(k["lv"], k["lf"]) for k in made], SIZE, 6)
    # one high object, one low, everything side by side
    off = np.cumsum([0] + [len(k["hv"]) for k in made])
    HV = np.concatenate([k["hv"] for k in made])
    HF = np.concatenate([k["hf"] + o for k, o in zip(made, off)])
    G = np.concatenate([k["groove"] for k in made])
    hi = to_blender("high", HV, HF, {"Col": np.ones((len(HV), 3)), "Glow": np.repeat(G[:, None], 3, 1)})
    LV, LF, UV, NN = [], [], [], []
    o = 0
    for k, (vm, lf, uv) in zip(made, maps):
        k["v"], k["f"], k["uv"] = k["lv"][vm], lf, uv
        k["n"] = sculpt.normals(k["lv"], k["lf"])[vm]
        LV.append(k["v"] + (k["at"], 0, 0))
        LF.append(lf + o)
        UV.append(uv)
        NN.append(k["n"])
        o += len(vm)
    LV, LF, UV, NN = map(np.concatenate, (LV, LF, UV, NN))
    keep = "/tmp/hart_ring_bake.npz"      # --again: the last bake (when only the painting or the breaks have changed)
    if "--again" in sys.argv and os.path.exists(keep):
        z = np.load(keep)
        shade, nrm, gl = z["shade"], z["nrm"], z["gl"]
    else:
        shade, nrm, gl = bake(hi, LV, LF, UV, SIZE, ao=0.35, cage=0.05, glow_size=SIZE)
        np.savez(keep, shade=shade, nrm=nrm, gl=gl)
    print("baked, %.0f s" % (time.time() - t0), flush=True)
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    has_all = np.zeros((SIZE, SIZE), bool)
    for k in made:
        tid, bary = raster.uvfill(k["uv"], k["f"], SIZE)
        has = tid >= 0
        P = np.einsum("nk,nkj->nj", bary[has], k["v"][k["f"][tid[has]]])
        N = np.einsum("nk,nkj->nj", bary[has], k["n"][k["f"][tid[has]]])
        apart = {"StoneB": (31.0, 0, 7.0), "StoneC": (57.0, 0, 3.0), "Floor": (9.0, 9.0, 9.0)}.get(k["name"], (0, 0, 0))      # (the pieces keep the weathering of the stone they were)
        c, moss = granite(P + apart, N, shade[has][:, 0], gl[has][:, 0], k["seed"], 1.0 if k["name"] == "Floor" else 0.0)
        if k["name"] == "Raw":      # nothing has grown on it yet
            fl = noise(P, 70, 170)
            c = mix(np.array([0.50, 0.49, 0.46]), np.array([0.66, 0.64, 0.60]), noise(P, 6, 171)) * (0.78 + 0.44 * fl)[:, None] * (0.5 + 0.5 * shade[has][:, :1])
            moss = np.zeros(len(P))
        img[has] = c
        gl[has] *= (1 - 0.6 * moss)[:, None]
        has_all |= has
    _, ix = ndimage.distance_transform_edt(~has_all, return_indices=True)
    img, nrm, gl = img[ix[0], ix[1]], nrm[ix[0], ix[1]], gl[ix[0], ix[1]]
    a = np.clip(cv2.GaussianBlur(gl[..., 0], (0, 0), 0.8), 0, 1)
    os.makedirs(OUT, exist_ok=True)
    cv2.imwrite(OUT + "hart_ring_albedo.png", (np.dstack([np.clip(img, 0, 1)[..., ::-1], a]) * 255 + 0.5).astype(np.uint8))
    cv2.imwrite(OUT + "hart_ring_normal.png", (np.clip(nrm, 0, 1)[..., ::-1] * 255 + 0.5).astype(np.uint8))

    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new("HartRing")
    raw = made[-1]
    corner = {tuple(np.sign(p[[0, 2]]).astype(int)): uv for p, uv in zip(raw["v"], raw["uv"])}
    o_, ex, ez = corner[(-1, -1)], corner[(1, -1)] - corner[(-1, -1)], corner[(-1, 1)] - corner[(-1, -1)]
    raw_uv = lambda x, z: o_ + np.clip(np.asarray(x) / 2.0 + 0.5, 0.02, 0.98)[..., None] * ex + np.clip(np.asarray(z) / 1.1 + 0.5, 0.02, 0.98)[..., None] * ez
    out = []
    for k in made[:-1]:
        V, F = k["v"], k["f"]
        out.append((k["name"], V[F], k["uv"][F], k["n"][F], np.zeros(3)))
        if k["name"] in BREAKS:
            for i, (P, U, N) in enumerate(shatter(V[F], k["uv"][F], k["n"][F], BREAKS[k["name"]], raw_uv)):
                at = np.zeros(3) if i == 0 else (P.reshape(-1, 3).min(0) + P.reshape(-1, 3).max(0)) / 2      # pieces turn about their own middle
                out.append(("%s_%d" % (k["name"], i), P - at, U, N, at))
    out.append(("Rubble", *rubble(raw_uv), np.zeros(3)))
    total = 0
    for name, P, U, N, at in out:
        # corners that are alike in everything become one point again
        row = np.concatenate([P.reshape(-1, 3), U.reshape(-1, 2), N.reshape(-1, 3)], 1)
        _, first, back = np.unique(np.round(row, 5), axis=0, return_index=True, return_inverse=True)
        v, uv, n, f = row[first, :3], row[first, 3:5], row[first, 5:], back.reshape(-1, 3)
        f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
        total += len(f)
        ob = to_blender(name, v, f)
        ob.location = (at[0], -at[2], at[1])
        u = ob.data.uv_layers.new(name="UVMap")
        q = uv[f.ravel()].copy()
        q[:, 1] = 1 - q[:, 1]
        u.data.foreach_set("uv", q.astype(np.float32).ravel())
        n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        ob.data.normals_split_custom_set_from_vertices(np.stack([n[:, 0], -n[:, 2], n[:, 1]], 1).astype(np.float32).tolist())
        ob.data.materials.append(mat)
        ob.select_set(True)
        print("  %s: %d triangles" % (name, len(f)))
    bpy.ops.export_scene.gltf(filepath=OUT + "hart_ring.glb", export_format="GLB", export_yup=True, export_materials="EXPORT", export_image_format="NONE")
    print("hart_ring.glb %d KB, %d triangles in all, %.0f s" % (os.path.getsize(OUT + "hart_ring.glb") // 1024, total, time.time() - t0), flush=True)
    if "--picture" in sys.argv:         # the stones broken and drawn apart, the floor tipped up to be seen
        PP, UU, x = [], [], 0.0
        for name, P, U, N, at in out:
            if name == "Rubble":
                continue
            P = P + at
            if "_" in name:
                P = P + (0, 0.16 * int(name[-1]), 0)
            elif name != "Floor":
                x += 2.4
            else:
                x += 4.6
                P = np.stack([P[..., 0], P[..., 2] * 0.62 + 2.2, -P[..., 1] - P[..., 2] * 0.75], -1)
            PP.append(P * (1, 1, -1) * (-1, 1, 1) + (x + (2.4 if "_" in name else 0), 0, 0))
            UU.append(U)
            if "_" in name and name == "%s_%d" % (name[:-2], len(BREAKS[name[:-2]])):
                x += 2.4
        PP, UU = np.concatenate(PP), np.concatenate(UU)
        np.savez_compressed("/tmp/hart_ring.npz", v=PP.reshape(-1, 3), f=np.arange(PP.shape[0] * 3).reshape(-1, 3), uv=UU.reshape(-1, 2))


if __name__ == "__main__":
    main()
