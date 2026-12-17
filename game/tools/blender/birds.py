"""Birds for the sky, modelled in Blender: a small songbird and an eagle.

Each .glb has a Body (head, beak, tail, feet tucked) and two wings, WingL and
WingR, whose origins sit at the shoulders so Birds (scripts/birds.gd) can
flap and glide them by rotating about the body's long axis. The eagle's
wing ends split into "fingers" (separate primary feathers), its tail is a
broad fan; the songbird has a short rounded wing and a forked tail.
Godot forward (+z) is Blender -Y, up is +Z.

Run: python3 game/tools/blender/birds.py   (bpy installed)
"""
import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "creatures", "birds")


def mat(name, color, rough=0.8):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    return m


def obj(name, bm, mats, origin=Vector((0, 0, 0)), smooth=True):
    bmesh.ops.transform(bm, matrix=Matrix.Translation(-origin), verts=bm.verts)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    o.location = origin
    bpy.context.collection.objects.link(o)
    for m in mats:
        o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = smooth
    return o


def blob(bm, c, s, mi=0, sub=2):
    r = bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0, matrix=Matrix.Translation(c) @ Matrix.Diagonal((*s, 1.0)))
    for f in {f for v in r["verts"] for f in v.link_faces}:
        f.material_index = mi


def cone(bm, c, r1, r2, d, rot, mi):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=r1, radius2=r2, depth=d, matrix=Matrix.Translation(c) @ rot)
    for f in {f for v in r["verts"] for f in v.link_faces}:
        f.material_index = mi


def flat(bm, outline, thick, mi):
    """A thin plate from an outline in the XY plane (a wing or a tail), slightly cambered."""
    top = [bm.verts.new((x, y, thick * 0.5 + 0.12 * abs(x) * 0.15)) for x, y in outline]
    bot = [bm.verts.new((x, y, -thick * 0.5 + 0.12 * abs(x) * 0.15)) for x, y in outline]
    f1 = bm.faces.new(top)
    f2 = bm.faces.new(list(reversed(bot)))
    f1.material_index = f2.material_index = mi
    n = len(outline)
    for i in range(n):
        f = bm.faces.new((top[i], bot[i], bot[(i + 1) % n], top[(i + 1) % n]))
        f.material_index = mi
    bmesh.ops.triangulate(bm, faces=[f1, f2])


def wing_outline(span, chord, fingers, side):
    """From the shoulder (x = 0) out to the tip; leading edge at -y (forward), fingers at the tip."""
    s = side
    pts = [(0.0, -chord * 0.45), (s * span * 0.35, -chord * 0.55), (s * span * 0.7, -chord * 0.4)]
    if fingers:
        for k in range(fingers):
            y = -chord * 0.35 + k * chord * 0.85 / fingers
            pts.append((s * span * (1.0 - 0.04 * k), y))
            pts.append((s * span * (0.9 - 0.04 * k), y + chord * 0.08))
    else:
        pts += [(s * span, -chord * 0.1), (s * span * 0.92, chord * 0.2)]
    pts += [(s * span * 0.55, chord * 0.55), (s * span * 0.2, chord * 0.6), (0.0, chord * 0.5)]
    return pts if side > 0 else list(reversed(pts))


def build(name, body_len, span, chord, fingers, colours, forked):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    plum = mat("Plumage", colours[0])
    belly = mat("Belly", colours[1])
    head_m = mat("Head", colours[2])
    beak = mat("Beak", colours[3], 0.4)
    eye = mat("Eye", (0.02, 0.02, 0.02), 0.1)
    L = body_len
    bm = bmesh.new()
    blob(bm, Vector((0, 0, 0)), (L * 0.2, L * 0.42, L * 0.2), 0, 3)                         # body
    blob(bm, Vector((0, -L * 0.05, -L * 0.06)), (L * 0.16, L * 0.3, L * 0.13), 1, 2)          # belly
    blob(bm, Vector((0, -L * 0.42, L * 0.08)), (L * 0.12, L * 0.13, L * 0.12), 2, 3)          # head
    cone(bm, Vector((0, -L * 0.57, L * 0.06)), L * 0.04, 0.002, L * 0.13, Matrix.Rotation(math.pi / 2, 4, "X"), 3)   # beak
    for sx in (-1, 1):
        blob(bm, Vector((sx * L * 0.09, -L * 0.47, L * 0.11)), (L * 0.022, L * 0.022, L * 0.022), 4, 1)
    # tail fan
    tail = [(0.0, L * 0.3), (L * 0.09, L * 0.75), (L * 0.03 if forked else L * 0.0, L * (0.66 if forked else 0.8)), (-L * 0.09, L * 0.75)]
    if not forked:
        tail = [(0.0, L * 0.3), (L * 0.12, L * 0.72), (0.0, L * 0.8), (-L * 0.12, L * 0.72)]
    tb = bmesh.new()
    flat(tb, tail, L * 0.02, 0)
    bmesh.ops.transform(tb, matrix=Matrix.Translation((0, 0, L * 0.02)), verts=tb.verts)
    v_off = len(bm.verts)
    tmp = bpy.data.meshes.new("t")
    tb.to_mesh(tmp)
    tb.free()
    bm.from_mesh(tmp)
    body = obj("Body", bm, [plum, belly, head_m, beak, eye])
    wings = []
    for side, nm in ((-1, "WingL"), (1, "WingR")):
        wb = bmesh.new()
        flat(wb, wing_outline(span * 0.5, chord, fingers, side), L * 0.02, 0)
        bmesh.ops.transform(wb, matrix=Matrix.Translation((side * L * 0.15, -L * 0.1, L * 0.08)), verts=wb.verts)
        wings.append(obj(nm, wb, [plum], origin=Vector((side * L * 0.15, -L * 0.1, L * 0.08)), smooth=False))
    for o in bpy.context.scene.objects:
        o.select_set(True)
    os.makedirs(OUT, exist_ok=True)
    path = os.path.abspath(os.path.join(OUT, name + ".glb"))
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
    print("wrote", path)


if __name__ == "__main__":
    # A small brown songbird with a buff breast and a forked tail.
    build("songbird", 0.15, 0.24, 0.05, 0, ((0.25, 0.15, 0.08), (0.75, 0.6, 0.42), (0.3, 0.2, 0.12), (0.15, 0.12, 0.1)), True)
    # An eagle: dark brown, golden nape, yellow beak, broad fingered wings and a fan tail.
    build("eagle", 0.85, 2.1, 0.5, 6, ((0.18, 0.11, 0.06), (0.22, 0.14, 0.08), (0.55, 0.38, 0.16), (0.85, 0.65, 0.12)), False)
