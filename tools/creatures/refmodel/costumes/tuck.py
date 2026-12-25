"""The white under-collar of a kimono lies under the outer one all the way round. Cut from photographs the two ran through each
other behind the shoulder, and rags of white showed on the coat. Draws the inner one 7 mm in and 6 mm down at the sides and the back;
the V in front stays. kimono.py does it by itself; for clothes that are there already (safe to run twice):

Run: python3 tuck.py ../../../../game/assets/character/costumes/{kimono_m,kimono_f,hisato,isolde}.glb"""
import json, struct, sys
import numpy as np

ZONE = 63            # what the mask's blue says of an under-collar
IN, DOWN, AXIS = 0.007, 0.006, -0.035


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def fix(path):
    import cv2
    b = bytearray(open(path, "rb").read())
    n = struct.unpack("<I", b[12:16])[0]
    g = json.loads(bytes(b[20:20 + n]))
    if g["asset"].get("generator", "").endswith("+tuck"):
        return 0
    start = 20 + n + 8
    mask = cv2.imread(path[:-4] + "_mask.png")

    def view(i, c):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        assert a["componentType"] == 5126 and v.get("byteStride", 0) in (0, 4 * c)
        return np.frombuffer(b, np.float32, a["count"] * c, start + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)

    moved = 0
    for m in g["meshes"]:
        if not m["name"].endswith("_cloth"):
            continue
        for pr in m["primitives"]:
            P, U = view(pr["attributes"]["POSITION"], 3), view(pr["attributes"]["TEXCOORD_0"], 2)
            blue = mask[(np.clip(U[:, 1], 0, .999) * mask.shape[0]).astype(int), (np.clip(U[:, 0], 0, .999) * mask.shape[1]).astype(int), 0]
            k = (blue == ZONE) & (P[:, 1] > 1.34) & (np.abs(P[:, 0]) < 0.12)
            r = np.maximum(np.hypot(P[k, 0], P[k, 2] - AXIS), 1e-6)
            w = step(0.075, 0.015, P[k, 2]) * step(1.44, 1.52, P[k, 1])
            P[k, 0] -= P[k, 0] / r * IN * w
            P[k, 2] -= (P[k, 2] - AXIS) / r * IN * w
            P[k, 1] -= DOWN * w
            moved += int((w > 0.01).sum())
    # (the mark that it has been done, in the file's own description)
    g["asset"]["generator"] = g["asset"].get("generator", "") + "+tuck"
    j = json.dumps(g, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    rest = bytes(b[20 + n:])
    out = b"glTF" + struct.pack("<III", 2, 12 + 8 + len(j) + len(rest), len(j)) + b"JSON" + j + rest
    open(path, "wb").write(out)
    return moved


if __name__ == "__main__":
    for p in sys.argv[1:]:
        print(p.split("/")[-1], fix(p), "points tucked in")
