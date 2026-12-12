"""Renders a refmodel mesh (.npz + .png texture) from several angles with Cycles.

Usage: /tmp/bpyenv/bin/python preview.py mesh.npz out.png [angles...]
"""
import sys

import bpy
import numpy as np


def main(npz, out, angles=(30, 90, 150, 0)):
    d = np.load(npz)
    tex = npz.replace(".npz", ".png")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    verts = d["verts"]
    # Model space (y up, -z forward) -> Blender (z up): (x, y, z) -> (x, -z, y)
    bv = np.stack([verts[:, 0], -verts[:, 2], verts[:, 1]], 1)
    me = bpy.data.meshes.new("m")
    me.from_pydata(bv.tolist(), [], d["faces"].tolist())
    uvl = me.uv_layers.new()
    uv = d["uv"]
    loops = np.array([l.vertex_index for l in me.loops])
    uvl.data.foreach_set("uv", np.stack([uv[loops, 0], 1.0 - uv[loops, 1]], 1).ravel())
    for p in me.polygons:
        p.use_smooth = True
    ob = bpy.data.objects.new("m", me)
    sc.collection.objects.link(ob)
    mat = bpy.data.materials.new("m")
    mat.use_nodes = True
    nt = mat.node_tree
    img = bpy.data.images.load(tex)
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = img
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.6
    nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    me.materials.append(mat)
    h = bv[:, 2].max()
    L = max(np.ptp(bv[:, 1]), h)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (0.8, 0.2, 0.6)
    sc.collection.objects.link(sun)
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.5, 0.55, 0.6, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.7
    sc.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = L * 1.15
    sc.collection.objects.link(cam)
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 16
    sc.cycles.device = "CPU"
    sc.render.resolution_x = 640
    sc.render.resolution_y = 480
    sc.render.film_transparent = False
    import math
    from PIL import Image
    tiles = []
    for a in angles:
        r = math.radians(a)
        # Angle measured like refmodel: 0 = in front of the model (model faces -Z -> Blender +Y).
        cam.location = (-math.sin(r) * 6, math.cos(r) * 6, h * 0.5 + 0.6)
        direction = -np.array(cam.location) + np.array([0, 0, h * 0.5])
        rot = direction_to_euler(direction)
        cam.rotation_euler = rot
        sc.render.filepath = f"/tmp/_prev_{a}.png"
        bpy.ops.render.render(write_still=True)
        tiles.append(Image.open(sc.render.filepath).convert("RGB"))
    W = sum(t.width for t in tiles)
    o = Image.new("RGB", (W, tiles[0].height))
    x = 0
    for t in tiles:
        o.paste(t, (x, 0))
        x += t.width
    o.save(out)


def direction_to_euler(d):
    from mathutils import Vector
    return Vector(d).to_track_quat("-Z", "Y").to_euler()


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    ang = [float(a) for a in args[2:]] or (30, 90, 150, 0)
    main(args[0], args[1], ang)
