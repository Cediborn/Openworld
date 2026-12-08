"""Castle furniture for Swanmere and Valcourt, modelled in Blender.

Run with Blender's Python (Blender 4.2+ / the `bpy` module):
    python game/tools/blender/castle_furniture.py
Writes into game/assets/furniture/:
  grand_bed.glb         a carved four-poster: turned posts, canopy with valance and
                        tied curtains, arched headboard with a gilt inlay, mattress,
                        quilt with a turned-down sheet, two pillows and a bolster
  grand_chair_seat.glb  turned legs, stretchers, a padded seat (seat top 0.49 m)
  grand_chair_back.glb  stiles, a carved crest rail and a padded panel, 1 m tall
                        (the game stretches it to each chair's back height)
  grand_table.glb       a moulded top on carved trestles with a stretcher and a
                        cloth runner, 1.6 m long (stretched for longer tables)
  chandelier.glb        two wrought-iron hoops on chains, eight cups with candles
and the editable sources in tools/blender_source/castle_furniture.blend.

Sizes match scripts/furniture.gd's own furniture exactly (bed 1.3 x 2.1 with
the quilt top at 0.66; seat top 0.49; table top 0.84, 0.9 deep; chandelier
radius 1), so sitting and lying work unchanged. Material slots (Wood, Linen,
Quilt, Canopy, Gold, Iron, Cushion, Runner, Wax, Flame) are given the game's
shared materials by name (Furniture.grand_material), so the files carry
geometry only. Blender -Y is the game's +Z (the foot of the bed, a chair's
front).
"""
import bpy, bmesh, math, os
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "furniture"))
SRC = os.path.normpath(os.path.join(HERE, "..", "..", "..", "tools", "blender_source"))
MATS = {}


def materials():
    cols = {"Wood": (0.3, 0.18, 0.1), "Linen": (0.9, 0.88, 0.82), "Quilt": (0.5, 0.1, 0.12), "Canopy": (0.35, 0.06, 0.08),
            "Gold": (0.8, 0.6, 0.25), "Iron": (0.08, 0.08, 0.09), "Cushion": (0.55, 0.08, 0.1), "Runner": (0.45, 0.1, 0.12),
            "Wax": (0.95, 0.92, 0.82), "Flame": (1.0, 0.75, 0.35)}
    for k, c in cols.items():
        m = bpy.data.materials.new(k)
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*c, 1.0)
        MATS[k] = m


def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)


def finish(ob, mat, bevel=0.0):
    ob.data.materials.append(MATS[mat])
    if bevel > 0:
        mod = ob.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return ob


def box(c0, c1, mat, bevel=0.0):
    c0, c1 = Vector(c0), Vector(c1)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(c0 + c1) / 2)
    ob = bpy.context.active_object
    ob.scale = (abs(c1.x - c0.x), abs(c1.y - c0.y), abs(c1.z - c0.z))
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(ob, mat, bevel)


def turned(x, y, z0, z1, r, mat, rings=3):
    """A turned post: a shaft with beads and a foot, z0..z1."""
    h = z1 - z0
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=r, depth=h, location=(x, y, z0 + h / 2))
    obs = [finish(bpy.context.active_object, mat)]
    for k in range(rings):
        z = z0 + h * (0.12 + 0.76 * k / max(rings - 1, 1))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=6, radius=r * 1.45, location=(x, y, z))
        b = bpy.context.active_object
        b.scale = (1, 1, 0.45)
        obs.append(finish(b, mat))
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=r * 1.35, depth=min(0.12, h * 0.2), location=(x, y, z0 + min(0.06, h * 0.1)))
    obs.append(finish(bpy.context.active_object, mat))
    return obs


def rounded(c, size, mat, smooth=1):
    """A soft block (pillow, cushion): a subdivided cube."""
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=c)
    ob = bpy.context.active_object
    ob.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    mod = ob.modifiers.new("sub", "SUBSURF")
    mod.levels = smooth
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=mod.name)
    return finish(ob, mat)


def arch_panel(x0, x1, y0, y1, z0, z1, rise, mat):
    """A board whose top edge is an arch rising `rise` in the middle (headboards, crest rails)."""
    bm = bmesh.new()
    n = 10
    front, back = [], []
    pts = [(x0, z0)] + [(x0 + (x1 - x0) * i / n, z1 + rise * math.sin(math.pi * i / n)) for i in range(n + 1)] + [(x1, z0)]
    for (x, z) in pts:
        front.append(bm.verts.new((x, y0, z)))
        back.append(bm.verts.new((x, y1, z)))
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new([front[i], back[i], back[j], front[j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("arch")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("arch", me)
    bpy.context.collection.objects.link(ob)
    return finish(ob, mat)


def grand_bed():
    hw, hl = 0.65, 1.05
    box((-hw, -hl, 0.12), (hw, hl, 0.43), "Wood", 0.02)                       # bed frame (rails)
    box((-hw + 0.05, -hl + 0.05, 0.43), (hw - 0.05, hl - 0.05, 0.6), "Linen", 0.03)   # mattress
    # Quilt over the foot two-thirds, hanging over the sides; the sheet turned down over it.
    box((-hw - 0.02, -hl + 0.02, 0.6), (hw + 0.02, 0.45, 0.66), "Quilt", 0.02)
    for s in (-1, 1):
        box((s * hw - 0.02, -hl + 0.02, 0.35), (s * hw + 0.02, 0.45, 0.66), "Quilt")
    box((-hw, 0.45, 0.6), (hw, 0.62, 0.665), "Linen", 0.015)
    for s in (-1, 1):
        rounded((s * 0.3, 0.8, 0.69), (0.52, 0.32, 0.14), "Linen")
    rounded((0, 0.62, 0.68), (1.05, 0.16, 0.12), "Quilt")                      # bolster
    # Four turned posts; a carved, arched headboard with a gilt inlay; a low footboard.
    for sx in (-1, 1):
        for sy in (-1, 1):
            turned(sx * (hw + 0.02), sy * (hl + 0.02), 0.0, 2.3, 0.045, "Wood", 4)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.07, location=(sx * (hw + 0.02), sy * (hl + 0.02), 2.36))
            finish(bpy.context.active_object, "Gold")
    arch_panel(-hw, hw, hl - 0.03, hl + 0.03, 0.43, 1.45, 0.18, "Wood")
    arch_panel(-hw * 0.7, hw * 0.7, hl - 0.045, hl - 0.03, 0.75, 1.3, 0.12, "Gold")
    box((-hw, -hl - 0.03, 0.43), (hw, -hl + 0.03, 0.8), "Wood", 0.01)
    # Canopy: rails, a fabric top, a valance all round, curtains gathered at the head posts.
    for sy in (-1, 1):
        box((-hw - 0.05, sy * (hl + 0.02) - 0.03, 2.22), (hw + 0.05, sy * (hl + 0.02) + 0.03, 2.28), "Wood")
    for sx in (-1, 1):
        box((sx * (hw + 0.02) - 0.03, -hl - 0.05, 2.22), (sx * (hw + 0.02) + 0.03, hl + 0.05, 2.28), "Wood")
    box((-hw - 0.05, -hl - 0.05, 2.28), (hw + 0.05, hl + 0.05, 2.31), "Canopy")
    for sy in (-1, 1):
        box((-hw - 0.07, sy * (hl + 0.07) - 0.01, 1.98), (hw + 0.07, sy * (hl + 0.07) + 0.01, 2.3), "Canopy")
    for sx in (-1, 1):
        box((sx * (hw + 0.07) - 0.01, -hl - 0.07, 1.98), (sx * (hw + 0.07) + 0.01, hl + 0.07, 2.3), "Canopy")
    for sx in (-1, 1):
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.2, radius2=0.06, depth=1.95, location=(sx * (hw + 0.1), hl - 0.05, 1.0))
        c = bpy.context.active_object
        c.scale = (1, 0.6, 1)
        finish(c, "Canopy")
        bpy.ops.mesh.primitive_torus_add(major_radius=0.08, minor_radius=0.015, location=(sx * (hw + 0.1), hl - 0.05, 1.1))
        finish(bpy.context.active_object, "Gold")


def grand_chair_seat():
    s = 0.21
    for sx in (-1, 1):
        for sy in (-1, 1):
            turned(sx * s, sy * s, 0.0, 0.43, 0.025, "Wood", 2)
    for sy in (-1, 1):
        box((-s, sy * s - 0.012, 0.1), (s, sy * s + 0.012, 0.13), "Wood")
    for sx in (-1, 1):
        box((sx * s - 0.012, -s, 0.1), (sx * s + 0.012, s, 0.13), "Wood")
    box((-0.235, -0.235, 0.41), (0.235, 0.235, 0.46), "Wood", 0.01)
    rounded((0, -0.01, 0.475), (0.42, 0.4, 0.04), "Cushion")
    box((-0.235, -0.245, 0.43), (0.235, -0.235, 0.455), "Gold")


def grand_chair_back():
    # Unit height 1: the game scales z to the chair's back height (bottom at the seat top).
    for sx in (-1, 1):
        box((sx * 0.21 - 0.025, 0.185, 0.0), (sx * 0.21 + 0.025, 0.235, 0.95), "Wood", 0.006)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.035, location=(sx * 0.21, 0.21, 0.97))
        b = bpy.context.active_object
        b.scale = (1, 1, 0.9)
        finish(b, "Gold")
    arch_panel(-0.21, 0.21, 0.19, 0.23, 0.82, 0.9, 0.08, "Wood")
    rounded((0, 0.2, 0.45), (0.36, 0.035, 0.7), "Cushion")
    box((-0.2, 0.18, 0.08), (0.2, 0.23, 0.12), "Wood")


def grand_table():
    hl, hd = 0.8, 0.45
    box((-hl, -hd, 0.76), (hl, hd, 0.84), "Wood", 0.015)
    box((-hl - 0.02, -hd - 0.02, 0.74), (hl + 0.02, hd + 0.02, 0.77), "Wood", 0.01)       # moulding
    for sx in (-1, 1):
        x = sx * (hl - 0.18)
        box((x - 0.05, -0.08, 0.06), (x + 0.05, 0.08, 0.74), "Wood", 0.01)               # trestle upright
        for z0, z1, w in ((0.0, 0.07, 0.36), (0.67, 0.74, 0.34)):
            box((x - 0.05, -w, z0), (x + 0.05, w, z1), "Wood", 0.01)                      # foot and head
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.07, location=(x, 0, 0.4))
        b = bpy.context.active_object
        b.scale = (0.9, 1.2, 1.6)
        finish(b, "Wood")
    box((-hl + 0.2, -0.025, 0.2), (hl - 0.2, 0.025, 0.26), "Wood")                       # stretcher
    box((-hl - 0.06, -0.22, 0.84), (hl + 0.06, 0.22, 0.846), "Runner")                    # cloth runner, hanging over the ends
    for sx in (-1, 1):
        box((sx * (hl + 0.05), -0.22, 0.66), (sx * (hl + 0.06), 0.22, 0.846), "Runner")
        box((sx * (hl + 0.05), -0.22, 0.64), (sx * (hl + 0.065), 0.22, 0.66), "Gold")


def chandelier():
    for r, z in ((1.0, 0.0), (0.6, -0.18)):
        bpy.ops.mesh.primitive_torus_add(major_radius=r, minor_radius=0.025, major_segments=32, minor_segments=6, location=(0, 0, z))
        finish(bpy.context.active_object, "Iron")
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.03, depth=1.4, location=(0, 0, 0.6))
    finish(bpy.context.active_object, "Iron")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.12, location=(0, 0, -0.2))
    finish(bpy.context.active_object, "Gold")
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        p = Vector((math.cos(a), math.sin(a), 0.0))
        d = Vector((0, 0, 1.3)) - p
        bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.008, depth=d.length, location=p + d / 2)
        c = bpy.context.active_object
        c.rotation_mode = "QUATERNION"
        c.rotation_quaternion = d.to_track_quat("Z", "Y")
        finish(c, "Iron")
    for k in range(8):
        a = k * math.tau / 8
        p = Vector((math.cos(a), math.sin(a), 0.0))
        bpy.ops.mesh.primitive_cone_add(vertices=10, radius1=0.035, radius2=0.065, depth=0.05, location=p + Vector((0, 0, 0.035)))
        finish(bpy.context.active_object, "Iron")
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.022, depth=0.16, location=p + Vector((0, 0, 0.14)))
        finish(bpy.context.active_object, "Wax")
        bpy.ops.mesh.primitive_uv_sphere_add(segments=8, ring_count=6, radius=0.022, location=p + Vector((0, 0, 0.25)))
        f = bpy.context.active_object
        f.scale = (1, 1, 1.8)
        finish(f, "Flame")


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(SRC, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials()
    done = []
    for i, (name, build) in enumerate([("grand_bed", grand_bed), ("grand_chair_seat", grand_chair_seat),
            ("grand_chair_back", grand_chair_back), ("grand_table", grand_table), ("chandelier", chandelier)]):
        build()
        new = [o for o in bpy.data.objects if o not in done]
        for o in bpy.data.objects:
            o.select_set(o in new)
        bpy.context.view_layer.objects.active = new[0]
        bpy.ops.object.join()   # this piece's parts only
        ob = bpy.context.active_object
        ob.name = name
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.uv.cube_project(cube_size=0.5)
        bpy.ops.object.mode_set(mode="OBJECT")
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
        for o in bpy.data.objects:
            o.select_set(o == ob)
        path = os.path.join(OUT, name + ".glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
            export_yup=True, export_materials="EXPORT", export_animations=False, export_lights=False, export_cameras=False)
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        print("wrote %s: %d tris, %d materials, %.0f KB" % (path, tris, len(ob.data.materials), os.path.getsize(path) / 1024))
        ob.location.x = i * 3.5   # laid out side by side in the source file
        done.append(ob)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SRC, "castle_furniture.blend"))


if __name__ == "__main__":
    main()
