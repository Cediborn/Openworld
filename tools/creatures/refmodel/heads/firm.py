"""A face goes with its skull. On the base model the lips and the chin hang partly from the neck, so when a head turns
(ExplorerBody.HeadTurn) they stay behind and the teeth come through them. This gives the whole face to the head bone; the
bend stays in the neck. export.py does it by itself; for heads that are already exported:

Run: python3 firm.py ../../../../game/assets/character/heads/*.glb        (safe to run twice)"""
import json, struct, sys
import numpy as np


def share(head):
    """how much of a point belongs to the head bone, from how much of it the base model gives it"""
    t = np.clip((np.asarray(head, float) - 0.28) / (0.70 - 0.28), 0, 1)
    return head + (1 - head) * t * t * (3 - 2 * t)


def hold(weights):
    """the same for one point's {bone: weight}"""
    total = sum(weights.values())
    old = weights.get("Head", 0.0) / total
    if old <= 0.0 or old >= 1.0:
        return weights
    new = float(share(old))
    return {b: (new if b == "Head" else w / total * (1 - new) / (1 - old)) for b, w in weights.items()}


def fix(path):
    b = bytearray(open(path, "rb").read())
    n = struct.unpack("<I", b[12:16])[0]
    g = json.loads(bytes(b[20:20 + n]))
    start = 20 + n + 8
    head = [g["nodes"][i]["name"] for i in g["skins"][0]["joints"]].index("Head")

    def view(i, kind, c):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        assert v.get("byteStride", 0) in (0, c * kind().itemsize), "packed arrays expected"
        return np.frombuffer(b, kind, a["count"] * c, start + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)

    done = 0
    for m in g["meshes"]:
        what = m["name"].rsplit("_", 1)[1]
        if what not in ("head", "hair", "strands"):
            continue
        at = m["primitives"][0]["attributes"]
        assert g["accessors"][at["WEIGHTS_0"]]["componentType"] == 5126
        J = view(at["JOINTS_0"], np.uint16, 4)
        W = view(at["WEIGHTS_0"], np.float32, 4)
        total = np.maximum(W.sum(1, keepdims=True), 1e-9)
        old = (W * (J == head)).sum(1, keepdims=True) / total
        if what == "head":
            P = view(at["POSITION"], np.float32, 3)
            teeth = next(x for x in g["meshes"] if x["name"].endswith("_teeth"))["primitives"][0]["attributes"]["POSITION"]
            y = view(teeth, np.float32, 3)[:, 1].mean()
            lips = (np.abs(P[:, 1] - y) < 0.012) & (np.abs(P[:, 0]) < 0.025) & (P[:, 2] > 0.05)
            if old[lips].min() > 0.995:
                return 0                  # it is firm already
        new = share(old)
        W[:] = np.where(J == head, W / np.maximum(old * total, 1e-9) * new, W / total * (1 - new) / np.maximum(1 - old, 1e-9))
        W[:] = W / np.maximum(W.sum(1, keepdims=True), 1e-9)
        done = 1
    open(path, "wb").write(b)
    return done


if __name__ == "__main__":
    print(sum(fix(p) for p in sys.argv[1:]), "faces made firm, of", len(sys.argv) - 1)
