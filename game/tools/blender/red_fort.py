"""Kesargarh, the red sandstone palace-fort, modelled in Blender after the user's reference picture
(production/qa/reference/red_fort.jpg): a long walled rectangle on a dry plain with round domed
bastions at the corners and the middle, gatehouses at both ends, a front court with two lawns,
a drum-house gate into a great charbagh garden with a central pool and cloisters, a second gate
into the palace court: the white-domed Rang Mahal with its throne hall, side palaces with
domes and chhatris, a pillared audience hall at the back and a rear court and gate.

Every building can be walked into and every floor (and roof terrace) is reached by stairs.
Run:  /tmp/bpyenv/bin/python game/tools/blender/red_fort.py   (bpy module) or  blender -b -P ...
Writes game/assets/sites/red_fort.glb and game/data/sites/red_fort.json (colliders, floors, lights).
Blender -Y is the game's +Z: the main gate faces Blender -Y.
"""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import site_kit as K
import site_build as B
import site_furniture as F

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))

W, D, WT, WH = 48.0, 83.0, 4.0, 9.0     # outer half-width, half-depth, wall thickness, wall walk height
IX, IY = W - WT, D - WT                  # inner faces


def materials():
    m = K.mat
    m("RedSand", K.tex_red_sandstone(), rough=0.9, scale=3.0)
    m("RedTrim", K.tex_red_plaster(), rough=0.85, scale=2.0)
    m("Marble", K.tex_white_marble(), rough=0.35, scale=2.5)
    m("Inlay", K.tex_inlay(), rough=0.3, scale=3.0)
    m("Paving", K.tex_paving("paving", (0.72, 0.5, 0.38), 5), rough=0.9, scale=4.0)
    m("Lawn", K.tex_grass(), rough=1.0, scale=5.0)
    m("Hedge", K.tex_hedge(), rough=1.0, scale=2.0)
    m("Water", K.tex_water(), rough=0.05, scale=4.0)
    m("DomeRib", K.tex_ribs("dome_rib", (0.66, 0.28, 0.17), (0.92, 0.88, 0.8), 24), rough=0.7)
    m("DomeWhite", K.tex_ribs("dome_white", (0.93, 0.92, 0.88), (0.82, 0.8, 0.76), 32), rough=0.35)
    m("Lime", K.tex_fabric("lime", (0.93, 0.88, 0.78), 3), rough=0.85, scale=3.0)
    m("Ceiling", K.tex_paving("ceiling", (0.85, 0.62, 0.35), 9, size=6), rough=0.6, scale=4.0)
    m("Gold", None, (0.85, 0.62, 0.22), 0.3, metal=1.0)
    m("Brass", None, (0.78, 0.58, 0.25), 0.35, metal=1.0)
    m("Copper", None, (0.7, 0.36, 0.2), 0.4, metal=1.0)
    m("Iron", None, (0.2, 0.2, 0.21), 0.5, metal=0.8)
    m("Wood", K.tex_wood("teak", (0.38, 0.2, 0.1), 3), rough=0.6, scale=1.5)
    m("SilkRed", K.tex_fabric("silk_red", (0.62, 0.08, 0.1), 4, stripe=(0.8, 0.6, 0.2)), rough=0.5, scale=1.0)
    m("SilkGold", K.tex_fabric("silk_gold", (0.85, 0.6, 0.2), 5), rough=0.45, scale=1.0)
    m("SilkGreen", K.tex_fabric("silk_green", (0.12, 0.38, 0.24), 6, stripe=(0.85, 0.7, 0.3)), rough=0.5, scale=1.0)
    m("Linen", K.tex_fabric("linen", (0.92, 0.9, 0.84), 7), rough=0.8, scale=1.0)
    m("CarpetRed", K.tex_carpet("carpet_red", (0.55, 0.08, 0.07), (0.12, 0.14, 0.3), (0.85, 0.65, 0.3), 8), rough=0.95)
    m("CarpetBlue", K.tex_carpet("carpet_blue", (0.12, 0.16, 0.38), (0.55, 0.1, 0.08), (0.85, 0.72, 0.45), 9), rough=0.95)
    m("Books", K.tex_books(), rough=0.8)
    m("Glow", None, (1.0, 0.75, 0.4), 0.5, emit=(1.0, 0.6, 0.25), strength=3.0)
    m("Flame", None, (1.0, 0.55, 0.15), 0.5, emit=(1.0, 0.45, 0.1), strength=6.0, double=True)
    m("Hide", None, (0.78, 0.68, 0.52), 0.8)
    m("Terracotta", None, (0.62, 0.3, 0.17), 0.85)
    m("Leaf", K.tex_hedge(), rough=0.9, scale=1.5)
    m("Bark", None, (0.3, 0.22, 0.15), 0.95)
    m("Flowers", K.tex_fabric("flowers", (0.2, 0.42, 0.14), 10, stripe=(0.85, 0.25, 0.3)), rough=0.9, scale=1.5)


def skip_line(S, fn, a, b, skips):
    """Calls fn(a', b') for the parts of the line a-b outside skips: [(t0, t1)] in metres from a."""
    L = math.hypot(b[0] - a[0], b[1] - a[1])
    ux, uy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
    t = 0.0
    for (s0, s1) in sorted(skips):
        if s0 > t + 0.2:
            fn((a[0] + ux * t, a[1] + uy * t), (a[0] + ux * s0, a[1] + uy * s0))
        t = max(t, s1)
    if L > t + 0.2:
        fn((a[0] + ux * t, a[1] + uy * t), b)


# ====================================================================
# Curtain walls, bastions, gates
# ====================================================================

CORNERS = [(sx * W, sy * D) for sx in (-1, 1) for sy in (-1, 1)]
MIDS = [(sx * (W + 1), -5.0) for sx in (-1, 1)]
TURRETS = [(sx * W, y) for sx in (-1, 1) for y in (-60.0, 45.0)]
WALL_STAIRS = [(sx, y0, d) for sx in (-1, 1) for (y0, d) in ((-77.0, 1), (77.0, -1))]   # foot y, direction (+1 north)
STAIR_W = 2.2
STAIR_RUN = WH / B.TAN


def walls(S):
    S.chunk("fort_walls")
    # outer curtain: front and back walls have the gate tunnels
    for sy in (-1, 1):
        y = sy * (D - WT / 2)
        S.wall("RedSand", (-W, y), (W, y), 0, WH, WT, [{"at": W, "w": 5.0, "h": 6.5, "sill": 0.0, "block": False, "arch": "pointed"}])
    for sx in (-1, 1):
        x = sx * (W - WT / 2)
        S.seg("RedSand", (x, -D + WT), (x, D - WT), 0, WH, WT)
    # plinth band and cornice
    for (a, b) in (((-W, -D), (W, -D)), ((W, -D), (W, D)), ((W, D), (-W, D)), ((-W, D), (-W, -D))):
        S.seg("RedTrim", a, b, 0, 1.2, 0.5, collide=False)
        S.seg("RedTrim", a, b, WH - 0.6, WH - 0.35, 0.45, collide=False)
    # wall-walk floors
    S.floor(0, -(D - WT / 2), 2 * W, WT, WH)
    S.floor(0, D - WT / 2, 2 * W, WT, WH)
    for sx in (-1, 1):
        S.floor(sx * (W - WT / 2), 0, WT, 2 * D, WH)
    # walkway paving
    for sy in (-1, 1):
        S.box("Paving", (0, sy * (D - WT / 2), WH + 0.01), (2 * W, WT, 0.02), collide=False)
    for sx in (-1, 1):
        S.box("Paving", (sx * (W - WT / 2), 0, WH + 0.01), (WT, 2 * D - 2 * WT, 0.02), collide=False)
    # battlements on the outer edge, low rail on the inner edge (gaps where things stand or stairs arrive)
    bast = [(c, 7.0) for c in CORNERS] + [(c, 8.5) for c in MIDS] + [(c, 4.5) for c in TURRETS]

    def skips_for(a, b, extra=()):
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        ux, uy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
        out = list(extra)
        for (c, r) in bast:
            t = (c[0] - a[0]) * ux + (c[1] - a[1]) * uy
            d = abs((c[0] - a[0]) * -uy + (c[1] - a[1]) * ux)
            if d < r:
                h = math.sqrt(r * r - d * d)
                out.append((t - h, t + h))
        return out
    for sy, gate_half in ((-1, 12.5), (1, 9.5)):
        yo, yi = sy * (D - 0.3), sy * (IY + 0.2)
        a, b = (-W, yo), (W, yo)
        skip_line(S, lambda p, q: S.merlons("RedSand", p, q, WH, 0.6, w=0.6, gap=0.5, h=1.0, cap="RedTrim"), a, b, skips_for(a, b, [(W - gate_half, W + gate_half)]))
        a, b = (-IX, yi), (IX, yi)
        skip_line(S, lambda p, q: S.seg("RedTrim", p, q, WH, WH + 0.95, 0.4), a, b, skips_for(a, b, [(IX - gate_half, IX + gate_half)]))
    for sx in (-1, 1):
        xo, xi = sx * (W - 0.3), sx * (IX + 0.2)
        a, b = (xo, -D), (xo, D)
        skip_line(S, lambda p, q: S.merlons("RedSand", p, q, WH, 0.6, w=0.6, gap=0.5, h=1.0, cap="RedTrim"), a, b, skips_for(a, b))
        a, b = (xi, -IY), (xi, IY)
        gaps = []
        for (ssx, y0, d) in WALL_STAIRS:
            if ssx == sx:
                yt = y0 + d * STAIR_RUN
                lo, hi = sorted((yt - d * 2.5, yt + d * 2.2))
                gaps.append((lo + IY, hi + IY))
        skip_line(S, lambda p, q: S.seg("RedTrim", p, q, WH, WH + 0.95, 0.4), a, b, skips_for(a, b, gaps))
    # stairs up to the wall walk (inside the long walls) with a landing at the top
    for (sx, y0, d) in WALL_STAIRS:
        x = sx * (IX - STAIR_W / 2 - 0.05)
        S.stairs("RedSand", x, y0, math.pi / 2 * d, STAIR_W, 0.05, WH, STAIR_RUN)
        yt = y0 + d * STAIR_RUN
        S.box("RedSand", (x, yt + d * 1.1, WH / 2), (STAIR_W, 2.2, WH))
        S.floor(x, yt + d * 1.1, STAIR_W, 2.2, WH)
        S.seg("RedTrim", (x - sx * STAIR_W / 2, yt), (x - sx * STAIR_W / 2, yt + d * 2.2), WH, WH + 0.95, 0.3)
        S.seg("RedTrim", (x - STAIR_W / 2, yt + d * 2.2), (x + STAIR_W / 2, yt + d * 2.2), WH, WH + 0.95, 0.3)
    # bastions
    inside = lambda p: abs(p[0]) < IX - 0.2 and abs(p[1]) < IY - 0.2
    outside = lambda p: abs(p[0]) > W - 0.5 or abs(p[1]) > D - 0.5
    S.chunk("fort_bastions")
    for c in CORNERS:
        B.round_tower(S, c, 7.0, 0, WH, "RedSand")
        S.lathe("RedTrim", [(7.25, WH - 0.6), (7.25, WH - 0.3)], (c[0], c[1], 0), segs=28, smooth=False)
        B.rim(S, c, 6.8, WH, inside, outside, "RedSand", "RedTrim")
        B.chhatri(S, c, WH, 3.6, "DomeRib", "RedTrim", "RedTrim", n=8, h=2.9, kind="flat")
    for c in MIDS:
        B.round_tower(S, c, 8.5, 0, WH, "RedSand")
        S.lathe("RedTrim", [(8.75, WH - 0.6), (8.75, WH - 0.3)], (c[0], c[1], 0), segs=28, smooth=False)
        B.rim(S, c, 8.3, WH, inside, outside, "RedSand", "RedTrim")
        B.chhatri(S, c, WH, 4.4, "DomeWhite", "RedTrim", "RedTrim", n=8, h=3.0, kind="flat")
    for c in TURRETS:
        B.round_tower(S, c, 4.5, 0, WH, "RedSand")
        B.rim(S, c, 4.3, WH, inside, outside, "RedSand", "RedTrim")
        B.chhatri(S, c, WH, 2.0, "DomeRib", "RedTrim", "RedTrim", n=6, h=2.4, kind="onion")
    gatehouse(S, -1, 12.0, 12.0, 4.2)
    gatehouse(S, 1, 9.0, 11.0, 3.4)


def gatehouse(S, sy, half, top, tr):
    """A gatehouse across the curtain at y = sy * D: a vaulted tunnel between two octagonal towers,
    a roof terrace at `top` reached by stairs from the wall walk on both sides, chhatris on the towers."""
    S.chunk("fort_gates")
    yo, yi = sy * (D + 4.0), sy * (IY - 4.0)    # its outer and inner faces
    y0, y1 = sorted((yo, yi))
    yc = (y0 + y1) / 2
    dep = y1 - y0
    tw = 2.5     # tunnel half-width
    for sx in (-1, 1):
        S.box("RedSand", (sx * (tw + half) / 2, yc, top / 2), (half - tw, dep, top))
    S.box("RedSand", (0, yc, (6.5 + top) / 2), (2 * tw, dep, top - 6.5))
    S.arch_panel("RedSand", (0, yc), 0.0, 2 * tw, dep, 4.6, 6.51, "pointed")
    S.box("Paving", (0, yc, 0.03), (2 * tw, dep, 0.06), collide=False)
    S.floor(0, yc, 2 * tw, dep, 0.06)
    S.floor(0, yc, 2 * half, dep, top)
    # pishtaq frames (rectangular frame round the arch) on both faces, with a marble border and a jharokha above
    for face in (yo, yi):
        out = 1 if face == max(yo, yi) else -1
        fy = face + out * 0.06
        for sx in (-1, 1):
            S.box("RedTrim", (sx * (tw + 0.6), fy, 4.0), (1.0, 0.25, 8.0), collide=False)
            S.box("Marble", (sx * (tw + 0.15), fy + out * 0.05, 3.5), (0.12, 0.2, 7.0), collide=False)
        S.box("RedTrim", (0, fy, 8.3), (2 * tw + 2.2, 0.25, 0.9), collide=False)
        S.box("Marble", (0, fy + out * 0.05, 7.6), (2 * tw + 0.3, 0.2, 0.15), collide=False)
        F.jharokha(S, -5.5, face, 7.5, 0.0 if out < 0 else math.pi, 2.2)
        F.jharokha(S, 5.5, face, 7.5, 0.0 if out < 0 else math.pi, 2.2)
    # gate leaves, standing open against the tunnel sides
    for sx in (-1, 1):
        S.box("Wood", (sx * (tw - 0.12), yi - sy * 1.6, 2.8), (0.15, 2.4, 5.6), collide=False)
        for k in range(5):
            S.box("Iron", (sx * (tw - 0.2), yi - sy * 1.6, 0.8 + k * 1.1), (0.05, 2.4, 0.08), collide=False)
    # towers
    for sx in (-1, 1):
        c = (sx * (half - tr * 0.6), yo - sy * 0.5)
        S.lathe("RedSand", [(tr * 1.08, 0), (tr * 1.08, 1.2), (tr, 1.4), (tr, top)], (c[0], c[1], 0), segs=8, smooth=False, phase=math.pi / 8)
        S.lathe("RedTrim", [(tr + 0.2, WH - 0.6), (tr + 0.2, WH - 0.3)], (c[0], c[1], 0), segs=8, smooth=False, phase=math.pi / 8)
        S.disc("RedSand", (c[0], c[1], top), tr, segs=8)
        S.collide((c[0], c[1], top / 2), (tr * 1.7, tr * 1.7, top))
        S.floor(c[0], c[1], tr * 1.5, tr * 1.5, top)
        B.chhatri(S, c, top, tr * 0.6, "DomeWhite", "RedTrim", "RedTrim", n=8, h=2.6, kind="onion")
        # blind arches on the tower faces
        for k in range(8):
            a = math.pi / 8 + k * math.pi / 4
            if (math.sin(a) * sy) < -0.2:
                continue
            p = (c[0] + math.cos(a) * (tr * 0.93 + 0.02), c[1] + math.sin(a) * (tr * 0.93 + 0.02))
            S.box("RedTrim", (p[0], p[1], 6.0), (tr * 0.5, 0.1, 2.4), a + math.pi / 2, collide=False)
    # battlements on the gate roof (front and back), rails at the ends except where stairs arrive
    S.merlons("RedSand", (-half + 0.3, yo - sy * 0.3), (half - 0.3, yo - sy * 0.3), top, 0.6, w=0.6, gap=0.5, h=1.0, cap="RedTrim")
    S.merlons("RedSand", (-half + 0.3, yi + sy * 0.3), (half - 0.3, yi + sy * 0.3), top, 0.6, w=0.6, gap=0.5, h=1.0, cap="RedTrim")
    walk = sy * (D - WT / 2)
    for sx in (-1, 1):
        S.seg("RedTrim", (sx * half, y0), (sx * half, walk - 1.4), top, top + 1.0, 0.4)
        S.seg("RedTrim", (sx * half, walk + 1.4), (sx * half, y1), top, top + 1.0, 0.4)
        run = (top - WH) / B.TAN
        S.stairs("RedSand", sx * (half + run), walk, math.pi if sx > 0 else 0.0, 2.6, WH, top, run)
    # a chhatri over the gate
    B.chhatri(S, (0, yc), top, 2.2, "DomeRib", "RedTrim", "RedTrim", n=6, h=2.5, kind="onion")
    S.spot("gate_out" if sy < 0 else "rear_gate_out", (0, yo + sy * 6.0, 0.06))
    S.spot("gate_in" if sy < 0 else "rear_gate_in", (0, yi - sy * 4.0, 0.06))
    S.spot("gate_roof" if sy < 0 else "rear_gate_roof", (0, yc, top))


# ====================================================================
# Gardens
# ====================================================================

def fountain(S, c, r=2.2, z=0.05, light=False):
    S.prism("Marble", c, r, z, z + 0.55, n=8)
    S.prism("Water", c, r - 0.25, z + 0.4, z + 0.45, n=8, caps=True)
    S.collide((c[0], c[1], z + 0.27), (2 * r * 0.92, 2 * r * 0.92, 0.55))
    S.lathe("Marble", [(0.0, 0.4), (0.25, 0.4), (0.15, 0.9), (0.6, 1.2), (0.6, 1.3), (0.12, 1.3), (0.1, 1.8), (0.3, 1.9), (0.0, 2.1)], (c[0], c[1], z), segs=12)
    S.lathe("Water", [(0.0, 2.1), (0.08, 2.15), (0.0, 2.6)], (c[0], c[1], z), segs=6)


def lawn(S, x0, y0, x1, y1, z=0.12, border="RedTrim"):
    S.box("Lawn", ((x0 + x1) / 2, (y0 + y1) / 2, z / 2 + 0.025), (x1 - x0, y1 - y0, z - 0.05), collide=False)
    for (a, b) in (((x0, y0), (x1, y0)), ((x1, y0), (x1, y1)), ((x1, y1), (x0, y1)), ((x0, y1), (x0, y0))):
        S.seg(border, a, b, 0.05, z + 0.05, 0.25, collide=False)
    S.floor((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, z)


def flower_bed(S, c, r):
    S.prism("Hedge", c, r, 0.05, 0.55, n=16)
    S.prism("Flowers", c, r - 0.4, 0.55, 0.62, n=16)
    S.collide((c[0], c[1], 0.3), (1.6 * r, 1.6 * r, 0.6))


def gardens(S):
    S.chunk("fort_gardens")
    # paving over the whole inside (keeps the plain's grass out)
    S.box("Paving", (0, 0, 0.025), (2 * IX, 2 * IY, 0.05), collide=False)
    S.floor(0, 0, 2 * IX, 2 * IY, 0.05)
    # front court: two lawns with a kiosk each
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 5.0, sx * 39.0))
        lawn(S, x0, -76.0, x1, -64.5)
        c = (sx * 22.0, -70.25)
        B.chhatri(S, c, 0.12, 2.0, "DomeRib", "RedTrim", "RedTrim", n=6, h=2.6, kind="onion")
        F.urn(S, c[0], c[1], 0.37, 0.8, "Terracotta")
        for k in range(5):
            F.tree(S, sx * (8.0 + k * 7.5), -75.0, 0.12, "cypress", 5.5)
    # the charbagh: cross paths with water channels, four lawns, a great pool, round beds, trees
    yA, yC = -57.0, -9.5
    for sx in (-1, 1):
        for (ya, yb) in ((yA + 1.0, -35.5), (-30.5, yC - 1.0)):
            x0, x1 = sorted((sx * 2.5, sx * 37.0))
            lawn(S, x0, ya, x1, yb)
            cy = (ya + yb) / 2
            flower_bed(S, (sx * 19.5, cy), 3.2)
            fountain(S, (sx * 19.5, cy), 1.2, 0.6)
            for k in range(4):
                F.tree(S, sx * (5.5 + k * 9.0), ya + 1.5, 0.12, "round", 5.0)
                F.tree(S, sx * (5.5 + k * 9.0), yb - 1.5, 0.12, "cypress", 6.0)
    # channels along the axis
    for (ya, yb) in ((yA + 1.0, -38.0), (-28.0, yC - 1.0)):
        S.box("Marble", (0, (ya + yb) / 2, 0.08), (2.0, yb - ya, 0.06), collide=False)
        S.box("Water", (0, (ya + yb) / 2, 0.1), (1.2, yb - ya, 0.04), collide=False)
    # the great pool with its fountain and a marble platform (mahtabi) in the middle
    c = (0, -33.0)
    S.prism("Marble", c, 6.5, 0.05, 0.6, n=8)
    S.prism("Water", c, 6.0, 0.4, 0.45, n=8)
    S.collide((c[0], c[1], 0.3), (12.0, 12.0, 0.6))
    fountain(S, c, 2.0, 0.45)
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        S.lathe("Marble", [(0.0, 0.6), (0.18, 0.6), (0.1, 1.0), (0.2, 1.1), (0.0, 1.2)], (c[0] + 6.2 * math.cos(a), c[1] + 6.2 * math.sin(a), 0), segs=8)
    # palace court: lawns between the buildings, a fountain before the Rang Mahal, rear court lawns
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 19.0, sx * 41.0))
        lawn(S, x0, 21.5, x1, 37.0)
        fountain(S, (sx * 30.0, 29.25), 1.6)
        for k in range(3):
            F.tree(S, sx * (22.0 + k * 8.0), 23.0, 0.12, "round", 4.5)
            F.tree(S, sx * (22.0 + k * 8.0), 35.5, 0.12, "cypress", 5.5)
        x0, x1 = sorted((sx * 4.0, sx * 39.0))
        lawn(S, x0, 66.0, x1, 76.0)
        for k in range(5):
            F.tree(S, sx * (7.0 + k * 7.5), 71.0, 0.12, "round", 4.0)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 3.0, sx * 15.0))
        lawn(S, x0, -4.5, x1, 4.5)
    fountain(S, (0, 0), 1.8)


# ====================================================================
# Gate pavilions in the cross walls, cloisters
# ====================================================================

def cross_wall(S, y, h, gate_half):
    S.chunk("fort_walls")
    for sx in (-1, 1):
        a, b = (sx * gate_half, y), (sx * IX, y)
        S.seg("RedSand", a, b, 0, h, 3.0)
        S.seg("RedTrim", a, b, h - 0.5, h - 0.25, 3.3, collide=False)
        S.merlons("RedSand", a, b, h, 0.6, w=0.6, gap=0.5, h=0.9, cap="RedTrim")


def gate_pavilion(S, name, y, half, deep, levels, label):
    """A two-storey gate house in a cross wall: a passage through the middle, guard rooms each side,
    an upper hall (drums in the drum-house), a roof terrace with a chhatri."""
    S.chunk("fort_" + name)
    x0, x1, y0, y1 = -half, half, y - deep / 2, y + deep / 2
    w = 1.2
    out = B.block(S, x0, y0, x1, y1, levels, "RedSand", "Lime", ["Paving", "Marble"], "Ceiling", t=0.8,
                  doors=[("S", half, 4.0), ("N", half, 4.0)], windows={0: 0, 1: 3.5},
                  partitions={0: [((-2.5, y0), (-2.5, y1), [deep / 2 + 1.0]), ((2.5, y0), (2.5, y1), [deep / 2 + 1.0])]},
                  stairs={0: (-3.6, y0 + 0.5 + 2 * w + 0.2, math.pi, w), 1: (3.6, y0 + 0.5, 0.0, w)},
                  roof="merlons", roof_mat="Paving", merlon_mat="RedSand", trim="RedTrim", arch="cusped")
    # upper hall furnishing
    S.chunk("fort_" + name + "_inside")
    z1 = levels[1]
    F.carpet(S, 0, y + 0.4, z1, 2 * half - 9.0, deep - 2.5, "CarpetRed")
    if name == "naubat":
        for k in range(3):
            F.naqqara(S, -4 + k * 4, y1 - 1.6, z1)
        F.floor_seat(S, 0, y1 - 1.0, z1, 0, 9.0)
    else:
        F.divan(S, -4, y1 - 1.1, z1, 0)
        F.divan(S, 4, y1 - 1.1, z1, 0)
        F.chowki(S, 0, y + 0.5, z1)
    for x in (-5, 0, 5):
        F.lantern(S, x, y, levels[2] - 0.35, 1.0)
    # guard rooms
    for sx in (-1, 1):
        F.carpet(S, sx * (half - 2.0), y1 - 2.4, levels[0], 2.4, 1.8, "CarpetBlue")
    F.weapon_rack(S, half - 1.2, y, levels[0], -math.pi / 2)
    F.chest(S, half - 2.0, y0 + 1.0, levels[0], 0.0)
    F.lantern(S, half - 3.0, y, levels[1] - 0.35, 0.8)
    F.lantern(S, 0, y, levels[1] - 0.35, 1.0)
    S.room(label + " passage", (0, y, levels[0]), 0)
    S.room(label + " upper hall", (0, y + 1.5, levels[1]), 1)
    S.room(label + " roof", (-1.0, y + 1.5, levels[2]), 2)
    # roof chhatri, set to the north side clear of the roof stair
    S.chunk("fort_" + name)
    for sx in (-1, 1):
        B.chhatri(S, (sx * (half - 2.5), y + deep / 2 - 1.4), levels[2], 1.2, "DomeWhite", "RedTrim", "RedTrim", n=6, h=2.3)
    for sx in (-1, 1):
        F.jharokha(S, sx * 5.0, y0 - 0.45, levels[1] + 1.0, 0.0, 2.4)
        F.jharokha(S, sx * 5.0, y1 + 0.45, levels[1] + 1.0, math.pi, 2.4)
    return out


def cloisters(S):
    """Arcaded galleries along both long walls of the charbagh, with a roof walk and two chhatris."""
    for sx in (-1, 1):
        S.chunk("fort_cloister_%s" % ("w" if sx < 0 else "e"))
        xf, xb = sx * 38.0, sx * IX
        y0, y1 = -56.0, -12.0
        z = 5.0
        x0, x1 = sorted((xf, xb))
        sx_ = xb - sx * 0.95       # a stair inside, along the back wall, up through the roof at the north end
        hole = (min(sx_ - 0.8, sx_ + 0.8), -21.0, max(sx_ - 0.8, sx_ + 0.8), -24.0 + z / B.TAN)
        S.slab("RedSand", x0, y0, x1, y1, z, th=0.6, under="Ceiling", holes=[hole])
        S.box("Marble", ((x0 + x1) / 2, (y0 + y1) / 2, 0.15), (x1 - x0, y1 - y0, 0.2), collide=True)
        S.floor((x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0, 0.25)
        n = 11
        step = (y1 - y0) / n
        for k in range(n + 1):
            y = y0 + k * step
            S.box("RedSand", (xf, y, 2.2), (0.9, 0.9, 4.4))
            S.box("RedTrim", (xf, y, 0.4), (1.1, 1.1, 0.4), collide=False)
            S.box("RedTrim", (xf, y, 4.25), (1.1, 1.1, 0.3), collide=False)
        for k in range(n):
            yc = y0 + (k + 0.5) * step
            S.arch_panel("RedSand", (xf, yc), math.pi / 2, step - 0.9, 0.8, 3.2, 4.4 + 0.0, "cusped")
        S.seg("RedSand", (xf, y0), (xf, y1), 4.4, z - 0.6, 0.9)
        S.seg("RedTrim", (xf, y0), (xf, y1), z - 0.7, z - 0.4, 1.3, collide=False)
        for y in (y0, y1):
            S.seg("RedSand", (x0, y), (x1, y), 0.25, z - 0.6, 0.6)
        # roof: parapet on the garden side; reached from the wall walk? (no: 4 m down) - stairs at the south end
        S.merlons("RedSand", (xf, y0), (xf, y1), z, 0.5, w=0.55, gap=0.45, h=0.8, cap="RedTrim")
        S.seg("RedTrim", (x0, y1), (x1, y1), z, z + 0.9, 0.4)
        S.stairs("RedSand", sx_, -24.0, math.pi / 2, 1.5, 0.25, z, z / B.TAN)
        for (a, b) in (((hole[0], hole[1]), (hole[2], hole[1])), ((sx_ - sx * 0.8, hole[1]), (sx_ - sx * 0.8, hole[3]))):
            S.seg("RedTrim", a, b, z, z + 0.95, 0.15)
        B.chhatri(S, ((x0 + x1) / 2, -34.0), z, 2.0, "DomeRib", "RedTrim", "RedTrim", n=8, h=2.5)
        S.room("charbagh cloister %s" % ("west" if sx < 0 else "east"), ((x0 + x1) / 2 - sx * 0.5, -40.0, 0.25), 0)
        S.room("cloister roof %s" % ("west" if sx < 0 else "east"), ((x0 + x1) / 2, -48.0, z), 1)
        S.chunk("fort_cloister_%s_inside" % ("w" if sx < 0 else "e"))
        for k in range(3):
            y = y0 + 4.0 + k * 11.0
            F.divan(S, xb - sx * 0.9, y, 0.25, -sx * math.pi / 2, 2.6, "SilkGreen")
            F.carpet(S, (x0 + x1) / 2, y, 0.25, 4.0, 3.0, "CarpetRed" if k % 2 else "CarpetBlue")
            F.lantern(S, (x0 + x1) / 2, y + 5.5, z - 0.6, 1.0)


# ====================================================================
# Palaces
# ====================================================================

def rang_mahal(S):
    """The central palace: plinth, a pillared throne hall, royal rooms, upper hall, roof with the white dome."""
    S.chunk("fort_rang_mahal")
    x0, x1, y0, y1 = -16.0, 16.0, 8.0, 36.0
    lv = [1.2, 7.0, 12.6]
    w = 1.3
    out = B.block(S, x0, y0, x1, y1, lv, "RedSand", "Lime", ["Inlay", "Marble"], "Ceiling", t=0.8,
                  doors=[("S", 16.0, 3.4), ("N", 16.0, 2.4), ("W", 7.0, 2.0), ("E", 11.5, 2.0)],
                  windows={0: 4.0, 1: 3.6}, win=(1.4, 2.6, 0.9),
                  partitions={0: [((-9, y0), (-9, y1), [7.0, 21.0]), ((9, y0), (9, y1), [7.0, 21.0]), ((x0, 22), (-9, 22), [3.5]), ((9, 22), (x1, 22), [3.5])],
                              1: [((-9, y0), (-9, y1), [7.0, 21.0]), ((9, y0), (9, y1), [7.0, 21.0]), ((x0, 22), (-9, 22), [3.5]), ((9, 22), (x1, 22), [3.5])]},
                  stairs={0: (15.5, 10.4, math.pi / 2, w), 1: (15.5, 23.4, math.pi / 2, w)},
                  roof="merlons", roof_mat="Paving", merlon_mat="RedSand", trim="RedTrim", arch="cusped", door_h=3.6)
    # facade: arcaded front porch on the plinth with jharokhas above
    for k in range(10):     # piers between nine arches (the middle arch on the axis, over the stairs)
        x = -15.75 + k * 3.5
        S.box("Marble", (x, 6.2, 1.2 + 2.0), (0.6, 0.6, 4.0))
        S.box("RedTrim", (x, 6.2, 1.2 + 0.15), (0.85, 0.85, 0.3), collide=False)
    for k in range(9):
        S.arch_panel("Marble", (-14.0 + k * 3.5, 6.2), 0.0, 2.9, 0.6, 3.9, 5.2, "cusped")
    S.box("RedSand", (0, 6.2, 5.6), (32.1, 0.6, 0.8))
    S.slab("Marble", -16.05, 5.9, 16.05, 7.6, 6.0, th=0.4, collide=True, floor=False)
    S.box("Marble", (0, 6.75, 0.6), (32.1, 2.3, 1.2))
    S.floor(0, 6.75, 32.1, 2.3, 1.2)
    S.stairs("Marble", 0, 6.75 - 1.15 - 1.2 / math.tan(math.radians(30)), math.pi / 2, 8.0, 0.05, 1.2, 1.2 / math.tan(math.radians(30)))
    for sx in (-1, 1):
        F.jharokha(S, sx * 12.0, y0 - 0.45, 8.2, 0.0, 2.4)
        F.jharokha(S, sx * 6.0, y0 - 0.45, 8.2, 0.0, 2.0)
        F.jharokha(S, sx * (x1 + 0.45), 15.0, 8.2, -sx * math.pi / 2, 2.4)
        F.jharokha(S, sx * (x1 + 0.45), 29.0, 8.2, -sx * math.pi / 2, 2.4)
    # roof: the white dome on its drum, four corner chhatris, a small one over each side
    B.dome(S, (0, 22.0), lv[2], 5.6, "DomeWhite", kind="onion", drum=2.6, drum_mat="Marble", segs=32)
    S.collide((0, 22.0, lv[2] + 1.4), (10.4, 10.4, 2.8))
    for sx in (-1, 1):
        for y in (10.6, 33.4):
            B.chhatri(S, (sx * 13.4, y), lv[2], 1.6, "DomeWhite", "Marble", "RedTrim", n=8, h=2.6)
    # inside: the throne hall
    S.chunk("fort_rang_mahal_inside")
    z = lv[0]
    for sx in (-1, 1):
        for k in range(6):
            y = 11.0 + k * 4.4
            S.box("Marble", (sx * 5.2, y, z + 2.9), (0.7, 0.7, 5.8 - 0.35))
            S.box("Gold", (sx * 5.2, y, z + 5.2), (0.85, 0.85, 0.2), collide=False)
            S.box("Gold", (sx * 5.2, y, z + 0.15), (0.9, 0.9, 0.3), collide=False)
        for k in range(5):
            S.arch_panel("Marble", (sx * 5.2, 11.0 + (k + 0.5) * 4.4), math.pi / 2, 3.7, 0.5, z + 3.8, lv[1] - 0.35, "cusped")
    F.takht(S, 0, 31.5, z, 0.0)
    F.carpet(S, 0, 19.0, z, 6.0, 16.0, "CarpetRed")
    for sx in (-1, 1):
        F.carpet(S, sx * 7.1, 21.0, z, 2.6, 18.0, "CarpetBlue")
        for k in range(3):
            F.floor_seat(S, sx * 7.4, 13.0 + k * 6.0, z, -sx * math.pi / 2, 3.2, "SilkGreen")
        F.oil_lamp_stand(S, sx * 3.0, 27.5, z)
        F.urn(S, sx * 7.8, 34.6, z, 1.1)
    for k in range(4):
        F.lantern(S, 0, 12.0 + k * 6.0, lv[1] - 0.35, 1.6)
    S.spot("throne", (0, 28.8, z))
    S.room("Throne Hall", (0, 18.0, z), 0)
    # royal bedchamber (west front) and dining room (west back)
    F.bed(S, -12.5, 18.5, z, 0.0)
    F.carpet(S, -12.5, 13.0, z, 4.6, 4.0, "CarpetRed")
    F.divan(S, -15.0, 11.5, z, -math.pi / 2, 2.2)
    F.chest(S, -10.2, 10.0, z, math.pi)
    F.oil_lamp_stand(S, -10.0, 20.5, z)
    F.lantern(S, -12.5, 15.0, lv[1] - 0.35, 1.0)
    S.room("Royal Bedchamber", (-12.0, 13.5, z), 0)
    F.carpet(S, -12.5, 29.0, z, 5.0, 9.0, "CarpetBlue")
    for sy_ in (25.5, 32.5):
        F.floor_seat(S, -12.5, sy_, z, 0.0 if sy_ > 29 else math.pi, 4.0, "SilkRed")
    F.chowki(S, -13.5, 29.0, z)
    F.chowki(S, -11.5, 29.0, z)
    F.lantern(S, -12.5, 29.0, lv[1] - 0.35, 1.0)
    S.room("Dining Room", (-12.5, 29.0, z), 0)
    # east front: stair hall; east back: library
    F.carpet(S, 11.0, 14.0, z, 2.4, 6.0, "CarpetRed")
    F.lantern(S, 11.0, 17.0, lv[1] - 0.35, 1.0)
    S.room("Stair Hall", (10.8, 13.0, z), 0)
    F.shelf(S, 15.2, 29.0, z, -math.pi / 2, 3.0)
    F.shelf(S, 12.5, 35.2, z, 0.0, 3.0)
    F.carpet(S, 12.0, 28.5, z, 3.6, 4.6, "CarpetBlue")
    F.divan(S, 11.0, 26.0, z, math.pi, 2.2, "SilkGold", "SilkRed")
    F.chowki(S, 12.0, 28.5, z)
    F.lantern(S, 12.5, 29.0, lv[1] - 0.35, 1.0)
    S.room("Library", (11.5, 30.5, z), 0)
    # upper floor: music room (hall), queen's chamber, robing room, treasury
    z = lv[1]
    F.carpet(S, 0, 22.0, z, 12.0, 20.0, "CarpetRed")
    for k in range(3):
        F.floor_seat(S, -6.5, 15.0 + k * 7.0, z, math.pi / 2, 3.6, "SilkGold", "SilkRed")
        F.floor_seat(S, 6.5, 15.0 + k * 7.0, z, -math.pi / 2, 3.6, "SilkGold", "SilkRed")
    F.naqqara(S, 0, 33.5, z)
    F.chowki(S, -2.0, 22.0, z)
    F.chowki(S, 2.0, 22.0, z)
    for k in range(3):
        F.lantern(S, 0, 14.0 + k * 8.0, lv[2] - 0.35, 1.4)
    S.room("Music Room", (0, 20.0, z), 1)
    F.bed(S, -12.5, 18.5, z, 0.0, quilt="SilkGreen", canopy="SilkRed")
    F.carpet(S, -12.5, 13.0, z, 4.6, 4.0, "CarpetBlue")
    F.chest(S, -10.2, 10.0, z, math.pi)
    F.lantern(S, -12.5, 15.0, lv[2] - 0.35, 1.0)
    S.room("Queen's Chamber", (-12.0, 13.5, z), 1)
    for k in range(2):
        F.chest(S, -14.8, 26.0 + k * 4.0, z, -math.pi / 2)
    F.divan(S, -11.0, 34.5, z, 0.0, 2.4, "SilkRed")
    F.lantern(S, -12.5, 29.0, lv[2] - 0.35, 1.0)
    S.room("Robing Room", (-12.5, 29.0, z), 1)
    for k in range(3):
        F.chest(S, 11.0 + k * 1.3, 35.0, z, 0.0, "Wood", "Gold")
    F.urn(S, 10.0, 31.0, z, 1.0, "Gold")
    F.lantern(S, 11.0, 30.0, lv[2] - 0.35, 1.0)
    S.room("Treasury", (11.0, 32.0, z), 1)
    S.room("Rang Mahal roof", (-8.0, 30.0, lv[2]), 2)
    S.spot("rang_roof", (-8.0, 30.0, lv[2]))


def side_palace(S, name, label, cx, cy, kind):
    """A two-storey palace with a roof terrace, a dome and corner kiosks. kind picks the furnishing."""
    S.chunk("fort_" + name)
    x0, x1, y0, y1 = cx - 7.0, cx + 7.0, cy - 9.0, cy + 9.0
    lv = [0.9, 6.4, 11.4]
    w = 1.3
    toward = "E" if cx < 0 else "W"
    B.block(S, x0, y0, x1, y1, lv, "RedSand", "Lime", ["Marble"], "Ceiling", t=0.8,
            doors=[("S", 11.0, 2.0), (toward, 9.0 if kind != "kitchen" else 14.0, 2.0)], windows={0: 3.6, 1: 3.0}, win=(1.2, 2.3, 0.9),
            partitions={0: [((x0, cy + 1.0), (x1, cy + 1.0), [7.0])], 1: [((x0, cy + 1.0), (x1, cy + 1.0), [7.0])]},
            stairs={0: (cx + 2.0, cy - 5.7, math.pi, w), 1: (cx + 2.0, cy + 8.4, math.pi, w)},
            roof="merlons", roof_mat="Paving", merlon_mat="RedSand", trim="RedTrim", arch="cusped")
    B.dome(S, (cx - 2.5, cy - 3.5), lv[2], 2.6, "DomeRib", kind="onion", drum=1.4, drum_mat="RedTrim")
    S.collide((cx - 2.5, cy - 3.5, lv[2] + 0.8), (5.0, 5.0, 1.6))
    for (dx, dy) in ((-5.2, 7.2), (5.2, -7.2)):
        B.chhatri(S, (cx + dx, cy + dy), lv[2], 1.1, "DomeWhite", "Marble", "RedTrim", n=6, h=2.2)
    for sy in (-1, 1):
        F.jharokha(S, cx, cy + sy * (9.45), lv[1] + 1.0, 0.0 if sy < 0 else math.pi, 2.2)
    S.chunk("fort_" + name + "_inside")
    z0, z1 = lv[0], lv[1]
    S.room(label + " hall", (cx + 4.5, cy - 3.0, z0), 0)
    S.room(label + " back room", (cx + 2.5, cy + 3.0, z0), 0)
    S.room(label + " upper room", (cx + 4.5, cy - 3.0, z1), 1)
    S.room(label + " upper back room", (cx - 3.0, cy + 4.0, z1), 1)
    S.room(label + " roof", (cx + 4.5, cy + 2.0, lv[2]), 2)
    F.lantern(S, cx + 4.0, cy - 2.0, lv[1] - 0.35, 1.0)
    F.lantern(S, cx, cy + 5.0, lv[1] - 0.35, 1.0)
    F.lantern(S, cx + 4.0, cy - 2.0, lv[2] - 0.35, 1.0)
    F.lantern(S, cx - 2.0, cy + 4.0, lv[2] - 0.35, 1.0)
    if kind == "zenana":
        F.carpet(S, cx + 3.5, cy - 3.0, z0, 4.0, 5.0, "CarpetRed")
        F.divan(S, cx + 6.0, cy - 2.5, z0, math.pi / 2, 2.4, "SilkGold", "SilkRed")
        F.chowki(S, cx + 3.5, cy - 3.0, z0)
        F.bed(S, cx - 3.5, cy + 6.0, z0, 0.0, quilt="SilkRed", canopy="SilkGold")
        F.chest(S, cx + 4.0, cy + 7.8, z0, 0.0)
        F.oil_lamp_stand(S, cx + 1.5, cy + 7.5, z0)
        F.bed(S, cx - 3.5, cy + 6.0, z1, 0.0, quilt="SilkGreen", canopy="SilkRed")
        F.carpet(S, cx + 3.5, cy - 3.0, z1, 4.0, 5.0, "CarpetBlue")
        F.floor_seat(S, cx + 3.5, cy - 0.5, z1, 0.0, 3.0, "SilkRed")
        F.urn(S, cx + 6.0, cy - 7.5, z1, 0.9)
    elif kind == "guest":
        F.carpet(S, cx + 3.5, cy - 3.0, z0, 4.0, 5.0, "CarpetBlue")
        F.floor_seat(S, cx + 3.5, cy - 0.6, z0, 0.0, 3.0)
        F.chowki(S, cx + 3.5, cy - 3.0, z0)
        F.shelf(S, cx - 6.2, cy + 5.0, z0, -math.pi / 2, 3.0)
        F.carpet(S, cx, cy + 5.0, z0, 5.0, 3.6, "CarpetRed")
        F.divan(S, cx + 2.0, cy + 7.8, z0, 0.0, 2.4)
        F.bed(S, cx - 3.5, cy + 6.0, z1, 0.0)
        F.bed(S, cx + 2.5, cy + 6.0, z1, 0.0, quilt="SilkGreen", canopy="SilkRed")
        F.carpet(S, cx + 3.5, cy - 3.0, z1, 4.0, 5.0, "CarpetRed")
        F.divan(S, cx + 6.0, cy - 2.5, z1, math.pi / 2, 2.4)
    elif kind == "kitchen":
        F.kitchen(S, cx, cy + 8.0, z0, 0.0)
        F.table(S, cx - 1.0, cy + 4.5, z0, 0.0, 2.6, 1.0, 0.8)
        for k in range(3):
            F.urn(S, cx + 5.8, cy + 2.6 + k * 1.0, z0, 0.7, "Terracotta")
        F.carpet(S, cx + 3.5, cy - 3.0, z0, 4.0, 5.0, "CarpetBlue")
        F.floor_seat(S, cx + 3.5, cy - 0.6, z0, 0.0, 3.0)
        for k in range(4):
            F.chest(S, cx - 5.8, cy + 2.6 + k * 1.6, z1, math.pi / 2, "Wood", "Iron")
        F.table(S, cx + 3.5, cy - 3.0, z1, 0.0, 2.0, 1.0)
        F.chair(S, cx + 3.5, cy - 4.2, z1, math.pi, "Wood", "SilkRed")
    else:   # guard house / armoury
        F.weapon_rack(S, cx - 6.2, cy + 5.0, z0, math.pi / 2)
        F.weapon_rack(S, cx + 6.2, cy + 5.0, z0, -math.pi / 2)
        F.table(S, cx, cy + 5.0, z0, 0.0, 2.4, 1.0)
        F.carpet(S, cx + 3.5, cy - 3.0, z0, 4.0, 5.0, "CarpetRed")
        F.shield_wall(S, cx, cy + 8.55, z0 + 2.0, 0.0, 3)
        for k in range(3):
            F.divan(S, cx - 5.4, cy + 2.8 + k * 2.2, z1, -math.pi / 2, 2.0, "Linen", "SilkRed")
        F.chest(S, cx + 5.5, cy + 7.8, z1, 0.0)
        F.weapon_rack(S, cx + 6.2, cy - 3.0, z1, -math.pi / 2)


def diwan_i_aam(S):
    """The pillared audience hall at the back of the palace court, with the emperor's marble alcove."""
    S.chunk("fort_diwan")
    x0, x1, y0, y1 = -14.0, 14.0, 46.0, 62.0
    lv = [0.12, 7.4]
    w = 1.3
    B.block(S, x0, y0, x1, y1, lv, "RedSand", "Lime", ["Marble"], "Ceiling", t=0.9,
            doors=[("S", 4.0, 3.0), ("S", 9.0, 3.0), ("S", 14.0, 3.2), ("S", 19.0, 3.0), ("S", 24.0, 3.0), ("N", 7.0, 2.0)],
            windows={0: 4.0}, win=(1.4, 2.6, 1.0),
            stairs={0: (13.0, 47.2, math.pi / 2, w)},
            roof="merlons", roof_mat="Paving", merlon_mat="RedSand", trim="RedTrim", arch="cusped", door_h=4.2)
    B.dome(S, (0, 54.0), lv[1], 3.6, "DomeRib", kind="onion", drum=1.6, drum_mat="RedTrim")
    S.collide((0, 54.0, lv[1] + 0.9), (6.8, 6.8, 1.8))
    for sx in (-1, 1):
        B.chhatri(S, (sx * 11.5, 59.5), lv[1], 1.3, "DomeWhite", "Marble", "RedTrim", n=6, h=2.3)
    S.chunk("fort_diwan_inside")
    z = lv[0]
    for i in range(6):
        for j in range(2):
            x, y = -10.0 + i * 4.0, 50.0 + j * 4.5
            S.box("RedSand", (x, y, (z + 7.05) / 2), (0.8, 0.8, 7.05 - z))
            S.box("RedTrim", (x, y, z + 0.25), (1.0, 1.0, 0.5), collide=False)
            S.box("RedTrim", (x, y, 6.6), (1.1, 1.1, 0.4), collide=False)
    for j in range(2):
        for i in range(5):
            S.arch_panel("RedSand", (-8.0 + i * 4.0, 50.0 + j * 4.5), 0.0, 3.2, 0.6, 4.6, 7.05, "cusped")
    # the marble jharokha throne alcove against the back wall
    S.box("Inlay", (0, 60.6, z + 1.0), (5.0, 1.6, 2.0))
    S.floor(0, 60.6, 5.0, 1.6, z + 2.0)
    for sx in (-1, 1):
        S.tube("Marble", (sx * 2.2, 59.9, z + 2.0), (sx * 2.2, 59.9, z + 5.0), 0.15, 10)
    S.box("Marble", (0, 60.5, z + 5.2), (5.4, 2.0, 0.3), collide=False)
    S.lathe("Marble", [(2.4, z + 5.35), (2.2, z + 5.9), (1.4, z + 6.5), (0.0, z + 6.8)], (0, 60.4, 0), segs=16)
    S.box("SilkRed", (0, 60.7, z + 2.15), (2.0, 1.0, 0.3), collide=False)
    S.tube("SilkGold", (-1.0, 61.2, z + 2.45), (1.0, 61.2, z + 2.45), 0.18, 10)
    F.carpet(S, 0, 54.0, z, 8.0, 10.0, "CarpetRed")
    for sx in (-1, 1):
        F.carpet(S, sx * 9.0, 54.0, z, 4.0, 10.0, "CarpetBlue")
        F.oil_lamp_stand(S, sx * 3.0, 58.5, z)
    for k in range(5):
        F.lantern(S, -8.0 + k * 4.0, 52.25, lv[1] - 0.35, 1.6, light=(k % 2 == 0))
    S.room("Hall of Audience", (-4.0, 54.0, z), 0)
    S.room("Hall of Audience roof", (6.0, 58.0, lv[1]), 1)


def build():
    K.clear()
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    materials()
    S = K.Site("red_fort")
    walls(S)
    cross_wall(S, -60.0, 6.0, 10.0)
    cross_wall(S, -8.0, 7.0, 10.0)
    gate_pavilion(S, "naubat", -60.0, 10.0, 6.4, [0.12, 5.5, 10.5], "Drum House")
    gate_pavilion(S, "darwaza", -8.0, 10.0, 6.0, [0.12, 5.8, 11.0], "Palace Gate")
    gardens(S)
    cloisters(S)
    rang_mahal(S)
    side_palace(S, "zenana", "Zenana", -31.0, 9.0, "zenana")
    side_palace(S, "guest", "Guest Palace", 31.0, 9.0, "guest")
    side_palace(S, "kitchens", "Kitchens", -31.0, 49.0, "kitchen")
    side_palace(S, "armoury", "Armoury", 31.0, 49.0, "armoury")
    diwan_i_aam(S)
    S.spot("charbagh", (0, -45.0, 0.12))
    S.spot("wall_walk", (W - WT / 2, -30.0, WH))
    S.spot("bastion_top", (W - 2.0, D - 2.0, WH))
    return S


if __name__ == "__main__":
    S = build()
    K.export(S, os.path.join(GAME, "assets", "sites", "red_fort.glb"), os.path.join(GAME, "data", "sites", "red_fort.json"),
             {"size": [2 * W + 10, 2 * D + 12], "name": "Kesargarh"})
