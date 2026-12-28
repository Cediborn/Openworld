"""Tsukimi, burnt and half built up again, modelled in Blender for scripts/tsukimi.gd.

    python tsukimi_village.py [house ...]      (bpy from pip; only the named houses while working)

Writes assets/sites/tsukimi.glb (near) and tsukimi_far.glb (always there while you are in the valley) and
data/sites/tsukimi.json (what is solid, its floors, its lights and named spots), all in the valley's own
frame (data/tsukimi.json). Houses stand on the baked land: run it again after tools/bake_world.gd.

Walls are the maker's own picture of one (tsukimi_textures.py): every board is one board of it, every panel of
plaster one of its panels, so that charred turns to grey wood the way it does there. A house that burnt burnt
from one side: `burn` says how badly along each wall (1 charcoal, 0 untouched).
Pictures: production/qa/reference/act2/01 to 04. Author: Claude (NAMAROTH).
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import farm_kit
from farm_kit import *      # (stonework's helpers come with it)
from farm_kit import XF, emit

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "../../data/")
OUT = os.path.join(HERE, "../../assets/sites/tsukimi.glb")
T = json.load(open(DATA + "tsukimi.json", encoding="utf-8"))
H_ = np.fromfile(DATA + "height.bin", np.float32).reshape(1025, 1025)
CX, CZ = T["center"]
COS, SIN = math.cos(T["yaw"]), math.sin(T["yaw"])
farm_kit.ROWS["fresh"] = farm_kit.ROWS["grey"]

SOLID, FLOORS, LIGHTS, SPOTS = [], [], [], {}
WHITE = (0.97, 0.98, 1.0)


def land(x, z):
    X, Z = CX + x * COS + z * SIN, CZ - x * SIN + z * COS
    u, v = (X + 1024) / 2, (Z + 1024) / 2
    i, j = int(u), int(v)
    f, g = u - i, v - j
    a = H_[j, i]
    if f + g <= 1:
        return float(a + (H_[j, i + 1] - a) * f + (H_[j + 1, i] - a) * g)
    d = H_[j + 1, i + 1]
    return float(d + (H_[j + 1, i] - d) * (1 - f) + (H_[j, i + 1] - d) * (1 - g))


def here(p):
    """From the house's own frame to the valley's."""
    return XF[0] @ np.asarray(p, float) + XF[1]


FACING = [0.0]


def set_down(x, y, z, yaw):
    turned(yaw, (x, y, z))
    FACING[0] = yaw


def solid(size, at, pitch=0.0, yaw=0.0):
    """A box you bump into, in the house's frame."""
    c = here(at)
    SOLID.append({"c": [round(float(v), 3) for v in c], "s": [round(float(v), 3) for v in size], "r": [round(pitch, 4), round(FACING[0] + yaw, 4)]})


def floor(w, d, x, z, y, yaw=0.0):
    c = here((x, y, z))
    FLOORS.append({"c": [round(float(c[0]), 3), round(float(c[2]), 3)], "s": [w, d], "yaw": round(FACING[0] + yaw, 4), "y": round(float(c[1]), 3)})


# ---------- The picture ----------

def px(x, y):
    """Where a point of the maker's picture (1344 x 756) is on the skin cut from it."""
    return (x / 1344.0, 1 - (y - 84) / 672.0)


BOARD_ROWS = [(335, 375), (380, 419), (426, 464), (472, 511), (518, 555), (563, 603)]
PLASTER = [(94, 116, 300, 314), (296, 116, 497, 314), (950, 116, 1136, 314), (1128, 116, 1320, 314), (534, 112, 724, 186), (724, 112, 912, 186)]


def tone(k):
    return (k * 1.16, k * 1.15, k * 1.14)


def skin(part, pts, rect, n, k=1.0, cols=None):
    """A flat four-cornered piece of the picture: pts from its lower left, round against the clock."""
    x0, y0, x1, y1 = rect
    uv = [px(x0, y1), px(x1, y1), px(x1, y0), px(x0, y0)]
    emit(part, "wall", pts, [n] * 4, cols or [tone(k)] * 4, [(0, 1, 2, 3)], uv)


def timber(part, a, b, w, t, face, burn=0.0, burn2=None, k=1.0, snow=0.0, caps=True, sides=True):
    """A board or a post from a to b: w wide, t thick, broad side along `face`. burn at a, burn2 at b."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    burn2 = burn if burn2 is None else burn2
    L = float(np.linalg.norm(b - a))
    if L < 0.02:
        return
    T_ = (b - a) / L
    F = np.asarray(face, float)
    F = unit(F - T_ * float(F @ T_))
    S = np.cross(T_, F)
    long = min(L * 240.0, 400.0)
    k *= 0.68 + 0.32 * max(burn, burn2)
    if min(burn, burn2) > 0.8:
        row = rnd.randrange(6)
        long = min(long, 270)
        x0 = rnd.uniform(94, 372 - long)
        xs = (x0, x0 + long) if rnd.random() < 0.5 else (x0 + long, x0)
    elif max(burn, burn2) < 0.36:
        row = rnd.randrange(6)
        lo = 938 if row < 2 else 742
        long = min(long, 1320 - lo)
        x0 = rnd.uniform(lo, 1320 - long)
        xs = (x0, x0 + long) if rnd.random() < 0.5 else (x0 + long, x0)
    else:
        row = rnd.randrange(2, 6)
        xs = tuple(300 + (1 - q) * 400 + rnd.uniform(-24, 24) for q in (burn, burn2))
    y0, y1 = BOARD_ROWS[row]
    k *= rnd.uniform(0.86, 1.10)
    hw, ht = w / 2, t / 2
    faces = [(F, S, hw, ht, y0, y1, 1.0), (-F, -S, hw, ht, y1, y0, 0.86)]
    if sides:
        faces += [(S, -F, ht, hw, y0, y0 + 9, 0.72), (-S, F, ht, hw, y1 - 9, y1, 0.80)]
    runs = 1 if 0.36 <= max(burn, burn2) and min(burn, burn2) <= 0.8 else max(1, round(L * 240.0 / max(long, 1.0) / 1.25))
    for i in range(runs):
        p, r = a + (b - a) * i / runs, a + (b - a) * (i + 1) / runs
        x0, x1 = xs if i % 2 == 0 else xs[::-1]
        for n, side, h, d, ya, yb, q in faces:
            o = n * d
            skin(part, [p + o - side * h, r + o - side * h, r + o + side * h, p + o + side * h], (x0, ya, x1, yb), n, k * q)
    if caps:
        for e, n in ((a, -T_), (b, T_)):
            skin(part, [e - S * hw - F * ht, e + S * hw - F * ht, e + S * hw + F * ht, e - S * hw + F * ht], (xs[0], y0 + 6, xs[0] + 10, y0 + 16), n, k * 0.7)
    if snow > 0.0 and abs(T_[1]) < 0.75:
        # What has settled along the top of it.
        up = UP - T_ * float(T_[1])
        up = unit(up)
        side = unit(np.cross(T_, up))
        top = (abs(float(S @ up)) * hw + abs(float(F @ up)) * ht)
        half = (abs(float(S @ side)) * hw + abs(float(F @ side)) * ht) * 1.12
        m = max(2, round(L / 0.45))
        P, N, C = [], [], []
        for i in range(m + 1):
            f = i / m
            h = snow * rnd.uniform(0.6, 1.25) * (0.35 if i in (0, m) else 1.0)
            q = a + T_ * L * f + up * (top - 0.004)
            for s, y, nn in ((-1.0, 0.0, -side + up * 0.2), (-0.72, 0.72, unit(-side + up)), (0.0, 1.0, up), (0.72, 0.72, unit(side + up)), (1.0, 0.0, side + up * 0.2)):
                P.append(q + side * half * s + up * h * y)
                N.append(nn)
                C.append(mul(WHITE, 0.86 + 0.14 * y))
        emit(part, "snow", P, N, C, [(i * 5 + j, i * 5 + j + 1, (i + 1) * 5 + j + 1, (i + 1) * 5 + j) for i in range(m) for j in range(4)])


def pole(part, a, b, r, burn=0.0, n=6, k=1.0, r2=None):
    """A round pole in the same wood."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    T_ = unit(b - a)
    A = unit(np.cross(T_, (0.31, 0.17, 0.93)))
    B = np.cross(T_, A)
    row = rnd.randrange(6)
    y0, y1 = BOARD_ROWS[row]
    long = min(float(np.linalg.norm(b - a)) * 240, 250)
    x0 = rnd.uniform(96, 370 - long) if burn > 0.5 else rnd.uniform(940, 1318 - long)
    P, N, C, U = [], [], [], []
    for e, x, rr in ((a, x0, r), (b, x0 + long, r2 or r)):
        for i in range(n + 1):
            q = math.tau * i / n
            d = A * math.cos(q) + B * math.sin(q)
            P.append(e + d * rr)
            N.append(d)
            C.append(tone(k))
            U.append(px(x, y0 + (y1 - y0) * abs(2 * i / n - 1)))
    emit(part, "wall", P, N, C, [(i, i + 1, n + 2 + i, n + 1 + i) for i in range(n)], U)
    for s, nn in ((0, -T_), (n + 1, T_)):
        emit(part, "wall", P[s:s + n], [nn] * n, [tone(k * 0.75)] * n, [tuple(range(n))], [px(x0, y0 + 8)] * n)


# ---------- Snow, ice ----------

GRANITE = (0.86, 0.87, 0.86)
MOSS = (0.50, 0.60, 0.30)


def cut_stone(part, pts, n, k=1.0, moss=0.0):
    """A flat face of worked granite. moss: how green its lower edge is."""
    ys = [float(np.asarray(q)[1]) for q in pts]
    lo, hi = min(ys), max(ys)
    C = [mul(mix(GRANITE, MOSS, 0.75 * moss * (1.0 if hi - lo < 1e-3 else 1.0 - (y - lo) / (hi - lo))), k) for y in ys]
    emit(part, "stone", pts, [n] * len(pts), C, [tuple(range(len(pts)))])


def blocks(part, a, b, y0, y1, N, course=0.36, long=0.95, moss=0.5):
    """A face of squared stones from a to b between two heights, with dark joints."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = float(np.linalg.norm(b - a))
    U = (b - a) / L
    cut_stone(part, [a + UP * y0 - N * 0.02, b + UP * y0 - N * 0.02, b + UP * y1 - N * 0.02, a + UP * y1 - N * 0.02], N, 0.22)
    rows = max(1, round((y1 - y0) / course))
    h = (y1 - y0) / rows
    for r in range(rows):
        x = -long * (0.5 if r % 2 else 0.0) * rnd.uniform(0.7, 1.0)
        while x < L - 0.01:
            w = long * rnd.uniform(0.72, 1.3)
            u0, u1 = max(0.0, x) + 0.008, min(L, x + w) - 0.008
            if L - u1 < 0.16:
                u1 = L - 0.004
                w = L - x + 0.1
            if u1 - u0 > 0.06:
                o = N * rnd.uniform(-0.004, 0.018)
                e = 0.02
                v0, v1 = y0 + r * h + 0.007, y0 + (r + 1) * h - 0.007
                P = [a + U * u + UP * y + o - N * 0.016 for u, y in ((u0, v0), (u1, v0), (u1, v1), (u0, v1))] + [a + U * u + UP * y + o for u, y in ((u0 + e, v0 + e), (u1 - e, v0 + e), (u1 - e, v1 - e), (u0 + e, v1 - e))]
                nn = [unit(N + (U * su + UP * sv) * 0.7) for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [N] * 4
                c = mul(mix(GRANITE, MOSS, 0.7 * moss * max(0.0, 1 - r / max(1, rows - 0.4)) * rnd.uniform(0.3, 1.0)), rnd.uniform(0.82, 1.08))
                emit(part, "stone", P, nn, [mul(c, 0.8)] * 4 + [c] * 4, [(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
            x += w


def drift(part, at, u, v, thick, nu, nv, seed=0.0, roll=0.28, lip=0.0, bare=0.0, edges=(1, 1, 1, 1), tint=1.0):
    """Snow lying on a surface. at(u, v) gives (point, normal); u and v are (from, to) in metres. It thins out over
    `roll` metres at the edges marked (left, right, low, high); lip: how far it hangs over the low one;
    bare: how much of it has slid off."""
    us = np.linspace(u[0], u[1], nu + 1)
    vs = np.linspace(v[0], v[1], nv + 1)
    P = np.zeros((nv + 1, nu + 1, 3))
    Hh = np.zeros((nv + 1, nu + 1))
    for j, vv in enumerate(vs):
        for i, uu in enumerate(us):
            e = 9.0
            for on, d in zip(edges, (uu - u[0], u[1] - uu, vv - v[0], v[1] - vv)):
                if on:
                    e = min(e, d)
            f = math.sqrt(min(1.0, max(0.0, e) / roll))
            lump = 0.5 + 0.5 * math.sin(uu * 1.7 + seed) * math.sin(vv * 1.3 + seed * 2.1) * 0.6 + 0.2 * math.sin(uu * 4.1 + vv * 2.7 + seed)
            gone = 0.0
            if bare > 0.0:
                gone = max(0.0, 0.5 + 0.5 * math.sin(uu * 1.1 + seed * 1.7 + 0.8 * math.sin(vv * 0.9)) * math.cos(vv * 1.25 + seed) - (1 - bare)) * 6.0
            Hh[j, i] = thick * f * (0.62 + 0.55 * lump) * max(0.0, 1.0 - gone) - (0.03 if gone >= 1.0 else 0.0)
            q, n = at(uu + (0.05 * math.sin(vv * 5 + seed) if i in (0, nu) else 0.0), vv)
            p = np.asarray(q, float) + np.asarray(n, float) * Hh[j, i]
            if lip and j == 0:
                p = p - UP * lip * (0.55 + 0.45 * math.sin(uu * 3.1 + seed)) - UP * 0.02
            P[j, i] = p
    N = np.zeros_like(P)
    for j in range(nv + 1):
        for i in range(nu + 1):
            a = P[j, min(i + 1, nu)] - P[j, max(i - 1, 0)]
            b = P[min(j + 1, nv), i] - P[max(j - 1, 0), i]
            n = np.cross(a, b)
            m = at(us[i], vs[j])[1]
            if float(n @ m) < 0:
                n = -n
            N[j, i] = unit(n) if float(n @ n) > 1e-12 else np.asarray(m, float)
    C = [mul(WHITE, tint * (0.90 + 0.10 * min(1.0, max(0.0, Hh[j, i]) / max(thick, 1e-6)))) for j in range(nv + 1) for i in range(nu + 1)]
    w = nu + 1
    faces = [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(nv) for i in range(nu)
             if max(Hh[j, i], Hh[j, i + 1], Hh[j + 1, i], Hh[j + 1, i + 1]) > -0.02]
    emit(part, "snow", P.reshape(-1, 3), N.reshape(-1, 3), C, faces)
    return P


def icicles(part, a, b, many, long=0.28):
    a, b = np.asarray(a, float), np.asarray(b, float)
    for _ in range(many):
        p = a + (b - a) * rnd.random()
        L = long * rnd.uniform(0.25, 1.15)
        r = 0.008 + L * 0.035
        q = rnd.uniform(0, 1.5)
        ring = [p + V3(math.cos(q + math.tau * i / 4) * r, 0, math.sin(q + math.tau * i / 4) * r) for i in range(4)]
        tip = p - UP * L
        for i in range(4):
            u, v = ring[i], ring[(i + 1) % 4]
            n = unit((u + v) / 2 - p)
            emit(part, "ice", [u, v, tip], [n] * 3, [(0.80, 0.90, 0.98)] * 3, [(0, 1, 2)])


# ---------- Walls ----------

BASE = 0.42         # the footing's height: floors lie on it


def grown(loop, d):
    """A closed loop of corners (x, z) moved outwards by d (it runs so that the outside is on one side: footing())."""
    M = len(loop)
    out = []
    for i in range(M):
        p, a, b = (np.array(loop[(i + j) % M], float) for j in (0, -1, 1))
        u, v = (p - a) / np.linalg.norm(p - a), (b - p) / np.linalg.norm(b - p)
        first = np.array((-u[1], u[0]))
        n = first + np.array((-v[1], v[0]))
        out.append(p + n * d / max(1e-6, float(n @ first)))
    return out


def footing(part, loop, low=-0.8, top=BASE, out=0.10):
    """Mossy field stones under a wall, round a closed loop of corners (x, z)."""
    M = len(loop)
    c = np.mean(np.array(loop, float), 0)
    if np.linalg.norm(grown(loop, 0.1)[0] - c) < np.linalg.norm(np.array(loop[0]) - c):
        loop = loop[::-1]
    rows = [(top, 638, 0.0), (top * 0.45, 686, 0.03), (0.0, 731, 0.05), (0.0, 644, 0.05), (low, 726, 0.13)]
    rings = [grown(loop, out + r[2]) for r in rows]
    inner = grown(loop, -0.12)
    for e in range(M):
        f = (e + 1) % M
        L = math.dist(loop[e], loop[f])
        T_ = V3(loop[f][0] - loop[e][0], 0, loop[f][1] - loop[e][1]) / L
        n = V3(-T_[2], 0, T_[0])
        cnt = max(1, round(L / 0.622))
        off = rnd.randrange(18)
        jut = [[rnd.uniform(-0.03, 0.05) if 0 < i < cnt else 0.0 for i in range(cnt + 1)] for _ in rows]
        jut[3] = jut[2]

        def at(r, i, ring=None):
            a, b = (ring or rings[r])[e], (ring or rings[r])[f]
            t = i / cnt
            return V3(a[0] + (b[0] - a[0]) * t, rows[r][0], a[1] + (b[1] - a[1]) * t) + n * (jut[r][i] if ring is None else 0.0)
        for i in range(cnt):
            for r in (0, 1, 3):
                g = (i + off + r * 5) % 18
                x0, x1 = (g * 149.3, (g + 1) * 149.3) if g < 9 else ((18 - g) * 149.3, (17 - g) * 149.3)
                skin(part, [at(r + 1, i), at(r + 1, i + 1), at(r, i + 1), at(r, i)], (x0, rows[r][1], x1, rows[r + 1][1]), unit(n + UP * 0.15), 1.0)
            g = (i + off) % 18
            x0 = (g if g < 9 else 17 - g) * 149.3
            skin(part, [at(0, i), at(0, i + 1), at(0, i + 1, inner), at(0, i, inner)], (x0, 638, x0 + 149, 654), UP, 1.0)


def plaster(part, o, U, N, L, h, burn, whole=True, k=1.0):
    """A panel of clay plaster from o (its lower left): L wide, h high. Not whole: a corner of it has come away."""
    rect = PLASTER[rnd.randrange(0, 2)] if burn > 0.45 else PLASTER[rnd.randrange(1, 4)]
    if h < 0.5:
        rect = PLASTER[rnd.randrange(4, 6)]
    x0, y0, x1, y1 = rect
    if rnd.random() < 0.5:
        x0, x1 = x1, x0
    k *= 1.0 - 0.38 * max(0.0, burn - 0.5) * 2
    nx, ny = (1, 1) if whole else (6, 4)
    gx = [[(i / nx) + (rnd.uniform(-0.06, 0.06) if 0 < i < nx else 0.0) for i in range(nx + 1)] for _ in range(ny + 1)]
    gy = [[(j / ny) + (rnd.uniform(-0.09, 0.09) if 0 < j < ny else 0.0) for _ in range(nx + 1)] for j in range(ny + 1)]
    corner = (rnd.choice((0.0, 1.0)), 1.0)
    far = rnd.uniform(0.42, 0.95)
    for j in range(ny):
        for i in range(nx):
            c = ((i + 0.5) / nx, (j + 0.5) / ny)
            if not whole and math.hypot(c[0] - corner[0], (c[1] - corner[1]) * 0.8) + rnd.uniform(-0.08, 0.08) < far:
                continue
            q = [(gx[j][i], gy[j][i]), (gx[j][i + 1], gy[j][i + 1]), (gx[j + 1][i + 1], gy[j + 1][i + 1]), (gx[j + 1][i], gy[j + 1][i])]
            for side, kk in ((1, 1.0), (-1, 0.8)):
                P = [o + U * L * a + UP * h * b + N * 0.024 * side for a, b in q]
                emit(part, "wall", P, [N * side] * 4, [tone(k * kk)] * 4, [(0, 1, 2, 3)], [px(x0 + (x1 - x0) * a, y1 + (y0 - y1) * b) for a, b in q])


def lattice(part, o, U, N, w, h, burn, torn=0.5):
    """A window: a frame, thin bars and rails in front of paper that has seen better days."""
    for a, b in ((V3(0, 0, 0), V3(w, 0, 0)), (V3(0, h, 0), V3(w, h, 0)), (V3(0, 0, 0), V3(0, h, 0)), (V3(w, 0, 0), V3(w, h, 0))):
        timber(part, o + U * a[0] + UP * a[1] + N * 0.03, o + U * b[0] + UP * b[1] + N * 0.03, 0.075, 0.09, N, burn, k=0.95)
    n = max(4, round(w / 0.125))
    for i in range(1, n):
        x = w * i / n
        timber(part, o + U * x + N * 0.035, o + U * x + UP * h + N * 0.035, 0.026, 0.026, N, burn, k=1.0, caps=False)
    for f in (0.30, 0.42, 0.72):
        timber(part, o + UP * h * f + N * 0.018, o + U * w + UP * h * f + N * 0.018, 0.022, 0.018, N, burn, k=0.9, caps=False)
    cols = 4
    for c in range(cols):
        u0, u1 = w * c / cols, w * (c + 1) / cols
        P = [(u0, 0), (u1, 0), (u1, h), (u0, h)]
        if rnd.random() < torn:          # torn: a jagged edge somewhere across it
            y = h * rnd.uniform(0.25, 0.8)
            zig = [(u0 + (u1 - u0) * i / 6, y + rnd.uniform(-0.12, 0.12) * h) for i in range(7)]
            P = [(u1, 0), (u0, 0)][::-1] + zig[::-1] if rnd.random() < 0.6 else zig + [(u1, h), (u0, h)]
        elif rnd.random() < torn * 0.4:
            continue
        col = mul((0.70, 0.655, 0.56), rnd.uniform(0.84, 1.04) * (1 - 0.45 * burn))
        mid = np.mean(np.array(P), 0)
        pts = [o + U * mid[0] + UP * mid[1] + N * rnd.uniform(-0.01, 0.0)] + [o + U * a + UP * b for a, b in P]
        for s in (1, -1):
            emit(part, "paper", pts, [N * s] * len(pts), [col] * len(pts), [(0, 1 + i, 1 + (i + 1) % len(P)) for i in range(len(P))])


def bay(part, kind, a, b, N, y0, h, burn0, burn1, low=1.02, fresh=False):
    """One bay of a wall from a to b (posts stand at both), its foot at y0. kinds: w boards under plaster, n the same with a
    window, p plaster, b broken, v upright boards, l lattice door, d an open doorway, o nothing left."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = float(np.linalg.norm(b - a))
    U = (b - a) / L
    burn = (burn0 + burn1) / 2
    o = a + UP * y0
    e = 0.07                                   # half a post
    inner = L - 2 * e
    if kind in "wnbp":
        rows = 0 if kind == "p" else max(1, round(low / 0.172))
        rh = low / rows if rows else 0.0
        for r in range(rows):
            if kind == "b" and rnd.random() < 0.16 + 0.05 * r:
                continue
            p, q = o + U * e + UP * (rh * (r + 0.5)), o + U * (L - e) + UP * (rh * (r + 0.5))
            if kind == "b" and rnd.random() < 0.30:         # burnt through before its end
                q = p + (q - p) * rnd.uniform(0.3, 0.8)
            sag = V3(0, rnd.uniform(-0.012, 0.012), 0)
            timber(part, p, q + sag, rh * 1.03, 0.024, N, burn0, burn1, k=1.28 - 0.28 * burn, caps=kind == "b", sides=True)
        if rows:
            timber(part, o + UP * (low + 0.03) + N * 0.012, o + U * L + UP * (low + 0.03) + N * 0.012, 0.06, 0.11, N, burn0, burn1)
        yb = low + 0.06 if rows else 0.05
        up = h - yb - 0.10
        if kind == "n":
            wide, high = inner * 0.86, min(0.86, up * 0.86 if up > 0.7 else up)
            x = (L - wide) / 2
            lattice(part, o + U * x + UP * yb, U, N, wide, high, burn)
            for u0, u1 in ((e, x), (x + wide, L - e)):
                if u1 - u0 > 0.03:
                    plaster(part, o + U * u0 + UP * yb, U, N, u1 - u0, high, burn)
            if up - high > 0.06:
                plaster(part, o + U * e + UP * (yb + high), U, N, inner, up - high, burn)
        elif kind == "b":
            if rnd.random() < 0.72:
                plaster(part, o + U * e + UP * yb, U, N, inner, up, burn, False)
        else:
            plaster(part, o + U * e + UP * yb, U, N, inner, up, burn, burn < 0.93)
    elif kind == "v":
        x = e
        while x < L - e - 0.02:
            w = min(rnd.uniform(0.17, 0.25), L - e - x)
            t = rnd.uniform(0.0, 0.05) if not fresh else 0.0
            if fresh:
                plank(part, "fresh", o + U * (x + w / 2) + UP * 0.02, o + U * (x + w / 2) + UP * (h - 0.06), w - 0.006, 0.026, N, mul((1.0, 1.0, 1.0), rnd.uniform(0.86, 1.08)), segs=1)
            else:
                timber(part, o + U * (x + w / 2) + UP * t, o + U * (x + w / 2) + UP * (h - 0.06), w - 0.006, 0.024, N, burn0, k=1.0, caps=False)
            x += w
    elif kind == "l":
        timber(part, o + U * e + UP * 0.05, o + U * (L - e) + UP * 0.05, 0.09, 0.06, N, burn)
        n = max(5, round(inner / 0.11))
        for i in range(n + 1):
            u = e + inner * i / n
            timber(part, o + U * u, o + U * u + UP * (h - 0.12), 0.036, 0.034, N, burn, caps=False)
        for f in (0.2, 0.5, 0.8):
            timber(part, o + U * e + UP * h * f - N * 0.02, o + U * (L - e) + UP * h * f - N * 0.02, 0.05, 0.02, N, burn, caps=False)
    if kind not in "do":
        c = (a + b) / 2
        solid((L, h if kind != "b" else min(h, 1.5), 0.14), c + UP * (y0 + (h if kind != "b" else min(h, 1.5)) / 2), 0.0, math.atan2(-U[2], U[0]))


def sides_of(W, D):
    """The four walls: corner to corner, seen from outside from left to right, and which way each looks."""
    w, d = W / 2, D / 2
    return {"front": (V3(-w, 0, d), V3(w, 0, d), V3(0, 0, 1)), "right": (V3(w, 0, d), V3(w, 0, -d), V3(1, 0, 0)),
            "back": (V3(w, 0, -d), V3(-w, 0, -d), V3(0, 0, -1)), "left": (V3(-w, 0, -d), V3(-w, 0, d), V3(-1, 0, 0))}


def storey(part, W, D, y0, h, plan, burn, fresh=False, snow=0.0, low=1.02, beams=True):
    """One floor of a house: posts, rails, and what is between them. plan: {side: kinds, one letter a bay};
    burn(x, z): how badly it burnt there."""
    done = set()
    for name, (a, b, N) in sides_of(W, D).items():
        kinds = plan[name]
        n = len(kinds)
        pts = [a + (b - a) * i / n for i in range(n + 1)]
        for i, p in enumerate(pts):
            key = (round(p[0], 2), round(p[2], 2))
            if key in done:
                continue
            done.add(key)
            q = burn(p[0], p[2])
            broken = q > 0.95 and rnd.random() < plan.get("fallen", 0.0) and 0 < i < n
            top = h * rnd.uniform(0.35, 0.8) if broken else h
            if fresh:
                plank(part, "fresh", p + UP * y0, p + UP * (y0 + top), 0.15, 0.15, N, mul((1, 1, 1), rnd.uniform(0.9, 1.05)))
            else:
                timber(part, p + UP * (y0 - 0.02), p + UP * (y0 + top), 0.155, 0.155, N, q, snow=0.0)
                if broken or (snow and kinds == "o" * n):
                    cap(part, p + UP * (y0 + top), 0.10)
            solid((0.18, top, 0.18), p + UP * (y0 + top / 2))
        for i, kind in enumerate(kinds):
            p, q = pts[i], pts[i + 1]
            bay(part, kind, p, q, N, y0, h, burn(p[0], p[2]), burn(q[0], q[2]), low, fresh)
        if beams:
            for i in range(n):
                p, q = pts[i] + UP * (y0 + h - 0.06), pts[i + 1] + UP * (y0 + h - 0.06)
                k0, k1 = burn(pts[i][0], pts[i][2]), burn(pts[i + 1][0], pts[i + 1][2])
                if min(k0, k1) > 0.95 and rnd.random() < plan.get("fallen", 0.0) * 0.6:
                    q = p + (q - p) * rnd.uniform(0.2, 0.6) - UP * rnd.uniform(0.0, 0.5)
                if fresh:
                    plank(part, "fresh", p, q, 0.17, 0.13, N, (1, 1, 1))
                else:
                    timber(part, p, q, 0.17, 0.13, N, k0, k1, snow=snow)


def way_in(part, W, D, plan, deck=0.0, stones=True, top=BASE):
    """In front of every door and every gap somebody could go through: a stepping stone, and (unseen) a slope up to
    the floor, as nobody in this game lifts their feet for a step. deck: how far the front's floor reaches out."""
    for name, (a, b, N) in sides_of(W, D).items():
        kinds = plan.get(name, "")
        U = (b - a) / float(np.linalg.norm(b - a))
        w = float(np.linalg.norm(b - a)) / max(1, len(kinds))
        out = deck if name == "front" else 0.0
        for i, kind in enumerate(kinds):
            if kind not in "do":
                continue
            m = a + U * w * (i + 0.5) + N * out
            low = here(m + N * 1.1)
            g = land(float(low[0]), float(low[2])) - float(XF[1][1])
            rise = top - g
            if rise < 0.05:
                continue
            run = max(0.9, rise * 1.9)
            wide = min(w - 0.1, 1.7) if not out else 2.4
            yaw = math.atan2(N[0], N[2])
            ang = math.atan2(rise, run)
            c = m + N * (run / 2 + 0.02) + UP * (top - rise / 2 - 0.07)
            solid((wide, 0.12, math.hypot(run, rise) + 0.12), c, ang, yaw)
            if stones and kind == "d":
                h = g + rise * 0.52
                q = [m + U * s * 0.62 + N * n_ for s, n_ in ((-1, 0.62), (1, 0.62), (1, 0.12), (-1, 0.12))]
                cut_stone(part, [v + UP * h for v in q], UP, 0.98)
                for i_, n in enumerate((N, U, -N, -U)):
                    cut_stone(part, [q[i_] + UP * (g - 0.4), q[(i_ + 1) % 4] + UP * (g - 0.4), q[(i_ + 1) % 4] + UP * h, q[i_] + UP * h], n, 0.88, 0.6)


def cap(part, p, r):
    """A little hat of snow."""
    n = 7
    P = [p + UP * r * 0.62]
    N = [UP]
    for j, (q, y) in enumerate(((0.75, 0.42), (1.05, 0.02))):
        for i in range(n):
            a = math.tau * i / n
            d = V3(math.cos(a), 0, math.sin(a))
            P.append(p + d * r * q * rnd.uniform(0.9, 1.1) + UP * r * y)
            N.append(unit(d * (0.5 + j) + UP))
    f = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)] + [(1 + i, 1 + (i + 1) % n, 1 + n + (i + 1) % n, 1 + n + i) for i in range(n)]
    emit(part, "snow", P, N, [WHITE] * len(P), f)


# ---------- Roofs ----------

def lean_to(part, a, b, N, y, deep, fall, burn, posts=0, snow=0.16, low=0.0, ice=10, fresh=False):
    """The little roof over a front: boards that slope away from the wall between a and b, on posts or on brackets,
    under snow with ice along its edge. y: where it meets the wall; fall: how far it drops over `deep` metres."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = float(np.linalg.norm(b - a))
    U = (b - a) / L
    dn = unit(N * deep - UP * fall)
    up = unit(np.cross(U, dn))
    up = up if up[1] > 0 else -up
    S = math.hypot(deep, fall)
    ext = 0.32
    n = max(2, round(L / 1.82))
    for i in range(n + 1):
        p = a + U * L * i / n + UP * (y - 0.10)
        q = p + dn * (S - 0.18)
        k = burn(p[0], p[2])
        timber(part, p, q, 0.10, 0.10, U, k)
        if posts:
            foot = p + N * (deep - 0.22)
            top = y - 0.12 - fall * (deep - 0.22) / deep
            timber(part, V3(foot[0], low, foot[2]), V3(foot[0], top, foot[2]), 0.14, 0.14, N, k)
            solid((0.16, top - low, 0.16), V3(foot[0], (low + top) / 2, foot[2]))
        else:
            timber(part, a + U * L * i / n + UP * (y - 0.62) + N * 0.06, p + dn * S * 0.62 - UP * 0.05, 0.07, 0.07, U, k, caps=False)
    if posts:
        p, q = a + N * (deep - 0.22) + UP * (y - 0.12 - fall * (deep - 0.22) / deep), b + N * (deep - 0.22) + UP * (y - 0.12 - fall * (deep - 0.22) / deep)
        timber(part, p - U * 0.2, q + U * 0.2, 0.13, 0.10, N, burn(a[0], a[2]), burn(b[0], b[2]))
    x = -ext
    while x < L + ext - 0.02:
        w = min(rnd.uniform(0.2, 0.3), L + ext - x)
        p = a + U * (x + w / 2) + UP * (y + 0.0) + up * 0.05
        k = burn(p[0], p[2])
        timber(part, p - dn * 0.05, p + dn * (S + rnd.uniform(0.0, 0.05)), w + 0.02, 0.026, up, k, k=0.92, caps=True)
        x += w
    edge = a + dn * S + UP * y
    timber(part, edge - U * ext, edge + U * (L + ext), 0.10, 0.035, unit(N + UP * 0.2), burn(a[0], a[2]), burn(b[0], b[2]))
    if snow:
        def at(u, v):
            return a + U * u + UP * y + up * 0.066 + dn * (S + 0.05 - v), up
        drift(part, at, (-ext - 0.02, L + ext + 0.02), (0.0, S + 0.04), snow, max(6, round((L + 0.6) / 0.42)), 5, rnd.uniform(0, 9), 0.22, 0.05, edges=(1, 1, 1, 0))
    if ice:
        icicles(part, edge - U * ext - UP * 0.04, edge + U * (L + ext) - UP * 0.04, ice)
    # It keeps the snow off you, and nothing walks through it.
    m = (a + b) / 2 + UP * y + dn * S / 2
    solid((L + 2 * ext, 0.10, S), m, math.atan2(fall, deep), math.atan2(N[0], N[2]))


def straw_roof(part, W, D, y, rise, burn, out=0.55, thick=0.30, snow=0.15, bare=0.0, poles=True, new=False, ice=14):
    """Thatch over a house whose ridge runs along x, with the poles across it, and its gables."""
    keep = farm_kit.THATCH
    farm_kit.THATCH = (0.60, 0.50, 0.33) if new else (0.46, 0.405, 0.32)
    x0, x1 = -W / 2 - 0.55, W / 2 + 0.55
    lie, Ls = thatch(part, x0, x1, y, y + rise, D / 2, out, thick, 0.08, 0.55)
    farm_kit.THATCH = keep
    slope = math.atan2(rise, D / 2)
    for s in (-1, 1):
        n = V3(0, math.cos(slope), s * math.sin(slope))
        if snow:
            drift(part, lambda u, v, s=s, n=n: (lie(s, u, v, thick + 0.05), n), (x0 - 0.08, x1 + 0.08), (-0.10, Ls - 0.42), snow, max(8, round((x1 - x0) / 0.5)), 9, 3.0 + s, 0.30, 0.07, bare)
        if ice and s > 0 or (ice and not new):
            icicles(part, lie(s, x0, -0.04, 0.05), lie(s, x1, -0.04, 0.05), ice)
        c = lie(s, 0.0, Ls / 2, thick / 2)
        solid((x1 - x0, thick, Ls), c, s * slope, 0.0)
    if poles:
        x = x0 + 0.5
        while x < x1 - 0.3:
            for s in (-1, 1):
                timber(part, lie(s, x + 0.05 * s, Ls - 0.62, thick + 0.12), lie(s, x + 0.05 * s, Ls + 0.52, thick + 0.12), 0.085, 0.085, V3(1, 0, 0), 0.0, snow=0.03 if snow else 0.0)
            x += rnd.uniform(0.85, 1.05)
        timber(part, V3(x0 - 0.25, y + rise + thick * 1.35 + 0.16, 0), V3(x1 + 0.25, y + rise + thick * 1.35 + 0.16, 0), 0.10, 0.10, UP, 0.0, snow=0.05 if snow else 0.0)
    gables(part, W, D, y, rise, burn, new)
    for x in np.linspace(-W / 2 + 0.1, W / 2 - 0.1, max(3, round(W / 1.82) + 1)):
        for s in (-1, 1):
            a, b = V3(x, y + 0.02, s * D / 2), V3(x, y + rise - 0.05, 0)
            if new:
                plank(part, "fresh", a, b, 0.11, 0.11, V3(1, 0, 0), (0.95, 0.95, 0.95), caps=False)
            else:
                pole(part, a, b, 0.055, 0.0, 5, 0.8)
        if new:
            plank(part, "fresh", V3(x, y, -D / 2), V3(x, y, D / 2), 0.14, 0.18, UP, (0.95, 0.95, 0.95), caps=False)
        else:
            timber(part, V3(x, y, -D / 2), V3(x, y, D / 2), 0.14, 0.18, UP, burn(x, 0), k=0.8, caps=False)


def gables(part, W, D, y, rise, burn, fresh=False, which=(-1, 1)):
    for sx in which:
        N = V3(sx, 0, 0)
        x = -D / 2 + 0.05
        while x < D / 2 - 0.08:
            w = min(rnd.uniform(0.18, 0.26), D / 2 - 0.05 - x)
            m = x + w / 2
            h = rise * (1 - abs(m) / (D / 2))
            if h > 0.12:
                a, b = V3(sx * (W / 2 - 0.02), y - 0.02, m), V3(sx * (W / 2 - 0.02), y + h - 0.02, m)
                if fresh:
                    plank(part, "fresh", a, b, w - 0.006, 0.026, N, mul((1, 1, 1), rnd.uniform(0.86, 1.06)), caps=False)
                else:
                    timber(part, a, b, w - 0.006, 0.024, N, burn(sx * W / 2, m), k=0.92, caps=False)
            x += w


def board_roof(part, W, D, y, rise, burn, out=0.5, snow=0.17, bare=0.0, ice=12, ends=0.45, solid_too=True):
    """Boards down the slope, held by poles with stones on them. Ridge along x."""
    slope = math.atan2(rise, D / 2)
    S = math.hypot(rise, D / 2) + out
    x0, x1 = -W / 2 - ends, W / 2 + ends
    for s in (-1, 1):
        dn = V3(0, -math.sin(slope), s * math.cos(slope))
        up = V3(0, math.cos(slope), s * math.sin(slope))
        top = V3(0, y + rise + 0.05, 0)
        x = x0
        while x < x1 - 0.02:
            w = min(rnd.uniform(0.2, 0.32), x1 - x)
            m = x + w / 2
            lift = rnd.uniform(0.0, 0.022)
            timber(part, top + V3(m, 0, 0) + up * lift, top + V3(m, 0, 0) + dn * (S + rnd.uniform(-0.03, 0.06)) + up * lift, w + 0.015, 0.026, up, burn(m, s * D / 2), k=0.95)
            x += w
        for f in (0.22, 0.56, 0.90):
            p = top + dn * S * f + up * 0.055
            pole(part, p + V3(x0 - 0.1, 0, 0), p + V3(x1 + 0.1, 0, 0), 0.035, burn(0, s * D / 2), 5)
            for _ in range(round((x1 - x0) / 1.5)):
                stone(part, p + V3(rnd.uniform(x0 + 0.2, x1 - 0.2), 0, 0) + up * 0.02 - dn * 0.09, rnd.uniform(0.08, 0.13))
        if snow:
            drift(part, lambda u, v, up=up, dn=dn: (top + V3(u, 0, 0) + dn * (S + 0.05 - v) + up * 0.05, up), (x0 - 0.02, x1 + 0.02), (0.0, S + 0.02), snow, max(8, round((x1 - x0) / 0.45)), 9, rnd.uniform(0, 9), 0.25, 0.05, bare, edges=(1, 1, 1, 0))
        if ice:
            icicles(part, top + V3(x0, 0, 0) + dn * S - UP * 0.02, top + V3(x1, 0, 0) + dn * S - UP * 0.02, ice)
        if solid_too:
            solid((x1 - x0, 0.12, S), top + dn * S / 2, s * slope, 0.0)
    timber(part, V3(x0 - 0.05, y + rise + 0.12, 0), V3(x1 + 0.05, y + rise + 0.12, 0), 0.24, 0.05, UP, burn(-W / 2, 0), burn(W / 2, 0), snow=0.06 if snow else 0.0)
    gables(part, W, D, y, rise, burn)
    for x in np.linspace(-W / 2, W / 2, max(3, round(W / 1.82) + 1)):
        timber(part, V3(x, y, -D / 2), V3(x, y, D / 2), 0.12, 0.16, UP, burn(x, 0), k=0.8, caps=False)


def stone(part, p, r, moss=False):
    """A round field stone out of the picture's footing, with a little snow on it."""
    n, m = 7, 4
    sq = (rnd.uniform(0.8, 1.25), rnd.uniform(0.55, 0.8), rnd.uniform(0.8, 1.2))
    x0, y0 = rnd.choice(((140, 660), (655, 660), (875, 655), (1010, 660), (1195, 655)))
    P, N, C, U = [], [], [], []
    for j in range(m + 1):
        t = math.pi * j / m
        for i in range(n + 1):
            a = math.tau * i / n
            d = V3(math.sin(t) * math.cos(a), math.cos(t), math.sin(t) * math.sin(a))
            k = 1 + 0.10 * math.sin(3 * a + p[0]) * math.sin(t)
            P.append(p + d * V3(*sq) * r * k)
            N.append(unit(d / V3(*sq)))
            C.append(tone(1.0))
            U.append(px(x0 + 34 * abs(2 * i / n - 1), y0 + 26 * j / m))
    w = n + 1
    emit(part, "wall", P, N, C, [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(m) for i in range(n)], U)


def bones(part, W, D, y, rise, burn, gone=0.3, snow=0.035):
    """What a fire leaves of a roof: tie beams, rafters, a broken ridge."""
    n = max(3, round(W / 0.92))
    xs = np.linspace(-W / 2, W / 2, n + 1)
    for i, x in enumerate(xs):
        q = burn(x, 0)
        if i % 2 == 0:
            timber(part, V3(x, y - 0.02, -D / 2 - 0.1), V3(x, y - 0.02, D / 2 + 0.1), 0.15, 0.19, UP, q, snow=snow)
            timber(part, V3(x, y, 0), V3(x, y + rise, 0), 0.12, 0.12, V3(0, 0, 1), q)
        for s in (-1, 1):
            r = rnd.random()
            if r < gone * 0.55:
                continue
            a, b = V3(x, y + 0.08, s * (D / 2 + 0.35)), V3(x, y + rise + 0.04, 0)
            a = a - UP * 0.35 * rise / (D / 2)
            if r < gone:                       # snapped
                b = a + (b - a) * rnd.uniform(0.35, 0.7) - UP * rnd.uniform(0.05, 0.4)
            timber(part, a, b, 0.09, 0.10, V3(1, 0, 0), q, snow=snow)
    m = len(xs) - 1
    cut = rnd.randint(m // 2, m)
    timber(part, V3(xs[0] - 0.2, y + rise, 0), V3(xs[cut], y + rise, 0), 0.14, 0.16, UP, 1.0, snow=snow + 0.015)
    for s in (-1, 1):
        for f in (0.38, 0.74):
            i0, i1 = sorted(rnd.sample(range(m + 1), 2))
            if i1 - i0 < 2:
                i0, i1 = 0, m // 2 + 1
            p = V3(0, y + rise * f, s * D / 2 * (1 - f))
            timber(part, p + V3(xs[i0], 0.07, 0), p + V3(xs[i1], 0.07, 0), 0.07, 0.08, UP, 1.0, snow=snow)


def fallen(part, W, D, y, many, burn=1.0):
    """Burnt beams that came down, leaning and lying, with snow along them."""
    for _ in range(many):
        a = V3(rnd.uniform(-W, W) * 0.42, y + rnd.uniform(0.06, 0.3), rnd.uniform(-D, D) * 0.42)
        q = rnd.random() * math.tau
        L = rnd.uniform(1.2, 3.4)
        b = a + V3(math.cos(q) * L, 0, math.sin(q) * L)
        b = V3(max(-W / 2 + 0.1, min(W / 2 - 0.1, b[0])), y + rnd.uniform(0.05, 1.5), max(-D / 2 + 0.1, min(D / 2 - 0.1, b[2])))
        timber(part, a, b, rnd.uniform(0.07, 0.15), rnd.uniform(0.07, 0.15), V3(0.2, 0.1, 1), burn, snow=0.04)


def snow_floor(part, W, D, y, thick=0.22, seed=1.0):
    drift(part, lambda u, v: (V3(u, y, v), UP), (-W / 2 + 0.05, W / 2 - 0.05), (-D / 2 + 0.05, D / 2 - 0.05), thick, max(6, round(W / 0.7)), max(5, round(D / 0.7)), seed, 0.5, 0.0, 0.32)


def deck(part, W, D, y, burn, w=0.24):
    """Floor boards."""
    x = -W / 2 + 0.06
    while x < W / 2 - 0.08:
        ww = min(rnd.uniform(w * 0.8, w * 1.2), W / 2 - 0.06 - x)
        timber(part, V3(x + ww / 2, y - 0.02, -D / 2 + 0.06), V3(x + ww / 2, y - 0.02, D / 2 - 0.06), ww - 0.006, 0.03, UP, burn(x, -D / 2), burn(x, D / 2), k=0.9, caps=False, sides=False)
        x += ww


# ---------- From afar ----------

def far_walls(part, W, D, y0, y1, burn, base=True, skip=()):
    """Each wall is the picture itself."""
    for name, (a, b, N) in sides_of(W, D).items():
        if name in skip:
            continue
        L = float(np.linalg.norm(b - a))
        U = (b - a) / L
        q0, q1 = burn(a[0], a[2]), burn(b[0], b[2])
        if min(q0, q1) > 0.8:
            x0, x1 = 92, 500
        elif max(q0, q1) < 0.2:
            x0, x1 = 940, 1322
        else:
            x0, x1 = (92, 1322) if q0 > q1 else (1322, 92)
        n = max(1, round(L / (abs(x1 - x0) / 240.0)))
        for i in range(n):
            u0, u1 = L * i / n, L * (i + 1) / n
            xa, xb = (x0, x1) if i % 2 == 0 else (x1, x0)
            o = N * 0.02
            skin(part, [a + U * u0 + o + UP * y0, a + U * u1 + o + UP * y0, a + U * u1 + o + UP * y1, a + U * u0 + o + UP * y1], (xa, 116, xb, 736 if base else 603), N, 0.68)


def far_roof(part, W, D, y, rise, out, ends, thick, white=True, burn=0.0, new=False):
    slope = math.atan2(rise, D / 2)
    S = math.hypot(rise, D / 2) + out
    x0, x1 = -W / 2 - ends, W / 2 + ends
    for s in (-1, 1):
        dn = V3(0, -math.sin(slope), s * math.cos(slope))
        up = V3(0, math.cos(slope), s * math.sin(slope))
        top = V3(0, y + rise, 0) + up * thick
        q = [top + V3(x0, 0, 0) + dn * S, top + V3(x1, 0, 0) + dn * S, top + V3(x1, 0, 0), top + V3(x0, 0, 0)]
        if white:
            emit(part, "snow", q, [up] * 4, [mul(WHITE, 0.95)] * 4, [(0, 1, 2, 3)])
        elif new:
            emit(part, "thatch", q, [up] * 4, [(0.60, 0.485, 0.30)] * 4, [(0, 1, 2, 3)], [(x0 / 1.5, 0), (x1 / 1.5, 0), (x1 / 1.5, S / 1.5), (x0 / 1.5, S / 1.5)])
        low = [p - up * thick for p in q]
        for f, n in (((0, 1), dn), ((1, 2), V3(1, 0, 0)), ((3, 0), V3(-1, 0, 0))):
            i, j = f
            emit(part, "thatch", [low[i], low[j], q[j], q[i]], [n] * 4, [(0.30, 0.25, 0.19) if not new else (0.5, 0.4, 0.25)] * 4, [(0, 1, 2, 3)], [(0, 0), (S / 1.5, 0), (S / 1.5, 0.25), (0, 0.25)])
        emit(part, "thatch", low, [-up] * 4, [(0.12, 0.10, 0.08)] * 4, [(0, 1, 2, 3)], [(0, 0), (1, 0), (1, 1), (0, 1)])
    for sx in (-1, 1):
        P = [V3(sx * W / 2, y, -D / 2), V3(sx * W / 2, y, D / 2), V3(sx * W / 2, y + rise, 0)]
        U = [px(745 if burn < 0.5 else 95, 603), px(745 + 380 if burn < 0.5 else 370, 603), px(935 if burn < 0.5 else 230, 380)]
        emit(part, "wall", P, [V3(sx, 0, 0)] * 3, [tone(0.95)] * 3, [(0, 1, 2)], U)


def far_beams(part, W, D, y0, y1, rise, burn=1.0):
    """The skeleton of a burnt house, a few sticks of it."""
    def stick(a, b, w):
        a, b = np.asarray(a, float), np.asarray(b, float)
        T_ = unit(b - a)
        A = unit(np.cross(T_, (0.3, 0.2, 0.93)))
        B = np.cross(T_, A)
        for n, s in ((A, B), (-A, -B), (B, -A), (-B, A)):
            skin(part, [a + (n - s) * w / 2, b + (n - s) * w / 2, b + (n + s) * w / 2, a + (n + s) * w / 2], (100, 472, 340, 511), n)
    w, d = W / 2, D / 2
    for x in np.linspace(-w, w, 4):
        for z in (-d, d):
            stick((x, y0, z), (x, y1, z), 0.17)
        stick((x, y1, -d), (x, y1, d), 0.18)
        for s in (-1, 1):
            if rise:
                stick((x, y1 - 0.2, s * (d + 0.3)), (x, y1 + rise, 0), 0.12)
    for z in (-d, d):
        stick((-w, y1, z), (w, y1, z), 0.18)
    if rise:
        stick((-w - 0.2, y1 + rise, 0), (w * 0.5, y1 + rise, 0), 0.16)


# ---------- Small things ----------

def split_wood(part, x, z, W, D, h, y=0.0, mat=False):
    """A stack of split logs, their ends to the front (+z): rounds, halves and quarters, bark on the outside."""
    rows = max(2, round(h / 0.108))
    for r in range(rows):
        xx = x - W / 2 + (0.05 if r % 2 else 0.0)
        while xx < x + W / 2 - 0.06:
            w = rnd.uniform(0.105, 0.165)
            c = V3(xx + w / 2, y + 0.052 + r * 0.108 + rnd.uniform(-0.010, 0.010), z)
            R = w * 0.56
            kind, turn = rnd.random(), rnd.uniform(0, math.tau)
            if kind < 0.42:              # a round
                ring = [(math.cos(turn + math.tau * i / 7) * R * 0.96, math.sin(turn + math.tau * i / 7) * R * 0.90) for i in range(7)]
                bark = [1] * 7
            elif kind < 0.74:            # split once
                a0 = rnd.choice((0.0, math.pi)) + rnd.uniform(-0.35, 0.35)
                ring = [(math.cos(a0 + math.pi * i / 4) * R * 1.12, math.sin(a0 + math.pi * i / 4) * R * 1.12) for i in range(5)]
                bark = [1, 1, 1, 1, 0]
            else:                        # split again
                ring = [(0.0, 0.0)] + [(math.cos(turn + 0.55 * i) * R * 1.55, math.sin(turn + 0.55 * i) * R * 1.55) for i in range(4)]
                bark = [0, 1, 1, 1, 0]
            mx, my = np.mean(np.array(ring), 0)
            ring = [(a - mx, b - my) for a, b in ring]
            M = len(ring)
            k = rnd.uniform(0.78, 1.12)
            f = D / 2 + rnd.uniform(-0.05, 0.05)
            edge = r in (0, rows - 1) or xx < x - W / 2 + 0.09 or xx > x + W / 2 - 0.24
            for s in (1, -1):
                e = c + V3(0, 0, s * f)
                emit(part, "fresh", [e] + [e + V3(a, b, 0) for a, b in ring], [V3(0, 0, s)] * (M + 1), [mul((0.66, 0.60, 0.55), k)] + [mul((0.52, 0.47, 0.43), k)] * M,
                     [(0, 1 + i, 1 + (i + 1) % M) for i in range(M)], [(0.13, 0.15)] + [(0.13 + 0.03 * math.cos(math.tau * i / M), 0.15 + 0.02 * math.sin(math.tau * i / M)) for i in range(M)])
            for i in range(M):
                (ax, ay), (bx, by) = ring[i], ring[(i + 1) % M]
                n = unit(V3(by - ay, ax - bx, 0))
                n = n if float(n @ V3(ax + bx, ay + by, 0)) >= 0 else -n
                for z0, z1 in ((f, -f),) if edge else ((f, f - 0.16), (0.16 - f, -f)):      # (inside the stack only its ends show)
                    q = [c + V3(ax, ay, z0), c + V3(bx, by, z0), c + V3(bx, by, z1), c + V3(ax, ay, z1)]
                    if bark[i]:
                        g = rnd.uniform(100, 250)
                        skin(part, q, (g, 476, g + 90, 508), n, 1.0)
                    else:
                        emit(part, "fresh", q, [n] * 4, [mul((0.48, 0.44, 0.40), k)] * 4, [(0, 1, 2, 3)], [(0.10, 0.1), (0.16, 0.1), (0.16, 0.5), (0.10, 0.5)])
            xx += w + 0.004
    yy = y + rows * 0.108
    drift(part, lambda u, v: (V3(x + u, yy + 0.02 * math.sin(u * 9 + x), z + v), UP), (-W / 2 - 0.03, W / 2 + 0.03), (-D / 2 - 0.04, D / 2 + 0.04), 0.10, max(5, round(W / 0.3)), 4, x * 3.1, 0.16, 0.03, 0.12, edges=(1, 1, 1, 1))
    solid((W, rows * 0.108 + 0.1, D), V3(x, y + rows * 0.054, z))


def reed_fence(part, a, b, h=1.25):
    """Bundled reeds tied to poles, as high as your chest."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = float(np.linalg.norm(b - a))
    U = (b - a) / L
    N = V3(-U[2], 0, U[0])
    n = max(3, round(L / 0.115))
    for s in (1, -1):
        for i in range(n):
            top = h + rnd.uniform(-0.09, 0.10)
            u0, u1 = L * i / n, L * (i + 1) / n
            k, g = rnd.uniform(0.72, 1.12), rnd.random()
            P, Nn, C, Uv = [], [], [], []
            for j, (y, fat) in enumerate(((-0.3, 0.9), (0.18, 1.0), (0.36, 0.62), (0.57, 1.05), (0.78, 0.62), (top - 0.16, 1.2), (top, 0.75))):
                for w, out, side, t in ((0.0, 0.012, -0.9, 0.42), (0.30, 0.050, -0.35, 1.0), (0.72, 0.052, 0.35, 1.05), (1.0, 0.012, 0.9, 0.42)):
                    P.append(a + U * (u0 + (u1 - u0) * w) + UP * (y + (rnd.uniform(-0.05, 0.05) if j == 6 else 0.0)) + N * s * out * fat)
                    Nn.append(unit(N * s + U * side))
                    C.append(mul((0.74, 0.62, 0.42), k * t * (0.7 if j < 2 else 1.0)))
                    Uv.append((g + w * 0.085, y / 1.5))
            emit(part, "thatch", P, Nn, C, [(j * 4 + i_, j * 4 + i_ + 1, (j + 1) * 4 + i_ + 1, (j + 1) * 4 + i_) for j in range(6) for i_ in range(3)], Uv)
    for y in (0.36, 0.78):
        for s in (1, -1):
            pole(part, a + UP * y + N * s * 0.055, b + UP * y + N * s * 0.055, 0.018, 0.0, 4, 0.8)
    m = max(2, round(L / 1.3))
    for i in range(m + 1):
        p = a + U * L * i / m
        pole(part, p - UP * 0.3, p + UP * (h + 0.12), 0.036, 0.0, 6, 0.8)
        cap(part, p + UP * (h + 0.12), 0.055)
    solid((L, h + 0.3, 0.14), (a + b) / 2 + UP * (h / 2 - 0.15), 0.0, math.atan2(-U[2], U[0]))


def pail(part, p, r=0.17, h=0.30, handle=True):
    turned_ring(part, "fresh", [(r * 0.86, 0.0), (r, h), (r * 0.90, h), (r * 0.78, 0.05), (0.001, 0.05)], 12, (0.36, 0.38, 0.42), "y", 0.12, 12, p)
    for y in (0.07, h - 0.07):
        turned_ring(part, "hay", [(r * (0.88 + 0.12 * y / h) + 0.004, y - 0.018), (r * (0.88 + 0.12 * y / h) + 0.014, y), (r * (0.88 + 0.12 * y / h) + 0.004, y + 0.018)], 12, (0.42, 0.33, 0.19), "y", 0, 0, p)
    if handle:
        for s in (-1, 1):
            timber(part, p + V3(s * r * 0.95, h - 0.05, 0), p + V3(s * r * 0.95, h + 0.17, 0), 0.05, 0.02, V3(1, 0, 0), 0.0)
        timber(part, p + V3(-r * 1.1, h + 0.16, 0), p + V3(r * 1.1, h + 0.16, 0), 0.035, 0.03, UP, 0.0)


def trough(part, p, yaw):
    """The stone trough at the head of the street, its water frozen over."""
    c, s = math.cos(yaw), math.sin(yaw)
    X, Z = V3(c, 0, -s), V3(s, 0, c)
    L, W, h, t = 1.7, 0.78, 0.62, 0.11
    def q(x, y, z):
        return p + X * x + UP * y + Z * z
    faces = [([(-1, 0, 1), (1, 0, 1), (1, 1, 1), (-1, 1, 1)], Z, L), ([(1, 0, -1), (-1, 0, -1), (-1, 1, -1), (1, 1, -1)], -Z, L), ([(1, 0, 1), (1, 0, -1), (1, 1, -1), (1, 1, 1)], X, W), ([(-1, 0, -1), (-1, 0, 1), (-1, 1, 1), (-1, 1, -1)], -X, W)]
    for f, n, wide in faces:
        cut_stone(part, [q(x * L / 2 * (0.96 if y == 0 else 1.0), y * h - (0.2 if y == 0 else 0), z * W / 2 * (0.94 if y == 0 else 1.0)) for x, y, z in f], n, 0.8, 0.9)
    for x0, x1, z0, z1 in ((-L / 2, L / 2, W / 2 - t, W / 2), (-L / 2, L / 2, -W / 2, -W / 2 + t), (-L / 2, -L / 2 + t, -W / 2 + t, W / 2 - t), (L / 2 - t, L / 2, -W / 2 + t, W / 2 - t)):
        cut_stone(part, [q(x0, h, z1), q(x1, h, z1), q(x1, h, z0), q(x0, h, z0)], UP, 1.0)
    for x0, z0, x1, z1, n in ((-L / 2 + t, W / 2 - t, L / 2 - t, W / 2 - t, -Z), (-L / 2 + t, -W / 2 + t, L / 2 - t, -W / 2 + t, Z), (-L / 2 + t, -W / 2 + t, -L / 2 + t, W / 2 - t, X), (L / 2 - t, -W / 2 + t, L / 2 - t, W / 2 - t, -X)):
        cut_stone(part, [q(x0, h - 0.10, z0), q(x1, h - 0.10, z1), q(x1, h, z1), q(x0, h, z0)], n, 0.6)
    emit(part, "ice", [q(-L / 2 + t, h - 0.09, W / 2 - t), q(L / 2 - t, h - 0.09, W / 2 - t), q(L / 2 - t, h - 0.09, -W / 2 + t), q(-L / 2 + t, h - 0.09, -W / 2 + t)], [UP] * 4, [(0.20, 0.27, 0.30)] * 4, [(0, 1, 2, 3)])
    drift(part, lambda u, v: (q(u, h, -W / 2 + v), UP), (-L / 2, L / 2), (-0.03, t + 0.05), 0.07, 7, 2, 4.0, 0.1, 0.02)
    SOLID.append({"c": [round(float(v), 3) for v in here(p + UP * h / 2)], "s": [L, h, W], "r": [0.0, round(FACING[0] + yaw, 4)]})


def jetty(part, x, z, way, long):
    """Planks out over the water on posts, with snow on them (picture 4)."""
    level_ = T["level"]
    set_down(x, 0.0, z, way)
    top = level_ + 0.62
    w = 1.5
    # It starts where the bank is as high as it is (or, on a low bank, has boards up to it).
    into, g = 0.0, 0.0
    for i in range(36):
        q = here(V3(0, 0, -0.1 * i))
        g = land(float(q[0]), float(q[2]))
        into = 0.1 * i
        if g > top - 0.03:
            break
    low = g <= top - 0.03
    if low:
        into = 0.0
    set_down(x - math.sin(way) * into, 0.0, z - math.cos(way) * into, way)
    long += into
    n = round(long / 0.26)
    for i in range(n):
        zz = 0.13 + i * long / n
        timber(part, V3(-w / 2 + rnd.uniform(-0.05, 0.03), top - 0.02, zz), V3(w / 2 + rnd.uniform(-0.03, 0.05), top - 0.02 + rnd.uniform(-0.01, 0.01), zz), long / n - 0.018, 0.045, UP, 0.0)
    for s in (-1, 1):
        timber(part, V3(s * (w / 2 - 0.16), top - 0.13, 0), V3(s * (w / 2 - 0.16), top - 0.13, long), 0.13, 0.16, UP, 0.0, k=0.8)
        for i in range(max(2, round(long / 2.4)) + 1):
            zz = 0.3 + (long - 0.45) * i / max(2, round(long / 2.4))
            h = rnd.uniform(0.28, 0.46)
            pole(part, V3(s * (w / 2 + 0.06), top - 3.4, zz), V3(s * (w / 2 + 0.06), top + h, zz), 0.10, 0.0, 7, 0.9)
            cap(part, V3(s * (w / 2 + 0.06), top + h, zz), 0.13)
    drift(part, lambda u, v: (V3(u, top + 0.003, v), UP), (-w / 2 + 0.02, w / 2 - 0.02), (0.0, long - 0.05), 0.075, 7, round(long / 0.42), x * 1.3, 0.22, 0.0, 0.42)
    solid((w, 0.3, long), V3(0, top - 0.15, long / 2))
    floor(w, long, 0.0, long / 2, top)
    # Boards from the bank up to it.
    back = here(V3(0, 0, -1.7))
    g = land(float(back[0]), float(back[2])) - 0.03
    if low:
        for i in range(5):
            u = -0.60 + i * 0.30
            timber(part, V3(u, g - 0.02, -1.75 + rnd.uniform(-0.12, 0.12)), V3(u, top - 0.03, 0.10), 0.285, 0.05, UP, 0.0)
        solid((w, 0.12, math.hypot(1.9, top - g) + 0.3), V3(0, (top + g) / 2 - 0.075, -0.85), -math.atan2(top - g, 1.75), 0.0)
    level()


def lamp_post(part, p, yaw, h=2.3):
    """The paper lantern that hangs from a bent post on the jetty."""
    c, s = math.cos(yaw), math.sin(yaw)
    d = V3(s, 0, c)
    timber(part, p, p + UP * h, 0.10, 0.10, d, 0.0, k=0.9)
    timber(part, p + UP * (h - 0.16) - d * 0.12, p + UP * (h - 0.16) + d * 0.62, 0.07, 0.07, UP, 0.0, k=0.9, snow=0.03)
    timber(part, p + UP * (h - 0.55), p + UP * (h - 0.18) + d * 0.34, 0.05, 0.05, d, 0.0, k=0.9)
    cap(part, p + UP * h, 0.09)
    paper_lantern(part, p + UP * (h - 0.62) + d * 0.52)


def paper_lantern(part, c, r=0.17, h=0.42):
    prof = [(0.0, 0.42), (0.10, 0.80), (0.30, 1.0), (0.70, 1.0), (0.90, 0.80), (1.0, 0.42)]
    n = 12
    P, N, C = [], [], []
    for t, k in prof:
        for i in range(n + 1):
            a = math.tau * i / n
            d = V3(math.cos(a), 0, math.sin(a))
            P.append(c + UP * h * (t - 0.5) + d * r * k)
            N.append(unit(d + UP * (t - 0.5) * 1.2))
            C.append((0.93, 0.86, 0.70))
    w = n + 1
    emit(part, "lantern", P, N, C, [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(len(prof) - 1) for i in range(n)])
    for y in (-0.5, 0.5):
        turned_ring(part, "metal", [(0.001, y * h - 0.02), (r * 0.46, y * h - 0.02), (r * 0.46, y * h + 0.02), (0.001, y * h + 0.02)], 10, (0.05, 0.04, 0.035), "y", 0, 0, c)
    LIGHTS.append([round(float(v), 3) for v in here(c)] + [9.0])


# ---------- The houses ----------

HOUSES = {}


def house(name):
    def put(f):
        HOUSES[name] = f
        return f
    return put


def even(q):
    return lambda x, z: q


def along(q0, q1, W):
    """Burnt from the left end to the right."""
    return lambda x, z: q0 + (q1 - q0) * min(1.0, max(0.0, x / W + 0.5))


def base(part, W, D, burn, planks=True, y=BASE):
    footing((part, "near"), [(-W / 2, D / 2), (W / 2, D / 2), (W / 2, -D / 2), (-W / 2, -D / 2)][::-1])
    if planks:
        deck((part, "near"), W, D, y, burn)
    solid((W, 1.2, D), V3(0, y - 0.6, 0))
    floor(W, D, 0.0, 0.0, y)


@house("Gate")
def two_storeys_left(P):
    """The first house of the street, burnt out to the posts: nothing over its upper floor but charred beams (picture 2, left)."""
    W, D = 7.28, 5.46
    burn = even(1.0)
    p = (P, "near")
    base(P, W, D, burn)
    plan = {"front": "ldob", "right": "bob", "back": "bbwo", "left": "wbb", "fallen": 0.2}
    storey(p, W, D, BASE, 2.55, plan, burn, snow=0.05)
    way_in(p, W, D, plan)
    y = BASE + 2.55
    lean_to(p, V3(-W / 2, 0, D / 2), V3(W / 2, 0, D / 2), V3(0, 0, 1), y - 0.02, 1.55, 0.52, burn, posts=1, snow=0.20, ice=16)
    storey(p, W, D, y + 0.10, 2.05, {"front": "oobo", "right": "obo", "back": "bobo", "left": "bob", "fallen": 0.35}, burn, snow=0.06, low=0.6)
    bones(p, W, D, y + 2.15, 1.75, burn, 0.42, 0.045)
    fallen(p, W, D, BASE, 9)
    snow_floor(p, W, D, BASE, 0.20, 2.0)
    for x in np.linspace(-W / 2 + 0.9, W / 2 - 0.9, 4):
        timber(p, V3(x, y + 0.06, -D / 2), V3(x, y + 0.06, D / 2), 0.13, 0.17, UP, 1.0, snow=0.05)
    f = (P, "far")
    far_walls(f, W, D, 0.0, y - 0.6, burn)
    far_beams(f, W, D, y - 0.6, y + 2.15, 1.75)
    far_lean(f, W, D, y, 1.55, 0.52)
    rope(p, V3(-W / 2 + 1.0, 1.75, D / 2 + 1.42))
    split_wood(p, W / 2 - 1.2, D / 2 + 0.75, 1.7, 0.75, 0.75)


def far_lean(part, W, D, y, deep, fall, ext=0.3):
    a, b = V3(-W / 2 - ext, y + 0.16, D / 2), V3(W / 2 + ext, y + 0.16, D / 2)
    n = unit(V3(0, deep, fall))
    o = V3(0, -fall, deep)
    emit(part, "snow", [a + o, b + o, b, a], [n] * 4, [mul(WHITE, 0.95)] * 4, [(0, 1, 2, 3)])
    skin(part, [a + o - UP * 0.2, b + o - UP * 0.2, b + o, a + o], (745, 472, 1300, 500), V3(0, 0, 1), 0.8)
    emit(part, "thatch", [a + o - UP * 0.2, b + o - UP * 0.2, b - UP * 0.2, a - UP * 0.2], [-n] * 4, [(0.10, 0.085, 0.07)] * 4, [(0, 1, 2, 3)], [(0, 0), (1, 0), (1, 1), (0, 1)])


def rope(part, c):
    """A hank of straw rope hung on a peg: long loops, wound round under the top."""
    for i in range(6):
        w, l = rnd.uniform(0.075, 0.125), rnd.uniform(0.66, 0.80)
        pts = []
        for j in range(15):
            a = math.tau * j / 14
            y = -l * (0.5 - 0.5 * math.cos(a))
            pts.append(c + V3((i - 2.5) * 0.012 + math.sin(a) * w * (0.35 + 0.65 * min(1.0, -y / (l * 0.7))), y, 0.012 + 0.016 * (i % 3)))
        rod(part, "hay", pts, 0.013, mul((0.60, 0.50, 0.33), rnd.uniform(0.85, 1.12)), 5)
    for y in (-0.15, -0.178, -0.206):
        rod(part, "hay", [c + V3(math.cos(math.tau * j / 8) * 0.062, y, 0.03 + math.sin(math.tau * j / 8) * 0.045) for j in range(9)], 0.014, (0.55, 0.45, 0.29), 5)
    pole(part, c + V3(0, -0.005, -0.12), c + V3(0, 0.015, 0.08), 0.016, 0.0, 5, 0.7)


@house("Rail")
def two_storeys_right(P):
    """Across the street: its right half still has a roof, and the railing of the upper floor hangs on (picture 2, right)."""
    W, D = 7.28, 5.46
    burn = along(1.0, 0.25, W)
    p = (P, "near")
    base(P, W, D, burn)
    plan = {"front": "nodn", "right": "wnw", "back": "wwbb", "left": "bob", "fallen": 0.1}
    storey(p, W, D, BASE, 2.55, plan, burn, snow=0.02)
    way_in(p, W, D, plan)
    y = BASE + 2.55
    lean_to(p, V3(-W / 2, 0, D / 2), V3(W / 2, 0, D / 2), V3(0, 0, 1), y - 0.02, 1.45, 0.48, burn, posts=1, snow=0.19, ice=16)
    h = 2.1
    storey(p, W, D, y + 0.12, h, {"front": "oopp", "right": "ppp", "back": "ppbo", "left": "obo", "fallen": 0.2}, burn, snow=0.03, low=0.5)
    for i in range(9):          # upstairs floor
        x = -W / 2 + 0.4 + i * (W - 0.8) / 8
        timber(p, V3(x, y + 0.07, -D / 2), V3(x, y + 0.07, D / 2), 0.12, 0.15, UP, burn(x, 0), k=0.85)
    x = 0.0
    while x < W / 2 - 0.1:
        timber(p, V3(x + 0.13, y + 0.16, -D / 2 + 0.1), V3(x + 0.13, y + 0.16, D / 2 - 0.1), 0.24, 0.03, UP, 0.35, k=0.9, caps=False)
        x += 0.25
    rail = D / 2 + 0.30
    for yy, w in ((0.34, 0.05), (0.62, 0.05), (0.90, 0.075)):
        timber(p, V3(-W / 2 + 0.2, y + 0.1 + yy, rail), V3(W / 2, y + 0.1 + yy - 0.03, rail), w, 0.05, V3(0, 0, 1), 0.95, 0.3, snow=0.03 if yy > 0.8 else 0.0)
    for x in np.linspace(-W / 2 + 0.2, W / 2, 9):
        timber(p, V3(x, y + 0.12, rail), V3(x, y + 1.0, rail), 0.055, 0.055, V3(0, 0, 1), burn(x, 0))
    ry = y + 0.12 + h
    # The half that still has its roof, and the half that is rafters.
    set_half(p, W, D, ry, 1.7, burn)
    fallen(p, W * 0.5, D, BASE, 4)
    f = (P, "far")
    far_walls(f, W, D, 0.0, ry, burn)
    far_roof(f, W, D, ry, 1.7, 0.55, 0.45, 0.14, True, 0.4)
    far_lean(f, W, D, y, 1.45, 0.48)
    rope(p, V3(W / 2 - 0.05, 1.8, D / 2 + 1.30))
    pail(p, V3(W / 2 - 0.9, 0.0, D / 2 + 1.0), 0.2, 0.36)
    pail(p, V3(W / 2 - 0.35, 0.0, D / 2 + 1.55), 0.16, 0.28)


def set_half(p, W, D, y, rise, burn):
    M, o = XF[0].copy(), XF[1].copy()
    XF[1] = M @ V3(W / 4, 0, 0) + o
    board_roof(p, W / 2, D, y, rise, lambda x, z: burn(x + W / 4, z), 0.55, 0.18, 0.12, 9, 0.35)
    XF[1] = M @ V3(-W / 4, 0, 0) + o
    bones(p, W / 2, D, y, rise, lambda x, z: 1.0, 0.35, 0.04)
    XF[0][:], XF[1] = M, o


@house("New")
def new_house(P):
    """The one that is being built: pale boards that still smell of the plane, new straw, a vent on its ridge (picture 2)."""
    W, D = 7.28, 5.46
    burn = even(0.0)
    p = (P, "near")
    footing(p, [(-W / 2, D / 2), (W / 2, D / 2), (W / 2, -D / 2), (-W / 2, -D / 2)][::-1])
    x = -W / 2 + 0.06
    while x < W / 2 - 0.08:
        w = min(0.24, W / 2 - 0.06 - x)
        plank(p, "fresh", V3(x + w / 2, BASE - 0.02, -D / 2 + 0.05), V3(x + w / 2, BASE - 0.02, D / 2 - 0.05), w - 0.006, 0.03, UP, mul((0.95, 0.93, 0.9), rnd.uniform(0.9, 1.05)), caps=False)
        x += w
    solid((W, 1.2, D), V3(0, BASE - 0.6, 0))
    floor(W, D, 0.0, 0.0, BASE)
    h = 2.75
    plan = {"front": "vdvv", "right": "vvo", "back": "vvvv", "left": "vvv"}
    storey(p, W, D, BASE, h, plan, burn, True)
    way_in(p, W, D, plan)
    y = BASE + h
    for yy in (1.0, 1.95):          # rails along the front and the gable
        plank(p, "fresh", V3(-W / 2 - 0.05, BASE + yy, D / 2 + 0.05), V3(-W / 2 + W / 4, BASE + yy, D / 2 + 0.05), 0.09, 0.05, V3(0, 0, 1), (1.05, 1.05, 1.05))
        plank(p, "fresh", V3(0, BASE + yy, D / 2 + 0.05), V3(W / 2 + 0.05, BASE + yy, D / 2 + 0.05), 0.09, 0.05, V3(0, 0, 1), (1.05, 1.05, 1.05))
        plank(p, "fresh", V3(-W / 2 - 0.05, BASE + yy, D / 2), V3(-W / 2 - 0.05, BASE + yy, -D / 2), 0.09, 0.05, V3(-1, 0, 0), (1.05, 1.05, 1.05))
    straw_roof(p, W, D, y, 2.75, burn, 0.62, 0.34, 0.0, 0.0, False, True, 0)
    vent(p, y + 2.75 + 0.34)
    # A porch roof in the same new straw, and what is lying about: planks, a trestle, shavings, a ladder.
    n = 3
    for i in range(n + 1):
        x = -W / 2 + W * i / n
        plank(p, "fresh", V3(x, 0.0, D / 2 + 1.25), V3(x, 2.28, D / 2 + 1.25), 0.13, 0.13, V3(0, 0, 1), (1, 1, 1))
        plank(p, "fresh", V3(x, y - 0.35, D / 2), V3(x, 2.25, D / 2 + 1.45), 0.09, 0.09, V3(1, 0, 0), (1, 1, 1))
        solid((0.15, 2.28, 0.15), V3(x, 1.14, D / 2 + 1.25))
    plank(p, "fresh", V3(-W / 2 - 0.2, 2.30, D / 2 + 1.25), V3(W / 2 + 0.2, 2.30, D / 2 + 1.25), 0.12, 0.1, V3(0, 0, 1), (1, 1, 1))
    for i in range(round((W + 0.6) / 0.3)):
        x = -W / 2 - 0.3 + 0.15 + i * 0.3
        plank(p, "fresh", V3(x, y - 0.26, D / 2 - 0.02), V3(x, 2.33, D / 2 + 1.52), 0.31, 0.03, V3(0, 0.95, 0.3), mul((0.98, 0.96, 0.93), rnd.uniform(0.9, 1.05)))
    drift(p, lambda u, v: (V3(u, y - 0.235 - (y - 2.59) * (1.52 - v) / 1.54, D / 2 + 1.52 - v), unit(V3(0, 0.95, 0.38))), (-W / 2 - 0.3, W / 2 + 0.3), (0.0, 1.45), 0.10, 14, 4, 5.0, 0.25, 0.03, 0.3, edges=(1, 1, 1, 0))
    for i in range(9):
        plank(p, "fresh", V3(W / 2 + 0.7 + rnd.uniform(-0.05, 0.05) + (i % 3) * 0.27, 0.08 + 0.055 * (i // 3), -1.9), V3(W / 2 + 0.7 + (i % 3) * 0.27, 0.08 + 0.055 * (i // 3), 1.7 + rnd.uniform(-0.2, 0.2)), 0.24, 0.045, UP, mul((1, 1, 1), rnd.uniform(0.9, 1.08)))
    solid((0.85, 0.3, 3.7), V3(W / 2 + 0.97, 0.1, -0.1))
    for s in (-1, 1):
        plank(p, "fresh", V3(W / 2 + 0.05 + s * 0.22, 0.0, D / 2 + 0.9), V3(W / 2 - 0.35 + s * 0.22, 3.3, D / 2 + 0.15), 0.07, 0.05, V3(0, 0, 1), (0.95, 0.95, 0.95))
    for i in range(9):
        q = V3(W / 2 + 0.05, 0.0, D / 2 + 0.9) + (V3(-0.40, 3.3, -0.75)) * (0.08 + i * 0.1)
        rod(p, "fresh", [q + V3(-0.22, 0, 0), q + V3(0.22, 0, 0)], 0.018, (0.9, 0.85, 0.75), 5)
    f = (P, "far")
    for a, b, N in sides_of(W, D).values():
        L = float(np.linalg.norm(b - a))
        emit(f, "fresh", [a + UP * -0.1, b + UP * -0.1, b + UP * y, a + UP * y], [N] * 4, [(1, 1, 1)] * 4, [(0, 1, 2, 3)], [(0, 0), (L / 1.05, 0), (L / 1.05, y / 1.9), (0, y / 1.9)])
    far_roof(f, W, D, y, 2.75, 0.62, 0.55, 0.36, False, 0.0, True)
    SPOTS["new_house"] = [round(float(v), 2) for v in here(V3(0.0, 0.0, D / 2 + 2.6))]


def vent(part, y):
    """The little raised roof on the ridge where the smoke goes out."""
    for s in (-1, 1):
        for x in (-0.55, 0.55):
            plank(part, "fresh", V3(x, y - 0.35, s * 0.30), V3(x, y + 0.42, s * 0.30), 0.07, 0.07, V3(1, 0, 0), (0.95, 0.95, 0.95))
        for i in range(5):
            plank(part, "fresh", V3(-0.55, y - 0.12 + i * 0.12, s * 0.30), V3(0.55, y - 0.12 + i * 0.12, s * 0.30), 0.05, 0.02, V3(0, 0, s), (0.9, 0.9, 0.9), caps=False)
        P = [V3(-0.85, y + 0.32, s * 0.62), V3(0.85, y + 0.32, s * 0.62), V3(0.85, y + 0.74, 0), V3(-0.85, y + 0.74, 0)]
        n = unit(V3(0, 0.62, s * 0.42))
        emit(part, "thatch", [q + n * 0.10 for q in P], [n] * 4, [(0.60, 0.485, 0.30)] * 4, [(0, 1, 2, 3)], [(0, 0), (1.1, 0), (1.1, 0.5), (0, 0.5)])
        emit(part, "thatch", P, [-n] * 4, [(0.3, 0.24, 0.15)] * 4, [(0, 1, 2, 3)], [(0, 0), (1.1, 0), (1.1, 0.5), (0, 0.5)])
        for i, j, nn in ((0, 1, V3(0, -0.3, s)), (1, 2, V3(1, 0, 0)), (3, 0, V3(-1, 0, 0))):
            emit(part, "thatch", [P[i], P[j], P[j] + n * 0.10, P[i] + n * 0.10], [nn] * 4, [(0.5, 0.4, 0.25)] * 4, [(0, 1, 2, 3)], [(0, 0), (1.0, 0), (1.0, 0.08), (0, 0.08)])


def home(P, W, D, bays, burn, chimney=True, bare=0.0):
    """A thatched farmhouse with a deck along its front under a roof of its own (picture 1)."""
    p = (P, "near")
    base(P, W, D, burn)
    h = 2.75
    storey(p, W, D, BASE, h, bays, burn)
    y = BASE + h
    straw_roof(p, W, D, y, D / 2 * 1.02, burn, 0.55, 0.32, 0.17, bare, True, False, 16)
    deep = 1.75
    lean_to(p, V3(-W / 2, 0, D / 2), V3(W / 2, 0, D / 2), V3(0, 0, 1), y - 0.30, deep, 0.42, burn, posts=1, snow=0.17, ice=14)
    z0 = D / 2 + 0.02
    n = round((deep - 0.35) / 0.2)
    for i in range(n):
        z = z0 + 0.1 + i * 0.2
        timber(p, V3(-W / 2, BASE - 0.03, z), V3(W / 2, BASE - 0.03, z), 0.192, 0.035, UP, burn(-W / 2, 0), burn(W / 2, 0), k=0.95)
    for x in np.linspace(-W / 2 + 0.2, W / 2 - 0.2, 5):
        timber(p, V3(x, -0.4, z0 + n * 0.2 - 0.12), V3(x, BASE - 0.05, z0 + n * 0.2 - 0.12), 0.12, 0.12, V3(0, 0, 1), burn(x, 0))
    solid((W, 0.3, n * 0.2), V3(0, BASE - 0.15, z0 + n * 0.1))
    floor(W, n * 0.2, 0.0, z0 + n * 0.1, BASE)
    way_in(p, W, D, bays, 0.02 + n * 0.2)
    f = (P, "far")
    far_walls(f, W, D, 0.0, y, burn)
    far_roof(f, W, D, y, D / 2 * 1.02, 0.55, 0.55, 0.42, True, burn(0, 0))
    far_lean(f, W, D, y - 0.30, deep, 0.42)
    return y


@house("Hearth")
def hearth(P):
    """The house where they all eat: it hardly burnt. A fire in the floor, smoke through the straw."""
    W, D = 9.1, 6.0
    burn = along(0.32, 0.0, W)
    y = home(P, W, D, {"front": "wndnw", "right": "wnw", "back": "wwnww", "left": "bww"}, burn)
    p = (P, "near")
    # The fire pit in the floor, a kettle over it on its hook, mats round it.
    for a, b in ((V3(-0.62, 0, -0.62), V3(0.62, 0, -0.62)), (V3(0.62, 0, -0.62), V3(0.62, 0, 0.62)), (V3(0.62, 0, 0.62), V3(-0.62, 0, 0.62)), (V3(-0.62, 0, 0.62), V3(-0.62, 0, -0.62))):
        timber(p, a + UP * (BASE + 0.03), b + UP * (BASE + 0.03), 0.13, 0.09, UP, 0.0, k=0.8)
    emit(p, "paint", [V3(-0.56, BASE + 0.015, 0.56), V3(0.56, BASE + 0.015, 0.56), V3(0.56, BASE + 0.015, -0.56), V3(-0.56, BASE + 0.015, -0.56)], [UP] * 4, [(0.30, 0.29, 0.28)] * 4, [(0, 1, 2, 3)])
    for i in range(5):
        a = i * 1.26
        pole(p, V3(math.cos(a) * 0.42, BASE + 0.05, math.sin(a) * 0.42), V3(math.cos(a) * 0.06, BASE + 0.14, math.sin(a) * 0.06), 0.035, 1.0, 5)
    rod(p, "metal", [V3(0, y + 1.6, 0), V3(0, BASE + 0.98, 0)], 0.012, (0.05, 0.045, 0.04), 5)
    turned_ring(p, "metal", [(0.001, 0.0), (0.13, 0.02), (0.19, 0.10), (0.18, 0.20), (0.11, 0.26), (0.05, 0.28), (0.001, 0.30)], 12, (0.045, 0.042, 0.04), "y", 0, 0, V3(0, BASE + 0.62, 0))
    for s, zz in ((-1, 0.0), (1, 0.0), (0, -1.0)):
        c = V3(s * 1.45, BASE + 0.02, zz * 1.4)
        w = (0.42, 0.85) if s else (0.85, 0.42)
        emit(p, "thatch", [c + V3(-w[0], 0, w[1]), c + V3(w[0], 0, w[1]), c + V3(w[0], 0, -w[1]), c + V3(-w[0], 0, -w[1])], [UP] * 4, [(0.62, 0.54, 0.36)] * 4, [(0, 1, 2, 3)], [(0, 0), (w[0] * 1.6, 0), (w[0] * 1.6, w[1] * 1.6), (0, w[1] * 1.6)])
    for x in (-3.6, -2.7, 3.2):
        pail(p, V3(x, BASE, -D / 2 + 0.55), rnd.uniform(0.17, 0.24), rnd.uniform(0.3, 0.45), False)
    for yy in (0.9, 1.35):
        timber(p, V3(1.6, BASE + yy, -D / 2 + 0.25), V3(4.2, BASE + yy, -D / 2 + 0.25), 0.34, 0.035, UP, 0.0)
        for i in range(6):
            bowl(p, V3(1.85 + i * 0.4 + rnd.uniform(-0.05, 0.05), BASE + yy + 0.02, -D / 2 + 0.25), rnd.uniform(0.07, 0.11))
    split_wood(p, -W / 2 + 1.1, D / 2 + 2.05, 1.9, 0.7, 0.85)
    split_wood(p, W / 2 + 0.55, -0.6, 0.8, 2.4, 1.1)
    SPOTS["hearth"] = [round(float(v), 2) for v in here(V3(0, BASE, 0))]
    SPOTS["hearth_door"] = [round(float(v), 2) for v in here(V3(0, BASE, D / 2 + 2.6))]
    SPOTS["hearth_smoke"] = [round(float(v), 2) for v in here(V3(0, y + D / 2 * 1.02 + 0.6, 0))]


def bowl(part, c, r):
    col = rnd.choice(((0.24, 0.05, 0.03), (0.10, 0.09, 0.08), (0.42, 0.40, 0.36), (0.20, 0.13, 0.08)))
    turned_ring(part, "paint", [(r * 0.45, 0.0), (r * 0.8, r * 0.3), (r, r * 0.75), (r * 0.94, r * 0.75), (r * 0.6, r * 0.2), (0.001, r * 0.14)], 10, col, "y", 0, 0, c)


@house("Porch")
def porch(P):
    """The house by itself at the water on the right (picture 1)."""
    W, D = 7.28, 5.46
    burn = even(0.06)
    y = home(P, W, D, {"front": "wdnw", "right": "nw w".replace(" ", ""), "back": "wwww", "left": "wnw"}, burn)
    p = (P, "near")
    for i in range(4):
        timber(p, V3(W / 2 - 0.9 + i * 0.27, 0.0, D / 2 + 1.95), V3(W / 2 - 0.85 + i * 0.27, 1.9 + rnd.uniform(-0.2, 0.2), D / 2 + 1.72), 0.24, 0.03, V3(0, 0.1, 1), 0.0)
    pail(p, V3(0.3, 0.0, D / 2 + 2.0), 0.26, 0.42, False)
    split_wood(p, -W / 2 - 0.6, 0.0, 0.8, 2.2, 0.95)
    SPOTS["porch_door"] = [round(float(v), 2) for v in here(V3(-0.9, BASE, D / 2 + 2.6))]


@house("Halfburnt")
def halfburnt(P):
    """The wall of picture 3: black at one end, grey at the other. Behind it the house is open to the weather."""
    W, D = 9.1, 5.46
    burn = along(1.0, 0.0, W)
    p = (P, "near")
    base(P, W, D, burn)
    h = 2.5
    plan = {"front": "wwnww", "right": "wdw", "back": "wwobb", "left": "boo", "fallen": 0.1}
    storey(p, W, D, BASE, h, plan, burn, snow=0.0)
    way_in(p, W, D, plan)
    y = BASE + h
    straw_roof(p, W, D, y, D / 2 * 1.0, burn, 0.62, 0.32, 0.18, 0.10, True, False, 26)
    fallen(p, W * 0.4, D, BASE, 5)
    f = (P, "far")
    far_walls(f, W, D, 0.0, y, burn)
    far_roof(f, W, D, y, D / 2, 0.62, 0.55, 0.42, True, 0.4)
    SPOTS["burnt_wall"] = [round(float(v), 2) for v in here(V3(-1.0, 0.0, D / 2 + 2.4))]


def shed(P, W, D, plan, burn, wood=True):
    p = (P, "near")
    base(P, W, D, burn)
    h = 2.1
    storey(p, W, D, BASE, h, plan, burn, low=0.86)
    way_in(p, W, D, plan)
    y = BASE + h
    board_roof(p, W, D, y, D / 2 * 0.52, burn, 0.5, 0.17, 0.22, 10)
    f = (P, "far")
    far_walls(f, W, D, 0.0, y, burn)
    far_roof(f, W, D, y, D / 2 * 0.52, 0.5, 0.45, 0.16, True, burn(0, 0))
    if wood:
        split_wood(p, W / 2 + 0.55, 0.0, 0.8, D * 0.62, 1.0)


@house("ShedLeft")
def shed_left(P):
    shed(P, 4.6, 3.7, {"front": "vdn", "right": "vv", "back": "vvv", "left": "wv"}, even(0.05))


@house("ShedMid")
def shed_mid(P):
    shed(P, 5.0, 3.7, {"front": "ndv", "right": "vn", "back": "vvv", "left": "vv"}, even(0.08))


@house("Boats")
def boats(P):
    shed(P, 4.6, 4.2, {"front": "vov", "right": "vv", "back": "vvv", "left": "vv"}, even(0.12), False)


@house("Store")
def store_house(P):
    """The storehouse: thick white walls that stood the fire, and no roof."""
    W, D = 5.46, 4.55
    burn = along(0.95, 0.35, W)
    p = (P, "near")
    base(P, W, D, burn)
    h = 3.3
    for name, (a, b, N) in sides_of(W, D).items():
        L = float(np.linalg.norm(b - a))
        U = (b - a) / L
        n = 3
        for i in range(n):
            if name == "front" and i == 1:
                solid((L / n, h - 2.1, 0.3), a + U * L * (i + 0.5) / n + UP * (BASE + 2.1 + (h - 2.1) / 2), 0.0, math.atan2(-U[2], U[0]))
                plaster(p, a + U * L * i / n + UP * (BASE + 2.1) + N * 0.10, U, N, L / n, h - 2.1, burn(a[0], a[2]), False)
                continue
            q = burn(*(a + U * L * (i + 0.5) / n)[[0, 2]])
            for j, (y0, y1) in enumerate(((0.0, 1.7), (1.7, h))):
                broken = j == 1 and q > 0.6 and rnd.random() < 0.5
                plaster(p, a + U * L * i / n + UP * (BASE + y0) + N * 0.10, U, N, L / n, y1 - y0, q, not broken)
                plaster(p, a + U * L * i / n + UP * (BASE + y0) - N * 0.10, U, N, L / n, y1 - y0, q, not broken)
            solid((L / n, h, 0.3), a + U * L * (i + 0.5) / n + UP * (BASE + h / 2), 0.0, math.atan2(-U[2], U[0]))
        for i in range(n + 1):
            c = a + U * L * i / n
            timber(p, c + UP * BASE, c + UP * (BASE + h + 0.05), 0.20, 0.24, N, burn(c[0], c[2]))
        timber(p, a + UP * (BASE + h), b + UP * (BASE + h), 0.18, 0.30, N, burn(a[0], a[2]), burn(b[0], b[2]), snow=0.09)
    for s in (-1, 1):
        timber(p, V3(s * 0.95, BASE, D / 2 + 0.06), V3(s * 0.95, BASE + 2.15, D / 2 + 0.06), 0.16, 0.2, V3(0, 0, 1), 0.5)
    timber(p, V3(-1.1, BASE + 2.15, D / 2 + 0.06), V3(1.1, BASE + 2.15, D / 2 + 0.06), 0.2, 0.22, V3(0, 0, 1), 0.5, snow=0.05)
    bones(p, W, D, BASE + h + 0.1, 1.5, even(1.0), 0.62, 0.05)
    snow_floor(p, W, D, BASE, 0.25, 4.0)
    fallen(p, W, D, BASE, 6)
    way_in(p, W, D, {"front": "wdw"})
    f = (P, "far")
    far_walls(f, W, D, 0.0, BASE + h, burn)
    far_beams(f, W, D, BASE + h - 0.4, BASE + h, 1.5)
    SPOTS["store"] = [round(float(v), 2) for v in here(V3(0, BASE, 0))]


def ruin(P, W, D, left):
    """Only the stones it stood on, a few posts, and the snow."""
    p = (P, "near")
    burn = even(1.0)
    base(P, W, D, burn, True)
    kinds = {"front": "bobo"[:left], "right": "obo", "back": "boob"[:left], "left": "bob"}
    kinds = {k: v.replace("b", rnd.choice("bo")) for k, v in kinds.items()}
    storey(p, W, D, BASE, 2.3, {**kinds, "fallen": 0.85}, burn, snow=0.05, low=0.8)
    way_in(p, W, D, kinds)
    fallen(p, W, D, BASE, 11)
    snow_floor(p, W, D, BASE, 0.32, W)
    f = (P, "far")
    far_walls(f, W, D, 0.0, 0.9, burn)
    far_beams(f, W, D, 0.4, 2.0, 0.0)


@house("RuinWest")
def ruin_west(P):
    ruin(P, 6.4, 5.0, 3)


@house("RuinEast")
def ruin_east(P):
    ruin(P, 6.0, 4.6, 3)


# ---------- The temple ----------

def tiles_(part, a, b, c, d, n, courses, tone_=(0.20, 0.215, 0.235)):
    """Rows of dark tiles over a four-cornered slope: a, b along the eave (left to right), c, d along the ridge above b, a."""
    a, b, c, d = (np.asarray(q, float) for q in (a, b, c, d))
    L = max(float(np.linalg.norm(b - a)), float(np.linalg.norm(c - d)))
    m = max(2, round(L / 0.30))
    P, N, C, U = [], [], [], []
    for j in range(courses + 1):
        f = j / courses
        for side in (0, 1):
            if (j == 0 and side == 0) or (j == courses and side == 1):
                continue
            lift = 0.045 if side == 0 else 0.0
            for i in range(m * 2 + 1):
                g = i / (m * 2)
                e = a + (b - a) * g
                r = d + (c - d) * g
                q = e + (r - e) * f + n * (lift + (0.055 if i % 2 else 0.0))
                P.append(q)
                N.append(unit(n + unit(b - a) * (0.0 if i % 2 else 0.35 * (1 if (i // 2) % 2 else -1)) + unit(e - r) * (0.5 if side == 0 else 0.0)))
                C.append(mul(tone_, (0.62 if i % 2 == 0 else 1.05) * (0.75 if side == 1 else 1.0) * rnd.uniform(0.9, 1.1)))
    w = m * 2 + 1
    rows = len(P) // w
    emit(part, "tile", P, N, C, [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(rows - 1) for i in range(w - 1)])


def hall_roof(part, W, D, y, rise, out, white, far=False):
    """A temple's roof: hipped below, gabled above, its corners lifted."""
    ex, ez = W / 2 + out, D / 2 + out
    hx, hz = W / 2 - 0.55, D * 0.27
    y1 = y + rise * 0.50
    top = y + rise
    lift = 0.42
    def corner(sx, sz):
        return V3(sx * ex, y + lift, sz * ez)
    seg = 4 if far else 9
    for sx, sz, long in ((0, 1, True), (0, -1, True), (1, 0, False), (-1, 0, False)):
        if long:
            e0, e1 = corner(-sz, sz), corner(sz, sz)
            r0, r1 = V3(-sz * hx, y1, sz * hz), V3(sz * hx, y1, sz * hz)
        else:
            e0, e1 = corner(sx, sx), corner(sx, -sx)
            r0, r1 = V3(sx * hx, y1, sx * hz), V3(sx * hx, y1, -sx * hz)
        n = unit(np.cross(e1 - e0, r0 - e0))
        n = n if n[1] > 0 else -n
        def on(u, v, e0=e0, e1=e1, r0=r0, r1=r1):
            """Along the eave 0..1 and up 0..1: hollow, and rising to the corners."""
            q = (e0 + (e1 - e0) * u) * (1 - v) + (r0 + (r1 - r0) * u) * v
            sag = (1 - abs(2 * u - 1) ** 2.2) * lift * (1 - v)
            return q - UP * sag - UP * 0.16 * math.sin(math.pi * v)
        P, N, C = [], [], []
        rows = 3 if far else 8
        for j in range(rows + 1):
            for i in range(seg * 4 + 1):
                u, v = i / (seg * 4), j / rows
                P.append(on(u, v) + n * (0.05 if (i % 2 and not far) else 0.0))
                N.append(n)
                C.append(mul((0.17, 0.185, 0.205), 1.0 if i % 2 else 0.6))
        w = seg * 4 + 1
        emit(part, "tile", P, N, C, [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(rows) for i in range(w - 1)])
        # The eave: a board, its underside, rafter ends.
        E = [on(i / 12, 0.0) for i in range(13)]
        inn = V3(0, 0, -sz) if long else V3(-sx, 0, 0)
        for i in range(12):
            skin(part, [E[i] - UP * 0.16, E[i + 1] - UP * 0.16, E[i + 1] + UP * 0.01, E[i] + UP * 0.01], (760 + i * 40, 480, 800 + i * 40, 500), unit(-inn + UP * 0.1), 0.7)
            skin(part, [E[i] - UP * 0.16, E[i + 1] - UP * 0.16, E[i + 1] + inn * out - UP * (0.02 - lift * 0.0), E[i] + inn * out - UP * 0.02], (760 + i * 40, 430, 800 + i * 40, 464), -UP, 0.42)
        if not far:
            m = round(float(np.linalg.norm(e1 - e0)) / 0.36)
            for i in range(1, m):
                q = on(i / m, 0.0) - UP * 0.20
                timber(part, q + inn * 0.04, q + inn * (out + 0.1) + UP * 0.12, 0.075, 0.09, UP, 0.0, k=0.62, caps=True)
        if white:
            drift(part, lambda u, v, on=on, n=n: (on(u, v) + n * 0.055, n), (0.0, 1.0), (-0.01, 0.94), 0.15, seg * 3, 6, 2.0 * sx + sz, 0.05, 0.05, 0.0, edges=(1, 1, 1, 0))
            if not far:
                icicles(part, E[2] - UP * 0.1, E[10] - UP * 0.1, 8, 0.2)
    # The gable part above.
    for sz in (1, -1):
        e0, e1 = V3(-sz * (hx + 0.28), y1 + 0.02, sz * (hz + 0.10)), V3(sz * (hx + 0.28), y1 + 0.02, sz * (hz + 0.10))
        r0, r1 = V3(-sz * (hx + 0.28), top, 0), V3(sz * (hx + 0.28), top, 0)
        n = unit(np.cross(e1 - e0, r0 - e0))
        n = n if n[1] > 0 else -n
        P, N, C = [], [], []
        rows = 2 if far else 6
        w = seg * 4 + 1
        for j in range(rows + 1):
            for i in range(w):
                u, v = i / (w - 1), j / rows
                P.append((e0 + (e1 - e0) * u) * (1 - v) + (r0 + (r1 - r0) * u) * v - UP * 0.07 * math.sin(math.pi * v) + n * (0.05 if (i % 2 and not far) else 0.0))
                N.append(n)
                C.append(mul((0.17, 0.185, 0.205), 1.0 if i % 2 else 0.6))
        emit(part, "tile", P, N, C, [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(rows) for i in range(w - 1)])
        if white:
            drift(part, lambda u, v, e0=e0, e1=e1, r0=r0, n=n: (e0 + (e1 - e0) * u + (r0 - e0) * v + n * 0.05, n), (0.0, 1.0), (0.0, 0.92), 0.14, seg * 3, 5, 5.0 * sz, 0.05, 0.04, 0.0, edges=(1, 1, 1, 0))
    for sx in (-1, 1):
        P = [V3(sx * (hx + 0.02), y1, -hz), V3(sx * (hx + 0.02), y1, hz), V3(sx * (hx + 0.02), top - 0.02, 0)]
        emit(part, "wall", P, [V3(sx, 0, 0)] * 3, [tone(0.75)] * 3, [(0, 1, 2)], [px(960, 603), px(1300, 603), px(1130, 430)])
        if not far:
            for s in (-1, 1):
                timber(part, V3(sx * (hx + 0.30), y1 - 0.02, s * (hz + 0.16)), V3(sx * (hx + 0.30), top + 0.04, 0), 0.20, 0.06, V3(sx, 0, 0), 0.0, k=0.7, snow=0.05)
    box_beam(part, V3(-hx - 0.34, top + 0.10, 0), V3(hx + 0.34, top + 0.10, 0), 0.30, 0.34, (0.16, 0.175, 0.195))
    if white:
        drift(part, lambda u, v: (V3(u, top + 0.27, v), UP), (-hx - 0.34, hx + 0.34), (-0.16, 0.16), 0.13, 12, 3, 1.0, 0.12, 0.0)
    for sx in (-1, 1):
        box_beam(part, V3(sx * (hx + 0.32), top - 0.05, 0), V3(sx * (hx + 0.44), top + 0.62, 0), 0.34, 0.12, (0.15, 0.165, 0.18))


def box_beam(part, a, b, w, h, col, slot="tile"):
    a, b = np.asarray(a, float), np.asarray(b, float)
    T_ = unit(b - a)
    S = unit(np.cross(T_, UP)) if abs(T_[1]) < 0.9 else V3(0, 0, 1)
    F = np.cross(S, T_)
    for n, s, d, e in ((F, S, h / 2, w / 2), (-F, -S, h / 2, w / 2), (S, -F, w / 2, h / 2), (-S, F, w / 2, h / 2)):
        emit(part, slot, [a + n * d - s * e, b + n * d - s * e, b + n * d + s * e, a + n * d + s * e], [n] * 4, [mul(col, 0.8 if n[1] < 0 else 1.0)] * 4, [(0, 1, 2, 3)])
    for e, n in ((a, -T_), (b, T_)):
        emit(part, slot, [e - S * w / 2 - F * h / 2, e + S * w / 2 - F * h / 2, e + S * w / 2 + F * h / 2, e - S * w / 2 + F * h / 2], [n] * 4, [mul(col, 0.8)] * 4, [(0, 1, 2, 3)])


def temple():
    """The hall over the lake, its stone court, the stair, the gate, the lanterns, and the two stones where First and Last sit."""
    px_, pz, hx, hz, py = T["pads"][0][:5]
    P = "Hall"
    W, D = 9.6, 7.6
    zc = pz - hz + D / 2 + 2.4
    set_down(px_, py, zc, 0.0)
    p = (P, "near")
    f = (P, "far")
    stone_stage(p, W + 2.4, D + 2.4, 0.75)
    stone_stage(f, W + 2.4, D + 2.4, 0.75)
    solid((W + 2.4, 1.4, D + 2.4), V3(0, 0.05, 0))
    floor(W + 2.4, D + 2.4, 0.0, 0.0, 0.75)
    stairs(p, V3(0, 0.75, D / 2 + 1.2), 2.6, 4, 0.75, 0.12, 0.27)
    burn = even(0.0)
    y0 = 0.75
    M, o = XF[0].copy(), XF[1].copy()
    XF[1] = M @ V3(0, y0, 0) + o
    h = 3.2
    storey(p, W, D, 0.12, h, {"front": "nlddln"[:5] if False else "nldln", "right": "wwww", "back": "wwwww", "left": "wwww"}, burn, low=1.3)
    deck(p, W + 1.9, D + 1.9, 0.12, burn, 0.28)
    solid((W + 1.9, 0.2, D + 1.9), V3(0, 0.02, 0))
    floor(W + 1.9, D + 1.9, 0.0, 0.0, 0.12)
    for x in np.linspace(-W / 2 - 0.85, W / 2 + 0.85, 6):
        for z in (-D / 2 - 0.85, D / 2 + 0.85):
            if z > 0 and abs(x) < 1.4:
                continue
            timber(p, V3(x, 0.1, z), V3(x, 0.92, z), 0.10, 0.10, V3(0, 0, 1), 0.0, k=0.85)
            cap(p, V3(x, 0.92, z), 0.08)
    for a, b in ((V3(-W / 2 - 0.85, 0, D / 2 + 0.85), V3(-1.15, 0, D / 2 + 0.85)), (V3(1.15, 0, D / 2 + 0.85), V3(W / 2 + 0.85, 0, D / 2 + 0.85)), (V3(-W / 2 - 0.85, 0, -D / 2 - 0.85), V3(-W / 2 - 0.85, 0, D / 2 + 0.85)), (V3(W / 2 + 0.85, 0, -D / 2 - 0.85), V3(W / 2 + 0.85, 0, D / 2 + 0.85)), (V3(-W / 2 - 0.85, 0, -D / 2 - 0.85), V3(W / 2 + 0.85, 0, -D / 2 - 0.85))):
        for yy, w in ((0.45, 0.06), (0.80, 0.09)):
            timber(p, a + UP * yy, b + UP * yy, w, 0.06, V3(0.3, 0, 1), 0.0, k=0.85, snow=0.03 if yy > 0.6 else 0.0)
        m = (a + b) / 2
        U = b - a
        solid((float(np.linalg.norm(U)), 0.85, 0.1), m + UP * 0.5, 0.0, math.atan2(-U[2], U[0]))
    # Brackets under the eaves.
    for name, (a, b, N) in sides_of(W, D).items():
        for i in range(6):
            q = a + (b - a) * i / 5 + UP * (h + 0.16)
            timber(p, q - unit(b - a) * 0.42, q + unit(b - a) * 0.42, 0.13, 0.15, UP, 0.0, k=0.8)
            timber(p, q + UP * 0.14, q + UP * 0.18 + N * 0.72, 0.12, 0.14, UP, 0.0, k=0.8)
            timber(p, q + UP * 0.28 + N * 0.55 - unit(b - a) * 0.36, q + UP * 0.28 + N * 0.55 + unit(b - a) * 0.36, 0.11, 0.12, UP, 0.0, k=0.8)
    hall_roof(p, W, D, h + 0.30, 3.6, 1.75, True)
    far_walls(f, W, D, 0.0, h + 0.3, burn, False)
    hall_roof(f, W, D, h + 0.30, 3.6, 1.75, True, True)
    for s in (-1, 1):
        solid((W + 3.0, 0.3, 4.6), V3(0, h + 1.35, s * (D / 4 + 0.75)), s * 0.52, 0.0)
    solid((W, 1.2, 1.6), V3(0, h + 2.9, 0))
    XF[0][:], XF[1] = M, o
    SPOTS["hall"] = [round(float(v), 2) for v in here(V3(0, y0 + 0.12, 0))]
    altar(p, V3(0, y0 + 0.12, -D / 2 + 1.1))
    level()

    # The court: worn flags under trodden snow, a low wall at the edge, lanterns, and a little bell roof.
    P = "Court"
    p, f = (P, "near"), (P, "far")
    set_down(px_, py, pz, 0.0)
    for s in (-1, 1):
        lantern_stone(p, V3(s * 3.6, 0, hz - 2.2))
        lantern_stone(p, V3(s * 5.6, 0, -hz + 11.6))
        lantern_stone(f, V3(s * 3.6, 0, hz - 2.2), True)
        # Where First and Last sit: two blocks either side of the head of the stair.
        plinth_stone(p, V3(s * 5.4, 0, hz - 3.4))
        plinth_stone(f, V3(s * 5.4, 0, hz - 3.4), True)
        SPOTS["first" if s < 0 else "last"] = [round(float(v), 2) for v in here(V3(s * 5.4, 1.05, hz - 3.4))]
    for a, b in ((V3(-hx, 0, hz), V3(-3.4, 0, hz)), (V3(3.4, 0, hz), V3(hx, 0, hz)), (V3(hx, 0, hz), V3(hx, 0, -hz)), (V3(-hx, 0, -hz), V3(-hx, 0, hz))):
        court_wall(p, a, b)
        court_wall(f, a, b, True)
    # What slid off the crag lies along its foot.
    far_x = hx + 5.0
    def bank(u, v, seed=0.0):
        top = 2.7 + 0.7 * math.sin(u * 0.31) + 0.45 * math.sin(u * 0.83 + 1.0)
        t = min(1.0, max(0.0, v / 5.2))
        y = top * t * t * (3 - 2 * t)
        s = top * 6 * t * (1 - t) / 5.2
        return V3(u, y - 0.06, -hz + 2.6 - v + 0.5 * math.sin(u * 0.47)), unit(V3(0, 1, s))
    for part, nu, nv in ((p, 44, 8), (f, 12, 3)):
        drift(part, bank, (-far_x, far_x), (0.0, 5.2), 0.10, nu, nv, 2.0, 0.6, 0.0, edges=(0, 0, 1, 0))
    for i in range(6):
        solid((far_x / 3, 0.3, 4.9), V3(-far_x + far_x / 3 * (i + 0.5), 1.05, -hz + 0.1), 0.55, 0.0)
    SPOTS["court"] = [round(float(v), 2) for v in here(V3(0, 0, 3.0))]
    level()

    # The side hall, smaller, to the left (picture 1).
    P = "Side"
    set_down(px_ - hx + 4.6, py, pz - 4.6, math.pi / 2 * 0.0 + 0.35)
    shed(P, 4.6, 3.7, {"front": "ldl", "right": "wv", "back": "vvv", "left": "vw"}, even(0.0), False)
    level()

    # The stair.
    P = "Stair"
    s = T["stair"]
    fx, fz, fy = s["foot"]
    tx, tz, ty = s["top"]
    set_down(fx, fy, fz, math.pi)          # its own z goes up the hill
    run, up = abs(tz - fz), ty - fy
    n = round(up / 0.205)
    half = s["half"]
    p, f = (P, "near"), (P, "far")
    for i in range(n):
        z0, z1 = run * i / n, run * (i + 1) / n
        y1 = up * (i + 1) / n
        k = rnd.uniform(0.9, 1.1)
        g = rnd.uniform(560, 900)
        x0, x1 = -half + rnd.uniform(-0.05, 0.05), half + rnd.uniform(-0.05, 0.05)
        worn = rnd.uniform(-0.012, 0.012)
        cuts = [x0] + sorted(x0 + (x1 - x0) * q for q in ((rnd.uniform(0.25, 0.75),) if rnd.random() < 0.7 else (rnd.uniform(0.2, 0.42), rnd.uniform(0.58, 0.8)))) + [x1]
        for xa, xb in zip(cuts, cuts[1:]):          # two or three slabs to a step, dark below, worn light on top
            kk = k * rnd.uniform(0.88, 1.08)
            xa, xb = xa + 0.006, xb - 0.006
            cut_stone(p, [V3(xb, y1 - up / n - 0.06, z0), V3(xa, y1 - up / n - 0.06, z0), V3(xa, y1 + worn, z0), V3(xb, y1 + worn, z0)], V3(0, 0, -1), 0.80 * kk, 0.35)
            cut_stone(p, [V3(xb, y1 + worn, z0), V3(xa, y1 + worn, z0), V3(xa, y1, z1 + 0.02), V3(xb, y1, z1 + 0.02)], UP, 1.02 * kk)
    # Swept down the middle: the snow lies along both sides, over the steps and the edges between them.
    lie_n = unit(V3(0, run, -up))
    m = n * 2
    for sx in (-1, 1):
        P, N, C = [], [], []
        w = 0.75
        for i in range(m + 1):
            t = i / m
            w = min(1.25, max(0.35, w + rnd.uniform(-0.14, 0.14)))
            o = V3(0, up * t + 0.20, run * t) + (UP * 0.03 if i % 2 else UP * 0.0)
            for q, h in ((0.0, 0.17), (0.45, 0.13), (0.80, 0.05), (1.0, -0.13)):
                P.append(o + V3(sx * (half - w * q), h - 0.05 + rnd.uniform(-0.012, 0.012), 0))
                N.append(unit(lie_n + V3(-sx * 0.8 * q * q, 0, 0)))
                C.append(mul(WHITE, 1.0 - 0.10 * q))
        emit(p, "snow", P, N, C, [(i * 4 + j, i * 4 + j + 1, (i + 1) * 4 + j + 1, (i + 1) * 4 + j) for i in range(m) for j in range(3)])
        emit(f, "snow", [V3(sx * half, 0.33, 0), V3(sx * (half - 0.8), 0.24, 0), V3(sx * (half - 0.8), up + 0.24, run), V3(sx * half, up + 0.33, run)], [lie_n] * 4, [WHITE] * 4, [(0, 1, 2, 3)])
    for sx in (-1, 1):          # kerbs
        m = round(run / 1.4)
        for i in range(m):
            z0, z1 = run * i / m, run * (i + 1) / m
            y0_, y1_ = up * i / m, up * (i + 1) / m
            x0, x1 = sx * half, sx * (half + 0.42)
            t = 0.34
            g = rnd.uniform(100, 1000)
            q = [V3(x0, y0_ + t, z0), V3(x1, y0_ + t, z0), V3(x1, y1_ + t, z1), V3(x0, y1_ + t, z1)]
            for part in (p, f):
                cut_stone(part, q, unit(V3(0, run, -up)), 1.0)
                for x, n_ in ((x0, -sx), (x1, sx)):
                    cut_stone(part, [V3(x, y0_ - 0.8, z0), V3(x, y1_ - 0.8, z1), V3(x, y1_ + t, z1), V3(x, y0_ + t, z0)], V3(n_, 0, 0), 0.85)
            drift(p, lambda u, v, x0=x0, x1=x1, z0=z0, z1=z1, y0_=y0_, y1_=y1_: (V3(x0 + (x1 - x0) * u, y0_ + (y1_ - y0_) * v + t, z0 + (z1 - z0) * v), unit(V3(0, run, -up))), (0.0, 1.0), (0.0, 1.0), 0.09, 3, 3, i * 1.7 + sx, 0.3, 0.0, 0.0, edges=(1, 1, 0, 0))
    q = [V3(half, 0.0, 0), V3(-half, 0.0, 0), V3(-half, up, run), V3(half, up, run)]
    m = 13
    for i in range(m):          # from afar: bands of stone and snow
        a0, a1 = i / m, (i + 1) / m
        r = [q[0] + (q[3] - q[0]) * a0, q[1] + (q[2] - q[1]) * a0, q[1] + (q[2] - q[1]) * a1, q[0] + (q[3] - q[0]) * a1]
        cut_stone(f, [v + UP * 0.16 for v in r], unit(V3(0, run, -up)), 0.62 + 0.10 * (i % 2))
    slope = math.atan2(up, run)
    more = 1.2          # (it goes on down into the ground, so that its lower end is no step)
    solid((half * 2 + 0.9, 0.5, math.hypot(run, up) + 0.3 + more), V3(0, up / 2 - 0.12 - math.sin(slope) * more / 2, run / 2 - 0.10 - math.cos(slope) * more / 2), -slope, 0.0)
    for i in range(12):          # floors, a landing at a time, for whoever asks how high it is there
        floor(half * 2, run / 12, 0.0, run * (i + 0.5) / 12, up * (i + 0.5) / 12 + 0.09)
    level()

    # The stone gate at its foot, with two lanterns before it.
    P = "Gate2"
    gy = land(fx, fz + 4.2)
    set_down(fx, gy, fz + 4.2, 0.0)
    for part, far in ((("Torii", "near"), False), (("Torii", "far"), True)):
        torii(part, far)
    for sx in (-1, 1):
        lantern_stone(("Torii", "near"), V3(sx * 4.3, land(fx + sx * 4.3, fz + 5.6) - gy, 1.4), False, 1.12)
        lantern_stone(("Torii", "far"), V3(sx * 4.3, land(fx + sx * 4.3, fz + 5.6) - gy, 1.4), True, 1.12)
    level()


STONE = (0.40, 0.405, 0.40)


def stone_stage(part, W, D, h):
    a = [V3(-W / 2, 0, D / 2), V3(W / 2, 0, D / 2), V3(W / 2, 0, -D / 2), V3(-W / 2, 0, -D / 2)]
    for i, N in enumerate((V3(0, 0, 1), V3(1, 0, 0), V3(0, 0, -1), V3(-1, 0, 0))):
        if part[1] == "near":
            blocks(part, a[i], a[(i + 1) % 4], -0.35, h, N, 0.36, 1.0)
        else:
            cut_stone(part, [a[i] - UP * 0.4, a[(i + 1) % 4] - UP * 0.4, a[(i + 1) % 4] + UP * h, a[i] + UP * h], N, 0.8, 0.4)
    cut_stone(part, [V3(-W / 2, h, D / 2), V3(W / 2, h, D / 2), V3(W / 2, h, -D / 2), V3(-W / 2, h, -D / 2)], UP, 0.95)
    if part[1] == "near":
        for z0, z1 in ((D / 2 - 1.2, D / 2), (-D / 2, -D / 2 + 1.2)):
            drift(part, lambda u, v: (V3(u, h, v), UP), (-W / 2, W / 2), (z0, z1), 0.10, round(W / 0.6), 3, z0, 0.3, 0.0, 0.25)


def stairs(part, top, w, n, h, over=0.0, back=0.0):
    """over, back: how much higher the floor they lead to is than the top step, and how far behind it it begins."""
    for i in range(n):
        y1 = top[1] - h * i / n
        z0 = top[2] + 0.36 * i
        k = rnd.uniform(0.9, 1.05)
        cut_stone(part, [V3(top[0] - w / 2, y1 - h / n, z0 + 0.36), V3(top[0] + w / 2, y1 - h / n, z0 + 0.36), V3(top[0] + w / 2, y1, z0 + 0.36), V3(top[0] - w / 2, y1, z0 + 0.36)], V3(0, 0, 1), 0.75 * k, 0.4)
        cut_stone(part, [V3(top[0] - w / 2, y1, z0 + 0.36), V3(top[0] + w / 2, y1, z0 + 0.36), V3(top[0] + w / 2, y1, z0), V3(top[0] - w / 2, y1, z0)], UP, k)
        for sx, nn in ((-1, V3(-1, 0, 0)), (1, V3(1, 0, 0))):
            cut_stone(part, [V3(top[0] + sx * w / 2, -0.3, z0), V3(top[0] + sx * w / 2, -0.3, z0 + 0.36), V3(top[0] + sx * w / 2, y1, z0 + 0.36), V3(top[0] + sx * w / 2, y1, z0)], nn, 0.85, 0.4)
    L = 0.36 * n
    hh, LL = h + over, L + back          # (the slope you really walk on, down into the ground at its foot)
    ang, more = math.atan2(hh, LL), 0.5
    solid((w, 0.3, math.hypot(LL, hh) + more), V3(top[0], top[1] + over - hh / 2 - 0.15 / math.cos(ang) + 0.02 - math.sin(ang) * more / 2, top[2] - back + LL / 2 + math.cos(ang) * more / 2), ang, 0.0)


def carved(part, c, prof, n, turn_=0.0, k=1.0, moss=0.0):
    """A stone turned or cut to n sides: prof is [(radius, height)]."""
    lo, hi = min(y for _, y in prof), max(y for _, y in prof)
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        l = max(1e-6, math.hypot(r1 - r0, y1 - y0))
        nr, ny = (y1 - y0) / l, -(r1 - r0) / l
        for i in range(n):
            a0, a1 = turn_ + math.tau * i / n, turn_ + math.tau * (i + 1) / n
            d0, d1 = V3(math.cos(a0), 0, math.sin(a0)), V3(math.cos(a1), 0, math.sin(a1))
            m = unit(d0 + d1)
            q = [c + d0 * r0 + UP * y0, c + d1 * r0 + UP * y0, c + d1 * r1 + UP * y1, c + d0 * r1 + UP * y1]
            N = [unit(m * nr + UP * ny)] * 4 if n < 9 else [unit(d0 * nr + UP * ny), unit(d1 * nr + UP * ny), unit(d1 * nr + UP * ny), unit(d0 * nr + UP * ny)]
            g = k * (0.94 + 0.06 * math.sin(i * 2.3))
            emit(part, "stone", q, N, [mul(mix(GRANITE, MOSS, moss * 0.7 * (1 - (y - lo) / max(1e-6, hi - lo))), g) for y in (y0, y0, y1, y1)], [(0, 1, 2, 3)])


def lantern_stone(part, p, far=False, s=1.0):
    """A stone lantern as high as a man, snow on its hat."""
    n = 6
    k = 1.02
    carved(part, p, [(0.42 * s, -0.4 * s), (0.42 * s, 0.10 * s), (0.30 * s, 0.24 * s)], n, 0, k, 0.9)
    carved(part, p, [(0.15 * s, 0.24 * s), (0.13 * s, 0.62 * s), (0.16 * s, 1.02 * s)], 8 if not far else 5, 0, k)
    carved(part, p, [(0.16 * s, 1.02 * s), (0.33 * s, 1.14 * s), (0.33 * s, 1.22 * s), (0.20 * s, 1.24 * s)], n, 0, k)
    for i in range(6):
        if far:
            break
        a = math.tau * (i + 0.5) / 6
        d = V3(math.cos(a), 0, math.sin(a))
        c = p + d * 0.19 * s
        carved(part, c, [(0.035 * s, 1.22 * s), (0.035 * s, 1.56 * s)], 4, a, k)
    carved(part, p, [(0.12 * s, 1.24 * s), (0.12 * s, 1.55 * s)], 6, 0, 0.35)
    carved(part, p, [(0.24 * s, 1.55 * s), (0.50 * s, 1.60 * s), (0.50 * s, 1.67 * s), (0.17 * s, 1.92 * s), (0.10 * s, 1.95 * s), (0.11 * s, 2.03 * s), (0.02 * s, 2.14 * s)], n, 0, k)
    m = 12
    P, N = [p + UP * 2.02 * s], [UP]
    for r, y in ((0.18, 2.0), (0.40, 1.83), (0.53, 1.70)):
        for i in range(m):
            a = math.tau * i / m
            d = V3(math.cos(a), 0, math.sin(a))
            P.append(p + d * r * s * (1 + 0.05 * math.sin(i * 2.7)) + UP * (y + 0.03 * math.sin(i * 1.9)) * s)
            N.append(unit(d + UP * (1.6 if r < 0.5 else 0.3)))
    F = [(0, 1 + i, 1 + (i + 1) % m) for i in range(m)] + [(1 + j * m + i, 1 + j * m + (i + 1) % m, 1 + (j + 1) * m + (i + 1) % m, 1 + (j + 1) * m + i) for j in range(2) for i in range(m)]
    emit(part, "snow", P, N, [WHITE] * len(P), F)
    if not far:
        solid((0.7 * s, 2.0 * s, 0.7 * s), p + UP * 1.0 * s)
        c = p + UP * 1.40 * s
        emit(part, "lantern", [c + V3(-0.05, -0.10, 0.0), c + V3(0.05, -0.10, 0.0), c + V3(0.0, 0.10, 0.0)], [V3(0, 0, 1)] * 3, [(1.0, 0.62, 0.25)] * 3, [(0, 1, 2)])
        LIGHTS.append([round(float(v), 3) for v in here(c)] + [8.0])


def plinth_stone(part, p, far=False):
    """The block a lion sits on: one and a half metres long, a step and a waist."""
    for (w, d, y0, y1) in ((2.3, 2.9, -0.4, 0.22), (1.95, 2.55, 0.22, 0.86), (2.2, 2.8, 0.86, 1.05)):
        q = [V3(-w / 2, 0, d / 2), V3(w / 2, 0, d / 2), V3(w / 2, 0, -d / 2), V3(-w / 2, 0, -d / 2)]
        for i in range(4):
            a, b = q[i], q[(i + 1) % 4]
            N = [V3(0, 0, 1), V3(1, 0, 0), V3(0, 0, -1), V3(-1, 0, 0)][i]
            cut_stone(part, [p + a + UP * y0, p + b + UP * y0, p + b + UP * y1, p + a + UP * y1], N, 0.95, 0.7 if y0 < 0 else 0.25)
        cut_stone(part, [p + v + UP * y1 for v in q], UP, 1.0)
    if not far:
        solid((2.3, 1.45, 2.9), p + UP * 0.325)


def court_wall(part, a, b, far=False):
    """A knee-high wall of the same stones, snow on it."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = float(np.linalg.norm(b - a))
    U = (b - a) / L
    N = V3(-U[2], 0, U[0])
    h, t = 0.62, 0.30
    n = max(1, round(L / 1.6)) if not far else max(1, round(L / 5.6))
    for i in range(n):
        p, q = a + U * L * i / n, a + U * L * (i + 1) / n
        for s in (-1, 1):
            for y0, y1, w0, w1 in ((-0.6, 0.0, 1.05, 1.0), (0.0, h, 1.0, 0.85)):
                g = rnd.uniform(60, 940) if not far else 0
                skin(part, [p + N * s * t * w0 + UP * y0, q + N * s * t * w0 + UP * y0, q + N * s * t * w1 + UP * y1, p + N * s * t * w1 + UP * y1], (g, 637, g + (380 if not far else 1344), 731), N * s, 1.0)
    if far:
        emit(part, "snow", [a + N * t + UP * h, b + N * t + UP * h, b - N * t + UP * (h + 0.05), a - N * t + UP * (h + 0.05)], [UP] * 4, [WHITE] * 4, [(0, 1, 2, 3)])
    else:
        drift(part, lambda u, v: (a + U * u + N * v + UP * (h - 0.01), UP), (0.0, L), (-t - 0.03, t + 0.03), 0.13, max(4, round(L / 0.5)), 3, L, 0.16, 0.05)
        solid((L, h + 0.7, t * 2), (a + b) / 2 + UP * (h / 2 - 0.3), 0.0, math.atan2(-U[2], U[0]))


def torii(part, far=False):
    """The stone gate at the foot of the stair: two leaning pillars, two lintels, snow along the upper one."""
    h, w = 4.6, 2.55
    for s in (-1, 1):
        a, b = V3(s * (w + 0.12), -0.6, 0), V3(s * (w - 0.12), h - 0.35, 0)
        n = 10 if not far else 6
        for i in range(4):
            c0, c1 = a + (b - a) * i / 4, a + (b - a) * (i + 1) / 4
            r0, r1 = 0.27 - 0.012 * i, 0.27 - 0.012 * (i + 1)
            for k in range(n):
                a0, a1 = math.tau * k / n, math.tau * (k + 1) / n
                d0, d1 = V3(math.cos(a0), 0, math.sin(a0)), V3(math.cos(a1), 0, math.sin(a1))
                C = [mul(mix(GRANITE, MOSS, 0.55 * max(0.0, 1 - j / 1.6)), 0.98) for j in (i, i, i + 1, i + 1)]
                emit(part, "stone", [c0 + d0 * r0, c0 + d1 * r0, c1 + d1 * r1, c1 + d0 * r1], [d0, d1, d1, d0], C, [(0, 1, 2, 3)])
        if not far:
            solid((0.6, h, 0.6), V3(s * w, h / 2 - 0.3, 0))
            carved(part, V3(s * (w + 0.10), 0, 0), [(0.46, -0.5), (0.44, 0.16), (0.30, 0.24)], 8, 0.4, 1.0)
    stone_bar(part, V3(-w - 0.55, h - 1.05, 0), V3(w + 0.55, h - 1.05, 0), 0.34, 0.24, 0.0)
    stone_bar(part, V3(-w - 1.05, h - 0.16, 0), V3(w + 1.05, h - 0.16, 0), 0.36, 0.42, 0.16)
    stone_bar(part, V3(-w - 1.22, h + 0.13, 0), V3(w + 1.22, h + 0.13, 0), 0.22, 0.56, 0.20)
    if not far:
        carved(part, V3(0, 0, 0), [(0.13, h - 0.9), (0.13, h - 0.32)], 4, math.pi / 4, 1.0)
        solid((w * 2 + 2.4, 0.6, 0.55), V3(0, h, 0))
    drift(part, lambda u, v: (V3(u, h + 0.24 + 0.20 * abs(u / (w + 1.22)) ** 2, v), UP), (-w - 1.24, w + 1.24), (-0.29, 0.29), 0.17, 16 if not far else 6, 3, 3.3, 0.18, 0.05)


def stone_bar(part, a, b, h, d, rise):
    """A lintel whose ends lift a little."""
    n = 10
    for i in range(n):
        f0, f1 = i / n, (i + 1) / n
        p, q = a + (b - a) * f0 + UP * rise * (2 * f0 - 1) ** 2, a + (b - a) * f1 + UP * rise * (2 * f1 - 1) ** 2
        for N, F, hh, dd in ((V3(0, 0, 1), UP, h / 2, d / 2), (V3(0, 0, -1), UP, h / 2, d / 2), (UP, V3(0, 0, -1), d / 2, h / 2), (-UP, V3(0, 0, 1), d / 2, h / 2)):
            o = N * dd
            cut_stone(part, [p + o - F * hh, q + o - F * hh, q + o + F * hh, p + o + F * hh], N, 1.0 if N[1] >= 0 else 0.7)
    for e, s in ((a + UP * rise, -1), (b + UP * rise, 1)):
        cut_stone(part, [e + V3(0, -h / 2, -s * d / 2), e + V3(0, -h / 2, s * d / 2), e + V3(0, h / 2, s * d / 2), e + V3(0, h / 2, -s * d / 2)], V3(s, 0, 0), 0.95)


def altar(part, p):
    """What stands at the back of the hall: a table, two candle stands, an empty stand where a bell hung."""
    timber(part, p + V3(-1.3, 0.82, 0), p + V3(1.3, 0.82, 0), 0.62, 0.06, UP, 0.0, k=0.8)
    for x in (-1.15, 1.15):
        for z in (-0.22, 0.22):
            timber(part, p + V3(x, 0, z), p + V3(x, 0.8, z), 0.09, 0.09, V3(0, 0, 1), 0.0, k=0.75)
    solid((2.6, 0.85, 0.62), p + UP * 0.42)
    for s in (-1, 1):
        rod(part, "metal", [p + V3(s * 0.9, 0.85, 0), p + V3(s * 0.9, 1.25, 0)], 0.02, (0.35, 0.24, 0.08), 6)
        turned_ring(part, "metal", [(0.001, 0.0), (0.09, 0.0), (0.10, 0.03), (0.03, 0.04)], 10, (0.35, 0.24, 0.08), "y", 0, 0, p + V3(s * 0.9, 1.25, 0))
        turned_ring(part, "paint", [(0.022, 0.0), (0.022, 0.16), (0.001, 0.17)], 8, (0.82, 0.77, 0.66), "y", 0, 0, p + V3(s * 0.9, 1.28, 0))
        LIGHTS.append([round(float(v), 3) for v in here(p + V3(s * 0.9, 1.55, 0))] + [6.0])
    bowl(part, p + V3(0, 0.85, 0.05), 0.16)


# ---------- The street ----------

PLACES = T["houses"]


def street():
    for k, q in enumerate(T["things"]):
        kind, x, z, yaw = q[:4]
        P = "Thing%d" % k
        p = (P, "near")
        y = land(x, z)
        set_down(x, y, z, yaw)
        if kind == "trough":
            trough(p, V3(0, 0, 0), 0.0)
        elif kind == "fence":
            L = q[4]
            reed_fence(p, V3(-L / 2, 0, 0), V3(L / 2, 0, 0))
        elif kind == "wood":
            split_wood(p, 0, 0, q[4], 0.8, q[5])
        elif kind == "pails":
            pail(p, V3(0, 0, 0), 0.19, 0.34)
            pail(p, V3(0.5, land(x + 0.5 * math.cos(yaw), z - 0.5 * math.sin(yaw)) - y, 0.15), 0.16, 0.28)
        elif kind == "stones":
            # Six small stone people by the road, one for each kind of trouble (jizo), snow on their heads.
            for i in range(6):
                saint(p, V3((i - 2.5) * 0.62, 0, 0), 0.9 + 0.12 * math.sin(i * 2.2))
            q = [V3(-2.1, 0.09, 0.34), V3(2.1, 0.09, 0.34), V3(2.1, 0.09, -0.42), V3(-2.1, 0.09, -0.42)]
            cut_stone(p, q, UP, 0.95)
            for i, n in enumerate((V3(0, 0, 1), V3(1, 0, 0), V3(0, 0, -1), V3(-1, 0, 0))):
                cut_stone(p, [q[i] - UP * 0.9, q[(i + 1) % 4] - UP * 0.9, q[(i + 1) % 4], q[i]], n, 0.9, 0.5)
            solid((4.0, 1.0, 0.6), V3(0, 0.5, 0))
            SPOTS["saints"] = [round(float(v), 2) for v in here(V3(0, 0, 1.6))]
        elif kind == "shrine":
            wayside(p, (P, "far"))
            SPOTS["wayside"] = [round(float(v), 2) for v in here(V3(0, 0, 1.8))]
        level()


def saint(part, p, s):
    """A stone child in a red bib."""
    k = 1.05
    carved(part, p, [(0.20 * s, 0.08), (0.21 * s, 0.20 * s), (0.17 * s, 0.24 * s), (0.17 * s, 0.50 * s), (0.13 * s, 0.68 * s), (0.055 * s, 0.75 * s)], 9, 0, k)
    carved(part, p, [(0.05 * s, 0.73 * s), (0.105 * s, 0.79 * s), (0.125 * s, 0.88 * s), (0.105 * s, 0.98 * s), (0.02 * s, 1.03 * s)], 9, 0, k)
    n = 6
    P, N = [], []
    for j, (r, y) in enumerate(((0.085, 0.735), (0.19, 0.56), (0.20, 0.42))):
        for i in range(n + 1):
            a = math.pi * (0.10 + 0.80 * i / n)
            d = V3(math.cos(a), 0, math.sin(a))
            P.append(p + d * (r * s + 0.012) + UP * (y - (0.05 if i in (2, 3, 4) and j == 2 else 0.0)) * s)
            N.append(unit(d + UP * 0.3))
    emit(part, "cloth", P, N, [(0.42, 0.045, 0.035)] * len(P), [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(2) for i in range(n)])
    cap(part, p + UP * 1.0 * s, 0.12 * s)


def wayside(p, f):
    """The little shrine on the saddle: a box on a post under a roof of its own, rope and paper before it."""
    W, D = 1.5, 1.2
    burn = even(0.0)
    footing(p, [(-W / 2 - 0.2, D / 2 + 0.2), (W / 2 + 0.2, D / 2 + 0.2), (W / 2 + 0.2, -D / 2 - 0.2), (-W / 2 - 0.2, -D / 2 - 0.2)][::-1])
    solid((W + 0.5, 0.9, D + 0.5), V3(0, 0.0, 0))
    storey(p, W, D, BASE, 1.45, {"front": "l", "right": "v", "back": "v", "left": "v"}, burn)
    board_roof(p, W, D, BASE + 1.45, 0.55, burn, 0.42, 0.16, 0.0, 5, 0.40)
    y = BASE + 1.3
    pts = [V3(-W / 2 - 0.1 + (W + 0.2) * i / 8, y - 0.16 * math.sin(math.pi * i / 8), D / 2 + 0.14) for i in range(9)]
    rod(p, "hay", pts, 0.035, (0.66, 0.55, 0.36), 6)
    for i in (2, 4, 6):          # paper streamers
        c = pts[i] - UP * 0.03
        for k in range(3):
            s = 0.05 * (1 if k % 2 else -1)
            q = [c + V3(s - 0.045, -0.13 * k, 0.01), c + V3(s + 0.045, -0.13 * k, 0.01), c + V3(s + 0.045, -0.13 * (k + 1), 0.01), c + V3(s - 0.045, -0.13 * (k + 1), 0.01)]
            for n in (1, -1):
                emit(p, "paper", q, [V3(0, 0, n)] * 4, [(0.86, 0.86, 0.84)] * 4, [(0, 1, 2, 3)])
    far_walls(f, W, D, 0.0, BASE + 1.45, burn)
    far_roof(f, W, D, BASE + 1.45, 0.55, 0.42, 0.40, 0.14)


def boat(part, x, z, yaw):
    """The flat-bottomed boat drawn up by the jetty."""
    y = max(land(x, z) + 0.05, T["level"] - 0.12)
    set_down(x, y, z, yaw)
    L, W, h = 4.2, 1.0, 0.42
    n = 9
    def rib(i):
        t = i / (n - 1)
        w = W / 2 * (0.42 + 0.58 * math.sin(math.pi * min(1.0, t * 0.92 + 0.10)) ** 0.7)
        return V3(0, 0.20 * (2 * t - 1) ** 2 + 0.06 * (t > 0.6) * (t - 0.6), L * (t - 0.5)), w
    for s in (-1, 1):
        for i in range(n - 1):
            (a, wa), (b, wb) = rib(i), rib(i + 1)
            for k, (y0, y1) in enumerate(((0.0, 0.5), (0.5, 1.0))):
                q = [a + V3(s * wa * (0.78 + 0.22 * y0), h * y0, 0), b + V3(s * wb * (0.78 + 0.22 * y0), h * y0, 0), b + V3(s * wb * (0.78 + 0.22 * y1), h * y1, 0), a + V3(s * wa * (0.78 + 0.22 * y1), h * y1, 0)]
                r = BOARD_ROWS[2 + k]
                for side, d in ((1, 0.0), (-1, 0.03)):
                    skin(part, [v - V3(s * d, 0, 0) for v in q], (750 + i * 60, r[0], 810 + i * 60, r[1]), V3(s * side, 0, 0), 0.85)
            skin(part, [a + V3(-wa * 0.78, 0.01, 0), a + V3(wa * 0.78, 0.01, 0), b + V3(wb * 0.78, 0.01, 0), b + V3(-wb * 0.78, 0.01, 0)], (750 + i * 60, 520, 810 + i * 60, 600), UP, 0.7) if s > 0 else None
        for i in range(n - 1):
            (a, wa), (b, wb) = rib(i), rib(i + 1)
            timber(part, a + V3(s * wa, h, 0), b + V3(s * wb, h, 0), 0.05, 0.05, UP, 0.0, snow=0.02)
    for t in (0.22, 0.55, 0.8):
        i = t * (n - 1)
        a, w = rib(i)
        timber(part, a + V3(-w * 0.95, h * 0.72, 0), a + V3(w * 0.95, h * 0.72, 0), 0.22, 0.035, UP, 0.0)
    for e, s in ((0, -1), (n - 1, 1)):
        a, w = rib(e)
        skin(part, [a + V3(-w * 0.78, 0, 0), a + V3(w * 0.78, 0, 0), a + V3(w, h, 0), a + V3(-w, h, 0)], (950, 472, 1100, 511), V3(0, 0, s), 0.85)
    solid((W * 0.9, 0.6, L * 0.9), V3(0, 0.25, 0))
    level()


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for name, x, z, yaw in PLACES:
        if want and name not in want:
            continue
        f = HOUSES[name]
        rnd.seed(hash_(name))
        W, D = 9.5, 6.5
        c, s = math.cos(yaw), math.sin(yaw)
        ys = [land(x + a * c + b * s, z - a * s + b * c) for a in (-W / 2, 0, W / 2) for b in (-D / 2, 0, D / 2 + 1.5)]
        set_down(x, float(np.percentile(ys, 60)) + 0.02, z, yaw)
        f(name)
        level()
    if not want or "Temple" in want:
        rnd.seed(99)
        temple()
    if not want or "Street" in want:
        rnd.seed(7)
        street()
        for k, (x, z, way, long) in enumerate(T["jetties"]):
            jetty(("Jetty%d" % k, "near"), x, z, way, long)
        set_down(0, 0, 0, 0.0)
        x, z, way, long = T["jetties"][1]
        lamp_post(("Jetty1", "near"), V3(x + math.sin(way) * (long - 0.35) + math.cos(way) * 0.62, T["level"] + 0.6, z + math.cos(way) * (long - 0.35) - math.sin(way) * 0.62), way + math.pi / 2)
        level()
        for k, (x, z, yaw) in enumerate(T["boats"]):
            boat(("Boat%d" % k, "near"), x, z, yaw)
        for k, (x, z, way, long) in enumerate(T["jetties"]):
            set_down(x, 0.0, z, way)
            top = T["level"] + 0.62
            skin(("Jetty%d" % k, "far"), [V3(-0.75, top, 0), V3(0.75, top, 0), V3(0.75, top, long), V3(-0.75, top, long)], (760, 472, 1000, 600), UP, 1.0)
            for s in (-1, 1):
                skin(("Jetty%d" % k, "far"), [V3(s * 0.75, top - 0.3, 0), V3(s * 0.75, top - 0.3, long), V3(s * 0.75, top, long), V3(s * 0.75, top, 0)], (760, 472, 1300, 511), V3(s, 0, 0), 0.7)
            level()
    finish(OUT, weather_, [], {"wall": 0.64, "fresh": 0.55, "thatch": 0.5, "snow": 0.72, "paper": 0.5, "tile": 0.5, "cloth": 0.5, "hay": 0.5, "ice": 0.8, "stone": 0.5}, {}, uv_slots=("wall", "fresh", "thatch", "oak", "hay"))
    if not want:
        os.makedirs(DATA + "sites", exist_ok=True)
        with open(DATA + "sites/tsukimi.json", "w", encoding="utf-8") as out:
            json.dump({"_comment": "Written by tools/blender/tsukimi_village.py, in the valley's own frame.", "colliders": SOLID, "floors": FLOORS, "lights": LIGHTS, "spots": SPOTS}, out, separators=(",", ":"))
        print(len(SOLID), "solid,", len(FLOORS), "floors,", len(LIGHTS), "lights,", list(SPOTS))


def hash_(s):
    v = 7
    for ch in s:
        v = (v * 131 + ord(ch)) % 1000003
    return v


def weather_(chunk, slot, v, n, c):
    """Nothing: the picture has its own weather. Only the snow is a little blue where it lies low."""
    return c


if __name__ == "__main__":
    main()
