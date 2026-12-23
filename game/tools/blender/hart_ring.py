"""The Hart's Ring: three carved standing stones, the stump and the pieces one of them breaks
into, and the round floor in the middle with a place for each of the five oaths.

How: each stone is a rounded slab bent and chipped by noise (a distance field), cut fine,
then carved: braids, spirals and strokes a hand and a half wide. Blender bakes that onto light
models that share one sheet. The carving itself is kept as a mask, so it can light up.

Run (Blender's Python module):  python hart_ring.py [--picture]
Writes assets/sites/crowns/hart_ring.glb (nodes StoneA..C, Stump, Piece0..2, Floor) and
hart_ring_albedo.png (alpha: the carving), hart_ring_normal.png. Author: Claude (NAMAROTH).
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

def granite(p, n, ao, groove, seed, wet=0.0):
    """Grey stone with flecks and lichen, moss where rain lies and at the foot, dirt in the carving."""
    base = mix(np.array([0.33, 0.33, 0.315]), np.array([0.47, 0.455, 0.42]), step(-0.5, 0.6, fbm(p, 1.6, seed, 4)))
    fleck = noise(p, 60, seed + 5)
    base = base * (0.82 + 0.36 * fleck)[:, None]
    streak = step(0.1, 0.7, fbm(p * (3.0, 0.35, 3.0), 2.2, seed + 7, 3))
    base = mix(base, base * np.array([0.60, 0.61, 0.60]), streak * 0.7 * step(0.6, 0.1, np.abs(n[:, 1])))
    li = step(0.30, 0.46, fbm(p, 3.4, seed + 9, 4)) * step(0.35, 0.6, noise(p, 17, seed + 10))
    base = mix(base, np.array([0.60, 0.61, 0.50]) * (0.8 + 0.4 * fleck)[:, None], li * 0.75)
    li2 = step(0.42, 0.55, fbm(p, 4.4, seed + 12, 3)) * step(0.4, 0.7, noise(p, 21, seed + 13))
    base = mix(base, np.array([0.58, 0.41, 0.17]) * (0.75 + 0.5 * fleck)[:, None], li2 * 0.6)
    moss = step(0.15, 0.75, n[:, 1] + 0.55 * fbm(p, 2.6, seed + 15, 3)) + step(1.15, 0.0, p[:, 1] + 0.5 * fbm(p, 1.7, seed + 16, 3)) * 0.8 * (1 - wet)
    moss = np.clip(moss, 0, 1) * step(0.25, 0.55, noise(p, 9, seed + 17) + 0.25)
    base = mix(base, mix(np.array([0.13, 0.17, 0.055]), np.array([0.27, 0.32, 0.10]), noise(p, 34, seed + 18)), moss * 0.88)
    base = mix(base, np.array([0.12, 0.115, 0.095]), groove * 0.62)
    return base * (0.45 + 0.55 * np.clip(ao * 1.15, 0, 1))[:, None], moss


def simplify(v, f, n):
    import pyfqmr
    s = pyfqmr.Simplify()
    s.setMesh(v, f)
    s.simplify_mesh(target_count=n, aggressiveness=4, preserve_border=True, verbose=False)
    a, b, _ = s.getMesh()
    return np.asarray(a, float), np.asarray(b, np.int64)


def main():
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    A = lambda p: slab(p, 1.62, 4.55, 0.74, 1, 0.10, 0.35)
    B = lambda p: slab(p, 1.20, 5.10, 0.66, 5, -0.22, -0.55)
    C = lambda p: slab(p, 1.86, 3.95, 0.82, 9, 0.05, 0.12)
    cut = lambda p, y, s, k=0.35: p[..., 1] - y - k * p[..., 0] - 0.13 * fbm(p.reshape(-1, 3), 2.7, s, 3).reshape(p.shape[:-1])
    specs = [
        ("StoneA", A, (-1.3, -0.45, -0.8), (1.3, 4.9, 0.8), "A", 1100),
        ("StoneB", B, (-1.2, -0.45, -0.8), (1.1, 5.4, 0.8), "B", 1000),
        ("StoneC", C, (-1.4, -0.45, -0.9), (1.4, 4.3, 0.9), "C", 1100),
        ("Stump", lambda p: np.maximum(A(p), cut(p, 1.30, 50)), (-1.3, -0.45, -0.8), (1.3, 2.2, 0.8), "", 560),
        ("Piece0", lambda p: np.maximum(np.maximum(A(p), -cut(p, 1.34, 50)), cut(p, 2.55, 53, -0.30)), (-1.3, 0.6, -0.8), (1.3, 3.3, 0.8), "A", 460),
        ("Piece1", lambda p: np.maximum(np.maximum(A(p), -cut(p, 2.59, 53, -0.30)), cut(p, 3.55, 56, 0.4)), (-1.3, 1.9, -0.8), (1.3, 4.3, 0.8), "A", 420),
        ("Piece2", lambda p: np.maximum(A(p), -cut(p, 3.59, 56, 0.4)), (-1.3, 2.8, -0.8), (1.3, 4.9, 0.8), "A", 380),
    ]
    made = []
    far = 0.0
    for name, fn, lo, hi, kind, tris in specs:
        v, f = mesh_of(fn, lo, hi)
        lab = ndimage.label(np.ones(1))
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
    # the floor
    m = 420
    g = np.linspace(-3.5, 3.5, m)
    x, z = np.meshgrid(g, g, indexing="ij")
    h, line, on, joints, inside = floor_height(x.ravel(), z.ravel())
    v = np.stack([x.ravel(), h, z.ravel()], 1)
    idx = np.arange(m * m).reshape(m, m)
    q = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 4)
    q = q[inside[q].all(1)]
    f = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    use = np.unique(f)
    back = np.zeros(m * m, int)
    back[use] = np.arange(len(use))
    v, f, line, on = v[use], back[f], line[use], on[use]
    n = sculpt.normals(v, f)
    if n[:, 1].mean() < 0:
        f, n = f[:, ::-1], -n
    groove = (1 - line) * on
    hv = v + n * (0.010 * fbm(v, 7, 30, 4) + 0.005 * fbm(v, 30, 34, 3) - 0.026 * groove)[:, None]
    lv, lf = simplify(hv, f, 1500)
    far += 6.0
    made.append(dict(name="Floor", hv=hv + (far, 0, 0), hf=f, lv=lv, lf=lf, at=far, groove=groove, seed=130))
    print("Floor: %d fine points, %d triangles" % (len(hv), len(lf)), flush=True)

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
    shade, nrm, gl = bake(hi, LV, LF, UV, SIZE, ao=0.35, cage=0.05, glow_size=SIZE)
    print("baked, %.0f s" % (time.time() - t0), flush=True)
    img = np.zeros((SIZE, SIZE, 3), np.float32)
    has_all = np.zeros((SIZE, SIZE), bool)
    for k in made:
        tid, bary = raster.uvfill(k["uv"], k["f"], SIZE)
        has = tid >= 0
        P = np.einsum("nk,nkj->nj", bary[has], k["v"][k["f"][tid[has]]])
        N = np.einsum("nk,nkj->nj", bary[has], k["n"][k["f"][tid[has]]])
        c, moss = granite(P + (0.0 if k["name"] != "Floor" else 9.0), N, shade[has][:, 0], gl[has][:, 0], k["seed"], 1.0 if k["name"] == "Floor" else 0.0)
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
    for k in made:
        at = np.zeros(3)
        if k["name"].startswith("Piece"):       # pieces turn about their own middle
            at = (k["v"].min(0) + k["v"].max(0)) / 2
        ob = to_blender(k["name"], k["v"] - at, k["f"])
        ob.location = (at[0], -at[2], at[1])
        u = ob.data.uv_layers.new(name="UVMap")
        q = k["uv"][k["f"].ravel()].copy()
        q[:, 1] = 1 - q[:, 1]
        u.data.foreach_set("uv", q.astype(np.float32).ravel())
        ob.data.normals_split_custom_set_from_vertices(np.stack([k["n"][:, 0], -k["n"][:, 2], k["n"][:, 1]], 1).astype(np.float32).tolist())
        ob.data.materials.append(mat)
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT + "hart_ring.glb", export_format="GLB", export_yup=True, export_materials="EXPORT", export_image_format="NONE")
    print("hart_ring.glb %d KB, %d triangles in all, %.0f s" % (os.path.getsize(OUT + "hart_ring.glb") // 1024, len(LF), time.time() - t0), flush=True)
    if "--picture" in sys.argv:
        v2, x = [], 0.0
        for k in made:
            w = 2.3 if k["name"] != "Floor" else 5.2
            p = k["v"].copy()
            if k["name"] == "Floor":
                p = np.stack([p[:, 0], p[:, 2] * 0.62 + 2.2, -p[:, 1] - p[:, 2] * 0.75], 1)      # tipped up to be seen
            v2.append(p * (1, 1, -1) * (-1, 1, 1) + (x + w / 2, 0, 0))
            x += w
        VV = np.concatenate(v2)
        np.savez_compressed("/tmp/hart_ring.npz", v=VV, f=LF, uv=UV)
        lit = np.dstack([a, np.zeros_like(a), np.zeros_like(a)]) * 0.35
        picture("/tmp/hart_ring.jpg", VV - (x / 2, 0, 0), LF, UV, img, nrm, lit, views=((0, 6),), res=(1900, 620), samples=16, dist=1.0, strength=1.2)


main()
