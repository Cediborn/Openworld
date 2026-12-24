"""Small things of Act 1's second half, sculpted in Blender:

  falcon.glb   Maelis's peregrine: Perched (on a fist or a block), and FlyBody, WingL, WingR for
               the air (assets/creatures/birds/, with falcon_albedo.png and falcon_normal.png)
  iron_crown.glb   the crown Lord Odran had made in a hurry: a hammered band, eight points, no
               jewels (assets/weapons/, with its own two pictures)
  scholar_staff.glb   Aldric's staff: a crooked ash stick with a rough grey stone bound to its
               head, as on his sheet (assets/weapons/, with its own two pictures)

How: distance fields, meshed fine, baked on to light models (wild_places.py's tools); the feathers'
colours are painted by where they are on the bird.
Run (Blender's Python module):  python act1_props.py [falcon staff crown]
Author: Claude (NAMAROTH).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import wild_places as W  # noqa: E402
from wild_places import fbm, mix, np, smin, step  # noqa: E402

V = lambda *a: np.array(a, float)


def ell(p, c, r):
    r = np.asarray(r, float)
    q = (p - np.asarray(c, float)) / r
    k0 = np.linalg.norm(q, axis=-1)
    k1 = np.linalg.norm(q / r, axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)


def cap(p, a, b, r0, r1, flat=None, k=1.0):
    """A tapering rod from a to b; flat: an axis along which it is k times as thick."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    t = np.clip(((p - a) @ d) / (d @ d), 0, 1)
    q = p - a - t[..., None] * d
    if flat is not None:
        f = np.asarray(flat, float) / np.linalg.norm(flat)
        q = q + np.outer((q @ f).ravel() * (1 / k - 1), f).reshape(q.shape)
    return np.linalg.norm(q, axis=-1) - (r0 + (r1 - r0) * t)


# ---------- The falcon ----------

def feet(p, ax):
    s = 1e9
    for e in (-1, 1):
        s = np.minimum(s, cap(p, (e * 0.024, 0.075, 0.026), (e * 0.023, 0.012, 0.030), 0.0075, 0.0055))
        for dx, dz in ((-0.012, 0.030), (0.0, 0.036), (0.012, 0.030), (0.0, -0.022)):
            s = smin(s, cap(p, (e * 0.023, 0.010, 0.030), (e * 0.023 + dx, 0.004, 0.030 + dz), 0.0058, 0.0046), 0.004)
            s = np.minimum(s, cap(p, (e * 0.023 + dx, 0.004, 0.030 + dz), (e * 0.023 + dx * 1.15, -0.010, 0.030 + dz * 1.32), 0.0032, 0.0008))
    return s


def head(p, c, fwd):
    """c: the middle of the skull; fwd: which way the beak points (a unit vector); up is y."""
    side = np.cross((0, 1, 0), fwd)
    q = np.stack([(p - c) @ side, (p - c) @ np.cross(fwd, side), (p - c) @ fwd], -1)
    s = smin(ell(q, (0, 0.002, -0.002), (0.0285, 0.030, 0.036)), ell(q, (0, -0.004, 0.020), (0.018, 0.018, 0.020)), 0.014)
    for e in (-1, 1):       # the brow over the eye, that makes it look so cross
        s = smin(s, ell(q, (e * 0.021, 0.013, 0.015), (0.007, 0.0045, 0.016)), 0.007)
        s = np.maximum(s, -ell(q, (e * 0.0285, 0.0045, 0.017), (0.0075, 0.0068, 0.0082)))
        s = np.minimum(s, np.linalg.norm(q - (e * 0.0215, 0.0045, 0.0165), axis=-1) - 0.0068)
    beak = smin(cap(q, (0, 0.001, 0.030), (0, -0.001, 0.045), 0.0098, 0.0072), cap(q, (0, -0.001, 0.045), (0, -0.0125, 0.0525), 0.0066, 0.0012), 0.004)
    return smin(s, beak, 0.005)


def perched(p):
    """Standing, looking to +z, its feet at the origin."""
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    s = smin(ell(p, (0, 0.205, 0.022), (0.060, 0.082, 0.062)), ell(p, (0, 0.140, -0.006), (0.050, 0.070, 0.052)), 0.04)
    s = smin(s, cap(p, (0, 0.235, 0.022), (0, 0.300, 0.030), 0.050, 0.030), 0.03)
    s = smin(s, head(p, V(0, 0.318, 0.036), V(0, 0, 1)), 0.012)
    s = smin(s, cap(q, (0.028, 0.125, 0.014), (0.025, 0.066, 0.026), 0.029, 0.012), 0.02)                 # its trousers
    # The folded wing: shoulder, coverts, and the long feathers crossed over the tail.
    lay = V(1.0, 0.12, 0.30)
    w = smin(ell(q, (0.056, 0.215, 0.008), (0.020, 0.066, 0.052)), cap(q, (0.058, 0.215, -0.004), (0.044, 0.100, -0.052), 0.040, 0.026, lay, 0.34), 0.016)
    w = smin(w, cap(q, (0.048, 0.150, -0.036), (0.016, -0.055, -0.106), 0.024, 0.0095, lay, 0.30), 0.012)
    s = smin(s, w, 0.006)
    s = smin(s, cap(p, (0, 0.110, -0.052), (0, -0.092, -0.118), 0.032, 0.030, (0, 0.30, -1.0), 0.20), 0.012)
    return np.minimum(s, feet(p, None))


def fly_body(p):
    """In the air: along z, its beak at +z, its feet drawn up."""
    s = smin(ell(p, (0, 0, 0.040), (0.050, 0.046, 0.095)), ell(p, (0, 0.004, -0.050), (0.040, 0.036, 0.090)), 0.05)
    s = smin(s, cap(p, (0, 0.004, 0.090), (0, 0.012, 0.142), 0.040, 0.027), 0.03)
    s = smin(s, head(p, V(0, 0.016, 0.160), V(0, 0, 1)), 0.012)
    tail = np.maximum(np.abs(p[..., 1] - 0.002) - 0.006, np.maximum(np.abs(p[..., 0]) - (0.022 + 0.10 * np.clip(-0.10 - p[..., 2], 0, 0.2)), np.maximum(-0.255 - p[..., 2], p[..., 2] + 0.08)))
    s = smin(s, tail, 0.018)
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    return smin(s, cap(q, (0.020, -0.030, -0.030), (0.016, -0.034, -0.100), 0.016, 0.007), 0.012)


def wing(p):
    """The left one (towards +x), from the shoulder at the origin: broad at the arm, then swept back to a point."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    lead = np.interp(x, [-0.02, 0.0, 0.10, 0.17, 0.30, 0.40, 0.475], [0.030, 0.038, 0.066, 0.076, 0.020, -0.058, -0.150])
    trail = np.interp(x, [-0.02, 0.0, 0.10, 0.20, 0.30, 0.40, 0.475], [-0.105, -0.108, -0.104, -0.108, -0.122, -0.140, -0.160])
    steps = np.where((x > 0.16) & (x < 0.47), 0.006 * np.abs(((x * 38) % 1) - 0.5), 0.003 * np.abs(((x * 30) % 1) - 0.5))      # each feather's own tip
    mid, half = (lead + trail) / 2, (lead - trail) / 2
    e = np.clip((z - mid) / np.maximum(half, 1e-3), -1, 1)
    thick = np.interp(x, [0, 0.12, 0.25, 0.475], [0.013, 0.011, 0.0055, 0.0030]) * np.sqrt(np.clip(1 - np.abs(np.clip(e, 0, 1)) ** 2.2, 0.04, 1)) * np.interp(e, [-1, 0.2, 1], [0.30, 1.0, 1.0]) + 0.0012
    curve = 0.016 * np.sin(np.clip(x, 0, 0.47) / 0.47 * np.pi) - 0.10 * np.clip(x - 0.2, 0, 1) ** 2 - 0.10 * (z - 0.02) ** 2
    d = np.abs(y - curve) - thick
    return np.maximum(np.maximum(d, np.maximum(z - lead, trail + steps - z) * 0.8), np.maximum(-0.012 - x, x - 0.478) * 0.9)


SLATE, INK, CREAM, YELLOW = V(0.225, 0.245, 0.275), V(0.035, 0.040, 0.050), V(0.80, 0.72, 0.60), V(0.86, 0.60, 0.10)


def plumage(name, p, n, ao, g, i):
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    f1, f2 = fbm(p, 60, 50, 3), fbm(p, 220, 53, 2)
    if name in ("WingL", "WingR"):
        top = step(-0.2, 0.2, n[:, 1])
        quill = np.abs(((x * 38 + z * 5) % 1) - 0.5)
        bars = step(0.1, 0.5, np.sin((z + 0.12 * x) * 330 + 3 * f1))
        up = mix(SLATE * 0.95, SLATE * 0.42, step(0.17, 0.36, x + 0.2 * np.clip(-z, 0, 1)))
        up = up * (0.86 + 0.22 * step(0.42, 0.5, quill))[:, None] * (1 - 0.18 * bars)[:, None] * (1 + 0.20 * f2)[:, None]
        dn = mix(CREAM * 0.72, V(0.20, 0.19, 0.185), bars * 0.75)
        dn = mix(dn, V(0.16, 0.15, 0.15), step(0.30, 0.44, x) * 0.7)
        return mix(dn, up, top) * (0.55 + 0.45 * ao)[:, None], np.zeros(len(p))
    if name == "Perched":
        c0, fwd, along = V(0, 0.318, 0.036), z, y
        back = step(0.012, -0.014, z - 0.12 * (0.30 - y)) + step(0.036, 0.047, x) * step(0.10, 0.0, z) * step(0.285, 0.26, y)
        back = np.clip(back, 0, 1) * step(0.0, 0.03, y + 0.2)
        hx, hy, hz = x, y - c0[1], z - c0[2]
        chest_run, low = y, step(0.225, 0.19, y)
    else:
        c0 = V(0, 0.016, 0.160)
        back = step(-0.10, 0.25, n[:, 1] + 6 * y)
        hx, hy, hz = x, y - c0[1], z - c0[2]
        chest_run, low = z, step(0.06, 0.03, z)
    # Back and wings: slate, each feather edged a little lighter, barred across.
    scal = np.abs(((along * 70 if name == "Perched" else z * 70) + 0.5 * np.floor(x * 90) + 0.8 * f1) % 1 - 0.5)
    slate = SLATE * (0.80 + 0.32 * step(0.36, 0.5, scal))[:, None] * (1 + 0.22 * f2)[:, None]
    slate = mix(slate, SLATE * 0.42, step(0.075, 0.02, y) * (0.75 if name == "Perched" else 0.0))
    # Breast: cream, dashed above, barred below.
    bar = step(0.25, 0.75, np.sin(chest_run * 760 + 2.2 * f1 + 9 * x)) * low * (0.55 + 0.45 * step(-0.6, 0.4, f1))
    spot = step(0.62, 0.8, np.sin(chest_run * 330 + 3 * f1) * np.sin(x * 420 + 1.5 * f1)) * (1 - low) * 0.55
    front = CREAM * (0.94 + 0.10 * f1)[:, None]
    front = mix(front, V(0.13, 0.115, 0.105), np.clip(bar * 0.85 + spot, 0, 1))
    c = mix(front, slate, back)
    # The tail, in bands with a pale tip.
    if name == "Perched":
        t = step(0.045, 0.02, y) * step(0.034, 0.030, x) * step(-0.045, -0.06, z)
        c = mix(c, mix(SLATE * 0.9, SLATE * 0.30, step(0.0, 0.5, np.sin(y * 260))), t * (1 - step(0.030, 0.034, x)))
        c = mix(c, CREAM * 0.8, step(-0.078, -0.086, y) * t)
    else:
        t = step(-0.12, -0.14, z)
        c = mix(c, mix(SLATE * 0.95, SLATE * 0.35, step(0.0, 0.5, np.sin(z * 260))), t)
        c = mix(c, CREAM * 0.8, step(-0.242, -0.248, z))
    # The hood, its moustache, the white cheek.
    on = step(-0.046, -0.034, hy) * (np.abs(hz) < 0.075) if name == "Perched" else step(-0.040, -0.030, hz)
    cheek = np.clip(step(0.004, -0.004, hy + 0.10 * (hz - 0.0)), 0, 1)
    mous = np.exp(-((hz - 0.014 + 0.18 * hy) / 0.0075) ** 2) * step(-0.034, -0.022, hy) * step(0.010, 0.016, hx)
    hood = np.clip(1 - cheek + mous * 1.2, 0, 1)
    hood = np.maximum(hood, step(-0.010, -0.022, hz) * step(-0.030, -0.012, hy))
    c = mix(c, mix(CREAM * 1.08, INK * (1.25 + 0.5 * f2)[:, None], hood), on)
    # Beak and cere, eye and the yellow round it.
    c = mix(c, YELLOW * 0.85, on * step(0.0335, 0.0350, hz) * step(0.0395, 0.0380, hz) * step(0.0085, 0.0070, hx) * step(-0.0015, 0.0010, hy))
    c = mix(c, mix(V(0.33, 0.38, 0.44), V(0.05, 0.055, 0.07), step(0.041, 0.049, hz)), on * step(0.0370, 0.0385, hz) * step(0.013, 0.011, hx))
    de = np.sqrt((hx - 0.0235) ** 2 + (hy - 0.0045) ** 2 + (hz - 0.0165) ** 2)
    c = mix(c, YELLOW, on * step(0.0118, 0.0100, de))
    c = mix(c, V(0.012, 0.010, 0.010), on * step(0.0088, 0.0076, de))
    # Feet, talons, and the little brass bell on its leg.
    if name == "Perched":
        foot = step(0.062, 0.054, y) * step(-0.005, 0.002, z) * step(0.050, 0.046, x)
        c = mix(c, YELLOW * (0.88 + 0.12 * f1)[:, None], foot)
        c = mix(c, INK, foot * step(-0.0005, -0.004, y))
        c = mix(c, V(0.20, 0.11, 0.06), foot * step(0.036, 0.040, y) * step(0.052, 0.048, y))     # the strap
    return c * (0.42 + 0.58 * ao)[:, None], np.zeros(len(p))


# ---------- Aldric's staff ----------

SPINE = [(-1.10, 0.004, -0.004, 0.0150), (-0.86, -0.006, 0.004, 0.0165), (-0.62, 0.010, 0.002, 0.0180), (-0.38, -0.004, -0.006, 0.0175), (-0.14, 0.008, 0.004, 0.0182),
         (0.08, -0.004, 0.002, 0.0180), (0.26, -0.013, -0.003, 0.0188), (0.40, 0.004, 0.0, 0.0205), (0.475, 0.003, 0.0, 0.0215)]


def staff(p):
    """Along y, held at y = 0; the point on the ground at -1.10."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    S = np.array(SPINE)
    cx, cz, r = (np.interp(y, S[:, 0], S[:, k]) for k in (1, 2, 3))
    a = np.arctan2(z - cz, x - cx)
    for k, (ky, ka, kr) in enumerate(((-0.74, 0.6, 0.006), (-0.47, 2.9, 0.007), (-0.20, -1.2, 0.005), (0.20, 1.6, 0.007), (0.33, -2.2, 0.006))):       # where branches were cut off
        r = r + kr * np.exp(-((y - ky) / 0.016) ** 2) * np.clip(np.cos(a - ka), 0, 1) ** 2
    r = r + 0.0010 * np.sin(5 * a + 9 * y)
    s = np.hypot(x - cx, z - cz) - r
    s = np.maximum(s * 0.85, np.maximum(-1.10 - y, y - 0.50))
    # The stone: a rough point, knapped flat here and there.
    q = p - V(0.003, 0.525, 0)
    st = ell(q, (0, 0, 0), (0.037, 0.066, 0.034))
    for n, d in (((0.8, 0.5, 0.2), 0.036), ((-0.7, 0.6, 0.4), 0.035), ((0.1, 0.55, -0.8), 0.036), ((-0.2, 0.5, 0.85), 0.035), ((0.9, -0.2, -0.3), 0.034), ((-0.9, -0.25, -0.2), 0.034), ((0.3, -0.3, 0.9), 0.031)):
        n = V(*n) / np.linalg.norm(n)
        st = np.maximum(st, q @ n - d)
    st = st + 0.0018 * fbm(p.reshape(-1, 3), 55, 81, 3).reshape(st.shape)
    s = np.minimum(s, st)
    # Leather round it: three turns under the stone, a cross over it, two ends hanging.
    ring = np.hypot(x - 0.003, z)
    for ky, kr in ((0.432, 0.0245), (0.445, 0.0255), (0.458, 0.0265), (0.471, 0.027)):
        s = np.minimum(s, np.hypot(ring - kr, y - ky - 0.004 * np.sin(a + ky * 60)) - 0.0062)
    for sg in (-1, 1):
        w = q[..., 1] + sg * q[..., 0] * 1.15 - 0.004
        s = np.minimum(s, np.hypot(np.maximum(np.abs(st + 0.0005) - 0.0022, 0), np.abs(w) * 0.66 - 0.0) - 0.0036)
    s = np.minimum(s, cap(p, (0.026, 0.44, 0.012), (0.034, 0.36, 0.016), 0.0032, 0.0024))
    s = np.minimum(s, cap(p, (0.024, 0.44, 0.018), (0.028, 0.325, 0.026), 0.0032, 0.0022))
    return s


def staff_paint(name, p, n, ao, g, i):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    a = np.arctan2(z, x)
    grain = fbm(np.stack([np.cos(a) * 1.4, y * 1.1, np.sin(a) * 1.4], 1), 5, 90, 4)
    line = fbm(np.stack([np.cos(a) * 6, y * 1.6, np.sin(a) * 6], 1), 4, 94, 3)
    wood = mix(V(0.215, 0.125, 0.065), V(0.42, 0.275, 0.155), step(-0.45, 0.55, grain + 0.5 * line))
    wood = mix(wood, V(0.52, 0.36, 0.215), np.exp(-(y / 0.10) ** 2) * 0.55)                 # polished where the hand goes
    wood = wood * (1 - 0.45 * step(-0.98, -1.09, y))[:, None]
    q = p - V(0.003, 0.525, 0)
    st = ell(q, (0, 0, 0), (0.037, 0.066, 0.034))
    rock = mix(V(0.23, 0.25, 0.235), V(0.44, 0.45, 0.42), step(-0.4, 0.5, fbm(p, 32, 97, 4)))
    rock = mix(rock, V(0.60, 0.60, 0.56), step(0.35, 0.6, fbm(p, 90, 99, 2)) * 0.5)
    c = mix(wood, rock, step(0.476, 0.480, y))
    w = np.minimum(np.abs(q[:, 1] + q[:, 0] * 1.15 - 0.004), np.abs(q[:, 1] - q[:, 0] * 1.15 - 0.004)) * 0.66
    ring = np.hypot(x - 0.003, z)
    hide = np.clip(step(0.0052, 0.0036, w) * (y > 0.476) + ((y > 0.424) & (y < 0.480) & (ring > 0.0222)) + ((y < 0.44) & (y > 0.31) & (ring > 0.0245) & (x > 0.012)), 0, 1)
    c = mix(c, V(0.21, 0.095, 0.050) * (1 + 0.3 * fbm(p, 60, 101, 2))[:, None], hide)
    return c * (0.40 + 0.60 * ao)[:, None], np.zeros(len(p))


# ---------- The iron crown ----------

def iron_crown(p):
    """Lying on y = 0, about 0.2 across; the tall point to +z."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    a = np.arctan2(x, z)
    r = np.hypot(x, z * 0.94)
    k = a / (2 * np.pi) * 8
    near = np.abs(((k + 0.5) % 1) - 0.5)              # 0 on a point, 0.5 between two
    which = np.floor(k + 0.5) % 8
    tall = np.where(which == 0, 0.064, np.where(which % 2 == 0, 0.050, 0.036))
    top = 0.044 + tall * np.clip(1 - near / 0.33, 0, 1) ** 1.25 - 0.004 * np.clip(near - 0.33, 0, 1)
    top = top + 0.0016 * np.sin(5 * a + 1.0)
    R = 0.0985 + 0.09 * y + 0.0022 * np.sin(3 * a + 0.6) + 0.0010 * np.sin(11 * a)        # not quite round
    s = np.abs(r - R) - 0.0034
    s = np.maximum(s * 0.9, np.maximum(-y, (y - top) * 0.62))
    for h, w in ((0.0055, 0.0030), (0.0385, 0.0026)):          # a rim at the foot, a wire above
        s = smin(s, np.hypot(r - R - 0.0030, y - h) - w, 0.002)
    seam = np.abs(((a - 2.6 + np.pi) % (2 * np.pi)) - np.pi) * R      # where the band overlaps, riveted twice
    s = np.minimum(s, np.maximum(np.abs(r - R - 0.0045) - 0.0030, np.maximum(seam - 0.011, np.maximum(-y, y - 0.040))))
    q = np.minimum(np.abs(((k + 0.5) % 1) - 0.5) * 2 * np.pi / 8 * R, 9)
    s = smin(s, np.sqrt(q ** 2 + (y - 0.022) ** 2 + (r - R - 0.0032) ** 2 * 1.6) - 0.0052, 0.0015)      # a rivet under each point
    return s + 0.0007 * fbm(p.reshape(-1, 3), 70, 111, 2).reshape(s.shape)


def crown_paint(name, p, n, ao, g, i):
    dents = fbm(p, 60, 112, 3)
    c = mix(V(0.105, 0.105, 0.112), V(0.235, 0.235, 0.245), step(-0.5, 0.6, dents + 0.4 * n[:, 1]))
    c = mix(c, V(0.21, 0.10, 0.045), step(0.35, 0.75, fbm(p, 26, 114, 4)) * step(0.05, 0.0, p[:, 1]) * 0.8)
    c = mix(c, V(0.46, 0.46, 0.48), step(0.80, 0.97, ao) * step(0.03, 0.09, p[:, 1]) * 0.6)      # where hands and hats have polished it
    return c * (0.35 + 0.65 * ao)[:, None], np.zeros(len(p))


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")] or ["falcon", "staff", "crown"]
    if "falcon" in want:
        W.OUT = os.path.join(HERE, "../../assets/creatures/birds/")
        W.build("falcon", [
            ("Perched", perched, (-0.10, -0.125, -0.165), (0.10, 0.375, 0.125), 0.0026, 2600, 0),
            ("FlyBody", fly_body, (-0.085, -0.075, -0.275), (0.085, 0.080, 0.235), 0.0026, 1300, 0),
            ("WingL", wing, (-0.02, -0.075, -0.185), (0.49, 0.045, 0.090), 0.0026, 900, 0)], 1024, plumage, 0.05, 0.012, mirrored=())
    if "staff" in want:
        W.OUT = os.path.join(HERE, "../../assets/weapons/")
        W.build("scholar_staff", [("Staff", staff, (-0.065, -1.115, -0.06), (0.065, 0.605, 0.06), 0.0032, 2400, 0)], 1024, staff_paint, 0.04, 0.012)
    if "crown" in want:
        W.OUT = os.path.join(HERE, "../../assets/weapons/")
        W.build("iron_crown", [("Crown", iron_crown, (-0.125, -0.006, -0.128), (0.125, 0.118, 0.128), 0.0016, 2600, 0)], 512, crown_paint, 0.03, 0.006)
