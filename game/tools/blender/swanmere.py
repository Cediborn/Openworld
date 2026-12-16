"""Swanmere Castle's stonework, modelled in Blender for scripts/chateau.gd.

    python swanmere.py            (bpy from pip, or: blender -b -P swanmere.py)

Writes assets/sites/swanmere.glb: the outside of the castle (walls cut stone by
stone, towers with machicolations and battlements, slate roofs with dormers,
timber framing, gatehouse, moat wall, bridge, fountain) and the window walls'
inner faces. Colliders, rooms, floors, partitions and lights stay in
chateau.gd, whose measurements are repeated below: change both together.

Coordinates are the game's: x, y up from the courtyard, +z to the gate. Objects
are named <chunk>_<near|far>_<slot>; chateau.gd gives each slot its material
and swaps near for far with distance. The far set is also what casts shadows.
Vertex colours carry each stone's tone, the joints, the weathering and baked
ambient occlusion. Only the slates use UVs; the rest is mapped in world space.

(site_kit.py builds whole sites with painted textures; here the joints are
real, so this has its own small set of shapes.)
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/sites/swanmere.glb")

# ---- chateau.gd's measurements ----
W, D, R, T = 40.0, 32.0, 7.0, 0.7
H1, H2, RISE = 4.6, 3.6, 5.5
TR, TH = 4.2, 14.6
ISLE_W, ISLE_D = 50.0, 42.0
GATE = (3.6, 3.9)
DOOR = (1.7, 2.7)
UP_DOOR_Z = 0.8
WATER = -1.9              # moat level, from the courtyard
BRIDGE_LEN = 19.5         # z from the island to the bank
BRIDGE_RISE = 0.5734      # the bank is this much higher (chateau.gd shears the bridge to fit)
KERB_N, KERB_R = 56, 38.4
HW, HD, IX, IZ = W / 2, D / 2, W / 2 - R, D / 2 - R
RO = TR + T / 2           # a tower's outside radius
EAVE = H1 + H2

# ---- colours (linear, multiply the texture) ----
PALE = (0.98, 0.95, 0.89)      # dressed stone: quoins, surrounds, copings
FIELD = (0.74, 0.71, 0.65)     # the wall stones
JOINT = (0.40, 0.37, 0.32)
LEAD = (0.2, 0.21, 0.23)
IRON = (0.05, 0.05, 0.055)
GILT = (0.75, 0.48, 0.16)
OAK = (0.95, 0.9, 0.85)
DOOR_OAK = (1.0, 0.8, 0.6)
CREAM = (1.0, 0.96, 0.88)
FAR_STONE = (0.9, 0.9, 0.95)
WHITE = (1.0, 1.0, 1.0)

rnd = random.Random(1207)
V3 = lambda x, y, z: np.array((x, y, z), float)
UP = V3(0, 1, 0)
unit = lambda v: v / max(1e-9, float(np.linalg.norm(v)))
mul = lambda c, k: tuple(a * k for a in c)
mix = lambda a, b, t: tuple(x + (y - x) * t for x, y in zip(a, b))


# ---------- Mesh store ----------

class Store:
    """Vertices, normals, colours, UVs and faces for one exported object."""
    def __init__(self):
        self.v, self.n, self.c, self.uv, self.f = [], [], [], [], []

store = {}

def room_of(p):
    """The room a point of a window wall's inner side belongs to, or None (chateau.gd, _room_defs)."""
    x, y, z = p
    if not -0.1 < y < EAVE + 0.01:
        return None
    ax, az = abs(x), abs(z)
    if math.hypot(ax - HW, az - HD) < RO - 0.2 and y < H1 + 0.01 and (ax > HW - 0.4 or az > HD - 0.4):
        return "Bay" + ("S" if z > 0 else "N") + ("E" if x > 0 else "W")
    e = 0.075 if y < H1 else -0.115         # just inside the glass
    if ax > HW + e or az > HD + e or (ax < IX + 0.115 and az < IZ + 0.115):
        return None
    if y > H1:
        return "Upper" + (("S" if z > 0 else "N") if az > IZ else ("E" if x > 0 else "W"))
    if az > IZ:
        return ("Hall" if x < -5 else "Kitchen" if x < 4 else "Chapel") if z < 0 else ("Guard" if x < -2 else "Guest" if x > 2 else "Passage")
    return "Stores" if x > 0 else "Armory"


def add(part, slot, pts, normals, cols, faces, uvs=None):
    if part[1] == "near" and part[0][:5] in ("Range", "Tower") and slot not in ("slate", "glass"):
        room = room_of(np.mean(np.array(pts), 0))     # what faces a room is that room's own object, lit by its lamps
        if room:
            part = ("In" + room, "near")
    s = store.setdefault((part[0], part[1], slot), Store())
    k = len(s.v)
    s.v.extend(pts)
    s.n.extend(normals)
    s.c.extend(cols)
    s.uv.extend(uvs if uvs else [(0.0, 0.0)] * len(pts))
    s.f.extend(tuple(i + k for i in f) for f in faces)


# ---------- Frames: where a wall's (along, up, out) lies in the castle ----------

class Flat:
    """A wall plane. `face` is the way it looks; u runs along it, left to right seen from outside."""
    AX = {"+z": ((1, 0, 0), (0, 0, 1)), "-z": ((-1, 0, 0), (0, 0, -1)), "+x": ((0, 0, -1), (1, 0, 0)), "-x": ((0, 0, 1), (-1, 0, 0))}

    def __init__(self, face, at, y=0.0, centre=0.0):
        u, n = Flat.AX[face]
        self.U, self.N = V3(*u), V3(*n)
        self.O = self.N * at + self.U * (centre * float(self.U.sum())) + UP * y
        self.curved = False

    def p(self, u, v, d=0.0):
        return self.O + self.U * u + UP * v + self.N * d

    def axes(self, u):
        return self.U, self.N

    def u_of(self, along):
        """The frame's u for a world x (or z) along the wall."""
        return along * float(self.U.sum())


class Round:
    """A round wall. u is the arc length at its radius, from angle a0 (0 = +x, towards +z)."""
    def __init__(self, cx, cz, r, a0=0.0):
        self.cx, self.cz, self.r, self.a0 = cx, cz, r, a0
        self.curved = True

    def p(self, u, v, d=0.0):
        a = self.a0 - u / self.r
        return V3(self.cx + (self.r + d) * math.cos(a), v, self.cz + (self.r + d) * math.sin(a))

    def axes(self, u):
        a = self.a0 - u / self.r
        return V3(math.sin(a), 0, -math.cos(a)), V3(math.cos(a), 0, math.sin(a))


def tangent(rf, u, y=0.0):
    """A flat frame touching a round wall at u (for its windows)."""
    f = Flat("+z", 0.0)
    f.U, f.N = rf.axes(u)
    f.O = rf.p(u, y)
    return f


# ---------- Shapes ----------

def quad(part, slot, pts, col, uvs=None, n=None):
    if n is None:
        n = unit(np.cross(pts[1] - pts[0], pts[2] - pts[0]))
    cols = col if isinstance(col, list) else [col] * len(pts)
    add(part, slot, pts, [n] * len(pts), cols, [tuple(range(len(pts)))], uvs)


def pad(part, slot, f, q, d0, d1, b, col, edge=None, jit=0.0):
    """A block standing out of a wall: the (u, v) quad q (anticlockwise) at depth d0,
    its face drawn in by b at d1. Eight shared vertices: the edges shade round and worn."""
    cu = sum(p[0] for p in q) / 4.0
    cv = sum(p[1] for p in q) / 4.0
    pts, ns = [], []
    U, N = f.axes(cu)
    for u, v in q:
        pts.append(f.p(u, v, d0))
        s = U * (u - cu) / max(0.05, abs(u - cu)) + UP * (v - cv) / max(0.05, abs(v - cv))
        ns.append(unit(N + s * 0.75))
    for k, (u, v) in enumerate(q):
        a, c = q[k - 1], q[(k + 1) % 4]
        e1 = np.array(a) - np.array((u, v))
        e2 = np.array(c) - np.array((u, v))
        i = np.array((u, v)) + e1 / max(1e-6, np.hypot(*e1)) * b + e2 / max(1e-6, np.hypot(*e2)) * b
        pts.append(f.p(i[0] + rnd.uniform(-jit, jit), i[1] + rnd.uniform(-jit, jit), d1 + rnd.uniform(-jit, jit)))
        ns.append(unit(N + (ns[k] - N) * 0.12))
    add(part, slot, pts, ns, [edge or mul(col, 0.62)] * 4 + [col] * 4,
        [(4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])


def rect(u0, v0, u1, v1):
    return [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]


def beam(part, f, a, b, w, d=0.06, col=OAK, d0=0.0):
    """A timber from a to b (u, v) on a wall."""
    a, b = np.array(a, float), np.array(b, float)
    t = (b - a) / np.hypot(*(b - a))
    s = np.array((-t[1], t[0])) * w / 2
    k = rnd.uniform(0.75, 1.15)
    pad(part, "timber", f, [tuple(a - s), tuple(b - s), tuple(b + s), tuple(a + s)], d0, d, 0.014, mul(col, k), mul(col, k * 0.6))


def block(part, slot, c, s, col, yaw=0.0, b=0.02, axes=None, skip=()):
    """A free-standing block with worn edges: centre, size (x, y, z), turned by yaw."""
    if axes is None:
        ca, sa = math.cos(yaw), math.sin(yaw)
        axes = (V3(ca, 0, -sa), UP, V3(sa, 0, ca))
    h = [s[0] / 2.0, s[1] / 2.0, s[2] / 2.0]
    b = min(b, min(h) * 0.45)
    c = np.asarray(c, float)
    pts, ns, idx = [], [], {}
    for ax in range(3):
        for sg in (-1, 1):
            o = [a for a in range(3) if a != ax]
            for s1 in (-1, 1):
                for s2 in (-1, 1):
                    e = [0, 0, 0]
                    e[ax], e[o[0]], e[o[1]] = sg, s1, s2
                    q = c + axes[ax] * sg * h[ax] + axes[o[0]] * s1 * (h[o[0]] - b) + axes[o[1]] * s2 * (h[o[1]] - b)
                    idx[(ax, tuple(e))] = len(pts)
                    pts.append(q)
                    ns.append(axes[ax] * sg)
    faces = []
    for ax in range(3):
        o = [a for a in range(3) if a != ax]
        for sg in (-1, 1):
            if (ax, sg) in skip:
                continue
            def e(s1, s2):
                q = [0, 0, 0]
                q[ax], q[o[0]], q[o[1]] = sg, s1, s2
                return idx[(ax, tuple(q))]
            faces.append((e(-1, -1), e(1, -1), e(1, 1), e(-1, 1)))
    for ax in range(3):   # the edges that run along ax
        o = [a for a in range(3) if a != ax]
        for s1 in (-1, 1):
            for s2 in (-1, 1):
                if (o[0], s1) in skip or (o[1], s2) in skip:
                    continue
                def g(face, along):
                    q = [0, 0, 0]
                    q[ax], q[o[0]], q[o[1]] = along, s1, s2
                    return idx[(face, tuple(q))]
                faces.append((g(o[0], -1), g(o[0], 1), g(o[1], 1), g(o[1], -1)))
    for s1 in (-1, 1):
        for s2 in (-1, 1):
            for s3 in (-1, 1):
                if (0, s1) in skip or (1, s2) in skip or (2, s3) in skip:
                    continue
                faces.append(tuple(idx[(a, (s1, s2, s3))] for a in range(3)))
    add(part, slot, pts, ns, [col] * len(pts), faces)


def mould(part, slot, f, u0, u1, prof, col, caps=True):
    """A moulding along a wall: the profile [(out, up), ...], from its foot up and round to the top."""
    n = max(1, int(abs(u1 - u0) / (0.75 if f.curved else 2.2)))
    for (d0, v0), (d1, v1) in zip(prof, prof[1:]):
        pts, ns = [], []
        t = np.array((d1 - d0, v1 - v0))
        nd = np.array((t[1], -t[0])) / max(1e-6, np.hypot(*t))
        for k in range(n + 1):
            u = u0 + (u1 - u0) * k / n
            _, N = f.axes(u)
            for d, v in ((d0, v0), (d1, v1)):
                pts.append(f.p(u, v, d))
                ns.append(N * nd[0] + UP * nd[1])
        add(part, slot, pts, ns, [col] * len(pts), [(2 * k, 2 * k + 2, 2 * k + 3, 2 * k + 1) for k in range(n)])
    if caps and not f.curved:
        for u, s in ((u0, -1), (u1, 1)):
            add(part, slot, [f.p(u, v, d) for d, v in prof], [f.U * s] * len(prof), [col] * len(prof), [tuple(range(len(prof)))])


def lathe(part, slot, cx, cz, prof, n, col, a0=0.0, a1=math.tau, smooth=False):
    """Turns the profile [(radius, y), ...] (up the outside, over, down the inside)."""
    steps = [k for k in range(n + 1)]
    cols = col if isinstance(col, list) else [col] * len(prof)
    nds = []
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        l = max(1e-6, math.hypot(r1 - r0, y1 - y0))
        nds.append(np.array(((y1 - y0) / l, -(r1 - r0) / l)))
    for i, ((r0, y0), (r1, y1)) in enumerate(zip(prof, prof[1:])):
        na = nb = nds[i]
        if smooth:
            na = nds[i] if i == 0 else unit(nds[i] + nds[i - 1])
            nb = nds[i] if i == len(nds) - 1 else unit(nds[i] + nds[i + 1])
        pts, ns, cc = [], [], []
        for k in steps:
            a = a0 + (a1 - a0) * k / n
            rad = V3(math.cos(a), 0, math.sin(a))
            pts += [V3(cx, y0, cz) + rad * r0, V3(cx, y1, cz) + rad * r1]
            ns += [rad * na[0] + UP * na[1], rad * nb[0] + UP * nb[1]]
            cc += [cols[i], cols[i + 1]]
        add(part, slot, pts, ns, cc, [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(n)])


def panel(part, slot, f, u0, u1, v0, v1, d, col, holes=(), step=1.3, inside=False):
    """A plain wall face at depth d with rectangular holes [(u0, v0, u1, v1)]."""
    def cuts(lo, hi, marks, st):
        e = sorted({lo, hi, *[m for m in marks if lo < m < hi]})
        out = [e[0]]
        for a, b in zip(e, e[1:]):
            k = max(1, round((b - a) / st))
            out += [a + (b - a) * (i + 1) / k for i in range(k)]
        return out
    walls = [s * a for a in (5.0, 4.0, 2.3, IZ, IX) for s in (-1, 1)] if inside else []      # (cut where rooms meet)
    us = cuts(u0, u1, [h[0] for h in holes] + [h[2] for h in holes] + walls, step)
    vs = cuts(v0, v1, [h[1] for h in holes] + [h[3] for h in holes], step)
    sg = -1.0 if inside else 1.0
    pts, ns = [], []
    for v in vs:
        for u in us:
            pts.append(f.p(u, v, d))
            ns.append(f.axes(u)[1] * sg)
    faces = []
    for j in range(len(vs) - 1):
        for i in range(len(us) - 1):
            cu, cv = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
            if any(h[0] < cu < h[2] and h[1] < cv < h[3] for h in holes):
                continue
            a = j * len(us) + i
            faces.append((a, a + 1, a + 1 + len(us), a + len(us)))
    if inside:
        for q in faces:
            add(part, slot, [pts[k] for k in q], [ns[k] for k in q], [col] * 4, [(0, 1, 2, 3)])
    else:
        add(part, slot, pts, ns, [col] * len(pts), faces)


def stone_tone(base=FIELD):
    k = rnd.uniform(0.82, 1.16)
    c = mul(base, k)
    r = rnd.random()
    if r < 0.08:
        c = mix(c, (0.86, 0.66, 0.42), 0.45)      # an ochre one
    elif r < 0.2:
        c = mix(c, (0.5, 0.52, 0.53), 0.5)        # a grey one
    elif r < 0.27:
        c = mul(c, 0.78)
    return c


def stones(part, f, u0, u1, v0, v1, holes=(), course=0.39, length=0.82, quoins=(False, False), base=FIELD, proud=0.05, top=None):
    """Coursed stonework filling a wall face, every stone its own block. Courses line up
    with the holes' sills and heads. quoins: pale corner stones at (start, end).
    top(v): the wall's end in u at that height (a raking top)."""
    marks = sorted({v0, v1, *[h[1] for h in holes if v0 < h[1] < v1], *[h[3] for h in holes if v0 < h[3] < v1]})
    rows = [v0]
    for a, b in zip(marks, marks[1:]):
        k = max(1, round((b - a) / course))
        ws = [rnd.uniform(0.82, 1.2) for _ in range(k)]
        for w in ws:
            rows.append(rows[-1] + (b - a) * w / sum(ws))
        rows[-1] = b
    for j, (a, b) in enumerate(zip(rows, rows[1:])):
        mid = (a + b) / 2
        hi = min(u1, top(b)) if top else u1
        gaps = sorted((h[0], h[2]) for h in holes if h[1] < mid < h[3])
        spans, at = [], u0
        for g0, g1 in gaps:
            if g0 - at > 0.02:
                spans.append((at, min(g0, hi)))
            at = max(at, g1)
        if hi - at > 0.02:
            spans.append((at, hi))
        for s0, s1 in spans:
            u = s0
            first = True
            while u < s1 - 1e-6:
                l = length * rnd.uniform(0.62, 1.35) * (0.6 if first and j % 2 else 1.0)
                q0 = quoins[0] and abs(u - u0) < 1e-6
                if q0:
                    l = 0.72 if j % 2 else 0.42
                e = u + l
                tail = (0.42 if j % 2 else 0.72) if quoins[1] and abs(s1 - u1) < 1e-6 else 0.0
                q1 = False
                if tail and u >= s1 - tail - 1e-6:
                    e, q1 = s1, True
                elif tail and e > s1 - tail - 0.3:
                    e = s1 - tail
                elif not tail and s1 - e < 0.32:
                    e = s1
                q = q0 or q1
                c = mul(PALE, rnd.uniform(0.86, 1.0)) if q else stone_tone(base)
                pad(part, "ashlar", f, rect(u, a, e, b), 0.0, proud * rnd.uniform(0.6, 1.25) + (0.025 if q else 0.0),
                    rnd.uniform(0.014, 0.026), c, JOINT, 0.006)
                u = e
                first = False


def arch(kind, a, rise, n):
    """Points of an arch from its left springing to its right one, around u = 0, v = 0."""
    out = []
    for k in range(n + 1):
        t = math.pi * (1.0 - k / n)
        if kind == "round":
            out.append((a * math.cos(t), rise * math.sin(t)))
        else:   # pointed: two arcs struck from the far side
            x = -a + 2 * a * k / n
            rr = (a * a + rise * rise) / (2 * a)
            out.append((x, math.sqrt(max(0.0, rr * rr - (abs(x) + rr - a) ** 2))))
    return out


def voussoirs(part, f, uc, vs, pts, t, d0, d1, col=PALE, key=False):
    """A ring of arch stones round the curve pts (relative to uc, vs), t thick."""
    out = []
    for k, (u, v) in enumerate(pts):
        a, b = pts[max(0, k - 1)], pts[min(len(pts) - 1, k + 1)]
        nrm = np.array((-(b[1] - a[1]), b[0] - a[0]))
        nrm = nrm / np.hypot(*nrm)
        out.append((u + nrm[0] * t, v + nrm[1] * t))
    for k in range(len(pts) - 1):
        q = [pts[k], pts[k + 1], out[k + 1], out[k]]
        big = key and k == (len(pts) - 1) // 2
        pad(part, "ashlar", f, [(uc + u, vs + v) for u, v in q], d0, d1 + (0.05 if big else 0.0), 0.018, mul(col, rnd.uniform(0.86, 1.04)), JOINT)


def arch_fill(part, slot, f, uc, vs, pts, v_top, d, col, depth=0.0, inner=None):
    """The wall between an arch and the flat line v_top over it, and its underside back to depth."""
    for (u0, v0), (u1, v1) in zip(pts, pts[1:]):
        quad(part, slot, [f.p(uc + u0, vs + v0, d), f.p(uc + u1, vs + v1, d), f.p(uc + u1, v_top, d), f.p(uc + u0, v_top, d)], col)
        if depth:
            quad(part, slot, [f.p(uc + u0, vs + v0, d), f.p(uc + u0, vs + v0, d - depth), f.p(uc + u1, vs + v1, d - depth), f.p(uc + u1, vs + v1, d)], mul(col, 0.8))
        if inner is not None:
            quad(part, inner[0], [f.p(uc + u1, vs + v1, d - depth), f.p(uc + u0, vs + v0, d - depth), f.p(uc + u0, v_top, d - depth), f.p(uc + u1, v_top, d - depth)], inner[1])


def glazing(part, f, u0, v0, u1, v1, d, both, lights=2, transom=0.6, bar=0.1, slot="ashlar", col=PALE, curve=None):
    """Leaded lights behind a mullion and a transom. curve: (uc, vs, pts) clips the head."""
    top = lambda u: v1
    if curve:
        uc, vs, pts = curve
        def top(u):
            for (a, x), (b, y) in zip(pts, pts[1:]):
                if uc + a <= u <= uc + b:
                    return vs + x + (y - x) * (u - uc - a) / (b - a)
            return vs
    us = [u0 + (u1 - u0) * k / 8 for k in range(9)] if curve else [u0, u1]
    for a, b in zip(us, us[1:]):
        q = [f.p(a, v0, d), f.p(b, v0, d), f.p(b, top(b), d), f.p(a, top(a), d)]
        quad(part, "glass", q, WHITE)
        if both:
            quad(part, "day", [q[1], q[0], q[3], q[2]], WHITE)     # seen from the room: the sky outside
    def came(a, b):
        a, b = np.array(a, float), np.array(b, float)
        t = (b - a) / max(1e-6, np.hypot(*(b - a)))
        s = np.array((-t[1], t[0])) * 0.014
        for sg, dd in ((1, d + 0.012), (-1, d - 0.012)):
            if sg < 0 and not both:
                continue
            q = [f.p(*p, dd) for p in (a - s, b - s, b + s, a + s)]
            quad(part, "metal", q if sg > 0 else q[::-1], LEAD)
    w = (u1 - u0) / lights
    for k in range(lights):
        for j in ((1, 2) if slot == "ashlar" else (1,)):
            u = u0 + w * (k + j / (3 if slot == "ashlar" else 2))
            came((u, v0), (u, top(u)))
    rows = max(2, int((v1 - v0) / 0.3))
    for k in range(1, rows):
        v = v0 + (v1 - v0) * k / rows
        a, b = u0, u1
        if curve and v > vs:
            inside = [u0 + (u1 - u0) * i / 40 for i in range(41) if top(u0 + (u1 - u0) * i / 40) > v]
            if not inside:
                continue
            a, b = inside[0], inside[-1]
        came((a, v), (b, v))
    for k in range(1, lights):
        u = u0 + w * k
        pad(part, slot, f, rect(u - bar / 2, v0, u + bar / 2, top(u)), d, d + 0.1, 0.02, col)
        if both:
            block(part, slot, f.p(u, (v0 + top(u)) / 2, d - 0.04), (bar, top(u) - v0, 0.07), col, axes=(f.U, UP, f.N), b=0.01)
    if transom:
        v = v0 + (v1 - v0) * transom
        pad(part, slot, f, rect(u0, v - bar / 2, u1, v + bar / 2), d, d + 0.1, 0.02, col)
        if both:
            block(part, slot, f.p((u0 + u1) / 2, v, d - 0.04), (u1 - u0, bar, 0.07), col, axes=(f.U, UP, f.N), b=0.01)


def reveal(part, slot, f, u0, v0, u1, v1, d0, d1, col, head=True):
    """The four sides of an opening, from depth d0 in to d1."""
    sides = [((u0, v0), (u0, v1)), ((u1, v1), (u1, v0)), ((u1, v0), (u0, v0))]
    if head:
        sides.append(((u0, v1), (u1, v1)))
    for a, b in sides:
        quad(part, slot, [f.p(*a, d0), f.p(*b, d0), f.p(*b, d1), f.p(*a, d1)][::-1], mul(col, 0.85))


def stone_window(part, f, u, v0, w, h, through=False, lights=2, kind=None, glow=0.27):
    """A dressed stone window: long-and-short jambs, sill, head and drip mould."""
    u0, u1, v1 = u - w / 2, u + w / 2, v0 + h
    n = max(3, round(h / 0.34))
    for s in (-1, 1):
        for k in range(n):
            l = 0.34 if k % 2 else 0.2
            e = u1 if s > 0 else u0
            q = rect(e, v0 + h * k / n, e + l, v0 + h * (k + 1) / n) if s > 0 else rect(e - l, v0 + h * k / n, e, v0 + h * (k + 1) / n)
            pad(part, "ashlar", f, q, -0.02, 0.085, 0.016, mul(PALE, rnd.uniform(0.86, 1.0)), JOINT)
    mould(part, "ashlar", f, u0 - 0.28, u1 + 0.28, [(0.0, v0 - 0.2), (0.13, v0 - 0.14), (0.15, v0 - 0.05), (-0.04, v0 + 0.02)], mul(PALE, 0.95))
    if kind:      # an arched head inside the same rectangle
        rise = min(w * (0.8 if kind == "pointed" else 0.42), h * 0.5)
        vs = v1 - rise
        pts = arch(kind, w / 2, rise, 10)
        arch_fill(part, "ashlar", f, u, vs, pts, v1, 0.03, PALE, 0.03 + glow)
        voussoirs(part, f, u, vs, pts, 0.24, 0.0, 0.1)
        reveal(part, "ashlar", f, u0, v0, u1, vs, 0.05, -glow, PALE, False)
        glazing(part, f, u0, v0, u1, v1, -glow, through, lights, 0.0, 0.09, curve=(u, vs, pts))
        if through:     # seen from the room, the head is square over a stone tympanum
            for (a, x), (b, y) in zip(pts, pts[1:]):
                quad(part, "ashlar", [f.p(u + b, vs + y, -glow - 0.02), f.p(u + a, vs + x, -glow - 0.02), f.p(u + a, v1, -glow - 0.02), f.p(u + b, v1, -glow - 0.02)], PALE)
    else:
        for k in range(3):      # a flat arch of three stones
            a, b = u0 - 0.2 + (w + 0.4) * k / 3, u0 - 0.2 + (w + 0.4) * (k + 1) / 3
            lean = 0.07
            pad(part, "ashlar", f, [(a + (lean if k == 1 else 0), v1), (b - (lean if k == 1 else 0), v1), (b + (lean if k < 2 else 0), v1 + 0.34), (a - (lean if k > 0 else 0), v1 + 0.34)],
                -0.02, 0.1 + (0.03 if k == 1 else 0), 0.016, mul(PALE, rnd.uniform(0.9, 1.0)), JOINT)
        mould(part, "ashlar", f, u0 - 0.3, u1 + 0.3, [(0.0, v1 + 0.34), (0.16, v1 + 0.38), (0.16, v1 + 0.44), (0.0, v1 + 0.52)], mul(PALE, 0.9))
        reveal(part, "ashlar", f, u0, v0, u1, v1, 0.05, -glow, PALE)
        glazing(part, f, u0, v0, u1, v1, -glow, through, lights, 0.62 if h > 1.2 else 0.0)
    if through:
        reveal(part, "stone", f, u0, v0, u1, v1, -glow - 0.01, -T, WHITE)


def arrow_slit(part, f, u, v, h=1.35, cross=True):
    """A loop: a slit (with a cross arm) sunk in a dressed panel, lit from inside at night."""
    w = 0.36
    for s in (-1, 1):
        n = 4
        for k in range(n):
            a, b = v + h * k / n, v + h * (k + 1) / n
            l = w + (0.14 if k % 2 else 0.0)
            q = rect(u + 0.055, a, u + l, b) if s > 0 else rect(u - l, a, u - 0.055, b)
            if cross and k == 2:
                q = [(q[0][0], a + 0.1), (q[1][0], a + 0.1), (q[2][0], b), (q[3][0], b)]
                pad(part, "ashlar", f, rect(u + 0.2, a, u + l, a + 0.1) if s > 0 else rect(u - l, a, u - 0.2, a + 0.1), 0.0, 0.09, 0.008, PALE, JOINT)
            pad(part, "ashlar", f, q, 0.0, 0.09, 0.02, mul(PALE, rnd.uniform(0.86, 1.0)), JOINT)
    pad(part, "ashlar", f, rect(u - 0.45, v + h, u + 0.45, v + h + 0.26), 0.0, 0.1, 0.02, PALE, JOINT)
    pad(part, "ashlar", f, rect(u - 0.45, v - 0.2, u + 0.45, v), 0.0, 0.1, 0.02, PALE, JOINT)
    quad(part, "glass", [f.p(u - 0.21, v, -0.05), f.p(u + 0.21, v, -0.05), f.p(u + 0.21, v + h, -0.05), f.p(u - 0.21, v + h, -0.05)], WHITE)
    reveal(part, "ashlar", f, u - 0.21, v, u + 0.21, v + h, 0.05, -0.05, mul(PALE, 0.5))


# ---------- Slates ----------

def slates(part, surf, t1, ends, sweep=0.36, seg=1.9, lod=False, curve=None):
    """Slates in courses up a roof. surf(u, t) is the roof t metres up from the eave;
    ends(t) = (u0, u1). Each course laps the one below; the far set is one sheet."""
    n = max(1, round(t1 / sweep))
    if lod:
        n = len(curve) - 1 if curve else 1
    for j in range(n):
        t0, tt = (curve[j], curve[j + 1]) if lod and curve else (t1 * j / n, t1 * (j + 1) / n)
        a0, a1 = ends(t0)
        b0, b1 = ends(tt)
        k = 1 if lod else max(1, round((a1 - a0) / seg))
        cut = [i / k for i in range(k + 1)]
        if not lod:
            cut = [0.0] + [c + rnd.uniform(-0.2, 0.2) / k for c in cut[1:-1]] + [1.0]
        for c0, c1 in zip(cut, cut[1:]):
            p = [surf(a0 + (a1 - a0) * c0, t0), surf(a0 + (a1 - a0) * c1, t0), surf(b0 + (b1 - b0) * c1, tt), surf(b0 + (b1 - b0) * c0, tt)]
            nr = np.cross(p[1] - p[0], p[3] - p[0])
            if np.linalg.norm(nr) < 1e-6:
                continue
            nr = unit(nr)
            uv = [(a0 + (a1 - a0) * c0, t0), (a0 + (a1 - a0) * c1, t0), (b0 + (b1 - b0) * c1, tt), (b0 + (b1 - b0) * c0, tt)]
            if lod:
                quad(part, "slate", [q - nr * 0.05 for q in p], mul(WHITE, 0.47), uv, nr)
                continue
            tone = mul(rnd.choice([(0.92, 0.96, 1.0), (1.0, 1.0, 1.0), (0.86, 0.94, 0.95), (0.98, 0.94, 0.95)]), rnd.uniform(0.74, 1.04))
            lift = 0.045 + rnd.uniform(0.0, 0.014)
            low = [p[0] + nr * lift, p[1] + nr * lift]
            quad(part, "slate", [low[0], low[1], p[2] + nr * 0.004, p[3] + nr * 0.004], [mul(tone, 1.04), mul(tone, 1.04), mul(tone, 0.66), mul(tone, 0.66)], uv, nr)
            down = unit(p[0] - p[3])
            quad(part, "slate", [p[0] - nr * 0.01, p[1] - nr * 0.01, low[1], low[0]], mul(tone, 0.45), [(uv[0][0], 0), (uv[1][0], 0), (uv[1][0], 0.04), (uv[0][0], 0.04)], down)


def cone(part, cx, cz, prof, n, lod=False, sweep=0.36):
    """A round slate roof up the profile [(r, y), ...] from the eave."""
    ls = [0.0]
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        ls.append(ls[-1] + math.hypot(r1 - r0, y1 - y0))
    def at(t):
        for k in range(len(ls) - 1):
            if t <= ls[k + 1] + 1e-6:
                f = (t - ls[k]) / (ls[k + 1] - ls[k])
                return prof[k][0] + (prof[k + 1][0] - prof[k][0]) * f, prof[k][1] + (prof[k + 1][1] - prof[k][1]) * f
        return prof[-1]
    rows = ls if lod else [ls[-1] * k / round(ls[-1] / sweep) for k in range(round(ls[-1] / sweep) + 1)]
    for j, (t0, t1) in enumerate(zip(rows, rows[1:])):
        (r0, y0), (r1, y1) = at(t0), at(t1)
        m = n if lod else max(9, min(n, round(math.tau * r0 / 0.95)))
        off = 0.0 if lod else (j % 2) * 0.5
        l = math.hypot(r1 - r0, y1 - y0)
        nr, ny = (y1 - y0) / l, (r0 - r1) / l
        for k in range(m):
            a = [math.tau * (k + off + e) / m for e in (0, 1)]
            rad = [V3(math.cos(x), 0, math.sin(x)) for x in a]
            c = V3(cx, 0, cz)
            lift = -0.05 if lod else 0.045 + rnd.uniform(0, 0.014)
            ns = [x * nr + UP * ny for x in rad]
            lo = [c + x * r0 + UP * y0 + q * lift for x, q in zip(rad, ns)]
            hi = [c + x * r1 + UP * y1 + q * (lift if lod else 0.004) for x, q in zip(rad, ns)]
            rm = (r0 + r1) / 2
            uv = [(a[0] * rm, t0), (a[1] * rm, t0), (a[1] * rm, t1), (a[0] * rm, t1)]
            if lod:
                add(part, "slate", [lo[0], lo[1], hi[1], hi[0]], [ns[0], ns[1], ns[1], ns[0]], [mul(WHITE, 0.56)] * 4, [(0, 1, 2, 3)], uv)
                continue
            tone = mul(rnd.choice([(0.92, 0.96, 1.0), (1.0, 1.0, 1.0), (0.86, 0.94, 0.95)]), rnd.uniform(0.74, 1.04))
            add(part, "slate", [lo[0], lo[1], hi[1], hi[0]], [ns[0], ns[1], ns[1], ns[0]], [mul(tone, 1.04)] * 2 + [mul(tone, 0.66)] * 2, [(0, 1, 2, 3)], uv)
            base = [c + x * r0 + UP * y0 - q * 0.01 for x, q in zip(rad, ns)]
            dn = [x * (r0 - r1) / l - UP * (y1 - y0) / l for x in rad]
            add(part, "slate", [base[0], base[1], lo[1], lo[0]], [dn[0], dn[1], dn[1], dn[0]], [mul(tone, 0.45)] * 4, [(0, 1, 2, 3)], uv)


def finial(part, p, h=1.7, vane=False):
    x, y, z = p
    lathe(part, "metal", x, z, [(0.2, y - 0.35), (0.13, y - 0.05), (0.15, y), (0.06, y + 0.05), (0.05, y + h * 0.3), (0.13, y + h * 0.36), (0.17, y + h * 0.43), (0.13, y + h * 0.5), (0.035, y + h * 0.55), (0.02, y + h), (0.0, y + h + 0.05)],
          8, [LEAD] * 5 + [GILT] * 4 + [LEAD] * 2, smooth=True)
    if vane:    # a swallow-tailed pennon
        v0, v1 = y + h * 0.66, y + h * 0.94
        pts = [(0.03, v0), (0.75, v0 + 0.02), (0.52, (v0 + v1) / 2), (0.75, v1 - 0.02), (0.03, v1)]
        for s in (1, -1):
            q = [V3(x + a, b, z + 0.006 * s) for a, b in pts]
            add(part, "metal", q, [V3(0, 0, s)] * 5, [GILT] * 5, [(0, 1, 2), (0, 2, 4), (2, 3, 4)])


# ---------- Timber framing ----------

def casement(part, f, u, v, w, h):
    """A timber window with leaded lights, through a plaster wall."""
    u0, u1, v1 = u - w / 2, u + w / 2, v + h
    reveal(part, "timber", f, u0, v, u1, v1, 0.03, -0.12, OAK)
    glazing(part, f, u0, v, u1, v1, -0.12, True, 2, 0.64, 0.07, "timber", OAK)
    reveal(part, "plaster", f, u0, v, u1, v1, -0.14, -T, CREAM)
    for a, b in (((u0 - 0.06, v), (u0 - 0.06, v1)), ((u1 + 0.06, v), (u1 + 0.06, v1)), ((u0 - 0.12, v1 + 0.06), (u1 + 0.12, v1 + 0.06))):
        beam(part, f, a, b, 0.13, 0.09)
    mould(part, "timber", f, u0 - 0.2, u1 + 0.2, [(0.0, v - 0.16), (0.16, v - 0.13), (0.17, v - 0.04), (0.02, v + 0.01)], OAK)
    if f.N is not None:     # the sill inside
        block(part, "timber", f.p(u, v - 0.03, -T - 0.02), (w + 0.24, 0.07, 0.2), OAK, axes=(f.U, UP, f.N), b=0.012)


def framed(part, far, f, u0, u1, bays, windows, v0, h, door=None, inner=None):
    """A half-timbered wall face: bays of 1.6 m (or what fits), casements in the given bays,
    braces and crosses in the rest. inner: (u0, u1) of the plaster face in the room."""
    w = (u1 - u0) / bays
    wins = [(u0 + w * (k + 0.5), v0 + 1.2, min(1.1, w - 0.36), 1.5) for k in windows]
    holes = [(u - a / 2, v, u + a / 2, v + b) for u, v, a, b in wins]
    if door:
        holes.append((door[0] - door[1] / 2, v0, door[0] + door[1] / 2, v0 + door[2]))
    panel(part, "plaster", f, u0, u1, v0, v0 + h, 0.0, CREAM, holes, 0.8)
    if inner:
        panel(part, "plaster", f, inner[0], inner[1], v0, v0 + h, -T, CREAM, holes, 1.3, True)
    if door:
        reveal(part, "plaster", f, holes[-1][0], v0, holes[-1][2], v0 + door[2], 0.0, -T, CREAM)
    for u, v, a, b in wins:
        casement(part, f, u, v, a, b)
    beam(part, f, (u0, v0 + 0.22), (u1, v0 + 0.22), 0.24, 0.1) if not door else None
    if door:
        beam(part, f, (u0, v0 + 0.22), (holes[-1][0] - 0.2, v0 + 0.22), 0.24, 0.1)
        beam(part, f, (holes[-1][2] + 0.2, v0 + 0.22), (u1, v0 + 0.22), 0.24, 0.1)
        for e in (holes[-1][0] - 0.1, holes[-1][2] + 0.1):
            beam(part, f, (e, v0), (e, v0 + h - 0.2), 0.2, 0.1)
        beam(part, f, (holes[-1][0] - 0.2, v0 + door[2] + 0.1), (holes[-1][2] + 0.2, v0 + door[2] + 0.1), 0.2, 0.12)
    beam(part, f, (u0, v0 + h - 0.1), (u1, v0 + h - 0.1), 0.24, 0.1)
    for k in range(bays + 1):
        u = u0 + w * k
        if door and holes[-1][0] - 0.25 < u < holes[-1][2] + 0.25:
            continue
        beam(part, f, (u, v0 + 0.34), (u, v0 + h - 0.27), 0.2, 0.08)
    for k in range(bays):
        a, b = u0 + w * k + 0.1, u0 + w * (k + 1) - 0.1
        if door and a < holes[-1][2] + 0.2 and b > holes[-1][0] - 0.2:
            continue
        lo, hi = v0 + 0.34, v0 + h - 0.27
        rail = v0 + (1.0 if k in windows else 1.55)
        beam(part, f, (a, rail), (b, rail), 0.16)
        if k in windows:    # short braces under the sill
            m = (a + b) / 2
            beam(part, f, (a, rail - 0.06), (m - 0.05, lo), 0.13, 0.05)
            beam(part, f, (b, rail - 0.06), (m + 0.05, lo), 0.13, 0.05)
        else:
            beam(part, f, (a, lo), (b, rail - 0.08), 0.15, 0.05)
            beam(part, f, (a, rail - 0.08), (b, lo), 0.15, 0.045)
            s = 1 if k % 2 else -1
            c = (a + b) / 2
            beam(part, f, (c - s * (b - a) / 2, rail + 0.08), (c + s * (b - a) / 2, hi), 0.15, 0.05)
    # far: plaster, posts and rails as flat strips, lit windows
    quad(far, "plaster", [f.p(u0, v0, -0.03), f.p(u1, v0, -0.03), f.p(u1, v0 + h, -0.03), f.p(u0, v0 + h, -0.03)], mul(CREAM, 0.6))
    strip = lambda a, b, c, e: quad(far, "timber", [f.p(a, b, 0.0), f.p(c, b, 0.0), f.p(c, e, 0.0), f.p(a, e, 0.0)], mul(OAK, 0.8))
    for v in (v0 + 0.1, v0 + h - 0.27):
        strip(u0, v, u1, v + 0.24)
    for k in range(bays + 1):
        strip(u0 + w * k - 0.1, v0, u0 + w * k + 0.1, v0 + h)
    for u, v, a, b in wins:
        quad(far, "glass", [f.p(u - a / 2, v, 0.01), f.p(u + a / 2, v, 0.01), f.p(u + a / 2, v + b, 0.01), f.p(u - a / 2, v + b, 0.01)], WHITE)


# ---------- The ranges ----------

ROOF_S = 4.35        # eave, out from the ridge
FLARE = (3.5, 8.95)  # where the bell-cast foot begins (out from the ridge, height)
RIDGE = EAVE + RISE
EAVE_Y = 8.12

def roof_profile():
    l0 = math.hypot(ROOF_S - FLARE[0], FLARE[1] - EAVE_Y)
    l1 = math.hypot(FLARE[0], RIDGE - FLARE[1])
    def at(t):
        if t <= l0:
            k = t / l0
            return ROOF_S + (FLARE[0] - ROOF_S) * k, EAVE_Y + (FLARE[1] - EAVE_Y) * k
        k = (t - l0) / l1
        return FLARE[0] * (1 - k), FLARE[1] + (RIDGE - FLARE[1]) * k
    return at, l0, l0 + l1

def roof_y(s):
    """Height of the roof s metres out from its ridge."""
    if s > FLARE[0]:
        return FLARE[1] + (EAVE_Y - FLARE[1]) * (s - FLARE[0]) / (ROOF_S - FLARE[0])
    return RIDGE + (FLARE[1] - RIDGE) * s / FLARE[0]


def range_roof(part, far, outer, ridge_at, half, axis):
    """One range's two slopes. Outer slopes meet the next range's at a hip (in the towers),
    inner ones at a valley. outer/inner: frame faces; half: half the ridge's length."""
    at, l0, l1 = roof_profile()
    inner = {"+z": "-z", "-z": "+z", "+x": "-x", "-x": "+x"}[outer]
    sag = lambda u, t: -0.11 * max(0.0, 1 - (u / half) ** 2) * (t / l1) ** 2
    for face, sign in ((outer, 1.0), (inner, -1.0)):
        f = Flat(face, ridge_at * sign)      # its plane stands at the ridge
        def surf(u, t, f=f):
            s, y = at(t)
            return f.p(u, y + sag(u, t), s)
        ends = lambda t, sign=sign: (-(half + sign * at(t)[0]), half + sign * at(t)[0])
        slates(part, surf, l1, ends)
        slates(far, surf, l1, ends, lod=True, curve=[0.0, l0, l1])
        # soffit boards and rafter feet
        e = half + sign * ROOF_S
        quad(part, "timber", [f.p(-e, EAVE_Y - 0.02, ROOF_S), f.p(-e + 0.8, EAVE - 0.02, 3.5), f.p(e - 0.8, EAVE - 0.02, 3.5), f.p(e, EAVE_Y - 0.02, ROOF_S)][::-1], mul(OAK, 0.7), n=-UP)
        m = int((e * 2 - 1.6) / 0.8)
        for k in range(m + 1):
            u = -e + 0.8 + (e * 2 - 1.6) * k / m
            if sign > 0 and abs(u) > half - 0.6:
                continue        # inside a tower
            block(part, "timber", f.p(u, EAVE_Y - 0.08, 3.98), (0.11, 0.15, 0.82), OAK, axes=(f.U, UP, f.N), b=0.012, skip=((2, -1),))
        mould(part, "metal", f, -(half + sign * ROOF_S) + 0.1, half + sign * ROOF_S - 0.1, [(ROOF_S - 0.02, EAVE_Y - 0.12), (ROOF_S + 0.1, EAVE_Y - 0.12), (ROOF_S + 0.13, EAVE_Y + 0.0)], LEAD)
        quad(far, "timber", [f.p(-e, EAVE_Y - 0.1, ROOF_S - 0.1), f.p(-e + 0.8, EAVE - 0.1, 3.4), f.p(e - 0.8, EAVE - 0.1, 3.4), f.p(e, EAVE_Y - 0.1, ROOF_S - 0.1)][::-1], mul(OAK, 0.5), n=-UP)
    # lead roll along the ridge
    f = Flat(outer, ridge_at)
    n = int(half * 2 / 1.6)
    for k in range(n):
        a, b = -half + half * 2 * k / n, -half + half * 2 * (k + 1) / n
        for q in range(5):
            x0, x1 = math.pi * q / 5, math.pi * (q + 1) / 5
            pt = lambda u, x: f.p(u, RIDGE + sag(u, l1) - 0.04 + 0.17 * math.sin(x), 0.17 * math.cos(x))
            quad(part, "metal", [pt(a, x0), pt(b, x0), pt(b, x1), pt(a, x1)], mul(LEAD, 1.3 if k % 2 else 1.15))


def dormer(part, far, face, ridge_at, u, sign, w=1.25, big=False):
    """A stone lucarne standing on the wall head: a mullioned window under a steep gable."""
    f = Flat(face, ridge_at * sign)
    s0 = 3.05                          # its face, out from the ridge
    v0 = roof_y(s0) - 0.1
    h, rise = (1.75, 1.75) if not big else (2.2, 2.3)
    g = Flat(face, ridge_at * sign + s0)
    v1 = v0 + h
    ww = w + 0.62
    wu0, wu1 = u - w / 2, u + w / 2
    # front: pilasters, window, entablature, gable
    for s in (-1, 1):
        block(part, "ashlar", g.p(u + s * (ww / 2 - 0.16), v0 + h / 2 - 0.05, 0.0), (0.32, h + 0.1, 0.4), PALE, axes=(g.U, UP, g.N), skip=((2, -1), (1, -1)))
        block(part, "ashlar", g.p(u + s * (ww / 2 - 0.16), v1 - 0.12, 0.03), (0.4, 0.12, 0.46), PALE, axes=(g.U, UP, g.N), skip=((2, -1),))
    a, b = wu0 + 0.02, wu1 - 0.02
    glazing(part, g, a, v0 + 0.3, b, v1, -0.02, False, 2, 0.62, 0.09)
    pad(part, "ashlar", g, rect(a, v0, b, v0 + 0.3), 0.0, 0.14, 0.02, PALE)
    mould(part, "ashlar", g, u - ww / 2 - 0.08, u + ww / 2 + 0.08, [(0.0, v1 - 0.02), (0.22, v1 + 0.02), (0.28, v1 + 0.12), (0.28, v1 + 0.2), (0.0, v1 + 0.24)], PALE)
    tri = [(u - ww / 2, v1 + 0.2), (u + ww / 2, v1 + 0.2), (u, v1 + 0.2 + rise)]
    add(part, "ashlar", [g.p(x, y, 0.14) for x, y in tri], [g.N] * 3, [mul(PALE, 0.95)] * 3, [(0, 1, 2)])
    # a roundel in the gable
    lat = [(0.24 * math.cos(math.tau * k / 10), 0.24 * math.sin(math.tau * k / 10)) for k in range(11)]
    for (x0, y0), (x1, y1) in zip(lat, lat[1:]):
        c = v1 + 0.2 + rise * 0.34
        pad(part, "ashlar", g, [(u + x0 * 0.6, c + y0 * 0.6), (u + x0, c + y0), (u + x1, c + y1), (u + x1 * 0.6, c + y1 * 0.6)][::-1], 0.14, 0.2, 0.01, PALE)
    # raking copings, finials
    for s in (-1, 1):
        p0, p1 = np.array((u + s * (ww / 2 + 0.1), v1 + 0.16)), np.array((u, v1 + 0.3 + rise))
        t = (p1 - p0) / np.hypot(*(p1 - p0))
        ax = g.U * t[0] + UP * t[1]
        nn = unit(np.cross(g.N, ax)) * (1 if s < 0 else -1)
        m = (p0 + p1) / 2
        block(part, "ashlar", g.p(m[0], m[1], 0.02) + nn * 0.03, (float(np.hypot(*(p1 - p0))), 0.13, 0.42), PALE, axes=(ax, nn, g.N if s < 0 else -g.N), b=0.025)
        q = g.p(u + s * (ww / 2 + 0.02), v1 + 0.2, 0.02)
        lathe(part, "ashlar", q[0], q[2], [(0.1, q[1]), (0.1, q[1] + 0.22), (0.13, q[1] + 0.26), (0.0, q[1] + 0.62)], 6, PALE)
    q = g.p(u, v1 + 0.25 + rise, 0.02)
    lathe(part, "ashlar", q[0], q[2], [(0.09, q[1]), (0.07, q[1] + 0.22), (0.15, q[1] + 0.36), (0.1, q[1] + 0.5), (0.0, q[1] + 0.58)], 8, PALE, smooth=True)
    # cheeks and the little roof running back into the slope
    back = min(s0, 2.7 if not big else 3.4)
    for s in (-1, 1):
        e = u + s * (ww / 2 - 0.04)
        q = [g.p(e, v0, 0.0), g.p(e, v0, -back), g.p(e, v1 + 0.15, -back), g.p(e, v1 + 0.15, 0.0)]
        quad(part, "slate", q if s < 0 else q[::-1], mul(WHITE, 0.8), [(0, 0), (back, 0), (back, h), (0, h)], g.U * s)
        fe = u + s * (ww / 2 + 0.16)
        def surf(x, t, s=s, fe=fe):
            l = math.hypot(ww / 2 + 0.16, rise + 0.1)
            k = t / l
            return g.p(fe + (u - fe) * k, v1 + 0.1 + (rise + 0.1) * k, x if s < 0 else -x - back)
        l = math.hypot(ww / 2 + 0.16, rise + 0.1)
        slates(part, surf, l, lambda t: (-back, 0.0), 0.3, 1.4)
        fl = [surf(-back, 0.0), surf(0.0, 0.0), surf(0.0, l), surf(-back, l)]
        quad(far, "slate", fl, mul(WHITE, 0.9), [(0, 0), (back, 0), (back, l), (0, l)])
    quad(far, "stone", [g.p(u - ww / 2, v0, 0.1), g.p(u + ww / 2, v0, 0.1), g.p(u + ww / 2, v1 + 0.2, 0.1), g.p(u - ww / 2, v1 + 0.2, 0.1)], FAR_STONE)
    add(far, "stone", [g.p(x, y, 0.1) for x, y in tri], [g.N] * 3, [FAR_STONE] * 3, [(0, 1, 2)])
    quad(far, "glass", [g.p(a, v0 + 0.3, 0.13), g.p(b, v0 + 0.3, 0.13), g.p(b, v1, 0.13), g.p(a, v1, 0.13)], WHITE)


def chimney(part, far, x, z):
    y0, y1 = EAVE + RISE * 0.6 - 1.8, EAVE + RISE * 0.6 + 2.6
    for face, at, half in (("+z", 0.5, 0.65), ("-z", 0.5, 0.65), ("+x", 0.65, 0.5), ("-x", 0.65, 0.5)):
        f = Flat(face, at)
        f.O = f.O + V3(x, 0, z)
        stones(part, f, -half, half, y0, y1, course=0.3, length=0.55, quoins=(True, True))
        mould(part, "ashlar", f, -half - 0.12, half + 0.12, [(0.0, y1 - 1.0), (0.12, y1 - 0.94), (0.12, y1 - 0.82), (0.0, y1 - 0.76)], PALE, False)
        mould(part, "ashlar", f, -half - 0.2, half + 0.2, [(0.0, y1 - 0.12), (0.2, y1 + 0.02), (0.2, y1 + 0.16), (-0.1, y1 + 0.24), (-0.5, y1 + 0.24)], PALE, False)
        quad(far, "stone", [f.p(-half, y0, -0.02), f.p(half, y0, -0.02), f.p(half, y1 + 0.2, -0.02), f.p(-half, y1 + 0.2, -0.02)], FAR_STONE)
    for s in (-0.3, 0.3):
        lathe(part, "paint", x + s, z, [(0.2, y1 + 0.2), (0.15, y1 + 0.75), (0.19, y1 + 0.78), (0.19, y1 + 0.86), (0.12, y1 + 0.86), (0.11, y1 + 0.3)], 9, (0.36, 0.17, 0.1))


def ledge(part, far, f, u0, u1):
    """The weathered table where the stone storey ends and the framing is set back."""
    mould(part, "ashlar", f, u0, u1, [(0.0, H1 - 0.2), (0.1, H1 - 0.12), (0.16, H1 - 0.02), (0.16, H1 + 0.1), (-0.38, H1 + 0.3)], mul(PALE, 0.95))
    quad(far, "stone", [f.p(u0, H1 - 0.1, 0.1), f.p(u1, H1 - 0.1, 0.1), f.p(u1, H1 + 0.28, -0.36), f.p(u0, H1 + 0.28, -0.36)], FAR_STONE)


def plinth(part, f, u0, u1, h=0.75):
    """A battered foot with a chamfered top, in big stones."""
    u = u0
    while u < u1 - 1e-6:
        e = min(u1, u + rnd.uniform(0.9, 1.5))
        if u1 - e < 0.5:
            e = u1
        pad(part, "ashlar", f, rect(u, 0.0, e, h), 0.0, 0.17, 0.05, stone_tone(mul(FIELD, 0.95)), JOINT, 0.008)
        u = e


def ranges():
    e = 15.62                       # outer walls run this far, into the towers
    ez = HD - TR + 0.18
    # ground storey, outside: windows clear of the furniture inside
    sides = {
        "N": ("-z", HD + T / 2, e, [(-13.0, 0.9, None), (-9.6, 0.9, None), (-7.2, 0.9, None), (-3.2, 0.9, None), (2.2, 0.9, None), (7.5, 0.95, "pointed"), (10.5, 0.95, "pointed"), (13.5, 0.95, "pointed")]),
        "S": ("+z", HD + T / 2, e, [(-11.0, 0.9, None), (-8.0, 0.9, None), (8.0, 0.9, None), (11.0, 0.9, None)]),
        "W": ("-x", HW + T / 2, ez, [(z, 0.75, None) for z in (-7.9, -4.5, -1.5, 1.5, 4.5, 7.9)]),
        "E": ("+x", HW + T / 2, ez, [(z, 0.75, None) for z in (-7.9, -4.5, -1.5, 1.5, 4.5, 7.9)]),
    }
    for name, (face, at, end, wins) in sides.items():
        part, far = ("Range" + name, "near"), ("Range" + name, "far")
        f = Flat(face, at)
        rects = []
        for along, w, kind in wins:
            u = f.u_of(along)
            v0, h = (1.5, 2.35) if kind else (1.6, 1.5)
            stone_window(part, f, u, v0, w, h, True, 2, kind)
            rects.append((u - w / 2, v0, u + w / 2, v0 + h))
            quad(far, "glass", [f.p(u - w / 2, v0, 0.0), f.p(u + w / 2, v0, 0.0), f.p(u + w / 2, v0 + h, 0.0), f.p(u - w / 2, v0 + h, 0.0)], WHITE)
        runs = [(-end, end)] if name != "S" else [(-end, -4.45), (4.45, end)]
        for a, b in runs:
            stones(part, f, a, b, 0.75, H1 - 0.15, rects)
            plinth(part, f, a, b)
            ledge(part, far, f, a, b)
            quad(far, "stone", [f.p(a, 0, -0.03), f.p(b, 0, -0.03), f.p(b, H1, -0.03), f.p(a, H1, -0.03)], FAR_STONE)
        if name == "S":
            for s in (-1, 1):
                arrow_slit(part, f, s * 13.9, 1.5)
        # the rooms' side of the same wall
        ie = (HW if name in "NS" else HD) - TR
        if name == "S":     # the gate passage stops it at the partitions
            panel(part, "stone", f, -ie, -2.3, 0, H1, -T, WHITE, rects, inside=True)
            panel(part, "stone", f, 2.3, ie, 0, H1, -T, WHITE, rects, inside=True)
            panel(part, "stone", f, -2.3, 2.3, 0, H1, -T, WHITE, [(-GATE[0] / 2, 0, GATE[0] / 2, GATE[1])], inside=True)
        else:
            panel(part, "stone", f, -ie, ie, 0, H1, -T, WHITE, rects, inside=True)

    # upper storey, outside (bays of 1.6 m; windows in every other one)
    up = {
        "N": ("-z", HD, 9, [-9, -7, -5, -3, -1, 1, 3, 5, 7, 9], HW),
        "S": ("+z", HD, 9, [-9, -7, -5, 5, 7, 9], HW),
        "W": ("-x", HW, 7, [-7, -5, -1, 1, 3, 5, 7], HD),       # (the study's bookshelves stand at z -4.8)
        "E": ("+x", HW, 7, [-7, -5, -3, -1, 1, 3, 5, 7], HD),
    }
    for name, (face, at, m, wins, half) in up.items():
        part, far = ("Range" + name, "near"), ("Range" + name, "far")
        f = Flat(face, at)
        ks = [int(round(f.u_of(k))) + m for k in wins]
        framed(part, far, f, -1.6 * (m + 0.5), 1.6 * (m + 0.5), 2 * m + 1, ks, H1, H2, inner=(-half + T, half - T))

    # courtyard fronts
    court = {
        "N": ("+z", -(IZ - T / 2), IX - T / 2, [-9.0, -0.5, 8.5], [-11.4, -6.6, -2.9, 1.9, 6.1, 10.9]),
        "S": ("-z", -(IZ - T / 2), IX - T / 2, [-7.0, 0.0, 7.0], [-10.2, -4.2, 4.2, 10.2]),
        "W": ("+x", -(IX - T / 2), IZ - T / 2, [0.0], [-6.2, -3.2]),
        "E": ("-x", -(IX - T / 2), IZ - T / 2, [0.0], [-6.2, -3.2, 3.2, 6.2]),
    }
    for name, (face, at, end, doors, wins) in court.items():
        part, far = ("Range" + name, "near"), ("Range" + name, "far")
        f = Flat(face, at)
        rects = []
        for along in doors:
            u = f.u_of(along)
            gate = name == "S" and along == 0.0
            w, h = GATE if gate else DOOR
            rise = 1.15 if gate else 0.5
            pts = arch("round", w / 2, rise, 11 if gate else 7)
            arch_fill(part, "ashlar", f, u, h - rise, pts, h, 0.03, PALE, T + 0.03, ("ashlar", PALE))
            voussoirs(part, f, u, h - rise, pts, 0.42 if gate else 0.34, 0.0, 0.11, key=True)
            for s in (-1, 1):
                n = 7 if gate else 6
                for k in range(n):
                    l = 0.46 if k % 2 else 0.28
                    a = u + s * w / 2
                    v0, v1 = (h - rise) * k / n, (h - rise) * (k + 1) / n
                    pad(part, "ashlar", f, rect(a, v0, a + l, v1) if s > 0 else rect(a - l, v0, a, v1), -0.02, 0.1, 0.018, mul(PALE, rnd.uniform(0.86, 1.0)), JOINT)
            if not gate:      # a worn doorstep
                block(part, "ashlar", f.p(u, 0.02, 0.1), (w + 0.3, 0.07, 0.75), mul(PALE, 0.85), axes=(f.U, UP, f.N), b=0.025)
            rects.append((u - w / 2, 0.0, u + w / 2, h))
            for s in (-1, 1):
                e = u + s * w / 2
                quad(part, "ashlar", [f.p(e, 0, 0.08), f.p(e, 0, -T), f.p(e, h - rise, -T), f.p(e, h - rise, 0.08)], mul(PALE, 0.85), n=-f.U * s)
        panel(part, "stone", f, -IX if name in "NS" else -IZ, IX if name in "NS" else IZ, 0, H1, -T, WHITE, list(rects), inside=True)
        for along in wins:
            u = f.u_of(along)
            stone_window(part, f, u, 1.5, 0.95, 1.5, False, 2, None, 0.2)
            rects.append((u - 0.475, 1.5, u + 0.475, 3.0))
            quad(far, "glass", [f.p(u - 0.47, 1.5, 0.01), f.p(u + 0.47, 1.5, 0.01), f.p(u + 0.47, 3.0, 0.01), f.p(u - 0.47, 3.0, 0.01)], WHITE)
        stones(part, f, -end, end, 0.0, H1 - 0.15, rects)
        ledge(part, far, f, -end, end)
        panel(far, "stone", f, -end, end, 0, H1, -0.02, FAR_STONE, rects[:len(doors)], 99)
        m = 7 if name in "NS" else 5
        half = IX if name in "NS" else IZ
        g = Flat(face, at - T / 2)
        on = {"N": [-7, -5, -3, -1, 1, 3, 5, 7], "S": [-7, -5, -3, -1, 1, 3, 5, 7], "W": [-5, -3, -1, 3, 5], "E": [-5, -3, 1, 3, 5]}[name]
        ks = [int(round(g.u_of(k))) + m for k in on]
        door = (g.u_of(UP_DOOR_Z), 1.4, 2.5) if name == "W" else None
        framed(part, far, g, -half, half, 2 * m + 1, ks, H1, H2, door, inner=(-half - T, half + T))

    # roofs
    for name, face, at, half in (("N", "-z", HD - R / 2, HW - R / 2), ("S", "+z", HD - R / 2, HW - R / 2), ("W", "-x", HW - R / 2, HD - R / 2), ("E", "+x", HW - R / 2, HD - R / 2)):
        range_roof(("Range" + name, "near"), ("Range" + name, "far"), face, at, half, None)
    opp = {"-z": "+z", "+z": "-z", "-x": "+x", "+x": "-x"}
    for name, face, at, out, inn in (("N", "-z", 12.5, [-8.0, 4.8, 11.2], [-6.4, 0.0, 6.4]), ("S", "+z", 12.5, [-8.0, 8.0], [-6.4, 6.4]), ("W", "-x", 16.5, [-6.4, 0.0, 6.4], [-3.2, 3.2]), ("E", "+x", 16.5, [-6.4, 0.0, 6.4], [-3.2, 3.2])):
        part, far = ("Range" + name, "near"), ("Range" + name, "far")
        for a in out:
            dormer(part, far, face, at, Flat(face, 0).u_of(a), 1.0)
        for a in inn:
            dormer(part, far, opp[face], at, Flat(opp[face], 0).u_of(a), -1.0)
    chimney(("RangeN", "near"), ("RangeN", "far"), -14.0, -14.5)
    chimney(("RangeN", "near"), ("RangeN", "far"), -1.0, -14.5)
    chimney(("RangeS", "near"), ("RangeS", "far"), 12.0, 14.5)


# ---------- The four towers ----------

def corbel(part, f, u, v, w, steps, out, h):
    """A moulded bracket, `steps` rounded steps carrying something `out` from the wall at v + h."""
    prof = [(0.0, v)]
    for k in range(steps):
        a, b = out * k / steps, out * (k + 1) / steps
        y0, y1 = v + h * k / steps, v + h * (k + 1) / steps
        prof += [(a + (b - a) * 0.75, y0 + (y1 - y0) * 0.22), (b, y0 + (y1 - y0) * 0.5), (b, y1)]
    U, N = f.axes(u)
    for (d0, v0), (d1, v1) in zip(prof, prof[1:]):
        quad(part, "ashlar", [f.p(u, v0, d0) - U * w / 2, f.p(u, v0, d0) + U * w / 2, f.p(u, v1, d1) + U * w / 2, f.p(u, v1, d1) - U * w / 2], PALE)
    for s in (-1, 1):
        q = [f.p(u, y, d) + U * s * w / 2 for d, y in prof] + [f.p(u, v + h, 0.0) + U * s * w / 2]
        add(part, "ashlar", q, [U * s] * len(q), [mul(PALE, 0.9)] * len(q), [tuple(range(len(q)))])


def tower(name, sx, sz):
    part, far = ("Tower" + name, "near"), ("Tower" + name, "far")
    cx, cz = sx * HW, sz * HD
    out = math.atan2(sz, sx)                     # the way the corner points
    f = Round(cx, cz, RO, out)                   # u = 0 on the corner's diagonal
    arc = lambda deg: RO * math.radians(deg)
    half = arc(139)                              # as far as the walls it joins
    low = [(0, 1.4, "slit"), (-62, 1.4, "slit"), (62, 1.4, "slit")]
    mid = [(0, 6.1, "win"), (-58, 6.4, "slit"), (58, 6.4, "slit")]
    top = [(-34, 10.3, "win"), (34, 10.3, "win")]
    holes = []
    for deg, y, kind in low + mid + top:
        t = tangent(f, arc(deg))
        if kind == "slit":
            arrow_slit(part, t, 0.0, y)
            holes.append((arc(deg) - 0.21, y, arc(deg) + 0.21, y + 1.35))
        else:
            stone_window(part, t, 0.0, y, 0.85, 1.6, False, 2, "round", 0.2)
            holes.append((arc(deg) - 0.425, y, arc(deg) + 0.425, y + 1.6))
            quad(far, "glass", [t.p(-0.42, y, 0.04), t.p(0.42, y, 0.04), t.p(0.42, y + 1.6, 0.04), t.p(-0.42, y + 1.6, 0.04)], WHITE)
    stones(part, f, -half, half, 0.75, H1 - 0.12, holes, 0.42, 0.9)
    u = -half
    while u < half - 1e-6:      # the foot
        e = min(half, u + rnd.uniform(0.9, 1.3))
        e = half if half - e < 0.5 else e
        pad(part, "ashlar", f, rect(u, 0.0, e, 0.75), 0.0, 0.2, 0.05, stone_tone(mul(FIELD, 0.95)), JOINT, 0.008)
        u = e
    band = [(0.0, -0.16), (0.12, -0.1), (0.16, 0.0), (0.16, 0.1), (0.0, 0.2)]
    mould(part, "ashlar", f, -half, half, [(d, H1 + v + 0.04) for d, v in band], PALE)
    stones(part, f, -half, half, H1 + 0.2, 9.3, holes, 0.42, 0.9)
    mould(part, "ashlar", f, -half, half, [(d * 0.8, 9.46 + v) for d, v in band], PALE)
    stones(part, f, -arc(180), arc(180), 9.6, 14.45, holes, 0.42, 0.9)
    # machicolation: corbels carrying little arches, then the parapet
    n, po = 22, 0.56
    full = math.tau * RO
    g = Round(cx, cz, RO + po, out)
    gf = math.tau * g.r
    for k in range(n):
        u = -full / 2 + full * (k + 0.5) / n
        corbel(part, f, u, 13.3, 0.32, 3, po, 1.0)
        c = -gf / 2 + gf * (k + 1.0) / n
        a = gf / n / 2 - 0.16
        pts = arch("round", a, 0.36, 5)
        arch_fill(part, "ashlar", g, c, 14.02, pts, 14.45, 0.0, PALE, 0.22)
        quad(part, "ashlar", [g.p(c - a - 0.33, 14.02, 0), g.p(c - a, 14.02, 0), g.p(c - a, 14.45, 0), g.p(c - a - 0.33, 14.45, 0)], PALE)
    lathe(part, "ashlar", cx, cz, [(RO - 0.1, 14.44), (RO + po, 14.44)], 28, mul(PALE, 0.5))   # the floor they carry
    mould(part, "ashlar", g, -gf / 2, gf / 2, [(0.0, 14.45), (0.07, 14.5), (0.07, 14.58), (0.0, 14.64)], PALE)
    stones(part, g, -gf / 2, gf / 2, 14.64, 15.3, course=0.33, length=0.8)
    lathe(part, "ashlar", cx, cz, [(g.r, 15.3), (g.r - 0.36, 15.3), (g.r - 0.36, TH)], 28, mul(PALE, 0.85))
    m = 12
    mw = gf / m * 0.58
    for k in range(m):
        c = -gf / 2 + gf * (k + 0.5) / m
        stones(part, g, c - mw / 2, c + mw / 2, 15.3, 16.2, course=0.45, length=0.75, base=mul(PALE, 0.9))
        t = tangent(g, c)
        block(part, "ashlar", t.p(0, 15.75, -0.19), (mw, 0.9, 0.34), mul(FIELD, 0.95), axes=(t.U, UP, t.N), skip=((1, -1),))
        # a weathered cap, its ridge along the wall
        prof = [(0.1, 16.18), (0.13, 16.28), (-0.12, 16.5), (-0.26, 16.5), (-0.5, 16.28), (-0.47, 16.18)]
        mould(part, "ashlar", t, -mw / 2 - 0.05, mw / 2 + 0.05, prof, mul(PALE, rnd.uniform(0.88, 1.0)))
        block(far, "stone", t.p(0, 15.75, -0.2), (mw, 1.2, 0.36), FAR_STONE, axes=(t.U, UP, t.N), skip=((1, -1),), b=0.0)
    # the roof, standing inside the parapet
    cone(part, cx, cz, [(4.2, 14.85), (3.55, 15.75), (0.16, 22.4)], 24)
    finial(part, (cx, 22.4, cz), 1.9, True)
    for s in (-1, 1):
        lucarne(part, far, cx, cz, out + s * math.radians(48), 16.6)
    # far
    rf = Round(cx, cz, RO, out)
    lathe(far, "stone", cx, cz, [(RO - 0.03, 0), (RO - 0.03, 13.4), (RO + po - 0.03, 14.4), (RO + po - 0.03, 15.3), (RO + po - 0.36, 15.3), (RO + po - 0.36, TH)], 20, FAR_STONE)
    cone(far, cx, cz, [(4.2, 14.85), (3.55, 15.75), (0.16, 22.4)], 14, True)
    # inside: the round bay off the corner room, its ceiling, and the tower's back in the upper rooms
    r = TR - T / 2
    pts = [(cx - sx * (T / 2), cz - sz * TR)]
    a0 = math.atan2(-sz, 0)
    turn = sx * sz                    # from the side wall round to the front wall
    pts += [(cx + r * math.cos(a0 + turn * math.radians(270) * k / 26), cz + r * math.sin(a0 + turn * math.radians(270) * k / 26)) for k in range(27)]
    pts += [(cx - sx * TR, cz - sz * (T / 2))]
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        nr = unit(V3(cx - (x0 + x1) / 2, 0, cz - (z0 + z1) / 2))
        quad(part, "stone", [V3(x0, 0, z0), V3(x1, 0, z1), V3(x1, H1, z1), V3(x0, H1, z0)], WHITE, n=nr)
    ring = [V3(cx + (r + 0.1) * math.cos(math.tau * k / 24), H1 - 0.24, cz + (r + 0.1) * math.sin(math.tau * k / 24)) for k in range(24)]
    add(part, "timber", ring, [-UP] * 24, [mul(DOOR_OAK, 0.8)] * 24, [tuple(range(24))])
    back = Round(cx, cz, RO - 0.02, out + math.pi)
    panel(part, "stone", back, -arc(56), arc(56), H1, EAVE, 0.0, WHITE, step=0.8)


def lucarne(part, far, cx, cz, a, y):
    """A small gabled light on a round roof."""
    rad, tan = V3(math.cos(a), 0, math.sin(a)), V3(math.sin(a), 0, -math.cos(a))
    r = 3.55 - (y - 15.75) * (3.55 - 0.16) / (22.4 - 15.75)
    f = Flat("+z", 0.0)
    f.U, f.N, f.O = tan, rad, V3(cx, y, cz) + rad * (r + 0.02)
    w, h, g = 0.9, 0.95, 0.85
    quad(part, "glass", [f.p(-w / 2, 0.15, 0.02), f.p(w / 2, 0.15, 0.02), f.p(w / 2, h, 0.02), f.p(-w / 2, h, 0.02)], WHITE)
    add(part, "timber", [f.p(-w / 2, h, 0.03), f.p(w / 2, h, 0.03), f.p(0, h + g, 0.03)], [rad] * 3, [OAK] * 3, [(0, 1, 2)])
    for p, q in (((-w / 2, -0.1), (-w / 2, h)), ((w / 2, -0.1), (w / 2, h)), ((-w / 2, h), (w / 2, h)), ((-w / 2, 0.1), (w / 2, 0.1)), ((0, 0.1), (0, h))):
        beam(part, f, p, q, 0.11, 0.09)
    for s in (-1, 1):
        e = s * (w / 2 + 0.16)
        q = [f.p(e, h - 0.14, 0.16), f.p(e, h - 0.14, -1.2), f.p(0, h + g + 0.06, -1.9), f.p(0, h + g + 0.06, 0.16)]
        nr = unit(tan * s * (g + 0.2) + UP * (w / 2 + 0.16))
        for pt in (part, far):
            quad(pt, "slate", q, mul(WHITE, 0.85), [(0, 0), (1.4, 0), (2.0, 1.2), (0, 1.2)], nr)
        quad(part, "slate", [x - nr * 0.05 for x in q], mul(WHITE, 0.4), [(0, 0)] * 4, -nr)
        c = [f.p(s * w / 2, -0.1, 0.0), f.p(s * w / 2, -0.1, -0.9), f.p(s * w / 2, h, -0.9), f.p(s * w / 2, h, 0.0)]
        quad(part, "slate", c, mul(WHITE, 0.7), [(0, 0), (0.9, 0), (0.9, 1), (0, 1)], tan * s)
        beam(part, f, (e, h - 0.16), (0, h + g + 0.02), 0.12, 0.17, d0=0.12)


# ---------- The gatehouse ----------

SWAN = [(-0.50, -0.16), (-0.30, -0.30), (0.05, -0.34), (0.30, -0.26), (0.42, -0.08), (0.42, 0.06), (0.34, 0.20), (0.30, 0.34), (0.35, 0.46),
        (0.44, 0.48), (0.50, 0.42), (0.62, 0.36), (0.55, 0.50), (0.44, 0.60), (0.30, 0.58), (0.21, 0.46), (0.20, 0.30), (0.25, 0.14),
        (0.24, 0.05), (0.12, 0.12), (-0.06, 0.28), (-0.30, 0.34), (-0.16, 0.18), (-0.40, 0.16), (-0.26, 0.02), (-0.56, -0.02)]

def carving(part, f, u, v, s, d0, d1, col, pts=SWAN):
    """A flat carved relief with a rounded edge."""
    from mathutils.geometry import tessellate_polygon
    p = np.array(pts) * s
    c = p.mean(0)
    inner = p + (c - p) * 0.045
    n = len(p)
    vs = [f.p(u + x, v + y, d0) for x, y in p] + [f.p(u + x, v + y, d1) for x, y in inner]
    ns = []
    for k in range(n):
        t = p[(k + 1) % n] - p[k - 1]
        o = np.array((t[1], -t[0])) / np.hypot(*t)
        ns.append(unit(f.N * 0.5 + f.U * o[0] + UP * o[1]))
    ns += [f.N] * n
    tris = tessellate_polygon([[Vector((x, y, 0)) for x, y in inner]])
    add(part, "ashlar", vs, ns, [mul(col, 0.6)] * n + [col] * n, [(k, (k + 1) % n, n + (k + 1) % n, n + k) for k in range(n)] + [tuple(n + i for i in t) for t in tris])


def lantern(part, p, N):
    """An iron lantern on a wall bracket."""
    p = np.asarray(p, float)
    U = np.cross(UP, N)
    block(part, "metal", p + N * 0.02 + UP * 0.5, (0.09, 0.34, 0.04), IRON, axes=(U, UP, N), b=0.008)
    block(part, "metal", p + N * 0.24 + UP * 0.62, (0.045, 0.045, 0.5), IRON, axes=(U, UP, N), b=0.008)
    q = p + N * 0.44
    block(part, "lantern", q + UP * 0.18, (0.2, 0.34, 0.2), WHITE, axes=(U, UP, N), b=0.01)
    for a in (-1, 1):
        for b in (-1, 1):
            block(part, "metal", q + UP * 0.18 + U * a * 0.115 + N * b * 0.115, (0.03, 0.4, 0.03), IRON, axes=(U, UP, N), b=0.004)
    lathe(part, "metal", q[0], q[2], [(0.2, q[1] + 0.36), (0.17, q[1] + 0.42), (0.04, q[1] + 0.54), (0.03, q[1] + 0.62)], 8, IRON)
    lathe(part, "metal", q[0], q[2], [(0.02, q[1] - 0.12), (0.16, q[1] - 0.02), (0.16, q[1] + 0.01), (0.0, q[1] + 0.01)], 8, IRON)


def gatehouse():
    part, far = ("Gate", "near"), ("Gate", "far")
    z1, tall, hw = ISLE_D / 2, 9.5, GATE[0] / 2 + 2.7
    f = Flat("+z", z1)
    a, rise = GATE[0] / 2, 1.35
    vs = GATE[1] - rise
    pts = arch("round", a, rise, 13)
    slits = [(s * 3.25, y) for s in (-1, 1) for y in (1.5, 6.1)]
    holes = [(-a, 0, a, GATE[1]), (-1.0, 5.2, 1.0, 7.5)] + [(u - 0.21, y, u + 0.21, y + 1.35) for u, y in slits]
    holes += [(s * 1.5 - 0.13, 4.95, s * 1.5 + 0.13, 8.2) for s in (-1, 1)]
    stones(part, f, -hw, hw, 0.75, 8.6, holes, quoins=(True, True))
    for s in (-1, 1):
        u0, u1 = sorted((s * a, s * hw))
        plinth(part, f, u0, u1)
        n = 7       # the gate's jambs
        for k in range(n):
            l = 0.62 if k % 2 else 0.4
            v0, v1 = vs * k / n, vs * (k + 1) / n
            pad(part, "ashlar", f, rect(s * a, v0, s * a + l, v1) if s > 0 else rect(s * a - l, v0, s * a, v1), 0.0, 0.2, 0.03, mul(PALE, rnd.uniform(0.86, 1.0)), JOINT)
    for u, y in slits:
        arrow_slit(part, f, u, y)
    voussoirs(part, f, 0.0, vs, pts, 0.55, 0.0, 0.2, key=True)
    big = arch("round", a + 0.55, rise + 0.55, 14)
    voussoirs(part, f, 0.0, vs, big, 0.16, 0.0, 0.26, mul(PALE, 0.94))
    arch_fill(part, "ashlar", f, 0.0, vs, pts, GATE[1], 0.02, PALE, 0.55)
    # the slots the drawbridge's beams once swung in
    for s in (-1, 1):
        u = s * 1.5
        reveal(part, "ashlar", f, u - 0.13, 4.95, u + 0.13, 8.2, 0.05, -0.3, mul(PALE, 0.55))
        quad(part, "ashlar", [f.p(u - 0.13, 4.95, -0.3), f.p(u + 0.13, 4.95, -0.3), f.p(u + 0.13, 8.2, -0.3), f.p(u - 0.13, 8.2, -0.3)], mul(PALE, 0.12))
        for k in range(8):
            v0, v1 = 4.95 + 3.25 * k / 8, 4.95 + 3.25 * (k + 1) / 8
            for t in (-1, 1):
                l = 0.14
                e = u + t * 0.13
                pad(part, "ashlar", f, rect(e, v0, e + l, v1) if t > 0 else rect(e - l, v0, e, v1), 0.0, 0.085, 0.014, mul(PALE, rnd.uniform(0.85, 1.0)), JOINT)
        pad(part, "ashlar", f, rect(u - 0.32, 8.2, u + 0.32, 8.46), 0.0, 0.11, 0.02, PALE, JOINT)
    # the arms of Swanmere: a swan, in a framed niche
    quad(part, "ashlar", [f.p(-1, 5.2, -0.06), f.p(1, 5.2, -0.06), f.p(1, 7.5, -0.06), f.p(-1, 7.5, -0.06)], mul(FIELD, 0.62))
    reveal(part, "ashlar", f, -1, 5.2, 1, 7.5, 0.05, -0.06, PALE)
    for q in (rect(-1.16, 5.2, -0.94, 7.5), rect(0.94, 5.2, 1.16, 7.5)):
        pad(part, "ashlar", f, q, 0.0, 0.15, 0.03, PALE)
    mould(part, "ashlar", f, -1.3, 1.3, [(0, 7.46), (0.2, 7.54), (0.26, 7.66), (0.26, 7.74), (0, 7.86)], PALE)
    mould(part, "ashlar", f, -1.28, 1.28, [(0, 5.0), (0.16, 5.06), (0.2, 5.16), (0, 5.24)], PALE)
    shield = [(-0.72, 0.78), (-0.72, 0.0), (-0.6, -0.42), (-0.34, -0.72), (0.0, -0.94), (0.34, -0.72), (0.6, -0.42), (0.72, 0.0), (0.72, 0.78), (0.0, 0.7)]
    carving(part, f, 0.0, 6.4, 1.0, -0.06, 0.04, mul(PALE, 0.8), shield)
    carving(part, f, -0.04, 6.28, 0.98, 0.03, 0.12, (1.1, 1.08, 1.02))
    # flanks of the stone body
    for face in ("+x", "-x"):
        g = Flat(face, hw)
        u0, u1 = sorted((g.u_of(HD + T / 2 - 0.1), g.u_of(z1)))
        ends = (True, False) if g.u_of(1) < 0 else (False, True)
        stones(part, g, u0, u1, 0.75, 8.6, [], quoins=ends)
        plinth(part, g, u0, u1)
        quad(part, "ashlar", [g.p(u0, 8.6, 0), g.p(u1, 8.6, 0), g.p(u1, tall, 0), g.p(u0, tall, 0)], FIELD)
        quad(far, "stone", [g.p(u0, 0, -0.03), g.p(u1, 0, -0.03), g.p(u1, tall, -0.03), g.p(u0, tall, -0.03)], FAR_STONE)
        # inside the passage
        p = Flat(face, -a)
        v = sorted((p.u_of(HD - T / 2), p.u_of(z1)))
        panel(part, "stone", p, v[0], v[1], 0, GATE[1], 0.0, WHITE, step=1.2)
        # a gate leaf, folded back against the wall: boards, straps, studs
        lz = (z1 - a - 0.3, z1 - 0.3)
        l = sorted((p.u_of(lz[0]), p.u_of(lz[1])))
        for k in range(6):
            x0, x1 = l[0] + (l[1] - l[0]) * k / 6, l[0] + (l[1] - l[0]) * (k + 1) / 6
            pad(part, "timber", p, rect(x0, 0.06, x1, GATE[1] - 0.75), 0.02, 0.13, 0.012, mul(DOOR_OAK, rnd.uniform(0.75, 1.05)))
        for y in (0.5, 1.55, 2.6):
            pad(part, "metal", p, rect(l[0], y, l[1], y + 0.11), 0.12, 0.155, 0.01, IRON)
            for k in range(6):
                x = l[0] + (l[1] - l[0]) * (k + 0.5) / 6
                pad(part, "metal", p, rect(x - 0.03, y + 0.025, x + 0.03, y + 0.085), 0.15, 0.18, 0.018, mul(IRON, 1.4))
    quad(part, "timber", [V3(-a, GATE[1], HD - T / 2), V3(a, GATE[1], HD - T / 2), V3(a, GATE[1], z1 - 0.5), V3(-a, GATE[1], z1 - 0.5)], mul(OAK, 0.8), n=-UP)
    for k in range(4):
        block(part, "timber", (0, GATE[1] - 0.1, HD + 0.5 + k * 1.15), (GATE[0], 0.2, 0.22), OAK)
    # the raised portcullis
    z = z1 - 0.72
    for k in range(9):
        x = -a + 0.2 + (GATE[0] - 0.4) * k / 8
        block(part, "timber", (x, 3.5, z), (0.085, 1.1, 0.085), mul(OAK, 0.7), b=0.01)
        lathe(part, "metal", x, z, [(0.0, 2.78), (0.05, 2.96), (0.06, 3.04)], 5, IRON)
    for y in (3.12, 3.45, 3.78):
        block(part, "timber", (0, y, z), (GATE[0] - 0.1, 0.085, 0.07), mul(OAK, 0.7), b=0.01)
    # stone corbels carry the timbered storey out over the gate
    for k in range(7):
        corbel(part, f, -3.0 + k * 1.0, 8.55, 0.3, 2, 0.5, 0.75)
    mould(part, "ashlar", f, -hw, hw, [(0.0, 8.55), (0.06, 8.6), (0.06, 8.7), (0.0, 8.75)], PALE)
    quad(part, "ashlar", [f.p(-hw, 8.7, 0), f.p(hw, 8.7, 0), f.p(hw, tall, 0), f.p(-hw, tall, 0)], FIELD)
    mould(part, "timber", f, -hw, hw, [(0.0, 9.28), (0.58, 9.3), (0.6, 9.55), (0.5, 9.56)], OAK)
    zb, zf = 12.5, 21.5
    fr = Flat("+z", zf)
    wall(part, far, fr, hw, 6, [1, 2, 3, 4], tall, 3.6)
    for face in ("+x", "-x"):
        g = Flat(face, hw)
        u0, u1 = sorted((g.u_of(zb), g.u_of(zf)))
        ks = [k if g.u_of(1) > 0 else 5 - k for k in (3, 4)]
        wall(part, far, g, None, 6, ks, tall, 3.6, u0, u1)
    bk = Flat("-z", -zb)
    quad(part, "plaster", [bk.p(-hw, tall, 0), bk.p(hw, tall, 0), bk.p(hw, tall + 3.6, 0), bk.p(-hw, tall + 3.6, 0)], CREAM)
    # roof: a steep hipped pavilion, its ridge across the gate
    cz, y0, y1 = (zb + zf) / 2, tall + 3.6, 23.2
    bx, bz, rx = hw + 0.75, (zf - zb) / 2 + 0.75, 1.5
    fl = (0.62, 0.85)       # the flared foot: in, up
    l0 = math.hypot(*fl)
    for face, reach, side, top in (("+z", bz, bx, rx), ("-z", bz, bx, rx), ("+x", bx, bz, 0.0), ("-x", bx, bz, 0.0)):
        g = Flat(face, cz if face == "+z" else -cz if face == "-z" else 0.0, centre=cz if face in ("+x", "-x") else 0.0)
        inset = 0.0 if face in ("+z", "-z") else rx
        l1 = l0 + math.hypot(reach - fl[0] - inset, y1 - y0 - fl[1])
        def at(t, reach=reach, inset=inset, l1=l1):
            if t <= l0:
                return reach - fl[0] * t / l0, y0 - 0.08 + fl[1] * t / l0
            k = (t - l0) / (l1 - l0)
            return reach - fl[0] - (reach - fl[0] - inset) * k, y0 - 0.08 + fl[1] + (y1 - y0 - fl[1]) * k
        def ends(t, side=side, top=top, l1=l1):
            if t <= l0:
                return -(side - fl[0] * t / l0), side - fl[0] * t / l0
            k = (t - l0) / (l1 - l0)
            e = side - fl[0] + (top - side + fl[0]) * k
            return -e, e
        surf = lambda u, t, g=g, at=at: g.p(u, at(t)[1], at(t)[0])
        slates(part, surf, l1, ends)
        slates(far, surf, l1, ends, lod=True, curve=[0.0, l0, l1])
        quad(part, "timber", [g.p(-side, y0 - 0.1, reach), g.p(side, y0 - 0.1, reach), g.p(side - 0.75, y0 - 0.02, reach - 0.75), g.p(-side + 0.75, y0 - 0.02, reach - 0.75)], mul(OAK, 0.7), n=-UP)
        for k in range(12):
            block(part, "timber", g.p(-side + 0.9 + (side * 2 - 1.8) * k / 11, y0 - 0.16, reach - 0.36), (0.11, 0.15, 0.72), OAK, axes=(g.U, UP, g.N), b=0.012, skip=((2, -1),))
    for sx in (-1, 1):      # lead on the hips and the ridge
        for sz in (-1, 1):
            p0, p1 = V3(sx * (bx - fl[0]), y0 - 0.08 + fl[1], cz + sz * (bz - fl[0])), V3(sx * rx, y1 - 0.08, cz)
            pe = V3(sx * bx, y0 - 0.05, cz + sz * bz)
            for q0, q1 in ((pe, p0), (p0, p1)):
                t = unit(q1 - q0)
                s = unit(np.cross(t, UP))
                block(part, "metal", (q0 + q1) / 2 + np.cross(s, t) * 0.03, (float(np.linalg.norm(q1 - q0)) + 0.1, 0.12, 0.22), mul(LEAD, 1.2), axes=(t, np.cross(s, t), s), b=0.05)
        finial(part, (sx * rx, y1, cz), 2.0, sx > 0)
    block(part, "metal", (0, y1, cz), (rx * 2 + 0.2, 0.2, 0.26), mul(LEAD, 1.2), b=0.06)
    gate_dormer(part, far, fr, y0, cz, bz, y1)
    # corner turrets on corbelled rings
    for s in (-1, 1):
        x, zt, r = s * 4.45, z1 - 0.15, 1.1
        prof = [(0.12, 4.5)]
        for k in range(5):
            rr = 0.12 + (r + 0.06 - 0.12) * (k + 1) / 5
            prof += [(rr - 0.03, 4.6 + k * 0.3), (rr, 4.72 + k * 0.3), (rr, 4.84 + k * 0.3)]
        prof.append((r, 6.1))
        lathe(part, "ashlar", x, zt, prof, 16, PALE)
        t = Round(x, zt, r, math.atan2(1, s))
        lim = math.pi * r
        hs = []
        for deg, y in ((-35, 7.2), (35, 7.2), (0, 10.4)):
            u = r * math.radians(deg)
            arrow_slit(part, tangent(t, u), 0.0, y, 1.1, False)
            hs.append((u - 0.21, y, u + 0.21, y + 1.1))
        stones(part, t, -lim, lim, 6.1, 12.9, hs, 0.36, 0.55)
        mould(part, "ashlar", t, -lim, lim, [(0, 9.35), (0.08, 9.4), (0.08, 9.52), (0, 9.58)], PALE)
        lathe(part, "ashlar", x, zt, [(r, 12.8), (r + 0.1, 12.9), (r + 0.2, 13.06), (r + 0.2, 13.2), (r - 0.2, 13.2)], 16, PALE)
        cone(part, x, zt, [(r + 0.36, 13.12), (r + 0.02, 13.6), (0.08, 17.6)], 12, sweep=0.32)
        finial(part, (x, 17.6, zt), 1.2)
        lathe(far, "stone", x, zt, [(0.1, 4.5), (r - 0.03, 6.1), (r - 0.03, 13.0), (r + 0.15, 13.15)], 9, FAR_STONE)
        cone(far, x, zt, [(r + 0.36, 13.12), (r + 0.02, 13.6), (0.08, 17.6)], 9, True)
        lantern(part, (s * 2.75, 2.75, z1 + 0.06), V3(0, 0, 1))
    # far front, with the gate open in it
    panel(far, "stone", f, -hw, hw, 0, tall, -0.03, mul(FAR_STONE, 0.86), [(-a, 0, a, GATE[1])], 99)
    arch_fill(far, "stone", f, 0.0, vs, arch("round", a, rise, 6), GATE[1], -0.03, mul(FAR_STONE, 0.86))
    for q, slot, c in ((rect(-1, 5.2, 1, 7.5), "stone", 0.25), (rect(-0.6, 5.6, 0.6, 7.2), "stone", 0.8), (rect(-2.73, 4.9, -2.11, 8.0), "paint", 0), (rect(2.11, 4.9, 2.73, 8.0), "paint", 0)):
        quad(far, slot, [f.p(u, v, -0.01 + 0.02 * (c == 0.8)) for u, v in q], (0.05, 0.07, 0.17) if slot == "paint" else mul(FAR_STONE, c))
    for s in (-1, 1):
        x = s * (a + 0.12)
        quad(far, "stone", [V3(x, 0, IZ - T / 2), V3(x, 0, z1), V3(x, GATE[1], z1), V3(x, GATE[1], IZ - T / 2)], mul(FAR_STONE, 0.7), n=V3(-s, 0, 0))
    quad(far, "timber", [V3(-a - 0.2, GATE[1], IZ - T / 2), V3(a + 0.2, GATE[1], IZ - T / 2), V3(a + 0.2, GATE[1], z1 - 0.1), V3(-a - 0.2, GATE[1], z1 - 0.1)], mul(OAK, 0.4), n=-UP)
    banners(part)


def wall(part, far, f, hw, bays, ks, v0, h, u0=None, u1=None):
    """framed() for the gatehouse: its storey is closed, so windows are shallow and one-sided."""
    framed(part, far, f, -hw if u0 is None else u0, hw if u1 is None else u1, bays, ks, v0, h)


def gate_dormer(part, far, fr, y0, cz, bz, y1):
    """The big lucarne over the gate, on the wall head."""
    g = Flat("+z", fr.O[2] - 0.1)
    w, h, rise = 2.2, 2.3, 2.5
    v0, v1 = y0 - 0.25, y0 + h
    for s in (-1, 1):
        block(part, "ashlar", g.p(s * (w / 2 - 0.2), (v0 + v1) / 2, 0), (0.4, v1 - v0, 0.5), PALE, axes=(g.U, UP, g.N))
        block(part, "ashlar", g.p(s * (w / 2 - 0.2), v1 - 0.2, 0.03), (0.5, 0.16, 0.56), PALE, axes=(g.U, UP, g.N))
        q = g.p(s * (w / 2 - 0.05), v1 + 0.2, 0)
        lathe(part, "ashlar", q[0], q[2], [(0.16, q[1]), (0.16, q[1] + 0.5), (0.2, q[1] + 0.56), (0.0, q[1] + 1.3)], 8, PALE)
    glazing(part, g, -w / 2 + 0.4, v0 + 0.55, w / 2 - 0.4, v1, 0.0, False, 2, 0.62, 0.1)
    pad(part, "ashlar", g, rect(-w / 2 + 0.4, v0, w / 2 - 0.4, v0 + 0.55), 0.0, 0.18, 0.03, PALE)
    mould(part, "ashlar", g, -w / 2 - 0.12, w / 2 + 0.12, [(0, v1 - 0.02), (0.28, v1 + 0.04), (0.36, v1 + 0.18), (0.36, v1 + 0.28), (0, v1 + 0.34)], PALE)
    tri = [(-w / 2, v1 + 0.3), (w / 2, v1 + 0.3), (0, v1 + 0.3 + rise)]
    for pt, slot, d, c in ((part, "ashlar", 0.16, PALE), (far, "stone", 0.12, FAR_STONE)):
        add(pt, slot, [g.p(x, y, d) for x, y in tri], [g.N] * 3, [c] * 3, [(0, 1, 2)])
    carving(part, g, -0.02, v1 + 1.02, 0.62, 0.16, 0.24, (1.08, 1.06, 1.0))
    for s in (-1, 1):
        p0, p1 = np.array((s * (w / 2 + 0.12), v1 + 0.28)), np.array((0, v1 + 0.45 + rise))
        t = (p1 - p0) / np.hypot(*(p1 - p0))
        ax = g.U * t[0] + UP * t[1]
        nn = unit(np.cross(g.N, ax)) * (1 if s < 0 else -1)
        m = (p0 + p1) / 2
        block(part, "ashlar", g.p(m[0], m[1], 0.02) + nn * 0.04, (float(np.hypot(*(p1 - p0))), 0.17, 0.52), PALE, axes=(ax, nn, g.N if s < 0 else -g.N), b=0.03)
        for k in range(3):      # crockets
            c = p0 + (p1 - p0) * (0.25 + 0.25 * k)
            q = g.p(c[0], c[1], 0.02) + nn * 0.12
            lathe(part, "ashlar", q[0], q[2], [(0.05, q[1] - 0.06), (0.12, q[1] + 0.1), (0.07, q[1] + 0.2), (0.0, q[1] + 0.24)], 6, PALE, smooth=True)
        back = 3.6
        e = s * (w / 2 - 0.05)
        q = [g.p(e, v0, 0), g.p(e, v0, -back), g.p(e, v1 + 0.2, -back), g.p(e, v1 + 0.2, 0)]
        quad(part, "slate", q, mul(WHITE, 0.8), [(0, 0), (back, 0), (back, h), (0, h)], g.U * s)
        fe = s * (w / 2 + 0.2)
        l = math.hypot(w / 2 + 0.2, rise + 0.1)
        surf = lambda x, t, s=s, fe=fe: g.p(fe * (1 - t / l), v1 + 0.18 + (rise + 0.1) * t / l, x if s < 0 else -x - back)
        slates(part, surf, l, lambda t: (-back, 0.0), 0.34, 1.6)
        quad(far, "slate", [surf(-back, 0.0), surf(0.0, 0.0), surf(0.0, l), surf(-back, l)], mul(WHITE, 0.9), [(0, 0), (back, 0), (back, l), (0, l)])
    q = g.p(0, v1 + 0.5 + rise, 0.02)
    lathe(part, "ashlar", q[0], q[2], [(0.12, q[1] - 0.1), (0.09, q[1] + 0.3), (0.2, q[1] + 0.5), (0.13, q[1] + 0.7), (0.0, q[1] + 0.82)], 8, PALE, smooth=True)
    quad(far, "stone", [g.p(-w / 2, v0, 0.12), g.p(w / 2, v0, 0.12), g.p(w / 2, v1 + 0.3, 0.12), g.p(-w / 2, v1 + 0.3, 0.12)], FAR_STONE)
    quad(far, "glass", [g.p(-w / 2 + 0.4, v0 + 0.55, 0.15), g.p(w / 2 - 0.4, v0 + 0.55, 0.15), g.p(w / 2 - 0.4, v1, 0.15), g.p(-w / 2 + 0.4, v1, 0.15)], WHITE)


def banners(part):
    """Two long banners beside the gate: deep blue with a pale border."""
    f = Flat("+z", ISLE_D / 2 + 0.16)
    across = [(0.0, 1), (0.11, 1), (0.11, 0), (0.5, 0), (0.89, 0), (0.89, 1), (1.0, 1)]      # (place, border?)
    down = [(k / 8.0, 0) for k in range(8)] + [(0.955, 0), (0.955, 1), (1.0, 1)]
    for s in (-1, 1):
        u, w, v0, v1 = s * 2.42, 0.62, 5.1, 8.0
        n = len(across)
        for side, d in ((1, 0.0), (-1, -0.012)):
            pts, ns, cols = [], [], []
            for k, rim in down:
                for j, edge in across:
                    ph = k * 7.0 + j * 5.0 + s
                    pts.append(f.p(u + w * (j - 0.5), v1 - (v1 - v0) * k - 0.28 * (1 - abs(j - 0.5) * 2) * k ** 6, 0.03 + 0.035 * math.sin(ph) * k + d))
                    ns.append(unit(f.N * side + f.U * 0.25 * math.cos(ph) * k))
                    cols.append((0.5, 0.36, 0.12) if edge or rim else (0.028, 0.05, 0.16))
            add(part, "paint", pts, ns, cols, [(n * k + j, n * k + j + 1, n * k + n + j + 1, n * k + n + j) for k in range(len(down) - 1) for j in range(n - 1)])
        block(part, "metal", f.p(u, v1 + 0.02, 0.03), (w + 0.16, 0.05, 0.05), IRON, b=0.01)


# ---------- Island, bridge, kerb, courtyard ----------

def island():
    for name, face, at, half in (("N", "-z", ISLE_D / 2, ISLE_W / 2), ("S", "+z", ISLE_D / 2, ISLE_W / 2), ("W", "-x", ISLE_W / 2, ISLE_D / 2), ("E", "+x", ISLE_W / 2, ISLE_D / 2)):
        part, far = ("Range" + name, "near"), ("Range" + name, "far")
        f = Flat(face, at)
        flat = f.p
        f.p = lambda u, v, d=0.0, flat=flat: flat(u * (1 + 0.1 * max(0.0, -v - 0.2) / half), v, d + 0.1 * max(0.0, -v - 0.2))   # battered
        stones(part, f, -half, half, -3.1, -0.22, course=0.46, length=1.05, quoins=(True, True), proud=0.07)
        quad(part, "stone", [f.p(-half, -10.4, 0), f.p(half, -10.4, 0), f.p(half, -3.0, 0), f.p(-half, -3.0, 0)], mul(WHITE, 0.4))
        g = Flat(face, at)
        u = -half - 0.16
        while u < half + 0.16 - 1e-6:       # coping slabs
            e = min(half + 0.16, u + rnd.uniform(1.0, 1.6))
            e = half + 0.16 if half + 0.16 - e < 0.6 else e
            if not (name == "S" and u > -2.2 and e < 2.2):
                block(part, "ashlar", g.p((u + e) / 2, -0.1 + rnd.uniform(-0.008, 0.004), -0.2), (e - u - 0.015, 0.25, 0.75), mul(PALE, rnd.uniform(0.8, 0.96)), axes=(g.U, UP, g.N), b=0.03, skip=((1, -1),))
            u = e
        quad(far, "stone", [g.p(-half, -10.4, 0.5), g.p(half, -10.4, 0.5), g.p(half, 0.0, 0.0), g.p(-half, 0.0, 0.0)], mul(FAR_STONE, 0.9))
    # the water stair at the back: solid steps between low walls
    part = ("RangeN", "near")
    z0 = -ISLE_D / 2 - 3.3
    for k in range(6):
        top = WATER - 0.14 + 0.32 * k
        block(part, "ashlar", (0, top - 0.6, z0 + 0.6 * k), (3.0, 1.2, 0.64), mul(PALE, rnd.uniform(0.75, 0.9)), b=0.025)
    for s in (-1, 1):
        for k in range(3):
            block(part, "ashlar", (s * 1.7, WATER - 1.0 + 0.55 * k + 0.7, z0 + 0.2 + 1.1 * k + 0.3), (0.4, 2.2, 1.12), stone_tone(), b=0.03)
    # iron rings for the boats
    f = Flat("-z", ISLE_D / 2 + 0.22)
    for s in (-1, 1):
        for a, b in [(math.tau * k / 8, math.tau * (k + 1) / 8) for k in range(8)]:
            pad(part, "metal", f, [(s * 3.2 + 0.11 * math.cos(a), -1.2 + 0.11 * math.sin(a)), (s * 3.2 + 0.15 * math.cos(a), -1.2 + 0.15 * math.sin(a)), (s * 3.2 + 0.15 * math.cos(b), -1.2 + 0.15 * math.sin(b)), (s * 3.2 + 0.11 * math.cos(b), -1.2 + 0.11 * math.sin(b))], 0.0, 0.05, 0.008, IRON)


def bridge():
    """Three arches on cutwater piers. Built level; chateau.gd shears it up to the bank."""
    part, far = ("Bridge", "near"), ("Bridge", "far")
    z0, z1 = ISLE_D / 2, ISLE_D / 2 + BRIDGE_LEN
    hw = GATE[0] / 2 + 0.62                        # outside of the parapets
    piers = [z0 + BRIDGE_LEN * k for k in (0.33, 0.67)]
    half_p = 0.75
    spans = [(z0 - 0.1, piers[0] - half_p), (piers[0] + half_p, piers[1] - half_p), (piers[1] + half_p, z1 + 0.2)]
    spring, crown, deck = WATER - 0.1, -0.62, 0.0
    for face in ("+x", "-x"):
        f = Flat(face, hw)
        holes = []
        for a, b in spans:
            u0, u1 = sorted((f.u_of(a), f.u_of(b)))
            c, r = (u0 + u1) / 2, (u1 - u0) / 2
            pts = arch("round", r, crown - spring, 15)
            voussoirs(part, f, c, spring, pts, 0.42, 0.0, 0.12, key=True)
            # spandrels: wall between the arch and the deck
            arch_fill(part, "ashlar", f, c, spring, pts, crown, 0.03, mul(FIELD, 0.9))
            holes.append((u0, spring - 4.0, u1, crown))
            low = arch("round", r, crown - spring, 6)
            if b < z1:
                w0, w1 = sorted((f.u_of(b), f.u_of(b + 2 * half_p)))
                quad(far, "stone", [f.p(w0, spring, -0.02), f.p(w1, spring, -0.02), f.p(w1, deck + 0.95, -0.02), f.p(w0, deck + 0.95, -0.02)], FAR_STONE)
            arch_fill(far, "stone", f, c, spring, low, deck + 0.95, -0.02, FAR_STONE)
        e0, e1 = sorted((f.u_of(z0), f.u_of(z1)))
        stones(part, f, e0, e1, crown, deck - 0.12, course=0.26, length=0.7)
        mould(part, "ashlar", f, e0, e1, [(0, deck - 0.12), (0.12, deck - 0.06), (0.12, deck + 0.05), (0, deck + 0.12)], PALE)
        stones(part, f, e0, e1, deck + 0.12, deck + 0.82, course=0.35, length=0.85)
        g = Flat({"+x": "-x", "-x": "+x"}[face], -(hw - 0.45))
        i0, i1 = sorted((g.u_of(z0), g.u_of(z1)))
        stones(part, g, i0, i1, deck, deck + 0.82, course=0.41, length=0.85)
        u = z0
        while u < z1 - 1e-6:        # parapet coping
            e = min(z1, u + rnd.uniform(0.9, 1.4))
            e = z1 if z1 - e < 0.5 else e
            x = f.N[0] * (hw - 0.225)
            block(part, "ashlar", (x, deck + 0.9, (u + e) / 2), (0.62, 0.17, e - u - 0.012), mul(PALE, rnd.uniform(0.82, 0.98)), b=0.035)
            u = e
        quad(far, "stone", [g.p(i0, deck, -0.03), g.p(i1, deck, -0.03), g.p(i1, deck + 0.95, -0.03), g.p(i0, deck + 0.95, -0.03)], FAR_STONE)
        block(far, "stone", (f.N[0] * (hw - 0.225), deck + 0.9, (z0 + z1) / 2), (0.5, 0.1, BRIDGE_LEN), FAR_STONE, b=0.0)
        # piers: straight sides with pointed cutwaters, capped
        for pz in piers:
            s = f.N[0]
            base = [(s * (hw + 0.02), pz - half_p), (s * (hw + 1.0), pz), (s * (hw + 0.02), pz + half_p)]
            for (xa, za), (xb, zb) in zip(base, base[1:]):
                d = V3(xb - xa, 0, zb - za)
                l = float(np.linalg.norm(d))
                fr = Flat("+z", 0.0)
                fr.U = d / l if s < 0 else -d / l
                fr.N = unit(np.cross(fr.U, UP))
                fr.O = V3(xa, 0, za) if s < 0 else V3(xb, 0, zb)
                stones(part, fr, 0, l, WATER - 2.2, -0.75, course=0.36, length=0.7, base=mul(FIELD, 0.95))
                quad(far, "stone", [fr.p(0, -8, 0), fr.p(l, -8, 0), fr.p(l, -0.75, 0), fr.p(0, -0.75, 0)], mul(FAR_STONE, 0.9))
                quad(part, "stone", [fr.p(0, -9, 0), fr.p(l, -9, 0), fr.p(l, WATER - 2.1, 0), fr.p(0, WATER - 2.1, 0)], mul(WHITE, 0.4))
            for e in (-1, 1):
                quad(part, "ashlar", [V3(s * (hw - 0.1), -0.76, pz + e * (half_p + 0.12)), V3(s * (hw + 1.14), -0.76, pz), V3(s * (hw - 0.1), -0.08, pz)], mul(PALE, 0.95), n=unit(V3(s * 0.4, 0.8, e * 0.7)))
        # end posts on the bank
        x, pz = f.N[0] * (hw - 0.22), z1 + 0.25
        for k in range(4):
            block(part, "ashlar", (x, deck - 0.3 + 0.4 * k, pz), (0.62, 0.395, 0.62), mul(PALE, rnd.uniform(0.78, 0.95)), b=0.03)
        block(part, "ashlar", (x, deck + 1.17, pz), (0.78, 0.13, 0.78), PALE, b=0.035)
        lathe(part, "ashlar", x, pz, [(0.2, deck + 1.22), (0.11, deck + 1.3), (0.2, deck + 1.4), (0.24, deck + 1.54), (0.19, deck + 1.68), (0.0, deck + 1.78)], 12, PALE, smooth=True)
        block(far, "stone", (x, deck + 0.45, pz), (0.6, 2.0, 0.6), FAR_STONE, b=0.0)
    # vaults, pier sides and the cobbled deck
    for a, b in spans:
        c, r = (a + b) / 2, (b - a) / 2
        pts = arch("round", r, crown - spring, 15)
        for (u0, v0), (u1, v1) in zip(pts, pts[1:]):
            quad(part, "ashlar", [V3(-hw, spring + v0, c + u0), V3(hw, spring + v0, c + u0), V3(hw, spring + v1, c + u1), V3(-hw, spring + v1, c + u1)], mul(stone_tone(), 0.8),
                 n=unit(V3(0, -(v0 + v1) / 2 / (crown - spring), -(u0 + u1) / 2 / r)))
        quad(far, "stone", [V3(-hw, crown, a), V3(hw, crown, a), V3(hw, crown, b), V3(-hw, crown, b)], mul(FAR_STONE, 0.6), n=-UP)
    for pz in piers:
        for s in (-1, 1):
            f = Flat("+z" if s > 0 else "-z", pz * s + half_p)
            stones(part, f, -hw, hw, WATER - 2.2, spring, course=0.42, length=0.85)
            quad(part, "stone", [f.p(-hw, -9, 0), f.p(hw, -9, 0), f.p(hw, WATER - 2.1, 0), f.p(-hw, WATER - 2.1, 0)], mul(WHITE, 0.4))
            quad(far, "stone", [f.p(-hw, -8, 0), f.p(hw, -8, 0), f.p(hw, spring, 0), f.p(-hw, spring, 0)], FAR_STONE)
    n = 14
    for k in range(n):
        a, b = z0 - 0.15 + (BRIDGE_LEN + 0.6) * k / n, z0 - 0.15 + (BRIDGE_LEN + 0.6) * (k + 1) / n
        for x0, x1 in ((-hw + 0.45, -0.7), (-0.7, 0.7), (0.7, hw - 0.45)):
            quad(part, "pave", [V3(x0, 0.012, b), V3(x1, 0.012, b), V3(x1, 0.012, a), V3(x0, 0.012, a)], mul(WHITE, 0.95))
    quad(far, "pave", [V3(-hw + 0.45, 0.0, z1 + 0.4), V3(hw - 0.45, 0.0, z1 + 0.4), V3(hw - 0.45, 0.0, z0 - 0.1), V3(-hw + 0.45, 0.0, z0 - 0.1)], WHITE)


def kerb():
    """Pieces of the moat's outer wall, one course (0.5 m) tall and one 56th round;
    chateau.gd stacks them up to the bank. The foot of a piece is at y = 0."""
    l = math.tau * KERB_R / KERB_N + 0.1
    for k in range(3):
        part = ("Kerb" + str(k), "near")
        f = Flat("-z", 0.4)
        stones(part, f, -l / 2, l / 2, 0.0, 0.5, course=0.5, length=0.95, proud=0.09)
        if k == 0:              # the bank side of the top courses, where the ground falls away
            g = Flat("+z", 0.36)
            stones(("KerbBack", "near"), g, -l / 2, l / 2, 0.0, 0.5, course=0.5, length=0.95, proud=0.06)
        for s in (-1, 1):
            quad(part, "ashlar", [V3(s * l / 2, 0, -0.4), V3(s * l / 2, 0, 0.4), V3(s * l / 2, 0.5, 0.4), V3(s * l / 2, 0.5, -0.4)], mul(FIELD, 0.7), n=V3(s, 0, 0))
    part = ("KerbTop", "near")
    u = -l / 2
    for k in range(4):
        e = l / 2 if k == 3 else u + l / 4 * rnd.uniform(0.85, 1.15)
        block(part, "ashlar", ((u + e) / 2, 0.0 + rnd.uniform(-0.01, 0.01), -0.02), (e - u - 0.015, 0.2, 0.98), mul(PALE, rnd.uniform(0.74, 0.95)), b=0.04)
        u = e


def courtyard():
    part, far = ("Court", "near"), ("Court", "far")
    # fountain: two steps, an eight-sided basin with panels, a baluster, a bowl and a swan
    oct_ = math.pi / 8
    flat8(part, [(3.0, 0.0), (3.0, 0.08), (2.96, 0.1), (2.3, 0.1)], mul(PALE, 0.85))
    flat8(part, [(2.62, 0.1), (2.62, 0.2), (2.5, 0.28), (2.5, 0.56), (2.6, 0.62), (2.64, 0.7), (2.64, 0.78), (2.24, 0.8), (2.2, 0.4)], PALE)
    for k in range(8):
        a = math.tau * k / 8
        f = Flat("+z", 0)
        f.N, f.U = V3(math.cos(a), 0, math.sin(a)), V3(math.sin(a), 0, -math.cos(a))
        f.O = f.N * 2.5 * math.cos(oct_)
        for u in (-0.5, 0.5):
            pad(part, "ashlar", f, rect(u - 0.4, 0.3, u + 0.4, 0.54), 0.0, 0.035, 0.02, mul(PALE, 0.95), mul(PALE, 0.4))
    lathe(part, "ashlar", 0, 0, [(0.62, 0.3), (0.62, 0.78), (0.5, 0.86), (0.3, 0.95), (0.24, 1.15), (0.36, 1.45), (0.4, 1.6), (0.3, 1.8), (0.2, 1.92), (0.3, 2.0), (0.62, 2.1), (0.92, 2.26), (0.98, 2.36), (0.96, 2.42), (0.88, 2.42), (0.6, 2.3), (0.2, 2.26)], 20, PALE, smooth=True)
    for r, y, n in ((2.21, 0.7, 8), (0.86, 2.38, 16)):
        add(part, "water", [V3(r * math.cos(oct_ + math.tau * k / n), y, r * math.sin(oct_ + math.tau * k / n)) for k in range(n)], [UP] * n, [WHITE] * n, [tuple(range(n))])
    swan(part, 2.36)
    for sx in (-1, 1):
        for sz in (-1, 1):
            clipped(part, (sx * 9.0, 0.35, sz * 5.5), (3.6, 0.7, 2.2))
            clipped(part, (sx * 9.0, 1.2, sz * 5.5), 0.7, True)
            block(far, "leaf", (sx * 9.0, 0.5, sz * 5.5), (3.4, 1.0, 2.0), (0.4, 0.52, 0.28), b=0.0)
    for s in (-1, 1):       # two lamp posts
        lathe(part, "metal", s * 6.0, 2.0, [(0.2, 0.0), (0.2, 0.12), (0.12, 0.22), (0.06, 0.3), (0.05, 1.2), (0.08, 1.25), (0.05, 1.3), (0.04, 2.5), (0.13, 2.56), (0.0, 2.57)], 8, IRON, smooth=True)
        block(part, "lantern", (s * 6.0, 2.78, 2.0), (0.24, 0.4, 0.24), WHITE, b=0.01)
        for a in (-1, 1):
            for b in (-1, 1):
                block(part, "metal", (s * 6.0 + a * 0.14, 2.78, 2.0 + b * 0.14), (0.03, 0.46, 0.03), IRON, b=0.004)
        lathe(part, "metal", s * 6.0, 2.0, [(0.25, 2.98), (0.2, 3.05), (0.05, 3.2), (0.05, 3.26), (0.0, 3.32)], 8, IRON)
    lathe(far, "stone", 0, 0, [(2.6, 0), (2.6, 0.78), (2.2, 0.78), (2.2, 0.5)], 8, FAR_STONE)
    lathe(far, "stone", 0, 0, [(0.35, 0.5), (0.35, 1.9), (0.95, 2.3), (0.95, 2.4), (0, 2.4)], 8, FAR_STONE)
    # the stair to the upper storey, along the west front
    sw, n = 1.3, 16
    x = -IX + sw / 2 + 0.05
    zt, zf = UP_DOOR_Z + 0.8, UP_DOOR_Z + 0.8 + 5.8
    run = zf - zt
    for k in range(n):
        y = H1 - (k + 0.5) * H1 / n + 0.05
        z = zt + (k + 0.5) * run / n
        block(part, "ashlar", (x, y - 0.08, z + 0.02), (sw, 0.16, run / n + 0.06), mul(PALE, rnd.uniform(0.8, 0.95)), b=0.02)
        quad(part, "ashlar", [V3(x - sw / 2, y - H1 / n - 0.1, z + run / n / 2), V3(x + sw / 2, y - H1 / n - 0.1, z + run / n / 2), V3(x + sw / 2, y - 0.12, z + run / n / 2), V3(x - sw / 2, y - 0.12, z + run / n / 2)], mul(PALE, 0.7))
    f = Flat("+x", x + sw / 2 + 0.14)
    lz0 = UP_DOOR_Z - 1.12
    # its side wall: stones under the rake
    stones(part, f, -(zf + 0.12), -lz0, 0.0, H1 - 0.3, quoins=(False, True), top=None, holes=rake_holes(f, zt, zf, run))
    rail = lambda z: H1 - (z - zt) / run * H1 if z > zt else H1
    m = 7
    for k in range(m):              # raking string, parapet and coping
        a, b = zt + run * k / m, zt + run * (k + 1) / m
        for side, at in ((1, x + sw / 2 + 0.245), (-1, x + sw / 2 - 0.005)):
            g = Flat("+x" if side > 0 else "-x", at * side)
            q = [(g.u_of(a), rail(a)), (g.u_of(b), rail(b))]
            q.sort()
            low = 0.5 if side > 0 else 0.0
            pad(part, "ashlar", g, [(q[0][0], q[0][1] - low), (q[1][0], q[1][1] - low), (q[1][0], q[1][1] + 0.92), (q[0][0], q[0][1] + 0.92)], 0.0, 0.03, 0.02, stone_tone(mul(PALE, 0.85)), JOINT)
        t = unit(V3(0, rail(b) - rail(a), b - a))
        block(part, "ashlar", V3(x + sw / 2 + 0.12, (rail(a) + rail(b)) / 2 + 0.98, (a + b) / 2), (0.42, 0.14, math.hypot(b - a, rail(b) - rail(a)) - 0.01), PALE, axes=(V3(1, 0, 0), np.cross(t, V3(1, 0, 0)), t), b=0.03)
    block(part, "ashlar", (x + sw / 2 + 0.12, 0.55, zf + 0.16), (0.46, 1.3, 0.46), PALE, b=0.03)
    q = (x + sw / 2 + 0.12, 1.2, zf + 0.16)
    lathe(part, "ashlar", q[0], q[2], [(0.16, q[1]), (0.1, q[1] + 0.08), (0.2, q[1] + 0.22), (0.16, q[1] + 0.36), (0.0, q[1] + 0.44)], 10, PALE, smooth=True)
    # landing
    lz, ld = (UP_DOOR_Z - 0.9 + zt) / 2, zt - (UP_DOOR_Z - 0.9)
    block(part, "ashlar", (x, H1 - 0.14, lz), (sw + 0.05, 0.3, ld), mul(PALE, 0.9), b=0.02)
    for c, s in (((x + sw / 2 + 0.12, H1 + 0.45, lz - 0.12), (0.27, 0.92, ld + 0.25)), ((x + 0.12, H1 + 0.45, UP_DOOR_Z - 1.0), (sw + 0.3, 0.92, 0.27))):
        block(part, "ashlar", c, s, mul(PALE, 0.85), b=0.02)
        block(part, "ashlar", (c[0], H1 + 0.98, c[2]), (s[0] + 0.15, 0.14, s[2] + 0.15), PALE, b=0.03)
    quad(far, "stone", [V3(x + sw / 2 + 0.2, 0, zf), V3(x + sw / 2 + 0.2, 0, zt), V3(x + sw / 2 + 0.2, H1 + 0.9, zt), V3(x + sw / 2 + 0.2, 0.9, zf)], FAR_STONE, n=V3(1, 0, 0))
    quad(far, "stone", [V3(x - sw / 2, 0, zf), V3(x + sw / 2, 0, zf), V3(x + sw / 2, H1, zt), V3(x - sw / 2, H1, zt)], FAR_STONE, n=unit(V3(0, 1, 1)))


def clipped(part, c, s, ball=False):
    """Clipped box: a leafy block or ball, its surface uneven, with a few flowers."""
    pts, ns, cols, faces = [], [], [], []
    def sheet(nu, nv, fn):
        k = len(pts)
        for j in range(nv + 1):
            for i in range(nu + 1):
                p, q = fn(i / nu, j / nv)
                w = float(noise(np.array([p[0] * 5.0 + p[1] * 3.1]), np.array([p[2] * 5.0 - p[1] * 4.3]), 9)[0])
                pts.append(p + q * (w - 0.5) * 0.14)
                ns.append(unit(q + V3(w - 0.5, 0, 0.5 - w) * 0.7))
                t = 0.55 + 0.6 * w
                cols.append((0.62 * t, 0.8 * t, 0.42 * t))
        faces.extend((k + j * (nu + 1) + i, k + j * (nu + 1) + i + 1, k + (j + 1) * (nu + 1) + i + 1, k + (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu))
    c = V3(*c)
    if ball:
        def fn(a, b):
            d = V3(math.sin(math.pi * b) * math.cos(math.tau * a), math.cos(math.pi * b), math.sin(math.pi * b) * math.sin(math.tau * a))
            return c + d * s, d
        sheet(16, 9, fn)
    else:
        h = [k / 2.0 for k in s]
        for ax, sg in ((0, 1), (0, -1), (2, 1), (2, -1), (1, 1)):
            o = [k for k in range(3) if k != ax]
            def fn(a, b, ax=ax, sg=sg, o=o):
                p, q = np.zeros(3), np.zeros(3)
                p[ax], q[ax] = sg * h[ax], sg
                for k, t in zip(o, (a, b)):
                    p[k] = (t * 2 - 1) * h[k]
                    q[k] = 0.9 * (t * 2 - 1) ** 5      # rounded at the edges
                return c + p, unit(q)
            sheet(max(3, int(s[o[0]] / 0.22)), max(3, int(s[o[1]] / 0.22)), fn)
    add(part, "leaf", pts, ns, cols, faces)
    for _ in range(14 if ball else 34):
        p, q = pts[k := rnd.randrange(len(pts))], ns[k]
        if q[1] < -0.2:
            continue
        a = unit(np.cross(q, V3(0.3, 0.2, 0.9)))
        b = np.cross(q, a)
        r_ = rnd.uniform(0.035, 0.06)
        ring = [p + q * 0.03 + (a * math.cos(math.tau * i / 5) + b * math.sin(math.tau * i / 5)) * r_ for i in range(5)]
        add(part, "paint", ring, [q] * 5, [rnd.choice([(0.9, 0.62, 0.68), (0.95, 0.9, 0.85), (0.8, 0.36, 0.45)])] * 5, [tuple(range(5))])


def rake_holes(f, zt, zf, run):
    """The part of the stair's side wall above the steps, course by course, and the doorway under its landing."""
    out = []
    n = 24
    for k in range(n):
        v0, v1 = H1 * k / n, H1 * (k + 1) / n
        z = zt + run * (1 - v1 / H1)
        out.append((f.u_of(zf + 0.2), v0, f.u_of(z + 0.05), v1))
    out.append((f.u_of(zt - 0.05), -0.1, f.u_of(UP_DOOR_Z - 1.2), H1))     # open under the landing, as before
    return out


def flat8(part, prof, col):
    """lathe with eight flat sides."""
    for k in range(8):
        a = [math.tau * (k + e) / 8 + math.pi / 8 for e in (0, 1)]
        rad = [V3(math.cos(x), 0, math.sin(x)) for x in a]
        m = unit(rad[0] + rad[1])
        for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
            l = max(1e-6, math.hypot(r1 - r0, y1 - y0))
            nr = unit(m * (y1 - y0) / l - UP * (r1 - r0) / l)
            quad(part, "ashlar", [rad[0] * r0 + UP * y0, rad[1] * r0 + UP * y0, rad[1] * r1 + UP * y1, rad[0] * r1 + UP * y1], col, n=nr)


def swan(part, y):
    """The stone swan on the fountain, wings half raised."""
    col = (1.12, 1.1, 1.04)
    def ball(c, s, ax=None, nu=12, nv=8):
        ax = ax or (V3(1, 0, 0), UP, V3(0, 0, 1))
        pts, ns = [], []
        for j in range(nv + 1):
            for i in range(nu + 1):
                th, ph = math.pi * j / nv, math.tau * i / nu
                d = (math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph))
                pts.append(np.asarray(c, float) + sum(ax[k] * d[k] * s[k] for k in range(3)))
                ns.append(unit(sum(ax[k] * d[k] / s[k] for k in range(3))))
        w = nu + 1
        add(part, "ashlar", pts, ns, [col] * len(pts), [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(nv) for i in range(nu)])
    tilt = unit(V3(0, 0.18, 1))
    side = V3(1, 0, 0)
    ball((0, y + 0.2, 0), (0.21, 0.19, 0.4), (side, unit(np.cross(tilt, side)), tilt))
    ball((0, y + 0.32, -0.4), (0.1, 0.045, 0.17), (side, unit(np.cross(unit(V3(0, -0.75, 1)), side)), unit(V3(0, -0.75, 1))), 8, 6)     # tail
    # neck: a tube along an S
    path = [V3(0, y + 0.26, 0.3), V3(0, y + 0.42, 0.44), V3(0, y + 0.6, 0.44), V3(0, y + 0.76, 0.34), V3(0, y + 0.93, 0.3), V3(0, y + 1.06, 0.37), V3(0, y + 1.09, 0.47)]
    rad = [0.12, 0.085, 0.066, 0.058, 0.054, 0.054, 0.05]
    pts, ns = [], []
    for k, (p, r) in enumerate(zip(path, rad)):
        t = unit(path[min(k + 1, 6)] - path[max(k - 1, 0)])
        b = unit(np.cross(side, t))
        for i in range(9):
            a = math.tau * i / 8
            d = side * math.cos(a) + b * math.sin(a)
            pts.append(p + d * r)
            ns.append(d)
    add(part, "ashlar", pts, ns, [col] * len(pts), [(k * 9 + i, k * 9 + i + 1, (k + 1) * 9 + i + 1, (k + 1) * 9 + i) for k in range(6) for i in range(8)])
    ball((0, y + 1.085, 0.5), (0.058, 0.056, 0.09), None, 8, 6)
    ball((0, y + 1.05, 0.61), (0.03, 0.022, 0.085), None, 6, 4)
    for s in (-1, 1):       # wings: layered blades
        for k in range(4):
            back = unit(V3(s * (0.42 + 0.1 * k), 0.75 - 0.16 * k, -0.85 - 0.12 * k))
            c = V3(s * (0.17 + 0.035 * k), y + 0.36 - 0.03 * k, -0.04 - 0.03 * k) + back * 0.16
            out = unit(np.cross(back, V3(s * 0.15, -0.6, -0.5)))
            ball(c, (0.028, 0.12 - 0.012 * k, 0.33 - 0.02 * k), (out, unit(np.cross(back, out)), back), 8, 6)


# ---------- Finish: weathering, occlusion, export ----------

def noise(x, y, seed=0):
    """Smooth value noise in 0..1."""
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    fx, fy = x - xi, y - yi
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    def h(a, b):
        n = (a * 374761393 + b * 668265263 + seed * 1274126177) & 0x7FFFFFFF
        n = ((n ^ (n >> 13)) * 1103515245) & 0x7FFFFFFF
        return (n % 100003) / 100003.0
    return (h(xi, yi) * (1 - fx) + h(xi + 1, yi) * fx) * (1 - fy) + (h(xi, yi + 1) * (1 - fx) + h(xi + 1, yi + 1) * fx) * fy


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def weather(chunk, slot, v, n, c):
    """Rain streaks, damp feet, moss on ledges, and the moat's tide mark."""
    if slot not in ("ashlar", "plaster", "stone") or chunk.startswith("Kerb"):
        return c
    x, y, z = v[:, 0], v[:, 1].copy(), v[:, 2]
    if chunk == "Bridge":
        y = y + (z - ISLE_D / 2) * BRIDGE_RISE / BRIDGE_LEN
    along = x + z * 1.013
    wall_ = np.abs(n[:, 1]) < 0.5
    if slot == "plaster":
        k = 0.86 + 0.14 * noise(along * 0.8, y * 0.5, 3)
        return c * k[:, None]
    if slot == "stone" and (y > -2.0).all():
        return c
    k = 0.8 + 0.28 * noise(along * 2.3, y * 0.22, 1) * wall_ + 0.14 * ~wall_ + 0.12 * noise(along * 0.45, y * 0.4, 2)
    c = c * np.minimum(k, 1.12)[:, None]
    moss = np.array((0.42, 0.5, 0.24))
    damp = (1 - step(0.0, 0.9 + 0.9 * noise(along * 0.7, y * 0, 5), y)) * (y > -0.05) * wall_ * 0.5
    up = step(0.35, 0.9, n[:, 1]) * step(0.45, 0.75, noise(x * 1.7, z * 1.7 + y, 6)) * 0.55 * (y < 17.0)
    for m in (damp, up):
        c = c * (1 - m[:, None]) + c * moss * 1.25 * m[:, None]
    wet = 1 - step(-1.72, -1.1 + 0.5 * noise(along * 1.3, y * 0, 7), y)        # above the water: stained
    slime = 1 - step(-1.98, -1.62, y)
    c = c * (1 - wet[:, None] * 0.55) + c * np.array((0.5, 0.56, 0.34)) * wet[:, None] * 0.55
    c = c * (1 - slime[:, None]) + c * np.array((0.2, 0.28, 0.14)) * slime[:, None]
    return c


def occlusion(tree, v, n, reach=1.5, rays=14):
    """How open the sky is round each vertex (cosine-weighted), 0..1."""
    dirs = []
    for k in range(rays):
        r = math.sqrt((k + 0.5) / rays)
        a = k * 2.399963
        dirs.append((r * math.cos(a), r * math.sin(a), math.sqrt(max(0.0, 1 - r * r))))
    out = np.ones(len(v))
    cast = tree.ray_cast
    for i in range(len(v)):
        nn = n[i]
        t = np.cross(nn, (0.0, 1.0, 0.0) if abs(nn[1]) < 0.9 else (1.0, 0.0, 0.0))
        t = t / np.linalg.norm(t)
        b = np.cross(nn, t)
        o = Vector(v[i] + nn * 0.03)
        s = 0.0
        for d in dirs:
            hit = cast(o, Vector(t * d[0] + b * d[1] + nn * d[2]), reach)[3]
            if hit is not None:
                s += 1.0 - hit / reach
        out[i] = 1.0 - s / rays
    return out


def finish():
    arrays, tv, tf = {}, [], []
    for key, s in store.items():
        v, n, c = np.array(s.v, float), np.array(s.n, float), np.array(s.c, float)
        n[np.linalg.norm(n, axis=1) < 1e-6] = (0, 1, 0)      # (a smooth profile that folds back on itself)
        n /= np.linalg.norm(n, axis=1)[:, None]
        faces = []
        for f in s.f:           # wind every face the way its normals look
            a, b, d = v[f[0]], v[f[1]], v[f[2]]
            g = np.cross(b - a, d - a)
            if len(f) == 4:
                g = g + np.cross(d - a, v[f[3]] - a)
            if float(g @ g) < 1e-14:
                continue
            faces.append(f if float(g @ n[list(f)].sum(0)) >= 0 else f[::-1])
        arrays[key] = [v, n, c, np.array(s.uv, float), faces]
        if key[1] == "near" and not key[0].startswith("Kerb") and key[2] not in ("glass", "metal", "water", "leaf", "paint", "day"):
            k = len(tv)
            tv.extend(map(tuple, v))
            tf.extend(tuple(i + k for i in f) for f in faces)
    def ground(x0, z0, x1, z1, y):
        k = len(tv)
        tv.extend([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)])
        tf.append((k, k + 1, k + 2, k + 3))
    ground(-ISLE_W / 2, -ISLE_D / 2, ISLE_W / 2, ISLE_D / 2, 0.0)
    for y in (H1 - 0.25, H1 + 0.05, EAVE - 0.06):
        for r in ((-HW, -HD, HW, -IZ), (-HW, IZ, HW, HD), (-HW, -IZ, -IX, IZ), (IX, -IZ, HW, IZ)):
            ground(*r, y)
    tree = BVHTree.FromPolygons(tv, tf)
    total = {"near": 0, "far": 0}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = {}
    for (chunk, lod, slot), (v, n, c, uv, faces) in arrays.items():
        c = weather(chunk, slot, v, n, c)
        if lod == "near" and not chunk.startswith("In") and slot not in ("glass", "lantern", "water", "leaf", "day") and not chunk.startswith("Kerb"):
            ao = occlusion(tree, v, n)      # (rooms are lit by their lamps and keep their own tone)
            low = 0.6 if slot == "plaster" else 0.45 if slot == "timber" else 0.28
            c = c * (low + (1 - low) * ao ** 1.2)[:, None]
        name = "%s_%s_%s" % (chunk, lod, slot)
        me = bpy.data.meshes.new(name)
        me.from_pydata([(p[0], -p[2], p[1]) for p in v], [], faces)
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        col.data.foreach_set("color", np.concatenate([np.clip(c, 0, 1), np.ones((len(c), 1))], 1).ravel())
        if slot == "slate":
            lay = me.uv_layers.new(name="UV")
            idx = np.empty(len(me.loops), np.int32)
            me.loops.foreach_get("vertex_index", idx)
            lay.data.foreach_set("uv", uv[idx].ravel())
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.normals_split_custom_set_from_vertices([(q[0], -q[2], q[1]) for q in n])
        if slot not in mats:
            mats[slot] = bpy.data.materials.new(slot)
        me.materials.append(mats[slot])
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.select_set(True)
        total[lod] += sum(len(f) - 2 for f in faces)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE",
                              export_active_vertex_color_when_no_material=True, export_animations=False, export_tangents=False)
    per = {}
    for (chunk, lod, slot), a in arrays.items():
        if lod == "near":
            per[chunk] = per.get(chunk, 0) + sum(len(f) - 2 for f in a[4])
    print("wrote %s: %.1f MB, near %d tris, far %d tris, %d objects" % (OUT, os.path.getsize(OUT) / 1e6, total["near"], total["far"], len(arrays)))
    print("  ".join("%s %d" % kv for kv in per.items()))


if __name__ == "__main__":
    ranges()
    for nm, a, b in (("NE", 1, -1), ("NW", -1, -1), ("SE", 1, 1), ("SW", -1, 1)):
        tower(nm, a, b)
    gatehouse()
    island()
    bridge()
    kerb()
    courtyard()
    finish()
