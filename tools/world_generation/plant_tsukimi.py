"""Sets the trees of Tsukimi's valley, of the pass up to it and of the bamboo the road goes through,
one by one, into game/data/planted.json (Vegetation._planted).

    python3 tools/world_generation/plant_tsukimi.py [picture.png]

Run it after tools/bake_world.gd. The rules are below, in the valley's own frame (x right, z back
towards the pass; game/data/tsukimi.json): wooded slopes with their outcrops left bare, bamboo on
both sides of the temple stair and along the first of the road, big pines as a frame for the first
view of the lake, and nothing on the ways, the shore, the court or the houses' ground.
Author: Claude (NAMAROTH).
"""
import json
import math
import os
import random
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HERE, "../../game/data/")
RES, STEP, HALF = 1025, 2.0, 1024.0
T = json.load(open(DATA + "tsukimi.json", encoding="utf-8"))
H = np.fromfile(DATA + "height.bin", np.float32).reshape(RES, RES)
TROD = np.fromfile(DATA + "mask.bin", np.uint8).reshape(RES, RES, 2).max(2)
CX, CZ = T["center"]
COS, SIN = math.cos(T["yaw"]), math.sin(T["yaw"])
RND = random.Random(20261224)


def world(x, z):
    return CX + x * COS + z * SIN, CZ - x * SIN + z * COS


def height(x, z):
    X, Z = world(x, z)
    u, v = (X + HALF) / STEP, (Z + HALF) / STEP
    i, j = min(max(int(u), 0), RES - 2), min(max(int(v), 0), RES - 2)
    fx, fz = u - i, v - j
    return float((H[j, i] * (1 - fx) + H[j, i + 1] * fx) * (1 - fz) + (H[j + 1, i] * (1 - fx) + H[j + 1, i + 1] * fx) * fz)


def steep(x, z, e=2.0):
    """Degrees."""
    gx = (height(x + e, z) - height(x - e, z)) / (2 * e)
    gz = (height(x, z + e) - height(x, z - e)) / (2 * e)
    return math.degrees(math.atan(math.hypot(gx, gz)))


def rounded(line):
    line = [tuple(p[:2]) for p in line]
    for _ in range(3):
        out = [line[0]]
        for k in range(len(line) - 1):
            for t in (0.25, 0.75):
                if (k == 0 and t < 0.5) or (k == len(line) - 2 and t > 0.5):
                    continue
                out.append(tuple(line[k][i] + (line[k + 1][i] - line[k][i]) * t for i in (0, 1)))
        out.append(line[-1])
        line = out
    return line


def off(line, x, z):
    best = min((math.hypot(x - p[0], z - p[1]) for p in line), default=1e9)
    for (ax, az), (bx, bz) in zip(line, line[1:]):
        dx, dz = bx - ax, bz - az
        t = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / max(dx * dx + dz * dz, 1e-9)))
        best = min(best, math.hypot(x - ax - dx * t, z - az - dz * t))
    return best


ROAD = rounded(T["pass"])
PATHS = [rounded(p) for p in T["paths"]]
HOUSES = [(x, z, yaw, 6.2 if n in ("Hearth", "Halfburnt") else 5.2, 4.9) for n, x, z, yaw in T.get("houses", [])]
HOUSES += [(q[1], q[2], q[3], (q[4] if len(q) > 4 else 2.0) / 2 + 0.6, 1.4) for q in T.get("things", [])]
HOUSES += [(x + math.sin(way) * long / 2, z + math.cos(way) * long / 2, way, 1.6, long / 2 + 1.0) for x, z, way, long in T.get("jetties", [])]
HOUSES += [(x, z, yaw, 1.2, 2.8) for x, z, yaw in T.get("boats", [])]
VILLAGE = [(-7, 68), (-7, 50), (-24, 47), (-44, 42), (-58, 28), (-61, 10)], [(-7, 50), (12, 47), (34, 42), (50, 28)]


def lumps(seed, size):
    """Soft noise from 0 to 1 with patches about this many metres across."""
    r = np.random.default_rng(seed)
    g = r.random((64, 64))

    def at(x, z):
        u, v = x / size + 31.7, z / size + 27.3
        i, j = int(math.floor(u)), int(math.floor(v))
        fx, fz = u - i, v - j
        fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
        q = lambda a, b: g[(j + b) % 64, (i + a) % 64]
        return (q(0, 0) * (1 - fx) + q(1, 0) * fx) * (1 - fz) + (q(0, 1) * (1 - fx) + q(1, 1) * fx) * fz
    return at


THICK, MIX = lumps(1, 34.0), lumps(2, 26.0)
T_JETTIES = [tuple(j[:2]) for j in T["jetties"]] if "jetties" in T else []


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def beyond(x, z):
    """Metres outside the level floor of the valley."""
    c, h = T["floor"]["c"], T["floor"]["half"]
    e = math.hypot((x - c[0]) / h[0], (z - c[1]) / h[1])
    return max(e - 1, 0) * min(h)


def on_the_map(x, z):
    X, Z = world(x, z)
    return abs(X) < HALF - 6 and abs(Z) < HALF - 6


def built_on(x, z, room):
    """A house stands there, or something that belongs to one."""
    for hx, hz, yaw, w, d in HOUSES:
        c, s = math.cos(yaw), math.sin(yaw)
        u, v = (x - hx) * c - (z - hz) * s, (x - hx) * s + (z - hz) * c
        if abs(u) < w + room and abs(v) < d + room:
            return True
    return False


def kept_clear(x, z, room):
    """Ways, water, the stair, the court and the houses' ground."""
    if built_on(x, z, room):
        return True
    if off(ROAD, x, z) < 2.6 + room or any(off(p, x, z) < 2.0 + room for p in PATHS):
        return True
    if any(off(v, x, z) < 12.5 for v in VILLAGE):
        return True
    if height(x, z) < T["level"] + 1.1 and math.hypot(x, z) < 90:
        return True
    s = T["stair"]
    if abs(x - s["foot"][0]) < 4.4 + room and s["top"][1] - 4 < z < s["foot"][1] + 9:
        return True
    for px, pz, hx, hz, *_ in T["pads"]:
        if abs(x - px) < hx + 1.0 and abs(z - pz) < hz + 1.0:
            return True
    return False


def trodden(x, z, room):
    """Whether any road of the world runs there."""
    X, Z = world(x, z)
    i, j, n = round((X + HALF) / STEP), round((Z + HALF) / STEP), math.ceil(room / STEP)
    return bool((TROD[max(j - n, 0):j + n + 1, max(i - n, 0):i + n + 1] > 60).any())


class Ground:
    """What stands where, so that nothing grows into anything else."""
    def __init__(self):
        self.cells = {}

    def free(self, x, z, gap):
        i, j = int(x // 6), int(z // 6)
        for a in range(i - 1, i + 2):
            for b in range(j - 1, j + 2):
                for u, v, g in self.cells.get((a, b), ()):
                    if math.hypot(u - x, v - z) < (g + gap) / 2:
                        return False
        return True

    def take(self, x, z, gap):
        self.cells.setdefault((int(x // 6), int(z // 6)), []).append((x, z, gap))


GROUND = Ground()
OUT = {"pine": [], "red_pine": [], "bamboo": [], "bare_tree": [], "snow_boulder": [], "snow_stones": []}
GAP = {"pine": 3.5, "red_pine": 4.2, "bamboo": 2.7, "bare_tree": 3.2, "snow_boulder": 1.2, "snow_stones": 0.5}
SIZE = {"pine": (0.62, 1.15), "red_pine": (0.72, 1.12), "bamboo": (0.80, 1.16), "bare_tree": (0.62, 1.10), "snow_boulder": (0.20, 0.62), "snow_stones": (0.8, 2.4)}


def put(kind, x, z, size=None, turn=None):
    GROUND.take(x, z, GAP[kind])
    X, Z = world(x, z)
    s = size if size else RND.uniform(*SIZE[kind])
    OUT[kind].append([round(X, 2), round(Z, 2), round(RND.uniform(0, math.tau) if turn is None else turn, 2), round(s, 2)])


def bamboo(x, z):
    """How much a clump of bamboo would like to stand here (0 to 1)."""
    want = 0.0
    # Both sides of the temple stair, down to the shore.
    want = max(want, smooth(1.0, 0.55, math.hypot((x - 2) / 20, (z + 59) / 14)))
    want = max(want, smooth(1.0, 0.55, math.hypot((x - 46) / 17, (z + 56) / 15)))
    # Behind the last houses on the left, and a small stand on the right.
    want = max(want, smooth(1.0, 0.5, math.hypot((x + 74) / 9, (z - 2) / 17)))
    want = max(want, smooth(1.0, 0.5, math.hypot((x - 68) / 8, (z - 16) / 13)))
    # The road's first hundred metres go through a forest of it.
    if 316 < z < 430:
        side = abs(x - 3 - 3 * math.sin(z * 0.05))
        want = max(want, smooth(25, 17, side) * smooth(430, 420, z) * smooth(316, 330, z))
    return want


def slopes(x, z):
    """Trees a hectare on the slopes round the valley and up the pass, and what they are."""
    b = beyond(x, z)
    r = math.hypot(*world(x, z))
    a = steep(x, z)
    if z > 128:                                      # the way up: thick at the foot, thinner and thinner
        many = 300 * smooth(0.22, 0.60, THICK(x, z)) * (1 - 0.78 * smooth(215, 150, z)) * smooth(55, 44, a)
        if r < 936:
            many = 0
    elif a > 50:
        many = 0.0 if a > 62 else 22.0
    else:
        many = 400 * smooth(0.16, 0.56, THICK(x, z)) * smooth(2.0, 12.0, b) * (1 - 0.72 * smooth(70, 140, b)) * (1 - 0.45 * smooth(38, 50, a))
        many = max(many, 60 * smooth(3, 12, b) * (1 - 0.6 * smooth(80, 140, b)))
    # What looks at the lake from the saddle is not looked at through a wood.
    wide = 9 + (128 - z) * 0.36
    if 46 < z < 128 and abs(x + 2) < wide:
        many = 0.0
    left = smooth(30, -30, x)
    m = MIX(x, z)
    bare_ = 0.16 + 0.34 * left * smooth(0.35, 0.65, m)
    red = 0.30 * smooth(0.62, 0.35, m) + 0.06
    if b < 12:
        red += 0.22
    return many, bare_, red


def grow(tries, x0, x1, z0, z1):
    area = (x1 - x0) * (z1 - z0) / 10000.0
    per = tries / area
    for _ in range(tries):
        x, z = RND.uniform(x0, x1), RND.uniform(z0, z1)
        if not on_the_map(x, z):
            continue
        want = bamboo(x, z)
        roll = RND.random()
        if want > 0.02:
            if roll * per < 2600 * want ** 1.3 and not kept_clear(x, z, 1.5) and not trodden(x, z, 2.0) and GROUND.free(x, z, GAP["bamboo"]) and steep(x, z) < 42:
                put("bamboo", x, z)
            continue
        many, bare_, red = slopes(x, z)
        if roll * per > many * 1.45:
            continue
        q = RND.random()
        kind = "bare_tree" if q < bare_ else "red_pine" if q < bare_ + red else "pine"
        if kept_clear(x, z, 2.4) or not GROUND.free(x, z, GAP[kind]):
            continue
        put(kind, x, z)


# The ones somebody would have chosen: big old pines at the edges of the first view, by the houses,
# at the corners of the court and beside the stair's gate.
for kind, x, z, s in [("red_pine", -27, 112, 1.18), ("red_pine", 33, 118, 1.10), ("pine", -33, 104, 1.05), ("red_pine", 44, 80, 1.0), ("red_pine", -31, 66, 1.12), ("pine", -39, 72, 0.95),
                      ("red_pine", 46, 53, 1.16), ("red_pine", 56, 44, 0.92), ("pine", 61, 52, 1.05), ("red_pine", -70, 41, 1.10), ("bare_tree", -66, 49, 1.0), ("pine", -78, 34, 1.1),
                      ("red_pine", -3, -97, 0.86), ("red_pine", 47, -108, 0.95), ("pine", -2, -113, 0.9), ("pine", 46.5, -91, 0.78), ("red_pine", 33, -40, 0.62), ("bare_tree", 11.5, -40, 0.62),
                      ("bare_tree", -18, 62, 0.7), ("bare_tree", 66, 30, 0.9), ("red_pine", 64, -6, 0.9), ("bare_tree", -72, -22, 0.9), ("red_pine", -62, -30, 1.0), ("bare_tree", -46, -44, 0.95)]:
    put(kind, x, z, s)
# What has come down from the crag behind the temple, and the firs that found a hold in it.
px, pz, phx, phz = T["pads"][0][:4]
for i in range(26):
    x = px - phx - 2 + (2 * phx + 6) * (i + RND.uniform(0.2, 0.8)) / 26
    put("snow_boulder", x, pz - phz - RND.uniform(0.3, 2.6), RND.uniform(0.34, 0.92))
for i in range(9):
    x = px - phx - 1 + (2 * phx + 4) * (i + RND.uniform(0.2, 0.8)) / 9
    if abs(x - px) > 6.5 or i % 2:
        put("pine", x, pz - phz - RND.uniform(0.2, 1.8), RND.uniform(0.34, 0.62))
# Rocks along the water, in groups, on the islands' edges and at the foot of the crags; low bare
# bushes between them and at the sides of the ways.
for ix, iz, ir, _ in T["isles"]:
    for i in range(13):
        a = math.tau * (i + RND.uniform(-0.35, 0.35)) / 13
        d = ir * RND.uniform(0.80, 1.06)
        put("snow_boulder" if i % 3 else "snow_stones", ix + math.cos(a) * d, iz + math.sin(a) * d, RND.uniform(0.18, 0.52) if i % 3 else RND.uniform(1.2, 2.6))
for i in range(2600):
    a = RND.uniform(0, math.tau)
    d = RND.uniform(26, 62)
    x, z = math.cos(a) * d, math.sin(a) * d
    y = height(x, z)
    if not 67.7 < y < 69.7 or any(math.hypot(x - q[0], z - q[1]) < q[2] * 1.3 for q in T["isles"]):
        continue
    if THICK(x * 2.6, z * 2.6) < 0.56 or built_on(x, z, 0.7):
        continue
    if RND.random() < 0.40 and y < 69.0 and GROUND.free(x, z, 1.5) and off(T_JETTIES, x, z) > 2.5:
        put("snow_boulder", x, z, RND.choice((0.2, 0.26, 0.3, 0.36, 0.5, 0.62)))
    elif GROUND.free(x, z, 0.6) and off(T_JETTIES, x, z) > 2.0:
        if y > 68.5 and RND.random() < 0.42:
            put("bare_tree", x, z, RND.uniform(0.12, 0.22))
        else:
            put("snow_stones", x, z)
for i in range(5200):
    x, z = RND.uniform(-150, 150), RND.uniform(-160, 236)
    if not on_the_map(x, z) or kept_clear(x, z, 0.6):
        continue
    b = beyond(x, z)
    if b <= 0 and z < 90:
        if RND.random() < 0.10 and THICK(x * 2, z * 2) > 0.5 and GROUND.free(x, z, 1.2):
            put("bare_tree", x, z, RND.uniform(0.10, 0.22))
        continue
    q = steep(x, z)
    if RND.random() < 0.05 + 0.20 * smooth(24, 38, q) * smooth(56, 46, q) and GROUND.free(x, z, 2.0):
        put("snow_boulder", x, z, RND.uniform(0.25, 0.95))
    elif RND.random() < 0.10 and q < 36 and GROUND.free(x, z, 1.2):
        put("bare_tree", x, z, RND.uniform(0.12, 0.26))
grow(26000, -215, 215, -205, 128)
grow(9000, -110, 110, 128, 262)
grow(9000, -30, 36, 316, 432)
for k in OUT:
    RND.shuffle(OUT[k])
out = {"_comment": "Written by tools/world_generation/plant_tsukimi.py: x, z, turn, size of every tree of Tsukimi's valley, of the pass and of the bamboo road, in an order that lets phones leave out the last of them.",
       "phones": 0.7, "kinds": OUT}
with open(DATA + "planted.json", "w", encoding="utf-8") as f:
    f.write(json.dumps(out, separators=(",", ":")).replace('"kinds":{', '"kinds":{\n').replace(']],"', ']],\n"'))
    f.write("\n")
print({k: len(v) for k, v in OUT.items()}, "%.0f kB" % (os.path.getsize(DATA + "planted.json") / 1024))

if len(sys.argv) > 1:
    import cv2
    im = cv2.imread("/tmp/tsu.png")          # the map drawn by the relief script: 3 px a cell
    col = {"pine": (60, 110, 40), "red_pine": (40, 90, 200), "bamboo": (90, 220, 140), "bare_tree": (150, 150, 170), "snow_boulder": (90, 60, 60), "snow_stones": (60, 40, 40)}
    for k, v in OUT.items():
        for X, Z, _, s in v:
            p = (int(((X + 1024) / 2) * 3), int(((Z + 1024) / 2 - (560 + 1024) // 2) * 3))
            cv2.circle(im, p, 2 if s < 0.9 else 3, col[k], -1)
    cv2.imwrite(sys.argv[1], im)
