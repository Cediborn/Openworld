"""What people wear on their heads (villagers' "hat", "cap", "chef_hat" and "coif"; game/scripts/
explorer_body.gd, _add_villager_props): felt, wool and linen, sculpted to the head they sit on.

  hats.glb   Felt (a soft felt hat with a band), Cap (a gathered wool cap), Chef (a pleated cook's
             hat), Coif (a linen coif with a frill), in the space of the "Head" bone: +y up, +z the
             face. hats_albedo.png is grey (the outfit's colour dyes it), hats_normal.png the folds.

How: distance fields, meshed fine, baked on to light models (wild_places.py's tools).
Run (Blender's Python module):  python hats.py
Author: Claude (NAMAROTH).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import wild_places as W  # noqa: E402
from wild_places import fbm, mix, np, smin, step  # noqa: E402

V = lambda *a: np.array(a, float)
# Where a hat sits: an ellipse round the brow and the back of the skull, higher in front.
RX, RZ, Z0 = 0.0925, 0.1085, 0.002


def seat(z):
    return 0.131 + 0.05 * (z - Z0)


def polar(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2] - Z0
    a = np.arctan2(x, z)
    r = np.hypot(x, z)
    R = 1 / np.sqrt((np.sin(a) / RX) ** 2 + (np.cos(a) / RZ) ** 2)       # the ellipse, that way
    return x, y, z, a, r, R


def noise(p, f, s, o=3):
    return fbm(p.reshape(-1, 3), f, s, o).reshape(p.shape[:-1])


def felt(p):
    x, y, z, a, r, R = polar(p)
    h = y - seat(z)                                         # over the hatband
    # The crown: tapering, pinched in front, with a crease along the top.
    pinch = 0.016 * np.exp(-((z - 0.062) / 0.036) ** 2) * step(0.035, 0.085, h)
    Rc = R * (1.012 - 0.75 * np.clip(h, 0, 0.12)) - pinch * np.clip(np.abs(np.sin(a)) * 1.6, 0, 1)
    top = 0.112 - 0.024 * np.exp(-(x / 0.020) ** 2) * step(0.10, 0.02, np.abs(z)) + 0.05 * np.clip(-z, -0.05, 0.08) * 0.25 - 0.010 * step(0.04, 0.09, z)
    crown = -smin(-(r - Rc), -(h - top), 0.030)
    crown = np.maximum(crown, -(h + 0.006))
    # The brim: down before and behind, curling up at the sides, a little out of true.
    t = np.clip((r - R) / 0.080, 0, 1.3)
    wide = R + 0.078 + 0.006 * np.sin(2 * a + 0.7) + 0.003 * np.sin(5 * a)
    yb = seat(z) + 0.001 - 0.010 * t ** 1.5 * np.cos(a) ** 2 + 0.021 * t ** 2 * np.sin(a) ** 2 + 0.0035 * np.sin(3 * a + 1.1) * t ** 2
    brim = np.maximum(np.abs(y - yb) * 0.93 - 0.0026, r - wide)
    brim = smin(brim, np.hypot(r - wide, (y - yb) * 0.9) - 0.0036, 0.003)
    brim = np.maximum(brim, R * 0.90 - r)
    s = smin(crown, brim, 0.006)
    # The band, and its knot on the left.
    band = np.maximum(np.abs(r - R * (1.012 - 0.75 * np.clip(h, 0, 0.12)) - 0.0012) - 0.0024, np.abs(h - 0.0165 - 0.002 * np.sin(2 * a)) - 0.0105)
    s = np.minimum(s, band)
    kx, ky, kz = x - RX * 0.985, h - 0.017, z + 0.012
    knot = np.sqrt((kx / 0.55) ** 2 + (ky / 0.95) ** 2 + kz ** 2) * 0.62 - 0.0085
    s = np.minimum(s, knot)
    return s + 0.0010 * noise(p, 26, 5, 3)


def cap(p):
    x, y, z, a, r, R = polar(p)
    h = y - seat(z)
    band = np.maximum(np.abs(r - R * 1.012) - 0.0040, np.abs(h - 0.006) - 0.0125)
    band = band - 0.0012
    # The cloth, gathered into the band, falls over to the left and behind.
    qx, qz = x - 0.016, z + 0.014
    lean = -0.16 * qx + 0.07 * qz + 0.9 * np.clip(qx - 0.06, 0, 1) ** 2 * -2.2
    qy = h - 0.047 - lean
    puff = np.sqrt((qx / 0.121) ** 2 + (qz / 0.131) ** 2)
    k = np.sqrt(puff ** 2 + (qy / np.where(qy > 0, 0.052, 0.034)) ** 2)
    body = (k - 1) * 0.034
    gather = np.exp(-((h - 0.016) / 0.020) ** 2) + 0.35 * np.exp(-((puff - 0.85) / 0.25) ** 2)
    body = body + 0.0034 * np.sin(21 * a + 2.2 * np.sin(2 * a) + 14 * r) * np.clip(gather, 0, 1)
    body = body + 0.0040 * noise(p * V(1, 0.7, 1), 15, 21, 3)
    s = smin(body, band, 0.007)
    return s


def chef(p):
    x, y, z, a, r, R = polar(p)
    h = y - seat(z)
    band = np.maximum(np.abs(r - R * 1.012) - 0.0036, np.abs(h - 0.022) - 0.029) - 0.0010
    # Pleats out of the band, a soft crown that has sunk to one side.
    qx, qz = x - 0.012 - 0.10 * np.clip(h - 0.06, 0, 1), z + 0.10 * np.clip(h - 0.06, 0, 1)
    rr = np.hypot(qx, qz)
    aa = np.arctan2(qx, qz)
    Rp = R * (0.98 + 0.42 * step(0.040, 0.105, h) - 0.10 * step(0.105, 0.135, h))
    pl = np.sin(17 * aa + 0.6 * np.sin(3 * aa))
    Rp = Rp + 0.0050 * pl * step(0.03, 0.06, h) * step(0.15, 0.09, h)
    top = 0.128 - 0.10 * qx + 0.0040 * pl * np.clip(rr / 0.10, 0, 1) - 0.016 * np.exp(-(rr / 0.05) ** 2)
    body = -smin(-(rr - Rp), -(h - top) * 0.92, 0.034)
    body = np.maximum(body, -(h - 0.036))
    body = body + 0.0030 * noise(p, 17, 33, 3)
    return smin(body * 0.8, band, 0.004)


def coif(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    q = np.stack([x, y - 0.108, z + 0.006], -1)
    rad = V(0.1005, 0.121, 0.1165)
    k0 = np.linalg.norm(q / rad, axis=-1)
    k1 = np.linalg.norm(q / rad ** 2, axis=-1)
    e = k0 * (k0 - 1) / np.maximum(k1, 1e-6)
    # Drawn in at the nape, a few folds running back from the brow.
    ang = np.arctan2(x, y - 0.09)
    back = step(-0.02, -0.10, z)
    e = e - 0.0030 * np.sin(15 * ang + 26 * z) * back - 0.0018 * np.sin(9 * ang + 3 * np.sin(20 * z)) * step(0.05, -0.03, z) + 0.0016 * noise(p, 20, 41, 3)
    zf = np.interp(y, [-0.03, 0.0, 0.05, 0.10, 0.15, 0.20, 0.24], [0.004, 0.012, 0.024, 0.040, 0.062, 0.074, 0.078])
    front = (z - zf) * 0.92
    sheet = np.maximum(np.abs(e) - 0.0021, front)
    sheet = np.maximum(sheet, -(y + 0.018 + 0.25 * np.clip(-z, 0, 1)))
    # A frill along the edge, and the hem behind it.
    run = np.where(np.abs(x) > 0.03, y * 1.0, 0.0) * np.sign(x) + x
    wave = np.sin(run * 330)
    frill = np.maximum(np.abs(e - 0.0025 - 0.0036 * wave * np.clip((z - zf) / 0.010, 0, 1)) - 0.0014, np.abs(z - zf - 0.005) - 0.0075)
    frill = np.maximum(frill, -(y + 0.018))
    hem = np.hypot(e - 0.0008, (z - zf + 0.003) * 0.9) - 0.0026
    hem = np.maximum(hem, -(y + 0.016))
    return smin(np.minimum(sheet, frill * 0.8), hem, 0.0015)


def paint(name, p, n, ao, g, i):
    x, y, z, a, r, R = polar(p)
    h = y - seat(z)
    f1, f2 = fbm(p, 60, 51, 3), fbm(p, 190, 53, 2)
    c = 0.80 + 0.07 * f1 + 0.05 * f2
    if name == "Felt":
        rim = step(0.071, 0.077, r - R - 0.006 * np.sin(2 * a + 0.7) - 0.003 * np.sin(5 * a))
        c = c + 0.10 * rim + 0.08 * step(0.085, 0.105, h)                         # worn at the edge and on the crown
        on = np.clip(step(0.0265, 0.0255, np.abs(h - 0.0165) * 2) * step(-0.0008, 0.0006, r - R * (1.012 - 0.75 * np.clip(h, 0, 0.12))), 0, 1)
        knot = (np.abs(x - RX) < 0.012) & (np.abs(h - 0.017) < 0.011) & (np.abs(z + 0.012) < 0.011)
        c = np.where((on > 0.5) & (h < 0.0275) & (h > 0.0055) & (r - R < 0.012) | knot, 0.30 + 0.05 * f2, c)
    elif name == "Cap":
        c = 0.78 + 0.10 * f1 + 0.06 * f2 - 0.10 * step(0.017, 0.013, h) * step(-0.009, -0.006, h)
        c = c + 0.035 * np.sin(p[:, 1] * 2600)                                         # knitted, near enough
    elif name == "Chef":
        c = 0.88 + 0.03 * f1 - 0.05 * step(0.050, 0.053, h) * step(0.057, 0.053, h)
    else:
        c = 0.88 + 0.03 * f1 + 0.02 * np.sin(p[:, 1] * 2400) * np.sin(p[:, 0] * 2400)
    c = np.clip(c, 0.05, 1.0)[:, None] * np.ones(3)
    return c * (0.42 + 0.58 * ao)[:, None], np.zeros(len(p))


if __name__ == "__main__":
    W.OUT = os.path.join(HERE, "../../assets/character/")
    W.build("hats", [
        ("Felt", felt, (-0.200, 0.095, -0.215), (0.200, 0.275, 0.215), 0.0030, 1100, 0),
        ("Cap", cap, (-0.135, 0.095, -0.165), (0.165, 0.245, 0.140), 0.0024, 900, 0),
        ("Chef", chef, (-0.165, 0.110, -0.185), (0.190, 0.300, 0.175), 0.0028, 900, 0),
        ("Coif", coif, (-0.120, -0.035, -0.135), (0.120, 0.245, 0.105), 0.0020, 1500, 0)], 1024, paint, 0.035, 0.010)
