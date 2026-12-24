"""Paints the cut-stone model of a great building onto its plain distant version.

On phones the cut stones only draw within 48 m, so most of the time you see the plain
version: bare walls with holes for windows, which looked unfinished. This bakes what
the stonework looks like (courses, quoins, cornices, window frames, slates, the shade
in the corners) into one small picture per building, laid over the same few thousand
triangles. Same shape, same cost to draw, one material instead of five.

Run (Blender's Python module; pip install bpy), then import in Godot:
    python bake_far.py [valcourt swanmere church]
Reads  game/assets/sites/<name>.glb and <name>_far.glb (plain, from <name>.py).
Writes <name>_far.glb with a UV map, <name>_far_albedo.png and _far_glow.png (white
where a lit window shows at night). Run it once on a fresh <name>_far.glb: a painted
one has no slots left to paint.
"""
import logging
import math
import os
import sys

import bpy
import bmesh  # (only there once bpy is)

logging.disable(logging.INFO)
HERE = os.path.dirname(os.path.abspath(__file__))
SITES = os.path.join(HERE, "..", "..", "assets", "sites")
TEX = os.path.join(HERE, "..", "..", "assets", "vendor", "polyhaven", "textures")

# What the game dresses each slot in (scripts/stone_model.gd, chateau.gd, palace.gd,
# church.gd): texture, tint, repeats per metre.
COMMON = {
    "timber": ("dark_wooden_planks", (0.8, 0.66, 0.52), 0.9), "metal": (None, (1, 1, 1), 1), "paint": (None, (1, 1, 1), 1),
    "slate": ("roof_slates_02", (0.72, 0.8, 0.9), 0.29), "glass": (None, (0.2, 0.26, 0.31), 1), "leaf": ("leafy_grass", (0.95, 1.0, 0.85), 1.1),
    "lantern": (None, (0.95, 0.85, 0.6), 1), "water": (None, (0.18, 0.3, 0.32), 1), "stain": (None, (0.05, 0.07, 0.16), 1),
}
SITE = {
    "valcourt": {"size": 1024, "slots": {"ashlar": ("medieval_wall_01", (1.12, 1.14, 1.16), 0.45), "stone": ("white_plaster_rough_01", (1.0, 0.96, 0.88), 0.3)}},
    "swanmere": {"size": 1024, "slots": {"ashlar": ("medieval_wall_01", (0.93, 0.95, 0.97), 0.45), "stone": ("medieval_blocks_03", (0.86, 0.86, 0.84), 0.35),
                                         "plaster": ("white_plaster_rough_01", (1.05, 0.98, 0.86), 0.35), "pave": ("cobblestone_floor_05", (0.9, 0.87, 0.8), 0.4)}},
    "church": {"size": 1024, "slots": {"ashlar": ("medieval_wall_01", (0.93, 0.93, 0.92), 0.45), "stone": ("medieval_wall_01", (0.90, 0.88, 0.83), 0.45)}},
}
KEEP = ("leaf", "water", "lantern", "stain", "day")   # these far pieces stay as they are


def lin(c):
    return tuple((x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c)


def material(slot, spec, what):
    """what: "albedo" (texture x tint x vertex colour x shade) or "glow" (white = glass)."""
    m = bpy.data.materials.new("%s_%s" % (slot, what))
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs[0])
    if what == "glow":
        em.inputs[0].default_value = (1, 1, 1, 1) if slot == "glass" else (0, 0, 0, 1)
        return m
    tex, tint, scale = spec
    col = nt.nodes.new("ShaderNodeRGB")
    col.outputs[0].default_value = (*lin(tint), 1)
    src = col.outputs[0]
    if tex and os.path.exists(os.path.join(TEX, tex, "albedo.jpg")):
        geo = nt.nodes.new("ShaderNodeNewGeometry")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Scale"].default_value = (scale, scale, scale)
        nt.links.new(geo.outputs["Position"], mp.inputs[0])
        im = nt.nodes.new("ShaderNodeTexImage")
        im.image = bpy.data.images.load(os.path.join(TEX, tex, "albedo.jpg"), check_existing=True)
        im.projection = "BOX"
        im.projection_blend = 0.15
        nt.links.new(mp.outputs[0], im.inputs[0])
        src = _mul(nt, src, im.outputs[0])
    if slot not in ("glass", "lantern", "water", "stain"):
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Color"
        src = _mul(nt, src, vc.outputs[0])
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 8
    ao.inputs["Distance"].default_value = 1.8
    ramp = nt.nodes.new("ShaderNodeMapRange")   # shade, but never black
    ramp.inputs["To Min"].default_value = 0.34
    nt.links.new(ao.outputs["AO"], ramp.inputs[0])
    src = _mul(nt, src, ramp.outputs[0])
    nt.links.new(src, em.inputs[0])
    return m


def _mul(nt, a, b):
    n = nt.nodes.new("ShaderNodeMix")
    n.data_type = "RGBA"
    n.blend_type = "MULTIPLY"
    n.inputs[0].default_value = 1.0
    nt.links.new(a, n.inputs[6])
    nt.links.new(b, n.inputs[7])
    return n.outputs[2]


def bake(name):
    cfg = SITE[name]
    slots = {**COMMON, **cfg["slots"]}
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 6
    bpy.ops.import_scene.gltf(filepath=os.path.join(SITES, name + "_far.glb"))
    far_all = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.ops.import_scene.gltf(filepath=os.path.join(SITES, name + ".glb"))
    near = [o for o in bpy.data.objects if o.type == "MESH" and o not in far_all]
    for o in list(near):
        if o.name.startswith("In") or o.name.split("_")[2].split(".")[0] in ("day", "stainin", "leaf", "water"):
            near.remove(o)
            bpy.data.objects.remove(o)
    # The far pieces to be painted, joined chunk by chunk.
    chunks = {}
    for o in far_all:
        part = o.name.split(".")[0].split("_")
        if part[1] == "far" and part[2] not in KEEP:
            chunks.setdefault(part[0], []).append(o)
    far = []
    for c, objs in chunks.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
            o.data.materials.clear()
        bpy.context.view_layer.objects.active = objs[0]
        if len(objs) > 1:
            bpy.ops.object.join()
        o = bpy.context.view_layer.objects.active
        o.name = c + "_far_baked"
        o.data.name = o.name
        far.append(o)
    # Undersides are never seen from where this version shows.
    for o in far:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z < -0.6], context="FACES")
        bm.to_mesh(o.data)
        bm.free()
    # One sheet for them all: each flat piece of wall or roof its own island.
    bpy.ops.object.select_all(action="DESELECT")
    for o in far:
        o.select_set(True)
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
    bpy.context.view_layer.objects.active = far[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.002)
    bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=0.0, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="ADD", margin=0.0016, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    size = cfg["size"]
    area = sum(p.area for o in far for p in o.data.polygons)
    used = 0.0
    for o in far:
        uv = o.data.uv_layers.active.data
        for p in o.data.polygons:
            pts = [uv[i].uv for i in p.loop_indices]
            used += abs(sum(a.x * b.y - b.x * a.y for a, b in zip(pts, pts[1:] + pts[:1]))) * 0.5
    print("%s: %d pieces, %d triangles, %.0f m2, %.0f%% of the sheet, %.1f pixels a metre" % (name, len(far), sum(len(p.vertices) - 2 for o in far for p in o.data.polygons), area, used * 100, size * math.sqrt(used / area)))

    for what in ("albedo", "glow"):
        img = bpy.data.images.new("%s_%s" % (name, what), size, size, alpha=False)
        img.colorspace_settings.name = "sRGB" if what == "albedo" else "Non-Color"
        mats = {}
        for o in near:
            s = o.name.split("_")[2].split(".")[0]
            if s not in mats:
                mats[s] = material(s, slots.get(s, (None, (0.6, 0.6, 0.6), 1)), what)
            o.data.materials.clear()
            o.data.materials.append(mats[s])
            for p in o.data.polygons:
                p.material_index = 0
        target = bpy.data.materials.new("target_" + what)
        target.use_nodes = True
        node = target.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = img
        target.node_tree.nodes.active = node
        for o in far:
            o.data.materials.clear()
            o.data.materials.append(target)
            for p in o.data.polygons:
                p.material_index = 0
        # All the pieces painted as one: the near model is then only prepared once.
        bpy.ops.object.select_all(action="DESELECT")
        for o in far:
            c = o.copy()
            c.data = o.data.copy()
            bpy.context.collection.objects.link(c)
            c.select_set(True)
            bpy.context.view_layer.objects.active = c
            o.hide_render = True
        if len(far) > 1:
            bpy.ops.object.join()
        whole = bpy.context.view_layer.objects.active
        for n in near:
            n.select_set(True)
        bpy.context.view_layer.objects.active = whole
        bpy.ops.object.bake(type="EMIT", use_selected_to_active=True, cage_extrusion=1.1, max_ray_distance=2.4,
                            margin=5, margin_type="EXTEND", use_clear=False)
        bpy.data.objects.remove(whole)
        for q in far:
            q.hide_render = False
        path = os.path.join(SITES, "%s_far_%s.png" % (name, what))
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        print("  wrote", os.path.basename(path), os.path.getsize(path) // 1024, "KB")

    for o in list(bpy.data.objects):
        if o.type != "MESH" or o in near:
            bpy.data.objects.remove(o)
    for o in bpy.data.objects:
        if o.name.endswith("_far_baked"):
            o.data.materials.clear()
            while o.data.color_attributes:
                o.data.color_attributes.remove(o.data.color_attributes[0])
    bpy.ops.export_scene.gltf(filepath=os.path.join(SITES, name + "_far.glb"), export_format="GLB", export_materials="NONE", export_tangents=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_apply=False)
    print("  wrote %s_far.glb %d KB" % (name, os.path.getsize(os.path.join(SITES, name + "_far.glb")) // 1024))


if __name__ == "__main__":
    for n in sys.argv[1:] or SITE:
        bake(n)
