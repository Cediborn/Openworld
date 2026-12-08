"""Mira Vale's cottage on the Lantern Bay shore, modelled in Blender.

Run with Blender's Python (Blender 4.2+ / the `bpy` module):
    blender -b -P game/tools/blender/mira_cottage.py   (or: python mira_cottage.py with bpy installed)
Writes game/assets/village/mira_cottage.glb and the editable source
tools/blender_source/mira_cottage.blend (outside the Godot project).

A one-room half-timbered cottage, 6.4 x 5.0 m: a stone plinth, plastered
walls in an oak frame (sill beam, wall plate, corner and door posts, braces),
a steep clay-tile gable roof with open rafters inside, a stone chimney and
hearth on the east gable, a door and three windows with frames, mullions,
glass and open shutters, a flower box, a lantern on a bracket by the door
and a hanging sign: she makes lanterns.

The game gives each material slot its shared, triplanar photo material by
name (scripts/mira.gd COTTAGE_MATS), so this file carries geometry only and
stays tiny. Blender is Z-up; the glTF exporter turns it Y-up, so Blender -Y
is the game's +Z: the door faces Blender -Y. Dimensions the game's colliders
and floor follow are the constants below (mirrored in scripts/mira.gd).
"""
import bpy, bmesh, math, os
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "village"))
SRC = os.path.normpath(os.path.join(HERE, "..", "..", "..", "tools", "blender_source"))

W, D = 6.4, 5.0          # outside of the walls
T = 0.24                 # wall thickness
FLOOR = 0.15             # floor top above the cottage's origin
WALL_TOP = FLOOR + 2.7
DOOR_X, DOOR_W, DOOR_H = -1.3, 1.1, 2.1
PITCH = math.radians(40)
EAVE = 0.45              # roof overhang past the long walls
GABLE = 0.4              # past the gable ends
HALF = D / 2 + EAVE
RIDGE = WALL_TOP + math.tan(PITCH) * HALF
CHIMNEY = (W / 2 + 0.35, 0.9)   # x, y of the chimney stack (outside the east wall)

MATS = {}


def material(name, color):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*color, 1.0)
    MATS[name] = m


def materials():
    material("Plaster", (0.86, 0.8, 0.68))
    material("Timber", (0.32, 0.22, 0.14))
    material("Stone", (0.55, 0.53, 0.5))
    material("Roof", (0.62, 0.3, 0.2))
    material("Floor", (0.45, 0.32, 0.2))
    material("Glass", (1.0, 0.8, 0.45))
    material("Iron", (0.12, 0.12, 0.13))
    material("Flowers", (0.85, 0.3, 0.35))
    material("Leaves", (0.25, 0.45, 0.2))


def uv_box(ob, scale=1.0):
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


def box(c0, c1, mat, rot=None):
    """An axis-aligned box from corner c0 to corner c1 (then rotated about its centre)."""
    c0, c1 = Vector(c0), Vector(c1)
    size = Vector((abs(c1.x - c0.x), abs(c1.y - c0.y), abs(c1.z - c0.z)))
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(c0 + c1) / 2)
    ob = bpy.context.active_object
    ob.scale = size
    if rot:
        ob.rotation_euler = rot
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    ob.data.materials.append(MATS[mat])
    uv_box(ob)
    return ob


def beam(a, b, w, mat):
    """A square timber of width w from a to b (any direction)."""
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(a + b) / 2)
    ob = bpy.context.active_object
    ob.scale = (w, w, d.length)
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = d.to_track_quat("Z", "Y")
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    ob.data.materials.append(MATS[mat])
    uv_box(ob)
    return ob


def prism(pts, depth_axis, d0, d1, mat):
    """A gable: polygon `pts` ((u, z) pairs) extruded along x (depth_axis 'x') between d0 and d1."""
    bm = bmesh.new()
    a = [bm.verts.new((d0, u, z)) for u, z in pts]
    b = [bm.verts.new((d1, u, z)) for u, z in pts]
    bm.faces.new(list(reversed(a)))
    bm.faces.new(b)
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([a[i], a[j], b[j], b[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("gable")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("gable", me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(MATS[mat])
    uv_box(ob)
    return ob


def wall(axis, at, a0, a1, holes):
    """A wall along `axis` ('x' or 'y') at the other coordinate `at`, from a0 to a1,
    floor to wall plate, with rectangular holes [(centre, width, bottom, top)]."""
    def piece(u0, u1, z0, z1):
        if u1 - u0 < 0.01 or z1 - z0 < 0.01:
            return
        if axis == "x":
            box((u0, at - T / 2, z0), (u1, at + T / 2, z1), "Plaster")
        else:
            box((at - T / 2, u0, z0), (at + T / 2, u1, z1), "Plaster")
    z0, z1 = FLOOR - 0.05, WALL_TOP
    u = a0
    for c, w, hb, ht in sorted(holes):
        piece(u, c - w / 2, z0, z1)
        piece(c - w / 2, c + w / 2, z0, hb)
        piece(c - w / 2, c + w / 2, ht, z1)
        u = c + w / 2
    piece(u, a1, z0, z1)


def window(axis, at, c, out_sign, w=1.0, sill=1.05, top=2.05):
    """Frame, mullion cross, glass and a pair of open shutters on the outside."""
    def P(u, off, z):
        return (u, at + off, z) if axis == "x" else (at + off, u, z)
    o = out_sign * (T / 2 + 0.03)
    f = 0.08
    box(P(c - w / 2 - f, o - 0.04, sill - f), P(c + w / 2 + f, o + 0.04, sill), "Timber")          # sill
    box(P(c - w / 2 - f, o - 0.04, top), P(c + w / 2 + f, o + 0.04, top + f), "Timber")            # head
    box(P(c - w / 2 - f, o - 0.04, sill), P(c - w / 2, o + 0.04, top), "Timber")
    box(P(c + w / 2, o - 0.04, sill), P(c + w / 2 + f, o + 0.04, top), "Timber")
    box(P(c - 0.025, -0.03, sill), P(c + 0.025, 0.03, top), "Timber")                              # mullion
    box(P(c - w / 2, -0.03, (sill + top) / 2 - 0.025), P(c + w / 2, 0.03, (sill + top) / 2 + 0.025), "Timber")
    box(P(c - w / 2, -0.01, sill), P(c + w / 2, 0.01, top), "Glass")
    # Shutters folded back against the wall, each half the window wide.
    for s in (-1, 1):
        e = c + s * (w / 2 + f)
        box(P(min(e, e + s * w / 2), o + out_sign * 0.02, sill), P(max(e, e + s * w / 2), o + out_sign * 0.06, top), "Timber")
        for zz in (sill + 0.2, top - 0.2):
            box(P(min(e, e + s * w / 2) + 0.03, o + out_sign * 0.06, zz - 0.03), P(max(e, e + s * w / 2) - 0.03, o + out_sign * 0.08, zz + 0.03), "Iron")
    # A flower box under the front window.
    return P


def frame_wall(axis, at, a0, a1, out_sign, posts):
    """Oak frame on a wall's outside face: sill beam, mid rail, wall plate, posts and braces."""
    o = out_sign * (T / 2 + 0.02)
    def P(u, z):
        return (u, at + o, z) if axis == "x" else (at + o, u, z)
    for z in (FLOOR + 0.05, WALL_TOP - 0.08):
        beam(P(a0, z), P(a1, z), 0.18, "Timber")
    for u in posts:
        beam(P(u, FLOOR), P(u, WALL_TOP), 0.16, "Timber")
    return P


def build():
    materials()
    hx, hy = W / 2, D / 2
    # Stone plinth (runs below ground so a sloping site never shows a gap) and the floor.
    box((-hx - 0.12, -hy - 0.12, -0.9), (hx + 0.12, hy + 0.12, FLOOR - 0.04), "Stone")
    box((-hx + T, -hy + T, FLOOR - 0.06), (hx - T, hy - T, FLOOR), "Floor")
    box((DOOR_X - 0.75, -hy - 0.62, -0.5), (DOOR_X + 0.75, -hy - 0.1, FLOOR - 0.05), "Stone")   # door step
    # Walls with their openings.
    wall("x", -hy + T / 2, -hx, hx, [(DOOR_X, DOOR_W, -1.0, FLOOR + DOOR_H), (1.5, 1.0, 1.05, 2.05)])
    wall("x", hy - T / 2, -hx, hx, [(0.6, 1.0, 1.05, 2.05)])
    wall("y", -hx + T / 2, -hy + T, hy - T, [(0.3, 1.0, 1.05, 2.05)])
    wall("y", hx - T / 2, -hy + T, hy - T, [(-1.3, 0.8, 1.15, 2.0)])
    # Oak frame outside.
    F = frame_wall("x", -hy + T / 2, -hx, hx, -1, [-hx + 0.08, DOOR_X - DOOR_W / 2 - 0.08, DOOR_X + DOOR_W / 2 + 0.08, 0.9, 2.1, hx - 0.08])
    beam(F(-hx + 0.1, FLOOR + 0.1), F(DOOR_X - DOOR_W / 2 - 0.1, WALL_TOP - 0.15), 0.12, "Timber")
    beam(F(2.15, FLOOR + 0.1), F(hx - 0.1, WALL_TOP - 0.15), 0.12, "Timber")
    beam(F(DOOR_X - DOOR_W / 2 - 0.08, FLOOR + DOOR_H + 0.05), F(DOOR_X + DOOR_W / 2 + 0.08, FLOOR + DOOR_H + 0.05), 0.2, "Timber")   # door lintel
    F = frame_wall("x", hy - T / 2, -hx, hx, 1, [-hx + 0.08, -1.2, 0.0, 1.2, hx - 0.08])
    beam(F(-hx + 0.1, WALL_TOP - 0.15), F(-1.25, FLOOR + 0.1), 0.12, "Timber")
    beam(F(1.25, FLOOR + 0.1), F(hx - 0.1, WALL_TOP - 0.15), 0.12, "Timber")
    F = frame_wall("y", -hx + T / 2, -hy, hy, -1, [-hy + 0.08, -0.3, 0.9, hy - 0.08])
    beam(F(-hy + 0.1, FLOOR + 0.1), F(-0.35, WALL_TOP - 0.15), 0.12, "Timber")
    F = frame_wall("y", hx - T / 2, -hy, hy, 1, [-hy + 0.08, -0.8, hy - 0.08])
    # Windows.
    window("x", -hy + T / 2, 1.5, -1)
    window("x", hy - T / 2, 0.6, 1)
    window("y", -hx + T / 2, 0.3, -1)
    window("y", hx - T / 2, -1.3, 1, w=0.8, sill=1.15, top=2.0)
    # Flower box under the front window.
    box((0.95, -hy - 0.38, 0.86), (2.05, -hy - 0.14, 1.04), "Timber")
    for i in range(7):
        x = 1.02 + i * 0.16
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.09 + (i % 2) * 0.03, location=(x, -hy - 0.26, 1.1 + (i % 3) * 0.03))
        ob = bpy.context.active_object
        ob.data.materials.append(MATS["Flowers" if i % 2 == 0 else "Leaves"])
    # Door frame posts inside the opening (the leaf itself is a hinge in the game).
    for s in (-1, 1):
        box((DOOR_X + s * DOOR_W / 2 - 0.06, -hy - 0.02, FLOOR), (DOOR_X + s * DOOR_W / 2 + 0.06, -hy + T + 0.02, FLOOR + DOOR_H), "Timber")
    # Gables (plaster triangles) with a king post and collar.
    for x0, x1, s in ((-hx, -hx + T, -1), (hx - T, hx, 1)):
        prism([(-hy, WALL_TOP), (hy, WALL_TOP), (0.0, RIDGE - 0.15)], "x", x0, x1, "Plaster")
        xo = (x0 if s < 0 else x1) + s * 0.02
        beam((xo, 0, WALL_TOP), (xo, 0, RIDGE - 0.2), 0.14, "Timber")
        beam((xo, -1.3, WALL_TOP + 1.1), (xo, 1.3, WALL_TOP + 1.1), 0.14, "Timber")
    # Roof: two tiled slopes on rafters, with a ridge board; rafters and tie beams show inside.
    rl = HALF / math.cos(PITCH)
    for s in (-1, 1):
        yc = s * HALF / 2
        zc = (WALL_TOP + RIDGE) / 2 + 0.12
        box((-hx - GABLE, yc - rl / 2, zc - 0.07), (hx + GABLE, yc + rl / 2, zc + 0.07), "Roof", rot=(-s * PITCH, 0, 0))
        for i in range(7):
            x = -hx + 0.3 + i * (W - 0.6) / 6
            beam((x, s * (hy - 0.1), WALL_TOP), (x, 0.0, RIDGE - 0.12), 0.11, "Timber")
    beam((-hx - GABLE, 0, RIDGE + 0.05), (hx + GABLE, 0, RIDGE + 0.05), 0.2, "Timber")
    for x in (-1.6, 0.0, 1.6):
        beam((x, -hy + 0.1, WALL_TOP - 0.05), (x, hy - 0.1, WALL_TOP - 0.05), 0.18, "Timber")
    # Chimney stack outside the east gable, and the hearth inside it.
    cx, cy = CHIMNEY
    box((cx - 0.45, cy - 0.55, -0.9), (cx + 0.45, cy + 0.55, RIDGE + 0.6), "Stone")
    box((cx - 0.5, cy - 0.6, RIDGE + 0.6), (cx + 0.5, cy + 0.6, RIDGE + 0.75), "Stone")
    box((hx - T - 0.45, cy - 0.75, FLOOR), (hx - T, cy + 0.75, FLOOR + 0.2), "Stone")             # hearth stone
    box((hx - T - 0.5, cy - 0.75, FLOOR), (hx - T, cy - 0.5, FLOOR + 1.1), "Stone")                # cheeks
    box((hx - T - 0.5, cy + 0.5, FLOOR), (hx - T, cy + 0.75, FLOOR + 1.1), "Stone")
    box((hx - T - 0.55, cy - 0.8, FLOOR + 1.1), (hx - T, cy + 0.8, FLOOR + 1.3), "Timber")         # mantel
    box((hx - T - 0.4, cy - 0.7, FLOOR + 1.3), (hx - T, cy + 0.7, WALL_TOP), "Stone")              # breast
    # The lantern-maker's sign: a bracket over the door and a board, and a lantern by the door.
    beam((DOOR_X - 0.95, -hy - 0.05, 2.45), (DOOR_X - 0.95, -hy - 0.75, 2.45), 0.05, "Iron")
    box((DOOR_X - 1.25, -hy - 0.72, 1.85), (DOOR_X - 0.65, -hy - 0.66, 2.35), "Timber")
    beam((DOOR_X + 0.85, -hy - 0.05, 2.05), (DOOR_X + 0.85, -hy - 0.35, 2.05), 0.04, "Iron")
    box((DOOR_X + 0.75, -hy - 0.45, 1.6), (DOOR_X + 0.95, -hy - 0.25, 1.85), "Glass")
    box((DOOR_X + 0.73, -hy - 0.47, 1.85), (DOOR_X + 0.97, -hy - 0.23, 1.9), "Iron")


def export(name):
    for ob in bpy.data.objects:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = bpy.data.objects[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    ob.data.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    try:
        bpy.ops.object.shade_auto_smooth(angle=math.radians(30))
    except Exception:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(30))
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(SRC, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(SRC, name + ".blend"))
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
        export_yup=True, export_materials="EXPORT", export_animations=False, export_lights=False, export_cameras=False)
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    print("wrote %s: %d tris, %d materials, %.0f KB" % (path, tris, len(ob.data.materials), os.path.getsize(path) / 1024))


def main():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob)
    build()
    export("mira_cottage")


if __name__ == "__main__":
    main()
