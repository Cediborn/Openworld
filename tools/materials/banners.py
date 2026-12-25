#!/usr/bin/env python3
"""Draws the banners that hang at Valcourt (game/scripts/iron_crown.gd): Lord Odran's red and
charcoal with the old crown struck through; the crowned tree of Caldor on green; and the four
quarters of the council: Brickton's gable, Swanmere's swan, Whitecrest's peak, Valcourt's key.

Needs cairocffi, numpy, opencv.  Run from the repo root:  python3 tools/materials/banners.py
Writes game/assets/sites/crowns/banner_<name>.png (512 x 1024).
Author: Claude (NAMAROTH).
"""
import math
import os

import cairocffi as cairo
import cv2
import numpy as np

W, H = 512, 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/assets/sites/crowns/")
RED, COAL, GOLD, GREEN = (0.36, 0.045, 0.05), (0.085, 0.082, 0.085), (0.74, 0.56, 0.24), (0.085, 0.20, 0.105)
CREAM, BLUE, BRICK, STONE = (0.80, 0.76, 0.66), (0.09, 0.17, 0.33), (0.42, 0.15, 0.09), (0.42, 0.44, 0.47)


def paint(draw):
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, W, H)
    c = cairo.Context(s)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    draw(c)
    a = np.ndarray((H, W, 4), np.uint8, s.get_data())[..., :3].copy()
    return a.astype(np.float32) / 255


def field(c, col, x=0, y=0, w=W, h=H):
    c.set_source_rgb(*col)
    c.rectangle(x, y, w, h)
    c.fill()


def poly(c, pts, cx=0, cy=0, k=1.0):
    c.new_path()
    for x, y in pts:
        c.line_to(cx + x * k, cy + y * k)
    c.close_path()


def crown(c, cx, cy, k, col):
    """Five points with a flower on the middle one, over a jewelled band."""
    c.set_source_rgb(*col)
    poly(c, [(-1.0, 0.42), (-1.12, -0.30), (-0.62, 0.06), (-0.56, -0.42), (-0.16, 0.02), (0, -0.55), (0.16, 0.02), (0.56, -0.42), (0.62, 0.06), (1.12, -0.30), (1.0, 0.42)], cx, cy, k)
    c.fill()
    for x, y, r in ((-1.12, -0.36, 0.085), (-0.56, -0.50, 0.085), (0.56, -0.50, 0.085), (1.12, -0.36, 0.085), (0, -0.80, 0.10), (-0.13, -0.66, 0.085), (0.13, -0.66, 0.085)):
        c.arc(cx + x * k, cy + y * k, r * k, 0, 7)
        c.fill()
    c.rectangle(cx - k, cy + 0.50 * k, 2 * k, 0.22 * k)
    c.fill()


def border(c, col, w=9, inset=22):
    c.set_source_rgb(*col)
    c.set_line_width(w)
    c.rectangle(inset, inset, W - 2 * inset, H - 2 * inset - 10)
    c.stroke()


def valcourt(c):
    field(c, RED)
    field(c, COAL, W * 0.60, 0, W * 0.40, H)
    border(c, GOLD)
    crown(c, W / 2, 420, 150, GOLD)
    # The stroke across it: a sword, point up.
    c.save()
    c.translate(W / 2, 440)
    c.rotate(math.radians(42))
    for col, g in ((RED, 13), (GOLD, 0)):
        c.set_source_rgb(*col)
        poly(c, [(-11 - g, 190 + g), (-8 - g, -250), (0, -290 - g), (8 + g, -250), (11 + g, 190 + g)])
        c.fill()
    c.rectangle(-58, 186, 116, 17)
    c.fill()
    c.rectangle(-9, 200, 18, 62)
    c.fill()
    c.arc(0, 272, 17, 0, 7)
    c.fill()
    c.restore()


def tree(c, cx, cy, k, col):
    c.set_source_rgb(*col)
    poly(c, [(-0.10, 1.0), (-0.055, 0.30), (0.055, 0.30), (0.10, 1.0), (0.26, 1.08), (-0.26, 1.08)], cx, cy, k)
    c.fill()
    c.set_line_width(0.06 * k)
    for s in (-1, 1):
        for (x, y, bx, by) in ((0.62, -0.10, 0.10, 0.10), (0.50, 0.22, 0.12, 0.36), (0.40, -0.42, 0.05, -0.05)):
            c.move_to(cx, cy + 0.42 * k)
            c.curve_to(cx + s * bx * k, cy + by * k, cx + s * bx * 2.2 * k, cy + (by + y) / 2 * k, cx + s * x * k, cy + y * k)
            c.stroke()
    rng = np.random.default_rng(4)
    for i in range(54):                 # leaves
        a = math.pi * (0.02 + 0.96 * i / 53)
        for r in (0.62, 0.80, 0.98):
            x, y = math.cos(a) * r * 0.86, -math.sin(a) * r * 0.80 + 0.20
            t = a + rng.uniform(-0.5, 0.5)
            c.save()
            c.translate(cx + (x + rng.uniform(-0.02, 0.02)) * k, cy + (y + rng.uniform(-0.02, 0.02)) * k)
            c.rotate(-t)
            c.scale(0.085 * k, 0.040 * k)
            c.arc(0, 0, 1, 0, 7)
            c.restore()
            c.fill()


def caldor(c):
    field(c, GREEN)
    border(c, GOLD)
    tree(c, W / 2, 560, 185, GOLD)
    crown(c, W / 2, 300, 78, GOLD)


def swan(c, cx, cy, k, col):
    c.set_source_rgb(*col)
    c.move_to(cx - 0.85 * k, cy + 0.10 * k)
    c.curve_to(cx - 0.45 * k, cy - 0.45 * k, cx + 0.05 * k, cy - 0.30 * k, cx + 0.30 * k, cy + 0.05 * k)
    c.curve_to(cx + 0.55 * k, cy - 0.10 * k, cx + 0.22 * k, cy - 0.60 * k, cx + 0.42 * k, cy - 0.82 * k)
    c.curve_to(cx + 0.58 * k, cy - 0.98 * k, cx + 0.80 * k, cy - 0.82 * k, cx + 0.92 * k, cy - 0.62 * k)
    c.curve_to(cx + 0.72 * k, cy - 0.74 * k, cx + 0.58 * k, cy - 0.70 * k, cx + 0.58 * k, cy - 0.52 * k)
    c.curve_to(cx + 0.60 * k, cy - 0.20 * k, cx + 0.98 * k, cy + 0.10 * k, cx + 0.62 * k, cy + 0.42 * k)
    c.curve_to(cx + 0.20 * k, cy + 0.68 * k, cx - 0.55 * k, cy + 0.60 * k, cx - 0.85 * k, cy + 0.10 * k)
    c.fill()


def council(c):
    q = [(0, 0, BRICK), (W / 2, 0, BLUE), (0, H / 2, STONE), (W / 2, H / 2, COAL)]
    for x, y, col in q:
        field(c, col, x, y, W / 2, H / 2)
    # Brickton: a gable with a door. Swanmere: a swan. Whitecrest: a peak. Valcourt: a key.
    c.set_source_rgb(*CREAM)
    poly(c, [(-0.75, 0.0), (0, -0.72), (0.75, 0.0), (0.58, 0.0), (0.58, 0.75), (0.18, 0.75), (0.18, 0.28), (-0.18, 0.28), (-0.18, 0.75), (-0.58, 0.75), (-0.58, 0.0)], W * 0.25, H * 0.26, 96)
    c.fill()
    swan(c, W * 0.75, H * 0.27, 96, CREAM)
    c.set_source_rgb(*CREAM)
    poly(c, [(-0.95, 0.7), (-0.30, -0.55), (-0.08, -0.22), (0.18, -0.85), (0.95, 0.7)], W * 0.25, H * 0.74, 96)
    c.fill()
    c.set_source_rgb(*STONE)
    poly(c, [(-0.40, -0.05), (-0.30, -0.28), (-0.12, -0.02), (0.02, -0.18), (0.18, -0.46), (0.40, -0.06), (0.25, 0.10), (0.10, -0.02), (-0.08, 0.18), (-0.25, 0.02)], W * 0.25, H * 0.74, 96)
    c.fill()
    c.set_source_rgb(*GOLD)
    c.set_line_width(17)
    c.arc(W * 0.75, H * 0.68, 36, 0, 7)
    c.stroke()
    c.rectangle(W * 0.75 - 9, H * 0.68 + 36, 18, 128)
    c.fill()
    c.rectangle(W * 0.75, H * 0.68 + 118, 44, 16)
    c.rectangle(W * 0.75, H * 0.68 + 146, 34, 16)
    c.fill()
    c.set_source_rgb(*GOLD)
    c.set_line_width(8)
    c.move_to(W / 2, 22); c.line_to(W / 2, H - 32); c.move_to(22, H / 2); c.line_to(W - 22, H / 2)
    c.stroke()
    border(c, GOLD)


def noise(f, seed):
    r = np.random.default_rng(seed).random((max(2, int(H / f)), max(2, int(W / f)))).astype(np.float32)
    return cv2.resize(r, (W, H), interpolation=cv2.INTER_CUBIC) - 0.5


def cloth(a, seed):
    """Threads, folds that the sun has found, and rain at the hem."""
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    lum = a.mean(2)
    sew = np.clip((lum - 0.30) * 6, 0, 1)                       # the embroidery stands up a little
    edge = cv2.GaussianBlur(sew, (0, 0), 3)
    edge = np.roll(edge, -2, 0) - np.roll(edge, 2, 0)
    k = 1 + 0.10 * noise(90, seed) * 2 + 0.07 * np.sin(x / 512 * 6.28 * 2.5 + 2.2 * noise(160, seed + 1)) + 0.05 * noise(3, seed + 2) + 0.035 * np.sin(x * 2.1) * np.sin(y * 2.1)
    k += edge * 0.55 + sew * 0.10 * np.sin((x + y) * 0.9)
    wet = np.clip((y / H - 0.80) / 0.20 + 0.5 * noise(40, seed + 3), 0, 1)
    out = a * k[..., None]
    return np.clip(out * (1 - 0.42 * wet[..., None]) + np.array([0.05, 0.07, 0.09], np.float32) * 0.22 * wet[..., None], 0, 1)


for i, (name, f) in enumerate((("valcourt", valcourt), ("caldor", caldor), ("council", council))):
    p = OUT + "banner_%s.png" % name
    cv2.imwrite(p, (cloth(paint(f), 20 + i * 5) * 255).astype(np.uint8))
    print(p, os.path.getsize(p) // 1024, "KB")
