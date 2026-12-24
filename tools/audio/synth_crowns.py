#!/usr/bin/env python3
"""Synthesizes the sounds of the Western Crowns' core game (Phase 3): the Stone Hart and its
ring, the Oathless, the blighted beasts and ground, and the four classes' techniques. No
recordings, no downloads. Author: Claude (NAMAROTH).

How: struck things (stone, crystal, steel) are banks of damped tones hit by a burst of noise;
voices are a rough buzz pushed through moving throat resonances; rubble and gravel are clouds
of small knocks. Every sound has its own seed, so rebuilding one never changes another.

Run from the repo root: python3 tools/audio/synth_crowns.py [name ...]   (numpy, scipy, ffmpeg)
"""
import pathlib
import subprocess
import sys
import tempfile
import zlib

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR = 32000
ROOT = pathlib.Path(__file__).resolve().parents[2] / "game" / "assets" / "audio"
rng = np.random.default_rng(1)


def T(d):
    return np.arange(int(d * SR)) / SR


def N(d):
    return rng.standard_normal(int(d * SR))


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [max(lo, 15) / (SR / 2), min(hi / (SR / 2), 0.99)], btype="band", output="sos"), x)


def low(x, hz, order=2):
    return sosfilt(butter(order, min(hz / (SR / 2), 0.99), output="sos"), x)


def high(x, hz, order=2):
    return sosfilt(butter(order, hz / (SR / 2), btype="high", output="sos"), x)


def put(buf, x, at, gain=1.0):
    o = int(at * SR)
    n = min(len(x), len(buf) - o)
    if n > 0:
        buf[o:o + n] += x[:n] * gain


def env(d, attack, release, hold=0.0, curve=2.0):
    """Up in `attack`, held, then down over `release` (all seconds) within d."""
    t = T(d)
    up = np.clip(t / max(attack, 1e-4), 0, 1)
    down = np.clip(1 - (t - attack - hold) / max(release, 1e-4), 0, 1) ** curve
    return np.minimum(up, 1) * down


def struck(d, tones, bright=1.0, hit=0.004):
    """tones: [(hz, seconds to die away, loudness)]: what rings when something is hit."""
    t = T(d)
    out = np.zeros(len(t))
    for hz, life, a in tones:
        if hz < SR * 0.48:
            out += a * np.sin(2 * np.pi * hz * t + rng.uniform(0, 6.28)) * np.exp(-t * 6.9 / life)
    tap = N(d) * np.exp(-t / hit) * bright
    return out + tap * 0.5


def cloud(d, rate, fn, shape=None):
    """Many small knocks at random moments; shape(t 0..1) = how thick and loud it is then."""
    out = np.zeros(int(d * SR))
    for _ in range(int(d * rate)):
        u = rng.uniform(0, 1)
        g = shape(u) if shape else 1.0
        if rng.random() < g ** 0.6:
            put(out, fn(), u * d, g * rng.uniform(0.3, 1.0))
    return out


def pebble(lo=500, hi=3200):
    d = rng.uniform(0.03, 0.10)
    f = np.exp(rng.uniform(np.log(lo), np.log(hi)))
    return struck(d, [(f, d * 0.7, 0.6), (f * 1.73, d * 0.4, 0.3), (f * 2.61, d * 0.25, 0.2)], 0.8, 0.002)


def rock(size=1.0, d=0.5):
    """A block of stone hitting the ground."""
    f = 210 / size
    t = T(d)
    body = low(N(d), 420 / size ** 0.7) * np.exp(-t * 14 / size ** 0.6) * 3.2
    return body + struck(d, [(f, 0.18 * size, 0.9), (f * 1.52, 0.12 * size, 0.5), (f * 2.7, 0.07 * size, 0.35), (f * 4.4, 0.04, 0.25)], 1.2, 0.006)


def shard(base=2400, d=0.5):
    """A splinter of crystal: glassy, high, quickly gone."""
    f = base * rng.uniform(0.75, 1.5)
    return struck(d, [(f, 0.42, 0.5), (f * 1.506, 0.34, 0.36), (f * 2.13, 0.22, 0.3), (f * 2.92, 0.14, 0.22), (f * 3.71, 0.09, 0.15)], 0.5, 0.0012)


def steel(d=0.8, base=640, life=0.5, bright=1.0):
    r = [1, 1.47, 2.09, 2.56, 3.39, 4.08, 5.22, 6.71]
    return struck(d, [(base * k * rng.uniform(0.985, 1.015), life * (1.25 - 0.12 * i), 0.55 / (1 + 0.45 * i)) for i, k in enumerate(r)], bright, 0.0025)


def room(x, seconds=1.4, wet=0.25, dark=2600):
    """The open country answering: a soft tail."""
    n = int(seconds * SR)
    ir = low(rng.standard_normal(n), dark) * np.exp(-np.arange(n) / SR * 6.9 / seconds)
    ir /= np.sqrt((ir ** 2).sum())
    y = np.concatenate([x, np.zeros(n // 2)])
    return y + wet * fftconvolve(y, ir)[:len(y)] * 2.0


def voice(d, pitch, throat, rough=0.3, breath=0.25, sub=0.0):
    """A big animal's voice. pitch(t01) in Hz; throat: [(hz at start, middle, end, width, loudness)]."""
    t = T(d)
    u = t / d
    f = pitch(u) * (1 + 0.012 * np.sin(2 * np.pi * 5.1 * t) + rough * 0.05 * low(N(d), 30) * 6)
    ph = np.cumsum(f) / SR
    saw = 2 * (ph % 1) - 1
    buzz = np.sign(np.sin(2 * np.pi * ph)) * 0.4 + saw
    if sub:
        buzz = buzz + sub * np.sin(np.pi * ph) * 1.6
    buzz *= 1 + rough * low(N(d), 90) * 9
    src = buzz + breath * N(d) * 1.6
    out = np.zeros(len(t))
    hop = 256
    for a, b, c, width, g in throat:
        cur = np.where(u < 0.5, a + (b - a) * u * 2, b + (c - b) * (u - 0.5) * 2)
        y1 = y2 = 0.0
        res = np.zeros(len(t))
        zi = np.zeros(2)
        for i in range(0, len(t), hop):           # one resonance, moved a little at a time
            hz = cur[min(i, len(t) - 1)]
            r = np.exp(-np.pi * width / SR)
            A = [1, -2 * r * np.cos(2 * np.pi * hz / SR), r * r]
            res[i:i + hop], zi = lfilter([1 - r], A, src[i:i + hop], zi=zi)
        out += g * res / (np.sqrt((res ** 2).mean()) + 1e-9)
    return out


def whoosh(d, lo, hi, peak=0.5, body=0.0):
    """Something large going past: noise whose colour rises and falls."""
    t = T(d)
    u = t / d
    g = np.exp(-((u - peak) / 0.22) ** 2)
    x = N(d)
    a, b = band(x, lo, lo * 2.4), band(x, hi * 0.6, hi)
    return (a * (1 - g * 0.5) + b * g) * g + body * np.sin(2 * np.pi * np.cumsum(70 - 25 * u) / SR) * g


def grind(d, rate=26, lo=70, hi=900):
    """Stone dragged on stone: catches and slips."""
    t = T(d)
    wob = np.cumsum(rate * (1 + 0.5 * low(N(d), 3) * 30)) / SR
    slip = np.abs(np.sin(np.pi * wob)) ** 6
    return band(N(d), lo, hi) * (0.25 + slip) + low(N(d), 90) * 1.5


# ---------- The Stone Hart and its ring ----------

def crystal_chip():
    x = np.zeros(int(0.5 * SR))
    put(x, shard(1900, 0.45), 0)
    for _ in range(4):
        put(x, shard(3300, 0.2), rng.uniform(0.01, 0.12), 0.3)
    return x


def crystal_break():
    d = 2.2
    x = np.zeros(int(d * SR))
    put(x, low(N(0.5), 160) * np.exp(-T(0.5) * 9) * 5, 0)
    put(x, high(N(0.25), 1800) * np.exp(-T(0.25) * 22) * 0.9, 0)
    for f in (520, 780, 1130):
        put(x, struck(1.2, [(f, 0.9, 0.5), (f * 1.51, 0.7, 0.35), (f * 2.76, 0.4, 0.25)], 0.3), 0, 0.7)
    x += cloud(d, 46, lambda: shard(2300, 0.5), lambda u: np.exp(-u * 4.2)) * 0.8
    return room(x, 1.2, 0.2, 5200)


def crystal_rain():
    d = 1.8
    x = cloud(d, 40, lambda: shard(3000, 0.4), lambda u: np.sin(np.pi * min(1, u * 1.15)) ** 0.7) * 0.7
    fall = band(N(d), 2500, 9000) * env(d, 0.7, 1.0) * 0.25
    return room(x + fall, 0.9, 0.2, 6000)


def stone_break():
    d = 3.0
    x = np.zeros(int(d * SR))
    put(x, band(N(0.10), 300, 9000) * np.exp(-T(0.10) * 60) * 4.0, 0)
    put(x, band(N(0.14), 200, 6000) * np.exp(-T(0.14) * 40) * 2.6, 0.045)
    put(x, low(N(1.2), 110) * np.exp(-T(1.2) * 4.5) * 9, 0)
    for at, s in ((0.02, 1.5), (0.42, 2.0), (0.66, 1.4), (0.86, 1.7), (1.18, 1.0)):
        put(x, rock(s, 0.8), at, 1.5 if at > 0.1 else 0.8)
    x += cloud(d, 60, lambda: pebble(300, 2600), lambda u: np.exp(-((u - 0.22) / 0.20) ** 2)) * 0.8
    return room(x, 1.7, 0.28, 1800)


def stone_set():
    d = 2.2
    x = np.zeros(int(d * SR))
    put(x, grind(0.5, 30, 90, 700) * env(0.5, 0.35, 0.15) * 0.8, 0)
    put(x, rock(1.9, 0.8), 0.42, 1.5)
    for k, f in enumerate((196, 294, 392, 588)):
        put(x, np.sin(2 * np.pi * f * T(1.7)) * env(1.7, 0.05, 1.6) * 0.5 / (1 + k), 0.45)
    return room(x, 1.4, 0.25, 2600)


def hart_step():
    d = 0.9
    x = np.zeros(int(d * SR))
    t = T(d)
    x += np.sin(2 * np.pi * np.cumsum(62 * np.exp(-t * 7) + 34) / SR) * np.exp(-t * 9) * 2.2
    put(x, rock(1.4, 0.5), 0.0, 0.7)
    x += cloud(d, 40, lambda: pebble(600, 3000), lambda u: np.exp(-u * 7)) * 0.35
    return room(x, 0.9, 0.18, 1500)


def hart_fall():
    d = 2.6
    x = np.zeros(int(d * SR))
    for at, s, g in ((0.0, 1.8, 1.0), (0.20, 2.4, 1.6), (0.52, 1.6, 0.8), (0.80, 1.2, 0.5)):
        put(x, rock(s, 1.0), at, g)
        put(x, low(N(0.9), 85) * np.exp(-T(0.9) * 6) * 5 * g, at)
    put(x, grind(1.2, 22) * env(1.2, 0.05, 1.1) * 0.7, 0.15)
    x += cloud(d, 50, lambda: pebble(300, 2200), lambda u: np.exp(-((u - 0.16) / 0.2) ** 2)) * 0.6
    return room(x, 1.8, 0.3, 1400)


def hart_wake():
    d = 3.4
    x = grind(d, 17, 55, 620) * env(d, 0.8, 1.6, 0.9, 1.4) * 1.3
    x += grind(d, 41, 300, 1500) * env(d, 1.4, 1.2, 0.5) * 0.35
    put(x, rock(1.6, 0.8), 1.05, 0.9)
    put(x, rock(1.2, 0.8), 2.0, 0.7)
    x += cloud(d, 34, lambda: pebble(400, 2600), lambda u: np.sin(np.pi * u) ** 2) * 0.6
    return room(x, 1.6, 0.25, 1700)


def hart_bellow():
    d = 3.6
    p = lambda u: 58 + 66 * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) ** 0.8 - 20 * u
    x = voice(d, p, [(260, 430, 300, 90, 1.0), (620, 980, 700, 130, 0.65), (1500, 2050, 1500, 260, 0.28), (2700, 3100, 2600, 420, 0.12)], 0.55, 0.35, 0.8) * env(d, 0.35, 1.6, 1.5, 1.5)
    x += grind(d, 23, 60, 420) * env(d, 0.4, 2.0, 0.8) * 0.5
    return room(x, 2.6, 0.45, 1900)


def hart_snort():
    d = 0.9
    x = band(N(d), 180, 1900) * (env(d, 0.04, 0.30) + 0.6 * np.roll(env(d, 0.04, 0.28), int(0.34 * SR)))
    x *= 1 + 0.6 * np.sin(2 * np.pi * 27 * T(d))
    return room(x + low(N(d), 120) * env(d, 0.03, 0.4) * 2.0, 0.8, 0.2, 1800)


def hart_paw():
    d = 1.0
    x = np.zeros(int(d * SR))
    for at in (0.0, 0.46):
        put(x, band(N(0.36), 250, 3200) * env(0.36, 0.12, 0.24) * 1.4, at)
        put(x, rock(1.0, 0.3), at + 0.02, 0.5)
    return x + cloud(d, 50, lambda: pebble(700, 3600), lambda u: 0.7) * 0.4


def hart_creak():
    d = 1.1
    t = T(d)
    f = 95 + 60 * (t / d) ** 1.6
    x = np.zeros(len(t))
    ph = 0.0
    for i in np.cumsum(rng.uniform(0.010, 0.022, 90)):
        if i < d - 0.05:
            k = f[int(i * SR)]
            put(x, struck(0.05, [(k * 3.1, 0.03, 0.8), (k * 5.2, 0.02, 0.5)], 0.7, 0.002), i, 0.4 + 0.6 * i / d)
    return room(x + grind(d, 20, 60, 500) * env(d, 0.6, 0.5) * 0.7, 1.0, 0.25, 1700)


def hart_swing():
    return room(whoosh(0.85, 110, 1500, 0.52, 0.8), 0.7, 0.15, 1500)


def hart_hum():
    d = 3.6
    t = T(d)
    x = np.zeros(len(t))
    for k, f in enumerate((98, 147, 196, 246.9, 294)):
        x += np.sin(2 * np.pi * f * t + 0.6 * np.sin(2 * np.pi * (3.1 + k * 0.4) * t)) * env(d, 0.7 + 0.1 * k, 2.2, 0.3, 1.4) / (1 + 0.5 * k)
    return room(x + band(N(d), 300, 900) * env(d, 0.9, 2.2) * 0.10, 1.8, 0.4, 2400)


def hart_free():
    """The gold coming back: a chord that climbs out of the ground, and small bells over it."""
    d = 9.5
    t = T(d)
    x = low(N(d), 70) * env(d, 2.5, 6.5, 0.4) * 2.2
    for k, (f, at) in enumerate(((73.4, 0.0), (110, 0.5), (146.8, 1.1), (220, 1.9), (277.2, 2.7), (329.6, 3.4), (440, 4.1), (554.4, 4.8), (659.3, 5.4))):
        n = d - at
        s = np.zeros(int(n * SR))
        for c in (-0.0028, 0.0, 0.0031):       # three voices never quite together
            s += np.sin(2 * np.pi * f * (1 + c) * T(n) + 0.25 * np.sin(2 * np.pi * 4.7 * T(n) + k)) + 0.3 * np.sin(4 * np.pi * f * (1 + c) * T(n))
        put(x, s * env(n, 1.6, n - 1.7, 0.0, 1.3), at, 0.42 / (1 + 0.16 * k))
    scale = [880, 987.8, 1108.7, 1318.5, 1480, 1760, 2217.5]
    for i in range(26):
        f = scale[rng.integers(len(scale))]
        put(x, np.sin(2 * np.pi * f * T(1.6)) * np.exp(-T(1.6) * 3.4) + 0.3 * np.sin(2 * np.pi * f * 2.76 * T(1.6)) * np.exp(-T(1.6) * 7), rng.uniform(2.6, 7.4), rng.uniform(0.05, 0.17))
    return room(x, 2.6, 0.5, 4200)


def shard_strain():
    d = 2.75
    t = T(d)
    u = t / d
    pull = np.maximum(np.exp(-((u - 0.30) / 0.14) ** 2), 1.25 * np.exp(-((u - 0.82) / 0.13) ** 2))
    x = grind(d, 34, 200, 1700) * pull * 0.9
    f = 330 + 210 * u + 120 * pull
    x += np.sin(2 * np.pi * np.cumsum(f) / SR + 2.0 * np.sin(2 * np.pi * 31 * t)) * pull * 0.5
    x += np.sin(2 * np.pi * np.cumsum(f * 2.52) / SR) * pull * 0.25
    return room(x, 1.2, 0.3, 3000)


def shard_out():
    d = 2.6
    x = np.zeros(int(d * SR))
    put(x, high(N(0.12), 900) * np.exp(-T(0.12) * 45) * 3, 0)
    put(x, low(N(1.4), 75) * np.exp(-T(1.4) * 3.6) * 8, 0.01)
    put(x, crystal_break()[:int(1.9 * SR)] * 0.25, 0.03)
    air = band(N(d), 400, 5200) * env(d, 0.02, 2.2) * np.linspace(1, 0.2, int(d * SR)) * 0.6
    fall = np.sin(2 * np.pi * np.cumsum(900 * np.exp(-T(d) * 1.8) + 60) / SR) * env(d, 0.01, 2.0) * 0.5
    return room(x + air + fall, 2.2, 0.4, 3600)


# ---------- The Oathless ----------

def _plates(d, n, spread, base=(420, 1500), life=0.16, shape=None):
    out = np.zeros(int(d * SR))
    for _ in range(n):
        u = rng.uniform(0, 1) ** spread
        f = np.exp(rng.uniform(np.log(base[0]), np.log(base[1])))
        put(out, steel(0.5, f, life * rng.uniform(0.6, 1.6), 0.8), u * d, (shape(u) if shape else 1.0) * rng.uniform(0.25, 1.0))
    return out


def oathless_wake():
    d = 1.9
    x = _plates(d, 26, 0.8, (500, 1900), 0.10, lambda u: np.sin(np.pi * u) ** 1.4) * 0.55
    t = T(d)
    breath = band(N(d), 260, 1500) * env(d, 0.9, 0.7, 0.1) * 1.1        # drawn in, by nobody
    hum = np.sin(2 * np.pi * np.cumsum(70 + 80 * (t / d) ** 2) / SR + 1.2 * np.sin(2 * np.pi * 9 * t)) * env(d, 1.2, 0.6) * 0.8
    return room(x + breath + hum, 1.4, 0.35, 2400)


def oathless_step():
    d = 0.42
    x = np.zeros(int(d * SR))
    put(x, low(N(0.2), 260) * np.exp(-T(0.2) * 26) * 2.4, 0)
    put(x, _plates(0.16, 5, 1.0, (700, 2300), 0.06), 0.012, 0.55)
    put(x, _plates(0.12, 3, 1.0, (900, 2600), 0.05), 0.17, 0.25)
    return x


def oathless_open():
    d = 1.4
    x = np.zeros(int(d * SR))
    put(x, steel(1.2, 310, 0.75, 1.6), 0, 1.3)
    put(x, low(N(0.4), 300) * np.exp(-T(0.4) * 14) * 2.6, 0)
    put(x, _plates(0.8, 12, 0.8, (520, 1800), 0.12, lambda u: 1 - u), 0.10, 0.6)
    return room(x, 1.0, 0.25, 3000)


def oathless_fall():
    d = 2.7
    x = np.zeros(int(d * SR))
    t = T(d)
    sigh = band(N(d), 300, 2400) * env(d, 0.05, 1.8) * np.linspace(1, 0.3, len(t)) * 0.8
    x += sigh
    for at, f, g in ((0.32, 260, 1.0), (0.46, 380, 0.8), (0.60, 210, 1.2), (0.78, 520, 0.6), (0.98, 340, 0.7), (1.22, 700, 0.4)):
        put(x, steel(1.0, f, 0.42, 1.5), at, g)
        put(x, low(N(0.3), 240) * np.exp(-T(0.3) * 18) * 2.2 * g, at)
    put(x, _plates(1.5, 22, 0.9, (600, 2300), 0.10, lambda u: (1 - u) ** 1.3), 0.4, 0.5)
    ring = steel(0.9, 1250, 0.5, 0.6)          # the helm, rolling to a stop
    for i, at in enumerate((1.45, 1.66, 1.83, 1.97, 2.08, 2.17, 2.24)):
        put(x, ring[:int(0.2 * SR)], at, 0.30 * 0.8 ** i)
    return room(x, 1.3, 0.28, 2800)


def oathless_tell():
    d = 1.0
    t = T(d)
    u = t / d
    f = 140 + 260 * u ** 2
    x = (np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.6 * np.sin(2 * np.pi * np.cumsum(f * 1.498) / SR)) * env(d, 0.7, 0.3) * (1 + 0.5 * np.sin(2 * np.pi * 13 * t))
    return room(x + band(N(d), 700, 3600) * u ** 2 * env(d, 0.75, 0.25) * 0.7, 1.0, 0.35, 3000)


# ---------- The blight and its beasts ----------

def blight_hum():
    d = 9.0
    t = T(d)
    x = np.zeros(len(t))
    for k, f in enumerate((55, 58.3, 82.4, 110.7, 164.0)):
        x += np.sin(2 * np.pi * f * t + 1.8 * np.sin(2 * np.pi * (0.11 + 0.07 * k) * t + k)) * (0.75 + 0.25 * np.sin(2 * np.pi * (0.22 + 0.09 * k) * t + 2 * k)) / (1 + 0.4 * k)
    glass = np.zeros(len(t))
    for _ in range(20):
        f = rng.choice([1244, 1318, 1760, 1865, 2489]) * rng.uniform(0.99, 1.01)
        n = rng.uniform(1.2, 2.2)
        put(glass, np.sin(2 * np.pi * f * T(n)) * np.sin(np.pi * T(n) / n) ** 2, rng.uniform(0, d - n), rng.uniform(0.03, 0.09))
    x = x + glass * 1.6 + band(N(d), 120, 420) * 0.12
    n = int(1.4 * SR)
    w = np.linspace(0, 1, n)
    y = x[:-n].copy()
    y[:n] = x[:n] * np.sqrt(w) + x[-n:] * np.sqrt(1 - w)
    return y


def blight_pulse():
    d = 1.5
    t = T(d)
    x = np.sin(2 * np.pi * np.cumsum(95 * np.exp(-t * 5) + 38) / SR) * np.exp(-t * 3.6) * 2.2
    x += band(N(d), 500, 4200) * np.exp(-((t - 0.16) / 0.14) ** 2) * 0.8
    for f in (622, 740, 932):
        x += np.sin(2 * np.pi * f * t) * np.exp(-t * 5) * 0.18
    return room(x, 1.3, 0.35, 2800)


def blight_howl():
    d = 3.0
    p = lambda u: 300 + 240 * np.sin(np.pi * np.clip(u * 1.25, 0, 1)) ** 0.7 - 120 * u ** 3
    x = voice(d, p, [(560, 820, 520, 120, 1.0), (1150, 1500, 1100, 170, 0.5), (2600, 2900, 2500, 380, 0.16)], 0.35, 0.18, 0.5) * env(d, 0.3, 1.5, 1.1, 1.6)
    y = voice(d, lambda u: p(u) * 0.749, [(520, 760, 500, 140, 0.8), (1100, 1380, 1000, 200, 0.4)], 0.6, 0.2) * env(d, 0.6, 1.5, 0.7, 1.6)
    return room(x + 0.55 * y, 2.6, 0.5, 2600)     # (two throats, and only one wolf)


def blight_snarl():
    d = 1.1
    x = voice(d, lambda u: 105 + 45 * np.sin(np.pi * u), [(420, 560, 450, 160, 1.0), (1300, 1750, 1300, 260, 0.6), (2900, 3300, 2700, 500, 0.3)], 1.0, 0.5, 0.6) * env(d, 0.08, 0.7, 0.3)
    return room(x * (1 + 0.7 * np.sin(2 * np.pi * 29 * T(d))), 0.7, 0.2, 2800)


def stag_groan():
    d = 1.8
    x = voice(d, lambda u: 92 - 22 * u + 14 * np.sin(np.pi * u), [(330, 420, 310, 100, 1.0), (820, 960, 760, 150, 0.5), (2100, 2300, 1900, 320, 0.15)], 0.6, 0.4, 0.5) * env(d, 0.2, 1.1, 0.4)
    return room(x, 1.6, 0.35, 2100)


def stag_bellow():
    d = 2.5
    x = voice(d, lambda u: 95 + 95 * np.sin(np.pi * np.clip(u * 1.2, 0, 1)) - 25 * u, [(380, 620, 400, 100, 1.0), (900, 1280, 900, 160, 0.65), (2200, 2700, 2100, 340, 0.25)], 0.5, 0.3, 0.6) * env(d, 0.18, 1.2, 1.0, 1.5)
    return room(x, 2.0, 0.4, 2400)


def thornback_roar():
    d = 1.6
    x = voice(d, lambda u: 78 + 50 * np.sin(np.pi * u) ** 0.6, [(300, 520, 330, 130, 1.0), (980, 1350, 900, 220, 0.6), (2500, 2900, 2300, 480, 0.25)], 1.0, 0.45, 0.9) * env(d, 0.07, 1.0, 0.4)
    x = x * (1 + 0.6 * np.sin(2 * np.pi * 22 * T(d)))
    return room(x + cloud(d, 26, lambda: shard(2600, 0.2), lambda u: np.sin(np.pi * u)) * 0.35, 1.0, 0.25, 2600)


# ---------- The hero's own: bow, snare, techniques, the forge ----------

def bow_draw():
    d = 0.95
    t = T(d)
    u = t / d
    x = np.zeros(len(t))
    at = 0.03
    while at < d - 0.1:
        put(x, struck(0.05, [(520 + 420 * at, 0.03, 0.7), (1240 + 600 * at, 0.02, 0.4)], 0.5, 0.0015), at, 0.35 + 0.65 * at / d)
        at += rng.uniform(0.018, 0.045)
    return x + band(N(d), 900, 3600) * env(d, 0.35, 0.5) * 0.12 + np.sin(2 * np.pi * np.cumsum(118 + 70 * u) / SR) * env(d, 0.6, 0.3) * 0.12


def pickup():
    d = 0.4
    x = np.zeros(int(d * SR))
    put(x, band(N(0.12), 900, 5200) * env(0.12, 0.03, 0.09), 0)
    put(x, struck(0.15, [(880, 0.06, 0.6), (1420, 0.05, 0.4)], 0.6, 0.002), 0.09, 0.8)
    return x


def snare_set():
    d = 0.6
    x = np.zeros(int(d * SR))
    put(x, steel(0.3, 720, 0.10, 0.9), 0, 0.7)
    put(x, low(N(0.2), 400) * np.exp(-T(0.2) * 22) * 1.6, 0.01)
    for i in range(4):
        put(x, steel(0.12, 1500 + 160 * i, 0.04, 0.7), 0.16 + 0.055 * i, 0.4)
    return x


def snare_snap():
    d = 0.9
    x = np.zeros(int(d * SR))
    put(x, steel(0.8, 480, 0.34, 2.4), 0.0, 1.5)
    put(x, band(N(0.06), 1500, 9000) * np.exp(-T(0.06) * 70) * 3, 0)
    put(x, low(N(0.3), 220) * np.exp(-T(0.3) * 16) * 3, 0.004)
    for i in range(6):
        put(x, steel(0.12, 1700, 0.05, 0.5), 0.10 + 0.05 * i, 0.3 * 0.8 ** i)
    return room(x, 0.7, 0.18, 3200)


def shield_bash():
    d = 0.9
    x = np.zeros(int(d * SR))
    put(x, whoosh(0.22, 180, 1600, 0.7), 0, 0.7)
    put(x, low(N(0.5), 170) * np.exp(-T(0.5) * 11) * 5, 0.15)
    put(x, steel(0.7, 260, 0.30, 1.5), 0.15, 1.1)
    put(x, struck(0.2, [(190, 0.10, 1.2), (330, 0.07, 0.8)], 1.0, 0.004), 0.15, 1.2)
    return room(x, 0.7, 0.18, 2200)


def quake():
    d = 1.9
    x = np.zeros(int(d * SR))
    t = T(d)
    x += np.sin(2 * np.pi * np.cumsum(80 * np.exp(-t * 5) + 30) / SR) * np.exp(-t * 3.2) * 3
    put(x, band(N(0.12), 200, 5000) * np.exp(-T(0.12) * 40) * 2.4, 0)
    put(x, rock(2.0, 0.9), 0.0, 1.3)
    x += cloud(d, 60, lambda: pebble(350, 2600), lambda u: np.exp(-((u - 0.14) / 0.17) ** 2)) * 0.6
    return room(x, 1.4, 0.25, 1600)


def flash_cut():
    d = 1.3
    t = T(d)
    x = whoosh(d, 600, 7000, 0.13) * 1.1
    for k, f in enumerate((1860, 2790, 3724, 5600)):
        x += np.sin(2 * np.pi * f * t * (1 + 0.01 * np.exp(-t * 8))) * np.exp(-t * (3.4 + k)) * np.clip(t / 0.05, 0, 1) * 0.30 / (1 + 0.6 * k)
    return room(x, 1.2, 0.3, 5600)


def rising_fist():
    d = 0.9
    x = np.zeros(int(d * SR))
    put(x, whoosh(0.32, 160, 2200, 0.6, 0.4), 0, 0.9)
    put(x, low(N(0.4), 210) * np.exp(-T(0.4) * 13) * 4.5, 0.20)
    put(x, struck(0.15, [(150, 0.08, 1.3), (246, 0.05, 0.8)], 1.6, 0.005), 0.20, 1.2)
    return room(x, 0.6, 0.15, 2000)


def crescent():
    d = 0.9
    x = whoosh(d, 320, 5200, 0.34) * 1.2
    t = T(d)
    x += np.sin(2 * np.pi * np.cumsum(1500 - 900 * t / d) / SR) * np.exp(-((t - 0.3) / 0.16) ** 2) * 0.22
    return room(x, 0.9, 0.25, 4200)


def forged():
    """The last blow of the hammer, and the metal answering that it is done."""
    d = 2.0
    x = np.zeros(int(d * SR))
    for at, g in ((0.0, 0.8), (0.34, 1.1)):
        put(x, steel(1.2, 940, 0.55, 1.8), at, g)
        put(x, low(N(0.2), 260) * np.exp(-T(0.2) * 24) * 1.8, at)
    for k, f in enumerate((587.3, 880, 1174.7)):
        put(x, np.sin(2 * np.pi * f * T(1.4)) * env(1.4, 0.03, 1.3) * 0.30 / (1 + 0.4 * k), 0.50 + 0.07 * k)
    return room(x, 1.2, 0.28, 4600)


def skill_learned():
    d = 2.2
    x = np.zeros(int(d * SR))
    put(x, whoosh(0.7, 300, 3800, 0.7) * 0.5, 0)
    for k, f in enumerate((293.7, 440, 587.3, 740, 880)):
        n = 1.7 - 0.09 * k
        put(x, (np.sin(2 * np.pi * f * T(n)) + 0.35 * np.sin(4 * np.pi * f * T(n))) * env(n, 0.02, n - 0.05, 0, 2.2) / (1 + 0.25 * k), 0.30 + 0.09 * k, 0.6)
    return room(x, 1.8, 0.4, 4400)


# name -> (function, folder, loudness)
SOUNDS = {n: (globals()[n], "sfx", 0.85) for n in (
    "crystal_chip crystal_break crystal_rain stone_break stone_set hart_step hart_fall hart_wake hart_bellow hart_snort hart_paw hart_creak hart_swing hart_hum hart_free "
    "shard_strain shard_out oathless_wake oathless_step oathless_open oathless_fall oathless_tell blight_hum blight_pulse bow_draw pickup snare_set snare_snap shield_bash quake "
    "flash_cut rising_fist crescent forged skill_learned").split()}
SOUNDS.update({n: (globals()[n], "creatures", 0.85) for n in "blight_howl blight_snarl stag_groan stag_bellow thornback_roar".split()})


def save(folder, name, x, peak):
    x = x - x.mean()
    if name != "blight_hum":        # no clicks at either end
        n = int(0.004 * SR)
        x[:n] *= np.linspace(0, 1, n)
        n = int(0.06 * SR)
        x[-n:] *= np.linspace(1, 0, n)
    x = np.tanh(x / (np.percentile(np.abs(x), 99.7) + 1e-9) * 0.9)       # the loudest corners rounded, not clipped
    x = x / (np.abs(x).max() + 1e-9) * peak
    out = ROOT / folder / (name + ".ogg")
    with tempfile.NamedTemporaryFile(suffix=".wav") as f:
        wavfile.write(f.name, SR, (x * 32767).astype(np.int16))
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f.name, "-c:a", "libvorbis", "-q:a", "4", str(out)], check=True)
    return out


if __name__ == "__main__":
    for name in sys.argv[1:] or SOUNDS:
        fn, folder, peak = SOUNDS[name]
        rng = np.random.default_rng(zlib.crc32(name.encode()))
        x = fn()
        out = save(folder, name, x, peak)
        print("%-16s %.1f s, %d KB" % (name, len(x) / SR, out.stat().st_size // 1024))
