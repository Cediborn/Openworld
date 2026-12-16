"""Renders "The Five Stones", NAMAROTH's key art: the loading screen's and the
intro's background, and the banner (Blender, Cycles).

    python tools/brand/render_keyart.py <out folder> [width]

Five standing stones cut like the mark's, round the light they keep, on a moor
under the first stars; behind them the broken towers of the old kingdom.
Writes keyart.png and keyart.exr (its distance pass makes make_brand.py's mist).
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector, noise

sys.argv, ARGS = [sys.argv[0], sys.argv[1], "none"], sys.argv[1:]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_logo as logo  # noqa: E402
from shapely.affinity import scale, translate  # noqa: E402
from shapely.geometry import Polygon  # noqa: E402

OUT = os.path.abspath(ARGS[0])
WIDE = int(ARGS[1]) if len(ARGS) > 1 else 1920
rng = np.random.default_rng(7)

sc = logo.reset()
sc.render.film_transparent = False
sc.cycles.samples = 90
sc.view_settings.look = "AgX - Medium High Contrast"
bg = sc.world.node_tree.nodes["Background"]
bg.inputs[0].default_value = (0.055, 0.125, 0.165, 1)
bg.inputs[1].default_value = 0.55


def ground_z(x, y):
    d = math.hypot(x, y)
    knoll = 1.5 * math.exp(-(d / 17.0) ** 2)
    roll = noise.noise(Vector((x * 0.035, y * 0.035, 3.1))) * 2.4 * min(1.0, d / 26.0)
    return knoll + roll + noise.noise(Vector((x * 0.21, y * 0.21, 0.0))) * 0.22 - 0.02 * max(0.0, y - 30)


def mesh(name, verts, faces, mat, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    if smooth:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.materials.append(mat)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    return ob


def matte(name, color, rough=0.95):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Specular IOR Level"].default_value = 0.2
    return m


# ---------- Ground and grass ----------

n = 260
xs = np.linspace(-1, 1, n)
xs = np.sign(xs) * np.abs(xs) ** 1.8 * 170.0
ys = -40 + np.linspace(0, 1, n) ** 1.9 * 260.0
v = [(x, y, ground_z(x, y)) for y in ys for x in xs]
f = [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(n - 1) for i in range(n - 1)]
mesh("ground", v, f, matte("earth", (0.030, 0.034, 0.022)))

gv, gf, gm = [], [], []
COUNT = 150000
for k in range(COUNT):
    y = -36 + 62 * rng.random() ** 1.5
    x = (rng.random() * 2 - 1) * (7 + (y + 36) * 0.95)
    if math.hypot(x, y) < 5.0 * (0.75 + 0.5 * rng.random()):   # bare earth round the light
        continue
    patch = noise.noise(Vector((x * 0.16, y * 0.16, 9.0)))
    h = (0.34 + 0.42 * rng.random()) * (1.0 + 0.8 * patch)
    if h < 0.16:
        continue
    a = rng.random() * math.tau
    w = 0.013 + 0.0006 * (y + 36)
    dx, dy = math.cos(a) * w, math.sin(a) * w
    bx, by = 0.22 * h + 0.18 * h * rng.normal(), 0.12 * h * rng.normal()
    z = ground_z(x, y) - 0.02
    i = len(gv)
    gv += [(x - dx, y - dy, z), (x + dx, y + dy, z), (x + dx * 0.7 + bx * 0.4, y + dy * 0.7 + by * 0.4, z + h * 0.6),
           (x - dx * 0.7 + bx * 0.4, y - dy * 0.7 + by * 0.4, z + h * 0.6), (x + bx, y + by, z + h)]
    gf += [(i, i + 1, i + 2, i + 3), (i + 3, i + 2, i + 4)]
    t = int(rng.random() * 3)
    gm += [t, t]
grass = mesh("grass", gv, gf, matte("g0", (0.115, 0.130, 0.060)), False)
for i, c in enumerate(((0.185, 0.165, 0.085), (0.075, 0.105, 0.062))):
    grass.data.materials.append(matte("g%d" % (i + 1), c))
grass.data.polygons.foreach_set("material_index", gm)

# ---------- The five stones ----------

stone = logo.stone_material()
for nd in stone.node_tree.nodes:   # the logo's material is sized for 100-unit letters; these are metres
    if nd.type == "TEX_NOISE":
        nd.inputs["Scale"].default_value *= 9.0
    elif nd.type == "BUMP":
        nd.inputs["Distance"].default_value *= 0.11

SLAB = Polygon([(-1.45, -2.0), (1.30, -2.0), (1.12, 8.6), (-1.02, 11.0)])


def standing(x, y, size, turn, lean, flip=False):
    g = scale(SLAB, (-1 if flip else 1) * size, size, origin=(0, 0))
    ob = logo.solid(g, "menhir", 1.35 * size, 0.30, stone)
    for q in ob.data.vertices:
        q.co.z -= 0.6 * size
    logo.weather(ob, 0.045)
    for m in ob.modifiers:
        if m.type == "DISPLACE":
            m.strength *= 0.10
            m.texture_coords = "LOCAL"
            m.texture.noise_scale *= 0.11
    ob.rotation_euler = (math.pi / 2, lean, turn)
    ob.location = (x, y, ground_z(x, y))


standing(-12.6, -1.5, 1.02, math.radians(42), 0.03)
standing(-7.2, 7.2, 1.16, math.radians(20), -0.02)
standing(0.4, 11.0, 0.98, math.radians(-3), 0.015, True)
standing(7.4, 7.0, 1.22, math.radians(-22), 0.03, True)
standing(12.4, -2.0, 0.94, math.radians(-44), -0.05, True)
for k in range(46):   # splinters in the grass
    a, d = rng.random() * math.tau, 5 + 13 * rng.random()
    x, y, s = d * math.cos(a), d * math.sin(a) * 0.9 + 2, 0.12 + 0.5 * rng.random() ** 3
    g = Polygon([(math.cos(t) * s * (0.7 + 0.5 * rng.random()), math.sin(t) * s * (0.7 + 0.5 * rng.random())) for t in np.linspace(0, math.tau, 7)[:-1]])
    if g.is_valid:
        ob = logo.solid(g, "chip", s * 0.7, s * 0.16, stone)
        ob.rotation_euler = (rng.normal() * 0.4, rng.normal() * 0.4, rng.random() * 6)
        ob.location = (x, y, ground_z(x, y) - s * 0.1)

# ---------- The light they keep ----------

light = logo.solid(scale(logo.shapes.heart(), 0.075, 0.115, origin=(0, 0)), "heart", 0.16, 0.14, logo_mat := bpy.data.materials.new("heart"))
logo_mat.use_nodes = True
nt = logo_mat.node_tree
nt.nodes.clear()
e = nt.nodes.new("ShaderNodeEmission")
e.inputs[0].default_value = (1.0, 0.50, 0.12, 1)
e.inputs[1].default_value = 9.0
o = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(e.outputs[0], o.inputs[0])
light.rotation_euler = (math.pi / 2, 0, 0)
light.location = (0, 2.0, ground_z(0, 2) + 2.5)
li = bpy.data.lights.new("glow", "POINT")
li.energy, li.color, li.shadow_soft_size = 3600, (1.0, 0.48, 0.16), 0.4
p = bpy.data.objects.new("glow", li)
p.location = (0, 1.4, ground_z(0, 2) + 1.7)
bpy.context.collection.objects.link(p)

# ---------- Old Caldor and the mountains, far off ----------

far = matte("far", (0.030, 0.036, 0.038))


def ridge(y, base, amp, freq, seed):
    vs, fs = [], []
    m = 420
    for i in range(m):
        x = (i / (m - 1) * 2 - 1) * y * 1.25
        h = base + amp * (0.5 + sum(noise.noise(Vector((x * freq * 2 ** k, seed, k))) / 1.75 ** k for k in range(6)))
        h *= 0.42 + 0.75 * min(1.0, abs(x) / (y * 0.55))     # lower in the middle, so the sky opens over the stones
        vs += [(x, y, -20), (x, y, h)]
        if i:
            fs.append((2 * i - 2, 2 * i, 2 * i + 1, 2 * i - 1))
    mesh("ridge", vs, fs, far, False)


ridge(520, 20, 135, 0.0042, 1.3)
ridge(360, 10, 62, 0.0075, 5.7)
ridge(230, 2, 18, 0.016, 8.2)


def tower(x, y, w, h, broken, seed):
    r = np.random.default_rng(seed)
    pts = [(-w / 2, -8), (w / 2, -8), (w / 2 * 0.92, h * (1 - broken * r.random()))]
    for t in (0.6, 0.25, -0.1, -0.5):
        pts.append((w / 2 * t, h * (1 - broken * r.random())))
    pts.append((-w / 2 * 0.92, h))
    ob = logo.solid(Polygon(pts).buffer(0), "tower", w * 0.8, w * 0.04, far)
    ob.rotation_euler = (math.pi / 2, 0, 0)
    ob.location = (x, y, 0)


for a in ((-78, 190, 9, 40, 0.5, 1), (-66, 196, 13, 27, 0.35, 2), (-52, 200, 7, 47, 0.2, 3), (-41, 204, 16, 18, 0.5, 4), (-95, 188, 18, 19, 0.5, 5),
          (61, 205, 8, 33, 0.55, 6), (72, 200, 15, 17, 0.4, 7), (88, 196, 6, 28, 0.3, 8)):
    tower(*a)

# ---------- Sky light and camera ----------

logo.sun("moon", (0.62, 0.50, -0.55), 1.25, (0.62, 0.83, 0.95), 3)
logo.sun("sky", (-0.3, 0.5, -0.8), 0.5, (0.45, 0.70, 0.78), 60)
cam = bpy.data.cameras.new("cam")
cam.lens = 25
cam.clip_end = 3000
co = bpy.data.objects.new("cam", cam)
co.location = (0.0, -27.5, ground_z(0, -27.5) + 1.25)
co.rotation_euler = (math.radians(101.5), 0, 0)
bpy.context.collection.objects.link(co)
sc.camera = co
sc.render.resolution_x, sc.render.resolution_y = WIDE, WIDE * 9 // 16
sc.view_layers[0].use_pass_z = True
# Keep the distance pass beside the picture, for the mist.
im = sc.render.image_settings
im.media_type = "MULTI_LAYER_IMAGE"
sc.render.filepath = os.path.join(OUT, "keyart.exr")
bpy.ops.render.render(write_still=True)
im.media_type = "IMAGE"
im.file_format = "PNG"
im.color_mode = "RGB"
bpy.data.images["Render Result"].save_render(os.path.join(OUT, "keyart.png"), scene=sc)
print("rendered keyart", flush=True)
