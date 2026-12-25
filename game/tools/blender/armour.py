"""Armour the hero can wear, and the Oathless who wear nothing else.

Plates are built round the game's own bodies: every piece is a sheet of rows and columns
wrapped about a limb, standing a little off whatever clothes are there (measured by casting
rays at the body, man and woman each), then shaped: ridges, flutes, lames, flared edges,
rolled rims, rivets. The Crownsguard set follows the user's own sheet, production/qa/
reference/characters/Empty Knight Armour.jpg.

Sets (each piece is its own skinned mesh, named <Set>_<Slot>_<part>):
  Watch   head, chest, hands, legs   Brickton's watch: kettle hat, quilted coat, iron at the
                                     shoulders, splints on the forearms and shins
  Crown   head, chest, hands, legs   the Crownsguard: bascinet, mail, plate, red surcoat
  Hunt    head, chest, hands, legs   wolf-fur mantle and hood of a hunter of the Brickton Wood

Textures are painted per set from the pieces' own measurements (metres, so rivets and
weave are true to size): <set>_albedo.png (clean), <set>_normal.png, and <set>_mask.png:
red = where rust and dirt gather, green = the trim that is gilded by upgrades,
blue = metal, alpha = shine.

Run (Blender's Python module):  python armour_paint.py [Crown Watch Hunt]
Writes game/assets/armour/. Author: Claude (NAMAROTH).
"""
import logging
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

logging.disable(logging.INFO)
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "..", "..", "tools", "creatures", "crowns"))
CHAR = os.path.join(HERE, "..", "..", "assets", "character")
OUT = os.path.join(HERE, "..", "..", "assets", "armour")
SIZE = 1024
BODY = {"male": "Superhero_Male_FullBody.gltf", "female": "Superhero_Female_FullBody.gltf"}
KIT = {"male": "kit/outfits/Male_Ranger.gltf", "female": "kit/outfits/Female_Ranger.gltf"}
STEEL, TRIM, CLOTH, LEATHER, MAIL, QUILT, FUR, IRON, VOID, LIGHT = range(10)
TAU = 2 * math.pi


def step(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def gauss(x, w):
    return np.exp(-(np.asarray(x, float) / w) ** 2)


# ---------------------------------------------------------------- the bodies

class Body:
    """A clothed body in its rest pose (Blender's axes: front is -Y, up is +Z)."""

    def __init__(self, sex):
        self.sex = sex
        bpy.ops.wm.read_factory_settings(use_empty=True)
        V, F, W = [], [], []
        bare = []                               # faces of everything but the boots (greaves are worn instead)
        self.first = 0                          # how many of the points are the naked body's
        for f in (BODY[sex], KIT[sex]):
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=os.path.join(CHAR, f))
            for o in [o for o in bpy.data.objects if o not in before and o.type == "MESH"]:
                if o.name.startswith(("Ico", "Eye")) or any(k in o.name for k in ("Hood", "Pauldron", "Bracer", "Belt")):
                    continue
                n = len(V)
                V += [o.matrix_world @ v.co for v in o.data.vertices]
                own = [[i + n for i in p.vertices] for p in o.data.polygons]
                F += own
                if not any(k in o.name for k in ("Feet", "Boots")):
                    bare += own
                if f == BODY[sex]:
                    self.skin_faces = own
                    self.normals = np.array([o.matrix_world.to_3x3() @ v.normal for v in o.data.vertices])
                    self.first = len(V)
                gn = [g.name for g in o.vertex_groups]
                for v in o.data.vertices:
                    W.append({gn[g.group]: g.weight for g in v.groups if g.weight > 0.01})
        self.arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
        self.bones = [b.name for b in self.arm.data.bones]
        self.joint = {b.name: np.array(self.arm.matrix_world @ b.head_local) for b in self.arm.data.bones}
        self.V = np.array(V)
        self.W = W
        self.tree = self.full = BVHTree.FromPolygons(V, F)
        self.bare = BVHTree.FromPolygons(V, bare)
        from scipy.spatial import cKDTree
        self.near = cKDTree(self.V)

    def reach(self, o, d, far):
        """How far from o the clothes go out in direction d (0 if there is nothing)."""
        o, d = Vector(o), Vector(d)
        h = self.tree.ray_cast(o + d * far, -d, far)
        return far - h[3] if h[0] is not None else 0.0

    def weights(self, P, k=5, only=None):
        """Bone weights at points: what the nearest skin moves with."""
        d, i = self.near.query(P, k=k)
        out = []
        for dd, ii in zip(d, i):
            w = {}
            for a, b in zip(dd, ii):
                for n, x in self.W[b].items():
                    if only is None or n in only:
                        w[n] = w.get(n, 0) + x / (a + 0.004)
            s = sum(w.values()) or 1.0
            out.append({n: x / s for n, x in w.items() if x / s > 0.03} or {(only or ["pelvis"])[0]: 1.0})
        return out


# ---------------------------------------------------------------- pieces

class Piece:
    """A sheet of (rows, columns) points with what it is made of and which bones carry it."""

    def __init__(self, name, P, mat, weights, closed=False, lift=None, mats=None, shine=0.6, trim=0.0, rust=0.5, dim=None, flip=False, share=None):
        self.name, self.P, self.mat, self.w, self.closed = name, np.asarray(P, float), mat, weights, closed
        self.lift = lift                       # extra height painted in the normal map: f(u metres, v metres, U 0..1, V 0..1)
        self.mats = mats                       # f(U, V) -> material per texel, or None
        self.shine, self.trim, self.rust = shine, trim, rust
        self.flip = flip
        self.share = share                     # painted from another piece's patch (left and right)
        self.colour = None                     # f(P, U, V) -> rgb, or None for the material's own
        self.holes = None                      # f(row, column) -> True where the sheet is cut open
        self.dim = dim


def frame(a, b, up):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ax = (b - a) / np.linalg.norm(b - a)
    e1 = np.asarray(up, float) - ax * (np.asarray(up, float) @ ax)
    e1 /= np.linalg.norm(e1)
    return ax, e1, np.cross(ax, e1)


def wrap(body, a, b, up, arc, rows, cols, clear, shape=None, far=0.3, clamp=None, least=0.0, blur=(1.2, 1.6), centre=0.0, squash=None):
    """A sheet round the line a -> b. arc: degrees covered, the middle facing `up`; clear: metres
    off the clothes; shape(U -1..1 across, V 0..1 along) -> extra metres out. Returns (rows, cols, 3)."""
    from scipy.ndimage import gaussian_filter, maximum_filter
    ax, e1, e2 = frame(a, b, up)
    a, b = np.asarray(a, float), np.asarray(b, float)
    closed = arc >= 360
    U = np.linspace(-1, 1, cols + (1 if closed else 0))[:cols] if closed else np.linspace(-1, 1, cols)
    V = np.linspace(0, 1, rows)
    R = np.zeros((rows, cols))
    for i, v in enumerate(V):
        o = a + (b - a) * v
        for j, u in enumerate(U):
            q = math.radians(centre + u * arc / 2)
            R[i, j] = body.reach(o, e1 * math.cos(q) + e2 * math.sin(q), far)
    if clamp:
        R = np.minimum(R, clamp)
    R = np.maximum(R, least)
    mode = ["nearest", "wrap" if closed else "nearest"]
    R = maximum_filter(R, size=(3, 3), mode=mode)
    R = gaussian_filter(R, blur, mode=mode)
    uu, vv = np.meshgrid(U, V)
    R = R + clear + (shape(uu, vv) if shape else 0.0)
    q = np.radians(centre + uu * arc / 2)
    C = a + (b - a) * vv[..., None]
    k1, k2 = squash or (1.0, 1.0)
    return C + (e1 * np.cos(q)[..., None] * k1 + e2 * np.sin(q)[..., None] * k2) * R[..., None]


def rim(P, r, closed=False, sides=6, which="all", lean=0.0):
    """A rolled edge round a sheet's border: a thin tube. which: "all", "top", "bottom", "ends"."""
    rows, cols = P.shape[:2]
    sides = min(sides, 4 if r < 0.0036 else (5 if r < 0.010 else sides))
    if which == "shoe":            # along the sole, round the toe, and back; none up the heel
        line = [P[i, 0] for i in range(rows)] + [P[-1, j] for j in range(1, cols - 1)] + [P[i, -1] for i in range(rows - 1, -1, -1)]
        closed = False
    elif which == "bottom":
        line = [P[-1, j] for j in range(cols)]
    elif which == "top":
        line = [P[0, j] for j in range(cols)]
    elif closed:
        return [rim(P, r, True, sides, "top"), rim(P, r, True, sides, "bottom")]
    else:
        line = [P[0, j] for j in range(cols)] + [P[i, -1] for i in range(1, rows)] + [P[-1, j] for j in range(cols - 2, -1, -1)] + [P[i, 0] for i in range(rows - 2, 0, -1)]
        closed = True
    L = np.array(line)
    n = len(L)
    out = np.zeros((n + (1 if closed else 0), sides + 1, 3))
    mid = P.reshape(-1, 3).mean(0)
    for i in range(n):
        t = L[(i + 1) % n if closed else min(i + 1, n - 1)] - L[(i - 1) % n if closed else max(i - 1, 0)]
        t = t / max(np.linalg.norm(t), 1e-9)
        o = L[i] - mid
        o = o - t * (o @ t)
        o /= max(np.linalg.norm(o), 1e-9)
        s = np.cross(t, o)
        for k in range(sides + 1):
            q = TAU * k / sides
            out[i, k] = L[i] + (o * math.cos(q) + s * math.sin(q)) * r
    if closed:
        out[n] = out[0]
    return out


def dome(c, n, r, h=0.5, rows=4, cols=10):
    """A rivet head or a boss at c, facing n."""
    n = np.asarray(n, float) / np.linalg.norm(n)
    a = np.cross(n, [0.3, 0.5, 0.81])
    a /= np.linalg.norm(a)
    b = np.cross(n, a)
    P = np.zeros((rows, cols + 1, 3))
    for i in range(rows):
        q = (i / (rows - 1)) * math.pi / 2
        for j in range(cols + 1):
            t = TAU * j / cols
            P[i, j] = np.asarray(c) + (a * math.cos(t) + b * math.sin(t)) * r * math.cos(q) + n * r * h * math.sin(q)
    return P


def on(P, U, V, out=0.0):
    """The point (and outward direction) of a sheet at U -1..1, V 0..1."""
    rows, cols = P.shape[:2]
    i, j = V * (rows - 1), (U * 0.5 + 0.5) * (cols - 1)
    i0, j0 = int(min(i, rows - 2)), int(min(j, cols - 2))
    p = P[i0, j0] * (1 - (i - i0)) * (1 - (j - j0)) + P[i0 + 1, j0] * (i - i0) * (1 - (j - j0)) + P[i0, j0 + 1] * (1 - (i - i0)) * (j - j0) + P[i0 + 1, j0 + 1] * (i - i0) * (j - j0)
    n = np.cross(P[i0, j0 + 1] - P[i0, j0], P[i0 + 1, j0] - P[i0, j0])
    n /= max(np.linalg.norm(n), 1e-9)
    if n @ (p - P.reshape(-1, 3).mean(0)) < 0:
        n = -n
    return p + n * out, n


def mirrored(p):
    """The same piece for the other side of the body, painted from the same patch."""
    Q = p.P.copy()
    Q[..., 0] *= -1
    swap = lambda n: n[:-2] + "_r" if n.endswith("_l") else (n[:-2] + "_l" if n.endswith("_r") else n)
    w = p.w
    if isinstance(w, dict):
        w = {swap(n): x for n, x in w.items()}
    elif isinstance(w, list):
        w = [{swap(n): x for n, x in q.items()} for q in w]
    r = Piece(p.name.replace("_L", "_R"), Q, p.mat, w, p.closed, p.lift, p.mats, p.shine, p.trim, p.rust, flip=not p.flip, share=p)
    r.colour, r.holes = p.colour, p.holes
    return r


# ---------------------------------------------------------------- the Crownsguard

def crown_set(B, void=False):
    """The user's empty knight. Returns {slot: [Piece, ...]}; void adds what fills the Oathless."""
    J = B.joint
    s = 1.0 if B.sex == "male" else 0.94
    out = {"head": [], "chest": [], "hands": [], "legs": [], "visor": [], "void": []}
    HEAD, NECK = {"Head": 1.0}, {"neck_01": 0.6, "spine_03": 0.4}
    hz = J["Head"][2]
    hc = np.array([0, -0.006, hz + 0.115])          # the middle of the skull

    # --- the helm: a tall skull with a keel, its brow and cheeks open for the face
    rows, cols = 15, 45
    top, low = hz + 0.262, hz - 0.018
    P = np.zeros((rows, cols, 3))
    U = np.linspace(-1, 1, cols)
    for i in range(rows):
        t = i / (rows - 1)                           # 0 at the point, 1 at the lower edge
        z = top - (top - low) * (1 - math.cos(t * math.pi / 2)) ** 0.86 if t < 0.72 else None
        prof = math.sin(min(t / 0.62, 1.0) * math.pi / 2) ** 0.80
        z = top - (top - low) * (t ** 1.55 if t < 1 else 1)
        for j, u in enumerate(U):
            q = u * math.pi                          # 0 in front, +-pi behind
            fx, fy = 0.101 * s, (0.128 if abs(q) < math.pi / 2 else 0.122) * s
            keel = 0.007 * (gauss(q, 0.10) + gauss(abs(q) - math.pi, 0.10)) * (1 - 0.5 * t)
            neck = -0.012 * step(0.72, 1.0, t) * step(1.7, 2.8, abs(q)) + 0.010 * step(0.93, 1.0, t)
            r = prof + 0.0
            P[i, j] = [math.sin(q) * (fx * r + neck + keel), -math.cos(q) * (fy * r + neck + keel) + 0.010 + 0.012 * (1 - t), z]
    # The face opening: the front of the lower rows swings up to the brow line.
    for i in range(rows):
        t = i / (rows - 1)
        for j, u in enumerate(U):
            q = abs(u * math.pi)
            if q < 1.02:
                brow = hz + 0.150 + 0.012 * math.cos(q * 1.5)
                k = step(1.02, 0.86, q)
                if P[i, j, 2] < brow:
                    P[i, j, 2] = brow * k + P[i, j, 2] * (1 - k)
    flute = lambda u, v, UU, VV: 0.0022 * gauss(np.abs(UU - 0.5) - 0.0, 0.010)
    helm = Piece("skull", P, STEEL, HEAD, True, flute, rust=0.55, shine=0.72)
    out["head"].append(helm)
    out["head"].append(Piece("skull_rim", rim(P, 0.0042 * s, True, 6, "bottom"), TRIM, HEAD, trim=1.0, rust=0.8))
    for j in range(3, cols - 3, 3):
        u = U[j]
        if abs(u * math.pi) > 1.1:
            c, n = on(P, u, 0.925, 0.001)
            out["head"].append(Piece("rivet", dome(c, n, 0.0042), TRIM, HEAD, trim=1.0))
    pivot = [on(P, sg * 0.47, 0.60, 0.004) for sg in (1, -1)]
    for c, n in pivot:
        out["head"].append(Piece("pivot", dome(c, n, 0.017, 0.35, 4, 14), TRIM, HEAD, trim=1.0, rust=0.6))
        out["head"].append(Piece("pivot_pin", dome(c + n * 0.005, n, 0.0065, 0.6), STEEL, HEAD))

    # --- the visor: a beak with a sight above it, hinged at the pivots
    rows, cols = 13, 31
    for name, tilt in (("visor_down", 0.0),):
        Q = np.zeros((rows, cols, 3))
        for i in range(rows):
            t = i / (rows - 1)
            z = hz + 0.178 - t * 0.186
            snout = 0.050 * gauss(t - 0.66, 0.30) + 0.004
            for j in range(cols):
                u = -1 + 2 * j / (cols - 1)
                q = u * 1.46
                rx, ry = 0.108 * s, 0.136 * s
                beak = snout * math.cos(min(abs(q) * 1.02, math.pi / 2)) ** 1.55
                chin = -0.014 * step(0.80, 1.0, t)
                slit = -0.004 * gauss(t - 0.208, 0.030) * step(1.12, 0.98, abs(q))
                lip = 0.007 * gauss(t - 0.25, 0.030) * step(1.15, 0.95, abs(q)) + 0.004 * gauss(t - 0.167, 0.030) * step(1.15, 0.95, abs(q))
                Q[i, j] = [math.sin(q) * (rx + (slit + lip) * 0.6 + chin * 0.5), -math.cos(q) * (ry + slit + lip + chin) - beak + 0.004, z - 0.010 * abs(u) ** 3 * (t - 0.4)]
        if tilt:
            a = math.radians(tilt)
            c = np.array([0, (pivot[0][0][1] + pivot[1][0][1]) / 2, (pivot[0][0][2] + pivot[1][0][2]) / 2])
            d = Q - c
            y, z = d[..., 1].copy(), d[..., 2].copy()
            Q[..., 1] = c[1] + y * math.cos(a) + z * math.sin(a)
            Q[..., 2] = c[2] - y * math.sin(a) + z * math.cos(a)
            Q = Q + (Q - np.array([0, 0.01, hz + 0.12])) * 0.05
        holes = lambda u, v, UU, VV: -0.004 * np.maximum(0, 1 - np.hypot(((UU * 26) % 1 - 0.5) / 0.34, ((VV * 13 + 0.5 * (np.floor(UU * 26) % 2)) % 1 - 0.5) / 0.34)) ** 0.5 * (VV > 0.50) * (VV < 0.80) * (np.abs(UU - 0.5) > 0.045) * (np.abs(UU - 0.5) < 0.21)
        slot = out["head"] if tilt else out["visor"]
        vis = Piece(name, Q, STEEL, HEAD, False, holes, rust=0.6, shine=0.7)
        vis.holes = lambda i, j, c=cols: i == 2 and 0.07 < abs((-1 + 2 * (j + 0.5) / (c - 1)) * 1.46) < 1.06      # the sight
        slot.append(vis)
        slot.append(Piece(name + "_rim", rim(Q, 0.0036 * s), TRIM, HEAD, trim=1.0, rust=0.8))
    # --- mail from the helm over the shoulders
    rows, cols = 12, 44
    M = np.zeros((rows, cols, 3))
    for i in range(rows):
        t = i / (rows - 1)
        for j in range(cols):
            q = -math.pi + TAU * j / cols
            z0 = low + 0.018
            if abs(q) < 1.0:
                z0 += 0.0
            zz = z0 - t * (0.205 + 0.020 * abs(math.cos(q))) * s
            rx = (0.094 + 0.130 * step(0.22, 0.95, t)) * s
            ry = (0.112 + (0.034 if abs(q) < math.pi / 2 else 0.058) * step(0.2, 1.0, t)) * s
            wave = 0.004 * math.sin(q * 11) * t
            M[i, j] = [math.sin(q) * (rx + wave), -math.cos(q) * (ry + wave) + 0.014 + 0.020 * t, zz - 0.012 * t * abs(math.sin(q))]
    for i in range(rows):          # never inside the clothes
        for j in range(cols):
            p = M[i, j]
            c = np.array([0, 0.03, p[2] - 0.02])
            dd = p - c
            L = np.linalg.norm(dd)
            r = B.reach(c, dd / L, 0.235)
            M[i, j] = c + dd / L * max(L, min(r, 0.222) + (0.012 if i < 3 else 0.028 + 0.016 * step(3, 8, i)))
    out["chest"].append(Piece("aventail", M, MAIL, None, True, rust=0.5, shine=0.5))

    # --- the surcoat: front and back of the trunk, and a skirt to the knee
    z1, z0 = J["neck_01"][2] - 0.112 * s, J["pelvis"][2] + 0.045
    bust = lambda u, v: 0.004 + 0.010 * gauss(v - 0.95, 0.12) - 0.006 * gauss(v, 0.06)
    T = wrap(B, (0, 0.018, z1), (0, 0.018, z0), (0, -1, 0), 360, 16, 44, 0.020, bust, 0.34, 0.205 * s, 0.10, (1.4, 2.0))
    fold = lambda u, v, UU, VV: 0.0030 * np.sin(UU * 70 + 5 * np.sin(VV * 7)) * step(0.45, 1.0, VV) + 0.0022 * np.sin(UU * 31 - VV * 16 + 3 * np.sin(UU * 13)) * step(0.02, 0.3, VV)
    coat = Piece("surcoat", T, CLOTH, None, True, fold, rust=0.55, shine=0.05)
    out["chest"].append(coat)
    out["chest"].append(Piece("surcoat_hem", rim(T, 0.0035, True, 5, "top"), CLOTH, None, rust=0.4, shine=0.05))
    knee = J["calf_l"][2] + 0.030
    for name, a0, a1 in (("skirt_F_L", 4, 88), ("skirt_B_L", 92, 176)):
        rows, cols = 13, 15
        S = np.zeros((rows, cols, 3))
        rng = np.random.default_rng(5 if "F" in name else 8)
        tear = 0.020 + 0.055 * np.abs(np.interp(np.linspace(0, 9, cols), np.arange(10), rng.random(10)) - 0.2) * (1.0 if not void else 1.9)
        for i in range(rows):
            t = i / (rows - 1)
            for j in range(cols):
                q = math.radians(a0 + (a1 - a0) * j / (cols - 1))
                z = z0 + 0.012 - t * (z0 - knee)
                if t > 0.72:
                    z += tear[j] * step(0.72, 1.0, t)
                rx = (0.190 + 0.082 * t) * s
                ry = (0.143 + 0.078 * t) * s if q < math.pi / 2 else (0.166 + 0.070 * t) * s
                pleat = 0.013 * math.sin(q * 11 + (0.6 if "B" in name else 0) + 0.8 * t) * step(0.03, 0.7, t)
                S[i, j] = [math.sin(q) * (rx + pleat), -math.cos(q) * (ry + pleat) + 0.018, z]
        k = Piece(name, S, CLOTH, "skirt", False, lambda u, v, UU, VV: 0.0010 * np.sin(UU * 60 + 4 * np.sin(VV * 5)), rust=0.75, shine=0.05)
        out["chest"] += [k, mirrored(k)]
    # A mail skirt under it, seen through the slits.
    rows, cols = 7, 40
    S = np.zeros((rows, cols, 3))
    for i in range(rows):
        t = i / (rows - 1)
        for j in range(cols):
            q = -math.pi + TAU * j / cols
            rx, ry = (0.176 + 0.045 * t) * s, ((0.130 if abs(q) < math.pi / 2 else 0.150) + 0.045 * t) * s
            S[i, j] = [math.sin(q) * rx, -math.cos(q) * ry + 0.018, z0 - 0.02 - t * (z0 - knee) * 0.78]
    out["chest"].append(Piece("mail_skirt", S, MAIL, "skirt", True, rust=0.5, shine=0.5))
    # Belts: one level, one slung to the left hip.
    for name, tilt, zz, w in (("belt", 0.0, z0 + 0.052, 0.036), ("belt_low", 0.050, z0 + 0.006, 0.032)):
        N = wrap(B, (0, 0.018, zz + w / 2), (0, 0.018, zz - w / 2), (0, -1, 0), 360, 4, 44, 0.0325 if not tilt else 0.036, None, 0.34, 0.205 * s, 0.10, (0.8, 2.0))
        N[..., 2] -= tilt * np.sin(np.linspace(-math.pi, math.pi, 45)[:44])[None, :] * -1.0
        stitch = lambda u, v, UU, VV: 0.0010 * (np.abs(np.abs(VV - 0.5) - 0.36) < 0.05) * (np.sin(UU * 420) > 0) + 0.0012 * gauss(np.abs(VV - 0.5) - 0.48, 0.05)
        out["chest"].append(Piece(name, N, LEATHER, None, True, stitch, rust=0.5, shine=0.35))
        c, n = on(N, 0.04 if not tilt else 0.12, 0.5, 0.004)
        fr = np.array([(-.021, .023), (.021, .023), (.021, -.023), (-.021, -.023), (-.021, .023)])
        ax = np.cross([0, 0, 1], n)
        ln = np.array([c + ax * x + np.array([0, 0, 1]) * y for x, y in fr])
        out["chest"].append(Piece(name + "_buckle", rim(np.stack([ln, ln * 0.999]), 0.0034, False, 5, "top"), TRIM, None, trim=1.0))
        tongue = np.array([[c + ax * x + np.array([0, 0, -1]) * y + n * 0.003 for x in (-0.013, 0.013)] for y in np.linspace(0.0, 0.105, 6)])
        out["chest"].append(Piece(name + "_end", tongue, LEATHER, "skirt", False, rust=0.5, shine=0.35))

    # --- shoulders: a cup with a standing guard by the neck, and three lames down the arm
    ua, la, ha = J["upperarm_l"], J["lowerarm_l"], J["hand_l"]
    x0, x1 = ua[0], la[0]
    L = x1 - x0
    yc, zc = ua[1], ua[2]
    ARM = {"upperarm_l": 1.0}
    at = lambda x: (x, yc, zc)
    cup = lambda u, v: 0.030 * np.sqrt(np.clip(1 - (v * 1.15 - 0.62) ** 2 / 0.62 ** 2, 0, 1)) * (0.75 + 0.25 * np.cos(u * 2)) + 0.010 * step(0.86, 1.0, v) - 0.006 * np.abs(u) ** 3
    C = wrap(B, at(x0 - 0.052 * s), at(x0 + 0.40 * L), (0, 0, 1), 236, 13, 23, 0.016, cup, 0.20, 0.088, 0.055, (1.6, 2.2))
    ridge = lambda u, v, UU, VV: 0.0024 * gauss(VV - 0.90, 0.018) - 0.0016 * gauss(VV - 0.865, 0.012) + 0.0016 * gauss(np.abs(UU - 0.5) - 0.40, 0.012)
    p = Piece("cup_L", C, STEEL, {"upperarm_l": 0.62, "clavicle_l": 0.38}, False, ridge, rust=0.7, shine=0.7)
    q_ = Piece("cup_rim_L", rim(C, 0.0040 * s), TRIM, p.w, trim=1.0, rust=0.8)
    out["chest"] += [p, mirrored(p), q_, mirrored(q_)]
    guard = np.zeros((7, 13, 3))
    for i in range(7):
        for j in range(13):
            c, n = on(C, -0.62 + 1.12 * j / 12, 0.10 + 0.02 * i / 6, 0.0)
            hgt = 0.062 * s * math.sin(math.pi * (j + 0.35) / 12.7) ** 0.8
            guard[i, j] = c + np.array([-0.30, 0.0, 0.95]) * hgt * i / 6 + np.array([0, 0, -0.004])
    g = Piece("guard_L", guard, STEEL, p.w, False, rust=0.6, shine=0.7)
    gr = Piece("guard_rim_L", rim(guard, 0.0034 * s, False, 6, "bottom"), TRIM, p.w, trim=1.0)
    out["chest"] += [g, mirrored(g), gr, mirrored(gr)]
    for k in range(3):
        a = 0.30 + 0.175 * k
        lame = lambda u, v, k=k: 0.0105 - 0.0030 * k + 0.0055 * v - 0.004 * np.abs(u) ** 4
        N = wrap(B, at(x0 + a * L), at(x0 + (a + 0.215) * L), (0, 0, 1), 226 - 8 * k, 5, 21, 0.010, lame, 0.20, 0.082, 0.050, (1.0, 2.0))
        m = Piece("lame%d_L" % k, N, STEEL, ARM, False, lambda u, v, UU, VV: 0.0018 * gauss(VV - 0.88, 0.04), rust=0.75, shine=0.7)
        r_ = Piece("lame_rim%d_L" % k, rim(N, 0.0026 * s, False, 5, "bottom"), TRIM if k == 2 else STEEL, ARM, trim=1.0 if k == 2 else 0.0, rust=0.8)
        out["chest"] += [m, mirrored(m), r_, mirrored(r_)]
        for sg in (-1, 1):
            c, n = on(N, sg * 0.86, 0.5, 0.0005)
            rv = Piece("rivet_L", dome(c, n, 0.0042), TRIM, ARM, trim=1.0)
            out["chest"] += [rv, mirrored(rv)]
    for sg, vv in ((-0.55, .30), (0.0, .25), (0.55, .30)):
        c, n = on(C, sg, vv + 0.12, 0.0005)
        rv = Piece("rivet_L", dome(c, n, 0.0050), TRIM, p.w, trim=1.0)
        out["chest"] += [rv, mirrored(rv)]
    # Mail sleeves under the plates.
    N = wrap(B, at(x0 + 0.02), at(la[0] + 0.062), (0, 0, 1), 360, 13, 20, 0.007, None, 0.20, 0.085, 0.04, (1.2, 1.4))
    m = Piece("sleeve_L", N, MAIL, None, True, rust=0.5, shine=0.5)
    out["chest"] += [m, mirrored(m)]

    # --- arms: elbow, forearm, gauntlet
    ey, ez = la[1], la[2]
    AT = lambda x: (x, ey, ez)
    EL = {"lowerarm_l": 0.55, "upperarm_l": 0.45}
    cop = lambda u, v: 0.022 * np.sin(np.pi * v) ** 0.8 * np.cos(u * 1.35) ** 1.0 + 0.004
    N = wrap(B, AT(la[0] - 0.052), AT(la[0] + 0.052), (0, 1, 0), 250, 9, 21, 0.012, cop, 0.18, 0.075, 0.045, (1.6, 2.0))
    m = Piece("elbow_L", N, STEEL, EL, False, lambda u, v, UU, VV: 0.0026 * gauss(VV - 0.5, 0.03) + 0.0014 * gauss(np.abs(VV - 0.5) - 0.40, 0.03), rust=0.7, shine=0.7)
    r_ = Piece("elbow_rim_L", rim(N, 0.0028 * s), TRIM, EL, trim=1.0, rust=0.8)
    out["hands"] += [m, mirrored(m), r_, mirrored(r_)]
    fa = ha[0] - la[0]
    FORE = {"lowerarm_l": 1.0}
    sh = lambda u, v: 0.007 * (1 - v) + 0.004 * gauss(v - 0.02, 0.10) + 0.0035 * gauss(np.abs(u) - 0.5, 0.05)
    N = wrap(B, AT(la[0] + 0.040), AT(la[0] + 0.80 * fa), (0, 1, 0), 360, 10, 22, 0.009, sh, 0.18, 0.070, 0.030, (1.6, 2.0))
    m = Piece("vambrace_L", N, STEEL, FORE, True, lambda u, v, UU, VV: 0.0022 * gauss(np.abs(UU - 0.5) - 0.25, 0.008) - 0.0014 * gauss(np.abs(UU - 0.5) - 0.262, 0.006), rust=0.65, shine=0.7)
    out["hands"] += [m, mirrored(m)]
    for r in rim(N, 0.0030 * s, True, 5):
        k = Piece("vambrace_rim_L", r, TRIM, FORE, trim=1.0, rust=0.8)
        out["hands"] += [k, mirrored(k)]
    HAND = {"hand_l": 1.0}
    cuff = lambda u, v: 0.004 + 0.030 * (1 - v) ** 1.6
    N = wrap(B, AT(ha[0] - 0.092 * s), AT(ha[0] + 0.012), (0, 0, 1), 360, 8, 22, 0.010, cuff, 0.18, 0.060, 0.026, (1.4, 1.8))
    m = Piece("cuff_L", N, STEEL, {"hand_l": 0.5, "lowerarm_l": 0.5}, True, lambda u, v, UU, VV: 0.0016 * gauss(VV - 0.16, 0.03), rust=0.7, shine=0.7)
    r_ = Piece("cuff_rim_L", rim(N, 0.0034 * s, True, 6, "top"), TRIM, m.w, trim=1.0, rust=0.8)
    out["hands"] += [m, mirrored(m), r_, mirrored(r_)]
    for k in range(3):       # plates over the back of the hand
        a = 0.004 + 0.030 * k
        N = wrap(B, AT(ha[0] + a), AT(ha[0] + a + 0.037), (0, 0, 1), 150 - 8 * k, 4, 15, 0.0068, lambda u, v: 0.0030 * v, 0.12, 0.060, 0.012, (0.8, 1.6))
        m = Piece("hand%d_L" % k, N, STEEL, HAND, False, lambda u, v, UU, VV: 0.0014 * gauss(VV - 0.86, 0.05), rust=0.7, shine=0.7)
        out["hands"] += [m, mirrored(m)]
    out["hands"].append(("glove", IRON))        # (made from the hand's own skin: armour_paint.glove)

    # --- legs: thigh, knee, shin, shoe
    B.tree = B.bare
    th, kn, an = J["thigh_l"], J["calf_l"], J["foot_l"]
    LG = lambda z: (th[0], kn[1] + 0.004, z)
    THIGH, SHIN = {"thigh_l": 1.0}, {"calf_l": 1.0}
    N = wrap(B, LG(kn[2] + 0.56 * (th[2] - kn[2])), LG(kn[2] + 0.045), (0, -1, 0), 220, 9, 21, 0.011, lambda u, v: 0.006 * gauss(u, 0.10) + 0.005 * gauss(v - 1.0, 0.10), 0.20, 0.115, 0.05, (1.8, 2.2), centre=12)
    m = Piece("thigh_L", N, STEEL, THIGH, False, lambda u, v, UU, VV: 0.0016 * gauss(VV - 0.07, 0.02) + 0.0016 * gauss(VV - 0.92, 0.02), rust=0.65, shine=0.7)
    r_ = Piece("thigh_rim_L", rim(N, 0.0034 * s), TRIM, THIGH, trim=1.0, rust=0.8)
    out["legs"] += [m, mirrored(m), r_, mirrored(r_)]
    KN = {"calf_l": 0.5, "thigh_l": 0.5}
    cop = lambda u, v: 0.026 * np.sin(np.pi * np.clip(v, 0, 1)) ** 0.8 * np.cos(u * 1.2) + 0.008 * gauss(u, 0.09) * np.sin(np.pi * v)
    N = wrap(B, LG(kn[2] + 0.078), LG(kn[2] - 0.070), (0, -1, 0), 216, 11, 21, 0.014, cop, 0.20, 0.100, 0.05, (1.8, 2.2))
    m = Piece("knee_L", N, STEEL, KN, False, lambda u, v, UU, VV: 0.0024 * gauss(np.abs(VV - 0.5) - 0.34, 0.025), rust=0.75, shine=0.72)
    r_ = Piece("knee_rim_L", rim(N, 0.0030 * s), TRIM, KN, trim=1.0, rust=0.8)
    out["legs"] += [m, mirrored(m), r_, mirrored(r_)]
    fan = np.zeros((5, 11, 3))
    c, n = on(N, 0.90 if on(N, 0.9, 0.5)[0][0] > on(N, -0.9, 0.5)[0][0] else -0.90, 0.5, 0.004)
    for i in range(5):
        for j in range(11):
            q = math.pi * (j / 10) - math.pi / 2
            r = 0.010 + 0.031 * s * (i / 4) * (1 - 0.18 * abs(math.sin(q * 3)))
            fan[i, j] = c + np.array([0.004 * (i / 4) - 0.004, 0.012 + math.cos(q) * r * 0.80, math.sin(q) * r])
    m = Piece("fan_L", fan, STEEL, KN, False, lambda u, v, UU, VV: 0.0016 * np.abs(np.sin(UU * math.pi * 3)), rust=0.7, shine=0.7)
    r_ = Piece("fan_rim_L", rim(fan, 0.0024 * s, False, 5, "bottom"), TRIM, KN, trim=1.0)
    out["legs"] += [m, mirrored(m), r_, mirrored(r_)]
    shin = lambda u, v: 0.007 * gauss(u, 0.06) * (1 - 0.3 * v) + 0.006 * step(0.88, 1.0, v) + 0.004 * gauss(v, 0.08)
    N = wrap(B, LG(kn[2] - 0.045), LG(an[2] + 0.020), (0, -1, 0), 360, 17, 26, 0.011, shin, 0.20, 0.098, 0.042, (1.6, 1.8))
    m = Piece("greave_L", N, STEEL, SHIN, True, lambda u, v, UU, VV: -0.0014 * gauss(np.abs(UU - 0.5) - 0.25, 0.005) + 0.0014 * gauss(VV - 0.06, 0.015), rust=0.65, shine=0.7)
    out["legs"] += [m, mirrored(m)]
    for r in rim(N, 0.0032 * s, True, 5):
        k = Piece("greave_rim_L", r, TRIM, SHIN, trim=1.0, rust=0.85)
        out["legs"] += [k, mirrored(k)]
    for zz in (0.36, 0.66):
        for sg in (0.5,):
            c, n = on(N, sg, zz, 0.002)
            k = Piece("clasp_L", dome(c, n, 0.010, 0.4, 3, 8), LEATHER, SHIN)
            out["legs"] += [k, mirrored(k)]
    B.tree = B.full
    # The shoe: lames from the ankle to a long toe.
    ft, bl = J["foot_l"], J["ball_l"]
    toe = -B.V[(np.abs(B.V[:, 0] - ft[0]) < 0.06) & (B.V[:, 2] < 0.06)][:, 1].max() * 0 + B.V[(np.abs(B.V[:, 0] - ft[0]) < 0.06) & (B.V[:, 2] < 0.06)][:, 1].min()
    heel = B.V[(np.abs(B.V[:, 0] - ft[0]) < 0.06) & (B.V[:, 2] < 0.06)][:, 1].max()
    rows, cols = 17, 17
    S = np.zeros((rows, cols, 3))
    for i in range(rows):
        t = i / (rows - 1)
        y = heel + 0.010 + (toe - 0.040 - heel - 0.010) * t
        half = 0.050 * s * (0.86 + 0.24 * math.sin(math.pi * min(t * 1.25, 1))) * (1 - step(0.70, 1.0, t) ** 1.3 * 0.93)
        half *= math.sqrt(max(0.02, 1 - (max(0.0, 0.13 - t) / 0.13) ** 2 * 0.985))
        high = np.interp(t, [0, .12, .30, .45, .62, .82, 1.0], [.105, .118, .118, .096, .070, .046, .014]) * (1.0 if s == 1 else 0.96)
        for j in range(cols):
            q = -math.pi / 2 + math.pi * j / (cols - 1)
            S[i, j] = [ft[0] + math.sin(q) * ((half + 0.004) if i else 0.0), y, 0.002 + max(0.0, math.cos(q)) ** 0.72 * high]
    lam = lambda u, v, UU, VV: 0.0026 * ((VV * 11) % 1) * (VV > 0.36) * (VV < 0.90)
    FOOT = [{"ball_l": float(step(0.52, 0.66, i / (rows - 1))), "foot_l": 1 - float(step(0.52, 0.66, i / (rows - 1)))} for i in range(rows) for j in range(cols)]
    m = Piece("shoe_L", S, STEEL, FOOT, False, lam, rust=0.8, shine=0.62)
    r_ = Piece("shoe_rim_L", rim(S, 0.0030, False, 5, "shoe"), TRIM, "near", trim=0.6, rust=0.9)
    out["legs"] += [m, mirrored(m), r_, mirrored(r_)]
    # Behind the visor's sight, in the collar and behind the knees: violet light (the Oathless).
    E = np.zeros((4, 17, 3))
    for i in range(4):
        for j in range(17):
            q = -1.15 + 2.30 * j / 16
            E[i, j] = [math.sin(q) * 0.093 * s, -math.cos(q) * 0.118 * s, hz + 0.150 - 0.032 * i / 3]
    out["light"] = [Piece("eyes", E, LIGHT, HEAD)]
    K = np.zeros((4, 29, 3))
    for i in range(4):
        for j in range(29):
            q = -2.0 + 4.0 * j / 28
            K[i, j] = [math.sin(q) * 0.089 * s, -math.cos(q) * 0.100 * s + 0.006, low + 0.032 - 0.045 * i / 3]
    out["light"].append(Piece("collar_light", K, LIGHT, {"neck_01": 0.5, "Head": 0.5}))
    Q = np.zeros((6, 7, 3))
    for i in range(6):
        for j in range(7):
            q = math.pi - 0.9 + 1.8 * j / 6
            Q[i, j] = [kn[0] + math.sin(q) * 0.056, kn[1] - math.cos(q) * 0.062 + 0.004, kn[2] + 0.085 - 0.15 * i / 5]
    k = Piece("knee_light_L", Q, LIGHT, KN)
    out["light"] += [k, mirrored(k)]
    return out


# ---------------------------------------------------------------- Brickton's watch

def watch_set(B):
    """Honest iron: a kettle hat, a quilted coat, plates only where a blow lands."""
    J = B.joint
    s = 1.0 if B.sex == "male" else 0.94
    out = {"head": [], "chest": [], "hands": [], "legs": []}
    HEAD = {"Head": 1.0}
    hz = J["Head"][2]
    hz += 0.006 if B.sex == "male" else 0.022      # (a woman's eyes are higher above that joint: the brim lay across them)
    # The kettle hat: a round crown with a seam band, and a wide brim that dips front and back.
    rows, cols = 17, 40
    P = np.zeros((rows, cols, 3))
    for i in range(rows):
        t = i / (rows - 1)
        for j in range(cols):
            q = -math.pi + TAU * j / cols
            if t <= 0.62:
                a = t / 0.62
                r = math.sin(a * math.pi / 2) ** 0.72
                z = hz + 0.158 + 0.092 * math.cos(a * math.pi / 2) ** 0.85
                rx, ry = 0.103 * s * r, 0.124 * s * r
            else:
                a = (t - 0.62) / 0.38
                rx, ry = (0.103 + 0.072 * a) * s, (0.124 + 0.074 * a) * s
                z = hz + 0.158 - 0.034 * a ** 0.8 - 0.012 * a * math.cos(q) ** 2 * (0.25 if math.cos(q) > 0 else 1.0)
            P[i, j] = [math.sin(q) * rx, -math.cos(q) * ry + 0.004, z]
    band = lambda u, v, UU, VV: 0.0032 * step(0.012, 0.004, np.abs(VV - 0.585)) + 0.0024 * step(0.012, 0.006, np.abs(((UU * 4) % 1) - 0.5) * (P.shape[1] * 0.0165) / 1.0) * (VV < 0.57)
    out["head"].append(Piece("hat", P, IRON, HEAD, True, band, rust=0.6, shine=0.55))
    out["head"].append(Piece("hat_rim", rim(P, 0.0040, True, 6, "bottom"), TRIM, HEAD, trim=1.0, rust=0.8))
    for k in range(12):
        c, n = on(P, -1 + 2 * (k + 0.5) / 12, 0.585, 0.002)
        out["head"].append(Piece("rivet", dome(c, n, 0.0050), TRIM, HEAD, trim=1.0))
    # A padded coif under it, open at the face, and the strap.
    rows, cols = 13, 33
    C = np.zeros((rows, cols, 3))
    for i in range(rows):
        t = i / (rows - 1)
        for j in range(cols):
            q = -math.pi * 0.70 + math.pi * 1.40 * j / (cols - 1) + math.pi
            z = hz + 0.175 - t * 0.245
            # (it lies against the cheeks: its edge goes in to them)
            edge = step(0.80, 1.0, abs(2 * j / (cols - 1) - 1)) * step(1.0, 0.75, t)
            rx = np.interp(t, [0, .3, .45, .62, .8, 1], [.097, .101, .099, .086, .078, .118]) * s * (1 - 0.22 * edge)
            ry = np.interp(t, [0, .3, .62, .8, 1], [.118, .122, .108, .108, .134]) * s
            C[i, j] = [math.sin(q) * rx, -math.cos(q) * ry + 0.008 + 0.018 * step(0.7, 1.0, t), z]
    out["head"].append(Piece("coif", C, QUILT, [({"Head": 1.0} if i < 8 else {"Head": 0.35, "neck_01": 0.4, "spine_03": 0.25}) for i in range(rows) for j in range(cols)], False, None, rust=0.4, shine=0.05))
    # The coat: quilted, high-necked, to mid-thigh, belted.
    z1, z0 = J["neck_01"][2] + 0.012 * s, J["pelvis"][2] + 0.040
    T = wrap(B, (0, 0.018, J["neck_01"][2] - 0.046 * s), (0, 0.018, z0), (0, -1, 0), 360, 16, 44, 0.019, None, 0.34, 0.205 * s, 0.10, (1.4, 2.0))
    out["chest"].append(Piece("coat", T, QUILT, None, True, None, rust=0.5, shine=0.05))
    G = np.zeros((7, 40, 3))
    for i in range(7):
        t = i / 6
        for j in range(40):
            q = -math.pi + TAU * j / 40
            rx, ry = (0.086 + 0.130 * step(0.22, 1.0, t)) * s, (0.092 + (0.056 if abs(q) < math.pi / 2 else 0.080) * step(0.1, 1.0, t)) * s
            G[i, j] = [math.sin(q) * rx, -math.cos(q) * ry + 0.026, z1 + 0.046 - t * 0.140 * s]
    for i in range(2, 7):
        for j in range(40):
            p = G[i, j]
            c = np.array([0, 0.03, p[2] - 0.02])
            dd = p - c
            L = np.linalg.norm(dd)
            G[i, j] = c + dd / L * max(L, min(B.reach(c, dd / L, 0.235), 0.222) + 0.027)
    out["chest"].append(Piece("collar", G, LEATHER, None, True, None, rust=0.4, shine=0.3))
    knee = J["calf_l"][2] + 0.115
    for name, a0, a1 in (("skirt_F_L", 3, 89), ("skirt_B_L", 91, 177)):
        S = np.zeros((9, 13, 3))
        for i in range(9):
            t = i / 8
            for j in range(13):
                q = math.radians(a0 + (a1 - a0) * j / 12)
                rx = (0.188 + 0.070 * t) * s
                ry = (0.141 + 0.066 * t) * s if q < math.pi / 2 else (0.164 + 0.060 * t) * s
                S[i, j] = [math.sin(q) * rx, -math.cos(q) * ry + 0.018, z0 + 0.012 - t * (z0 - knee)]
        k = Piece(name, S, QUILT, "skirt", rust=0.6, shine=0.05)
        out["chest"] += [k, mirrored(k)]
        r_ = Piece(name.replace("skirt", "hem"), rim(S, 0.0050, False, 5, "bottom"), LEATHER, "skirt", rust=0.6, shine=0.2)
        out["chest"] += [r_, mirrored(r_)]
    zz = z0 + 0.045
    N = wrap(B, (0, 0.018, zz + 0.021), (0, 0.018, zz - 0.021), (0, -1, 0), 360, 4, 44, 0.030, None, 0.34, 0.205 * s, 0.10, (0.8, 2.0))
    stitch = lambda u, v, UU, VV: 0.0010 * (np.abs(np.abs(VV - 0.5) - 0.36) < 0.05) * (np.sin(UU * 420) > 0)
    out["chest"].append(Piece("belt", N, LEATHER, None, True, stitch, rust=0.5, shine=0.35))
    c, n = on(N, 0.03, 0.5, 0.004)
    ax = np.cross([0, 0, 1], n)
    ln = np.array([c + ax * x + np.array([0, 0, 1]) * y for x, y in ((-.022, .025), (.022, .025), (.022, -.025), (-.022, -.025), (-.022, .025))])
    out["chest"].append(Piece("belt_buckle", rim(np.stack([ln, ln * 0.999]), 0.0036, False, 5, "top"), TRIM, None, trim=1.0))
    # Iron at the shoulders: a plain cup and one lame, over quilted sleeves.
    ua, la, ha = J["upperarm_l"], J["lowerarm_l"], J["hand_l"]
    x0, L = ua[0], la[0] - ua[0]
    at = lambda x: (x, ua[1], ua[2])
    cup = lambda u, v: 0.024 * np.sqrt(np.clip(1 - (v * 1.15 - 0.62) ** 2 / 0.62 ** 2, 0, 1)) + 0.008 * step(0.88, 1.0, v) - 0.006 * np.abs(u) ** 3
    C = wrap(B, at(x0 - 0.030 * s), at(x0 + 0.42 * L), (0, 0, 1), 206, 11, 19, 0.016, cup, 0.20, 0.088, 0.055, (1.6, 2.2))
    SH = {"upperarm_l": 0.66, "clavicle_l": 0.34}
    p = Piece("cup_L", C, IRON, SH, False, lambda u, v, UU, VV: 0.0024 * gauss(VV - 0.86, 0.02), rust=0.65, shine=0.55)
    r_ = Piece("cup_rim_L", rim(C, 0.0038), TRIM, SH, trim=1.0, rust=0.8)
    out["chest"] += [p, mirrored(p), r_, mirrored(r_)]
    N = wrap(B, at(x0 + 0.34 * L), at(x0 + 0.62 * L), (0, 0, 1), 196, 5, 17, 0.012, lambda u, v: 0.004 + 0.005 * v, 0.20, 0.082, 0.050, (1.0, 2.0))
    m = Piece("lame_L", N, IRON, {"upperarm_l": 1.0}, rust=0.7, shine=0.55)
    r_ = Piece("lame_rim_L", rim(N, 0.0028, False, 5, "bottom"), TRIM, m.w, trim=1.0, rust=0.8)
    out["chest"] += [m, mirrored(m), r_, mirrored(r_)]
    for sg in (-0.62, 0.62):
        c, n = on(C, sg, 0.62, 0.0005)
        rv = Piece("rivet_L", dome(c, n, 0.0050), TRIM, SH, trim=1.0)
        out["chest"] += [rv, mirrored(rv)]
    N = wrap(B, at(x0 + 0.02), at(la[0] + 0.030), (0, 0, 1), 360, 12, 20, 0.008, None, 0.20, 0.085, 0.04, (1.2, 1.4))
    m = Piece("sleeve_L", N, QUILT, None, True, rust=0.5, shine=0.05)
    out["chest"] += [m, mirrored(m)]
    # Forearms: splints of iron on leather.
    AT = lambda x: (x, la[1], la[2])
    fa = ha[0] - la[0]
    FORE = {"lowerarm_l": 1.0}
    N = wrap(B, AT(la[0] + 0.10 * fa), AT(la[0] + 0.90 * fa), (0, 1, 0), 360, 9, 22, 0.008, lambda u, v: 0.004 * (1 - v), 0.18, 0.070, 0.030, (1.6, 2.0))
    m = Piece("bracer_L", N, LEATHER, FORE, True, lambda u, v, UU, VV: 0.0010 * gauss(np.abs(VV - 0.5) - 0.42, 0.03), rust=0.45, shine=0.35)
    out["hands"] += [m, mirrored(m)]
    for k in range(5):
        u0 = -0.62 + 0.31 * k
        st = np.array([[on(N, u0 + du, v, 0.0035 - 0.0020 * abs(du) / 0.075)[0] for du in np.linspace(-0.075, 0.075, 4)] for v in np.linspace(0.08, 0.92, 7)])
        m = Piece("splint_L", st, IRON, FORE, rust=0.65, shine=0.55)
        out["hands"] += [m, mirrored(m)]
        for v in (0.16, 0.84):
            c, n = on(N, u0, v, 0.0040)
            rv = Piece("rivet_L", dome(c, n, 0.0036), TRIM, FORE, trim=1.0)
            out["hands"] += [rv, mirrored(rv)]
    for r in rim(N, 0.0030, True, 5):
        k = Piece("bracer_rim_L", r, LEATHER, FORE, rust=0.5, shine=0.3)
        out["hands"] += [k, mirrored(k)]
    out["hands"].append(("glove", LEATHER))
    # Legs: a knee cup and splinted shins over the boots.
    kn, an = J["calf_l"], J["foot_l"]
    LG = lambda z: (kn[0], kn[1] + 0.004, z)
    KN, SHIN = {"calf_l": 0.5, "thigh_l": 0.5}, {"calf_l": 1.0}
    cop = lambda u, v: 0.022 * np.sin(np.pi * np.clip(v, 0, 1)) ** 0.8 * np.cos(u * 1.2)
    N = wrap(B, LG(kn[2] + 0.070), LG(kn[2] - 0.055), (0, -1, 0), 190, 10, 19, 0.012, cop, 0.20, 0.108, 0.05, (1.8, 2.2))
    m = Piece("knee_L", N, IRON, KN, rust=0.7, shine=0.55)
    r_ = Piece("knee_rim_L", rim(N, 0.0032), TRIM, KN, trim=1.0, rust=0.8)
    out["legs"] += [m, mirrored(m), r_, mirrored(r_)]
    N = wrap(B, LG(kn[2] - 0.060), LG(an[2] + 0.050), (0, -1, 0), 240, 13, 21, 0.010, lambda u, v: 0.004 * gauss(v, 0.1), 0.20, 0.125, 0.045, (1.8, 2.0))
    m = Piece("greave_L", N, LEATHER, SHIN, rust=0.5, shine=0.35)
    r_ = Piece("greave_rim_L", rim(N, 0.0032), LEATHER, SHIN, rust=0.5, shine=0.3)
    out["legs"] += [m, mirrored(m), r_, mirrored(r_)]
    for k in range(5):
        u0 = -0.72 + 0.36 * k
        st = np.array([[on(N, u0 + du, v, 0.0042 - 0.0022 * abs(du) / 0.10)[0] for du in np.linspace(-0.10, 0.10, 4)] for v in np.linspace(0.05, 0.95, 9)])
        m = Piece("splint_L", st, IRON, SHIN, rust=0.7, shine=0.55)
        out["legs"] += [m, mirrored(m)]
        for v in (0.12, 0.5, 0.88):
            c, n = on(N, u0, v, 0.0046)
            rv = Piece("rivet_L", dome(c, n, 0.0040), TRIM, SHIN, trim=1.0)
            out["legs"] += [rv, mirrored(rv)]
    return out


# (Sets, painting and export continue in armour_paint.py, which imports this file.)


# ---------------------------------------------------------------- the hunters of Brickton Wood

def hunt_set(B):
    """Wolf fur and boar hide: warm, quiet, and quick to move in."""
    J = B.joint
    s = 1.0 if B.sex == "male" else 0.94
    out = {"head": [], "chest": [], "hands": [], "legs": []}
    HEAD = {"Head": 1.0}
    hz = J["Head"][2]
    pelt = lambda u, v, UU, VV: 0.0012 * np.sin(UU * 60 + 6 * np.sin(VV * 9))

    def tufts(P, deep, seed, i0=0.70):
        """Ragged ends to a pelt's lower edge."""
        rng = np.random.default_rng(seed)
        r, c = P.shape[:2]
        k = rng.random(c) * 0.7 + 0.3 * (np.arange(c) % 2)
        for i in range(r):
            t = i / (r - 1)
            if t > i0:
                P[i, :, 2] -= deep * (k - 0.35) * step(i0, 1.0, t)
        return P
    # The hood: boar hide outside, wolf round the face, a point falling at the back.
    rows, cols = 15, 33
    C = np.zeros((rows, cols, 3))
    for i in range(rows):
        t = i / (rows - 1)
        for j in range(cols):
            q = -math.pi * 0.74 + math.pi * 1.48 * j / (cols - 1) + math.pi
            back = max(0.0, -math.cos(q - math.pi) * -1.0)
            top = math.sin(min(t / 0.34, 1) * math.pi / 2)
            z = hz + 0.236 - 0.085 * (1 - math.cos(min(t / 0.34, 1) * math.pi / 2)) - max(0.0, t - 0.34) / 0.66 * 0.255
            rx = np.interp(t, [0, .34, .62, .80, 1], [.012, .110, .104, .098, .150]) * s
            ry = np.interp(t, [0, .34, .62, .80, 1], [.012, .134, .122, .118, .158]) * s
            tip = 0.030 * gauss(t - 0.16, 0.16) * max(0.0, -math.cos(q)) ** 2 * -1
            C[i, j] = [math.sin(q) * rx, -math.cos(q) * ry + 0.010 + 0.040 * gauss(t - 0.10, 0.18) + 0.016 * step(0.75, 1.0, t), z]
    HW = [({"Head": 1.0} if i < 10 else {"Head": 0.35, "neck_01": 0.35, "spine_03": 0.30}) for i in range(rows) for j in range(cols)]
    out["head"].append(Piece("hood", C, LEATHER, HW, False, lambda u, v, UU, VV: 0.0020 * gauss(np.abs(UU - 0.5), 0.008) - 0.0014 * gauss(np.abs(UU - 0.5) - 0.02, 0.005), rust=0.4, shine=0.25))
    face = np.concatenate([C[::-1, 0], C[1:, -1]]) if False else np.concatenate([C[4:, 0][::-1], C[4:, -1]])
    brow = np.array([C[4, 0] * (1 - k) + C[4, -1] * k + np.array([0, -0.012 * math.sin(k * math.pi), 0.030 * math.sin(k * math.pi)]) for k in np.linspace(0.08, 0.92, 9)])
    edge = np.concatenate([C[4:, 0][::-1], brow, C[4:, -1]])
    F_ = rim(np.stack([edge, edge * 0.999 + np.array([0, 0.0005, 0])]), 0.0150 * s, False, 8, "top")
    rng = np.random.default_rng(3)
    F_ += rng.normal(0, 0.0022, F_.shape)
    n_ = F_.shape[0]
    out["head"].append(Piece("fur_face", F_, FUR, [({"Head": 1.0} if 5 < i < n_ - 6 else {"Head": 0.5, "neck_01": 0.3, "spine_03": 0.2}) for i in range(n_) for j in range(F_.shape[1])], False, pelt, rust=0.2, shine=0.05))
    # The jerkin: panels of hide laced down the front.
    z1, z0 = J["neck_01"][2] - 0.125 * s, J["pelvis"][2] + 0.040
    T = wrap(B, (0, 0.018, z1), (0, 0.018, z0), (0, -1, 0), 360, 16, 44, 0.017, None, 0.34, 0.205 * s, 0.10, (1.4, 2.0))

    def panels(u, v, UU, VV):
        h = np.zeros(np.shape(UU))
        for x in (0.30, 0.70, 0.13, 0.87):
            h = h - 0.0022 * gauss(np.abs(UU - x), 0.004) + 0.0010 * (np.abs(np.abs(UU - x) - 0.012) < 0.002) * (np.sin(v * 2 * np.pi / 0.012) > 0)
        gap = gauss(np.abs(UU - 0.5), 0.008)
        lace = np.maximum(gauss(np.abs(UU - 0.5) - np.abs(((v / 0.034) % 1) - 0.5) * 0.050, 0.0032), 0) * (np.abs(UU - 0.5) < 0.026) * (VV < 0.86)
        return h - 0.0040 * gap + 0.0030 * lace
    out["chest"].append(Piece("jerkin", T, LEATHER, None, True, panels, rust=0.45, shine=0.30))
    knee = J["calf_l"][2] + 0.185
    for name, a0, a1 in (("skirt_F_L", 6, 60), ("skirt_S_L", 63, 117), ("skirt_B_L", 120, 176)):
        S = np.zeros((7, 9, 3))
        for i in range(7):
            t = i / 6
            for j in range(9):
                q = math.radians(a0 + (a1 - a0) * j / 8)
                rx = (0.184 + 0.060 * t) * s
                ry = (0.138 + 0.058 * t) * s if q < math.pi / 2 else (0.161 + 0.052 * t) * s
                S[i, j] = [math.sin(q) * rx, -math.cos(q) * ry + 0.018, z0 + 0.014 - t * (z0 - knee) * (0.94 + 0.06 * math.sin(math.pi * j / 8))]
        k = Piece(name, S, LEATHER, "skirt", lift=lambda u, v, UU, VV: 0.0012 * (gauss(np.minimum(UU, 1 - UU) - 0.07, 0.012) + gauss(1 - VV - 0.06, 0.012)), rust=0.55, shine=0.25)
        out["chest"] += [k, mirrored(k)]
    zz = z0 + 0.048
    N = wrap(B, (0, 0.018, zz + 0.024), (0, 0.018, zz - 0.024), (0, -1, 0), 360, 4, 44, 0.027, None, 0.34, 0.205 * s, 0.10, (0.8, 2.0))
    out["chest"].append(Piece("belt", N, LEATHER, None, True, lambda u, v, UU, VV: 0.0012 * (np.abs(np.abs(VV - 0.5) - 0.34) < 0.05) * (np.sin(UU * 360) > 0), rust=0.5, shine=0.35))
    c, n = on(N, 0.03, 0.5, 0.004)
    out["chest"].append(Piece("belt_buckle", dome(c, n, 0.026, 0.28, 4, 14), TRIM, None, trim=1.0))
    # The mantle: a wolf's pelt over both shoulders, pinned at the breast.
    M = np.zeros((13, 48, 3))
    for i in range(13):
        t = i / 12
        for j in range(48):
            q = -math.pi + TAU * j / 48
            z = J["neck_01"][2] + 0.052 * s - t * (0.205 + 0.045 * abs(math.cos(q)) + (0.060 if abs(q) > 2.2 else 0.0)) * s
            rx = (0.092 + 0.150 * step(0.10, 0.85, t)) * s
            ry = (0.098 + (0.052 if abs(q) < math.pi / 2 else 0.084) * step(0.08, 1.0, t)) * s
            M[i, j] = [math.sin(q) * rx, -math.cos(q) * ry + 0.022, z]
    for i in range(2, 13):
        for j in range(48):
            p = M[i, j]
            c = np.array([0, 0.03, p[2] - 0.02])
            dd = p - c
            L = np.linalg.norm(dd)
            M[i, j] = c + dd / L * max(L, min(B.reach(c, dd / L, 0.262), 0.248) + 0.030)
    M = tufts(M, 0.040, 6, 0.62)
    M += np.random.default_rng(8).normal(0, 0.0020, M.shape)
    out["chest"].append(Piece("mantle", M, FUR, None, True, pelt, rust=0.2, shine=0.05))
    for sg in (1,):
        c, n = on(M, 0.0, 0.66, 0.006)
        out["chest"].append(Piece("pin", dome(c, n, 0.022, 0.30, 4, 14), TRIM, None, trim=1.0))
    ua, la, ha = J["upperarm_l"], J["lowerarm_l"], J["hand_l"]
    x0, L = ua[0], la[0] - ua[0]
    at = lambda x: (x, ua[1], ua[2])
    C = wrap(B, at(x0 - 0.030 * s), at(x0 + 0.52 * L), (0, 0, 1), 214, 11, 21, 0.020, lambda u, v: 0.020 * np.sin(np.pi * np.clip(v * 0.8, 0, 1)) + 0.004, 0.20, 0.088, 0.055, (1.6, 2.2))
    rr = np.random.default_rng(4)
    C[-1, :, 0] += rr.random(21) * 0.030
    C += rr.normal(0, 0.0016, C.shape)
    p = Piece("fur_cup_L", C, FUR, {"upperarm_l": 0.66, "clavicle_l": 0.34}, False, pelt, rust=0.2, shine=0.05)
    out["chest"] += [p, mirrored(p)]
    # Forearms: hide wrapped with thongs, fur at the elbow.
    AT = lambda x: (x, la[1], la[2])
    fa = ha[0] - la[0]
    FORE = {"lowerarm_l": 1.0}
    cross = lambda u, v, UU, VV: 0.0024 * np.maximum(gauss(np.abs(((UU * 2 + VV * 2.5) % 1) - 0.5), 0.035), gauss(np.abs(((UU * 2 - VV * 2.5) % 1) - 0.5), 0.035))
    N = wrap(B, AT(la[0] + 0.16 * fa), AT(la[0] + 0.94 * fa), (0, 1, 0), 360, 9, 22, 0.007, None, 0.18, 0.070, 0.030, (1.6, 2.0))
    m = Piece("bracer_L", N, LEATHER, FORE, True, cross, rust=0.45, shine=0.3)
    out["hands"] += [m, mirrored(m)]
    N = wrap(B, AT(la[0] + 0.02 * fa), AT(la[0] + 0.26 * fa), (0, 1, 0), 360, 5, 24, 0.013, lambda u, v: 0.007 * np.sin(np.pi * v), 0.18, 0.074, 0.034, (1.2, 2.0))
    N += rr.normal(0, 0.0020, N.shape)
    m = Piece("fur_cuff_L", N, FUR, FORE, True, pelt, rust=0.2, shine=0.05)
    out["hands"] += [m, mirrored(m)]
    out["hands"].append(("glove", LEATHER))
    # Legs: bound shins and fur over the boot tops.
    kn, an = J["calf_l"], J["foot_l"]
    LG = lambda z: (kn[0], kn[1] + 0.004, z)
    SHIN = {"calf_l": 1.0}
    N = wrap(B, LG(kn[2] - 0.085), LG(an[2] + 0.045), (0, -1, 0), 360, 11, 24, 0.008, None, 0.20, 0.128, 0.045, (1.8, 2.0))
    m = Piece("greave_L", N, LEATHER, SHIN, True, cross, rust=0.55, shine=0.28)
    out["legs"] += [m, mirrored(m)]
    N = wrap(B, LG(kn[2] - 0.030), LG(kn[2] - 0.135), (0, -1, 0), 360, 6, 26, 0.014, lambda u, v: 0.010 * np.sin(np.pi * v), 0.20, 0.132, 0.05, (1.2, 2.0))
    N = tufts(N, 0.026, 9, 0.5)
    N += rr.normal(0, 0.0020, N.shape)
    m = Piece("fur_top_L", N, FUR, SHIN, True, pelt, rust=0.2, shine=0.05)
    out["legs"] += [m, mirrored(m)]
    N = wrap(B, LG(kn[2] + 0.062), LG(kn[2] - 0.045), (0, -1, 0), 176, 8, 15, 0.010, lambda u, v: 0.012 * np.sin(np.pi * v), 0.20, 0.108, 0.05, (1.6, 2.0))
    m = Piece("knee_L", N, LEATHER, {"calf_l": 0.5, "thigh_l": 0.5}, False, lambda u, v, UU, VV: 0.0014 * gauss(np.minimum(np.minimum(UU, 1 - UU), np.minimum(VV, 1 - VV)) - 0.10, 0.02), rust=0.5, shine=0.3)
    out["legs"] += [m, mirrored(m)]
    return out
