#!/usr/bin/env python3
"""Synthesizes the sounds of Act 2 (Phase 5): the crow-men, the monkeys of the pass, Kaizen's wind and
lightning, Kage and his shadows, the lanterns, and the powers of Honour. No recordings, no
downloads. Author: Claude (NAMAROTH). Building blocks: synth_crowns.py, synth_oath.py.

Two voices run through the act. A name that is taken goes out backwards: a bell that swells and is
cut off. A name that is given back is the same bell struck properly, and allowed to ring.

Run from the repo root: python3 tools/audio/synth_honour.py [name ...]   (numpy, scipy, ffmpeg)
"""
import sys
import zlib

import numpy as np

import synth_crowns as S
import synth_oath as O
from synth_crowns import N, SR, T, band, cloud, env, high, low, pebble, put, rock, room, save, steel, struck, voice, whoosh
from synth_oath import bell, swell

TEMPLE = ((1, 1.0, 1.0), (2.02, 0.62, 0.8), (2.98, 0.34, 0.55), (4.16, 0.22, 0.4), (5.43, 0.13, 0.28), (6.8, 0.08, 0.2))


def temple(f, d, life=2.6, hit=0.5):
    """A hanging bronze bell, struck with a beam: a wide low tone that beats slowly."""
    t = T(d)
    out = np.zeros(len(t))
    for k, g, q in TEMPLE:
        for e in (-1, 1):
            out += 0.5 * g * np.sin(2 * np.pi * (f * k + e * 0.45) * t + S.rng.uniform(0, 6.28)) * np.exp(-t * 6.9 / (life * q))
    return out + low(N(d), 300) * np.exp(-t * 26) * 4 * hit


# ---------- Crow-men ----------

def _caw(d, f0, rough=1.0):
    """One hoarse shout through a throat that was not made for it."""
    p = lambda u: f0 * (1.0 + 0.16 * np.sin(np.pi * np.clip(u * 1.1, 0, 1)) - 0.20 * u)
    x = voice(d, p, [(900, 1250, 1000, 260, 1.0), (1700, 2100, 1800, 340, 0.8), (3100, 3400, 3000, 600, 0.35)], 1.1 * rough, 0.55, 0.5)
    x += band(N(d), 1200, 4200) * 0.35
    return x * env(d, 0.025, d * 0.42, d * 0.45, 1.4)


def crow_caw():
    d = 2.0
    x = np.zeros(int(d * SR))
    for i, (at, f) in enumerate(((0.02, 205), (0.50, 190), (0.93, 222))):
        put(x, _caw(0.40 + 0.05 * (i == 2), f), at, 1.0 - 0.12 * i)
    return room(x, 1.6, 0.30, 4200)


def crow_tell():
    d = 0.7
    x = np.zeros(int(d * SR))
    put(x, _caw(0.42, 265, 1.3), 0.02)
    return room(x, 0.7, 0.18, 4600)


def crow_hurt():
    d = 0.6
    x = np.zeros(int(d * SR))
    put(x, _caw(0.26, 330, 1.6), 0.0)
    put(x, band(N(0.2), 500, 3000) * np.exp(-T(0.2) * 26), 0.0, 0.8)
    return room(x, 0.5, 0.15, 4600)


def _flap(d=0.20, f=1.0):
    t = T(d)
    air = low(N(d), 520 * f) * np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.6 * 3.0
    quills = band(N(d), 1500, 5200) * np.exp(-((t / d - 0.62) / 0.13) ** 2) * 0.5
    return air + quills


def crow_wings():
    d = 1.1
    x = np.zeros(int(d * SR))
    at = 0.0
    for i in range(4):
        put(x, _flap(0.24, 0.9), at, 1.0 - 0.14 * i)
        at += 0.20 + 0.02 * i
    return room(x, 0.7, 0.16, 3600)


def crow_land():
    d = 0.9
    x = np.zeros(int(d * SR))
    put(x, _flap(0.18, 0.8), 0.0, 0.9)
    put(x, low(N(0.4), 170) * np.exp(-T(0.4) * 14) * 4.2, 0.13)
    x += cloud(d, 26, lambda: pebble(500, 2600), lambda u: np.exp(-((u - 0.22) / 0.14) ** 2)) * 0.45
    return room(x, 0.7, 0.18, 3600)


def crow_fall():
    d = 1.8
    x = np.zeros(int(d * SR))
    p = lambda u: 250 * (1 - 0.55 * u)
    c = voice(0.75, p, [(1100, 900, 600, 280, 1.0), (2000, 1700, 1300, 380, 0.6)], 1.7, 0.7, 0.5) * env(0.75, 0.02, 0.5, 0.2)
    put(x, c, 0.0)
    put(x, low(N(0.5), 150) * np.exp(-T(0.5) * 11) * 3.6, 0.55)
    for k in range(5):
        put(x, _flap(0.16, 1.2), 0.5 + 0.13 * k, 0.45 * 0.72 ** k)
    return room(x, 1.0, 0.22, 3800)


# ---------- The pass ----------

def monkey_scream():
    d = 1.5
    x = np.zeros(int(d * SR))
    at = 0.0
    for i in range(4):
        n = S.rng.uniform(0.22, 0.30)
        f0 = S.rng.uniform(720, 900)
        p = lambda u, f0=f0: f0 * (0.75 + 0.55 * np.sin(np.pi * np.clip(u * 1.25, 0, 1)))
        c = voice(n, p, [(1300, 1900, 1400, 300, 1.0), (2900, 3500, 3000, 500, 0.7)], 0.9, 0.35, 0.3) * env(n, 0.02, n * 0.4, n * 0.5)
        put(x, c, at, 1.0 - 0.1 * i)
        at += n + S.rng.uniform(0.02, 0.07)
    return room(x, 1.8, 0.34, 4400)


# ---------- Kaizen ----------

def wind_blade():
    """An edge of wind let go: a hiss that rises, tears, and goes away from you."""
    d = 1.3
    x = np.zeros(int(d * SR))
    put(x, whoosh(0.26, 900, 8200, 0.7), 0.0, 1.2)
    t = T(1.05)
    u = t / 1.05
    air = band(N(1.05), 600, 5200) * np.exp(-u * 3.0) * (1 + 0.6 * np.sin(2 * np.pi * (34 - 14 * u) * t))
    put(x, air, 0.17, 0.9)
    put(x, np.sin(2 * np.pi * np.cumsum(1150 - 620 * u) / SR) * np.exp(-u * 4.2) * 0.22, 0.17)
    return room(x, 0.8, 0.18, 5200)


def lightning_draw():
    """The sword is out, and in again, and in between somebody has gone past."""
    d = 1.4
    x = np.zeros(int(d * SR))
    put(x, high(N(0.08), 2600) * np.exp(-T(0.08) * 60) * 2.4, 0.0)
    put(x, whoosh(0.22, 700, 9500, 0.35), 0.02, 1.5)
    put(x, steel(0.9, 1240, 0.75, 0.8), 0.05, 0.75)
    put(x, low(N(0.35), 130) * np.exp(-T(0.35) * 13) * 3.6, 0.05)
    crack = high(N(0.5), 900) * np.exp(-T(0.5) * 15) * (0.35 + np.abs(low(N(0.5), 60)) * 14)
    put(x, crack, 0.06, 0.8)
    put(x, struck(0.12, [(2100, 0.05, 0.5), (3300, 0.03, 0.4)], 1.2, 0.002), 0.62, 0.7)      # (the guard meets the scabbard)
    return room(x, 1.1, 0.24, 5600)


# ---------- Kage ----------

def shadow_step():
    """Ink poured backwards: something soaks away into the ground, and there is a breath left."""
    d = 1.2
    t = T(d)
    u = t / d
    x = low(N(d), 260) * np.sin(np.pi * np.clip(u * 1.3, 0, 1)) ** 1.5 * 3.4
    x += np.sin(2 * np.pi * np.cumsum(150 * np.exp(-u * 1.9) + 34) / SR) * np.exp(-((u - 0.28) / 0.22) ** 2) * 0.9
    x += band(N(d), 700, 2600) * np.exp(-((u - 0.42) / 0.16) ** 2) * 0.35 * (1 + 0.5 * np.sin(2 * np.pi * 21 * t))
    y = bell(233.1, d, 0.9, 0.02, 0.3)[::-1] * np.clip((0.62 - u) / 0.05, 0, 1)
    return room(x + 0.28 * y, 1.0, 0.24, 2200)


def shadow_hit():
    """A blade through smoke."""
    d = 0.7
    x = np.zeros(int(d * SR))
    put(x, whoosh(0.20, 500, 3600, 0.4), 0.0, 0.8)
    t = T(0.55)
    put(x, band(N(0.55), 240, 1500) * np.exp(-t * 8) * (1 + 0.7 * np.sin(2 * np.pi * 17 * t)) * 1.3, 0.06)
    return room(x, 0.6, 0.18, 2600)


def name_gone():
    """The bell, backwards, and cut off where it should have been struck."""
    d = 2.6
    n = 1.9
    x = np.zeros(int(d * SR))
    b = temple(196.0, n, 2.2, 0.0)[::-1] + 0.6 * temple(293.7, n, 1.8, 0.0)[::-1]
    b *= np.clip((n - T(n)) / 0.012, 0, 1)
    put(x, b, 0.0)
    put(x, low(N(0.5), 90) * np.exp(-T(0.5) * 9) * 3.0, n, 0.8)
    return room(x, 0.35, 0.06, 1500)


def moon_out():
    """The light goes, and the cold comes up the street."""
    d = 4.2
    t = T(d)
    u = t / d
    x = temple(98.0, d, 5.0, 0.7) * 0.9
    fall = np.sin(2 * np.pi * np.cumsum(440 * np.exp(-u * 2.6) + 40) / SR) * np.exp(-u * 3.0) * 0.4
    air = band(N(d), 120, 900) * np.sin(np.pi * np.clip(u, 0, 1)) ** 1.3 * 1.5
    many = np.zeros(len(t))
    for _ in range(26):
        n = S.rng.uniform(0.25, 0.6)
        put(many, band(N(n), 900, 3800) * np.sin(np.pi * T(n) / n) ** 2, S.rng.uniform(0.9, 3.4), S.rng.uniform(0.10, 0.26))
    return room(x + fall + air + many, 2.2, 0.34, 2600)


def the_name():
    """The same bell, struck, and allowed to ring."""
    d = 5.0
    x = np.zeros(int(d * SR))
    put(x, temple(196.0, 4.9, 4.6, 1.0), 0.02, 1.0)
    put(x, temple(293.7, 4.6, 3.8, 0.3), 0.05, 0.55)
    put(x, temple(98.0, 4.9, 5.0, 0.8), 0.02, 0.8)
    for k, f in enumerate((587.3, 740.0, 880.0, 1174.7)):
        put(x, bell(f, 3.0, 2.2, 0.02, 0.5), 0.30 + 0.16 * k, 0.24)
    put(x, swell((196.0, 293.7, 392.0, 493.9), 4.2, 1.1), 0.2, 0.55)
    return room(x, 2.6, 0.36, 4600)


def lantern_set():
    """Wood pushed home in stone."""
    d = 0.6
    x = np.zeros(int(d * SR))
    put(x, band(N(0.22), 300, 2400) * env(0.22, 0.05, 0.12) * 1.0, 0.0)
    put(x, struck(0.2, [(340, 0.07, 0.9), (610, 0.05, 0.5), (1150, 0.03, 0.3)], 1.0, 0.003), 0.24, 1.0)
    return room(x, 0.4, 0.12, 3000)


def lantern_lit():
    d = 1.9
    x = np.zeros(int(d * SR))
    t = T(0.5)
    put(x, low(N(0.5), 700) * np.sin(np.pi * np.clip(t / 0.34, 0, 1)) ** 1.4 * 2.6, 0.0)
    put(x, high(N(0.12), 2400) * np.exp(-T(0.12) * 30) * 0.6, 0.02)
    put(x, bell(587.3, 1.7, 1.4, 0.01, 0.5), 0.10, 0.5)
    put(x, bell(880.0, 1.5, 1.1, 0.01, 0.5), 0.17, 0.32)
    put(x, temple(293.7, 1.7, 1.5, 0.1), 0.10, 0.35)
    return room(x, 1.2, 0.26, 4600)


def lantern_out():
    d = 0.9
    x = np.zeros(int(d * SR))
    t = T(0.35)
    put(x, band(N(0.35), 250, 1700) * np.exp(-((t / 0.35 - 0.2) / 0.18) ** 2) * 2.0, 0.0)
    t = T(0.7)
    put(x, high(N(0.7), 3200) * np.exp(-t * 7) * 0.35, 0.06)
    b = bell(440.0, 0.4, 0.5, 0.01, 0.3)[::-1] * np.clip((0.4 - T(0.4)) / 0.01, 0, 1)
    put(x, b, 0.0, 0.25)
    return room(x, 0.7, 0.18, 3400)


# ---------- The powers of Honour ----------

def phantom_step():
    d = 1.3
    x = np.zeros(int(d * SR))
    b = bell(740.0, 0.22, 0.6, 0.004, 0.6)[::-1]
    put(x, b, 0.0, 0.5)
    put(x, whoosh(0.30, 500, 7800, 0.45), 0.14, 1.2)
    put(x, low(N(0.25), 160) * np.exp(-T(0.25) * 18) * 2.6, 0.20)
    put(x, bell(1174.7, 0.9, 0.8, 0.003, 0.6), 0.30, 0.34)
    put(x, bell(880.0, 0.9, 0.9, 0.003, 0.6), 0.32, 0.30)
    return room(x, 1.1, 0.28, 5200)


def counter_ready():
    d = 0.8
    x = np.zeros(int(d * SR))
    put(x, steel(0.5, 1650, 0.35, 0.3), 0.0, 0.35)
    put(x, bell(587.3, 0.7, 0.6, 0.02, 0.4), 0.02, 0.5)
    return room(x, 0.5, 0.14, 5200)


def counter():
    """Theirs stops dead. Yours doesn't."""
    d = 1.8
    x = np.zeros(int(d * SR))
    put(x, steel(1.0, 980, 0.7, 1.5), 0.0, 1.0)
    put(x, struck(0.3, [(150, 0.16, 1.3), (240, 0.10, 0.8)], 1.6, 0.004), 0.0, 1.1)
    put(x, whoosh(0.22, 500, 8600, 0.5), 0.10, 1.2)
    put(x, low(N(0.4), 140) * np.exp(-T(0.4) * 12) * 4.0, 0.20)
    put(x, temple(293.7, 1.5, 1.4, 0.3), 0.20, 0.5)
    put(x, bell(880.0, 1.4, 1.1, 0.003, 0.8), 0.20, 0.4)
    return room(x, 1.2, 0.28, 5400)


def judgement():
    """Called down: the air goes tight."""
    d = 1.9
    t = T(d)
    u = t / d
    x = swell((146.8, 220.0, 293.7, 440.0), d, 0.9) * 0.8
    x += band(N(d), 1500, 7000) * np.clip(u * 1.6, 0, 1) ** 2.4 * np.clip((1 - u) / 0.35, 0, 1) * 0.55 * (1 + 0.6 * np.sin(2 * np.pi * (18 + 40 * u) * t))
    x += np.sin(2 * np.pi * np.cumsum(180 + 900 * u ** 2) / SR) * np.clip(u * 1.4, 0, 1) ** 2 * np.clip((1 - u) / 0.4, 0, 1) * 0.12
    return room(x, 1.2, 0.24, 5200)


def judgement_bolt():
    d = 2.4
    x = np.zeros(int(d * SR))
    put(x, high(N(0.05), 1500) * np.exp(-T(0.05) * 80) * 5.0, 0.0)
    crack = band(N(0.7), 400, 9000) * np.exp(-T(0.7) * 10) * (0.25 + np.abs(low(N(0.7), 45)) * 16)
    put(x, crack, 0.004, 1.5)
    put(x, low(N(2.2), 120) * np.exp(-T(2.2) * 2.6) * (0.6 + np.abs(low(N(2.2), 7)) * 30) * 5.0, 0.02)
    put(x, rock(1.6, 0.8), 0.02, 0.9)
    put(x, temple(146.8, 2.0, 2.0, 0.2), 0.02, 0.3)
    return room(x, 1.9, 0.30, 3600)


SOUNDS = {n: (globals()[n], "sfx", 0.85) for n in (
    "crow_caw crow_tell crow_hurt crow_wings crow_land crow_fall monkey_scream wind_blade lightning_draw shadow_step shadow_hit name_gone moon_out the_name "
    "lantern_set lantern_lit lantern_out phantom_step counter_ready counter judgement judgement_bolt").split()}

if __name__ == "__main__":
    for name in sys.argv[1:] or SOUNDS:
        fn, folder, peak = SOUNDS[name]
        S.rng = np.random.default_rng(zlib.crc32(name.encode()))
        x = fn()
        out = save(folder, name, x, peak)
        print("%-16s %.1f s, %d KB" % (name, len(x) / SR, out.stat().st_size // 1024))
