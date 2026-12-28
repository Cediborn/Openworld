"""Earth, straw and old wood of the first Kwaeso (act 4), drawn from noise (no photograph), after the owner's pictures
production/qa/reference/act4/old_town.jpg and stool_house.jpg.

    python kwaeso_earth.py        writes to game/assets/ground/ (each with its _normal):
        clay_wall.jpg     red earth plaster, 3 m across: cracked, patched, washed by rain. Repeats without a seam
        clay_relief.jpg   eight panels of carved patterns, four by two, in the same earth
        thatch.jpg        palm straw lying down a roof, 1.6 m across. Repeats without a seam
        old_wood.jpg      a stool's wood, dark with age and hands, 1 m along the grain. Repeats without a seam
Author: Claude (NAMAROTH).
"""
import math

import cv2
import numpy as np

import desert_ground as G
from desert_ground import N, X, Y, field, lin, mix, save, smooth

RED, PALE, DEEP, GREY = (150, 80, 48), (186, 118, 78), (104, 50, 30), (128, 96, 74)


def cells(seed, n):
    """Voronoi in a tile: the way to the nearest wall between two cells (0..1 of a cell), and each cell's own number."""
    rnd = np.random.default_rng(seed)
    p = rnd.random((n * n, 2)) * 0.86 + 0.07
    p = (p + np.stack(np.meshgrid(np.arange(n), np.arange(n), indexing="ij"), -1).reshape(-1, 2)) / n
    wx, wy = field(2.6, seed + 1, 2, 80) * 0.010, field(2.6, seed + 2, 2, 80) * 0.010
    a, b, who = np.full((N, N), 9.0), np.full((N, N), 9.0), np.zeros((N, N), int)
    for i, (py, px) in enumerate(p):
        d = np.hypot((X + wx - px + 0.5) % 1.0 - 0.5, (Y + wy - py + 0.5) % 1.0 - 0.5)
        near = d < a
        b = np.where(near, a, np.minimum(b, d))
        a = np.where(near, d, a)
        who = np.where(near, i, who)
    return (b - a) * n, who, rnd.random(n * n)


def earth(seed):
    """Colour (linear) and height of the plaster."""
    cloud, mid, grain = field(3.0, seed, 1, 30), field(2.0, seed + 1, 6, 120), field(0.6, seed + 2, 50, 512)
    c = np.ones((N, N, 3)) * lin(RED)
    c = mix(c, np.ones(3) * lin(PALE), smooth(0.0, 2.0, cloud) * 0.50)
    c = mix(c, np.ones(3) * lin(DEEP), smooth(0.2, 2.0, -cloud + 0.4 * mid) * 0.55)
    c = mix(c, np.ones(3) * lin(GREY), smooth(0.8, 2.2, field(2.6, seed + 3, 2, 60)) * 0.40)
    c *= (1 + 0.09 * mid + 0.10 * grain)[..., None]
    h = 0.010 * cloud + 0.0045 * mid + 0.0011 * grain
    return c, h, cloud, mid, grain


def clay_wall():
    c, h, cloud, mid, grain = earth(60)
    # Straw in it, and little stones.
    rnd = np.random.default_rng(3)
    straw, im = np.zeros((N, N), np.uint8), np.zeros((N, N), np.uint8)
    for _ in range(900):
        x, y, a, L = rnd.random() * N, rnd.random() * N, rnd.random() * 6.28, rnd.uniform(5, 20)
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                cv2.line(straw, (int(x + ox), int(y + oy)), (int(x + ox + L * math.cos(a)), int(y + oy + L * math.sin(a))), 255, 1, cv2.LINE_AA)
    straw = straw / 255.0
    c = mix(c, np.ones(3) * lin((206, 160, 108)), straw * 0.40)
    h = h + straw * 0.0012
    # Cracks: a wide net, and a finer one where the plaster is thin.
    d1, who, own = cells(71, 5)
    d2, _, _ = cells(81, 15)
    open1 = smooth(-0.6, 0.9, field(2.8, 91, 2, 20))
    crack = (1 - smooth(0.010, 0.040 + 0.03 * open1, d1)) * smooth(0.25, 0.7, open1)
    fine = (1 - smooth(0.02, 0.10, d2)) * smooth(0.6, 1.4, field(2.6, 92, 2, 24)) * 0.7
    k = np.maximum(crack, fine)
    # Where the outer coat has come off, the rough core shows: deeper, coarser, darker at its upper edge.
    core = smooth(0.95, 1.12, field(3.0, 93, 2, 14) + 0.35 * field(2.0, 94, 8, 80))
    rough = field(1.5, 95, 10, 200)
    c = mix(c, (np.ones(3) * lin((132, 74, 46))) * (1 + 0.24 * rough + 0.10 * grain)[..., None], core * 0.9)
    edge = np.clip(np.roll(core, 5, 0) - core, 0, 1)
    c = c * (1 - 0.0 * edge)[..., None]
    h = h - core * 0.016 + core * rough * 0.0040
    c = c * (1 - 0.62 * k)[..., None]
    h = h - 0.012 * k
    # Rain has run down it.
    runs = field(2.0, 96, 4, 220, (1.0, 10.0))
    c = mix(c, c * np.array((0.62, 0.60, 0.60)), smooth(0.6, 2.2, runs) * 0.45)
    c = mix(c, np.ones(3) * lin((206, 146, 104)), smooth(0.8, 2.4, -runs) * 0.22)
    save("clay_wall", c, h, 3.0)


# ---------- The carved panels ----------

M = N // 4


def panel(k):
    """One pattern as a height, 0 (ground) to 1 (ridge), 256 x 256, inside its frame."""
    s = 4
    n = M * s
    im = np.zeros((n, n), np.uint8)
    P = lambda x, y: (int((x * 0.40 + 0.5) * n), int((0.5 - y * 0.40) * n))          # -1..1 inside the frame
    w = int(n * 0.050)

    def line(*pts, wide=1.0, shut=False):
        cv2.polylines(im, [np.array([P(*p) for p in pts], np.int32)], shut, 255, int(w * wide), cv2.LINE_AA)

    def ring(x, y, r, wide=1.0, a0=0, a1=360):
        cv2.ellipse(im, P(x, y), (int(r * 0.40 * n), int(r * 0.40 * n)), 0, -a1, -a0, 255, int(w * wide), cv2.LINE_AA)

    def dot(x, y, r):
        cv2.circle(im, P(x, y), int(r * 0.40 * n), 255, -1, cv2.LINE_AA)

    def curl(x, y, r, a0, turn, way, wide=1.0):
        pts = []
        for i in range(60):
            t = i / 59
            a = a0 + way * turn * t
            q = r * (1 - 0.86 * t)
            pts.append((x + q * math.cos(a), y + q * math.sin(a)))
        line(*pts, wide=wide)
    if k == 0:                                   # a lozenge in a lozenge, with a cross of diagonals
        line((0, 0.95), (0.95, 0), (0, -0.95), (-0.95, 0), shut=True)
        line((0, 0.52), (0.52, 0), (0, -0.52), (-0.52, 0), shut=True)
        dot(0, 0, 0.16)
        for sx in (-1, 1):
            for sy in (-1, 1):
                line((sx * 0.95, sy * 0.95), (sx * 0.62, sy * 0.62))
    elif k == 1:                                 # four curls, back to back, like the horns of two rams
        for sx in (-1, 1):
            for sy in (-1, 1):
                curl(sx * 0.50, sy * 0.48, 0.44, math.pi / 2 * (1 - sy) + (math.pi if sx > 0 else 0) * 0 + (math.pi if sx > 0 else 0.0), 8.2, sx * sy)
        line((0, 0.95), (0, -0.95), wide=0.9)
    elif k == 2:                                 # three rings, one in the other
        for r in (0.92, 0.60, 0.28):
            ring(0, 0, r, 1.15)
    elif k == 3:                                 # zigzags
        for y in (-0.75, -0.25, 0.25, 0.75):
            line(*[(-0.95 + 1.9 * i / 8, y + (0.17 if i % 2 else -0.17)) for i in range(9)])
    elif k == 4:                                 # a cross with open ends, and what grows round it
        ring(0, 0, 0.93, 0.9)
        for a in range(4):
            t = a * math.pi / 2
            c, s_ = math.cos(t), math.sin(t)
            line((0.0, 0.0), (0.80 * c, 0.80 * s_), wide=1.3)
            curl(0.42 * c - 0.42 * s_, 0.42 * s_ + 0.42 * c, 0.24, t, 6.5, 1, 0.8)
    elif k == 5:                                 # a knot of two loops
        for q in range(2):
            pts = []
            for i in range(121):
                t = math.tau * i / 120
                x, y = 0.92 * math.sin(t), 0.62 * math.sin(2 * t)
                pts.append((x, y) if q == 0 else (y, x))
            line(*pts, wide=1.05, shut=True)
        dot(0, 0, 0.12)
    elif k == 6:                                 # nets of small lozenges
        for i in range(-3, 4):
            line((i * 0.5 - 1.0, -0.95), (i * 0.5 + 0.9, 0.95), wide=0.7)
            line((i * 0.5 + 1.0, -0.95), (i * 0.5 - 0.9, 0.95), wide=0.7)
        cv2.rectangle(im, (0, 0), (n - 1, n - 1), 0, int(n * 0.19))
        line((-0.95, -0.95), (0.95, -0.95), (0.95, 0.95), (-0.95, 0.95), shut=True, wide=0.8)
    else:                                        # a great double curl
        for s_ in (-1, 1):
            curl(s_ * 0.46, 0.0, 0.47, math.pi if s_ > 0 else 0.0, 11.0, 1, 1.1)
            line((s_ * 0.95, 0.80), (-s_ * 0.95, 0.80), wide=0.9)
            line((s_ * 0.95, -0.80), (-s_ * 0.95, -0.80), wide=0.9)
    im = cv2.resize(im, (M, M), interpolation=cv2.INTER_AREA).astype(np.float64) / 255
    im = cv2.GaussianBlur(im, (0, 0), 2.1)
    yy, xx = np.mgrid[0:M, 0:M] / M
    e = np.minimum(np.minimum(xx, 1 - xx), np.minimum(yy, 1 - yy))
    frame = smooth(0.085, 0.060, e)
    return np.maximum(np.clip(im * 1.25, 0, 1), frame), e


def clay_relief():
    c, h, cloud, mid, grain = earth(140)
    R, E = np.zeros((N, N)), np.zeros((N, N))
    for k in range(8):
        a, e = panel(k)
        for j in (0, 2):         # (the page is square: the eight stand on it twice)
            R[(k // 4 + j) * M:(k // 4 + j + 1) * M, (k % 4) * M:(k % 4 + 1) * M] = a
            E[(k // 4 + j) * M:(k // 4 + j + 1) * M, (k % 4) * M:(k % 4 + 1) * M] = e
    worn = np.clip(0.5 + 0.30 * field(2.4, 150, 3, 60), 0, 1)
    R = R * (0.62 + 0.38 * worn)
    # The ground between the ridges is dark: soot, and what the light does not reach.
    near = cv2.GaussianBlur(R, (0, 0), 7)
    c = c * (0.74 + 0.36 * R - 0.18 * np.clip(near - R, 0, 1))[..., None]
    c = mix(c, np.ones(3) * lin(PALE), R * smooth(0.4, 1.0, worn) * 0.30)
    h = h * 0.35 + R * 0.030
    save("clay_relief", c, h, 2.4)


def thatch():
    rnd = np.random.default_rng(31)
    c = np.ones((N, N, 3)) * lin((92, 70, 46))
    h = np.zeros((N, N))
    tone = [(150, 118, 78), (118, 90, 58), (176, 144, 100), (96, 74, 50), (134, 112, 84), (84, 62, 40)]
    for lay in range(3):
        col = np.zeros((N, N, 3), np.float32)
        on = np.zeros((N, N), np.float32)
        hi = np.zeros((N, N), np.float32)
        for _ in range(1500):
            x, y, L = rnd.random() * N, rnd.random() * N, rnd.uniform(180, 420)
            a = rnd.normal(0, 0.07)
            t = lin(tone[rnd.integers(6)]) * rnd.uniform(0.72, 1.15)
            w = int(rnd.integers(2, 7))
            z = float(rnd.uniform(0.3, 1.0))
            for ox in (-N, 0, N):
                for oy in (-N, 0, N):
                    p, q = (int(x + ox), int(y + oy)), (int(x + ox + L * math.sin(a)), int(y + oy + L * math.cos(a)))
                    if max(p[0], q[0]) < -8 or min(p[0], q[0]) > N + 8 or max(p[1], q[1]) < 0 or min(p[1], q[1]) > N:
                        continue
                    cv2.line(col, p, q, tuple(float(v) for v in t), w, cv2.LINE_8)
                    cv2.line(on, p, q, 1.0, w, cv2.LINE_8)
                    cv2.line(hi, p, q, z, w, cv2.LINE_8)
        soft = cv2.GaussianBlur(on, (0, 0), 0.7)[..., None]
        c = c * 0.80 * (1 - soft) + col * soft
        h = np.where(on > 0, 0.010 * (lay + hi), h)
    h = cv2.GaussianBlur(h, (0, 0), 1.0)
    shade = np.clip((h - cv2.GaussianBlur(h, (0, 0), 9)) / 0.012, -1, 1)
    c = c * (0.92 + 0.42 * shade)[..., None] * (1 + 0.06 * field(2.6, 33, 1, 40))[..., None]
    save("thatch", c, h, 1.6)


def old_wood():
    grain = field(1.8, 41, 3, 400, (1.0, 14.0))
    fibre = field(0.9, 42, 40, 512, (0.6, 10.0))
    cloud = field(3.0, 43, 1, 20)
    c = np.ones((N, N, 3)) * lin((104, 72, 48))
    c = mix(c, np.ones(3) * lin((62, 40, 28)), smooth(0.0, 1.8, grain + 0.3 * cloud) * 0.75)
    c = mix(c, np.ones(3) * lin((146, 108, 74)), smooth(0.4, 2.2, -grain + 0.4 * cloud) * 0.45)
    c = c * (1 + 0.10 * fibre)[..., None]
    split = smooth(2.0, 2.7, field(1.5, 44, 4, 300, (1.0, 26.0)))
    c = c * (1 - 0.6 * split)[..., None]
    save("old_wood", c, 0.0016 * grain + 0.0006 * fibre - 0.004 * split, 1.0)


if __name__ == "__main__":
    clay_wall()
    clay_relief()
    thatch()
    old_wood()
