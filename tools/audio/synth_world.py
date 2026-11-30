#!/usr/bin/env python3
"""Synthesizes the world expansion's sounds (no recordings) into game/assets/audio/sfx/:

  siege_horn    a long war horn from the walls (the siege begins, a wave comes)
  war_drum      three heavy drum beats
  arrow_loose   a bowstring's snap and the arrow's hiss
  arrow_hit     an arrow thudding home
  gate_hit      something heavy slamming into the barred gate
  rubble        stone giving way (the breach)
  cast          a fishing line whipping out, the float plopping in
  bite          the float jerking under
  reel          the reel's ratchet
  oar           an oar stroke through water
  firework      a rocket's whistle and the bang
  tankard       mugs knocked together (the tavern)
  hammer        a smith's hammer on hot iron
  target_hit    an arrow into a straw target

Run from the repo root: python3 tools/audio/synth_world.py   (needs numpy, scipy and ffmpeg)
"""
import numpy as np

from synth_sfx import SR, bandnoise, env, norm, rng, save, t, tone


def brass(d, f, vib=4.0):
    """A horn: odd-heavy harmonics, slow swell, a little vibrato."""
    x = t(d)
    ph = 2 * np.pi * np.cumsum(f * (1 + 0.006 * np.sin(2 * np.pi * vib * x))) / SR
    s = sum(np.sin(ph * k) / (k ** 1.1) for k in range(1, 9))
    return s * env(len(x), d * 0.25, d * 0.3) * (0.7 + 0.3 * np.minimum(x / (d * 0.5), 1.0))


def drum(d, f0, body=8.0):
    x = t(d)
    f = f0 * (0.6 + 0.4 * np.exp(-x * 20))
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x * body) + 0.25 * bandnoise(d, 80, 900) * np.exp(-x * 30)


def pad(x, d):
    out = np.zeros(int(d * SR))
    out[:len(x)] += x[:len(out)]
    return out


def at(total, parts):
    out = np.zeros(int(total * SR))
    for start, x in parts:
        i = int(start * SR)
        n = min(len(x), len(out) - i)
        out[i:i + n] += x[:n]
    return out


def main():
    save("siege_horn", norm(brass(2.4, 110) + 0.5 * brass(2.4, 165), 0.8))
    save("war_drum", norm(at(1.6, [(0.0, drum(0.6, 70)), (0.45, drum(0.6, 70)), (0.9, drum(0.7, 62, 6))]), 0.9))
    snap = np.sin(2 * np.pi * 180 * t(0.08)) * np.exp(-t(0.08) * 60)
    hiss = bandnoise(0.35, 2000, 7000) * env(int(0.35 * SR), 0.02, 0.25) * 0.4
    save("arrow_loose", norm(at(0.4, [(0.0, snap), (0.02, hiss)]), 0.7))
    save("arrow_hit", norm(drum(0.18, 220, 40) + 0.4 * bandnoise(0.18, 1500, 5000) * np.exp(-t(0.18) * 50), 0.7))
    save("target_hit", norm(drum(0.2, 160, 35) + 0.5 * bandnoise(0.2, 300, 2500) * np.exp(-t(0.2) * 25), 0.7))
    boom = drum(0.9, 55, 5) + 0.5 * bandnoise(0.9, 60, 1200) * np.exp(-t(0.9) * 6)
    creak = np.sin(2 * np.pi * np.cumsum(90 + 30 * np.sin(2 * np.pi * 3 * t(0.6))) / SR) * env(int(0.6 * SR), 0.1, 0.3) * 0.2
    save("gate_hit", norm(at(1.2, [(0.0, boom), (0.35, creak)]), 0.9))
    rocks = sum(drum(0.3, rng.uniform(60, 160), rng.uniform(15, 30)) * 0.5 for _ in range(1))
    parts = [(rng.uniform(0, 1.2), drum(0.35, rng.uniform(50, 170), rng.uniform(12, 30)) * rng.uniform(0.3, 0.8)) for _ in range(14)]
    save("rubble", norm(at(1.8, parts + [(0.0, bandnoise(1.8, 80, 2000) * env(int(1.8 * SR), 0.05, 1.2) * 0.5), (0.0, rocks)]), 0.9))
    whip = bandnoise(0.3, 1500, 6000) * env(int(0.3 * SR), 0.05, 0.2) * 0.6
    plop = np.sin(2 * np.pi * np.cumsum(500 * np.exp(-t(0.15) * 18) + 200) / SR) * np.exp(-t(0.15) * 25)
    save("cast", norm(at(0.9, [(0.0, whip), (0.55, plop), (0.56, bandnoise(0.25, 300, 3000) * np.exp(-t(0.25) * 18) * 0.4)]), 0.7))
    save("bite", norm(at(0.5, [(0.0, plop * 0.8), (0.12, plop * 0.6), (0.0, bandnoise(0.4, 400, 3500) * np.exp(-t(0.4) * 10) * 0.5)]), 0.7))
    clicks = [(k * 0.045, bandnoise(0.02, 2500, 8000) * np.exp(-t(0.02) * 300)) for k in range(14)]
    save("reel", norm(at(0.7, clicks), 0.5))
    stroke = bandnoise(0.8, 200, 2500) * env(int(0.8 * SR), 0.15, 0.5) * (0.5 + 0.5 * np.sin(2 * np.pi * 1.2 * t(0.8)))
    save("oar", norm(stroke + 0.3 * np.sin(2 * np.pi * 70 * t(0.8)) * env(int(0.8 * SR), 0.1, 0.4), 0.6))
    rise = np.sin(2 * np.pi * np.cumsum(np.linspace(900, 2400, int(1.0 * SR))) / SR) * env(int(1.0 * SR), 0.05, 0.1) * 0.25
    bang = bandnoise(1.6, 40, 4000) * np.exp(-t(1.6) * 4) + drum(1.6, 45, 3)
    crackle = [(1.2 + rng.uniform(0, 1.0), bandnoise(0.03, 2000, 9000) * np.exp(-t(0.03) * 200) * 0.3) for _ in range(30)]
    save("firework", norm(at(2.8, [(0.0, rise), (1.0, bang)] + crackle), 0.85))
    clink = sum(tone(0.5, f, 9, (1.0, 0.5, 0.3)) for f in (1250, 1630, 2210)) / 3
    save("tankard", norm(at(0.8, [(0.0, drum(0.25, 140, 25)), (0.01, clink)]), 0.7))
    ring = sum(tone(0.9, f, 5, (1.0, 0.4)) for f in (820, 1340, 2050)) / 3
    save("hammer", norm(at(1.0, [(0.0, drum(0.2, 200, 40) * 0.6), (0.0, ring)]), 0.8))


if __name__ == "__main__":
    main()
