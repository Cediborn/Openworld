"""Preview renders of a site .glb (Cycles, CPU). Usage:
  python render_site.py <glb> <out_prefix> <view> [<view> ...]
view: name:cx,cy,cz:tx,ty,tz[:lens]  (Blender coords: camera position, target)."""
import bpy, sys, math, os
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
glb, prefix, views = args[0], args[1], args[2:]
for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob)
bpy.ops.import_scene.gltf(filepath=glb)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = int(os.environ.get("SAMPLES", "24"))
sc.cycles.use_denoising = True
sc.cycles.max_bounces = 3
sc.render.resolution_x = int(os.environ.get("RX", "960"))
sc.render.resolution_y = int(os.environ.get("RY", "640"))
sc.render.image_settings.file_format = "JPEG"
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
sky = w.node_tree.nodes.new("ShaderNodeTexSky")
try:
    sky.sky_type = "NISHITA"
    sky.sun_elevation = math.radians(38)
    sky.sun_rotation = math.radians(150)
except Exception:
    pass
bg = w.node_tree.nodes["Background"]
bg.inputs["Strength"].default_value = 0.35
w.node_tree.links.new(sky.outputs[0], bg.inputs[0])
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 4.0
sun.rotation_euler = (math.radians(50), 0, math.radians(150))
bpy.context.collection.objects.link(sun)
# ground
bpy.ops.mesh.primitive_plane_add(size=800, location=(0, 0, -0.02))
g = bpy.context.active_object
gm = bpy.data.materials.new("ground")
gm.use_nodes = True
gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.42, 0.38, 0.22, 1)
g.data.materials.append(gm)
if os.environ.get("NIGHT"):
    bg.inputs["Strength"].default_value = 0.02
    sun.data.energy = 0.05
for v in views:
    parts = v.split(":")
    name = parts[0]
    c = [float(x) for x in parts[1].split(",")]
    t = [float(x) for x in parts[2].split(",")]
    lens = float(parts[3]) if len(parts) > 3 else 28.0
    cam = bpy.data.objects.new(name, bpy.data.cameras.new(name))
    cam.data.lens = lens
    cam.data.clip_end = 2000
    bpy.context.collection.objects.link(cam)
    cam.location = c
    cam.rotation_euler = (Vector(t) - Vector(c)).to_track_quat("-Z", "Y").to_euler()
    sc.camera = cam
    sc.render.filepath = "%s_%s.jpg" % (prefix, name)
    if os.environ.get("LIGHTS"):
        pass
    bpy.ops.render.render(write_still=True)
    print("rendered", sc.render.filepath)
