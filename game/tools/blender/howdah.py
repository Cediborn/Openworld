"""The little palace on the Bearer's back (act 3): plinth, one room with a balcony on either side, a terrace with a
gold-domed kiosk and the king's throne in it, a flight of steps down each flank, four chains, and the driver's bit of
carpet on its head. Measured on the user's own sheet (production/qa/reference/act3/bearer.jpg) like the elephant itself
(tools/creatures/bearer/bearer.py), in its coordinates: metres, the ground at 0, the palace over the middle, the head
towards +Y here (-Z in the game).

    python howdah.py [--look]       (bpy; --look renders /tmp/howdah.png with the elephant under it)

Writes game/assets/creatures/howdah.glb (parts: Palace, Palace_inside, Carpet, Link) and game/data/howdah.json (its
colliders, floors and spots; where the chains hang). Its materials are put on by scripts/bearer.gd, by name.
Author: Claude (NAMAROTH).
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import site_kit as K  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
F0, F1, F2 = 11.55, 12.25, 15.10        # the porch, the room, the terrace
HX, HY = 2.30, 2.40                     # the room's half width and half length (outside)
STAIR = dict(x=3.35, w=1.10, y0=-2.75, z0=7.90, y1=2.75, z1=F0)
KY = 0.50                               # the kiosk stands a little forward of the middle
EDGE = STAIR["x"] + STAIR["w"] / 2         # how far out the steps go: far enough for a head to pass the balcony over them


def materials():
    for name, col, scale in (("Ashlar", (0.62, 0.38, 0.30), 3.0), ("Stone", (0.60, 0.38, 0.30), 3.0), ("Trim", (0.66, 0.43, 0.34), 3.0), ("Gold", (0.80, 0.60, 0.25), 2.0),
                             ("Chain", (0.30, 0.22, 0.19), 1.5), ("Carpet", (0.45, 0.10, 0.09), 1.0), ("Cloth", (0.55, 0.36, 0.14), 1.0), ("Dark", (0.10, 0.07, 0.06), 2.0)):
        K.mat(name, None, col, 0.8, scale=scale, metal=1.0 if name == "Gold" else 0.0)


def moulding(S, m, hx, hy, z, prof, cy=0.0):
    """A moulding all round a rectangle: prof = [(how far out, how high)] from below."""
    for (o0, h0), (o1, h1) in zip(prof[:-1], prof[1:]):
        a, b = [(-1, -1), (1, -1), (1, 1), (-1, 1)], []
        for i in range(4):
            (sx, sy), (tx, ty) = a[i], a[(i + 1) % 4]
            p = [(sx * (hx + o0), cy + sy * (hy + o0), z + h0), (tx * (hx + o0), cy + ty * (hy + o0), z + h0), (tx * (hx + o1), cy + ty * (hy + o1), z + h1), (sx * (hx + o1), cy + sy * (hy + o1), z + h1)]
            out = Vector(((sx + tx) / 2, (sy + ty) / 2, 0.0))
            S.face(m, p, hint=out if abs(h1 - h0) > 1e-4 else (0, 0, 1 if o1 < o0 else -1))


def chajja(S, m, hx, hy, z, out, drop, cy=0.0):
    """The sloping stone eave, thin at its edge, on small brackets."""
    moulding(S, m, hx, hy, z, [(0.0, -0.16), (out, -drop - 0.07), (out, -drop), (0.0, 0.06)], cy)
    for sx, sy, n in ((1, 0, hy), (-1, 0, hy), (0, 1, hx), (0, -1, hx)):
        k = max(2, int(n * 2 / 0.62))
        for i in range(k):
            t = -n + 2 * n * (i + 0.5) / k
            c = (sx * (hx + 0.13), cy + t, z - 0.27) if sx else (t, cy + sy * (hy + 0.13), z - 0.27)
            S.box("Trim", c, (0.26, 0.09, 0.22) if sx else (0.09, 0.26, 0.22), collide=False)


def column(S, x, y, z0, z1, r, n=8):
    """A slender pillar: a pot at its foot, a lotus at its head."""
    h = z1 - z0
    S.lathe("Trim", [(r * 1.75, 0), (r * 1.75, 0.10), (r * 1.25, 0.16), (r * 1.55, 0.26), (r * 1.0, 0.40), (r * 0.86, h * 0.60), (r * 0.80, h - 0.34), (r * 1.05, h - 0.30), (r * 0.95, h - 0.24), (r * 1.7, h - 0.08), (r * 1.7, h)], (x, y, z0), segs=n, smooth=True)
    S.collide((x, y, (z0 + z1) / 2), (r * 2.4, r * 2.4, h))


def rail(S, a, b, z, h=0.72, last=True):
    """A parapet of pierced stone between posts. last=False: the next one begins with the post this one ends at."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    L = math.hypot(dx, dy)
    yaw = math.atan2(dy, dx)
    P = lambda t: (a[0] + dx * t, a[1] + dy * t)
    n = max(1, round(L / 1.05))
    for i in range(n + (1 if last else 0)):
        p = P(i / n)
        S.box("Trim", (p[0], p[1], z + h / 2 + 0.03), (0.15, 0.15, h + 0.06), yaw, collide=False)
        S.lathe("Trim", [(0.085, 0), (0.10, 0.05), (0.03, 0.12), (0.0, 0.17)], (p[0], p[1], z + h + 0.06), segs=6)
    for zz, t in ((z + 0.06, 0.12), (z + h - 0.05, 0.10)):
        S.seg("Trim", a, b, zz - t / 2, zz + t / 2, 0.12, collide=False)
    for i in range(n):
        m = max(2, round(L / n / 0.21))
        for k in range(1, m):
            p = P((i + k / m) / n)
            S.box("Stone", (p[0], p[1], z + h / 2), (0.075, 0.07, h - 0.2), yaw, collide=False)
    c = P(0.5)
    S.collide((c[0], c[1], z + h / 2 + 0.05), (L + 0.12, 0.15, h + 0.1), yaw)


def blind_arch(S, x, y, yaw, z, w, h, window=True):
    """A shallow arched panel on a wall, with a little latticed window in it. yaw: the way it looks."""
    n = Vector((math.cos(yaw), math.sin(yaw), 0))
    u = Vector((-n.y, n.x, 0))
    c = Vector((x, y, z))
    k = 9

    def outline(hw, hh, rise):
        pts = [(-hw, 0.0), (hw, 0.0), (hw, hh - rise)]
        for i in range(1, k):
            a = i / k
            f = 1 - 2 * a
            pts.append((hw * f, hh - rise + rise * math.sqrt(max(0.0, 1 - abs(f) ** 1.6)) * (1 - 0.12 * abs(f))))
        return pts + [(-hw, hh - rise)]
    a, b = outline(w / 2, h, w * 0.60), outline(w / 2 - 0.075, h - 0.09, w * 0.60 - 0.05)
    b = [(p, q + (0.075 if q < 0.01 else 0)) for p, q in b]
    A = [c + u * p + n * 0.055 + Vector((0, 0, q)) for p, q in a]
    B = [c + u * p + n * 0.055 + Vector((0, 0, q)) for p, q in b]
    D = [c + u * p + n * 0.004 + Vector((0, 0, q)) for p, q in b]
    A0 = [c + u * p + Vector((0, 0, q)) for p, q in a]
    m = len(a)
    mid = c + Vector((0, 0, h * 0.5))
    for i in range(m):
        j = (i + 1) % m
        S.face("Trim", [A[i], A[j], B[j], B[i]], hint=n)
        S.face("Trim", [B[i], B[j], D[j], D[i]], hint=mid - (B[i] + B[j]) / 2)
        S.face("Trim", [A0[i], A0[j], A[j], A[i]], hint=(A[i] + A[j]) / 2 - mid)
    if window:
        q = c + n * 0.012 + Vector((0, 0, h * 0.42))
        ww, wh = w * 0.21, h * 0.17
        S.face("Dark", [q - u * ww - Vector((0, 0, wh)), q + u * ww - Vector((0, 0, wh)), q + u * ww + Vector((0, 0, wh)), q - u * ww + Vector((0, 0, wh))], hint=n)
        for s in (-1, 1):
            p = q + u * s * (ww + 0.03) + n * 0.03
            S.box("Trim", p, (0.07, 0.06, wh * 2 + 0.12), yaw, collide=False)
            p = q + n * 0.03 + Vector((0, 0, s * (wh + 0.03)))
            S.box("Trim", p, (0.07, ww * 2 + 0.12, 0.06), yaw, collide=False)
        S.box("Stone", q + n * 0.02, (0.03, 0.035, wh * 2), yaw, collide=False)
        S.box("Stone", q + n * 0.02, (0.03, ww * 2, 0.035), yaw, collide=False)


def palace(S):
    S.chunk("Palace")
    # The plinth, sitting astride: its lower part goes down into the back.
    S.box("Ashlar", (0, 0.0, 10.75), (4.70, 4.90, 1.70), collide=False)
    S.collide((0, 0, 10.9), (5.0, 5.0, 1.6))
    moulding(S, "Trim", 2.35, 2.45, 11.42, [(0.0, 0.0), (0.12, 0.05), (0.12, 0.14), (0.30, 0.22), (0.30, 0.30)])
    S.box("Ashlar", (0, 0.0, 11.93), (5.30, 4.90, 0.46), collide=False)
    for s in (-1, 1):                                    # the frieze of small dark openings
        for i in range(9):
            y = -2.0 + 4.0 * i / 8
            S.box("Dark", (s * 2.655, y, 11.93), (0.02, 0.20, 0.27), collide=False)
            S.box("Trim", (s * 2.68, y + 0.25, 11.93), (0.06, 0.10, 0.38), collide=False)
    moulding(S, "Trim", 2.65, 2.45, 12.14, [(0.0, 0.0), (0.22, 0.05), (0.30, 0.05), (0.30, 0.13), (0.0, 0.13)])
    S.slab("Trim", -2.95, -HY - 0.12, 2.95, HY + 0.12, F1, 0.14)
    # The room.
    t, z1 = 0.24, 14.72
    x0, y0 = HX - t / 2, HY - t / 2
    S.wall("Ashlar", (-x0, y0), (x0, y0), F1, z1, t, [dict(at=x0, w=1.30, h=1.62, head=2.12, arch="cusped")])                             # the door, towards the head
    S.wall("Ashlar", (-x0, -y0), (x0, -y0), F1, z1, t)
    for s in (-1, 1):
        S.wall("Ashlar", (s * x0, -y0), (s * x0, y0), F1, z1, t, [dict(at=y0, w=1.25, h=1.62, head=2.12, arch="cusped"), dict(at=y0 - 1.55, w=0.62, h=1.15, sill=0.62, arch="cusped"), dict(at=y0 + 1.55, w=0.62, h=1.15, sill=0.62, arch="cusped")])
    for s in (-1, 1):
        blind_arch(S, s * 1.42, HY, math.pi / 2, F1 + 0.12, 1.05, 2.05)
        blind_arch(S, s * 1.42, -HY, -math.pi / 2, F1 + 0.12, 1.05, 2.05)
        for y in (HY, -HY):
            S.box("Trim", (s * 0.78, y, (F1 + z1) / 2), (0.13, 0.12, z1 - F1), collide=False)
            S.box("Trim", (s * (HX - 0.07), y, (F1 + z1) / 2), (0.16, 0.12, z1 - F1), collide=False)
    blind_arch(S, 0, -HY, -math.pi / 2, F1 + 0.12, 1.25, 2.15, False)
    # A balcony on either side: pillars, arches, a parapet with a way in.
    for s in (-1, 1):
        x = s * 2.80
        ys = [-2.28, -0.80, 0.80, 2.28]
        for y in ys:
            column(S, x, y, F1, z1, 0.10)
        for a, b in zip(ys[:-1], ys[1:]):
            S.arch_panel("Trim", (x, (a + b) / 2), math.pi / 2, b - a - 0.14, 0.15, z1 - 0.78, z1, "cusped")
            rail(S, (x, a + 0.10), (x, b - 0.10), F1, 0.66)
        for y in (-2.28, 2.28):                         # its ends
            S.arch_panel("Trim", (s * 2.55, y), 0.0, 0.42, 0.15, z1 - 0.62, z1, "cusped", 6)
            S.box("Trim", (s * 2.55, y, F1 + 0.33), (0.46, 0.13, 0.66), collide=False)
            S.collide((s * 2.55, y, F1 + 0.5), (0.5, 0.15, 1.0))
        S.box("Trim", (x, 0, z1 + 0.02), (0.26, 4.8, 0.10), collide=False)
    # The terrace: a hole in its floor behind, where the stairs come up.
    well = (-1.25, -HY + 0.26, HX - 0.28, -1.20)
    S.slab("Trim", -2.95, -HY - 0.10, 2.95, HY + 0.10, F2, 0.36, holes=[well], under=None)
    chajja(S, "Trim", 2.95, HY + 0.10, F2 - 0.06, 0.34, 0.12)
    for a, b in (((-2.88, 2.42), (2.88, 2.42)), ((2.88, 2.42), (2.88, -2.42)), ((2.88, -2.42), (-2.88, -2.42)), ((-2.88, -2.42), (-2.88, 2.42))):
        rail(S, a, b, F2, last=False)
    # The kiosk.
    R, z = 1.74, 18.30
    pts = [(R * math.cos(math.pi / 8 + math.pi / 4 * i), KY + R * math.sin(math.pi / 8 + math.pi / 4 * i)) for i in range(8)]
    S.prism("Trim", (0, KY), R + 0.10, F2, F2 + 0.10, 8, collide=False)
    for i in range(8):
        a, b = pts[i], pts[(i + 1) % 8]
        column(S, a[0], a[1], F2 + 0.05, z, 0.105)
        yaw = math.atan2(b[1] - a[1], b[0] - a[0])
        S.arch_panel("Trim", ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2), yaw, math.hypot(b[0] - a[0], b[1] - a[1]) - 0.10, 0.17, z - 0.86, z + 0.02, "cusped")
    S.lathe("Trim", [(R + 0.12, 0.0), (R + 0.12, 0.12), (R + 0.72, 0.06), (R + 0.74, 0.12), (R + 0.20, 0.40), (R + 0.10, 0.42), (R + 0.10, 0.62), (R + 0.20, 0.68), (R + 0.20, 0.76), (R + 0.02, 0.82)], (0, KY, z), segs=8, smooth=False, phase=math.pi / 8)
    S.lathe("Trim", [(R + 0.12, 0.0), (0.0, 0.0)], (0, KY, z), segs=8, smooth=False, phase=math.pi / 8)
    S.lathe("Trim", [(R + 0.02, 0.0), (R + 0.06, 0.05), (R - 0.02, 0.24), (R + 0.06, 0.30), (R + 0.04, 0.42)], (0, KY, z + 0.80), segs=32)
    S.lathe("Trim", [(0.0, 1.35), (0.8, 1.2), (1.5, 0.75), (R - 0.05, 0.0)][::-1], (0, KY, z + 0.02), segs=20, inward=True)
    for i in range(24):                                   # lotus petals round the dome's foot
        a = 2 * math.pi * i / 24
        p = Vector((math.cos(a), math.sin(a), 0))
        q = Vector((-p.y, p.x, 0)) * 0.22
        c = Vector((0, KY, z + 1.18))
        S.face("Gold", [c + p * (R + 0.02) - q, c + p * (R + 0.02) + q, c + p * (R + 0.10) + q * 0.72 + Vector((0, 0, 0.20)), c + p * (R + 0.04) + Vector((0, 0, 0.36)), c + p * (R + 0.10) - q * 0.72 + Vector((0, 0, 0.20))], hint=p)
    prof = [(1.70, 0.0), (1.80, 0.18), (1.83, 0.42), (1.76, 0.70), (1.58, 0.98), (1.30, 1.22), (0.95, 1.42), (0.60, 1.56), (0.36, 1.66)]
    S.lathe("Gold", prof, (0, KY, z + 1.18), segs=40)
    S.lathe("Gold", [(0.52, 0.0), (0.56, 0.05), (0.34, 0.12), (0.16, 0.24), (0.10, 0.34), (0.20, 0.42), (0.22, 0.50), (0.09, 0.60), (0.06, 0.68), (0.13, 0.76), (0.12, 0.84), (0.04, 0.94), (0.025, 1.20), (0.0, 1.42)], (0, KY, z + 2.76), segs=14)
    S.collide((0, KY, z + 1.6), (3.2, 3.2, 1.9))
    S.collide((0, KY, z + 0.2), (4.4, 4.4, 0.4))


def inside(S):
    S.chunk("Palace_inside")
    # Steps along the back wall, up to the terrace.
    w = 0.92
    # (round the corner: four steps along the side, a landing under the window, and the rest along the back)
    x, y, up = -HX + 0.24 + w / 2, -HY + 0.24 + w / 2, 0.60
    S.stairs("Stone", x, y + w / 2 + 0.79, -math.pi / 2, w, F1, F1 + up, run=0.79)
    S.box("Stone", (x, y, F1 + up / 2 - 0.05), (w, w, up + 0.10))
    S.floor(x, y, w, w, F1 + up)
    S.stairs("Stone", x + w / 2, y, 0.0, w, F1 + up, F2, run=2.46)
    pitch, far = math.atan2(F2 - F1 - up, 2.46), 0.60                 # a kerb on the open side, as far as the ceiling lets it
    S.box("Trim", (x + w / 2 + 2.46 * far / 2, y + w / 2 + 0.05, F1 + up + (F2 - F1 - up) * far / 2 + 0.24), (0.10, math.hypot(2.46, F2 - F1 - up) * far, 0.42), -math.pi / 2, pitch)
    S.collide((1.70, -HY + 0.24 + w / 2, F2 - 0.18), (0.75, w, 0.36))
    S.floor(1.70, -HY + 0.24 + w / 2, 0.75, w, F2)
    S.box("Trim", (1.70, -HY + 0.24 + w / 2, F2 - 0.18), (0.75, w, 0.36), collide=False)
    # Where the king sat, and what is left of a cushion.
    y = KY - 0.38
    S.box("Trim", (0, y, F2 + 0.22), (1.30, 1.10, 0.24))
    S.box("Stone", (0, y - 0.02, F2 + 0.47), (1.10, 0.92, 0.26))
    S.box("Cloth", (0, y + 0.04, F2 + 0.64), (0.84, 0.66, 0.10), collide=False)
    k = 9
    hw = 0.52
    top = [(-hw, 0.0), (hw, 0.0), (hw, 0.95)] + [(hw * (1 - 2 * i / k), 0.95 + 0.55 * math.sqrt(max(0, 1 - abs(1 - 2 * i / k) ** 1.5))) for i in range(1, k)] + [(-hw, 0.95)]
    f = [Vector((p, y - 0.42, F2 + 0.55 + q)) for p, q in top]
    b = [q + Vector((0, -0.14, 0)) for q in f]
    S.face("Trim", f, hint=(0, 1, 0))
    S.face("Trim", b, hint=(0, -1, 0))
    for i in range(len(f)):
        j = (i + 1) % len(f)
        S.face("Trim", [f[i], f[j], b[j], b[i]], hint=(f[i] + f[j]) / 2 - Vector((0, y - 0.42, F2 + 1.2)))
    S.collide((0, y - 0.49, F2 + 1.3), (1.04, 0.16, 1.5))
    for s in (-1, 1):
        S.box("Trim", (s * 0.50, y - 0.02, F2 + 0.74), (0.13, 0.80, 0.28))
        S.lathe("Trim", [(0.075, 0), (0.10, 0.05), (0.10, 0.12), (0.0, 0.18)], (s * 0.50, y + 0.36, F2 + 0.88), segs=10)
    # A place in the back of the throne, the size of a fist, where something was.
    S.lathe("Dark", [(0.0, 0.0), (0.10, 0.0)], (0, 0, 0), segs=10)
    c = Vector((0, y - 0.415, F2 + 1.72))
    S.face("Dark", [c + Vector((0.11 * math.cos(a), 0, 0.14 * math.sin(a))) for a in [2 * math.pi * i / 10 for i in range(10)]], hint=(0, 1, 0))
    for i in range(10):
        a = 2 * math.pi * (i + 0.5) / 10
        S.box("Gold", c + Vector((0.135 * math.cos(a), 0.01, 0.165 * math.sin(a))), (0.05, 0.03, 0.05), collide=False)


def flank(S):
    """The porch over the neck, the steps to the door, and the flight down each side."""
    S.chunk("Palace")
    S.slab("Trim", -2.30, 2.45, 2.30, 3.80, F0, 0.34)
    moulding(S, "Trim", 2.30, 0.675, F0 - 0.34, [(-0.5, -0.45), (-0.10, -0.10), (0.0, 0.0)], 3.125)
    n = 4
    for i in range(n):
        S.box("Stone", (0, 2.40 + 0.26 * (n - i) / 2, F0 + (F1 - F0) * (i + 0.5) / n), (1.9 - 0.0 * i, 0.26 * (n - i), (F1 - F0) / n), collide=False)
    a, foot, head = math.atan2(F1 - F0, 0.98), 3.50, HY + 0.12        # (its ramp ends level with the floor of the room)
    S.collide((0, (foot + head) / 2 - 0.05 * math.sin(a), (F0 + F1) / 2 - 0.05 * math.cos(a)), (1.9, math.hypot(0.98, F1 - F0), 0.10), 0.0, -a)
    for s in (-1, 1):
        rail(S, (s * (EDGE - 0.05), 3.74), (s * 0.85, 3.74), F0, 0.62)
    st = STAIR
    run, rise = st["y1"] - st["y0"], st["z1"] - st["z0"]
    n = 18
    for s in (-1, 1):
        x = s * st["x"]
        for i in range(n):
            y = st["y0"] + run * (i + 0.5) / n
            z = st["z0"] + rise * (i + 1) / n
            deep = 0.52
            S.box("Stone", (x, y, z - deep / 2), (st["w"], run / n + 0.004, deep), collide=False)
        # carried on a string of stone against the flank, with brackets under it
        ang = math.atan2(rise, run)
        L = math.hypot(run, rise)
        c = (s * (st["x"] + 2.26) / 2, (st["y0"] + st["y1"]) / 2, (st["z0"] + st["z1"]) / 2 - 0.52)
        S.box("Ashlar", c, (st["x"] - 2.26, L * 0.985, 0.55), 0.0, ang, collide=False)
        for i in range(6):
            t = (i + 0.5) / 6
            S.box("Trim", (s * (st["x"] - 0.30), st["y0"] + run * t, st["z0"] + rise * t - 0.72), (1.16, 0.24, 0.42), 0.0, 0.0, collide=False)
        # the kerb on its open side: worn low, with gaps
        for i in range(7):
            t0, t1 = (i + 0.06) / 7, (i + 0.94) / 7
            if i == (4 if s > 0 else 2):
                continue
            tm = (t0 + t1) / 2
            S.box("Trim", (s * (st["x"] + st["w"] / 2 + 0.03), st["y0"] + run * tm, st["z0"] + rise * tm + 0.20), (0.13, L * (t1 - t0), 0.34), 0.0, ang, collide=False)
        S.collide((x, (st["y0"] + st["y1"]) / 2 + math.sin(ang) * 0.2, (st["z0"] + st["z1"]) / 2 + 0.05 - math.cos(ang) * 0.2), (st["w"], L + 0.2, 0.4), 0.0, ang)
        # its foot: a step that hangs a little lower, broken off
        S.box("Stone", (x, st["y0"] - 0.30, st["z0"] - 0.22), (st["w"], 0.62, 0.46), 0.05 * s, -0.05)
        S.floor(x, st["y0"] - 0.30, st["w"], 0.6, st["z0"])
        # the landing beside the porch
        S.slab("Trim", min(s * 2.30, s * EDGE), 2.72, max(s * 2.30, s * EDGE), 3.80, F0, 0.34)
        rail(S, (s * (EDGE - 0.05), 2.86), (s * (EDGE - 0.05), 3.74), F0, 0.62, False)


def crown():
    """The top of the elephant's own head (Bearer.glb), as a function: how high it is at (x, y)."""
    from mathutils.bvhtree import BVHTree
    had = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(GAME, "assets", "creatures", "Bearer.glb"))
    new = [o for o in bpy.data.objects if o not in had]
    P, F = [], []
    for o in new:
        if o.type == "MESH" and len(o.data.vertices) > 1000:
            F += [[k + len(P) for k in t.vertices] for t in o.data.polygons]
            P += [o.matrix_world @ q.co for q in o.data.vertices]
    for o in new:
        bpy.data.objects.remove(o)
    T = BVHTree.FromPolygons(P, F)

    def z(x, y):
        h = T.ray_cast(Vector((x, y, 14.0)), Vector((0, 0, -1)))
        return h[0].z if h[0] else 9.0
    return z


def carpet(S, top):
    """The driver's seat: a worn bit of carpet behind the crown of its head, a brass post to hold."""
    S.chunk("Carpet")
    n, m = 14, 9
    y0, y1 = 4.12, 5.22

    def P(i, j, up=0.0):
        x = (i / n - 0.5) * 1.90
        y = y0 + (y1 - y0) * j / m
        return (x + 0.02 * math.sin(j * 1.3), y + 0.03 * math.sin(i * 1.1), top(x, y) + 0.045 + 0.012 * math.sin(j * 1.7 + i * 0.9) + up)
    for i in range(n):
        for j in range(m):
            q = [P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)]
            S.face("Carpet", q, hint=(0, 0, 1), smooth=True, uvs=[(i / n, j / m), ((i + 1) / n, j / m), ((i + 1) / n, (j + 1) / m), (i / n, (j + 1) / m)])
    for i in range(n * 3):                                  # its fringe
        for j in (0, m):
            a, b = P(i / 3, j), P((i + 0.55) / 3, j)
            y = a[1] + (-0.10 if j == 0 else 0.10)
            S.face("Cloth", [a, b, (a[0], y, top(a[0], y) + 0.02)], hint=(0, 0, 1))
    S.lathe("Gold", [(0.10, 0.0), (0.11, 0.05), (0.045, 0.10), (0.04, 0.62), (0.075, 0.68), (0.085, 0.76), (0.0, 0.86)], (0, y1 + 0.16, top(0, y1 + 0.16) - 0.03), segs=12)


def link(S):
    """One link of a chain, 0.46 m long, standing in the x-z plane."""
    S.chunk("Link")
    r, a, b, n, k = 0.052, 0.135, 0.225, 18, 7
    ring = []
    for i in range(n):
        t = 2 * math.pi * i / n
        c, s = math.cos(t), math.sin(t)
        p = Vector((abs(c) ** 0.8 * math.copysign(a - r, c), 0, abs(s) ** 0.8 * math.copysign(b - r, s)))
        out = Vector((c / a, 0, s / b)).normalized()
        ring.append([p + (out * math.cos(2 * math.pi * j / k) + Vector((0, 1, 0)) * math.sin(2 * math.pi * j / k)) * r for j in range(k)])
    for i in range(n):
        for j in range(k):
            q = [ring[i][j], ring[(i + 1) % n][j], ring[(i + 1) % n][(j + 1) % k], ring[i][(j + 1) % k]]
            mid = sum(q, Vector()) / 4
            core = sum(ring[i], Vector()) / k
            S.face("Chain", q, hint=mid - core, smooth=True, uvs=[(i / n * 2, j / k), ((i + 1) / n * 2, j / k), ((i + 1) / n * 2, (j + 1) / k), (i / n * 2, (j + 1) / k)])


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    S = K.Site("howdah")
    materials()
    palace(S)
    flank(S)
    inside(S)
    top = crown()
    carpet(S, top)
    link(S)
    S.spot("porch", (0, 3.45, F0))
    S.spot("room", (0, 0.4, F1))
    S.spot("terrace", (0, 2.1, F2))
    S.spot("king", (0, KY - 0.30, F2 + 0.70))
    S.spot("driver", (0, 4.62, top(0, 4.62) + 0.05))
    chains = []
    for s in (-1, 1):
        for y, low in ((1.75, 2.35), (1.22, 3.1)):
            z = STAIR["z0"] + (y - STAIR["y0"]) / (STAIR["y1"] - STAIR["y0"]) * (STAIR["z1"] - STAIR["z0"])
            chains.append(K.Site.g((s * (STAIR["x"] + STAIR["w"] / 2 + 0.16), y, z - 0.15)) + [low])
    # What you stand on up there: the top of its head, and a hand's breadth of it below.
    head = [K.Site.g((x, y, top(x, y))) for x in (-1.0, -0.6, 0.0, 0.6, 1.0) for y in (3.86, 4.1, 4.5, 5.0, 5.5, 6.0, 6.4)]
    st = STAIR
    foot = [K.Site.g((s * st["x"], st["y0"] - 0.3, st["z0"])) for s in (-1, 1)]
    K.export(S, os.path.join(GAME, "assets", "creatures", "howdah.glb"), os.path.join(GAME, "data", "howdah.json"), {"chains": chains, "foot": foot, "crown": head}, weld=True)
    if "--look" in sys.argv:
        look()


def look():
    """With the elephant under it, from three sides."""
    import numpy as np
    d = np.load("/tmp/bearer.npz")
    sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools", "creatures", "crowns"))
    import carve as C
    extra = [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Link"]
    keep = [(o, o.data) for o in extra]
    for o in extra:
        bpy.context.collection.objects.unlink(o)
    meshes = [m for _, m in keep]
    objs = []
    orig = bpy.data.objects.remove

    v = d["v"]
    names = [m.name for m in meshes]
    # (carve.picture clears the scene first: hand it fresh objects)
    class Later(list):
        def __iter__(self):
            for m in meshes:
                yield bpy.data.objects.new(m.name, m)
    for m in meshes:
        m.use_fake_user = True
    v = np.concatenate([v, [[0, 22.0, 0]]])
    C.picture("/tmp/howdah.jpg", v, d["f"], np.concatenate([d["uv"], [[0, 0]]]), d["img"], d["nrm"], d["glo"], views=((-90, 1), (-40, 6), (-6, 4), (150, 14)), samples=8, dist=1.72, res=(620, 800), extra=Later(), strength=1.5)


if __name__ == "__main__":
    main()
