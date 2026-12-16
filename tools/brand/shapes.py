"""NAMAROTH's mark and lettering as plain polygons: the one source every
version of the logo is made from (Blender renders, icons, the UI's small marks).

The mark is an N raised from five broken standing stones around one light: the
five fragments of the Wardens' seal, one from each land. A single line of light
crosses both standing stones and the heart between them, and the mark reads the
same turned half a circle round. Units: the lettering's capital height is 100,
y points up, the mark's centre is (0, 0).
"""
from shapely.affinity import rotate, translate
from shapely.geometry import LineString, Polygon
from shapely.ops import unary_union

GAP = 4.4          # width of the lit cracks between the stones
TALL = 66.0        # the mark's tip above its centre (the letters reach 50)
EDGE = 18.5        # the binding stone's edges: y = EDGE - x above, y = -EDGE - x below


def _turn(g):
    return rotate(g, 180, (0, 0))


def mark():
    """The five stones, in the order they come home while the game loads:
    left foot, right head, left head, right foot, and the stone that binds them."""
    # One straight cut runs from the left stone's tip down to the right stone.
    left = Polygon([(-54, -56), (-27, -60), (-28, EDGE + 28), (EDGE - TALL, TALL)])
    crack = LineString([(-70, -70 * 0.46), (0, 0)]).buffer(GAP / 2, cap_style=2)
    foot, head = sorted(left.difference(crack).geoms, key=lambda g: g.centroid.y)
    e = 27.5 - GAP
    bind = Polygon([(-e, EDGE + e), (e, EDGE - e), (e, -EDGE - e), (-e, e - EDGE)])
    bind = bind.difference(heart())
    return [foot, _turn(foot), head, _turn(head), bind]


def heart(s=1.0):
    return Polygon([(0, 10.5 * s), (5.6 * s, 0), (0, -10.5 * s), (-5.6 * s, 0)])


def body():
    """The mark's outline with its cracks and heart closed: the plate of light behind the stones."""
    r = GAP * 0.62
    shut = unary_union([s.buffer(r, join_style=2) for s in mark()]).buffer(-r, join_style=2)
    return unary_union([Polygon(g.exterior) for g in (shut.geoms if hasattr(shut, "geoms") else [shut])])


def light():
    """Everything that shows through the cracks and the heart."""
    return body().difference(unary_union(mark())).buffer(-0.4, join_style=2).buffer(0.4, join_style=2)


# ---------- Lettering: cut straight, thick and thin, feet spread like chisel strokes ----------

LETTERS = {
    # No crossbar: a small heart hangs where it would be.
    "A": ([(0, 0), (6, 11), (36, 99), (33, 105), (50, 101), (84, 11), (91, 0), (59, 0), (63, 11), (40.5, 77), (16, 11), (20, 0)], []),
    "M": ([(0, 0), (5, 11), (11, 89), (5, 100), (29, 100), (57, 37), (83, 100), (106, 100), (100, 89), (105, 11), (111, 0), (81, 0), (86, 11), (82.5, 69),
           (54, 0), (20, 69), (15.5, 11), (20, 0)], []),
    "R": ([(0, 0), (5, 11), (5, 89), (0, 100), (48, 100), (68, 86), (70, 67), (54, 50), (76, 12), (85, 0), (56, 0), (56, 9), (34, 46), (23, 46), (23, 11), (28, 0)],
          [[(23, 90), (43, 90), (51.5, 82), (52.5, 68), (43, 55.5), (23, 55.5)]]),
    "O": ([(45, 104), (86, 71), (86, 29), (45, -4), (4, 29), (4, 71)], [[(45, 89), (67, 66), (67, 34), (45, 11), (23, 34), (23, 66)]]),
    "T": ([(1, 103), (40, 100), (79, 103), (75, 81), (70, 90.5), (49, 90.5), (49, 11), (54, 0), (26, 0), (31, 11), (31, 90.5), (10, 90.5), (5, 81)], []),
}


def _letter(c):
    out, holes = LETTERS[c]
    g = Polygon(out, holes)
    return [g, translate(heart(1.2), 39.6, 27)] if c == "A" else [g]


def _letter_h():
    """Stands as tall as the mark, so the word is held between two pairs of stones."""
    a = Polygon([(-42, -56), (-20, -60), (-21, TALL - 18), (-39, TALL)])
    bar = Polygon([(-23, -5.5), (-10, -3.6), (10, -3.6), (23, -5.5), (23, 5.5), (10, 3.6), (-10, 3.6), (-23, 5.5)])
    return [translate(unary_union([a, _turn(a), bar]), 0, 50)]


def word():
    """[(letter, [polygons])] left to right with the mark as the N; the capitals
    sit on y = -50..50, so the mark's centre lies on the word's middle line."""
    out = [("N", mark())]
    x = 54.0
    for c, gap in [("A", 4), ("M", 5), ("A", 5), ("R", 11), ("O", 8), ("T", 7), ("H", 13)]:
        gs = _letter_h() if c == "H" else _letter(c)
        dx = x + gap - min(g.bounds[0] for g in gs)
        out.append((c, [translate(g, dx, -50) for g in gs]))
        x = max(g.bounds[2] for g in out[-1][1])
    return out


def svg_path(g, s=1.0, cx=0.0, cy=0.0):
    """SVG path data for a polygon (y flipped, scaled by s, moved to cx, cy)."""
    d = ""
    for p in (g.geoms if hasattr(g, "geoms") else [g]):
        for ring in [p.exterior, *p.interiors]:
            d += "M" + "L".join("%.2f %.2f" % (cx + x * s, cy - y * s) for x, y in list(ring.coords)[:-1]) + "Z"
    return d
