"""Things of Act 2, sculpted in Blender:

  crow_nest.glb       what a crow-man builds: a ring of branches, lined with straw and rags, and in it whatever shone
                      (assets/sites/east/, with its own two pictures)
  name_board.glb      ScrapT, ScrapE, ScrapR, ScrapU: a door board broken in four, a letter burnt into each
  stone_lantern.glb   one of the four that stand round Hanakawa's square, as high as a tall man
  kasumi_book.glb     the clan's register on its low stand, open where a line is empty
  broom.glb           bamboo and twigs (assets/weapons/): held at y = 0

How: distance fields, meshed fine, baked on to light models (wild_places.py's tools).
Run (Blender's Python module):  python act2_props.py [nest board lantern book broom]
Author: Claude (NAMAROTH).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import wild_places as W  # noqa: E402
from act1_props import V, cap, ell  # noqa: E402
from wild_places import fbm, mix, np, smin, step  # noqa: E402

ROOT = os.path.join(HERE, "../../assets/")


def box(p, c, half, r=0.0):
    q = np.abs(p - np.asarray(c, float)) - (np.asarray(half, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def disc(p, c, r, h, axis=1):
    """A coin, a drum: r across, 2 h thick."""
    q = p - np.asarray(c, float)
    o = [k for k in range(3) if k != axis]
    a, b = np.hypot(q[..., o[0]], q[..., o[1]]) - r, np.abs(q[..., axis]) - h
    return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0))


# ---------- The nest ----------

def _sticks():
    r = np.random.default_rng(21)
    out = []
    for i in range(150):
        f = i / 150
        a, h = r.uniform(0, 2 * np.pi), 0.05 + 0.50 * f + r.uniform(-0.04, 0.04)
        R = 0.92 + 0.10 * np.sin(f * 3.0) + r.uniform(-0.17, 0.17)
        L = r.uniform(0.42, 0.72)
        way = a + np.pi / 2 + r.uniform(-0.42, 0.42)
        d = V(np.cos(way), r.uniform(-0.18, 0.18), np.sin(way))
        c = V(np.cos(a) * R, h, np.sin(a) * R)
        w = r.uniform(0.013, 0.030)
        out.append((c - d * L, c + d * L, w, w * 0.45))
    return out


STICKS = _sticks()
COINS = [(0.10, 0.235, 0.16, 0.2, 0.1), (0.03, 0.225, 0.24, -0.3, 0.2), (0.20, 0.235, 0.06, 0.3, -0.35), (-0.10, 0.225, 0.20, 0.1, 0.4), (0.13, 0.250, 0.24, 0.5, 0.0), (-0.02, 0.232, 0.10, -0.1, -0.3), (0.26, 0.245, 0.17, 0.2, 0.5)]


def _tilt(p, c, a, b):
    q = p - V(*c)
    y, z = q[..., 1] * np.cos(a) - q[..., 2] * np.sin(a), q[..., 1] * np.sin(a) + q[..., 2] * np.cos(a)
    x, y = q[..., 0] * np.cos(b) - y * np.sin(b), q[..., 0] * np.sin(b) + y * np.cos(b)
    return np.stack([x, y, z], -1)


def gold(p):
    s = 1e9
    for x, y, z, a, b in COINS:
        s = np.minimum(s, disc(_tilt(p, (x, y, z), a, b), (0, 0, 0), 0.052, 0.006) - 0.002)
    q = _tilt(p, (-0.24, 0.245, 0.02), 0.1, 0.25)                       # a hairpin with a flower
    s = np.minimum(s, cap(q, (0, 0, -0.16), (0, 0, 0.12), 0.006, 0.010))
    return np.minimum(s, np.minimum(disc(q, (0, 0.004, 0.13), 0.040, 0.006), np.linalg.norm(q - V(0, 0.012, 0.13), axis=-1) - 0.016))


def silver(p):
    q = _tilt(p, (0.02, 0.265, -0.20), -0.45, 0.2)                      # a hand mirror
    s = np.minimum(disc(q, (0, 0, 0), 0.098, 0.009), cap(q, (0, 0, -0.10), (0, 0, -0.24), 0.013, 0.017))
    q = _tilt(p, (0.33, 0.255, -0.10), 0.1, -0.3)                       # a spoon
    s = np.minimum(s, np.minimum(ell(q, (0, 0, 0.10), (0.034, 0.010, 0.050)), cap(q, (0, 0, 0.06), (0.01, 0.004, -0.14), 0.007, 0.010)))
    q = p - V(-0.18, 0.265, -0.16)                                      # a little bell
    b = np.maximum(np.abs(ell(q, (0, 0.0, 0), (0.050, 0.062, 0.050))) - 0.006, -q[..., 1] - 0.028)
    return np.minimum(s, np.minimum(b, np.hypot(np.hypot(q[..., 0], q[..., 1] - 0.074) - 0.013, q[..., 2]) - 0.004))


def bowl(p):
    q = p - V(0, 0.92, 0)
    s = np.maximum(ell(p, (0, 0.10, 0), (0.98, 0.42, 0.98)), -(np.linalg.norm(q * V(0.80, 1.0, 0.80), axis=-1) - 0.71))
    return s + 0.020 * fbm((p * V(5, 1, 5)).reshape(-1, 3), 2.4, 31, 3).reshape(s.shape)


def nest(p):
    s = bowl(p)
    for a, b, r0, r1 in STICKS:
        lo, hi = np.minimum(a, b) - 0.09, np.maximum(a, b) + 0.09
        near = np.all((p > lo) & (p < hi), axis=-1)
        if near.any():
            s[near] = np.minimum(s[near], cap(p[near], a, b, r0, r1))
    return np.minimum(s, np.minimum(gold(p), silver(p)))


def nest_paint(name, p, n, ao, g, i):
    f, big = fbm(p, 34, 40, 3), fbm(p, 3.0, 41, 3)
    c = mix(V(0.105, 0.080, 0.058), V(0.290, 0.235, 0.180), step(-0.6, 0.7, big + 0.5 * f))
    r = np.hypot(p[:, 0], p[:, 2])
    straw = step(0.80, 0.62, r) * step(0.42, 0.34, p[:, 1])
    hay = mix(V(0.23, 0.17, 0.09), V(0.47, 0.37, 0.19), step(-0.5, 0.6, fbm(p * V(40, 8, 40), 1.0, 43, 2)))
    rag = step(0.30, 0.42, fbm(p, 4.2, 45, 2))
    hay = mix(hay, V(0.34, 0.075, 0.06), rag * step(0.0, 0.3, fbm(p, 2.1, 46, 1)) * 0.85)
    hay = mix(hay, V(0.10, 0.13, 0.22), rag * step(0.0, -0.3, fbm(p, 2.1, 46, 1)) * 0.85)
    c = mix(c, hay, straw)
    white = step(0.45, 0.62, fbm(p, 6.0, 48, 3)) * step(0.35, 0.5, p[:, 1]) * step(0.1, 0.6, n[:, 1])     # (it sits on the rim)
    c = mix(c, V(0.62, 0.61, 0.57), white * 0.7)
    c = mix(c, V(0.86, 0.60, 0.20) * (0.85 + 0.25 * f)[:, None], step(0.006, 0.002, gold(p)))
    c = mix(c, V(0.72, 0.74, 0.77) * (0.85 + 0.25 * f)[:, None], step(0.006, 0.002, silver(p)))
    return c * (0.30 + 0.70 * ao)[:, None], np.zeros(len(p))


# ---------- The board over a door ----------

STROKES = {"T": [((-0.045, 0.052), (0.045, 0.054)), ((0.0, 0.052), (0.002, -0.054))],
           "E": [((-0.034, 0.054), (-0.034, -0.054)), ((-0.034, 0.053), (0.040, 0.055)), ((-0.034, 0.002), (0.028, 0.004)), ((-0.034, -0.053), (0.042, -0.052))],
           "R": [((-0.034, 0.054), (-0.034, -0.054)), ((-0.034, 0.053), (0.014, 0.053)), ((0.014, 0.053), (0.036, 0.034)), ((0.036, 0.034), (0.034, 0.016)), ((0.034, 0.016), (0.012, 0.002)), ((0.012, 0.002), (-0.034, 0.0)), ((-0.004, 0.0), (0.042, -0.054))],
           "U": [((-0.040, 0.054), (-0.040, -0.026)), ((-0.040, -0.026), (-0.022, -0.052)), ((-0.022, -0.052), (0.020, -0.053)), ((0.020, -0.053), (0.040, -0.028)), ((0.040, -0.028), (0.041, 0.054))]}
ENDS = {"T": (-0.092, None), "E": (None, None), "R": (None, None), "U": (None, 0.092)}


def _letter(L, x, y):
    d = 1e9
    for (ax, ay), (bx, by) in STROKES[L]:
        ux, uy = bx - ax, by - ay
        t = np.clip(((x - ax) * ux + (y - ay) * uy) / (ux * ux + uy * uy), 0, 1)
        d = np.minimum(d, np.hypot(x - ax - t * ux, y - ay - t * uy))
    return d


def scrap(L):
    """Standing up, the letter to +z."""
    k = "TERU".index(L)

    def f(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        rip = lambda e, s: e + 0.020 * np.sin(y * 34 + s) + 0.008 * np.sin(y * 97 + 2 * s) + 0.010 * np.sin(z * 160 + s)
        s = np.maximum(np.abs(y) - 0.086 + 0.004 * np.sin(x * 40 + k), np.abs(z) - 0.0115)
        a, b = ENDS[L]
        s = np.maximum(s, (a if a is not None else rip(-0.080, k)) - x)
        s = np.maximum(s, x - (b if b is not None else rip(0.080, k + 1)))
        if a is not None or b is not None:           # the hole of the nail it hung on
            s = np.maximum(s, 0.0055 - np.hypot(x - (0.074 if b else -0.074), y - 0.062))
        cut = np.maximum(_letter(L, x, y) - 0.0085, 0.0075 - z)
        s = np.maximum(s * 0.9, -cut)
        grain = fbm((p * V(6, 90, 40)).reshape(-1, 3), 1.0, 60 + k, 3).reshape(s.shape)
        return s + 0.0010 * grain
    return f


def scrap_paint(name, p, n, ao, g, i):
    grain = fbm(p * V(6, 90, 60), 1.0, 60 + i, 4)
    c = mix(V(0.20, 0.125, 0.070), V(0.44, 0.30, 0.175), step(-0.6, 0.6, grain))
    L = name[-1]
    d = _letter(L, p[:, 0], p[:, 1])
    front = step(0.0, 0.004, p[:, 2])
    c = mix(c, V(0.045, 0.032, 0.026), step(0.022, 0.006, d) * front * 0.75)
    c = mix(c, V(0.018, 0.014, 0.012), step(0.0105, 0.0085, d) * front)
    raw = step(0.5, 0.8, np.abs(n[:, 0])) * (np.abs(p[:, 0]) < 0.0905)
    c = mix(c, V(0.58, 0.44, 0.27) * (0.9 + 0.2 * grain)[:, None], raw * 0.8)                 # where it was broken the wood is still pale
    soot = step(0.0, 0.6, fbm(p, 16, 66, 2) + 0.2)
    return mix(c, V(0.06, 0.05, 0.045), soot * 0.35) * (0.40 + 0.60 * ao)[:, None], np.zeros(len(p))


# ---------- The stone lantern ----------

def _hex(x, z, r):
    """A six-sided plan with its flat to +z."""
    k = np.maximum(np.abs(z), np.maximum(np.abs(z * 0.5 + x * 0.8660254), np.abs(z * 0.5 - x * 0.8660254)))
    return k - r


def toro(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    r = np.hypot(x, z)
    a = np.arctan2(z, x)
    s = smin(np.maximum(_hex(x, z, 0.36), np.abs(y - 0.06) - 0.10), np.maximum(r - (0.285 - 0.55 * np.clip(y - 0.16, 0, 1) ** 1.2 - 0.012 * np.cos(6 * a + np.pi)), np.abs(y - 0.20) - 0.075), 0.02)
    s = np.minimum(s, np.maximum(r - np.interp(y, [0.2, 0.32, 0.6, 0.9, 1.0], [0.150, 0.128, 0.118, 0.126, 0.145]), np.abs(y - 0.62) - 0.42))
    s = smin(s, np.hypot(r - 0.122, y - 0.62) - 0.022, 0.012)                                            # a ring round the shaft
    top = np.interp(y, [0.98, 1.05, 1.13, 1.16], [0.160, 0.255, 0.320, 0.320])
    s = np.minimum(s, np.maximum(_hex(x, z, 1.0) + 1.0 - top, np.abs(y - 1.085) - 0.085))
    house = np.maximum(_hex(x, z, 0.205), np.abs(y - 1.33) - 0.185)
    inside = np.maximum(_hex(x, z, 0.165), np.abs(y - 1.33) - 0.150)
    house = np.maximum(house, -inside)
    for k in range(6):                                                       # its windows: two open, the others small moons
        t = k * np.pi / 3 + np.pi / 6
        u, w = x * np.cos(t) + z * np.sin(t), -x * np.sin(t) + z * np.cos(t)
        hole = np.maximum(np.maximum(np.abs(u) - 0.066, np.abs(y - 1.33) - 0.098), 0.10 - w) if k % 3 == 0 else np.maximum(np.hypot(u, y - 1.34) - 0.050, 0.10 - w)
        house = np.maximum(house, -hole)
    s = np.minimum(s, house)
    lift = 0.085 * np.clip((_hex(x, z, 0.0)) / 0.46, 0, 1.2) ** 3
    slope = np.interp(np.maximum(_hex(x, z, 0.0), 0), [0.0, 0.10, 0.26, 0.46], [1.78, 1.70, 1.60, 1.545])
    roof = np.maximum(np.maximum(_hex(x, z, 0.46), y - slope - lift), 1.505 + lift * 0.9 - y)
    s = np.minimum(s, roof * 0.8)
    s = smin(s, np.maximum(r - 0.085, np.abs(y - 1.80) - 0.035), 0.015)
    s = np.minimum(s, smin(ell(p, (0, 1.895, 0), (0.075, 0.070, 0.075)), cap(p, (0, 1.93, 0), (0, 2.02, 0), 0.030, 0.004), 0.03))
    flat = p.reshape(-1, 3)
    return s + 0.0045 * fbm(flat, 14, 70, 3).reshape(s.shape) + 0.008 * fbm(flat, 3.5, 71, 2).reshape(s.shape)


def toro_paint(name, p, n, ao, g, i):
    f, big = fbm(p, 40, 72, 3), fbm(p, 4.0, 73, 3)
    c = mix(V(0.235, 0.235, 0.225), V(0.430, 0.425, 0.400), step(-0.6, 0.7, big + 0.45 * f))
    lichen = step(0.30, 0.52, fbm(p, 9, 74, 3)) * step(-0.2, 0.5, n[:, 1] + 0.3)
    c = mix(c, V(0.50, 0.50, 0.40), lichen * 0.45)
    moss = step(0.15, 0.75, n[:, 1] + 0.4 * big) * step(0.1, 0.5, fbm(p, 5, 75, 3) + 0.35 * step(1.4, 1.5, p[:, 1]))
    c = mix(c, V(0.105, 0.150, 0.045) * (0.8 + 0.5 * f)[:, None], moss * 0.85)
    c = mix(c, V(0.13, 0.12, 0.10), step(0.25, 0.0, p[:, 1]) * 0.45)
    soot = step(0.20, 0.15, np.maximum(np.abs(p[:, 2]), np.hypot(p[:, 0], p[:, 2]) * 0.9)) * step(0.17, 0.12, np.abs(p[:, 1] - 1.33))
    c = mix(c, V(0.030, 0.028, 0.030), soot * 0.9)
    return c * (0.32 + 0.68 * ao)[:, None], np.zeros(len(p))


# ---------- The register ----------

def pages(p):
    """Two blocks of pages, open: x across, the spine at x = 0, the reader at +z."""
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    top = 0.372 + 0.030 * np.sin(np.clip(x / 0.245, 0, 1) ** 0.62 * np.pi) - 0.004 * np.clip(x / 0.245, 0, 1) - 0.27 * z
    s = np.maximum(np.maximum(y - top, 0.350 - 0.27 * z - y), np.maximum(x - 0.245 - 0.004 * np.sin(y * 900), np.abs(z) - 0.170))
    return s * 0.8


def book(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    s = pages(p)
    s = np.minimum(s, np.maximum(np.abs(y - 0.342 + 0.27 * z) - 0.0065, np.maximum(np.abs(x) - 0.256, np.abs(z) - 0.180)) * 0.9)      # the covers
    s = np.minimum(s, np.maximum(np.abs(y - 0.322 + 0.27 * z) - 0.012, np.maximum(np.abs(x) - 0.300, np.abs(z) - 0.215)) * 0.9)       # the board of the stand
    s = np.minimum(s, box(p, (0, 0.268, 0.222), (0.300, 0.026, 0.010), 0.006))                                                      # its lip
    for e in (-1, 1):
        s = np.minimum(s, np.maximum(box(p, (e * 0.250, 0.170, -0.01), (0.012, 0.170, 0.150), 0.004), y - 0.318 + 0.27 * z))
        s = np.minimum(s, box(p, (e * 0.250, 0.016, 0.0), (0.030, 0.016, 0.215), 0.010))
    s = np.minimum(s, box(p, (0, 0.120, -0.01), (0.250, 0.016, 0.060), 0.004))
    return s


def book_paint(name, p, n, ao, g, i):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    f = fbm(p * V(8, 60, 60), 1.0, 80, 3)
    lac = mix(V(0.030, 0.012, 0.010), V(0.120, 0.022, 0.016), step(-0.4, 0.6, f))
    c = lac
    cover = (np.abs(y - 0.342 + 0.27 * z) < 0.0085) & (np.abs(x) < 0.260)
    c = np.where(cover[:, None], V(0.055, 0.075, 0.150)[None] * (0.8 + 0.3 * f)[:, None], c)
    pg = pages(p) < 0.0025
    paper = V(0.78, 0.71, 0.56) * (0.93 + 0.10 * fbm(p, 30, 82, 2))[:, None]
    edge = np.abs(n[:, 1]) < 0.5
    paper = np.where(edge[:, None], paper * (0.72 + 0.2 * np.sin(y * 1700))[:, None], paper)
    # Columns of names, brushed: seven to a page. The third of the right-hand page was cut out: its paper is raw, and empty.
    u = (np.abs(x) - 0.026) / 0.0300
    col = np.floor(u)
    mid = np.abs(u - col - 0.5)
    seat = col + np.where(x > 0, 0, 10)
    rng = np.random.default_rng(5)
    ends = rng.uniform(-0.02, 0.115, 40)
    m = (col >= 0) & (col < 7) & (z > -0.135) & (z < ends[np.clip(seat, 0, 39).astype(int)])
    wob = fbm(np.stack([x * 230, z * 150 + seat * 7, seat * 3.0], 1), 1.0, 84, 2)
    ink = m & (mid < 0.30) & (wob > 0.04) & ~edge
    empty = (x > 0) & (col == 2)
    ink &= ~empty
    paper = np.where((np.abs(mid - 0.5) < 0.02)[:, None] & ~edge[:, None] & (np.abs(z) < 0.145)[:, None], paper * V(0.86, 0.72, 0.66), paper)
    paper = np.where((empty & (mid < 0.36) & (np.abs(z) < 0.135) & ~edge)[:, None], V(0.86, 0.82, 0.72) * (0.90 + 0.16 * fbm(p, 160, 86, 2))[:, None], paper)
    c = np.where(pg[:, None], np.where(ink[:, None], V(0.030, 0.026, 0.028), paper), c)
    return c * (0.42 + 0.58 * ao)[:, None], np.zeros(len(p))


# ---------- The broom ----------

def broom(p):
    """Along y: the hand that holds it at y = 0, the twigs at the bottom."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    r = 0.0125 + 0.0022 * np.exp(-((((y + 0.06) / 0.19 + 0.5) % 1 - 0.5) * 0.19 / 0.006) ** 2)
    s = np.maximum(np.hypot(x, z) - r, np.maximum(y - 0.50, -0.72 - y))
    rng = np.random.default_rng(9)
    for k in range(64):
        a, q = rng.uniform(0, 2 * np.pi), np.sqrt(rng.uniform(0.02, 1))
        b0, b1 = V(np.cos(a) * 0.024 * q, -0.60, np.sin(a) * 0.024 * q), V(np.cos(a) * 0.115 * q, rng.uniform(-1.10, -1.00), np.sin(a) * 0.060 * q + 0.02)
        m = (b0 * 0.62 + b1 * 0.38) * V(0.80, 1, 0.80)
        near = y < -0.55
        t = np.minimum(cap(p[near], b0, m, 0.0050, 0.0042), cap(p[near], m, b1, 0.0042, 0.0024))
        s[near] = np.minimum(s[near], t)
    for h in (-0.655, -0.690, -0.725):
        s = np.minimum(s, np.hypot(np.hypot(x, z * 1.15) - (0.034 + 0.10 * np.clip(-0.655 - h, 0, 1)), y - h) - 0.0060)
    return s


def broom_paint(name, p, n, ao, g, i):
    y = p[:, 1]
    f = fbm(p * V(60, 5, 60), 1.0, 90, 3)
    cane = mix(V(0.40, 0.30, 0.13), V(0.62, 0.50, 0.25), step(-0.5, 0.6, f))
    cane = mix(cane, V(0.22, 0.15, 0.07), step(0.42, 0.5, np.abs(((y + 0.06) / 0.19 + 0.5) % 1 - 0.5) * -1 + 0.5) * 0.6)
    twig = mix(V(0.135, 0.085, 0.050), V(0.30, 0.205, 0.125), step(-0.5, 0.6, f + 0.6 * fbm(p, 70, 92, 2)))
    c = mix(cane, twig, step(-0.59, -0.62, y))
    c = mix(c, V(0.52, 0.42, 0.27), step(0.0085, 0.0065, np.minimum.reduce([np.abs(y - h) for h in (-0.655, -0.690, -0.725)])) * step(0.026, 0.031, np.hypot(p[:, 0], p[:, 2])))
    return c * (0.36 + 0.64 * ao)[:, None], np.zeros(len(p))


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")] or ["nest", "board", "lantern", "book", "broom"]
    W.OUT = os.path.join(ROOT, "sites/east/")
    os.makedirs(W.OUT, exist_ok=True)
    if "nest" in want:
        W.build("crow_nest", [("Nest", nest, (-1.62, -0.10, -1.62), (1.62, 0.86, 1.62), 0.0125, 7000, 0)], 1024, nest_paint, 0.25, 0.03)
    if "board" in want:
        W.build("name_board", [("Scrap" + L, scrap(L), (-0.115, -0.100, -0.022), (0.115, 0.100, 0.022), 0.0020, 700, 0) for L in "TERU"], 1024, scrap_paint, 0.03, 0.006)
    if "lantern" in want:
        W.build("stone_lantern", [("Toro", toro, (-0.56, -0.05, -0.56), (0.56, 2.05, 0.56), 0.0105, 3600, 0)], 1024, toro_paint, 0.20, 0.03)
    if "book" in want:
        W.build("kasumi_book", [("Book", book, (-0.32, -0.01, -0.24), (0.32, 0.45, 0.25), 0.0035, 1500, 0)], 1024, book_paint, 0.10, 0.008)
    W.OUT = os.path.join(ROOT, "weapons/")
    if "broom" in want:
        W.build("broom", [("Broom", broom, (-0.14, -1.12, -0.09), (0.14, 0.52, 0.11), 0.0034, 2600, 0)], 1024, broom_paint, 0.05, 0.012)
