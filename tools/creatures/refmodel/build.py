#!/usr/bin/env python3
"""Builds the game's animals from their turnaround sheets: species.py -> sculpt.py -> .glb.

Author: Claude (NAMAROTH). Needs numpy, scipy, scikit-image, pillow, xatlas, pyfqmr, rembg:
    python tools/creatures/refmodel/build.py [Name ...]
Then import the project once in Godot. (The cobra is older: a coil needs no joints.)
"""
import pathlib
import sys
import time

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import rig  # noqa: E402
import sculpt  # noqa: E402
from species import SPECIES  # noqa: E402

OUT = HERE.parents[2] / "game" / "assets" / "creatures"

if __name__ == "__main__":
    for name in sys.argv[1:] or SPECIES:
        t = time.time()
        m = sculpt.build(SPECIES[name])
        assert m["pieces"] == 1, f"{name} came out in {m['pieces']} pieces"
        rig.write_glb(OUT / f"{name}.glb", name, m["verts"], m["normals"], m["uv"], m["faces"], m["joints"], m["weights"], m["bones"], m["tex"], normal_img=m["normal_map"])
        print(f"{name}: {len(m['faces'])} triangles, {len(m['bones'])} bones, {m['verts'].max(0) - m['verts'].min(0)} m, {time.time() - t:.0f} s", flush=True)
