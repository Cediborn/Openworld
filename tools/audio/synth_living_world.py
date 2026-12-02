#!/usr/bin/env python3
"""Synthesizes the Living World expansion's sounds (no recordings). Author: Claude (Openworld).

sfx/:
  spill        ale slopping out of a mug onto the boards
  swim_stroke  an arm pulling through water
  dive         going under: a plunge and bubbles
  gasp         surfacing for air
  sword_heavy  a heavy two-handed whoosh
  sword_quick  a light, fast whoosh
  finisher     a heavy blow landing (thud and ring)
  chicken      a startled hen
  goat         a goat's bleat
  dog_bark     two barks
  lute         a short street-performer phrase
  gull         a seagull's cry
  wingbeat     something huge passing overhead: slow, deep wingbeats
  alarm_bell   a hand bell rung in alarm
  heartbeat    a slow, low heartbeat (the Blood Moon)
ambience/ (seamless loops):
  slide_dirt   sliding on gravel and scree
  slide_snow   sliding on snow
  underwater   muffled, pressured hum with slow bubbles

Run from the repo root: python3 tools/audio/synth_living_world.py  (needs numpy, scipy, ffmpeg)
"""
import numpy as np

from synth_expansion import SR, bp, loopable, lp, noise, place, save, t

rng = np.random.default_rng(5150)


def env(d, attack, decay):
    tt = t(d)
    return np.minimum(1.0, tt / max(attack, 1e-4)) * np.exp(-tt * decay)


def bubble(f0, dur=0.06):
    tt = t(dur)
    f = f0 * (1.0 + tt / dur * 0.7)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt * 50)


def spill():
    d = 1.1
    x = bp(noise(d), 400, 3500) * env(d, 0.05, 3.5) * 0.6
    for _ in range(30):
        place(x, bubble(rng.uniform(600, 1600), 0.05) * rng.uniform(0.2, 0.6), rng.uniform(0.0, 0.5))
    # the drips hitting the floor
    for k in range(6):
        place(x, bp(noise(0.03), 1500, 6000) * np.exp(-t(0.03) * 150) * 0.5, 0.55 + k * 0.08 + rng.uniform(0, 0.03))
    return x


def swim_stroke():
    d = 0.7
    x = bp(noise(d), 250, 2200) * env(d, 0.18, 5.0)
    for _ in range(8):
        place(x, bubble(rng.uniform(300, 900), 0.07) * 0.3, rng.uniform(0.1, 0.5))
    return x


def dive():
    d = 1.6
    x = lp(noise(d), 900) * env(d, 0.01, 4.0) * 1.2
    for _ in range(40):
        place(x, bubble(rng.uniform(200, 800), 0.08) * rng.uniform(0.2, 0.5), rng.uniform(0.15, 1.3))
    return x


def gasp():
    d = 0.6
    x = bp(noise(d), 700, 4500) * env(d, 0.12, 6.0)
    return x


def whoosh(d, lo, hi, swell):
    tt = t(d)
    f_env = np.sin(np.pi * np.clip(tt / d, 0, 1)) ** swell
    x = bp(noise(d), lo, hi) * f_env
    return x


def finisher():
    d = 1.2
    x = lp(noise(0.5), 260) * env(0.5, 0.002, 9.0) * 2.0
    out = np.zeros(int(d * SR))
    place(out, x, 0.0)
    ring = np.sin(2 * np.pi * 1320 * t(1.0)) * np.exp(-t(1.0) * 6) * 0.3 + np.sin(2 * np.pi * 2210 * t(1.0)) * np.exp(-t(1.0) * 9) * 0.15
    place(out, ring, 0.01)
    return out


def chicken():
    d = 1.0
    out = np.zeros(int(d * SR))
    for k, (at, f) in enumerate([(0.0, 900), (0.16, 1000), (0.3, 1400)]):
        dd = 0.12 if k < 2 else 0.35
        tt = t(dd)
        fm = f * (1 + 0.25 * np.sin(2 * np.pi * 38 * tt))
        s = np.sign(np.sin(2 * np.pi * np.cumsum(fm) / SR)) * 0.3 + np.sin(2 * np.pi * np.cumsum(fm) / SR)
        place(out, bp(s, 500, 4000) * env(dd, 0.01, 8 if k < 2 else 4), at)
    return out


def goat():
    d = 1.0
    tt = t(d)
    f = 420 * (1 + 0.08 * np.sin(2 * np.pi * 9 * tt))   # the bleat's wobble
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.6 * np.sin(4 * np.pi * np.cumsum(f) / SR) + 0.3 * np.sin(6 * np.pi * np.cumsum(f) / SR)
    s = s * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 9 * tt)))
    return bp(s, 300, 3000) * env(d, 0.05, 2.0)


def dog_bark():
    d = 0.9
    out = np.zeros(int(d * SR))
    for at in (0.0, 0.32):
        dd = 0.16
        tt = t(dd)
        f = 520 * np.exp(-tt * 6)
        s = np.sin(2 * np.pi * np.cumsum(f) / SR) + bp(noise(dd), 400, 2500) * 0.6
        place(out, s * env(dd, 0.005, 18), at)
    return out


def pluck(f, d):
    # Karplus-Strong string
    n = int(SR / f)
    buf = rng.uniform(-1, 1, n)
    out = np.zeros(int(d * SR))
    for i in range(len(out)):
        out[i] = buf[i % n]
        buf[i % n] = 0.5 * (buf[i % n] + buf[(i + 1) % n]) * 0.996
    return out


def lute():
    notes = [392, 440, 494, 587, 494, 440, 392, 330, 392, 440, 392]
    d = 3.4
    out = np.zeros(int(d * SR))
    for k, f in enumerate(notes):
        place(out, pluck(f, 0.9) * 0.6, k * 0.26)
        if k % 4 == 0:
            place(out, pluck(f / 2, 1.2) * 0.4, k * 0.26)
    return out


def gull():
    d = 1.4
    out = np.zeros(int(d * SR))
    for k in range(3):
        dd = 0.32
        tt = t(dd)
        f = 1500 + 900 * np.sin(np.pi * tt / dd)
        s = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.4 * np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR))
        place(out, bp(s, 800, 5000) * env(dd, 0.02, 5), k * 0.4)
    return out


def wingbeat():
    d = 6.0
    out = lp(noise(d), 120) * 0.3
    for k in range(7):
        beat = lp(noise(0.9), 180) * np.sin(np.pi * np.clip(t(0.9) / 0.9, 0, 1)) ** 2 * 2.2
        place(out, beat, 0.2 + k * 0.8)
    # a low, distant cry at the end
    tt = t(1.6)
    cry = np.sin(2 * np.pi * np.cumsum(140 + 30 * np.sin(2 * np.pi * 1.5 * tt)) / SR) * env(1.6, 0.2, 1.8) * 0.7
    place(out, cry, 3.9)
    return out * np.minimum(1.0, t(d) / 1.5) * np.minimum(1.0, (d - t(d)) / 1.0)


def alarm_bell():
    d = 3.0
    out = np.zeros(int(d * SR))
    for k in range(8):
        dd = 0.8
        tt = t(dd)
        s = np.sin(2 * np.pi * 1180 * tt) + 0.5 * np.sin(2 * np.pi * 2740 * tt) + 0.3 * np.sin(2 * np.pi * 3950 * tt)
        place(out, s * env(dd, 0.002, 5), k * 0.3)
    return out


def heartbeat():
    d = 2.4
    out = np.zeros(int(d * SR))
    for at in (0.0, 0.28, 1.2, 1.48):
        dd = 0.25
        place(out, np.sin(2 * np.pi * 48 * t(dd)) * env(dd, 0.01, 18), at)
    return out


def slide(d, lo, hi, grit):
    x = bp(noise(d), lo, hi) * 0.6 + lp(noise(d), 300) * 0.4
    for _ in range(int(d * grit)):
        L = rng.uniform(0.003, 0.02)
        place(x, bp(noise(L), 1500, 7000) * np.exp(-t(L) * 300) * rng.uniform(0.2, 0.8), rng.uniform(0, d - 0.05))
    swell = 0.85 + 0.15 * np.sin(2 * np.pi * t(d) * 0.7)
    return loopable(x * swell, 0.6)


def underwater(d=12.0):
    x = lp(noise(d), 180) * 0.8 + lp(noise(d), 60) * 0.6
    for _ in range(int(d * 3)):
        place(x, bubble(rng.uniform(200, 600), 0.12) * rng.uniform(0.1, 0.3), rng.uniform(0, d - 0.2))
    return loopable(x, 1.0)


if __name__ == "__main__":
    save("sfx", "spill", spill())
    save("sfx", "swim_stroke", swim_stroke(), peak=0.6)
    save("sfx", "dive", dive())
    save("sfx", "gasp", gasp(), peak=0.6)
    save("sfx", "sword_heavy", whoosh(0.7, 120, 1400, 1.5))
    save("sfx", "sword_quick", whoosh(0.32, 600, 5200, 2.5), peak=0.7)
    save("sfx", "finisher", finisher())
    save("sfx", "chicken", chicken(), peak=0.7)
    save("sfx", "goat", goat(), peak=0.7)
    save("sfx", "dog_bark", dog_bark(), peak=0.7)
    save("sfx", "lute", lute(), peak=0.7)
    save("sfx", "gull", gull(), peak=0.6)
    save("sfx", "wingbeat", wingbeat())
    save("sfx", "alarm_bell", alarm_bell(), peak=0.7)
    save("sfx", "heartbeat", heartbeat())
    save("ambience", "slide_dirt", slide(6.0, 300, 3500, 60))
    save("ambience", "slide_snow", slide(6.0, 1200, 7000, 15))
    save("ambience", "underwater", underwater())
