"""Builds a textured 3D mesh from a 5-view turnaround sheet.

Author: Claude (Openworld).

Views (segment.py): 0 front, 1 three-quarter front, 2 side (head to the left),
3 three-quarter back, 4 back. The model faces -Z, +Y up, feet on y = 0.

1. Space carving: a voxel survives if it falls inside the figure's silhouette
   in every view (the 3/4 views are drawn with some perspective, so they get a
   tolerance). Views are mirrored to the other side (the animals are
   left/right symmetric), so 8 directions carve in all.
2. Marching cubes on the smoothed occupancy, decimated to a triangle budget.
3. UV unwrap (xatlas), then every texel takes its colour from the views that
   see that point of the surface best (z-buffer visibility, weighted by how
   squarely the view faces the surface).

Camera for view angle a (degrees, 0 = front, 90 = side): it sits at
(-sin a, 0, -cos a) looking at the model; image right = (-cos a, 0, sin a).
"""
import json
import pathlib

import numpy as np
import pyfqmr
import xatlas
from PIL import Image
from scipy import ndimage
from skimage import measure

import raster

ANGLES = [0.0, 45.0, 90.0, 135.0, 180.0]


def load_views(d):
    d = pathlib.Path(d)
    views = []
    for k in range(5):
        im = np.asarray(Image.open(d / f"view{k}.png").convert("RGBA")).astype(np.float32) / 255.0
        views.append(im)
    return views


def right_vec(a):
    r = np.radians(a)
    return np.array([-np.cos(r), 0.0, np.sin(r)])


def cam_dir(a):
    """Unit vector from the model towards the camera."""
    r = np.radians(a)
    return np.array([-np.sin(r), 0.0, -np.cos(r)])


class View:
    """One silhouette with its projection: u = p . right * scale + off (pixels)."""

    def __init__(self, img, angle, height_m, mirror=False):
        if mirror:
            img = img[:, ::-1]
            angle = -angle
        self.img = img
        self.angle = angle
        self.mask = img[:, :, 3] > 0.5
        self.h, self.w = self.mask.shape
        self.scale = self.h / height_m          # pixels per metre (feet at the bottom row)
        self.right = right_vec(angle)
        self.toward = cam_dir(angle)
        cols = np.where(self.mask.any(0))[0]
        self.u_lo, self.u_hi = cols[0], cols[-1] + 1
        self.off = 0.0

    def project(self, p):
        """p (N,3) -> pixel x, pixel y (row), depth (smaller = nearer the camera)."""
        u = p @ self.right * self.scale + self.off
        v = self.h - p[:, 1] * self.scale
        depth = -(p @ self.toward)
        return u, v, depth

    def inside(self, p, tol_px=0):
        u, v, _ = self.project(p)
        m = self.mask
        if tol_px > 0:
            m = ndimage.binary_dilation(m, iterations=int(tol_px))
        ui = np.clip(np.floor(u).astype(int), -1, self.w)
        vi = np.clip(np.floor(v).astype(int), -1, self.h)
        ok = (ui >= 0) & (ui < self.w) & (vi >= 0) & (vi < self.h)
        out = np.zeros(len(p), bool)
        out[ok] = m[vi[ok], ui[ok]]
        # Points under the ground line (v >= h) count as inside, so feet are not trimmed.
        out |= (vi >= self.h) & (ui >= 0) & (ui < self.w)
        return out

    def align(self, pts):
        """Centre this view's silhouette on the projection of the current hull."""
        u = pts @ self.right * self.scale
        self.off = 0.5 * (self.u_lo + self.u_hi) - 0.5 * (u.min() + u.max())


def carve(views_imgs, height_m, voxel=0.012, quarter_tol=0.035, use_quarters=False, power=3.0, min_run=0.03):
    front = View(views_imgs[0], 0.0, height_m)
    side = View(views_imgs[2], 90.0, height_m)
    back = View(views_imgs[4], 180.0, height_m)
    half_w = 0.5 * front.mask.any(0).sum() / front.scale * 1.15
    half_l = 0.5 * side.mask.any(0).sum() / side.scale * 1.15
    xs = np.arange(-half_w, half_w, voxel)
    ys = np.arange(0.0, height_m * 1.03, voxel)
    zs = np.arange(-half_l, half_l, voxel)
    gx, gy, gz = np.meshgrid(xs, ys, zs, indexing="ij")
    pts = np.stack([gx.ravel(), gy.ravel(), gz.ravel()], 1)
    # The silhouette box centres define x = 0 (front) and z = 0 (side).
    for v in (front, side, back):
        v.off = 0.5 * (v.u_lo + v.u_hi)
    occ = front.inside(pts) & side.inside(pts) & back.inside(pts)
    # Left/right symmetry: the far side is the mirror of the near side.
    sideM = View(views_imgs[2], 90.0, height_m, mirror=True)
    sideM.off = 0.5 * (sideM.u_lo + sideM.u_hi)
    occ &= sideM.inside(pts)
    used = [front, side, back, sideM]
    if use_quarters:
        for k, ang in ((1, 45.0), (3, 135.0)):
            for mir in (False, True):
                q = View(views_imgs[k], ang, height_m, mirror=mir)
                q.align(pts[occ])
                occ &= q.inside(pts, tol_px=quarter_tol * q.h)
                used.append(q)
    first = occ & _plan_ellipses(pts, front, back, side, power, min_run)
    quarters = []
    for k, ang in ((1, 45.0), (3, 135.0)):
        for mir in (False, True):
            q = View(views_imgs[k], ang, height_m, mirror=mir)
            q.align(pts[first])
            quarters.append(q)
    tol = int(0.04 * front.h)
    occ &= _plan_ellipses(pts, front, back, side, power, min_run, quarters, tol)
    vol = occ.reshape(gx.shape).astype(np.float32)
    return vol, (xs[0], ys[0], zs[0]), voxel, used


def _runs(row):
    """[start, end) index runs of True in a 1D bool array."""
    d = np.diff(np.concatenate([[0], row.astype(np.int8), [0]]))
    return list(zip(np.where(d == 1)[0], np.where(d == -1)[0]))


def _plan_ellipses(pts, front, back, side, power, min_run=0.03, quarters=(), tol_px=0):
    """Rounds the box-like hull: in every horizontal slice, each block made by a
    front-view run (x) and a side-view run (z) becomes a superellipse.

    Pairing every x run with every z run also makes blocks that are not there:
    a leg seen from the front paired with the tail seen from the side gives a
    'tail' beside each leg (the crocodile's three tails). When a slice has more
    than one run either way, each block must also show up in the three-quarter
    views (quarters), or it is dropped."""
    keep = np.zeros(len(pts), bool)
    ys = np.unique(pts[:, 1])
    for y in ys:
        sel = np.where(pts[:, 1] == y)[0]
        p = pts[sel]
        rows = []
        for v in (front, back, side):
            r = int(np.clip(np.floor(v.h - y * v.scale), 0, v.h - 1))
            rows.append(v.mask[r])
        # x runs: front and back (back is mirrored: right = +X)
        xr_f = [((a - front.off) / front.scale, (b - front.off) / front.scale) for a, b in _runs(rows[0])]
        xr_f = [(-hi, -lo) for lo, hi in xr_f]           # front: image right = -X
        xr_b = [((a - back.off) / back.scale, (b - back.off) / back.scale) for a, b in _runs(rows[1])]
        zr = [((a - side.off) / side.scale, (b - side.off) / side.scale) for a, b in _runs(rows[2])]
        xs_runs = _intersect(xr_f, xr_b) or xr_f
        # left/right symmetry
        xs_runs = _intersect(xs_runs, [(-b, -a) for a, b in xs_runs]) or xs_runs
        # Straps, reins and stirrups: runs thinner than min_run would make thin plates.
        xs_runs = [r for r in xs_runs if r[1] - r[0] >= min_run]
        zr = [r for r in zr if r[1] - r[0] >= min_run]
        inside = np.zeros(len(p), bool)
        ambiguous = (len(xs_runs) > 1 or len(zr) > 1) and bool(quarters)
        for x0, x1 in xs_runs:
            cx, rx = 0.5 * (x0 + x1), max(0.5 * (x1 - x0), 1e-3)
            for z0, z1 in zr:
                cz, rz = 0.5 * (z0 + z1), max(0.5 * (z1 - z0), 1e-3)
                blk = (np.abs((p[:, 0] - cx) / rx) ** power + np.abs((p[:, 2] - cz) / rz) ** power) <= 1.0
                # Only long blocks off the centre line can be ghosts (a leg's
                # width stretched along a tail's length); legs and bodies pass.
                off_centre = x0 > 0.0 or x1 < 0.0
                if ambiguous and off_centre and (z1 - z0) > 2.5 * (x1 - x0) and blk.any():
                    seen = min(q.inside(p[blk], tol_px).mean() for q in quarters)
                    if seen < 0.55:
                        continue   # a ghost: only the crossing of two silhouettes, not a body part
                inside |= blk
        keep[sel] = inside
    return keep


def _intersect(a, b):
    out = []
    for a0, a1 in a:
        for b0, b1 in b:
            lo, hi = max(a0, b0), min(a1, b1)
            if hi > lo:
                out.append((lo, hi))
    return out


def mesh_from(vol, origin, voxel, tris=16000, smooth=0.9, level=0.38, min_piece=0.01):
    # A level under 0.5 keeps thin parts (pasterns, ankles) joined after smoothing.
    v = ndimage.gaussian_filter(vol, smooth)
    v = np.pad(v, 1)
    verts, faces, _, _ = measure.marching_cubes(v, level, spacing=(voxel, voxel, voxel))
    verts = verts - voxel + np.asarray(origin)
    simp = pyfqmr.Simplify()
    simp.setMesh(verts, faces)
    simp.simplify_mesh(target_count=tris, aggressiveness=5, preserve_border=True, verbose=False)
    verts, faces, _ = simp.getMesh()
    verts, faces = np.asarray(verts, np.float64), np.asarray(faces, np.int64)
    # Wind faces so normals point outwards.
    fn = np.cross(verts[faces[:, 1]] - verts[faces[:, 0]], verts[faces[:, 2]] - verts[faces[:, 0]])
    cen = verts[faces].mean(1) - verts.mean(0)
    if (fn * cen).sum() < 0:
        faces = faces[:, ::-1].copy()
    # Drop floating crumbs (pieces under min_piece of the mesh; raise it to drop loose feet).
    lab = _components(len(verts), faces)
    sizes = np.bincount(lab)
    keepf = sizes[lab[faces[:, 0]]] > min_piece * len(verts)
    faces = faces[keepf]
    used = np.unique(faces)
    remap = -np.ones(len(verts), np.int64)
    remap[used] = np.arange(len(used))
    return verts[used], remap[faces]


def _components(n, faces):
    parent = np.arange(n)

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for f in faces:
        ra, rb, rc = find(f[0]), find(f[1]), find(f[2])
        parent[rb] = ra
        parent[rc] = ra
    return np.array([find(i) for i in range(n)])


def vertex_normals(verts, faces):
    fn = np.cross(verts[faces[:, 1]] - verts[faces[:, 0]], verts[faces[:, 2]] - verts[faces[:, 0]])
    vn = np.zeros_like(verts)
    for k in range(3):
        np.add.at(vn, faces[:, k], fn)
    return vn / np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-12)


def unwrap(verts, faces):
    atlas = xatlas.Atlas()
    atlas.add_mesh(verts.astype(np.float32), faces.astype(np.uint32))
    po = xatlas.PackOptions()
    po.padding = 4
    po.resolution = 2048
    po.bilinear = True
    atlas.generate(pack_options=po)
    vmap, f2, uv = atlas[0]
    return verts[vmap], f2.astype(np.int64), uv.astype(np.float64), vmap


def texture(verts, faces, uv, views, size=2048, power=3.0):
    norms = vertex_normals(verts, faces)
    tid, bary = raster.uvfill(uv, faces, size)
    has = tid >= 0
    t = tid[has]
    b = bary[has]
    P = np.einsum("nk,nkj->nj", b, verts[faces[t]])
    N = np.einsum("nk,nkj->nj", b, norms[faces[t]])
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    acc = np.zeros((len(P), 3))
    wsum = np.zeros(len(P))
    for v in views:
        u, vv, depth = v.project(verts)
        dz, _ = raster.zbuf(np.stack([u, vv, depth], 1), faces, v.w, v.h)
        pu, pv, pd = v.project(P)
        ui = np.clip(pu.astype(int), 0, v.w - 1)
        vi = np.clip(pv.astype(int), 0, v.h - 1)
        inb = (pu >= 0) & (pu < v.w) & (pv >= 0) & (pv < v.h)
        vis = inb & (pd <= dz[vi, ui] + 0.02)
        facing = np.clip(N @ v.toward, 0, 1)
        # Mirrored and 3/4 views are less trustworthy than the straight ones.
        trust = 1.0 if abs(v.angle) in (0.0, 90.0, 180.0) else 0.55
        # Stay off the cut-out's edge: the last few pixels mix in the backdrop
        # and drew a pale outline round every part of the body.
        if not hasattr(v, "edge"):
            v.edge = ndimage.distance_transform_edt(v.mask)
        feather = np.clip((v.edge[vi, ui] - 2.0) / 6.0, 0.0, 1.0)
        w = facing ** power * vis * trust * feather
        col = _bilinear(v.img[:, :, :3], pu, pv)
        acc += col * w[:, None]
        wsum += w
    img = np.zeros((size, size, 3), np.float32)
    got = wsum > 1e-6
    vals = np.zeros((len(P), 3))
    vals[got] = acc[got] / wsum[got, None]
    # Surfaces no view sees (under the belly, between legs): nearest seen colour.
    if (~got).any() and got.any():
        from scipy.spatial import cKDTree
        tree = cKDTree(P[got])
        _, j = tree.query(P[~got])
        vals[~got] = vals[got][j] * 0.8
    img[has] = vals
    filled = has.copy()
    # Bleed colours past the island edges so mipmaps don't pick up black.
    for _ in range(8):
        grown = ndimage.grey_dilation(img, size=(3, 3, 1))
        newm = ndimage.binary_dilation(filled) & ~filled
        img[newm] = grown[newm]
        filled |= newm
    return np.clip(img, 0, 1), norms


def detail_normal(img, strength=2.5):
    """Tangent-space normal map from the photo's fine detail (scales, fur
    tufts, wrinkles): light and dark at small scale read as bumps, so the
    surface catches the game's own light instead of only the studio's."""
    lum = img @ np.array([0.299, 0.587, 0.114])
    h = ndimage.gaussian_filter(lum, 1.0) - ndimage.gaussian_filter(lum, 10.0)
    gy, gx = np.gradient(h)
    n = np.dstack([-gx * strength * 4.0, gy * strength * 4.0, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return (n * 0.5 + 0.5).astype(np.float32)


def _bilinear(im, u, v):
    h, w = im.shape[:2]
    u = np.clip(u - 0.5, 0, w - 1.001)
    v = np.clip(v - 0.5, 0, h - 1.001)
    u0, v0 = u.astype(int), v.astype(int)
    fu, fv = (u - u0)[:, None], (v - v0)[:, None]
    return (im[v0, u0] * (1 - fu) * (1 - fv) + im[v0, u0 + 1] * fu * (1 - fv)
            + im[v0 + 1, u0] * (1 - fu) * fv + im[v0 + 1, u0 + 1] * fu * fv)


def build(view_dir, height_m, tris=16000, tex=2048, voxel=0.012, quarter_tol=0.035, use_quarters=False, power=3.0, min_run=0.03, min_piece=0.01):
    imgs = load_views(view_dir)
    vol, origin, vx, views = carve(imgs, height_m, voxel, quarter_tol, use_quarters, power, min_run)
    verts, faces = mesh_from(vol, origin, vx, tris, min_piece=min_piece)
    v2, f2, uv, vmap = unwrap(verts, faces)
    img, norms = texture(v2, f2, uv, views, tex)
    return dict(verts=v2, faces=f2, uv=uv, normals=norms, tex=img, normal_map=detail_normal(img))


if __name__ == "__main__":
    import sys
    out = build(sys.argv[1], float(sys.argv[2]))
    np.savez(sys.argv[3], **{k: v for k, v in out.items() if k != "tex"})
    Image.fromarray((out["tex"] * 255).astype(np.uint8)).save(sys.argv[3].replace(".npz", ".png"))
    print(len(out["verts"]), len(out["faces"]))
