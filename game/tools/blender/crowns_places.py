"""What stands in the blighted places of the Western Crowns, and what the old king's guard left.

  blight.glb   three clusters of violet crystal, two dead trees with light in their wood,
               and Shard: the one that was driven into the Stone Hart
  muster.glb   two ragged tents, a torn banner, a rack, a chest: the Last Muster
  blight_ground.png   the sick ground: red = its cracks, green = how far the soil has gone, blue = the glow round them
  canvas.png   the weave of it (red: threads, green: where it frays); crown_banner.png

Cloth is real cloth: Blender drops it over the poles and lets the wind at it, once, and the
folds it falls into are what you see. Run (Blender's Python module):
  python crowns_places.py [blight muster] [--picture]
Author: Claude (NAMAROTH).
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, "../../../tools/creatures/crowns"), os.path.join(HERE, "../../../tools/creatures/refmodel")]
from carve import bpy, fbm, mix, noise, np, step, to_blender  # noqa: E402
from stags import crystal, crystal_colour  # noqa: E402
import cv2  # noqa: E402

OUT = os.path.join(HERE, "../../assets/sites/crowns/")


class Mesh:
    """Triangles and quads with a uv for every corner, a colour for every point, a material each."""

    def __init__(self):
        self.v, self.c, self.a, self.f, self.uv, self.m, self.sharp = [], [], [], [], [], [], []

    def add(self, v, f, uv=None, colour=(1, 1, 1), mat=0, per_corner=None, sharp=False, whole=1.0):
        o = len(self.v)
        v = np.asarray(v, float)
        c = np.broadcast_to(np.asarray(colour, float), (len(v), 3))
        self.v += [tuple(p) for p in v]
        self.c += [tuple(q) for q in c]
        self.a += np.broadcast_to(np.asarray(whole, float), (len(v),)).tolist()
        for i, q in enumerate(f):
            self.f.append([o + int(k) for k in q])
            self.uv.append([tuple(x) for x in per_corner[i]] if per_corner is not None else [tuple(uv[k]) for k in q])
            self.m.append(mat)
            self.sharp.append(sharp)
        return self

    def tube(self, pts, r, mat=0, sides=8, colour=(1, 1, 1), wrap=1.0, long=1.0, cap=True, squash=1.0):
        P = np.asarray(pts, float)
        r = np.broadcast_to(np.asarray(r, float), (len(P),))
        T = np.gradient(P, axis=0)
        T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
        a = np.cross(T[0], (0.31, 0.17, 0.93))
        a /= np.linalg.norm(a)
        rings = []
        for p, t, q in zip(P, T, r):          # carried along, so it never twists
            a = a - t * (a @ t)
            a /= max(np.linalg.norm(a), 1e-9)
            b = np.cross(t, a)
            th = np.arange(sides) / sides * 2 * math.pi
            rings.append(p + q * (np.cos(th)[:, None] * a + squash * np.sin(th)[:, None] * b))
        R = np.array(rings)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]) / long
        f, uv = [], []
        n = len(P)
        for i in range(n - 1):
            for j in range(sides):
                k = (j + 1) % sides
                f.append([i * sides + j, i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j])
                uv.append([(j / sides * wrap, run[i]), ((j + 1) / sides * wrap, run[i]), ((j + 1) / sides * wrap, run[i + 1]), (j / sides * wrap, run[i + 1])])
        if cap:
            for i, order in ((0, -1), (n - 1, 1)):
                q = [i * sides + j for j in range(sides)][::order]
                f.append(q)
                uv.append([(0.5 + 0.4 * math.cos(j / sides * 6.283), run[i] + 0.1 * math.sin(j / sides * 6.283)) for j in range(sides)][::order])
        return self.add(R.reshape(-1, 3), f, colour=np.repeat(np.broadcast_to(np.asarray(colour, float), (n, 3)), sides, 0), mat=mat, per_corner=uv)

    def box(self, c, s, mat=0, rot=(0, 0, 0), colour=(1, 1, 1), scale=1.0):
        from mathutils import Euler
        M = np.array(Euler(rot).to_matrix())
        s = np.asarray(s, float) / 2
        for ax in range(3):
            for sg in (1, -1):
                u, w = [i for i in range(3) if i != ax]
                q = []
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = np.zeros(3)
                    p[ax], p[u], p[w] = sg * s[ax], a * s[u], b * s[w]
                    q.append(p)
                if (sg > 0) == (ax == 1):
                    q = q[::-1]
                q = np.array(q)
                self.add(q @ M.T + c, [[0, 1, 2, 3]], uv=[(p[u] / scale, p[w] / scale) for p in q], colour=colour, mat=mat, sharp=True)
        return self

    def object(self, name, mats):
        me = bpy.data.meshes.new(name)
        V = np.array(self.v)
        me.from_pydata(np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1).tolist(), [], self.f)
        u = me.uv_layers.new(name="UVMap")
        co = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        k = 0
        for q, uv in zip(self.f, self.uv):
            for i, x in zip(q, uv):
                u.data[k].uv = (x[0], 1 - x[1])
                co.data[k].color = (*self.c[i], self.a[i])
                k += 1
        for m in mats:
            me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.polygons.foreach_set("material_index", self.m)
        me.polygons.foreach_set("use_smooth", [not s for s in self.sharp])
        me.validate(clean_customdata=False)
        o = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(o)
        return o


# ---------- The blight ----------

def cluster(seed, n, r0, h0, lean=0.55):
    """Crystals out of one root, the tallest in the middle. Colours painted on the points; UV: height, own number."""
    rng = np.random.default_rng(seed)
    m = Mesh()
    for i in range(n):
        f = (i / max(n - 1, 1)) ** 0.8
        a = i * 2.399 + rng.uniform(-0.4, 0.4)
        d = r0 * f * rng.uniform(0.8, 1.15)
        root = np.array([math.cos(a) * d, -0.18, math.sin(a) * d])
        h = h0 * (1.0 - 0.72 * f) * rng.uniform(0.75, 1.2)
        way = np.array([math.cos(a) * f * lean, 1.0, math.sin(a) * f * lean]) + rng.normal(0, 0.08, 3)
        v, t3, t = crystal(root, root + way / np.linalg.norm(way) * (h + 0.18), h * rng.uniform(0.11, 0.17) + 0.015, rng, 6)
        c = crystal_colour(t, np.repeat(rng.random(len(t3)), 3), np.zeros(len(v)))
        m.add(v, t3, uv=np.stack([t, np.full(len(v), rng.random())], 1), colour=c, sharp=True)
    return m


def tree(seed, tall, wood=0, light=1, gem=2):
    """A tree the blight has killed: bare, twisted, its limbs clawed, violet running in the grain."""
    rng = np.random.default_rng(seed)
    m = Mesh()
    ends = []

    def limb(at, way, length, r, deep):
        n = max(4, int(length / (0.34 if deep else 0.42)))
        P, R = [np.array(at, float)], [r]
        way = way / np.linalg.norm(way)
        curl = rng.normal(0, 1, 3) * 0.30
        for i in range(n):
            curl = curl * 0.8 + rng.normal(0, 1, 3) * 0.17
            way = way + curl * (0.55 if deep else 0.33) + np.array([0, 0.10 if deep == 0 else (-0.05 if deep > 1 else 0.08), 0])
            way /= np.linalg.norm(way)
            P.append(P[-1] + way * length / n)
            f = (i + 1) / n
            R.append(r * (1 - f) ** 0.75 * 0.92 + 0.008)
        P = np.array(P)
        sides = 11 if deep == 0 else (7 if deep == 1 else 5)
        if deep == 0:       # roots flare out of the foot
            R[0] = r * 1.55
            R[1] = r * 1.12
        g = 0.30 + 0.35 * noise(P * 2.0, 1.0, seed)[:, None]
        m.tube(P, R, wood, sides, colour=np.repeat(g, 3, 1) * (1.0, 0.95, 1.02), wrap=max(1.0, round(R[0] * 9)), long=1.5, cap=True)
        if deep < 2:
            kids = rng.integers(5, 8) if deep == 0 else rng.integers(2, 5)
            for k in range(kids):
                f = rng.uniform(0.36, 0.98) if deep == 0 else rng.uniform(0.25, 0.9)
                i = min(n - 1, int(f * n))
                t = P[i + 1] - P[i]
                t /= np.linalg.norm(t)
                a = k * 2.4 + rng.uniform(-0.5, 0.5)
                out = np.array([math.cos(a), rng.uniform(0.0, 0.55), math.sin(a)])
                limb(P[i], out * 1.0 + t * 0.45, length * (0.62 if deep == 0 else 0.55) * (1.15 - 0.55 * f), R[i] * (0.52 if deep == 0 else 0.55), deep + 1)
        else:
            ends.append(P[-1])
        return P, np.array(R)

    P, R = limb((0, -0.35, 0), np.array([rng.uniform(-0.15, 0.15), 1, rng.uniform(-0.15, 0.15)]), tall, tall * 0.052, 0)
    for a in range(5):          # roots clawing at the ground
        q = a * 1.257 + rng.uniform(-0.3, 0.3)
        d = np.array([math.cos(q), 0, math.sin(q)])
        L = tall * rng.uniform(0.14, 0.22)
        m.tube([P[0] + (0, 0.62, 0) + d * R[0] * 0.55, P[0] + (0, 0.42, 0) + d * (R[0] + L * 0.35), P[0] + (0, 0.26, 0) + d * (R[0] + L * 0.7) + rng.normal(0, 0.05, 3), P[0] + (0, 0.05, 0) + d * (R[0] + L)],
               [R[0] * 0.42, R[0] * 0.30, R[0] * 0.18, 0.012], wood, 6, colour=(0.4, 0.38, 0.41), wrap=2.0, long=1.5)
    # light in the grain: it climbs the trunk and forks into the lower limbs
    for s in range(4):
        L, W = [], []
        ph = s * 1.6 + rng.uniform(0, 1)
        top = rng.uniform(0.45, 0.85)
        for f in np.linspace(0.02, top, 26):
            i = min(len(P) - 2, int(f * (len(P) - 1)))
            k = f * (len(P) - 1) - i
            p, r = P[i] * (1 - k) + P[i + 1] * k, R[i] * (1 - k) + R[i + 1] * k
            ph += rng.normal(0, 0.17)
            L.append(p + np.array([math.cos(ph), 0, math.sin(ph)]) * r * 1.0)
            W.append(0.017 * (1 - f / top) ** 0.6 + 0.003)
        m.tube(L, W, light, 5, wrap=1, long=1)
    for i in range(6):          # and crystal where it breaks out
        f = rng.uniform(0.12, 0.6)
        j = int(f * (len(P) - 1))
        a = rng.uniform(0, 6.28)
        d = np.array([math.cos(a), rng.uniform(0.2, 0.9), math.sin(a)])
        for q in range(rng.integers(2, 4)):
            w = d + rng.normal(0, 0.25, 3)
            w /= np.linalg.norm(w)
            h = rng.uniform(0.16, 0.42)
            v, t3, t = crystal(P[j] + d * R[j] * 0.6, P[j] + d * R[j] * 0.6 + w * (h + R[j] * 0.4), 0.02 + h * 0.13, rng, 6)
            m.add(v, t3, uv=np.stack([t, np.full(len(v), rng.random())], 1), colour=crystal_colour(t, np.repeat(rng.random(len(t3)), 3), np.zeros(len(v))), mat=gem, sharp=True)
    return m


def ground(size=1024, across=40.0):
    """Dried-out soil gone black, split wide open in the middle and in ever finer cracks outwards.
    red = the cracks, green = how far the soil has gone, blue = the light they throw round them."""
    from scipy.spatial import cKDTree
    rng = np.random.default_rng(8)
    y, x = (np.mgrid[:size, :size] + 0.5) / size - 0.5
    p = np.stack([x.ravel(), y.ravel(), np.zeros(size * size)], 1)
    r = np.hypot(x, y) * 2
    # The fissures: out from the middle, forking, never curling back on themselves.
    k = 2
    im = np.zeros((size * k, size * k), np.uint8)
    c = size * k / 2

    def run(q, a, home, w, left, deep):
        full = left
        while left > 0 and w > 0.5:
            s = rng.uniform(7, 19) * k
            a += rng.normal(0, 0.26) - 0.35 * math.sin(a - home)
            e = q + np.array([math.cos(a), math.sin(a)]) * s
            f = (left / full) ** 0.8
            cv2.line(im, tuple(np.round(q * 8).astype(int).tolist()), tuple(np.round(e * 8).astype(int).tolist()), 255, max(1, int(round(w * f * k * rng.uniform(0.75, 1.25)))), cv2.LINE_AA, 3)
            q = e
            left -= s
            if deep < 3 and rng.random() < 0.20:
                fork = a + rng.choice([-1, 1]) * rng.uniform(0.45, 0.95)
                run(q, fork, fork, w * f * 0.62, left * rng.uniform(0.45, 0.9), deep + 1)
    for i in range(9):
        a = i / 9 * math.tau + rng.uniform(-0.24, 0.24)
        run(np.array([c, c]) + np.array([math.cos(a), math.sin(a)]) * rng.uniform(4, 22) * k, a, a, rng.uniform(5.0, 9.0), rng.uniform(0.27, 0.42) * size * k, 0)
    cracks = cv2.resize(im, (size, size), interpolation=cv2.INTER_AREA).astype(np.float32) / 255
    # Between them the crust has come apart in plates, finer and fainter outwards.
    warp = np.stack([fbm(p, 14, 3, 21), fbm(p, 14, 3, 22)], 1) * 0.035
    seeds = []
    for _ in range(5200):
        q = rng.uniform(-0.5, 0.5, 2)
        gap = 0.036 + 0.034 * np.hypot(*q)
        if all((q[0] - o[0]) ** 2 + (q[1] - o[1]) ** 2 > gap * gap for o in seeds):
            seeds.append(q)
    d, _ = cKDTree(np.array(seeds)).query(p[:, :2] + warp, k=2)
    gap = ((d[:, 1] - d[:, 0]) * across).reshape(size, size)       # metres to the line between two plates
    whole = noise(p, 9, 31).reshape(size, size)
    wide = 0.17 * np.clip(1.05 - r, 0, 1) * np.clip((whole - 0.30) * 3.0, 0.0, 1.0)
    plates = 1 - step(wide * 0.45, wide + 0.05, gap)
    plates *= np.clip(wide / 0.05, 0, 1) * 0.8
    cracks = np.maximum(cracks, plates)
    soft = np.clip(cv2.GaussianBlur(cracks, (0, 0), 7.0) * 1.5 + cv2.GaussianBlur(cracks, (0, 0), 22.0) * 1.1, 0, 1)
    edge = r + 0.24 * fbm(p, 5, 3, 5).reshape(size, size)
    soil = np.clip((1 - step(0.50, 0.95, edge)) + soft * 0.8 * (1 - step(0.75, 1.0, r)), 0, 1) * (1 - step(0.90, 0.99, r))
    cv2.imwrite(OUT + "blight_ground.png", (np.dstack([soft, soil, cracks]) * 255).astype(np.uint8))      # (OpenCV writes blue first)


# ---------- The Last Muster ----------

def drape(name, w, h, nx, ny, place, pins, blocks=(), wind=(0, 0, 0), frames=60, stiff=8.0, tears=(), seed=1, uv_scale=1.0):
    """Drops a sheet w x h (place: (u, v) -> point) and returns it as it hangs. pins: (u, v) -> held or not."""
    sc = bpy.context.scene
    us, vs = np.linspace(0, 1, nx), np.linspace(0, 1, ny)
    P = np.array([[place(u, v) for u in us] for v in vs], float)
    idx = np.arange(nx * ny).reshape(ny, nx)
    # how whole the cloth is: 0.5 is the edge of a tear, and the shader frays it from there
    gu, gv = np.meshgrid(us, vs)
    whole = np.ones((ny, nx))
    for cu, cv, ru, rv in tears:
        whole = np.minimum(whole, 0.5 * np.hypot((gu - cu) / ru, (gv - cv) / rv))
    keep = np.maximum.reduce([whole[:-1, :-1], whole[1:, :-1], whole[:-1, 1:], whole[1:, 1:]]) > 0.36
    faces = [[idx[j, i], idx[j, i + 1], idx[j + 1, i + 1], idx[j + 1, i]] for j in range(ny - 1) for i in range(nx - 1) if keep[j, i]]
    me = bpy.data.meshes.new(name)
    q = P.reshape(-1, 3)
    me.from_pydata(np.stack([q[:, 0], -q[:, 2], q[:, 1]], 1).tolist(), [], faces)
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    g = o.vertex_groups.new(name="pin")
    for j, v in enumerate(vs):
        for i, u in enumerate(us):
            if pins(u, v):
                g.add([int(idx[j, i])], 1.0, "REPLACE")
    for b in blocks:
        if not any(m.type == "COLLISION" for m in b.modifiers):
            b.modifiers.new("hit", "COLLISION")
            b.collision.thickness_outer = 0.02
    m = o.modifiers.new("cloth", "CLOTH")
    st = m.settings
    st.quality = 6
    st.mass = 0.35
    st.tension_stiffness = st.compression_stiffness = 18
    st.bending_stiffness = stiff
    st.air_damping = 2.0
    st.vertex_group_mass = "pin"
    m.collision_settings.use_collision = bool(blocks)
    m.collision_settings.distance_min = 0.012
    m.point_cache.frame_end = frames
    f = None
    if any(wind):
        bpy.ops.object.effector_add(type="WIND")
        f = bpy.context.object
        f.field.strength = float(np.linalg.norm(wind)) * 100
        f.field.noise = 2.0
        from mathutils import Vector
        f.rotation_euler = Vector((wind[0], -wind[2], wind[1])).to_track_quat("Z", "Y").to_euler()
    for n in range(1, frames + 1):
        sc.frame_set(n)
    ev = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    got = ev.to_mesh()
    V = np.array([tuple(x.co) for x in got.vertices])
    V = np.stack([V[:, 0], V[:, 2], -V[:, 1]], 1)
    ev.to_mesh_clear()
    if f:
        bpy.data.objects.remove(f)
    bpy.data.objects.remove(o)
    sc.frame_set(1)
    uv = np.array([[(u * w * uv_scale, v * h * uv_scale) for u in us] for v in vs]).reshape(-1, 2)
    return V, faces, uv, np.clip(whole, 0, 1).ravel()


def both_sides(m, V, F, uv, mat, colour, thick=0.012, whole=1.0):
    """Cloth as a thin solid: the inside has its own faces, so it can be lit and seen from within."""
    from sculpt import normals
    T = np.array([t for q in F for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3]))])
    n = normals(V, T)
    m.add(V + n * thick / 2, F, uv=uv, colour=colour, mat=mat, whole=whole)
    m.add(V - n * thick / 2, [q[::-1] for q in F], uv=uv, colour=np.asarray(colour) * 0.72, mat=mat, whole=whole)
    return m


def stick(name, a, b, r=0.035):
    """A pole for the cloth to fall on."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=r, depth=float(np.linalg.norm(b - a)))
    o = bpy.context.object
    from mathutils import Vector
    c, d = (a + b) / 2, b - a
    o.location = (c[0], -c[2], c[1])
    o.rotation_euler = Vector((d[0], -d[2], d[1])).to_track_quat("Z", "Y").to_euler()
    o.name = name
    return o


def tint(V, base, seed, low=0.0, dirt=(0.30, 0.25, 0.18)):
    """Old canvas: sun-bleached above, mud at the hem, stains."""
    p = np.asarray(V)
    c = np.array(base)[None] * (0.78 + 0.40 * noise(p, 2.2, seed))[:, None]
    k = np.clip(step(low + 0.75, low + 0.02, p[:, 1] + 0.25 * fbm(p, 2.0, seed + 1, 3)) * 0.75 + step(0.62, 0.80, noise(p, 1.5, seed + 2)) * 0.45, 0, 1)
    return mix(c, np.array(dirt)[None] * (0.7 + 0.5 * noise(p, 5, seed + 3))[:, None], k)


def tent(seed, L=3.4, W=2.7, H=1.95, fallen=False):
    """A soldier's ridge tent: two forked poles, a ridge, canvas thrown over and pegged; one end gone."""
    H2 = 0.75 if fallen else H * 0.97
    a, b = np.array([0, H, -L / 2]), np.array([0.12 if fallen else 0.0, H2, L / 2])
    over = 0.22
    along = (b - a) / np.linalg.norm(b - a) * over
    ridge = stick("ridge", a - along * 1.3, b + along * 1.3, 0.04)
    m = Mesh()
    wood = (0.62, 0.52, 0.42)
    m.tube([a - along, (a + b) / 2, b + along], [0.036, 0.04, 0.034], 1, 7, colour=wood, wrap=1, long=1.2)
    for e, q in ((a, -1), (b, 1)):
        for sx in (1, -1):
            if fallen and q == 1:
                continue
            m.tube([e + (sx * W * 0.46, -e[1] - 0.12, 0), e + (sx * 0.02, 0.10, 0)], [0.036, 0.028], 1, 7, colour=wood, wrap=1, long=1.2)
    if fallen:
        m.tube([(0.9, 0.05, L / 2 - 0.3), (-0.25, 0.10, L / 2 + 1.3)], 0.034, 1, 7, colour=wood, wrap=1, long=1.2)
    S = math.hypot(W * 0.5, H) + 0.10

    def place(u, v):
        z = -L / 2 - over * 0.8 + v * (L + over * 1.6)
        f = (z - a[2]) / (b[2] - a[2])
        top = a[1] * (1 - f) + b[1] * f + 0.085
        s = (u - 0.5) * 2
        d = abs(s) * S
        ang = math.atan2(top, W * 0.5)
        x = math.copysign(d * math.cos(ang), s)
        y = max(0.03, top - d * math.sin(ang))
        return (x + b[0] * f, y, z)
    tears = [(0.82, 0.30, 0.07, 0.06), (0.17, 0.72, 0.05, 0.09), (0.66, 0.97, 0.05, 0.10), (0.30, 0.02, 0.06, 0.07)]
    V, F, uv, whole = drape("canvas", 2 * S, L, 41, 35, place, lambda u, v: abs(u - 0.5) < 0.012 or ((u < 0.02 or u > 0.98) and (int(round(v * 34)) % 9 == 0)), [ridge], (0.25, 0.0, 0.12), 55, 3.0, tears, seed, 0.5)
    V[:, 1] = np.maximum(V[:, 1], 0.02)
    bpy.data.objects.remove(ridge)
    both_sides(m, V, F, uv, 0, tint(V, (0.72, 0.66, 0.54), seed), whole=whole)
    for v in np.linspace(0, 1, 5):      # pegs and guy lines
        for sx in (0.0, 1.0):
            p = np.array(place(sx, v))
            o = np.array([math.copysign(0.32, p[0]), 0, 0])
            m.tube([p + o + (0, 0.16, 0), p + o * 0.7 + (0, -0.16, 0)], [0.018, 0.012], 1, 5, colour=wood, wrap=1, long=1)
            m.tube([p, p + o + (0, 0.10, 0)], 0.006, 2, 4, colour=(0.5, 0.42, 0.3), wrap=1, long=1, cap=False)
    return m


def banner(seed):
    """The old king's red on a leaning pole, most of a crown still on it."""
    m = Mesh()
    lean = np.array([0.42, 4.3, 0.18])
    at = lambda f: np.array([0, -0.4, 0]) + lean * f * 1.08
    m.tube([at(0), at(0.35), at(0.7), at(1.0)], [0.055, 0.050, 0.042, 0.034], 1, 8, colour=(0.45, 0.38, 0.32), wrap=1, long=1.4)
    top = at(0.965)
    side = np.array([0.0, 0.02, 1.0])
    m.tube([top - side * 0.12, top + side * 0.75, top + side * 1.30], [0.024, 0.022, 0.018], 1, 7, colour=(0.45, 0.38, 0.32), wrap=1, long=1)
    m.tube([at(1.0), at(1.0) + (0.01, 0.10, 0), at(1.0) + (0.02, 0.24, 0)], [0.040, 0.050, 0.004], 3, 8, colour=(0.8, 0.62, 0.3))
    w, h = 1.18, 2.3
    rng = np.random.default_rng(seed)
    hem = 0.72 + 0.28 * np.abs(np.sin(np.linspace(0, 1, 25) * 9.0 + 0.6)) * rng.uniform(0.75, 1.0, 25)
    V, F, uv, _ = drape("cloth", w, h, 25, 45, lambda u, v: tuple(top + side * (0.06 + u * w) + np.array([0, -v * h - 0.02, 0])), lambda u, v: v < 0.012 and int(round(u * 24)) % 4 == 0, (), (0.9, 0.05, 0.25), 70, 1.2, (), seed, 1.0)
    down = np.repeat(np.arange(45) / 44, 25)
    whole = np.clip(0.5 + (hem[np.tile(np.arange(25), 45)] - down) * 5.0, 0, 1)
    for cu, cv, ru, rv in ((0.78, 0.36, 0.05, 0.07), (0.16, 0.60, 0.04, 0.05), (0.52, 0.52, 0.03, 0.09)):
        whole = np.minimum(whole, 0.5 * np.hypot((uv[:, 0] / w - cu) / ru, (uv[:, 1] / h - cv) / rv))
    keep = [q for q in F if max(whole[i] for i in q) > 0.3]
    uv01 = uv / (w, h)
    shade = 0.75 + 0.35 * noise(V, 3.0, seed)
    both_sides(m, V, keep, uv01, 4, np.repeat(shade[:, None], 3, 1) * (1.0, 0.95, 0.95), 0.010, whole)
    return m


def rack():
    """A weapon rack with what is left on it: two spears, a broken one, a shield without a grip."""
    m = Mesh()
    w = (0.55, 0.46, 0.36)
    for x in (-0.85, 0.85):
        m.box((x, 0.55, 0), (0.09, 1.25, 0.09), 1, (0.02, 0, 0.03 * x), w, 0.8)
        m.box((x, 0.04, 0), (0.11, 0.09, 0.72), 1, (0, 0, 0), w, 0.8)
    for y, z in ((1.02, 0.0), (0.36, 0.10)):
        m.box((0, y, z), (1.86, 0.08, 0.07), 1, (0, 0, 0.015), w, 0.8)
    for x, l, a in ((-0.55, 2.15, 0.07), (-0.18, 2.05, 0.05), (0.42, 1.15, 0.10)):
        b, t = np.array([x, 0.02, 0.34]), np.array([x + a, l, -0.16])
        m.tube([b, (b + t) / 2, t], 0.017, 1, 7, colour=(0.5, 0.4, 0.3), wrap=1, long=1.2)
        if l > 1.5:
            d = (t - b) / np.linalg.norm(t - b)
            m.tube([t - d * 0.02, t + d * 0.06, t + d * 0.12, t + d * 0.30], [0.020, 0.014, 0.036, 0.002], 3, 6, colour=(0.42, 0.36, 0.33), squash=0.35)
    return m


def chest():
    """The muster chest: iron-bound, its lid thrown back."""
    m = Mesh()
    w = (0.50, 0.40, 0.30)
    m.box((0, 0.24, 0), (0.98, 0.48, 0.56), 1, (0, 0, 0), w, 0.7)
    m.box((0, 0.465, 0), (0.88, 0.04, 0.46), 5, (0, 0, 0), (0.05, 0.04, 0.04), 1.0)
    for x in (-0.38, 0.0, 0.38):
        m.box((x, 0.24, 0), (0.07, 0.50, 0.59), 3, (0, 0, 0), (0.24, 0.20, 0.18), 1.0)
    m.box((0, 0.76, -0.40), (0.98, 0.10, 0.54), 1, (1.25, 0, 0), w, 0.7)
    for x in (-0.38, 0.38):
        m.box((x, 0.76, -0.405), (0.07, 0.125, 0.56), 3, (1.25, 0, 0), (0.24, 0.20, 0.18), 1.0)
    m.box((0.12, 0.50, 0.05), (0.34, 0.03, 0.26), 6, (0.08, 0.3, 0.02), (0.78, 0.70, 0.54), 1.0)      # the roll
    return m




def weave(size=256):
    """Canvas: threads over and under, some thicker than others. Green: where it gives way first."""
    y, x = np.mgrid[:size, :size].astype(np.float32) / size
    r = np.random.default_rng(3)
    n = 32
    wx, wy = r.uniform(0.75, 1.0, n), r.uniform(0.75, 1.0, n)
    i, j = (x * n).astype(int) % n, (y * n).astype(int) % n
    a, b = np.abs((x * n) % 1 - 0.5) * 2, np.abs((y * n) % 1 - 0.5) * 2
    over = (i + j) % 2 == 0
    t = np.where(over, (1 - a ** 3) * wx[i], (1 - b ** 3) * wy[j])
    f = np.zeros((size, size))
    for k, w in ((4, 0.5), (9, 0.3), (23, 0.2)):        # noise that tiles
        g = r.random((k, k))
        g = np.pad(g, ((0, 1), (0, 1)), mode="wrap")
        u, v = x * k, y * k
        i0, j0 = u.astype(int), v.astype(int)
        fu, fv = (u - i0) ** 2 * (3 - 2 * (u - i0)), (v - j0) ** 2 * (3 - 2 * (v - j0))
        f += w * ((g[j0, i0] * (1 - fu) + g[j0, i0 + 1] * fu) * (1 - fv) + (g[j0 + 1, i0] * (1 - fu) + g[j0 + 1, i0 + 1] * fu) * fv)
    cv2.imwrite(OUT + "canvas.png", (np.dstack([np.zeros_like(t), np.clip(f * 0.8 + t * 0.2, 0, 1), np.clip(0.55 + 0.45 * t, 0, 1)]) * 255).astype(np.uint8))


def shard():
    """One long splinter, driven in: its blunt end hammered, small ones grown up round the wound. Points along +y, the wound at 0."""
    rng = np.random.default_rng(12)
    m = Mesh()
    for a, b, r in (((0.02, -0.34, 0.0), (0.0, 0.62, 0.05), 0.075), ((0.05, -0.2, 0.03), (0.17, 0.27, 0.10), 0.036), ((-0.05, -0.2, 0.02), (-0.15, 0.22, -0.05), 0.032), ((0.0, -0.2, -0.05), (0.03, 0.18, -0.15), 0.030)):
        v, t3, t = crystal(np.array(a), np.array(b), r, rng, 6)
        if r > 0.05:            # the head of it is flat: somebody hit it
            v = np.array(v, float)
            k = v[:, 1] > 0.52
            v[k, 1] = 0.52 + (v[k, 1] - 0.52) * 0.12
        c = crystal_colour(t, np.repeat(rng.random(len(t3)), 3), np.zeros(len(v)))
        m.add(v, t3, uv=np.stack([t, np.full(len(v), rng.random())], 1), colour=c * 0.8, sharp=True)
    return m


def crown_cloth(w=512, h=1024):
    v, u = np.mgrid[:h, :w].astype(np.float32)
    U, V_ = (u + 0.5) / w, (v + 0.5) / h
    p = np.stack([U.ravel() * 1.18, V_.ravel() * 2.3, np.zeros(w * h)], 1)
    n = noise(p, 4, 11).reshape(h, w)
    red = np.array([0.36, 0.035, 0.035]) * (0.75 + 0.55 * n)[..., None]
    weave = 0.92 + 0.08 * np.sin(u * 2.1) * np.sin(v * 2.1)
    red *= weave[..., None]
    im = np.zeros((h * 2, w * 2), np.uint8)
    q = lambda x, y: (int(x * w * 2), int(y * w * 2))
    base = [(0.22, 0.98), (0.17, 0.62), (0.34, 0.78), (0.42, 0.50), (0.50, 0.74), (0.58, 0.50), (0.66, 0.78), (0.83, 0.62), (0.78, 0.98)]
    cv2.fillPoly(im, [np.array([q(*b) for b in base], np.int32)], 255, cv2.LINE_AA)
    for x, y in ((0.17, 0.595), (0.42, 0.475), (0.58, 0.475), (0.83, 0.595)):
        cv2.circle(im, q(x, y), int(0.030 * w * 2), 255, -1, cv2.LINE_AA)
    cv2.rectangle(im, q(0.21, 1.03), q(0.79, 1.10), 255, -1, cv2.LINE_AA)
    for a, b in (((0.10, 1.12), (0.92, 0.48)), ((0.12, 1.16), (0.93, 0.53))):      # struck through
        cv2.line(im, q(*a), q(*b), 0, int(0.018 * w * 2), cv2.LINE_AA)
    k = cv2.resize(im, (w, h), interpolation=cv2.INTER_AREA).astype(np.float32)[..., None] / 255
    worn = step(0.30, 0.55, noise(p, 26, 12)).reshape(h, w)[..., None]
    gold = np.array([0.72, 0.50, 0.16]) * (0.7 + 0.5 * noise(p, 60, 13)).reshape(h, w)[..., None]
    c = red * (1 - k * worn) + gold * k * worn
    hem = np.maximum(step(0.955, 0.965, np.abs(U * 2 - 1)), step(0.020, 0.016, V_))[..., None]
    c = c * (1 - 0.35 * hem)
    c = mix(c, c * 0.35 + np.array([0.09, 0.07, 0.05]), np.clip(step(0.55, 1.0, V_ + 0.25 * n) + step(0.66, 0.8, noise(p, 3.1, 14)).reshape(h, w) * 0.6, 0, 1))
    cv2.imwrite(OUT + "crown_banner.png", (np.clip(c, 0, 1)[..., ::-1] ** (1 / 1.35) * 255).astype(np.uint8))


# ---------- Files ----------

def write(name, made, picture):
    obs = [m.object(n, mats) for n, m, mats in made]
    for o in obs:
        print("  %s: %d triangles" % (o.name, sum(len(p.vertices) - 2 for p in o.data.polygons)))
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT + name, export_format="GLB", use_selection=True, export_yup=True, export_materials="EXPORT", export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=True)
    print(name, os.path.getsize(OUT + name) // 1024, "KB")
    if not picture:
        return
    look = {"Canvas": (0.8, 0.75, 0.66), "Wood": (0.5, 0.42, 0.33), "Rope": (0.5, 0.42, 0.3), "Iron": (0.35, 0.33, 0.32), "Banner": (0.5, 0.06, 0.05), "Dark": (0.02, 0.02, 0.02), "Paper": (0.8, 0.72, 0.55), "Bark": (0.42, 0.38, 0.38), "Vein": (0.5, 0.2, 1.0), "Crystal": (1, 1, 1)}
    for m in bpy.data.materials:
        if m.name not in look:
            continue
        m.use_nodes = True
        nt = m.node_tree
        b = nt.nodes["Principled BSDF"]
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Color"
        mu = nt.nodes.new("ShaderNodeMix")
        mu.data_type, mu.blend_type = "RGBA", "MULTIPLY"
        mu.inputs[0].default_value = 1
        mu.inputs[6].default_value = (*look[m.name], 1)
        nt.links.new(vc.outputs[0], mu.inputs[7])
        nt.links.new(mu.outputs[2], b.inputs["Base Color"])
        b.inputs["Roughness"].default_value = 0.25 if m.name == "Crystal" else 0.9
        if m.name == "Banner":
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(OUT + "crown_banner.png")
            nt.links.new(t.outputs[0], mu.inputs[6])
        if m.name in ("Vein", "Crystal"):
            b.inputs["Emission Color"].default_value = (0.5, 0.2, 1.0, 1)
            b.inputs["Emission Strength"].default_value = 3.0 if m.name == "Vein" else 0.25
    x = 0.0
    for o in obs:
        w = max(q[0] for q in o.bound_box) - min(q[0] for q in o.bound_box)
        o.location.x = x - min(q[0] for q in o.bound_box)
        x += w + 0.5
    sc = bpy.context.scene
    wd = bpy.data.worlds.new("W")
    sc.world = wd
    wd.use_nodes = True
    wd.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.55, 0.62, 1)
    s = bpy.data.lights.new("S", "SUN")
    s.energy = 3.5
    s.angle = 0.05
    so = bpy.data.objects.new("S", s)
    so.rotation_euler = (0.85, 0.1, 0.6)
    sc.collection.objects.link(so)
    bpy.ops.mesh.primitive_plane_add(size=200)
    g = bpy.data.materials.new("G")
    g.use_nodes = True
    g.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.16, 0.19, 0.1, 1)
    bpy.context.object.data.materials.append(g)
    cam = bpy.data.cameras.new("C")
    cam.lens = 60
    c = bpy.data.objects.new("C", cam)
    c.location = (x * 0.5 - 0.5, -x * 1.55, 3.2)
    c.rotation_euler = (math.radians(86.5), 0, 0)
    sc.collection.objects.link(c)
    sc.camera = c
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 20
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = 1800, 760
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "JPEG"
    sc.render.filepath = "/tmp/" + name.replace(".glb", ".jpg")
    bpy.ops.render.render(write_still=True)


def main():
    want = [a for a in sys.argv[1:] if not a.startswith("-")] or ["blight", "muster"]
    pic = "--picture" in sys.argv
    os.makedirs(OUT, exist_ok=True)
    if "blight" in want:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        ground()
        C, T = ["Crystal"], ["Bark", "Vein", "Crystal"]
        write("blight.glb", [("ClusterS", cluster(1, 7, 0.24, 0.62), C), ("ClusterM", cluster(2, 13, 0.55, 1.45), C), ("ClusterL", cluster(3, 21, 1.05, 2.9), C), ("TreeA", tree(11, 7.2), T), ("TreeB", tree(23, 5.6), T), ("Shard", shard(), C)], pic)
    if "muster" in want:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        crown_cloth()
        weave()
        M = ["Canvas", "Wood", "Rope", "Iron", "Banner", "Dark", "Paper"]
        write("muster.glb", [("TentA", tent(3), M), ("TentB", tent(5, fallen=True), M), ("BannerPole", banner(4), M), ("Rack", rack(), M), ("Chest", chest(), M)], pic)


if __name__ == "__main__":
    main()
