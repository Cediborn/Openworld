"""Shared chisels for the Western Crowns' beasts: noise, stone blocks, knotwork, and
Blender's baker (high-detail sculpt -> light game model with painted textures).

Author: Claude (NAMAROTH). Runs in Blender's Python module (pip install bpy).
"""
import logging
import math
import os
import sys

import bpy  # first: bmesh and mathutils only exist once it is in
import numpy as np
import xatlas
from scipy.spatial import cKDTree

logging.disable(logging.INFO)
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "refmodel"))
import cut  # noqa: E402
import rig  # noqa: E402
import sculpt  # noqa: E402

GAME = os.path.join(HERE, "..", "..", "..", "game")
OUT = os.path.join(GAME, "assets", "creatures")
_grids = {}


# ---------------------------------------------------------------- noise

def noise(p, freq, seed=0):
    """Smooth value noise, 0..1, at points p (N, 3)."""
    if seed not in _grids:
        _grids[seed] = np.random.default_rng(1000 + seed).random((32, 32, 32)).astype(np.float32)
    g = _grids[seed]
    c = np.asarray(p, np.float32) * freq + 11.3 * (seed + 1)
    i = np.floor(c).astype(np.int64)
    f = (c - i).astype(np.float32)
    f = f * f * (3 - 2 * f)
    i &= 31
    j = (i + 1) & 31
    out = np.zeros(len(c), np.float32)
    for a in range(8):
        k = [(j if (a >> d) & 1 else i)[:, d] for d in range(3)]
        w = np.ones(len(c), np.float32)
        for d in range(3):
            w *= f[:, d] if (a >> d) & 1 else 1 - f[:, d]
        out += g[k[0], k[1], k[2]] * w
    return out


def fbm(p, freq, seed=0, octaves=4, gain=0.5):
    """Layered noise, about -1..1."""
    out, amp, tot = 0.0, 1.0, 0.0
    for o in range(octaves):
        out = out + (noise(p, freq * 2 ** o, seed + o) * 2 - 1) * amp
        tot += amp
        amp *= gain
    return out / tot


def step(a, b, x):
    t = np.clip((np.asarray(x) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    """a to b by t; colours (.., 3) take one t per point."""
    a, b, t = np.asarray(a), np.asarray(b), np.asarray(t)
    if t.ndim and 3 in (a.shape[-1:] + b.shape[-1:]) and t.shape[-1:] != (3,):
        t = t[..., None]
    return a + (b - a) * t


# ---------------------------------------------------------------- meshes

def subdivide(v, f):
    """Each triangle into four."""
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
    key = e[:, 0].astype(np.int64) * len(v) + e[:, 1]
    u, inv = np.unique(key, return_inverse=True)
    mid = 0.5 * (v[u // len(v)] + v[u % len(v)])
    n = len(f)
    a, b, c = inv[:n] + len(v), inv[n:2 * n] + len(v), inv[2 * n:] + len(v)
    f2 = np.concatenate([np.stack(q, 1) for q in ((f[:, 0], a, c), (f[:, 1], b, a), (f[:, 2], c, b), (a, b, c))])
    return np.concatenate([v, mid]), f2


def smooth(v, f, times=1, k=0.5):
    """Laplacian smoothing (takes the voxel steps off)."""
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    n = np.bincount(np.concatenate([e[:, 0], e[:, 1]]), minlength=len(v)).astype(float)
    for _ in range(times):
        acc = np.stack([np.bincount(e[:, 0], v[e[:, 1], d], len(v)) + np.bincount(e[:, 1], v[e[:, 0], d], len(v)) for d in range(3)], 1)
        v = v + k * (acc / n[:, None] - v)
    return v


def seeds_on(v, radius, seed=0):
    """Points spread over the surface, at least radius[i] apart (radius per vertex)."""
    rng = np.random.default_rng(seed)
    order = rng.permutation(len(v))
    radius = np.broadcast_to(radius, len(v))
    tree = cKDTree(v)
    free = np.ones(len(v), bool)
    out = []
    for i in order:
        if free[i]:
            out.append(i)
            free[tree.query_ball_point(v[i], radius[i])] = False
    return np.array(out)


def blocks(p, seeds):
    """Which stone each point belongs to, and how far it is from the joint with the next."""
    d, i = cKDTree(seeds).query(p, k=2, workers=-1)
    gap = np.linalg.norm(seeds[i[:, 0]] - seeds[i[:, 1]], axis=1)
    return i[:, 0], (d[:, 1] ** 2 - d[:, 0] ** 2) / (2 * np.maximum(gap, 1e-6))


def braid(u, v):
    """Two strands woven along u (one full twist per unit), v from -1 to 1 across the band.
    Returns the height of the carving: 1 on a strand, 0 in the ground between."""
    out = np.zeros(len(u))
    for k in (0, 1):
        s = 1.0 if k == 0 else -1.0
        y = 0.5 * s * np.sin(2 * np.pi * u)
        slope = 0.5 * s * 2 * np.pi * np.cos(2 * np.pi * u) * 0.42
        d = np.abs(v - y) / np.sqrt(1 + slope ** 2)
        strand = 1 - step(0.17, 0.25, d)
        strand *= 1 - 0.55 * (1 - step(0.02, 0.07, d))      # a line down its middle
        cross = np.abs(((u * 2 + 0.5) % 1) - 0.5) / 2        # distance (in u) to the nearest crossing
        under = (np.floor(u * 2 + 0.5).astype(int) + k) % 2 == 0
        strand = np.where(under, strand * step(0.10, 0.15, cross), strand)
        out = np.maximum(out, strand)
    edge = step(0.80, 0.86, np.abs(v)) * (1 - step(0.96, 1.0, np.abs(v)))
    return np.maximum(out, edge)


def spiral(dx, dy, r_max, turns=2.6):
    """A triskele-like double spiral about (0, 0): 1 on the raised line, 0 in the groove, and how much of it applies."""
    r = np.hypot(dx, dy)
    a = np.arctan2(dy, dx) / (2 * np.pi)
    ph = (r / r_max * turns * 1.0 - a) * 2 % 1.0
    line = step(0.12, 0.28, np.abs(ph - 0.5) * 2)
    return line, 1 - step(r_max * 0.9, r_max, r)


# ---------------------------------------------------------------- Blender: baking and pictures

def to_blender(name, v, f, colours=None):
    """Our axes (Y up, facing -Z) -> a Blender object (Z up)."""
    me = bpy.data.meshes.new(name)
    vb = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).astype(np.float32)
    me.vertices.add(len(vb))
    me.vertices.foreach_set("co", vb.ravel())
    me.loops.add(len(f) * 3)
    me.loops.foreach_set("vertex_index", f.astype(np.int32).ravel())
    me.polygons.add(len(f))
    me.polygons.foreach_set("loop_start", np.arange(0, len(f) * 3, 3, dtype=np.int32))
    me.polygons.foreach_set("use_smooth", np.ones(len(f), bool))
    me.update(calc_edges=True)
    for k, c in (colours or {}).items():
        at = me.color_attributes.new(k, "FLOAT_COLOR", "POINT")
        at.data.foreach_set("color", np.concatenate([c, np.ones((len(c), 1))], 1).astype(np.float32).ravel())
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    return o


def _emit(name, attr, ao=0.0, samples=12):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out, em = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeEmission")
    nt.links.new(em.outputs[0], out.inputs[0])
    a = nt.nodes.new("ShaderNodeVertexColor")
    a.layer_name = attr
    src = a.outputs[0]
    if ao > 0:
        n = nt.nodes.new("ShaderNodeAmbientOcclusion")
        n.samples = samples
        n.inputs["Distance"].default_value = ao
        r = nt.nodes.new("ShaderNodeMapRange")
        r.inputs["To Min"].default_value = 0.22
        nt.links.new(n.outputs["AO"], r.inputs[0])
        x = nt.nodes.new("ShaderNodeMix")
        x.data_type, x.blend_type = "RGBA", "MULTIPLY"
        x.inputs[0].default_value = 1.0
        nt.links.new(src, x.inputs[6])
        nt.links.new(r.outputs[0], x.inputs[7])
        src = x.outputs[2]
    nt.links.new(src, em.inputs[0])
    return m


def unwrap(parts, size, padding=5):
    """One sheet for several meshes [(v, f)]: returns [(vertex map, faces, uv)]."""
    atlas = xatlas.Atlas()
    for v, f in parts:
        atlas.add_mesh(v.astype(np.float32), f.astype(np.uint32))
    po = xatlas.PackOptions()
    po.padding, po.resolution, po.bilinear = padding, size, True
    atlas.generate(pack_options=po)
    return [(atlas[i][0], atlas[i][1].astype(np.int64), atlas[i][2].astype(float)) for i in range(len(parts))]


def bake(high, low_v, low_f, low_uv, size, ao=0.12, cage=0.03, glow_size=None):
    """high: a Blender object with colour attributes "Col" and "Glow". Returns (albedo, normal, glow) float images,
    rows from the top as glTF wants them."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.view_settings.view_transform = "Standard"
    low = to_blender("low", low_v, low_f)
    uv = low.data.uv_layers.new(name="UVMap")
    q = low_uv[low_f.ravel()].copy()
    q[:, 1] = 1 - q[:, 1]
    uv.data.foreach_set("uv", q.astype(np.float32).ravel())
    # Smooth across the unwrap's seams.
    m = low.modifiers.new("w", "WELD")
    m.merge_threshold = 1e-6
    out = []
    for what in ("albedo", "normal", "glow"):
        n = size if what != "glow" else (glow_size or size // 2)
        img = bpy.data.images.new(what, n, n, alpha=False, float_buffer=True)
        img.colorspace_settings.name = "Non-Color"
        t = bpy.data.materials.new("target_" + what)
        t.use_nodes = True
        node = t.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = img
        t.node_tree.nodes.active = node
        low.data.materials.clear()
        low.data.materials.append(t)
        high.data.materials.clear()
        high.data.materials.append(_emit("h_" + what, "Glow" if what == "glow" else "Col", ao if what == "albedo" else 0.0))
        bpy.ops.object.select_all(action="DESELECT")
        high.select_set(True)
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        sc.cycles.samples = 4 if what == "albedo" else 1
        kw = dict(use_selected_to_active=True, cage_extrusion=cage, max_ray_distance=cage * 2.5, margin=8, margin_type="EXTEND")
        if what == "normal":
            bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT", **kw)
        else:
            bpy.ops.object.bake(type="EMIT", **kw)
        a = np.empty(n * n * 4, np.float32)
        img.pixels.foreach_get(a)
        out.append(a.reshape(n, n, 4)[::-1, :, :3].copy())
        bpy.data.images.remove(img)
    bpy.data.objects.remove(low)
    return out


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


def linear(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def picture(path, v, f, uv, albedo, normal, glow, gold=(1.0, 0.62, 0.18), violet=(0.55, 0.12, 1.0), views=((35, 8), (90, 4), (150, 10)), res=(640, 720), samples=24, extra=(), strength=3.0, look=0.5, dist=2.35):
    """Pictures of the finished light model with its textures, the way the game shows it."""
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    o = to_blender("shown", v, f)
    u = o.data.uv_layers.new(name="UVMap")
    q = uv[f.ravel()].copy()
    q[:, 1] = 1 - q[:, 1]
    u.data.foreach_set("uv", q.astype(np.float32).ravel())
    w = o.modifiers.new("w", "WELD")
    w.merge_threshold = 1e-6
    m = bpy.data.materials.new("shown")
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.86

    def tex(a, name, data):
        im = bpy.data.images.new(name, a.shape[1], a.shape[0], alpha=False, float_buffer=True)
        im.colorspace_settings.name = "Non-Color" if data else "sRGB"
        im.pixels.foreach_set(np.concatenate([a[::-1], np.ones((*a.shape[:2], 1))], 2).astype(np.float32).ravel())
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = im
        return n
    nt.links.new(tex(linear(albedo), "a", True).outputs[0], b.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex(normal, "n", True).outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], b.inputs["Normal"])
    g = tex(glow[..., :1] * np.array(gold) + glow[..., 1:2] * np.array(violet), "g", True)
    nt.links.new(g.outputs[0], b.inputs["Emission Color"])
    b.inputs["Emission Strength"].default_value = strength
    o.data.materials.append(m)
    for e in extra:
        bpy.context.collection.objects.link(e)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.view_settings.view_transform = "AgX"
    wd = bpy.data.worlds.new("w")
    sc.world = wd
    wd.use_nodes = True
    wd.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.52, 0.66, 1)
    wd.node_tree.nodes["Background"].inputs[1].default_value = 0.75
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle = 3.6, 0.03
    sun.data.color = (1.0, 0.93, 0.82)
    sun.rotation_euler = (math.radians(48), 0, math.radians(35))
    bpy.context.collection.objects.link(sun)
    bpy.ops.mesh.primitive_plane_add(size=60)
    gm = bpy.data.materials.new("ground")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.10, 0.14, 0.06, 1)
    bpy.context.object.data.materials.append(gm)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 50
    bpy.context.collection.objects.link(cam)
    sc.camera = cam
    from mathutils import Vector
    h = float(np.ptp(v[:, 1]))
    span = max(h, float(np.ptp(v[:, 2])) * 0.95)
    c = Vector((0, -float((v[:, 2].max() + v[:, 2].min()) / 2), h * look))
    shots = []
    for i, (az, el) in enumerate(views):
        a, e = math.radians(az), math.radians(el)
        d = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))) * span * dist
        cam.location = c + d
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = path.replace(".jpg", "_%d.png" % i)
        bpy.ops.render.render(write_still=True)
        shots.append(sc.render.filepath)
    import cv2
    ims = [cv2.imread(s) for s in shots]
    cv2.imwrite(path, np.hstack(ims), [cv2.IMWRITE_JPEG_QUALITY, 92])
