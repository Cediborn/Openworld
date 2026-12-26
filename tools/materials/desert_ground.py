"""Ground and stone of Kesargarh's desert, drawn from noise (no photograph): each tile repeats without a seam.

    python desert_ground.py        writes to game/assets/ground/:
        sand.jpg, sand_normal.jpg            wind-rippled sand with grit in it, 4.5 m across
        sandstone.jpg, sandstone_normal.jpg  worn red ashlar, 3 m across: seven courses of blocks, no two the same
        sandstone_rough.jpg, _normal.jpg     the same stone unworked: bedding, chips and cracks, 4 m across
Colours after production/qa/reference/act3 (bazaar.jpg, desert.jpg, jharna_above.jpg). Author: Claude (NAMAROTH).
"""
import os

import cv2
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "ground")
N = 1024
Y, X = np.mgrid[0:N, 0:N] / N


def field(beta, seed, lo=1.0, hi=512.0, stretch=(1.0, 1.0)):
    """Seamless noise whose power falls with frequency; -1..1 or so (unit variance)."""
    rnd = np.random.default_rng(seed)
    fy, fx = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N, indexing="ij")
    f = np.hypot(fx * stretch[0], fy * stretch[1])
    f[0, 0] = 1
    amp = f ** (-beta / 2) * (f >= lo) * (f <= hi)
    a = np.fft.ifft2(np.fft.fft2(rnd.normal(0, 1, (N, N))) * amp).real
    return (a - a.mean()) / a.std()


def lin(c):
    c = np.array(c, float) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, rgb, h, metres):
    """rgb linear; h: height in metres."""
    cv2.imwrite(os.path.join(OUT, name + ".jpg"), (srgb(rgb)[..., ::-1] * 255 + 0.5).astype(np.uint8), [1, 93])
    px = metres / N
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px)
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px)
    n = np.dstack([-gx, gy, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    cv2.imwrite(os.path.join(OUT, name + "_normal.jpg"), ((n * 0.5 + 0.5)[..., ::-1] * 255 + 0.5).astype(np.uint8), [1, 95])


def mix(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


def sand():
    w1, w2 = field(3.4, 1, 1, 10), field(2.6, 2, 3, 40)
    p = 34 * Y + 5 * X + 0.62 * w1 + 0.10 * w2
    q = p % 1.0
    ripple = np.where(q < 0.68, smooth(0, 0.70, q), 1 - smooth(0.66, 1.0, q))
    where = smooth(-0.7, 0.5, field(3.0, 3, 1, 8))            # blown flat in places
    big, grain = field(3.0, 4, 1, 60), field(0.5, 5, 60, 512)
    h = 0.0085 * ripple * where + 0.010 * big * 0.5 + 0.0010 * grain
    col = np.ones((N, N, 3)) * lin((206, 164, 116))
    col = mix(col, np.ones(3) * lin((222, 184, 136)), smooth(0.2, 1.0, ripple) * where * 0.55)
    col = mix(col, np.ones(3) * lin((172, 124, 82)), (1 - smooth(0.0, 0.35, ripple)) * where * 0.45)
    col *= (1 + 0.07 * big + 0.085 * grain)[..., None]
    col = mix(col, np.ones(3) * lin((184, 128, 84)), smooth(0.4, 1.8, field(2.4, 6, 2, 30)) * 0.45)
    # Grit, and a few pebbles half buried.
    rnd = np.random.default_rng(7)
    for i in range(2600):
        r = 1.1 + 5.5 * rnd.random() ** 7
        x, y = rnd.random(2) * N
        k = int(r + 3)
        iy, ix = np.mgrid[int(y) - k:int(y) + k + 1, int(x) - k:int(x) + k + 1]
        e = np.hypot((ix - x) * (0.8 + 0.5 * rnd.random()), iy - y) / r
        a = smooth(1.05, 0.75, e)
        t = lin([(150, 104, 74), (188, 150, 116), (120, 88, 70), (206, 176, 146)][rnd.integers(4)]) * rnd.uniform(0.75, 1.15)
        iy, ix = iy % N, ix % N
        light = (0.80 + 0.35 * np.clip(1 - e, 0, 1))[..., None]
        col[iy, ix] = col[iy, ix] * (1 - a[..., None]) + t * light * a[..., None]
        h[iy, ix] = np.maximum(h[iy, ix], h[iy, ix] + a * r * 0.0016 * np.sqrt(np.clip(1 - e * e, 0, 1)))
    save("sand", col, h, 4.5)


def stone_tone(seed, base=(163, 98, 74)):
    """The inside of the stone: red to buff, in thin beds."""
    beds = field(2.2, seed, 3, 200, (6.0, 1.0))
    cloud, grain = field(3.0, seed + 1, 1, 40), field(0.7, seed + 2, 40, 512)
    col = np.ones((N, N, 3)) * lin(base)
    col = mix(col, np.ones(3) * lin((188, 130, 98)), smooth(0.1, 1.8, cloud + 0.5 * beds) * 0.65)
    col = mix(col, np.ones(3) * lin((128, 72, 56)), smooth(0.2, 2.0, -cloud + 0.6 * beds) * 0.55)
    return col * (1 + 0.10 * beds + 0.085 * grain)[..., None], beds, grain


def blocks():
    rows = 7
    rnd = np.random.default_rng(21)
    col, beds, grain = stone_tone(30)
    wob = field(2.8, 33, 2, 60)
    y = (Y * rows + 0.018 * wob) % rows
    row = np.floor(y).astype(int) % rows
    fy = y - np.floor(y)
    gap, tone, tilt, own = np.ones((N, N)), np.ones((N, N)), np.zeros((N, N)), np.zeros((N, N))
    for r in range(rows):
        cuts, x = [], rnd.random() * 0.2
        while x < 1.0:
            cuts.append(x)
            x += rnd.uniform(0.17, 0.33)
        if 1.0 + cuts[0] - cuts[-1] < 0.13:
            cuts.pop()
        cuts = np.array(cuts)
        fx = (X + 0.0035 * np.roll(wob, 90, 1)) % 1.0
        i = (np.searchsorted(cuts, fx.ravel(), "right") - 1).reshape(N, N) % len(cuts)
        a = cuts[i]
        b = np.append(cuts[1:], cuts[0] + 1)[i]
        u = (fx - a) % 1.0
        d = np.minimum(np.minimum(u, (b - a) % 1.0 - u) * 3.0, np.minimum(fy, 1 - fy) * 3.0 / rows)     # metres to the joint
        t = rnd.uniform(0.74, 1.20, len(cuts))[i]
        m = row == r
        gap[m], tone[m] = d[m], t[m]
        tilt[m] = (rnd.uniform(-1, 1, len(cuts))[i] * (u - 0.12) * 0.04 + rnd.uniform(-0.004, 0.004, len(cuts))[i])[m]
        own[m] = (rnd.random(len(cuts))[i])[m]
    chip = 0.004 + 0.010 * np.clip(field(2.0, 35, 6, 200), 0, 3) / 2
    face = smooth(chip * 0.3, chip * 0.3 + 0.010, gap)
    pits = smooth(1.5, 2.6, field(1.4, 36, 20, 300))
    col = col * tone[..., None]
    pale = own > 0.86
    col = np.where(pale[..., None], mix(col, np.ones(3) * lin((206, 160, 122)), np.full((N, N), 0.34)), col)
    col = mix(col * 0.80, col, smooth(0.0, 0.035, gap))
    col = mix(np.ones((N, N, 3)) * lin((112, 72, 54)) * (1 + 0.12 * grain[..., None]), col, face)
    col *= (1 - 0.34 * pits * face)[..., None]
    # Rain has run down it, dust has stayed on the ledges.
    runs = field(2.0, 37, 4, 200, (1.0, 9.0))
    col = mix(col, col * np.array((0.58, 0.55, 0.55)), smooth(0.7, 2.2, runs) * 0.55)
    col = mix(col, np.ones(3) * lin((204, 160, 122)), smooth(0.0, 3.2, field(3.2, 38, 1, 60)) * 0.42)
    h = 0.016 * face + tilt + 0.0022 * beds * face + 0.0012 * grain - 0.005 * pits + 0.003 * field(2.6, 39, 4, 80) * face
    save("sandstone", col, h, 3.0)


def rough():
    col, beds, grain = stone_tone(50, (158, 98, 74))
    warp = field(3.0, 53, 1, 20)
    y = (Y * 13 + 0.42 * warp + 0.12 * field(2.4, 54, 4, 60)) % 13
    k = np.floor(y).astype(int)
    f = y - np.floor(y)
    rnd = np.random.default_rng(55)
    out = rnd.uniform(-1, 1, 13)[k % 13]
    ledge = smooth(0.0, 0.16, f) * (1 - 0.45 * smooth(0.55, 1.0, f))
    crack = np.abs(field(2.8, 56, 2, 40))
    cut = (1 - smooth(0.0, 0.10, crack)) * smooth(0.3, 1.3, field(3.2, 59, 1, 12))
    scar = field(2.4, 57, 3, 120)
    h = 0.045 * out * 0.5 + 0.035 * ledge + 0.014 * scar - 0.030 * cut + 0.002 * grain
    col *= (rnd.uniform(0.80, 1.18, 13)[k % 13] * (0.62 + 0.42 * ledge) * (1 - 0.45 * cut) * (1 + 0.07 * scar))[..., None]
    col = mix(col, np.ones(3) * lin((206, 162, 120)), smooth(0.2, 2.6, field(3.0, 58, 1, 40)) * smooth(0.9, 0.0, f) * 0.45)
    save("sandstone_rough", col, h, 4.0)


if __name__ == "__main__":
    sand()
    blocks()
    rough()
    for n in ("sand", "sandstone", "sandstone_rough"):
        print(n, [os.path.getsize(os.path.join(OUT, n + e)) // 1024 for e in (".jpg", "_normal.jpg")], "KB")
