"""Paints and writes the armour modelled in armour.py (read that first).

Each sheet gets a rectangle of the set's texture the size of the real thing, so rivets,
rings and weave are to scale; left and right share one. Everything is painted from the
sheet's own coordinates: height (which becomes the normal map), colour, rust, trim, shine.
The files keep the clothes kit's exact skeleton, so a piece fits any body that wears the kit.

Run (Blender's Python module):  python armour_paint.py [Crown Watch Hunt]
Author: Claude (NAMAROTH).
"""
import json
import math
import os
import struct
import sys

from armour import (BODY, CHAR, CLOTH, FUR, IRON, KIT, LEATHER, LIGHT, MAIL, OUT, QUILT, SIZE, STEEL, TRIM, VOID, Body, BVHTree, Piece, Vector, crown_set, gauss, hunt_set, np, step, watch_set)
import cv2
from carve import fbm, noise

METAL = {STEEL: 1.0, TRIM: 1.0, MAIL: 1.0, IRON: 1.0}


def lengths(P):
    w = np.linalg.norm(np.diff(P, axis=1), axis=2).sum(1).max()
    h = np.linalg.norm(np.diff(P, axis=0), axis=2).sum(0).max()
    return max(w, 1e-3), max(h, 1e-3)


def ring_closed(p):
    """A closed sheet's points with the first column again at the end."""
    return np.concatenate([p.P, p.P[:, :1]], 1) if p.closed else p.P


def pack(items, size, pad=3):
    """Shelves: {id: (w, h) metres} -> {id: (x, y, w, h) pixels}, as large as fits."""
    lo, hi = 50.0, 6000.0
    best = None
    for _ in range(22):
        k = (lo + hi) / 2
        rows = sorted(((i, max(4, int(math.ceil(w * k))), max(4, int(math.ceil(h * k)))) for i, (w, h) in items.items()), key=lambda r: -r[2])
        x = y = shelf = 0
        out, ok = {}, True
        for i, w, h in rows:
            if w + 2 * pad > size:
                ok = False
                break
            if x + w + 2 * pad > size:
                x, y, shelf = 0, y + shelf, 0
            if y + h + 2 * pad > size:
                ok = False
                break
            out[i] = (x + pad, y + pad, w, h)
            x += w + 2 * pad
            shelf = max(shelf, h + 2 * pad)
        if ok:
            best, lo = (out, k), k
        else:
            hi = k
    return best


def rings(u, v, d=0.0105):
    """Mail: rows of rings, each linked through the rows above and below."""
    out = np.zeros(np.shape(u))
    for k in range(2):
        a = u / d + 0.5 * k
        b = v / (d * 0.72) + 0.5 * k
        x, y = (a % 1) - 0.5, (b % 1) - 0.5
        r = np.hypot(x, y * 0.86)
        ring = np.sqrt(np.clip(1 - ((r - 0.40) / 0.135) ** 2, 0, 1))
        tilt = 0.45 * (y + 0.5) if k == 0 else 0.45 * (0.5 - y)
        out = np.maximum(out, ring * (0.6 + tilt))
    return out


def crown_mark(w, h):
    """The Crownsguard's badge: a gold crown of five points, 1 where it is gold."""
    k = 4
    im = np.zeros((h * k, w * k), np.uint8)
    q = lambda x, y: (int(x * w * k), int(y * h * k))
    base = [q(.12, .92), q(.88, .92), q(.86, .76), q(.14, .76)]
    cv2.fillPoly(im, [np.array(base)], 255, cv2.LINE_AA)
    pts = [q(.13, .72), q(.03, .28), q(.24, .50), q(.30, .16), q(.42, .46), q(.50, .06), q(.58, .46), q(.70, .16), q(.76, .50), q(.97, .28), q(.87, .72)]
    cv2.fillPoly(im, [np.array(pts)], 255, cv2.LINE_AA)
    for x, y, r in ((.03, .24, .035), (.30, .12, .035), (.50, .035, .042), (.70, .12, .035), (.97, .24, .035)):
        cv2.circle(im, q(x, y), int(r * w * k), 255, -1, cv2.LINE_AA)
    for x in (.26, .42, .58, .74):
        cv2.circle(im, q(x, .84), int(.024 * w * k), 0, -1, cv2.LINE_AA)
    cv2.fillPoly(im, [np.array([q(.44, .62), q(.50, .30), q(.56, .62), q(.50, .69)])], 0, cv2.LINE_AA)
    return cv2.resize(im, (w, h), interpolation=cv2.INTER_AREA).astype(np.float32) / 255


def paint(p, w_px, h_px, ao):
    """(height metres, colour, rust, trim, metal, shine) of one sheet, h_px x w_px."""
    P = ring_closed(p)
    wm, hm = lengths(P)
    V, U = np.meshgrid((np.arange(h_px) + 0.5) / h_px, (np.arange(w_px) + 0.5) / w_px, indexing="ij")
    rows, cols = P.shape[:2]
    q = np.dstack([cv2.remap(P[..., k].astype(np.float32), (U * (cols - 1)).astype(np.float32), (V * (rows - 1)).astype(np.float32), cv2.INTER_LINEAR) for k in range(3)]).reshape(-1, 3)
    A = cv2.remap(ao.astype(np.float32), (U * (cols - 1)).astype(np.float32), (V * (rows - 1)).astype(np.float32), cv2.INTER_LINEAR)
    n = lambda f, s: noise(q, f, s).reshape(h_px, w_px)
    fb = lambda f, s, o=4: fbm(q, f, s, o).reshape(h_px, w_px)
    u, v = U * wm, V * hm
    edge = np.minimum(np.minimum(v, hm - v), 1.0 if p.closed else np.minimum(u, wm - u))
    H = p.lift(u, v, U, V) if p.lift else np.zeros((h_px, w_px))
    m = p.mat
    metal = np.full((h_px, w_px), METAL.get(m, 0.0))
    trim = np.full((h_px, w_px), p.trim)
    shine = np.full((h_px, w_px), p.shine)
    rust = 0.5 * fb(9, 21) + 0.5 * fb(26, 25, 3)                      # -1..1
    rust = np.clip(0.42 + rust * 0.62 + (p.rust - 0.5) * 0.5 + (1 - A) * 0.45 + 0.30 * gauss(edge, 0.006), 0, 1)
    if m in (STEEL, IRON):
        c = np.array([0.66, 0.67, 0.70]) if m == STEEL else np.array([0.40, 0.40, 0.42])
        col = c * (1 + 0.07 * fb(14, 31))[..., None] * (1 - 0.09 * step(0.10, 0.55, fb(34, 33, 4)))[..., None]
        H = H + 0.00055 * fb(24, 35, 2) + 0.00012 * fb(180, 37, 2)       # the hammer's marks
        cut = 1 - step(0.0, 0.035, np.abs(fbm(q * np.array([1, 2.2, 0.8]), 13, 39, 2).reshape(h_px, w_px)))
        cut = cut * step(0.62, 0.74, n(6, 41))
        H = H - 0.00035 * cut                                          # old cuts, and
        col = col * (1 + 0.22 * cut)[..., None]
        col = col * (1 + 0.16 * gauss(edge, 0.0035))[..., None]          # edges worn bright
        shine = shine * (1 - 0.25 * step(0.5, 0.8, n(18, 43)))
    elif m == TRIM:
        col = np.array([0.56, 0.45, 0.29]) * (1 + 0.12 * fb(30, 31))[..., None]
        H = H + 0.0003 * fb(60, 35, 2)
        shine = shine * 0.9
    elif m == MAIL:
        r = rings(u, v)
        H = H + 0.0021 * r
        col = np.array([0.50, 0.50, 0.52]) * (0.22 + 0.80 * r)[..., None] * (1 + 0.10 * fb(12, 31))[..., None]
        metal = 0.35 + 0.65 * step(0.15, 0.5, r)
        shine = 0.20 + 0.45 * r
        rust = rust * 0.85
    elif m == CLOTH:
        weave = np.sin(u * 2 * np.pi / 0.0036) * np.sin(v * 2 * np.pi / 0.0036)
        H = H + 0.00022 * weave + 0.0010 * fb(16, 35, 3)
        col = np.array([0.40, 0.055, 0.055]) * (0.86 + 0.22 * n(9, 31) + 0.05 * weave + 0.10 * fb(40, 33, 2))[..., None]
        if p.name == "surcoat":
            mw, mh = 0.250, 0.205
            x0, y0 = wm / 2 - mw / 2, 0.085
            bw, bh = int(mw / wm * w_px), int(mh / hm * h_px)
            badge = np.zeros((h_px, w_px), np.float32)
            a, b = int(y0 / hm * h_px), int(x0 / wm * w_px)
            badge[a:a + bh, b:b + bw] = crown_mark(bw, bh)
            gold = np.array([0.74, 0.55, 0.20]) * (0.86 + 0.26 * n(60, 45))[..., None]
            worn = badge * (1 - 0.45 * step(0.6, 0.8, n(34, 47)))
            col = col * (1 - worn)[..., None] + gold * worn[..., None]
            H = H + 0.0009 * cv2.GaussianBlur(badge, (0, 0), 0.8)
            shine = shine + 0.35 * worn
            trim = np.maximum(trim, badge)
            slash = np.zeros((h_px, w_px), np.uint8)                   # the cuts across it (they open as it wears)
            for x, y, l, t in ((-.045, .10, .24, 2), (.005, .13, .20, 3), (-.075, .20, .15, 2), (.055, .08, .13, 2)):
                s0 = (int((wm / 2 + x + l * .33) / wm * w_px), int((y0 + y - .075) / hm * h_px))
                s1 = (int((wm / 2 + x - l * .33) / wm * w_px), int((y0 + y - .075 + l * .78) / hm * h_px))
                cv2.line(slash, s0, s1, 255, max(1, int(t * w_px / 640)), cv2.LINE_AA)
            rust = np.maximum(rust, slash / 255.0)
        rust = np.clip(rust + (0.42 * step(0.62, 1.0, V) if p.w == "skirt" else 0.0), 0, 1)
    elif m == LEATHER:
        H = H + 0.0004 * fb(60, 35, 3)
        col = np.array([0.23, 0.135, 0.078]) * (0.80 + 0.36 * n(22, 31) + 0.10 * fb(90, 33, 2))[..., None] * (1 + 0.25 * gauss(edge, 0.0025))[..., None]
    elif m == QUILT:
        x = (u / 0.042) % 1
        H = H + 0.0045 * np.sqrt(np.clip(1 - (x * 2 - 1) ** 2, 0, 1)) - 0.0012 * (np.minimum(x, 1 - x) < 0.05) * (np.sin(v * 2 * np.pi / 0.007) > 0)
        weave = np.sin(u * 2 * np.pi / 0.0032) * np.sin(v * 2 * np.pi / 0.0032)
        H = H + 0.0002 * weave
        col = np.array([0.40, 0.36, 0.28]) * (0.84 + 0.24 * n(8, 31) + 0.05 * weave)[..., None] * (0.70 + 0.30 * step(0.0, 0.16, np.minimum(x, 1 - x)))[..., None]
    elif m == FUR:
        s = fbm(q * np.array([1, 1, 0.22]), 95, 31, 3).reshape(h_px, w_px)
        H = H + 0.0022 * s
        col = (np.array([0.36, 0.33, 0.29]) * (0.62 + 0.55 * n(16, 33)) [..., None]) * (1 + 0.55 * s)[..., None]
    elif m == VOID:
        col = np.full((h_px, w_px, 3), 0.012)
    else:
        col = np.ones((h_px, w_px, 3))
    if p.colour:
        col = p.colour(col, q.reshape(h_px, w_px, 3), U, V)
    col = np.clip(col, 0, 1) * (0.42 + 0.58 * A)[..., None]
    return H, col, rust, trim, metal, np.clip(shine, 0, 1)


def shade(pieces, B):
    """How open the sky is over every point of every sheet (0 shut in, 1 open)."""
    V, F = [], []
    for p in pieces:
        P = ring_closed(p)
        r, c = P.shape[:2]
        n = len(V)
        V += [Vector(x) for x in P.reshape(-1, 3)]
        F += [[n + i * c + j, n + i * c + j + 1, n + (i + 1) * c + j + 1, n + (i + 1) * c + j] for i in range(r - 1) for j in range(c - 1)]
    tree = BVHTree.FromPolygons(V, F)
    rng = np.random.default_rng(1)
    rays = rng.normal(size=(20, 3))
    rays /= np.linalg.norm(rays, axis=1, keepdims=True)
    out = {}
    for p in pieces:
        if p.share is not None:
            continue
        P = ring_closed(p)
        N = facing(P, p)
        A = np.ones(P.shape[:2])
        for i in range(P.shape[0]):
            for j in range(P.shape[1]):
                n = N[i, j]
                o = Vector(P[i, j] + n * 0.0035)
                hit = tot = 0.0
                for d in rays:
                    k = d @ n
                    if k < 0:
                        d, k = -d, -k
                    h = tree.ray_cast(o, Vector(d), 0.075)
                    tot += k + 1e-9
                    if h[0] is not None:
                        hit += k * (1 - h[3] / 0.075) ** 0.5
                A[i, j] = 1 - hit / tot
        out[id(p)] = cv2.GaussianBlur(A.astype(np.float32), (0, 0), 0.7)
    return out


def facing(P, p):
    """Outward normals of a sheet's points."""
    du = np.gradient(P, axis=1)
    if p.closed:
        du[:, 0] = du[:, -1] = (P[:, 1] - P[:, -2]) / 2
    N = np.cross(du, np.gradient(P, axis=0))
    N = np.nan_to_num(N)
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    c = P.reshape(-1, 3).mean(0)
    if ((P - c) * N).sum() < 0:
        N = -N
    if p.name.startswith(("guard", "fan", "belt_end", "belt_low_end", "splint", "glove")):       # flat things: out from the body
        out = P - np.array([0, 0.03, 0]) * 1.0
        out[..., 2] = 0
        if (out * N).sum() < 0:
            N = -N
    return N


# ---------------------------------------------------------------- writing, on the kit's own skeleton

def skirt_weights(B, P):
    out = []
    z0, z1 = B.joint["pelvis"][2] + 0.05, B.joint["calf_l"][2]
    for x, y, z in P:
        t = float(np.clip((z0 - z) / (z0 - z1), 0, 1))
        leg = 0.82 * float(step(0.05, 0.75, t))
        side = float(step(-0.075, 0.075, x))
        w = {"pelvis": 1 - leg, "thigh_l": leg * side, "thigh_r": leg * (1 - side)}
        out.append({k: v for k, v in w.items() if v > 0.02})
    return out


class Kit:
    """The clothes kit's skeleton and skin, to hang our own meshes on."""

    def __init__(self, sex):
        path = os.path.join(CHAR, KIT[sex])
        g = json.load(open(path))
        data = open(os.path.join(os.path.dirname(path), g["buffers"][0]["uri"]), "rb").read()
        sk = g["skins"][0]
        a = g["accessors"][sk["inverseBindMatrices"]]
        bv = g["bufferViews"][a["bufferView"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        self.ibm = np.frombuffer(data[off:off + 64 * a["count"]], np.float32).reshape(-1, 16)
        keep = [i for i, n in enumerate(g["nodes"]) if "mesh" not in n]
        new = {o: i for i, o in enumerate(keep)}
        self.nodes = []
        for i in keep:
            n = {k: v for k, v in g["nodes"][i].items() if k not in ("children", "skin")}
            kids = [new[c] for c in g["nodes"][i].get("children", []) if c in new]
            if kids:
                n["children"] = kids
            self.nodes.append(n)
        self.joints = [new[j] for j in sk["joints"]]
        self.names = [g["nodes"][j]["name"] for j in sk["joints"]]
        self.top = [new[r] for r in g["scenes"][g.get("scene", 0)]["nodes"] if r in new]
        self.skeleton = new.get(sk.get("skeleton", -1))
        self.arm = next(i for i, n in enumerate(self.nodes) if n.get("name") == "Armature")

    def write(self, path, meshes):
        """meshes: {name: (v, n, uv, f, [weights dict per vertex])} in glTF's axes. A sixth item, if there is one:
        {"color": (n, 4), "uv2": (n, 2), "morphs": {name: (dv, dn)}}."""
        blobs, views, accs = [], [], []

        def add(arr, comp, typ, target=None, bounds=False):
            raw = np.ascontiguousarray(arr).tobytes()
            off = sum(len(b) for b in blobs)
            blobs.append(raw + b"\0" * (-len(raw) % 4))
            view = {"buffer": 0, "byteOffset": off, "byteLength": len(raw)}
            if target:
                view["target"] = target
            views.append(view)
            acc = {"bufferView": len(views) - 1, "componentType": comp, "count": len(arr), "type": typ}
            if bounds:
                acc["min"], acc["max"] = [float(x) for x in arr.min(0)], [float(x) for x in arr.max(0)]
            accs.append(acc)
            return len(accs) - 1

        def few(arr, least, bounds=False):
            """what moves in a shape is a small part of a head: only that is written down (a sparse accessor)"""
            at = np.where(np.abs(arr).max(1) > least)[0]
            if len(at) > 0.8 * len(arr):
                return add(arr, 5126, "VEC3", None, bounds)
            at = at if len(at) else np.zeros(1, int)
            i, j = add(at.astype(np.uint16 if len(arr) < 65536 else np.uint32), 5123 if len(arr) < 65536 else 5125, "SCALAR"), add(arr[at], 5126, "VEC3")
            views_ = accs[i]["bufferView"], accs[j]["bufferView"]
            del accs[i:]
            acc = {"componentType": 5126, "count": len(arr), "type": "VEC3", "sparse": {"count": len(at), "indices": {"bufferView": views_[0], "componentType": 5123 if len(arr) < 65536 else 5125}, "values": {"bufferView": views_[1]}}}
            if bounds:
                low, high = np.minimum(arr[at].min(0), 0), np.maximum(arr[at].max(0), 0)
                acc["min"], acc["max"] = [float(x) for x in low], [float(x) for x in high]
            accs.append(acc)
            return len(accs) - 1
        nodes = [dict(n) for n in self.nodes]
        ms = []
        for name, (v, n, uv, f, w, *more) in meshes.items():
            J, W = np.zeros((len(v), 4), np.uint16), np.zeros((len(v), 4), np.float32)
            for i, d in enumerate(w):
                top = sorted(d.items(), key=lambda t: -t[1])[:4]
                s = sum(x for _, x in top)
                for k, (b, x) in enumerate(top):
                    J[i, k], W[i, k] = self.names.index(b), x / s
            at = {"POSITION": add(v.astype(np.float32), 5126, "VEC3", 34962, True), "NORMAL": add(n.astype(np.float32), 5126, "VEC3", 34962),
                  "TEXCOORD_0": add(uv.astype(np.float32), 5126, "VEC2", 34962), "JOINTS_0": add(J, 5123, "VEC4", 34962), "WEIGHTS_0": add(W, 5126, "VEC4", 34962)}
            more = more[0] if more else {}
            if "color" in more:
                at["COLOR_0"] = add(more["color"].astype(np.float32), 5126, "VEC4", 34962)
            if "uv2" in more:
                at["TEXCOORD_1"] = add(more["uv2"].astype(np.float32), 5126, "VEC2", 34962)
            ms.append({"name": name, "primitives": [{"attributes": at, "indices": add(f.astype(np.uint32).ravel(), 5125, "SCALAR", 34963)}]})
            if more.get("morphs"):
                ms[-1]["primitives"][0]["targets"] = [{"POSITION": few(dv.astype(np.float32), 4e-6, True), "NORMAL": few(dn.astype(np.float32), 2e-3)} for dv, dn in more["morphs"].values()]
                ms[-1]["weights"], ms[-1]["extras"] = [0.0] * len(more["morphs"]), {"targetNames": list(more["morphs"])}
            nodes.append({"name": name, "mesh": len(ms) - 1, "skin": 0})
            nodes[self.arm] = dict(nodes[self.arm], children=nodes[self.arm].get("children", []) + [len(nodes) - 1])
        skin = {"joints": self.joints, "inverseBindMatrices": add(self.ibm, 5126, "MAT4")}
        if self.skeleton is not None:
            skin["skeleton"] = self.skeleton
        g = {"asset": {"version": "2.0", "generator": "NAMAROTH armour"}, "scene": 0, "scenes": [{"nodes": self.top}], "nodes": nodes, "meshes": ms, "skins": [skin],
             "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": sum(len(b) for b in blobs)}]}
        js = json.dumps(g, separators=(",", ":")).encode()
        js += b" " * (-len(js) % 4)
        body = b"".join(blobs)
        with open(path, "wb") as fh:
            fh.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(body)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(body), 0x004E4942) + body)


IMPORT = '''[remap]

importer="scene"
importer_version=1
type="PackedScene"

[params]

nodes/root_type=""
nodes/root_name=""
meshes/ensure_tangents=true
meshes/generate_lods=true
meshes/create_shadow_meshes=true
skins/use_named_skins=true
animation/import=false
_subresources={
"nodes": {
"PATH:Armature/Skeleton3D": {
"retarget/bone_map": Resource("res://assets/character/Humanoid_map.tres")
}
}
}
gltf/naming_version=2
gltf/embedded_image_handling=1
'''


GLOVE = (0.215, 0.13)          # metres of the texture a glove is laid flat on


def glove(B, spot, sign):
    """A glove: the hand's own skin, a little out. Back and palm share one patch. (v, n, uv, f, w)"""
    x0 = B.joint["hand_l"][0] - 0.030
    keep = np.where((B.V[:B.first, 0] * sign > x0))[0]
    new = {int(k): i for i, k in enumerate(keep)}
    f = []
    for q in B.skin_faces:
        if all(i in new for i in q):
            q = [new[i] for i in q]
            f += [(q[0], q[i], q[i + 1]) for i in range(1, len(q) - 1)]
    n = B.normals[keep]
    v = B.V[keep] + n * 0.0036
    x, y, w, h = spot
    c = B.joint["hand_l"]
    gu = np.clip((v[:, 0] * sign - x0) / GLOVE[0], 0, 1)
    gv = np.clip((v[:, 1] - c[1]) / GLOVE[1] + 0.5, 0, 1)
    uv = np.stack([(x + 0.5 + gu * (w - 1)) / SIZE, (y + 0.5 + gv * (h - 1)) / SIZE], 1)
    return v, n, uv, np.array(f), [B.W[k] for k in keep]


def build(name, make):
    os.makedirs(OUT, exist_ok=True)
    patches = None
    img = {}
    for sex in ("male", "female"):
        B = Body(sex)
        slots = make(B)
        flat = [p for k, ps in slots.items() if ps for p in ps if not isinstance(p, tuple)]
        own = [p for p in flat if p.share is None]
        mitt = next((q[1] for ps in slots.values() if ps for q in ps if isinstance(q, tuple)), None)
        if mitt is not None:             # a flat patch to paint the gloves on
            g = np.zeros((5, 9, 3))
            g[..., 0], g[..., 1] = np.meshgrid(np.linspace(0, GLOVE[0], 9), np.linspace(0, GLOVE[1], 5))
            g[..., 0] += 5.0
            own.append(Piece("glove", g, mitt, {}, rust=0.35, shine=0.3))
        if patches is None:
            # Room on the sheet by real size; rims and rivets need less.
            want, seen = {}, {}
            for i, p in enumerate(own):
                w, h = lengths(ring_closed(p))
                k = 0.12 if p.mat in (VOID, LIGHT) else (0.40 if "rim" in p.name or "hem" in p.name else (0.8 if p.mat == MAIL else 1.0))
                if p.name.startswith("rivet"):
                    if "rivet" in seen:
                        continue
                    seen["rivet"] = i
                want[i] = (w * k, max(h * k, 0.007))
            at, dens = pack(want, SIZE)
            patches = (at, seen)
            print("%s: %d sheets, %.0f pixels a metre" % (name, len(own), dens))
        at, seen = patches
        spot = {id(p): at[i if i in at else seen["rivet"]] for i, p in enumerate(own)}
        if sex == "male":
            ao = shade(flat + own[-1:] if mitt is not None else flat, B)
            H = np.zeros((SIZE, SIZE), np.float32)
            N = np.dstack([np.zeros((SIZE, SIZE)), np.zeros((SIZE, SIZE)), np.ones((SIZE, SIZE))]).astype(np.float32)
            C, M, has = np.zeros((SIZE, SIZE, 3), np.float32), np.zeros((SIZE, SIZE, 4), np.float32), np.zeros((SIZE, SIZE), bool)
            for i, p in enumerate(own):
                if i not in at:
                    continue
                x, y, w, h = at[i]
                hh, col, rust, trim, metal, shine = paint(p, w, h, ao[id(p)])
                wm, hm = lengths(ring_closed(p))
                gy, gx = np.gradient(hh, hm / h, wm / w) if min(w, h) > 2 else (np.zeros((h, w)), np.zeros((h, w)))
                nn = np.dstack([-gx, gy, np.ones((h, w))])
                nn /= np.linalg.norm(nn, axis=2, keepdims=True)
                N[y:y + h, x:x + w], C[y:y + h, x:x + w] = nn, col
                M[y:y + h, x:x + w] = np.dstack([rust, trim, metal, shine])
                has[y:y + h, x:x + w] = True
            from scipy import ndimage
            _, idx = ndimage.distance_transform_edt(~has, return_indices=True)
            N, C, M = N[idx[0], idx[1]], C[idx[0], idx[1]], M[idx[0], idx[1]]
            base = os.path.join(OUT, name.lower())
            cv2.imwrite(base + "_albedo.png", (np.clip(C[..., ::-1], 0, 1) * 255).astype(np.uint8))
            cv2.imwrite(base + "_normal.png", ((N[..., ::-1] * 0.5 + 0.5) * 255).astype(np.uint8))
            cv2.imwrite(base + "_mask.png", (np.clip(M[..., [2, 1, 0, 3]], 0, 1) * 255).astype(np.uint8))
            img = {"albedo": C, "normal": N * 0.5 + 0.5, "mask": M}
        kit = Kit(sex)
        meshes = {}
        for slot, ps in slots.items():
            if not ps:
                continue
            V, NN, UV, F, W = [], [], [], [], []
            n0 = 0
            for p in ps:
                if isinstance(p, tuple):
                    for sg in (1, -1):
                        q = glove(B, spot[id(own[-1])], sg)
                        for a, b in zip((V, NN, UV), q[:3]):
                            a.append(b)
                        F.append(q[3] + n0)
                        W += q[4]
                        n0 += len(q[0])
                    continue
                P = ring_closed(p)
                r, c = P.shape[:2]
                nrm = facing(P, p)
                x, y, w, h = spot[id(p.share or p)]
                gu, gv = np.meshgrid(np.linspace(0, 1, c), np.linspace(0, 1, r))
                uv = np.stack([(x + 0.5 + gu * (w - 1)) / SIZE, (y + 0.5 + gv * (h - 1)) / SIZE], 2)
                Q = P.reshape(-1, 3)
                if isinstance(p.w, dict):
                    ww = [p.w] * len(Q)
                elif isinstance(p.w, list):
                    ww = p.w
                elif p.w == "skirt":
                    ww = skirt_weights(B, Q)
                else:
                    ww = B.weights(Q)
                quads = np.array([[i * c + j, i * c + j + 1, (i + 1) * c + j + 1, (i + 1) * c + j] for i in range(r - 1) for j in range(c - 1) if not (p.holes and p.holes(i, j))])
                tri = np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])
                fn = np.cross(Q[tri[:, 1]] - Q[tri[:, 0]], Q[tri[:, 2]] - Q[tri[:, 0]])
                bad = (fn * nrm.reshape(-1, 3)[tri].mean(1)).sum(1) < 0
                area = np.linalg.norm(fn, axis=1) > 1e-10
                tri[bad] = tri[bad][:, ::-1]
                tri = tri[area]
                V.append(Q)
                NN.append(nrm.reshape(-1, 3))
                UV.append(uv.reshape(-1, 2))
                F.append(tri + n0)
                W += ww
                n0 += len(Q)
            v, n, uv, f = np.concatenate(V), np.concatenate(NN), np.concatenate(UV), np.concatenate(F)
            gl = lambda a: np.stack([a[:, 0], a[:, 2], -a[:, 1]], 1)
            meshes["%s_%s" % (name, slot)] = (gl(v), gl(n), uv, f, W)
        path = os.path.join(OUT, "%s_%s.glb" % (name.lower(), sex))
        kit.write(path, meshes)
        if not os.path.exists(path + ".import"):
            open(path + ".import", "w").write(IMPORT)
        print("%s %s: %s, %d KB" % (name, sex, ", ".join("%s %d" % (k.split("_", 1)[1], len(m[3])) for k, m in meshes.items()), os.path.getsize(path) // 1024))
        if sex == "male" and "--picture" in sys.argv:
            np.savez_compressed("/tmp/armour_%s.npz" % name, **{k: np.concatenate([m[0], m[1]], 1) for k, m in meshes.items()}, **{k + "_uv": m[2] for k, m in meshes.items()}, **{k + "_f": m[3] for k, m in meshes.items()}, **img)


SETS = {"Crown": crown_set, "Watch": watch_set, "Hunt": hunt_set}

if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for nm, make in SETS.items():
        if not want or nm in want:
            build(nm, make)
