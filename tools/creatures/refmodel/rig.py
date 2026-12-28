"""Fits the game's creature skeleton to a carved mesh, skins it, and writes a
textured, skinned .glb the game's creature animator drives.

Author: Claude (Openworld).

The skeleton comes from the species' previous model (its .glb in
game/assets/creatures/), so every bone name and the gait code stay the same.
Landmarks are measured the same way on the old model and the new mesh (feet,
nose, tail tip, back height), and the old joints are mapped across with
piecewise-linear maps along each axis. Extra tail bones (Tail2, Tail3) are
added along the hanging tail when asked, for the springy tail.
"""
import io
import json
import struct

import numpy as np
from PIL import Image


# ---------------------------------------------------------------- reading the old model

def read_glb(path):
    """Returns (verts (N,3), bones [(name, parent, head)]) of a skinned glb."""
    raw = open(path, "rb").read()
    jl = struct.unpack_from("<I", raw, 12)[0]
    js = json.loads(raw[20:20 + jl])
    bin_off = 20 + jl + 8
    acc = js["accessors"][js["meshes"][0]["primitives"][0]["attributes"]["POSITION"]]
    bv = js["bufferViews"][acc["bufferView"]]
    off = bin_off + bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    verts = np.frombuffer(raw, np.float32, acc["count"] * 3, off).reshape(-1, 3).astype(float)
    skin = js["skins"][0]
    nodes = js["nodes"]
    joints = skin["joints"]
    parent_of = {}
    for i, n in enumerate(nodes):
        for c in n.get("children", []):
            parent_of[c] = i
    heads = {}

    def head(i):
        if i in heads:
            return heads[i]
        t = np.array(nodes[i].get("translation", [0, 0, 0]), float)
        p = parent_of.get(i)
        h = t + (head(p) if p is not None and p in joints else np.zeros(3))
        heads[i] = h
        return h
    bones = []
    for j in joints:
        p = parent_of.get(j)
        bones.append((nodes[j]["name"], nodes[p]["name"] if p in joints else None, head(j)))
    return verts, bones


# ---------------------------------------------------------------- landmarks

def landmarks(verts):
    h = verts[:, 1].max()
    low = verts[verts[:, 1] < 0.07 * h]
    zmid = np.median(low[:, 2])
    feet = {}
    for g, sel in (("F", low[:, 2] < zmid), ("H", low[:, 2] >= zmid)):
        part = low[sel]
        feet[g] = np.array([np.median(np.abs(part[:, 0])), np.median(part[:, 2])])
    zf, zh = feet["F"][1], feet["H"][1]
    mid = verts[(verts[:, 2] > zf + 0.33 * (zh - zf)) & (verts[:, 2] < zf + 0.67 * (zh - zf))]
    back = np.percentile(mid[:, 1], 98)
    belly = np.percentile(mid[np.abs(mid[:, 0]) < 0.2 * np.ptp(verts[:, 0])][:, 1], 2)
    return dict(h=h, zf=zf, zh=zh, xf=feet["F"][0], xh=feet["H"][0], back=back, belly=belly,
                nose=verts[:, 2].min(), tail=verts[:, 2].max(),
                width=np.ptp(verts[:, 0]))


def _pl(x, src, dst):
    """Piecewise-linear map through sorted control points (extrapolates linearly)."""
    src = np.asarray(src, float)
    dst = np.asarray(dst, float)
    o = np.argsort(src)
    src, dst = src[o], dst[o]
    if x <= src[0]:
        return dst[0] + (x - src[0]) * (dst[1] - dst[0]) / (src[1] - src[0])
    if x >= src[-1]:
        return dst[-1] + (x - src[-1]) * (dst[-1] - dst[-2]) / (src[-1] - src[-2])
    return float(np.interp(x, src, dst))


def fit_affine(old_bones, old_verts, new_verts):
    """For bipeds, floaters and six-legged things: per-axis box-to-box map."""
    lo_a, hi_a = old_verts.min(0), old_verts.max(0)
    lo_b, hi_b = new_verts.min(0), new_verts.max(0)
    s = (hi_b - lo_b) / np.maximum(hi_a - lo_a, 1e-6)
    out = []
    for name, parent, hd in old_bones:
        p = lo_b + (np.asarray(hd) - lo_a) * s
        p[0] = hd[0] * s[0]   # keep the centre line on x = 0
        out.append((name, parent, p))
    return out


def fit_bones(old_bones, old_verts, new_verts, extra_tail=0):
    a = landmarks(old_verts)
    b = landmarks(new_verts)
    zs_src = [a["nose"], a["zf"], a["zh"], a["tail"]]
    zs_dst = [b["nose"], b["zf"], b["zh"], b["tail"]]
    ys_src = [0.0, a["belly"], a["back"], a["h"]]
    ys_dst = [0.0, b["belly"], b["back"], b["h"]]
    out = []
    for name, parent, hd in old_bones:
        x, y, z = hd
        leg = name[:1] in "FH" and name[1:2].isdigit()
        if leg:
            g = name[0]
            xs = (b["xf"] / max(a["xf"], 1e-3)) if g == "F" else (b["xh"] / max(a["xh"], 1e-3))
            nx = x * xs
        else:
            nx = x * b["width"] / max(a["width"], 1e-3)
        out.append([name, parent, np.array([nx, _pl(y, ys_src, ys_dst), _pl(z, zs_src, zs_dst)])])
    if extra_tail:
        names = [o[0] for o in out]
        t = out[names.index("Tail")]
        root = t[2]
        # Follow the tail down: centroid of the mesh behind the root, in bands.
        behind = new_verts[(new_verts[:, 2] > root[2] - 0.05) & (np.abs(new_verts[:, 0]) < 0.25)]
        ys = np.linspace(root[1], behind[:, 1].min() + 0.05, extra_tail + 2)[1:-1]
        prev = "Tail"
        for k, y in enumerate(ys):
            band = behind[np.abs(behind[:, 1] - y) < 0.06]
            z = np.median(band[:, 2]) if len(band) else root[2] + 0.1
            nm = f"Tail{k + 2}"
            out.append([nm, prev, np.array([0.0, y, z])])
            prev = nm
    return [(n, p, np.asarray(h, float)) for n, p, h in out]


# ---------------------------------------------------------------- skinning

def _seg_dist(p, a, b):
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1)


def skin(verts, bones, sigma=None, quad=True):
    names = [b[0] for b in bones]
    heads = {b[0]: b[2] for b in bones}
    children = {n: [c[0] for c in bones if c[1] == n] for n in names}
    h = verts[:, 1].max()
    sigma = sigma or 0.025 * h
    D = np.full((len(verts), len(names)), 1e9)
    for j, (n, p, hd) in enumerate(bones):
        kids = children[n]
        if kids:
            # One segment per child; a bone owns the space up to its children.
            D[:, j] = np.min([_seg_dist(verts, hd, heads[c]) for c in kids], 0)
        else:
            tip = hd + (hd - heads[p]) * 0.6 if p else hd
            D[:, j] = _seg_dist(verts, hd, tip)
    if not quad:
        # Limbs (names ending _L/_R) keep to their own side of the body.
        for j, n in enumerate(names):
            if n.endswith("_L"):
                D[verts[:, 0] < -0.02 * h, j] += 1.0
            elif n.endswith("_R"):
                D[verts[:, 0] > 0.02 * h, j] += 1.0
        return _weights(D, sigma)
    # Gates: legs only move leg vertices of their own side and end.
    lm = landmarks(verts)
    zsplit = 0.5 * (lm["zf"] + lm["zh"])
    for j, n in enumerate(names):
        if n[:1] in "FH" and n[1:2].isdigit():
            side = 1 if n.endswith("_L") else -1
            wrong_side = verts[:, 0] * side < -0.02 * h
            wrong_end = (verts[:, 2] > zsplit) if n[0] == "F" else (verts[:, 2] < zsplit)
            D[wrong_side | wrong_end, j] += 1.0
            # The tail hangs on the centre line behind the hind legs: not a leg.
            if n[0] == "H":
                D[(np.abs(verts[:, 0]) < 0.45 * lm["xh"]) & (verts[:, 2] > lm["zh"] + 0.02 * h), j] += 1.0
            # The barrel above the belly line stays with the body, so a swinging
            # leg doesn't drag the flank with it.
            D[:, j] += np.clip(verts[:, 1] - (lm["belly"] + 0.04 * h), 0, None) * 1.5
        elif n.startswith("Tail"):
            # Only the hanging tail itself, not the rump in front of its root.
            D[verts[:, 2] < heads["Tail"][2] + 0.03 * h, j] += 1.0
        elif verts is not None:
            # Body bones do not reach down the legs.
            D[verts[:, 1] < lm["belly"] - 0.12 * h, j] += 1.0
    return _weights(D, sigma)


def _weights(D, sigma):
    dmin = D.min(1, keepdims=True)
    W = np.exp(-(D - dmin) / sigma)
    idx = np.argsort(-W, 1)[:, :4]
    top = np.take_along_axis(W, idx, 1)
    top[top < 0.03] = 0
    top /= top.sum(1, keepdims=True)
    return idx.astype(np.uint16), top.astype(np.float32)


# ---------------------------------------------------------------- writing

def write_glb(path, name, verts, norms, uv, faces, joints, wts, bones, tex_img, gloss=None, glow=None, jpeg_quality=88, normal_img=None, color=None):
    """Skinned glb with an embedded base-colour texture.
    COLOR_0: white (or `color`), alpha = 1 - glow. TEXCOORD_0: texture UV. TEXCOORD_1.x: gloss."""
    n = len(verts)
    gloss = np.zeros(n) if gloss is None else gloss
    glow = np.zeros(n) if glow is None else glow
    blobs, views, accs = [], [], []

    def add_bytes(data, target=None):
        off = sum(len(b) for b in blobs)
        blobs.append(data + b"\0" * ((-len(data)) % 4))
        v = {"buffer": 0, "byteOffset": off, "byteLength": len(data)}
        if target:
            v["target"] = target
        views.append(v)
        return len(views) - 1

    def add(arr, comp, typ, target=None, minmax=False, normalized=False):
        vi = add_bytes(np.ascontiguousarray(arr).tobytes(), target)
        acc = {"bufferView": vi, "componentType": comp, "count": len(arr), "type": typ}
        if normalized:
            acc["normalized"] = True
        if minmax:
            acc["min"] = [float(x) for x in arr.min(0)]
            acc["max"] = [float(x) for x in arr.max(0)]
        accs.append(acc)
        return len(accs) - 1

    F, U8, U16, U32 = 5126, 5121, 5123, 5125
    a_pos = add(verts.astype(np.float32), F, "VEC3", 34962, True)
    a_nor = add(norms.astype(np.float32), F, "VEC3", 34962)
    col = np.concatenate([np.full((n, 3), 255) if color is None else np.round(np.clip(color, 0, 1) * 255), np.round((1 - glow[:, None]) * 255)], 1).astype(np.uint8)
    a_col = add(col, U8, "VEC4", 34962, normalized=True)
    a_jnt = add(joints, U16, "VEC4", 34962)
    a_wgt = add(wts, F, "VEC4", 34962)
    a_uv = add(uv.astype(np.float32), F, "VEC2", 34962)
    a_uv2 = add(np.stack([gloss, np.zeros(n)], 1).astype(np.float32), F, "VEC2", 34962)
    a_idx = add(faces.astype(np.uint32).ravel(), U32, "SCALAR", 34963)
    buf = io.BytesIO()
    Image.fromarray((np.clip(tex_img, 0, 1) * 255).astype(np.uint8)).save(buf, "JPEG", quality=jpeg_quality)
    img_view = add_bytes(buf.getvalue())
    nrm_view = None
    if normal_img is not None:
        nb = io.BytesIO()
        Image.fromarray((np.clip(normal_img, 0, 1) * 255).astype(np.uint8)).save(nb, "PNG")
        nrm_view = add_bytes(nb.getvalue())

    names = [b[0] for b in bones]
    heads = {b[0]: np.asarray(b[2], float) for b in bones}
    nodes = [{"name": name, "children": [1]}, {"name": name + "_mesh", "mesh": 0, "skin": 0}]
    first = len(nodes)
    for nm, parent, hd in bones:
        rel = heads[nm] - (heads[parent] if parent else np.zeros(3))
        nodes.append({"name": nm, "translation": [float(x) for x in rel]})
    for i, (nm, parent, _) in enumerate(bones):
        if parent:
            nodes[first + names.index(parent)].setdefault("children", []).append(first + i)
        else:
            nodes[0]["children"].append(first + i)
    ibm = []
    for nm in names:
        m = np.eye(4)
        m[:3, 3] = -heads[nm]
        ibm.append(m.T.ravel())
    a_ibm = add(np.asarray(ibm, np.float32), F, "MAT4")
    gltf = {
        "asset": {"version": "2.0", "generator": "openworld refmodel"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": nodes,
        "meshes": [{"name": name, "primitives": [{
            "attributes": {"POSITION": a_pos, "NORMAL": a_nor, "COLOR_0": a_col, "JOINTS_0": a_jnt,
                           "WEIGHTS_0": a_wgt, "TEXCOORD_0": a_uv, "TEXCOORD_1": a_uv2},
            "indices": a_idx, "material": 0}]}],
        "materials": [dict({"name": name + "_skin", "pbrMetallicRoughness": {
            "baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 0.8}},
            **({"normalTexture": {"index": 1}} if nrm_view is not None else {}))],
        "textures": [{"source": 0, "sampler": 0}] + ([{"source": 1, "sampler": 0}] if nrm_view is not None else []),
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}],
        "images": [{"bufferView": img_view, "mimeType": "image/jpeg", "name": name + "_albedo"}]
                  + ([{"bufferView": nrm_view, "mimeType": "image/png", "name": name + "_normal"}] if nrm_view is not None else []),
        "skins": [{"joints": list(range(first, first + len(bones))), "inverseBindMatrices": a_ibm, "skeleton": first}],
        "accessors": accs, "bufferViews": views,
        "buffers": [{"byteLength": sum(len(b) for b in blobs)}],
    }
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * ((-len(js)) % 4)
    bin_ = b"".join(blobs)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + 8 + len(bin_)))
        f.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
        f.write(struct.pack("<II", len(bin_), 0x004E4942) + bin_)
