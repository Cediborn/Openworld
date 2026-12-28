#!/usr/bin/env python3
"""Synthesizes the sounds of Act 4 (Phase 5): the drums of Kwaeso, the song Ntim never finished, the Weaver and his thread,
stools, the ones nobody called, and the powers of Kinship. No recordings, no downloads. Author: Claude (NAMAROTH).
Building blocks: synth_crowns.py, synth_oath.py.

Kinship is a drum and an answer to it. The bell pattern under the feast is the old twelve-beat one of the coast
(x.x.xx.x.x.x); nothing in this act that is dead ever plays on the beat by itself.

Run from the repo root: python3 tools/audio/synth_kinship.py [name ...]   (numpy, scipy, ffmpeg)
"""
import sys
import zlib

import numpy as np

import synth_crowns as S
from synth_crowns import N, SR, T, band, cloud, env, high, low, pebble, put, room, save, struck, voice, whoosh
from synth_oath import bell, swell

BEAT = 0.158                      # one of twelve to the bar
BELL = (0, 2, 4, 5, 7, 9, 11)


def skin(f, d=0.5, life=0.32, slap=0.5, bend=0.18):
    """A hand or a stick on a skin: the note falls a little as it dies."""
    t = T(d)
    ph = np.cumsum(f * (1 + bend * np.exp(-t * 34))) / SR
    x = np.sin(2 * np.pi * ph) * np.exp(-t * 6.9 / life)
    x += 0.42 * np.sin(2 * np.pi * ph * 1.593 + 0.4) * np.exp(-t * 6.9 / (life * 0.55))
    x += 0.24 * np.sin(2 * np.pi * ph * 2.136) * np.exp(-t * 6.9 / (life * 0.40))
    x += band(N(d), 700, 3600) * np.exp(-t * 110) * slap
    return x


def low_drum(g=1.0):
    return skin(78 * S.rng.uniform(0.99, 1.01), 0.75, 0.62, 0.35) * 1.25 * g


def high_drum(g=1.0):
    return skin(121 * S.rng.uniform(0.99, 1.01), 0.6, 0.42, 0.45) * g


def slap_drum(g=1.0):
    return skin(236 * S.rng.uniform(0.97, 1.03), 0.22, 0.12, 1.1, 0.08) * 0.62 * g


def iron_bell(f=1.0):
    return struck(0.4, [(1130 * f, 0.26, 0.5), (1712 * f, 0.18, 0.4), (2980 * f, 0.10, 0.25), (4410 * f, 0.06, 0.12)], 0.4, 0.001)


def rattle(d=0.07):
    return band(N(d), 3200, 9000) * env(d, 0.018, d - 0.02) * 0.6


def clap():
    x = np.zeros(int(0.16 * SR))
    for _ in range(5):
        put(x, band(N(0.05), 900, 3400) * np.exp(-T(0.05) * 90), S.rng.uniform(0, 0.022), S.rng.uniform(0.4, 0.9))
    return x


# ---------- The feast ----------

def drums_feast():
    """Four bars that run into themselves again."""
    bars = 4
    L = bars * 12 * BEAT
    x = np.zeros(int((L + 1.0) * SR))
    for b in range(bars):
        o = b * 12 * BEAT
        for k in BELL:
            put(x, iron_bell(1.0 if k != 0 else 0.93), o + k * BEAT, 0.34 if k else 0.44)
        for k in range(12):
            put(x, rattle(), o + k * BEAT + 0.004, 0.42 if k % 3 == 0 else 0.22)
        for k in (0, 3, 6, 9):
            put(x, clap(), o + k * BEAT + 0.01, 0.30)
        for k, g in ((0, 1.0), (5, 0.55), (6, 0.8), (9, 0.6)):
            put(x, low_drum(g), o + k * BEAT, 0.9)
        for k, g in ((2, 0.7), (3, 0.9), (7, 0.6), (8, 0.85), (10, 0.6), (11, 0.9)) if b % 2 == 0 else ((1, 0.5), (2, 0.7), (4, 0.9), (7, 0.8), (8, 0.6), (10, 1.0)):
            put(x, high_drum(g), o + k * BEAT, 0.7)
        for k in ((4, 7, 10) if b != 3 else (4, 5, 7, 8, 9, 10, 11)):
            put(x, slap_drum(S.rng.uniform(0.6, 1.0)), o + k * BEAT, 0.6)
    n = int(L * SR)                # what rings on after the last bar rings into the first
    tail = x[n:]
    x = x[:n]
    x[:len(tail)] += tail
    ir = low(S.rng.standard_normal(int(0.7 * SR)), 3200) * np.exp(-T(0.7) * 9)
    ir /= np.sqrt((ir ** 2).sum())
    wet = np.real(np.fft.ifft(np.fft.fft(x) * np.fft.fft(ir, len(x))))
    return x + 0.42 * wet


SONG = ((0.0, "l", 1.0), (0.44, "h", 0.6), (0.60, "h", 0.5), (0.78, "l", 0.95), (1.24, "h", 0.6), (1.40, "h", 0.7))


def _song(x, at, notes=SONG):
    for t, k, g in notes:
        put(x, low_drum(g) if k == "l" else high_drum(g), at + t, 1.0)


def song_half():
    """Dum, da-da dum, da-da..."""
    x = np.zeros(int(2.6 * SR))
    _song(x, 0.02)
    return room(x, 0.9, 0.22, 3000)


def song_end():
    """...and the rest of it."""
    x = np.zeros(int(3.9 * SR))
    _song(x, 0.02)
    put(x, low_drum(1.0), 1.86, 1.35)
    return room(x, 1.3, 0.28, 3000)


def drum_one():
    x = np.zeros(int(1.1 * SR))
    put(x, low_drum(1.0), 0.01, 1.2)
    return room(x, 1.2, 0.3, 2600)


# ---------- The Weaver ----------

def pluck(f, d=1.2, life=1.0, g=1.0):
    """A long string of calabash and hide."""
    n = int(SR / f)
    buf = low(S.rng.standard_normal(n), 5200)
    out = np.zeros(int(d * SR))
    k = 0.5 * np.exp(-1.0 / (life * f) * 1.2)
    for i in range(0, len(out), n):
        m = min(n, len(out) - i)
        out[i:i + m] = buf[:m]
        buf = k * (buf + np.roll(buf, 1))
    return out / (np.abs(out).max() + 1e-9) * g


SCALE = (293.7, 349.2, 392.0, 440.0, 523.3, 587.3, 698.5, 784.0, 880.0, 1046.5)


def thread_hum():
    d = 2.6
    x = np.zeros(int(d * SR))
    for i, k in enumerate((1, 4, 6)):
        put(x, pluck(SCALE[k], 2.4, 1.9), 0.05 + 0.09 * i, 0.55)
    t = T(d)
    x += (np.sin(2 * np.pi * 587.3 * t) + np.sin(2 * np.pi * 589.4 * t)) * env(d, 0.6, 1.9) * 0.10
    return room(x, 1.8, 0.4, 6000)


def weaver_laugh():
    """He finds you very funny."""
    d = 1.5
    x = np.zeros(int(d * SR))
    for i in range(9):
        put(x, pluck(SCALE[9 - i if i < 6 else 12 - i], 0.35, 0.25), 0.06 + 0.075 * i + (0.12 if i > 5 else 0), 0.55)
    for i in range(16):
        put(x, struck(0.05, [(S.rng.uniform(1400, 2600), 0.03, 0.6)], 0.9, 0.001), 0.05 + 0.055 * i + S.rng.uniform(0, 0.02), 0.35)
    return room(x, 0.9, 0.25, 5200)


def weaver_step():
    x = np.zeros(int(0.3 * SR))
    put(x, struck(0.22, [(310, 0.09, 0.7), (690, 0.05, 0.4), (1480, 0.025, 0.25)], 0.9, 0.0025), 0.0)
    put(x, low(N(0.18), 260) * np.exp(-T(0.18) * 30) * 1.6, 0.0)
    return x


def web_snap():
    d = 1.3
    x = np.zeros(int(d * SR))
    for i in range(14):
        put(x, pluck(S.rng.choice(SCALE) * S.rng.choice((1, 2)), 0.5, 0.22), S.rng.uniform(0, 0.24), S.rng.uniform(0.3, 0.8))
    put(x, high(N(0.12), 2500) * np.exp(-T(0.12) * 50), 0.0, 0.6)
    return room(x, 1.1, 0.3, 6200)


def weaver_glad():
    """Two hundred years, and somebody has got him by the foot."""
    d = 3.2
    x = np.zeros(int(d * SR))
    for i, k in enumerate((0, 2, 3, 4, 5, 7, 8, 9, 7, 9)):
        put(x, pluck(SCALE[k], 1.8, 1.4), 0.10 * i, 0.5)
    for i, k in enumerate((0, 3, 5)):
        put(x, pluck(SCALE[k] * 0.5, 2.2, 2.0), 1.05, 0.5)
    return room(x, 1.8, 0.35, 5600)


# ---------- Stools, and small things ----------

def stool_down():
    """A stool is laid on its side."""
    x = np.zeros(int(1.3 * SR))
    put(x, struck(0.3, [(196, 0.16, 0.8), (412, 0.10, 0.5), (830, 0.05, 0.3)], 0.8, 0.004), 0.0, 0.8)
    put(x, struck(0.4, [(151, 0.24, 1.0), (322, 0.14, 0.6), (655, 0.07, 0.35)], 1.0, 0.005), 0.17, 1.2)
    put(x, struck(0.15, [(240, 0.08, 0.5)], 0.5, 0.003), 0.30, 0.4)
    return room(x, 1.0, 0.28, 2600)


def stool_up():
    """...and is standing again."""
    x = np.zeros(int(1.0 * SR))
    put(x, struck(0.4, [(151, 0.20, 1.0), (322, 0.12, 0.6), (655, 0.06, 0.35)], 0.9, 0.004), 0.05, 1.0)
    y = x[::-1].copy()
    return room(np.concatenate([y * 0.35, x]), 0.9, 0.26, 2400)


def kin_beat():
    """The stone: two halves of a heart that beat one after the other."""
    x = np.zeros(int(1.5 * SR))
    for at, f, g in ((0.02, 62, 1.0), (0.26, 54, 0.75)):
        put(x, skin(f, 0.5, 0.30, 0.05, 0.10), at, g)
    t = T(1.5)
    x += (np.sin(2 * np.pi * 220 * t) + np.sin(2 * np.pi * 221.6 * t)) * env(1.5, 0.03, 1.2) * 0.06
    return room(x, 1.0, 0.25, 1800)


def page_turn():
    d = 0.8
    x = whoosh(d, 900, 5200, 0.45) * 0.7
    x += cloud(d, 60, lambda: high(N(0.012), 3000) * np.exp(-T(0.012) * 300), lambda u: np.sin(np.pi * u)) * 0.7
    return room(x, 0.7, 0.2, 5000)


def two_fingers():
    """He catches it."""
    d = 2.0
    x = np.zeros(int(d * SR))
    put(x, struck(1.6, [(2093, 1.2, 0.7), (2099, 1.2, 0.6), (5230, 0.5, 0.25), (8010, 0.2, 0.12)], 0.8, 0.0008), 0.0)
    put(x, low(N(0.5), 140) * np.exp(-T(0.5) * 10) * 2.2, 0.0)
    return room(x, 1.8, 0.4, 6500)


# ---------- The ones nobody called ----------

def _mask(d, f, seed_vowel=0):
    a = ((420, 380, 330, 90, 1.0), (980, 900, 820, 140, 0.6), (2300, 2200, 2100, 260, 0.35))
    return voice(d, lambda u: f * (1 - 0.18 * u), a, 0.55, 1.8, 0.0)


def lost_wake():
    d = 1.9
    x = _mask(d, 88) * env(d, 0.7, 1.1) * 0.6
    x += band(N(d), 500, 2600) * env(d, 0.9, 0.9) * 0.5
    x += cloud(d, 9, lambda: struck(0.06, [(S.rng.uniform(300, 700), 0.04, 0.6)], 0.6, 0.002), lambda u: u) * 0.6
    return room(x, 1.8, 0.45, 2400)


def lost_wail():
    d = 1.5
    x = _mask(d, 150) * env(d, 0.35, 1.0) * 0.9 + _mask(d, 157) * env(d, 0.45, 0.9) * 0.6
    return room(x, 1.7, 0.45, 3000)


def lost_fall():
    d = 1.6
    x = np.zeros(int(d * SR))
    put(x, struck(0.5, [(262, 0.16, 0.9), (541, 0.10, 0.6), (1190, 0.05, 0.3)], 1.3, 0.004), 0.0, 1.0)
    put(x, struck(0.4, [(203, 0.18, 0.8), (433, 0.10, 0.5)], 1.0, 0.004), 0.14, 0.7)
    put(x, whoosh(1.1, 220, 1700, 0.3), 0.05, 0.8)
    return room(x, 1.3, 0.32, 2600)


def lost_feet():
    """The whole forest is full of them."""
    d = 6.0
    x = cloud(d, 30, lambda: low(N(0.09), 420) * np.exp(-T(0.09) * 55) * 1.8 + 0.25 * pebble(1200, 4200)[:int(0.02 * SR)].sum() * 0, lambda u: 0.15 + 0.85 * u ** 1.4)
    x += cloud(d, 26, lambda: band(N(0.06), 1500, 5200) * np.exp(-T(0.06) * 60) * 0.5, lambda u: 0.1 + 0.9 * u ** 1.6)
    t = T(d)
    x += low(N(d), 90) * (t / d) ** 2 * 1.4
    return room(x, 1.8, 0.35, 2600)


# ---------- What they have for you ----------

def kin_come():
    """He comes because he wants to: a roll on a soldier's drum, far off, and near."""
    d = 2.8
    x = np.zeros(int(d * SR))
    for i in range(26):
        u = i / 25
        put(x, slap_drum(0.25 + 0.75 * u) + 0.4 * high_drum(u)[:int(0.22 * SR)], 0.05 + 1.15 * (1 - (1 - u) ** 1.25), 0.7 * (0.3 + 0.7 * u))
    put(x, low_drum(1.0), 1.28, 1.3)
    for i, f in enumerate((293.7, 440.0, 587.3)):
        put(x, bell(f, 1.4, 1.3), 1.28 + 0.03 * i, 0.4)
    put(x, swell((146.8, 220.0, 293.7), 1.7, 0.4), 1.0, 0.5)
    return room(x, 1.7, 0.32, 4200)


def life_drain():
    d = 2.6
    t = T(d)
    u = t / d
    x = band(N(d), 250, 1500) * np.sin(np.pi * np.clip(u * 1.15, 0, 1)) ** 1.5 * 0.8
    f = 196 * (1 + 0.5 * u ** 1.5)
    x += np.sin(2 * np.pi * np.cumsum(f) / SR) * env(d, 0.9, 1.5) * 0.35 + np.sin(2 * np.pi * np.cumsum(f * 1.503) / SR) * env(d, 1.2, 1.2) * 0.22
    for at in (0.1, 0.62, 1.10, 1.54):
        put(x, skin(58, 0.5, 0.32, 0.05, 0.1), at, 0.8)
    return room(x, 1.5, 0.35, 3400)


def ancestors():
    """The ground, and then everybody who ever stood on it."""
    d = 4.2
    x = np.zeros(int(d * SR))
    put(x, low_drum(1.0), 0.0, 1.5)
    put(x, low(N(0.9), 110) * np.exp(-T(0.9) * 5) * 3.0, 0.0)
    for k in range(5):
        put(x, low_drum(0.8), 0.55 + 0.42 * k, 1.0)
        put(x, high_drum(0.7), 0.55 + 0.42 * k + 0.21, 0.7)
    a = ((560, 640, 520, 110, 1.0), (980, 1080, 940, 150, 0.6), (2500, 2500, 2400, 300, 0.2))
    for f, g in ((98, 0.5), (147, 0.5), (196, 0.35), (246.9, 0.2)):
        put(x, voice(3.2, lambda u, f=f: f * (1 + 0.02 * np.sin(np.pi * u)), a, 0.12, 0.4, 0.0) * env(3.2, 0.5, 2.2, 0.4), 0.35, g)
    return room(x, 2.2, 0.4, 3600)


def shell_bell():
    """A long way down, somebody is ringing."""
    d = 6.0
    x = np.zeros(int(d * SR))
    for at in (0.6, 3.2):
        put(x, low(struck(3.6, [(131, 3.2, 0.9), (262, 2.4, 0.5), (314, 2.0, 0.4), (393, 1.5, 0.3), (524, 1.1, 0.25)], 0.2, 0.01), 900), at, 1.0)
    t = T(d)
    x += low(N(d), 500) * (0.35 + 0.25 * np.sin(2 * np.pi * 0.17 * t)) * 0.9
    return low(room(x, 2.6, 0.5, 900), 1400)


SOUNDS = {n: (globals()[n], "sfx", 0.85) for n in (
    "drums_feast song_half song_end drum_one thread_hum weaver_laugh weaver_step web_snap weaver_glad stool_down stool_up kin_beat page_turn two_fingers "
    "lost_wake lost_wail lost_fall lost_feet kin_come life_drain ancestors shell_bell").split()}

if __name__ == "__main__":
    for name in sys.argv[1:] or SOUNDS:
        fn, folder, peak = SOUNDS[name]
        S.rng = np.random.default_rng(zlib.crc32(name.encode()))
        x = fn()
        if name == "drums_feast":          # (it has no ends to be rounded off)
            x = np.concatenate([x])
        out = save(folder, name, x, peak)
        print("%-16s %.1f s, %d KB" % (name, len(x) / SR, out.stat().st_size // 1024))
