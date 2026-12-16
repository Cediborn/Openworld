#!/usr/bin/env python3
"""Rebuilds creatures from the 5-view reference sheets (production/qa/reference/
creatures/<Sheet>.jpg): segment -> carve -> texture -> rig -> .glb.

Author: Claude (Openworld). Run with the bpy/rembg venv:
    /tmp/bpyenv/bin/python tools/creatures/refmodel/build_refmodels.py [Name ...]

Skeletons come from templates/ (the earlier hand-built models, kept so a
re-run always fits the same bones). Each entry: sheet name, height in metres (feet to the highest point in the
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

# name: (sheet, height m (None: the old model's), skeleton from, options)
# options: rig "quad" (default) | "affine" | "none" (a static prop-like model).
Q = dict(tris=9000, tex=1024)
SPECIES = {
    # Existing animals and monsters (same size as before).
    "RedDeer": ("Red Deer Stag", None, "RedDeer", Q),
    "WildBoar": ("Wild Boar", None, "WildBoar", Q),
    "GreyWolf": ("Grey Wolf", None, "GreyWolf", Q),
    "FireSalamander": ("Fire Salamander", None, "FireSalamander", dict(Q, voxel=0.008)),
    "MushroomBeetle": ("Mushroom Beetle", None, "MushroomBeetle", dict(Q, rig="affine", tris=11000)),
    "IceTroll": ("Ice Troll", None, "IceTroll", dict(Q, rig="affine", voxel=0.018, tris=10000)),
    "LavaGolem": ("Lava Golem", None, "LavaGolem", dict(Q, rig="affine", voxel=0.016, tris=10000)),
    "FrostSpirit": ("Frost Spirit", None, "FrostSpirit", dict(Q, rig="affine", voxel=0.014)),
    # New wildlife (skeleton borrowed from a similar animal).
    "BengalTiger": ("Bengal Tiger", 1.15, "GreyWolf", Q),
    "SpottedHyena": ("Spotted Hyena", 0.95, "GreyWolf", Q),
    "VillageDog": ("Village Dog", 0.72, "GreyWolf", dict(Q, voxel=0.008)),
    "RiverOtter": ("River Otter", 0.38, "GreyWolf", dict(Q, voxel=0.005, min_piece=0.05)),
    "DomesticGoat": ("Domestic Goat", 1.05, "RedDeer", dict(Q, voxel=0.009)),
    "GreyDonkey": ("Grey Donkey", 1.55, "HorseBrown", dict(Q, voxel=0.011)),
    "BlackBull": ("Black Bull", 1.75, "WildBoar", dict(Q, voxel=0.012)),
    "NileCrocodile": ("Nile Crocodile", 0.6, "FireSalamander", dict(Q, voxel=0.01)),
    "GreyLangur": ("Grey Langur Monkey", 0.85, "GreyWolf", dict(Q, voxel=0.008, rig="affine")),
    "SnowMonkey": ("Japanese Snow Monkey", 0.7, "GreyWolf", dict(Q, voxel=0.007, rig="affine")),
    "DomesticHen": ("Domestic Hen", 0.48, None, dict(Q, voxel=0.004, rig="none", min_run=0.008, tris=5000, tex=512)),
    "Guineafowl": ("Helmeted Guineafowl", 0.55, None, dict(Q, voxel=0.004, rig="none", min_run=0.008, tris=5000, tex=512)),
    "HerringGull": ("Herring Gull", 0.5, None, dict(Q, voxel=0.004, rig="none", min_run=0.008, tris=5000, tex=512)),
    "RedCrownedCrane": ("Red-Crowned Crane", 1.5, None, dict(Q, voxel=0.01, rig="none", min_run=0.008, tris=6000)),
    "PeacockFolded": ("Indian Peacock (Folded)", 1.0, None, dict(Q, voxel=0.007, rig="none", min_run=0.008, tris=6000)),
    "PeacockFanned": ("Indian Peacock (Fanned)", 1.6, None, dict(Q, voxel=0.01, rig="none", min_run=0.008, tris=7000)),
    "IndianCobra": ("Indian Cobra", 0.75, None, dict(Q, voxel=0.006, rig="none", tris=5000, tex=512)),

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
    old = (HERE / "templates" / f"{skel}.glb") if skel else None
    if height is None:
        height = rig.read_glb(old)[0][:, 1].max()
    m = carve.build(work, height, tris=opt.get("tris", 12000), tex=opt.get("tex", 1024),
                    voxel=opt.get("voxel", 0.012), power=opt.get("power", 3.0),
                    min_run=opt.get("min_run", 0.045))
    kind = opt.get("rig", "quad")
    if kind == "none":
        bones = [("Hips", None, np.array([0.0, 0.0, 0.0]))]
        joints = np.zeros((len(m["verts"]), 4), np.uint16)
        wts = np.zeros((len(m["verts"]), 4), np.float32)
        wts[:, 0] = 1
    else:
        old_verts, old_bones = rig.read_glb(old)
        bones = None
        if kind == "quad":
            try:
                bones = rig.fit_bones(old_bones, old_verts, m["verts"], opt.get("extra_tail", 0))
            except (IndexError, ValueError):
                kind = "affine"   # feet not found as four clusters (low, splayed legs)
        if bones is None:
            bones = rig.fit_affine(old_bones, old_verts, m["verts"])
        joints, wts = rig.skin(m["verts"], bones, quad=kind == "quad")
    rig.write_glb(OUT / f"{name}.glb", name, m["verts"], m["normals"], m["uv"], m["faces"],
                  joints, wts, bones, m["tex"], normal_img=m["normal_map"])
    np.savez(work / "mesh.npz", verts=m["verts"], faces=m["faces"], uv=m["uv"])
    return len(m["verts"]), len(m["faces"]), [b[0] for b in bones]


if __name__ == "__main__":
    WORK.mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or list(SPECIES)
    for n in names:
        try:
            r = build(n)
            print(n, r[0], r[1])
        except Exception as e:  # keep going; report at the end
            print(n, "FAILED", repr(e)[:200])
