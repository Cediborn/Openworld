"""Cuts the five figures out of a turnaround sheet (production/qa/reference/creatures).

Author: Claude (NAMAROTH). Views, left to right: front, 3/4 front, side (head to the
left), 3/4 back, back. Coordinates everywhere are the sheet's own pixels.
Background removal: rembg (isnet-general-use), over the whole sheet and over square
tiles of it, which keep thin legs. Results are cached in WORK.
"""
import pathlib

import numpy as np
from PIL import Image
from scipy import ndimage

REF = pathlib.Path(__file__).resolve().parents[3] / "production" / "qa" / "reference" / "creatures"
WORK = pathlib.Path("/tmp/refmodel_work")


def sheet(name):
    """(rgb float 0..1, mask) of a sheet."""
    im = Image.open(REF / f"{name}.jpg").convert("RGB")
    WORK.mkdir(parents=True, exist_ok=True)
    cache = WORK / f"{name}.npz"
    if not cache.exists():
        from rembg import new_session, remove
        s = new_session("isnet-general-use")
        w, h = im.size
        tile = np.zeros((h, w), np.uint8)
        for x0 in range(0, w - h + 1, (w - h) // 4):
            c = im.crop((x0, 0, x0 + h, h)).resize((1024, 1024), Image.LANCZOS)
            m = np.asarray(remove(c, session=s, only_mask=True).resize((h, h), Image.BILINEAR))
            tile[:, x0:x0 + h] = np.maximum(tile[:, x0:x0 + h], m)
        np.savez_compressed(cache, tile=tile, full=np.asarray(remove(im, session=s, only_mask=True)))
    z = np.load(cache)
    m = (z["full"] > 128) | (z["tile"] > 150)
    lab, k = ndimage.label(m)
    size = ndimage.sum(m, lab, range(1, k + 1))
    return np.asarray(im).astype(np.float32) / 255.0, np.isin(lab, [i + 1 for i in range(k) if size[i] > 60])


def boxes(m, n=5):
    """[x0, y0, x1, y1) of each view; figures that touch are split at their thinnest column."""
    cols = m.sum(0)
    edges = np.diff(np.concatenate([[0], (cols > 0).astype(int), [0]]))
    runs = [[a, b] for a, b in zip(np.where(edges == 1)[0], np.where(edges == -1)[0])]
    merged = []
    for r in runs:
        if merged and r[0] - merged[-1][1] < 3:
            merged[-1][1] = r[1]
        else:
            merged.append(r)
    while len(merged) < n:
        w = max(range(len(merged)), key=lambda i: merged[i][1] - merged[i][0])
        a, b = merged[w]
        lo, hi = a + (b - a) // 5, b - (b - a) // 5
        c = lo + int(np.argmin(cols[lo:hi]))
        merged[w:w + 1] = [[a, c], [c, b]]
    mass = [cols[a:b].sum() for a, b in merged]
    out = []
    for i in sorted(sorted(range(len(merged)), key=lambda i: -mass[i])[:n]):
        a, b = merged[i]
        rows = np.where(m[:, a:b].any(1))[0]
        out.append((int(a), int(rows[0]), int(b), int(rows[-1]) + 1))
    return out
