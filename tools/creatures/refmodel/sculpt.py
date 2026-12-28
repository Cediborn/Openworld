"""Sculpts an animal from its turnaround sheet: one closed, jointed, photo-painted body.

Author: Claude (NAMAROTH).

species.py marks each animal on its side photo: where the body ends and the legs
begin, each leg's joints and thickness, the tail, ears and horns, and how wide the
body is along its length (read off the front photo). From that:

1. The body's outline (the photo's own, without legs, tail and ears) is inflated like
   a balloon to the given widths: no slices to mismatch, so nothing can be cut off.
2. Legs, tail, ears and horns are tapered limbs through their joints, both sides alike.
3. Everything melts into one solid (smooth union), which becomes the mesh.
4. Each point is painted from the photo that faces it: the side photo for the flanks,
   the front one for the face and chest, the back one for the rump. The photos are
   first extended past the figure's edge, so no backdrop ever shows on the animal.
5. Every vertex knows which limb it came from, so the skinning follows the real joints.

Model space: faces -Z, +Y up, feet on y = 0, metres. "px" are sheet pixels.
Upright creatures (species "upright") are the same with the front and side photos
swapped: their outline comes from the front, their depth from the side.
"""
import numpy as np
import pyfqmr
import xatlas
from PIL import Image, ImageDraw
from scipy import ndimage
from scipy.sparse import csr_matrix
from scipy.sparse.linalg import spsolve
from skimage import measure

import cut
import raster

FRONT, SIDE, BACK = 0, 2, 4
LIMBS = {"F": "Chest", "H": "Hips", "M": "Spine", "A": "Chest", "L": "Hips"}    # front, hind, middle legs; arms, legs


# ---------------------------------------------------------------- the outline

def poly_mask(shape, pts):
    im = Image.new("L", (shape[1], shape[0]), 0)
    ImageDraw.Draw(im).polygon([tuple(p) for p in pts], fill=1)
    return np.asarray(im).astype(bool)


def inflate(mask):
    """Height of a balloon over the outline (Poisson: round everywhere, zero at the edge)."""
    ys, xs = np.where(mask)
    n = len(ys)
    idx = -np.ones(mask.shape, int)
    idx[ys, xs] = np.arange(n)
    rows, cols = [np.arange(n)], [np.arange(n)]
    vals = [np.full(n, 4.0)]
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        j = idx[np.clip(ys + dy, 0, mask.shape[0] - 1), np.clip(xs + dx, 0, mask.shape[1] - 1)]
        k = j >= 0
        rows.append(np.arange(n)[k])
        cols.append(j[k])
        vals.append(np.full(k.sum(), -1.0))
    f = spsolve(csr_matrix((np.concatenate(vals), (np.concatenate(rows), np.concatenate(cols))), (n, n)), np.full(n, 2.0))
    out = np.zeros(mask.shape)
    out[ys, xs] = np.sqrt(np.maximum(f, 0))
    return out


def widths(mask, controls, fat=0.9):
    """Half width (px) at every pixel of the outline. controls: [(x, y, half width), ...] on the body's axis."""
    b = inflate(mask)
    yy, xx = np.mgrid[:mask.shape[0], :mask.shape[1]]
    num, den = np.zeros(mask.shape), np.zeros(mask.shape)
    for x, y, hw in controls:
        k = hw / max(b[int(y), int(x)], 1.0) ** fat
        w = 1.0 / (((xx - x) ** 2 + (yy - y) ** 2) + 60.0) ** 1.6
        num += w * k
        den += w
    return b ** fat * num / den


def body_outline(mask, sp):
    """The figure without its legs, tail, ears and thin straps."""
    h, w = mask.shape
    m = ndimage.binary_fill_holes(mask)
    c = sp["cut"]        # from the chest, along the belly and up the rump: what is below or behind goes
    m &= ~poly_mask(m.shape, list(c) + [(w, c[-1][1]), (w, h), (c[0][0], h)])
    for t in sp.get("top", ()):   # ears, horns, a saddle: what is above goes
        m &= ~poly_mask(m.shape, list(t) + [(t[-1][0], 0), (t[0][0], 0)])
    for t in sp.get("trim", ()):
        m &= ~poly_mask(m.shape, t)
    m = ndimage.binary_opening(m, iterations=sp.get("open", 4))
    lab, k = ndimage.label(m)
    if k > 1:
        m = lab == 1 + int(np.argmax(ndimage.sum(m, lab, range(1, k + 1))))
    return m


# ---------------------------------------------------------------- solids (positive inside, metres)

def smax(a, b, k):
    h = np.clip(0.5 + 0.5 * (a - b) / k, 0, 1)
    return b + (a - b) * h + k * h * (1 - h)


def limb(P, pts, flat=(1.0, 1.0, 1.0), k=0.0):
    """A tapered limb through pts [(x, y, z, r, wide)], metres. flat: thickness along x, y, z."""
    out = None
    fl = np.asarray(flat, float)
    for a, b in zip(pts, pts[1:]):
        a, b = np.asarray(a, float), np.asarray(b, float)
        ab = (b[:3] - a[:3]) / fl
        q = (P - a[:3]) / fl
        t = np.clip((q @ ab) / max(ab @ ab, 1e-9), 0, 1)
        d = q - t[..., None] * ab
        wide = a[4] + (b[4] - a[4]) * t
        d[..., 0] = d[..., 0] / wide
        v = (a[3] + (b[3] - a[3]) * t - np.sqrt((d * d).sum(-1))) * min(1.0, fl.min() * 1.5)
        out = v if out is None else (smax(out, v, k) if k else np.maximum(out, v))
    return out


class Model:
    """The solid being built: named parts, each a field on the voxel grid."""

    def __init__(self, sp, shape):
        self.sp = sp
        self.s = sp["height"] / (sp["ground"] - sp["crown"])     # metres per pixel
        s = self.s
        x0, x1 = sp["span"]
        self.x_mid = sp.get("mid", 0.5 * (x0 + x1))
        self.vox = sp["voxel"]
        v = self.vox
        hw = sp["half"] * s + 3 * v
        self.lo = np.array([-hw, -2 * v, (x0 - self.x_mid) * s - 4 * v])
        hi = np.array([hw, sp["height"] + 4 * v, (x1 - self.x_mid) * s + 4 * v])
        self.axes = [np.arange(self.lo[i], hi[i], v) for i in range(3)]
        self.P = np.stack(np.meshgrid(*self.axes, indexing="ij"), -1).astype(np.float32)
        self.parts = {}

    def at(self, x, y, side=0.0):
        """Sheet px on the side photo (and px out from the middle) -> metres."""
        return np.array([side * self.s, (self.sp["ground"] - y) * self.s, (x - self.x_mid) * self.s])

    def add(self, name, f):
        self.parts[name] = f.astype(np.float32)

    def outline(self, mask, hw_px, centre=None):
        """A solid from an outline on the side photo and the half width (px) at each pixel."""
        z = self.axes[2] / self.s + self.x_mid
        y = self.sp["ground"] - self.axes[1] / self.s
        gy, gz = np.meshgrid(y, z, indexing="ij")
        c = np.stack([gy.ravel() - 0.5, gz.ravel() - 0.5])
        t = ndimage.map_coordinates(hw_px, c, order=1).reshape(gy.shape) * self.s
        occ = np.abs(self.P[..., 0]) < t[None]
        occ &= (ndimage.map_coordinates(mask.astype(float), c, order=1).reshape(gy.shape) > 0.5)[None]
        d = (ndimage.distance_transform_edt(occ) - ndimage.distance_transform_edt(~occ)) * self.vox
        return ndimage.gaussian_filter(d.astype(np.float32), 0.8)


def chain(md, pts, side, sgn, ratio, foot, hw=None):
    """Leg points [(x, y, r px)] -> metres, at side (px from the middle: top, foot).
    hw: the body's half width, which shoulders and haunches hardly pass."""
    n = len(pts)
    ys = [p[1] for p in pts]
    out = []
    for i, p in enumerate(pts):
        if len(p) > 3:
            off = p[3]
        else:
            off = side[0] + (side[1] - side[0]) * min(1.0, (p[1] - ys[0]) / max(ys[-1] - ys[0], 1) * 1.3)
        q = md.at(p[0], p[1], off * sgn)
        wide = foot if i >= n - 2 else ratio
        if hw is not None and hw[int(p[1]), int(p[0])] > 0:
            wide = min(wide, max(0.35, (hw[int(p[1]), int(p[0])] * 1.04 - off) / p[2]))
        out.append((*q, p[2] * md.s, wide))
    return out


# ---------------------------------------------------------------- sculpting a four-legged animal

def sculpt(sp, mask, front):
    md = Model(sp, mask.shape)
    s = md.s
    body = body_outline(mask, sp)
    hw = widths(body, sp["wide"])
    if "flap" in sp:      # a saddle's flaps stand a little off the flank
        f = ndimage.gaussian_filter(poly_mask(mask.shape, sp["flap"]).astype(float), 1.5)
        hw = hw + f * 3.5
    md.add("Body", md.outline(body, hw))
    if "seat" in sp:
        seat = poly_mask(mask.shape, sp["seat"]["shape"])
        xs = np.arange(mask.shape[1])
        row = np.interp(xs, *zip(*sp["seat"]["wide"]))
        edge = ndimage.distance_transform_edt(seat)
        md.add("Seat", md.outline(seat, np.where(seat, row[None] * np.sqrt(np.clip(edge / 5.0, 0, 1)), 0.0)))
    if "fin" in sp:       # a crest: a thin plate standing on the back
        fin = mask & poly_mask(mask.shape, sp["fin"]["shape"])
        md.add("Fin", md.outline(fin, np.where(fin, float(sp["fin"]["wide"]), 0.0)))
    for g in LIMBS:
        if g not in sp:
            continue
        leg = sp[g]
        for sgn, nm in ((1, "_L"), (-1, "_R")):
            f = limb(md.P, chain(md, leg["pts"], leg.get("side"), sgn, leg.get("ratio", 0.95), leg.get("foot", 1.05), hw if "side" in leg else None), k=0.35 * s * leg["pts"][-3][2])
            for t in leg.get("toes", ()):
                f = smax(f, limb(md.P, [(*md.at(p[0], p[1], p[3] * sgn), p[2] * s, p[4] if len(p) > 4 else 1.0) for p in t]), 2 * s)
            md.add(g + nm, f)
    if "tail" in sp:
        md.add("Tail", limb(md.P, [(*md.at(p[0], p[1], p[3] if len(p) > 3 else 0), p[2] * s, p[4] if len(p) > 4 else sp.get("tail_wide", 0.9)) for p in sp["tail"]], k=2 * s))
    if "fan" in sp:       # a peacock's: the front photo's outline, standing on the line it has in the side photo
        x, y = md.axes[0] / s, sp["ground"] - md.axes[1] / s
        gx, gy = np.meshgrid(x, y, indexing="ij")
        m = front & poly_mask(front.shape, sp["fan"]["shape"])
        m = ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=3))
        on = ndimage.map_coordinates(m.astype(float), [gy.ravel(), (sp["front"]["mid"] - gx).ravel()], order=1).reshape(gx.shape) > 0.5
        z = (np.interp(gy, *zip(*sp["fan"]["line"])) - md.x_mid - sp["fan"]["cup"] * (gx / 150) ** 2) * s
        occ = on[..., None] & (np.abs(md.P[..., 2] - z[..., None]) < sp["fan"]["thick"] * s)
        d = (ndimage.distance_transform_edt(occ) - ndimage.distance_transform_edt(~occ)) * md.vox
        md.add("Fan", ndimage.gaussian_filter(d.astype(np.float32), 0.7))
    for i, e in enumerate(sp.get("heads", ())):    # ears, horns, tusks: [(x, y, side, r), ...]
        for sgn in ((1, -1) if not e.get("single") else (1,)):
            pts = [(*md.at(p[0], p[1], p[2] * sgn), p[3] * s, 1.0) for p in e["pts"]]
            md.add("%s%d%+d" % ("Tip" if e.get("near") else "Horn", i, sgn), limb(md.P, pts, e.get("flat", (1, 1, 1)), k=s))
    total = md.parts["Body"]
    k0 = sp.get("melt", 0.02) * sp["height"]
    for n, f in md.parts.items():
        if n != "Body":
            total = smax(total, f, k0 * (0.25 if n.startswith(("Horn", "Seat", "Fin", "Tip", "Fan")) else 1.0))
    total = np.minimum(total, md.P[..., 1])        # flat feet on the ground
    return md, total


def mesh_from(md, field, tris):
    f = np.pad(ndimage.gaussian_filter(field, 0.6), 1, constant_values=-1.0)
    v, fc, _, _ = measure.marching_cubes(f, 0.0, spacing=(md.vox,) * 3)
    v = v - md.vox + md.lo
    simp = pyfqmr.Simplify()
    simp.setMesh(v, fc)
    simp.simplify_mesh(target_count=tris, aggressiveness=4, preserve_border=True, verbose=False)
    v, fc, _ = simp.getMesh()
    v, fc = np.asarray(v, float), np.asarray(fc, np.int64)
    # One piece: anything loose is a crumb of the voxels.
    import scipy.sparse as ss
    from scipy.sparse.csgraph import connected_components
    e = np.concatenate([fc[:, [0, 1]], fc[:, [1, 2]]])
    _, lab = connected_components(ss.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(v), len(v))), directed=False)
    size = np.bincount(lab)
    keep = size[lab[fc[:, 0]]] > 0.02 * len(v)
    loose = int((size > 0.02 * len(v)).sum())
    fc = fc[keep]
    used = np.unique(fc)
    re = -np.ones(len(v), int)
    re[used] = np.arange(len(used))
    v, fc = v[used], re[fc]
    n = np.cross(v[fc[:, 1]] - v[fc[:, 0]], v[fc[:, 2]] - v[fc[:, 0]])
    if (n * (v[fc].mean(1) - v.mean(0))).sum() < 0:
        fc = fc[:, ::-1].copy()
    return v, fc, loose


def normals(v, f):
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, f[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


# ---------------------------------------------------------------- painting

def extend(rgb, mask, inset=2):
    """The photo with the figure's own colours carried out past its edge."""
    inner = ndimage.binary_erosion(ndimage.binary_opening(mask, iterations=2), iterations=inset)   # (no wisps of hair: backdrop shows through)
    _, idx = ndimage.distance_transform_edt(~inner, return_indices=True)
    ext = rgb[idx[0], idx[1]]
    soft = ndimage.gaussian_filter(ext, (2.5, 2.5, 0))
    return np.where(inner[..., None], ext, soft)


def sample(im, u, v):
    c = np.stack([np.asarray(v) - 0.5, np.asarray(u) - 0.5])
    return np.stack([ndimage.map_coordinates(im[..., k], c, order=1, mode="nearest") for k in range(3)], 1)


def unwrap(v, f):
    atlas = xatlas.Atlas()
    atlas.add_mesh(v.astype(np.float32), f.astype(np.uint32))
    po = xatlas.PackOptions()
    po.padding = 4
    po.resolution = 2048
    po.bilinear = True
    atlas.generate(pack_options=po)
    vmap, f2, uv = atlas[0]
    return v[vmap], f2.astype(np.int64), uv.astype(float)


def paint(md, v, f, uv, nrm, rgb, mask, bx, size):
    sp, s = md.sp, md.s
    tid, bary = raster.uvfill(uv, f, size)
    has = tid >= 0
    t, b = tid[has], bary[has]
    P = np.einsum("nk,nkj->nj", b, v[f[t]])
    N = np.einsum("nk,nkj->nj", b, nrm[f[t]])
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)

    def view(k):
        x0, y0, x1, y1 = bx[k]
        m = np.zeros_like(mask)
        m[y0:y1, x0:x1] = mask[y0:y1, x0:x1]
        return extend(rgb, m), m
    py = sp["ground"] - P[:, 1] / s          # the height, in the side photo's px
    side_im, side_m = view(SIDE)
    row, col = py, P[:, 2] / s + md.x_mid
    if sp.get("coat"):       # a marked coat: over the back the side photo is unrolled from the spine down, not stretched across
        ridge = np.where(side_m.any(0), side_m.argmax(0), sp["ground"]).astype(float)
        for t in sp.get("top", ()):         # (without the ears)
            c = np.arange(int(t[0][0]), int(t[-1][0]) + 1)
            ridge[c] = np.maximum(ridge[c], np.interp(c, *zip(*t)))
        ridge = ndimage.gaussian_filter1d(ndimage.median_filter(ridge, 15), 3)
        k = np.clip((N[:, 1] - 0.35) / 0.4, 0, 1)
        k = k * k * (3 - 2 * k) * ((col > sp["coat"][0]) & (col < sp["coat"][1]))
        row = py * (1 - k) + (np.interp(col, np.arange(len(ridge)), ridge) + (3 if sp["height"] < 2 else 9) + np.abs(P[:, 0]) / s * 1.05) * k
    acc = sample(side_im, col, row) * 1.0
    w0 = np.abs(N[:, 0]) ** 3 + 0.06
    acc *= w0[:, None]
    wsum = w0
    zb_px = 420.0 / max(np.ptp(v[:, 1]), np.ptp(v[:, 0]), 0.01)
    for k, sgn in ((FRONT, 1.0), (BACK, -1.0)):
        key = "front" if k == FRONT else "back"
        if key not in sp:
            continue
        im, _ = view(k)
        mid, rows = sp[key]["mid"], sp[key]["rows"]      # rows: [(side photo y, this photo y), ...]
        vy = np.interp(py, *zip(*rows))
        dx, on = P[:, 0] / s, False
        if "fan" in sp and k == FRONT:     # the fan behind the neck: what is beside the neck, mirrored
            c = ((P - md.lo) / md.vox).T
            hid = sp["fan"]["neck"]
            on = (np.abs(dx) < hid[0]) & (py > hid[1]) & (ndimage.map_coordinates(md.parts["Fan"], c, order=1) > ndimage.map_coordinates(md.parts["Body"], c, order=1))
            vy = np.where(on, np.minimum(vy, 372), vy)
            dx = np.where(on, np.where(dx < 0, -1, 1) * (2 * hid[0] - np.abs(dx)), dx)
        u = mid - sgn * dx
        # Seen from there? (a chin hides the chest, the tail hides the rump)
        pix = np.stack([(v[:, 0] - v[:, 0].min()) * zb_px, v[:, 1] * zb_px, v[:, 2] * sgn], 1)
        W, H = int(np.ptp(v[:, 0]) * zb_px) + 2, int(v[:, 1].max() * zb_px) + 2
        dz, _ = raster.zbuf(pix, f, W, H)
        iu = np.clip(((P[:, 0] - v[:, 0].min()) * zb_px).astype(int), 0, W - 1)
        iv = np.clip((P[:, 1] * zb_px).astype(int), 0, H - 1)
        seen = P[:, 2] * sgn <= dz[iv, iu] + 0.02
        face = np.clip(-N[:, 2] * sgn, 0, 1)
        w = np.clip((face - 0.45) / 0.35, 0, 1) ** 1.5 * 3.0 * (seen | on) * sp[key].get("trust", 1.0)
        acc += sample(im, u, vy) * w[:, None]
        wsum = wsum + w
    img = np.zeros((size, size, 3), np.float32)
    img[has] = acc / wsum[:, None]
    _, idx = ndimage.distance_transform_edt(~has, return_indices=True)    # bleed past the islands for mipmaps
    return np.clip(img[idx[0], idx[1]], 0, 1)


def bumps(img, strength=2.0):
    """A normal map from the photo's fine detail: fur, scales, wrinkles."""
    lum = img @ np.array([0.299, 0.587, 0.114])
    h = ndimage.gaussian_filter(lum, 1.0) - ndimage.gaussian_filter(lum, 8.0)
    gy, gx = np.gradient(h)
    n = np.dstack([-gx * strength * 4.0, gy * strength * 4.0, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return (n * 0.5 + 0.5).astype(np.float32)


# ---------------------------------------------------------------- bones and weights

def _along(p, pts, joints, blend=0.16):
    """Weights over the bones of a limb: each owns the stretch from its joint to the next."""
    pts = np.asarray([q[:3] for q in pts])
    seg = np.linalg.norm(np.diff(pts, axis=0), axis=1)
    cum = np.concatenate([[0], np.cumsum(seg)])
    best = np.full(len(p), 1e9)
    pos = np.zeros(len(p))
    for i in range(len(seg)):
        ab = pts[i + 1] - pts[i]
        t = np.clip((p - pts[i]) @ ab / max(ab @ ab, 1e-12), 0, 1)
        d = np.linalg.norm(p - pts[i] - t[:, None] * ab, axis=1)
        k = d < best
        best[k] = d[k]
        pos[k] = cum[i] + t[k] * seg[i]
    W = np.zeros((len(p), len(joints)))
    start = [cum[j] for j in joints] + [cum[-1] + 1e9]
    for j in range(len(joints)):
        w = np.ones(len(p))
        if j > 0:
            r = blend * cum[-1] * 0.5
            w *= np.clip((pos - start[j]) / (2 * r) + 0.5, 0, 1)
        if j + 1 < len(joints):
            r = blend * cum[-1] * 0.5
            w *= 1 - np.clip((pos - start[j + 1]) / (2 * r) + 0.5, 0, 1)
        W[:, j] = w
    return W / np.maximum(W.sum(1, keepdims=True), 1e-9)


def rig(md, v):
    """(bones [(name, parent, head)], joints (N,4), weights (N,4))"""
    sp, s = md.sp, md.s
    b = sp["bones"]          # px on the side photo: hips, chest, neck, head
    at = lambda q: md.at(*q)
    hips, chest, neck, head = at(b["hips"]), at(b["chest"]), at(b["neck"]), at(b["head"])
    bones = [("Hips", None, hips), ("Spine", "Hips", hips * 0.55 + chest * 0.45), ("Chest", "Spine", chest), ("Neck", "Chest", neck), ("Head", "Neck", head)]
    parts = {n: ndimage.map_coordinates(f, ((v - md.lo) / md.vox).T, order=1, mode="nearest") for n, f in md.parts.items()}
    cols = {}
    # Along the spine: Hips..Chest by length, the neck and head by distance.
    nose = at(b["nose"])
    segs = {"Hips": (hips + 0.25 * (hips - chest), bones[1][2]), "Spine": (bones[1][2], chest), "Chest": (chest, neck), "Neck": (neck, head), "Head": (head, nose)}
    D = []
    for n, (p, q) in segs.items():
        ab = q - p
        t = np.clip((v - p) @ ab / max(ab @ ab, 1e-12), 0, 1)
        dd = v - p - t[:, None] * ab
        dd[:, 0] *= 0.3
        D.append(np.linalg.norm(dd, axis=1))
    D = np.array(D).T
    W = np.exp(-(D - D.min(1, keepdims=True)) / (0.035 * np.linalg.norm(nose - hips)))
    W /= W.sum(1, keepdims=True)
    core = parts["Body"].copy()
    limbs = []
    for g, parent in LIMBS.items():
        if g not in sp:
            continue
        leg = sp[g]
        for sgn, nm in ((1, "_L"), (-1, "_R")):
            pts = chain(md, leg["pts"], leg.get("side"), sgn, 1, 1)
            j = leg.get("joints", (0, 1, 3, 5))
            for i, q in enumerate(j):
                bones.append((f"{g}{i + 1}{nm}", parent if i == 0 else f"{g}{i}{nm}", np.array(pts[q][:3])))
            limbs.append((parts[g + nm], 0.018, [f"{g}{i + 1}{nm}" for i in range(len(j))], _along(v, pts, j)))
    if "tail" in sp and sp.get("tail_moves", True):
        pts = [(*md.at(p[0], p[1], p[3] if len(p) > 3 else 0), p[2] * s) for p in sp["tail"]]
        n = len(pts)
        j = (0, max(1, n // 3), max(2, 2 * n // 3)) if n >= 4 else (0,)
        for i, q in enumerate(j):
            bones.append((["Tail", "Tail2", "Tail3"][i], ["Hips", "Tail", "Tail2"][i], np.array(pts[q][:3])))
        limbs.append((parts["Tail"], 0.012, ["Tail", "Tail2", "Tail3"][:len(j)], _along(v, pts, j)))
    if "tail_bones" in sp:      # a thick tail that is part of the body's outline
        pts = [md.at(*p) for p in sp["tail_bones"]]
        for i in range(3):
            bones.append((["Tail", "Tail2", "Tail3"][i], ["Hips", "Tail", "Tail2"][i], pts[i]))
        L = np.linalg.norm(pts[0] - pts[1])
        tail = np.clip((v[:, 2] - pts[0][2]) / L + 0.5, 0.001, 0.999)
        whole = np.max([core] + [f for n, f in parts.items() if n.startswith("Tip")], 0)
        limbs.append((whole + 0.012 * sp["height"] * np.log(tail / (1 - tail)), 0.012, ["Tail", "Tail2", "Tail3"], _along(v, pts, (0, 1, 2))))
    for i, n in enumerate(segs):
        cols[n] = W[:, i]
    horn = np.max([f for n, f in parts.items() if n.startswith("Horn")] + [np.full(len(v), -9.0)], 0)
    k = 1 / (1 + np.exp(-(horn - core) / (0.004 * sp["height"])))
    for n in segs:
        cols[n] = cols[n] * (1 - k) + (k if n == "Head" else 0)
    for n0 in {"Fan", "Tail"} & (set(parts) if not sp.get("tail_moves", True) else set()):     # (stiff: it goes with the hips)
        k = 1 / (1 + np.exp(-(parts[n0] - core) / (0.006 * sp["height"])))
        for n in segs:
            cols[n] = cols[n] * (1 - k) + (k if n == "Hips" else 0)
    if "Seat" in parts:
        k = 1 / (1 + np.exp(-(parts["Seat"] - core) / (0.004 * sp["height"])))
        for n in segs:
            cols[n] = cols[n] * (1 - k) + (k if n == "Spine" else 0)
    # A vertex goes to the limb it is deepest in, against the body and every other limb: a tail's tip
    # beside a foot stays the tail's.
    rest = np.max([core] + [f for n, f in parts.items() if n.startswith(("Horn", "Tip", "Seat", "Fin", "Fan")) or (n == "Tail" and not sp.get("tail_moves", True))], 0)
    left = np.ones(len(v))
    for i, (f, soft, names, w) in enumerate(limbs):
        other = np.max([rest] + [q[0] for j, q in enumerate(limbs) if j != i], 0)
        share = 1 / (1 + np.exp(np.clip(-(f - other) / (soft * sp["height"]), -50, 50)))
        share = np.where(share < 0.02, 0, share)
        for q, n in enumerate(names):
            cols[n] = share * w[:, q]
        left = left - share
    for n in segs:
        cols[n] = cols[n] * np.clip(left, 0, 1)
    order = [q[0] for q in bones]
    A = np.stack([cols.get(n, np.zeros(len(v))) for n in order], 1)
    idx = np.argsort(-A, 1)[:, :4]
    top = np.take_along_axis(A, idx, 1)
    top[top < 0.02] = 0
    return bones, idx.astype(np.uint16), (top / top.sum(1, keepdims=True)).astype(np.float32)


def build(sp):
    rgb, m = cut.sheet(sp["sheet"])
    bx = cut.boxes(m)
    for h in sp.get("holes", ()):       # backdrop the cutter took for the figure
        m &= ~poly_mask(m.shape, h)
    x0, y0, x1, y1 = bx[SIDE]
    side = np.zeros_like(m)
    side[y0:y1, x0:x1] = m[y0:y1, x0:x1]
    front = np.zeros_like(m)
    x0, y0, x1, y1 = bx[FRONT]
    front[y0:y1, x0:x1] = m[y0:y1, x0:x1]
    md, field = sculpt(sp, side, front)
    v, f, pieces = mesh_from(md, field, sp["tris"])
    v, f, uv = unwrap(v, f)
    n = normals(v, f)
    # The seams of the unwrap keep one shared normal.
    _, inv = np.unique(np.round(v, 5), axis=0, return_inverse=True)
    acc = np.zeros((inv.max() + 1, 3))
    np.add.at(acc, inv.ravel(), n)
    n = acc[inv.ravel()]
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    img = paint(md, v, f, uv, n, rgb, m, bx, sp["tex"])
    bones, j, w = rig(md, v)
    return dict(verts=v, faces=f, uv=uv, normals=n, tex=img, normal_map=bumps(img), bones=bones, joints=j, weights=w, pieces=pieces)
