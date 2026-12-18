"""The hero's sword, a plain arming sword for guards and bandits, and the
hero's scabbard, modelled in Blender and written as .glb files to
assets/weapons/.

The hero's blade keeps NAMAROTH's red: a crimson-filled fuller down the
middle of polished steel (not a glowing blade), garnets in the guard and the
pommel, and a crimson leather grip bound with gilt wire. The edges are
ground (a diamond section with a bevel and a fuller), the guard curves
towards the blade and ends in knobs, the pommel is a faceted wheel.

Godot's sword node points its blade along +Y with the grip at the origin
(ExplorerBody._sword_mesh): Blender +Z becomes Godot +Y on export, so the
blade is built along +Z, its width along X and its thickness along Y.
Guard at z = 0.10, blade from 0.11 to the tip at 0.80, grip from -0.045 to
0.09, pommel at -0.065 (the hit line, ExplorerBody.blade_segment, runs from
0.15 to 0.80 and is unchanged).

Material names matter: ExplorerBody lights "Accent" and "Gem" when a weapon
glows (Frostbite, Cinder Edge...), never the steel.

Run: python3 game/tools/blender/sword.py   (from the repo root, Python with bpy)
"""
import math
import os
import bpy
import bmesh

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "weapons")


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def mat(name, color, metal, rough, emission=None):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    return m


SMOOTH = ("Grip", "Wire", "Guard", "PommelGems", "GuardGems", "Scabbard", "Locket", "Chape")


def obj_from(bm, name, mats):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    for m in mats:
        o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = name in SMOOTH     # the blade keeps its crisp ground edges
    return o


def uv_box(o, scale=8.0):
    """Simple projected UVs (cube projection) so the meshes carry UVs for any later texture."""
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.cube_project(cube_size=1.0 / scale)
    bpy.ops.object.mode_set(mode="OBJECT")
    o.select_set(False)


def blade(fuller=True, length=0.69, base=0.11, w0=0.026, th=0.0046):
    """Diamond section with a bevelled edge and (optionally) a fuller; tapers to a point."""
    bm = bmesh.new()
    rings = []
    n = 28
    for k in range(n + 1):
        t = k / n
        z = base + t * length
        if t < 0.8:
            w = w0 * (1.0 - 0.16 * t) * (1.0 + 0.06 * math.sin(t * math.pi))   # a slight leaf swell
        else:
            u = (t - 0.8) / 0.2
            w = w0 * 0.86 * (1.0 - u ** 1.6)
        w = max(w, 0.0004)
        thick = th * (1.0 - 0.55 * t)
        f_on = fuller and t < 0.72
        fd = thick * (0.35 if f_on else 1.0)        # fuller floor
        fw = w * (0.22 if f_on else 0.0001)
        # Across the face, edge to edge (top side y >= 0), then back along the bottom.
        xs = [-w, -w * 0.58, -fw, 0.0, fw, w * 0.58, w]
        ys = [0.0, thick, thick, fd, thick, thick, 0.0]
        top = [bm.verts.new((x, y, z)) for x, y in zip(xs, ys)]
        bot = [bm.verts.new((x, -y, z)) for x, y in zip(xs[1:-1], ys[1:-1])]
        rings.append((top, bot))
    tip = bm.verts.new((0.0, 0.0, base + length + 0.004))
    for k in range(n):
        (t0, b0), (t1, b1) = rings[k], rings[k + 1]
        for i in range(6):
            f = bm.faces.new((t0[i], t0[i + 1], t1[i + 1], t1[i]))
            f.material_index = 1 if (fuller and i in (2, 3) and k < n * 0.72) else 0
        # bottom: edge t[0] -> b[0..4] -> edge t[6]
        loop0 = [t0[0]] + b0 + [t0[6]]
        loop1 = [t1[0]] + b1 + [t1[6]]
        for i in range(6):
            f = bm.faces.new((loop0[i + 1], loop0[i], loop1[i], loop1[i + 1]))
            f.material_index = 1 if (fuller and i in (2, 3) and k < n * 0.72) else 0
    t_last, b_last = rings[-1]
    loop = t_last + list(reversed(b_last))
    for i in range(len(loop)):
        bm.faces.new((loop[i], loop[(i + 1) % len(loop)], tip))
    # Close the base under the guard.
    t0, b0 = rings[0]
    bm.faces.new(list(reversed(t0 + list(reversed(b0)))))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def tube_along(points, radii, sides=8):
    """A tube through `points` with a radius per point, capped."""
    bm = bmesh.new()
    rings = []
    for i, (p, r) in enumerate(zip(points, radii)):
        a = points[min(i + 1, len(points) - 1)]
        b = points[max(i - 1, 0)]
        d = [a[j] - b[j] for j in range(3)]
        ln = math.sqrt(sum(c * c for c in d)) or 1.0
        d = [c / ln for c in d]
        # a side vector: perpendicular to d in the XZ plane, plus Y
        s1 = (d[2], 0.0, -d[0]) if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)
        s2 = (d[1] * s1[2] - d[2] * s1[1], d[2] * s1[0] - d[0] * s1[2], d[0] * s1[1] - d[1] * s1[0])
        ring = []
        for k in range(sides):
            a_ = k / sides * math.tau
            ring.append(bm.verts.new(tuple(p[j] + (s1[j] * math.cos(a_) + s2[j] * math.sin(a_)) * r for j in range(3))))
        rings.append(ring)
    for i in range(len(rings) - 1):
        for k in range(sides):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def guard(ornate=True):
    span = 0.09 if ornate else 0.08
    pts, rad = [], []
    n = 16
    for k in range(n + 1):
        x = -span + 2 * span * k / n
        u = abs(x) / span
        z = 0.1 + (0.022 * u ** 2.2 if ornate else 0.0)       # quillons curve towards the blade
        pts.append((x, 0.0, z))
        rad.append((0.0115 - 0.005 * u) if ornate else 0.009)
    bm = tube_along(pts, rad, sides=6)
    if ornate:
        # Knobs on the quillon ends and a central block (the ecusson).
        for sx in (-1, 1):
            bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.0105, matrix=_mat_t((sx * span, 0.0, 0.1 + 0.022)))
        bmesh.ops.create_cube(bm, size=1.0, matrix=_mat_ts((0.0, 0.0, 0.1), (0.032, 0.02, 0.03)))
    return bm


def _mat_t(t):
    from mathutils import Matrix
    return Matrix.Translation(t)


def _mat_ts(t, s):
    from mathutils import Matrix
    m = Matrix.Translation(t)
    m[0][0], m[1][1], m[2][2] = s
    return m


def grip(ornate=True):
    pts = [(0.0, 0.0, -0.047 + 0.0137 * k) for k in range(11)]
    rad = [0.0135 + 0.0025 * math.sin(k / 10 * math.pi) for k in range(11)]   # swells to fit the hand
    bm = tube_along(pts, rad, sides=10)
    for v in bm.verts:
        v.co.y *= 0.82          # oval, like a real grip
    return bm


def wire(turns=7):
    """Gilt wire wound round the grip."""
    pts, rad = [], []
    n = turns * 12
    for k in range(n + 1):
        t = k / n
        a = t * turns * math.tau
        z = -0.044 + t * 0.13
        r = 0.0148 + 0.0025 * math.sin(t * math.pi)
        pts.append((math.cos(a) * r, math.sin(a) * r * 0.82, z))
        rad.append(0.0017)
    return tube_along(pts, rad, sides=5)


def pommel(ornate=True):
    bm = bmesh.new()
    if ornate:
        # A faceted wheel facing the flat of the blade.
        bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.026, radius2=0.026, depth=0.017,
                              matrix=_rot_x((0.0, 0.0, -0.068)))
        bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.012, radius2=0.012, depth=0.024,
                              matrix=_rot_x((0.0, 0.0, -0.068)))
        bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.006, radius2=0.009, depth=0.012,
                              matrix=_mat_t((0.0, 0.0, -0.05)))       # the neck to the grip
    else:
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.022, matrix=_mat_t((0.0, 0.0, -0.062)))
    return bm


def _rot_x(t):
    from mathutils import Matrix
    return Matrix.Translation(t) @ Matrix.Rotation(math.pi / 2, 4, "X")


def gems(at_z, span_y=0.0135, r=0.0075):
    bm = bmesh.new()
    for sy in (-1, 1):
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=_mat_ts((0.0, sy * span_y, at_z), (1.0, 0.55, 1.0)))
    return bm


def scabbard():
    """Leather over a wooden core, shaped to the blade, with a gilt locket and chape."""
    bm = bmesh.new()
    n = 20
    rings = []
    for k in range(n + 1):
        t = k / n
        z = 0.11 + t * 0.71
        w = 0.033 * (1.0 - 0.3 * t) if t < 0.9 else 0.033 * 0.7 * (1.0 - (t - 0.9) / 0.1 * 0.6)
        th = 0.012 * (1.0 - 0.3 * t)
        ring = []
        for a in range(10):
            ang = a / 10 * math.tau
            ring.append(bm.verts.new((math.cos(ang) * w, math.sin(ang) * th, z)))
        rings.append(ring)
    for i in range(n):
        for a in range(10):
            bm.faces.new((rings[i][a], rings[i][(a + 1) % 10], rings[i + 1][(a + 1) % 10], rings[i + 1][a]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def band(z, w, th, h):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=1.0, radius2=1.0, depth=h, matrix=_mat_ts((0.0, 0.0, z), (w, th, 1.0)))
    return bm


def export(name, objs):
    for o in objs:
        uv_box(o)
    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.abspath(os.path.join(OUT, name + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
    print("wrote", path)


def hero():
    reset()
    steel = mat("Steel", (0.78, 0.79, 0.82), 1.0, 0.22)
    accent = mat("Accent", (0.42, 0.03, 0.03), 0.55, 0.3)       # crimson enamel in the fuller
    gilt = mat("Gilt", (0.5, 0.32, 0.11), 1.0, 0.3)
    leather = mat("Leather", (0.26, 0.025, 0.02), 0.0, 0.62)
    gem = mat("Gem", (0.55, 0.01, 0.02), 0.0, 0.06)
    objs = [obj_from(blade(True), "Blade", [steel, accent]), obj_from(guard(True), "Guard", [gilt]),
            obj_from(grip(True), "Grip", [leather]), obj_from(wire(), "Wire", [gilt]),
            obj_from(pommel(True), "Pommel", [gilt]),
            obj_from(gems(-0.068, 0.0095, 0.0068), "PommelGems", [gem]), obj_from(gems(0.1, 0.0105, 0.0058), "GuardGems", [gem])]
    export("hero_sword", objs)
    reset()
    leather = mat("Leather", (0.22, 0.03, 0.025), 0.0, 0.7)
    gilt = mat("Gilt", (0.62, 0.42, 0.16), 1.0, 0.32)
    export("hero_scabbard", [obj_from(scabbard(), "Scabbard", [leather]), obj_from(band(0.13, 0.036, 0.015, 0.03), "Locket", [gilt]),
                             obj_from(band(0.76, 0.025, 0.011, 0.05), "Chape", [gilt])])


def plain():
    reset()
    steel = mat("Steel", (0.66, 0.67, 0.7), 1.0, 0.38)
    iron = mat("Iron", (0.3, 0.3, 0.32), 1.0, 0.5)
    leather = mat("Leather", (0.22, 0.14, 0.08), 0.0, 0.75)
    export("plain_sword", [obj_from(blade(False), "Blade", [steel]), obj_from(guard(False), "Guard", [iron]),
                           obj_from(grip(False), "Grip", [leather]), obj_from(pommel(False), "Pommel", [iron])])


if __name__ == "__main__":
    hero()
    plain()
