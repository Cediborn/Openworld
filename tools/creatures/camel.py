"""The camels of act 3: a caravan's, loaded, two of them on their feet and one lying down with its legs folded under it.
Sculpted by formula (sdf_model.py): they are met as gold, so light and dark in the corners is all the paint they need;
in their own colours (sand, wool, dyed sacks) the same models can stand in the bazaar.

    ~/bpyenv/bin/python tools/creatures/camel.py [--look]    -> game/assets/statues/camel_{stand,look,lie}.glb

-Z is forward. Author: Claude (NAMAROTH).
"""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sdf_model import Model, cone, ell, eye, fbm, mirror, write_static_glb  # noqa: E402

OUT = os.path.join(HERE, "..", "..", "game", "assets", "statues")
SAND, PALE, WOOL, DARK = (0.56, 0.40, 0.25), (0.68, 0.53, 0.36), (0.36, 0.23, 0.14), (0.10, 0.07, 0.05)
SACK, RED, BLUE, WOOD, ROPE = (0.52, 0.40, 0.24), (0.42, 0.07, 0.05), (0.08, 0.14, 0.27), (0.24, 0.15, 0.09), (0.60, 0.48, 0.30)


def head(n, turn=0.0):
    """n: where the skull sits; turn: how far it looks round (radians, to its left)."""
    s, c = np.sin(turn), np.cos(turn)
    P = lambda x, y, z: (n[0] + x * c + z * s, n[1] + y, n[2] - x * s + z * c)
    out = [ell(P(0, 0.02, 0.0), (0.098, 0.100, 0.135), "B", SAND, 0.03),
           ell(P(0, 0.075, 0.06), (0.080, 0.065, 0.085), "B", WOOL, 0.03, fur=0.010),
           cone(P(0, 0.0, -0.06), P(0, -0.115, -0.36), 0.083, 0.054, "B", SAND, 0.03),
           cone(P(0, -0.075, -0.02), P(0, -0.180, -0.31), 0.058, 0.032, "B", PALE, 0.02),
           ell(P(0, -0.105, -0.33), (0.054, 0.040, 0.062), "B", PALE, 0.02)]
    for q in (-1, 1):
        out += [ell(P(0.024 * q, -0.142, -0.385), (0.026, 0.034, 0.030), "B", PALE, 0.008),       # the split lip
                ell(P(0.030 * q, -0.088, -0.383), (0.010, 0.006, 0.020), "B", DARK, 0.006),
                ell(P(0.070 * q, 0.062, -0.075), (0.036, 0.022, 0.052), "B", SAND, 0.015),          # brow
                ell(P(0.070 * q, -0.045, -0.095), (0.026, 0.024, 0.060), "B", SAND, 0.02),
                cone(P(0.062 * q, 0.085, 0.050), P(0.108 * q, 0.150, 0.085), 0.026, 0.010, "B", SAND, 0.012)]
        out += [ell(P(0.077 * q, 0.022, -0.092), (0.021, 0.021, 0.023), "B", DARK, 0.004, gloss=1.0),
                ell(P(0.080 * q, 0.036, -0.092), (0.026, 0.010, 0.030), "B", WOOL, 0.004)]           # lashes
        # a halter
        out += [cone(P(0.088 * q, -0.035, -0.13), P(0.070 * q, -0.095, -0.21), 0.011, 0.011, "B", RED, 0.003),
                cone(P(0.088 * q, -0.035, -0.13), P(0.098 * q, 0.06, 0.03), 0.011, 0.011, "B", RED, 0.003)]
    out += [cone(P(-0.074, -0.10, -0.215), P(0.074, -0.10, -0.215), 0.072, 0.072, "B", RED, 0.002)] if False else []
    for k in range(3):
        out.append(ell(P(-0.06 + 0.06 * k, -0.245 - 0.03 * (k == 1), 0.0), (0.017, 0.045, 0.017), "B", (RED, BLUE, RED)[k], 0.004))
    return out


def neck(pts, radii):
    out = []
    for i in range(len(pts) - 1):
        out.append(cone(pts[i], pts[i + 1], radii[i], radii[i + 1], "B", SAND, 0.07))
        m = [(a + b) / 2 for a, b in zip(pts[i], pts[i + 1])]
        out.append(ell((m[0], m[1] - radii[i] * 0.55, m[2] + 0.02), (radii[i] * 0.45, radii[i] * 0.70, radii[i] * 0.9), "B", WOOL, 0.05, fur=0.022))
    return out


def body(y):
    """y: how far the whole trunk is let down."""
    P = lambda x, h, z: (x, h - y, z)
    return [ell(P(0, 1.42, 0.02), (0.33, 0.40, 0.64), "B", SAND, 0.10), ell(P(0, 1.40, -0.48), (0.25, 0.41, 0.36), "B", SAND, 0.10),
            ell(P(0, 1.50, 0.58), (0.235, 0.29, 0.34), "B", SAND, 0.10), ell(P(0, 1.03, -0.50), (0.12, 0.10, 0.13), "B", DARK, 0.04),
            ell(P(0, 1.84, 0.06), (0.15, 0.31, 0.33), "B", SAND, 0.12), ell(P(0, 2.08, 0.07), (0.10, 0.12, 0.17), "B", WOOL, 0.06, fur=0.030),
            ell(P(0, 1.70, -0.52), (0.10, 0.12, 0.22), "B", WOOL, 0.08, fur=0.020)]


def load(y, rolled=True):
    P = lambda x, h, z: (x, h - y, z)
    side = [ell(P(0.50, 1.40, 0.12), (0.19, 0.33, 0.40), "B", SACK, 0.015), ell(P(0.50, 1.62, 0.12), (0.14, 0.12, 0.33), "B", SACK, 0.03),
            cone(P(0.20, 1.86, -0.24), P(0.42, 1.62, -0.24), 0.030, 0.030, "B", WOOD, 0.004), cone(P(0.20, 1.86, 0.42), P(0.42, 1.62, 0.42), 0.030, 0.030, "B", WOOD, 0.004),
            cone(P(0.40, 1.66, -0.36), P(0.40, 1.66, 0.54), 0.028, 0.028, "B", WOOD, 0.004),
            ell(P(0.335, 1.35, 0.10), (0.05, 0.42, 0.56), "B", RED, 0.01)]
    for z in (-0.10, 0.12, 0.34):                 # ropes round the sacks
        for a, b in (((0.40, 1.72), (0.62, 1.66)), ((0.62, 1.66), (0.70, 1.40)), ((0.70, 1.40), (0.60, 1.10))):
            side.append(cone(P(a[0], a[1], z), P(b[0], b[1], z), 0.013, 0.013, "B", ROPE, 0.003))
    for k in range(7):                            # the fringe of the blanket
        side.append(cone(P(0.37, 0.98, -0.36 + 0.15 * k), P(0.375, 0.86, -0.36 + 0.15 * k), 0.020, 0.012, "B", (RED, BLUE, SACK)[k % 3], 0.004))
    out = mirror(side)
    if rolled:
        out += [cone(P(-0.60, 1.90, 0.52), P(0.60, 1.90, 0.52), 0.125, 0.125, "B", BLUE, 0.006), ell(P(-0.61, 1.90, 0.52), (0.03, 0.09, 0.09), "B", RED, 0.004), ell(P(0.61, 1.90, 0.52), (0.03, 0.09, 0.09), "B", RED, 0.004)]
        for x in (-0.36, 0.0, 0.36):
            out.append(cone(P(x, 1.90, 0.515), P(x + 0.03, 1.90, 0.52), 0.134, 0.134, "B", ROPE, 0.002))
    return out


def standing(front, hind, tail=0.0):
    """front, hind: [(knee, foot) z offsets left, right]: the step they were in."""
    out = []
    for q, (k, f) in zip((-1, 1), front):
        up = 0.16 * max(0.0, -k - 0.10)
        out += [cone((0.19 * q, 1.34, -0.46), (0.20 * q, 1.04, -0.42), 0.135, 0.092, "B", SAND, 0.06), cone((0.20 * q, 1.04, -0.42), (0.18 * q, 0.64 + up, -0.45 + k), 0.088, 0.060, "B", SAND, 0.03),
                ell((0.18 * q, 0.64 + up, -0.475 + k), (0.066, 0.085, 0.060), "B", WOOL, 0.02), cone((0.18 * q, 0.62 + up, -0.45 + k), (0.18 * q, 0.15 + up, -0.45 + f), 0.050, 0.040, "B", SAND, 0.02),
                ell((0.18 * q, 0.14 + up, -0.455 + f), (0.052, 0.050, 0.055), "B", SAND, 0.02)]
        out += foot(0.18 * q, up, -0.49 + f)
    for q, (k, f) in zip((-1, 1), hind):
        out += [cone((0.16 * q, 1.46, 0.62), (0.19 * q, 1.06, 0.52 + k * 0.5), 0.180, 0.110, "B", SAND, 0.07), cone((0.19 * q, 1.06, 0.52 + k * 0.5), (0.17 * q, 0.68, 0.80 + k), 0.098, 0.052, "B", SAND, 0.03),
                ell((0.17 * q, 0.70, 0.83 + k), (0.045, 0.075, 0.048), "B", SAND, 0.02), cone((0.17 * q, 0.68, 0.80 + k), (0.17 * q, 0.15, 0.72 + f), 0.050, 0.038, "B", SAND, 0.02),
                ell((0.17 * q, 0.14, 0.715 + f), (0.050, 0.050, 0.055), "B", SAND, 0.02)]
        out += foot(0.17 * q, 0.0, 0.68 + f)
    out += [cone((0, 1.52, 0.90), (0.05 + tail, 1.18, 1.03), 0.036, 0.022, "B", SAND, 0.03), cone((0.05 + tail, 1.18, 1.03), (0.08 + tail, 0.94, 1.00), 0.026, 0.034, "B", WOOL, 0.02, fur=0.018)]
    return out


def foot(x, y, z):
    out = [ell((x, y + 0.050, z), (0.092, 0.050, 0.120), "B", SAND, 0.02)]
    for q in (-1, 1):
        out += [ell((x + 0.040 * q, y + 0.042, z - 0.085), (0.044, 0.040, 0.070), "B", SAND, 0.008), ell((x + 0.040 * q, y + 0.045, z - 0.150), (0.022, 0.020, 0.018), "B", DARK, 0.004)]
    return out


def lying():
    y = 0.92
    side = [cone((0.22, 0.46, -0.44), (0.27, 0.13, -0.86), 0.115, 0.080, "B", SAND, 0.05), ell((0.27, 0.10, -0.90), (0.085, 0.080, 0.085), "B", WOOL, 0.03),
            cone((0.29, 0.09, -0.86), (0.30, 0.075, -0.34), 0.060, 0.046, "B", SAND, 0.02), ell((0.30, 0.06, -0.24), (0.080, 0.050, 0.120), "B", SAND, 0.02),
            cone((0.20, 0.52, 0.56), (0.34, 0.24, 0.12), 0.180, 0.105, "B", SAND, 0.06), cone((0.34, 0.22, 0.12), (0.36, 0.10, 0.78), 0.090, 0.056, "B", SAND, 0.03),
            ell((0.35, 0.10, 0.80), (0.060, 0.070, 0.070), "B", SAND, 0.02), cone((0.37, 0.08, 0.76), (0.38, 0.06, 0.28), 0.048, 0.042, "B", SAND, 0.02), ell((0.38, 0.052, 0.20), (0.078, 0.046, 0.115), "B", SAND, 0.02)]
    return mirror(side) + [cone((0, 0.60, 0.90), (0.14, 0.12, 1.06), 0.036, 0.030, "B", SAND, 0.03), ell((0.17, 0.06, 1.10), (0.06, 0.045, 0.09), "B", WOOL, 0.02, fur=0.016)]


def paint(v, n, pd, c):
    """Hollows darker than what stands out; wool in tufts; the legs dusty."""
    m = 0.80 + 0.42 * fbm(v, 14, 3, 5) * 1.0
    m *= 0.86 + 0.28 * fbm(v, 60, 2, 9)
    m *= np.clip(0.72 + 0.34 * (n[:, 1] * 0.5 + 0.5), 0, 1.1)
    return c * m[:, None]


def main():
    os.makedirs(OUT, exist_ok=True)
    N = [(0, 1.42, -0.72), (0, 1.16, -1.04), (0, 1.26, -1.36), (0, 1.66, -1.56), (0, 2.06, -1.60)]
    K = [0.20, 0.150, 0.120, 0.100, 0.088]
    n2 = [(0, 1.42, -0.72), (0.04, 1.18, -1.05), (0.14, 1.30, -1.36), (0.28, 1.70, -1.48), (0.36, 2.06, -1.46)]
    n3 = [(0, 0.52, -0.72), (0, 0.34, -1.08), (-0.03, 0.52, -1.38), (-0.09, 0.95, -1.52), (-0.13, 1.32, -1.54)]
    poses = {
        "stand": body(0) + load(0) + neck(N, K) + head((0, 2.13, -1.64)) + standing([(-0.20, -0.10), (0.05, 0.13)], [(0.08, 0.14), (-0.10, -0.20)]),
        "look": body(0) + load(0, False) + neck(n2, K) + head((0.385, 2.13, -1.47), -1.05) + standing([(0.0, 0.03), (0.02, 0.0)], [(0.03, 0.04), (-0.05, -0.06)], 0.10),
        "lie": body(0.92) + load(0.92) + neck(n3, K) + head((-0.14, 1.39, -1.58), 0.35) + lying(),
    }
    for name, parts in poses.items():
        m = Model("Camel_" + name, [("B", None, (0, 0, 0))], parts, voxel=0.0125, tris=15000, fur_freq=46, seed=4)
        v, f = m.mesh()
        n = m.normals(v)
        pd = m.part_distances(v)
        m.color_fn = paint
        c, _ = m.colors(v, n, pd, f)
        write_static_glb(os.path.join(OUT, "camel_%s.glb" % name), "Camel_" + name, v, n, c, f)
        print(name, len(v), "points", len(f), "triangles", v.min(0).round(2), v.max(0).round(2))
        if "--look" in sys.argv:
            np.savez("/tmp/camel_%s.npz" % name, v=v, n=n, c=c, f=f)


if __name__ == "__main__":
    main()
