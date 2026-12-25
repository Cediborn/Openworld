"""The Bearer: the elephant of red sandstone that carried the stone of Pride for a thousand years (act 3).

Its shape is measured on the user's own sheet (production/qa/reference/act3/bearer.jpg; every number below in
"px" is a pixel of that picture, 1 px = 12.5 cm) and built up from sections, limbs and shells, then carved: joints,
wrinkles, a braided girth, weather. Colours come from the stone itself (assets/ground/sandstone_rough.jpg), dust lies on
what faces up. The little palace on its back, the stairs and the chains are another file (howdah.py).

    python bearer.py [--draft] [--shape]        (bpy, numpy, scipy, scikit-image, pyfqmr, xatlas; ~/bpyenv)

Writes game/assets/creatures/Bearer.glb (skinned: Body, Neck, Head, Trunk1-6, Ear, Tail, legs of three) and
Bearer_glow.png (its eyes). Metres, Y up, it looks to -Z, its feet at 0. Author: Claude (NAMAROTH).
"""
import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "crowns"))
import carve as C  # noqa: E402  (bpy first)
from carve import bpy, fbm, noise, np, rig, sculpt, step  # noqa: E402
import cv2  # noqa: E402
from scipy import ndimage  # noqa: E402
from scipy.interpolate import PchipInterpolator  # noqa: E402

DRAFT, SHAPE = "--draft" in sys.argv, "--shape" in sys.argv
PX = 0.125
VOX = 0.10 if DRAFT or SHAPE else 0.062
GROUND = os.path.join(C.GAME, "assets", "ground")


def zz(x):
    """The side view's x -> metres along the animal (the palace stands over 0)."""
    return (np.asarray(x, float) - 248.0) * PX


def yy(y):
    return (229.0 - np.asarray(y, float)) * PX


def at(x, y, side=0.0):
    return np.array([side * PX, float(yy(y)), float(zz(x))])


# ---------- The field: more than 0 is stone ----------

LO, HI = np.array([-5.1, -0.35, -10.9]), np.array([5.1, 12.6, 5.8])


def grid():
    n = np.ceil((HI - LO) / VOX).astype(int) + 1
    X, Y, Z = np.meshgrid(*[LO[i] + np.arange(n[i]) * VOX for i in range(3)], indexing="ij")
    return X.astype(np.float32), Y.astype(np.float32), Z.astype(np.float32)


def smax(a, b, k):
    if k <= 0:
        return np.maximum(a, b)
    h = np.clip(0.5 + 0.5 * (a - b) / k, 0, 1)
    return b + (a - b) * h + k * h * (1 - h)


def ball(P, c, r, power=2.0):
    """An ellipsoid."""
    q = sum(np.abs((P[i] - c[i]) / r[i]) ** power for i in range(3)) ** (1 / power)
    return ((1 - q) * min(r)).astype(np.float32)


def tube(P, pts, radii, flat=(1.0, 1.0, 1.0)):
    """A limb through the points, thick as the radii say (metres); flat squeezes it along an axis."""
    f = np.asarray(flat, float)
    out = None
    for i in range(len(pts) - 1):
        a, b = np.asarray(pts[i], float), np.asarray(pts[i + 1], float)
        d = b - a
        L2 = max(float((d / f) @ (d / f)), 1e-9)
        t = sum((P[k] - a[k]) / f[k] * (d[k] / f[k]) for k in range(3)) / L2
        t = np.clip(t, 0, 1)
        q = np.sqrt(sum(((P[k] - a[k] - t * d[k]) / f[k]) ** 2 for k in range(3)))
        e = (radii[i] + (radii[i + 1] - radii[i]) * t) - q
        out = e if out is None else np.maximum(out, e)
    return (out * min(1.0, float(f.min()))).astype(np.float32)


def curve(pts, n=6):
    """More points, on a smooth line through these (rows may carry a radius too)."""
    p = np.asarray(pts, float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p[:, :3], axis=0), axis=1))])
    t = np.unique(np.concatenate([np.linspace(a, b, n, endpoint=False) for a, b in zip(s[:-1], s[1:])] + [[s[-1]]]))
    return PchipInterpolator(s, p)(t)


# The barrel: x, top, bottom, half as wide (px)
BODY = [(210, 158, 170, 4), (213, 151, 177, 11), (218, 144.5, 183, 16), (224, 141, 187, 19.5), (232, 139.5, 190.5, 22), (242, 139, 192.5, 23.4), (252, 139, 194, 23.8), (262, 139, 194.5, 23.6),
        (270, 141, 193, 22.6), (276, 145.5, 189, 20.2), (281, 152, 183, 16.0), (285, 159, 177, 10.0), (287.5, 166, 171, 4)]
TRUNK = [(196, 150, 9.0), (191, 160, 7.9), (188, 171, 6.8), (187, 182, 5.7), (187, 193, 4.75), (187.2, 203, 4.0), (188, 212, 3.4), (190.2, 218.4, 2.95), (193.6, 220.8, 2.45), (196.4, 219.6, 1.7)]
TUSK = [(200, 163, 10.6, 3.5), (195, 172, 11.6, 3.1), (190.5, 181, 12.6, 2.6), (184, 189, 12.6, 2.1), (176.5, 194, 11.0, 1.5), (168.6, 195.6, 8.4, 0.35)]
TAIL = [(284, 156, 2.6), (287.3, 166, 1.9), (287.6, 178, 1.35), (286.6, 190, 1.0), (287.4, 197, 0.9)]
FORE = [(226, 158, 16.0, 10.0), (224, 176, 14.8, 8.6), (223.4, 190, 13.6, 7.6), (224.2, 202, 13.4, 6.7), (224, 213, 13.5, 6.3), (223.2, 221, 13.6, 7.2)]
HIND = [(271, 158, 14.5, 13.0), (272, 174, 14.4, 11.6), (271.4, 186, 13.4, 9.6), (272.6, 198, 13.0, 7.6), (274, 209, 13.0, 6.6), (273.8, 220, 13.2, 7.4)]
EAR = [(14, 141), (17, 139), (22, 137.4), (27, 138), (31.5, 142), (35.2, 149), (36.3, 152), (34.4, 153.4), (33.2, 157), (30.4, 158.4), (29.6, 161.4), (26.4, 163.4), (23.6, 168.4), (19.8, 170.4), (16.4, 167.4), (14.4, 160)]


def ear_place(p):
    """A place -> (out from the head, up, through the ear) in metres; the ear stands back from the head like a sail."""
    a = np.arctan2(17.0, 22.0)
    o = at(205.5, 150, 14)
    dx, dy, dz = np.abs(p[0]) - o[0], p[1] - o[1], p[2] - o[2]
    u = dx * np.cos(a) + dz * np.sin(a)
    w = -dx * np.sin(a) + dz * np.cos(a)
    # hollow like a hand, its edge rolled forward
    r = np.hypot(u / 2.6, dy / 2.2)
    bend = 0.42 * np.exp(-((r - 0.45) / 0.5) ** 2) - 0.30 * step(0.80, 1.35, r) + 0.07 * np.sin(dy * 3.1 + 0.6) * step(0.9, 2.2, u)
    return u, dy, w - bend


def ear_field(P):
    u, y, w = ear_place(P)
    k = 0.02
    pts = np.array([((a - 14) * PX * np.hypot(22, 17) / 22, (150 - b) * PX) for a, b in EAR])
    lo = pts.min(0) - 0.8
    q = np.round((pts - lo) / k).astype(np.int32)
    size = np.ceil((pts.max(0) + 0.8 - lo) / k).astype(int)
    m = np.zeros((size[1], size[0]), np.uint8)
    cv2.fillPoly(m, [q], 1)
    d = (ndimage.distance_transform_edt(m) - ndimage.distance_transform_edt(1 - m)) * k
    d = ndimage.gaussian_filter(d, 4)
    d2 = ndimage.map_coordinates(d, [(y - lo[1]) / k, (u - lo[0]) / k], order=1, mode="nearest")
    thick = 0.13 + 0.22 * np.exp(-np.clip(u, 0, None) / 0.5) + 0.06 * np.exp(-(d2 / 0.16) ** 2)
    return (smax(-smax(-d2, np.abs(w) - thick, 0.12), -9.0, 0)).astype(np.float32)


def parts(P):
    """Every part's own field, by name."""
    A = (np.abs(P[0]), P[1], P[2])        # both sides are alike
    out = {}
    b = np.array(BODY, float)
    s = [PchipInterpolator(zz(b[:, 0]), q) for q in ((yy(b[:, 1]) + yy(b[:, 2])) / 2, (b[:, 2] - b[:, 1]) * PX / 2, b[:, 3] * PX)]
    z = P[2][0, 0]
    zc = np.clip(z, zz(BODY[0][0]), zz(BODY[-1][0]))
    cy, hy, hx = [f(zc)[None, None] for f in s]
    past = np.abs(z - zc)[None, None]
    up = (P[1] - cy) / hy
    # fuller below the middle, sloping off above it, as a barrel hung from a spine
    wide = hx * (1 - 0.10 * np.clip(up, 0, 1) ** 1.5)
    q = (np.abs(A[0] / wide) ** 2.15 + np.abs(up) ** 2.15) ** (1 / 2.15)
    body = (1 - q) * np.minimum(hx, hy) * 0.9 - past
    body = smax(body, tube(A, [at(240, 142.5), at(262, 142.2), at(272, 146), at(281, 154.5), at(285.5, 163)], np.array([2.2, 2.4, 2.4, 2.2, 2.0]) * PX), 0.35)      # the spine
    out["Body"] = body.astype(np.float32)
    sh = ball(A, at(225, 163, 14.5), np.array([7.0, 15.5, 9.5]) * PX)                                                            # the shoulder
    hip = ball(A, at(272, 160, 13.0), np.array([8.8, 15.0, 11.5]) * PX)
    for name, pts, flat in (("Fore", FORE, (0.95, 1, 1.0)), ("Hind", HIND, (0.80, 1, 1.0))):
        c = curve([(*at(x, y, s_), r * PX) for x, y, s_, r in pts], 4)
        leg = tube(A, c[:, :3], c[:, 3], flat)
        x, _, s_, _ = pts[-1]
        foot = 1 - ((np.abs(A[0] - s_ * PX) / (8.3 * PX)) ** 2.3 + (np.abs(A[2] - zz(x - 0.7)) / (9.2 * PX)) ** 2.3) ** (1 / 2.3)
        # a cushion that spreads towards the ground
        low = np.clip(A[1] / yy(217.0), 0, 1)
        foot = np.minimum(foot * 8.0 * PX - 0.30 * low ** 1.6 + 0.02, np.minimum(yy(216.5) - A[1], A[1] + 0.4))
        leg = smax(leg, foot, 0.34)
        for a in np.radians([-62, -22, 20, 60]):                 # toenails
            n = at(x - 0.6, 226.6, s_) + np.array([np.sin(a) * 8.15 * PX, 0, -np.cos(a) * 9.1 * PX])
            leg = smax(leg, ball(A, n, np.array([1.75, 2.1, 1.45]) * PX, 2.6), 0.03)
        out[name] = leg
    out["Fore"] = smax(out["Fore"], sh, 0.5)
    out["Hind"] = smax(out["Hind"], hip, 0.6)
    # Neck and head: a high double brow, hollow temples, full cheeks.
    neck = tube(A, [at(226, 158), at(214, 154)], np.array([15.5, 14.0]) * PX, (0.95, 1.0, 1.0))
    out["Neck"] = neck
    head = ball(A, at(206.0, 148.0), np.array([13.6, 15.2, 13.0]) * PX, 2.2)
    head = smax(head, ball(A, at(206, 139.8, 3.6), np.array([8.4, 7.4, 9.6]) * PX), 0.35)
    head = smax(head, ball(A, at(204.0, 160.5, 4.5), np.array([8.0, 11.5, 10.0]) * PX), 0.5)
    head = smax(head, tube(A, [at(207, 158, 9.5), at(200, 164, 10.8), at(195, 173, 11.6)], np.array([5.2, 4.6, 3.9]) * PX), 0.4)             # where the tusks are set
    head = smax(head, tube(A, [at(208, 167, 0), at(200, 171.5, 0), at(194.8, 176.8, 0)], np.array([6.0, 4.2, 1.5]) * PX, (1.1, 1, 1)), 0.4)     # the lower lip
    brow = tube(A, [at(191.6, 148.4, 9.0), at(195.4, 147.0, 13.0), at(201.5, 148.4, 13.8)], np.array([1.5, 1.8, 1.2]) * PX)
    head = smax(head, brow, 0.22)
    head = -smax(-head, ball(A, at(203.5, 142.6, 15.6), np.array([4.2, 3.6, 5.0]) * PX), 0.45)      # the temple's hollow
    head = -smax(-head, ball(A, at(195.6, 153.4, 15.6), np.array([3.2, 2.5, 3.4]) * PX), 0.22)      # and the eye's
    head = smax(head, tube(A, [at(192.4, 151.6, 12.4), at(195.6, 150.9, 13.9), at(199.4, 152.8, 13.8)], np.array([0.6, 0.85, 0.55]) * PX), 0.08)
    head = smax(head, tube(A, [at(192.8, 155.0, 12.4), at(195.8, 156.3, 13.7), at(199.4, 154.4, 13.8)], np.array([0.5, 0.75, 0.55]) * PX), 0.08)
    out["Head"] = head.astype(np.float32)
    out["Eye"] = ball(A, at(195.8, 153.5, 12.6), np.array([1.55, 1.55, 1.55]) * PX)
    t = curve([(*at(x, y), r * PX) for x, y, r in TRUNK], 5)
    trunk = tube(A, t[:, :3], t[:, 3], (1.06, 1, 1))
    trunk = smax(trunk, tube(A, [at(193, 149.5, 0), at(187.5, 160, 0)], np.array([7.5, 7.0]) * PX, (1.15, 1, 1)), 0.4)
    out["Trunk"] = trunk
    k = curve([(*at(x, y, s_), r * PX) for x, y, s_, r in TUSK], 5)
    out["Tusk"] = tube(A, k[:, :3], k[:, 3])
    out["Ear"] = ear_field(P)
    q = curve([(*at(x, y), r * PX) for x, y, r in TAIL], 4)
    tail = tube(A, q[:, :3], q[:, 3])
    out["Tail"] = smax(tail, ball(A, at(287.9, 200.2), np.array([1.25, 4.0, 1.25]) * PX), 0.10)
    # Its harness, cut from the same stone: the cloth under the palace, a girth round the rump, a strap over the shoulder.
    skin = smax(smax(body, sh, 0.5), hip, 0.6)
    skin = smax(smax(smax(skin, neck, 0.5), out["Hind"], 0.45), out["Fore"], 0.45)
    side = lambda a0, a1, y1: np.minimum(np.minimum(P[2] - zz(a0), zz(a1) - P[2]), P[1] - yy(y1))
    cloth = side(228.5, 270.5, 151.5)
    out["Cloth"] = np.minimum(skin + 0.17 + 0.09 * step(0.44, 0.34, cloth), cloth * 1.6).astype(np.float32)
    belt = np.minimum(1.9 * PX - np.abs(P[1] - yy(169.0) + 0.05 * (P[2] - zz(275))), P[2] - zz(262.5))
    out["Girth"] = np.minimum(skin + 0.20, belt * 1.6).astype(np.float32)
    a, e = at(212.5, 172), at(231.5, 149)
    d = e[1:] - a[1:]
    tt = np.clip(((P[1] - a[1]) * d[0] + (P[2] - a[2]) * d[1]) / (d @ d), 0, 1)
    off = np.hypot(P[1] - a[1] - tt * d[0], P[2] - a[2] - tt * d[1])
    out["Strap"] = np.minimum(np.minimum(skin + 0.17, (1.6 * PX - off) * 1.6), A[0] - 7 * PX).astype(np.float32)
    return out


BLEND = {"Fore": 0.34, "Hind": 0.34, "Neck": 0.50, "Head": 0.40, "Eye": 0.0, "Trunk": 0.45, "Tusk": 0.10, "Ear": 0.22, "Tail": 0.18, "Cloth": 0.05, "Girth": 0.04, "Strap": 0.04}


def whole(ps):
    f = ps["Body"]
    for k, b in BLEND.items():
        f = smax(f, ps[k], b)
    return f


def shape():
    P = grid()
    ps = parts(P)
    f = np.minimum(whole(ps), P[1] + 0.0)          # flat on the ground
    return ps, f


def own(ps, name, v):
    return ndimage.map_coordinates(ps[name], ((v - LO) / VOX).T, order=1, mode="nearest")


# ---------- Carving and colour ----------

def along(v, pts):
    """How far along a line (metres) each point is, and how far from it."""
    p = np.asarray(pts, float)
    best, run, s = np.full(len(v), 1e9), np.zeros(len(v)), 0.0
    for a, b in zip(p[:-1], p[1:]):
        d = b - a
        L = np.linalg.norm(d)
        t = np.clip((v - a) @ d / (L * L), 0, 1)
        q = np.linalg.norm(v - a - t[:, None] * d, axis=1)
        near = q < best
        run, best = np.where(near, s + t * L, run), np.minimum(best, q)
        s += L
    return run, best


def stone(tex, v, n, tile):
    """The photo of the stone, laid on from three sides."""
    h, w = tex.shape[:2]
    k = np.abs(n) ** 4
    k /= k.sum(1, keepdims=True)
    out = 0
    for i, (a, b) in enumerate(((2, 1), (0, 2), (0, 1))):
        c = [(-v[:, b] / tile % 1) * h, (v[:, a] / tile % 1) * w]
        out = out + k[:, i:i + 1] * np.stack([ndimage.map_coordinates(tex[..., q], c, order=1, mode="wrap") for q in range(tex.shape[2])], 1)
    return out


def carve_it(ps, v, f):
    """What is cut into it, in metres outwards, and its colours."""
    n = sculpt.normals(v, f)
    has = {k: own(ps, k, v) for k in ps}
    top = np.max([has[k] for k in ps], 0)
    is_ = {k: step(-0.10, 0.0, has[k] - top) for k in ps}
    d = np.zeros(len(v))
    # Skin: rings on the trunk, folds at the knees, loose folds on neck and flank.
    t = curve([at(x, y) for x, y, _ in TRUNK], 5)
    run, _ = along(v, t)
    front = 0.35 + 0.65 * step(0.3, -0.7, n[:, 2])
    w = run + 0.10 * fbm(v, 0.9, 21, 2) + 0.05 * np.abs(v[:, 0])
    ring = np.abs(np.sin(w * np.pi / 0.27)) ** 0.5
    d += is_["Trunk"] * step(1.2, 2.6, run) * (ring - 0.72) * 0.075 * front * (0.5 + 0.7 * noise(v, 0.8, 22))
    for key, lo, hi in (("Fore", 183, 207), ("Hind", 188, 212)):
        w = v[:, 1] + 0.10 * fbm(v, 1.0, 23, 2) + 0.06 * np.sin(v[:, 2] * 2.4)
        ring = np.abs(np.sin(w * np.pi / 0.33)) ** 0.5
        zone = step(yy(hi), yy(hi - 5), v[:, 1]) * step(yy(lo), yy(lo + 6), v[:, 1])
        d += is_[key] * zone * (ring - 0.75) * 0.06 * (0.4 + 0.8 * noise(v, 0.7, 24))
    big = fbm(v * np.array([1, 0.45, 1]), 0.55, 25, 3)
    fold = 1 - np.clip(np.abs(big) / 0.10, 0, 1)
    soft = np.clip(is_["Body"] + is_["Fore"] + is_["Hind"] + is_["Neck"] + is_["Ear"] * 0.6, 0, 1) * step(yy(205), yy(195), v[:, 1])
    d -= soft * fold ** 2 * 0.055
    # Weather: beds of the stone, pits, corners knocked off.
    beds = noise(v * np.array([0.25, 3.4, 0.25]) + 0.35 * fbm(v, 0.5, 27, 2)[:, None], 1.0, 26)
    d += (beds - 0.5) * 0.045
    d += fbm(v, 1.3, 28, 3) * 0.035 + fbm(v, 6.0, 29, 3) * 0.012
    pit = noise(v, 3.3, 30)
    d -= step(0.76, 0.90, pit) * 0.045
    # Joints: long cracks that open here and there.
    warp = v + 0.42 * np.stack([fbm(v, 0.75, 40 + i, 4, 0.6) for i in range(3)], 1)
    seeds = v[C.seeds_on(v[::7], 2.3, 3) * 7]
    _, gap = C.blocks(warp, seeds)
    open_ = step(0.44, 0.74, noise(v, 0.42, 31) * 0.7 + noise(v, 1.3, 36) * 0.3)
    wide = 0.012 + 0.050 * open_ * (0.4 + 0.9 * noise(v, 2.6, 35))
    crack = (1 - step(wide * 0.25, wide, gap)) * np.clip(0.10 + 1.1 * open_, 0, 1)
    fine = (1 - step(0.004, 0.030, np.abs(fbm(warp, 1.1, 33, 2)))) * step(0.52, 0.70, noise(v, 0.6, 34))
    d -= crack * 0.10 + fine * 0.030
    # The harness is worked: a braid on the girth and round the cloth, bells on the strap.
    u = np.arctan2(v[:, 0], v[:, 2] - zz(262)) * 3.0
    y = (v[:, 1] - yy(169.0) + 0.05 * (v[:, 2] - zz(275))) / (1.9 * PX)
    d += is_["Girth"] * (C.braid(u / 0.85, y) - 0.5) * 0.09
    edge = np.minimum(np.minimum(v[:, 2] - zz(228.5), zz(270.5) - v[:, 2]), v[:, 1] - yy(151.5))
    on = is_["Cloth"] * step(0.42, 0.36, edge)
    which = np.where(v[:, 1] - yy(151.5) < edge + 0.02, v[:, 2], np.hypot(v[:, 0], v[:, 1]))
    d += on * (C.braid(which / 0.8, (edge - 0.20) / 0.20) - 0.5) * 0.07
    a, e = at(212.5, 172), at(231.5, 149)
    run2, off2 = along(v * np.array([0, 1, 1]), [a * np.array([0, 1, 1]), e * np.array([0, 1, 1])])
    bell = np.clip(1 - np.hypot((run2 % 0.42) - 0.21, off2) / 0.16, 0, 1) ** 0.5
    d += is_["Strap"] * bell * 0.13
    smooth_ = np.clip(is_["Tusk"] + is_["Eye"], 0, 1)
    d = d * (1 - 0.80 * smooth_) - is_["Tusk"] * 0.012 * np.abs(np.sin(along(v, [at(x, y, 0) for x, y, _, _ in TUSK])[0] * 9))
    v2 = v + n * d[:, None]
    n2 = sculpt.normals(v2, f)
    # Colour.
    tex = cv2.imread(os.path.join(GROUND, "sandstone_rough.jpg"))[..., ::-1].astype(np.float32) / 255
    grain = stone(tex, v, n, 3.1)
    lum = grain @ np.array([0.3, 0.59, 0.11])
    grain = grain / max(lum.mean(), 1e-3)
    tone = noise(v, 0.35, 50)
    base = C.mix(np.array([0.575, 0.400, 0.320]), np.array([0.690, 0.485, 0.385]), tone)
    base = C.mix(base, np.array([0.665, 0.415, 0.315]), step(0.55, 0.85, noise(v, 0.55, 51)) * 0.6)
    base = C.mix(base, np.array([0.520, 0.375, 0.310]), step(0.45, 0.15, beds) * 0.5)
    col = base * (0.45 + 0.55 * grain)
    deep = ndimage.gaussian_filter1d(np.zeros(1), 1)[0] + np.clip(-d / 0.10, 0, 1)
    col = C.mix(col, col * np.array([0.50, 0.45, 0.43]), np.clip(crack * 0.9 + fine * 0.6 + deep * 0.45, 0, 1))
    dust = step(0.12, 0.85, n2[:, 1] * 0.75 + n[:, 1] * 0.25 + 0.22 * fbm(v, 0.8, 52, 3))
    col = C.mix(col, np.array([0.735, 0.585, 0.440]) * (0.80 + 0.25 * lum / lum.mean())[:, None], dust * 0.72 * (1 - 0.6 * crack))
    rub = step(yy(214), yy(229), v[:, 1])                      # sand worn into its feet
    col = C.mix(col, np.array([0.70, 0.52, 0.375]) * (0.85 + 0.2 * noise(v, 2.0, 53))[:, None], rub * 0.6)
    col = C.mix(col, np.array([0.660, 0.555, 0.430]) * (0.72 + 0.40 * noise(v * np.array([3, 1, 1]), 1.6, 54))[:, None] * (1 - 0.45 * crack)[:, None], is_["Tusk"] * step(0.7, 1.6, along(v, [at(x, y, 0) for x, y, _, _ in TUSK])[0]))
    col = C.mix(col, col * np.array([1.10, 0.90, 0.80]), np.clip(is_["Girth"] + is_["Cloth"] + is_["Strap"], 0, 1) * 0.55)
    col = C.mix(col, np.array([0.10, 0.07, 0.055]), is_["Eye"] * 0.9)
    A = np.abs(v[:, 0])
    pupil = np.linalg.norm(np.stack([A, v[:, 1], v[:, 2]], 1) - (at(195.8, 153.5, 12.6) + np.array([0.155, 0.0, -0.095])), axis=1)
    glow = np.stack([is_["Eye"] * step(0.11, 0.04, pupil), np.zeros(len(v)), np.zeros(len(v))], 1)
    return v2, np.clip(col, 0, 1), glow


# ---------- Bones ----------

def bones():
    B = [("Body", None, at(250, 160)), ("Neck", "Body", at(221, 154)), ("Head", "Neck", at(209, 152))]
    t = curve([at(x, y) for x, y, _ in TRUNK], 12)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(t, axis=0), axis=1))])
    for i, d in enumerate((1.35, 2.75, 4.15, 5.55, 6.9, 8.1)):
        B.append(("Trunk%d" % (i + 1), "Head" if i == 0 else "Trunk%d" % i, np.array([np.interp(d, s, t[:, k]) for k in range(3)])))
    for sd, sg in (("L", 1), ("R", -1)):
        m = np.array([sg, 1, 1])
        B += [("Ear1_" + sd, "Head", at(206, 149, 14.5) * m), ("Ear2_" + sd, "Ear1_" + sd, at(214, 151, 25) * m)]
        B += [("Fore1_" + sd, "Body", at(225, 166, 14.5) * m), ("Fore2_" + sd, "Fore1_" + sd, at(223.8, 196, 13.4) * m), ("Fore3_" + sd, "Fore2_" + sd, at(224, 217.5, 13.5) * m)]
        B += [("Hind1_" + sd, "Body", at(271.5, 166, 13.5) * m), ("Hind2_" + sd, "Hind1_" + sd, at(271.0, 191, 13.2) * m), ("Hind3_" + sd, "Hind2_" + sd, at(274, 217, 13.1) * m)]
    q = curve([at(x, y) for x, y, _ in TAIL], 8)
    for i, k in enumerate((2, 11, 20, 29)):
        B.append(("Tail%d" % (i + 1), "Body" if i == 0 else "Tail%d" % i, q[min(k, len(q) - 1)]))
    return B


def weights(ps, v, B):
    """The barrel is one stone (a palace stands on it); everything else bends at its joints."""
    names = [b[0] for b in B]
    head = {b[0]: np.asarray(b[2]) for b in B}
    W = np.zeros((len(v), len(names)))
    A = np.abs(v[:, 0])
    y, z = v[:, 1], v[:, 2]
    i = names.index
    F = {k: own(ps, k, v) for k in ps}
    rest = np.ones(len(v))

    def take(share, cols):
        """share of what is left goes to these bones: [(name, part)]"""
        nonlocal rest
        for nm, q in cols:
            W[:, i(nm)] += rest * share * q
        rest = rest * (1 - share)
    # Tail
    run, off = along(v, [head["Tail%d" % k] for k in (1, 2, 3, 4)])
    L = [np.linalg.norm(head["Tail%d" % (k + 1)] - head["Tail%d" % k]) for k in (1, 2, 3)]
    s = np.cumsum([0] + L)
    mine = step(-0.04, 0.10, F["Tail"] - np.maximum(F["Body"], F["Hind"])) * step(zz(283), zz(286), z)
    a2, a3, a4 = [step(s[k] - 0.5, s[k] + 0.5, run + (np.linalg.norm(v - head["Tail4"], axis=1) * (y < head["Tail4"][1]) if k == 3 else 0)) for k in (1, 2, 3)]
    take(mine, [("Tail4", a4), ("Tail3", (1 - a4) * a3), ("Tail2", (1 - a4) * (1 - a3) * a2), ("Tail1", (1 - a4) * (1 - a3) * (1 - a2))])
    # Ears
    u, _, _ = ear_place(v.T)
    mine = step(-0.05, 0.12, F["Ear"] - np.maximum(np.maximum(F["Head"], F["Neck"]), np.maximum(F["Body"], F["Fore"]))) * step(0.05, 0.9, u)
    e2 = step(1.1, 2.3, u)
    for sd, sg in (("L", 1), ("R", -1)):
        take(mine * (v[:, 0] * sg > 0), [("Ear2_" + sd, e2), ("Ear1_" + sd, 1 - e2)])
    # Trunk: from bone to bone along its line
    line = [head["Head"] * 0 + at(196, 150)] + [head["Trunk%d" % k] for k in range(1, 7)] + [at(196.4, 219.6)]
    run, off = along(v, line)
    s = np.concatenate([[0], np.cumsum([np.linalg.norm(b - a) for a, b in zip(line[:-1], line[1:])])])
    mine = step(-0.10, 0.15, F["Trunk"] - np.max([F["Head"] - 0.05, F["Tusk"], F["Fore"], F["Body"]], 0)) * step(s[1] - 0.9, s[1] + 0.5, run)
    q = [step(s[k] - 0.55, s[k] + 0.55, run) for k in range(1, 7)]
    left = np.ones(len(v))
    cols = []
    for k in range(6, 0, -1):
        cols.append(("Trunk%d" % k, left * q[k - 1] if k > 1 else left))
        left = left * (1 - q[k - 1])
    take(mine, cols)
    # Legs
    for nm, c in (("Fore", head["Fore1_L"]), ("Hind", head["Hind1_L"])):
        k2, k3 = head[nm + "2_L"], head[nm + "3_L"]
        belly = yy(181) if nm == "Fore" else yy(184)
        far = np.hypot((A - k2[0]) * 1.1, z - k2[2])
        mine = step(belly + 1.7, belly - 0.6, y) * step(2.35, 1.35, far) * (1 - step(0.0, 0.25, np.maximum(F["Head"], np.maximum(F["Trunk"], F["Tusk"]))))
        lo = step(k2[1] + 0.75, k2[1] - 0.75, y)
        ft = step(k3[1] + 0.35, k3[1] - 0.30, y)
        for sd, sg in (("L", 1), ("R", -1)):
            take(mine * (v[:, 0] * sg > 0), [(nm + "3_" + sd, ft), (nm + "2_" + sd, lo * (1 - ft)), (nm + "1_" + sd, (1 - lo) * (1 - ft))])
    # Head and neck
    on = np.maximum(step(zz(214.5), zz(208), z + 0.12 * (yy(155) - y)), step(-0.05, 0.1, np.maximum(F["Tusk"], F["Trunk"]) - F["Body"])) * step(yy(182), yy(176), y + 100 * (z < zz(204)))
    take(on, [("Head", 1.0)])
    take(step(zz(228), zz(216), z + 0.10 * (yy(155) - y)) * step(yy(180), yy(170), y), [("Neck", 1.0)])
    take(np.ones(len(v)), [("Body", 1.0)])
    j = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, j, 1)
    w[w < 0.02] = 0
    return j.astype(np.uint16), (w / w.sum(1, keepdims=True)).astype(np.float32)


def straight(v, n, f):
    """No normal of nothing: where a thin fold's two sides cancel out, a point takes that of its largest face. (A phone
    paints everything round such a point black.)"""
    c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    a = np.linalg.norm(c, axis=1)
    order = np.argsort(a)
    best = np.zeros_like(n)
    for k in range(3):
        best[f[order, k]] = c[order] / np.maximum(a[order], 1e-12)[:, None]
    bad = (np.linalg.norm(n, axis=1) < 0.5) | ((n * best).sum(1) < 0.05)
    print("%d points with no way of their own" % bad.sum())
    return np.where(bad[:, None], best, n)


def check(v, j, w, names):
    """Every foot hangs on its own leg. (On 25 Dec 2026 the fore feet hung on the tip of the trunk, and nobody saw it.)"""
    for k, (sd, sg) in ((k, s) for k in ("Fore", "Hind") for s in (("L", 1), ("R", -1))):
        foot = (v[:, 1] < 1.0) & (np.sign(v[:, 0]) == sg) & ((v[:, 2] < 0) == (k == "Fore")) & (np.abs(v[:, 0]) > 0.75) & (np.abs(v[:, 2]) < 4.6)
        mine = np.where(j[foot] == names.index(k + "3_" + sd), w[foot], 0).sum(1)
        assert mine.min() > 0.9, "%s_%s: a foot hangs on %s" % (k, sd, names[j[foot][mine.argmin()][0]])


def quick(v, f, col, path, views):
    """A fast look at the shape."""
    n = sculpt.normals(v, f)
    ims = []
    for az in views:
        a = np.radians(az)
        r = np.array([np.cos(a), 0, np.sin(a)])
        d = np.array([-np.sin(a), 0, np.cos(a)])            # towards the eye
        s = 42.0
        px = np.stack([v @ r * s + 340, 560 - v[:, 1] * s], 1)
        depth = v @ d
        o = np.argsort(depth[f].mean(1))
        light = np.array([0.35, 0.75, 0.0]) + d * 0.55
        light /= np.linalg.norm(light)
        sh = np.clip(n @ light, 0, 1) * 0.85 + 0.22
        im = np.full((580, 700, 3), 215, np.uint8)
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) @ d
        c = (col[f].mean(1) * sh[f].mean(1)[:, None] * 255).clip(0, 255)[:, ::-1]
        q = np.round(px * 16).astype(np.int32)
        for t in o[fn[o] > 0]:
            cv2.fillConvexPoly(im, q[f[t]], c[t].tolist(), cv2.LINE_AA, 4)
        ims.append(im)
    cv2.imwrite(path, np.hstack(ims))


def main():
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ps, f_ = shape()

    class MD:
        vox, lo = VOX, LO
    v, f, pieces = sculpt.mesh_from(MD, f_, 10 ** 8 if not SHAPE else 60000)
    print("%d points in %d pieces, %.0f s" % (len(v), pieces, time.time() - t0), flush=True)
    v = C.smooth(v, f, 2)
    if SHAPE:
        quick(v, f, np.tile(np.array([0.66, 0.48, 0.40]), (len(v), 1)), "/tmp/bearer_shape.png", (-90, 180, 130))
        return
    v, f = C.subdivide(v, f)
    v = C.smooth(v, f, 2)
    v2, col, glow = carve_it(ps, v, f)
    print("carved %d points, %.0f s" % (len(v2), time.time() - t0), flush=True)
    import pyfqmr
    size = 1024 if DRAFT else 2048
    out = []
    for name, tris in (("Bearer", 30000), ("Bearer_lite", 11000)):
        sm = pyfqmr.Simplify()
        sm.setMesh(v2, f)
        sm.simplify_mesh(target_count=tris, aggressiveness=4, preserve_border=True, verbose=False)
        lv, lf, _ = sm.getMesh()
        out.append((name, np.asarray(lv, float), np.asarray(lf, np.int64)))
    B = bones()
    maps = C.unwrap([(a, b) for _, a, b in out[:1]], size)
    name, lv, lf = out[0]
    vm, lf2, uv = maps[0]
    va, nn = lv[vm], straight(lv[vm], sculpt.normals(lv, lf)[vm], lf2)
    hi = C.to_blender("high", v2, f, {"Col": col, "Glow": glow})
    alb, nrm, glo = C.bake(hi, va, lf2, uv, size, ao=1.1, cage=0.16, glow_size=256)
    bpy.data.objects.remove(hi)
    print("baked, %.0f s" % (time.time() - t0), flush=True)
    j, w = weights(ps, va, B)
    check(va, j, w, [b[0] for b in B])
    np.savez_compressed("/tmp/bearer.npz", v=va, f=lf2, uv=uv, n=nn, img=alb, nrm=nrm, glo=glo, j=j, w=w)
    rig.write_glb("/tmp/Bearer.glb" if DRAFT else os.path.join(C.OUT, "Bearer.glb"), "Bearer", va, nn, uv, lf2, j, w, B, alb, normal_img=nrm, jpeg_quality=92)
    g = cv2.resize(glo, (256, 256), interpolation=cv2.INTER_AREA)
    cv2.imwrite("/tmp/Bearer_glow.png" if DRAFT else os.path.join(C.OUT, "Bearer_glow.png"), (np.clip(g, 0, 1)[..., ::-1] * 255).astype(np.uint8))
    print("%d triangles, %d bones, %.0f s" % (len(lf2), len(B), time.time() - t0), flush=True)
    C.picture("/tmp/bearer.jpg", va, lf2, uv, alb, nrm, glo, views=((-90, 1), (-40, 4), (-8, 3)), samples=8, dist=1.75, strength=1.6, res=(760, 640))


if __name__ == "__main__":
    main()
