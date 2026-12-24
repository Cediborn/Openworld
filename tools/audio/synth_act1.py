#!/usr/bin/env python3
"""Synthesizes the sounds of Act 1, the Western Crowns (no recordings).

sfx/ (game/assets/audio/sfx):
  knock   someone small hammering on your front door before breakfast.

Run from the repo root: python3 tools/audio/synth_act1.py [name ...]  (needs numpy, scipy, ffmpeg)
"""
import sys

import numpy as np

from synth_expansion import SR, bp, lp, noise, place, save, t


def knock():
    """Two urgent bursts of a small fist on a plank door."""
    d = 1.9
    buf = np.zeros(int(d * SR))
    rng = np.random.default_rng(7)
    for at in (0.02, 0.17, 0.31, 0.44, 0.92, 1.05, 1.18, 1.30, 1.42):
        bt = t(0.3)
        g = rng.uniform(0.75, 1.0)
        f = rng.uniform(148, 172)
        plank = (np.sin(2 * np.pi * f * bt) * np.exp(-bt * 34) + 0.55 * np.sin(2 * np.pi * f * 2.31 * bt) * np.exp(-bt * 52)
                 + 0.3 * np.sin(2 * np.pi * f * 4.1 * bt) * np.exp(-bt * 90))
        slap = bp(noise(0.3), 700, 3200) * np.exp(-bt * 150) * 0.5 + lp(noise(0.3), 240) * np.exp(-bt * 40) * 0.8
        place(buf, (plank + slap) * g, at)
    return buf


SOUNDS = {"knock": (knock, 0.8)}

if __name__ == "__main__":
    for name in sys.argv[1:] or SOUNDS:
        fn, level = SOUNDS[name]
        x = fn()
        save("sfx", name, x, peak=level)
        print("wrote", name)
