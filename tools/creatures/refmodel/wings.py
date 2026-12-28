"""Folded bat wings for something that stands: two sheets cut from the side photograph, bent round the body like a cloak, each on
a bone of its own at the shoulder blade (Wing_L, Wing_R), so that they can be thrown open. Author: Claude (NAMAROTH)."""
import numpy as np
from scipy import ndimage
import cut
import raster  # noqa: F401  (same folder)


def add(m, sp):
    rgb, mask = cut.sheet(sp["sheet"])
    s = sp["height"] / (sp["ground"] - sp["crown"])
    x0, x1 = sp["wings"]["columns"]
    n, r = 30, 14
    xs = np.linspace(x0, x1, n)
    # from the arm of the wing down to its torn edge, column by column
    arm = np.array([(599, 262), (606, 232), (626, 226), (650, 246), (690, 270), (728, 286), (742, 268), (752, 292), (775, 322)], float)
    low = np.array([(599, 352), (606, 440), (624, 474), (646, 512), (660, 538), (667, 518), (672, 474), (690, 466), (706, 470), (722, 482), (733, 480), (726, 446), (721, 424), (740, 414), (768, 414), (773, 400), (775, 330)], float)
    low = low[np.argsort(low[:, 0])]
    T, B = np.interp(xs, arm[:, 0], arm[:, 1]), np.interp(xs, low[:, 0], low[:, 1])
    u = np.linspace(0, 1, n)
    phi = np.radians(np.interp(u, [0, 0.35, 0.7, 1], [16, 52, 104, 166]))          # 0 in front, round to the back
    t = np.linspace(0, 1, r)
    rows = T[None] + (B - T)[None] * t[:, None]
    ribs = 0.018 * np.cos(u * np.pi * 5.0)[None] * (0.3 + 0.7 * t[:, None])
    rx, rz = 0.36 + 0.10 * t[:, None] + ribs, 0.31 + 0.09 * t[:, None] + ribs
    zc = 0.03
    P = np.stack([np.sin(phi)[None] * rx, (sp["ground"] - rows) * s, zc - np.cos(phi)[None] * rz], -1)
    size = m["tex"].shape[0]
    W, H = x1 - x0 + 8, 330
    patch = np.zeros((H, W, 3), np.float32)
    region = rgb[206:206 + H, x0 - 4:x0 - 4 + W].copy()
    ok = ndimage.binary_erosion(mask[206:206 + H, x0 - 4:x0 - 4 + W], iterations=4)
    idx = ndimage.distance_transform_edt(~ok, return_distances=False, return_indices=True)
    patch[:] = region[idx[0], idx[1]]
    import cv2
    big = cv2.resize(patch, (size - 16, size - 16), interpolation=cv2.INTER_CUBIC)
    tex = np.zeros((size, size * 2, 3), np.float32)
    tex[:, :size] = m["tex"]
    tex[8:size - 8, size + 8:size * 2 - 8] = np.clip(big, 0, 1)
    nrm = np.full((size, size * 2, 3), (0.5, 0.5, 1.0), np.float32)
    nrm[:, :size] = m["normal_map"]
    from sculpt import bumps
    nrm[8:size - 8, size + 8:size * 2 - 8] = bumps(np.clip(big, 0, 1), 1.6)
    uv = m["uv"] * np.array([0.5, 1.0])
    wu = (size + 8 + (xs[None] - (x0 - 4)) / W * (size - 16)) / (2 * size)
    wv = (8 + (rows - 206) / H * (size - 16)) / size
    wuv = np.stack([np.repeat(wu, r, 0), wv], -1).reshape(-1, 2)
    ii = np.arange(r * n).reshape(r, n)
    a, b, d, e = ii[:-1, :-1].ravel(), ii[:-1, 1:].ravel(), ii[1:, 1:].ravel(), ii[1:, :-1].ravel()
    F = np.concatenate([np.stack([a, d, b], 1), np.stack([a, e, d], 1)])
    bones = list(m["bones"])
    names = [q[0] for q in bones]
    hx, hy, side = sp["wings"]["hinge"]
    V, N, U, FF, J, Wt = [m["verts"]], [m["normals"]], [uv], [m["faces"]], [m["joints"]], [m["weights"]]
    count = len(m["verts"])
    for nm, sg in (("Wing_L", -1.0), ("Wing_R", 1.0)):
        q = P.reshape(-1, 3) * [sg, 1, 1]
        f = F.copy()
        nn = np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 2]] - q[f[:, 0]])
        out = q[f].mean(1) - [0, 0, zc]
        if (nn * out * [1, 0, 1]).sum() < 0:
            f = f[:, ::-1]
            nn = -nn
        acc = np.zeros_like(q)
        for k in range(3):
            np.add.at(acc, f[:, k], nn)
        acc /= np.maximum(np.linalg.norm(acc, axis=1, keepdims=True), 1e-9)
        bones.append((nm, "Chest", np.array([side * s * sg, (sp["ground"] - hy) * s, zc + 0.20])))
        names.append(nm)
        for turn in (1, -1):         # both its sides
            V.append(q - acc * (0.004 if turn < 0 else 0.0)); N.append(acc * turn); U.append(wuv); FF.append((f if turn > 0 else f[:, ::-1]) + count)
            j = np.zeros((len(q), 4), np.uint16); j[:, 0] = names.index(nm); w = np.zeros((len(q), 4), np.float32); w[:, 0] = 1
            J.append(j); Wt.append(w); count += len(q)
    m.update(verts=np.concatenate(V).astype(np.float32), normals=np.concatenate(N).astype(np.float32), uv=np.concatenate(U).astype(np.float32), faces=np.concatenate(FF), joints=np.concatenate(J), weights=np.concatenate(Wt), bones=bones, tex=tex, normal_map=nrm)
    return m
