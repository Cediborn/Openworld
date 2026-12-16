"""Renders NAMAROTH's mark and lettering as carved stone (Blender, Cycles).

    python tools/brand/render_logo.py <out folder> [layer ...]

Layers: cold (the five stones, unlit), mark (the same, lit from within), word
(the whole name, its N lit from within). Needs the bpy and shapely modules.
make_brand.py turns the renders into the game's textures and icons.
"""
import math
import os
import sys

import bpy
from mathutils import Vector
from shapely.geometry.polygon import orient

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import shapes  # noqa: E402

OUT = os.path.abspath(sys.argv[1])
LAYERS = sys.argv[2:] or ["cold", "mark", "word"]
DEPTH, CUT = 9.0, 4.2          # thickness of the stones and width of their chiselled edge
HOLE_CUT = 1.4                 # the same round a hole in a stone of the mark (the heart)
MARK_VIEW = 160.0              # units across the square mark renders (the mark is 132 tall)
WORD_VIEW = (800.0, 160.0)     # units across the lettering render


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 96
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "8"
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - High Contrast"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.32, 0.42, 0.46, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.16
    return sc


def stone_material():
    m = bpy.data.materials.new("stone")
    m.use_nodes = True
    nt = m.node_tree
    n, ln = nt.nodes, nt.links
    bsdf = n["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.62
    geo = n.new("ShaderNodeNewGeometry")
    co = n.new("ShaderNodeNewGeometry").outputs["Position"]

    def noise(scale, detail=8.0, rough=0.6):
        x = n.new("ShaderNodeTexNoise")
        x.inputs["Scale"].default_value = scale
        x.inputs["Detail"].default_value = detail
        x.inputs["Roughness"].default_value = rough
        ln.new(co, x.inputs["Vector"])
        return x.outputs["Fac"]

    def ramp(src, *stops):
        r = n.new("ShaderNodeValToRGB")
        while len(r.color_ramp.elements) < len(stops):
            r.color_ramp.elements.new(0.5)
        for e, (p, c) in zip(r.color_ramp.elements, stops):
            e.position = p
            e.color = (*c, 1)
        ln.new(src, r.inputs["Fac"])
        return r.outputs["Color"]

    def mix(a, b, fac, mode="MIX"):
        x = n.new("ShaderNodeMix")
        x.data_type = "RGBA"
        x.blend_type = mode
        ln.new(a, x.inputs[6])
        ln.new(b, x.inputs[7])
        if isinstance(fac, float):
            x.inputs[0].default_value = fac
        else:
            ln.new(fac, x.inputs[0])
        return x.outputs[2]

    # Pale weathered limestone, stained grey-green in patches.
    base = ramp(noise(0.035), (0.3, (0.26, 0.235, 0.19)), (0.52, (0.50, 0.46, 0.37)), (0.75, (0.70, 0.65, 0.53)))
    stain = ramp(noise(0.022, 10, 0.7), (0.5, (1, 1, 1)), (0.68, (0.50, 0.60, 0.555)))
    col = mix(base, stain, 0.8, "MULTIPLY")
    speck = ramp(noise(0.9, 4, 0.7), (0.34, (0.45, 0.43, 0.40)), (0.5, (1, 1, 1)))
    col = mix(col, speck, 0.7, "MULTIPLY")
    # Worn edges catch pale dust, hollows hold dark.
    wear = ramp(geo.outputs["Pointiness"], (0.42, (0.22, 0.21, 0.19)), (0.5, (1, 1, 1)), (0.56, (1.0, 1.0, 1.0)))
    col = mix(col, wear, 0.85, "MULTIPLY")
    ln.new(col, bsdf.inputs["Base Color"])
    b1 = n.new("ShaderNodeBump")
    b1.inputs["Strength"].default_value = 0.35
    b1.inputs["Distance"].default_value = 0.8
    ln.new(noise(0.28, 12, 0.68), b1.inputs["Height"])
    b2 = n.new("ShaderNodeBump")
    b2.inputs["Strength"].default_value = 0.2
    b2.inputs["Distance"].default_value = 0.5
    ln.new(noise(1.6, 6, 0.7), b2.inputs["Height"])
    ln.new(b1.outputs["Normal"], b2.inputs["Normal"])
    ln.new(b2.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def plate(strength):
    """The light behind the stones. It lights their broken faces but is not drawn
    itself: make_brand.py paints it, so the game can dim, light and pulse it."""
    m = bpy.data.materials.new("light")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    e = nt.nodes.new("ShaderNodeEmission")
    e.inputs[0].default_value = (1.0, 0.40, 0.055, 1)
    e.inputs[1].default_value = strength
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(e.outputs[0], o.inputs[0])
    ob = solid(shapes.body().buffer(-1.2, join_style=2), "light", 1.0, 0.1, m, -4.0)
    ob.visible_camera = False


def inset(ring, d):
    """A closed ring (stone on its left) moved d into the stone, corner for corner."""
    out = []
    n = len(ring)
    for i in range(n):
        (ax, ay), (bx, by), (cx, cy) = ring[i - 1], ring[i], ring[(i + 1) % n]
        ux, uy, vx, vy = bx - ax, by - ay, cx - bx, cy - by
        lu, lv = math.hypot(ux, uy), math.hypot(vx, vy)
        ux, uy, vx, vy = ux / lu, uy / lu, vx / lv, vy / lv
        k = d / max(0.12, 1 + ux * vx + uy * vy)
        out.append((bx - (uy + vy) * k, by + (ux + vx) * k))
    return out


def solid(g, name, depth, cut, mat, z=0.0, hole_cut=None):
    """A polygon raised into a stone with one chiselled facet round its edge, holes included."""
    import bmesh
    from mathutils.geometry import tessellate_polygon
    bm = bmesh.new()
    for p in (g.geoms if hasattr(g, "geoms") else [g]):
        p = orient(p, 1.0)
        rings = [list(r.coords)[:-1] for r in [p.exterior, *p.interiors]]
        tops, lows = [], []
        for k, ring in enumerate(rings):
            c = cut if k == 0 or hole_cut is None else hole_cut
            rows = [[bm.verts.new((x, y, h)) for x, y in pts] for pts, h in
                    ((ring, 0.0), (ring, depth - c * 0.8), (inset(ring, c), depth))]
            for lo, hi in zip(rows, rows[1:]):
                for i in range(len(ring)):
                    j = (i + 1) % len(ring)
                    bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
            lows.append(rows[0])
            tops.append(rows[2])
        for cap, flip in ((tops, False), (lows, True)):
            flat = [v for r in cap for v in r]
            for tri in tessellate_polygon([[Vector((v.co.x, v.co.y, 0)) for v in r] for r in cap]):
                bm.faces.new([flat[i] for i in (reversed(tri) if flip else tri)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.location.z = z
    me.materials.append(mat)
    return ob


def weather(ob, voxel):
    """Dense mesh, then chipped and worn by two noises."""
    r = ob.modifiers.new("r", "REMESH")
    r.mode = "VOXEL"
    r.voxel_size = voxel
    for i, (kind, size, strength) in enumerate((("CLOUDS", 11.0, 1.7), ("CLOUDS", 3.0, 0.5))):
        t = bpy.data.textures.new("t%d" % i, kind)
        t.noise_scale = size
        t.noise_depth = 2
        t.noise_type = "HARD_NOISE"
        d = ob.modifiers.new("d%d" % i, "DISPLACE")
        d.texture = t
        d.texture_coords = "GLOBAL"
        d.strength = strength
        d.mid_level = 0.5


def sun(name, d, power, color, soft):
    li = bpy.data.lights.new(name, "SUN")
    li.energy = power
    li.color = color
    li.angle = math.radians(soft)
    ob = bpy.data.objects.new(name, li)
    ob.rotation_euler = Vector(d).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(ob)


def shoot(sc, cx, view, px, path):
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    cam.ortho_scale = max(view)
    cam.clip_end = 2000
    ob = bpy.data.objects.new("cam", cam)
    ob.location = (cx, 0, 400)
    bpy.context.collection.objects.link(ob)
    sc.camera = ob
    sc.render.resolution_x, sc.render.resolution_y = px
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def lights():
    """Low daylight from the upper left, cold sky along the right, a faint warm return from below."""
    sun("key", (0.72, -0.62, -0.62), 3.1, (1.0, 0.95, 0.86), 9)
    sun("rake", (-0.9, -0.25, -0.30), 0.9, (0.50, 0.80, 0.88), 14)
    sun("ember", (0.0, 0.95, -0.30), 0.55, (1.0, 0.60, 0.28), 20)


for layer in [x for x in LAYERS if x != "none"]:
    sc = reset()
    mat = stone_material()
    path = os.path.join(OUT, layer + ".png")
    items = shapes.word() if layer == "word" else [("N", shapes.mark())]
    for c, g in [(c, g) for c, gs in items for g in gs]:
        weather(solid(g, "stone", DEPTH, CUT, mat, 0.0, HOLE_CUT if c == "N" else None), 0.3 if layer != "word" else 0.42)
    if layer != "cold":
        plate(30.0)
    if layer == "word":
        cx = (max(g.bounds[2] for _, gs in items for g in gs) - 54.0) / 2
        lights()
        shoot(sc, cx, WORD_VIEW, (3200, 640), path)
    else:
        lights()
        shoot(sc, 0.0, (MARK_VIEW, MARK_VIEW), (1024, 1024), path)
    print("rendered", path, flush=True)
