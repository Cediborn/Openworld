"""The Church of the Mended Isle, cut stone by stone in Blender for scripts/church.gd.

    python church.py            (bpy from pip, or: blender -b -P church.py)

Writes assets/sites/church.glb (near) and church_far.glb. Coordinates are the
church's own: the door faces +z, the altar stands at -z, y = 0 is the nave floor.
Sizes are church.gd's; the colliders, pews, altar and lamps stay there.

Outside: a moulded plinth, buttresses with set-offs and pinnacles, traceried
windows, a carved portal under a rose window, two towers with louvred belfries
and slated spires, a fleche. Inside (the In... chunks, one per bay so that few
lamps reach each): clustered piers under a ribbed vault, as high as the walls.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import stonework
from stonework import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/sites/church.glb")

HW, HD, H = 8.0, 20.0, 12.0        # half width, half depth, walls
TH = stonework.T = 0.6
FLOOR = 0.6                        # the floor over the ground
WINZ = [-17 + (k + 0.5) * 6.8 for k in range(5)]
BUTZ = [-17 + k * 6.8 for k in range(6)]
PIERZ = [-13.0 + 4.0 * k for k in range(7)]
BAYS = [-19.4] + PIERZ + [14.75]
PX, SPRING, CROWN = 4.2, 10.0, 14.9
TX, TZ, TW, TOP = 5.5, 17.5, 2.75, 24.0     # tower centres, half width, height
PITCH = math.radians(55)
EAVE = HW + 0.8
RIDGE = H + math.tan(PITCH) * EAVE
WALLS = (0.80, 0.78, 0.72)
IN = (0.84, 0.87, 0.92)      # limewashed, against the yellow of the stone photo
DARK = (0.02, 0.02, 0.024)
BLUE, RED, GOLD, GREEN, VIOLET = (0.05, 0.12, 0.75), (0.70, 0.03, 0.04), (0.95, 0.55, 0.08), (0.05, 0.42, 0.14), (0.35, 0.08, 0.62)

bay_of = lambda z: "Bay%d" % (0 if z < -13 else 1 if z < -5 else 2 if z < 3 else 3 if z < 11 else 4)


def room_of(p):
    x, y, z = p
    if abs(x) < HW - 0.26 and abs(z) < HD - 0.26 and -0.1 < y < 15.6 and not (abs(x) > TX - TW + 0.02 and z > TZ - TW + 0.02):
        return bay_of(z)
    return None

stonework.room_of = room_of
stonework.IN_CHUNKS = ("Side", "East", "Front", "Tower")


# ---------- Helpers ----------

def sweep(part, pts, w, d, col, slot="ashlar", up=None):
    """A moulded rib along 3D points, hanging d below them."""
    pts = [np.asarray(p, float) for p in pts]
    prof = [(-w / 2, 0.0), (-w / 2, -d * 0.45), (-w * 0.17, -d * 0.8), (0.0, -d), (w * 0.17, -d * 0.8), (w / 2, -d * 0.45), (w / 2, 0.0)]
    rings = []
    for k, p in enumerate(pts):
        t = unit(pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)])
        s = unit(np.cross(t, UP)) if up is None else up
        n = unit(np.cross(s, t))
        n = n if n[1] > 0 or up is not None else -n
        rings.append([p + s * a + n * b for a, b in prof])
    for j in range(len(prof) - 1):
        a, b = [], []
        out = []
        for k in range(len(pts)):
            a.append(rings[k][j])
            b.append(rings[k][j + 1])
        mid = [np.mean(r, 0) for r in rings]
        v, ns = [], []
        for k in range(len(pts)):
            t = unit(pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)])
            nn = unit(np.cross(b[k] - a[k], t))
            if float(nn @ ((a[k] + b[k]) / 2 - mid[k])) < 0:
                nn = -nn
            v += [a[k], b[k]]
            ns += [nn, nn]
        add(part, slot, v, ns, [mul(col, 0.9 if j in (0, 5) else 1.0)] * len(v), [(2 * k, 2 * k + 1, 2 * k + 3, 2 * k + 2) for k in range(len(pts) - 1)])


def shaft(part, x, z, r, y0, y1, n=8, col=IN, a0=0.0, a1=math.tau, base=True):
    """A slim column with a moulded base and a bell capital."""
    prof = [(r, y0), (r, y1)]
    if base:
        prof = [(r * 1.9, y0), (r * 1.9, y0 + 0.14), (r * 1.5, y0 + 0.2), (r * 1.6, y0 + 0.26), (r, y0 + 0.36), (r, y1 - 0.5), (r * 1.25, y1 - 0.47), (r, y1 - 0.43),
                (r * 1.25, y1 - 0.2), (r * 1.9, y1 - 0.12), (r * 2.0, y1 - 0.1), (r * 2.0, y1)]
    lathe(part, "ashlar", x, z, prof, n, [mul(col, t) for t in ([1.0] * len(prof))], a0, a1)


def stained(part, f, top, u0, u1, v0, d, cols, dv=0.27, seed=0, both=True, low=None):
    """Coloured panes in their leads, clipped under top(u) (and over low(u)). The leads are the dark sheet behind."""
    n = max(2, round((u1 - u0) / 0.2))
    du = (u1 - u0) / n
    vmax = max(top(u0 + (i + 0.5) * du) for i in range(n))
    m = max(1, round((vmax - v0) / dv))
    for j in range(m):
        a, b = v0 + (vmax - v0) * j / m, v0 + (vmax - v0) * (j + 1) / m
        for i in range(n):
            l, r = u0 + i * du, u0 + (i + 1) * du
            tl, tr = min(b, top(l + 1e-4)), min(b, top(r - 1e-4))
            bl, br = (max(a, low(l + 1e-4)), max(a, low(r - 1e-4))) if low else (a, a)
            if max(tl - bl, tr - br) < 0.03:
                continue
            tl, tr = max(tl, bl), max(tr, br)
            edge = i in (0, n - 1)
            med = (j + seed) % 7
            if edge:
                c = cols[0] if (i + j) % 2 else (0.42, 0.46, 0.40)
            elif med in (2, 3, 4) and abs(i - (n - 1) / 2) < n * 0.3:
                c = cols[2] if med == 3 else cols[1]
            else:
                c = cols[3] if (i * 7 + j * 3 + seed) % 5 == 0 else cols[0]
            c = mul(c, rnd.uniform(0.65, 1.15))
            g = 0.011
            q = [(l + g, bl + g), (r - g, br + g), (r - g, max(tr - g, br + g)), (l + g, max(tl - g, bl + g))]
            quad(part, "stain", [f.p(*p, d) for p in q], c, n=f.N)
            if both:
                quad((part[0], part[1]), "stainin", [f.p(*p, d - 0.05) for p in q], c, n=-f.N)
        # the lead sheet between, one strip a row
    for i in range(n):
        l, r = u0 + i * du, u0 + (i + 1) * du
        lo = (low(l), low(r)) if low else (v0, v0)
        for dd, s in ((d - 0.012, 1), (d - 0.038, -1)) if both else ((d - 0.012, 1),):
            quad(part, "paint", [f.p(l, lo[0], dd), f.p(r, lo[1], dd), f.p(r, top(r - 1e-4), dd), f.p(l, top(l + 1e-4), dd)], DARK, n=f.N * s)


SCHEMES = [(BLUE, RED, GOLD, VIOLET), (RED, BLUE, GOLD, GREEN), (GREEN, RED, GOLD, BLUE), (VIOLET, GOLD, RED, BLUE), (BLUE, GREEN, GOLD, RED)]


def lancet(part, f, u, v0, w, vs, rise, lights=2, seed=0, glow=0.26, through=True, hood=True):
    """A traceried window: long-and-short jambs, a ring of voussoirs under a hood mould,
    mullions, a pointed arch to each light and cusped circles over them.
    Leaves the wall's rectangular hole (u -+ w/2, v0 .. vs + rise) to the caller."""
    u0, u1 = u - w / 2, u + w / 2
    pts = arch("pointed", w / 2, rise, 14)
    n = max(3, round((vs - v0) / 0.42))
    for s in (-1, 1):
        for k in range(n):
            l = 0.36 if k % 2 else 0.22
            e = u1 if s > 0 else u0
            a, b = v0 + (vs - v0) * k / n, v0 + (vs - v0) * (k + 1) / n
            pad(part, "ashlar", f, rect(e, a, e + l, b) if s > 0 else rect(e - l, a, e, b), -0.02, 0.085, 0.016, mul(PALE, rnd.uniform(0.86, 1.0)), JOINT)
    voussoirs(part, f, u, vs, pts, 0.26, -0.02, 0.1)
    if hood:
        big = [(a * (w / 2 + 0.27) / (w / 2), b * (rise + 0.3) / rise) for a, b in pts]
        voussoirs(part, f, u, vs, big, 0.1, 0.0, 0.2, mul(PALE, 0.95))
        for s in (-1, 1):       # its stops
            block(part, "ashlar", f.p(u + s * (w / 2 + 0.33), vs - 0.06, 0.1), (0.2, 0.2, 0.2), PALE, axes=(f.U, UP, f.N), b=0.05)
    arch_fill(part, "ashlar", f, u, vs, pts, vs + rise, 0.03, PALE, (TH if through else glow) + 0.03, ("ashlar", IN) if through else None)
    reveal(part, "ashlar", f, u0, v0, u1, vs, 0.05, -glow, PALE, False)
    if through:
        reveal(part, "ashlar", f, u0, v0, u1, vs, -glow - 0.06, -TH, IN, False)
    mould(part, "ashlar", f, u0 - 0.34, u1 + 0.34, [(0.0, v0 - 0.26), (0.17, v0 - 0.16), (0.19, v0 - 0.06), (-0.1, v0 + 0.05)], mul(PALE, 0.95))

    def top(x):
        x -= u
        for (a, p), (b, q) in zip(pts, pts[1:]):
            if a - 1e-6 <= x <= b + 1e-6:
                return vs + p + (q - p) * (x - a) / (b - a)
        return vs
    stained(part, f, top, u0, u1, v0, -glow, SCHEMES[seed % 5], seed=seed, both=through)
    bar = 0.1
    lw = w / lights
    sides = ((-glow, -glow + 0.14),) + (((-glow - 0.19, -glow - 0.05),) if through else ())
    for d0, d1 in sides:
        for k in range(1, lights):
            x = u0 + lw * k
            pad(part, "ashlar", f, rect(x - bar / 2, v0, x + bar / 2, vs), d0, d1, 0.025, PALE)
        for k in range(lights):     # an arch to each light
            x = u0 + lw * (k + 0.5)
            sub = arch("pointed", lw / 2 - 0.04, lw * 0.72, 8)
            voussoirs(part, f, x, vs - 0.1, sub, 0.07, d0, d1 - 0.01)
        rr = min(w * 0.2, rise * 0.24)
        spots = [(u, vs + rise * 0.56, rr)] if lights == 2 else [(u, vs + rise * 0.66, rr * 0.95), (u - w * 0.2, vs + rise * 0.36, rr * 0.7), (u + w * 0.2, vs + rise * 0.36, rr * 0.7)]
        for x, y, r in spots:       # cusped circles in the head
            ring = [(-r * math.cos(math.tau * i / 14), r * math.sin(math.tau * i / 14)) for i in range(15)]
            voussoirs(part, f, x, y, ring, 0.07, d0, d1 - 0.01)
            for i in range(4):
                a = math.tau * (i + 0.5) / 4
                pad(part, "ashlar", f, [(x + math.cos(a + o) * r * q, y + math.sin(a + o) * r * q) for o, q in ((-0.3, 1.0), (0.3, 1.0), (0.12, 0.5), (-0.12, 0.5))], d0, d1 - 0.03, 0.01, PALE)


def pinnacle(part, x, y, z, s, h):
    """A square shaft with gabled faces under a crocketed spirelet."""
    block(part, "ashlar", (x, y + h * 0.16, z), (s, h * 0.32, s), PALE, b=0.03)
    block(part, "ashlar", (x, y + h * 0.335, z), (s * 1.3, h * 0.05, s * 1.3), PALE, b=0.03)
    y0, y1 = y + h * 0.36, y + h
    for k in range(4):
        a = math.tau * k / 4
        n, u = V3(math.sin(a), 0, math.cos(a)), V3(math.cos(a), 0, -math.sin(a))
        c = V3(x, 0, z)
        hw = s * 0.52
        pts = [c + n * hw - u * hw + UP * y0, c + n * hw + u * hw + UP * y0, c + UP * y1]
        add(part, "ashlar", pts, [unit(n + UP * 0.2)] * 3, [mul(PALE, 0.8), mul(PALE, 0.8), PALE], [(0, 1, 2)])
        e = [c + (n * hw + u * hw) * (1 - t) + UP * (y0 + (y1 - y0) * t) for t in (0.18, 0.38, 0.58, 0.78)]
        for p in e:         # crockets up the edges
            block(part, "ashlar", p + unit(n + u) * s * 0.09, (s * 0.22, s * 0.2, s * 0.22), mul(PALE, 0.95), yaw=a + 0.785, b=0.03)
    lathe(part, "ashlar", x, z, [(0.0, y1 - 0.12), (s * 0.22, y1 - 0.04), (s * 0.26, y1 + 0.04), (s * 0.12, y1 + 0.12), (0.0, y1 + 0.2)], 6, PALE, smooth=True)


def slope_cap(part, f, hw, v, d0, d1, rise):
    """A weathered set-off across a buttress: from d1 out at v up to d0 at v + rise."""
    quad(part, "ashlar", [f.p(-hw - 0.05, v, d1 + 0.07), f.p(hw + 0.05, v, d1 + 0.07), f.p(hw + 0.05, v + rise, d0), f.p(-hw - 0.05, v + rise, d0)], mul(PALE, 0.95))
    quad(part, "ashlar", [f.p(-hw - 0.05, v - 0.12, d1 + 0.07), f.p(hw + 0.05, v - 0.12, d1 + 0.07), f.p(hw + 0.05, v, d1 + 0.07), f.p(-hw - 0.05, v, d1 + 0.07)], mul(PALE, 0.8))
    for s in (-1, 1):
        u = s * (hw + 0.05)
        quad(part, "ashlar", [f.p(u, v - 0.12, d0), f.p(u, v - 0.12, d1 + 0.07), f.p(u, v, d1 + 0.07), f.p(u, v + rise, d0)], mul(PALE, 0.8), n=f.U * s)
    quad(part, "ashlar", [f.p(-hw - 0.05, v - 0.12, d1 + 0.07), f.p(hw + 0.05, v - 0.12, d1 + 0.07), f.p(hw + 0.05, v - 0.12, d1 - 0.03), f.p(-hw - 0.05, v - 0.12, d1 - 0.03)], mul(PALE, 0.5), n=-UP)


def buttress(part, face, along, at, stages, hw):
    """stages: [(v0, v1, out)], each with its set-off on top."""
    f = Flat(face, at, centre=along)
    s = 1.0 if face[0] == "+" else -1.0
    for k, (v0, v1, out) in enumerate(stages):
        nxt = stages[k + 1][2] if k + 1 < len(stages) else 0.0
        g = Flat(face, at + out, centre=along)
        stones(part, g, -hw, hw, v0, v1, (), 0.42, 0.7, (True, True), WALLS, 0.04, vary=0.7)
        a, b = ("+z", "-z") if face[1] == "x" else ("+x", "-x")
        stones(part, Flat(a, along + hw, centre=s * (at + out / 2)), -out / 2, out / 2, v0, v1, (), 0.42, 0.7, (False, False), WALLS, 0.04, vary=0.7)
        stones(part, Flat(b, -along + hw, centre=s * (at + out / 2)), -out / 2, out / 2, v0, v1, (), 0.42, 0.7, (False, False), WALLS, 0.04, vary=0.7)
        slope_cap(part, f, hw, v1, nxt, out, min(0.9, (out - nxt) * 1.3))


def facets(part, cx, cz, prof, lod=False):
    """An eight-sided slated spire up [(apothem, y), ...], with lead rolls on its edges."""
    ls = [0.0]
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        ls.append(ls[-1] + math.hypot(r1 - r0, y1 - y0))

    def at(t):
        for k in range(len(ls) - 1):
            if t <= ls[k + 1] + 1e-6:
                q = (t - ls[k]) / (ls[k + 1] - ls[k])
                return prof[k][0] + (prof[k + 1][0] - prof[k][0]) * q, prof[k][1] + (prof[k + 1][1] - prof[k][1]) * q
        return prof[-1]
    for k in range(8):
        a = math.tau * k / 8
        n, u = V3(math.sin(a), 0, math.cos(a)), V3(math.cos(a), 0, -math.sin(a))
        surf = lambda x, t, n=n, u=u: V3(cx, 0, cz) + n * at(t)[0] + u * x + UP * at(t)[1]
        ends = lambda t: (-at(t)[0] * 0.4142, at(t)[0] * 0.4142)
        slates(part, surf, ls[-1], ends, 0.4, 0.9, lod, ls)
        if not lod:
            e = n + u * 0.4142
            pts = [V3(cx, 0, cz) + e * r + UP * y for r, y in prof]
            for p, q in zip(pts, pts[1:]):
                t = unit(q - p)
                o = unit(e)
                w = unit(np.cross(t, o))
                m = [p + w * 0.07, p + o * 0.1, p - w * 0.07, q - w * 0.03, q + o * 0.06, q + w * 0.03]
                add(part, "metal", m, [unit(o + w), o, unit(o - w), unit(o - w), o, unit(o + w)], [mul(LEAD, 1.5)] * 6, [(0, 1, 4, 5), (1, 2, 3, 4)])


# ---------- The vault ----------

def vault(x0, x1, z0, z1):
    """One bay: two pointed barrels crossing, to the same crown, with ribs on their groins."""
    N = 7
    ax, az, rise = (x1 - x0) / 2, (z1 - z0) / 2, CROWN - SPRING
    cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
    ys = [rise * math.sin(math.pi / 2 * i / N) for i in range(N + 1)]

    def off(a, y):
        rr = (a * a + rise * rise) / (2 * a)
        return a - rr + math.sqrt(max(0.0, rr * rr - y * y))
    part = (("In" + bay_of(cz)), "near")
    xs, zs = [off(ax, y) for y in ys], [off(az, y) for y in ys]
    for sx in (-1, 1):
        for sz in (-1, 1):
            P = lambda i, j: V3(cx + sx * xs[i], SPRING + ys[max(i, j)], cz + sz * zs[j])
            tone = lambda: mul(IN, rnd.uniform(0.80, 0.92))
            for i in range(N):
                for j in range(N):
                    # i, j count inwards; the lower barrel's side is the groin's other half
                    if i == j:
                        tris = [([P(i, i), P(i + 1, i), P(i + 1, i + 1)], True), ([P(i, i), P(i, i + 1), P(i + 1, i + 1)], False)]
                    else:
                        tris = [([P(i, j), P(i + 1, j), P(i + 1, j + 1), P(i, j + 1)], i > j)]
                    for q, across in tris:
                        nn = unit(np.cross(q[1] - q[0], q[2] - q[0]))
                        nn = nn if nn[1] < 0 else -nn
                        add(part, "ashlar", q, [nn] * len(q), [tone()] * len(q), [tuple(range(len(q)))])
            sweep(part, [P(i, i) - UP * 0.0 for i in range(N + 1)], 0.2, 0.24, IN)
    lathe(part, "metal", cx, cz, [(0.0, CROWN - 0.42), (0.16, CROWN - 0.4), (0.26, CROWN - 0.28), (0.22, CROWN - 0.12), (0.1, CROWN)], 10, GILT, smooth=True)


def arch3(a, b, n=14):
    """Points of the pointed arch from a to b at the springing line."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    h = np.linalg.norm(b - a) / 2
    m = (a + b) / 2
    d = unit(b - a)
    return [m + d * u + UP * v for u, v in arch("pointed", h, CROWN - SPRING, n)]


def inside():
    for z0, z1 in zip(BAYS, BAYS[1:]):
        for x0, x1 in ((-HW + TH, -PX), (-PX, PX), (PX, HW - TH)):
            vault(x0, x1, z0, z1)
    vault(-TX + TW, TX - TW, TZ - TW, HD - TH)
    for z in BAYS:
        part = ("In" + bay_of(z), "near")
        inner = z in PIERZ
        sweep(part, arch3((-PX, SPRING, z), (PX, SPRING, z)), 0.42, 0.42, IN)
        for s in (-1, 1):
            sweep(part, arch3((s * PX, SPRING, z), (s * (HW - TH), SPRING, z)), 0.36, 0.34, IN)
            if inner:
                pier(part, s * PX, z)
            elif z < 0:
                shaft(part, s * PX, z + 0.05, 0.16, 0.0, SPRING, 8, IN)
            if z < 14:
                shaft(part, s * (HW - TH), z, 0.15, 3.5 if z < -13.5 else 0.0, SPRING, 8, IN)
    for z0, z1 in zip(BAYS, BAYS[1:]):
        part = ("In" + bay_of((z0 + z1) / 2), "near")
        for s in (-1, 1):
            sweep(part, arch3((s * PX, SPRING, z0), (s * PX, SPRING, z1)), 0.42, 0.42, IN)
            sweep(part, arch3((s * (HW - TH), SPRING, z0), (s * (HW - TH), SPRING, z1)), 0.24, 0.2, IN)
    nx, nz = 20, 52         # the floor: worn tiles, light and dark, with a pale path to the altar
    dx, dz = 2 * (HW - TH) / nx, 2 * (HD - TH) / nz
    for j in range(nz):
        for i in range(nx):
            x, z = -HW + TH + (i + 0.5) * dx, -HD + TH + (j + 0.5) * dz
            if abs(x) > TX - TW and z > TZ - TW + dz / 2:
                continue
            path = abs(x) < dx * 1.01
            c = (0.95, 0.93, 0.88) if path or (i + j) % 2 else (0.16, 0.17, 0.19)
            c = mul(c, rnd.uniform(0.82, 1.05) * (0.9 if path else 1.0))
            g, y = 0.008, 0.04
            quad(("In" + bay_of(z), "near"), "marble", [V3(x - dx / 2 + g, y, z + dz / 2 - g), V3(x + dx / 2 - g, y, z + dz / 2 - g), V3(x + dx / 2 - g, y, z - dz / 2 + g), V3(x - dx / 2 + g, y, z - dz / 2 + g)], c, n=UP)
    arch_fill(("InBay4", "near"), "ashlar", Flat("-z", -(TZ - TW)), 0.0, SPRING, arch("pointed", TX - TW, CROWN - SPRING, 14), CROWN + 0.2, 0.0, IN)   # over the entrance arch
    for s in (-1, 1):       # the towers' inner sides
        part = ("InBay4", "near")
        f = Flat("-z", -(TZ - TW))
        u0, u1 = sorted((f.u_of(s * (TX - TW)), f.u_of(s * (HW - TH))))
        panel(part, "ashlar", f, u0, u1, 0.0, CROWN + 0.2, 0.0, IN, (), 1.5)
        f = Flat("-x" if s > 0 else "+x", -(TX - TW))
        u0, u1 = sorted((f.u_of(TZ - TW), f.u_of(HD - TH)))
        panel(part, "ashlar", f, u0, u1, 0.0, CROWN + 0.2, 0.0, IN, (), 1.5)
    # the string under the windows, and the oak leaves standing open
    for face, at in (("+x", HW), ("-x", HW)):
        f = Flat(face, at)
        for z0, z1 in zip(BAYS, BAYS[1:]):
            part = ("In" + bay_of((z0 + z1) / 2), "near")
            u0, u1 = sorted((f.u_of(z0), f.u_of(min(z1, 14.7))))
            prof = [(-TH, 2.3), (-TH - 0.12, 2.38), (-TH - 0.14, 2.46), (-TH, 2.56)]
            for (d0, v0), (d1, v1) in zip(prof, prof[1:]):
                quad(part, "ashlar", [f.p(u0, v0, d0), f.p(u1, v0, d0), f.p(u1, v1, d1), f.p(u0, v1, d1)], IN, n=unit(-f.N * (v1 - v0) + UP * (d0 - d1) * -1.0 * (1 if v1 > 2.46 else -1) * -1.0))
    for s in (-1, 1):
        for sg in (-1, 1):
            g = Flat("+x" if sg > 0 else "-x", sg * s * 1.6, centre=18.65)
            part = ("InBay4", "near")
            w = 0.75
            for k in range(5):
                a, b = -w + 2 * w * k / 5, -w + 2 * w * (k + 1) / 5
                c = mul(DOOR_OAK, rnd.uniform(0.6, 0.95))
                pad(part, "timber", g, rect(a, 0.04, b, 4.9), 0.0, 0.09, 0.014, c, mul(c, 0.4))
            for v in (0.7, 2.45, 4.2):
                pad(part, "metal", g, rect(-w + 0.02, v - 0.05, w - 0.1, v + 0.05), 0.08, 0.105, 0.012, IRON)
                for k in range(6):
                    u = -w + 0.12 + 0.22 * k
                    pad(part, "metal", g, rect(u - 0.025, v - 0.025, u + 0.025, v + 0.025), 0.1, 0.125, 0.012, mul(IRON, 1.6))


def pier(part, x, z):
    """A clustered pier: a round core and four shafts on a moulded plinth, under a leafy capital."""
    block(part, "ashlar", (x, 0.14, z), (1.16, 0.28, 1.16), mul(IN, 0.85), b=0.05)
    lathe(part, "ashlar", x, z, [(0.62, 0.26), (0.62, 0.36), (0.52, 0.44), (0.55, 0.52), (0.42, 0.62), (0.40, 0.7), (0.40, SPRING - 0.75), (0.47, SPRING - 0.7), (0.42, SPRING - 0.62),
                                 (0.5, SPRING - 0.3), (0.66, SPRING - 0.16), (0.7, SPRING - 0.14), (0.7, SPRING)], 14, IN)
    for k in range(4):
        a = math.tau * k / 4
        shaft(part, x + math.cos(a) * 0.42, z + math.sin(a) * 0.42, 0.11, 0.28, SPRING - 0.6, 7, mul(IN, 1.0))
    for k in range(10):     # the leaves
        a = math.tau * k / 10
        d, t = V3(math.cos(a), 0, math.sin(a)), V3(-math.sin(a), 0, math.cos(a))
        p = V3(x, SPRING - 0.6, z)
        q = [p + d * 0.46 - t * 0.09, p + d * 0.46 + t * 0.09, p + d * 0.62 + UP * 0.3 + t * 0.12, p + d * 0.74 + UP * 0.42, p + d * 0.62 + UP * 0.3 - t * 0.12]
        add(part, "ashlar", q, [unit(d - UP * 0.3)] * 5, [mul(IN, 0.7)] * 2 + [IN, mul(IN, 1.05), IN], [(0, 1, 2, 3), (0, 3, 4)])


# ---------- Outside ----------

def side_walls():
    near = [(-HD, -13.0), (-13.0, -5.0), (-5.0, 3.0), (3.0, 14.75)]
    for face in ("+x", "-x"):
        name = "SideE" if face == "+x" else "SideW"
        f = Flat(face, HW)
        holes = [(f.u_of(z) - 0.85, 2.75, f.u_of(z) + 0.85, 9.6) for z in WINZ]
        for j, (z0, z1) in enumerate(near):
            part = (name + str(j // 2), "near")
            u0, u1 = sorted((f.u_of(z0), f.u_of(z1)))
            hs = [h for h in holes if u0 < (h[0] + h[2]) / 2 < u1 or h[0] < u1 < h[2] or h[0] < u0 < h[2]]
            stones(part, f, u0, u1, 0.0, H, [(h[0] - 0.2, h[1] - 0.2, h[2] + 0.2, h[3]) for h in hs], 0.45, 0.95, (False, False), WALLS, 0.045, vary=0.75)
            panel(part, "ashlar", f, u0, u1, 0.0, H, 0.0, JOINT, hs, 3.0)
            panel(part, "ashlar", f, u0, u1, 0.0, CROWN + 0.2, -TH, IN, hs, 2.0, True)
        for k, z in enumerate(WINZ):
            part = (name + str(0 if z < -5 else 1), "near")
            u = f.u_of(z)
            lancet(part, f, u, 2.75, 1.7, 8.0, 1.6, 2, k + (3 if face == "+x" else 0))
            for s in (-1, 1):      # the wall showing between the hole and the dressed jambs
                quad(part, "ashlar", [f.p(u + s * 0.85, 2.55, 0.002), f.p(u + s * 1.06, 2.55, 0.002), f.p(u + s * 1.06, 9.6, 0.002), f.p(u + s * 0.85, 9.6, 0.002)], mul(PALE, 0.8), n=f.N)
        for j, (z0, z1) in enumerate(((-HD, -3.0), (-3.0, 14.75))):
            part = (name + str(j), "near")
            u0, u1 = sorted((f.u_of(z0), f.u_of(z1)))
            mould(part, "ashlar", f, u0, u1, [(0.0, 0.5), (0.16, 0.42), (0.22, 0.2), (0.24, 0.0)][::-1], PALE)
            mould(part, "ashlar", f, u0, u1, [(0.0, 2.05), (0.12, 2.12), (0.14, 2.2), (0.0, 2.32)], PALE)
            mould(part, "ashlar", f, u0, u1, [(0.0, H - 0.5), (0.3, H - 0.36), (0.42, H - 0.2), (0.42, H - 0.04), (0.1, H)], PALE)
            n = int((u1 - u0) / 0.7)
            for k in range(n):      # a corbel table under the eaves
                u = u0 + (u1 - u0) * (k + 0.5) / n
                block(part, "ashlar", f.p(u, H - 0.64, 0.12), (0.22, 0.34, 0.26), mul(PALE, rnd.uniform(0.85, 1.0)), axes=(f.U, UP, f.N), b=0.05, skip=((2, -1),))
        for k, z in enumerate(BUTZ):
            if z > 14:
                continue
            part = (name + str(0 if z < -3 else 1), "near")
            buttress(part, face, z, HW, [(0.0, 4.2, 1.6), (4.2, 10.3, 1.36)], 0.5)
            pinnacle(part, (HW + 0.98) * (1 if face == "+x" else -1), 10.25, z, 0.62, 4.6)
            g = Flat(face, HW + 1.6, centre=z)
            mould(part, "ashlar", g, -0.56, 0.56, [(0.16, 0.0), (0.15, 0.2), (0.1, 0.42), (0.0, 0.5)], PALE)
        far = (name + "0", "far")
        panel(far, "stone", f, -HD, HD, 0.0, H, -0.06, FAR_STONE, (), 8.0)
        for k, z in enumerate(WINZ):
            u = f.u_of(z)
            pts = arch("pointed", 0.85, 1.6, 4)
            add(far, "stain", [f.p(u - 0.85, 2.75, -0.03), f.p(u + 0.85, 2.75, -0.03)] + [f.p(u + a, 8.0 + b, -0.03) for a, b in pts[::-1]], [f.N] * 7, [mul(SCHEMES[(k + (3 if face == "+x" else 0)) % 5][0], 0.7)] * 7, [tuple(range(7))])
        for z in BUTZ[:5]:
            x = (HW + 0.66) * (1 if face == "+x" else -1)
            block(far, "stone", (x, 5.1, z), (1.4, 10.4, 0.96), FAR_STONE)
            lathe(far, "stone", x * 1.04, z, [(0.42, 10.2), (0.42, 12.0), (0.0, 14.9)], 4, FAR_STONE)


def gable_rows(part, f, half, v0, v1, holes=()):
    """Stones filling a gable whose half width is half(v)."""
    v = v0
    while v < v1 - 0.15:
        b = min(v1, v + 0.45)
        w = half((v + b) / 2)
        if w > 0.15:
            stones(part, f, -w, w, v, b, holes, 0.45, 0.95, (False, False), WALLS, 0.045, vary=0.75)
        v = b


def coping(part, f, x0, y0, x1, y1, d, col=PALE):
    """Coping stones up a gable's rake, proud of the roof behind."""
    a, b = np.array((x0, y0), float), np.array((x1, y1), float)
    l = np.hypot(*(b - a))
    t = (b - a) / l
    n = max(2, round(l / 1.0))
    s = np.array((-t[1], t[0]))
    s = s if s[1] > 0 else -s
    for k in range(n):
        c = a + (b - a) * (k + 0.5) / n + s * 0.12
        tt = f.U * t[0] + UP * t[1]
        ss = f.U * s[0] + UP * s[1]
        block(part, "ashlar", f.p(c[0], c[1], d), (l / n - 0.015, 0.26, 0.75), mul(col, rnd.uniform(0.86, 1.0)), axes=(tt, ss, f.N), b=0.04)


def cross(part, p, s, N=V3(0, 0, 1)):
    U = np.cross(UP, N)
    ax = (U, UP, N)
    p = np.asarray(p, float)
    block(part, "ashlar", p + UP * s * 0.5, (s * 0.2, s, s * 0.2), PALE, axes=ax, b=0.03)
    block(part, "ashlar", p + UP * s * 0.66, (s * 0.66, s * 0.2, s * 0.19), PALE, axes=ax, b=0.03)
    ring = [(-s * 0.24 * math.cos(math.tau * i / 12), s * 0.24 * math.sin(math.tau * i / 12)) for i in range(13)]
    f = Flat("+z", 0.0)
    f.U, f.N, f.O = U, N, p + UP * s * 0.66 - N * s * 0.05
    voussoirs(part, f, 0, 0, ring, s * 0.07, 0.0, s * 0.1)


def east_end():
    part = ("East0", "near")
    f = Flat("-z", HD)
    w, v0, vs, rise = 3.4, 5.3, 8.6, 2.9
    hole = (-w / 2, v0, w / 2, vs + rise)
    stones(part, f, -HW, HW, 0.0, H, [(hole[0] - 0.2, v0 - 0.2, hole[2] + 0.2, hole[3])], 0.45, 0.95, (True, True), WALLS, 0.045, vary=0.75)
    panel(part, "ashlar", f, -HW, HW, 0.0, H, 0.0, JOINT, [hole], 3.0)
    for s in (-1, 1):
        quad(part, "ashlar", [f.p(s * 1.7, v0 - 0.2, 0.002), f.p(s * 1.92, v0 - 0.2, 0.002), f.p(s * 1.92, vs + rise, 0.002), f.p(s * 1.7, vs + rise, 0.002)], mul(PALE, 0.8), n=f.N)
    panel(part, "ashlar", f, -HW + TH, HW - TH, 0.0, CROWN + 0.2, -TH, IN, [hole], 2.0, True)
    lancet(part, f, 0.0, v0, w, vs, rise, 3, 4)
    half = lambda v: HW * (1 - (v - H) / (math.tan(PITCH) * HW))
    tri = [f.p(-HW, H, 0.0), f.p(HW, H, 0.0), f.p(0, H + math.tan(PITCH) * HW, 0.0)]
    add(part, "ashlar", tri, [f.N] * 3, [JOINT] * 3, [(0, 1, 2)])
    gable_rows(part, f, lambda v: half(v) - 0.1, H, H + math.tan(PITCH) * HW, [(-1.1, 15.2, 1.1, 17.4)])
    ring = [(-0.9 * math.cos(math.tau * i / 18), 0.9 * math.sin(math.tau * i / 18)) for i in range(19)]
    quad(part, "ashlar", [f.p(*p, 0.02) for p in rect(-1.1, 15.2, 1.1, 17.4)], mul(PALE, 0.85))
    voussoirs(part, f, 0, 16.3, ring, 0.22, 0.0, 0.12)
    carving(part, f, 0.0, 15.9, 0.8, 0.02, 0.09, PALE, [(-0.5, -0.1), (-0.1, -0.1), (-0.1, -0.5), (0.1, -0.5), (0.1, -0.1), (0.5, -0.1), (0.5, 0.1), (0.1, 0.1), (0.1, 0.9), (-0.1, 0.9), (-0.1, 0.1), (-0.5, 0.1)]) if False else None
    for i in range(6):
        a = math.tau * i / 6 + math.pi / 2
        pad(part, "ashlar", f, [(math.cos(a + o) * r, 16.3 + math.sin(a + o) * r) for o, r in ((-0.12, 0.2), (0.12, 0.2), (0.42, 0.62), (0.0, 0.86))][:4], 0.02, 0.08, 0.02, PALE)
    for s in (-1, 1):
        coping(part, f, s * (HW + 0.1), H + 0.1, 0.0, RIDGE + 0.15, -0.1)
        pinnacle(part, s * (HW - 0.1), H - 0.1, -HD + 0.1, 0.8, 5.0)
        buttress(part, "-z", -s * 5.6, HD, [(0.0, 5.2, 1.0), (5.2, 10.8, 0.7)], 0.55)
    cross(part, (0, RIDGE + 0.3, -HD + 0.1), 1.6, V3(0, 0, -1))
    mould(part, "ashlar", f, -HW, HW, [(0.24, 0.0), (0.22, 0.2), (0.16, 0.42), (0.0, 0.5)], PALE)
    mould(part, "ashlar", f, -HW, HW, [(0.0, H - 0.3), (0.14, H - 0.2), (0.16, H - 0.08), (0.0, H + 0.04)], PALE)
    far = ("East0", "far")
    add(far, "stone", [f.p(-HW, 0, -0.06), f.p(HW, 0, -0.06), f.p(HW, H, -0.06), f.p(0, RIDGE, -0.06), f.p(-HW, H, -0.06)], [f.N] * 5, [FAR_STONE] * 5, [tuple(range(5))])
    pts = arch("pointed", w / 2, rise, 4)
    add(far, "stain", [f.p(-w / 2, v0, -0.03), f.p(w / 2, v0, -0.03)] + [f.p(a, vs + b, -0.03) for a, b in pts[::-1]], [f.N] * 7, [mul(BLUE, 0.7)] * 7, [tuple(range(7))])


def roof():
    c, s = math.cos(PITCH), math.sin(PITCH)
    l = EAVE / c
    for side in (1, -1):
        for part, z0, z1 in ((("Roof0", "near"), -19.75, -3.0), (("Roof1", "near"), -3.0, 99.0), (("Roof0", "far"), -20.2, 99.0)):
            def ends(t):
                x = EAVE - t * c
                hi = min(z1, 14.8 if x > TX - TW else HD - 0.3)
                return (-hi, -z0) if side > 0 else (z0, hi)
            surf = (lambda u, t: V3(EAVE - t * c, H + t * s, -u)) if side > 0 else (lambda u, t: V3(-EAVE + t * c, H + t * s, u))
            slates(part, surf, l, ends, 0.4, 1.9, part[1] == "far", [0.0, (EAVE - TX + TW) / c, (EAVE - TX + TW) / c + 0.01, l])
    for z0, z1, p in ((-19.6, -3.0, "Roof0"), (-3.0, HD - 0.4, "Roof1")):       # ridge: lead roll and cresting
        n = round((z1 - z0) / 0.8)
        block((p, "near"), "metal", (0, RIDGE + 0.04, (z0 + z1) / 2), (0.36, 0.2, z1 - z0), mul(LEAD, 1.4), b=0.06)
        for k in range(n):
            z = z0 + (z1 - z0) * (k + 0.5) / n
            block((p, "near"), "metal", (0, RIDGE + 0.28, z), (0.05, 0.34, 0.12), mul(LEAD, 1.2), b=0.02)
            block((p, "near"), "metal", (0, RIDGE + 0.42, z), (0.05, 0.1, 0.34), mul(LEAD, 1.2), b=0.02)
    fleche()


def fleche():
    part, z = ("Roof0", "near"), -6.0
    y = RIDGE
    lathe(part, "metal", 0, z, [(1.15, y - 1.5), (1.0, y + 0.1), (1.1, y + 0.2), (1.1, y + 0.35), (0.9, y + 0.4)], 8, mul(LEAD, 1.5))
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        block(part, "timber", (math.sin(a) * 0.82, y + 1.3, z + math.cos(a) * 0.82), (0.13, 1.9, 0.13), OAK, yaw=a, b=0.02)
        block(part, "timber", (math.sin(a + 0.3927) * 0.76, y + 2.0, z + math.cos(a + 0.3927) * 0.76), (0.5, 0.12, 0.1), OAK, yaw=a + 0.3927, b=0.02)
    lathe(part, "paint", 0, z, [(0.55, y + 0.4), (0.55, y + 2.2)], 8, DARK)
    facets(part, 0, z, [(1.12, y + 2.15), (0.8, y + 2.6), (0.04, y + 8.2)])
    finial(part, (0, y + 8.3, z), 1.5)
    far = ("Roof0", "far")
    lathe(far, "timber", 0, z, [(0.9, y - 1.2), (0.85, y + 2.2)], 8, mul(OAK, 0.5))
    facets(far, 0, z, [(1.1, y + 2.15), (0.8, y + 2.6), (0.04, y + 8.2)], True)


def rose(part, f, v, r, through=True):
    """The wheel window: twelve colonnettes from a hub, cusped circles round the rim."""
    d = -0.22
    circ = lambda q, n=24: [(-q * math.cos(math.tau * i / n), q * math.sin(math.tau * i / n)) for i in range(n + 1)]
    for s in (1, -1):       # the wall between the round and its square hole, with its soffit
        pts = [(a, b * s) for a, b in arch("round", r, r, 16)]
        for (u0, v0), (u1, v1) in zip(pts, pts[1:]):
            e = s * r
            for dd, nn, c in ((0.03, f.N, PALE), (-TH, -f.N, IN)):
                quad(part, "ashlar", [f.p(u0, v + v0, dd), f.p(u1, v + v1, dd), f.p(u1, v + e, dd), f.p(u0, v + e, dd)], c, n=nn)
            quad(part, "ashlar", [f.p(u0, v + v0, 0.03), f.p(u1, v + v1, 0.03), f.p(u1, v + v1, -TH), f.p(u0, v + v0, -TH)], mul(PALE, 0.85), n=-unit(f.U * (u0 + u1) + UP * (v0 + v1)))
    voussoirs(part, f, 0, v, circ(r), 0.3, -0.02, 0.14)
    voussoirs(part, f, 0, v, circ(r + 0.3), 0.12, 0.0, 0.26, mul(PALE, 0.95))
    rings = [0.12, 0.42, 0.75, 1.15, 1.55, 1.88, r - 0.02]
    cols = [GOLD, RED, BLUE, VIOLET, BLUE, RED]
    for k, (a, b) in enumerate(zip(rings, rings[1:])):
        n = 12 if k < 2 else 24
        for i in range(n):
            t0, t1 = math.tau * i / n + 0.012 / a, math.tau * (i + 1) / n - 0.012 / a
            q = [(math.cos(t) * e, v + math.sin(t) * e) for t, e in ((t0, a + 0.012), (t1, a + 0.012), (t1, b - 0.012), (t0, b - 0.012))]
            c = mul(GOLD if (k == 3 and i % 2) else cols[k] if (i + k) % 3 else cols[(k + 1) % 6], rnd.uniform(0.7, 1.15))
            quad(part, "stain", [f.p(*p, d) for p in q], c, n=f.N)
            quad(part, "stainin", [f.p(*p, d - 0.05) for p in q], c, n=-f.N)
    for dd, s in ((d - 0.012, 1), (d - 0.038, -1)):
        add(part, "paint", [f.p(math.cos(math.tau * i / 24) * r, v + math.sin(math.tau * i / 24) * r, dd) for i in range(24)], [f.N * s] * 24, [DARK] * 24, [tuple(range(24))])
    for d0, d1 in ((d, d + 0.16), (d - 0.21, d - 0.05)):
        voussoirs(part, f, 0, v, circ(0.44, 12), 0.1, d0, d1)
        for i in range(12):
            t = math.tau * i / 12
            a, n = np.array((math.cos(t), math.sin(t))), np.array((-math.sin(t), math.cos(t)))
            q = [a * 0.5 - n * 0.045, a * 1.42 - n * 0.045, a * 1.42 + n * 0.045, a * 0.5 + n * 0.045]
            pad(part, "ashlar", f, [(p[0], v + p[1]) for p in q], d0, d1, 0.02, PALE)
            m = np.array((math.cos(t + math.pi / 12), math.sin(t + math.pi / 12))) * 1.78
            voussoirs(part, f, m[0], v + m[1], circ(0.33, 10), 0.07, d0, d1 - 0.02)


def front():
    part = ("Front0", "near")
    f = Flat("+z", HD)
    ve, r = 11.3, 2.15
    w = TX - TW
    door, hole = (-1.5, 0.0, 1.5, 5.0), (-r, ve - r, r, ve + r)
    stones(part, f, -w, w, 8.3, 19.9, [(-r - 0.35, ve - r - 0.3, r + 0.35, ve + r + 0.3)], 0.45, 0.95, (False, False), WALLS, 0.045, vary=0.75)
    panel(part, "ashlar", f, -w, w, 0.0, 20.0, 0.0, mul(PALE, 0.75), [door, hole], 2.0)
    panel(part, "ashlar", f, -w, w, 0.0, CROWN + 0.2, -TH, IN, [door, hole], 1.5, True)
    reveal(part, "ashlar", f, -1.5, 0.0, 1.5, 5.0, 0.02, -TH, PALE)
    rose(part, f, ve, r)
    half = lambda v: min(w, (RIDGE - v) / math.tan(PITCH) - 0.1)
    add(part, "ashlar", [f.p(-w, 20, 0), f.p(w, 20, 0), f.p(w, RIDGE - w * math.tan(PITCH), 0), f.p(0, RIDGE, 0), f.p(-w, RIDGE - w * math.tan(PITCH), 0)], [f.N] * 5, [JOINT] * 5, [tuple(range(5))])
    gable_rows(part, f, half, 19.9, RIDGE)
    for s in (-1, 1):
        coping(part, f, s * w, RIDGE - w * math.tan(PITCH) + 0.1, 0.0, RIDGE + 0.15, -0.1)
    cross(part, (0, RIDGE + 0.3, HD - 0.1), 1.6)
    for v in (8.4, 14.6, 19.8):
        mould(part, "ashlar", f, -w, w, [(0.0, v - 0.2), (0.16, v - 0.1), (0.18, v + 0.04), (0.0, v + 0.16)], PALE)
    # a blind arcade with the Wardens' five lancets under the gable
    for k in range(5):
        u = (k - 2) * 1.02
        pts = arch("pointed", 0.4, 0.6, 8)
        voussoirs(part, f, u, 17.9, pts, 0.11, 0.0, 0.16)
        add(part, "paint", [f.p(u - 0.4, 15.4, 0.062), f.p(u + 0.4, 15.4, 0.062)] + [f.p(u + a, 17.9 + b, 0.062) for a, b in pts[::-1]], [f.N] * 11, [(0.12, 0.115, 0.11)] * 11, [tuple(range(11))])
        for s in (-1, 1):
            shaft(part, f.p(u + s * 0.46, 0, 0.1)[0], HD + 0.1, 0.05, 15.4, 17.9, 6, PALE)
    # The portal: four orders stepping out, each on its own shafts.
    rise = 2.1
    tym = arch("pointed", 1.5, rise, 14)
    add(part, "ashlar", [f.p(u, 5.0 + v, 0.03) for u, v in tym], [f.N] * 15, [PALE] * 15, [tuple(range(15))])
    pad(part, "ashlar", f, rect(-1.62, 4.78, 1.62, 5.02), 0.0, 0.14, 0.03, PALE)
    for k in range(4):
        a = 1.5 + 0.25 * k
        d0, d1 = 0.02 + 0.17 * k, 0.16 + 0.17 * k
        pts = [(u * a / 1.5, v * (rise + 0.27 * k) / rise) for u, v in tym]
        voussoirs(part, f, 0, 5.0, pts, 0.25, 0.0, d1, PALE if k % 2 == 0 else mul(PALE, 0.82))
        ring = [(u * (a + 0.12) / 1.5, v * (rise + 0.27 * k + 0.13) / rise) for u, v in tym]
        sweep(part, [f.p(u, 5.0 + v, d1 - 0.01) for u, v in ring], 0.13, -0.09, mul(PALE, 1.0))
        for s in (-1, 1):
            x0, x1 = sorted((s * a, s * (a + 0.25)))
            for j in range(9):
                pad(part, "ashlar", f, rect(x0, 5.0 * j / 9, x1, 5.0 * (j + 1) / 9), 0.0, d1 - 0.06, 0.015, mul(PALE, rnd.uniform(0.84, 1.0)), JOINT)
            quad(part, "ashlar", [f.p(s * a, 0, 0), f.p(s * a, 0, d1 - 0.06), f.p(s * a, 5, d1 - 0.06), f.p(s * a, 5, 0)], mul(PALE, 0.8), n=-f.U * s)
            shaft(part, s * (a + 0.1), HD + d1 + 0.02, 0.085, 0.0, 5.0, 7, PALE)
    a = 2.52
    hood = [(u * a / 1.5, v * (rise + 1.1) / rise) for u, v in tym]
    voussoirs(part, f, 0, 5.0, hood, 0.14, 0.0, 0.84, mul(PALE, 0.95))
    for s in (-1, 1):
        stones(part, Flat("+x" if s > 0 else "-x", 2.66, centre=HD + 0.36), -0.36, 0.36, 0.0, 5.0, (), 0.5, 0.8, base=PALE, proud=0.02, vary=0.5)
        lantern(part, f.p(s * 3.1, 3.2, 0.32), f.N)
    lathe(part, "ashlar", 0, HD + 0.5, [(0.0, 8.1), (0.12, 8.12), (0.2, 8.4), (0.12, 8.6), (0.24, 8.85), (0.1, 9.05), (0.0, 9.2)], 8, PALE, smooth=True)
    far = ("Front0", "far")
    panel(far, "stone", f, -w, w, 0.0, 20.0, -0.06, FAR_STONE, [door], 9.0)
    add(far, "stone", [f.p(-w, 20, -0.06), f.p(w, 20, -0.06), f.p(w, RIDGE - w * math.tan(PITCH), -0.06), f.p(0, RIDGE, -0.06), f.p(-w, RIDGE - w * math.tan(PITCH), -0.06)], [f.N] * 5, [FAR_STONE] * 5, [tuple(range(5))])
    add(far, "stain", [f.p(math.cos(math.tau * i / 12) * r, ve + math.sin(math.tau * i / 12) * r, -0.03) for i in range(12)], [f.N] * 12, [mul(VIOLET, 0.8)] * 12, [tuple(range(12))])
    ring = [(u * 2.4 / 1.5, v * 1.4) for u, v in tym[::2]]
    add(far, "stone", [f.p(u, 5.0 + v, 0.5) for u, v in ring], [f.N] * 8, [FAR_STONE] * 8, [tuple(range(8))])
    for s in (-1, 1):
        block(far, "stone", (s * 2.1, 2.5, HD + 0.2), (1.0, 5.0, 0.6), FAR_STONE)


def tower(sx):
    name = "TowerE" if sx > 0 else "TowerW"
    part = (name, "near")
    cx, cz = sx * TX, TZ
    out = "+x" if sx > 0 else "-x"
    inn = "-x" if sx > 0 else "+x"
    for face, at, along, v0 in ((("+z"), TZ + TW, cx, 0.0), (out, TX + TW, cz, 0.0), ("-z", -(TZ - TW), cx, 12.0), (inn, -(TX - TW), cz, 20.0)):
        f = Flat(face, at, centre=along)
        up = Flat(face, at, centre=along)
        holes = [(-1.15, 18.9, 1.15, 23.0)] if v0 < 20 else [(-1.15, 20.0, 1.15, 23.0)]
        wins = []
        if v0 == 0.0:
            wins = [(2.0, 0.95, 4.4, 0.95, 2), (8.0, 0.8, 10.6, 0.85, 1), (14.2, 0.7, 16.4, 0.75, 1)]
            holes += [(-w / 2, v, w / 2, vs + ri) for v, w, vs, ri, _ in wins]
        stones(part, f, -TW, TW, v0, TOP, [(h[0] - 0.12, h[1], h[2] + 0.12, h[3]) for h in holes], 0.47, 0.95, (False, False), WALLS, 0.045, vary=0.75)
        panel(part, "ashlar", f, -TW, TW, v0, TOP, 0.0, JOINT, holes, 3.0)
        for k, (v, w, vs, ri, n) in enumerate(wins):
            lancet(part, f, 0.0, v, w, vs, ri, n, k + (1 if face == "+z" else 3), 0.3, False, k < 2)
        belfry(part, f, v0)
        for v in (6.6, 12.8, 18.1):
            if v > v0:
                mould(part, "ashlar", f, -TW, TW, [(0.0, v - 0.24), (0.16, v - 0.12), (0.2, v + 0.04), (0.0, v + 0.2)], PALE)
        if v0 == 0.0:
            mould(part, "ashlar", f, -TW, TW, [(0.24, 0.0), (0.22, 0.2), (0.16, 0.42), (0.0, 0.5)], PALE)
        # corbels, cornice and a pierced parapet
        for k in range(8):
            if v0 < 20 or True:
                u = -TW + 0.5 + (2 * TW - 1.0) * k / 7
                block(part, "ashlar", f.p(u, TOP - 0.3, 0.14), (0.24, 0.36, 0.3), mul(PALE, rnd.uniform(0.85, 1.0)), axes=(f.U, UP, f.N), b=0.05, skip=((2, -1),))
        mould(part, "ashlar", f, -TW - 0.2, TW + 0.2, [(0.0, TOP - 0.1), (0.34, TOP + 0.02), (0.4, TOP + 0.18), (0.4, TOP + 0.3), (0.0, TOP + 0.36)], PALE)
        for k in range(7):
            u = -TW + 0.55 + (2 * TW - 1.1) * k / 6
            block(part, "ashlar", f.p(u, TOP + 0.72, 0.16), (0.24, 0.76, 0.2), PALE, axes=(f.U, UP, f.N), b=0.03)
        block(part, "ashlar", f.p(0, TOP + 1.18, 0.16), (2 * TW + 0.2, 0.2, 0.34), PALE, axes=(f.U, UP, f.N), b=0.05)
    # corner piers, stepping in at each string
    for bx in (-1, 1):
        for bz in (-1, 1):
            x, z = cx + bx * TW, cz + bz * TW
            hidden = bz < 0 and bx != sx
            stages = [(0.0, 6.6, 0.62), (6.6, 12.8, 0.54), (12.8, 18.1, 0.48), (18.1, 24.0, 0.42)]
            for v0, v1, s in stages:
                if (bz < 0 and v1 < 13) or (bx != sx and bz > 0 and v1 < 1) or (hidden and v1 < 19):
                    if not (bz < 0 and bx == sx):
                        continue
                for face, at, along in (("+z", z + s, x), ("-z", -(z - s), x), ("+x", x + s, z), ("-x", -(x - s), z)):
                    inner = (face == "+z" and bz < 0) or (face == "-z" and bz > 0) or (face == "+x" and bx < 0) or (face == "-x" and bx > 0)
                    g = Flat(face, at, centre=along)
                    stones(part, g, -s if not inner else -s, s, v0, v1, (), 0.5, 0.8, (True, True), WALLS, 0.035, vary=0.7) if not inner else None
                    if inner:
                        lo, hi = -s, s
                        panel(part, "ashlar", g, lo, hi, v0, v1, 0.0, mul(PALE, 0.8), (), 3.0)
                    quad(part, "ashlar", [g.p(-s, v1, 0.04), g.p(s, v1, 0.04), g.p(s - 0.08, v1 + 0.22, -0.08), g.p(-s + 0.08, v1 + 0.22, -0.08)], PALE)
            pinnacle(part, x, TOP + 0.1, z, 0.72, 5.2)
    spire = [(3.1, TOP + 0.5), (2.62, TOP + 1.5), (2.3, TOP + 2.8), (0.06, TOP + 15.0)]
    facets(part, cx, cz, spire)
    for k in range(4):      # lucarnes
        a = math.tau * k / 4
        g = Flat("+z", 0.0)
        g.U, g.N = V3(math.cos(a), 0, -math.sin(a)), V3(math.sin(a), 0, math.cos(a))
        g.O = V3(cx, 0, cz) + g.N * 2.2
        v = TOP + 2.7
        for s in (-1, 1):
            pad(part, "ashlar", g, rect(s * 0.4 - 0.11, v, s * 0.4 + 0.11, v + 1.3), -0.7, 0.14, 0.02, PALE)
            t = unit(V3(0, 1.25, 0) + g.U * -s * 0.72)
            n = unit(np.cross(g.N, t)) * -s
            n = n if n[1] > 0 else -n
            block(part, "ashlar", g.p(s * 0.3, v + 1.85, -0.32), (1.42, 0.13, 1.1), mul(PALE, 0.9), axes=(t, n, g.N), b=0.02)
        add(part, "ashlar", [g.p(-0.45, v + 1.25, 0.04), g.p(0.45, v + 1.25, 0.04), g.p(0, v + 2.2, 0.04)], [g.N] * 3, [PALE] * 3, [(0, 1, 2)])
        quad(part, "paint", [g.p(-0.32, v, -0.05), g.p(0.32, v, -0.05), g.p(0.32, v + 1.3, -0.05), g.p(-0.32, v + 1.3, -0.05)], DARK, n=g.N)
        for j in range(4):
            block(part, "timber", g.p(0, v + 0.2 + j * 0.32, 0.0), (0.66, 0.04, 0.22), mul(OAK, 0.6), axes=(g.U, unit(UP + g.N * 0.8), unit(g.N - UP * 0.8)), b=0.01)
        block(part, "ashlar", g.p(0, v - 0.05, -0.2), (1.1, 0.12, 0.8), PALE, axes=(g.U, UP, g.N), b=0.03)
    finial(part, (cx, TOP + 15.0, cz), 2.0)
    block(part, "metal", (cx, TOP + 16.6, cz), (0.9, 0.11, 0.09), GILT, b=0.03)
    far = (name, "far")
    for face, at, along in (("+z", TZ + TW, cx), (out, TX + TW, cz), ("-z", -(TZ - TW), cx), (inn, -(TX - TW), cz)):
        f = Flat(face, at, centre=along)
        panel(far, "stone", f, -TW, TW, 0.0, TOP + 1.2, -0.06, FAR_STONE, (), 14.0)
        quad(far, "paint", [f.p(*p, -0.02) for p in rect(-0.95, 19.2, 0.95, 22.6)], DARK)
        if face in ("+z", out):
            for v, w, h in ((2.0, 0.95, 3.2), (8.0, 0.8, 3.2), (14.2, 0.7, 2.8)):
                quad(far, "stain", [f.p(*p, -0.02) for p in rect(-w / 2, v, w / 2, v + h)], mul(BLUE, 0.6))
    for bx in (-1, 1):
        for bz in (-1, 1):
            block(far, "stone", (cx + bx * TW, 12.0, cz + bz * TW), (1.0, 24.0, 1.0), FAR_STONE)
            lathe(far, "stone", cx + bx * TW, cz + bz * TW, [(0.5, TOP), (0.5, TOP + 1.7), (0.0, TOP + 5.2)], 4, FAR_STONE, 0.785, 0.785 + math.tau)
    facets(far, cx, cz, spire, True)


def belfry(part, f, v0):
    """A louvred pair of openings under one arch, high on the tower."""
    lo = max(18.9, 20.0 if v0 == 20.0 else 0)
    vs, rise, w = 21.5, 1.5, 2.3
    pts = arch("pointed", w / 2, rise, 12)
    arch_fill(part, "ashlar", f, 0, vs, pts, vs + rise, 0.03, PALE, 0.5)
    voussoirs(part, f, 0, vs, pts, 0.24, -0.02, 0.12)
    reveal(part, "ashlar", f, -w / 2, lo, w / 2, vs, 0.05, -0.45, PALE, False)
    quad(part, "paint", [f.p(*p, -0.46) for p in rect(-w / 2, lo, w / 2, vs + rise)], DARK)
    for s in (-1, 1):
        for k in range(8):
            e = f.p(s * w / 2, 0, 0)
            a, b = lo + (vs - lo) * k / 8, lo + (vs - lo) * (k + 1) / 8
            l = 0.34 if k % 2 else 0.2
            q = rect(w / 2, a, w / 2 + l, b) if s > 0 else rect(-w / 2 - l, a, -w / 2, b)
            pad(part, "ashlar", f, q, -0.02, 0.085, 0.016, mul(PALE, rnd.uniform(0.86, 1.0)), JOINT)
        x = s * w / 4
        sub = arch("pointed", w / 4 - 0.07, 0.85, 8)
        voussoirs(part, f, x, vs - 0.1, sub, 0.09, -0.2, -0.04)
        n = 8
        for k in range(n):
            v = lo + 0.2 + (vs + 0.4 - lo) * k / n
            block(part, "timber", f.p(x, v, -0.2), (w / 2 - 0.12, 0.05, 0.34), mul(OAK, rnd.uniform(0.5, 0.75)), axes=(f.U, unit(UP + f.N * 0.8), unit(f.N - UP * 0.8)), b=0.012)
    pad(part, "ashlar", f, rect(-0.09, lo, 0.09, vs + 0.1), -0.3, -0.02, 0.03, PALE)
    ring = [(-0.26 * math.cos(math.tau * i / 12), 0.26 * math.sin(math.tau * i / 12)) for i in range(13)]
    voussoirs(part, f, 0, vs + rise * 0.6, ring, 0.09, -0.2, -0.04)
    mould(part, "ashlar", f, -w / 2 - 0.3, w / 2 + 0.3, [(0.0, lo - 0.2), (0.18, lo - 0.1), (0.2, lo), (-0.2, lo + 0.12)], PALE)


def plinth_and_steps():
    part = ("Plinth0", "near")
    X, Z = HW + 1.0, HD + 1.0
    for face, at, l in (("+x", X, Z), ("-x", X, Z), ("+z", Z, X), ("-z", Z, X)):
        f = Flat(face, at)
        stones(part, f, -l, l, -1.6, -0.14, (), 0.44, 1.1, (True, True), mul(WALLS, 0.92), 0.05, vary=0.6)
        panel(part, "ashlar", f, -l, l, -1.6, 0.0, 0.0, JOINT, (), 4.0)
        mould(part, "ashlar", f, -l - 0.06, l + 0.06, [(0.0, -0.2), (0.1, -0.16), (0.12, -0.05), (0.06, 0.012), (-1.1, 0.012)], PALE, False)
    far = ("Plinth0", "far")
    for face, at, l in (("+x", X, Z), ("-x", X, Z), ("+z", Z, X), ("-z", Z, X)):
        panel(far, "stone", Flat(face, at), -l, l, -1.6, 0.0, -0.02, FAR_STONE, (), 20.0)
    quad(far, "stone", [V3(-X, -0.03, Z), V3(X, -0.03, Z), V3(X, -0.03, -Z), V3(-X, -0.03, -Z)], FAR_STONE, n=UP)
    for i in range(3):      # worn steps
        depth = 2.4 - i * 0.8
        y = -FLOOR + FLOOR / 3 * (i + 0.5)
        for k in range(4):
            x = -3.0 + 6.0 * (k + 0.5) / 4
            block(part, "ashlar", (x, y, Z + depth - 0.4), (1.49, FLOOR / 3 - 0.004, 0.82), mul(PALE, rnd.uniform(0.82, 1.0)), b=0.035)
        block(far, "stone", (0, y - 0.02, Z + depth / 2), (6.0, 0.2, depth), FAR_STONE)


def weather(chunk, slot, v, n, c):
    """Rain streaks, damp at the foot, moss and lichen where water lies. Inside it stays clean, a little
    smoked towards the vault."""
    if slot != "ashlar":
        return c
    x, y, z = v[:, 0], v[:, 1], v[:, 2]
    along = x + z * 1.013
    if chunk.startswith("In"):
        return c * (0.95 + 0.09 * noise(along * 0.5, y * 0.5, 3) - 0.10 * step(9.0, 15.0, y))[:, None]
    wall_ = np.abs(n[:, 1]) < 0.5
    k = 0.86 + 0.17 * noise(along * 2.1, y * 0.2, 1) * wall_ + 0.07 * ~wall_ + 0.07 * noise(along * 0.35, y * 0.35, 2)
    c = c * np.minimum(k, 1.08)[:, None]
    damp = (1 - step(-0.7, 0.6 + 0.9 * noise(along * 0.7, y * 0, 5), y)) * wall_ * 0.45
    up = step(0.4, 0.9, n[:, 1]) * step(0.45, 0.8, noise(x * 1.3, z * 1.3 + y, 6)) * 0.45
    for m in (damp, up):
        c = c * (1 - m[:, None]) + c * np.array((0.55, 0.62, 0.40)) * m[:, None]
    return c


if __name__ == "__main__":
    plinth_and_steps()
    side_walls()
    east_end()
    front()
    tower(1)
    tower(-1)
    roof()
    inside()
    finish(OUT, weather, [(-40, -50, 40, 50, -FLOOR), (-HW - 1, -HD - 1, HW + 1, HD + 1, 0.0)], {"ashlar": 0.5, "slate": 0.6, "timber": 0.5})
