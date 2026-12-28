"""The woods of NAMAROTH, modelled in Blender for scripts/trees.gd: three oaks and three spruces.

    python trees.py [leaves] [trees] [far]      (bpy from pip; everything if nothing is named)

leaves  assets/vegetation/oak_leaves.png, spruce_sprays.png: bunches of real leaves and needles,
        modelled one by one and rendered from above, lit by an even sky so that they shade each other
trees   assets/vegetation/trees.glb: OakA/B/C and SpruceA/B/C, each as _near and as _lite (phones).
        surfaces: bark, leaf. COLOR of a leaf: red = how much sky reaches it through the rest of
        the crown, green = how far out it sways, blue = a number of its own. COLOR of bark: red = the
        same light, green = moss.
far     assets/vegetation/trees_far.png and _normal.png: every tree seen from eight sides
        (256 px each; columns are the views, rows the trees), for the ones far away.

Crowns are built the way they grow: limbs reach for the light, each carries a dome of leaves,
and a leaf inside or under the others is darker, worked out through all of them.
Author: Claude (NAMAROTH).
"""
import math
import os
import random
import sys

import bpy
import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../assets/vegetation/")
PH = os.path.join(HERE, "../../assets/vendor/polyhaven/")
UP = np.array((0.0, 1.0, 0.0))


def unit(v):
    v = np.asarray(v, float)
    return v / max(float(np.linalg.norm(v)), 1e-9)


def to_blender(P):
    P = np.asarray(P, float).reshape(-1, 3)
    return np.stack([P[:, 0], -P[:, 2], P[:, 1]], 1)


class Mesh:
    """Points with a normal, a colour and a uv each; faces by surface."""

    def __init__(self):
        self.v, self.n, self.c, self.uv, self.f, self.m = [], [], [], [], [], []

    def add(self, v, n, c, uv, faces, mat):
        o = len(self.v)
        self.v += [tuple(p) for p in v]
        self.n += [tuple(p) for p in n]
        self.c += [tuple(p) for p in c]
        self.uv += [tuple(p) for p in uv]
        self.f += [tuple(o + i for i in f) for f in faces]
        self.m += [mat] * len(faces)

    def object(self, name, mats, facing=False):
        me = bpy.data.meshes.new(name)
        me.from_pydata(to_blender(self.v).tolist(), [], self.f)
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        c = np.ones((len(self.v), 4))
        c[:, :3] = np.array(self.c)[:, :3]
        col.data.foreach_set("color", c.ravel())
        if facing:          # which way every point faces, as a colour (for painting the far ones)
            nc = me.color_attributes.new("Nrm", "FLOAT_COLOR", "POINT")
            n = np.array(self.n)
            nc.data.foreach_set("color", np.concatenate([n * 0.5 + 0.5, np.ones((len(n), 1))], 1).ravel())
        lay = me.uv_layers.new(name="UV")
        idx = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", idx)
        lay.data.foreach_set("uv", np.array(self.uv)[idx].ravel())
        for m in mats:
            me.materials.append(m)
        me.polygons.foreach_set("material_index", self.m)
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.normals_split_custom_set_from_vertices(to_blender(self.n).tolist())
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob

    def tris(self):
        return sum(len(f) - 2 for f in self.f)


def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.use_denoising = False
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    w = bpy.data.worlds.new("W")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (1, 1, 1, 1)
    sc.world = w
    cam = bpy.data.cameras.new("C")
    cam.type = "ORTHO"
    ob = bpy.data.objects.new("C", cam)
    sc.collection.objects.link(ob)
    sc.camera = ob
    return sc, ob


def render(sc, path, w, h, samples):
    sc.render.resolution_x, sc.render.resolution_y = w, h
    sc.cycles.samples = samples
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return cv2.imread(path, cv2.IMREAD_UNCHANGED)


def bleed(im, rounds=48):
    """Runs the colour of the leaves out under the see-through parts, so that small, blurred
    versions of the picture don't get a dark or white rim."""
    rgb, a = im[..., :3].astype(np.float32), im[..., 3].astype(np.float32) / 255
    solid = (a > 0.5).astype(np.float32)
    c = rgb * solid[..., None]
    k = solid.copy()
    done = solid[..., None] * rgb
    have = solid.copy()
    for _ in range(rounds):
        c = cv2.blur(c, (5, 5))
        k = cv2.blur(k, (5, 5))
        new = (have == 0) & (k > 1e-3)
        done[new] = c[new] / k[new][:, None]
        have[new] = 1
        c, k = done * have[..., None], have.copy()
        if have.all():
            break
    if not have.all():
        done[have == 0] = rgb[solid > 0].mean(0)
    out = im.copy()
    out[..., :3] = np.where(solid[..., None] > 0, rgb, done).clip(0, 255).astype(np.uint8)
    return out


# ---------- Leaves and needles ----------

def flat_material(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    a = t.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "Col"
    d = t.nodes.new("ShaderNodeBsdfDiffuse")
    s = t.nodes.new("ShaderNodeBsdfTranslucent")
    x = t.nodes.new("ShaderNodeMixShader")
    x.inputs[0].default_value = 0.3
    o = t.nodes.new("ShaderNodeOutputMaterial")
    for n in (d, s):
        t.links.new(a.outputs[0], n.inputs[0])
    t.links.new(d.outputs[0], x.inputs[1])
    t.links.new(s.outputs[0], x.inputs[2])
    t.links.new(x.outputs[0], o.inputs[0])
    return m


def oak_leaf(mesh, at, way, up, L, col, rnd):
    """One lobed oak leaf, folded a little along its rib and curling at the end."""
    T = unit(way)
    S = unit(np.cross(T, up))
    N = np.cross(S, T)
    n = 15
    curl, fold = rnd.uniform(-0.05, 0.35), rnd.uniform(0.05, 0.35)
    ph = rnd.uniform(-0.2, 0.2)
    v, c, f = [], [], []
    for i in range(n):
        t = i / (n - 1)
        w = 0.30 * math.sin(math.pi * min(1.0, t * 0.96 + 0.02) ** 1.25) ** 0.75
        w *= 0.76 + 0.24 * math.cos(t * math.tau * 3.6 + 2.6 + ph)
        w = max(w, 0.012) * L
        o = np.asarray(at) + T * (t * L) - N * (curl * L * t * t)
        for s in (-1, 0, 1):
            v.append(o + S * (w * s) + N * (fold * w * abs(s)))
            k = 1.35 if s == 0 else rnd.uniform(0.93, 1.05)
            c.append(np.array(col) * k)
    for i in range(n - 1):
        for s in (0, 1):
            a = i * 3 + s
            f.append((a, a + 1, a + 4, a + 3))
    mesh.add(v, [N] * len(v), c, [(0, 0)] * len(v), f, 0)


def stick(mesh, pts, r0, r1, col, sides=5, mat=0):
    P = np.asarray(pts, float)
    a = unit(np.cross(P[1] - P[0], (0.3, 0.2, 0.93)))
    v, nn = [], []
    for i, p in enumerate(P):
        t = unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])
        a = unit(a - t * (a @ t))
        b = np.cross(t, a)
        r = r0 + (r1 - r0) * i / (len(P) - 1)
        for k in range(sides):
            d = a * math.cos(math.tau * k / sides) + b * math.sin(math.tau * k / sides)
            v.append(p + d * r)
            nn.append(d)
    f = [(i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k) for i in range(len(P) - 1) for k in range(sides)]
    mesh.add(v, nn, [col] * len(v), [(0, 0)] * len(v), f, mat)


def oak_bunch(seed):
    """A bunch as it is seen from outside the crown: rosettes at the ends of forking twigs, about 1.25 m across."""
    rnd = random.Random(seed)
    m = Mesh()
    ph = rnd.uniform(0, 6)
    spots = []
    tries = 0
    while len(spots) < 40 and tries < 4000:
        tries += 1
        a = rnd.random() * math.tau
        rim = 0.53 * (0.80 + 0.12 * math.sin(3 * a + ph) + 0.10 * math.sin(5 * a + ph * 2.3))
        r = rim * math.sqrt(rnd.random())
        p = np.array((math.cos(a) * r, 0.22 * (1 - (r / 0.5) ** 2) + rnd.uniform(-0.16, 0.05), math.sin(a) * r))
        if all(np.linalg.norm((p - q) * (1, 0.55, 1)) > 0.092 for q in spots):
            spots.append(p)
    # Twigs: each rosette hangs on the nearest one further in, down to the bough underneath.
    order = sorted(spots, key=lambda p: math.hypot(p[0], p[2]))
    bough = np.array((rnd.uniform(-0.1, 0.1), -0.30, rnd.uniform(-0.1, 0.1)))
    seen = [bough]
    for p in order:
        low = p + np.array((0, -0.07, 0))
        near = min(seen, key=lambda q: float(np.linalg.norm(q - low)) + (0.0 if np.linalg.norm(q[[0, 2]]) < np.linalg.norm(p[[0, 2]]) else 0.5))
        mid = (near + low) / 2 + np.array((rnd.uniform(-0.02, 0.02), -0.02, rnd.uniform(-0.02, 0.02)))
        stick(m, [near, mid, low, p], 0.0055, 0.0028, (0.075, 0.056, 0.038))
        seen.append(low)
        out = unit(p * (1, 0, 1) * 1.1 + UP * 0.45 + np.array((rnd.uniform(-0.2, 0.2), 0, rnd.uniform(-0.2, 0.2))))
        side = unit(np.cross(out, (0.2, 0.3, 0.9)))
        lift = np.cross(side, out)
        tone = rnd.uniform(0.76, 1.20)
        warm = rnd.uniform(-0.012, 0.026)
        n = rnd.randint(7, 11)
        for i in range(n):
            a = math.tau * (i + rnd.uniform(-0.3, 0.3)) / n
            lean = rnd.uniform(0.05, 0.85)
            d = unit((side * math.cos(a) + lift * math.sin(a)) * math.cos(lean) + out * math.sin(lean))
            k = tone * rnd.uniform(0.80, 1.18)
            oak_leaf(m, p + d * 0.006, d, unit(out + UP * 0.8), rnd.uniform(0.078, 0.122), ((0.088 + warm) * k, 0.156 * k, 0.034 * k), rnd)
    return m


def spruce_spray(seed):
    """A spruce branch seen from above, one metre long: side twigs, their own twigs, and every needle."""
    rnd = random.Random(seed)
    m = Mesh()
    wood = (0.12, 0.080, 0.045)
    nv, nn, nc, nf = [], [], [], []

    def needles(a, b, l, tip):
        a, b = np.asarray(a, float), np.asarray(b, float)
        L = float(np.linalg.norm(b - a))
        T = unit(b - a)
        S = unit(np.cross(T, UP))
        for i in range(int(L / 0.00115)):
            t = rnd.random()
            p = a + (b - a) * t
            th = rnd.gauss(0, 1.15) + (0 if rnd.random() < 0.5 else math.pi)
            d = unit(T * rnd.uniform(0.35, 0.9) + S * math.cos(th) + UP * abs(math.sin(th)) * 0.8)
            q = l * rnd.uniform(0.75, 1.2) * (1.0 - 0.45 * max(0.0, t - 0.75) * 4 * 0.5)
            w = unit(np.cross(d, UP + S * rnd.uniform(-0.6, 0.6))) * 0.00135
            o = len(nv)
            nv.extend([p - w, p + w, p + d * q + w * 0.3, p + d * q - w * 0.3])
            nn.extend([UP] * 4)
            k = rnd.uniform(0.72, 1.3)
            young = tip * (t ** 3)
            c = np.array((0.044, 0.088, 0.040)) * (1 - young) + np.array((0.135, 0.205, 0.070)) * young
            nc.extend([tuple(c * k * 0.8)] * 2 + [tuple(c * k * 1.15)] * 2)
            nf.append((o, o + 1, o + 2, o + 3))

    def axis(t):
        return np.array((t, 0.018 * math.sin(t * 5 + seed), 0.012 * math.sin(t * 7 + seed * 2)))
    stick(m, [axis(t) for t in np.linspace(0, 0.97, 9)], 0.0085, 0.0018, wood)
    for k in range(8):
        needles(axis(0.10 + k * 0.11), axis(0.10 + (k + 1) * 0.11), 0.0135, 1.0 if k == 7 else 0.0)
    t, s = 0.055, 1
    while t < 0.95:
        reach = 0.175 * min(1.0, (t + 0.08) * 3.4) ** 0.6 * (1.03 - t) ** 0.62 * rnd.uniform(0.80, 1.14) + 0.012
        a = axis(t)
        ang = math.radians(rnd.uniform(44, 60))
        d = unit((math.cos(ang), rnd.uniform(-0.22, 0.05), s * math.sin(ang)))
        b = a + d * reach
        stick(m, [a, b], 0.0032, 0.0012, wood, 4)
        needles(a, b, 0.0125, 1.0)
        u = 0.22
        while reach > 0.045 and u < 0.92:
            for s2 in (-1, 1):
                e = unit(d + np.array((-d[2], 0, d[0])) * s2 * rnd.uniform(0.55, 0.95))
                l2 = reach * (1 - u) * rnd.uniform(0.42, 0.66)
                if l2 > 0.012:
                    g = a + d * reach * u
                    h = g + e * l2 + UP * rnd.uniform(-0.012, 0.004)
                    needles(g, h, 0.0115, 1.0)
            u += 0.030 / max(reach, 0.05) * rnd.uniform(0.8, 1.2) + 0.06
        t += rnd.uniform(0.013, 0.021)
        s = -s
    m.add(nv, nn, nc, [(0, 0)] * len(nv), nf, 0)
    return m


def leaves():
    os.makedirs(OUT, exist_ok=True)
    sheet = np.zeros((1024, 1024, 4), np.uint8)
    for k in range(4):
        sc, cam = fresh()
        oak_bunch(40 + k).object("Bunch", [flat_material("L")])
        cam.data.ortho_scale = 1.13
        cam.location = (0, 0, 5)
        im = render(sc, "/tmp/leaf.png", 512, 512, 48)
        sheet[(k // 2) * 512:(k // 2) * 512 + 512, (k % 2) * 512:(k % 2) * 512 + 512] = im
    cv2.imwrite(OUT + "oak_leaves.png", bleed(sheet))
    sheet = np.zeros((1024, 1024, 4), np.uint8)
    for k in range(3):
        sc, cam = fresh()
        spruce_spray(70 + k).object("Spray", [flat_material("N")])
        cam.data.ortho_scale = 1.0
        cam.location = (0.5, 0, 5)
        im = render(sc, "/tmp/leaf.png", 1024, 341, 48)
        sheet[k * 341:k * 341 + 341] = im
    cv2.imwrite(OUT + "spruce_sprays.png", bleed(sheet))


# ---------- Wood ----------

def path(a, b, out, n, wob, rnd):
    """From a to b, setting off along `out` and bending towards b, never quite straight."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = float(np.linalg.norm(b - a))
    c1 = a + unit(out) * L * 0.42
    c2 = b - unit(b - a + UP * L * 0.25) * L * 0.22
    side = unit(np.cross(b - a, UP + np.array((0.01, 0, 0.02))))
    w1, w2, p1, p2 = rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(0, 6), rnd.uniform(0, 6)
    pts = []
    for i in range(n + 1):
        t = i / n
        q = a * (1 - t) ** 3 + c1 * 3 * t * (1 - t) ** 2 + c2 * 3 * t * t * (1 - t) + b * t ** 3
        k = math.sin(math.pi * t) * wob * L
        pts.append(q + side * k * w1 * math.sin(t * 7 + p1) + UP * k * w2 * math.sin(t * 6 + p2) * 0.7)
    return np.array(pts)


def limb(mesh, pts, radii, sides, light, moss=0.0, around=None, turn=0.0):
    """A bough along pts. The picture of the bark runs up it: around = how often it goes round."""
    P = np.asarray(pts, float)
    R = np.asarray(radii, float)
    around = around or max(1, round(math.tau * float(R[0]) / 0.85))
    a = unit(np.cross(P[1] - P[0], (0.31, 0.17, 0.93)))
    v, nn, cc, uv = [], [], [], []
    run = 0.0
    for i, p in enumerate(P):
        t = unit(P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)])
        a = unit(a - t * (a @ t))
        b = np.cross(t, a)
        if i:
            run += float(np.linalg.norm(p - P[i - 1]))
        for k in range(sides + 1):
            th = math.tau * k / sides + turn
            d = a * math.cos(th) + b * math.sin(th)
            r = R[i] if np.ndim(R[i]) == 0 else R[i][k % sides]
            v.append(p + d * r)
            nn.append(d)
            cc.append((light[i] if np.ndim(light) else light, moss * max(0.0, d[1] * 0.6 + 0.4), 0.0))
            uv.append((around * k / sides, run / 1.7))
    w = sides + 1
    f = [(i * w + k, i * w + k + 1, (i + 1) * w + k + 1, (i + 1) * w + k) for i in range(len(P) - 1) for k in range(sides)]
    # (seen from outside: the way round depends on the frame)
    q = np.cross(np.array(v[f[0][1]]) - v[f[0][0]], np.array(v[f[0][3]]) - v[f[0][0]])
    if q @ nn[0] < 0:
        f = [x[::-1] for x in f]
    mesh.add(v, nn, cc, uv, f, 0)


def trunk(mesh, pts, r, sides, light, rnd, flare=0.8, lobes=5):
    """The bole: gnarled, and spreading into its roots where it meets the ground."""
    ph = [rnd.uniform(0, 6) for _ in range(4)]
    rows = []
    for i, p in enumerate(pts):
        y = max(0.0, float(p[1]))
        row = []
        for k in range(sides):
            th = math.tau * k / sides
            foot = math.exp(-y / 0.42)
            lobe = 0.5 + 0.5 * math.cos(lobes * th + ph[0] + 0.4 * math.sin(2 * th + ph[1]))
            burl = 0.075 * math.sin(3 * th + y * 1.1 + ph[2]) + 0.05 * math.sin(5 * th - y * 2.1 + ph[3])
            row.append(r[i] * (1 + burl * (1 - foot)) * (1 + flare * foot * (0.25 + 1.0 * lobe ** 1.5)))
        rows.append(row)
    limb(mesh, pts, np.array(rows), sides, light, 0.8, around=max(1, round(math.tau * r[len(r) // 3] / 0.85)))


# ---------- Crowns ----------

def sky(p, domes, k=0.62, rays=40):
    """How much of the sky reaches p through the domes of leaves (centre, radius)."""
    got = 0.0
    tot = 0.0
    for i in range(rays):
        y = (i + 0.5) / rays
        a = i * 2.399963
        d = np.array((math.sqrt(1 - y * y) * math.cos(a), y, math.sqrt(1 - y * y) * math.sin(a)))
        thick = 0.0
        for c, r in domes:
            o = p - c
            b = float(o @ d)
            q = b * b - (float(o @ o) - r * r)
            if q > 0:
                s = math.sqrt(q)
                thick += max(0.0, -b + s) - max(0.0, -b - s)
        w = 0.35 + 0.65 * y
        got += w * math.exp(-k * thick)
        tot += w
    return got / tot


def card(mesh, at, n, size, cell, rnd, normals, light, number, bent, sway):
    """One bunch of leaves: a sheet arched along its middle, lit as part of its dome."""
    n = unit(n)
    a = unit(np.cross(n, unit((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))))
    b = np.cross(n, a)
    u0, v0 = 0.5 * (cell % 2), 0.5 * (cell // 2)
    flip = rnd.random() < 0.5
    cols = (0.0, 0.5, 1.0) if bent else (0.0, 1.0)
    v, nn, cc, uv = [], [], [], []
    for t in (0.0, 1.0):
        for s in cols:
            q = at + a * (s - 0.5) * size + b * (t - 0.5) * size
            if bent:
                q = q + n * size * (0.10 if s == 0.5 else -0.07)
            v.append(q)
            nn.append(normals(q))
            cc.append((light, sway, number))
            uv.append((u0 + 0.5 * (1 - s if flip else s), 1 - (v0 + 0.5 * t)))
    w = len(cols)
    mesh.add(v, nn, cc, uv, [(i, i + 1, i + 1 + w, i + w) for i in range(w - 1)], 1)


OAKS = {     # rings of domes: (how many, height, spread of it, metres from the bole, its spread, radius)
    "OakA": dict(seed=11, r=0.46, fork=3.1, rings=[(6, 5.7, 0.7, 4.0, 0.5, 2.15), (5, 8.2, 0.7, 2.5, 0.5, 2.25), (2, 10.4, 0.4, 0.8, 0.4, 2.0)]),
    "OakB": dict(seed=29, r=0.40, fork=3.9, rings=[(4, 6.2, 0.8, 2.9, 0.5, 1.95), (5, 8.7, 0.8, 2.3, 0.5, 2.05), (3, 11.3, 0.6, 1.2, 0.4, 1.9)]),
    "OakC": dict(seed=52, r=0.58, fork=2.3, rings=[(7, 4.6, 0.8, 4.7, 0.8, 2.05), (5, 6.8, 0.6, 2.7, 0.7, 2.35), (1, 8.4, 0.2, 0.4, 0.3, 2.1)]),
}


def oak(name, lite):
    k = OAKS[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    domes, ring_of = [], []
    for j, (n, y, dy, d, dd, r) in enumerate(k["rings"]):
        a0 = rnd.uniform(0, 6)
        for i in range(n):
            a = a0 + math.tau * (i + rnd.uniform(-0.22, 0.22)) / n
            e = d + rnd.uniform(-dd, dd)
            domes.append((np.array((math.cos(a) * e, y + rnd.uniform(-dy, dy), math.sin(a) * e)), r * rnd.uniform(0.86, 1.12)))
            ring_of.append(j)
    mid = sum((c for c, _ in domes), np.zeros(3)) / len(domes)
    wide = max(float(np.linalg.norm((c - mid) * (1, 0, 1))) + r for c, r in domes)
    # The bole, going on as a leader into the top of the crown.
    top = max(domes, key=lambda q: q[0][1])[0]
    ys = np.concatenate([[-0.45, 0.0, 0.16, 0.42, 0.9], np.linspace(1.6, k["fork"], 3 if lite else 5), np.linspace(k["fork"], top[1] - 0.4, 3 if lite else 6)[1:]])
    lean, p1, p2 = rnd.uniform(-0.25, 0.25), rnd.uniform(0, 6), rnd.uniform(0, 6)
    pts, rad = [], []
    for y in ys:
        t = max(0.0, y) / (top[1] - 0.4)
        x = lean * t * 2 + 0.20 * math.sin(y * 0.8 + p1) * min(1, t * 3) + top[0] * t ** 2
        z = 0.20 * math.sin(y * 0.7 + p2) * min(1, t * 3) + top[2] * t ** 2
        pts.append((x, y, z))
        f = max(0.0, (y - k["fork"]) / (top[1] - k["fork"]))
        rad.append(k["r"] * (1 - 0.18 * min(1, max(0, y) / k["fork"])) * (1 - f) ** 0.8 * (0.62 if f > 0 else 1.0) + 0.035)
    pts = np.array(pts)
    lit = [min(1.0, 0.35 + 0.75 * sky(p + np.array((0.5, 0, 0)), domes)) for p in pts]
    trunk(m, pts, rad, 9 if lite else 14, lit, rnd)
    for (c, r), j in zip(domes, ring_of):
        if c is top:
            continue
        # Where it leaves the bole: the low limbs near the fork, the others up the leader.
        y = min(k["fork"] * rnd.uniform(0.86, 1.10) + j * rnd.uniform(0.9, 1.7), c[1] - 0.9)
        i = int(np.searchsorted(pts[:, 1], y))
        i = min(max(i, 1), len(pts) - 1)
        f = (y - pts[i - 1][1]) / max(pts[i][1] - pts[i - 1][1], 1e-6)
        a = pts[i - 1] * (1 - f) + pts[i] * f
        ra = min(rad[i] * 0.8, (0.205 if j == 0 else 0.15) * r / 2.0)
        end = c - UP * r * 0.15
        way = unit((end - a) * (1, 0, 1)) + UP * rnd.uniform(0.35, 1.0)
        n = 4 if lite else 7
        q = path(a - unit(way) * ra * 0.4, end, way, n, 0.055, rnd)
        light = [min(1.0, 0.30 + 0.75 * sky(p, domes)) for p in q]
        limb(m, q, ra * (1 - 0.78 * np.linspace(0, 1, n + 1) ** 0.8), 5 if lite else 7, light, 0.7)
        if not lite:
            for _ in range(4):
                s = rnd.randint(n // 2, n - 1)
                d = unit((rnd.uniform(-1, 1), rnd.uniform(-0.1, 1), rnd.uniform(-1, 1)))
                b = path(q[s], c + d * r * 0.80, d + UP * 0.3, 3, 0.08, rnd)
                limb(m, b, [0.045, 0.034, 0.022, 0.008], 4, float(np.mean(light)), 0.0)
    def normals(q):
        near = min(domes, key=lambda e: float(np.linalg.norm(q - e[0])) - e[1])
        return unit(unit(q - near[0]) * 0.75 + unit(q - mid) * 0.45 + UP * 0.22)
    # Leaves: spread evenly over each dome (a spiral), none deep inside another, all in one go
    # so that the light can be measured against the brightest of them.
    spots = []
    for (c, r) in domes:
        n = 13 if lite else 30
        off = rnd.uniform(0, 6)
        for i in range(n):
            y = 1 - 1.72 * (i + 0.5) / n        # from the top to well under the middle
            a = i * 2.399963 + off
            d = unit((math.sqrt(max(0, 1 - y * y)) * math.cos(a), y, math.sqrt(max(0, 1 - y * y)) * math.sin(a)) + np.array([rnd.uniform(-0.2, 0.2) for _ in range(3)]))
            p = c + d * r * rnd.uniform(0.72, 1.04) * (1, 0.88, 1)
            if any(np.linalg.norm((p - e) / (1, 0.88, 1)) < q * 0.66 for e, q in domes if e is not c):
                continue
            spots.append((p, d))
    for (c, r) in domes:         # and some inside, so that no light falls straight through
        for _ in range(2 if lite else 4):
            d = unit([rnd.uniform(-1, 1) for _ in range(3)])
            spots.append((c + d * r * 0.42, d))
    light = np.array([sky(p + d * 0.25, domes) for p, d in spots])
    light = np.clip(light / np.percentile(light, 92), 0, 1)
    for (p, d), l in zip(spots, light):
        n = d * 0.75 + UP * 0.28 + np.array([rnd.uniform(-0.6, 0.6) for _ in range(3)])
        card(m, p, n, rnd.uniform(2.15, 2.65) if lite else rnd.uniform(1.55, 2.05), rnd.randrange(4), rnd, normals, float(l), rnd.random(), not lite, min(1.0, 0.35 + 0.65 * float(np.linalg.norm((p - mid) * (1, 0, 1))) / wide))
    return m


SPRUCES = {     # height, spread, where the green begins, whorls, seed, how far the low boughs hang
    "SpruceA": dict(seed=5, h=15.0, r=3.5, foot=0.9, whorls=25, hang=0.42),
    "SpruceB": dict(seed=17, h=17.5, r=3.0, foot=2.6, whorls=26, hang=0.55),
    "SpruceC": dict(seed=31, h=9.5, r=2.8, foot=0.35, whorls=19, hang=0.30),
}


def spruce(name, lite):
    k = SPRUCES[name]
    rnd = random.Random(k["seed"])
    m = Mesh()
    H, foot = k["h"], k["foot"]
    p1, p2 = rnd.uniform(0, 6), rnd.uniform(0, 6)
    def bole(y):
        t = y / H
        return np.array((0.10 * math.sin(y * 0.45 + p1) * t, y, 0.10 * math.sin(y * 0.4 + p2) * t))
    ys = np.array([-0.4, 0.0, 0.25, 0.9, 0.3 * H, H * 0.99] if lite else [-0.4, 0.0, 0.14, 0.45, 1.2, 0.2 * H, 0.4 * H, 0.6 * H, 0.8 * H, H * 0.995])
    trunk(m, np.array([bole(y) for y in ys]), [max(0.018, H * 0.0155 * (1 - max(0.0, y) / H) ** 0.9) for y in ys], 6 if lite else 9, [min(1.0, 0.42 + 0.5 * math.exp(-max(0.0, y) / 1.5)) for y in ys], rnd, 0.6, 4)
    whorls = int(k["whorls"] * (0.68 if lite else 1.0))
    def reach(y):
        t = (y - foot) / (H - foot)
        return k["r"] * (max(0.0, 1 - t) ** 0.84 * 0.90 + 0.10) * min(1.0, 0.66 + 2.4 * max(t, 0.0))
    segs = 2 if lite else 4

    def bough(y, a, L, t, low):
        """One bough: a spray of needles bent along its length, its side twigs hanging off it like a curtain."""
        d = np.array((math.cos(a), 0, math.sin(a)))
        s = np.array((-d[2], 0, d[0]))
        rise = math.tan(math.radians(-12 + 48 * t ** 1.3 + rnd.uniform(-9, 9) - low * 14))
        hang = k["hang"] * (1 - 0.8 * t) * rnd.uniform(0.75, 1.3)
        half = L * (0.40 if lite else 0.36) * (1 + 0.35 * t) * rnd.uniform(0.9, 1.1)
        fall = rnd.uniform(0.75, 1.05) - 0.35 * t
        tilt = rnd.uniform(-0.28, 0.28)
        cell = rnd.randrange(3)
        flip = rnd.random() < 0.5
        num = rnd.random()
        v, nn, cc, uv = [], [], [], []
        for g in range(segs + 1):
            q = g / segs
            c = bole(y) + d * L * q * 1.02 + UP * L * (rise * q - hang * q * q * 0.95 + hang * 0.62 * q ** 3.5)
            for h in (-1, 0, 1):
                o = c + s * half * h * 0.80 - UP * half * (abs(h) * fall - h * tilt)
                v.append(o)
                nn.append(unit(d * (0.45 + 0.45 * q) + s * h * 0.45 + UP * 0.55))
                lit = (0.10 + 0.90 * q ** 0.85) * (0.60 + 0.40 * t) * (1.0 if h == 0 else 0.80) * (1.0 - 0.35 * low)
                cc.append((min(1.0, lit), q, num))
                uv.append((q, 1 - (341 * (cell + (0.5 + 0.5 * (-h if flip else h)))) / 1024))
        f = [(g * 3 + h, g * 3 + h + 1, g * 3 + h + 4, g * 3 + h + 3) for g in range(segs) for h in (0, 1)]
        m.add(v, nn, cc, uv, f, 1)

    for w in range(whorls):
        t = 1 - (1 - min(1.0, max(0.0, (w + rnd.uniform(-0.3, 0.3)) / whorls))) ** 1.28      # (closer together towards the top)
        y = foot + (H * 0.985 - foot) * t
        n = 6 if lite else (8 if t < 0.75 else 6)
        a0 = rnd.uniform(0, 6)
        for i in range(n):
            a = a0 + math.tau * (i + rnd.uniform(-0.24, 0.24)) / n
            long = rnd.uniform(0.86, 1.14) if i % 2 == 0 else rnd.uniform(0.62, 0.92)
            bough(y + rnd.uniform(-0.12, 0.12), a, reach(y) * long, t, 0.0 if i % 2 == 0 else 1.0)
    # The tip: a leading shoot with a few short ones round it.
    for i in range(3):
        a = math.tau * i / 3 + 0.4
        d = np.array((math.cos(a), 0, math.sin(a)))
        L = H * 0.055
        v = [bole(H * 0.955) + UP * L * 1.7 * g + d * L * 0.36 * h for g in (0, 1) for h in (-1, 1)]
        m.add(v, [unit(UP + d * 0.3)] * 4, [(1.0, 1.0, 0.5)] * 4, [(0.55 + 0.44 * g, 1 - (341 * (i + 0.5 + 0.42 * h)) / 1024) for g in (0, 1) for h in (-1, 1)], [(0, 1, 3, 2)], 1)
    return m


# ---------- Everything together ----------

def picture_material(name, png, bark, depth):
    """For pictures made here: what the game's own shader shows, or the way each point faces."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    o = t.nodes.new("ShaderNodeOutputMaterial")
    e = t.nodes.new("ShaderNodeEmission")
    im = t.nodes.new("ShaderNodeTexImage")
    im.image = bpy.data.images.load(png)
    if depth == "normal":
        im.image.colorspace_settings.name = "Non-Color"
        a = t.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Nrm"
        t.links.new(a.outputs[0], e.inputs[0])
    else:
        a = t.nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        sp = t.nodes.new("ShaderNodeSeparateColor")
        t.links.new(a.outputs[0], sp.inputs[0])
        r = t.nodes.new("ShaderNodeMapRange")
        r.inputs["To Min"].default_value, r.inputs["To Max"].default_value = (0.25, 1.0) if bark else (0.28, 1.0)
        t.links.new(sp.outputs[0], r.inputs[0])
        x = t.nodes.new("ShaderNodeVectorMath")
        x.operation = "SCALE"
        t.links.new(im.outputs[0], x.inputs[0])
        t.links.new(r.outputs[0], x.inputs["Scale"])
        t.links.new(x.outputs[0], e.inputs[0])
    if bark:
        t.links.new(e.outputs[0], o.inputs[0])
        return m
    clear = t.nodes.new("ShaderNodeBsdfTransparent")
    mix = t.nodes.new("ShaderNodeMixShader")
    cut = t.nodes.new("ShaderNodeMath")
    cut.operation = "GREATER_THAN"
    cut.inputs[1].default_value = 0.45
    # (a sheet seen from its edge is only a streak: the game's shader leaves it out too)
    geo = t.nodes.new("ShaderNodeNewGeometry")
    dot = t.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    t.links.new(geo.outputs["True Normal"], dot.inputs[0])
    t.links.new(geo.outputs["Incoming"], dot.inputs[1])
    flat = t.nodes.new("ShaderNodeMath")
    flat.operation = "ABSOLUTE"
    t.links.new(dot.outputs["Value"], flat.inputs[0])
    seen = t.nodes.new("ShaderNodeMapRange")
    seen.inputs["From Min"].default_value, seen.inputs["From Max"].default_value = EDGE_ON
    t.links.new(flat.outputs[0], seen.inputs[0])
    both = t.nodes.new("ShaderNodeMath")
    both.operation = "MULTIPLY"
    t.links.new(im.outputs[1], both.inputs[0])
    t.links.new(seen.outputs[0], both.inputs[1])
    t.links.new(both.outputs[0], cut.inputs[0])
    t.links.new(cut.outputs[0], mix.inputs[0])
    t.links.new(clear.outputs[0], mix.inputs[1])
    t.links.new(e.outputs[0], mix.inputs[2])
    t.links.new(mix.outputs[0], o.inputs[0])
    return m


EDGE_ON = (0.06, 0.24)      # how squarely a sheet of leaves must be seen: gone .. all there (spatial_veg_tree.gdshader)
BARKS = {"Oak": PH + "textures/bark_brown_02/albedo.jpg", "Spruce": PH + "models/jacaranda_tree/textures/jacaranda_tree_branches_diff_1k.jpg"}
LEAVES = {"Oak": OUT + "oak_leaves.png", "Spruce": OUT + "spruce_sprays.png"}
NAMES = ["OakA", "OakB", "OakC", "SpruceA", "SpruceB", "SpruceC"]


def build(name, lite):
    return oak(name, lite) if name.startswith("Oak") else spruce(name, lite)


def frame(m):
    """The square a tree is painted in: (side, height of its lower edge)."""
    v = np.array(m.v)
    side = max(2 * float(np.hypot(v[:, 0], v[:, 2]).max()), float(v[:, 1].max()) + 0.3) * 1.05
    return side, -0.3


def far():
    """Paints every tree from eight sides, once as it looks and once as it faces."""
    px = 256
    look, face = np.zeros((px * len(NAMES), px * 8, 4), np.uint8), np.zeros((px * len(NAMES), px * 8, 4), np.uint8)
    for j, name in enumerate(NAMES):
        kind = name[:-1]
        for sheet, what in ((look, "colour"), (face, "normal")):
            sc, cam = fresh()
            if what == "normal":
                sc.view_settings.view_transform = "Raw"
            m = build(name, False)
            m.object(name, [picture_material("B", BARKS[kind], True, what), picture_material("L", LEAVES[kind], False, what)], True)
            side, low = frame(m)
            sc.cycles.max_bounces = 0
            sc.cycles.transparent_max_bounces = 24
            cam.data.ortho_scale = side
            for k in range(8):
                a = math.tau * k / 8
                cam.location = (math.sin(a) * 60, -math.cos(a) * 60, low + side / 2)
                cam.rotation_euler = (math.pi / 2, 0, a)
                sheet[j * px:(j + 1) * px, k * px:(k + 1) * px] = render(sc, "/tmp/far.png", px, px, 24)
    cv2.imwrite(OUT + "trees_far.png", bleed(look, 24))
    solid = face[..., 3:4].astype(np.float32) / 255
    cv2.imwrite(OUT + "trees_far_normal.png", bleed(face, 24)[..., :3])


def trees():
    fresh()
    mats = [bpy.data.materials.new(n) for n in ("bark", "leaf")]
    obs = []
    for j, name in enumerate(NAMES):
        for lite in (False, True):
            m = build(name, lite)
            obs.append(m.object(name + ("_lite" if lite else "_near"), mats))
            print(name, "lite" if lite else "near", m.tris(), "tris")
            if not lite:
                side, low = frame(m)
        q = Mesh()
        v0, v1 = 1 - (j + 1) / len(NAMES), 1 - j / len(NAMES)
        q.add([(-side / 2, low, 0), (side / 2, low, 0), (side / 2, low + side, 0), (-side / 2, low + side, 0)], [(0, 0, 1)] * 4, [(1, 1, 1)] * 4, [(0, v0), (0.125, v0), (0.125, v1), (0, v1)], [(0, 1, 2, 3)], 1)
        obs.append(q.object(name + "_far", mats))
    for o in bpy.context.scene.objects:
        o.select_set(o in obs)
    bpy.ops.export_scene.gltf(filepath=OUT + "trees.glb", export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE",
                              export_active_vertex_color_when_no_material=True, export_animations=False, export_tangents=False)
    print("wrote trees.glb: %.2f MB" % (os.path.getsize(OUT + "trees.glb") / 1e6))


def preview(path="/tmp/trees.png"):
    """All of them in the sun, for looking at while working."""
    sc, cam = fresh()
    sc.render.film_transparent = False
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.70, 0.95, 1)
    sc.world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    sun = bpy.data.lights.new("S", "SUN")
    sun.energy, sun.angle = 4.0, 0.02
    so = bpy.data.objects.new("S", sun)
    so.rotation_euler = (math.radians(48), 0, math.radians(35))
    sc.collection.objects.link(so)
    bpy.ops.mesh.primitive_plane_add(size=400)
    g = bpy.data.materials.new("G")
    g.use_nodes = True
    g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.09, 0.15, 0.04, 1)
    bpy.context.object.data.materials.append(g)
    x = 0.0
    for name in NAMES:
        kind = name[:-1]
        mats = [picture_material("B", BARKS[kind], True, "colour"), picture_material("L", LEAVES[kind], False, "colour")]
        for m in mats:       # lit, not painted
            t = m.node_tree
            e = next(n for n in t.nodes if n.type == "EMISSION")
            d = t.nodes.new("ShaderNodeBsdfDiffuse")
            t.links.new(e.inputs[0].links[0].from_socket, d.inputs[0])
            for l in list(e.outputs[0].links):
                t.links.new(d.outputs[0], l.to_socket)
        for lite, z in ((False, 0), (True, 13)):
            ob = build(name, lite).object(name, mats)
            ob.location = (x, z, 0)
        x += 12.0
    cam.data.type = "PERSP"
    cam.data.lens = 45
    cam.location = (x / 2 - 6, -78, 7.5)
    cam.rotation_euler = (math.radians(89), 0, 0)
    sc.cycles.transparent_max_bounces = 24
    render(sc, path, 2000, 760, 24)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("-")] or ["leaves", "trees", "far"]
    if "leaves" in want:
        leaves()
    if "preview" in want:
        preview()
    if "trees" in want:
        trees()
    if "far" in want:
        far()


if __name__ == "__main__":
    main()
