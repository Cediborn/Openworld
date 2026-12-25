#!/usr/bin/env python3
"""Synthesizes the sounds of Act 1's second half (Phase 4): the powers of the First Oath, Elara's
healing, Lord Odran's orders, his soldiers, the roll of the Last Muster, and the falcon. No
recordings, no downloads. Author: Claude (NAMAROTH). Building blocks: synth_crowns.py.

The Oath is always the same five bells (D A d f# a): the powers ring them up, Odran's stone rings
them low and a little flat.

Run from the repo root: python3 tools/audio/synth_oath.py [name ...]   (numpy, scipy, ffmpeg)
"""
import sys
import zlib

import numpy as np

import synth_crowns as S
from synth_crowns import N, SR, T, band, cloud, env, high, low, pebble, put, rock, room, save, shard, steel, struck, whoosh

FIVE = (293.7, 440.0, 587.3, 740.0, 880.0)


def bell(f, d, life=1.6, soft=0.012, bright=0.4):
    """A bell of light rather than bronze: slow to speak, long to go."""
    t = T(d)
    a = np.clip(t / soft, 0, 1)
    out = np.zeros(len(t))
    for k, g, q in ((1, 1.0, 1.0), (2.0, 0.42 * bright * 2, 0.7), (2.76, 0.20 * bright * 2, 0.45), (5.4, 0.08 * bright * 2, 0.22)):
        if f * k < SR * 0.45:
            out += g * np.sin(2 * np.pi * f * k * t * (1 + 0.0004 * np.sin(2 * np.pi * 4.2 * t))) * np.exp(-t * 4.6 / (life * q))
    return out * a


def swell(freqs, d, up, detune=0.004):
    """Voices holding a chord with no words: many slightly different tones breathing in together."""
    t = T(d)
    out = np.zeros(len(t))
    for f in freqs:
        for k in (-1.5, -0.6, 0.4, 1.4):
            p = S.rng.uniform(0, 6.28)
            v = 1 + 0.0025 * np.sin(2 * np.pi * S.rng.uniform(4.2, 5.6) * t + p)
            ph = 2 * np.pi * np.cumsum(f * (1 + detune * k) * v) / SR + p
            out += np.sin(ph) + 0.35 * np.sin(2 * ph) + 0.12 * np.sin(3 * ph)
    return out / len(freqs) / 4 * np.minimum(np.clip(t / up, 0, 1) ** 1.6, np.clip((d - t) / (d - up), 0, 1) ** 1.8)


# ---------- The powers ----------

def oath_guard():
    d = 2.4
    x = np.zeros(int(d * SR))
    put(x, whoosh(0.45, 200, 3000, 0.75), 0, 0.5)
    put(x, low(N(0.5), 150) * np.exp(-T(0.5) * 9) * 3.2, 0.12)
    for k, f in enumerate(FIVE):
        put(x, bell(f, 2.0 - 0.06 * k, 1.7), 0.12 + 0.028 * k, 0.62 / (1 + 0.18 * k))
    put(x, swell((146.8, 293.7, 440), 2.1, 0.3), 0.12, 0.55)
    return room(x, 1.8, 0.35, 4600)


def oath_turn():
    d = 0.9
    x = np.zeros(int(d * SR))
    f = S.rng.choice([587.3, 740, 880])
    put(x, bell(f, 0.8, 0.8, 0.002, 0.9), 0, 0.9)
    put(x, bell(f * 1.5, 0.6, 0.5, 0.002, 0.9), 0.004, 0.45)
    put(x, low(N(0.25), 240) * np.exp(-T(0.25) * 20) * 3.4, 0)
    put(x, steel(0.4, 1500, 0.18, 1.2), 0, 0.25)
    return room(x, 0.9, 0.28, 5200)


def oath_bind():
    d = 2.3
    x = np.zeros(int(d * SR))
    put(x, low(N(0.8), 120) * np.exp(-T(0.8) * 6) * 5.5, 0.0)
    put(x, struck(0.4, [(120, 0.25, 1.4), (190, 0.16, 0.8)], 1.6, 0.006), 0.0, 1.3)
    for k, f in enumerate((146.8, 220, 293.7, 440)):
        put(x, bell(f, 1.9, 1.6, 0.004, 0.5), 0.02 + 0.015 * k, 0.75 / (1 + 0.2 * k))
    x += cloud(d, 26, lambda: pebble(500, 2600), lambda u: np.exp(-((u - 0.16) / 0.12) ** 2)) * 0.5
    for i in range(7):                         # and the links closing, one after another, outwards
        put(x, steel(0.22, 980 + 90 * i, 0.09, 1.4), 0.10 + 0.058 * i, 0.55 * 0.9 ** i)
    return room(x, 1.8, 0.3, 3600)


def oath_edict():
    d = 3.6
    x = np.zeros(int(d * SR))
    put(x, whoosh(0.7, 140, 1800, 0.85), 0, 0.5)
    put(x, low(N(0.9), 130) * np.exp(-T(0.9) * 5) * 4.0, 0.36)
    for k, f in enumerate((73.4, 146.8) + FIVE):
        put(x, bell(f, 2.9, 2.6, 0.02), 0.36 + 0.02 * k, 0.7 / (1 + 0.14 * k))
    put(x, swell((146.8, 220, 293.7, 370, 440), 3.2, 0.8), 0.3, 1.0)
    return room(x, 2.4, 0.42, 4200)


def oath_break():
    """Something that had hold of you, letting go."""
    d = 1.6
    x = np.zeros(int(d * SR))
    for i in range(5):
        put(x, steel(0.35, S.rng.uniform(700, 1700), 0.16, 2.2), 0.0 + 0.016 * i, 0.8)
    put(x, struck(0.2, [(260, 0.08, 1.2), (410, 0.05, 0.9)], 2.4, 0.004), 0, 1.4)
    for i in range(9):
        put(x, steel(0.12, S.rng.uniform(1500, 3400), 0.05, 1.0), S.rng.uniform(0.10, 0.7), 0.25)
    put(x, bell(587.3, 1.2, 1.0), 0.03, 0.5)
    return room(x, 1.1, 0.26, 4800)


# ---------- Elara ----------

def mercy():
    d = 3.2
    x = np.zeros(int(d * SR))
    leaves = band(N(d), 1800, 7000) * (0.2 + np.abs(low(N(d), 7)) * 14) * env(d, 0.7, 2.2, 0.1)
    x += leaves * 0.10
    for i, f in enumerate((587.3, 740, 880, 1174.7, 987.8, 1480)):
        put(x, bell(f, 2.0, 1.1, 0.006, 0.25), 0.10 + 0.13 * i + S.rng.uniform(-0.02, 0.02), 0.34)
    put(x, swell((293.7, 440, 587.3), 2.9, 0.9), 0.1, 0.55)
    return room(x, 1.8, 0.38, 5200)


def purify():
    d = 1.6
    x = np.zeros(int(d * SR))
    put(x, band(N(0.9), 1200, 5200) * env(0.9, 0.35, 0.5) * 0.5, 0)
    for i, f in enumerate((880, 1174.7, 1760)):
        put(x, bell(f, 1.3, 0.8, 0.004, 0.2), 0.16 + 0.09 * i, 0.42)
    return room(x, 1.2, 0.34, 6000)


def last_breath():
    """One heartbeat, nothing, and then the next one after all."""
    d = 3.0
    x = np.zeros(int(d * SR))
    for at, g in ((0.0, 0.7), (0.18, 0.5), (1.02, 1.0), (1.20, 0.7)):
        t = T(0.3)
        put(x, np.sin(2 * np.pi * np.cumsum(62 * np.exp(-t * 6) + 36) / SR) * np.exp(-t * 13) * 3, at, g)
    put(x, swell((293.7, 440, 587.3, 740), 1.9, 0.35), 0.98, 1.1)
    for i, f in enumerate((587.3, 880, 1174.7)):
        put(x, bell(f, 1.7, 1.3, 0.006), 1.0 + 0.07 * i, 0.5)
    return room(x, 1.8, 0.4, 5200)


# ---------- Lord Odran ----------

def decree():
    """An order given over the heads of forty people: a horn, far down, and iron answering."""
    d = 2.6
    x = np.zeros(int(d * SR))
    t = T(2.0)
    for f, g in ((110, 1.0), (164.8, 0.6)):
        ph = 2 * np.pi * np.cumsum(f * (1 + 0.02 * np.exp(-t * 9) + 0.003 * np.sin(2 * np.pi * 5 * t))) / SR
        put(x, sum(np.sin(ph * k) / k ** 0.9 for k in range(1, 9)) * env(2.0, 0.09, 1.3, 0.55) * 0.35 * g, 0.05)
    put(x, low(N(0.6), 130) * np.exp(-T(0.6) * 7) * 4.5, 0.05)
    for i in range(6):
        put(x, steel(0.5, S.rng.uniform(380, 900), 0.22, 1.5), 0.62 + S.rng.uniform(0, 0.10), 0.35)
    return room(x, 1.8, 0.34, 2600)


def iron_will():
    d = 2.2
    x = np.zeros(int(d * SR))
    put(x, steel(1.6, 212, 1.4, 1.8), 0, 1.3)
    put(x, steel(1.2, 636, 0.7, 0.8), 0.01, 0.4)
    for k, f in enumerate((142, 213, 284)):    # the five bells, low, and a little flat
        put(x, bell(f, 2.0, 1.9, 0.05, 0.6), 0.04, 0.55 / (1 + 0.2 * k))
    return room(x, 1.5, 0.3, 2400)


def binding_order():
    """A hoop of iron drawn shut on the ground."""
    d = 2.0
    x = np.zeros(int(d * SR))
    t = T(0.85)
    drag = band(N(0.85), 700, 3600) * (0.4 + np.abs(np.sin(2 * np.pi * np.cumsum(16 + 40 * t) / SR)) ** 4) * np.clip(t / 0.5, 0, 1) ** 1.5
    put(x, drag, 0, 0.55)
    put(x, np.sin(2 * np.pi * np.cumsum(180 + 420 * (t / 0.85) ** 2) / SR) * np.clip(t / 0.85, 0, 1) ** 2 * 0.5, 0)
    put(x, steel(1.0, 310, 0.6, 2.6), 0.86, 1.6)
    put(x, low(N(0.4), 190) * np.exp(-T(0.4) * 12) * 5, 0.86)
    put(x, bell(277, 1.0, 1.0, 0.004, 0.8), 0.87, 0.7)
    return room(x, 1.2, 0.26, 2800)


def stone_dark():
    """The Law going quiet in his gauntlet."""
    d = 1.8
    x = np.zeros(int(d * SR))
    t = T(1.3)
    for k, f in enumerate((587.3, 440, 293.7)):
        ph = 2 * np.pi * np.cumsum(f * (1 - 0.45 * (t / 1.3) ** 1.4)) / SR
        put(x, np.sin(ph) * np.exp(-t * 2.6), 0.0, 0.5)
    for _ in range(9):
        put(x, shard(1700, 0.3), S.rng.uniform(0, 0.35), 0.4)
    put(x, low(N(0.3), 260) * np.exp(-T(0.3) * 15) * 3, 0)
    return room(x, 1.3, 0.3, 3000)


# ---------- His soldiers, and the forty ----------

def sword_drop():
    """A sword thrown down, and the man after it."""
    d = 1.5
    x = np.zeros(int(d * SR))
    at = 0.0
    for i, g in enumerate((1.0, 0.62, 0.36, 0.2, 0.12)):
        put(x, steel(0.5, 860 * S.rng.uniform(0.92, 1.1), 0.28, 1.8), at, g)
        put(x, struck(0.1, [(340, 0.04, 0.8)], 1.2, 0.003), at, g)
        at += 0.17 * 0.7 ** i
    put(x, low(N(0.3), 200) * np.exp(-T(0.3) * 14) * 3.2, 0.52)
    put(x, cloud(0.3, 40, lambda: pebble(500, 2200), None), 0.52, 0.35)
    return room(x, 0.8, 0.18, 3400)


def sword_draw():
    """Steel out of leather and past the iron at its mouth."""
    d = 0.9
    x = np.zeros(int(d * SR))
    t = T(0.34)
    put(x, band(N(0.34), 2200, 8200) * np.clip(t / 0.2, 0, 1) ** 1.6 * np.clip((0.34 - t) / 0.05, 0, 1) * (0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(90 + 240 * t) / SR)), 0, 0.55)
    put(x, low(band(N(0.3), 400, 1600), 1400) * env(0.3, 0.05, 0.2) * 0.7, 0)
    put(x, steel(0.6, 1240, 0.30, 0.7), 0.31, 0.55)
    return room(x, 0.7, 0.16, 5200)


def body_fall():
    """A man in mail going down on grass."""
    d = 1.3
    x = np.zeros(int(d * SR))
    for at, g in ((0.0, 0.7), (0.20, 1.0), (0.42, 0.45)):
        put(x, low(N(0.3), 170) * np.exp(-T(0.3) * 15) * 4.0, at, g)
        put(x, cloud(0.3, 60, lambda: struck(0.09, [(S.rng.uniform(1500, 4200), 0.03, 0.4)], 0.4, 0.001), lambda u: 1 - u), at, 0.4 * g)
        put(x, band(N(0.25), 600, 3000) * env(0.25, 0.02, 0.2) * 0.5, at, g)
    return room(x, 0.7, 0.15, 3000)


def _hoof(g):
    out = struck(0.16, [(S.rng.uniform(92, 128), 0.07, 1.5), (S.rng.uniform(230, 340), 0.04, 0.6)], 1.3, 0.004)
    return out * g


def riders_near():
    """Four horses coming up a hill path at a trot, a bit jingling, and pulling up."""
    d = 4.6
    x = np.zeros(int(d * SR))
    for k in range(4):
        at = 0.08 * k + S.rng.uniform(0, 0.1)
        beat = S.rng.uniform(0.29, 0.33)
        while at < 3.9:
            g = 0.25 + 0.75 * min(1.0, at / 2.6) ** 1.5
            for o in (0.0, 0.055):
                put(x, _hoof(g * S.rng.uniform(0.7, 1.0)), at + o)
            if S.rng.random() < 0.5:
                put(x, struck(0.12, [(S.rng.uniform(2600, 4800), 0.05, 0.25)], 0.3, 0.001), at + 0.03, 0.5 * g)
            at += beat * (1.0 if at < 2.7 else 1.0 + 0.8 * (at - 2.7))
    return room(x, 1.4, 0.28, 2600)


def soldier_horn():
    """A short brass horn with a dent in it: one long note and one below."""
    d = 3.0
    x = np.zeros(int(d * SR))
    for f, at, n in ((330.0, 0.0, 1.0), (247.0, 0.95, 1.5)):
        t = T(n)
        ph = 2 * np.pi * np.cumsum(f * (1 - 0.03 * np.exp(-t * 14) + 0.004 * np.sin(2 * np.pi * 5.2 * t))) / SR
        put(x, sum(np.sin(ph * k) * (0.9 ** k) / k ** 0.55 for k in range(1, 12)) * env(n, 0.05, 0.45, n - 0.5) * 0.3, at)
        put(x, band(N(0.09), 500, 2600) * env(0.09, 0.01, 0.07) * 0.5, at)
    return room(low(x, 3600), 2.2, 0.36, 2400)


def wagon_roll():
    """A loaded wagon on a dirt road, going past."""
    d = 3.2
    x = np.zeros(int(d * SR))
    e = np.sin(np.pi * np.clip(T(d) / d, 0, 1)) ** 0.7
    x += low(N(d), 140) * 1.6 * (0.7 + 0.3 * np.sin(2 * np.pi * 1.7 * T(d))) * e
    x += cloud(d, 34, lambda: pebble(400, 1900), lambda u: np.sin(np.pi * u)) * 0.5
    for i in range(9):
        t = T(0.24)
        put(x, np.sin(2 * np.pi * np.cumsum(S.rng.uniform(380, 520) * (1 + 0.5 * t)) / SR + 3 * low(N(0.24), 60)) * env(0.24, 0.06, 0.15) * 0.16, 0.3 * i + S.rng.uniform(0, 0.2))
    return room(x, 0.8, 0.14, 2600)


def coins_pour():
    d = 1.6
    x = np.zeros(int(d * SR))
    x += cloud(d, 70, lambda: struck(0.2, [(S.rng.uniform(2100, 5200), 0.10, 0.4), (S.rng.uniform(5200, 8000), 0.05, 0.2)], 0.3, 0.0008), lambda u: np.exp(-((u - 0.3) / 0.22) ** 2))
    return room(x, 0.5, 0.12, 7000)


def named():
    """A name read out, and the armour that was waiting to hear it going down like a coat off a hook."""
    d = 2.4
    x = np.zeros(int(d * SR))
    put(x, band(N(1.1), 300, 1700) * env(1.1, 0.22, 0.8) * 0.9, 0)       # a breath let go
    for i in range(11):
        put(x, steel(0.3, S.rng.uniform(420, 1300), 0.12, 1.1), 0.34 + 0.42 * S.rng.random() ** 1.3, 0.34)
    put(x, low(N(0.4), 210) * np.exp(-T(0.4) * 12) * 2.6, 0.55)
    put(x, bell(440, 1.6, 1.5, 0.03, 0.2), 0.5, 0.42)
    put(x, bell(587.3, 1.6, 1.3, 0.03, 0.2), 0.62, 0.28)
    return room(x, 1.5, 0.34, 3800)


# ---------- The falcon ----------

def falcon_call():
    """Kak-kak-kak: a peregrine that has seen you and thinks little of it."""
    d = 1.7
    x = np.zeros(int(d * SR))
    at = 0.02
    for i in range(7):
        n = S.rng.uniform(0.085, 0.11)
        t = T(n)
        u = t / n
        f = (1750 + 800 * np.sin(np.pi * np.clip(u * 1.15, 0, 1))) * S.rng.uniform(0.97, 1.03)
        ph = 2 * np.pi * np.cumsum(f * (1 + 0.05 * low(N(n), 160) * 6)) / SR
        c = (np.sin(ph) + 0.55 * np.sin(2 * ph) + 0.35 * np.sin(3 * ph)) * (1 + 0.5 * np.sin(2 * np.pi * 95 * t))
        c = (c + band(N(n), 1800, 6500) * 0.5) * np.sin(np.pi * np.clip(u, 0, 1)) ** 0.6
        put(x, c, at, 0.55 + 0.45 * np.sin(np.pi * (i + 1) / 8))
        at += S.rng.uniform(0.19, 0.215)
    return room(x, 1.6, 0.30, 5200)


def falcon_bell():
    d = 0.7
    x = np.zeros(int(d * SR))
    for i in range(6):
        put(x, struck(0.3, [(2850, 0.16, 0.5), (4310, 0.11, 0.4), (6120, 0.07, 0.25)], 0.4, 0.001), 0.055 * i + S.rng.uniform(0, 0.02), 0.6 * 0.82 ** i)
    return room(x, 0.5, 0.15, 7000)


SOUNDS = {n: (globals()[n], "sfx", 0.85) for n in (
    "oath_guard oath_turn oath_bind oath_edict oath_break mercy purify last_breath decree iron_will binding_order stone_dark sword_drop sword_draw body_fall riders_near soldier_horn wagon_roll coins_pour named falcon_call falcon_bell").split()}

if __name__ == "__main__":
    for name in sys.argv[1:] or SOUNDS:
        fn, folder, peak = SOUNDS[name]
        S.rng = np.random.default_rng(zlib.crc32(name.encode()))
        x = fn()
        out = save(folder, name, x, peak)
        print("%-16s %.1f s, %d KB" % (name, len(x) / SR, out.stat().st_size // 1024))
