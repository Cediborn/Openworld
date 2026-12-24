#!/usr/bin/env python3
"""The circles of light the Oath powers and the healer lay on the ground, drawn as one-channel masks:
  oath_seal   the seal of the First Oath: two rings, and between them the five signs
              (crown the Law, blade Honour, coin Pride, drum Kinship, wave Trust)
  mercy_seal  Elara's circle: a wreath of yarrow and small leaves
  order_seal  Lord Odran's: the struck crown over and over in a ring of spikes
Writes game/assets/fx/<name>.png (512 px, white on black: spatial_oath_ground.gdshader reads the red channel).
  python3 tools/materials/oath_seals.py"""
import math, os
import cairocffi as cairo
import numpy as np, cv2

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/assets/fx/")
N = 1024


def page():
    s = cairo.ImageSurface(cairo.FORMAT_A8, N, N); c = cairo.Context(s)
    c.translate(N / 2, N / 2); c.scale(N / 2, N / 2)
    c.set_line_cap(cairo.LINE_CAP_ROUND); c.set_line_join(cairo.LINE_JOIN_ROUND)
    return s, c


def save(s, name):
    a = np.frombuffer(s.get_data(), np.uint8).reshape(N, s.get_stride())[:, :N].copy()
    a = cv2.resize(a, (512, 512), interpolation=cv2.INTER_AREA)
    glow = cv2.GaussianBlur(a, (0, 0), 5)                      # a little light spilling off the lines
    a = np.maximum(a, (glow * 0.55).astype(np.uint8))
    cv2.imwrite(OUT + name + ".png", a, [cv2.IMWRITE_PNG_COMPRESSION, 9])


def ring(c, r, w, a=1.0):
    c.set_source_rgba(1, 1, 1, a); c.set_line_width(w); c.new_path(); c.arc(0, 0, r, 0, 2 * math.pi); c.stroke()


def path(c, pts, w=None, close=False):
    c.new_path(); c.move_to(*pts[0])
    for p in pts[1:]: c.line_to(*p)
    if close: c.close_path()
    if w: c.set_line_width(w); c.stroke()
    else: c.fill()


def crown(c, struck=False):
    path(c, [(-0.5, 0.42), (-0.62, -0.3), (-0.28, 0.02), (0, -0.52), (0.28, 0.02), (0.62, -0.3), (0.5, 0.42)], None, True)
    c.set_line_width(0.11); c.new_path(); c.move_to(-0.5, 0.62); c.line_to(0.5, 0.62); c.stroke()
    if struck:
        c.set_operator(cairo.OPERATOR_CLEAR); path(c, [(-0.72, 0.66), (0.72, -0.62)], 0.3); c.set_operator(cairo.OPERATOR_OVER)
        path(c, [(-0.76, 0.7), (0.76, -0.66)], 0.12)


def blade(c):
    path(c, [(0, -0.75), (0.13, -0.5), (0.11, 0.3), (-0.11, 0.3), (-0.13, -0.5)], None, True)
    path(c, [(-0.36, 0.34), (0.36, 0.34)], 0.13); path(c, [(0, 0.36), (0, 0.68)], 0.13)


def coin(c):
    c.set_line_width(0.13); c.new_path(); c.arc(0, 0, 0.56, 0, 7); c.stroke()
    c.new_path(); c.rectangle(-0.17, -0.17, 0.34, 0.34); c.stroke()


def drum(c):
    path(c, [(-0.5, -0.56), (0.5, -0.56), (0.16, 0.08), (0.3, 0.64), (-0.3, 0.64), (-0.16, 0.08)], 0.12, True)
    path(c, [(-0.34, -0.3), (0.34, -0.3)], 0.09)
    path(c, [(-0.3, -0.5), (-0.12, -0.06)], 0.05); path(c, [(0.3, -0.5), (0.12, -0.06)], 0.05)


def wave(c):
    for y in (-0.32, 0.08, 0.48):
        c.new_path(); c.set_line_width(0.13); c.move_to(-0.62, y)
        c.curve_to(-0.4, y - 0.34, -0.22, y - 0.34, 0.0, y); c.curve_to(0.22, y + 0.34, 0.4, y + 0.34, 0.62, y); c.stroke()


def oath():
    s, c = page()
    ring(c, 0.955, 0.016); ring(c, 0.915, 0.006, 0.8); ring(c, 0.60, 0.010); ring(c, 0.575, 0.004, 0.7)
    five = [crown, blade, coin, drum, wave]
    for w, a in ((0.012, 0.75),):             # five rings linked in one knot: nobody's is the first
        for i in range(5):
            b = 2 * math.pi * i / 5
            c.save(); c.translate(math.sin(b) * 0.285, -math.cos(b) * 0.285); c.set_source_rgba(1, 1, 1, a); c.set_line_width(w)
            c.new_path(); c.arc(0, 0, 0.285, 0, 7); c.stroke(); c.set_line_width(w * 0.45); c.new_path(); c.arc(0, 0, 0.262, 0, 7); c.stroke(); c.restore()
    ring(c, 0.045, 0.012, 1.0)
    for i in range(60):                       # sixty strokes round the rim, longer at the fives
        a = 2 * math.pi * i / 60; r0 = 0.915; r1 = 0.885 if i % 5 else 0.86
        if min(abs((i - 12 * k + 30) % 60 - 30) for k in range(5)) <= 2: continue
        c.set_source_rgba(1, 1, 1, 0.75); path(c, [(math.sin(a) * r0, -math.cos(a) * r0), (math.sin(a) * r1, -math.cos(a) * r1)], 0.007)
    for i, f in enumerate(five):
        a = 2 * math.pi * i / 5
        c.save(); c.rotate(a); c.translate(0, -0.757); c.set_source_rgba(1, 1, 1, 1.0)
        c.set_line_width(0.009); c.new_path(); c.arc(0, 0, 0.128, 0, 7); c.stroke()
        c.scale(0.105, 0.105); f(c); c.restore()
        # small knots between the signs
        c.save(); c.rotate(a + math.pi / 5); c.translate(0, -0.757); c.set_source_rgba(1, 1, 1, 0.85)
        path(c, [(0, -0.05), (0.035, 0), (0, 0.05), (-0.035, 0)], 0.009, True)
        for sx in (-1, 1): path(c, [(sx * 0.06, 0), (sx * 0.20, 0.018)], 0.006)
        c.restore()
    save(s, "oath_seal")


def leaf(c, l, w):
    c.new_path(); c.move_to(0, 0); c.curve_to(w, -l * 0.3, w, -l * 0.75, 0, -l); c.curve_to(-w, -l * 0.75, -w, -l * 0.3, 0, 0); c.fill()
    c.save(); c.set_operator(cairo.OPERATOR_CLEAR); path(c, [(0, -l * 0.1), (0, -l * 0.85)], w * 0.16); c.restore()


def mercy():
    s, c = page(); r = np.random.default_rng(4)
    ring(c, 0.93, 0.006, 0.55); ring(c, 0.62, 0.007, 0.8)
    n = 40
    c.new_path(); c.set_line_width(0.012); c.set_source_rgba(1, 1, 1, 0.9)
    for i in range(361):
        a = math.radians(i); q = 0.775 + 0.018 * math.sin(a * 10); (c.move_to if i == 0 else c.line_to)(math.sin(a) * q, -math.cos(a) * q)
    c.stroke()
    for i in range(n):
        a = 2 * math.pi * i / n; q = 0.775 + 0.018 * math.sin(a * 10)
        for side in (-1, 1):
            if (i + (side > 0)) % 5 == 0: continue
            c.save(); c.rotate(a); c.translate(0, -q); c.rotate(math.radians(62 * side + r.uniform(-8, 8) + (0 if side > 0 else 0)) + (0 if side > 0 else 0))
            c.set_source_rgba(1, 1, 1, r.uniform(0.75, 1.0)); leaf(c, r.uniform(0.10, 0.135), 0.034); c.restore()
        if i % 5 == 0:                          # a head of yarrow: a flat bunch of small flowers on a stalk
            c.save(); c.rotate(a); c.translate(0, -q); c.set_source_rgba(1, 1, 1, 1)
            for k in range(-3, 4):
                x = k * 0.022; y = -0.095 - 0.012 * (3 - abs(k)) * 0.6
                path(c, [(0, 0), (x, y)], 0.005); c.new_path(); c.arc(x, y - 0.006, 0.012, 0, 7); c.fill()
            c.restore()
    for k in range(5):                          # and five long leaves in the middle, tip to tip
        c.save(); c.rotate(2 * math.pi * k / 5); c.translate(0, -0.10); c.set_source_rgba(1, 1, 1, 0.42); leaf(c, 0.40, 0.075); c.restore()
    ring(c, 0.075, 0.008, 0.8)
    save(s, "mercy_seal")


def order():
    s, c = page()
    ring(c, 0.90, 0.030); ring(c, 0.70, 0.014)
    for i in range(24):
        c.save(); c.rotate(2 * math.pi * i / 24); c.set_source_rgba(1, 1, 1, 1); path(c, [(-0.030, -0.905), (0, -0.99), (0.030, -0.905)], None, True); c.restore()
    for i in range(6):
        c.save(); c.rotate(2 * math.pi * i / 6); c.translate(0, -0.80); c.scale(0.078, 0.078); c.set_source_rgba(1, 1, 1, 1); crown(c, True); c.restore()
        c.save(); c.rotate(2 * math.pi * (i + 0.5) / 6); c.translate(0, -0.80); c.set_source_rgba(1, 1, 1, 0.9)
        for sx in (-1, 1):                      # links of a chain between the crowns
            for k in range(3):
                c.save(); c.translate(sx * (0.03 + 0.068 * k), 0.006 * k); c.scale(1.35, 0.8); c.new_path(); c.arc(0, 0, 0.026, 0, 7); c.restore(); c.set_line_width(0.009); c.stroke()
        c.restore()
    save(s, "order_seal")


os.makedirs(OUT, exist_ok=True)
oath(); mercy(); order()
