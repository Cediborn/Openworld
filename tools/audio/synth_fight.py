#!/usr/bin/env python3
"""Synthesizes the fight club's sounds (no recordings) into game/assets/audio/sfx/:

  punch_hit     a solid fist on a body
  punch_heavy   a big shot that lands (uppercut, hard hook)
  kick_hit      a shin thudding into ribs, with a slap
  crowd_cheer   the Pit roaring
  crowd_ooh     the crowd wincing at a hard shot
  fight_bell    the bell that starts and ends a match

Run from the repo root: python3 tools/audio/synth_fight.py   (needs numpy, scipy and ffmpeg)
"""
import numpy as np

from synth_sfx import SR, bandnoise, env, norm, rng, save, t, tone


def thud(d, f0, f1, body):
    """A low pitch drop under a short noise burst: something heavy hitting flesh."""
    x = t(d)
    f = f0 * (f1 / f0) ** (x / d)
    low = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x * body)
    smack = bandnoise(d, 400, 3500) * np.exp(-x * 60)
    return low + 0.6 * smack


def crowd(d, excite):
    """Many voices: band-limited noise with slow swells and some vowel formants."""
    n = int(d * SR)
    x = t(d)
    voices = bandnoise(d, 250, 2200)
    swell = 0.6 + 0.4 * np.sin(2 * np.pi * 0.7 * x + 1.0) * np.sin(2 * np.pi * 1.9 * x)
    form = sum(np.sin(2 * np.pi * f * x + rng.uniform(0, 6)) * rng.uniform(0.02, 0.06) for f in rng.uniform(180, 420, 24))
    out = (voices * swell + form * excite) * env(n, 0.12, d * 0.45)
    return out


def main():
    save("punch_hit", norm(thud(0.22, 140, 60, 22), 0.8))
    save("punch_heavy", norm(thud(0.35, 120, 45, 12) + 0.4 * thud(0.35, 260, 90, 30), 0.9))
    k = thud(0.3, 110, 50, 16)
    k[: int(0.03 * SR)] += bandnoise(0.03, 1500, 6000) * 1.4
    save("kick_hit", norm(k, 0.9))
    save("crowd_cheer", norm(crowd(2.2, 1.0), 0.7))
    o = crowd(1.2, 0.4)
    o += sum(np.sin(2 * np.pi * f * t(1.2) * (1 - 0.15 * t(1.2))) for f in (220, 265, 330)) * 0.08 * env(int(1.2 * SR), 0.05, 0.8)
    save("crowd_ooh", norm(o, 0.6))
    save("fight_bell", norm(tone(1.6, 880, 2.2, (1.0, 0.6, 0.35, 0.2)) + tone(1.6, 1312, 3.0, (0.5,)), 0.8))


if __name__ == "__main__":
    main()
