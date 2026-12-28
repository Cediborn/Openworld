#!/usr/bin/env python3
"""What the scene in the well leaves on two faces (act 3), painted on their own face sheets, colour and relief: the boy's
strike on Osei (two furrows down over his right eye) and Osei's shot on the boy.
Reads and writes game/assets/character/heads/.
    ~/bpyenv/bin/python tools/creatures/refmodel/heads/scar.py        Author: Claude (NAMAROTH)."""
import os
import cv2
import numpy as np

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../game/assets/character/heads/")
K = 4


def path(pts, seed, wob=3.0):
    """a smooth line through points, a little unsure of itself"""
    pts = np.array(pts, np.float32); t = np.linspace(0, len(pts) - 1, 400)
    x = np.interp(t, range(len(pts)), pts[:, 0]); y = np.interp(t, range(len(pts)), pts[:, 1])
    k = np.exp(-np.linspace(-2, 2, 41) ** 2); k /= k.sum()
    x = np.convolve(np.pad(x, 20, "edge"), k, "valid"); y = np.convolve(np.pad(y, 20, "edge"), k, "valid")
    w = np.convolve(np.random.default_rng(seed).normal(0, 1, 460), np.ones(25) / 25, "same")[30:430] * wob
    return x + w, y + w * 0.4


def stroke(shape, x, y, wide, scale=1.0, extra=0.0):
    h, w = shape; im = np.zeros((h * K, w * K), np.uint8)
    for i in range(len(x)):
        cv2.circle(im, (int(x[i] * K), int(y[i] * K)), max(1, int((wide[i] * scale + extra) * K)), 255, -1, cv2.LINE_AA)
    return cv2.resize(im, (w, h), interpolation=cv2.INTER_AREA).astype(np.float32) / 255


def lay(out, mask, bgr, how):
    m = mask[..., None] * how
    return out * (1 - m) + np.array(bgr, np.float32) * m


def save(name, out, bump, high, deep):
    gx = cv2.Sobel(high, cv2.CV_32F, 1, 0) / 8; gy = cv2.Sobel(high, cv2.CV_32F, 0, 1) / 8
    n = bump[..., ::-1] / 127.5 - 1
    n[..., 0] -= gx * deep; n[..., 1] += gy * deep
    n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-6
    cv2.imwrite(D + name + ".jpg", np.clip(out, 0, 255), [cv2.IMWRITE_JPEG_QUALITY, 93])
    cv2.imwrite(D + name + "_normal.png", np.clip((n[..., ::-1] + 1) * 127.5, 0, 255))
    print(name)


def osei():
    look = cv2.imread(D + "osei.jpg").astype(np.float32); bump = cv2.imread(D + "osei_normal.png").astype(np.float32)
    s = look.shape[:2]; u = np.linspace(0, 1, 400); G = lambda m, r: cv2.GaussianBlur(m, (0, 0), r)
    # two, side by side: one through his right eye (which is blind from then on: Cast "blind"), one just outside it
    cuts = [([(304, 148), (290, 190), (270, 236), (256, 276), (243, 318), (232, 356), (214, 396), (196, 434), (184, 466)], 10.5, 3),
            ([(246, 196), (230, 236), (214, 276), (200, 316), (186, 352), (168, 386), (152, 412)], 7.5, 9)]
    out, high = look, np.zeros(s, np.float32)
    lines = []
    for pts, fat, seed in cuts:
        x, y = path(pts, seed)
        w = fat * np.clip(np.minimum(u / 0.18, (1 - u) / 0.26), 0, 1) ** 0.7 * (0.82 + 0.22 * np.sin(u * 23 + seed) + 0.16 * np.sin(u * 61 + seed)) + 0.3
        lines.append((x, y, w))
    grain = G(np.random.default_rng(5).normal(0, 1, s).astype(np.float32), 1.3); grain /= abs(grain).max()
    for x, y, w in lines:                      # the skin round them, swollen and dark
        out = lay(out, G(stroke(s, x, y, w, 2.2, 3.0), 6.0), (46, 34, 84), 0.55)
    for x, y, w in lines:
        lips = G(stroke(s, x, y, w, 1.35), 1.2); raw = G(stroke(s, x, y, w, 0.95), 0.8); pit = G(stroke(s, x, y, w, 0.36), 0.9)
        out = lay(out, lips, (112, 116, 206), 0.84)                       # torn edges
        out = lay(out, raw, (40, 28, 150), 0.92) * (1 + 0.5 * grain * raw)[..., None]
        out = lay(out, pit, (26, 6, 22), 0.92)                          # what doesn't heal: black, with violet in it
        high += lips * 1.0 - raw * 1.5 - pit * 1.2
    save("osei_scar", out, bump, high * 1.7, 5.0)


def boy():
    look = cv2.imread(D + "vaelith_child.jpg").astype(np.float32); bump = cv2.imread(D + "vaelith_child_normal.png").astype(np.float32)
    s = look.shape[:2]; G = lambda m, r: cv2.GaussianBlur(m, (0, 0), r); u = np.linspace(0, 1, 400)
    c = (338.0, 254.0); yy, xx = np.mgrid[0:s[0], 0:s[1]].astype(np.float32); a = np.arctan2(yy - c[1], xx - c[0])
    r = np.hypot(xx - c[0], yy - c[1]) / (1 + 0.16 * np.sin(a * 5 + 1) + 0.09 * np.sin(a * 11))
    disc = lambda q, soft: np.clip((q - r) / soft + 0.5, 0, 1)
    out = lay(look, G(disc(24, 16), 3.0), (84, 72, 170), 0.62)
    x, y = path([(337, 258), (332, 276), (320, 296), (302, 318), (291, 344), (284, 374), (272, 412)], 4, 1.6)      # one thin line of blood
    run = G(stroke(s, x, y, 4.6 * (1 - 0.5 * u) + 0.9 * np.sin(u * 19)), 0.7)
    x2, y2 = path([(341, 258), (347, 282), (346, 312), (351, 330)], 6, 1.0); run = np.maximum(run, G(stroke(s, x2, y2, 2.8 * (1 - 0.5 * u)), 0.6))
    out = lay(out, run, (22, 14, 112), 0.86)
    out = lay(out, disc(13.0, 2.5), (40, 26, 126), 0.92); out = lay(out, disc(8.2, 2.0), (22, 8, 20), 0.97)
    high = disc(16, 4) * 0.9 - disc(10.0, 4) * 2.4 + run * 0.35
    save("vaelith_child_shot", out, bump, G(high, 0.8) * 1.8, 4.5)


osei(); boy()
