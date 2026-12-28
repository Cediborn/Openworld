"""What the Breach does to an ordinary beast: takes one of the game's own photo-built animals
and grows violet crystal through it.

  BlightedWolf    the grey wolf: black fur, veins of light, crystal over the shoulders.
  ThornbackBoar   the wild boar: a ridge of crystal thorns from neck to rump, lit tusks.
  BlightedMonkey  the snow monkey: crystal down its spine and over the shoulders (it stands up, so its
                  shards are given by height).

The body, bones and movement stay the animal's own. Crystals are rooted in the hide where it
is, ride on the bones under them, and use a strip of the texture kept free for them.

  BlightedHyena   the spotted hyena: a mane of crystal down the slope of its back.

Run (Blender's Python module):  python blight.py [BlightedWolf ThornbackBoar BlightedMonkey BlightedHyena]
Writes game/assets/creatures/<Name>.glb and <Name>_glow.png. Author: Claude (NAMAROTH).
"""
import io
import json
import os
import struct
import sys

from carve import OUT, fbm, noise, np, picture, rig, step
from stags import crystal, crystal_colour
import cv2
import raster
from PIL import Image
from scipy import ndimage

STRIP = 0.055       # of the texture's width, for the crystals

WOLF = dict(
    source="GreyWolf", dark=0.80, tint=(0.90, 0.88, 1.04), reach=0.40, eye=(0.793, -0.495, 0.011), runs=26,
    # (metres behind the chest, metres to the side, length, thickness, lean back, lean out)
    shards=[(0.02, 0.00, 0.25, 0.026, 0.5, 0.0), (0.10, 0.045, 0.19, 0.021, 0.55, 0.45), (0.09, -0.05, 0.20, 0.022, 0.55, -0.45), (-0.05, 0.05, 0.13, 0.017, 0.4, 0.5), (-0.04, -0.045, 0.12, 0.016, 0.4, -0.5),
            (0.17, 0.0, 0.17, 0.020, 0.7, 0.1), (0.04, 0.095, 0.12, 0.016, 0.5, 0.9), (0.05, -0.10, 0.13, 0.016, 0.5, -0.9), (0.26, 0.02, 0.12, 0.015, 0.8, 0.2), (0.33, -0.02, 0.10, 0.013, 0.8, -0.2),
            (0.45, 0.015, 0.12, 0.015, 0.8, 0.2), (0.52, -0.02, 0.09, 0.012, 0.9, -0.3), (0.15, 0.07, 0.10, 0.013, 0.7, 0.8), (-0.13, 0.01, 0.09, 0.012, 0.2, 0.1)])

BOAR = dict(
    source="WildBoar", dark=1.02, tint=(0.92, 0.88, 1.02), reach=0.34, eye=(0.686, -0.460, 0.012), tusks=(0.45, 0.60, -0.62, -0.555), runs=30,
    shards=[(-0.20 + 0.052 * i, (0.018 if i % 2 else -0.018), 0.13 + 0.15 * np.exp(-((i - 4.2) / 3.2) ** 2) + 0.018 * ((i * 7) % 3), 0.021 + 0.010 * np.exp(-((i - 4.2) / 3.5) ** 2), 0.42 + 0.045 * i, (0.22 if i % 2 else -0.22)) for i in range(17)]
    + [(-0.06 + 0.10 * i, sg * 0.10, 0.12 - 0.012 * abs(i - 2), 0.017, 0.6, sg * 0.85) for i in range(6) for sg in (1, -1)])

MONKEY = dict(
    source="SnowMonkey", dark=0.86, tint=(0.94, 0.92, 1.04), reach=0.17, eye=(0.6365, -0.1095, 0.0068), runs=22,
    # up: (height, metres to the side, length, thickness, how much it leans up, and out)
    up=[(0.585 - 0.034 * i, 0.008 * (-1) ** i, 0.060 + 0.060 * np.exp(-((i - 2.4) / 2.2) ** 2), 0.0095 + 0.004 * np.exp(-((i - 2.4) / 2.2) ** 2), 0.75 - 0.05 * i, 0.10 * (-1) ** i) for i in range(9)]
    + [(0.540 - 0.036 * i, sg * (0.046 + 0.010 * i), 0.066 - 0.007 * i, 0.0085, 0.7, sg * 0.65) for i in range(5) for sg in (1, -1)]
    + [(0.505, sg * 0.098, 0.074, 0.0095, 0.9, sg * 0.9) for sg in (1, -1)] + [(0.478, sg * 0.108, 0.052, 0.0075, 0.6, sg * 1.1) for sg in (1, -1)]
    + [(0.655 - 0.022 * i, sg * 0.020, 0.036, 0.0062, 0.8, sg * 0.35) for i in range(2) for sg in (1, -1)],
    shards=[])


HYENA = dict(
    source="SpottedHyena", dark=0.78, tint=(0.96, 0.88, 1.02), reach=0.36, eye=(0.799, -0.419, 0.012), runs=28,
    shards=[(-0.22 + 0.055 * i, 0.012 * (-1) ** i, 0.10 + 0.13 * np.exp(-((i - 3.0) / 2.4) ** 2), 0.017 + 0.009 * np.exp(-((i - 3.0) / 2.6) ** 2), 0.55 + 0.04 * i, 0.12 * (-1) ** i) for i in range(11)]
    + [(-0.04 + 0.09 * i, sg * 0.075, 0.12 - 0.02 * i, 0.015, 0.6, sg * 0.8) for i in range(4) for sg in (1, -1)])


def whole(path):
    """Everything in one of our own animal files."""
    raw = open(path, "rb").read()
    jl = struct.unpack_from("<I", raw, 12)[0]
    js = json.loads(raw[20:20 + jl])
    body = raw[20 + jl + 8:]
    kind = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
    wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

    def data(i):
        a = js["accessors"][i]
        o = js["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
        k = wide[a["type"]]
        return np.frombuffer(body, kind[a["componentType"]], a["count"] * k, o).reshape(-1, k)
    p = js["meshes"][0]["primitives"][0]
    at = p["attributes"]
    pics = []
    for im in js["images"]:
        b = js["bufferViews"][im["bufferView"]]
        pics.append(body[b.get("byteOffset", 0):][:b["byteLength"]])
    return {"verts": data(at["POSITION"]).astype(float), "norms": data(at["NORMAL"]).astype(float), "uv": data(at["TEXCOORD_0"]).astype(float), "faces": data(p["indices"]).reshape(-1, 3).astype(np.int64),
            "joints": data(at["JOINTS_0"]).astype(np.uint16), "weights": data(at["WEIGHTS_0"]).astype(np.float32), "bones": rig.read_glb(path)[1], "images": pics}


def branches(P, N, roots, tall, count, rng):
    """Light that runs from the crystals through the hide the way lightning runs through wood:
    walks over the surface, mostly down, that fork and thin. Returns points and their widths."""
    from scipy.spatial import cKDTree
    tree = cKDTree(P)
    todo = []
    for i in range(count):
        r = roots[rng.integers(len(roots))]
        side = 1.0 if i % 2 else -1.0
        todo.append((r, np.array([side * rng.uniform(0.5, 1.0), -0.6, rng.uniform(-0.8, 0.8)]), 0.0056 * tall, rng.uniform(0.28, 0.62) * tall, 0))
    pts, wide = [], []
    step_ = 0.010 * tall
    while todo:
        at, way, w, left, deep = todo.pop()
        at = P[tree.query(at)[1]]
        bend = rng.normal(0, 1, 3)
        full = left
        while left > 0:
            i = tree.query(at + way / np.linalg.norm(way) * step_)[1]
            nxt, nn = P[i], N[i]
            bend = 0.72 * bend + 0.7 * rng.normal(0, 1, 3)
            way = way / np.linalg.norm(way) + 0.42 * bend + np.array([0.0, -0.16, 0.0])
            way -= nn * (way @ nn)
            k = 0.35 + 0.65 * left / full
            for t in np.linspace(0, 1, 7):
                pts.append(at + (nxt - at) * t)
                wide.append(w * k)
            at = nxt
            left -= step_
            if deep < 3 and rng.random() < 0.13:
                turn = np.cross(nn, way) * rng.choice([-1, 1]) * rng.uniform(0.6, 1.3)
                todo.append((at, way + turn, w * k * 0.72, left * rng.uniform(0.35, 0.75), deep + 1))
    return np.array(pts), np.array(wide)


def grown(name, sp):
    g = whole(os.path.join(OUT, sp["source"] + ".glb"))
    v, n, uv, f = g["verts"], g["norms"], g["uv"], g["faces"]
    J, W = g["joints"], g["weights"]
    bones = g["bones"]
    head = {b[0]: np.asarray(b[2], float) for b in bones}
    img = np.asarray(Image.open(io.BytesIO(g["images"][0])).convert("RGB"), np.float32) / 255
    nrm = np.asarray(Image.open(io.BytesIO(g["images"][1])).convert("RGB"), np.float32) / 255
    size = img.shape[0]
    keep = int(size * (1 - STRIP)) // 2 * 2
    squeeze = lambda a: cv2.resize(a, (keep, size), interpolation=cv2.INTER_AREA)
    full = lambda a, fill: np.concatenate([a, np.ones((size, size - keep, 3), np.float32) * np.asarray(fill, np.float32)], 1)
    img, nrm = full(squeeze(img), (0, 0, 0)), full(squeeze(nrm), (0.5, 0.5, 1.0))
    uv = uv * (keep / size, 1.0)

    # Where each texel is on the animal.
    tid, bary = raster.uvfill(uv, f, size)
    has = tid >= 0
    P = np.einsum("nk,nkj->nj", bary[has], v[f[tid[has]]])
    N = np.einsum("nk,nkj->nj", bary[has], n[f[tid[has]]])

    # Roots: the hide under each crystal.
    rng = np.random.default_rng(11)
    chest = head["Chest"]
    roots, tips, thick = [], [], []
    for back, side, L, r, lean, out in sp["shards"]:
        x, z = side, chest[2] + back
        ok = (n[:, 1] > 0.25)
        d = np.hypot(v[:, 0] - x, v[:, 2] - z) - 0.35 * (v[:, 1] - v[:, 1].mean())
        q = v[np.where(ok)[0][np.argmin(np.hypot(v[ok, 0] - x, v[ok, 2] - z) - 0.12 * v[ok, 1])]]
        way = np.array([out, 1.0, lean])
        way /= np.linalg.norm(way)
        roots.append(q - way * r * 1.1)
        tips.append(q + way * L * rng.uniform(0.9, 1.1))
        thick.append(r)
    for y, side, L, r, rise, out in sp.get("up", []):          # on the back of something that stands
        ok = n[:, 2] > 0.15
        q = v[np.where(ok)[0][np.argmin(np.hypot(v[ok, 0] - side, v[ok, 1] - y))]]
        way = np.array([out, rise, 1.0])
        way /= np.linalg.norm(way)
        roots.append(q - way * r * 1.1)
        tips.append(q + way * L * rng.uniform(0.9, 1.1))
        thick.append(r)
    roots, tips = np.array(roots), np.array(tips)

    # Colour: the coat goes to ash, darkest where the crystal comes through; light runs away from it.
    from scipy.spatial import cKDTree
    c = img[has]
    lum = (c @ np.array([0.299, 0.587, 0.114]))[:, None]
    near = np.min(np.linalg.norm(P[:, None] - roots[None], axis=2), 1)
    hold = 1 - step(0.02, sp["reach"], near)
    c = (c * 0.38 + lum * 0.62) * np.array(sp["tint"]) * sp["dark"]
    c *= (1 - 0.42 * hold)[:, None]
    tall = np.ptp(v[:, 1])
    pts, wide = branches(P, N, roots, tall, sp["runs"], rng)
    q, i = cKDTree(pts).query(P)
    core = 1 - step(0.55, 1.0, q / wide[i])
    soft = 1 - step(0.6, 3.4, q / wide[i])
    glow = core * (0.45 + 0.55 * step(0.0025 * tall, 0.0055 * tall, wide[i])) + 0.10 * soft
    ey, ez, er = sp["eye"]
    q = np.hypot(P[:, 1] - ey, P[:, 2] - ez) + 10 * (np.abs(P[:, 0]) < 0.012)
    glow = np.maximum(glow, 1 - step(er * 0.62, er, q))
    c *= (1 - 0.7 * (1 - step(er * 1.0, er * 2.1, q)))[:, None]        # a dark socket round it
    if sp.get("tusks"):         # ivory takes the light
        y0, y1, z0, z1 = sp["tusks"]
        pale = step(0.52, 0.72, lum[:, 0]) * (P[:, 1] > y0) * (P[:, 1] < y1) * (P[:, 2] > z0) * (P[:, 2] < z1)
        glow = np.maximum(glow, pale * 0.42 * step(y0, y1, P[:, 1]))
        c = c * (1 - pale[:, None] * 0.7) + np.array([0.60, 0.50, 0.70]) * pale[:, None] * 0.7
    c = c * (1 - 0.65 * soft[:, None]) + np.array([0.035, 0.022, 0.055]) * 0.65 * soft[:, None]
    glo = np.zeros((size, size, 3), np.float32)
    img[has] = np.clip(c, 0, 1)
    glo[has] = np.stack([np.zeros(len(P)), glow, np.zeros(len(P))], 1)
    _, idx = ndimage.distance_transform_edt(~has[:, :keep], return_indices=True)
    img[:, :keep], glo[:, :keep] = img[idx[0], idx[1]], glo[idx[0], idx[1]]

    # The crystals' strip: height goes up the strip, each takes its shade from where it starts.
    tt = 1 - (np.arange(size) + 0.5) / size
    k = size - keep
    tone = np.repeat(rng.random((1, k)), size, 0)
    spark = step(0.72, 0.93, noise(np.stack([np.repeat(np.arange(k)[None], size, 0) / 9.0, np.repeat(np.arange(size)[:, None], k, 1) / 14.0, np.zeros((size, k))], -1).reshape(-1, 3), 1.0, 5)).reshape(size, k)
    T = np.repeat(tt[:, None], k, 1)
    img[:, keep:] = crystal_colour(T.ravel(), tone.ravel(), spark.ravel()).reshape(size, k, 3)
    glo[:, keep:, 1] = 0.05 + 0.34 * T ** 2

    Vs, Ns, Us, Fs, Js, Ws = [v], [n], [uv], [f], [J], [W]
    base = len(v)
    for i, (a, b, r) in enumerate(zip(roots, tips, thick)):
        cv, cf, ct = crystal(a, b, r, rng)
        fn = np.cross(cv[cf[:, 1]] - cv[cf[:, 0]], cv[cf[:, 2]] - cv[cf[:, 0]])
        fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
        cn = np.zeros_like(cv)
        cn[cf.ravel()] = np.repeat(fn, 3, 0)
        u = keep / size + STRIP * (0.12 + 0.76 * ((np.arange(len(cv)) // 3 * 0.37 + i * 0.61) % 1.0))
        o = np.argmin(np.linalg.norm(v - (a + (b - a) * 0.12), axis=1))
        Vs.append(cv)
        Ns.append(cn)
        Us.append(np.stack([u, 1 - np.clip(ct, 0.01, 0.99)], 1))
        Fs.append(cf + base)
        Js.append(np.repeat(J[o][None], len(cv), 0))
        Ws.append(np.repeat(W[o][None], len(cv), 0))
        base += len(cv)
    va, na, ua, fa = np.concatenate(Vs), np.concatenate(Ns), np.concatenate(Us), np.concatenate(Fs)
    out = os.path.join(OUT, name + ".glb")
    rig.write_glb(out, name, va, na, ua, fa, np.concatenate(Js), np.concatenate(Ws), bones, img, normal_img=nrm, jpeg_quality=90)
    cv2.imwrite(out.replace(".glb", "_glow.png"), (cv2.resize(glo, (size // 2, size // 2), interpolation=cv2.INTER_AREA)[..., ::-1] * 255).astype(np.uint8))
    print("%s: %.2f m tall, %d triangles, %d crystals" % (name, np.ptp(v[:, 1]), len(fa), len(roots)), flush=True)
    picture("/tmp/%s.jpg" % name, va, fa, ua, img, nrm, glo, views=((-48, 6), (-90, 2), (40, 8)), samples=14, dist=1.75, strength=2.0)


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for nm, spec in (("BlightedWolf", WOLF), ("ThornbackBoar", BOAR), ("BlightedMonkey", MONKEY), ("BlightedHyena", HYENA)):
        if not want or nm in want:
            grown(nm, spec)
