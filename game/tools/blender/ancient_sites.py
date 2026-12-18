"""NAMAROTH's shrines, ruins and caves, modelled in Blender (one script, every site).

Every shrine has its own architecture for where it stands; ruins are built
from cut, chipped blocks with fluted columns, courses of masonry, collapsed
tops, fallen drums and rubble; caves are rock outcrops hollowed into a
tunnel and a chamber with a real floor, stalactites and stalagmites.
Weathering: block edges are chamfered and chipped, faces that look up gather
moss (or snow, or ash) by noise, broken tops are jagged.

Output: assets/sites/ancient/<name>.glb. Objects are joined by material slot
and named after it ("stone", "moss", "basalt", "ember", "snow", "rock",
"ice", "crystal", "pool", "bone"...): AncientSite (scripts/ancient_site.gd)
gives each slot its textured, triplanar material. Collision comes with the
file (Godot import hints): "<slot>-col" objects are drawn and solid (cave
shells, floors), "<name>-colonly" boxes are solid only. The Godot layout
(where puzzles, tablets and chests stand) is unchanged: shrines keep their
platform (7 x 7 m, top 0.4 m), the altar at z = -2.4 with its front at
z = -2.1, entrance to +z. Blender +Z is Godot up and Blender -Y is Godot +Z.

Run: python3 game/tools/blender/ancient_sites.py [name ...]   (bpy installed)
"""
import math
import os
import random
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector, noise

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sites", "ancient")
UP = Vector((0, 0, 1))


class Kit:
    """Collects geometry per material slot; joined into one object per slot on export."""

    def __init__(self, seed):
        self.bm = {}
        self.cols = []
        self.rng = random.Random(seed)

    def mesh(self, slot):
        if slot not in self.bm:
            self.bm[slot] = bmesh.new()
        return self.bm[slot]

    # ---- pieces ----
    def block(self, c, size, slot="stone", yaw=0.0, tilt=(0.0, 0.0), chip=0.035, bevel=0.05, solid=False, weather=None):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(size) * 0.25), segments=1, affect="EDGES")
        m = Matrix.Translation(c) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tilt[0], 4, "X") @ Matrix.Rotation(tilt[1], 4, "Y") @ Matrix.Diagonal((*size, 1.0))
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        self._chip(bm, chip)
        self._put(bm, slot, weather)
        if solid:
            self.collider(c, size, yaw, tilt)

    def collider(self, c, size, yaw=0.0, tilt=(0.0, 0.0)):
        self.cols.append((Vector(c), Vector(size), yaw, tilt))

    def column(self, c, r, h, slot="stone", flutes=14, broken=0.0, capital=True, base=True, weather=None, solid=True):
        """A fluted shaft on a base, under a capital; `broken` > 0: snapped off that far down, jagged."""
        bm = bmesh.new()
        segs = flutes * 2
        rings = 8
        shaft_h = h * (1.0 - broken)
        verts = []
        for k in range(rings + 1):
            z = c.z + (0.3 if base else 0.0) + shaft_h * k / rings
            taper = 1.0 - 0.08 * k / rings          # entasis: slightly slimmer at the top
            ring = []
            for s in range(segs):
                a = s / segs * math.tau
                rr = r * taper * (1.0 - 0.06 * (0.5 + 0.5 * math.cos(a * flutes)))
                jag = 0.0
                if broken and k == rings:
                    jag = -abs(noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, c.x)))) * r * 1.3
                ring.append(bm.verts.new((c.x + math.cos(a) * rr, c.y + math.sin(a) * rr, z + jag)))
            verts.append(ring)
        for k in range(rings):
            for s in range(segs):
                bm.faces.new((verts[k][s], verts[k][(s + 1) % segs], verts[k + 1][(s + 1) % segs], verts[k + 1][s]))
        bm.faces.new(list(reversed(verts[0])))
        bm.faces.new(verts[-1])
        self._chip(bm, 0.015)
        self._put(bm, slot, weather)
        if base:
            self.block(c + Vector((0, 0, 0.15)), Vector((r * 2.6, r * 2.6, 0.3)), slot, bevel=0.06, weather=weather)
        if capital and not broken:
            top = c.z + 0.3 + shaft_h
            self.cyl(Vector((c.x, c.y, top + 0.1)), r * 1.05, r * 1.35, 0.2, slot)
            self.block(Vector((c.x, c.y, top + 0.32)), Vector((r * 2.9, r * 2.9, 0.24)), slot, bevel=0.05, weather=weather)
        if solid:
            self.collider(c + Vector((0, 0, (h * (1 - broken)) * 0.5 + 0.3)), Vector((r * 2, r * 2, h * (1 - broken) + 0.6)))

    def cyl(self, c, r_bot, r_top, h, slot="stone", segs=16, rot=None, chip=0.01):
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r_bot, radius2=r_top, depth=h)
        m = Matrix.Translation(c) @ (rot if rot is not None else Matrix.Identity(4))
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        self._chip(bm, chip)
        self._put(bm, slot)

    def drum(self, c, r, length, yaw, slot="stone", weather=None):
        """A fallen column drum lying on its side."""
        self.cyl(c + Vector((0, 0, r * 0.92)), r, r, length, slot, segs=24, rot=Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X"), chip=0.02)
        self.collider(c + Vector((0, 0, r * 0.9)), Vector((r * 2, length, r * 1.8)), yaw)

    def wall(self, a, b, h, thick=0.8, slot="stone", course=0.45, unit=0.9, ruin=0.0, weather=None, solid=True, gap=None):
        """Coursed masonry from a to b (ground points); `ruin` 0..1: how much of the top has fallen (jagged)."""
        d = b - a
        length = d.length
        yaw = math.atan2(d.y, d.x)
        dirv = d.normalized()
        rows = max(1, int(h / course))
        # the broken top: a height profile along the wall
        prof = []
        n = max(2, int(length / unit) + 1)
        for i in range(n + 1):
            t = i / n
            fall = ruin * (0.5 + 0.5 * noise.noise(Vector((a.x * 0.3 + t * 4.0, a.y * 0.3, 1.7))))
            prof.append(h * (1.0 - fall * (0.9 if 0.15 < t < 0.85 else 0.5)))
        for r in range(rows):
            z = r * course
            off = (unit * 0.5) if r % 2 else 0.0
            x = -off
            while x < length:
                w = min(unit * self.rng.uniform(0.8, 1.2), length - max(x, 0.0))
                x0 = max(x, 0.0)
                mid = x0 + w * 0.5
                if gap and gap[0] < mid < gap[1] and z < gap[2]:
                    x += w
                    continue
                top = prof[min(n, int(mid / length * n))]
                if z + course * 0.5 < top and w > 0.15:
                    p = a + dirv * mid + Vector((0, 0, z + course * 0.5))
                    self.block(p, Vector((w - 0.02, thick * self.rng.uniform(0.94, 1.0), course - 0.02)), slot, yaw=yaw,
                               chip=0.03, bevel=0.035, weather=weather)
                x += w
        if solid:
            hh = sum(prof) / len(prof)
            if gap:
                for seg in ((0.0, gap[0]), (gap[1], length)):
                    if seg[1] - seg[0] > 0.2:
                        mid = a + dirv * ((seg[0] + seg[1]) * 0.5)
                        self.collider(mid + Vector((0, 0, hh * 0.5)), Vector((seg[1] - seg[0], thick, hh)), yaw)
                self.collider(a + dirv * ((gap[0] + gap[1]) * 0.5) + Vector((0, 0, gap[2] + (hh - gap[2]) * 0.5)), Vector((gap[1] - gap[0], thick, max(0.1, hh - gap[2]))), yaw)
            else:
                self.collider((a + b) * 0.5 + Vector((0, 0, hh * 0.5)), Vector((length, thick, hh)), yaw)

    def steps(self, c, width, n, rise, run, yaw=0.0, slot="stone", weather=None):
        """Steps rising towards +y (local), centred on c (the bottom front edge)."""
        rot = Matrix.Rotation(yaw, 4, "Z")
        for i in range(n):
            p = c + rot @ Vector((0, run * (i + 0.5), rise * (i + 0.5)))
            self.block(p, Vector((width, run * (n - i) * 0 + run * 1.02, rise)), slot, yaw=yaw, bevel=0.03, weather=weather)
        self.collider(c + rot @ Vector((0, run * n * 0.5, rise * n * 0.5)), Vector((width, run * n, rise * n)), yaw)

    def rubble(self, c, radius, n, slot="stone", weather=None):
        for _ in range(n):
            a = self.rng.uniform(0, math.tau)
            d = radius * math.sqrt(self.rng.random())
            s = self.rng.uniform(0.25, 0.7)
            p = c + Vector((math.cos(a) * d, math.sin(a) * d, s * 0.3))
            self.block(p, Vector((s * self.rng.uniform(0.8, 1.6), s, s * 0.7)), slot, yaw=self.rng.uniform(0, 3),
                       tilt=(self.rng.uniform(-0.4, 0.4), self.rng.uniform(-0.4, 0.4)), chip=0.06, weather=weather)

    def lantern(self, c, slot="stone", glow=None):
        """A stone lantern: foot, post, fire-box with a window, a cap."""
        self.block(c + Vector((0, 0, 0.12)), Vector((0.6, 0.6, 0.24)), slot)
        self.cyl(c + Vector((0, 0, 0.65)), 0.13, 0.11, 0.85, slot, segs=8)
        self.block(c + Vector((0, 0, 1.2)), Vector((0.5, 0.5, 0.12)), slot)
        for sx, sy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            self.block(c + Vector((sx * 0.17, sy * 0.17, 1.42)), Vector((0.12 if sx else 0.42, 0.42 if sx else 0.12, 0.32)), slot)
        if glow:
            self.block(c + Vector((0, 0, 1.42)), Vector((0.2, 0.2, 0.2)), glow, chip=0.0, bevel=0.01)
        self.cyl(c + Vector((0, 0, 1.68)), 0.42, 0.08, 0.3, slot, segs=8)
        self.collider(c + Vector((0, 0, 0.9)), Vector((0.6, 0.6, 1.8)))

    def dome(self, c, r, slot="stone", segs=20):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=10, radius=r)
        for v in list(bm.verts):
            if v.co.z < -0.001:
                v.co.z = 0.0
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
        bmesh.ops.transform(bm, matrix=Matrix.Translation(c), verts=bm.verts)
        self._chip(bm, 0.02)
        self._put(bm, slot)

    def tube(self, pts, r, slot, sides=8):
        bm = bmesh.new()
        rings = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            s1 = d.cross(UP).normalized() if abs(d.z) < 0.95 else Vector((1, 0, 0))
            s2 = d.cross(s1).normalized()
            rings.append([bm.verts.new(p + (s1 * math.cos(k / sides * math.tau) + s2 * math.sin(k / sides * math.tau)) * r) for k in range(sides)])
        for i in range(len(rings) - 1):
            for k in range(sides):
                bm.faces.new((rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]))
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
        self._chip(bm, 0.02)
        self._put(bm, slot)

    # ---- weathering ----
    def _chip(self, bm, amount):
        if amount <= 0:
            return
        for v in bm.verts:
            n = noise.noise(v.co * 3.7)
            v.co += Vector((noise.noise(v.co * 5.1 + Vector((3, 0, 0))), noise.noise(v.co * 5.1 + Vector((0, 7, 0))), n)) * amount

    def _put(self, bm, slot, weather=None):
        """Into the slot's mesh; faces that look up go to `weather` (moss, snow, ash) where the noise says."""
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if weather:
            target = self.mesh(weather)
            moved = [f for f in bm.faces if f.normal.z > 0.6 and noise.noise(f.calc_center_median() * 0.7) > -0.15]
            if moved:
                tmp = bmesh.new()
                vmap = {}
                for f in moved:
                    vs = []
                    for v in f.verts:
                        if v not in vmap:
                            vmap[v] = tmp.verts.new(v.co)
                        vs.append(vmap[v])
                    tmp.faces.new(vs)
                _merge(target, tmp)
                bmesh.ops.delete(bm, geom=moved, context="FACES_ONLY")
        _merge(self.mesh(slot), bm)

    # ---- export ----
    def export(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        objs = []
        for slot, bm in self.bm.items():
            if not bm.faces:
                continue
            me = bpy.data.meshes.new(slot)
            bm.to_mesh(me)
            o = bpy.data.objects.new(slot, me)
            bpy.context.collection.objects.link(o)
            m = bpy.data.materials.new(slot.replace("-col", ""))
            o.data.materials.append(m)
            for p in o.data.polygons:
                p.use_smooth = slot.replace("-col", "") in ("rock", "ice", "crystal", "pool", "bone", "earth")
            objs.append(o)
        for i, (c, s, yaw, tilt) in enumerate(self.cols):
            bm = bmesh.new()
            bmesh.ops.create_cube(bm, size=1.0)
            m = Matrix.Translation(c) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tilt[0], 4, "X") @ Matrix.Rotation(tilt[1], 4, "Y") @ Matrix.Diagonal((*s, 1.0))
            bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
            me = bpy.data.meshes.new("c%d" % i)
            bm.to_mesh(me)
            bm.free()
            o = bpy.data.objects.new("Block%d-colonly" % i, me)
            bpy.context.collection.objects.link(o)
            objs.append(o)
        for o in objs:
            bpy.context.view_layer.objects.active = o
            o.select_set(True)
            if not o.name.endswith("-colonly"):
                bpy.ops.object.mode_set(mode="EDIT")
                bpy.ops.mesh.select_all(action="SELECT")
                bpy.ops.uv.cube_project(cube_size=2.0)
                bpy.ops.object.mode_set(mode="OBJECT")
        for o in bpy.context.scene.objects:
            o.select_set(o in objs)
        os.makedirs(OUT, exist_ok=True)
        path = os.path.abspath(os.path.join(OUT, name + ".glb"))
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
        tris = sum(len(o.data.polygons) for o in objs if not o.name.endswith("-colonly"))
        print("wrote %s (%d faces, %d colliders)" % (path, tris, len(self.cols)))


def _merge(dst, src):
    src.verts.ensure_lookup_table()
    vmap = {v: dst.verts.new(v.co) for v in src.verts}
    for f in src.faces:
        try:
            dst.faces.new([vmap[v] for v in f.verts])
        except ValueError:
            pass
    src.free()


def V(x, y, z=0.0):
    return Vector((x, y, z))


# Godot local (x, z) -> Blender (x, -z): helpers write positions as Godot sees them.
def G(x, z, y=0.0):
    return Vector((x, -z, y))


# ---------------------------------------------------------------- shrines

def shrine_base(k, slot, weather, tiers=1, size=7.0, top=0.4):
    for t in range(tiers):
        s = size + (tiers - 1 - t) * 1.2
        h = top / tiers
        k.block(G(0, 0, h * t + h * 0.5), Vector((s, s, h)), slot, bevel=0.06, chip=0.02, weather=weather)
    k.collider(G(0, 0, top * 0.5), Vector((size, size, top)))


def altar(k, slot, weather=None, front_relief=True):
    """The altar at z = -2.4 (front face at -2.1): the glow panel and the hint tablet sit at its front."""
    k.block(G(0, -2.4, 0.4 + 1.2), Vector((1.3, 0.62, 2.4)), slot, bevel=0.05, chip=0.015, weather=weather)
    k.block(G(0, -2.4, 0.4 + 2.5), Vector((1.6, 0.8, 0.22)), slot, bevel=0.05, weather=weather)
    k.block(G(0, -2.4, 0.4 + 0.12), Vector((1.7, 0.9, 0.24)), slot, bevel=0.05)
    if front_relief:
        k.cyl(G(0, -2.08, 2.2) + Vector((0, 0, 0)), 0.5, 0.5, 0.05, slot, segs=20, rot=Matrix.Rotation(math.pi / 2, 4, "X"))
    k.collider(G(0, -2.4, 1.6), Vector((1.3, 0.62, 2.4)))


def shrine_hub(k):
    """Shrine of the Rising Sun (meadow): a stepped limestone platform, a horseshoe of fluted columns under a
    ring beam and a shallow dome, a sun disc over the altar, stone lanterns at the steps."""
    shrine_base(k, "stone", "moss", tiers=2)
    altar(k, "stone", "moss")
    ring = []
    for i in range(7):
        a = math.pi * (0.15 + 0.7 * i / 6) + math.pi
        p = G(math.cos(a) * 3.0, math.sin(a) * 3.0 * -1 - 0.2, 0.4)
        k.column(p, 0.27, 3.2, "stone", broken=0.0, weather="moss")
        ring.append(p)
    pts = [G(math.cos(math.pi * (1.15 + 0.7 * t / 20)) * 3.0, -math.sin(math.pi * (1.15 + 0.7 * t / 20)) * 3.0 - 0.2, 4.35) for t in range(21)]
    k.tube(pts, 0.26, "stone", sides=6)
    k.dome(G(0, -0.6, 4.35), 2.5, "stone")
    k.cyl(G(0, -2.06, 3.3), 0.45, 0.45, 0.06, "gilt", segs=24, rot=Matrix.Rotation(math.pi / 2, 4, "X"))
    for i in range(12):
        a = i / 12 * math.tau
        k.block(G(math.cos(a) * 0.62, -2.06, 3.3 + math.sin(a) * 0.62), Vector((0.06, 0.04, 0.22)), "gilt", yaw=0, tilt=(0, -a + math.pi / 2), chip=0.0, bevel=0.01)
    for sx in (-1, 1):
        k.lantern(G(sx * 2.2, 4.4, 0.0), "stone", "flame")
    k.steps(G(0, 3.5, 0.0) , 2.6, 2, 0.2, 0.4, yaw=math.pi, slot="stone", weather="moss")
    k.rubble(G(4.5, 2.0), 1.5, 5, "stone", "moss")


def shrine_frost(k):
    """Shrine of Stillness (Frost Peaks): massive granite on four squat pillars, a steep slab roof carrying
    snow, a snowdrift against the back, lanterns half buried."""
    shrine_base(k, "granite", "snow", tiers=1)
    altar(k, "granite", "snow")
    for x, z in ((-2.6, -2.6), (2.6, -2.6), (-2.6, 2.4), (2.6, 2.4)):
        k.block(G(x, z, 0.4 + 1.5), Vector((0.75, 0.75, 3.0)), "granite", bevel=0.08, chip=0.04, solid=True, weather="snow")
        k.block(G(x, z, 0.4 + 3.1), Vector((1.0, 1.0, 0.3)), "granite", bevel=0.06, weather="snow")
    for sx in (-1, 1):
        k.block(G(sx * 1.7, 0, 5.0), Vector((3.9, 7.2, 0.35)), "granite", tilt=(0.0, sx * -0.62), bevel=0.06, chip=0.04, weather="snow")
    k.block(G(0, 0, 6.2), Vector((0.5, 7.4, 0.4)), "granite", bevel=0.05, weather="snow")
    for sx in (-1, 1):
        k.block(G(sx * 2.6, 0, 3.75), Vector((0.5, 6.0, 0.4)), "granite", bevel=0.05, weather="snow")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(G(0.5, -4.6, -0.4)) @ Matrix.Diagonal((4.2, 1.8, 1.4, 1.0)), verts=bm.verts)
    k._chip(bm, 0.25)
    k._put(bm, "snow")
    for sx in (-1, 1):
        k.lantern(G(sx * 2.4, 4.6, -0.25), "granite", "flame")


def shrine_ember(k):
    """Shrine of the Forge (Ember Wastes): basalt hexagonal columns, slanted slabs, a brazier bowl on the altar,
    ash on the up-faces and glowing seams in the floor."""
    shrine_base(k, "basalt", "ash", tiers=1)
    altar(k, "basalt", "ash", front_relief=False)
    k.cyl(G(0, -2.4, 3.2), 0.35, 0.65, 0.5, "basalt", segs=6)
    k.block(G(0, -2.4, 3.42), Vector((0.8, 0.8, 0.06)), "ember", chip=0.0)
    for i in range(6):
        a = i / 6 * math.tau + 0.3
        p = G(math.cos(a) * 3.1, math.sin(a) * 3.1, 0.4)
        h = 2.6 + (i % 3) * 0.6
        k.cyl(p + Vector((0, 0, h * 0.5)), 0.38, 0.36, h, "basalt", segs=6, chip=0.03)
        k.collider(p + Vector((0, 0, h * 0.5)), Vector((0.75, 0.75, h)))
        k.block(p + Vector((0, 0, h + 0.15)), Vector((0.9, 0.9, 0.3)), "basalt", yaw=a, tilt=(0.15, 0.1), weather="ash")
    for i in range(5):
        a = i / 5 * math.tau
        k.block(G(math.cos(a) * 1.6, math.sin(a) * 1.6, 0.41), Vector((2.4, 0.08, 0.02)), "ember", yaw=a + 0.4, chip=0.0, bevel=0.0)
    k.rubble(G(4.6, 3.0), 1.8, 7, "basalt", "ash")


def shrine_glow(k):
    """Shrine of Light (Glow Hollow): a round platform under curving ribs that meet in a crown, a lens on the
    altar, glow-moss in the joints."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=3.9, radius2=3.7, depth=0.4)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(G(0, 0, 0.2)), verts=bm.verts)
    k._chip(bm, 0.02)
    k._put(bm, "stone", "glowmoss")
    k.collider(G(0, 0, 0.2), Vector((7.0, 7.0, 0.4)))
    altar(k, "stone", "glowmoss", front_relief=False)
    k.cyl(G(0, -2.4, 3.15), 0.26, 0.26, 0.3, "stone", segs=12)
    for i in range(7):
        a = i / 7 * math.tau + math.pi / 2
        foot = G(math.cos(a) * 3.4, math.sin(a) * 3.4, 0.4)
        pts = []
        for t in range(13):
            u = t / 12
            r = 3.4 * (1 - u) ** 0.8
            pts.append(G(math.cos(a) * r, math.sin(a) * r, 0.4 + 5.2 * math.sin(u * math.pi / 2)))
        k.tube(pts, 0.17 - 0.0, "stone", sides=7)
        k.collider(foot + Vector((0, 0, 1.0)), Vector((0.4, 0.4, 2.0)))
    k.cyl(G(0, 0, 5.7), 0.55, 0.2, 0.5, "stone", segs=12)
    bm2 = bmesh.new()
    bmesh.ops.create_icosphere(bm2, subdivisions=2, radius=0.3)
    bmesh.ops.transform(bm2, matrix=Matrix.Translation(G(0, -2.4, 3.55)), verts=bm2.verts)
    k._put(bm2, "crystal")


def shrine_west(k):
    """Shrine of Memory (the west): a ring of eight weathered columns, the lintels that still stand, two fallen,
    the names of the dead cut into a ring of stones; ivy and moss everywhere."""
    shrine_base(k, "stone", "moss", tiers=1)
    altar(k, "stone", "moss")
    for i in range(8):
        a = i / 8 * math.tau + math.pi / 8
        p = G(math.cos(a) * 3.1, math.sin(a) * 3.1, 0.4)
        broken = 0.55 if i in (2, 5) else 0.0
        k.column(p, 0.24, 3.0, "stone", flutes=10, broken=broken, weather="moss")
        if not broken and i not in (1, 4):
            b = (i + 1) / 8 * math.tau + math.pi / 8
            q = G(math.cos(b) * 3.1, math.sin(b) * 3.1, 0.4)
            mid = (p + q) * 0.5 + Vector((0, 0, 3.75))
            k.block(mid, Vector(((q - p).length + 0.4, 0.5, 0.42)), "stone", yaw=math.atan2((q - p).y, (q - p).x), bevel=0.05, weather="moss")
    k.drum(G(4.6, 1.5), 0.24, 1.2, 0.6, "stone")
    k.drum(G(-4.4, 2.6), 0.24, 0.9, 2.1, "stone")
    k.block(G(-4.5, 2.0, 0.25), Vector((2.2, 0.5, 0.42)), "stone", yaw=0.4, tilt=(0.1, 0.05), weather="moss")
    k.rubble(G(3.5, 4.0), 1.2, 4, "stone", "moss")


def shrine_hidden(k):
    """Hidden Shrine of the Path: a sealed portal half-swallowed by an earth mound, a carved facade with no door,
    worn steps going down to it."""
    shrine_base(k, "stone", "moss", tiers=1)
    altar(k, "stone", "moss")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    bmesh.ops.transform(bm, matrix=Matrix.Translation(G(0, -4.4, -0.6)) @ Matrix.Diagonal((5.2, 3.0, 3.4, 1.0)), verts=bm.verts)
    k._chip(bm, 0.25)
    k._put(bm, "earth")
    k.collider(G(0, -4.6, 1.0), Vector((8.0, 3.6, 3.0)))
    for sx in (-1, 1):
        k.block(G(sx * 1.75, -3.25, 2.0), Vector((0.8, 0.6, 3.6)), "stone", bevel=0.06, weather="moss", solid=True)
    k.block(G(0, -3.25, 4.0), Vector((4.6, 0.7, 0.6)), "stone", bevel=0.06, weather="moss")
    k.block(G(0, -3.2, 2.2), Vector((2.7, 0.3, 3.3)), "stone", bevel=0.02)
    for i in range(5):
        k.block(G(-0.9 + i * 0.45, -3.04, 3.3), Vector((0.32, 0.06, 0.32)), "stone", chip=0.0)
    k.rubble(G(-3.8, 2.5), 1.4, 6, "stone", "moss")


# ---------------------------------------------------------------- ruins

def ruin_fort(k, size=12.0, slot="granite", weather="snow"):
    """An ancient fortification: curtain walls with a gate, a broken round tower, fallen merlons."""
    s = size * 0.5
    k.block(G(0, 0, 0.2), Vector((size + 1.0, size + 1.0, 0.4)), slot, bevel=0.05, chip=0.04, weather=weather)
    k.collider(G(0, 0, 0.2), Vector((size + 1.0, size + 1.0, 0.4)))
    k.wall(G(-s, -s, 0.4), G(s, -s, 0.4), 4.2, 1.0, slot, ruin=0.45, weather=weather)
    k.wall(G(-s, -s, 0.4), G(-s, s, 0.4), 3.6, 1.0, slot, ruin=0.6, weather=weather)
    k.wall(G(s, s, 0.4), G(s, -s, 0.4), 2.8, 1.0, slot, ruin=0.75, weather=weather)
    k.wall(G(-s, s, 0.4), G(s, s, 0.4), 3.4, 1.0, slot, ruin=0.5, weather=weather, gap=(s - 1.6, s + 1.6, 2.6))
    # the broken round tower in the north-east corner
    for r in range(9):
        z = 0.4 + r * 0.5
        segs = 14
        for i in range(segs):
            a = i / segs * math.tau
            if r > 3 and (a > math.pi * (1.2 - r * 0.05) and a < math.pi * 1.9):
                continue    # the collapsed side
            p = G(s + math.cos(a) * 2.1, -s + math.sin(a) * 2.1, z + 0.25)
            k.block(p, Vector((0.95, 0.9, 0.48)), slot, yaw=-a + math.pi / 2, bevel=0.03, chip=0.03, weather=weather)
    k.collider(G(s, -s, 2.4), Vector((4.2, 4.2, 4.0)))
    for i in range(6):
        k.block(G(-s + 1.5 + i * 1.6, -s + 1.6, 0.65), Vector((0.6, 0.5, 0.5)), slot, yaw=i * 0.7, tilt=(0.3, 0.2), weather=weather)
    k.rubble(G(s - 2.0, -s + 3.0), 2.5, 12, slot, weather)


def ruin_temple(k, slot="basalt", weather="ash", columns=10):
    """A collapsed temple: a stepped podium, a double row of columns (some standing, some snapped, drums
    fallen), the cella's back wall with its doorway, roof beams down across the floor."""
    k.block(G(0, 0, 0.3), Vector((12.0, 16.0, 0.6)), slot, bevel=0.06, chip=0.03, weather=weather)
    k.collider(G(0, 0, 0.3), Vector((12.0, 16.0, 0.6)))
    k.steps(G(0, 8.0, 0.0), 6.0, 3, 0.2, 0.45, yaw=math.pi, slot=slot, weather=weather)
    for row in (-1, 1):
        for i in range(columns // 2):
            z = 6.0 - i * 3.0
            broken = [0.0, 0.35, 0.0, 0.7, 0.2][i % 5] if row > 0 else [0.5, 0.0, 0.8, 0.0, 0.3][i % 5]
            k.column(G(row * 4.6, z, 0.6), 0.42, 5.0, slot, flutes=16, broken=broken, weather=weather)
            if broken > 0.3:
                k.drum(G(row * 6.3, z + 0.8), 0.42, 1.0, 0.3 * row, slot)
    k.wall(G(-4.5, -6.5, 0.6), G(4.5, -6.5, 0.6), 5.2, 1.0, slot, ruin=0.35, weather=weather, gap=(3.4, 5.6, 3.0))
    k.wall(G(-4.5, -6.5, 0.6), G(-4.5, -2.0, 0.6), 3.2, 0.9, slot, ruin=0.6, weather=weather)
    k.block(G(1.0, 1.0, 0.9), Vector((0.5, 9.0, 0.6)), slot, yaw=0.3, tilt=(0.0, 0.06), weather=weather, solid=True)
    k.block(G(-1.8, -1.5, 0.9), Vector((0.5, 7.0, 0.55)), slot, yaw=-0.5, tilt=(0.05, 0.0), weather=weather, solid=True)
    k.rubble(G(3.0, -4.0), 2.2, 10, slot, weather)


def ruin_forge(k):
    """The Golem Forge: a forge hall of heavy basalt walls, its great chimney cone broken off, anvil stones."""
    slot, weather = "basalt", "ash"
    k.block(G(0, 0, 0.2), Vector((15.0, 15.0, 0.4)), slot, bevel=0.06, weather=weather)
    k.collider(G(0, 0, 0.2), Vector((15.0, 15.0, 0.4)))
    k.wall(G(-7, -7, 0.4), G(7, -7, 0.4), 5.0, 1.2, slot, ruin=0.4, weather=weather)
    k.wall(G(-7, -7, 0.4), G(-7, 7, 0.4), 4.0, 1.2, slot, ruin=0.55, weather=weather)
    k.wall(G(7, 7, 0.4), G(7, -7, 0.4), 3.2, 1.2, slot, ruin=0.7, weather=weather)
    k.wall(G(-7, 7, 0.4), G(7, 7, 0.4), 3.0, 1.2, slot, ruin=0.6, weather=weather, gap=(5.0, 9.0, 3.2))
    # the chimney (the glowing mouth is drawn by the game at (4, 0.9, -0.2))
    for r in range(8):
        rad = 2.2 - r * 0.12
        z = 0.4 + r * 0.5
        segs = 12
        for i in range(segs):
            a = i / segs * math.tau
            if r > 5 and i in (2, 3, 4):
                continue
            if r < 3 and 2 <= i <= 4:
                continue    # the forge mouth faces +z
            k.block(G(4.0 + math.cos(a) * rad, -2.0 + math.sin(a) * rad, z + 0.25), Vector((1.05, 0.85, 0.48)), slot, yaw=-a + math.pi / 2, bevel=0.03, chip=0.03, weather=weather)
    k.collider(G(4.0, -2.8, 2.0), Vector((4.4, 2.6, 3.6)))
    for i in range(3):
        k.block(G(-5.0, -4.0 + i * 3.0, 0.65), Vector((1.6, 2.4, 0.5)), slot, bevel=0.08, chip=0.05, solid=True, weather=weather)
    k.rubble(G(-2.0, 4.0), 3.0, 12, slot, weather)


# ---------------------------------------------------------------- caves

def cave(k, outcrop=(15.0, 12.0, 8.5), chamber=(6.5, 5.5, 4.2), tunnel_len=9.0, rock="rock", accent=None, ice=False, pool=False, seed=1):
    """A rock outcrop with a natural mouth facing +z (Godot), a winding tunnel and a chamber with a real floor.
    The floor is at height 0; the outcrop's base goes 4 m down so it sits into any ground."""
    rng = random.Random(seed)
    sx, sy, sz = outcrop
    # The hollow first (a winding tunnel of overlapping blobs into a chamber); the rock is then sized round it.
    pts = []
    y0 = -(sy * 0.5 + 1.5)
    for i in range(7):
        t = i / 6
        pts.append(Vector((math.sin(t * 2.4 + seed) * 1.6, y0 + t * tunnel_len, 1.4)))   # starts outside the mouth (Blender -y = Godot +z)
    blobs = [(p, 2.0 + 0.3 * math.sin(i)) for i, p in enumerate(pts)]
    cc = pts[-1] + Vector((0, chamber[1] * 0.75, 0.8))
    front = y0 + 2.2
    back = cc.y + chamber[1] + 3.0
    sx = max(sx, chamber[0] * 2.0 + 7.0)
    sy = back - front
    sz = max(sz, chamber[2] * 1.5 + 3.5)
    mid_y = (front + back) * 0.5
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=5, radius=1.0)
    for v in bm.verts:
        p = v.co.copy()
        d = 1.0 + 0.18 * noise.fractal(p * 1.7 + Vector((seed, 0, 0)), 0.5, 2.0, 4) + 0.05 * math.sin(p.z * 14.0)   # rock strata
        v.co = Vector((p.x * sx * 0.5 * d, mid_y + p.y * sy * 0.5 * d, max(p.z * sz * d * 0.85, -4.0) + 1.0))
    shell = bpy.data.objects.new("shell", bpy.data.meshes.new("shell"))
    bm.to_mesh(shell.data)
    bm.free()
    bpy.context.collection.objects.link(shell)
    cut = bmesh.new()
    for p, r in blobs:
        bmesh.ops.create_icosphere(cut, subdivisions=3, radius=r, matrix=Matrix.Translation(p) @ Matrix.Diagonal((1.0, 1.0, 1.15, 1.0)))
    bmesh.ops.create_icosphere(cut, subdivisions=4, radius=1.0, matrix=Matrix.Translation(cc) @ Matrix.Diagonal((chamber[0], chamber[1], chamber[2], 1.0)))
    for v in cut.verts:
        v.co += Vector((noise.noise(v.co * 0.9), noise.noise(v.co * 0.9 + Vector((5, 0, 0))), noise.noise(v.co * 0.9 + Vector((0, 9, 0))))) * 0.35
    hollow = bpy.data.objects.new("hollow", bpy.data.meshes.new("hollow"))
    cut.to_mesh(hollow.data)
    cut.free()
    bpy.context.collection.objects.link(hollow)
    mod = shell.modifiers.new("cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = hollow
    mod.solver = "EXACT"
    mod.use_self = True          # the hollow is overlapping blobs
    mod.use_hole_tolerant = True
    bpy.context.view_layer.objects.active = shell
    bpy.ops.object.modifier_apply(modifier="cut")
    bm = bmesh.new()
    bm.from_mesh(shell.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Inside faces below the floor go: the floor is its own mesh.
    k_rock = bmesh.new()
    _merge(k_rock, bm)
    k.bm[rock + "-col"] = k_rock
    # Floor: a gently uneven sheet wherever the hollow reaches down to it.
    fl = bmesh.new()
    step = 0.7
    grid = {}
    xs = [i * step for i in range(int(-sx / step), int(sx / step) + 1)]
    ys = [j * step for j in range(int(-sy / step) - 4, int(sy / step) + 8)]
    def inside(x, y):
        for p, r in blobs:
            if (Vector((x, y)) - p.xy).length < r * 0.95:
                return True
        d = Vector(((x - cc.x) / chamber[0], (y - cc.y) / chamber[1]))
        return d.length < 0.97
    for x in xs:
        for y in ys:
            if inside(x, y):
                grid[(round(x, 2), round(y, 2))] = fl.verts.new((x, y, 0.05 + 0.12 * noise.noise(Vector((x * 0.4, y * 0.4, seed)))))
    for (x, y), v in list(grid.items()):
        a = grid.get((round(x + step, 2), y))
        b = grid.get((round(x + step, 2), round(y + step, 2)))
        c = grid.get((x, round(y + step, 2)))
        if a and b and c:
            fl.faces.new((v, a, b, c))
    k.bm["floor-col"] = fl
    # Stalactites and stalagmites in the chamber.
    for i in range(int(chamber[0] * chamber[1] * 0.35)):
        a = rng.uniform(0, math.tau)
        d = math.sqrt(rng.random()) * 0.8
        x = cc.x + math.cos(a) * chamber[0] * d
        y = cc.y + math.sin(a) * chamber[1] * d
        top = cc.z + chamber[2] * math.sqrt(max(0.0, 1 - d * d)) * 0.95
        h = rng.uniform(0.5, 1.8) * (1.0 - d * 0.5)
        k.cyl(Vector((x, y, top - h * 0.5)), 0.22 * h, 0.02, h, "ice" if ice else rock, segs=7, rot=Matrix.Rotation(math.pi, 4, "X"), chip=0.03)
        if rng.random() < 0.45 and d > 0.25:
            h2 = rng.uniform(0.3, 1.2)
            k.cyl(Vector((x + 0.2, y, 0.05 + h2 * 0.5)), 0.28 * h2 + 0.05, 0.03, h2, "ice" if ice else rock, segs=7, chip=0.03)
            k.collider(Vector((x + 0.2, y, h2 * 0.5)), Vector((0.5 * h2 + 0.1, 0.5 * h2 + 0.1, h2)))
    if accent:
        for i in range(9):
            a = rng.uniform(0, math.tau)
            x = cc.x + math.cos(a) * chamber[0] * 0.8
            y = cc.y + math.sin(a) * chamber[1] * 0.8
            for j in range(3):
                h = rng.uniform(0.6, 1.6)
                k.cyl(Vector((x + j * 0.25, y, h * 0.5)), 0.12, 0.0, h, accent, segs=6, rot=Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "Y"), chip=0.0)
    if pool:
        pbm = bmesh.new()
        bmesh.ops.create_circle(pbm, cap_ends=True, segments=24, radius=2.6)
        bmesh.ops.transform(pbm, matrix=Matrix.Translation(cc + Vector((1.0, 0.5, -cc.z + 0.12))) @ Matrix.Diagonal((1.3, 1.0, 1.0, 1.0)), verts=pbm.verts)
        k._put(pbm, "pool")
    k.rubble(pts[0] + Vector((2.5, -1.0, 0.0)), 2.0, 6, rock)
    bpy.data.objects.remove(hollow)
    bpy.data.objects.remove(shell)
    # Where the floor is, for the game (people, creatures and grass): Godot x, z, size, as a print.
    lo = Vector((min(xs), min(ys)))
    print("floor box (blender): chamber centre", tuple(round(c, 2) for c in cc), "tunnel from", tuple(round(c, 2) for c in pts[0]))


# ---------------------------------------------------------------- other

def remains(k):
    """Bones (Corpses' last stage): a skull, a ribcage, a spine, the long bones."""
    k.cyl(V(0, 0.75, 0.12), 0.11, 0.1, 0.2, "bone", segs=10, rot=Matrix.Rotation(math.pi / 2, 4, "X"))
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.1, matrix=Matrix.Translation(V(0, 0.82, 0.1)) @ Matrix.Diagonal((0.9, 1.15, 0.85, 1.0)))
    k._put(bm, "bone")
    for i in range(6):
        y = 0.45 - i * 0.07
        pts = [V(math.cos(a) * 0.15 * (1 - i * 0.05), y, 0.02 + math.sin(a) * 0.09) for a in [j / 8 * math.pi for j in range(9)]]
        k.tube(pts, 0.011, "bone", sides=5)
    k.tube([V(0, 0.6 - i * 0.12, 0.03) for i in range(8)], 0.018, "bone", sides=6)
    for sx in (-1, 1):
        k.tube([V(sx * 0.1, -0.25, 0.03), V(sx * 0.13, -0.7, 0.03)], 0.022, "bone", sides=6)
        k.tube([V(sx * 0.13, -0.74, 0.03), V(sx * 0.16, -1.15, 0.03)], 0.018, "bone", sides=6)
        k.tube([V(sx * 0.22, 0.45, 0.03), V(sx * 0.38, 0.1, 0.03)], 0.015, "bone", sides=5)
    k.cols.clear()


SITES = {
    "shrine_hub": (shrine_hub, 11), "shrine_frost": (shrine_frost, 12), "shrine_ember": (shrine_ember, 13),
    "shrine_glow": (shrine_glow, 14), "shrine_west": (shrine_west, 15), "shrine_hidden": (shrine_hidden, 16),
    "ruin_fort": (ruin_fort, 21), "ruin_temple": (ruin_temple, 22), "ruin_forge": (ruin_forge, 23),
    "ruin_ashen": (lambda k: ruin_temple(k, "stone", "moss", 8), 24),
    "cave_glacier": (lambda k: cave(k, (16.0, 13.0, 9.0), (7.0, 6.0, 4.6), 9.0, "rock", "ice", ice=True, seed=3), 31),
    "cave_frost": (lambda k: cave(k, (14.0, 12.0, 8.0), (6.0, 5.0, 4.0), 8.0, "rock", None, seed=5), 32),
    "cave_grotto": (lambda k: cave(k, (17.0, 14.0, 9.0), (7.5, 6.5, 4.8), 10.0, "rock", "crystal", pool=True, seed=7), 33),
    "remains": (remains, 41),
}


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if a in SITES] or list(SITES)
    for name in want:
        fn, seed = SITES[name]
        kit = Kit(seed)
        fn(kit)
        kit.export(name)
