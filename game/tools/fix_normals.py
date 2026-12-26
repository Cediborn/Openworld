"""Finds points without a normal in the game's models, and with --write gives each that of its largest face. A phone's
renderer paints everything round such a point black; the desktop's doesn't, so nobody sees it there.
    python tools/fix_normals.py [--write] [assets/...glb ...]        (from game/; needs numpy)
Author: Claude (NAMAROTH)."""
import glob
import json
import struct
import sys

import numpy as np

KIND = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}


def view(g, buf, i, wide):
    a = g["accessors"][i]
    bv = g["bufferViews"][a["bufferView"]]
    t = KIND[a["componentType"]]
    return np.ndarray((a["count"], wide), t, buf, bv.get("byteOffset", 0) + a.get("byteOffset", 0), (bv.get("byteStride", wide * t().nbytes), t().nbytes))


def look(path, write):
    raw = bytearray(open(path, "rb").read())
    n = struct.unpack("<I", raw[12:16])[0]
    g = json.loads(raw[20:20 + n])
    buf = memoryview(raw)[28 + n:]
    many = 0
    for m in g.get("meshes", []):
        for pr in m["primitives"]:
            at = pr["attributes"]
            if "NORMAL" not in at or g["accessors"][at["NORMAL"]]["componentType"] != 5126 or "indices" not in pr:
                continue
            N, P, F = view(g, buf, at["NORMAL"], 3), view(g, buf, at["POSITION"], 3), view(g, buf, pr["indices"], 1).reshape(-1, 3).astype(int)
            bad = ~(np.linalg.norm(N, axis=1) > 0.5)
            many += int(bad.sum())
            if not (write and bad.any()):
                continue
            c = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]).astype(float)
            a = np.linalg.norm(c, axis=1)
            o = np.argsort(a)
            best = np.tile([0.0, 1.0, 0.0], (len(P), 1))
            for k in range(3):
                best[F[o, k]] = np.where(a[o, None] > 1e-12, c[o] / np.maximum(a[o], 1e-12)[:, None], best[F[o, k]])
            N[bad] = best[bad]
    if many:
        print(path, many, "put right" if write else "without a normal")
        if write:
            open(path, "wb").write(raw)
    return many


if __name__ == "__main__":
    files = [a for a in sys.argv[1:] if not a.startswith("--")] or sorted(glob.glob("assets/**/*.glb", recursive=True))
    left = sum(look(f, "--write" in sys.argv) for f in files)
    sys.exit(1 if left and "--write" not in sys.argv else 0)
