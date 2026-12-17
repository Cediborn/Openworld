#!/usr/bin/env python3
"""Synthesizes the birds' sounds (no recordings): songbird phrases (four kinds,
so a forest isn't one bird on repeat), a sparrow's chatter for towns, an
eagle's high, falling scream, and wings taking off. Author: Claude (NAMAROTH).

Run from the repo root: python3 tools/audio/synth_birds.py   (needs numpy, scipy, ffmpeg)
"""
import numpy as np
from synth_expansion import SR, bp, lp, noise, place, save, t, rng


def env(d, a, r):
    tt = t(d)
    return np.minimum(1.0, tt / max(a, 1e-4)) * np.exp(-tt * r)


def tone(f, d):
    """A pure whistle following the frequency curve f (Hz per sample)."""
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def note(f0, f1, d, vib=0.0, rate=30.0):
    tt = t(d)
    f = f0 + (f1 - f0) * tt / d + vib * np.sin(2 * np.pi * rate * tt)
    s = tone(f, d) + 0.25 * tone(f * 2.0, d)
    return s * np.sin(np.pi * np.clip(tt / d, 0, 1)) ** 0.6


def song(kind, seed):
    """One phrase of a songbird, 1.5 to 3 s."""
    r = np.random.default_rng(seed)
    out = np.zeros(int(3.2 * SR))
    at = 0.05
    if kind == 0:      # a warbler: quick rising and falling runs
        for k in range(r.integers(7, 12)):
            f0 = r.uniform(3200, 5200)
            place(out, note(f0, f0 * r.uniform(0.75, 1.3), r.uniform(0.05, 0.11), 120, 45), at)
            at += r.uniform(0.07, 0.14)
    elif kind == 1:    # a thrush: clear, repeated phrases
        f0 = r.uniform(2200, 3000)
        for k in range(3):
            for j in range(3):
                place(out, note(f0 * (1 + 0.12 * j), f0 * (1.05 + 0.12 * j), 0.12, 40, 20), at)
                at += 0.15
            at += 0.25
    elif kind == 2:    # a tit: "tea-cher tea-cher"
        for k in range(r.integers(3, 5)):
            place(out, note(5200, 5000, 0.09), at)
            place(out, note(3600, 3300, 0.12), at + 0.11)
            at += 0.34
    else:              # a finch: a descending trill ending in a flourish
        f0 = r.uniform(4500, 5500)
        for k in range(14):
            place(out, note(f0 - k * 90, f0 - k * 90 - 300, 0.035), at)
            at += 0.045
        place(out, note(3000, 4800, 0.2, 200, 60), at + 0.05)
    return bp(out[: int((at + 0.4) * SR)], 1800, 9000) * 0.9


def chatter():
    """Sparrows round the roofs: short dry chirps, several birds."""
    d = 2.5
    out = np.zeros(int(d * SR))
    for k in range(22):
        f0 = rng.uniform(2800, 4200)
        place(out, note(f0, f0 * rng.uniform(0.8, 1.1), rng.uniform(0.03, 0.06)) * rng.uniform(0.3, 1.0), rng.uniform(0, d - 0.1))
    return bp(out, 2000, 8000)


def eagle():
    """A high, thin scream that falls away, then two shorter ones."""
    out = np.zeros(int(2.4 * SR))
    at = 0.0
    for k, (d, hi) in enumerate([(0.9, 2900), (0.45, 2600), (0.4, 2500)]):
        tt = t(d)
        f = hi * (1.0 - 0.35 * (tt / d) ** 1.4) + 60 * np.sin(2 * np.pi * 38 * tt)
        s = tone(f, d) + 0.5 * tone(f * 2, d) + 0.25 * tone(f * 3, d)
        s += 0.35 * bp(noise(d), 1500, 6000)       # the rasp in it
        place(out, s * env(d, 0.04, 2.5 if k == 0 else 5.0), at)
        at += d + 0.12
    return bp(out, 1200, 9000)


def takeoff():
    """A flock lifting off: a burst of small wingbeats."""
    d = 1.2
    out = np.zeros(int(d * SR))
    for k in range(40):
        place(out, bp(noise(0.05), 500, 3000) * env(0.05, 0.005, 60) * rng.uniform(0.3, 1.0), rng.uniform(0, 0.7) ** 1.5)
    return out


if __name__ == "__main__":
    for k in range(4):
        save("sfx", "bird_song_%d" % k, song(k, 100 + k), peak=0.6)
    save("sfx", "bird_chatter", chatter(), peak=0.55)
    save("sfx", "eagle_call", eagle(), peak=0.7)
    save("sfx", "birds_takeoff", takeoff(), peak=0.6)
