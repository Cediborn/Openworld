"""Shared kit for large walk-in buildings modelled in Blender (the red fort, the white castle).

Geometry is written straight into per-chunk, per-material vertex lists (much
faster than thousands of bpy.ops primitives), then each chunk becomes one
Blender mesh with one material slot per material and is exported to one .glb.

Every solid piece can also record a box collider, and walkable surfaces record
floors; both are written in game coordinates to a JSON file next to the .glb,
so the game's colliders always match the model.

Axes: authored in Blender (Z up). The glTF exporter turns it Y-up, so a Blender
point (x, y, z) is the game's (x, z, -y). Blender -Y is the game's +Z (the
front). A yaw a about Blender Z is the same yaw about the game's Y; a tilt p
about the piece's own X (raising its +Y end) is the same pitch in the game.
"""
import bpy, math, os, json, random
import numpy as np
from mathutils import Vector

TEX = 512
MATS = {}
SCALE = {}      # material -> metres per texture tile (box projection)


# ====================================================================
# Textures (numpy, packed into the .glb)
# ====================================================================

def noise(n=TEX, octaves=5, seed=0, base=4):
    rs = np.random.RandomState(seed)
    out = np.zeros((n, n))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        k = base * 2 ** o
        if k > n:
            break
        g = rs.rand(k, k)
        g = np.kron(g, np.ones((n // k, n // k)))
        for ax in (0, 1):
            g = (g + np.roll(g, n // k // 2, ax)) * 0.5
        out += g * amp
        tot += amp
        amp *= 0.5
    return out / tot


def image(name, rgb):
    rgb = np.clip(rgb, 0, 1)
    n = rgb.shape[0]
    img = bpy.data.images.new(name, rgb.shape[1], n, alpha=False)
    px = np.ones((n, rgb.shape[1], 4), dtype=np.float32)
    px[..., :3] = rgb[::-1]          # Blender images start at the bottom row
    img.pixels.foreach_set(px.ravel())
    img.pack()
    return img


def ashlar(color, seed, courses=4, mortar=(0.8, 0.75, 0.68), mortar_w=0.012, var=0.12, worn=0.25, min_len=0.22, max_len=0.42):
    """Coursed ashlar: `courses` rows of blocks per tile, each block its own shade."""
    n = TEX
    rs = np.random.RandomState(seed)
    out = np.zeros((n, n, 3))
    col = np.array(color)
    ys = np.linspace(0, 1, courses + 1)
    grain = noise(seed=seed + 1, octaves=6)
    fine = noise(seed=seed + 2, octaves=4, base=32)
    y = np.arange(n) / n
    for c in range(courses):
        r0, r1 = int(ys[c] * n), int(ys[c + 1] * n)
        x = rs.rand() * 0.3
        edges = [0.0]
        while x < 1.0:
            edges.append(x)
            x += rs.uniform(min_len, max_len)
        edges.append(1.0)
        edges = sorted(set([0.0] + [e for e in edges if 0.0 < e < 1.0] + [1.0]))
        for k in range(len(edges) - 1):
            a0, a1 = int(edges[k] * n), int(edges[k + 1] * n)
            shade = 1.0 + rs.uniform(-var, var)
            tint = np.array([rs.uniform(-0.02, 0.02) for _ in range(3)])
            out[r0:r1, a0:a1] = col * shade + tint
        # mortar lines
        mw = max(1, int(mortar_w * n))
        out[r0:r0 + mw, :] = mortar
        for e in edges[1:-1]:
            a = int(e * n)
            out[r0:r1, a:a + mw] = mortar
    out *= (1.0 - worn * 0.5 + worn * grain)[..., None]
    out *= (0.94 + 0.12 * fine)[..., None]
    return out


def tex_red_sandstone():
    return image("red_sandstone", ashlar((0.60, 0.235, 0.14), 11, courses=5, mortar=(0.52, 0.27, 0.18), var=0.10))


def tex_red_plaster():
    a = noise(seed=21, octaves=6)
    b = noise(seed=22, octaves=4, base=32)
    base = np.array([0.66, 0.27, 0.16])
    return image("red_plaster", base * (0.88 + 0.16 * a + 0.06 * b)[..., None])


def tex_marble(seed=31, base=(0.93, 0.91, 0.87)):
    n = TEX
    y, x = np.mgrid[0:n, 0:n] / n
    t = noise(seed=seed, octaves=6)
    v = np.sin((x * 3 + y * 2 + t * 4.5) * math.pi * 2)
    vein = np.exp(-(v ** 2) * 18.0)
    out = np.array(base) * (0.97 + 0.04 * noise(seed=seed + 1, octaves=3)[..., None])
    out -= vein[..., None] * np.array([0.16, 0.16, 0.15])
    return out


def tex_white_marble():
    return image("white_marble", tex_marble())


def tex_inlay():
    """White marble floor with pietra-dura star-and-border inlay."""
    n = TEX
    out = tex_marble(41)
    y, x = np.mgrid[0:n, 0:n] / n
    cx, cy = x - 0.5, y - 0.5
    r = np.hypot(cx, cy)
    a = np.arctan2(cy, cx)
    star = r < 0.22 + 0.08 * np.cos(a * 8)
    ring = (r > 0.3) & (r < 0.33)
    border = (np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) < 0.035)
    out[star] = out[star] * 0.2 + np.array([0.55, 0.12, 0.10]) * 0.8
    inner = r < 0.12 + 0.04 * np.cos(a * 8 + math.pi / 8)
    out[inner] = np.array([0.15, 0.35, 0.30])
    out[ring] = np.array([0.22, 0.24, 0.45])
    out[border] = np.array([0.18, 0.12, 0.10])
    return image("inlay_marble", out)


def tex_paving(name, color, seed, size=4):
    n = TEX
    rs = np.random.RandomState(seed)
    out = np.zeros((n, n, 3))
    cell = n // size
    for j in range(size):
        for i in range(size):
            out[j * cell:(j + 1) * cell, i * cell:(i + 1) * cell] = np.array(color) * (1 + rs.uniform(-0.1, 0.1))
    gap = max(2, n // 160)
    for k in range(size):
        out[k * cell:k * cell + gap, :] *= 0.6
        out[:, k * cell:k * cell + gap] *= 0.6
    out *= (0.85 + 0.25 * noise(seed=seed + 1, octaves=6))[..., None]
    return image(name, out)


def tex_grass():
    a = noise(seed=51, octaves=6, base=8)
    b = noise(seed=52, octaves=3, base=64)
    base = np.array([0.20, 0.36, 0.10])
    return image("lawn", base * (0.7 + 0.5 * a + 0.2 * b)[..., None])


def tex_hedge():
    a = noise(seed=55, octaves=5, base=16)
    base = np.array([0.10, 0.25, 0.08])
    return image("hedge", base * (0.55 + 0.8 * a)[..., None])


def tex_water():
    a = noise(seed=61, octaves=4, base=8)
    base = np.array([0.10, 0.30, 0.34])
    return image("water", base * (0.85 + 0.3 * a)[..., None])


def tex_carpet(name, field, border, accent, seed):
    """A Persian carpet: medallion field, floral scatter, border bands. Maps once over the rug (uv 0..1)."""
    n = TEX
    y, x = np.mgrid[0:n, 0:n] / n
    out = np.tile(np.array(field, dtype=float), (n, n, 1))
    cx, cy = (x - 0.5) * 1.6, (y - 0.5)
    r = np.hypot(cx, cy)
    a = np.arctan2(cy, cx)
    med = r < 0.22 + 0.05 * np.cos(a * 12)
    out[med] = accent
    out[r < 0.12 + 0.03 * np.cos(a * 8)] = border
    out[r < 0.05] = (0.9, 0.82, 0.55)
    # scattered flowers
    fx, fy = (x * 10) % 1.0 - 0.5, (y * 7) % 1.0 - 0.5
    fl = (np.hypot(fx, fy) < 0.12) & ~med
    out[fl] = np.array(accent) * 0.8 + 0.1
    d = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
    out[d < 0.1] = border
    band = (d > 0.03) & (d < 0.07)
    wave = (np.sin((x + y) * 60) > 0)
    out[band & wave] = accent
    out[(d > 0.085) & (d < 0.1)] = (0.9, 0.8, 0.5)
    out *= (0.85 + 0.2 * noise(seed=seed, octaves=3, base=64))[..., None]
    return image(name, out)


def tex_wood(name, color, seed, planks=0):
    n = TEX
    rs = np.random.RandomState(seed)
    grain = np.tile(rs.rand(n), (n, 1)).T
    for k in (1, 2, 4):
        grain = (grain + np.roll(grain, k, 0)) * 0.5
    a = noise(seed=seed + 1, octaves=4)
    v = 0.72 + 0.35 * grain + 0.15 * (a - 0.5)
    out = np.array(color) * v[..., None]
    if planks:
        w = n // planks
        for k in range(planks):
            out[:, k * w:(k * w + max(2, n // 200))] *= 0.45
            out[:, k * w:(k + 1) * w] *= 1 + rs.uniform(-0.1, 0.1)
    return image(name, out)


def tex_fabric(name, color, seed, stripe=None):
    n = TEX
    y, x = np.mgrid[0:n, 0:n] / n
    weave = 0.92 + 0.08 * (np.sin(x * n * 0.8) * np.sin(y * n * 0.8))
    out = np.array(color) * weave[..., None]
    if stripe is not None:
        s = (np.sin(x * math.pi * 16) > 0.6)
        out[s] = stripe
    out *= (0.9 + 0.15 * noise(seed=seed, octaves=3))[..., None]
    return image(name, out)


def tex_tapestry(name, field, fig, seed):
    """A woven hanging: a field with a tree-of-life / heraldic lattice and a border."""
    n = TEX
    y, x = np.mgrid[0:n, 0:n] / n
    out = np.tile(np.array(field, dtype=float), (n, n, 1))
    lat = (np.abs(((x * 4) % 1) - 0.5) + np.abs(((y * 6) % 1) - 0.5)) < 0.18
    out[lat] = fig
    dot = np.hypot(((x * 4 + 0.5) % 1) - 0.5, ((y * 6 + 0.5) % 1) - 0.5) < 0.08
    out[dot] = (0.85, 0.7, 0.3)
    d = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y))
    out[d < 0.06] = (0.82, 0.66, 0.28)
    out[(d > 0.06) & (d < 0.08)] = (0.1, 0.08, 0.06)
    out *= (0.85 + 0.2 * noise(seed=seed, octaves=3, base=64))[..., None]
    return image(name, out)


def tex_slate():
    n = TEX
    out = np.zeros((n, n, 3))
    rows = 8
    rs = np.random.RandomState(71)
    for r in range(rows):
        r0, r1 = r * n // rows, (r + 1) * n // rows
        off = (r % 2) * n // 12
        for c in range(7):
            a0 = (c * n // 6 + off) % n
            out[r0:r1, a0:min(n, a0 + n // 6)] = np.array([0.24, 0.26, 0.29]) * (1 + rs.uniform(-0.12, 0.12))
        out[r1 - 3:r1, :] *= 0.5
    out *= (0.85 + 0.25 * noise(seed=72, octaves=5))[..., None]
    return image("slate", out)


def tex_books():
    n = TEX
    rs = np.random.RandomState(81)
    out = np.zeros((n, n, 3))
    shelves = 4
    for s in range(shelves):
        r0, r1 = s * n // shelves, (s + 1) * n // shelves
        x = 0
        while x < n:
            w = rs.randint(8, 22)
            c = np.array([rs.uniform(0.2, 0.6), rs.uniform(0.08, 0.35), rs.uniform(0.05, 0.3)])
            top = r0 + rs.randint(10, 30)
            out[top:r1 - 6, x:x + w - 1] = c
            out[top + 12:top + 16, x:x + w - 1] = (0.75, 0.6, 0.3)
            x += w
        out[r1 - 6:r1, :] = (0.3, 0.18, 0.1)
        out[r0:r0 + 10, :] = np.maximum(out[r0:r0 + 10, :], 0.0) * 0 + (0.08, 0.05, 0.03)
    return image("books", out)


def tex_glass():
    """Stained glass: lead lattice over coloured panes."""
    n = TEX
    rs = np.random.RandomState(91)
    out = np.zeros((n, n, 3))
    cells = 8
    pal = [(0.7, 0.1, 0.1), (0.1, 0.2, 0.7), (0.8, 0.65, 0.15), (0.1, 0.5, 0.2), (0.45, 0.1, 0.55)]
    for j in range(cells):
        for i in range(cells):
            out[j * n // cells:(j + 1) * n // cells, i * n // cells:(i + 1) * n // cells] = pal[rs.randint(len(pal))]
    for k in range(cells):
        out[k * n // cells:k * n // cells + 4, :] = 0.05
        out[:, k * n // cells:k * n // cells + 4] = 0.05
    return image("stained_glass", out)


def tex_ribs(name, color, rib, n_ribs=16):
    """Dome skin: vertical ribs (u runs round the dome)."""
    n = TEX
    y, x = np.mgrid[0:n, 0:n] / n
    out = np.array(color) * (0.9 + 0.15 * noise(seed=101, octaves=5))[..., None]
    ribm = (np.abs(((x * n_ribs) % 1) - 0.5) > 0.44)
    out[ribm] = rib
    return image(name, out)


# ====================================================================
# Materials
# ====================================================================

def mat(name, img=None, color=(1, 1, 1), rough=0.9, emit=None, strength=4.0, double=False, metal=0.0, scale=2.0, alpha=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if img is not None:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    if emit is not None:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1)
        bsdf.inputs["Emission Strength"].default_value = strength
    m.use_backface_culling = not double
    MATS[name] = m
    SCALE[name] = scale
    return m


# ====================================================================
# Geometry buffers
# ====================================================================

class Chunk:
    def __init__(self, name):
        self.name = name
        self.parts = {}    # material -> [verts, faces, uvs, smooth]

    def buf(self, material):
        if material not in self.parts:
            self.parts[material] = [[], [], [], []]
        return self.parts[material]


def _norm(a, b, c):
    e1 = Vector(b) - Vector(a)
    e2 = Vector(c) - Vector(a)
    return e1.cross(e2)


class Site:
    """One building complex: chunks of geometry plus colliders, floors and lights (game coordinates)."""

    def __init__(self, name):
        self.name = name
        self.chunks = {}
        self.cur = None
        self.colliders = []    # {"c": [x,y,z], "s": [sx,sy,sz], "r": [pitch, yaw]}
        self.floors = []       # {"c": [x,z], "s": [w,d], "yaw", "y"}
        self.lights = []       # [x, y, z, range]
        self.spots = {}        # name -> [x, y, z] (game)
        self.rooms = []        # {"name", "c": [x,y,z], "floor"}
        self.tris = 0

    # ---------- chunks ----------
    def chunk(self, name):
        if name not in self.chunks:
            self.chunks[name] = Chunk(name)
        self.cur = self.chunks[name]
        return self.cur

    # ---------- game records ----------
    @staticmethod
    def g(p):
        return [round(p[0], 3), round(p[2], 3), round(-p[1], 3)]

    def collide(self, c, s, yaw=0.0, tilt=0.0):
        self.colliders.append({"c": self.g(c), "s": [round(s[0], 3), round(s[2], 3), round(s[1], 3)], "r": [round(tilt, 4), round(yaw, 4)]})

    def floor(self, cx, cy, w, d, z, yaw=0.0):
        self.floors.append({"c": [round(cx, 3), round(-cy, 3)], "s": [round(w, 3), round(d, 3)], "yaw": round(yaw, 4), "y": round(z, 3)})

    def light(self, p, rng=12.0):
        self.lights.append(self.g(p) + [rng])

    def spot(self, name, p):
        self.spots[name] = self.g(p)

    def room(self, name, p, level=0):
        self.rooms.append({"name": name, "c": self.g(p), "level": level})

    # ---------- raw faces ----------
    def face(self, material, pts, hint=None, smooth=False, uvs=None):
        """One polygon (3+ points, world coords). hint: an outward direction; the winding is flipped to face it."""
        if hint is not None and len(pts) >= 3:
            n = _norm(pts[0], pts[1], pts[2])
            if n.length < 1e-9 and len(pts) > 3:
                n = _norm(pts[0], pts[2], pts[3])
            if n.dot(Vector(hint)) < 0:
                pts = list(reversed(pts))
                if uvs is not None:
                    uvs = list(reversed(uvs))
        b = self.cur.buf(material)
        base = len(b[0])
        b[0].extend([tuple(p) for p in pts])
        b[1].append(tuple(range(base, base + len(pts))))
        if uvs is None:
            n = _norm(pts[0], pts[1], pts[2])
            if n.length < 1e-9 and len(pts) > 3:
                n = _norm(pts[0], pts[2], pts[3])
            ax = max(range(3), key=lambda i: abs(n[i]))
            s = SCALE.get(material, 2.0)
            uvs = []
            for p in pts:
                u, v = [(p[1], p[2]), (p[0], p[2]), (p[0], p[1])][ax]
                if ax == 0 and n[0] < 0:
                    u = -u
                if ax == 1 and n[1] > 0:
                    u = -u
                uvs.append((u / s, v / s))
        b[2].append(uvs)
        b[3].append(smooth)
        self.tris += len(pts) - 2

    # ---------- primitives ----------
    def box(self, material, c, s, yaw=0.0, tilt=0.0, collide=True, faces="all", uv01=False):
        """Box centred at c (Blender), size s, turned yaw about Z after tilting tilt about its own X."""
        hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
        cy_, sy_ = math.cos(yaw), math.sin(yaw)
        ct, st = math.cos(tilt), math.sin(tilt)

        def P(x, y, z):
            # tilt about X, then yaw about Z
            y2, z2 = y * ct - z * st, y * st + z * ct
            return (c[0] + x * cy_ - y2 * sy_, c[1] + x * sy_ + y2 * cy_, c[2] + z2)

        V = [P(sx * hx, sy * hy, sz * hz) for sz in (-1, 1) for sy in (-1, 1) for sx in (-1, 1)]
        F = {"-x": (0, 4, 6, 2), "+x": (1, 3, 7, 5), "-y": (0, 1, 5, 4), "+y": (2, 6, 7, 3), "-z": (0, 2, 3, 1), "+z": (4, 5, 7, 6)}
        for k, f in F.items():
            if faces != "all" and k not in faces:
                continue
            uvs = None
            if uv01:
                uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
            self.face(material, [V[i] for i in f], uvs=uvs)
        if collide:
            self.collide(c, s, yaw, tilt)

    def seg(self, material, a, b, z0, z1, t, collide=True):
        """A straight wall piece from 2D point a to b, thickness t, from z0 to z1."""
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy)
        if L < 1e-4 or z1 - z0 < 1e-4:
            return
        yaw = math.atan2(dy, dx)
        self.box(material, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (z0 + z1) / 2), (L, t, z1 - z0), yaw, collide=collide)

    def lathe(self, material, profile, c=(0, 0, 0), segs=16, smooth=True, inward=False, uvscale=None, phase=0.0, uround=None):
        """Surface of revolution about a vertical axis through c. profile: [(r, z)] bottom to top (z relative to c)."""
        s = uvscale or SCALE.get(material, 2.0)
        rings = []
        for (r, z) in profile:
            rings.append([(c[0] + r * math.cos(2 * math.pi * j / segs + phase), c[1] + r * math.sin(2 * math.pi * j / segs + phase), c[2] + z) for j in range(segs + 1)])
        # arc length for v
        vs = [0.0]
        for i in range(1, len(profile)):
            vs.append(vs[-1] + math.hypot(profile[i][0] - profile[i - 1][0], profile[i][1] - profile[i - 1][1]))
        for i in range(len(profile) - 1):
            r0, r1 = profile[i][0], profile[i + 1][0]
            for j in range(segs):
                a, b2, cc, d = rings[i][j], rings[i][j + 1], rings[i + 1][j + 1], rings[i + 1][j]
                u0, u1 = j / segs, (j + 1) / segs
                ua = [(u0 * 16 / max(1, segs / 16), vs[i] / s), (u1 * 16 / max(1, segs / 16), vs[i] / s),
                      (u1 * 16 / max(1, segs / 16), vs[i + 1] / s), (u0 * 16 / max(1, segs / 16), vs[i + 1] / s)]
                ua = [(u * max(1.0, (r0 + r1)) / 4.0 * 2.0, v) for (u, v) in ua]
                if uround is not None:   # tiles once (or uround times) round the whole ring
                    ua = [(u0 * uround, ua[0][1]), (u1 * uround, ua[1][1]), (u1 * uround, ua[2][1]), (u0 * uround, ua[3][1])]
                pts = [a, b2, cc, d]
                if r1 < 1e-6:
                    pts, ua = [a, b2, cc], ua[:3]
                elif r0 < 1e-6:
                    pts, ua = [a, cc, d], [ua[0], ua[2], ua[3]]
                if inward:
                    pts, ua = list(reversed(pts)), list(reversed(ua))
                if not smooth and uround is None:
                    ua = None      # flat sides: box projection keeps the stone courses level
                self.face(material, pts, smooth=smooth, uvs=ua)

    def tube(self, material, a, b, r, segs=8, smooth=True, caps=False):
        """A round rod from point a to point b."""
        a, b = Vector(a), Vector(b)
        d = b - a
        if d.length < 1e-6:
            return
        w = d.normalized()
        u = w.cross(Vector((0, 0, 1)) if abs(w.z) < 0.9 else Vector((1, 0, 0))).normalized()
        v = w.cross(u)
        ring = lambda p: [p + (u * math.cos(2 * math.pi * j / segs) + v * math.sin(2 * math.pi * j / segs)) * r for j in range(segs + 1)]
        ra, rb = ring(a), ring(b)
        L = d.length / SCALE.get(material, 2.0)
        for j in range(segs):
            mid = (ra[j] + ra[j + 1]) / 2 - a
            self.face(material, [ra[j], ra[j + 1], rb[j + 1], rb[j]], hint=mid, smooth=smooth,
                      uvs=[(j / segs, 0), ((j + 1) / segs, 0), ((j + 1) / segs, L), (j / segs, L)])
        if caps:
            self.face(material, ra[:segs], hint=-w)
            self.face(material, rb[:segs], hint=w)

    def disc(self, material, c, r, segs=16, up=True):
        pts = [(c[0] + r * math.cos(2 * math.pi * j / segs), c[1] + r * math.sin(2 * math.pi * j / segs), c[2]) for j in range(segs)]
        self.face(material, pts, hint=(0, 0, 1 if up else -1))

    def prism(self, material, c, r, z0, z1, n=8, caps=True, collide=False, phase=None):
        """An n-sided upright prism (flat sides)."""
        ph = math.pi / n if phase is None else phase
        self.lathe(material, [(r, z0), (r, z1)], (c[0], c[1], 0), segs=n, smooth=False, phase=ph)
        if caps:
            pts = [(c[0] + r * math.cos(2 * math.pi * j / n + ph), c[1] + r * math.sin(2 * math.pi * j / n + ph), z1) for j in range(n)]
            self.face(material, pts, hint=(0, 0, 1))
            pts = [(c[0] + r * math.cos(2 * math.pi * j / n + ph), c[1] + r * math.sin(2 * math.pi * j / n + ph), z0) for j in range(n)]
            self.face(material, pts, hint=(0, 0, -1))
        if collide:
            self.collide((c[0], c[1], (z0 + z1) / 2), (r * 1.8, r * 1.8, z1 - z0))

    def ring_wall(self, material, c, r_in, r_out, z0, z1, segs=24, gaps=(), collide=True, cseg=12):
        """A round wall (tower shell) between r_in and r_out; gaps: [(angle_deg, width_m)] doorways (full height z0..z0+2.6)."""
        def in_gap(a_deg, r):
            for (g, w) in gaps:
                d = (a_deg - g + 180) % 360 - 180
                if abs(math.radians(d)) * r < w / 2:
                    return True
            return False
        for j in range(segs):
            a0, a1 = 360.0 * j / segs, 360.0 * (j + 1) / segs
            am = (a0 + a1) / 2
            gap = in_gap(am, r_out)
            pts_o = [(c[0] + r_out * math.cos(math.radians(a)), c[1] + r_out * math.sin(math.radians(a))) for a in (a0, a1)]
            pts_i = [(c[0] + r_in * math.cos(math.radians(a)), c[1] + r_in * math.sin(math.radians(a))) for a in (a0, a1)]
            zb = z0 + 2.7 if gap else z0
            o = Vector((math.cos(math.radians(am)), math.sin(math.radians(am)), 0))
            self.face(material, [(*pts_o[0], zb), (*pts_o[1], zb), (*pts_o[1], z1), (*pts_o[0], z1)], hint=o)
            self.face(material, [(*pts_i[0], zb), (*pts_i[1], zb), (*pts_i[1], z1), (*pts_i[0], z1)], hint=-o)
            self.face(material, [(*pts_o[0], z1), (*pts_o[1], z1), (*pts_i[1], z1), (*pts_i[0], z1)], hint=(0, 0, 1))
            if gap:
                self.face(material, [(*pts_o[0], zb), (*pts_o[1], zb), (*pts_i[1], zb), (*pts_i[0], zb)], hint=(0, 0, -1))
            else:
                self.face(material, [(*pts_o[0], z0), (*pts_o[1], z0), (*pts_i[1], z0), (*pts_i[0], z0)], hint=(0, 0, -1))
        if collide:
            n = cseg
            for j in range(n):
                am = 360.0 * (j + 0.5) / n
                rm = (r_in + r_out) / 2
                chord = 2 * r_out * math.sin(math.pi / n) + 0.1
                cc = (c[0] + rm * math.cos(math.radians(am)), c[1] + rm * math.sin(math.radians(am)))
                if in_gap(am, r_out) or in_gap(am - 180.0 / n * 0.8, r_out) or in_gap(am + 180.0 / n * 0.8, r_out):
                    self.collide((cc[0], cc[1], (z0 + 2.7 + z1) / 2), (chord, r_out - r_in, z1 - z0 - 2.7), math.radians(am) + math.pi / 2)
                else:
                    self.collide((cc[0], cc[1], (z0 + z1) / 2), (chord, r_out - r_in, z1 - z0), math.radians(am) + math.pi / 2)

    def arch_panel(self, material, a, yaw, w, t, zs, zt, kind="pointed", n=10):
        """The spandrel over an opening: wall from the springing zs up to zt with an arch cut out.
        a: centre of the opening (2D, at wall mid-thickness), yaw: wall direction."""
        cx, sx = math.cos(yaw), math.sin(yaw)
        nx, ny = -sx, cx
        hw = w / 2
        rise = min(hw * (1.25 if kind == "pointed" else 1.0), zt - zs - 0.05)
        pts = []
        for i in range(n + 1):
            u = -hw + w * i / n
            f = abs(u) / hw
            if kind == "pointed":
                h = rise * math.sqrt(max(0.0, 1 - f ** 1.6)) * (1 - 0.15 * f)
            elif kind == "cusped":
                h = rise * math.sqrt(max(0.0, 1 - f * f)) + 0.08 * hw * abs(math.sin(f * math.pi * 2.5)) * (1 - f)
                h = min(h, zt - zs - 0.05)
            elif kind == "flat":
                h = 0.0
            else:
                h = rise * math.sqrt(max(0.0, 1 - f * f))
            pts.append((u, zs + h))

        def W(u, v, z):
            return (a[0] + u * cx + v * nx, a[1] + u * sx + v * ny, z)
        for side in (-1, 1):
            v = side * t / 2
            for i in range(n):
                (u0, z0), (u1, z1) = pts[i], pts[i + 1]
                self.face(material, [W(u0, v, z0), W(u1, v, z1), W(u1, v, zt), W(u0, v, zt)], hint=(nx * side, ny * side, 0))
            # soffit
        for i in range(n):
            (u0, z0), (u1, z1) = pts[i], pts[i + 1]
            self.face(material, [W(u0, -t / 2, z0), W(u1, -t / 2, z1), W(u1, t / 2, z1), W(u0, t / 2, z0)], hint=(0, 0, -1))

    def wall(self, material, a, b, z0, z1, t, openings=(), collide=True, arch="pointed", trim=None):
        """A wall from a to b with openings: dicts {at (m from a to the centre), w, h (opening height), sill (0 = door),
        arch (kind), block (collider fills a window), head (how high the way through is under the arch: from h, where
        the arch springs, unless this says higher)}."""
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy)
        ux, uy = dx / L, dy / L
        yaw = math.atan2(dy, dx)
        P = lambda d: (a[0] + ux * d, a[1] + uy * d)
        ops = sorted(openings, key=lambda o: o["at"])
        x = 0.0
        for o in ops:
            l, r = o["at"] - o["w"] / 2, o["at"] + o["w"] / 2
            self.seg(material, P(x), P(l), z0, z1, t, collide)
            sill = o.get("sill", 0.0)
            top = z0 + sill + o["h"]
            if sill > 0:
                self.seg(material, P(l), P(r), z0, z0 + sill, t, collide)
            kind = o.get("arch", arch)
            if top < z1:
                self.arch_panel(material, P(o["at"]), yaw, o["w"], t, top, z1, kind)
                if collide:
                    low = max(top, z0 + o.get("head", 0.0))
                    self.collide((*P(o["at"]), (low + z1) / 2), (o["w"], t, z1 - low), yaw)
            if collide and sill > 0 and o.get("block", True):
                self.collide((*P(o["at"]), z0 + sill + o["h"] / 2), (o["w"], t * 0.5, o["h"]), yaw)
            # reveal faces (jambs) are covered by the neighbouring segments' ends
            if trim:
                # a frame round the opening on both faces
                for side in (-1, 1):
                    off = side * (t / 2 + 0.03)
                    nx, ny = -uy * off, ux * off
                    for (pa, pb) in ((l - 0.12, l), (r, r + 0.12)):
                        pc = P((pa + pb) / 2)
                        self.box(trim, (pc[0] + nx, pc[1] + ny, z0 + sill + o["h"] / 2 + 0.1), (0.12, 0.06, o["h"] + 0.2), yaw, collide=False)
            x = r
        self.seg(material, P(x), P(L), z0, z1, t, collide)

    def slab(self, material, x0, y0, x1, y1, z, th=0.3, holes=(), collide=True, floor=True, under=None):
        """A horizontal slab (floor/roof) top at z; holes: [(x0,y0,x1,y1)] cut out (stair wells)."""
        rects = [(x0, y0, x1, y1)]
        for h in holes:
            out = []
            for (a0, b0, a1, b1) in rects:
                hx0, hy0, hx1, hy1 = max(h[0], a0), max(h[1], b0), min(h[2], a1), min(h[3], b1)
                if hx0 >= hx1 or hy0 >= hy1:
                    out.append((a0, b0, a1, b1))
                    continue
                if hy0 > b0:
                    out.append((a0, b0, a1, hy0))
                if hy1 < b1:
                    out.append((a0, hy1, a1, b1))
                if hx0 > a0:
                    out.append((a0, hy0, hx0, hy1))
                if hx1 < a1:
                    out.append((hx1, hy0, a1, hy1))
            rects = out
        for (a0, b0, a1, b1) in rects:
            if a1 - a0 < 1e-3 or b1 - b0 < 1e-3:
                continue
            c = ((a0 + a1) / 2, (b0 + b1) / 2, z - th / 2)
            self.box(material, c, (a1 - a0, b1 - b0, th), collide=collide, faces="all" if under is None else ["+z", "-x", "+x", "-y", "+y"])
            if floor:
                self.floor(c[0], c[1], a1 - a0, b1 - b0, z)
        if under:
            for (a0, b0, a1, b1) in rects:
                self.face(under, [(a0, b0, z - th - 0.002), (a1, b0, z - th - 0.002), (a1, b1, z - th - 0.002), (a0, b1, z - th - 0.002)], hint=(0, 0, -1))

    def stairs(self, material, x, y, yaw, width, z0, z1, run=None, collide=True, side_mat=None):
        """A straight flight starting at (x, y) going in direction yaw, rising z0 -> z1. Steps are visual; the collider is a ramp."""
        rise = z1 - z0
        n = max(2, int(round(rise / 0.2)))
        h = rise / n
        run = run if run is not None else rise / math.tan(math.radians(34))
        d = run / n
        ux, uy = math.cos(yaw), math.sin(yaw)
        for i in range(n):
            cz = z0 + h * (i + 0.5)
            dist = d * (i + 0.5)
            # solid steps down to z0 so the flight looks built
            top = z0 + h * (i + 1)
            self.box(material, (x + ux * dist, y + uy * dist, (z0 - 0.15 + top) / 2), (d, width, top - z0 + 0.15), yaw + 0.0, collide=False, faces=["+z", "-x", "+y", "-y"])
        if collide:
            L = math.hypot(run, rise)
            p = math.atan2(rise, run)
            th = 0.4
            ext = 0.3      # the ramp runs on below its foot (into the ground), never past its top
            mx, my, mz = x + ux * (run / 2 - ext / 2 * math.cos(p)), y + uy * (run / 2 - ext / 2 * math.cos(p)), z0 + rise / 2 - ext / 2 * math.sin(p)
            # move down by half the thickness along the ramp's normal
            mx += ux * math.sin(p) * th / 2
            my += uy * math.sin(p) * th / 2
            mz -= math.cos(p) * th / 2
            # our box's long axis is its local Y after yaw-90: use yaw - pi/2 so local +Y points along the flight
            self.collide((mx, my, mz), (width, L + ext, th), yaw - math.pi / 2, p)
        return (x + ux * run, y + uy * run)

    def merlons(self, material, a, b, z, t, w=0.7, gap=0.55, h=0.9, cap=None):
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy)
        n = max(1, int(L / (w + gap)))
        step = L / n
        yaw = math.atan2(dy, dx)
        for i in range(n):
            d = step * (i + 0.5)
            c = (a[0] + dx / L * d, a[1] + dy / L * d)
            self.box(material, (c[0], c[1], z + h / 2), (w, t, h), yaw, collide=False)
            if cap:
                self.box(cap, (c[0], c[1], z + h + 0.06), (w + 0.08, t + 0.08, 0.12), yaw, collide=False)
        # one parapet collider so nobody falls through the gaps
        self.collide(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z + 0.6), (L, t, 1.2), yaw)

    def rail(self, a, b, z, h=1.1, t=0.3):
        """An invisible guard rail (collider only)."""
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy)
        self.collide(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, z + h / 2), (L, t, h), math.atan2(dy, dx))


# ====================================================================
# Output
# ====================================================================

def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    for me in list(bpy.data.meshes):
        bpy.data.meshes.remove(me)


def build_objects(site):
    obs = []
    for name, ch in site.chunks.items():
        verts, faces, uvs, smooth, mids = [], [], [], [], []
        mats = list(ch.parts.keys())
        for mi, m in enumerate(mats):
            v, f, u, s = ch.parts[m]
            base = len(verts)
            verts.extend(v)
            for k, face in enumerate(f):
                faces.append(tuple(i + base for i in face))
                uvs.append(u[k])
                smooth.append(s[k])
                mids.append(mi)
        if not faces:
            continue
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], faces)
        for m in mats:
            me.materials.append(MATS[m])
        uvl = me.uv_layers.new(name="UVMap")
        li = 0
        for pi, poly in enumerate(me.polygons):
            poly.material_index = mids[pi]
            poly.use_smooth = smooth[pi]
            for k, loop in enumerate(poly.loop_indices):
                uvl.data[loop].uv = uvs[pi][k]
        me.validate(clean_customdata=False)
        me.update()
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        obs.append(ob)
    return obs


def weld_smooth(ob):
    """Joins the points of the faces that are meant to look round (each face is written with points of its own)."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    round_ = {v for f in bm.faces if f.smooth for v in f.verts}
    bmesh.ops.remove_doubles(bm, verts=list(round_), dist=1e-4)
    bm.to_mesh(ob.data)
    bm.free()


def export(site, glb_path, json_path, extra=None, weld=False, after=None):
    """after: something to do to the finished objects first (their list), such as shading them."""
    clear()
    obs = build_objects(site)
    if after:
        after(obs)
    if weld:
        for ob in obs:
            weld_smooth(ob)
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    os.makedirs(os.path.dirname(glb_path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=True, export_apply=True,
        export_yup=True, export_image_format="JPEG", export_jpeg_quality=88, export_animations=False, export_lights=False, export_cameras=False,
        **({"export_vertex_color": "ACTIVE"} if after else {}))
    data = {"_comment": "Written by tools/blender/%s.py with the .glb beside it. Game coordinates relative to the site's origin (its root): colliders c centre, s size, r [pitch, yaw]; floors c [x, z], s [w, d], yaw, y; lights [x, y, z, range]." % site.name,
            "colliders": site.colliders, "floors": site.floors, "lights": site.lights, "spots": site.spots, "rooms": site.rooms}
    if extra:
        data.update(extra)
    os.makedirs(os.path.dirname(json_path), exist_ok=True)
    with open(json_path, "w") as f:
        json.dump(data, f, separators=(",", ":"))
    print("wrote %s: %d tris, %d chunks, %.0f KB; %d colliders, %d floors, %d lights" % (glb_path, site.tris, len(obs), os.path.getsize(glb_path) / 1024,
          len(site.colliders), len(site.floors), len(site.lights)))
    return obs
