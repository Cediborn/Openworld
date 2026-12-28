"""Both eyes look the same way. The base model's right eyeball wears its picture mirrored, so a shift of the picture (which is
how an eye turns: shaders/spatial_char_eye.gdshader) sent the right eye the other way: everybody who looked to a side
looked cross-eyed or wall-eyed. This turns the picture round on the right eyeball of heads that are already exported
(export.py does it by itself now). Safe to run twice.

Run: python3 unmirror_eyes.py ../../../../game/assets/character/heads/*.glb"""
import json, struct, sys
import numpy as np

MIDDLE = 0.496      # where the iris lies on the sheet, across


def fix(path):
    b = bytearray(open(path, "rb").read())
    n = struct.unpack("<I", b[12:16])[0]
    g = json.loads(bytes(b[20:20 + n]))
    start = 20 + n + 8

    def view(i, c):
        a = g["accessors"][i]
        assert a["componentType"] == 5126, "floats expected"
        v = g["bufferViews"][a["bufferView"]]
        o = start + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return o, v.get("byteStride", 0) or 4 * c, a["count"]

    done = 0
    for m in g["meshes"]:
        if not m["name"].endswith("_eyes"):
            continue
        at = m["primitives"][0]["attributes"]
        po, ps, k = view(at["POSITION"], 3)
        uo, us, _ = view(at["TEXCOORD_0"], 2)
        P = np.array([struct.unpack_from("<3f", b, po + i * ps) for i in range(k)])
        U = np.array([struct.unpack_from("<2f", b, uo + i * us) for i in range(k)])
        right = P[:, 0] < 0
        front = right & (P[:, 2] > np.median(P[right, 2]))
        if np.polyfit(P[front, 0], U[front, 0], 1)[0] > 0:
            continue                      # it lies the right way round already
        for i in np.where(right)[0]:
            struct.pack_into("<f", b, uo + i * us, 2 * MIDDLE - U[i, 0])
        done += 1
    if done:
        open(path, "wb").write(b)
    return done


if __name__ == "__main__":
    n = sum(fix(p) for p in sys.argv[1:])
    print(n, "pairs of eyes put right, of", len(sys.argv) - 1)
