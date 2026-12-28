"""The country round Kwaeso (act 4), from the user's own pictures (production/qa/reference/act4/savanna_river.jpg,
old_town.jpg): dry golden grass on red earth, baobabs and termite hills, a slow brown river out of the outer mountains
into a lake of reeds, and beyond it the dark forest with level ground for the old town.

The village stays where it is, and as high as it is; the ring road keeps its line, and runs over the new swells.

    python savanna.py [--map]       (numpy, scipy, opencv; after desert.py, on whose land it lies; --map draws /tmp/savanna.png)

Writes  game/data/savanna_land.bin   heights (float32), way mask (2 bytes) and water (1 byte) of the cells of `patch`
        game/data/dry_ground.png     what the ground is made of, for the desert and the savanna together (scripts/desert.gd):
                                     red sand, green red rock, blue loose sand or, in the savanna, forest floor, alpha savanna
        game/data/planted_savanna.json  every tree, bush and termite hill, one by one
All numbers that the game needs too are in game/data/savanna.json. Author: Claude (NAMAROTH).
"""
import json
import math
import os
import sys

import cv2
import numpy as np
from scipy import ndimage

import desert as D
from desert import DATA, RES, SIZE, STEP, curve, fbm, noise, smooth, to_line

CFG = json.load(open(os.path.join(DATA, "savanna.json")))


def land():
    """The baked land with the desert already on it."""
    h = np.fromfile(os.path.join(DATA, "height.bin"), "<f4").reshape(RES, RES).copy()
    m = np.fromfile(os.path.join(DATA, "mask.bin"), "u1").reshape(RES, RES, 2).copy()
    i0, j0, i1, j1 = [int((q + SIZE / 2) / STEP) for q in D.CFG["patch"]]
    raw = open(os.path.join(DATA, "desert_land.bin"), "rb").read()
    n = (i1 - i0 + 1) * (j1 - j0 + 1)
    h[j0:j1 + 1, i0:i1 + 1] = np.frombuffer(raw[:n * 4], "<f4").reshape(j1 - j0 + 1, -1)
    m[j0:j1 + 1, i0:i1 + 1] = np.frombuffer(raw[n * 4:], "u1").reshape(j1 - j0 + 1, -1, 2)
    return h, m


def weight(x, z):
    """How much of a place is savanna."""
    r = np.hypot(x, z)
    a = np.degrees(np.arctan2(z, x)) + 2.4 * fbm(x, z, 80, 105, 3)
    lo, hi = CFG["sector"]
    return smooth(lo[0], lo[1], a) * (1 - smooth(hi[0], hi[1], a)) * smooth(545, 580, r + 10 * fbm(x, z, 50, 109, 3)) * (1 - smooth(968, 1000, r + 12 * fbm(x, z, 40, 107, 3)))


def river(x, z):
    """Metres to the river's middle, how far along it, how wide it is there and how high its water stands."""
    line = curve(CFG["river"]["line"])
    d, along = to_line(x, z, line)
    total = sum(math.hypot(b[0] - a[0], b[1] - a[1]) for a, b in zip(line[:-1], line[1:]))
    half = CFG["river"]["wide"] * 0.5 * (1 + 0.14 * np.sin(along / 27.0) + 0.09 * np.sin(along / 11.3 + 1))
    top = CFG["river"]["top"][0] + (CFG["river"]["top"][1] - CFG["river"]["top"][0]) * along / total
    return d + 0.9 * fbm(x, z, 13, 141, 2), along, half, top, line, total


def forest(x, z, d):
    """How deep in the forest a place is, 0..1: beyond the river, as far as the mountains; and in strips along the water."""
    r, a = np.hypot(x, z), np.degrees(np.arctan2(z, x)) + 1.5 * fbm(x, z, 40, 151, 2)
    f = CFG["forest"]
    line = np.array(curve(CFG["river"]["line"]))
    ang, rad = np.degrees(np.arctan2(line[:, 1], line[:, 0])), np.hypot(line[:, 0], line[:, 1])
    o = np.argsort(ang)
    beyond = r - np.interp(np.degrees(np.arctan2(z, x)), ang[o], rad[o]) + 7 * fbm(x, z, 30, 153, 3)
    deep = smooth(8, 26, beyond) * smooth(f["from"], f["from"] + 4, a) * (1 - smooth(f["to"] - 5, f["to"], a)) * (1 - smooth(975, 1000, r))
    strip = np.exp(-((d - 13.0) / 6.0) ** 2) * smooth(0.38, 0.62, 0.5 + 0.5 * fbm(x, z, 34, 155, 2)) * 0.55
    return deep, np.maximum(deep, strip), beyond


def main():
    H, M = land()
    x0, z0, x1, z1 = CFG["patch"]
    i0, j0, i1, j1 = [int((q + SIZE / 2) / STEP) for q in (x0, z0, x1, z1)]
    h0, m0 = H[j0:j1 + 1, i0:i1 + 1].astype(np.float64), M[j0:j1 + 1, i0:i1 + 1].copy()
    z, x = np.mgrid[z0:z1 + 1:STEP, x0:x1 + 1:STEP]
    dry = weight(x, z)
    rim = np.minimum(np.minimum(x - x0, x1 - x), np.minimum(z - z0, z1 - z))
    dry = dry * smooth(2, 26, rim)
    r = np.hypot(x, z)
    road = ndimage.distance_transform_edt(m0[..., 0] < 60) * STEP
    v = CFG["village"]
    inside = np.hypot(x - v["at"][0], z - v["at"][1]) < v["r"] + 3
    pad, (pj, pi) = ndimage.distance_transform_edt(~inside, return_indices=True)
    pad = pad * STEP
    d, along, half, top, line, total = river(x, z)
    deep, wood, beyond = forest(x, z, d)
    L = CFG["lake"]
    dl = np.hypot(x - L["at"][0], z - L["at"][1]) + 5.0 * fbm(x, z, 26, 145, 2)
    # The country: from the village's height down to the river in long swells, and up again under the forest to the mountains.
    bank = d
    h = 3.6 + 4.8 * smooth(18, 78, bank) - 0.8 * smooth(-30, 30, beyond)
    h = h + 1.5 * fbm(x, z, 95, 111, 3) * smooth(10, 40, bank) + 0.45 * fbm(x, z, 24, 113, 3) + 0.9 * wood * fbm(x, z, 17, 115, 2)
    near = np.exp(-(pad / 30.0) ** 2)
    h = h * (1 - near) + ndimage.gaussian_filter(h0[pj, pi], 3) * near
    wall = smooth(9.0, 20.0, h0) * np.maximum(smooth(900, 925, r), 1 - smooth(560, 585, r))
    w = dry * (1 - wall)
    new = h0 * (1 - w) + np.maximum(h, h0 * smooth(900, 922, r)) * w
    # The road is smoothed along with the land it runs over.
    f = (1 - smooth(4, 16, road)) * smooth(0.0, 0.15, dry)
    new = new * (1 - f) + ndimage.gaussian_filter(new, 5) * f
    # The river's bed, its banks, the ford, the sandbanks and the lake it ends in.
    level = CFG["river"]["top"][1]
    bed = top - CFG["river"]["deep"] * (1 - np.clip(d / np.maximum(half, 1), 0, 1) ** 2.6)
    fo = CFG["ford"]
    ford = 1 - smooth(fo["r"] * 0.45, fo["r"] * 1.7, np.hypot(x - fo["at"][0], z - fo["at"][1]))
    bed = np.maximum(bed, (top - fo["deep"]) * ford + bed * (1 - ford))
    sand = np.zeros(x.shape)
    for s in CFG["sandbanks"]:
        c, q = math.cos(s["turn"]), math.sin(s["turn"])
        dx, dz = x - s["at"][0], z - s["at"][1]
        e = np.hypot((dx * c - dz * q) / s["size"][0], (dx * q + dz * c) / s["size"][1]) + 0.18 * fbm(x, z, 12, 147, 2)
        sand = np.maximum(sand, 1 - smooth(0.45, 1.05, e))
    bed = bed * (1 - sand) + (top + 0.28) * sand
    out = d - half
    side = top + 0.10 + np.clip(out, 0, None) * (4.5 * smooth(930, 975, r) + 0.36 + 0.30 * (0.5 + 0.5 * noise(x, z, 19, 149)) - 0.24 * np.maximum(ford, sand)) + (np.clip(out - 60, 0, None) / 9.0) ** 2
    cut = np.where(out < 0, np.minimum(bed, top + 0.35), side)
    new = np.where(dl > L["r"] * 0.7, np.where(out < 0, cut, np.minimum(new, cut)), new)
    lake = np.where(dl < L["r"], level - L["deep"] * (1 - (dl / L["r"]) ** 2) + 0.02, level + 0.1 + (dl - L["r"]) * 0.22 + (np.clip(dl - L["r"] - 25, 0, None) / 9.0) ** 2)
    new = np.where(dl < L["r"], np.minimum(lake, new), np.minimum(new, np.maximum(lake, level + 0.1)))
    # The lip the river leaps from: a notch in the mountain wall.
    (tx, ty, tz), (bx, _, bz) = CFG["fall"]["top"], CFG["fall"]["bottom"]
    n = math.hypot(tx - bx, tz - bz)
    ux, uz = (tx - bx) / n, (tz - bz) / n
    s, c = (x - tx) * ux + (z - tz) * uz - CFG["fall"]["lip"], np.abs((x - tx) * uz - (z - tz) * ux)
    notch = ty - 0.7 + np.clip(s, 0, None) * 0.55 + np.clip(c - CFG["fall"]["width"] * 0.5, 0, None) * 2.2
    new = np.where((s > -0.5) & (s < 60), np.minimum(new, notch), new)
    # Footpaths, trodden into the grass.
    for way in CFG["ways"]:
        dw, _ = to_line(x, z, curve(way["line"]))
        t = 1 - smooth(way["wide"] * 0.5, way["wide"] * 0.5 + 2.0, dw + 0.5 * noise(x, z, 5, 171))
        m0[..., 0] = np.maximum(m0[..., 0], (t * 255 * (out > 0)).astype(np.uint8))
        f = (1 - smooth(2, 10, dw)) * (out > 4)
        new = new * (1 - f) + ndimage.gaussian_filter(new, 3) * f
    for yard in CFG["yards"]:
        t = 1 - smooth(yard["r"] - 3.0, yard["r"] + 1.0, np.hypot(x - yard["at"][0], z - yard["at"][1]) + 2.2 * noise(x, z, 7, 175))
        m0[..., 0] = np.maximum(m0[..., 0], (t * 205).astype(np.uint8))
    # Level ground for what is built.
    for p in CFG["level"]:
        q = np.hypot(x - p["at"][0], z - p["at"][1]) - p["r"]
        w = 1 - smooth(0, p["out"], q)
        new = new * (1 - w) + (p["y"] + 0.06 * fbm(x, z, 9, 161, 2)) * w
    new = np.where(inside, h0, new)
    water = ((new < top) & (d < half + 7)) | ((new < level) & (dl < L["r"] + 6))
    m0[..., 1] = np.where(water, 255, m0[..., 1])
    with open(os.path.join(DATA, "savanna_land.bin"), "wb") as f:
        f.write(new.astype("<f4").tobytes())
        f.write(m0.astype("u1").tobytes())
        f.write(water.astype("u1").tobytes())
    gz, gx = np.gradient(new, STEP)
    on = m0[..., 0] > 120
    print("patch %d x %d cells, from %.1f to %.1f m; the road climbs %.2f at most; %d cells of water" % (new.shape[1], new.shape[0], new.min(), new.max(), np.hypot(gx, gz)[on & (dry > 0.2)].max(), water.sum()))
    # The river as the game draws it (Water.add_river): its surface a little wider than its bed, hidden by the banks.
    pts, run, last = [], 0.0, None
    for k, p in enumerate(line):
        if last is not None:
            run += math.hypot(p[0] - last[0], p[1] - last[1])
        last = p
        if k % 3 == 0 or k == len(line) - 1:
            y = CFG["river"]["top"][0] + (CFG["river"]["top"][1] - CFG["river"]["top"][0]) * run / total
            pts.append([round(p[0], 2), round(p[1], 2), round(y - CFG["river"]["deep"], 3)])
    ground(new, dry, x0, z0)
    rows = plant(x, z, new, dry, deep, wood, beyond, road, pad, d, half, dl, water, sand)
    with open(os.path.join(DATA, "savanna_river.json"), "w") as f:
        json.dump({"_comment": "Written by tools/world_generation/savanna.py.", "points": pts}, f, separators=(",", ":"))
    if "--map" in sys.argv:
        draw(x, z, new, m0, dry, wood, water, sand, rows)


def ground(new, dry, x0, z0):
    gx0, gz0, gx1, gz1 = CFG["ground"]
    Z, X = np.mgrid[gz0 + 2:gz1:4, gx0 + 2:gx1:4]
    out = np.zeros(X.shape + (4,), np.uint8)
    sand = cv2.imread(os.path.join(DATA, "desert_ground.png"))
    dx, dz = int((D.CFG["ground"][0] - gx0) / 4), int((D.CFG["ground"][1] - gz0) / 4)
    out[dz:dz + sand.shape[0], dx:dx + sand.shape[1], :3] = sand
    dn = river(X, Z)[0]
    s = weight(X, Z)
    wood = forest(X, Z, dn)[1]
    out[..., 3] = (s * 255).astype(np.uint8)
    out[..., 0] = np.maximum(out[..., 0], (np.clip(wood, 0, 1) * 255 * (s > 0.02) * (out[..., 2] < 40)).astype(np.uint8))
    cv2.imwrite(os.path.join(DATA, "dry_ground.png"), out)
    print("ground picture", out.shape)


def plant(x, z, h, dry, deep, wood, beyond, road, pad, d, half, dl, water, sand):
    """Every tree, bush and termite hill, one by one. In an order that lets phones leave out the last of them."""
    rnd = np.random.default_rng(177)
    gz, gx = np.gradient(h, STEP)
    tilt = np.hypot(gx, gz)
    level = 1 - smooth(0.30, 0.55, ndimage.maximum_filter(tilt, 3))
    town = CFG["level"][0]
    old = np.hypot(x - town["at"][0], z - town["at"][1])
    path = np.full(x.shape, 1e9)
    for way in CFG["ways"]:
        path = np.minimum(path, to_line(x, z, curve(way["line"]))[0])
    tracks = np.minimum(road, path)
    wet = ndimage.distance_transform_edt(~water) * STEP
    ok = (dry > 0.6) & ~water & (pad > 12) & (h < 40)
    groves = 0.5 + 0.5 * fbm(x, z, 60, 181, 3)
    out = d - half
    bank = np.exp(-((wet - 5.0) / 6.0) ** 2) * (1 - sand)
    open_ = 1 - smooth(0.15, 0.5, wood)
    rows, taken = {}, []

    def strew(kind, many, share, gap, size, among=None):
        p = np.clip(np.where(ok, share, 0), 0, None).ravel()
        p = p / p.sum()
        got = rows.setdefault(kind, [])
        near = taken if among is None else []
        for k in rnd.choice(p.size, many * 8, p=p):
            if len(got) >= many:
                break
            X, Z = x.ravel()[k] + rnd.uniform(-1, 1), z.ravel()[k] + rnd.uniform(-1, 1)
            if any((X - a) ** 2 + (Z - b) ** 2 < ((gap + g) / 2) ** 2 for a, b, g in near):
                continue
            near.append((X, Z, gap))
            got.append([round(float(X), 2), round(float(Z), 2), round(float(rnd.uniform(0, 6.283)), 2), round(float(rnd.uniform(*size)), 2)])
    off = smooth(5.5, 9, tracks)
    clear = smooth(town["r"] - 4, town["r"] + 3, old)
    strew("baobab", 21, off * smooth(9, 14, tracks) * open_ * level * smooth(14, 26, wet) * (0.3 + np.exp(-((tracks - 24) / 16.0) ** 2)), 40.0, (0.82, 1.12))
    strew("kapok", 330, off * clear * smooth(0.55, 0.8, deep) * (1 - smooth(0.65, 0.95, tilt)) * smooth(3, 7, wet), 9.4, (0.95, 1.5))
    strew("kapok", 390, off * clear * smooth(0.25, 0.45, wood) * level * smooth(2, 5, wet), 9.0, (0.6, 0.85))
    strew("palm", 88, off * clear * level * (1.0 * bank + 0.05 * wood * (deep < 0.5) + 0.8 * np.exp(-((pad - 20) / 6.0) ** 2) * (beyond < -60)), 5.0, (0.7, 1.1))
    strew("acacia", 92, off * open_ * level * smooth(6, 12, wet) * (0.12 + 1.3 * smooth(0.45, 0.75, groves)), 13.0, (0.7, 1.15))
    strew("termite_a", 46, smooth(4, 6.5, tracks) * open_ * level * smooth(9, 16, wet) * (0.4 + 2.0 * np.exp(-((tracks - 9) / 6.0) ** 2)), 15.0, (0.8, 1.45))
    strew("termite_b", 34, smooth(4, 6.5, tracks) * open_ * level * smooth(9, 16, wet), 15.0, (0.7, 1.3))
    strew("thorn", 210, smooth(3, 5.5, tracks) * open_ * (1 - smooth(0.6, 0.8, tilt)) * smooth(3, 7, wet) * (0.25 + smooth(0.40, 0.72, groves) + 0.8 * bank), 4.5, (0.6, 1.2))
    under = smooth(2.2, 4.0, tracks) * smooth(0.12, 0.5, wood) * (1 - smooth(0.7, 0.95, tilt)) * smooth(1.0, 3.5, wet) * smooth(town["r"] - 13, town["r"] - 3, old)
    strew("broad", 1150, under * (0.35 + 1.0 * np.exp(-((path - 6) / 6.0) ** 2) + 0.7 * smooth(0.45, 0.7, 0.5 + 0.5 * fbm(x, z, 22, 185, 2)) + 0.8 * bank), 2.5, (0.7, 1.35), "under")
    tx, tz = CFG["tree"]["at"]
    for r in rows["kapok"]:          # none of them stands as high as the old one
        r[3] = round(r[3] * (0.70 + 0.22 * float(smooth(35, 110, math.hypot(r[0] - tx, r[1] - tz)))), 2)
    with open(os.path.join(DATA, "planted_savanna.json"), "w") as f:
        f.write('{"_comment":"Written by tools/world_generation/savanna.py: x, z, turn, size of every tree, bush and termite hill round Kwaeso, in an order that lets phones leave out the last of them.","phones":0.8,"kinds":{\n')
        f.write(",\n".join('"%s":%s' % (k, json.dumps(v, separators=(",", ":"))) for k, v in rows.items()) + "}}\n")
    print("planted", {k: len(v) for k, v in rows.items()})
    return rows


def draw(x, z, h, m, dry, wood, water, sand, rows):
    gz, gx = np.gradient(h, STEP)
    sh = np.clip(0.75 - 0.75 * gx - 0.75 * gz, 0.15, 1.25)[..., None]
    c = np.array((90, 140, 110)) * (1 - dry[..., None]) + np.array((80, 170, 215)) * dry[..., None]
    c = c * (1 - 0.8 * (wood * dry)[..., None]) + np.array((30, 75, 35)) * 0.8 * (wood * dry)[..., None]
    c = np.where((np.hypot(gx, gz) > 0.75)[..., None], np.array((95, 100, 105)), c)
    c = np.where((m[..., 0] > 120)[..., None], np.array((60, 90, 190)), c)
    c = np.where(water[..., None], np.array((70, 90, 110)), c)
    k = 1.6
    im = cv2.resize(np.clip(c * sh, 0, 255).astype(np.uint8), None, fx=2 * k, fy=2 * k, interpolation=cv2.INTER_LINEAR)
    P = lambda a, b: (int((a - x[0, 0]) * k), int((b - z[0, 0]) * k))
    dots = {"baobab": ((60, 70, 110), 8), "kapok": ((20, 60, 20), 5), "palm": ((40, 200, 40), 3), "acacia": ((30, 110, 60), 4), "termite_a": ((40, 40, 200), 3), "termite_b": ((60, 60, 200), 2), "thorn": ((60, 120, 110), 1), "broad": ((60, 150, 50), 1)}
    for n, (col, s) in dots.items():
        for r in rows.get(n, []):
            cv2.circle(im, P(r[0], r[1]), s, col, -1 if s < 5 else 2)
    for q in range(200, 900, 50):
        cv2.putText(im, str(q), P(q, z[0, 0] + 8), 0, 0.4, (255, 255, 255), 1)
    for q in range(350, 960, 50):
        cv2.putText(im, str(q), P(x[0, 0], q), 0, 0.4, (255, 255, 255), 1)
    t = CFG["tree"]["at"]
    cv2.circle(im, P(*t), int(10 * k), (0, 0, 255), 2)
    cv2.imwrite("/tmp/savanna.png", im)


if __name__ == "__main__":
    main()
