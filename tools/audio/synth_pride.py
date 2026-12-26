#!/usr/bin/env python3
"""Synthesizes the sounds of Act 3 (Phase 5): gold, and what it does to whoever it is laid on; Osei's rifle, the wolf, the
boy's strike, three hundred paper tags, and the powers of Pride. No recordings, no downloads. Author: Claude (NAMAROTH).
Building blocks: synth_crowns.py, synth_oath.py, synth_honour.py.

Gold in this act is never a nice sound. It is a coin that goes on ringing: high, two notes a hair apart, and under it
somebody holding their breath.

Run from the repo root: python3 tools/audio/synth_pride.py [name ...]   (numpy, scipy, ffmpeg)
"""
import sys
import zlib

import numpy as np

import synth_crowns as S
import synth_honour as H
from synth_crowns import N, SR, T, band, cloud, env, high, low, pebble, put, rock, room, save, steel, struck, voice, whoosh
from synth_oath import bell, swell


def coin(f, d=0.9, life=0.7, g=1.0):
    """A coin on stone: two close high partials that beat."""
    t = T(d)
    x = np.zeros(len(t))
    for k, a, q in ((1.0, 1.0, 1.0), (1.007, 0.9, 1.0), (2.31, 0.5, 0.6), (3.87, 0.28, 0.4), (5.6, 0.12, 0.25)):
        x += a * np.sin(2 * np.pi * f * k * t + S.rng.uniform(0, 6.28)) * np.exp(-t * 6.9 / (life * q))
    x += high(N(d), 4500) * np.exp(-t * 180) * 0.8
    return x * g * 0.4


def ring(fs, d, rise):
    """The coin, going on: it swells instead of dying."""
    t = T(d)
    u = t / d
    x = np.zeros(len(t))
    for i, f in enumerate(fs):
        x += (np.sin(2 * np.pi * f * t) + np.sin(2 * np.pi * f * 1.006 * t)) * 0.5 / (1 + 0.5 * i) * np.clip(u * (1.6 - 0.12 * i), 0, 1) ** rise
    return x * np.clip((1 - u) / 0.18, 0, 1)


# ---------- Gold ----------

def gold_rise():
    d = 3.0
    x = ring((523.3, 784.0, 1046.5, 1568.0, 2093.0), d, 1.7) * 0.55
    t = T(d)
    u = t / d
    x += low(N(d), 180) * np.sin(np.pi * u) ** 1.2 * 2.0
    x += cloud(d, 34, lambda: coin(S.rng.uniform(1900, 5200), 0.4, 0.25, 0.7), lambda v: np.clip(v * 1.3, 0, 1) ** 1.5) * 0.35
    x += voice(d, lambda v: 118 + 0 * v, [(420, 380, 330, 120, 1.0), (900, 860, 800, 160, 0.4)], 0.15, 0.9, 0.0) * np.sin(np.pi * u) * 0.16
    return room(x, 2.0, 0.34, 6200)


def gold_crack():
    d = 1.0
    x = np.zeros(int(d * SR))
    put(x, struck(0.2, [(1900, 0.06, 0.9), (3100, 0.04, 0.6), (4700, 0.02, 0.4)], 1.6, 0.002), 0.0, 1.0)
    for i in range(7):
        put(x, coin(S.rng.uniform(1500, 4200), 0.5, 0.3), S.rng.uniform(0.01, 0.28), 0.5 * 0.86 ** i)
    x += cloud(d, 60, lambda: pebble(1800, 7000), lambda v: np.exp(-v * 7)) * 0.5
    return room(x, 0.8, 0.20, 6400)


def clang_gold():
    """A blade on it, for nothing."""
    d = 1.5
    x = np.zeros(int(d * SR))
    put(x, struck(0.16, [(420, 0.10, 1.0), (980, 0.06, 0.7)], 1.3, 0.002), 0.0, 0.9)
    put(x, coin(1318.5, 1.4, 1.5), 0.0, 1.0)
    put(x, coin(1975.5, 1.2, 1.0), 0.004, 0.6)
    put(x, high(N(0.12), 2500) * np.exp(-T(0.12) * 45), 0.0, 0.7)
    return room(x, 1.2, 0.26, 6400)


def plate_falls():
    """A piece of it comes off, and rings on the stones, and is only brass."""
    d = 2.6
    x = np.zeros(int(d * SR))
    put(x, gold_crack()[: int(0.5 * SR)], 0.0, 1.0)
    at, gap, g = 0.42, 0.30, 1.0
    while gap > 0.018 and at < 2.2:
        n = struck(0.4, [(S.rng.uniform(560, 640), 0.22, 1.0), (1420, 0.12, 0.7), (2310, 0.08, 0.5), (3600, 0.05, 0.3)], 1.0, 0.003)
        put(x, n, at, g)
        at += gap
        gap *= 0.80
        g *= 0.88
    return room(x, 1.1, 0.24, 5600)


def gold_tell():
    d = 0.9
    x = np.zeros(int(d * SR))
    put(x, ring((784.0, 1174.7, 1568.0), 0.8, 2.2), 0.0, 0.7)
    put(x, coin(2349.3, 0.7, 0.6), 0.02, 0.5)
    return room(x, 0.7, 0.2, 6200)


def grasp():
    """Everything loose, coming."""
    d = 4.4
    t = T(d)
    u = t / d
    pull = band(N(d), 90, 900) * np.sin(np.pi * np.clip(u * 1.04, 0, 1)) ** 0.8 * (1 + 0.5 * np.sin(2 * np.pi * (5 + 7 * u) * t)) * 1.5
    x = pull + ring((392.0, 523.3, 784.0), d, 1.3) * 0.28
    x += cloud(d, 46, lambda: coin(S.rng.uniform(1700, 5600), 0.35, 0.2, 0.8), lambda v: np.clip(v * 4, 0, 1) * np.clip((1 - v) * 4, 0, 1)) * 0.5
    x += low(N(d), 70) * np.sin(np.pi * u) * 2.4
    return room(x, 1.4, 0.26, 5200)


def cage_shut():
    d = 1.6
    x = np.zeros(int(d * SR))
    for i in range(12):
        put(x, struck(0.3, [(300 + 34 * i, 0.12, 1.0), (1010 + 60 * i, 0.08, 0.6)], 1.0, 0.002), 0.012 * i, 0.5)
    put(x, struck(0.6, [(196, 0.4, 1.2), (523, 0.3, 0.7), (1318, 0.2, 0.4)], 1.4, 0.004), 0.17, 1.3)
    put(x, coin(1046.5, 1.2, 1.1), 0.18, 0.7)
    return room(x, 1.2, 0.28, 5200)


def fire_burst():
    d = 1.9
    t = T(d)
    u = t / d
    x = low(N(d), 420) * np.exp(-u * 5) * 3.4 + band(N(d), 300, 2600) * np.exp(-u * 3.2) * (0.6 + np.abs(low(N(d), 14)) * 9)
    x += cloud(d, 60, lambda: pebble(700, 5200), lambda v: np.exp(-v * 4)) * 0.7
    put(x, struck(0.5, [(230, 0.2, 1.0), (610, 0.12, 0.7), (1330, 0.1, 0.4)], 1.2, 0.004), 0.0, 1.0)
    return room(x, 1.1, 0.22, 4200)


def tags_fall():
    """Three hundred small papers let go of three hundred threads. Then somebody coughs, and there are people."""
    d = 6.4
    leaf = lambda: band(N(0.09), 1400, 6400) * np.sin(np.pi * T(0.09) / 0.09) ** 2 * S.rng.uniform(0.4, 1.0)
    x = cloud(d, 150, leaf, lambda v: np.exp(-((v - 0.16) / 0.13) ** 2)) * 1.0
    x += cloud(d, 60, lambda: coin(S.rng.uniform(2600, 6200), 0.25, 0.12, 0.5), lambda v: np.exp(-((v - 0.20) / 0.12) ** 2)) * 0.22
    put(x, ring((1046.5, 784.0, 523.3), 1.6, 0.4)[::-1] * 0.3, 0.1)
    for i in range(46):                    # breath, and voices that don't know yet what they are saying
        n = S.rng.uniform(0.25, 0.7)
        f0 = S.rng.choice([S.rng.uniform(95, 150), S.rng.uniform(170, 260)])
        a, b = S.rng.uniform(380, 760), S.rng.uniform(900, 1900)
        v = voice(n, lambda u, f0=f0: f0 * (1 + 0.12 * np.sin(np.pi * u)), [(a, a * S.rng.uniform(0.8, 1.3), a, 130, 1.0), (b, b * S.rng.uniform(0.8, 1.2), b, 200, 0.5)], 0.2, 0.5, 0.0)
        at = 1.7 + 4.0 * S.rng.beta(1.4, 1.2)
        put(x, v * env(n, 0.05, n * 0.3, n * 0.4), min(at, d - n), S.rng.uniform(0.05, 0.17))
    for at, g in ((1.55, 0.5), (2.35, 0.7)):                     # a sneeze
        put(x, band(N(0.16), 1100, 6000) * np.exp(-T(0.16) * 20), at, g)
    return room(x, 2.4, 0.36, 4400)


# ---------- The powers of Pride ----------

def avarice():
    d = 2.2
    x = np.zeros(int(d * SR))
    for i, f in enumerate((523.3, 659.3, 784.0, 1046.5)):
        put(x, coin(f * 2, 1.4, 1.1), 0.10 * i, 0.7)
    x += ring((261.6, 392.0, 523.3), d, 0.9) * 0.45
    put(x, bell(261.6, 1.9, 1.6, 0.02, 0.5), 0.30, 0.6)
    x += cloud(d, 50, lambda: coin(S.rng.uniform(1800, 5000), 0.3, 0.2, 0.7), lambda v: np.exp(-((v - 0.35) / 0.2) ** 2)) * 0.3
    return room(x, 1.5, 0.28, 6000)


def dominion():
    """A fist on the ground, and the ground pays."""
    d = 2.8
    x = np.zeros(int(d * SR))
    put(x, low(N(1.6), 95) * np.exp(-T(1.6) * 4.0) * 5.0, 0.0)
    put(x, rock(1.5, 0.7), 0.0, 0.9)
    put(x, H.temple(130.8, 2.6, 2.4, 0.5), 0.02, 0.8)
    t = T(1.2)
    u = t / 1.2
    put(x, np.sin(2 * np.pi * np.cumsum(500 + 2600 * u) / SR) * np.sin(np.pi * u) ** 1.5 * 0.16 + band(N(1.2), 900, 7000) * np.sin(np.pi * u) ** 2 * 0.5, 0.06)
    for i in range(16):
        put(x, coin(S.rng.uniform(1400, 4600), 0.6, 0.4), 0.08 + 0.035 * i, 0.32)
    return room(x, 1.8, 0.30, 5600)


# ---------- The twins ----------

def rifle_shot():
    """Oathpiercer: a long barrel in open country."""
    d = 2.6
    x = np.zeros(int(d * SR))
    put(x, high(N(0.03), 1800) * np.exp(-T(0.03) * 120) * 6.0, 0.0)
    put(x, band(N(0.35), 180, 5200) * np.exp(-T(0.35) * 22) * 4.2, 0.0)
    put(x, low(N(0.6), 120) * np.exp(-T(0.6) * 10) * 5.0, 0.0)
    t = T(2.4)
    put(x, band(N(2.4), 120, 1300) * np.exp(-t * 2.4) * (0.5 + np.abs(low(N(2.4), 5)) * 22) * 0.55, 0.12)          # the dunes give it back
    put(x, struck(0.09, [(1500, 0.03, 0.6), (2700, 0.02, 0.4)], 1.0, 0.002), 0.85, 0.22)      # the lever
    return room(x, 1.8, 0.24, 3400)


def rifle_soul():
    """The bullet that is not a bullet."""
    d = 3.2
    x = np.zeros(int(d * SR))
    put(x, rifle_shot()[: int(1.6 * SR)], 0.0, 0.8)
    t = T(2.4)
    u = t / 2.4
    put(x, np.sin(2 * np.pi * np.cumsum(1400 * np.exp(-u * 2.2) + 180) / SR) * np.exp(-u * 3.4) * 0.5, 0.02)
    put(x, swell((220.0, 329.6, 440.0, 659.3), 2.4, 0.4) * np.exp(-u * 2.0), 0.06, 0.8)
    return room(x, 2.2, 0.36, 4200)


def wolf_shift():
    """Cloth, then breath, then something with four feet shakes itself."""
    d = 1.5
    x = np.zeros(int(d * SR))
    put(x, whoosh(0.5, 200, 2600, 0.6), 0.0, 1.0)
    p = lambda u: 92 + 40 * np.sin(np.pi * u)
    put(x, voice(0.8, p, [(420, 620, 460, 150, 1.0), (1100, 1500, 1200, 260, 0.6)], 1.4, 0.7, 0.6) * env(0.8, 0.08, 0.35, 0.35), 0.22, 0.9)
    t = T(0.55)
    put(x, band(N(0.55), 700, 3600) * (0.5 + 0.5 * np.sin(2 * np.pi * 11 * t)) ** 2 * np.sin(np.pi * t / 0.55), 0.85, 0.55)
    return room(x, 0.9, 0.2, 3600)


def wolf_bite():
    d = 0.8
    x = np.zeros(int(d * SR))
    p = lambda u: 128 - 30 * u
    put(x, voice(0.42, p, [(600, 820, 520, 200, 1.0), (1500, 1800, 1300, 320, 0.6)], 1.7, 0.7, 0.6) * env(0.42, 0.02, 0.2, 0.18), 0.0, 1.0)
    put(x, struck(0.08, [(720, 0.03, 1.0), (1650, 0.02, 0.7)], 1.6, 0.002), 0.20, 1.1)
    return room(x, 0.5, 0.16, 3600)


# ---------- The boy ----------

def boy_strike():
    """Something is done very quickly by somebody who isn't cross."""
    d = 2.6
    x = np.zeros(int(d * SR))
    b = H.temple(233.1, 0.5, 1.4, 0.0)[::-1] * np.clip((0.5 - T(0.5)) / 0.01, 0, 1)
    put(x, b, 0.0, 0.6)
    put(x, high(N(0.06), 1500) * np.exp(-T(0.06) * 70) * 5.0, 0.50)
    put(x, whoosh(0.18, 900, 9000, 0.3), 0.46, 1.4)
    put(x, low(N(1.4), 75) * np.exp(-T(1.4) * 4) * 5.0, 0.50)
    t = T(1.9)
    put(x, (np.sin(2 * np.pi * 61.7 * t) + 0.6 * np.sin(2 * np.pi * 65.4 * t)) * np.exp(-t * 1.9) * 0.6, 0.52)
    return room(x, 2.0, 0.34, 2400)


def boy_goes():
    """The place lets go of him."""
    d = 4.0
    t = T(d)
    u = t / d
    x = np.sin(2 * np.pi * np.cumsum(70 + 900 * u ** 3) / SR) * np.clip(u * 1.5, 0, 1) ** 2 * np.clip((0.70 - u) / 0.01, 0, 1) * 0.4
    x += band(N(d), 200, 3200) * np.clip(u * 1.45, 0, 1) ** 3 * np.clip((0.70 - u) / 0.01, 0, 1) * 1.2
    put(x, low(N(1.1), 80) * np.exp(-T(1.1) * 5) * 5.0, 0.70 * d)
    laugh = lambda k: voice(0.13, lambda v: (340 - 18 * k) * (1 + 0.1 * np.sin(np.pi * v)), [(700, 800, 700, 160, 1.0), (1700, 1900, 1700, 260, 0.6)], 0.15, 0.6, 0.0) * env(0.13, 0.02, 0.05, 0.05)
    for k in range(4):
        put(x, laugh(k), 0.72 * d + 0.16 * k, 0.22)
    return room(x, 2.6, 0.42, 3000)


# ---------- Small things ----------

def wings():
    d = 1.4
    x = np.zeros(int(d * SR))
    at = 0.0
    for i in range(13):
        n = 0.06
        put(x, low(N(n), 1900) * np.sin(np.pi * T(n) / n) ** 2 * 2.4 + band(N(n), 2500, 7000) * np.sin(np.pi * T(n) / n) ** 4 * 0.4, at, 0.96 ** i)
        at += 0.072 + 0.003 * i
    for k, f in enumerate((4200, 4700, 4400)):
        t = T(0.07)
        put(x, np.sin(2 * np.pi * np.cumsum(f + 900 * np.sin(np.pi * t / 0.07)) / SR) * np.sin(np.pi * t / 0.07) ** 2, 0.55 + 0.13 * k, 0.35)
    return room(x, 0.6, 0.14, 6000)


SOUNDS = {n: (globals()[n], "sfx", 0.85) for n in (
    "gold_rise gold_crack clang_gold plate_falls gold_tell grasp cage_shut fire_burst tags_fall avarice dominion rifle_shot rifle_soul wolf_shift wolf_bite "
    "boy_strike boy_goes wings").split()}

if __name__ == "__main__":
    for name in sys.argv[1:] or SOUNDS:
        fn, folder, peak = SOUNDS[name]
        S.rng = np.random.default_rng(zlib.crc32(name.encode()))
        x = fn()
        out = save(folder, name, x, peak)
        print("%-16s %.1f s, %d KB" % (name, len(x) / SR, out.stat().st_size // 1024))
