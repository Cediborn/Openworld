"""The skins of Tsukimi's houses, made from the maker's own picture of one of their walls
(production/qa/reference/act2/03_tsukimi_wall.jpg), for tools/blender/tsukimi_village.py.

    python tsukimi_textures.py

assets/sites/tsukimi_wall.jpg      the wall itself, 2048 x 1024: charred boards that turn to grey ones, cracked
                                   plaster with the straw showing, a torn paper window, the mossy footing
assets/sites/tsukimi_wall_n.png    its relief, taken from its light and shade
Author: Claude (NAMAROTH).
"""
import os

import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../../assets/sites/")
PICTURE = os.path.join(HERE, "../../../production/qa/reference/act2/03_tsukimi_wall.jpg")
TOP = 84            # the first row of the picture that is used; from there 672 rows, all its 1344 columns


def relief(height, strength):
    gx = cv2.Sobel(height, cv2.CV_32F, 1, 0, ksize=3) * strength
    gy = cv2.Sobel(height, cv2.CV_32F, 0, 1, ksize=3) * strength
    n = np.dstack([-gx, gy, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return ((n * 0.5 + 0.5)[..., ::-1] * 255).round().astype(np.uint8)


def wall():
    im = cv2.imread(PICTURE)[TOP:TOP + 672]
    im = cv2.resize(im, (2048, 1024), interpolation=cv2.INTER_LANCZOS4).astype(np.float32)
    # Sharper, with the fine grain that enlarging it has washed out.
    soft = cv2.GaussianBlur(im, (0, 0), 2.2)
    im = im + (im - soft) * 0.75
    r = np.random.default_rng(7)
    grain = cv2.GaussianBlur(r.normal(0, 1, (1024, 2048)).astype(np.float32), (5, 1), 0) + 0.6 * r.normal(0, 1, (1024, 2048)).astype(np.float32)
    lum = im.mean(2, keepdims=True)
    im = im * (1 + 0.035 * grain[..., None]) + (lum < 60) * grain[..., None] * 1.5
    im = im.clip(0, 255)
    cv2.imwrite(OUT + "tsukimi_wall.jpg", im.astype(np.uint8), [1, 92])
    g = cv2.cvtColor(im.astype(np.uint8), cv2.COLOR_BGR2GRAY).astype(np.float32) / 255
    h = cv2.GaussianBlur(g, (0, 0), 1.2) - cv2.GaussianBlur(g, (0, 0), 14)
    cv2.imwrite(OUT + "tsukimi_wall_n.png", relief(h, 2.6))


wall()
