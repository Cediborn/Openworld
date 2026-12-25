"""The stone-cutting kit behind swanmere.py and valcourt.py: walls cut stone by
stone, mouldings, arches, windows, slates and timber framing, with each stone's
tone, the weathering and baked ambient occlusion in vertex colours.

Coordinates are the game's: x, y up, +z. Everything goes into `store`, one object
per (chunk, near or far, material slot), exported as <chunk>_<near|far>_<slot>;
scripts/chateau.gd (_model) gives each slot its material and swaps near for far.

(site_kit.py builds whole sites with painted textures; here the joints are real.)
"""
import math
import os
import random

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

T = 0.7             # wall thickness (chateau.gd)
room_of = None      # set by a building: point -> the room a window wall's inner side belongs to
IN_CHUNKS = ()      # chunks whose inner faces room_of sorts (prefixes)
CUTS = []           # places along the walls where rooms meet: inner faces are cut there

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

def add(part, slot, pts, normals, cols, faces, uvs=None):
    if part[1] == "near" and room_of and part[0].startswith(IN_CHUNKS) and slot not in ("slate", "glass"):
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


# ---------- Frames: where a wall's (along, up, out) lies in the building ----------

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
    walls = [s * a for a in CUTS for s in (-1, 1)] if inside else []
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


def stone_tone(base=FIELD, vary=1.0):
    """A stone's own colour. vary: how far stones differ (1: mixed fieldstone, 0: all alike)."""
    k = 1.0 + (rnd.uniform(0.82, 1.16) - 1.0) * vary
    c = mul(base, k)
    r = rnd.random()
    if r < 0.08:
        c = mix(c, (0.86, 0.66, 0.42), 0.45 * vary)      # an ochre one
    elif r < 0.2:
        c = mix(c, (0.5, 0.52, 0.53), 0.5 * vary)        # a grey one
    elif r < 0.27:
        c = mul(c, 1.0 - 0.22 * vary)
    return c


def stones(part, f, u0, u1, v0, v1, holes=(), course=0.39, length=0.82, quoins=(False, False), base=FIELD, proud=0.05, top=None, vary=1.0):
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
                c = mul(PALE, rnd.uniform(0.86, 1.0)) if q else stone_tone(base, vary)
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


def plinth(part, f, u0, u1, h=0.75):
    """A battered foot with a chamfered top, in big stones."""
    u = u0
    while u < u1 - 1e-6:
        e = min(u1, u + rnd.uniform(0.9, 1.5))
        if u1 - e < 0.5:
            e = u1
        pad(part, "ashlar", f, rect(u, 0.0, e, h), 0.0, 0.17, 0.05, stone_tone(mul(FIELD, 0.95)), JOINT, 0.008)
        u = e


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


def clipped(part, c, s, ball=False, cone=0.0, flowers=None):
    """Clipped box: a leafy block, ball or cone (its height), its surface uneven, with a few flowers."""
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
        def spire(a, b):
            d = V3(math.cos(math.tau * a), 0, math.sin(math.tau * a))
            return c + d * s * (1.0 - b) * (1.04 - 0.1 * b) + UP * cone * b, unit(d + UP * s / cone)
        sheet(16, 14 if cone else 9, spire if cone else fn)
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
    for _ in range(flowers if flowers is not None else 14 if ball else 34):
        p, q = pts[k := rnd.randrange(len(pts))], ns[k]
        if q[1] < -0.2:
            continue
        a = unit(np.cross(q, V3(0.3, 0.2, 0.9)))
        b = np.cross(q, a)
        r_ = rnd.uniform(0.035, 0.06)
        ring = [p + q * 0.03 + (a * math.cos(math.tau * i / 5) + b * math.sin(math.tau * i / 5)) * r_ for i in range(5)]
        add(part, "paint", ring, [q] * 5, [rnd.choice([(0.9, 0.62, 0.68), (0.95, 0.9, 0.85), (0.8, 0.36, 0.45)])] * 5, [tuple(range(5))])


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


# ---------- Finish: occlusion, export ----------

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


def finish(out, weather, grounds, shade={}, origins={}, uv_slots=()):
    """Winds, weathers, shades and exports everything in the store: the near set to the
    .glb `out`, the far set (and the Kerb pieces) to <out>_far.glb, so that the game can
    keep the far one always and bring in the near one when you come close.
    weather(chunk, slot, v, n, c) returns the colours; grounds: level faces that are the
    game's own, [(x0, z0, x1, z1, y)], which only cast shade. shade: {slot: how dark its deepest corners get}.
    uv_slots: slots besides the slates that are laid by hand (their uvs are kept).
    origins: {chunk: (x, y, z)}: a kit's pieces stand apart while they are made, and come out
    at their own origins."""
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
    for g in grounds:
        ground(*g)
    tree = BVHTree.FromPolygons(tv, tf)
    total = {"near": 0, "far": 0}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = {}
    for (chunk, lod, slot), (v, n, c, uv, faces) in arrays.items():
        c = weather(chunk, slot, v, n, c)
        if lod == "near" and not chunk.startswith("In") and slot not in ("glass", "lantern", "water", "leaf", "day") and not chunk.startswith("Kerb"):
            ao = occlusion(tree, v, n)      # (rooms are lit by their lamps and keep their own tone)
            low = shade.get(slot, {"plaster": 0.6, "timber": 0.45}.get(slot, 0.28))
            c = c * (low + (1 - low) * ao ** 1.2)[:, None]
        name = "%s_%s_%s" % (chunk, lod, slot)
        me = bpy.data.meshes.new(name)
        v = v - np.array(origins.get(chunk, (0.0, 0.0, 0.0)))
        me.from_pydata([(p[0], -p[2], p[1]) for p in v], [], faces)
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        col.data.foreach_set("color", np.concatenate([np.clip(c, 0, 1), np.ones((len(c), 1))], 1).ravel())
        if slot == "slate" or slot in uv_slots:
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
    far_out = out.replace(".glb", "_far.glb")
    has_far = any(k[1] == "far" or k[0].startswith("Kerb") for k in arrays)
    for path, far in ((out, False), (far_out, True))[:2 if has_far else 1]:
        for ob in bpy.context.scene.objects:
            ob.select_set(("_far_" in ob.name or ob.name.startswith("Kerb")) == far)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE",
                                  export_active_vertex_color_when_no_material=True, export_animations=False, export_tangents=False)
    per = {}
    for (chunk, lod, slot), a in arrays.items():
        if lod == "near":
            per[chunk] = per.get(chunk, 0) + sum(len(f) - 2 for f in a[4])
    print("wrote %s: %.1f MB (far %.2f MB), near %d tris, far %d tris, %d objects" % (os.path.normpath(out), os.path.getsize(out) / 1e6, os.path.getsize(far_out) / 1e6 if has_far else 0.0, total["near"], total["far"], len(arrays)))
    print("  ".join("%s %d" % kv for kv in per.items()))
