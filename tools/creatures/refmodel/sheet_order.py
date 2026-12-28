"""The owner's newer sheets stand in another order (front, back, left, right, three-quarter). cut.py wants front, any, left,
any, back: this puts the back where the last one stood.
    python sheet_order.py <picture> <name> <x0> <x1 of the back> <x to put it at> [columns to clear ...]
Author: Claude (NAMAROTH)."""
import sys, pathlib
import numpy as np
from PIL import Image
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import cut  # noqa: E402


def order(src, name, x0, x1, to, clear=()):
    im = np.asarray(Image.open(src).convert("RGB")).copy()
    wall = np.median(im[:40].reshape(-1, 3), 0).astype(np.uint8)
    b = im[:, x0:x1].copy()
    im[:, to - 60:] = wall
    im[:, to:to + x1 - x0] = b
    Image.fromarray(im).save(cut.REF / f"{name}.jpg", quality=95)
    f = cut.WORK / f"{name}.npz"
    f.unlink(missing_ok=True)
    cut.sheet(name)
    z = dict(np.load(f))
    for k in z:
        for c in clear:
            z[k][:, c - 1:c + 2] = 0
    np.savez_compressed(f, **z)
    print(name, cut.boxes(cut.sheet(name)[1]))


if __name__ == "__main__":
    a = sys.argv
    order(a[1], a[2], int(a[3]), int(a[4]), int(a[5]), [int(q) for q in a[6:]])
