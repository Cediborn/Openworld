"""Things you can pick up off the ground, modelled in Blender: a stone, a
fallen branch, a cluster of mushrooms, a herb (yarrow), a wildflower, a
glowcap, a moonbell, a frost shard and an ember shard. One .glb, one object
per kind (named by kind), each small and few hundred faces at most, so
Pickups (scripts/pickups.gd) can show a few dozen around you cheaply.

Run: python3 game/tools/blender/pickups.py   (bpy installed)
"""
import math
import os
import random
import bpy
import bmesh
from mathutils import Matrix, Vector, noise

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "props", "pickups.glb")
R = random.Random(9)


def mat(name, color, rough=0.8, emit=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1.0)
        b.inputs["Emission Strength"].default_value = emit
    return m


def tag(r, mi):
    for f in {f for v in r["verts"] for f in v.link_faces}:
        f.material_index = mi


def lumpy(bm, c, s, amount, mi=0, sub=2, seed=0.0):
    r = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    for v in r["verts"]:
        v.co *= 1.0 + amount * noise.noise(v.co * 2.3 + Vector((seed, 0, 0)))
        v.co = Matrix.Diagonal((*s, 1.0)).to_3x3() @ v.co + c
    tag(r, mi)


def cyl(bm, a, b, r1, r2, mi, segs=6):
    d = b - a
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r1, radius2=r2, depth=d.length,
                              matrix=Matrix.Translation((a + b) * 0.5) @ d.to_track_quat("Z", "Y").to_matrix().to_4x4())
    tag(r, mi)


def petal_ring(bm, c, n, length, width, tilt, mi):
    for k in range(n):
        a = k / n * math.tau
        r = bmesh.ops.create_cube(bm, size=1.0)
        m = Matrix.Translation(c) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(tilt, 4, "X") @ Matrix.Translation((0, length * 0.5, 0)) @ Matrix.Diagonal((width, length, 0.004, 1.0))
        bmesh.ops.transform(bm, matrix=m, verts=r["verts"])
        tag(r, mi)


def make(name, fn, mats):
    bm = bmesh.new()
    fn(bm)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    for m in mats:
        o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def stone(bm):
    lumpy(bm, Vector((0, 0, 0.06)), (0.13, 0.1, 0.075), 0.25, 0, 2, 1.0)


def branch(bm):
    a = Vector((-0.45, 0, 0.04))
    b = Vector((0.45, 0.05, 0.035))
    cyl(bm, a, b, 0.035, 0.022, 0, 7)
    cyl(bm, Vector((0.05, 0.02, 0.04)), Vector((0.25, 0.22, 0.06)), 0.018, 0.008, 0, 5)
    cyl(bm, Vector((-0.2, -0.01, 0.04)), Vector((-0.35, -0.18, 0.05)), 0.014, 0.006, 0, 5)
    for k in range(5):
        lumpy(bm, Vector((0.28 + k * 0.03, 0.24, 0.07)), (0.03, 0.02, 0.005), 0.2, 1, 1, k)


def mushrooms(bm):
    for k, (x, y, h, r) in enumerate([(0, 0, 0.11, 0.06), (0.07, 0.04, 0.07, 0.04), (-0.05, 0.06, 0.05, 0.03)]):
        cyl(bm, Vector((x, y, 0)), Vector((x, y, h)), r * 0.35, r * 0.3, 0, 6)
        lumpy(bm, Vector((x, y, h)), (r, r, r * 0.55), 0.05, 1, 2, k)


def herb(bm):
    for k in range(7):
        a = k / 7 * math.tau + R.uniform(-0.2, 0.2)
        top = Vector((math.cos(a) * 0.06, math.sin(a) * 0.06, R.uniform(0.18, 0.26)))
        cyl(bm, Vector((0, 0, 0)), top, 0.006, 0.004, 0, 4)
        for j in range(3):
            lumpy(bm, top * (0.4 + j * 0.2) + Vector((math.cos(a + 1.5) * 0.03, math.sin(a + 1.5) * 0.03, 0)), (0.035, 0.012, 0.004), 0.1, 0, 1, j)
        lumpy(bm, top + Vector((0, 0, 0.01)), (0.03, 0.03, 0.01), 0.3, 1, 1, k)   # the white flower head


def flower(bm):
    for k in range(3):
        x, y = R.uniform(-0.05, 0.05), R.uniform(-0.05, 0.05)
        top = Vector((x, y, R.uniform(0.17, 0.25)))
        cyl(bm, Vector((x * 0.5, y * 0.5, 0)), top, 0.005, 0.004, 0, 4)
        petal_ring(bm, top, 6, 0.03, 0.016, 1.2, 1)
        lumpy(bm, top + Vector((0, 0, 0.005)), (0.01, 0.01, 0.008), 0.0, 2, 1, k)


def glowcap(bm):
    for k, (x, y, h, r) in enumerate([(0, 0, 0.14, 0.05), (0.06, 0.03, 0.09, 0.035), (-0.04, 0.05, 0.07, 0.03), (0.02, -0.06, 0.05, 0.025)]):
        cyl(bm, Vector((x, y, 0)), Vector((x, y, h)), r * 0.3, r * 0.25, 0, 6)
        lumpy(bm, Vector((x, y, h)), (r, r, r * 0.7), 0.05, 1, 2, k)


def moonbell(bm):
    cyl(bm, Vector((0, 0, 0)), Vector((0, 0, 0.28)), 0.006, 0.004, 0, 4)
    for k in range(3):
        a = k / 3 * math.tau
        p = Vector((math.cos(a) * 0.05, math.sin(a) * 0.05, 0.22 - k * 0.04))
        cyl(bm, Vector((0, 0, p.z + 0.04)), p, 0.003, 0.003, 0, 3)
        r = bmesh.ops.create_cone(bm, cap_ends=False, segments=8, radius1=0.028, radius2=0.008, depth=0.04,
                                  matrix=Matrix.Translation(p - Vector((0, 0, 0.015))))
        tag(r, 1)


def shard(bm, mi=0):
    for k in range(4):
        a = k * 1.7
        h = R.uniform(0.12, 0.28)
        tip = Vector((math.cos(a) * 0.05, math.sin(a) * 0.05, h))
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=5, radius1=0.035, radius2=0.0, depth=h,
                                  matrix=Matrix.Translation(Vector((math.cos(a) * 0.03, math.sin(a) * 0.03, h * 0.45))) @ tip.to_track_quat("Z", "Y").to_matrix().to_4x4())
        tag(r, mi)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rock = mat("Rock", (0.42, 0.4, 0.37), 0.9)
    bark = mat("Bark", (0.27, 0.18, 0.11), 0.9)
    leaf = mat("Leaf", (0.24, 0.35, 0.12), 0.8)
    stem = mat("Stem", (0.33, 0.45, 0.2), 0.8)
    cap = mat("Cap", (0.55, 0.3, 0.15), 0.6)
    white = mat("White", (0.9, 0.88, 0.8), 0.8)
    petal = mat("Petal", (0.75, 0.28, 0.5), 0.6)
    yellow = mat("Yellow", (0.95, 0.75, 0.15), 0.6)
    glow = mat("Glow", (0.35, 0.95, 0.85), 0.4, 2.0)
    moon = mat("Moon", (0.55, 0.7, 1.0), 0.4, 1.5)
    frost = mat("Frost", (0.7, 0.88, 1.0), 0.1, 0.4)
    ember = mat("Ember", (1.0, 0.35, 0.08), 0.4, 2.5)
    make("stone", stone, [rock])
    make("branch", branch, [bark, leaf])
    make("mushrooms", mushrooms, [white, cap])
    make("herb", herb, [stem, white])
    make("flower", flower, [stem, petal, yellow])
    make("glowcap", glowcap, [white, glow])
    make("moonbell", moonbell, [stem, moon])
    make("frost_shard", shard, [frost])
    make("ember_shard", shard, [ember])
    for o in bpy.context.scene.objects:
        o.select_set(True)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(OUT), export_format="GLB", use_selection=True, export_apply=True)
    print("wrote", os.path.abspath(OUT), sum(len(o.data.polygons) for o in bpy.context.scene.objects), "faces")
