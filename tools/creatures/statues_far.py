"""The light versions of the golden people in the treasury, for the crowd: each is poured full (voxels), smoothed and
taken down to about 1100 triangles, with the light and dark of the full one in its corners.

    godot --headless --path game -s res://tools/bake_statues.gd ; ~/bpyenv/bin/python tools/creatures/statues_far.py
    -> game/assets/statues/paid_far.glb (one mesh each: Paid0, Paid1...)       Author: Claude (NAMAROTH).
"""
import glob
import os

import bpy
import numpy as np
from mathutils import kdtree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "statues", "paid_far.glb")
TRIS = 1100

bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("PaintedGold")
for i in range(len(glob.glob("/tmp/statue_*.bin"))):
    b = open("/tmp/statue_%d.bin" % i, "rb").read()
    nv, ni = np.frombuffer(b, "<u4", 2)
    v = np.frombuffer(b, "<f4", nv * 3, 8).reshape(-1, 3)
    c = np.frombuffer(b, "<f4", nv * 4, 8 + nv * 12).reshape(-1, 4)
    f = np.frombuffer(b, "<i4", ni, 8 + nv * 28).reshape(-1, 3)
    w = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1)           # Blender's z is up
    me = bpy.data.meshes.new("Paid%d" % i)
    me.from_pydata(w.tolist(), [], f.tolist())
    ob = bpy.data.objects.new("Paid%d" % i, me)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.objects.active = ob
    for kind, set_ in (("SOLIDIFY", dict(thickness=0.03, offset=0.0)), ("REMESH", dict(mode="VOXEL", voxel_size=0.017)), ("SMOOTH", dict(iterations=2, factor=0.5))):
        m = ob.modifiers.new(kind, kind)
        for k, q in set_.items():
            setattr(m, k, q)
        bpy.ops.object.modifier_apply(modifier=kind)
    n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    m = ob.modifiers.new("D", "DECIMATE")
    m.ratio = TRIS / n
    bpy.ops.object.modifier_apply(modifier="D")
    me = ob.data
    kd = kdtree.KDTree(len(w))
    for k, p in enumerate(w):
        kd.insert(p, k)
    kd.balance()
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    for p in me.vertices:
        near = kd.find_n(p.co, 5)
        q = np.mean([c[k] for _, k, _ in near], 0)
        col.data[p.index].color = (*q[:3], 1.0)
    me.color_attributes.render_color_index = 0
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(mat)
    print("Paid%d" % i, n, "->", sum(len(p.vertices) - 2 for p in me.polygons))
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_normals=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT", export_yup=True)
