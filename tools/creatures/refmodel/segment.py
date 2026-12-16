"""Splits a 5-view turnaround sheet into its views and cuts each figure out.

Usage: python segment.py <sheet.jpg> <out_dir>
Writes view0..view4.png (RGBA crops, alpha = figure) and views.json with each
crop's box in the sheet. Views, left to right: front, 3/4 front, side (head
to the left), 3/4 back, back. Background removal: rembg (isnet-general-use).
"""
import json
import pathlib
import sys

import numpy as np
from PIL import Image
from rembg import new_session, remove

_session = None


def cut(sheet_path, out_dir, n_views=5):
    global _session
    if _session is None:
        _session = new_session("isnet-general-use")
    out = pathlib.Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    im = Image.open(sheet_path).convert("RGB")
    rgba = remove(im, session=_session, post_process_mask=True)
    a = np.asarray(rgba)[:, :, 3].astype(np.float32) / 255.0
    mask = a > 0.5
    cols = mask.sum(0)
    # Find column runs that hold figure pixels; merge runs separated by small gaps.
    on = cols > 2
    runs, start = [], None
    for x, v in enumerate(on):
        if v and start is None:
            start = x
        if not v and start is not None:
            runs.append([start, x]); start = None
    if start is not None:
        runs.append([start, len(on)])
    merged = []
    for r in runs:
        if merged and r[0] - merged[-1][1] < 12:
            merged[-1][1] = r[1]
        else:
            merged.append(r)
    # Figures that touch (a head over a neighbour's tail): split the widest run
    # at its thinnest column until there are enough.
    while len(merged) < n_views:
        w = max(range(len(merged)), key=lambda i: merged[i][1] - merged[i][0])
        r0, r1 = merged[w]
        lo, hi = r0 + (r1 - r0) // 5, r1 - (r1 - r0) // 5
        cut_x = lo + int(np.argmin(cols[lo:hi]))
        merged[w:w + 1] = [[r0, cut_x], [cut_x, r1]]
    # Keep the n widest-mass runs, in left-to-right order.
    mass = [cols[r0:r1].sum() for r0, r1 in merged]
    keep = sorted(sorted(range(len(merged)), key=lambda i: -mass[i])[:n_views])
    if len(keep) < n_views:
        raise SystemExit(f"{sheet_path}: found {len(keep)} figures, expected {n_views}")
    boxes = []
    arr = np.asarray(im)
    for k, i in enumerate(keep):
        x0, x1 = merged[i]
        rows = np.where(mask[:, x0:x1].any(1))[0]
        y0, y1 = int(rows[0]), int(rows[-1]) + 1
        crop = np.dstack([arr[y0:y1, x0:x1], (a[y0:y1, x0:x1] * 255).astype(np.uint8)])
        Image.fromarray(crop, "RGBA").save(out / f"view{k}.png")
        boxes.append([int(x0), y0, int(x1), y1])
    (out / "views.json").write_text(json.dumps({"sheet": str(sheet_path), "boxes": boxes}))
    return boxes


if __name__ == "__main__":
    print(cut(sys.argv[1], sys.argv[2]))
