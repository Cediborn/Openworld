#!/usr/bin/env python3
"""The mark the boy's strike leaves on Osei (act 3): a cut from the forehead over the bridge of the nose and across the
cheek, painted on his own face sheet, colour and relief. Reads and writes game/assets/character/heads/.
    ~/bpyenv/bin/python tools/creatures/refmodel/heads/scar.py        Author: Claude (NAMAROTH)."""
import os
import cv2
import numpy as np

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../game/assets/character/heads/")
look = cv2.imread(D + "osei.jpg").astype(np.float32)
bump = cv2.imread(D + "osei_normal.png").astype(np.float32)
h, w = look.shape[:2]
K = 4
pts = np.array([(398, 170), (374, 208), (350, 248), (331, 290), (318, 330), (296, 356), (262, 380), (228, 402), (196, 416)], np.float32)
# a smooth line through them, a little unsure of itself
t = np.linspace(0, len(pts) - 1, 400)
x = np.interp(t, range(len(pts)), pts[:, 0]); y = np.interp(t, range(len(pts)), pts[:, 1])
k = np.exp(-np.linspace(-2, 2, 41) ** 2); k /= k.sum()
x = np.convolve(np.pad(x, 20, "edge"), k, "valid"); y = np.convolve(np.pad(y, 20, "edge"), k, "valid")
rng = np.random.default_rng(3)
wob = np.convolve(rng.normal(0, 1, 460), np.ones(25) / 25, "same")[30:430] * 3.0
x += wob; y += wob * 0.4
u = np.linspace(0, 1, 400)
wide = 4.9 * np.clip(np.minimum(u / 0.16, (1 - u) / 0.24), 0, 1) ** 0.7 * (0.85 + 0.25 * np.sin(u * 23) + 0.12 * np.sin(u * 61)) + 0.25


def stroke(scale, extra=0.0):
    im = np.zeros((h * K, w * K), np.uint8)
    for i in range(400):
        cv2.circle(im, (int(x[i] * K), int(y[i] * K)), max(1, int((wide[i] * scale + extra) * K)), 255, -1, cv2.LINE_AA)
    return cv2.resize(im, (w, h), interpolation=cv2.INTER_AREA).astype(np.float32) / 255


sore = cv2.GaussianBlur(stroke(2.3, 1.0), (0, 0), 4.0)[..., None]
lips = cv2.GaussianBlur(stroke(1.35), (0, 0), 1.0)[..., None]
cut = cv2.GaussianBlur(stroke(0.55), (0, 0), 0.6)[..., None]
out = look * (1 - 0.34 * sore) + np.array([52, 48, 108], np.float32) * 0.34 * sore                 # (BGR) the skin round it, angry
out = out * (1 - 0.72 * lips) + np.array([88, 96, 170], np.float32) * 0.72 * lips                    # its edges, proud and pale
out = out * (1 - 0.85 * cut) + np.array([24, 18, 66], np.float32) * 0.85 * cut                       # and what is in it
cv2.imwrite(D + "osei_scar.jpg", np.clip(out, 0, 255), [cv2.IMWRITE_JPEG_QUALITY, 93])
high = (lips - 1.5 * cut)[..., 0] * 1.7
gx = cv2.Sobel(high, cv2.CV_32F, 1, 0) / 8; gy = cv2.Sobel(high, cv2.CV_32F, 0, 1) / 8
n = bump[..., ::-1] / 127.5 - 1
n[..., 0] -= gx * 3.2; n[..., 1] += gy * 3.2
n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-6
cv2.imwrite(D + "osei_scar_normal.png", np.clip((n[..., ::-1] + 1) * 127.5, 0, 255))
print("osei_scar", int(x[0]), int(y[0]))
