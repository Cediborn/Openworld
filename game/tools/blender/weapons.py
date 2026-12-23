"""Weapons with their own shapes: the Crownsguard sword, two longswords, a falchion, a
cutlass, three blades cut from beasts, the hunter's bow and arrow, and an iron snare.

Everything shares one painted sheet of eight strips (steel, iron, gilding, wrapped leather,
wood, horn, ice, basalt with fire in its cracks), so all of them together cost one material.
Frame as in weapon_models.gd: blade along +Y, grip at the origin, cutting edge +X.

Run (Blender's Python module):  python weapons.py [name ...] [--picture out.jpg]
Writes assets/weapons/<name>.glb and weapons_{albedo,normal,orm,glow}.png.
Author: Claude (NAMAROTH).
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "../../../tools/creatures/crowns"), os.path.join(HERE, "../../../tools/creatures/refmodel")]
import bpy  # noqa: E402
import numpy as np  # noqa: E402
import cv2  # noqa: E402
from carve import fbm, noise  # noqa: E402

OUT = os.path.join(HERE, "../../assets/weapons/")
STEEL, IRON, GOLD, LEATHER, WOOD, HORN, ICE, BASALT = range(8)
STRIPS = 8
LONG = 0.30          # metres of weapon in one turn of the sheet
W, H = 1024, 512


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------- The painted sheet ----------

def sheet():
    w, h = W // STRIPS, H
    v, u = np.meshgrid(np.arange(h) / h, np.arange(w) / w, indexing="ij")
    ang = v * 2 * math.pi

    def n(fu, fv, seed, octaves=4):
        """Noise that joins up along the length (v goes round a circle)."""
        r = fv / (2 * math.pi)
        p = np.stack([u * fu, np.cos(ang) * r, np.sin(ang) * r], -1).reshape(-1, 3)
        return fbm(p, 1.0, seed=seed, octaves=octaves).reshape(h, w)

    alb, hgt, orm, glow = [], [], [], []

    def add(a, z, rough, metal, ao=1.0, g=None):
        alb.append(np.clip(a, 0, 1))
        hgt.append(z * np.ones((h, w)))
        orm.append(np.stack([ao * np.ones((h, w)), np.clip(rough, 0.05, 1) * np.ones((h, w)), metal * np.ones((h, w))], -1))
        glow.append(np.zeros((h, w, 3)) if g is None else g)

    col = lambda c, k: np.array(c)[None, None] * np.asarray(k)[..., None]
    # steel: drawn out lengthwise, a grey-blue temper, old nicks
    drawn = n(46, 5, 1) - 0.5
    cloud = n(5, 7, 2) - 0.5
    nick = step(0.71, 0.76, n(30, 34, 3))
    add(col((0.58, 0.60, 0.63), 1.0 + 0.30 * drawn + 0.22 * cloud - 0.35 * nick), 0.10 * drawn - 0.35 * nick, 0.30 + 0.22 * np.abs(cloud) + 0.10 * drawn + 0.25 * nick, 1.0)
    # iron: hammered, black in the hollows
    ham = n(11, 13, 4, 2) - 0.5
    fine = n(40, 40, 5) - 0.5
    add(col((0.255, 0.245, 0.235), 1.0 + 0.7 * ham + 0.35 * fine), 0.9 * ham + 0.2 * fine, 0.50 - 0.3 * ham, 0.92)
    # gilding: a chased zigzag between two beads
    zig = np.abs(((u * 1.0 + np.abs(((v * 16) % 1) * 2 - 1) * 0.36) % 0.36) / 0.36 * 2 - 1)
    groove = step(0.0, 0.32, zig)
    bead = step(0.36, 0.40, np.abs(u - 0.5))
    k = np.maximum(groove, bead)
    worn = n(16, 16, 6) - 0.5
    add(col((0.86, 0.60, 0.22), 0.42 + 0.58 * k + 0.22 * worn), 0.55 * k + 0.12 * worn, 0.52 - 0.24 * k + 0.2 * np.abs(worn), 0.95, 0.45 + 0.55 * k)
    # leather: a strap wound round, edges raised, a thread down each side of it
    t = (v * 13 + u * 1.0) % 1.0
    edge = np.abs(t * 2 - 1)
    band = 1 - step(0.80, 1.0, edge)
    thread = np.exp(-((edge - 0.70) / 0.05) ** 2) * (np.sin((u * 1.0 - v * 13 * 0.2) * 90) > -0.2)
    grain = n(38, 40, 7) - 0.5
    add(col((0.30, 0.20, 0.13), (0.40 + 0.60 * band) * (1 + 0.45 * grain) + 0.35 * thread), 1.1 * band + 0.18 * grain + 0.2 * thread, 0.70 + 0.2 * grain, 0.0, 0.5 + 0.5 * band)
    # ash: long grain, a few dark pores
    g1 = n(30, 3.2, 8) - 0.5
    g2 = step(0.60, 0.70, n(60, 9, 9))
    add(col((0.46, 0.31, 0.18), 1.0 + 0.75 * g1 - 0.32 * g2), 0.25 * g1 - 0.35 * g2, 0.58 + 0.2 * g2, 0.0)
    # horn: pale and dark streaks, a dull polish
    s1 = n(14, 2.4, 10) - 0.5
    s2 = step(0.52, 0.72, n(26, 3.0, 11))
    c = np.array((0.66, 0.56, 0.41))[None, None] * (1 - 0.62 * s2[..., None]) + np.array((0.10, 0.075, 0.055))[None, None] * (0.62 * s2[..., None])
    add(c * (1 + 0.6 * s1[..., None]), 0.3 * s1 - 0.25 * s2, 0.42 + 0.16 * s2, 0.0)
    # ice: clear depths, white fractures
    f = n(7, 6, 12) - 0.5
    crack = np.exp(-(np.abs(n(5, 5, 13) - 0.5) / 0.022) ** 2) + 0.7 * np.exp(-(np.abs(n(10, 9, 14) - 0.5) / 0.016) ** 2)
    crack = np.clip(crack, 0, 1)
    c = np.array((0.30, 0.52, 0.66))[None, None] * (1 + 0.9 * f[..., None]) * (1 - crack[..., None]) + np.array((0.86, 0.95, 1.0))[None, None] * crack[..., None]
    add(c, 0.25 * f + 0.25 * crack, 0.10 + 0.35 * crack, 0.0, 1.0, np.array((0.10, 0.30, 0.42))[None, None] * (0.35 + crack[..., None]) * 0.5)
    # basalt: broken blocks with fire between them
    b1 = np.abs(n(6, 7, 15) - 0.5)
    b2 = np.abs(n(11, 12, 16) - 0.5)
    line = np.clip(np.exp(-(b1 / 0.050) ** 2) + 0.7 * np.exp(-(b2 / 0.030) ** 2), 0, 1)
    rock = n(24, 24, 17) - 0.5
    add(col((0.085, 0.075, 0.075), 1.0 + 1.3 * rock - 0.6 * line), 0.8 * rock - 1.2 * line, 0.78 + 0.2 * rock, 0.0, 1 - 0.6 * line,
        np.array((1.0, 0.27, 0.035))[None, None] * (line ** 1.8)[..., None] + np.array((1.0, 0.75, 0.3))[None, None] * (np.clip(line - 0.7, 0, 1) * 1.6)[..., None])
    A = np.concatenate(alb, 1)
    Z = np.concatenate(hgt, 1)
    O = np.concatenate(orm, 1)
    G = np.concatenate(glow, 1)
    # the normal map: v runs along the weapon, so the image is flipped for the engine's V
    px = W / STRIPS / 0.06     # about 6 cm of surface across a strip
    dz = Z * 0.0011 * px
    dx = np.gradient(dz, axis=1)
    dy = (np.roll(dz, -1, 0) - np.roll(dz, 1, 0)) / 2
    for i in range(1, STRIPS):          # no ridge where two strips meet
        dx[:, i * w - 1:i * w + 1] = 0
    nrm = np.stack([-dx, dy, np.ones_like(dx)], -1)
    nrm /= np.linalg.norm(nrm, axis=-1, keepdims=True)
    save = lambda name, a: cv2.imwrite(OUT + name, (np.clip(a[..., ::-1], 0, 1) * 255 + 0.5).astype(np.uint8))
    save("weapons_albedo.png", A)
    save("weapons_normal.png", nrm * 0.5 + 0.5)
    save("weapons_orm.png", O)
    cv2.imwrite(OUT + "weapons_glow.png", cv2.resize((np.clip(G[..., ::-1], 0, 1) * 255).astype(np.uint8), (W // 2, H // 2), interpolation=cv2.INTER_AREA))


# ---------- Shapes ----------

class Shape:
    """Rings of points joined into skins; each skin wears one strip of the sheet and a tint."""

    def __init__(self):
        self.v, self.f, self.uv, self.c, self.m = [], [], [], [], []

    def skin(self, rings, strip, tint=(1, 1, 1), caps=(True, True), flat=False, glow=False, turn=None):
        """rings: (n, k, 3). flat: laid on the strip by x (blades) instead of wound round it."""
        R = np.asarray(rings, float)
        n, k = R.shape[:2]
        base = len(self.v)
        self.v += [tuple(p) for p in R.reshape(-1, 3)]
        mid = R.mean(1)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))]) / LONG
        round_ = np.linalg.norm(np.roll(R, -1, 1) - R, axis=2)
        along = np.concatenate([np.zeros((n, 1)), np.cumsum(round_, 1)], 1)
        along /= np.maximum(along[:, -1:], 1e-6)
        wide = np.abs(R[..., 0] - mid[:, None, 0]).max()
        t = np.asarray(tint, float)
        t = np.broadcast_to(t, (n, 3)) if t.ndim == 1 or t.shape[0] != n else t

        def uv(i, j):
            jj = j % k
            if flat:
                a = 0.5 + 0.46 * (R[i, jj, 0] - mid[i, 0]) / max(wide, 1e-6)
            else:
                a = along[i, j]
            return ((strip + 0.06 + 0.88 * a) / STRIPS, run[i])
        for i in range(n - 1):
            for j in range(k):
                q = [base + i * k + j, base + i * k + (j + 1) % k, base + (i + 1) * k + (j + 1) % k, base + (i + 1) * k + j]
                self.f.append(q)
                self.uv.append([uv(i, j), uv(i, j + 1), uv(i + 1, j + 1), uv(i + 1, j)])
                self.c.append([t[i], t[i], t[i + 1], t[i + 1]])
                self.m.append(1 if glow else 0)
        for end, on in ((0, caps[0]), (n - 1, caps[1])):
            if on:
                idx = [base + end * k + j for j in range(k)]
                self.f.append(idx[::-1] if end == 0 else idx)
                a = [uv(end, j) for j in range(k)]
                self.uv.append(a[::-1] if end == 0 else a)
                self.c.append([t[end]] * k)
                self.m.append(1 if glow else 0)
        return self

    def tube(self, pts, r, strip, tint=(1, 1, 1), sides=8, squash=1.0, up=(0, 0, 1), **kw):
        """Round stock along a path; r: one radius or one for each point."""
        P = np.asarray(pts, float)
        r = np.broadcast_to(np.asarray(r, float), (len(P),))
        T = np.gradient(P, axis=0)
        T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
        up = np.asarray(up, float)
        rings = []
        for p, t, q in zip(P, T, r):
            a = np.cross(up, t)
            if np.linalg.norm(a) < 1e-3:
                a = np.cross((1, 0, 0), t)
            a /= np.linalg.norm(a)
            b = np.cross(t, a)
            th = np.arange(sides) / sides * 2 * math.pi
            rings.append(p + q * (np.cos(th)[:, None] * a + squash * np.sin(th)[:, None] * b))
        return self.skin(rings, strip, tint, **kw)

    def ball(self, c, r, strip, tint=(1, 1, 1), rows=6, sides=10, squash=(1, 1, 1), **kw):
        a = np.linspace(0.06, math.pi - 0.06, rows)
        th = np.arange(sides) / sides * 2 * math.pi
        rings = [np.stack([np.sin(q) * np.cos(th) * squash[0], -np.cos(q) * np.ones(sides) * squash[1], np.sin(q) * np.sin(th) * squash[2]], 1) * r + np.asarray(c, float) for q in a]
        return self.skin([k[::-1] for k in rings], strip, tint, **kw)


def spline(keys, n):
    """Catmull-Rom through the keys."""
    K = np.asarray(keys, float)
    K = np.concatenate([2 * K[:1] - K[1:2], K, 2 * K[-1:] - K[-2:-1]])
    out = []
    m = len(K) - 3
    for t in np.linspace(0, m - 1e-6, n):
        i = int(t)
        f = t - i
        a, b, c, d = K[i:i + 4]
        out.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)


def two_edged(y0, y1, w, thick, tip, fuller=0.68, taper=0.72, n=15, wave=None):
    """A straight blade: edges, a hollow down the middle for part of its length, a tapering point."""
    ys = np.concatenate([np.linspace(y0, y1 - tip, n - 5), y1 - tip * np.array([0.72, 0.45, 0.22, 0.07, 0.0])])
    rings = []
    for y in ys:
        f = (y - y0) / (y1 - y0)
        hw = w * (1 - (1 - taper) * f) * (np.sqrt(np.clip((y1 - y) / tip, 0, 1)) if y > y1 - tip else 1.0)
        hw = max(hw, 0.0006)
        if wave is not None:
            hw *= wave(f)
        z = thick * (1 - 0.45 * f) * min(1.0, hw / (w * 0.5))
        dip = z * (0.42 if f < fuller else 0.42 + 0.58 * min(1.0, (f - fuller) / 0.08))
        half = [(hw, 0.0), (hw * 0.60, z), (hw * 0.20, z), (hw * 0.10, dip), (-hw * 0.10, dip), (-hw * 0.20, z), (-hw * 0.60, z)]
        back = [(-x, -q) for x, q in half]
        rings.append([(x, y, q) for x, q in half + back])
    return np.array(rings), ys


def one_edged(path, n=18):
    """A single-edged blade: path gives rows (y, back x, edge x, thickness)."""
    P = spline(path, n)
    rings = []
    for y, xb, xe, t in P:
        w = xe - xb
        rings.append([(xe, y, 0), (xb + w * 0.62, y, t * 0.72), (xb + w * 0.18, y, t), (xb, y, t * 0.8), (xb, y, -t * 0.8), (xb + w * 0.18, y, -t), (xb + w * 0.62, y, -t * 0.72)])
    return np.array(rings)


def grip(s, y0, y1, r, strip=LEATHER, tint=(1, 1, 1), swell=0.14, n=10, sides=10, oval=0.78):
    ys = np.linspace(y0, y1, n)
    f = np.linspace(-1, 1, n)
    s.tube(np.stack([np.zeros(n), ys, np.zeros(n)], 1), r * (1 + swell * (1 - f ** 2)), strip, tint, sides=sides, squash=oval, up=(0, 0, 1))
    return s


def quillon(s, pts, r0, r1, strip, tint=(1, 1, 1), squash=0.75, n=9, sides=8, knob=0.0):
    """One arm of a guard and its mirror image."""
    P = spline(pts, n)
    r = np.linspace(r0, r1, n)
    for sx in (1, -1):
        s.tube(P * (sx, 1, 1), r, strip, tint, sides=sides, squash=squash, up=(0, 0, 1))
        if knob:
            s.ball(P[-1] * (sx, 1, 1), knob, strip, tint)


RED = (1.05, 0.30, 0.22)
DARK = (0.55, 0.50, 0.50)


def crown_sword():
    s = Shape()
    b, ys = two_edged(0.105, 0.905, 0.0285, 0.0052, 0.10, fuller=0.62, taper=0.70)
    s.skin(b, STEEL, (0.95, 0.96, 1.0), flat=True)
    # the name that was cut into the fuller, and scratched out again
    for sz in (1, -1):
        y = np.linspace(0.17, 0.44, 12)
        s.skin([[(0.0016, q, sz * 0.0030), (-0.0016, q, sz * 0.0030), (-0.0016, q, sz * 0.0022), (0.0016, q, sz * 0.0022)] for q in y], GOLD, glow=True)
    # a crown for a guard: a band across, and points that rise against the blade
    s.tube(spline([(-0.085, 0.092, 0), (0, 0.098, 0), (0.085, 0.092, 0)], 9), 0.0085, GOLD, squash=1.25)
    for x, h, r in ((0.082, 0.052, 0.0068), (0.044, 0.030, 0.0058)):
        for sx in (1, -1):
            s.tube(spline([(sx * x, 0.090, 0), (sx * x * 1.06, 0.09 + h * 0.55, 0), (sx * x * 1.16, 0.09 + h, 0)], 6), np.linspace(r, 0.0022, 6), GOLD)
            s.ball((sx * x * 1.17, 0.092 + h, 0), 0.0052, GOLD)
    s.skin([[(x, y, z) for x, z in ((0.020, -0.012), (0.020, 0.012), (-0.020, 0.012), (-0.020, -0.012))] for y in (0.084, 0.118)], GOLD)
    grip(s, -0.052, 0.086, 0.0138, tint=RED)
    s.tube([(0, -0.056, 0), (0, -0.050, 0)], 0.0165, GOLD, sides=12)
    s.ball((0, -0.075, 0), 0.0225, GOLD, squash=(1, 1, 0.62), sides=14)
    for sz in (1, -1):
        s.ball((0, -0.075, sz * 0.0125), 0.0085, GOLD, squash=(1, 1, 0.5), glow=True)
    return s


def longsword(gilt=False):
    s = Shape()
    b, _ = two_edged(0.115, 1.075, 0.0262, 0.0056, 0.13, fuller=0.55, taper=0.62, n=17)
    s.skin(b, STEEL, (1, 1, 1), flat=True)
    m = GOLD if gilt else IRON
    if gilt:
        for sz in (1, -1):
            y = np.linspace(0.14, 0.60, 14)
            s.skin([[(0.0020, q, sz * 0.0034), (-0.0020, q, sz * 0.0034), (-0.0020, q, sz * 0.0024), (0.0020, q, sz * 0.0024)] for q in y], GOLD, glow=True)
        quillon(s, [(0.0, 0.10, 0), (0.06, 0.098, 0), (0.115, 0.112, 0), (0.135, 0.145, 0)], 0.0105, 0.0065, m, knob=0.0095)
        quillon(s, [(0.02, 0.10, 0), (0.05, 0.118, 0), (0.052, 0.150, 0)], 0.0060, 0.0026, m)
    else:
        quillon(s, [(0.0, 0.10, 0), (0.07, 0.101, 0), (0.125, 0.112, 0)], 0.0098, 0.0072, m, knob=0.0105)
    s.skin([[(x, y, z) for x, z in ((0.017, -0.013), (0.017, 0.013), (-0.017, 0.013), (-0.017, -0.013))] for y in (0.088, 0.122)], m)
    grip(s, -0.125, 0.090, 0.0140, tint=(0.62, 0.55, 0.85) if gilt else RED, swell=0.10, n=13)
    s.tube([(0, -0.022, 0), (0, -0.014, 0)], 0.0168, m, sides=12)
    s.ball((0, -0.150, 0), 0.0265, m, squash=(1, 1, 0.55), sides=16)
    for sz in (1, -1):
        s.ball((0, -0.150, sz * 0.0125), 0.0105, GOLD, squash=(1, 1, 0.5), glow=gilt)
    return s


def dawnbreaker():
    s = Shape()
    b, _ = two_edged(0.120, 1.060, 0.0315, 0.0060, 0.17, fuller=0.72, taper=0.80, n=17)
    s.skin(b, STEEL, (1.10, 1.07, 0.98), flat=True)
    for sz in (1, -1):
        y = np.linspace(0.13, 0.76, 16)
        r = 0.0030 * (1 - 0.6 * np.linspace(0, 1, 16))
        s.skin([[(q, h, sz * 0.0040), (-q, h, sz * 0.0040), (-q, h, sz * 0.0026), (q, h, sz * 0.0026)] for h, q in zip(y, r)], GOLD, glow=True)
    # a sun coming up over the hand
    for a, l in ((90, 0.0), (62, 0.115), (118, 0.115), (34, 0.135), (146, 0.135), (8, 0.150), (172, 0.150)):
        if l:
            d = np.array([math.cos(math.radians(a)), math.sin(math.radians(a)), 0])
            c = np.array([0, 0.092, 0])
            s.tube([c + d * 0.022, c + d * l * 0.45, c + d * l * 0.8, c + d * l], [0.0088, 0.0066, 0.0038, 0.0008], GOLD, squash=0.6)
    s.ball((0, 0.098, 0), 0.034, GOLD, squash=(1, 0.92, 0.50), sides=18, rows=8)
    for sz in (1, -1):
        s.ball((0, 0.098, sz * 0.014), 0.0155, GOLD, squash=(1, 1, 0.5), glow=True)
    grip(s, -0.115, 0.072, 0.0142, tint=(1.5, 1.45, 1.35), n=12)
    s.tube([(0, -0.020, 0), (0, -0.012, 0)], 0.0170, GOLD, sides=12)
    s.tube([(0, -0.118, 0), (0, -0.128, 0), (0, -0.150, 0), (0, -0.172, 0)], [0.0160, 0.0205, 0.0150, 0.0030], GOLD, sides=8)
    return s


def falchion():
    s = Shape()
    s.skin(one_edged([(0.095, -0.016, 0.020, 0.0050), (0.25, -0.016, 0.024, 0.0050), (0.45, -0.015, 0.033, 0.0046), (0.60, -0.012, 0.044, 0.0042),
                      (0.68, 0.000, 0.045, 0.0036), (0.74, 0.020, 0.040, 0.0026), (0.79, 0.034, 0.0355, 0.0010)], 20), STEEL, (0.92, 0.92, 0.94), flat=True)
    s.tube(spline([(-0.070, 0.112, 0), (-0.045, 0.090, 0), (0, 0.090, 0), (0.045, 0.090, 0), (0.072, 0.066, 0)], 13), 0.0078, IRON, squash=1.3)
    for x, y in ((-0.071, 0.114), (0.073, 0.064)):
        s.ball((x, y, 0), 0.0098, IRON)
    # an antler for a grip: it swells, and it is not straight
    P = spline([(0.004, 0.086, 0), (-0.003, 0.045, 0), (0.000, 0.0, 0), (0.010, -0.050, 0), (0.024, -0.082, 0)], 14)
    bump = 1 + 0.07 * np.sin(np.arange(14) * 2.3)
    s.tube(P, np.array([0.0150, 0.0142, 0.0138, 0.0140, 0.0144, 0.0142, 0.0138, 0.0136, 0.0140, 0.0148, 0.0160, 0.0172, 0.0170, 0.0125]) * bump, HORN, sides=11, squash=0.85)
    for y in (0.055, 0.010):
        s.tube([(0.001, y, -0.0150), (0.001, y, 0.0150)], 0.0032, GOLD, sides=7, up=(0, 1, 0))
    return s


def cutlass():
    s = Shape()
    bow = lambda y: -0.105 * ((y - 0.09) / 0.66) ** 2
    rows = []
    for y, xb, xe, t in [(0.09, -0.014, 0.018, 0.0048), (0.24, -0.014, 0.019, 0.0046), (0.40, -0.014, 0.021, 0.0042), (0.54, -0.013, 0.023, 0.0038), (0.65, -0.006, 0.022, 0.0032), (0.715, 0.006, 0.018, 0.0022), (0.75, 0.0145, 0.0155, 0.0008)]:
        rows.append((y, xb + bow(y), xe + bow(y), t))
    s.skin(one_edged(rows, 20), STEEL, flat=True)
    # the shell: one hammered plate that covers the hand and runs down to the pommel
    rings = []
    for f in np.linspace(0, 1, 11):
        y = 0.088 - 0.172 * f
        out = 0.016 + 0.050 * math.sin(math.pi * min(1, f * 0.92 + 0.08)) ** 0.8
        half = 0.046 * (1 - f) ** 0.7 + 0.008
        z = np.linspace(-1, 1, 9)
        outer = np.stack([out - 0.016 * z ** 2 * (1 - f), np.full(9, y), z * half], 1)
        rings.append(np.concatenate([outer, (outer - (0.0032, 0, 0))[::-1]]))
    s.skin([r[::-1] for r in rings], GOLD, (0.82, 0.74, 0.62))
    s.skin([[(x, y, z) for x, z in ((0.022, -0.030), (0.022, 0.030), (-0.026, 0.022), (-0.026, -0.022))] for y in (0.082, 0.090)], GOLD, (0.82, 0.74, 0.62))
    grip(s, -0.070, 0.083, 0.0138, tint=(0.55, 0.62, 0.80))
    s.ball((0.0, -0.083, 0), 0.0190, GOLD, (0.82, 0.74, 0.62), squash=(1, 0.8, 1))
    return s


def cinder_edge():
    rng = np.random.default_rng(5)
    s = Shape()
    jag = rng.uniform(0.80, 1.16, 24)
    b, ys = two_edged(0.10, 0.90, 0.034, 0.0105, 0.15, fuller=0.0, taper=0.80, n=19)
    for i in range(len(b)):
        side = b[i][:, 0] > 0
        k = np.where(side, jag[i], jag[23 - i])
        b[i][:, 0] *= k
        b[i][:, 2] *= rng.uniform(0.82, 1.15)
    s.skin(b, BASALT, (1, 1, 1), flat=True)
    for sx, y, l in ((1, 0.125, 0.060), (-1, 0.135, 0.052), (1, 0.16, 0.035), (-1, 0.17, 0.030)):
        d = np.array((sx * 0.80, 0.60, 0))
        c = np.array((sx * 0.020, y, 0))
        s.tube([c, c + d * l * 0.5, c + d * l], [0.0110, 0.0080, 0.0006], BASALT, sides=5)
    quillon(s, [(0.0, 0.092, 0), (0.045, 0.090, 0), (0.078, 0.112, 0), (0.080, 0.150, 0)], 0.0120, 0.0022, IRON, DARK)
    s.ball((0, 0.094, 0), 0.0200, IRON, DARK, squash=(1.1, 0.9, 0.95))
    grip(s, -0.055, 0.082, 0.0142, tint=(0.50, 0.42, 0.40))
    s.tube([(0, -0.056, 0), (0, -0.068, 0), (0, -0.090, 0), (0, -0.108, 0)], [0.0150, 0.0205, 0.0165, 0.0020], BASALT, sides=6)
    return s


def frostbite():
    s = Shape()
    # a claw, longer than an arm: thick at the root, hooked at the end
    P = spline([(0.0, 0.095, 0), (-0.012, 0.28, 0), (-0.016, 0.48, 0), (0.010, 0.66, 0), (0.062, 0.79, 0), (0.118, 0.865, 0)], 18)
    f = np.linspace(0, 1, 18)
    r = 0.031 * (1 - f) ** 0.62 + 0.0008
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    rings = []
    for p, t, q in zip(P, T, r):
        a = np.array((t[1], -t[0], 0))
        z = np.array((0, 0, 1.0))
        rings.append([p + a * q * 1.15, p + a * q * 0.30 + z * q * 0.42, p - a * q * 0.55 + z * q * 0.36, p - a * q * 0.86, p - a * q * 0.55 - z * q * 0.36, p + a * q * 0.30 - z * q * 0.42])
    s.skin(rings, ICE, flat=True)
    rng = np.random.default_rng(3)
    for i in range(7):
        a = rng.uniform(-1.0, 1.0)
        c = np.array((0.022 * math.sin(a * 2.2), 0.095, 0.010 * rng.uniform(-1, 1)))
        d = np.array((math.sin(a * 1.1), math.cos(a * 1.1) * 0.9, rng.uniform(-0.35, 0.35)))
        l = rng.uniform(0.05, 0.12)
        s.tube([c, c + d * l * 0.6, c + d * l], [0.0095, 0.0062, 0.0005], ICE, sides=5)
    s.ball((0, 0.090, 0), 0.026, HORN, (0.80, 0.80, 0.84), squash=(1.05, 0.75, 0.85), sides=12)
    grip(s, -0.060, 0.082, 0.0140, tint=(0.95, 1.05, 1.25))
    s.ball((0, -0.074, 0), 0.0185, HORN, (0.80, 0.80, 0.84), squash=(1, 0.9, 0.9))
    return s


def gloomfang():
    s = Shape()
    P = spline([(0.0, 0.095, 0), (0.010, 0.27, 0), (0.004, 0.46, 0), (-0.022, 0.64, 0), (-0.070, 0.80, 0)], 34)
    f = np.linspace(0, 1, 34)
    r = 0.0235 * (1 - f) ** 0.70 + 0.0008
    rings = []
    for i, (p, q) in enumerate(zip(P, r)):
        th = np.arange(12) / 12 * 2 * math.pi
        k = 1 + 0.20 * np.maximum(0, np.cos(2 * (th - f[i] * 9.0))) ** 2 + 0.05 * math.sin(i * 1.9)
        rings.append(p + np.stack([np.cos(th) * q * k * 1.12, np.zeros(12), np.sin(th) * q * k * 0.72], 1))
    s.skin([k[::-1] for k in rings], HORN, (0.36, 0.38, 0.42))
    for ph in (0.0, math.pi):      # the light that ran in it while it lived
        L = []
        for i in range(2, 29):
            th = f[i] * 9.0 + math.pi / 2 + ph
            L.append(P[i] + np.array((math.cos(th) * r[i] * 1.12, 0, math.sin(th) * r[i] * 0.72)) * 1.02)
        s.tube(L, np.linspace(0.0030, 0.0008, len(L)), GOLD, sides=5, glow=True)
    s.tube([(0, 0.082, 0), (0, 0.094, 0), (0, 0.112, 0)], [0.0190, 0.0265, 0.0235], IRON, (0.7, 0.9, 0.9), sides=12)
    quillon(s, [(0.016, 0.094, 0), (0.050, 0.082, 0), (0.066, 0.050, 0)], 0.0075, 0.0016, HORN, (0.36, 0.38, 0.42))
    grip(s, -0.055, 0.082, 0.0136, tint=(0.35, 0.60, 0.58))
    s.ball((0, -0.070, 0), 0.0175, IRON, (0.7, 0.9, 0.9))
    return s


def bow():
    """Held upright: +Z is where the arrow goes. The string is drawn by the game."""
    s = Shape()
    n = 61
    q = np.linspace(-1, 1, n)
    a = np.abs(q)
    y = 0.69 * q * (1 - 0.035 * a)
    z = 0.045 - 0.235 * a ** 1.8 + 0.090 * step(0.74, 1.04, a) ** 1.2
    P = np.stack([np.zeros(n), y, z], 1)
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    rings, tint = [], []
    for p, t, k in zip(P, T, a):
        side = np.array((1.0, 0, 0))
        back = np.cross(side, t)
        wide = 0.0135 + 0.0050 * step(0.12, 0.30, k) - 0.0115 * step(0.55, 1.0, k)
        thick = 0.0155 - 0.0085 * step(0.08, 0.40, k) - 0.0018 * step(0.7, 1.0, k)
        rings.append([p + side * wide * c + back * thick * d for c, d in ((1, 0.35), (0.72, 1), (-0.72, 1), (-1, 0.35), (-1, -0.35), (-0.72, -1), (0.72, -1), (1, -0.35))])
        tint.append((0.80, 0.62, 0.50) if k > 0.05 else (0.6, 0.5, 0.4))
    s.skin(rings, WOOD, np.array(tint))
    mid = [i for i in range(n) if a[i] < 0.13]
    s.tube(P[mid], 0.0182, LEATHER, (0.85, 0.75, 0.62), sides=10, squash=0.82, up=(0, 0, 1))
    for e in (0.30, 0.62):          # bindings
        for sg in (1, -1):
            i = int(np.argmin(np.abs(q - sg * e)))
            s.tube([P[i] - T[i] * 0.010, P[i] + T[i] * 0.010], 0.0185 if e < 0.5 else 0.0135, LEATHER, (0.9, 0.35, 0.25), sides=10, squash=0.55, up=(0, 0, 1))
    for sg in (0, -1):              # horn tips
        i = [0, 1, 2, 3] if sg == 0 else [n - 4, n - 3, n - 2, n - 1]
        s.tube(P[i], 0.0068, HORN, sides=7)
    return s


def arrow():
    """Flies along -Z."""
    s = Shape()
    s.tube([(0, 0, 0.36), (0, 0, 0.1), (0, 0, -0.34)], 0.0042, WOOD, sides=6, up=(0, 1, 0))
    s.skin([[(w, 0, z), (0, t, z), (-w, 0, z), (0, -t, z)] for z, w, t in ((-0.325, 0.0045, 0.0045), (-0.345, 0.0125, 0.0036), (-0.375, 0.0095, 0.0030), (-0.415, 0.0004, 0.0004))], STEEL)
    for k in range(3):
        a = math.radians(90 + 120 * k)
        d = np.array((math.cos(a), math.sin(a), 0))
        o = np.array((-d[1], d[0], 0)) * 0.0007
        rows = [(0.215, 0.004), (0.245, 0.0165), (0.315, 0.0185), (0.340, 0.0090)]
        s.skin([[d * 0.003 + o + (0, 0, z), d * h + o + (0, 0, z), d * h - o + (0, 0, z), d * 0.003 - o + (0, 0, z)] for z, h in rows], HORN, (1.15, 1.2, 1.25) if k else (1.5, 0.45, 0.35))
    s.tube([(0, 0, 0.352), (0, 0, 0.372)], 0.0052, HORN, sides=6, up=(0, 1, 0))
    return s


def snare():
    """Open on the ground: two jaws of teeth, a plate, two leaf springs, a chain to a stake."""
    base = Shape()
    base.tube([(math.cos(t) * 0.062, 0.022, math.sin(t) * 0.062) for t in np.linspace(0, 2 * math.pi, 15)], 0.0020, IRON, sides=5)
    base.skin([[(math.cos(t) * r, y, math.sin(t) * r) for t in np.arange(12)[::-1] / 12 * 2 * math.pi] for y, r in ((0.018, 0.058), (0.024, 0.060), (0.026, 0.050))], IRON, (1.1, 0.95, 0.85))
    for sx in (1, -1):
        rings = []
        for f in np.linspace(0, 1, 9):
            x = 0.12 + 0.17 * f
            y = 0.012 + 0.052 * math.sin(math.pi * min(1.0, f * 1.02)) * 0.9
            for_y = 0.0035
            rings.append([(sx * x, y - for_y, 0.017), (sx * x, y - for_y, -0.017), (sx * x, y + for_y, -0.017), (sx * x, y + for_y, 0.017)])
        base.skin(rings if sx < 0 else [r[::-1] for r in rings], IRON, (0.9, 0.85, 0.82))
        base.tube([(sx * 0.155, 0.008, -0.03), (sx * 0.155, 0.030, -0.02), (sx * 0.155, 0.030, 0.02), (sx * 0.155, 0.008, 0.03)], 0.0065, IRON, sides=6, up=(1, 0, 0))
    base.skin([[(-0.16, y, 0.012), (0.16, y, 0.012), (0.16, y, -0.012), (-0.16, y, -0.012)] for y in (0.004, 0.012)], IRON)
    c = np.array((0.30, 0.012, 0.0))
    for i in range(7):
        a = i % 2 * math.pi / 2
        p = c + np.array((0.020 * i, 0.002 * (i % 2), 0.010 * math.sin(i * 0.9)))
        ring = [p + np.array((math.cos(t) * 0.0145, math.sin(t) * 0.0085 * math.sin(a), math.sin(t) * 0.0085 * math.cos(a))) for t in np.linspace(0, 2 * math.pi, 9)]
        base.tube(ring, 0.0026, IRON, sides=5, caps=(False, False), up=(0.1, 1, 0.2))
    e = c + np.array((0.145, 0, 0.004))
    base.tube([e + (0, 0.050, 0), e + (0, 0.046, 0), e + (0.004, -0.05, 0)], [0.0105, 0.0070, 0.0045], IRON, sides=6)
    jaws = []
    for sg in (-1, 1):
        j = Shape()
        th = np.linspace(0.0, math.pi, 17)
        arc = np.stack([np.cos(th) * 0.150, np.full(17, 0.0), sg * np.sin(th) * 0.150], 1)
        j.tube(arc, 0.0062, IRON, (1.0, 0.92, 0.88), sides=6, squash=0.7, up=(0, 1, 0))
        for k in range(2, 15):
            p = arc[k]
            j.tube([p, p + (0, 0.017, 0), p + (0, 0.030, 0)], [0.0062, 0.0040, 0.0004], IRON, (1.2, 1.15, 1.1), sides=4, up=(1, 0, 0))
        jaws.append(j)
    return [("Base", base, (0, 0, 0)), ("JawA", jaws[0], (0, 0.022, 0)), ("JawB", jaws[1], (0, 0.022, 0))]


MAKE = {"crown_sword": crown_sword, "longsword": longsword, "kingsblade": lambda: longsword(True), "dawnbreaker": dawnbreaker, "falchion": falchion, "cutlass": cutlass,
        "cinder_edge": cinder_edge, "frostbite": frostbite, "gloomfang": gloomfang, "bow": bow, "arrow": arrow, "snare": snare}


# ---------- Files ----------

def material(name, picture=False):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    if picture:
        nt = m.node_tree
        p = nt.nodes["Principled BSDF"]
        tex = {}
        for k, space in (("albedo", "sRGB"), ("normal", "Non-Color"), ("orm", "Non-Color"), ("glow", "sRGB")):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(OUT + "weapons_%s.png" % k)
            t.image.colorspace_settings.name = space
            tex[k] = t
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Color"
        mul = nt.nodes.new("ShaderNodeMix")
        mul.data_type = "RGBA"
        mul.blend_type = "MULTIPLY"
        mul.inputs["Factor"].default_value = 1.0
        nt.links.new(tex["albedo"].outputs["Color"], mul.inputs["A"])
        nt.links.new(vc.outputs["Color"], mul.inputs["B"])
        nt.links.new(mul.outputs["Result"], p.inputs["Base Color"])
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(tex["orm"].outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], p.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], p.inputs["Metallic"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tex["normal"].outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
        if name == "Accent":
            p.inputs["Emission Color"].default_value = (1.0, 0.62, 0.2, 1)
            p.inputs["Emission Strength"].default_value = 2.5
        else:
            nt.links.new(tex["glow"].outputs["Color"], p.inputs["Emission Color"])
            p.inputs["Emission Strength"].default_value = 3.0
    return m


def to_object(name, s, at=(0, 0, 0), picture=False):
    V = np.array(s.v)
    me = bpy.data.meshes.new(name)
    me.from_pydata([(x, -z, y) for x, y, z in V], [], s.f)
    uv = me.uv_layers.new(name="UVMap")
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    i = 0
    for fu, fc in zip(s.uv, s.c):
        for (a, b), c in zip(fu, fc):
            uv.data[i].uv = (a, b)
            col.data[i].color = (*[min(1.0, q / 1.6) for q in c], 1.0)     # room for tints above one
            i += 1
    me.materials.append(material("Weapon", picture))
    me.materials.append(material("Accent", picture))
    me.polygons.foreach_set("material_index", s.m)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.validate(clean_customdata=False)
    me.set_sharp_from_angle(angle=math.radians(38))
    o = bpy.data.objects.new(name, me)
    o.location = (at[0], -at[2], at[1])
    bpy.context.scene.collection.objects.link(o)
    # every skin faces out
    bpy.context.view_layer.objects.active = o
    for q in bpy.context.selected_objects:
        q.select_set(False)
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return o


def objects(name, picture=False):
    made = MAKE[name]()
    if isinstance(made, Shape):
        made = [(name, made, (0, 0, 0))]
    return [to_object(n, s, at, picture) for n, s, at in made]


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    pic = sys.argv[sys.argv.index("--picture") + 1] if "--picture" in sys.argv else ""
    if pic in args:
        args.remove(pic)
    os.makedirs(OUT, exist_ok=True)
    if not args or not os.path.exists(OUT + "weapons_albedo.png") or "--sheet" in sys.argv:
        sheet()
    names = args or list(MAKE)
    for n in names:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        obs = objects(n)
        tris = sum(len(p.vertices) - 2 for o in obs for p in o.data.polygons)
        for o in obs:
            o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=OUT + n + ".glb", export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
                                  export_materials="EXPORT", export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=True)
        print(n, tris, "triangles", os.path.getsize(OUT + n + ".glb") // 1024, "KB")
    if pic:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        x = 0.0
        for n in names:
            obs = objects(n, True)
            for o in obs:
                if n == "arrow":
                    o.rotation_euler = (math.radians(-90), 0, 0)
                    o.location = (x, 0, 0.4)
                elif n == "snare":
                    o.rotation_euler = (math.radians(55), 0, 0)
                    o.location.x += x + 0.05
                    o.location.z += 0.35
                elif n == "bow":
                    o.rotation_euler = (0, 0, math.radians(70))
                    o.location = (x, 0, 0.45)
                else:
                    o.location.x += x
                    o.rotation_euler = (0, 0, math.radians(14))
            x += 0.24 if n not in ("snare", "arrow") else 0.42
        sc = bpy.context.scene
        w = bpy.data.worlds.new("W")
        sc.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.45, 0.50, 0.58, 1)
        w.node_tree.nodes["Background"].inputs[1].default_value = 0.8
        for rot, e, c in (((0.9, 0.1, 0.5), 3.4, (1, 0.94, 0.85)), ((1.3, 0, -2.4), 1.6, (0.7, 0.8, 1.0))):
            l = bpy.data.lights.new("L", "SUN")
            l.energy = e
            l.color = c
            l.angle = 0.1
            o = bpy.data.objects.new("L", l)
            o.rotation_euler = rot
            sc.collection.objects.link(o)
        cam = bpy.data.cameras.new("C")
        cam.type = "ORTHO"
        cam.ortho_scale = max(x + 0.1, 1.5)
        co = bpy.data.objects.new("C", cam)
        co.location = (x / 2 - 0.12, -4, 0.45)
        co.rotation_euler = (math.pi / 2, 0, 0)
        sc.collection.objects.link(co)
        sc.camera = co
        sc.render.engine = "CYCLES"
        sc.cycles.samples = 24
        sc.cycles.use_denoising = True
        sc.render.resolution_x = 1900
        sc.render.resolution_y = int(1900 * 1.45 / max(x + 0.1, 1.5))
        sc.view_settings.view_transform = "Standard"
        sc.render.image_settings.file_format = "JPEG"
        sc.render.filepath = pic
        bpy.ops.render.render(write_still=True)


main()
