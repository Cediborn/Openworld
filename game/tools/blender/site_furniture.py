"""Furniture and props for the Blender-built sites (site_kit.Site). Each piece takes a frame:
its floor point (x, y, z) and a yaw; local +Y is the piece's back, -Y its front (where you sit or stand).
Big pieces add colliders; small ones don't (you walk round them, they never trap you)."""
import math


class Fr:
    def __init__(self, S, x, y, z, yaw=0.0):
        self.S, self.o, self.yaw = S, (x, y, z), yaw
        self.c, self.s = math.cos(yaw), math.sin(yaw)

    def p(self, lx, ly, lz=0.0):
        return (self.o[0] + lx * self.c - ly * self.s, self.o[1] + lx * self.s + ly * self.c, self.o[2] + lz)

    def box(self, m, lc, ls, lyaw=0.0, collide=False, uv01=False):
        self.S.box(m, self.p(*lc), ls, self.yaw + lyaw, collide=collide, uv01=uv01)

    def lathe(self, m, prof, lc=(0, 0, 0), segs=12, smooth=True):
        self.S.lathe(m, prof, self.p(*lc), segs=segs, smooth=smooth)

    def tube(self, m, a, b, r, segs=6):
        self.S.tube(m, self.p(*a), self.p(*b), r, segs)


# ---------- shared ----------

def carpet(S, x, y, z, w, d, m, yaw=0.0):
    Fr(S, x, y, z, yaw).box(m, (0, 0, 0.012), (w, d, 0.024), uv01=True)


def lantern(S, x, y, ztop, drop=1.2, m_metal="Brass", m_glow="Glow", light=True):
    """A hanging lantern from a ceiling at ztop."""
    z = ztop - drop
    S.tube(m_metal, (x, y, ztop), (x, y, z + 0.45), 0.015, 4)
    S.lathe(m_metal, [(0.0, 0.45), (0.06, 0.42), (0.18, 0.36), (0.2, 0.3)], (x, y, z), segs=8)
    S.lathe(m_glow, [(0.16, 0.06), (0.2, 0.18), (0.19, 0.3)], (x, y, z), segs=8)
    S.lathe(m_metal, [(0.0, -0.08), (0.12, 0.0), (0.16, 0.06)], (x, y, z), segs=8)
    if light:
        S.light((x, y, z + 0.2), 9.0)


def urn(S, x, y, z, h=0.9, m="Brass"):
    S.lathe(m, [(0.0, 0), (0.18 * h, 0.02), (0.14 * h, 0.12 * h), (0.32 * h, 0.45 * h), (0.24 * h, 0.75 * h), (0.12 * h, 0.85 * h), (0.16 * h, h), (0.0, h)], (x, y, z), segs=12)


def tree(S, x, y, z, kind="round", h=5.0, m_leaf="Leaf", m_trunk="Bark", collide=True):
    if kind == "cypress":
        S.tube(m_trunk, (x, y, z), (x, y, z + 1.0), 0.15, 6)
        S.lathe(m_leaf, [(0.0, 0.6), (0.7, 1.2), (0.9, h * 0.45), (0.6, h * 0.8), (0.0, h)], (x, y, z), segs=10)
    else:
        S.tube(m_trunk, (x, y, z), (x, y, z + h * 0.45), 0.2, 6)
        r = h * 0.38
        S.lathe(m_leaf, [(0.0, h * 0.35), (r * 0.8, h * 0.4), (r, h * 0.6), (r * 0.85, h * 0.8), (r * 0.4, h * 0.95), (0.0, h)], (x, y, z), segs=12)
    if collide:
        S.collide((x, y, z + 1.0), (0.4, 0.4, 2.0))


def bed(S, x, y, z, yaw, frame="Wood", sheet="Linen", quilt="SilkRed", canopy="SilkGold", w=2.0, L=2.3, posts=True):
    f = Fr(S, x, y, z, yaw)
    f.box(frame, (0, 0, 0.22), (w, L, 0.3))
    f.box(sheet, (0, -0.05, 0.47), (w - 0.1, L - 0.2, 0.2))
    f.box(quilt, (0, -0.25, 0.6), (w - 0.02, L - 0.6, 0.08))
    for sx in (-0.45, 0.45):
        f.box(sheet, (sx * w / 2 * 1.0, L / 2 - 0.35, 0.65), (w * 0.4, 0.35, 0.16))
    f.box(frame, (0, L / 2 + 0.05, 0.9), (w + 0.1, 0.1, 1.3))
    if posts:
        for sx in (-1, 1):
            for sy in (-1, 1):
                f.box(frame, (sx * w / 2, sy * L / 2, 1.15), (0.1, 0.1, 2.3))
        f.box(canopy, (0, 0, 2.32), (w + 0.2, L + 0.2, 0.08))
        for sx in (-1, 1):
            f.box(canopy, (sx * (w / 2 + 0.06), 0, 1.9), (0.03, L * 0.9, 0.8))
    S.collide(f.p(0, 0, 0.35), (w, L, 0.7), yaw)


def chest(S, x, y, z, yaw, wood="Wood", band="Gold"):
    f = Fr(S, x, y, z, yaw)
    f.box(wood, (0, 0, 0.3), (1.0, 0.55, 0.6))
    f.box(wood, (0, 0, 0.64), (1.04, 0.59, 0.08))
    for sx in (-0.35, 0.35):
        f.box(band, (sx, 0, 0.34), (0.05, 0.6, 0.66))
    S.collide(f.p(0, 0, 0.34), (1.0, 0.55, 0.68), yaw)


def shelf(S, x, y, z, yaw, w=2.0, h=2.4, wood="Wood"):
    f = Fr(S, x, y, z, yaw)
    f.box(wood, (0, 0.05, h / 2), (w, 0.4, h))
    f.box("Books", (0, -0.16, h / 2 - 0.05), (w - 0.12, 0.02, h - 0.2), uv01=True)
    S.collide(f.p(0, 0.05, h / 2), (w, 0.4, h), yaw)


def table(S, x, y, z, yaw, w=1.6, d=0.9, h=0.78, wood="Wood", cloth=None):
    f = Fr(S, x, y, z, yaw)
    f.box(wood, (0, 0, h - 0.03), (w, d, 0.06))
    for sx in (-1, 1):
        for sy in (-1, 1):
            f.box(wood, (sx * (w / 2 - 0.08), sy * (d / 2 - 0.08), (h - 0.06) / 2), (0.08, 0.08, h - 0.06))
    if cloth:
        f.box(cloth, (0, 0, h + 0.005), (w * 0.4, d + 0.3, 0.01))
    S.collide(f.p(0, 0, h / 2), (w, d, h), yaw)


def chair(S, x, y, z, yaw, wood="Wood", seat="SilkRed", high=False):
    f = Fr(S, x, y, z, yaw)
    f.box(wood, (0, 0, 0.45), (0.5, 0.5, 0.06))
    f.box(seat, (0, 0, 0.5), (0.44, 0.44, 0.05))
    hb = 1.6 if high else 1.0
    f.box(wood, (0, 0.23, 0.45 + hb / 2), (0.5, 0.05, hb))
    for sx in (-0.21, 0.21):
        for sy in (-0.21, 0.21):
            f.box(wood, (sx, sy, 0.21), (0.05, 0.05, 0.42))


def bench(S, x, y, z, yaw, L=2.4, wood="Wood"):
    f = Fr(S, x, y, z, yaw)
    f.box(wood, (0, 0, 0.44), (L, 0.35, 0.06))
    for sx in (-L / 2 + 0.2, L / 2 - 0.2):
        f.box(wood, (sx, 0, 0.21), (0.06, 0.3, 0.42))


def plant_pot(S, x, y, z, m_pot="Terracotta", m_leaf="Leaf"):
    S.lathe(m_pot, [(0.0, 0), (0.22, 0), (0.3, 0.5), (0.34, 0.56), (0.0, 0.56)], (x, y, z), segs=10)
    S.lathe(m_leaf, [(0.0, 0.5), (0.4, 0.7), (0.45, 1.0), (0.25, 1.3), (0.0, 1.4)], (x, y, z), segs=8)


# ---------- the red fort (Mughal) ----------

def takht(S, x, y, z, yaw):
    """The throne: a marble dais with a gilt rail, cushions, a bolster and a domed canopy on four columns."""
    f = Fr(S, x, y, z, yaw)
    f.box("Inlay", (0, 0, 0.25), (4.0, 3.2, 0.5))
    f.box("Gold", (0, 0, 0.52), (4.1, 3.3, 0.04))
    f.box("SilkRed", (0, 0.2, 0.62), (2.2, 1.6, 0.18))
    f.box("SilkGold", (0, 0.95, 0.95), (2.2, 0.25, 0.7))
    for sx in (-1.1, 1.1):
        f.tube("SilkGold", (sx, -0.3, 0.8), (sx, 0.8, 0.8), 0.16, 10)
    for sx in (-1, 1):
        for sy in (-1, 1):
            f.tube("Gold", (sx * 1.8, sy * 1.4, 0.5), (sx * 1.8, sy * 1.4, 3.2), 0.07, 8)
            f.box("Gold", (sx * 1.9, sy * 1.5, 0.75), (0.08, 0.08, 0.5))
    f.box("Gold", (0, 0, 3.25), (3.9, 3.1, 0.12))
    f.lathe("Gold", [(1.6, 3.3), (1.5, 3.8), (1.1, 4.3), (0.5, 4.6), (0.0, 4.75)], segs=16)
    f.lathe("Gold", [(0.0, 4.7), (0.08, 4.9), (0.0, 5.3)], segs=6)
    for sx in (-1, 1):   # the rail at the sides
        f.box("Gold", (sx * 1.95, -0.2, 0.75), (0.06, 2.6, 0.05))
    S.collide(f.p(0, 0, 0.25), (4.0, 3.2, 0.5), yaw)


def divan(S, x, y, z, yaw, w=2.4, cloth="SilkRed", bolster="SilkGold"):
    f = Fr(S, x, y, z, yaw)
    f.box("Wood", (0, 0, 0.16), (w, 1.0, 0.32))
    f.box(cloth, (0, 0, 0.38), (w - 0.05, 0.95, 0.14))
    f.tube(bolster, (-w / 2 + 0.2, 0.32, 0.6), (w / 2 - 0.2, 0.32, 0.6), 0.17, 10)
    for sx in (-1, 1):
        f.tube(bolster, (sx * (w / 2 - 0.15), -0.35, 0.55), (sx * (w / 2 - 0.15), 0.2, 0.55), 0.14, 10)
    S.collide(f.p(0, 0, 0.22), (w, 1.0, 0.44), yaw)


def floor_seat(S, x, y, z, yaw, w=3.0, cloth="SilkGreen", bolster="SilkGold"):
    f = Fr(S, x, y, z, yaw)
    f.box(cloth, (0, 0, 0.08), (w, 1.1, 0.16))
    f.tube(bolster, (-w / 2 + 0.2, 0.4, 0.3), (w / 2 - 0.2, 0.4, 0.3), 0.16, 10)


def chowki(S, x, y, z, m="Wood"):
    S.prism(m, (x, y), 0.45, z + 0.32, z + 0.38, n=8)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        S.box(m, (x + 0.3 * math.cos(a), y + 0.3 * math.sin(a), z + 0.16), (0.06, 0.06, 0.32), collide=False)
    S.lathe("Brass", [(0.0, 0.0), (0.12, 0.02), (0.07, 0.12), (0.1, 0.22), (0.0, 0.24)], (x, y, z + 0.38), segs=8)


def oil_lamp_stand(S, x, y, z, light=False):
    S.lathe("Brass", [(0.0, 0), (0.25, 0.02), (0.06, 0.1), (0.04, 1.2), (0.16, 1.25), (0.18, 1.32), (0.0, 1.32)], (x, y, z), segs=10)
    S.lathe("Flame", [(0.0, 1.32), (0.04, 1.38), (0.0, 1.5)], (x, y, z), segs=6)
    if light:
        S.light((x, y, z + 1.6), 7.0)


def naqqara(S, x, y, z):
    """A pair of kettle drums."""
    for dx in (-0.35, 0.35):
        S.lathe("Copper", [(0.0, 0), (0.18, 0.02), (0.34, 0.25), (0.33, 0.45), (0.0, 0.46)], (x + dx, y, z), segs=14)
        S.disc("Hide", (x + dx, y, z + 0.465), 0.32, segs=14)


def jharokha(S, x, y, z, yaw, w=2.0):
    """A projecting balcony: bracketed sill, two columns and a curved chhajja roof (decor on a facade)."""
    f = Fr(S, x, y, z, yaw)
    f.box("RedTrim", (0, -0.45, 0), (w, 0.9, 0.15))
    for sx in (-w / 2 + 0.2, w / 2 - 0.2):
        f.box("RedTrim", (sx, -0.7, -0.35), (0.15, 0.3, 0.55))
        f.tube("Marble", (sx, -0.75, 0.08), (sx, -0.75, 1.6), 0.07, 8)
    f.box("RedTrim", (0, -0.5, 1.75), (w + 0.4, 1.1, 0.12))
    f.lathe("Marble", [(w * 0.45, 1.8), (w * 0.4, 2.1), (w * 0.2, 2.35), (0.0, 2.45)], (0, -0.5, 0), segs=12)


def kitchen(S, x, y, z, yaw):
    f = Fr(S, x, y, z, yaw)
    f.box("RedSand", (0, 0.2, 0.4), (2.6, 1.0, 0.8))
    for sx in (-0.7, 0.0, 0.7):
        f.lathe("Copper", [(0.0, 0.8), (0.22, 0.82), (0.26, 0.98), (0.2, 1.1), (0.0, 1.1)], (sx, 0.2, 0), segs=10)
        f.box("Flame", (sx, -0.15, 0.55), (0.3, 0.05, 0.2))
    S.light(f.p(0, -0.5, 1.0), 6.0)
    S.collide(f.p(0, 0.2, 0.4), (2.6, 1.0, 0.8), yaw)
    for k in range(4):
        S.lathe("Terracotta", [(0.0, 0), (0.2, 0.02), (0.28, 0.3), (0.16, 0.55), (0.18, 0.62), (0.0, 0.62)], f.p(-1.8 + k * 0.6 + 3.6 * (k > 1), -0.9, 0), segs=10)


def weapon_rack(S, x, y, z, yaw, wood="Wood", metal="Iron"):
    f = Fr(S, x, y, z, yaw)
    f.box(wood, (0, 0, 0.1), (2.0, 0.4, 0.2))
    f.box(wood, (0, 0.1, 1.6), (2.0, 0.1, 0.12))
    for k in range(6):
        sx = -0.8 + k * 0.32
        f.tube(wood, (sx, 0.05, 0.15), (sx, 0.1, 2.3), 0.025, 5)
        f.lathe(metal, [(0.0, 2.3), (0.05, 2.35), (0.0, 2.6)], (sx, 0.1, 0), segs=5)
    S.collide(f.p(0, 0.05, 1.2), (2.0, 0.4, 2.4), yaw)


def shield_wall(S, x, y, z, yaw, n=3, m="Iron", face="SilkRed"):
    f = Fr(S, x, y, z, yaw)
    for k in range(n):
        p = f.p((k - (n - 1) / 2) * 0.9, 0, 0)
        S.tube(face, (p[0] - 0.04 * f.s, p[1] + 0.04 * f.c, p[2]), (p[0] + 0.04 * f.s, p[1] - 0.04 * f.c, p[2]), 0.35, 14)


# ---------- the white castle (European) ----------

def fireplace(S, x, y, z, yaw, w=3.0, stone="StoneDark"):
    f = Fr(S, x, y, z, yaw)
    f.box(stone, (-w / 2 + 0.3, 0, 0.8), (0.6, 0.8, 1.6))
    f.box(stone, (w / 2 - 0.3, 0, 0.8), (0.6, 0.8, 1.6))
    f.box(stone, (0, 0, 1.8), (w + 0.4, 1.0, 0.4))
    f.box(stone, (0, 0.2, 2.9), (w - 0.6, 0.6, 1.8))
    f.box("Soot", (0, 0.38, 0.8), (w - 1.2, 0.05, 1.6))
    f.box(stone, (0, 0, 0.05), (w - 1.2, 0.8, 0.1))
    for k in range(3):
        f.tube("Bark", (-0.5 + k * 0.5, -0.2, 0.16), (-0.3 + k * 0.4, 0.25, 0.18), 0.07, 6)
    f.lathe("Flame", [(0.0, 0.1), (0.45, 0.15), (0.25, 0.5), (0.0, 0.85)], (0, 0.0, 0), segs=8, smooth=True)
    S.light(f.p(0, -0.8, 1.0), 10.0)
    S.collide(f.p(0, 0.1, 1.0), (w + 0.4, 0.8, 2.0), yaw)


def chandelier(S, x, y, ztop, drop=1.6, r=0.9, n=8):
    z = ztop - drop
    S.tube("Iron", (x, y, ztop), (x, y, z), 0.02, 4)
    S.lathe("Iron", [(r - 0.04, -0.03), (r + 0.04, -0.03), (r + 0.04, 0.03), (r - 0.04, 0.03), (r - 0.04, -0.03)], (x, y, z), segs=16)
    for k in range(n):
        a = 2 * math.pi * k / n
        cx, cy = x + r * math.cos(a), y + r * math.sin(a)
        S.tube("Iron", (x, y, z + 0.5), (cx, cy, z), 0.01, 3)
        S.tube("Wax", (cx, cy, z + 0.03), (cx, cy, z + 0.2), 0.025, 6)
        S.lathe("Flame", [(0.0, 0.2), (0.025, 0.23), (0.0, 0.3)], (cx, cy, z), segs=4)
    S.light((x, y, z), 11.0)


def candle_stand(S, x, y, z):
    S.lathe("Iron", [(0.0, 0), (0.22, 0.02), (0.04, 0.1), (0.03, 1.4), (0.1, 1.42), (0.0, 1.44)], (x, y, z), segs=8)
    S.tube("Wax", (x, y, z + 1.44), (x, y, z + 1.7), 0.04, 6)
    S.lathe("Flame", [(0.0, 1.7), (0.03, 1.74), (0.0, 1.84)], (x, y, z), segs=4)


def throne(S, x, y, z, yaw):
    f = Fr(S, x, y, z, yaw)
    f.box("StoneDark", (0, 0, 0.2), (5.0, 3.6, 0.4))
    f.box("StoneDark", (0, 0.4, 0.5), (3.4, 2.2, 0.2))
    f.box("CarpetBlue", (0, -0.2, 0.41), (2.0, 3.6, 0.02), uv01=True)
    f.box("Wood", (0, 0.6, 1.0), (1.3, 1.0, 0.8))
    f.box("Velvet", (0, 0.5, 1.42), (1.1, 0.8, 0.1))
    f.box("Wood", (0, 1.05, 2.1), (1.3, 0.15, 2.4))
    f.box("Velvet", (0, 0.97, 1.9), (0.9, 0.04, 1.4))
    f.box("Gold", (0, 1.05, 3.35), (0.5, 0.2, 0.3))
    for sx in (-0.6, 0.6):
        f.box("Wood", (sx, 0.5, 1.6), (0.12, 0.9, 0.15))
    S.collide(f.p(0, 0, 0.2), (5.0, 3.6, 0.4), yaw)
    S.collide(f.p(0, 0.6, 1.2), (1.3, 1.0, 1.6), yaw)


def banquet(S, x, y, z, yaw, L=8.0):
    f = Fr(S, x, y, z, yaw)
    table(S, x, y, z, yaw + math.pi / 2, w=L, d=1.2, cloth=None)
    f.box("Linen", (0, 0, 0.785), (1.25, L, 0.01))
    for sx in (-1.05, 1.05):
        bench(S, *f.p(sx, 0, 0)[:2], z, yaw + math.pi / 2, L=L - 0.4)
    for k in range(int(L / 1.2)):
        ly = -L / 2 + 0.6 + k * 1.2
        f.lathe("Pewter", [(0.0, 0.79), (0.16, 0.8), (0.17, 0.83), (0.0, 0.83)], (0.35, ly, 0), segs=8)
        f.lathe("Pewter", [(0.0, 0.79), (0.04, 0.8), (0.035, 0.95), (0.05, 0.98), (0.0, 0.98)], (-0.35, ly, 0), segs=6)
    for ly in (-L / 4, L / 4):
        f.lathe("Gold", [(0.0, 0.79), (0.1, 0.8), (0.03, 0.85), (0.03, 1.1), (0.0, 1.1)], (0, ly, 0), segs=8)
        f.lathe("Flame", [(0.0, 1.1), (0.025, 1.13), (0.0, 1.2)], (0, ly, 0), segs=4)


def tapestry(S, x, y, z, yaw, w=2.4, h=3.2, m="TapestryRed"):
    f = Fr(S, x, y, z, yaw)
    f.box(m, (0, 0, h / 2), (w, 0.03, h), uv01=True)
    f.tube("Wood", (-w / 2 - 0.1, 0.02, h + 0.05), (w / 2 + 0.1, 0.02, h + 0.05), 0.03, 6)


def banner(S, x, y, z, yaw, m="TapestryBlue", h=2.6):
    f = Fr(S, x, y, z, yaw)
    f.box(m, (0, 0, -h / 2), (1.0, 0.02, h), uv01=True)
    f.tube("Gold", (-0.6, 0.0, 0.05), (0.6, 0.0, 0.05), 0.025, 6)


def barrel(S, x, y, z, r=0.32, h=0.85):
    S.lathe("Wood", [(0.0, 0), (r * 0.85, 0), (r, h * 0.5), (r * 0.85, h), (0.0, h)], (x, y, z), segs=12)
    for zz in (0.15, h - 0.15):
        S.lathe("Iron", [(r * 0.93, zz - 0.03), (r * 0.95, zz + 0.03)], (x, y, z), segs=12, smooth=True)
    S.collide((x, y, z + h / 2), (r * 1.6, r * 1.6, h))


def crate(S, x, y, z, s=0.7, yaw=0.0):
    S.box("Planks", (x, y, z + s / 2), (s, s, s), yaw)


def pew(S, x, y, z, yaw, L=3.0):
    f = Fr(S, x, y, z, yaw)
    f.box("Wood", (0, 0, 0.45), (L, 0.45, 0.06))
    f.box("Wood", (0, 0.22, 0.75), (L, 0.06, 0.6))
    for sx in (-L / 2, L / 2):
        f.box("Wood", (sx, 0, 0.5), (0.06, 0.5, 1.0))
    S.collide(f.p(0, 0, 0.5), (L, 0.5, 1.0), yaw)


def altar(S, x, y, z, yaw):
    f = Fr(S, x, y, z, yaw)
    f.box("Marble", (0, 0, 0.5), (2.4, 1.0, 1.0))
    f.box("Linen", (0, 0, 1.01), (2.5, 1.1, 0.02))
    f.box("Velvet", (0, -0.5, 0.75), (1.0, 0.02, 0.5))
    for sx in (-0.9, 0.9):
        f.lathe("Gold", [(0.0, 1.02), (0.08, 1.03), (0.03, 1.1), (0.03, 1.4), (0.0, 1.4)], (sx, 0, 0), segs=6)
        f.lathe("Flame", [(0.0, 1.4), (0.025, 1.43), (0.0, 1.5)], (sx, 0, 0), segs=4)
    f.box("Gold", (0, 0.2, 1.5), (0.08, 0.06, 0.9))
    f.box("Gold", (0, 0.2, 1.7), (0.5, 0.06, 0.08))
    S.collide(f.p(0, 0, 0.5), (2.4, 1.0, 1.0), yaw)


def armour_stand(S, x, y, z, yaw):
    f = Fr(S, x, y, z, yaw)
    f.box("Wood", (0, 0, 0.05), (0.6, 0.6, 0.1))
    f.tube("Wood", (0, 0, 0.1), (0, 0, 1.0), 0.04, 6)
    f.lathe("Steel", [(0.0, 0.95), (0.22, 1.0), (0.26, 1.3), (0.24, 1.55), (0.12, 1.65), (0.0, 1.66)], segs=12)
    f.lathe("Steel", [(0.0, 1.66), (0.12, 1.7), (0.13, 1.88), (0.08, 1.98), (0.0, 2.0)], segs=10)
    for sx in (-0.3, 0.3):
        f.tube("Steel", (sx, 0, 1.55), (sx * 1.2, 0, 1.05), 0.06, 6)


def bunk(S, x, y, z, yaw):
    f = Fr(S, x, y, z, yaw)
    for zz in (0.35, 1.5):
        f.box("Wood", (0, 0, zz), (0.95, 2.0, 0.1))
        f.box("Wool", (0, 0, zz + 0.1), (0.85, 1.9, 0.12))
    for sx in (-0.45, 0.45):
        for sy in (-0.95, 0.95):
            f.box("Wood", (sx, sy, 0.95), (0.07, 0.07, 1.9))
    S.collide(f.p(0, 0, 0.95), (0.95, 2.0, 1.9), yaw)


def wardrobe(S, x, y, z, yaw, wood="Wood"):
    f = Fr(S, x, y, z, yaw)
    f.box(wood, (0, 0, 1.05), (1.4, 0.6, 2.1))
    f.box(wood, (0, 0, 2.15), (1.5, 0.66, 0.1))
    f.box("Gold", (-0.05, -0.31, 1.1), (0.03, 0.02, 0.3))
    f.box("Gold", (0.05, -0.31, 1.1), (0.03, 0.02, 0.3))
    S.collide(f.p(0, 0, 1.05), (1.4, 0.6, 2.1), yaw)


def cauldron(S, x, y, z):
    S.lathe("Iron", [(0.0, 0.1), (0.35, 0.15), (0.45, 0.45), (0.4, 0.75), (0.0, 0.75)], (x, y, z), segs=12)
    for k in range(3):
        a = k * 2 * math.pi / 3
        S.tube("Iron", (x + 0.3 * math.cos(a), y + 0.3 * math.sin(a), z), (x + 0.3 * math.cos(a), y + 0.3 * math.sin(a), z + 0.2), 0.03, 4)
    S.collide((x, y, z + 0.4), (0.8, 0.8, 0.8))
