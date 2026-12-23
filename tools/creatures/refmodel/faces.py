#!/usr/bin/env python3
"""Photo faces for the townsfolk and fighters from the head reference sheets.

Author: Claude (Openworld).
    /tmp/bpyenv/bin/python tools/creatures/refmodel/faces.py [Name ...]

Each sheet (production/qa/reference/creatures/<Name> (Head Reference).jpg) has
three panels: front, three-quarter, profile (facing right). The base body's
head (the triangles the game cuts out as the head, ExplorerBody._head) is
projected onto from the front and profile panels and the result is painted
into a copy of the body texture, in the head's own UV area, so the game swaps
one texture and nothing else. Alignment: eye centres (front, OpenCV Haar),
nose tip (profile silhouette). Writes game/assets/character/faces/<id>.png and
faces.json (skin tint for the rest of the body, hair colour, model).
"""
import json
import pathlib
import struct
import sys

import cv2
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import raster  # noqa: E402

ROOT = HERE.parents[2]
REF = ROOT / "production" / "qa" / "reference" / "creatures"
CAST = ROOT / "production" / "qa" / "reference" / "characters"
CHAR = ROOT / "game" / "assets" / "character"
OUT = CHAR / "faces"

# id: (sheet name, model)
FACES = {
    "hero": ("Adventurer in Leather Jacket", "male"),
    "male_lead": ("Male Protagonist in Grey Shirt", "male"),
    "female_lead": ("Female Protagonist in Grey Shirt", "female"),
    "villager_man": ("Villager Man in Brown Vest", "male"),
    "villager_woman": ("Villager Woman in Headscarf", "female"),
    "noble": ("Nobleman in Embroidered Coat", "male"),
    "red_guard": ("Red Guard Soldier", "male"),
    "kettle_guard": ("Kettle-Helm Foot Soldier", "male"),
    "brannoc": ("Old Brannoc", "male"),
    "haldor": ("Haldor the Ox", "male"),
    "iron_lotus": ("Iron Lotus", "male"),
    "kessa": ("Kessa Vane", "female"),
    "mei_lin": ("Mei Lin the Swift", "female"),
    "rook": ("Rook the Dockhand", "male"),
    "varo": ("Corporal Ansel Varo", "male"),
    # The main cast: head sheets <name>_head.jpg in reference/characters, two
    # panels (front, profile) on a plain grey backdrop.
    "rowan": ("cast:rowan", "male"),
    "elara": ("cast:elara", "female"),
    "kaizen": ("cast:kaizen", "male"),
    "osei": ("cast:osei", "male"),
    "asare": ("cast:asare", "male"),
    "aldric": ("cast:aldric", "male"),
    "vaelith_man": ("cast:vaelith_man", "male"),
    "vaelith_restored": ("cast:vaelith_restored", "male"),
}


# The cast sheets' eye centres (image left, image right) in the front panel, in
# 1/700ths of the sheet's width, and who looks left in the profile panel: marked
# by eye, because OpenCV 5 no longer ships the Haar cascades used above.
CAST_EYES = {
    "rowan": ((152, 153), (208, 153)), "elara": ((168, 128), (215, 128)),
    "kaizen": ((149, 152), (203, 152)), "osei": ((160, 148), (205, 148)),
    "asare": ((149, 151), (205, 151)), "aldric": ((170, 127), (215, 127)),
    "vaelith_man": ((159, 125), (207, 125)), "vaelith_restored": ((160, 121), (206, 121)),
}
CAST_LOOKS_LEFT = {"elara"}


# ---------------------------------------------------------------- base body

def _node_world(g, idx, parents):
    m = np.eye(4)
    chain = []
    while idx is not None:
        chain.append(idx)
        idx = parents.get(idx)
    for i in reversed(chain):
        n = g["nodes"][i]
        t = np.eye(4)
        if "matrix" in n:
            t = np.array(n["matrix"]).reshape(4, 4).T
        else:
            T = np.eye(4); T[:3, 3] = n.get("translation", [0, 0, 0])
            x, y, z, w = n.get("rotation", [0, 0, 0, 1])
            R = np.eye(4)
            R[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
            S = np.diag(list(n.get("scale", [1, 1, 1])) + [1])
            t = T @ R @ S
        m = m @ t
    return m


def load_body(model):
    path = CHAR / f"Superhero_{'Male' if model == 'male' else 'Female'}_FullBody.gltf"
    g = json.loads(path.read_text())
    buf = (path.parent / g["buffers"][0]["uri"]).read_bytes()

    def acc(i):
        a = g["accessors"][i]
        bv = g["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
        dt = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}[a["componentType"]]
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = bv.get("byteStride", 0)
        isz = np.dtype(dt).itemsize * n
        if stride and stride != isz:
            raw = np.frombuffer(buf, np.uint8, a["count"] * stride, off).reshape(-1, stride)[:, :isz]
            return np.frombuffer(raw.tobytes(), dt).reshape(-1, n)
        return np.frombuffer(buf, dt, a["count"] * n, off).reshape(-1, n)
    parents = {}
    for i, n in enumerate(g["nodes"]):
        for c in n.get("children", []):
            parents[c] = i
    body_node = next(i for i, n in enumerate(g["nodes"]) if "mesh" in n and "superhero" in n["name"].lower())
    eye_node = next(i for i, n in enumerate(g["nodes"]) if "mesh" in n and n["name"] == "Eyes")
    W = _node_world(g, body_node, parents)
    prim = g["meshes"][g["nodes"][body_node]["mesh"]]["primitives"][0]
    at = prim["attributes"]
    P = acc(at["POSITION"]).astype(float) @ W[:3, :3].T + W[:3, 3]
    N = acc(at["NORMAL"]).astype(float) @ W[:3, :3].T
    N /= np.linalg.norm(N, axis=1, keepdims=True) + 1e-9
    UV = acc(at["TEXCOORD_0"]).astype(float)
    J = acc(at["JOINTS_0"]).astype(int)
    Wt = acc(at["WEIGHTS_0"]).astype(float)
    F = acc(prim["indices"]).astype(np.int64).reshape(-1, 3)
    skin = g["skins"][g["nodes"][body_node]["skin"]]
    names = [g["nodes"][j]["name"] for j in skin["joints"]]
    head_j = [i for i, n in enumerate(names) if n in ("Head", "neck_01")]
    hw = (Wt * np.isin(J, head_j)).sum(1)
    We = _node_world(g, eye_node, parents)
    ep = g["meshes"][g["nodes"][eye_node]["mesh"]]["primitives"][0]
    E = acc(ep["attributes"]["POSITION"]).astype(float) @ We[:3, :3].T + We[:3, 3]
    tex = np.asarray(Image.open(CHAR / f"T_Superhero_{'Male' if model == 'male' else 'Female'}_{'Dark' if model == 'male' else 'Dark_BaseColor'}.png").convert("RGB")).astype(np.float32) / 255
    return dict(P=P, N=N, UV=UV, F=F, hw=hw, eyes=E, tex=tex)


# ---------------------------------------------------------------- reference panels

_cascades = {}


def _cascade(name):
    if name not in _cascades:
        _cascades[name] = cv2.CascadeClassifier(cv2.data.haarcascades + name)
    return _cascades[name]


def cutout(img):
    """Alpha mask of the person. Plain-backdrop sheets are cut by colour (flood
    from the borders); anything else by rembg."""
    border = img[:8].reshape(-1, 3).astype(float)   # the top edge: clothes reach the sides
    if border.std(0).max() < 9:
        lab = cv2.cvtColor(img, cv2.COLOR_RGB2LAB).astype(float)
        bg = np.median(cv2.cvtColor(border.astype(np.uint8).reshape(1, -1, 3), cv2.COLOR_RGB2LAB).reshape(-1, 3), 0)
        near = np.linalg.norm(lab - bg, axis=2) < 11
        lbl, _ = ndimage.label(near)
        edge = set(np.unique(lbl[0])) | set(np.unique(lbl[:, 0])) | set(np.unique(lbl[:, -1]))
        back = np.isin(lbl, [k for k in edge if k])
        return ndimage.binary_opening(~back, iterations=2)
    from rembg import new_session, remove
    return np.asarray(remove(Image.fromarray(img), session=new_session("isnet-general-use")))[:, :, 3] > 128


def panels(sheet):
    if str(sheet).startswith("cast:"):
        im = np.asarray(Image.open(CAST / f"{str(sheet)[5:]}_head.jpg").convert("RGB"))
        half = im.shape[1] // 2
        f, p = im[:, :half], im[:, half:]
        return [np.ascontiguousarray(f), None, np.ascontiguousarray(p)]
    im = np.asarray(Image.open(sheet).convert("RGB"))
    w = im.shape[1] // 3
    return [im[:, i * w:(i + 1) * w] for i in range(3)]


def front_landmarks(img):
    gray = cv2.cvtColor(img, cv2.COLOR_RGB2GRAY)
    faces = _cascade("haarcascade_frontalface_default.xml").detectMultiScale(gray, 1.1, 5, minSize=(80, 80))
    if len(faces) == 0:
        raise ValueError("no face found")
    x, y, w, h = max(faces, key=lambda f: f[2] * f[3])
    roi = gray[y:y + h // 2 + h // 8, x:x + w]
    eyes = _cascade("haarcascade_eye.xml").detectMultiScale(roi, 1.05, 6, minSize=(w // 10, w // 10))
    cents = sorted([(x + ex + ew / 2, y + ey + eh / 2) for ex, ey, ew, eh in eyes], key=lambda c: c[0])
    # Keep the pair most like two eyes: similar height, a sensible distance apart.
    best = None
    for i in range(len(cents)):
        for j in range(i + 1, len(cents)):
            a, b = cents[i], cents[j]
            d = abs(a[0] - b[0])
            score = abs(a[1] - b[1]) + abs(d - 0.4 * w) * 0.5
            if d > 0.25 * w and (best is None or score < best[0]):
                best = (score, a, b)
    if best is None:
        a, b = (x + 0.3 * w, y + 0.4 * h), (x + 0.7 * w, y + 0.4 * h)   # face box proportions
    else:
        a, b = best[1], best[2]
    l, r = sorted([a, b])
    return np.array(l), np.array(r), (x, y, w, h)


def cast_landmarks(name, img):
    """Eye centres from the marks, moved onto the irises (the dark weight nearby)."""
    k = img.shape[1] / 350.0
    gray = cv2.cvtColor(img, cv2.COLOR_RGB2GRAY).astype(float)
    out = []
    for ex, ey in CAST_EYES[name]:
        cx, cy = ex * k, ey * k
        for _ in range(3):
            r = int(6 * k)
            x0, y0 = int(cx) - r, int(cy) - r // 2
            win = gray[y0:y0 + r, x0:x0 + 2 * r]
            w = np.clip(np.percentile(win, 25) - win, 0, None)
            yy, xx = np.mgrid[y0:y0 + win.shape[0], x0:x0 + win.shape[1]]
            cx, cy = (xx * w).sum() / w.sum(), (yy * w).sum() / w.sum()
        out.append(np.array([cx, cy]))
    d = np.linalg.norm(out[1] - out[0])
    mid = 0.5 * (out[0] + out[1])
    return out[0], out[1], (int(mid[0] - 1.25 * d), int(mid[1] - d), int(2.5 * d), int(2.5 * d))


def _faces_left(img):
    """True if the profile looks left. OpenCV's profile detector finds
    left-facing faces; try it both ways, then fall back to where the skin is."""
    gray = cv2.cvtColor(img, cv2.COLOR_RGB2GRAY)
    c = _cascade("haarcascade_profileface.xml")
    left = len(c.detectMultiScale(gray, 1.1, 4, minSize=(80, 80)))
    right = len(c.detectMultiScale(np.ascontiguousarray(gray[:, ::-1]), 1.1, 4, minSize=(80, 80)))
    if left != right:
        return left > right
    hsv = cv2.cvtColor(img, cv2.COLOR_RGB2HSV)
    skin = (hsv[:, :, 0] < 25) & (hsv[:, :, 1] > 40) & (hsv[:, :, 2] > 90)
    top = skin[: img.shape[0] // 2]
    cols = np.where(top.any(0))[0]
    if len(cols) == 0:
        return False
    xs = np.where(top)[1]
    return np.median(xs) < 0.5 * (cols[0] + cols[-1])   # skin sits towards the nose side


def profile_nose(img, eye_v, eye_dist_px):
    """Image column of the nose tip in the profile panel (facing right)."""
    m = cutout(img)
    rows = range(int(eye_v + 0.25 * eye_dist_px), int(eye_v + 0.75 * eye_dist_px))
    best = max(((np.where(m[r])[0].max(), r) for r in rows if m[r].any()), default=None)
    return best, m


# ---------------------------------------------------------------- projection

def build(fid):
    sheet, model = FACES[fid]
    body = load_body(model)
    P, N, UV, F, hw = body["P"], body["N"], body["UV"], body["F"], body["hw"]
    # Which way is the face? Eyes are in front of the head centre.
    eyes = body["eyes"]
    head = P[hw > 0.5]
    fwd = np.sign((eyes[:, 2].mean() - head[:, 2].mean()))
    eL = eyes[eyes[:, 0] * fwd > 0].mean(0)   # character's left eye (image right when facing us)
    eR = eyes[eyes[:, 0] * fwd <= 0].mean(0)
    mid = 0.5 * (eL + eR)
    d3 = np.linalg.norm(eL - eR)
    central = head[np.abs(head[:, 0] - mid[0]) < 0.15 * d3]
    near_nose = central[(central[:, 1] < mid[1]) & (central[:, 1] > mid[1] - 0.9 * d3)]
    nose = near_nose[np.argmax(near_nose[:, 2] * fwd)]

    front, _, prof = panels(sheet if sheet.startswith("cast:") else REF / f"{sheet} (Head Reference).jpg")
    cast = sheet[5:] if sheet.startswith("cast:") else ""
    if (cast in CAST_LOOKS_LEFT) if cast else _faces_left(prof):
        prof = np.ascontiguousarray(prof[:, ::-1])   # the projection expects a right-facing profile
    lpx, rpx, box = cast_landmarks(cast, front) if cast else front_landmarks(front)
    s = np.linalg.norm(rpx - lpx) / d3                       # pixels per metre
    emid = 0.5 * (lpx + rpx)

    def proj_front(p):
        # Facing us: the character's left (+x * fwd) is image right.
        u = emid[0] + (p[:, 0] - mid[0]) * s * fwd
        v = emid[1] - (p[:, 1] - mid[1]) * s
        return u, v, -(p[:, 2] * fwd)
    nb, pmask = profile_nose(prof, emid[1], s * d3)
    if nb is None:
        raise ValueError("no profile")
    nose_u = nb[0]

    def proj_side(p):
        # Profile faces right, so it shows the character's right side;
        # forward -> +u, depth grows towards his left.
        u = nose_u + (p[:, 2] - nose[2]) * fwd * s
        v = emid[1] - (p[:, 1] - mid[1]) * s
        return u, v, p[:, 0] * fwd

    # Texels of the head's triangles.
    hf = F[(hw[F] > 0.15).all(1)]
    tex = body["tex"].copy()
    S = tex.shape[0]
    uvimg = np.stack([UV[:, 0], UV[:, 1]], 1)
    tid, bary = raster.uvfill(uvimg, hf, S)
    has = tid >= 0
    t = tid[has]
    b = bary[has]
    Pt = np.einsum("nk,nkj->nj", b, P[hf[t]])
    Nt = np.einsum("nk,nkj->nj", b, N[hf[t]])
    Nt /= np.linalg.norm(Nt, axis=1, keepdims=True) + 1e-9
    Ht = np.einsum("nk,nk->n", b, hw[hf[t]])
    acc = np.zeros((len(Pt), 3))
    wsum = np.zeros(len(Pt))
    mirror = np.array([-1.0, 1.0, 1.0])
    views = [(front, proj_front, np.array([0, 0, fwd])),
             (prof, proj_side, np.array([-fwd, 0, 0])),
             # The other cheek: the same profile on the mirrored head.
             (prof, lambda p: proj_side(p * mirror), np.array([fwd, 0, 0]))]
    # Only trust pixels well inside each photo's cut-out: the rim of the head
    # (hair, ears) mixed with the white backdrop and left a pale drawn outline.
    fmask = cutout(front)
    edge = {id(front): ndimage.distance_transform_edt(fmask), id(prof): ndimage.distance_transform_edt(pmask)}
    for img, pr, axis in views:
        u, v, dz = pr(P)
        zb, _ = raster.zbuf(np.stack([u, v, dz], 1), hf, img.shape[1], img.shape[0])
        pu, pv, pd = pr(Pt)
        ok = (pu >= 0) & (pu < img.shape[1] - 1) & (pv >= 0) & (pv < img.shape[0] - 1)
        ui, vi = np.clip(pu.astype(int), 0, img.shape[1] - 1), np.clip(pv.astype(int), 0, img.shape[0] - 1)
        vis = ok & (pd <= zb[vi, ui] + 0.004)
        w = np.clip(Nt @ axis, 0, 1) ** 3 * vis * np.clip((edge[id(img)][vi, ui] - 3.0) / 8.0, 0.0, 1.0)
        col = img[vi, ui].astype(float) / 255
        acc += col * w[:, None]
        wsum += w
    got = wsum > 0.02
    photo = np.where(got[:, None], acc / np.maximum(wsum[:, None], 1e-6), 0)
    # Fade into the original texture down the neck and where no view saw it.
    base = tex[has]
    a = np.clip((Ht - 0.5) / 0.4, 0, 1) * np.clip(wsum / 0.15, 0, 1)
    # Match the untouched parts' brightness to the photo skin so the seam is soft.
    cheek = got & (np.abs(Pt[:, 0] - mid[0]) > 0.5 * d3) & (np.abs(Pt[:, 1] - (mid[1] - 0.6 * d3)) < 0.3 * d3)
    ratio = np.median(photo[cheek], 0) / np.maximum(np.median(base[cheek], 0), 1e-3) if cheek.sum() > 20 else np.ones(3)
    tex[has] = base * ratio * (1 - a[:, None]) + photo * a[:, None]
    # Hair colour from the top of the head in the front photo.
    x, y, w, h = box
    if cast:   # the band just under the crown, inside the cut-out
        col_x = slice(int(emid[0] - 0.4 * s * d3), int(emid[0] + 0.4 * s * d3))
        crown = np.where(fmask[:, col_x].any(1))[0].min()
        band = slice(int(crown + 0.12 * s * d3), int(crown + 0.45 * s * d3))
        hair = np.median(front[band, col_x][fmask[band, col_x]], 0) / 255
    else:
        hair = np.median(front[max(0, y - h // 6):y + h // 12, x + w // 3:x + 2 * w // 3].reshape(-1, 3), 0) / 255
    OUT.mkdir(parents=True, exist_ok=True)
    # 1024 px: the face still gets ~350 px, and 15 faces stay light on phones.
    Image.fromarray((np.clip(tex, 0, 1) * 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(OUT / f"{fid}.jpg", quality=90)
    return {"model": model, "skin_tint": [round(float(c), 3) for c in np.clip(ratio, 0.2, 1.6)],
            "hair": [round(float(c), 3) for c in hair]}


if __name__ == "__main__":
    ids = sys.argv[1:] or list(FACES)
    meta_path = OUT / "faces.json"
    meta = json.loads(meta_path.read_text()) if meta_path.exists() else {}
    for fid in ids:
        try:
            meta[fid] = build(fid)
            print(fid, meta[fid])
        except Exception as e:
            print(fid, "FAILED", repr(e))
    OUT.mkdir(parents=True, exist_ok=True)
    meta_path.write_text(json.dumps(meta, indent=1))
