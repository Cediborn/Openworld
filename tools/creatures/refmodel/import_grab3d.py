#!/usr/bin/env python3
"""Turns CC0 Grab3D animals (vendor/grab3d/<slug>.glb, fetched by
tools/fetch_vendor.py) into game creatures: the real sculpted mesh and its
painted textures, cut down to a game budget and fitted with the game's
creature skeleton (same bones as before, so gaits, riding and AI still work).

Author: Claude (Openworld). Run with the bpy venv:
    /tmp/bpyenv/bin/python tools/creatures/refmodel/import_grab3d.py [Name ...]

Steps: import the GLB in Blender, apply every transform, drop any armature it
came with, join the meshes, decimate to the triangle budget (UVs kept), turn it
to face -Z with its feet on y = 0 at the game height, then take its base colour
and normal maps (shrunk to `tex` px) and hand the mesh to rig.py, which fits
the template skeleton by landmarks and skins it.
"""
import io
import pathlib
import sys

import numpy as np
from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import rig  # noqa: E402

ROOT = HERE.parents[2]
SRC = ROOT / "game" / "assets" / "vendor" / "grab3d"
OUT = ROOT / "game" / "assets" / "creatures"

# game name: (grab3d slug, height m (ground to the top), template skeleton, options)
# height None = the template's. Options: tris, tex, rig ("quad" | "affine" | "none"),
# extra_tail, tint (multiply the colour map: black/white horses from the bay).
ANIMALS = {
    "HorseBrown": ("horse", None, "HorseBrown", dict(tris=18000, tex=2048, extra_tail=2)),
    "HorseBlack": ("horse", None, "HorseBlack", dict(tris=18000, tex=2048, extra_tail=2, recolour="black")),
    "HorseWhite": ("horse", None, "HorseWhite", dict(tris=18000, tex=2048, extra_tail=2, recolour="white")),
    "GreyDonkey": ("donkey", 1.55, "HorseBrown", dict(tris=12000)),
    "DomesticGoat": ("goat", 1.05, "RedDeer", dict(tris=10000)),
    "BlackBull": ("bull", 1.75, "WildBoar", dict(tris=12000)),
    "BengalTiger": ("tiger", 1.15, "GreyWolf", dict(tris=12000)),
    "VillageDog": ("german-shepherd", 0.72, "GreyWolf", dict(tris=10000)),
    "GreyWolf": ("wolf", None, "GreyWolf", dict(tris=12000)),
    "RedDeer": ("deer", None, "RedDeer", dict(tris=12000)),
    "NileCrocodile": ("crocodile", 0.6, "FireSalamander", dict(tris=10000, rig="affine")),
    "IndianCobra": ("cobra", 0.75, None, dict(tris=8000, rig="none")),
    "MuteSwan": ("swan", 1.2, None, dict(tris=6000, rig="none")),
    "Crow": ("crow", 0.45, None, dict(tris=5000, rig="none")),
}


def load_blender(path):
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            for m in list(o.modifiers):
                o.modifiers.remove(m)   # the source's own rig is not used
            o.parent = None if o.parent and o.parent.type == "ARMATURE" else o.parent
    for o in [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]:
        bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    return bpy.context.view_layer.objects.active


def decimate(obj, tris):
    import bpy
    n = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    if n > tris:
        m = obj.modifiers.new("dec", "DECIMATE")
        m.ratio = tris / n
        m.use_collapse_triangulate = True
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier="dec")
    m = obj.modifiers.new("tri", "TRIANGULATE")
    bpy.ops.object.modifier_apply(modifier="tri")


def material_maps(obj, size):
    """Base colour and normal map images of the (single) material, resized."""
    mat = obj.active_material
    base = normal = None
    for node in mat.node_tree.nodes:
        if node.type != "TEX_IMAGE" or not node.image:
            continue
        links = [l.to_socket.name for l in node.outputs["Color"].links]
        img = _to_array(node.image, size)
        to_nmap = any(l.to_node.type == "NORMAL_MAP" for l in node.outputs["Color"].links)
        if to_nmap:
            normal = img
        elif "Base Color" in links or base is None:
            base = img
    return base, normal


def _to_array(image, size):
    w, h = image.size
    px = np.array(image.pixels[:], np.float32).reshape(h, w, image.channels)[::-1, :, :3]
    if image.colorspace_settings.name == "sRGB":
        pass   # Blender keeps sRGB pixels as stored for byte images
    im = Image.fromarray((np.clip(px, 0, 1) * 255).astype(np.uint8)).resize((size, size), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0


def mesh_arrays(obj):
    """Per-corner split (UV seams) into glTF-style arrays, game axes (y up)."""
    me = obj.data
    me.calc_loop_triangles()
    uvl = me.uv_layers.active.data
    co = np.array([v.co[:] for v in me.vertices])
    key = {}
    verts, uvs, norms, faces = [], [], [], []
    me.calc_normals_split() if hasattr(me, "calc_normals_split") else None
    for tri in me.loop_triangles:
        f = []
        for li, vi in zip(tri.loops, tri.vertices):
            uv = tuple(np.round(uvl[li].uv[:], 5))
            k = (vi, uv)
            if k not in key:
                key[k] = len(verts)
                verts.append(co[vi])
                uvs.append(uv)
                norms.append(me.loops[li].normal[:] if hasattr(me.loops[li], "normal") else me.vertices[vi].normal[:])
            f.append(key[k])
        faces.append(f)
    v = np.asarray(verts)
    n = np.asarray(norms)
    # Blender z-up -> game y-up: (x, y, z) -> (x, z, -y)
    v = np.stack([v[:, 0], v[:, 2], -v[:, 1]], 1)
    n = np.stack([n[:, 0], n[:, 2], -n[:, 1]], 1)
    uv = np.asarray(uvs)
    uv = np.stack([uv[:, 0], 1.0 - uv[:, 1]], 1)   # glTF UVs start at the top
    return v, n, uv, np.asarray(faces, np.int64)


def orient(v, n, height):
    """Longest horizontal axis along z, head (the higher end) towards -z,
    feet on y = 0, centred, scaled to `height`."""
    ext = np.ptp(v, 0)
    if ext[0] > ext[2]:   # lying along x: turn a quarter
        v = np.stack([-v[:, 2], v[:, 1], v[:, 0]], 1)
        n = np.stack([-n[:, 2], n[:, 1], n[:, 0]], 1)
    zmid = 0.5 * (v[:, 2].min() + v[:, 2].max())
    front = v[v[:, 2] < zmid]
    back = v[v[:, 2] >= zmid]
    if np.percentile(back[:, 1], 98) > np.percentile(front[:, 1], 98):   # head is at +z: turn round
        v = v * np.array([-1, 1, -1])
        n = n * np.array([-1, 1, -1])
    v = v - np.array([0.5 * (v[:, 0].min() + v[:, 0].max()), v[:, 1].min(), 0.5 * (v[:, 2].min() + v[:, 2].max())])
    if height:
        v = v * (height / v[:, 1].max())
    return v, n


def recolour(img, how):
    """The bay's coat as a black or a grey-white horse (mane, legs, tack keep their dark)."""
    hsv = np.asarray(Image.fromarray((img * 255).astype(np.uint8)).convert("HSV")).astype(np.float32) / 255
    coat = (hsv[:, :, 1] > 0.35) & (hsv[:, :, 0] < 0.12) & (hsv[:, :, 2] > 0.18)   # warm red-brown hair
    lum = img @ np.array([0.299, 0.587, 0.114])
    out = img.copy()
    if how == "black":
        out[coat] = (lum[coat, None] * 0.35) * np.array([1.0, 0.97, 0.95])
    else:
        out[coat] = np.clip(0.62 + lum[coat, None] * 0.55, 0, 1) * np.array([0.97, 0.96, 0.93])
    return out


def build(name):
    import bpy  # noqa: F401
    slug, height, skel, opt = ANIMALS[name]
    src = SRC / f"{slug}.glb"
    if not src.exists():
        raise FileNotFoundError(f"{src} (run the Fetch assets workflow)")
    obj = load_blender(src)
    decimate(obj, opt.get("tris", 12000))
    size = opt.get("tex", 1024)
    base, normal = material_maps(obj, size)
    v, n, uv, f = mesh_arrays(obj)
    tmpl = (HERE / "templates" / f"{skel}.glb") if skel else None
    if height is None:
        height = rig.read_glb(tmpl)[0][:, 1].max()
    v, n = orient(v, n, height)
    if opt.get("recolour"):
        base = recolour(base, opt["recolour"])
    kind = opt.get("rig", "quad")
    if kind == "none":
        bones = [("Hips", None, np.zeros(3))]
        joints = np.zeros((len(v), 4), np.uint16)
        wts = np.zeros((len(v), 4), np.float32)
        wts[:, 0] = 1
    else:
        ov, ob = rig.read_glb(tmpl)
        bones = None
        if kind == "quad":
            try:
                bones = rig.fit_bones(ob, ov, v, opt.get("extra_tail", 0))
            except (IndexError, ValueError):
                kind = "affine"
        if bones is None:
            bones = rig.fit_affine(ob, ov, v)
        joints, wts = rig.skin(v, bones, quad=kind == "quad")
    rig.write_glb(OUT / f"{name}.glb", name, v, n, uv, f, joints, wts, bones, base, normal_img=normal)
    return len(v), len(f)


if __name__ == "__main__":
    for nm in sys.argv[1:] or list(ANIMALS):
        try:
            print(nm, build(nm))
        except Exception as e:
            print(nm, "FAILED", repr(e)[:300])
