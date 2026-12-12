#!/usr/bin/env python3
"""Rebuilds creatures from the 5-view reference sheets (production/qa/reference/
creatures/<Sheet>.jpg): segment -> carve -> texture -> rig -> .glb.

Author: Claude (Openworld). Run with the bpy/rembg venv:
    /tmp/bpyenv/bin/python tools/creatures/refmodel/build_refmodels.py [Name ...]

Each entry: sheet name, height in metres (feet to the highest point in the
side view), the old model whose skeleton is reused, and options.
"""
import pathlib
import sys

import numpy as np

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import carve  # noqa: E402
import rig  # noqa: E402

ROOT = HERE.parents[2]
REF = ROOT / "production" / "qa" / "reference" / "creatures"
OUT = ROOT / "game" / "assets" / "creatures"
WORK = pathlib.Path("/tmp/refmodel_work")

# name: (sheet, height m, skeleton from, options)
SPECIES = {
    "HorseBrown": ("Brown Bay Horse", 2.12, "HorseBrown", dict(extra_tail=2, tris=16000, tex=2048)),
    "HorseBlack": ("Black Horse", 2.12, "HorseBlack", dict(extra_tail=2, tris=16000, tex=2048)),
    "HorseWhite": ("White Horse", 2.12, "HorseWhite", dict(extra_tail=2, tris=16000, tex=2048)),
}


def build(name):
    sheet, height, skel, opt = SPECIES[name]
    work = WORK / name
    if not (work / "view4.png").exists():
        import segment
        segment.cut(REF / f"{sheet}.jpg", work)
    m = carve.build(work, height, tris=opt.get("tris", 12000), tex=opt.get("tex", 1024),
                    voxel=opt.get("voxel", 0.012), power=opt.get("power", 3.0),
                    min_run=opt.get("min_run", 0.045))
    old_verts, old_bones = rig.read_glb(OUT / f"{skel}.glb") if not (WORK / f"{skel}_old.glb").exists() \
        else rig.read_glb(WORK / f"{skel}_old.glb")
    bones = rig.fit_bones(old_bones, old_verts, m["verts"], opt.get("extra_tail", 0))
    joints, wts = rig.skin(m["verts"], bones)
    rig.write_glb(OUT / f"{name}.glb", name, m["verts"], m["normals"], m["uv"], m["faces"],
                  joints, wts, bones, m["tex"])
    np.savez(work / "mesh.npz", verts=m["verts"], faces=m["faces"], uv=m["uv"])
    return len(m["verts"]), len(m["faces"]), [b[0] for b in bones]


if __name__ == "__main__":
    WORK.mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or list(SPECIES)
    for n in names:
        # Keep the previous model as the skeleton template for re-runs.
        sk = SPECIES[n][2]
        old = WORK / f"{sk}_old.glb"
        if not old.exists():
            old.write_bytes((OUT / f"{sk}.glb").read_bytes())
        print(n, build(n))
