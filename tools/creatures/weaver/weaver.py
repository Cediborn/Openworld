"""The Weaver of Kwaeso, from the owner's sheet (production/qa/reference/act4/weaver.jpg): a spider as big as a hut, its long
body covered in beads like kente, black legs with gold joints, moss and river stones on its back, clever dark eyes.
    python weaver.py            -> game/assets/creatures/Weaver.glb
Each leg has two bones (upper, lower): scripts/weaver.gd sets its feet down and bends them. Model space: faces -Z, metres.
Author: Claude (NAMAROTH)."""
import math, os, sys
import numpy as np
import cv2
from scipy import ndimage
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "refmodel"))
import rig  # noqa: E402
OUT = os.path.join(HERE, "..", "..", "..", "game", "assets", "creatures", "Weaver.glb")
K = 0.0157          # metres to a pixel of the sheet
S = 2048
rng = np.random.default_rng(12)
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1))
px = lambda x, y: np.array([0.0, (537 - y) * K, (x - 655) * K])          # a place on the side figure
BONES = [("Root", None, px(655, 366)), ("Abdomen", "Root", px(686, 358)), ("Jaw_L", "Root", np.array([-7 * K, 143 * K, -42 * K])), ("Jaw_R", "Root", np.array([7 * K, 143 * K, -42 * K])),
    ("Palp_L", "Root", np.array([-20 * K, 146 * K, -38 * K])), ("Palp_R", "Root", np.array([20 * K, 146 * K, -38 * K]))]
# each leg: coxa, knee, second joint, ankle, foot (px sideways, up, back); right side, mirrored for the left
LEGS = [[(27, 152, -24), (50, 172, -56), (64, 92, -84), (73, 24, -101), (75, 0, -106)],
        [(31, 151, -8), (76, 158, -29), (103, 84, -40), (118, 22, -46), (122, 0, -48)],
        [(31, 151, 10), (72, 156, 28), (101, 84, 37), (117, 22, 42), (121, 0, 44)],
        [(27, 152, 27), (52, 184, 66), (68, 98, 100), (81, 26, 125), (85, 0, 133)]]
for i, l in enumerate(LEGS):
    for s_, sg in (("L", -1), ("R", 1)):
        q = [np.array([p[0] * sg, p[1], p[2]]) * K for p in l]
        BONES += [("Leg%d_%s_Upper" % (i + 1, s_), "Root", q[0]), ("Leg%d_%s_Lower" % (i + 1, s_), "Leg%d_%s_Upper" % (i + 1, s_), q[1])]
NAMES = [b[0] for b in BONES]
V, N_, U, F, J, W = [], [], [], [], [], []
count = 0
img = np.zeros((S, S, 3), np.float32); hgt = np.zeros((S, S), np.float32); gloss = np.zeros((S, S), np.float32)
BOX = dict(abd=(0, 0, 1240, 2048), thorax=(1260, 0, 788, 700), leg=(1260, 720, 380, 1328), jaw=(1660, 720, 180, 400), palp=(1860, 720, 180, 400), moss=(1660, 1140, 180, 180), stone=(1860, 1140, 180, 180), eye=(1660, 1340, 100, 100), spin=(1780, 1340, 180, 180))


def place(box, u, v):
    x, y, w, h = BOX[box]
    return np.stack([(x + 4 + u * (w - 8)) / S, (y + 4 + v * (h - 8)) / S], -1)


def add(P, F_, uv, bone, wt=None, nrm=None):
    """bone: a name, or (names, weights)"""
    global count
    P, F_ = np.asarray(P, float).reshape(-1, 3), np.asarray(F_, int)
    if nrm is None:
        key = np.unique(np.round(P, 5), axis=0, return_inverse=True)[1].ravel(); n = np.cross(P[F_[:, 1]] - P[F_[:, 0]], P[F_[:, 2]] - P[F_[:, 0]]); acc = np.zeros((key.max() + 1, 3))
        for k in range(3): np.add.at(acc, key[F_[:, k]], n)
        nrm = acc[key]; nrm = nrm / np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
    j = np.zeros((len(P), 4), np.uint16); w = np.zeros((len(P), 4), np.float32)
    if isinstance(bone, str): j[:, 0] = NAMES.index(bone); w[:, 0] = 1
    else:
        for i, (b, q) in enumerate(bone): j[:, i] = NAMES.index(b); w[:, i] = q
    V.append(P); N_.append(nrm); U.append(uv.reshape(-1, 2)); F.append(F_ + count); J.append(j); W.append(w); count += len(P)


def sheet(P, uv, bone, out):
    """a grid of points (r, c, 3), turned so that it faces away from the points in out"""
    r, c = P.shape[:2]; ii = np.arange(r * c).reshape(r, c); a, b, d, e = ii[:-1, :-1].ravel(), ii[:-1, 1:].ravel(), ii[1:, 1:].ravel(), ii[1:, :-1].ravel(); f = np.concatenate([np.stack([a, d, b], 1), np.stack([a, e, d], 1)]); X = P.reshape(-1, 3)
    n = np.cross(X[f[:, 1]] - X[f[:, 0]], X[f[:, 2]] - X[f[:, 0]]); m = X[f].mean(1) - np.asarray(out, float)[None] if np.ndim(out) == 1 else X[f].mean(1) - np.asarray(out).reshape(-1, 3)[f].mean(1); f = f[np.linalg.norm(n, axis=1) > 1e-10]
    n = np.cross(X[f[:, 1]] - X[f[:, 0]], X[f[:, 2]] - X[f[:, 0]]); m = X[f].mean(1) - (np.asarray(out, float)[None] if np.ndim(out) == 1 else np.asarray(out).reshape(-1, 3)[f].mean(1))
    if (n * m).sum() < 0: f = f[:, ::-1]
    add(X, f, uv, bone)


def tube(line, radii, bone, box, sides=9, v0=0.0, v1=1.0, sub=4):
    from scipy.interpolate import PchipInterpolator as Pc
    L = np.asarray(line, float); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))]; d /= d[-1]; t = np.unique(np.concatenate([np.linspace(0, 1, sub * (len(L) - 1) + 1), d])); C = np.stack([np.interp(t, d, L[:, i]) for i in range(3)], 1); R = np.interp(t, *zip(*radii)) if isinstance(radii[0], (tuple, list)) else np.interp(t, d, radii)
    T = np.gradient(C, axis=0); T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9); up = np.array([0, 1.0, 0.02]) if abs(T[0][1]) < 0.9 else np.array([0, 0.02, 1.0]); A = np.cross(T, up); A /= np.maximum(np.linalg.norm(A, axis=1, keepdims=True), 1e-9); B = np.cross(T, A); q = np.linspace(0, 2 * np.pi, sides + 1); P = C[:, None] + (A[:, None] * np.cos(q)[None, :, None] + B[:, None] * np.sin(q)[None, :, None]) * R[:, None, None]
    P[-1] = C[-1]; uu, vv = np.meshgrid(np.linspace(0, 1, sides + 1), v0 + (v1 - v0) * t); return P, place(box, uu, vv), np.repeat(C[:, None], sides + 1, 1), t


# ---------------------------------------------------------------- the long body
A0, A1 = px(666, 352), px(784, 270); axis = A1 - A0; LEN = np.linalg.norm(axis); axis /= LEN; side = np.array([1.0, 0, 0]); top = np.cross(axis, side); top = top if top[1] > 0 else -top
prof = lambda t: np.sin(np.pi * np.clip(t, 0, 1) ** 0.86) ** 0.62          # an egg, fuller toward the front
nt, na = 44, 48; t = np.linspace(0, 1, nt); a = np.linspace(-np.pi, np.pi, na + 1); r = prof(t); r[0] = r[-1] = 0; HW, HH = 38 * K, 36.5 * K
belly = 1 - 0.10 * (np.cos(a) < 0) * (-np.cos(a)); P = A0 + axis * (t[:, None, None] * LEN) + side * (np.sin(a)[None, :, None] * r[:, None, None] * HW) + top * ((np.cos(a) * belly)[None, :, None] * r[:, None, None] * HH + 0.10 * np.sin(np.pi * t)[:, None, None] * HH)
uu, vv = np.meshgrid((a / np.pi + 1) / 2, t); sheet(P, place("abd", uu, vv), "Abdomen", (A0 + A1) / 2); ABD = lambda t_, a_, out=0.0: A0 + axis * t_ * LEN + side * math.sin(a_) * (prof(t_) * HW + out) + top * (math.cos(a_) * (1 - 0.10 * max(-math.cos(a_), 0)) * (prof(t_) * HH + out) + 0.10 * math.sin(math.pi * t_) * HH)

# ---------------------------------------------------------------- the shield over its legs, its eyes, jaws, feelers
nb = 22; q = np.linspace(-np.pi, np.pi, 37); rows = np.linspace(0, 1, nb); C0 = px(650, 368); half = lambda ang: (34 + 3.5 * np.cos(ang) ** 2 - 5 * np.maximum(np.cos(ang), 0) ** 3, 42.0)
P = np.zeros((nb, 37, 3)); uv = np.zeros((nb, 37, 2))
for i, v in enumerate(rows):          # from the crown (0) over the rim (0.62) to underneath (1)
    if v < 0.62: k = v / 0.62; rad = math.sin(k * math.pi / 2) ** 0.92; h = 17.5 * math.cos(k * math.pi / 2) ** 0.8
    else: k = (v - 0.62) / 0.38; rad = 1.0 - 0.06 * math.sin(min(k * 6, 1) * math.pi) - 0.93 * step(0.12, 1, k); h = -13 * math.sin(k * math.pi / 2)
    w, l = half(q); ridge = 3.0 * np.exp(-((v - 0.30) / 0.2) ** 2) * (np.cos(q) > 0) * np.cos(q)
    P[i] = np.stack([np.sin(q) * w * rad * K, (h + ridge * (v < 0.62)) * K, -np.cos(q) * l * rad * K], 1) + C0; uv[i] = place("thorax", 0.5 + 0.49 * np.sin(q) * v, 0.5 - 0.49 * np.cos(q) * v)
sheet(P, uv, "Root", C0)
tb, tuv, tc, _ = tube([px(676, 366), px(684, 358), px(692, 350)], [9 * K, 7 * K, 12 * K], "Root", "palp", 10); sheet(tb, tuv, "Abdomen", tc)


def ball(c, r_, box, bone, squash=(1, 1, 1), n=(7, 10), turn=None):
    th = np.linspace(0, np.pi, n[0]); ph = np.linspace(0, 2 * np.pi, n[1] + 1); D = np.stack([np.sin(th)[:, None] * np.cos(ph)[None], np.repeat(np.cos(th)[:, None], n[1] + 1, 1), np.sin(th)[:, None] * np.sin(ph)[None]], -1) * r_ * np.asarray(squash)
    if turn is not None: up = turn / np.linalg.norm(turn); x_ = np.cross(up, [0.31, 0.2, 0.93]); x_ /= np.linalg.norm(x_); z_ = np.cross(x_, up); D = D[..., :1] * x_ + D[..., 1:2] * up + D[..., 2:] * z_
    uu, vv = np.meshgrid(np.linspace(0, 1, n[1] + 1), np.linspace(0, 1, n[0])); sheet(D + np.asarray(c, float), place(box, uu, vv), bone, np.asarray(c, float))


ball(np.array([0, 168, -29]) * K, 15 * K, "thorax", "Root", (1.42, 1.0, 1.0), (14, 22), np.array([0, 0.25, -1.0]))          # its face
for sg in (-1, 1):
    for x, y, z, r_ in ((7.2, 168, -44.0, 5.6), (17.0, 169, -37.5, 3.4), (11.5, 179, -38.0, 2.7), (20.5, 176, -28.0, 2.6)): ball(np.array([x * sg, y, z]) * K, r_ * K, "eye", "Root", n=(10, 16)); ball(np.array([x * sg - 0.30 * r_, y + 0.52 * r_, z - 0.76 * r_]) * K, r_ * 0.17 * K, "stone", "Root", n=(4, 6))
    s_ = "L" if sg < 0 else "R"
    P, uv, c, _ = tube([np.array(p) * K for p in ((7.5 * sg, 152, -34), (8.5 * sg, 143, -43), (9 * sg, 130, -47), (7.5 * sg, 119, -45), (4 * sg, 113, -42), (2.5 * sg, 110, -40))], [5 * K, 9 * K, 9.5 * K, 6 * K, 2.6 * K, 0.3 * K], None, "jaw", 11, sub=3); sheet(P, uv, "Jaw_" + s_, c)
    P, uv, c, _ = tube([np.array(p) * K for p in ((20 * sg, 148, -34), (26 * sg, 139, -44), (25 * sg, 122, -52), (21 * sg, 106, -52), (15 * sg, 96, -47))], [4 * K, 4.3 * K, 3.2 * K, 3.0 * K, 0.6 * K], None, "palp", 8, sub=3); sheet(P, uv, "Palp_" + s_, c)
for i, (dx, dy, r_) in enumerate(((0, 0, 7.5), (5, -8, 5), (-5, -8, 5), (0, -15, 5.5))):          # spinnerets
    c = A0 + axis * LEN * 0.985 + top * (dy * K * 0.8 - 0.02) + side * dx * K; ball(c, r_ * K * 0.8, "spin", "Abdomen", (1, 0.9, 1.15), (6, 8))

# ---------------------------------------------------------------- legs
for i, l in enumerate(LEGS):
    for s_, sg in (("L", -1), ("R", 1)):
        q_ = [np.array([p[0] * sg, p[1], p[2]]) * K for p in l]; n = "Leg%d_%s_" % (i + 1, s_)
        fr = [(0.0, 4.5 * K), (0.05, 6.6 * K), (0.12, 5.0 * K), (0.18, 5.4 * K), (0.5, 6.0 * K), (0.86, 4.9 * K), (0.93, 5.9 * K), (1.0, 5.3 * K)]; P, uv, c, _ = tube([q_[0], q_[0] * 0.5 + q_[1] * 0.5 + [0, 3 * K, 0], q_[1]], fr, None, "leg", 10, 0.0, 0.40, 9); P[-1] = P[-2] * 0.4 + c[-1] * 0.6; sheet(P, uv, n + "Upper", c)
        lo = [(0, 5.4 * K), (0.03, 5.6 * K), (0.10, 4.6 * K), (0.22, 5.6 * K), (0.42, 4.2 * K), (0.475, 5.2 * K), (0.52, 5.0 * K), (0.57, 3.5 * K), (0.80, 2.9 * K), (0.845, 3.6 * K), (0.88, 2.6 * K), (0.96, 1.9 * K), (1, 0.4 * K)]; P, uv, c, _ = tube([q_[1], q_[2], q_[3], q_[4]], lo, None, "leg", 9, 0.40, 1.0, 11); sheet(P, uv, n + "Lower", c)
        out = (q_[4] - q_[3]) * [1, 0, 1]; out /= np.linalg.norm(out)
        for e in (-0.5, 0.5):          # two small claws
            d = out * math.cos(e) + np.cross([0, 1, 0], out) * math.sin(e); P, uv, c, _ = tube([q_[4] + [0, 2.5 * K, 0], q_[4] + d * 3.5 * K + [0, 2.6 * K, 0], q_[4] + d * 6.5 * K + [0, 0.2 * K, 0]], [1.1 * K, 0.9 * K, 0.15 * K], None, "jaw", 5, sub=2); sheet(P, uv, n + "Lower", c)

# ---------------------------------------------------------------- moss and stones
def blades(places, bone, size):
    P, f, uv = [], [], []
    for c, up in places:
        up = up / np.linalg.norm(up)
        for _ in range(3):
            d = rng.normal(0, 1, 3); d -= up * (d @ up); d /= np.linalg.norm(d); w = np.cross(up, d); h = size * rng.uniform(0.5, 1.25); b = c + d * size * 0.35 * rng.uniform(0, 1); tip = b + (up + d * rng.uniform(0.1, 0.9)) * h; k = len(P); P += [b - w * size * 0.16, b + w * size * 0.16, tip]; u0 = rng.uniform(0, 0.8); uv += [(u0, 0.95), (u0 + 0.1, 0.95), (u0 + 0.05, 0.1)]; f += [(k, k + 1, k + 2)]
    nn = np.repeat(np.array([p[1] / np.linalg.norm(p[1]) for p in places]), 9, 0); add(np.array(P), np.array(f), place("moss", np.array(uv)[:, 0], np.array(uv)[:, 1]), bone, nrm=nn)


pl = []
while len(pl) < 260:
    t_, a_ = rng.uniform(0.02, 0.24), rng.uniform(-1.75, 1.75)
    if rng.uniform() < step(0.23, 0.10, t_ + 0.02 * math.sin(a_ * 9)): c = ABD(t_, a_); n = c - (A0 + axis * (t_ + 0.10) * LEN); pl.append((c, n))
for _ in range(36): a_ = rng.uniform(-0.8, 0.8); t_ = rng.uniform(0.95, 0.995); c = ABD(t_, a_); pl.append((c, axis + top))
blades(pl, "Abdomen", 0.052); pl = []
for _ in range(120): q_ = rng.uniform(-2.0, 2.0) + math.pi; rr = rng.uniform(0.0, 0.82); w_, l_ = 34, 42; h = 17.5 * math.cos(rr ** 1.05 * math.pi / 2) ** 0.8; pl.append((C0 + np.array([math.sin(q_) * w_ * rr, h, -math.cos(q_) * l_ * rr]) * K, np.array([math.sin(q_) * rr, 1.0, -math.cos(q_) * rr])))
blades(pl, "Root", 0.045)
for t_, a_, r_ in ((0.27, 1.30, 8.6), (0.20, 1.62, 3.4), (0.30, -1.36, 6.4), (0.21, -1.12, 4.2), (0.17, -1.5, 3.0)): c = ABD(t_, a_); n = c - (A0 + axis * (t_ + 0.05) * LEN); ball(c + n / np.linalg.norm(n) * r_ * K * 0.12, r_ * K, "stone", "Abdomen", (1, 0.55, 1.05), (7, 12), n)
for ang, rr, r_ in ((2.35, 0.80, 5.6), (2.0, 0.86, 3.6), (-2.3, 0.80, 5.0), (-1.95, 0.84, 3.0), (-2.65, 0.78, 3.2)): h = 17.5 * math.cos(rr * math.pi / 2) ** 0.8; ball(C0 + np.array([math.sin(ang) * 34 * rr, h, -math.cos(ang) * 42 * rr]) * K, r_ * K, "stone", "Root", (1, 0.6, 1), (7, 12), np.array([math.sin(ang) * rr, 0.9, -math.cos(ang) * rr]))

# ---------------------------------------------------------------- the picture
GOLD, OCHRE, CREAM, RED, GREEN, BLACK, BROWN = [np.array(c, np.float32) for c in ((0.88, 0.64, 0.29), (0.74, 0.46, 0.19), (0.92, 0.79, 0.54), (0.58, 0.15, 0.14), (0.17, 0.38, 0.27), (0.15, 0.155, 0.155), (0.36, 0.23, 0.16))]
noise = lambda sh, s1, seed=0: (lambda n: (n - n.min()) / (np.ptp(n) + 1e-9))(ndimage.gaussian_filter(np.random.default_rng(seed).normal(0, 1, sh).astype(np.float32), s1, mode="wrap"))


def weave(a_, t_):
    """the pattern itself: a_ = degrees from the spine, t_ = 0 at its waist, 1 at its tail"""
    A = np.abs(a_); c = np.broadcast_to(BLACK, A.shape + (3,)).copy(); put = lambda m, col: c.__setitem__(m, col)
    x = A / 33.0; y = np.mod((t_ - 0.05) / 0.31, 1.0) * 2 - 1; Y = np.abs(y); d = x + Y * 1.30; mid = A < 33; y2 = 1 - Y
    put(mid & (np.abs(x - y2 * 1.35) < 0.15) & (y2 < 0.62), GREEN); put(mid & (x < 0.16) & (y2 < 0.16), GREEN); put(mid & (np.abs(x - (y2 * 1.1 + 0.36)) < 0.11) & (y2 < 0.50) & (x > 0.40) & (x < 0.93), GOLD)
    put(mid & (d < 0.92), GOLD); put(mid & (d < 0.92) & (d > 0.74) & (np.mod(np.floor(t_ * 260), 2) == 0), OCHRE); put(mid & (d < 0.52), RED); put(mid & (d < 0.42), CREAM); put(mid & (d < 0.16), OCHRE)
    put((A >= 33) & (A < 34.8), CREAM); put((A >= 36.8) & (A < 53), OCHRE); put((A >= 38.5) & (A < 51.5), GOLD); put((A >= 44.2) & (A < 45.8), OCHRE); put((A >= 55) & (A < 56.5), CREAM)
    tri = np.abs(np.mod(t_ / 0.125, 1.0) * 2 - 1); h = (A - 59) / 25; b = (A >= 59) & (A < 84); put(b, RED); put(b & (h < tri), GREEN); put(b & (np.abs(h - tri) < 0.13), GOLD); put((A >= 84) & (A < 86), CREAM)
    b = (A >= 88) & (A < 97); k = np.mod(np.floor(t_ * 44), 4); put(b, RED); put(b & (k == 1), GOLD); put(b & (k == 3), GREEN); put((A >= 99) & (A < 101), CREAM); b = (A >= 103) & (A < 111); put(b, GREEN); put(b & (np.mod(np.floor(t_ * 70), 3) == 0), GOLD); put((A >= 113) & (A < 116), OCHRE); put((A >= 120) & (A < 122), OCHRE)
    b = A > 128; gx, gy = np.mod(A / 13, 1) - 0.5, np.mod(t_ * 17 + np.floor(A / 13) * 0.5, 1) - 0.5; put(b & ((np.abs(gx) < 0.13) & (np.abs(gy) < 0.34) | (np.abs(gy) < 0.10) & (np.abs(gx) < 0.36)), OCHRE * 0.75); return c


x0, y0, w, h = BOX["abd"]; yy, xx = np.mgrid[0:h, 0:w].astype(np.float32); rowh = 13.0; colw = 12.4; rw = np.floor(yy / rowh); cx = (np.floor(xx / colw + 0.5 * (rw % 2)) + 0.5 - 0.5 * (rw % 2)) * colw; cy = (rw + 0.5) * rowh      # beads in rows, each of one colour
col = weave((cx / w * 2 - 1) * 180, cy / h); bead = 1 - np.clip(((xx - cx) / (colw * 0.52)) ** 2 + ((yy - cy) / (rowh * 0.54)) ** 2, 0, 1); one = np.random.default_rng(5).random((400, 200)).astype(np.float32)[(rw.astype(int)) % 400, (cx / colw).astype(int) % 200]
col = col * (0.72 + 0.42 * one)[..., None] * (0.30 + 0.80 * np.sqrt(bead))[..., None] * (0.80 + 0.35 * noise((h, w), 60, 3))[..., None]; tt = yy / h; aa = np.abs(xx / w * 2 - 1) * 180
green = np.array([0.35, 0.40, 0.15]) * (0.45 + 1.1 * noise((h, w), 2.2, 4))[..., None] + np.array([0.05, 0.05, 0.0]) * noise((h, w), 14, 9)[..., None]; mo = step(0.215, 0.135, tt + 0.05 * (noise((h, w), 16, 6) - 0.5) + 0.0006 * np.abs(aa - 40)) * step(125, 100, aa); mo = np.maximum(mo, step(0.955, 0.985, tt + 0.02 * noise((h, w), 12, 2)) * step(60, 40, aa))
dirt = step(0.62, 0.85, noise((h, w), 22, 8)); col = col * (1 - 0.35 * dirt)[..., None]; rear = step(0.95, 0.99, tt) * (1 - mo); col = col * (1 - rear)[..., None] + BROWN * 0.8 * rear[..., None]; col = col * (1 - mo)[..., None] + green * mo[..., None]
img[y0:y0 + h, x0:x0 + w] = col; hgt[y0:y0 + h, x0:x0 + w] = np.sqrt(bead) * 1.0 * (1 - mo) + mo * noise((h, w), 2.2, 4) * 1.6
x0, y0, w, h = BOX["thorax"]; yy, xx = np.mgrid[0:h, 0:w].astype(np.float32); u, v = (xx / w - 0.5) * 2, (yy / h - 0.5) * 2; rr = np.hypot(u, v); n1, n2 = noise((h, w), 5, 21), noise((h, w), 28, 22); shell = np.array([0.235, 0.185, 0.155]) * (0.55 + 0.9 * n1)[..., None] + np.array([0.13, 0.07, 0.03]) * (step(0.5, 0.8, n2))[..., None]
rays = np.abs(np.mod(np.arctan2(u, -v) / (math.pi / 9), 1) - 0.5) < 0.05; shell = np.where((rays & (rr > 0.18) & (rr < 0.52) & (n2 > 0.4))[..., None], OCHRE * 0.6, shell); rim = np.exp(-((rr - 0.60) / 0.02) ** 2); shell = shell * (1 - rim)[..., None] + np.array([0.33, 0.20, 0.09]) * rim[..., None]; m = step(-0.02, 0.22, v + 0.35 * (n2 - 0.5)) * step(0.52, 0.44, rr + 0.1 * (n1 - 0.5)); green = np.array([0.35, 0.40, 0.15]) * (0.45 + 1.1 * n1)[..., None]; shell = np.where((rr > 0.66)[..., None], np.array([0.27, 0.17, 0.115]) * (0.6 + 0.7 * n1)[..., None], shell)
img[y0:y0 + h, x0:x0 + w] = shell * (1 - m)[..., None] + green * m[..., None]; hgt[y0:y0 + h, x0:x0 + w] = n1 * 1.2 + rim * 1.5
x0, y0, w, h = BOX["leg"]; yy, xx = np.mgrid[0:h, 0:w].astype(np.float32); v = yy / h; fur = noise((h, w), (7, 0.8), 31); black = np.array([0.145, 0.142, 0.143]) * (0.45 + 1.3 * fur)[..., None] + np.array([0.09, 0.055, 0.028]) * step(0.62, 0.9, noise((h, w), (30, 5), 33))[..., None]; g = np.zeros((h, w), np.float32); jag = 0.010 * (noise((h, w), (4, 1.2), 34) - 0.5) * 3
for c_, wd in ((0.015, 0.022), (0.40, 0.030), (0.40 + 0.6 * 0.23, 0.010), (0.40 + 0.6 * 0.49, 0.030), (0.40 + 0.6 * 0.845, 0.016)): g = np.maximum(g, step(wd, wd * 0.5, np.abs(v - c_ + jag)))
gold = np.array([0.74, 0.50, 0.20]) * (0.5 + 0.8 * fur)[..., None]; img[y0:y0 + h, x0:x0 + w] = black * (1 - g)[..., None] + gold * g[..., None]; hgt[y0:y0 + h, x0:x0 + w] = fur * 1.2
for nm, base, sd in (("jaw", (0.135, 0.110, 0.105), 41), ("palp", (0.36, 0.19, 0.135), 42), ("stone", (0.72, 0.64, 0.54), 43), ("moss", (0.42, 0.50, 0.15), 44), ("spin", (0.36, 0.22, 0.15), 45)): x0, y0, w, h = BOX[nm]; q_ = noise((h, w), 3, sd); img[y0:y0 + h, x0:x0 + w] = np.array(base) * (0.62 + 0.75 * q_)[..., None]; hgt[y0:y0 + h, x0:x0 + w] = q_ * 0.8
x0, y0, w, h = BOX["moss"]; img[y0:y0 + h, x0:x0 + w] *= np.linspace(1.35, 0.45, h)[:, None, None]
x0, y0, w, h = BOX["eye"]; img[y0:y0 + h, x0:x0 + w] = (0.055, 0.030, 0.018)
gy, gx = np.gradient(ndimage.gaussian_filter(hgt, 0.7)); nr = np.dstack([-gx * 1.6, gy * 1.6, np.ones_like(gx)]); nr /= np.linalg.norm(nr, axis=2, keepdims=True)
if __name__ == "__main__":
    P, n, uv, f, j, w = [np.concatenate(q_) for q_ in (V, N_, U, F, J, W)]
    order = [(b[0], b[1], b[2]) for b in BONES]; rig.write_glb(OUT, "Weaver", P.astype(np.float32), n.astype(np.float32), uv, f, j, w, order, np.clip(img, 0, 1) ** 1.0, jpeg_quality=92, normal_img=nr * 0.5 + 0.5)
    print("Weaver", len(P), "points", len(f), "triangles", P.min(0).round(2), P.max(0).round(2)); cv2.imwrite("/tmp/weaver_tex.jpg", (np.clip(img, 0, 1)[::2, ::2, ::-1] * 255).astype(np.uint8))
