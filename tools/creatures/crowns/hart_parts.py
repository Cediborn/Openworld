"""The Stone Hart's loose parts, each its own model so the fight can break or swing it:

  neck, shoulder, leg   the three crystal growths (the weak points), rooted in the skin
  rope                  the cord slung between the antlers
  rune0..rune3, cord    four rune stones on their strings, and the fifth string, empty

Every part sits where it belongs on StoneHart.glb standing at rest (metres, facing -Z), with
its origin where it is fixed: a growth's root, a string's knot. Placed from the user's sheet
(Ancient Stag Guardian.jpg). Vertex colours carry the look; the stones also get a small
picture with their runes (StoneHart_runes.png, red: what glows).

Run (Blender's Python module):  python hart_parts.py
Writes game/assets/creatures/StoneHart_parts.glb. Author: Claude (NAMAROTH).
"""
import copy
import math
import os

from carve import OUT, bpy, noise, np, sculpt, step
import cv2
from scipy import ndimage
from stags import FRONT, HART, SIDE, Photos, crystal, crystal_colour

GROWTHS = {   # root (x, y) -> tip (x, y) on the side view, thickness; how far it leans out of the body
    "neck": [((563, 440), (569, 420), 4.8, .5), ((556, 434), (555, 412), 3.8, .5), ((567, 430), (576, 404), 5.4, .55), ((556, 422), (556, 395), 4.4, .5), ((564, 417), (573, 385), 5.8, .6), ((573, 414), (583, 396), 4.2, .5),
             ((560, 406), (563, 379), 4.8, .5), ((569, 402), (578, 371), 5.6, .6), ((578, 400), (589, 381), 4.4, .5), ((571, 391), (577, 364), 5.0, .55), ((579, 386), (585, 359), 5.0, .55), ((582, 376), (590, 347), 4.8, .5), ((585, 380), (593, 362), 3.6, .5)],
    "shoulder": [((620, 432), (641, 381), 8.6, .42), ((612, 438), (614, 407), 6.4, .5), ((606, 446), (600, 424), 4.8, .6), ((617, 448), (622, 417), 6.4, .75), ((626, 446), (641, 413), 6.4, .5), ((609, 452), (603, 436), 3.8, .7),
                 ((622, 454), (633, 433), 4.8, .7), ((614, 457), (612, 441), 3.6, .8), ((628, 452), (642, 436), 3.8, .5)],
    "leg": [((631, 536), (650, 497), 5.4, .5), ((626, 542), (635, 511), 4.8, .6), ((622, 547), (621, 526), 3.8, .7), ((630, 546), (643, 522), 4.4, .5), ((636, 540), (646, 520), 3.4, .4), ((625, 550), (628, 535), 3.2, .7)],
}
KNOTS = [(78, 147), (103, 164.5), (128, 174), (149, 177), (169, 174), (197, 165.5), (221, 147)]      # the rope, on the front view
STONES = [((103, 164.5), 183, 210, 15.5), ((149, 177), 197, 233.5, 19), ((169, 174), 184, 203.5, 11), ((197, 165.5), 179, 208, 15.5)]     # knot, top, bottom, width
ROPE_Z = 648          # the side view's column where rope and antlers meet
GLYPH = [[((.36, .24), (.36, .80)), ((.36, .30), (.70, .22)), ((.36, .44), (.60, .60)), ((.60, .60), (.60, .84)), ((.74, .44), (.70, .70))],
         [((.28, .26), (.62, .50)), ((.62, .50), (.30, .74)), ((.46, .62), (.70, .88)), ((.70, .44), (.72, .66))],
         [((.34, .28), (.64, .46)), ((.64, .46), (.36, .60)), ((.36, .60), (.66, .78))],
         [((.26, .24), (.74, .54)), ((.74, .24), (.26, .54)), ((.30, .84), (.50, .62)), ((.50, .62), (.70, .84))]]


def tube(pts, r, sides=6):
    pts = np.asarray(pts, float)
    V, F = [], []
    for i, p in enumerate(pts):
        d = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        a = np.cross(d, [0.02, 0.1, 1.0])
        a /= np.linalg.norm(a)
        b = np.cross(d, a)
        for k in range(sides):
            q = 2 * math.pi * k / sides + i * 0.5
            rr = r * (1 + 0.16 * math.cos(3 * q))          # the lay of the cord
            V.append(p + (a * math.cos(q) + b * math.sin(q)) * rr)
    for i in range(len(pts) - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            F += [(a, b, b + sides), (a, b + sides, a + sides)]
    return np.array(V), np.array(F)


def slab(w, h, t, rng):
    """A worn hexagonal stone hung by its top edge: outline in x, y (down from 0), thickness in z."""
    pts = np.array([(-.30, 0), (.30, 0), (.5, .17), (.5, .80), (.20, 1.0), (-.20, 1.0), (-.5, .80), (-.5, .17)]) * [w, -h]
    pts += rng.normal(0, w * 0.018, pts.shape)
    n = len(pts)
    mid = pts.mean(0)
    rings = [(0.86, -t), (1.0, -t * 0.55), (1.0, t * 0.55), (0.86, t)]
    V = [np.append(mid + (p - mid) * k, z) for k, z in rings for p in pts]
    F = []
    for r in range(3):
        for i in range(n):
            j = (i + 1) % n
            F += [(r * n + i, r * n + j, (r + 1) * n + j), (r * n + i, (r + 1) * n + j, (r + 1) * n + i)]
    for i in range(1, n - 1):
        F += [(0, i + 1, i), (3 * n, 3 * n + i, 3 * n + i + 1)]
    v, f = np.array(V), np.array(F)
    c = v[f].mean(1) - v.mean(0)
    nn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    f[(nn * c).sum(1) < 0] = f[(nn * c).sum(1) < 0][:, ::-1]
    return v, f


def add(name, v, f, col, origin, uv=None, hard=True):
    """A Blender object in glTF's own axes (Y up), its origin at the given point."""
    v = np.asarray(v, float)
    me = bpy.data.meshes.new(name)
    q = v - origin
    me.from_pydata(np.stack([q[:, 0], -q[:, 2], q[:, 1]], 1).tolist(), [], np.asarray(f).tolist())
    me.polygons.foreach_set("use_smooth", np.full(len(me.polygons), not hard))
    at = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
    lin = np.where(col <= 0.04045, col / 12.92, ((np.clip(col, 0, 1) + 0.055) / 1.055) ** 2.4)
    loops = np.asarray(f).ravel()
    at.data.foreach_set("color", np.concatenate([lin, np.ones((len(lin), 1))], 1)[loops].astype(np.float32).ravel())
    layer = me.uv_layers.new(name="UVMap")
    layer.data.foreach_set("uv", (np.zeros((len(loops), 2)) if uv is None else uv[loops]).astype(np.float32).ravel())
    me.update()
    o = bpy.data.objects.new(name, me)
    o.location = (origin[0], -origin[2], origin[1])
    bpy.context.collection.objects.link(o)
    return o


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sp = copy.deepcopy(HART)
    sp["voxel"] = 0.012
    ph = Photos(sp)
    md, field = sculpt.sculpt(sp, ph.side_mask, ph.front_mask)
    k = sp["total"] / sp["height"]
    s = md.s

    def skin(x, y):
        """How far out the left flank's skin is at this point of the side view (px)."""
        p = md.at(x, y)
        xs = np.arange(field.shape[0])
        line = ndimage.map_coordinates(field, [xs, np.full(len(xs), (p[1] - md.lo[1]) / md.vox), np.full(len(xs), (p[2] - md.lo[2]) / md.vox)], order=1)
        inside = np.where(line > 0)[0]
        return (md.lo[0] + inside.max() * md.vox) / s if len(inside) else 20.0
    rng = np.random.default_rng(12)
    for name, rows in GROWTHS.items():
        V, F, C, U, n = [], [], [], [], 0
        roots = []
        for i, (a, b, r, out) in enumerate(rows):
            deep = skin(*a)
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            root, tip = md.at(*a, deep - r * 0.9), md.at(*b, max(deep, skin(*b) if name != "leg" else deep) + L * out * 0.55)
            v, f, t = crystal(root, tip, r * s, rng)
            tone = np.repeat(rng.random(len(f)), 3)
            V.append(v)
            F.append(f + n)
            C.append(crystal_colour(t, tone, np.zeros(len(v))))
            U.append(np.stack([t, np.full(len(v), rng.random())], 1))
            n += len(v)
            roots.append(root)
        o = np.mean(roots, 0) * k
        add(name, np.concatenate(V) * k, np.concatenate(F), np.concatenate(C), o, np.concatenate(U))
        print("%s: %d crystals, root %s m" % (name, len(rows), np.round(o, 2)))

    mid = sp["front"]["mid"]
    fy = lambda y: np.interp(y, [r[1] for r in sp["front"]["rows"]], [r[0] for r in sp["front"]["rows"]])
    at = lambda x, y: md.at(ROPE_Z, fy(y), mid - x)           # a point of the front view, in the rope's plane
    hemp, wet = np.array([0.36, 0.27, 0.18]), np.array([0.22, 0.16, 0.11])
    # The rope: a smooth sag through its knots, wound round each antler.
    kx, ky = np.array(KNOTS)[:, 0], np.array(KNOTS)[:, 1]
    from scipy.interpolate import CubicSpline
    xs = np.linspace(kx[0], kx[-1], 40)
    line = np.array([at(x, y) for x, y in zip(xs, CubicSpline(kx, ky)(xs))])
    V, F = tube(line, 1.7 * s)
    parts = [(V, F)]
    for x in (kx[0], kx[-1]):
        c = at(x, 143)
        for dy in (-1.6, 1.4):
            a = np.linspace(0, 2 * math.pi, 15)
            parts.append(tube(np.stack([c[0] + np.cos(a) * 9.4 * s, np.full(15, c[1] + dy * s) + np.sin(a) * 1.1 * s, c[2] + np.sin(a) * 9.8 * s], 1), 1.8 * s))
    for x, y in KNOTS[1:-1]:
        c = at(x, y)
        parts.append(tube([c + np.array([0, 2.6, 0]) * s, c + np.array([0, 1.2, 0.4]) * s, c - np.array([0, 1.2, -0.4]) * s, c - np.array([0, 3.0, 0]) * s], 2.9 * s))
    n, VV, FF = 0, [], []
    for v, f in parts:
        VV.append(v)
        FF.append(f + n)
        n += len(v)
    v = np.concatenate(VV)
    tone = noise(v, 90, 3)[:, None]
    o = (at(kx[0], ky[0]) + at(kx[-1], ky[-1])) / 2 * k
    add("rope", v * k, np.concatenate(FF), wet + (hemp - wet) * tone, o, hard=False)

    # The stones, and the string whose stone is gone.
    size = 512
    img, lit = np.zeros((size, size, 3), np.float32), np.zeros((size, size), np.float32)
    yy, xx = np.mgrid[:size, :size]
    p = np.stack([xx.ravel(), yy.ravel(), np.zeros(size * size)], 1) / size
    grain = (noise(p, 22, 5) * 0.45 + noise(p, 70, 6) * 0.35 + noise(p, 200, 7) * 0.2).reshape(size, size)
    img[:] = np.array([0.50, 0.50, 0.46]) * (0.62 + 0.62 * grain[..., None])
    lichen = step(0.62, 0.74, noise(p, 14, 8) * 0.6 + noise(p, 50, 9) * 0.4).reshape(size, size)[..., None]
    img = img * (1 - lichen * 0.5) + np.array([0.44, 0.47, 0.28]) * lichen * 0.5
    for i, (knot, top, bot, w) in enumerate(STONES):
        u0, v0, cell = (i % 2) * size // 2, (i // 2) * size // 2, size // 2
        cut_, glo = np.zeros((size, size), np.uint8), np.zeros((size, size), np.uint8)
        for a, b in GLYPH[i]:
            q = lambda e: (int((u0 + (0.12 + e[0] * 0.76) * cell) * 8), int((v0 + (0.10 + e[1] * 0.80) * cell) * 8))
            cv2.line(cut_, q(a), q(b), 255, 17, cv2.LINE_AA, 3)
            cv2.line(glo, q(a), q(b), 255, 9, cv2.LINE_AA, 3)
        c = cv2.GaussianBlur(cut_, (0, 0), 1.6).astype(np.float32)[..., None] / 255
        edge = np.roll(cut_, (3, 3), (0, 1)).astype(np.float32)[..., None] / 255 - cut_.astype(np.float32)[..., None] / 255
        img = np.clip(img * (1 - 0.72 * c) + np.clip(edge, 0, 1) * 0.10, 0, 1)
        lit = np.maximum(lit, glo.astype(np.float32) / 255)
        a, b = at(knot[0], knot[1] + 2.5), at(knot[0], top + 1.5)
        h, ww = (bot - top) * s, w * s
        sv, sf = slab(ww, h, 2.3 * s, np.random.default_rng(30 + i))
        uv = np.stack([(u0 + (0.5 + sv[:, 0] / ww * 0.96) * cell) / size, 1 - (v0 + (-sv[:, 1] / h * 0.96 + 0.02) * cell) / size], 1)
        top_at = at(knot[0], top)
        cv, cf = tube([a, a * 0.5 + b * 0.5 + np.array([0.0, 0, 0.3 * s]), b, b - np.array([0, 2.5 * s, 0])], 1.1 * s, 5)
        v = np.concatenate([sv + top_at, cv])
        col = np.concatenate([np.ones((len(sv), 3)), np.tile(hemp, (len(cv), 1))])
        uvs = np.concatenate([uv, np.full((len(cv), 2), 0.999)])          # (the string is painted by its vertex colour)
        add("rune%d" % i, v * k, np.concatenate([sf, cf + len(sv)]), col, a * k, uvs)
    img[:6, -6:] = 1.0
    lit[:6, -6:] = 0
    a = at(128, 176)
    c1 = tube([a, at(127.4, 184), at(126, 190)], 1.0 * s, 5)
    c2 = tube([a, at(128.6, 186), at(128.6, 196)], 1.0 * s, 5)
    v = np.concatenate([c1[0], c2[0]])
    add("cord", v * k, np.concatenate([c1[1], c2[1] + len(c1[0])]), np.tile(hemp, (len(v), 1)), a * k, np.full((len(v), 2), 0.999), hard=False)
    out = os.path.join(OUT, "StoneHart_parts.glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_apply=False)
    cv2.imwrite(os.path.join(OUT, "StoneHart_runes.png"), (np.dstack([img[..., ::-1], lit]) * 255).astype(np.uint8))
    print("wrote %s, %d KB; %d objects" % (os.path.basename(out), os.path.getsize(out) // 1024, len(bpy.data.objects)))


if __name__ == "__main__":
    main()
