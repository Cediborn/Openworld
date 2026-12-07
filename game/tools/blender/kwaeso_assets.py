"""Kwaeso, the palm-forest village: its buildings, modelled in Blender.

Run with Blender's Python (Blender 4.2+ / the `bpy` module):
    blender -b -P game/tools/blender/kwaeso_assets.py      (or: python kwaeso_assets.py with bpy installed)
Writes game/assets/village/{roundhouse,roundhall,pavilion,palm}.glb.

Built after the user's two reference pictures (production/qa/reference/kwaeso_*.jpg):
- roundhouse: a round mud house, its conical thatch on radial rafters and rings
  of battens; inside, curved clay benches with red patterned cushions round a
  stone fire pit, arched niches with pots, carved masks and a striped curtain.
- roundhall: the round timber hall at the village's heart: a ring gallery
  round a courtyard pool, under a ribbed timber roof that rises to an open
  ring over the pool; lattice screens and four doorways.
- pavilion: an open pergola stall on a clay plinth, slatted gable roof.
- palm: a coconut palm.
Blender is Z-up; the glTF exporter turns it Y-up, so Blender -Y is the game's +Z
(every doorway faces Blender -Y). Each asset is one mesh, one surface per
material, so the game instances it cheaply.
"""
import bpy, bmesh, math, os, random
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "village"))
TEX = 256
rnd = random.Random(7)
np.random.seed(7)


# ---------- textures (numpy, packed into the .glb) ----------

def noise(n=TEX, octaves=5, seed=0):
    rs = np.random.RandomState(seed)
    out = np.zeros((n, n))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        k = 4 * 2 ** o
        g = rs.rand(k, k)
        g = np.kron(g, np.ones((n // k, n // k)))
        # wrap-blur so the tile is seamless and soft
        for ax in (0, 1):
            g = (g + np.roll(g, n // k // 2, ax)) * 0.5
        out += g * amp
        tot += amp
        amp *= 0.5
    return out / tot


def image(name, rgb):
    rgb = np.clip(rgb, 0, 1)
    n = rgb.shape[0]
    img = bpy.data.images.new(name, n, n, alpha=False)
    px = np.ones((n, n, 4), dtype=np.float32)
    px[..., :3] = rgb
    img.pixels.foreach_set(px.ravel())
    img.pack()
    return img


def tex_mud():
    a = noise(seed=1)[..., None]
    b = noise(seed=2, octaves=3)[..., None]
    base = np.array([0.80, 0.56, 0.36])
    return image("mud", base * (0.82 + 0.3 * a) + (b - 0.5) * 0.08)


def tex_thatch():
    n = TEX
    rs = np.random.RandomState(3)
    cols = rs.rand(n)                      # one value per straw column
    streak = np.tile(cols, (n, 1))
    streak = (streak + np.roll(streak, 1, 1) + np.roll(streak, -1, 1)) / 3
    bands = 0.85 + 0.15 * np.sin(np.linspace(0, 16 * math.pi, n))[:, None]   # thatch courses
    a = noise(seed=4, octaves=3)
    v = (0.55 + 0.45 * streak) * bands * (0.8 + 0.3 * a)
    base = np.array([0.66, 0.48, 0.24])
    return image("thatch", base * v[..., None])


def tex_wood(dark=True):
    n = TEX
    rs = np.random.RandomState(5 if dark else 6)
    grain = np.tile(rs.rand(n), (n, 1))
    grain = (grain + np.roll(grain, 2, 1)) * 0.5
    a = noise(seed=7, octaves=3)
    base = np.array([0.26, 0.16, 0.09]) if dark else np.array([0.62, 0.44, 0.27])
    v = 0.75 + 0.25 * grain + 0.15 * (a - 0.5)
    return image("wood_dark" if dark else "wood_light", base * v[..., None])


def tex_kilim():
    # Red cushion cloth: bands of diamonds in black, cream and ochre on madder red.
    n = TEX
    y, x = np.mgrid[0:n, 0:n] / n
    red = np.array([0.55, 0.07, 0.05])
    cream = np.array([0.88, 0.8, 0.62])
    black = np.array([0.08, 0.05, 0.04])
    ochre = np.array([0.8, 0.45, 0.12])
    out = np.tile(red, (n, n, 1)).astype(float)
    band = (y * 4) % 1.0
    d = np.abs(((x * 8) % 1.0) - 0.5) + np.abs(band - 0.5)
    out[(d < 0.32) & (d > 0.22)] = black
    out[d < 0.14] = cream
    out[(band < 0.06) | (band > 0.94)] = ochre
    out[((band > 0.08) & (band < 0.11)) | ((band > 0.89) & (band < 0.92))] = black
    return image("kilim", out * (0.9 + 0.1 * noise(seed=8, octaves=2))[..., None])


def tex_stripes():
    # Woven curtain and cloth: brown, cream and rust stripes.
    n = TEX
    x = np.arange(n) / n
    cols = [np.array(c) for c in ([0.32, 0.2, 0.12], [0.85, 0.76, 0.6], [0.55, 0.22, 0.1], [0.85, 0.76, 0.6], [0.2, 0.14, 0.1])]
    k = ((x * 10) % 1.0 * len(cols)).astype(int)
    row = np.array([cols[i] for i in k])
    return image("stripes", np.tile(row, (n, 1, 1)) * (0.92 + 0.08 * noise(seed=9, octaves=2))[..., None])


def tex_stone():
    a = noise(seed=10)
    b = noise(seed=11, octaves=2)
    base = np.array([0.42, 0.38, 0.34])
    return image("stone", base * (0.7 + 0.5 * a)[..., None] + (b[..., None] - 0.5) * 0.06)


def tex_trunk():
    n = TEX
    y = np.arange(n) / n
    rings = 0.75 + 0.25 * np.abs(np.sin(y * math.pi * 12))
    a = noise(seed=12, octaves=3)
    base = np.array([0.42, 0.36, 0.28])
    return image("trunk", base * (rings[:, None] * (0.85 + 0.3 * a))[..., None])


def tex_frond():
    n = TEX
    y, x = np.mgrid[0:n, 0:n] / n
    vein = 1.0 - 0.25 * np.exp(-((x - 0.5) ** 2) / 0.002)
    a = noise(seed=13, octaves=3)
    base = np.array([0.2, 0.42, 0.12])
    tip = np.array([0.45, 0.48, 0.18])
    col = base + (tip - base) * (y ** 3)[..., None]
    return image("frond", col * (vein * (0.85 + 0.3 * a))[..., None])


# ---------- materials ----------

MATS = {}


def mat(name, img=None, color=(1, 1, 1), rough=0.9, emit=None, double=False, metal=0.0):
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
        bsdf.inputs["Emission Strength"].default_value = 4.0
    m.use_backface_culling = not double
    MATS[name] = m
    return m


def materials():
    mat("Mud", tex_mud(), rough=0.95)
    mat("Thatch", tex_thatch(), rough=1.0, double=True)
    mat("WoodDark", tex_wood(True), rough=0.8)
    mat("WoodLight", tex_wood(False), rough=0.75)
    mat("Kilim", tex_kilim(), rough=0.95)
    mat("Stripes", tex_stripes(), rough=0.95, double=True)
    mat("Stone", tex_stone(), rough=0.95)
    mat("Clay", None, (0.62, 0.32, 0.17), 0.85)
    mat("Ash", None, (0.07, 0.065, 0.06), 1.0)
    mat("Flame", None, (1.0, 0.55, 0.15), 0.5, emit=(1.0, 0.45, 0.1), double=True)
    mat("Water", None, (0.12, 0.28, 0.27), 0.05)
    mat("Trunk", tex_trunk(), rough=0.95)
    mat("Frond", tex_frond(), rough=0.8, double=True)
    mat("Nut", None, (0.35, 0.3, 0.12), 0.7)


# ---------- mesh helpers ----------

def new_obj(name, bm, material):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(MATS[material])
    return ob


def uv_box(ob, scale=1.0):
    """Box projection by face normal (metres / scale per texture tile)."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            co = ob.matrix_world @ l.vert.co
            u, v = [(co.y, co.z), (co.x, co.z), (co.x, co.y)][ax]
            l[uv].uv = (u / scale, v / scale)
    bm.to_mesh(ob.data)
    bm.free()


def uv_cyl(ob, scale=1.0, slope=False):
    """Cylindrical projection round the object's Z axis: u round, v up (or along a cone's slope)."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        c = f.calc_center_median()
        fa = math.atan2(c.y, c.x)
        for l in f.loops:
            co = l.vert.co
            a = math.atan2(co.y, co.x)
            if a - fa > math.pi:
                a -= 2 * math.pi
            elif fa - a > math.pi:
                a += 2 * math.pi
            r = math.hypot(co.x, co.y)
            v = (math.hypot(r, co.z) if slope else co.z)
            l[uv].uv = (a * 3.0 / scale, v / scale)
    bm.to_mesh(ob.data)
    bm.free()


def prim(kind, material, uv="box", uvs=1.0, **kw):
    getattr(bpy.ops.mesh, "primitive_%s_add" % kind)(**kw)
    ob = bpy.context.active_object
    ob.data.materials.clear()
    ob.data.materials.append(MATS[material])
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if uv == "box":
        uv_box(ob, uvs)
    elif uv == "cyl":
        uv_cyl(ob, uvs)
    return ob


def beam(a, b, r, material, sides=6):
    """A round pole from a to b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(vertices=sides, radius=r, depth=d.length, location=(a + b) / 2)
    ob = bpy.context.active_object
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = d.to_track_quat("Z", "Y")
    ob.data.materials.append(MATS[material])
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    uv_cyl(ob, 0.6)
    return ob


def bar(a, b, w, h, material):
    """A square-section timber from a to b (w wide, h deep)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cube_add(size=1, location=(a + b) / 2)
    ob = bpy.context.active_object
    ob.scale = (w, h, d.length)
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = d.to_track_quat("Z", "Y")
    ob.data.materials.append(MATS[material])
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    uv_box(ob, 0.8)
    return ob


def sector(name, r0, r1, a0, a1, z0, z1, material, segs=16, bevel=0.0):
    """Closed annular sector (angles in degrees from the doorway, Blender -Y, turning to +X)."""
    bm = bmesh.new()
    rings = []
    for i in range(segs + 1):
        t = math.radians(a0 + (a1 - a0) * i / segs)
        row = []
        for r, z in ((r0, z0), (r1, z0), (r1, z1), (r0, z1)):
            row.append(bm.verts.new((math.sin(t) * r, -math.cos(t) * r, z)))
        rings.append(row)
    for i in range(segs):
        for k in range(4):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % 4], rings[i + 1][(k + 1) % 4], rings[i + 1][k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, material)
    if bevel > 0:
        mod = ob.modifiers.new("b", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier="b")
    uv_box(ob, 1.2)
    return ob


def at(theta, r, z=0.0):
    t = math.radians(theta)
    return Vector((math.sin(t) * r, -math.cos(t) * r, z))


def face_in(ob, theta):
    """Turns an object (built facing Blender -Y) to face the centre from angle theta."""
    ob.rotation_euler = (0, 0, math.radians(theta) + math.pi)


def cut(target, cutter):
    mod = target.modifiers.new("cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    mod.solver = "EXACT"
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.modifier_apply(modifier="cut")
    bpy.data.objects.remove(cutter)


def arch_cutter(w, h, depth, loc, theta):
    """An arch-topped prism (w wide, h to the arch's crown, from 0.3 below loc) pointing at the centre."""
    prof = [(-w / 2, -0.3), (w / 2, -0.3)]
    for i in range(13):
        a = math.pi * i / 12
        prof.append((math.cos(a) * w / 2, h - w / 2 + math.sin(a) * w / 2))
    bm = bmesh.new()
    rot = Matrix.Rotation(math.radians(theta), 4, "Z")
    front = [bm.verts.new(rot @ Vector((x, -depth / 2, z)) + loc) for x, z in prof]
    back = [bm.verts.new(rot @ Vector((x, depth / 2, z)) + loc) for x, z in prof]
    n = len(prof)
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[j], front[i], back[i], back[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return new_obj("cutter", bm, "Mud")


def lathe(name, profile, material, segs=20, loc=(0, 0, 0)):
    """Spins a (r, z) profile round Z: pots, drums, stools."""
    bm = bmesh.new()
    rows = []
    for i in range(segs):
        a = 2 * math.pi * i / segs
        rows.append([bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)) for r, z in profile])
    for i in range(segs):
        j = (i + 1) % segs
        for k in range(len(profile) - 1):
            bm.faces.new((rows[i][k], rows[j][k], rows[j][k + 1], rows[i][k + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = new_obj(name, bm, material)
    ob.location = loc
    uv_cyl(ob, 0.5)
    return ob


def pot(loc, h=0.5, rr=0.22, material="Clay"):
    prof = [(0.0, 0.0), (rr * 0.55, 0.0), (rr * 0.95, h * 0.25), (rr, h * 0.45), (rr * 0.8, h * 0.72),
            (rr * 0.42, h * 0.86), (rr * 0.46, h), (rr * 0.38, h), (rr * 0.36, h * 0.9)]
    return lathe("pot", prof, material, 16, loc)


def stone_lump(loc, s, material="Stone"):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1, location=loc)
    ob = bpy.context.active_object
    for v in ob.data.vertices:
        v.co *= 0.8 + rnd.random() * 0.35
    ob.scale = (s[0], s[1], s[2])
    ob.rotation_euler = (0, 0, rnd.random() * 6.28)
    ob.data.materials.append(MATS[material])
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    uv_box(ob, 0.6)
    return ob


def mask(loc, theta, h=0.62):
    """A long carved wooden mask on the wall, facing the room."""
    parts = []
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=1, location=(0, 0, 0))
    face = bpy.context.active_object
    face.scale = (h * 0.27, 0.07, h * 0.5)
    face.data.materials.append(MATS["WoodDark"])
    parts.append(face)
    for s in (-1, 1):
        parts.append(bar((s * h * 0.09, -0.07, h * 0.12), (s * h * 0.15, -0.07, h * 0.1), 0.03, 0.02, "Ash"))   # eye slits
    parts.append(bar((0, -0.075, h * 0.08), (0, -0.075, -h * 0.14), 0.035, 0.035, "WoodDark"))           # nose ridge
    parts.append(bar((-h * 0.06, -0.068, -h * 0.26), (h * 0.06, -0.068, -h * 0.26), 0.025, 0.02, "Ash"))  # mouth
    parts.append(bar((0, -0.06, h * 0.47), (0, -0.06, h * 0.62), 0.05, 0.04, "WoodDark"))               # crest
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = face
    bpy.ops.object.join()
    face.location = loc
    face.rotation_euler = (0, 0, math.radians(theta))
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    uv_box(face, 0.5)
    return face


def flame(loc, h, rot):
    """Three crossed flame blades (emissive)."""
    bm = bmesh.new()
    for k in range(3):
        a = math.radians(rot + k * 60)
        c, s = math.cos(a), math.sin(a)
        pts = [(-0.22, 0), (0.22, 0), (0.12, h * 0.45), (0.03, h * 0.8), (0.0, h), (-0.08, h * 0.6)]
        vs = [bm.verts.new((loc[0] + c * x, loc[1] + s * x, loc[2] + z)) for x, z in pts]
        bm.faces.new(vs)
    return new_obj("flame", bm, "Flame")


# ---------- assets ----------

def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)


def export(name):
    for ob in bpy.data.objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = bpy.data.objects[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    ob.data.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    # Godot needs consistent shading normals; flat-ish by angle.
    try:
        bpy.ops.object.shade_auto_smooth(angle=math.radians(40))
    except Exception:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
        export_yup=True, export_image_format="AUTO", export_animations=False, export_lights=False, export_cameras=False)
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    print("wrote %s: %d tris, %d materials, %.0f KB" % (path, tris, len(ob.data.materials), os.path.getsize(path) / 1024))
    clear()


# Round house: dimensions the game's colliders follow (scripts/kwaeso.gd ROUND_*).
R_IN, R_OUT, WALL_H = 4.3, 4.6, 3.0
DOOR_W, DOOR_H = 1.4, 2.3
EAVE_R, APEX = 5.0, 7.9


def z_roof(r):
    """Height of the thatch's underside at radius r (straight cone from the wall top to the apex)."""
    return APEX - (APEX - (WALL_H + 0.05)) * r / R_OUT


def roundhouse():
    # Floor, plinth, walls with the arched doorway, two niches and a curtained recess.
    # Floor and plinth: 0.12 m, a step the explorer walks up (scripts/kwaeso.gd FLOOR).
    prim("cylinder", "Mud", uv="cyl", vertices=48, radius=R_OUT + 0.12, depth=0.12, location=(0, 0, 0.06))
    wall = prim("cylinder", "Mud", uv=None, vertices=48, radius=R_OUT, depth=WALL_H, location=(0, 0, WALL_H / 2))
    inner = prim("cylinder", "Mud", uv=None, vertices=48, radius=R_IN, depth=WALL_H + 1, location=(0, 0, WALL_H / 2))
    cut(wall, inner)
    cut(wall, arch_cutter(DOOR_W, DOOR_H, 1.2, at(0, R_OUT - 0.15, 0.0), 0))
    for th in (150, -150, 90):
        cut(wall, arch_cutter(0.62, 0.9, 0.3, at(th, R_IN + 0.08, 0.95) + Vector((0, 0, 0)), th))
    bpy.ops.mesh.primitive_cube_add(size=1, location=at(-120, R_IN + 0.06, 1.15))
    rec = bpy.context.active_object
    rec.scale = (1.1, 0.24, 2.2)
    rec.rotation_euler = (0, 0, math.radians(-120))
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    cut(wall, rec)
    uv_cyl(wall, 1.6)
    # Rounded rim on the wall top and a skirt of darker earth at its foot.
    bpy.ops.mesh.primitive_torus_add(major_radius=(R_IN + R_OUT) / 2, minor_radius=0.17, major_segments=48, minor_segments=6, location=(0, 0, WALL_H))
    t = bpy.context.active_object
    t.data.materials.append(MATS["Mud"])
    uv_box(t, 1.2)
    # Clay benches round the wall (the doorway, the curtain and the back niche left clear).
    for a0, a1 in ((24, 82), (98, 138), (-138, -132), (-108, -24), (162, 198)):
        if a1 - a0 < 10:
            continue
        sector("bench", R_IN - 0.68, R_IN + 0.02, a0, a1, 0.0, 0.46, "Mud", 14, 0.08)
        sector("seat", R_IN - 0.64, R_IN - 0.06, a0 + 1, a1 - 1, 0.46, 0.56, "Kilim", 12, 0.04)
        # back cushions leaning on the wall
        n = max(1, int((a1 - a0) / 13))
        for i in range(n):
            th = a0 + (a1 - a0) * (i + 0.5) / n
            bpy.ops.mesh.primitive_cube_add(size=1, location=at(th, R_IN - 0.16, 0.82))
            c = bpy.context.active_object
            c.scale = (0.62, 0.17, 0.48)
            c.rotation_euler = (math.radians(-12), 0, math.radians(th))
            c.data.materials.append(MATS["Kilim"])
            mod = c.modifiers.new("b", "BEVEL"); mod.width = 0.06; mod.segments = 2
            bpy.context.view_layer.objects.active = c
            bpy.ops.object.modifier_apply(modifier="b")
            bpy.ops.object.transform_apply(scale=True, rotation=True)
            uv_box(c, 0.7)
    # Low clay plinths either side of the doorway, each with a pot.
    for s in (-1, 1):
        sector("plinth", R_IN - 0.55, R_IN + 0.02, s * 13 - 4, s * 13 + 4, 0.0, 0.62, "Mud", 4, 0.06)
        pot(at(s * 13, R_IN - 0.27, 0.62), 0.38, 0.15)
    # Pots in the niches, a big water jar by the back niche.
    for th in (150, -150, 90):
        pot(at(th, R_IN + 0.08, 0.95), 0.52, 0.2)
    pot(at(180, R_IN - 0.45, 0.0), 0.9, 0.34)
    # Masks and long carved plaques on the wall.
    for th, h in ((-72, 0.66), (60, 0.58), (118, 0.5)):
        mask(at(th, R_IN - 0.06, 2.05), th, h)
    for th in (-44, 40, 132, -170):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=1, location=at(th, R_IN - 0.05, 2.2))
        p = bpy.context.active_object
        p.scale = (0.32, 0.05, 0.07)
        p.rotation_euler = (0, 0, math.radians(th))
        p.data.materials.append(MATS["WoodDark"])
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        uv_box(p, 0.5)
    # The striped curtain in its recess, gently folded.
    bm = bmesh.new()
    cols, rows = 14, 6
    vs = [[bm.verts.new((-0.52 + 1.04 * i / cols, math.sin(i * 1.4) * 0.04, 0.05 + 2.05 * j / rows)) for i in range(cols + 1)] for j in range(rows + 1)]
    uvl = bm.loops.layers.uv.new()
    for j in range(rows):
        for i in range(cols):
            f = bm.faces.new((vs[j][i], vs[j][i + 1], vs[j + 1][i + 1], vs[j + 1][i]))
            for l, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                l[uvl].uv = (a / cols, b / rows)
    cur = new_obj("curtain", bm, "Stripes")
    cur.location = at(-120, R_IN + 0.1, 0.0)
    cur.rotation_euler = (0, 0, math.radians(-120))
    bar(at(-120, R_IN + 0.0, 2.12) + at(-30, 0.62), at(-120, R_IN + 0.0, 2.12) + at(-210, 0.62), 0.06, 0.06, "WoodDark")
    # Fire pit: two courses of stones, an ash bed, crossed logs, embers and flames.
    for course, (n, rr, z, s) in enumerate(((20, 0.92, 0.12, 0.2), (17, 0.86, 0.33, 0.17))):
        for i in range(n):
            a = 2 * math.pi * (i + 0.5 * course) / n
            stone_lump((math.cos(a) * rr, math.sin(a) * rr, z), (s * 1.25, s, s * 0.85))
    prim("cylinder", "Ash", vertices=20, radius=0.78, depth=0.08, location=(0, 0, 0.2))
    for i in range(5):
        a = 2 * math.pi * i / 5 + 0.3
        beam((math.cos(a) * 0.62, math.sin(a) * 0.62, 0.26), (math.cos(a) * 0.05, math.sin(a) * 0.05, 0.5), 0.07, "WoodDark", 7)
    for i in range(9):
        a = rnd.random() * 6.28
        r = rnd.random() * 0.4
        stone_lump((math.cos(a) * r, math.sin(a) * r, 0.26), (0.06, 0.06, 0.04), "Flame")
    flame((0, 0, 0.3), 0.85, 0)
    flame((0.12, -0.08, 0.3), 0.6, 35)
    # Roof: a thick thatch cone on radial rafters and rings of battens.
    N = 48
    bm = bmesh.new()
    inner_r = [R_OUT + (EAVE_R - R_OUT) * 0, 0]
    def ring(r, z, rag=0.0):
        return [bm.verts.new((math.cos(2 * math.pi * i / N) * r, math.sin(2 * math.pi * i / N) * r,
                              z - (rnd.random() * rag))) for i in range(N)]
    radii = [EAVE_R, 4.0, 3.0, 2.0, 1.0, 0.25]
    under = [ring(r, z_roof(r)) for r in radii]
    over = [ring(r + 0.12, z_roof(r) + 0.5) for r in radii]
    edge = ring(EAVE_R + 0.12, z_roof(EAVE_R) - 0.05, 0.25)    # ragged eave
    top_u = bm.verts.new((0, 0, APEX))
    top_o = bm.verts.new((0, 0, APEX + 0.62))
    def strip(a, b):
        for i in range(N):
            j = (i + 1) % N
            bm.faces.new((a[i], a[j], b[j], b[i]))
    for k in range(len(radii) - 1):
        strip(under[k + 1], under[k])
        strip(over[k], over[k + 1])
    strip(under[0], edge)
    strip(edge, over[0])
    for i in range(N):
        j = (i + 1) % N
        bm.faces.new((under[-1][j], under[-1][i], top_u))
        bm.faces.new((over[-1][i], over[-1][j], top_o))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    roof = new_obj("thatch", bm, "Thatch")
    uv_cyl(roof, 1.4, slope=True)
    # A second, shorter course of thatch on the upper cone, and a tuft on top.
    prim("cone", "Thatch", uv="cyl", uvs=1.2, vertices=32, radius1=2.3, radius2=0.2, depth=2.2, location=(0, 0, z_roof(2.2) + 0.55 + 1.0))
    prim("cone", "Thatch", uv="cyl", uvs=0.6, vertices=12, radius1=0.35, radius2=0.02, depth=0.7, location=(0, 0, APEX + 0.85))
    for i in range(20):
        a = 360 * i / 20
        p0 = at(a, R_OUT - 0.1, WALL_H + 0.08)
        p1 = at(a, 0.12, APEX - 0.06)
        p0.z = z_roof(R_OUT - 0.1) - 0.1
        beam(p0, p1, 0.065, "WoodDark", 6)
    for r in (0.6, 0.95, 1.3, 1.65, 2.0, 2.35, 2.7, 3.05, 3.4, 3.75, 4.1):
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.03, major_segments=max(16, int(r * 12)), minor_segments=4,
                                         location=(0, 0, z_roof(r) - 0.17))
        t = bpy.context.active_object
        t.data.materials.append(MATS["WoodLight"])
        uv_box(t, 0.6)
    bpy.ops.mesh.primitive_torus_add(major_radius=R_IN + 0.1, minor_radius=0.1, major_segments=48, minor_segments=6, location=(0, 0, WALL_H - 0.12))
    t = bpy.context.active_object
    t.data.materials.append(MATS["WoodDark"])
    uv_box(t, 0.6)
    export("roundhouse")


# Round hall (the scripts' HALL_* constants follow these).
H_COURT, H_WALL, H_DECK = 6.6, 13.0, 0.12
H_POOL, H_RIM = 4.2, 4.75
H_EAVE, H_RIDGE = 4.3, 7.4


def z_hall(r):
    """The hall roof's underside: rising from the outer eave to the ring over the courtyard."""
    t = (H_WALL + 1.2 - r) / (H_WALL + 1.2 - (H_COURT - 0.4))
    return H_EAVE + (H_RIDGE - H_EAVE) * (t ** 0.8)


def roundhall():
    prim("cylinder", "WoodLight", uv="box", uvs=1.2, vertices=64, radius=H_WALL + 0.4, depth=H_DECK, location=(0, 0, H_DECK / 2))
    # Pool: a stone rim, dark water.
    rim = lathe("rim", [(H_POOL, 0.0), (H_POOL, 0.62), (H_RIM, 0.62), (H_RIM, 0.0)], "Stone", 48)
    rim.data.polygons.foreach_set("use_smooth", [False] * len(rim.data.polygons))
    prim("cylinder", "Water", vertices=48, radius=H_POOL, depth=0.04, location=(0, 0, 0.45))
    for i in range(7):
        a = 2 * math.pi * i / 7
        stone_lump((math.cos(a) * 2.2, math.sin(a) * 2.2, 0.45), (0.3, 0.25, 0.18))
    # Outer wall: 32 bays; the four on the axes are doorways, the rest lattice screens
    # (a solid timber panel below, vertical slats above).
    bays = 32
    step = 360 / bays
    for k in range(bays):
        th = (k + 0.5) * step
        bar(at(th, H_WALL, H_DECK), at(th, H_WALL, z_hall(H_WALL) + 0.05), 0.24, 0.24, "WoodDark")
        c = k * step
        if round(c) % 90 == 0:
            bar(at(c - step / 2 + 1, H_WALL, 3.0), at(c + step / 2 - 1, H_WALL, 3.0), 0.2, 0.3, "WoodDark")   # lintel
            continue
        a, b = at(c - step / 2 + 0.6, H_WALL, 0), at(c + step / 2 - 0.6, H_WALL, 0)
        mid = (a + b) / 2
        bpy.ops.mesh.primitive_cube_add(size=1, location=(mid.x, mid.y, H_DECK + 0.45))
        p = bpy.context.active_object
        p.scale = ((b - a).length, 0.12, 0.9)
        p.rotation_euler = (0, 0, math.radians(c))
        p.data.materials.append(MATS["WoodDark"])
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        uv_box(p, 0.8)
        for z in (H_DECK + 0.95, 3.4):
            bar(at(c - step / 2, H_WALL, z), at(c + step / 2, H_WALL, z), 0.12, 0.12, "WoodDark")
        for s in range(9):
            u = c - step / 2 + step * (s + 0.5) / 9
            bar(at(u, H_WALL, H_DECK + 0.95), at(u, H_WALL, 3.4), 0.05, 0.1, "WoodLight")
    # Inner ring of posts round the courtyard (open between them).
    for k in range(16):
        th = (k + 0.5) * 360 / 16
        bar(at(th, H_COURT, H_DECK), at(th, H_COURT, z_hall(H_COURT) + 0.05), 0.26, 0.26, "WoodDark")
    # Roof: a solid slatted deck under 48 curved ribs that run past the eave, rings of
    # battens, and beams round both edges.
    N = 96
    bm = bmesh.new()
    radii = [H_WALL + 1.2 - (H_WALL + 1.2 - (H_COURT - 0.4)) * i / 8 for i in range(9)]
    def ring(r, dz):
        return [bm.verts.new((math.cos(2 * math.pi * i / N) * r, math.sin(2 * math.pi * i / N) * r, z_hall(r) + dz)) for i in range(N)]
    lo = [ring(r, 0) for r in radii]
    hi = [ring(r, 0.14) for r in radii]
    for k in range(len(radii) - 1):
        for i in range(N):
            j = (i + 1) % N
            bm.faces.new((lo[k][i], lo[k][j], lo[k + 1][j], lo[k + 1][i]))
            bm.faces.new((hi[k][j], hi[k][i], hi[k + 1][i], hi[k + 1][j]))
    for a, b in ((lo[0], hi[0]), (hi[-1], lo[-1])):
        for i in range(N):
            j = (i + 1) % N
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    deck = new_obj("roofdeck", bm, "WoodLight")
    uv_cyl(deck, 0.35, slope=True)   # slats running down the slope
    for k in range(48):
        th = k * 7.5
        pts = [at(th, r, z_hall(r) + 0.32) for r in (H_COURT - 0.9, H_COURT + 1.5, 9.5, 12.0, H_WALL + 1.2)]
        pts.append(at(th, H_WALL + 2.1, z_hall(H_WALL + 1.2) - 0.55))    # the ribs flare down past the eave
        for a, b in zip(pts, pts[1:]):
            bar(a, b, 0.12, 0.26, "WoodDark")
    for r in (7.2, 8.6, 10.0, 11.4, 12.8):
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.05, major_segments=96, minor_segments=4, location=(0, 0, z_hall(r) + 0.2))
        t = bpy.context.active_object
        t.data.materials.append(MATS["WoodDark"])
        uv_box(t, 0.6)
    for r, z in ((H_COURT - 0.4, z_hall(H_COURT - 0.4)), (H_WALL, z_hall(H_WALL) - 0.1)):
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.16, major_segments=96, minor_segments=6, location=(0, 0, z))
        t = bpy.context.active_object
        t.data.materials.append(MATS["WoodDark"])
        uv_box(t, 0.6)
    # Furnishing: clay benches with cushions along the outer wall, mats, drums, jars.
    for q in range(4):
        a0, a1 = q * 90 + 9, q * 90 + 81
        sector("bench", H_WALL - 0.75, H_WALL - 0.15, a0, a1, H_DECK, H_DECK + 0.45, "Mud", 24, 0.08)
        sector("seat", H_WALL - 0.72, H_WALL - 0.2, a0 + 0.5, a1 - 0.5, H_DECK + 0.45, H_DECK + 0.55, "Kilim", 24, 0.04)
        for i in range(4):
            th = a0 + 9 + i * 18
            prim("cylinder", "Kilim", vertices=24, radius=0.9, depth=0.02, location=at(th, 9.8, H_DECK + 0.01))
    for i, (th, h, rr) in enumerate(((37, 0.85, 0.3), (45, 0.7, 0.26), (52, 0.95, 0.33))):
        p = at(th, 11.3, H_DECK)
        lathe("drum", [(0.0, 0.0), (rr * 0.6, 0.0), (rr * 0.55, h * 0.3), (rr * 0.9, h * 0.6), (rr, h * 0.95), (rr * 0.96, h), (0.0, h)],
              "WoodDark", 16, (p.x, p.y, p.z))
        prim("cylinder", "WoodLight", vertices=16, radius=rr * 0.94, depth=0.02, location=(p.x, p.y, p.z + h + 0.005))
    for th in (130, 140, 222, 316, 326):
        p = at(th, H_WALL - 1.0, H_DECK)
        pot((p.x, p.y, p.z), 0.8, 0.3)
    export("roundhall")


# Pergola stall (scripts' STALL_* follow these): 6 x 4.5, open towards Blender -Y.
S_W, S_D, S_H, S_PL = 6.0, 4.5, 2.9, 0.12


def pavilion():
    prim("cube", "Mud", size=1, location=(0, 0, S_PL / 2), scale=(S_W + 0.5, S_D + 0.5, S_PL))
    hw, hd = S_W / 2, S_D / 2
    for x in (-hw, 0, hw):
        for y in (-hd, hd):
            bar((x, y, S_PL), (x, y, S_H), 0.2, 0.2, "WoodDark")
    # Back wall: clay to 1 m, slats above; sides: clay to 1 m on their back halves.
    prim("cube", "Mud", size=1, location=(0, hd, S_PL + 0.5), scale=(S_W, 0.2, 1.0))
    for s in (-1, 1):
        prim("cube", "Mud", size=1, location=(s * hw, hd / 2, S_PL + 0.5), scale=(0.2, hd, 1.0))
    for i in range(20):
        x = -hw + S_W * (i + 0.5) / 20
        bar((x, hd, S_PL + 1.0), (x, hd, S_H), 0.05, 0.08, "WoodLight")
    # Counter at the front left, shelves at the back.
    prim("cube", "Mud", size=1, location=(-hw + 1.1, -hd + 0.45, S_PL + 0.5), scale=(2.0, 0.6, 1.0))
    prim("cube", "WoodDark", size=1, location=(-hw + 1.1, -hd + 0.45, S_PL + 1.03), scale=(2.15, 0.7, 0.06))
    for z in (0.75, 1.45):
        prim("cube", "WoodLight", size=1, location=(0, hd - 0.35, S_PL + z), scale=(S_W - 0.6, 0.45, 0.05))
    # Wares: pots, cloth bolts, baskets.
    for i in range(7):
        pot((-2.4 + i * 0.8, hd - 0.35, S_PL + 0.78), 0.3 + 0.1 * (i % 2), 0.13)
    for i in range(5):
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.12, depth=0.7, location=(-2.0 + i * 1.0, hd - 0.35, S_PL + 1.6), rotation=(0, math.pi / 2, 0))
        b = bpy.context.active_object
        b.data.materials.append(MATS["Stripes" if i % 2 else "Kilim"])
        bpy.ops.object.transform_apply(rotation=True)
        uv_cyl(b, 0.4)
    for i in range(3):
        lathe("basket", [(0.0, 0.0), (0.22, 0.0), (0.3, 0.22), (0.32, 0.3), (0.0, 0.3)], "Thatch", 14, (-1.9 + i * 0.55, -hd + 0.45, S_PL + 1.06))
    prim("cylinder", "Kilim", vertices=24, radius=1.0, depth=0.02, location=(1.2, 0.0, S_PL + 0.01))
    # Roof: a frame, then a shallow gable of slats.
    for y in (-hd, hd):
        bar((-hw - 0.5, y, S_H), (hw + 0.5, y, S_H), 0.16, 0.24, "WoodDark")
    for x in (-hw, 0, hw):
        bar((x, -hd - 0.6, S_H + 0.05), (x, 0, S_H + 0.75), 0.12, 0.2, "WoodDark")
        bar((x, hd + 0.6, S_H + 0.05), (x, 0, S_H + 0.75), 0.12, 0.2, "WoodDark")
    n = 17
    for s in (-1, 1):
        for i in range(n):
            t = (i + 0.5) / n
            y = s * (hd + 0.6) * (1 - t)
            z = S_H + 0.17 + 0.7 * t
            bar((-hw - 0.5, y, z), (hw + 0.5, y, z), 0.1, 0.05, "WoodLight")
    export("pavilion")


def palm():
    # A gently leaning, ringed trunk.
    H, N = 9.0, 9
    bm = bmesh.new()
    rings = []
    for i in range(N + 1):
        t = i / N
        c = Vector((0.9 * t * t, 0, H * t))
        r = 0.24 - 0.09 * t
        rings.append([bm.verts.new(c + Vector((math.cos(a) * r, math.sin(a) * r, 0))) for a in (2 * math.pi * k / 7 for k in range(7))])
    for i in range(N):
        for k in range(7):
            j = (k + 1) % 7
            bm.faces.new((rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]))
    trunk = new_obj("trunk", bm, "Trunk")
    uv_cyl(trunk, 0.8)
    top = Vector((0.9, 0, H))
    # Fronds: a drooping rachis with leaflet pairs, as narrow quads.
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new()
    for f in range(11):
        yaw = 2 * math.pi * f / 11 + rnd.random() * 0.3
        rise = 0.5 - (f % 3) * 0.35
        L = 4.2 + rnd.random() * 0.8
        dirh = Vector((math.cos(yaw), math.sin(yaw), 0))
        side = Vector((-dirh.y, dirh.x, 0))
        pts = []
        for i in range(10):
            s = i / 9
            pts.append(top + dirh * L * s + Vector((0, 0, L * (rise * s - 0.55 * s * s))))
        for i in range(1, 9):
            p = pts[i]
            tan = (pts[i + 1] - pts[i - 1]).normalized()
            span = 1.1 * math.sin(math.pi * (0.15 + 0.85 * i / 9))
            for sgn in (-1, 1):
                tip = p + side * sgn * span + Vector((0, 0, -0.45 * span)) + tan * 0.35
                a = bm.verts.new(p - tan * 0.12)
                b = bm.verts.new(p + tan * 0.12)
                c = bm.verts.new(tip + tan * 0.05)
                d = bm.verts.new(tip - tan * 0.05)
                fc = bm.faces.new((a, b, c, d))
                for l, uv in zip(fc.loops, ((0.35, 0), (0.65, 0), (0.55, 1), (0.45, 1))):
                    l[uvl].uv = uv
        for i in range(9):
            a = bm.verts.new(pts[i] - side * 0.04)
            b = bm.verts.new(pts[i] + side * 0.04)
            c = bm.verts.new(pts[i + 1] + side * 0.03)
            d = bm.verts.new(pts[i + 1] - side * 0.03)
            fc = bm.faces.new((a, b, c, d))
            for l, uv in zip(fc.loops, ((0.48, 0), (0.52, 0), (0.52, 1), (0.48, 1))):
                l[uvl].uv = uv
    new_obj("fronds", bm, "Frond")
    for i in range(6):
        a = 2 * math.pi * i / 6
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.15, location=top + Vector((math.cos(a) * 0.25, math.sin(a) * 0.25, -0.35)))
        bpy.context.active_object.data.materials.append(MATS["Nut"])
    export("palm")


def main():
    clear()
    materials()
    roundhouse()
    roundhall()
    pavilion()
    palm()


if __name__ == "__main__":
    main()
