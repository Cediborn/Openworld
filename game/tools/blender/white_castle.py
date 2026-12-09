"""Whitecrest, the white hill castle, modelled in Blender after the user's reference picture
(production/qa/reference/white_castle.jpg): white stone on a green hill, three rings of
crenellated walls stepping up the hill with square towers, a twin-towered gatehouse at the
end of a winding road, parterre gardens in the wards, and at the top the keep with its corner
towers and a tall central tower.

Every building and tower room can be walked into and every floor and roof is reached by stairs.
Run:  /tmp/bpyenv/bin/python game/tools/blender/white_castle.py
Writes game/assets/sites/white_castle.glb and game/data/sites/white_castle.json.
Blender -Y is the game's +Z: the gate faces Blender -Y.
"""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import site_kit as K
import site_build as B
import site_furniture as F
from red_fort import skip_line

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))

X1, Y1, T1, H1 = 62.0, 58.0, 3.0, 10.0      # outer ring: half sizes, wall thickness, walk height
X2, Y2, T2, H2, Z2 = 44.0, 42.0, 2.5, 12.0, 4.0   # middle ring on its terrace (Z2)
X3, Y3, Z3 = 28.0, 26.0, 8.0                 # inner terrace
TW1, TW2 = 10.0, 9.0                         # tower sizes


def materials():
    m = K.mat
    m("White", K.image("white_stone", K.ashlar((0.86, 0.85, 0.81), 201, courses=5, mortar=(0.66, 0.65, 0.62), var=0.06, worn=0.3)), rough=0.85, scale=3.0)
    m("WhiteTrim", K.tex_paving("white_trim", (0.9, 0.89, 0.86), 202, size=2), rough=0.7, scale=2.0)
    m("Flag", K.tex_paving("flagstone", (0.56, 0.55, 0.52), 203, size=5), rough=0.9, scale=4.0)
    m("Gravel", K.tex_paving("gravel", (0.74, 0.7, 0.62), 204, size=8), rough=1.0, scale=3.0)
    m("Planks", K.tex_wood("planks", (0.5, 0.33, 0.2), 205, planks=6), rough=0.7, scale=2.0)
    m("Plaster", K.tex_fabric("plaster", (0.9, 0.86, 0.78), 206), rough=0.9, scale=3.0)
    m("Ceiling", K.tex_wood("beams", (0.3, 0.2, 0.12), 207, planks=4), rough=0.8, scale=3.0)
    m("Lawn", K.tex_grass(), rough=1.0, scale=5.0)
    m("Hedge", K.tex_hedge(), rough=1.0, scale=2.0)
    m("Leaf", K.tex_hedge(), rough=0.9, scale=1.5)
    m("Bark", None, (0.3, 0.22, 0.15), 0.95)
    m("Water", K.tex_water(), rough=0.05, scale=4.0)
    m("Marble", K.tex_white_marble(), rough=0.35, scale=2.5)
    m("StoneDark", K.tex_paving("stone_dark", (0.42, 0.4, 0.38), 208, size=3), rough=0.9, scale=2.0)
    m("Soot", None, (0.05, 0.045, 0.04), 1.0)
    m("Wood", K.tex_wood("oak", (0.4, 0.25, 0.14), 209), rough=0.65, scale=1.5)
    m("Iron", None, (0.18, 0.18, 0.19), 0.5, metal=0.8)
    m("Steel", None, (0.6, 0.62, 0.65), 0.3, metal=1.0)
    m("Gold", None, (0.85, 0.65, 0.25), 0.3, metal=1.0)
    m("Pewter", None, (0.55, 0.56, 0.58), 0.4, metal=0.9)
    m("Wax", None, (0.95, 0.92, 0.82), 0.5)
    m("Flame", None, (1.0, 0.55, 0.15), 0.5, emit=(1.0, 0.45, 0.1), strength=6.0, double=True)
    m("Glow", None, (1.0, 0.75, 0.4), 0.5, emit=(1.0, 0.6, 0.25), strength=3.0)
    m("Linen", K.tex_fabric("linen", (0.92, 0.9, 0.84), 210), rough=0.8, scale=1.0)
    m("Wool", K.tex_fabric("wool", (0.45, 0.38, 0.3), 211, stripe=(0.6, 0.15, 0.1)), rough=0.95, scale=1.0)
    m("Velvet", K.tex_fabric("velvet", (0.45, 0.05, 0.08), 212), rough=0.6, scale=1.0)
    m("SilkRed", K.tex_fabric("silk_blue", (0.14, 0.2, 0.5), 213, stripe=(0.85, 0.7, 0.3)), rough=0.5, scale=1.0)
    m("SilkGold", K.tex_fabric("silk_gold", (0.85, 0.62, 0.22), 214), rough=0.45, scale=1.0)
    m("SilkGreen", K.tex_fabric("silk_green", (0.12, 0.35, 0.22), 215), rough=0.5, scale=1.0)
    m("CarpetRed", K.tex_carpet("rug_red", (0.5, 0.08, 0.08), (0.15, 0.15, 0.25), (0.8, 0.62, 0.3), 216), rough=0.95)
    m("CarpetBlue", K.tex_carpet("rug_blue", (0.12, 0.18, 0.4), (0.5, 0.1, 0.08), (0.85, 0.72, 0.45), 217), rough=0.95)
    m("TapestryRed", K.tex_tapestry("tapestry_red", (0.48, 0.06, 0.07), (0.85, 0.7, 0.35), 218), rough=0.9)
    m("TapestryBlue", K.tex_tapestry("tapestry_blue", (0.1, 0.16, 0.42), (0.9, 0.85, 0.75), 219), rough=0.9)
    m("Books", K.tex_books(), rough=0.8)
    m("Glass", K.tex_glass(), rough=0.2, emit=(0.6, 0.5, 0.4), strength=0.6)
    m("Flowers", K.tex_fabric("roses", (0.18, 0.38, 0.12), 220, stripe=(0.85, 0.85, 0.9)), rough=0.9, scale=1.5)


# ====================================================================
# Terraces, rings, towers
# ====================================================================

def terraces(S):
    S.chunk("castle_ground")
    # outer ward paving / lawn base
    S.box("Lawn", (0, 0, 0.025), (2 * (X1 - T1), 2 * (Y1 - T1), 0.05), collide=False)
    S.floor(0, 0, 2 * (X1 - T1), 2 * (Y1 - T1), 0.05)
    # middle terrace (the hill's shoulder) and the inner terrace (its top)
    S.box("White", (0, 0, Z2 / 2), (2 * X2 - 0.2, 2 * Y2 - 0.2, Z2))
    S.box("Lawn", (0, 0, Z2 + 0.025), (2 * (X2 - T2), 2 * (Y2 - T2), 0.05), collide=False)
    S.floor(0, 0, 2 * X2, 2 * Y2, Z2 + 0.05)
    S.box("White", (0, 0, (Z2 + Z3) / 2), (2 * X3, 2 * Y3, Z3 - Z2))
    S.box("Flag", (0, 0, Z3 + 0.025), (2 * X3 - 0.6, 2 * Y3 - 0.6, 0.05), collide=False)
    S.floor(0, 0, 2 * X3, 2 * Y3, Z3 + 0.05)
    # inner terrace parapet (crenellated), a gap for the ramp at the front
    for (a, b, gap) in (((-X3, -Y3), (X3, -Y3), (X3 - 3.2, X3 + 3.2)), ((X3, -Y3), (X3, Y3), None), ((X3, Y3), (-X3, Y3), None), ((-X3, Y3), (-X3, -Y3), None)):
        fn = lambda p, q: (S.seg("White", p, q, Z2, Z3 + 0.6, 0.7), S.merlons("White", p, q, Z3 + 0.6, 0.7, w=0.7, gap=0.5, h=0.8))
        skip_line(S, fn, a, b, [gap] if gap else [])
    # ramps up the hill: outer ward -> middle gate -> inner gate (gravel, with low side walls)
    road(S, -Y2 - 7.0, -Y2, 0.05, Z2 + 0.05, 6.0)
    road(S, -Y3 - 7.0, -Y3, Z2 + 0.05, Z3 + 0.05, 5.0)
    # outside the gate: an apron where the winding road arrives
    S.box("Gravel", (0, -Y1 - 12.0, 0.03), (8.0, 14.0, 0.06), collide=False)
    S.floor(0, -Y1 - 12.0, 8.0, 14.0, 0.06)


def road(S, ya, yb, za, zb, w):
    S.stairs("Gravel", 0, ya, math.pi / 2, w, za, zb, yb - ya)
    for sx in (-1, 1):
        S.seg("White", (sx * (w / 2 + 0.3), ya), (sx * (w / 2 + 0.3), yb), za, zb + 0.8, 0.5)


def ring(S, X, Y, T, H, z0, towers, tw, gate_gap, chunk, stairs_at):
    """A rectangular ring wall (centre line inset T/2 from X, Y) with a walk on top at H, merlons outside,
    a rail inside, square tower rooms where `towers` are (they sit astride the walk), stairs up from z0."""
    S.chunk(chunk)
    xc, yc = X - T / 2, Y - T / 2
    sides = [((-X, -yc), (X, -yc)), ((-X, yc), (X, yc)), ((-xc, -Y + T), (-xc, Y - T)), ((xc, -Y + T), (xc, Y - T))]
    for k, (a, b) in enumerate(sides):
        if k == 0 and gate_gap:
            S.wall("White", a, b, 0, H, T, [{"at": X, "w": gate_gap[0], "h": gate_gap[1], "sill": z0 if z0 > 0 else 0.0, "block": False, "arch": "round"}], arch="round")
        else:
            S.seg("White", a, b, 0, H, T)
        S.floor((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, abs(b[0] - a[0]) or T, abs(b[1] - a[1]) or T, H)
    for (a, b) in sides[:2]:
        S.box("Flag", ((a[0] + b[0]) / 2, a[1], H + 0.01), (abs(b[0] - a[0]), T, 0.02), collide=False)
    for (a, b) in sides[2:]:
        S.box("Flag", (a[0], (a[1] + b[1]) / 2, H + 0.01), (T, abs(b[1] - a[1]), 0.02), collide=False)
    # string course
    for (a, b) in (((-X, -Y), (X, -Y)), ((X, -Y), (X, Y)), ((X, Y), (-X, Y)), ((-X, Y), (-X, -Y))):
        S.seg("WhiteTrim", a, b, H - 0.7, H - 0.45, 0.35, collide=False)
    tsk = lambda a, b: [(t0, t1) for (t0, t1) in tower_spans(a, b, towers, tw)]
    for (a, b, out_off) in (((-X, -Y + 0.3), (X, -Y + 0.3), 1), ((-X, Y - 0.3), (X, Y - 0.3), 1), ((-X + 0.3, -Y), (-X + 0.3, Y), 1), ((X - 0.3, -Y), (X - 0.3, Y), 1)):
        skip_line(S, lambda p, q: S.merlons("White", p, q, H, 0.6, w=0.8, gap=0.6, h=1.1, cap="WhiteTrim"), a, b, tsk(a, b))
    gaps = {}
    for (sx, y0, d) in stairs_at:
        yt = y0 + d * (H - z0) / B.TAN
        lo, hi = sorted((yt - d * 0.3, yt + d * 2.4))
        gaps.setdefault(sx, []).append((lo, hi))
    Xi, Yi = X - T - 0.2, Y - T - 0.2
    for (a, b) in (((-Xi, -Yi), (Xi, -Yi)), ((-Xi, Yi), (Xi, Yi))):
        skip_line(S, lambda p, q: S.seg("WhiteTrim", p, q, H, H + 1.0, 0.4), a, b, tsk(a, b))
    for sx in (-1, 1):
        a, b = (sx * Xi, -Yi), (sx * Xi, Yi)
        skip_line(S, lambda p, q: S.seg("WhiteTrim", p, q, H, H + 1.0, 0.4), a, b, tsk(a, b) + [(lo + Yi, hi + Yi) for (lo, hi) in gaps.get(sx, [])])
    for (sx, y0, d) in stairs_at:
        x = sx * (X - T - 1.15)
        run = (H - z0) / B.TAN
        S.stairs("White", x, y0, math.pi / 2 * d, 2.2, z0, H, run)
        yt = y0 + d * run
        S.box("White", (x, yt + d * 1.1, (z0 + H) / 2), (2.2, 2.2, H - z0))
        S.floor(x, yt + d * 1.1, 2.2, 2.2, H)
        S.seg("WhiteTrim", (x - sx * 1.1, yt), (x - sx * 1.1, yt + d * 2.2), H, H + 1.0, 0.3)
        S.seg("WhiteTrim", (x - 1.1, yt + d * 2.2), (x + 1.1, yt + d * 2.2), H, H + 1.0, 0.3)
    for (c, kind) in towers:
        tower_room(S, c, tw, H, kind, chunk)


def tower_spans(a, b, towers, tw):
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    ux, uy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
    out = []
    for (c, _) in towers:
        t = (c[0] - a[0]) * ux + (c[1] - a[1]) * uy
        d = abs((c[0] - a[0]) * -uy + (c[1] - a[1]) * ux)
        if d < tw / 2 + 0.8:
            out.append((t - tw / 2 - 0.4, t + tw / 2 + 0.4))
    return out


def tower_room(S, c, tw, H, kind, chunk):
    """A square tower astride the wall walk: solid below the walk, a guard room at walk level with doors
    where the walk comes in, stairs up to a crenellated roof."""
    h = tw / 2
    x0, y0, x1, y1 = c[0] - h, c[1] - h, c[0] + h, c[1] + h
    doors = []
    for (side, at) in kind["doors"]:
        doors.append((side, at, 1.6))
    lv = [H, H + 4.6, H + 9.0] if kind.get("tall") else [H, H + 4.6]
    st = tower_stairs(c, h, [d[0] for d in doors], len(lv) - 1)
    B.block(S, x0, y0, x1, y1, lv, "White", "Plaster", ["Planks"], "Ceiling", t=0.8, doors=doors, windows={0: 3.2, 1: 3.2},
            win=(0.9, 1.8, 1.0), stairs=st, roof="merlons", roof_mat="Flag", merlon_mat="White", trim="WhiteTrim",
            arch="pointed", door_h=2.6, steps=False)
    S.chunk(chunk + "_inside")
    z = H
    name = kind["name"]
    low = st[0]
    sg = 0 if low[2] == 0.0 else (-1 if low[0] < c[0] else 1)    # where the stair well is: south row, west or east
    tx = c[0] - (sg or 1) * (h - 2.0)
    F.table(S, tx, c[1] + h - 2.0, z, 0.0, 1.4, 0.8)
    F.chair(S, tx, c[1] + h - 2.9, z, math.pi)
    F.barrel(S, c[0] - sg * (h - 1.0), c[1] - h + 1.0, z) if sg else F.barrel(S, c[0] + h - 1.0, c[1] + h - 1.0, z)
    S.light((c[0] - sg * 1.0, c[1], z + 3.0), 7.0)
    S.room(name, (c[0] - sg * 1.0, c[1] + (0.0 if sg else 1.0), z), 0)
    if kind.get("tall"):
        S.room(name + " upper room", (c[0] - sg * 1.0, c[1] - (1.5 if sg else 0.5), lv[1]), 1)
    S.room(name + " roof", (c[0] - 1.0, c[1] - 1.0, lv[-1]), len(lv) - 1)
    S.chunk(chunk)


def tower_stairs(c, h, door_sides, n, w=1.1):
    """Stair wells for a square tower room: even levels along a side wall clear of the doors, odd levels along the north wall."""
    if "E" in door_sides and "W" in door_sides:
        low = (c[0] - h + 1.4, c[1] - h + 0.6, 0.0, w)
    elif "E" in door_sides:
        low = (c[0] - h + 0.6 + 2 * w + 0.2, c[1] - h + 1.4, math.pi / 2, w)
    else:
        low = (c[0] + h - 0.6, c[1] - h + 1.4, math.pi / 2, w)
    # the upper well along the north wall, its foot reached along the side away from the lower well
    if low[2] == math.pi / 2 and low[0] < c[0]:
        high = (c[0] + h - 1.4, c[1] + h - 0.6, math.pi, w)
    else:
        high = (c[0] - h + 1.4, c[1] + h - 0.6 - 2 * w - 0.2, 0.0, w)
    return {k: (low if k % 2 == 0 else high) for k in range(n)}


def gatehouse(S):
    """Twin round towers either side of a vaulted gate passage through the outer wall; a roof reached from the walk."""
    S.chunk("castle_gate")
    half, top = 9.0, 14.0
    yo, yi = -Y1 - 4.0, -Y1 + T1 + 3.0
    yc, dep = (yo + yi) / 2, yi - yo
    tw = 2.5
    for sx in (-1, 1):
        S.box("White", (sx * (tw + half) / 2, yc, top / 2), (half - tw, dep, top))
    S.box("White", (0, yc, (6.0 + top) / 2), (2 * tw, dep, top - 6.0))
    S.arch_panel("White", (0, yc), 0.0, 2 * tw, dep, 3.6, 6.01, "round")
    S.box("Flag", (0, yc, 0.03), (2 * tw, dep, 0.06), collide=False)
    S.floor(0, yc, 2 * tw, dep, 0.06)
    S.floor(0, yc, 2 * half, dep, top)
    # portcullis (raised) and doors
    S.box("Iron", (0, yo + 1.0, 5.3), (2 * tw, 0.12, 1.2), collide=False)
    for k in range(6):
        S.box("Iron", (-tw + 0.4 + k * 0.84, yo + 1.0, 4.6), (0.08, 0.1, 1.6), collide=False)
    for sx in (-1, 1):
        S.box("Wood", (sx * (tw - 0.12), yi - 1.4, 2.0), (0.15, 2.2, 4.0), collide=False)
    for sx in (-1, 1):
        c = (sx * (half - 2.0), yo + 0.6)
        S.lathe("White", [(4.8, 0), (4.8, 1.0), (4.5, 1.4), (4.5, top + 2.0)], (c[0], c[1], 0), segs=28, smooth=True)
        S.lathe("WhiteTrim", [(4.7, top - 0.6), (4.7, top - 0.3)], (c[0], c[1], 0), segs=28, smooth=True)
        S.disc("Flag", (c[0], c[1], top + 2.0), 4.5, segs=28)
        for k in range(6):
            x = -4.5 + 9.0 * (k + 0.5) / 6
            d = 2 * math.sqrt(max(0.0, 4.5 ** 2 - x * x))
            S.collide((c[0] + x, c[1], (top + 2.0) / 2), (1.51, d, top + 2.0))
        S.floor(c[0], c[1], 6.0, 6.0, top + 2.0)
        B.rim(S, c, 4.3, top + 2.0, lambda p: False, lambda p: True, "White", "White", segs=28)
        # windows (arrow slits)
        for k in range(5):
            a = -math.pi / 2 + (k - 2) * 0.45
            p = (c[0] + 4.52 * math.cos(a), c[1] + 4.52 * math.sin(a))
            S.box("Soot", (p[0], p[1], 8.0 + (k % 2) * 3.0), (0.3, 0.06, 1.4), a + math.pi / 2, collide=False)
    # stairs from the gate roof to each tower top (along the roof's back edge, toward the towers)
    for sx in (-1, 1):
        run = 2.0 / B.TAN
        S.stairs("White", sx * 3.4, yi - 1.0, -math.pi / 2, 1.8, top, top + 2.0, run)
    S.merlons("White", (-half + 0.3, yi - 0.3), (half - 0.3, yi - 0.3), top, 0.6, w=0.8, gap=0.6, h=1.1, cap="WhiteTrim")
    walk = -Y1 + T1 / 2
    for sx in (-1, 1):
        S.seg("WhiteTrim", (sx * half, yo + 5.0), (sx * half, walk - 1.4), top, top + 1.0, 0.4)
        S.seg("WhiteTrim", (sx * half, walk + 1.4), (sx * half, yi), top, top + 1.0, 0.4)
        run = (top - H1) / B.TAN
        S.stairs("White", sx * (half + run), walk, math.pi if sx > 0 else 0.0, 2.4, H1, top, run)
    S.spot("gate_out", (0, yo - 6.0, 0.06))
    S.spot("gate_in", (0, yi + 3.0, 0.06))
    S.spot("gate_roof", (0, yc, top))
    S.room("Gatehouse roof", (0, yi - 2.5, top), 1)


# ====================================================================
# Gardens
# ====================================================================

def parterre(S, x0, y0, x1, y1, z):
    """A formal garden bed: lawn edged with clipped box hedge, a cross of gravel paths, a topiary in each quarter."""
    S.box("Gravel", ((x0 + x1) / 2, (y0 + y1) / 2, z + 0.02), (x1 - x0, y1 - y0, 0.04), collide=False)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    for (a0, b0, a1, b1) in ((x0 + 0.6, y0 + 0.6, cx - 0.8, cy - 0.8), (cx + 0.8, y0 + 0.6, x1 - 0.6, cy - 0.8), (x0 + 0.6, cy + 0.8, cx - 0.8, y1 - 0.6), (cx + 0.8, cy + 0.8, x1 - 0.6, y1 - 0.6)):
        S.box("Lawn", ((a0 + a1) / 2, (b0 + b1) / 2, z + 0.06), (a1 - a0, b1 - b0, 0.08), collide=False)
        for (p, q) in (((a0, b0), (a1, b0)), ((a1, b0), (a1, b1)), ((a1, b1), (a0, b1)), ((a0, b1), (a0, b0))):
            S.seg("Hedge", p, q, z, z + 0.55, 0.4, collide=False)
        S.collide(((a0 + a1) / 2, (b0 + b1) / 2, z + 0.3), (a1 - a0, b1 - b0, 0.6))
        mx, my = (a0 + a1) / 2, (b0 + b1) / 2
        S.prism("Flowers", (mx, my), min(a1 - a0, b1 - b0) * 0.28, z + 0.1, z + 0.35, n=12)
        S.lathe("Hedge", [(0.0, 0.3), (0.5, 0.5), (0.55, 0.9), (0.3, 1.4), (0.0, 1.6)], (mx, my, z), segs=10)
    S.floor(cx, cy, x1 - x0, y1 - y0, z + 0.04)


def fountain(S, c, z, r=2.0):
    S.prism("WhiteTrim", c, r, z, z + 0.6, n=12)
    S.prism("Water", c, r - 0.25, z + 0.45, z + 0.5, n=12)
    S.collide((c[0], c[1], z + 0.3), (2 * r * 0.95, 2 * r * 0.95, 0.6))
    S.lathe("Marble", [(0.0, 0.45), (0.25, 0.45), (0.15, 1.0), (0.8, 1.3), (0.8, 1.4), (0.12, 1.4), (0.1, 2.0), (0.35, 2.1), (0.0, 2.3)], (c[0], c[1], z), segs=12)
    S.lathe("Water", [(0.0, 2.3), (0.08, 2.35), (0.0, 2.8)], (c[0], c[1], z), segs=6)


def gardens(S):
    S.chunk("castle_gardens")
    # outer ward: parterres either side of the road, avenues of trees round the hill
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 6.0, sx * 30.0))
        parterre(S, x0, -54.0, x1, -45.5, 0.05)
        for k in range(9):
            y = -38.0 + k * 9.5
            F.tree(S, sx * 52.0, y, 0.05, "round" if k % 2 else "cypress", 6.0)
    for k in range(6):
        F.tree(S, -40.0 + k * 16.0, 50.5, 0.05, "round", 6.0)
    # middle ward front: parterres left and right of the ramp
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 5.0, sx * 25.0))
        parterre(S, x0, -38.5, x1, -28.0, Z2 + 0.05)
    # inner court: parterres round a fountain
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 4.0, sx * 24.0))
        parterre(S, x0, -24.0, x1, -10.0, Z3 + 0.05)
    fountain(S, (0, -17.0), Z3 + 0.05, 2.2)


# ====================================================================
# Buildings
# ====================================================================

def keep(S):
    S.chunk("castle_keep")
    x0, x1, y0, y1 = -22.0, 22.0, -6.0, 22.0
    lv = [Z3 + 0.9, Z3 + 6.4, Z3 + 11.9, Z3 + 17.4]
    w = 1.3
    parts = [((-8, y0), (-8, y1), [7.0, 21.0]), ((8, y0), (8, y1), [7.0, 21.0]), ((x0, 8), (-8, 8), []), ((8, 8), (x1, 8), [])]
    B.block(S, x0, y0, x1, y1, lv, "White", "Plaster", ["Flag", "Planks", "Planks"], "Ceiling", t=1.0,
            doors=[("S", 22.0, 2.8), ("N", 22.0, 2.0)], windows={0: 3.6, 1: 3.6, 2: 3.6}, win=(1.3, 2.6, 1.0),
            partitions={0: parts, 1: parts, 2: parts},
            stairs={0: (3.0, 11.0, math.pi / 2, w), 1: (-3.0, 11.0, math.pi / 2, w), 2: (3.0, 11.0, math.pi / 2, w)},
            roof="merlons", roof_mat="Flag", merlon_mat="White", trim="WhiteTrim", arch="pointed", door_h=3.6, base=Z3)
    # corner towers and the tall central tower on the roof
    zr = lv[-1]
    for (cx, cy, name) in ((-17.0, -1.0, "South-west Tower"), (17.0, -1.0, "South-east Tower"), (-17.0, 17.0, "North-west Tower"), (17.0, 17.0, "North-east Tower")):
        h = 4.5
        door_side = "E" if cx < 0 else "W"
        B.block(S, cx - h, cy - h, cx + h, cy + h, [zr, zr + 5.0, zr + 10.0], "White", "Plaster", ["Planks"], "Ceiling", t=0.8,
                doors=[(door_side, h, 1.6)], windows={0: 2.6, 1: 2.6}, win=(0.9, 1.9, 1.0),
                stairs=tower_stairs((cx, cy), h, [door_side], 2, 1.0),
                roof="merlons", roof_mat="Flag", merlon_mat="White", trim="WhiteTrim", arch="pointed", door_h=2.6, base=zr, steps=False)
        S.chunk("castle_keep_inside")
        sg = -1 if cx < 0 else 1     # the side the stair well is on; furniture keeps to the other side
        F.candle_stand(S, cx - sg * 1.6, cy + 1.6, zr)
        F.chest(S, cx - sg * 2.6, cy + 2.6, zr, 0.0, "Wood", "Iron")
        F.bed(S, cx - sg * 2.4, cy - 1.0, zr + 5.0, math.pi / 2, "Wood", "Linen", "Wool", "Wool", w=1.2, L=2.0, posts=False)
        F.table(S, cx - sg * 1.2, cy - 3.2, zr + 5.0, 0.0, 1.0, 0.7)
        S.light((cx, cy, zr + 3.5), 7.0)
        S.room(name, (cx - sg * 1.6, cy - 2.6, zr), 0)
        S.room(name + " upper room", (cx - sg * 0.5, cy - 1.0, zr + 5.0), 1)
        S.room(name + " roof", (cx, cy, zr + 10.0), 2)
        S.chunk("castle_keep")
    h = 4.5
    clv = [zr, zr + 5.0, zr + 10.0, zr + 15.0]
    B.block(S, -h, 2.0 - h, h, 2.0 + h, clv, "White", "Plaster", ["Planks"], "Ceiling", t=0.8,
            doors=[("S", h, 1.8)], windows={0: 2.8, 1: 2.8, 2: 2.8}, win=(1.0, 2.0, 1.0),
            stairs=tower_stairs((0.0, 2.0), h, ["S"], 3),
            roof="merlons", roof_mat="Flag", merlon_mat="White", trim="WhiteTrim", arch="pointed", door_h=2.8, base=zr, steps=False)
    S.tube("Wood", (h - 1.0, 2.0 + h - 1.0, clv[-1]), (h - 1.0, 2.0 + h - 1.0, clv[-1] + 6.0), 0.08, 6)
    S.box("TapestryBlue", (h - 1.0 + 0.9, 2.0 + h - 1.0, clv[-1] + 5.2), (1.8, 0.03, 1.2), collide=False, uv01=True)
    S.spot("keep_door", (0, y0 - 3.0, Z3 + 0.05))
    S.spot("tower_top", (-2.0, 0.0, clv[-1]))
    S.room("Central Tower", (-2.5, 0.0, zr), 0)
    S.room("Central Tower upper room", (-2.5, 0.0, zr + 5.0), 1)
    S.room("Central Tower lookout", (-2.0, -0.5, zr + 10.0), 2)
    S.room("Central Tower roof", (-2.0, 0.0, clv[-1]), 3)
    S.room("Keep roof", (-10.0, 6.0, zr), 3)
    # inside the keep
    S.chunk("castle_keep_inside")
    z = lv[0]
    # ground: entrance hall (centre), hall of arms (west front), library (west back), council (east front), treasury (east back)
    F.carpet(S, 0, 2.0, z, 4.0, 14.0, "CarpetRed")
    for k in range(3):
        F.banner(S, -7.4, -1.0 + k * 7.0, z + 5.0, math.pi / 2, "TapestryBlue" if k % 2 else "TapestryRed", 2.4)
        F.banner(S, 7.4, -1.0 + k * 7.0, z + 5.0, -math.pi / 2, "TapestryRed" if k % 2 else "TapestryBlue", 2.4)
    F.chandelier(S, 0, 3.0, lv[1] - 0.35, 1.4, 1.0)
    S.room("Entrance Hall", (0, -2.5, z), 0)
    for k in range(4):
        F.armour_stand(S, -20.5, -3.0 + k * 3.0, z, math.pi / 2)
    F.weapon_rack(S, -14.0, 7.2, z, 0.0, "Wood", "Steel")
    F.tapestry(S, -14.0, -5.35, z + 0.8, math.pi, 3.0, 3.0, "TapestryRed")
    F.chandelier(S, -14.5, 1.0, lv[1] - 0.35, 1.2, 0.8)
    S.room("Hall of Arms", (-14.0, 1.0, z), 0)
    for k in range(3):
        F.shelf(S, -20.9, 11.0 + k * 3.4, z, -math.pi / 2 + math.pi, 3.0)
    F.shelf(S, -14.0, 21.2, z, 0.0, 3.0)
    F.table(S, -14.0, 14.5, z, 0.0, 2.0, 1.0)
    F.chair(S, -14.0, 13.5, z, math.pi)
    F.carpet(S, -14.0, 14.5, z, 4.0, 5.0, "CarpetBlue")
    F.candle_stand(S, -11.0, 12.0, z)
    F.chandelier(S, -14.5, 15.0, lv[1] - 0.35, 1.2, 0.8)
    S.room("Library", (-11.5, 17.5, z), 0)
    F.table(S, 14.5, 1.0, z, 0.0, 4.0, 1.6)
    for k in range(3):
        F.chair(S, 13.2 + k * 1.3, -0.4, z, math.pi, "Wood", "Velvet", True)
        F.chair(S, 13.2 + k * 1.3, 2.4, z, 0.0, "Wood", "Velvet", True)
    F.tapestry(S, 14.5, -5.35, z + 0.8, math.pi, 3.0, 3.0, "TapestryBlue")
    F.carpet(S, 14.5, 1.0, z, 6.0, 4.6, "CarpetRed")
    F.chandelier(S, 14.5, 1.0, lv[1] - 0.35, 1.2, 0.8)
    S.room("Council Chamber", (11.5, 5.5, z), 0)
    for k in range(4):
        F.chest(S, 12.0 + k * 2.4, 20.8, z, 0.0, "Wood", "Gold")
    F.armour_stand(S, 20.5, 14.0, z, -math.pi / 2)
    F.candle_stand(S, 11.0, 12.0, z)
    S.room("Treasury", (11.5, 14.0, z), 0)
    # first floor: the lord's chamber, the lady's chamber, the solar, the chapel of the keep
    z = lv[1]
    F.bed(S, -14.0, 3.5, z, math.pi, "Wood", "Linen", "Velvet", "Velvet", 2.2, 2.4)
    F.wardrobe(S, -20.5, 0.0, z, math.pi / 2 + math.pi)
    F.chest(S, -10.5, -4.8, z, math.pi)
    F.carpet(S, -14.0, 0.0, z, 5.0, 4.0, "CarpetRed")
    F.fireplace(S, -21.0 + 0.45, 3.5, z, -math.pi / 2, 2.4)
    S.room("Lord's Chamber", (-11.0, -2.5, z), 1)
    F.bed(S, 14.0, 3.5, z, math.pi, "Wood", "Linen", "SilkRed", "SilkGold", 2.2, 2.4)
    F.wardrobe(S, 20.5, 0.0, z, -math.pi / 2 + math.pi)
    F.table(S, 11.0, -4.4, z, 0.0, 1.4, 0.7)
    F.chair(S, 11.0, -3.6, z, 0.0, "Wood", "SilkRed")
    F.carpet(S, 14.0, 0.0, z, 5.0, 4.0, "CarpetBlue")
    F.chandelier(S, 14.0, 1.0, lv[2] - 0.35, 1.0, 0.7)
    S.room("Lady's Chamber", (11.0, -2.5, z), 1)
    F.fireplace(S, -21.0 + 0.45, 15.0, z, -math.pi / 2, 2.4)
    for k in range(2):
        F.chair(S, -17.5, 13.8 + k * 2.4, z, -math.pi / 2, "Wood", "Velvet", True)
    F.carpet(S, -15.0, 15.0, z, 5.0, 6.0, "CarpetRed")
    F.table(S, -12.5, 18.0, z, 0.0, 1.6, 0.9)
    F.shelf(S, -14.0, 21.2, z, 0.0, 3.0)
    S.room("Solar", (-11.0, 12.0, z), 1)
    F.altar(S, 14.0, 20.4, z, math.pi)
    for k in range(3):
        F.pew(S, 14.0, 12.0 + k * 2.0, z, math.pi, 4.0)
    F.candle_stand(S, 11.0, 19.5, z)
    F.candle_stand(S, 17.0, 19.5, z)
    S.room("Keep Chapel", (11.0, 10.5, z), 1)
    F.carpet(S, 0, 2.0, z, 4.0, 14.0, "CarpetBlue")
    F.chandelier(S, 0, 3.0, lv[2] - 0.35, 1.2, 0.9)
    S.room("Gallery", (0, -2.5, z), 1)
    # second floor: guest chambers, wardrobe room, map room
    z = lv[2]
    for (cx, cy, nm) in ((-14.0, 0.0, "Guest Chamber"), (14.0, 0.0, "Knight's Chamber")):
        F.bed(S, cx, cy + 3.5, z, math.pi, "Wood", "Linen", "SilkGreen" if cx < 0 else "Wool", "SilkGreen" if cx < 0 else "Wool", 2.0, 2.3)
        F.chest(S, cx + 4.0, cy - 4.6, z, math.pi)
        F.carpet(S, cx, cy - 1.5, z, 4.0, 3.0, "CarpetRed" if cx < 0 else "CarpetBlue")
        F.candle_stand(S, cx - 4.0, cy - 3.0, z)
        S.room(nm, (cx + 3.0, cy - 2.5, z), 2)
    for k in range(3):
        F.wardrobe(S, -20.8, 10.5 + k * 3.2, z, -math.pi / 2 + math.pi)
    F.chest(S, -12.0, 20.8, z, 0.0)
    S.room("Wardrobe Room", (-11.0, 12.0, z), 2)
    F.table(S, 14.0, 15.0, z, 0.0, 3.0, 2.0)
    S.box("Linen", (14.0, 15.0, z + 0.79), (2.6, 1.7, 0.01), collide=False)
    F.shelf(S, 14.0, 21.2, z, 0.0, 3.0)
    F.chandelier(S, 14.0, 15.0, lv[3] - 0.35, 1.0, 0.7)
    S.room("Map Room", (11.0, 11.0, z), 2)
    S.room("Upper Gallery", (0, -2.5, z), 2)
    # central tower furnishing
    F.table(S, -2.0, 4.5, zr + 5.0, 0.0, 1.4, 0.8)
    F.chair(S, -2.0, 3.6, zr + 5.0, math.pi)
    F.shelf(S, -2.5, 6.0, zr + 10.0, 0.0, 2.0)
    S.light((0, 2.0, zr + 3.5), 8.0)
    S.light((0, 2.0, zr + 8.5), 8.0)


def great_hall(S, sx):
    """East: the great hall (banquets, the lord's dais). West: the chapel. One tall storey, a roof walk."""
    name = "hall" if sx > 0 else "chapel"
    S.chunk("castle_" + name)
    x0, x1 = sorted((sx * 30.0, sx * 38.6))
    y0, y1 = -14.0, 20.0 if sx > 0 else 14.0
    lv = [Z2 + 0.65, Z2 + 9.0]
    B.block(S, x0, y0, x1, y1, lv, "White", "Plaster", ["Flag"], "Ceiling", t=0.8,
            doors=[("S", 4.3, 2.4)], windows={0: 3.4}, win=(1.4, 4.2, 2.2),
            stairs={0: (x1 - 0.5, y1 - 8.0, math.pi / 2, 1.2)} if sx > 0 else {0: (x0 + 2.9, y0 + 1.6, math.pi / 2, 1.2)},
            roof="merlons", roof_mat="Flag", merlon_mat="White", trim="WhiteTrim", arch="pointed", door_h=3.6, base=Z2)
    S.chunk("castle_" + name + "_inside")
    z = lv[0]
    cx = (x0 + x1) / 2
    if sx > 0:
        F.throne(S, cx - 0.6, y1 - 10.6, z, 0.0)
        F.banquet(S, cx - 1.5, -2.0, z, 0.0, 12.0)
        F.fireplace(S, x0 + 0.45, 6.5, z, -math.pi / 2, 3.0)
        for k in range(3):
            F.tapestry(S, x1 - 0.45, -9.0 + k * 6.0, z + 1.6, -math.pi / 2 + math.pi, 2.4, 3.6, "TapestryRed" if k % 2 else "TapestryBlue")
            F.chandelier(S, cx - 1.0, -8.0 + k * 7.0, lv[1] - 0.35, 2.4, 1.1)
        for k in range(4):
            F.banner(S, x0 + 0.5, -11.0 + k * 3.0 if k < 2 else 10.0 + k, z + 7.4, -math.pi / 2, "TapestryBlue", 2.6)
        F.carpet(S, cx - 0.6, y1 - 12.6, z, 2.0, 4.0, "CarpetRed")
        S.spot("hall_throne", (cx - 0.6, y1 - 13.2, z))
        S.room("Great Hall", (cx - 2.0, -9.0, z), 0)
        S.room("Great Hall roof", (cx - 1.0, 0.0, lv[1]), 1)
    else:
        F.altar(S, cx + 0.6, y1 - 1.6, z, math.pi)
        S.box("Marble", (cx + 0.6, y1 - 1.6, z + 0.1), (4.0, 2.6, 0.2))
        for k in range(6):
            F.pew(S, cx - 0.4, -3.0 + k * 2.0, z, math.pi, 3.0)
        for k in range(3):
            F.candle_stand(S, x1 - 0.8, -8.0 + k * 7.0, z)
            F.chandelier(S, cx, -9.0 + k * 7.5, lv[1] - 0.35, 2.4, 0.9, 6)
        F.carpet(S, cx + 1.6, 0.0, z, 1.4, 22.0, "CarpetRed")
        S.room("Chapel", (cx + 1.6, -9.0, z), 0)
        S.room("Chapel roof", (cx, 0.0, lv[1]), 1)
    # stained glass in the windows
    S.chunk("castle_" + name)
    L = y1 - y0
    n = max(1, int((L - 2) / 3.4))
    for side_x in (x0, x1):
        for k in range(n):
            at = (k + 0.5) * L / n
            S.box("Glass", (side_x, y0 + at, lv[0] + 2.2 + 2.1), (0.06, 1.38, 4.18), collide=False)


def service_wing(S):
    """North of the keep: kitchen and barracks below, storerooms and servants' rooms above."""
    S.chunk("castle_service")
    x0, x1, y0, y1 = -20.0, 20.0, 28.0, 38.5
    lv = [Z2 + 0.65, Z2 + 5.6, Z2 + 10.4]
    B.block(S, x0, y0, x1, y1, lv, "White", "Plaster", ["Flag", "Planks"], "Ceiling", t=0.8,
            doors=[("W", 5.2, 2.0), ("E", 5.2, 2.0)], windows={0: 4.0, 1: 4.0}, win=(1.1, 2.0, 1.0),
            partitions={0: [((0, y0), (0, y1), [5.2])], 1: [((0, y0), (0, y1), [5.2])]},
            stairs={0: (-3.0, y0 + 0.6 + 2.5, math.pi, 1.2), 1: (3.0, y0 + 0.6, 0.0, 1.2)},
            roof="merlons", roof_mat="Flag", merlon_mat="White", trim="WhiteTrim", arch="pointed", base=Z2)
    S.chunk("castle_service_inside")
    z = lv[0]
    F.fireplace(S, -12.0, y1 - 0.55, z, 0.0, 3.2)
    F.cauldron(S, -12.0, y1 - 1.7, z)
    F.table(S, -12.0, 32.0, z, 0.0, 3.0, 1.0)
    for k in range(4):
        F.barrel(S, -18.8, 29.5 + k * 0.9, z)
    F.shelf(S, -5.0, y1 - 0.6, z, 0.0, 2.4)
    S.room("Kitchen", (-15.5, 31.5, z), 0)
    for k in range(4):
        F.bunk(S, 3.5 + k * 3.6, y1 - 1.5, z, 0.0)
    F.weapon_rack(S, 18.9, 33.0, z, -math.pi / 2, "Wood", "Steel")
    F.armour_stand(S, 6.0, 29.5, z, math.pi)
    F.table(S, 12.0, 31.0, z, 0.0, 2.4, 0.9)
    S.room("Barracks", (16.0, 30.0, z), 0)
    z = lv[1]
    for k in range(5):
        F.crate(S, -18.5 + k * 1.1, y1 - 1.2, z)
    F.chest(S, -8.0, y1 - 1.0, z, 0.0)
    S.room("Storeroom", (-13.0, 31.0, z), 1)
    for k in range(3):
        F.bed(S, 6.0 + k * 4.0, y1 - 1.6, z, 0.0, "Wood", "Linen", "Wool", "Wool", 1.2, 2.0, posts=False)
    F.table(S, 15.0, 30.5, z, 0.0, 1.6, 0.8)
    S.room("Servants' Rooms", (16.0, 30.0, z), 1)
    S.room("Service roof", (-6.0, 34.0, lv[2]), 2)
    for (x, y, zz) in ((-12, 32, lv[1] - 1), (12, 32, lv[1] - 1), (-12, 32, lv[2] - 1), (12, 32, lv[2] - 1)):
        S.light((x, y, zz), 8.0)


def middle_gate(S):
    S.chunk("castle_middle")
    for sx in (-1, 1):
        c = (sx * 5.5, -Y2 + T2 / 2)
        S.box("White", (c[0], c[1], 8.0), (3.0, 4.0, 16.0))
        S.merlons("White", (c[0] - 1.5, c[1] - 2.0), (c[0] + 1.5, c[1] - 2.0), 16.0, 0.5, w=0.6, gap=0.4, h=0.9)
        S.box("WhiteTrim", (c[0], c[1], 15.5), (3.3, 4.3, 0.3), collide=False)


def build():
    K.clear()
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    materials()
    S = K.Site("white_castle")
    terraces(S)
    xc1, yc1 = X1 - T1 / 2, Y1 - T1 / 2
    outer = [((-xc1, -yc1), {"name": "South-west Watchtower", "doors": [("E", TW1 / 2), ("N", TW1 / 2)]}),
             ((xc1, -yc1), {"name": "South-east Watchtower", "doors": [("W", TW1 / 2), ("N", TW1 / 2)]}),
             ((-xc1, yc1), {"name": "North-west Watchtower", "doors": [("E", TW1 / 2), ("S", TW1 / 2)], "tall": True}),
             ((xc1, yc1), {"name": "North-east Watchtower", "doors": [("W", TW1 / 2), ("S", TW1 / 2)], "tall": True}),
             ((-xc1, 0.0), {"name": "West Tower", "doors": [("S", TW1 / 2), ("N", TW1 / 2)]}),
             ((xc1, 0.0), {"name": "East Tower", "doors": [("S", TW1 / 2), ("N", TW1 / 2)]}),
             ((0.0, yc1), {"name": "North Tower", "doors": [("W", TW1 / 2), ("E", TW1 / 2)], "tall": True})]
    ring(S, X1, Y1, T1, H1, 0.05, outer, TW1, (5.0, 6.0), "castle_outer", [(-1, -44.0, 1), (1, -44.0, 1)])
    gatehouse(S)
    xc2, yc2 = X2 - T2 / 2, Y2 - T2 / 2
    mid = [((-xc2, -yc2), {"name": "Lady Tower", "doors": [("E", TW2 / 2), ("N", TW2 / 2)]}),
           ((xc2, -yc2), {"name": "Bell Tower", "doors": [("W", TW2 / 2), ("N", TW2 / 2)], "tall": True}),
           ((-xc2, yc2), {"name": "Mill Tower", "doors": [("E", TW2 / 2), ("S", TW2 / 2)]}),
           ((xc2, yc2), {"name": "Falcon Tower", "doors": [("W", TW2 / 2), ("S", TW2 / 2)], "tall": True})]
    ring(S, X2, Y2, T2, H2, Z2 + 0.05, mid, TW2, (6.0, 6.0), "castle_middle", [(-1, 20.0, 1), (1, 20.5, 1)])
    middle_gate(S)
    gardens(S)
    keep(S)
    great_hall(S, 1)
    great_hall(S, -1)
    service_wing(S)
    S.spot("outer_walk", (X1 - T1 / 2, -20.0, H1))
    S.spot("middle_walk", (X2 - T2 / 2, -10.0, H2))
    S.spot("inner_court", (0, -12.0, Z3 + 0.05))
    return S


if __name__ == "__main__":
    S = build()
    K.export(S, os.path.join(GAME, "assets", "sites", "white_castle.glb"), os.path.join(GAME, "data", "sites", "white_castle.json"),
             {"size": [2 * X1 + 14, 2 * Y1 + 30], "name": "Whitecrest Castle", "terraces": [[X1, Y1, 0.05], [X2, Y2, Z2 + 0.05], [X3, Y3, Z3 + 0.05]]})
