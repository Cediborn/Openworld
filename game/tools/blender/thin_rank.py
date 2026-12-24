"""Takes a baked suit of armour down to so many triangles (tools/bake_ranks.gd calls this): reads
and rewrites the file it is given. Blender's collapse keeps the seams of the painting, and carries
the second pose along in two more uv layers.
Author: Claude (NAMAROTH).
"""
import sys

import bpy
import numpy as np

path = sys.argv[1]
raw = open(path, "rb").read()
nv, ni, most = np.frombuffer(raw[:12], np.uint32)
at = 12


def take(n, w, t=np.float32):
    global at
    out = np.frombuffer(raw[at:at + n * w * 4], t).reshape(n, w)
    at += n * w * 4
    return out


v, u, u2, c, idx = take(nv, 3), take(nv, 2), take(nv, 2), take(nv, 3), take(ni // 3, 3, np.int32)
# Weld by place, so that the pieces of one plate hang together; the uvs stay on the corners.
key, back = np.unique(np.round(np.hstack([v, c]), 5), axis=0, return_inverse=True)
back = back.ravel()
tri = back[idx]
ok = (tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])
tri, corner = tri[ok], idx[ok].ravel()
me = bpy.data.meshes.new("rank")
me.from_pydata(key[:, :3].tolist(), [], tri[:, ::-1].tolist())
corner = idx[ok][:, ::-1].ravel()
for name, data in (("uv", u[corner]), ("part", u2[corner]), ("k0", c[corner][:, :2]), ("k1", np.stack([c[corner][:, 2], np.zeros(len(corner))], 1))):
    me.uv_layers.new(name=name).data.foreach_set("uv", data.astype(np.float32).ravel())
ob = bpy.data.objects.new("rank", me)
bpy.context.scene.collection.objects.link(ob)
mod = ob.modifiers.new("thin", "DECIMATE")
mod.ratio = min(1.0, most / len(tri))
mod.use_collapse_triangulate = True
out = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
out.calc_loop_triangles()
n = len(out.loops)
co = np.empty(len(out.vertices) * 3, np.float32); out.vertices.foreach_get("co", co)
vi = np.empty(n, np.int32); out.loops.foreach_get("vertex_index", vi)
layers = []
for name in ("uv", "part", "k0", "k1"):
    a = np.empty(n * 2, np.float32); out.uv_layers[name].data.foreach_get("uv", a); layers.append(a.reshape(-1, 2))
for p in out.polygons:
    p.use_smooth = True
nm = np.empty(n * 3, np.float32)
out.corner_normals.foreach_get("vector", nm)
full = np.hstack([co.reshape(-1, 3)[vi], -nm.reshape(-1, 3) * -1, layers[0], np.round(layers[1]), layers[2], layers[3][:, :1]]).astype(np.float32)
lt = np.empty(len(out.loop_triangles) * 3, np.int32); out.loop_triangles.foreach_get("loops", lt)
rows, inv = np.unique(np.round(full, 4), axis=0, return_inverse=True)
rows = rows.astype(np.float32)
t = inv.ravel()[lt].reshape(-1, 3)[:, ::-1].astype(np.int32)
with open(path, "wb") as f:
    f.write(np.array([len(rows), t.size, most], np.uint32).tobytes())
    for a in (rows[:, 0:3], rows[:, 3:6], rows[:, 6:8], rows[:, 8:10], rows[:, 10:13], t):
        f.write(np.ascontiguousarray(a).tobytes())
print("%d -> %d triangles, %d points" % (len(tri), len(t), len(rows)))
