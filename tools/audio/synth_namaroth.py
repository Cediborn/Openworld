#!/usr/bin/env python3
"""Synthesizes NAMAROTH's sound mark (no recordings).

sfx/ (game/assets/audio/sfx):
  oath   the five stones close round the light: a deep stone blow and the light
         catching, then three horn notes, one for each syllable (NAM-uh-roth),
         the last held over a low drone. Scripts/opening.gd times the logo to it:
         blow at 0 s, the notes at 0.9, 1.45 and 1.75 s.

Run from the repo root: python3 tools/audio/synth_namaroth.py  (needs numpy, scipy, ffmpeg)
"""
import numpy as np

from synth_expansion import SR, bp, lp, noise, place, save, t


def horn(freq, d, attack=0.06, release=0.5):
    """A breathy old horn: harmonics that open after the attack, slightly unsteady."""
    tt = t(d)
    env = np.clip(tt / attack, 0, 1) ** 0.8 * np.clip((d - tt) / release, 0, 1) ** 1.4
    vib = 1 + 0.0035 * np.sin(2 * np.pi * 4.6 * tt) * np.clip(tt / 0.7, 0, 1)
    ph = 2 * np.pi * np.cumsum(freq * vib) / SR
    open_ = 0.45 + 0.55 * np.clip(tt / (attack * 4), 0, 1)
    x = sum(np.sin(ph * k + k * 0.7) * np.exp(-(k - 1) * 0.52) * open_ ** (k - 1) for k in range(1, 11))
    x += sum(np.sin(ph * k * 1.004) * 0.35 * np.exp(-(k - 1) * 0.6) for k in range(1, 6))
    return (x + bp(noise(d), freq * 2, freq * 6) * 0.05) * env


def room(x, d=1.9, wet=0.34, seed=5):
    """A stone hall."""
    n = int(d * SR)
    r = np.random.default_rng(seed).standard_normal(n) * np.exp(-np.arange(n) / SR * 3.3)
    r = lp(r, 2600)
    m = 1 << int(np.ceil(np.log2(len(x) + n)))
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(r, m), m)[: len(x)]
    return x + y / (np.abs(y).max() + 1e-9) * np.abs(x).max() * wet


def oath():
    d = 6.6
    buf = np.zeros(int(d * SR))
    # Five stones meeting as one blow.
    bt = t(1.8)
    boom = np.sin(2 * np.pi * (46 * bt + 26 * (1 - np.exp(-bt * 16)) / 16)) * np.exp(-bt * 2.9) * 1.25
    crack = bp(noise(1.8), 180, 1500) * np.exp(-bt * 26) * 0.9 + lp(noise(1.8), 260) * np.exp(-bt * 7) * 1.1
    place(buf, boom + crack, 0.0)
    for at, g in ((0.035, 0.4), (0.06, 0.3), (0.11, 0.2)):
        place(buf, bp(noise(0.25), 400, 2600) * np.exp(-t(0.25) * 48) * g, at)
    # The light catches: a rising breath with a faint high ring.
    lt = t(1.6)
    place(buf, bp(noise(1.6), 900, 5200) * np.sin(np.pi * np.clip(lt / 1.5, 0, 1)) ** 3 * 0.10, 0.05)
    ring = sum(np.sin(2 * np.pi * f * lt) * np.exp(-lt * k) * a for f, k, a in ((1174.7, 2.2, 0.05), (1760.0, 2.8, 0.035), (2349.3, 3.6, 0.02)))
    place(buf, ring * np.clip(lt / 0.15, 0, 1), 0.08)
    # NAM - uh - roth: D, E flat, up to A and held.
    place(buf, horn(146.83, 0.75, 0.05, 0.25) * 0.36, 0.90)
    place(buf, horn(155.56, 0.45, 0.04, 0.18) * 0.28, 1.45)
    place(buf, horn(220.00, 4.4, 0.07, 2.6) * 0.40, 1.75)
    place(buf, horn(146.83, 4.4, 0.25, 2.8) * 0.20, 1.80)
    dt = t(5.0)
    drone = (np.sin(2 * np.pi * 73.42 * dt) + 0.5 * np.sin(2 * np.pi * 73.9 * dt) + 0.3 * np.sin(2 * np.pi * 110.0 * dt))
    place(buf, drone * np.clip(dt / 1.2, 0, 1) * np.clip((5.0 - dt) / 2.8, 0, 1) * 0.22, 0.9)
    return np.tanh(room(buf) * 0.9)


if __name__ == "__main__":
    save("sfx", "oath", oath(), q=5, peak=0.85)
