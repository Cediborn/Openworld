"""Zeenat's foundry (act 3): a walled yard beside the bazaar of Kesargarh with a beehive furnace, a pit where the bells
are cast, a great bell on its tripod, a cannon that is waiting for its wheels, and a shelf of goat bells.

    python foundry.py [--look]     (bpy) -> assets/sites/foundry.glb, data/sites/foundry.json

In Blender: the gate looks along -Y, the ground is at 0. Author: Claude (NAMAROTH).
"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import site_kit as K  # noqa: E402
import jharna as J  # noqa: E402
import bazaar as Z  # noqa: E402
import weighing_court as W  # noqa: E402
from howdah import blind_arch  # noqa: E402

GAME = J.GAME
R = random.Random(47)
HX, HY = 9.0, 7.5                       # the yard's half width and depth
FLAMES = []
BELL = [(0.0, 1.0), (0.10, 1.0), (0.13, 0.95), (0.30, 0.92), (0.40, 0.84), (0.44, 0.70), (0.47, 0.42), (0.54, 0.20), (0.66, 0.06), (0.70, 0.0), (0.66, -0.02), (0.60, 0.02)]


def bell(S, x, y, z, s, mat="Brass"):
    """Its mouth at z."""
    S.lathe(mat, [(r * s, h * s) for r, h in BELL], (x, y, z), segs=24)
    S.lathe("Dark", [(0.60 * s, 0.03 * s), (0.42 * s, 0.30 * s), (0.36 * s, 0.70 * s), (0.0, 0.86 * s)], (x, y, z), segs=16, inward=True)
    for h, w in ((0.24, 0.535), (0.60, 0.462)):
        S.lathe(mat, [((w + 0.0) * s, (h - 0.02) * s), ((w + 0.03) * s, h * s), (w * s, (h + 0.02) * s)], (x, y, z), segs=24)
    S.tube("Iron", (x, y, z + 0.5 * s), (x, y, z - 0.06 * s), 0.035 * s, 6)
    S.lathe("Iron", [(0, -0.09 * s), (0.07 * s, -0.04 * s), (0.07 * s, 0.03 * s), (0, 0.08 * s)], (x, y, z), segs=8)
    for q in (0, math.pi / 2):                    # the crown it hangs by
        for k in (-1, 1):
            a = (x + k * 0.10 * s * math.cos(q), y + k * 0.10 * s * math.sin(q), z + 0.98 * s)
            S.tube(mat, a, (x, y, z + 1.20 * s), 0.035 * s, 6)


def walls(S):
    S.chunk("yard")
    H, t = 2.7, 0.45
    S.wall("Mud", (-HX, -HY), (HX, -HY), -0.3, H, t, [{"at": HX - 2.2, "w": 3.0, "h": 2.35, "arch": "pointed"}], arch="pointed")
    for a, b in (((HX, -HY), (HX, HY)), ((HX, HY), (-HX, HY)), ((-HX, HY), (-HX, -HY))):
        S.seg("Mud", a, b, -0.3, H, t)
    for a, b in (((-HX, -HY), (HX, -HY)), ((HX, -HY), (HX, HY)), ((HX, HY), (-HX, HY)), ((-HX, HY), (-HX, -HY))):
        m = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        along = a[1] == b[1]
        S.box("Trim", (*m, H + 0.05), (abs(b[0] - a[0]) + 0.6 if along else 0.62, 0.62 if along else abs(b[1] - a[1]) + 0.6, 0.12), collide=False)
    x = -2.2                                        # the gate: two stout posts and a beam with a bell over it
    for q in (-1, 1):
        S.box("Ashlar", (x + q * 1.85, -HY, 1.6), (0.7, 0.8, 3.8))
        S.box("Trim", (x + q * 1.85, -HY, 3.55), (0.86, 0.96, 0.16), collide=False)
    S.box("Wood", (x, -HY, 3.78), (5.0, 0.30, 0.30))
    bell(S, x, -HY, 2.98, 0.44)
    S.tube("Iron", (x, -HY, 3.50), (x, -HY, 3.72), 0.02, 5)
    for i in range(6):
        for j in range(5):
            S.box("Paving" if (i + j) % 3 else "Stone", (-HX + 3.0 * (i + 0.5), -HY + 3.0 * (j + 0.5), -0.21), (3.0, 3.0, 0.5), faces=["+z"], collide=False)
    S.floor(0, 0, 2 * HX, 2 * HY, 0.04)
    for i, x in enumerate((-6.8, 3.4, 6.6)):
        blind_arch(S, x, -HY - t / 2 - 0.002, -math.pi / 2, 0.4, 1.3, 1.9, window=False)


def furnace(S):
    S.chunk("furnace")
    x, y = 4.6, 3.6
    prof = [(2.35, 0.0), (2.35, 0.55), (2.18, 0.62), (2.14, 1.3), (1.92, 2.2), (1.50, 3.0), (0.98, 3.6), (0.80, 3.8), (0.80, 6.2), (0.94, 6.3), (0.94, 6.6), (0.66, 6.6), (0.60, 6.0)]
    S.lathe("Stone", prof, (x, y, 0), segs=28)
    for z, r in ((0.62, 2.22), (1.72, 2.08), (2.62, 1.76), (3.7, 0.92)):
        S.lathe("Trim", [(r - 0.02, z - 0.07), (r + 0.07, z - 0.05), (r + 0.07, z + 0.05), (r - 0.04, z + 0.07)], (x, y, 0), segs=28)
    for a in (0, math.pi / 4):
        S.collide((x, y, 1.5), (3.7, 3.7, 3.0), a)
    # its mouth, towards the pit: a low arch, and the fire in it
    u = Vector((-0.80, -0.60, 0.0))
    v = Vector((-u.y, u.x, 0.0))
    c = Vector((x, y, 0)) + u * 2.12
    yaw = math.atan2(u.y, u.x)
    S.box("Ashlar", c + u * 0.10 + Vector((0, 0, 0.45)), (0.9, 1.9, 0.9), yaw, collide=True)
    for q in (-1, 1):
        S.box("Ashlar", c + v * q * 0.78 + u * 0.05 + Vector((0, 0, 1.35)), (0.8, 0.40, 0.95), yaw, collide=False)
    S.box("Ashlar", c + u * 0.05 + Vector((0, 0, 1.98)), (0.8, 1.96, 0.36), yaw, collide=False)
    p = c + u * 0.16
    S.face("Coals", [tuple(p + v * a + Vector((0, 0, z))) for a, z in ((-0.58, 0.92), (0.58, 0.92), (0.58, 1.80), (-0.58, 1.80))], hint=tuple(u))
    S.face("Coals", [tuple(c + v * a + u * d + Vector((0, 0, 0.915))) for a, d in ((-0.58, 0.16), (0.58, 0.16), (0.58, 0.40), (-0.58, 0.40))], hint=(0, 0, 1))
    m = c + u * 0.9
    S.spot("fire", (m.x, m.y, 1.35))
    m = c + u * 1.35
    S.spot("at_fire", (m.x, m.y, 0.04))
    S.light((c.x + u.x * 0.8, c.y + u.y * 0.8, 1.6), 9.0)
    for k, (a, z) in enumerate(((-0.34, 0.75), (0.02, 1.0), (0.36, 0.7))):       # flames in it: x, height, z of the game
        q = c + u * 0.24 + v * a
        FLAMES.append([round(q.x, 3), 0.90, round(-q.y, 3), z])
    # the bellows: two boards and a leather between them
    b = c + v * 2.0 + u * 0.25
    for k, (z0, z1) in enumerate(((0.55, 0.60), (0.95, 1.20))):
        S.box("Wood", (b.x, b.y, (z0 + z1) / 2), (1.5, 0.8, 0.06), yaw, 0.0 if k == 0 else 0.0, collide=k == 0)
    S.lathe("dye_sack", [(0.50, 0.58), (0.56, 0.72), (0.44, 0.82), (0.55, 0.92), (0.46, 1.05)], (b.x, b.y, 0), segs=12)
    for q in (-1, 1):
        S.box("Wood", (b.x + v.x * q * 0.32, b.y + v.y * q * 0.32, 0.28), (0.10, 0.10, 0.56), yaw, collide=False)
    # charcoal
    for k in range(26):
        a, d = R.uniform(0, 6.28), 1.0 * math.sqrt(R.random())
        S.box("Dark", (x + 2.6 + 0.6 * d * math.cos(a) * 0.9, y - 2.9 + d * math.sin(a), 0.10 + 0.42 * (1 - d) * R.random()), (0.24, 0.2, 0.18), R.uniform(0, 3), R.uniform(-0.6, 0.6), collide=False)


def pit(S):
    """Where the bells are cast: a ring of stone with sand in it, a mould half dug out."""
    S.chunk("pit")
    x, y = -0.2, 1.5
    S.ring_wall("Ashlar", (x, y), 1.45, 1.80, -0.2, 0.34, segs=28, collide=False)
    S.collide((x, y, 0.17), (3.0, 3.0, 0.34))
    S.collide((x, y, 0.17), (3.0, 3.0, 0.34), math.pi / 4)
    S.disc("Sand", (x, y, 0.22), 1.46, 28)
    S.lathe("Clay", [(0.95, 0.15), (0.90, 0.55), (0.72, 1.0), (0.50, 1.35), (0.26, 1.5), (0.18, 1.75), (0.10, 1.75), (0.0, 1.5)], (x, y, 0), segs=20)
    for z, r in ((0.62, 0.89), (1.05, 0.70)):
        S.lathe("Iron", [(r, z - 0.03), (r + 0.03, z), (r - 0.02, z + 0.04)], (x, y, 0), segs=20)
    # the crane over it
    a = Vector((x + 1.9, y + 1.9, 0))
    S.tube("Wood", tuple(a), (a.x, a.y, 4.3), 0.13, 8)
    S.collide((a.x, a.y, 1.5), (0.35, 0.35, 3.0))
    S.tube("Wood", (a.x + 0.6, a.y + 0.6, 4.0), (x - 0.1, y - 0.1, 4.25), 0.09, 8)
    S.tube("Wood", (a.x, a.y, 2.8), (x + 0.9, y + 0.9, 4.12), 0.06, 6)
    S.tube("Iron", (x, y, 4.2), (x, y, 2.0), 0.018, 5)
    S.lathe("Iron", [(0, 1.86), (0.07, 1.92), (0.05, 2.02), (0, 2.06)], (x, y, 0), segs=8)
    S.spot("pit", (x, y - 2.6, 0.04))


def great_bell(S):
    S.chunk("great_bell")
    x, y = -5.6, 3.4
    top = Vector((x, y, 3.9))
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        f = Vector((x + 1.55 * math.cos(a), y + 1.55 * math.sin(a), 0))
        S.tube("Wood", tuple(f), tuple(f + (top - f) * 1.06), 0.10, 8)
        S.collide((f.x * 0.75 + x * 0.25, f.y * 0.75 + y * 0.25, 0.9), (0.4, 0.4, 1.8), a)
    S.tube("Iron", (x, y, 3.75), (x, y, 3.2), 0.05, 6)
    bell(S, x, y, 1.15, 1.65)
    S.collide((x, y, 2.0), (1.5, 1.5, 1.7))
    S.spot("bell", (x + 0.2, y - 2.3, 0.04))


def cannon(S):
    S.chunk("cannon")
    x, y, z = -6.4, -3.4, 0.85
    L = 3.4
    prof = [(0.0, -0.30), (0.10, -0.26), (0.13, -0.16), (0.07, -0.06), (0.30, 0.0), (0.36, 0.08), (0.36, 0.18), (0.32, 0.24), (0.31, 1.0), (0.35, 1.05), (0.35, 1.15), (0.28, 1.22), (0.25, 2.6), (0.23, 3.1), (0.30, 3.25), (0.30, 3.38), (0.24, 3.42), (0.13, 3.42), (0.12, 2.9), (0.0, 2.9)]
    n = 18
    for (r0, a), (r1, b) in zip(prof, prof[1:]):
        for i in range(n):
            P = lambda r, t, i: (x + r * math.cos(2 * math.pi * i / n), y + t - 0.3, z + r * math.sin(2 * math.pi * i / n))
            m = 2 * math.pi * (i + 0.5) / n
            f = [P(r0, a, i), P(r0, a, i + 1), P(r1, b, i + 1), P(r1, b, i)]
            inner = a > 2.95 and r1 <= 0.13 and b <= a
            S.face("Dark" if inner else "Brass", f, hint=(math.cos(m) * (b - a), r0 - r1, math.sin(m) * (b - a)) if not inner else (-math.cos(m), 1, -math.sin(m)), smooth=True)
    for q in (0.3, 2.0):
        for k in (-1, 1):
            S.box("Wood", (x + k * 0.24, y + q, 0.30), (0.20, 0.36, 0.60), 0.0, 0.0, collide=False)
        S.box("Wood", (x, y + q, 0.10), (1.2, 0.30, 0.20), collide=False)
    S.collide((x, y + L / 2 - 0.3, 0.6), (0.9, L, 1.2))


def shed(S):
    """A roof of cloth along the wall by the gate, a bench under it, and the shelf of small bells."""
    S.chunk("shed")
    y = -HY + 0.25
    for x in (1.2, 4.6, 8.2):
        S.tube("Wood", (x, y + 2.7, 0), (x, y + 2.7, 2.7), 0.06, 7)
        S.collide((x, y + 2.7, 1.0), (0.16, 0.16, 2.0))
    n = 8
    for i in range(n):
        a, b = 1.0 + 7.5 * i / n, 1.0 + 7.5 * (i + 1) / n
        f = lambda t: 2.62 - 0.12 * math.sin(math.pi * t) + 0.0
        S.face("dye_saffron" if i % 2 else "dye_cream", [(a, y + 2.9, 2.66), (b, y + 2.9, 2.66), (b, y + 0.05, 3.05), (a, y + 0.05, 3.05)], hint=(0, 0, 1))
        S.face("dye_saffron" if i % 2 else "dye_cream", [(a, y + 2.9, 2.66), (b, y + 2.9, 2.66), (b, y + 2.94, 2.36), (a, y + 2.94, 2.36)], hint=(0, 1, 0))
    S.box("Wood", (5.0, y + 0.55, 0.82), (5.6, 0.75, 0.08))
    for x in (2.5, 5.0, 7.5):
        S.box("Wood", (x, y + 0.55, 0.40), (0.10, 0.65, 0.80), collide=False)
    S.collide((5.0, y + 0.55, 0.4), (5.6, 0.7, 0.8))
    for z in (1.45, 1.95):
        S.box("Wood", (5.0, y + 0.22, z), (5.6, 0.34, 0.05), collide=False)
        for i in range(13):
            s = R.uniform(0.15, 0.24)
            bell(S, 2.45 + i * 0.425, y + 0.22, z + 0.03, s)
    for i in range(4):
        bell(S, 2.7 + i * 0.75, y + 0.55, 0.87, R.uniform(0.28, 0.42), "Brass" if i % 3 else "Clay")
    # hammer, tongs, a crucible
    S.lathe("Clay", [(0, 0), (0.12, 0.0), (0.17, 0.16), (0.18, 0.30), (0.15, 0.30), (0.13, 0.12), (0, 0.08)], (6.4, y + 0.55, 0.86), segs=12)
    S.tube("Wood", (7.0, y + 0.35, 0.90), (7.35, y + 0.75, 0.90), 0.018, 5)
    S.box("Iron", (7.36, y + 0.77, 0.92), (0.10, 0.20, 0.09), 0.86, collide=False)
    S.spot("bench", (5.0, y + 1.6, 0.04))
    # an anvil on a stump
    x, y = 1.4, -2.2
    S.lathe("Wood", [(0.30, 0), (0.27, 0.55), (0.0, 0.55)], (x, y, 0), segs=12)
    S.box("Iron", (x, y, 0.62), (0.24, 0.30, 0.14), 0.4, collide=False)
    S.box("Iron", (x, y, 0.76), (0.20, 0.62, 0.16), 0.4, collide=False)
    S.collide((x, y, 0.42), (0.55, 0.55, 0.84))
    for i in range(3):
        J.jar(S, 8.2, -1.0 + i * 0.7, 0.04, R.uniform(0.9, 1.3))


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    W.materials()
    S = Z.Bazaar("foundry")
    walls(S)
    furnace(S)
    pit(S)
    great_bell(S)
    cannon(S)
    shed(S)
    S.spot("gate_out", (-2.2, -HY - 2.5, 0.0))
    S.spot("gate_in", (-2.2, -HY + 2.0, 0.04))
    K.export(S, os.path.join(GAME, "assets", "sites", "foundry.glb"), os.path.join(GAME, "data", "sites", "foundry.json"), {"size": [22.0, 19.0], "flames": FLAMES, "dress": "sandstone", "lamp": 3.0}, weld=True, after=Z.paint)
    if "--look" in sys.argv:
        sc = bpy.context.scene
        sc.render.engine = "BLENDER_WORKBENCH"
        sc.display.shading.light = "STUDIO"
        sc.display.shading.color_type = "VERTEX"
        sc.display.shading.show_shadows = True
        sc.render.resolution_x, sc.render.resolution_y = 1000, 560
        cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
        sc.collection.objects.link(cam)
        sc.camera = cam
        for name, p, q, lens in (("in", (-3.6, -8.6, 2.0), (1.5, 2, 1.6), 20), ("above", (-15, -17, 13), (0, 0, 0.5), 30)):
            cam.location = p
            cam.rotation_euler = (Vector(q) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
            cam.data.lens = lens
            sc.render.filepath = "/tmp/foundry_%s.png" % name
            bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
