"""The desert of Kesargarh (act 3): the land east of the ring road's green, from the user's own pictures
(production/qa/reference/act3/desert.jpg, jharna_above.jpg).

Nothing that stands there moves: the ring road, the ways to the fort and the fort's own ground keep their height. Round
them the green plain becomes sand and gravel with a dry river, dunes, table mountains against the outer wall, the level
ground Jharna stands on (with the hole for its well), and the round the Bearer walks.

    python desert.py [--map]        (numpy, scipy, opencv; --map draws /tmp/desert.png)

Writes  game/data/desert_land.bin   heights (float32) and way mask (2 bytes) of the cells of `patch`, row by row
        game/data/desert_ground.png which ground is sand (red), red rock (green), dune (blue), 4 m to a pixel of `ground`
        game/data/planted_desert.json  trees, bushes and stones, one by one
All numbers that the game needs too are in game/data/desert.json. Author: Claude (NAMAROTH).
"""
import json
import math
import os
import sys

import cv2
import numpy as np
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "..", "..", "game", "data")
RES, STEP, SIZE = 1025, 2.0, 2048.0
CFG = json.load(open(os.path.join(DATA, "desert.json")))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def noise(x, z, scale, seed):
    """Smooth noise in -1..1, the same at the same place whatever grid asks."""
    rnd = np.random.default_rng(seed).normal(0, 1, (257, 257)).astype(np.float32)
    u, v = (x / scale) % 256, (z / scale) % 256
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b = u - i, v - j
    a, b = a * a * a * (a * (a * 6 - 15) + 10), b * b * b * (b * (b * 6 - 15) + 10)
    i1, j1 = (i + 1) % 256, (j + 1) % 256
    r = (rnd[j, i] * (1 - a) + rnd[j, i1] * a) * (1 - b) + (rnd[j1, i] * (1 - a) + rnd[j1, i1] * a) * b
    return np.clip(r * 0.8, -1, 1)


def fbm(x, z, scale, seed, n=4, gain=0.5):
    out, k, tot = 0, 1.0, 0
    for o in range(n):
        c, s = math.cos(o * 0.9), math.sin(o * 0.9)
        out = out + k * noise(x * c - z * s, x * s + z * c, scale / 2 ** o, seed + o * 17)
        tot += k
        k *= gain
    return out / tot


def to_line(x, z, pts):
    """Metres to a line, and how far along it."""
    best, along, run = np.full(x.shape, 1e9), np.zeros(x.shape), 0.0
    for (ax, az), (bx, bz) in zip(pts[:-1], pts[1:]):
        L = math.hypot(bx - ax, bz - az)
        t = np.clip(((x - ax) * (bx - ax) + (z - az) * (bz - az)) / (L * L), 0, 1)
        d = np.hypot(x - ax - t * (bx - ax), z - az - t * (bz - az))
        along = np.where(d < best, run + t * L, along)
        best = np.minimum(best, d)
        run += L
    return best, along


def curve(pts, closed=False, step=3.0):
    """Catmull-Rom through the points."""
    p = [np.array(q, float) for q in pts]
    p = [p[-1]] + p + [p[0], p[1]] if closed else [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for a, b, c, d in zip(p[:-3], p[1:-2], p[2:-1], p[3:]):
        n = max(2, int(np.linalg.norm(c - b) / step))
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    out.append(tuple(p[-2]))
    return out


def weights(x, z):
    """How much of a place is desert ground, and how much its rock is red."""
    r = np.hypot(x, z)
    a = np.degrees(np.arctan2(z, x)) + 2.6 * fbm(x, z, 90, 5, 3)
    lo, hi = CFG["sector"]
    side = smooth(lo[0], lo[1], a) * (1 - smooth(hi[0], hi[1], a))
    e = 14 * fbm(x, z, 50, 9, 3)
    return side * smooth(576, 616, r + e), side * smooth(520, 566, r + e)


def dunes(x, z, amp, wave):
    """Long backs with a soft side to the wind and a steep one away from it."""
    w = 11.0 * fbm(x, z, 70, 31, 2) + 3.0 * noise(x, z, 23, 33)
    d = x * 0.86 + z * 0.51
    p = ((d + w) / wave) % 1.0
    up = np.where(p < 0.76, smooth(0.0, 0.78, p), 1 - smooth(0.74, 1.0, p))
    lumps = np.clip(0.62 + 0.75 * noise(x * 0.51 - z * 0.86, x * 0.86 + z * 0.51, 34, 35), 0.12, 1.25)
    return amp * up * lumps


def mesas(x, z, h):
    """Table mountains: a long foot of rubble, a sheer wall with a ledge in it, a flat top."""
    rock = np.zeros(x.shape)
    for k, m in enumerate(CFG["mesas"]):
        c, s = math.cos(m.get("turn", 0.0)), math.sin(m.get("turn", 0.0))
        dx, dz = x - m["at"][0], z - m["at"][1]
        u, v = (dx * c - dz * s) / m["size"][0], (dx * s + dz * c) / m["size"][1]
        d = np.hypot(u, v)
        mean = (m["size"][0] + m["size"][1]) / 2
        ang = np.arctan2(v, u)
        # buttresses and gullies: the wall is cut back in folds that run down it
        fold = np.abs(noise(ang * 6.0 + k * 9, d * 0.9 + k, 1.0, 51 + k))
        edge = d + (0.16 * fbm(x, z, 34, 53 + k, 3) + (0.17 * fold - 0.05)) * min(1.0, 34 / mean)
        far = (edge - 1.0) * mean                       # metres outside the foot of the wall
        H = m["high"]
        foot = 0.30 * H * np.clip(1 - far / (1.05 * H), 0, 1) ** 1.7
        wall1, wall2 = 1 - smooth(-2.6, 0.6, far), 1 - smooth(-10.0, -7.2, far + 2.0 * fbm(x, z, 16, 57 + k, 2))
        body = np.where(far > 0.6, foot, 0.30 * H + wall1 * 0.40 * H + wall2 * 0.30 * H)
        body = body + wall2 * 1.3 * fbm(x, z, 26, 58 + k, 3) + (far > 0) * np.clip(1 - far / H, 0, 1) * 1.1 * fbm(x, z, 9, 60 + k, 2)
        base = m.get("base", 5.0)
        up = base + body
        t = np.clip(1.25 - far / (1.05 * H), 0, 1)
        h = np.where(up > h, h + (up - h) * np.clip(t * 1.6, 0, 1), h)
        rock = np.maximum(rock, (1 - smooth(-1, 0.75 * H, far)))
    return h, rock


def rect(x, z, c, half, rot):
    """Metres outside a turned rectangle (negative inside)."""
    dx, dz = x - c[0], z - c[1]
    u = np.abs(dx * math.cos(rot) - dz * math.sin(rot)) - half[0]
    v = np.abs(dx * math.sin(rot) + dz * math.cos(rot)) - half[1]
    return np.hypot(np.maximum(u, 0), np.maximum(v, 0)) + np.minimum(np.maximum(u, v), 0)


def main():
    H0 = np.fromfile(os.path.join(DATA, "height.bin"), "<f4").reshape(RES, RES)
    M0 = np.fromfile(os.path.join(DATA, "mask.bin"), "u1").reshape(RES, RES, 2)
    x0, z0, x1, z1 = CFG["patch"]
    i0, j0, i1, j1 = [int((q + SIZE / 2) / STEP) for q in (x0, z0, x1, z1)]
    h0, m0 = H0[j0:j1 + 1, i0:i1 + 1].astype(np.float64), M0[j0:j1 + 1, i0:i1 + 1].copy()
    z, x = np.mgrid[z0:z1 + 1:STEP, x0:x1 + 1:STEP]
    sand, _ = weights(x, z)
    # The patch ends where the land is as it was.
    rim = np.minimum(np.minimum(x - x0, x1 - x), np.minimum(z - z0, z1 - z))
    sand = sand * smooth(2, 26, rim)
    road = ndimage.distance_transform_edt(m0[..., 0] < 60) * STEP
    fort = CFG["keep"][0]
    keep = np.maximum(1 - smooth(5.0, 24.0, road), 1 - smooth(8.0, 34.0, rect(x, z, fort["at"], fort["half"], fort["rot"])))
    wall = smooth(9.0, 22.0, h0)                          # the mountains keep their shape
    # The plain: long low swells, gravel fans, and the wind's work.
    h = 0.55 * h0 + 1.6 + 2.1 * fbm(x, z, 120, 11, 3) + 0.55 * fbm(x, z, 26, 13, 3)
    blue = np.zeros(x.shape)
    for d in CFG["dunes"]:
        e = np.hypot((x - d["at"][0]) / d["size"][0], (z - d["at"][1]) / d["size"][1]) + 0.22 * fbm(x, z, 40, 21, 2)
        w = 1 - smooth(0.62, 1.06, e)
        h += w * dunes(x, z, d["high"], d["wave"])
        blue = np.maximum(blue, 1 - smooth(0.8, 1.15, e))
    h, red = mesas(x, z, h)
    # The dry river.
    line = curve(CFG["river"]["line"])
    d, along = to_line(x, z, line)
    wide = CFG["river"]["wide"] * (1 + 0.28 * np.sin(along / 21.0) + 0.16 * np.sin(along / 8.3 + 1))
    d = d + 1.4 * fbm(x, z, 11, 41, 2)
    ends = smooth(0, 40, along) * (1 - smooth(along.max() - 45, along.max(), along))
    bed = (1 - smooth(wide * 0.62, wide * 1.12, d)) * ends
    deep = CFG["river"]["deep"] * (1 - 0.72 * (1 - smooth(7, 26, road)))
    low = np.minimum(h, ndimage.gaussian_filter(h, 9)) - deep + 0.18 * fbm(x, z, 7, 43, 2)
    h = h * (1 - bed) + low * bed
    # The Bearer's round: level across, a little trodden in.
    walk = curve(CFG["round"]["line"], True)
    dr, _ = to_line(x, z, walk)
    flat = ndimage.gaussian_filter(h, 6)
    w = 1 - smooth(5.5, 15.0, dr)
    h = h * (1 - w) + (flat - 0.25) * w
    # What it was, what it is.
    w = sand * (1 - keep) * (1 - wall * (1 - np.clip(red * 1.5, 0, 1)))
    new = h0 * (1 - w) + h * w
    # Roads are cut through the river's banks, not through its bed.
    ford = (1 - smooth(3.0, 16.0, road)) * bed * 0.55
    new -= ford * smooth(0.2, 0.6, sand)
    # Level ground for what is built.
    for p in CFG["level"]:
        q = rect(x, z, p["at"], p["half"], p["rot"]) if "half" in p else np.hypot(x - p["at"][0], z - p["at"][1]) - p["r"]
        w = 1 - smooth(0, p["out"], q)
        y = p["y"] if "y" in p else float(np.median(new[q < 0]))
        new = new * (1 - w) + y * w
    y = CFG["well"]["y"]
    q = rect(x, z, CFG["well"]["at"], (CFG["well"]["hole"],) * 2, CFG["well"]["rot"])
    # Ways: to Jharna, and where the Bearer walks (worn, not a road).
    for way in CFG["ways"]:
        d, _ = to_line(x, z, curve(way["line"]))
        t = 1 - smooth(way["wide"] * 0.5, way["wide"] * 0.5 + 2.2, d + 0.5 * noise(x, z, 5, 71))
        m0[..., 0] = np.maximum(m0[..., 0], (t * 255).astype(np.uint8))
        f = (1 - smooth(3, 14, d)) * (q > 6)
        new = new * (1 - f) + ndimage.gaussian_filter(new, 4) * f
    new = np.where(q < 0, y - CFG["well"]["deep"], new)          # (last: nothing may be smoothed into the hole)
    t = (1 - smooth(3.5, 7.5, dr + 1.5 * noise(x, z, 9, 73))) * 0.40
    m0[..., 0] = np.maximum(m0[..., 0], (t * 255).astype(np.uint8))
    with open(os.path.join(DATA, "desert_land.bin"), "wb") as f:
        f.write(new.astype("<f4").tobytes())
        f.write(m0.astype("u1").tobytes())
    print("patch %d x %d cells, from %.1f to %.1f m; %.1f %% changed" % (new.shape[1], new.shape[0], new.min(), new.max(), 100 * (np.abs(new - h0) > 0.05).mean()))
    # The picture of the ground, over the mountains too.
    gx0, gz0, gx1, gz1 = CFG["ground"]
    Z, X = np.mgrid[gz0 + 2:gz1:4, gx0 + 2:gx1:4]
    s2, r2 = weights(X, Z)
    out = np.zeros(X.shape + (3,), np.uint8)
    out[..., 2] = (s2 * 255).astype(np.uint8)
    out[..., 1] = (r2 * 255).astype(np.uint8)
    far = ndimage.map_coordinates(blue, [(Z - z0) / STEP, (X - x0) / STEP], order=1, mode="constant")
    b2 = ndimage.map_coordinates(bed, [(Z - z0) / STEP, (X - x0) / STEP], order=1, mode="constant")
    swept = 0.36 * (1 - smooth(46, 62, np.hypot(X - CFG["well"]["at"][0], Z - CFG["well"]["at"][1])))      # little grows in Jharna's streets
    shop = CFG["level"][1]
    swept = np.maximum(swept, 0.36 * (1 - smooth(0, 5, rect(X, Z, shop["at"], shop["half"], shop["rot"]))))                              # nor where a street has feet on it
    out[..., 0] = (np.clip(np.maximum(np.maximum(far, b2 * 0.7), swept), 0, 1) * 255).astype(np.uint8)
    cv2.imwrite(os.path.join(DATA, "desert_ground.png"), out)
    print("ground picture", out.shape)
    rows = plant(x, z, new, sand, red, bed, blue, road, dr)
    if "--map" in sys.argv:
        draw(x, z, new, m0, sand, red, bed, rows)
    return x, z, new, m0, sand, red, bed, blue, road, dr


def plant(x, z, h, sand, red, bed, blue, road, dr):
    """Every tree, bush and stone, one by one. In an order that lets phones leave out the last of them."""
    rnd = np.random.default_rng(77)
    gz, gx = np.gradient(h, STEP)
    tilt = np.hypot(gx, gz)
    fort, shop = CFG["keep"][0], CFG["level"][1]
    clear = np.minimum(rect(x, z, fort["at"], fort["half"], fort["rot"]), rect(x, z, shop["at"], shop["half"], shop["rot"]) + 4)
    town = np.hypot(x - CFG["well"]["at"][0], z - CFG["well"]["at"][1])
    river = ndimage.distance_transform_edt(bed < 0.35) * STEP
    foot = np.clip(red * 1.6, 0, 1) * smooth(0.10, 0.30, tilt) * (1 - smooth(0.62, 0.9, tilt))     # the rubble under the walls
    ok = (sand > 0.75) & (clear > 7)
    groves = 0.5 + 0.5 * fbm(x, z, 60, 81, 3)
    rows, taken = {}, []

    def strew(kind, many, share, gap, size, among=None):
        """Throws `many` of them where `share` (0..1 for every cell) lets them stand, `gap` metres from each other."""
        p = np.clip(np.where(ok, share, 0), 0, None).ravel()
        p = p / p.sum()
        out = rows.setdefault(kind, [])
        near = taken if among is None else []
        for k in rnd.choice(p.size, many * 6, p=p):
            if len(out) >= many:
                break
            X, Z = x.ravel()[k] + rnd.uniform(-1, 1), z.ravel()[k] + rnd.uniform(-1, 1)
            if any((X - a) ** 2 + (Z - b) ** 2 < max(gap, g) ** 2 for a, b, g in near):
                continue
            near.append((X, Z, gap))
            out.append([round(float(X), 2), round(float(Z), 2), round(float(rnd.uniform(0, 6.283)), 2), round(float(rnd.uniform(*size)), 2)])

    off_road, walk = smooth(5, 9, road), smooth(9, 13, dr)
    bank = np.exp(-((river - 5.0) / 7.0) ** 2)
    level = 1 - smooth(0.20, 0.40, ndimage.maximum_filter(tilt, 3))
    away = smooth(56, 64, town)
    strew("palm", 26, off_road * walk * away * level * (bank * (x < 760) + 0.9 * np.exp(-((clear - 14) / 9.0) ** 2) * (x > 640)) * (bed < 0.1), 5.5, (0.8, 1.15))
    strew("acacia", 150, off_road * walk * away * level * (0.10 + 1.4 * smooth(0.45, 0.75, groves) + 1.6 * bank) * (1 - 0.94 * blue) * (bed < 0.1), 11.0, (0.72, 1.25))
    strew("thorn", 420, smooth(2.5, 5, road) * smooth(5, 8, dr) * smooth(54, 66, town) * (1 - smooth(0.6, 0.8, tilt)) * (0.25 + smooth(0.40, 0.72, groves) + 1.2 * bank + 1.1 * foot) * (1 - 0.86 * blue) * (1 - 0.8 * bed), 3.4, (0.6, 1.25))
    stony = (0.10 + 5.0 * foot + 0.8 * bank + 0.5 * smooth(0.6, 0.8, 0.5 + 0.5 * fbm(x, z, 30, 83, 2))) * (1 - blue) * smooth(53, 62, town)
    strew("desert_boulder", 60, stony * off_road * walk * (foot > 0.05), 5.0, (0.8, 2.6), "stones")
    strew("desert_rock", 330, stony * smooth(3.5, 6, road) * smooth(6, 9, dr), 1.6, (0.9, 3.2), "stones")
    strew("desert_stones", 1100, (stony * smooth(1.5, 3, road) + 0.05) * (town > 36), 0.7, (0.5, 1.7), "stones")
    # The stones that mark the ring road when the sand has gone over it, now on one side, now on the other.
    edge = (road > 2.2) & (road < 4.0) & (sand > 0.8) & (clear > 0) & (tilt < 0.35) & (x > 600)
    spots, marks = np.argwhere(edge), []
    for j, i in spots[rnd.permutation(len(spots))]:
        X, Z = float(x[j, i]), float(z[j, i])
        if all(math.hypot(X - a, Z - b) > 11.5 for a, b, *_ in marks) and rnd.random() < 0.8:
            marks.append([round(X, 2), round(Z, 2), round(float(rnd.uniform(0, 6.283)), 2), round(float(rnd.uniform(0.8, 1.2)), 2)])
    rows["way_stone"] = marks
    # Where something was built since: whatever would stand there goes, and everything else stays where it stood.
    for p in CFG["level"]:
        if "bare" in p:
            inside = lambda r: float(rect(np.float64(r[0]), np.float64(r[1]), p["at"], p["half"], p["rot"]) if "half" in p else math.hypot(r[0] - p["at"][0], r[1] - p["at"][1]) - p["r"]) < p["bare"]
            rows = {k: [r for r in v if not inside(r)] for k, v in rows.items()}
    with open(os.path.join(DATA, "planted_desert.json"), "w") as f:
        f.write('{"_comment":"Written by tools/world_generation/desert.py: x, z, turn, size of every tree, bush and stone of the desert, in an order that lets phones leave out the last of them.","phones":0.75,"kinds":{\n')
        f.write(",\n".join('"%s":%s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in rows.items()) + "}}\n")
    print("planted", {k: len(v) for k, v in rows.items()})
    return rows


def draw(x, z, h, m, sand, red, bed, rows):
    gz, gx = np.gradient(h, STEP)
    sh = np.clip(0.75 - 0.55 * gx - 0.55 * gz, 0.15, 1.25)[..., None]
    c = np.array((90, 140, 110)) * (1 - sand[..., None]) + np.array((130, 185, 215)) * sand[..., None]
    slope = np.hypot(gx, gz)
    c = np.where((slope > 0.75)[..., None], np.array((70, 95, 160)), c)
    c = np.where((m[..., 0] > 120)[..., None], np.array((90, 130, 160)), c)
    im = cv2.resize(np.clip(c * sh, 0, 255).astype(np.uint8), None, fx=3, fy=3, interpolation=cv2.INTER_LINEAR)
    dots = {"palm": (40, 200, 40), "acacia": (30, 90, 30), "thorn": (60, 120, 110), "desert_boulder": (40, 40, 120), "desert_rock": (60, 60, 140)}
    for k, c in dots.items():
        for r in rows[k]:
            cv2.circle(im, (int((r[0] - x[0, 0]) * 1.5), int((r[1] - z[0, 0]) * 1.5)), {"palm": 3, "acacia": 4}.get(k, 1), c, -1)
    for q in range(550, 960, 50):
        cv2.putText(im, str(q), (int((q - x[0, 0]) * 1.5), 12), 0, 0.4, (255, 255, 255), 1)
    for q in range(-400, 440, 50):
        cv2.putText(im, str(q), (2, int((q - z[0, 0]) * 1.5)), 0, 0.4, (255, 255, 255), 1)
    cv2.imwrite("/tmp/desert.png", im)


if __name__ == "__main__":
    main()
