"""The two great stags of the Western Crowns, built from the user's own sheets:

  StoneHart     the guardian (Ancient Stag Guardian.jpg): living rock bound in roots and
                moss, gold light in its cracks, five rune stones hung between the antlers.
                Its three crystal growths are separate models: the fight breaks them off.
  BlightedStag  a red deer the corruption has got into (Corrupted Stag.jpg).

How: the sheet's outline is inflated to the measured widths and given jointed legs and
antlers (refmodel/sculpt.py). That smooth body is cut fine and carved with the photo's own
light and dark, so roots, stones, ribs and hair stand out for real; Blender bakes the
carving onto a light model. Colours come straight from the photos: each flank from its own
side. Gold and violet in the photos become the light mask the game animates.

Run (Blender's Python module):  python stags.py [StoneHart BlightedStag] [--draft]
Writes game/assets/creatures/<Name>.glb and <Name>_glow.png (red: gold light, green:
violet light, blue: the order in which the gold wakes). Author: Claude (NAMAROTH).
"""
import os
import sys
import time

from carve import OUT, bake, bpy, cut, fbm, linear, noise, np, picture, rig, sculpt, smooth, step, subdivide, to_blender, unwrap
import cv2
import raster
from scipy import ndimage
from scipy.interpolate import RBFInterpolator

DRAFT = "--draft" in sys.argv
# In these sheets: front, back, side (head to the left), the other side, three-quarter.
FRONT, BACK, SIDE, OTHER = 0, 1, 2, 3

HART = dict(
    sheet="Ancient Stag Guardian", bright=1.22, total=9.4, height=2.39, ground=668, crown=99, span=(494, 775), half=125, voxel=0.0085, tris=18000, tex=2048, melt=0.013,
    cut=[(566, 488), (584, 500), (612, 509), (640, 511), (690, 510), (704, 499), (728, 505), (760, 502), (800, 502)],
    top=[[(536, 286), (552, 279), (574, 281), (586, 297), (604, 312)]],
    wide=[(509, 331, 13), (524, 322, 17), (545, 306, 25), (566, 302, 28), (582, 330, 31), (572, 380, 36), (590, 430, 47), (614, 440, 57), (680, 440, 60), (735, 440, 57), (760, 440, 36), (771, 440, 13)],
    F=dict(pts=[(617, 432, 42), (623, 500, 21), (624, 535, 16.5), (622, 572, 14), (624, 602, 10), (625, 630, 10.5), (622, 645, 11), (616, 653, 9)], side=(32, 33), joints=(0, 1, 3, 5), foot=1.1,
           toes=[[(622, 648, 8.4, 28.5), (613, 658, 8.4, 27.5), (603, 664, 4.6, 27)], [(622, 648, 8.4, 38), (613, 658, 8.4, 39), (603, 664, 4.6, 39.5)]]),
    H=dict(pts=[(735, 428, 46), (738, 500, 25), (750, 530, 18), (759, 552, 15), (758, 582, 11), (757, 625, 10), (754, 643, 11), (748, 652, 9)], side=(31, 33), joints=(0, 1, 3, 5), foot=1.1,
           toes=[[(754, 647, 8.2, 28.5), (745, 658, 8.2, 27.5), (736, 664, 4.4, 27)], [(754, 647, 8.2, 38), (745, 658, 8.2, 39), (736, 664, 4.4, 39.5)]]),
    heads=[dict(pts=[(580, 290, 22, 7), (590, 276, 45, 12), (600, 264, 64, 2)], flat=(1, 1, 0.42)),
           dict(pts=[(566, 278, 20, 10), (579, 259, 33, 10), (602, 247, 57, 9.5), (625, 229, 78, 9), (640, 203, 88, 9), (648, 178, 85, 9), (648, 150, 79, 7.5), (647, 125, 71, 5.8), (636, 100, 50, 1.6)]),
           dict(pts=[(562, 269, 25, 6), (541, 254, 31, 5.5), (530, 239, 35, 4.6), (531, 216, 34, 1.3)]),
           dict(pts=[(578, 257, 38, 6), (565, 246, 56, 5), (560, 231, 64, 4), (562, 213, 66, 1.3)]),
           dict(pts=[(613, 239, 71, 6.5), (605, 216, 97, 5.6), (597, 192, 108, 4.4), (594, 164, 106, 1.3)]),
           dict(pts=[(648, 180, 86, 8), (664, 170, 95, 7), (680, 157, 102, 6), (686, 140, 103, 4.5), (687, 118, 98, 1.3)]),
           dict(pts=[(680, 161, 101, 5), (696, 158, 100, 3.8), (707, 149, 96, 1.1)]),
           dict(pts=[(648, 173, 80, 5.6), (640, 161, 66, 4.6), (634, 138, 47, 1.3)]),
           dict(pts=[(660, 170, 95, 4), (665, 150, 94, 1.1)])],
    bones=dict(hips=(728, 415), chest=(620, 420), neck=(592, 395), head=(566, 300), nose=(498, 333)),
    front=dict(mid=149, rows=[(99, 102), (265, 262), (335, 330), (440, 440), (510, 512), (668, 672)]),
    back=dict(mid=395, rows=[(99, 106), (265, 268), (380, 385), (510, 512), (668, 672)], trust=0.8),
    relief=(0.016, 0.020),
    wounds=[(571, 404), (617, 446), (628, 542)],          # neck, shoulder, foreleg: where the crystals grow (hart_parts.py)
    # Where the sheet shows light in the cracks: on the side view, and on the other side's.
    light=[(2.2, (648, 466), (657, 457), (664, 451), (672, 446)), (1.2, (672, 446), (680, 441), (686, 436), (697, 439)), (0.9, (686, 436), (681, 427), (677, 421)), (0.8, (694, 437), (697, 429)),
           (1.0, (648, 471), (659, 478), (674, 481), (690, 476), (700, 470), (707, 464)), (1.4, (584, 470), (586, 478), (586, 485)), (1.0, (621, 459), (627, 463), (631, 469)), (0.9, (601, 470), (606, 474))],
    light_other=[(2.0, (879, 445), (888, 452), (895, 459), (901, 463)), (1.0, (879, 445), (872, 438), (867, 432)), (1.0, (901, 463), (905, 472)), (1.6, (921, 449), (923, 457), (926, 464)), (1.0, (923, 457), (914, 468), (908, 476)),
                 (1.6, (932, 433), (930, 445)), (0.9, (932, 433), (937, 424)), (0.8, (930, 445), (921, 449)), (1.6, (965, 464), (968, 471), (973, 478)), (1.0, (965, 464), (959, 471), (954, 479)), (0.9, (851, 427), (856, 434), (853, 444))],
    # The other side's picture is turned a little towards us: where the same points are in each
    # (side view, other view), to lay it straight.
    match=[((496, 328), (1050, 326)), ((514, 346), (1035, 344)), ((549, 302), (995, 300)), ((579, 291), (969, 290)), ((541, 353), (1016, 353)), ((548, 275), (1008, 275)),
           ((599, 303), (958, 303)), ((653, 366), (915, 366)), ((707, 381), (867, 382)), ((744, 394), (836, 394)), ((771, 425), (807, 430)), ((762, 475), (813, 480)),
           ((662, 455), (888, 453)), ((680, 507), (879, 503)), ((585, 498), (979, 503)), ((648, 494), (910, 498)), ((612, 503), (942, 507)), ((626, 573), (931, 569)),
           ((628, 641), (931, 643)), ((616, 671), (938, 671)), ((762, 553), (813, 553)), ((746, 660), (822, 653)), ((761, 630), (813, 625)), ((555, 439), (1010, 444)),
           ((538, 394), (1015, 394)), ((690, 560), (850, 560)), ((735, 560), (836, 560)), ((598, 640), (962, 640))],
)

STAG = dict(
    sheet="Corrupted Stag", bright=1.12, total=2.5, height=2.5, ground=606, crown=146, span=(442, 768), half=112, voxel=0.0098, tris=11000, tex=1024, melt=0.013,
    cut=[(543, 450), (558, 463), (580, 470), (610, 468), (660, 467), (682, 459), (705, 463), (750, 460), (790, 460)],
    top=[[(482, 284), (492, 276), (518, 277), (529, 294), (548, 306)], [(560, 341), (600, 347), (648, 352), (740, 356)]],
    wide=[(450, 326, 12), (468, 318, 16), (492, 302, 23), (512, 302, 26), (528, 330, 28), (520, 380, 33), (545, 410, 43), (576, 410, 50), (640, 405, 50), (700, 400, 48), (735, 400, 34), (755, 395, 12)],
    F=dict(pts=[(577, 405, 36), (590, 470, 18), (593, 505, 13), (591, 535, 10), (591, 562, 7.6), (593, 582, 8.2), (591, 589, 8), (587, 594, 6.6)], side=(27, 26), joints=(0, 1, 3, 5),
           toes=[[(591, 590, 6.4, 22.5), (583, 598, 6.4, 21.8), (574, 602.5, 3.6, 21.5)], [(591, 590, 6.4, 29.8), (583, 598, 6.4, 30.6), (574, 602.5, 3.6, 31)]]),
    H=dict(pts=[(715, 395, 38), (717, 462, 24), (738, 488, 15), (756, 502, 10.6), (759, 530, 8), (757, 576, 8), (755, 586, 8), (751, 592, 6.6)], side=(30, 32), joints=(0, 1, 3, 5),
           toes=[[(755, 588, 6.4, 28.2), (747, 597, 6.4, 27.4), (738, 602.5, 3.6, 27)], [(755, 588, 6.4, 35.8), (747, 597, 6.4, 36.6), (738, 602.5, 3.6, 37)]]),
    heads=[dict(pts=[(522, 286, 21, 6), (534, 273, 41, 10.5), (546, 262, 58, 2)], flat=(1, 1, 0.4)),
           dict(pts=[(508, 275, 18, 8), (524, 260, 34, 8), (545, 247, 52, 7.6), (563, 232, 64, 7.6), (574, 213, 70, 7.6), (580, 193, 69, 7.2), (581, 172, 60, 5.6), (574, 147, 45, 1.2)]),
           dict(pts=[(503, 265, 22, 5.6), (489, 252, 27, 5), (483, 238, 27, 4.4), (483, 217, 26, 1)]),
           dict(pts=[(520, 258, 38, 5), (514, 247, 48, 4.4), (514, 227, 50, 1)]),
           dict(pts=[(549, 244, 62, 6.6), (543, 225, 74, 6.4), (541, 205, 77, 5.2), (538, 183, 77, 1.1)]),
           dict(pts=[(560, 235, 69, 5), (575, 227, 81, 4), (592, 224, 88, 1)]),
           dict(pts=[(579, 201, 72, 6.4), (598, 193, 80, 5.8), (609, 181, 84, 4.8), (615, 162, 80, 1)]),
           dict(pts=[(600, 194, 82, 4.6), (612, 191, 88, 3.4), (627, 184, 93, 1)]),
           dict(pts=[(579, 191, 64, 5), (574, 183, 52, 4), (573, 169, 41, 1)]),
           dict(pts=[(548, 249, 57, 4), (560, 249, 66, 2.8), (567, 248, 70, 0.8)])],
    bones=dict(hips=(705, 385), chest=(580, 395), neck=(545, 372), head=(508, 296), nose=(446, 330)),
    front=dict(mid=132, rows=[(146, 150), (270, 270), (338, 336), (467, 466), (606, 610)]),
    back=dict(mid=348, rows=[(146, 152), (270, 275), (340, 345), (467, 466), (606, 610)], trust=0.8),
    relief=(0.010, 0.013),
    # Crystals through the hide, (x, y, px from the middle) at the root -> the tip, thickness.
    shards=[((599, 356, 3), (618, 318, 3), 8.2), ((590, 352, -12), (596, 322, -17), 6.0), ((586, 352, 14), (590, 328, 21), 5.4), ((578, 350, 2), (578, 334, 3), 3.4), ((612, 356, 17), (624, 334, 25), 5.6), ((612, 356, -18), (621, 336, -27), 5.2),
            ((622, 358, 2), (632, 337, 3), 5.8), ((634, 360, 13), (642, 346, 18), 4.2), ((632, 360, -12), (641, 345, -17), 4.2), ((590, 372, 30), (592, 358, 43), 4.0), ((612, 372, 36), (617, 358, 50), 5.0), ((604, 372, -35), (608, 357, -49), 4.8),
            ((615, 382, 43), (619, 374, 54), 3.4), ((635, 378, 41), (639, 370, 52), 3.4), ((632, 366, 31), (637, 354, 41), 3.8), ((590, 376, -36), (590, 364, -48), 3.6), ((630, 372, -34), (635, 360, -46), 3.8),
            ((675, 358, 0), (680, 345, 1), 3.8), ((692, 357, 5), (695, 347, 7), 2.6), ((709, 357, -3), (715, 344, -4), 4.0), ((728, 366, 2), (735, 355, 2), 3.4), ((690, 357, -8), (692, 348, -12), 2.4)],
)


# ---------------------------------------------------------------- the photos

def hsv(rgb):
    return cv2.cvtColor((np.clip(rgb, 0, 1) * 255).astype(np.uint8), cv2.COLOR_RGB2HSV).astype(np.float32)


def violet(rgb):
    h = hsv(rgb)
    return ((h[..., 0] > 118) & (h[..., 0] < 165) & (h[..., 1] > 52) & (h[..., 2] > 46)).astype(np.float32)


def golden(rgb):
    h = hsv(rgb)
    R, B = rgb[..., 0], rgb[..., 2]
    hot = step(0.34, 0.52, R) * step(0.17, 0.30, R - B) * (h[..., 0] > 5) * (1 - step(20.5, 23.5, h[..., 0])) * step(110, 150, h[..., 1])
    near = cv2.dilate((hot > 0.3).astype(np.uint8), np.ones((7, 7)))
    hot = np.maximum(hot, step(0.72, 0.86, R) * step(0.08, 0.16, R - B) * near)
    return np.clip(cv2.GaussianBlur(hot.astype(np.float32), (0, 0), 0.7) * 1.25, 0, 1)


def drawn(shape, lines):
    """Cracks marked by hand: [(width, (x, y), (x, y), ...), ...]"""
    k = 4
    im = np.zeros((shape[0] * k, shape[1] * k), np.uint8)
    for w, *pts in lines:
        cv2.polylines(im, [np.round(np.array(pts) * k).astype(np.int32)], False, 255, max(1, int(w * k * 0.62)), cv2.LINE_AA)
    return cv2.resize(im, (shape[1], shape[0]), interpolation=cv2.INTER_AREA).astype(np.float32) / 255


def region(mask, bx):
    m = np.zeros_like(mask)
    x0, y0, x1, y1 = bx
    m[y0:y1, x0:x1] = mask[y0:y1, x0:x1]
    return m


def mirrored(im, mid):
    x = np.clip(np.round(2 * mid - 1 - np.arange(im.shape[1])).astype(int), 0, im.shape[1] - 1)
    return im[:, x]


def laid_straight(im, match, y_top):
    """The other side's picture, bent to lie over the side view."""
    a, b = np.array([m[0] for m in match], float), np.array([m[1] for m in match], float)
    x0, x1 = int(a[:, 0].min()) - 25, int(a[:, 0].max()) + 25
    yy, xx = np.mgrid[y_top:im.shape[0] - 40, x0:x1]
    q = RBFInterpolator(a, b, kernel="thin_plate_spline", smoothing=3.0)(np.stack([xx.ravel(), yy.ravel()], 1).astype(float))
    mx, my = q[:, 0].reshape(xx.shape).astype(np.float32), q[:, 1].reshape(xx.shape).astype(np.float32)
    out = np.zeros_like(im)
    out[y_top:im.shape[0] - 40, x0:x1] = cv2.remap(im, mx, my, cv2.INTER_CUBIC)
    return out


class Photos:
    """The sheet as the painter wants it: four clean views, and where they shine."""

    def __init__(self, sp):
        rgb, m = cut.sheet(sp["sheet"])
        bx = cut.boxes(m)
        self.side_mask, self.front_mask = region(m, bx[SIDE]), region(m, bx[FRONT])
        side, front, back = rgb.copy(), rgb.copy(), rgb.copy()
        ms, mf, mb = self.side_mask.copy(), self.front_mask.copy(), region(m, bx[BACK])
        self.other, mo = None, None
        if "match" in sp:       # the guardian: each flank from its own picture, the crystals taken off
            top = 284
            both = laid_straight(np.dstack([rgb, np.maximum(golden(rgb), drawn(rgb.shape[:2], sp["light_other"]))]), sp["match"], top)
            other, other_gold = both[..., :3].copy(), np.clip(both[..., 3], 0, 1)
            om = laid_straight(region(m, bx[OTHER]).astype(np.float32), sp["match"], top) > 0.5
            grow = lambda q, k: cv2.dilate(q.astype(np.uint8), np.ones((k, k))) > 0
            bad = grow(violet(other) > 0, 5)
            om &= ~bad
            hide = grow((violet(rgb) > 0) & self.side_mask, 7) & (np.mgrid[:rgb.shape[0], :rgb.shape[1]][0] > 335)
            hide = ndimage.binary_fill_holes(hide)
            self.scar = ndimage.gaussian_filter(hide.astype(np.float32), 3.0)
            patch = np.where(om[..., None], other, rgb)
            for lab in range(1, ndimage.label(hide)[1] + 1):
                k = ndimage.label(hide)[0] == lab
                if k.sum() < 40:
                    continue
                ys, xs = np.where(k)
                c = (int((xs.min() + xs.max()) // 2), int((ys.min() + ys.max()) // 2))
                side = cv2.seamlessClone((patch * 255).astype(np.uint8), (side * 255).astype(np.uint8), k.astype(np.uint8) * 255, c, cv2.NORMAL_CLONE).astype(np.float32) / 255
            self.other = np.where(om[..., None], other, side)
            mo = om | (ms & (np.mgrid[:rgb.shape[0], :rgb.shape[1]][0] < top))
            self.other[:top] = side[:top]
            for im, mm, mid in ((front, mf, sp["front"]["mid"]), (back, mb, sp["back"]["mid"])):
                v = grow((violet(rgb) > 0) & mm, 7)
                flip, fm = mirrored(rgb, mid), mirrored(mm, mid)
                im[v & fm] = flip[v & fm]
                mm[v & ~fm] = False
        self.im = {"left": (side, ms), "right": (self.other, mo) if self.other is not None else (side, ms), "front": (front, mf), "back": (back, mb)}
        self.ext = {k: sculpt.extend(a, b) for k, (a, b) in self.im.items()}
        self.gold = {k: golden(im) for k, im in self.ext.items()}
        if self.other is not None:
            self.gold["left"] = np.maximum(self.gold["left"], drawn(rgb.shape[:2], sp["light"]))
            self.gold["right"] = other_gold * (1 - violet(self.ext["right"]))

    def sample(self, md, P, N, seen, what):
        """what: view image -> (h, w, c) floats to sample; returns the blend each point sees."""
        sp, s = md.sp, md.s
        py = sp["ground"] - P[:, 1] / s
        pick = {k: what(k) for k in self.ext}
        ch = next(iter(pick.values())).shape[2]
        smp = lambda im, u, v: np.stack([ndimage.map_coordinates(im[..., c], [np.asarray(v) - 0.5, np.asarray(u) - 0.5], order=1, mode="nearest") for c in range(ch)], 1)
        u = P[:, 2] / s + md.x_mid
        left = step(-0.012 * sp["height"], 0.012 * sp["height"], P[:, 0])[:, None]
        w0 = np.abs(N[:, 0]) ** 3 + 0.06
        acc = (smp(pick["left"], u, py) * left + smp(pick["right"], u, py) * (1 - left)) * w0[:, None]
        tot = w0.copy()
        for k, sgn in (("front", 1.0), ("back", -1.0)):
            vy = np.interp(py, *zip(*sp[k]["rows"]))
            face = np.clip(-N[:, 2] * sgn, 0, 1)
            w = np.clip((face - 0.45) / 0.35, 0, 1) ** 1.5 * 3.0 * seen[k] * sp[k].get("trust", 1.0)
            acc += smp(pick[k], sp[k]["mid"] - sgn * P[:, 0] / s, vy) * w[:, None]
            tot += w
        return acc / tot[:, None]


def visible(v, f, P, h):
    """Which points the front and back cameras see (a chin hides the chest)."""
    out = {}
    zb = 420.0 / max(np.ptp(v[:, 1]), np.ptp(v[:, 0]), 0.01)
    for k, sgn in (("front", 1.0), ("back", -1.0)):
        pix = np.stack([(v[:, 0] - v[:, 0].min()) * zb, v[:, 1] * zb, v[:, 2] * sgn], 1)
        W, H = int(np.ptp(v[:, 0]) * zb) + 2, int(v[:, 1].max() * zb) + 2
        dz, _ = raster.zbuf(pix, f, W, H)
        iu = np.clip(((P[:, 0] - v[:, 0].min()) * zb).astype(int), 0, W - 1)
        iv = np.clip((P[:, 1] * zb).astype(int), 0, H - 1)
        out[k] = P[:, 2] * sgn <= dz[iv, iu] + 0.012 * h
    return out


# ---------------------------------------------------------------- crystals

def crystal(root, tip, r, rng, sides=6):
    """A hexagonal crystal: a shaft that thickens a little, then a slanted point. (v, f, height 0..1)"""
    root, tip = np.asarray(root, float), np.asarray(tip, float)
    ax = tip - root
    L = np.linalg.norm(ax)
    ax /= L
    a = np.cross(ax, [0.31, 0.2, 0.93])
    a /= np.linalg.norm(a)
    b = np.cross(ax, a)
    turn = rng.random() * 6.28
    lean = rng.uniform(-0.12, 0.12, 2)
    V, T = [], []
    for t, k in ((0.0, 0.86), (0.58 + 0.1 * rng.random(), 1.0)):
        for i in range(sides):
            q = turn + 6.2832 * i / sides + rng.uniform(-0.12, 0.12)
            rr = r * k * rng.uniform(0.86, 1.1)
            tt = t + (0.10 * np.cos(q - turn) if t > 0 else 0)
            V.append(root + ax * L * tt + (a * np.cos(q) + b * np.sin(q)) * rr)
            T.append(t)
    V.append(tip + (a * lean[0] + b * lean[1]) * r)
    T.append(1.0)
    F = []
    for i in range(sides):
        j = (i + 1) % sides
        F += [(i, j, sides + j), (i, sides + j, sides + i), (sides + i, sides + j, 2 * sides)]
    v, f = np.array(V), np.array(F)
    # Hard edges: every face its own points.
    v2, t2, f2 = v[f].reshape(-1, 3), np.array(T)[f].reshape(-1), np.arange(len(f) * 3).reshape(-1, 3)
    n = np.cross(v2[1::3] - v2[0::3], v2[2::3] - v2[0::3])
    if (n * (v2.reshape(-1, 3, 3).mean(1) - (root + tip) / 2)).sum() < 0:
        f2 = f2[:, ::-1]
    return v2, f2, t2


def crystal_colour(t, tone, spark):
    """Dark at the root, violet in the body, pale at the point."""
    c = np.where(t[:, None] < 0.5, np.array([0.13, 0.055, 0.22]) + (np.array([0.36, 0.17, 0.60]) - np.array([0.13, 0.055, 0.22])) * (t[:, None] * 2),
                 np.array([0.36, 0.17, 0.60]) + (np.array([0.74, 0.58, 0.92]) - np.array([0.36, 0.17, 0.60])) * (np.clip(t[:, None] - 0.5, 0, 1) * 2) ** 1.4)
    return np.clip(c * (0.78 + 0.45 * tone[:, None]) + spark[:, None] * 0.18, 0, 1)


# ---------------------------------------------------------------- building

def build(name, sp):
    t0 = time.time()
    size = sp["tex"] // (2 if DRAFT else 1)
    if DRAFT:
        sp = dict(sp, voxel=sp["voxel"] * 1.35)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    ph = Photos(sp)
    md, field = sculpt.sculpt(sp, ph.side_mask, ph.front_mask)
    v, f, pieces = sculpt.mesh_from(md, field, 10 ** 8)
    assert pieces == 1, "%s came out in %d pieces" % (name, pieces)
    v = smooth(v, f, 3)
    v, f = subdivide(v, f)          # (points half a photo pixel apart: finer shows nothing more)
    v = smooth(v, f, 2)
    n = sculpt.normals(v, f)
    h = sp["height"]
    print("%s: %d points to carve, %.0f s" % (name, len(v), time.time() - t0), flush=True)

    # Carve it with the photo's light and dark: fine grain, and the big forms (roots, stones, ribs).
    lum = lambda im: im @ np.array([0.299, 0.587, 0.114])
    fine_, big_ = {}, {}
    for k, im in ph.ext.items():
        g = lum(im)
        g = g * (1 - ph.gold[k]) + 0.12 * ph.gold[k]          # (light lives in the cracks: deep, not raised)
        g = np.where(violet(im) > 0, np.minimum(g, 0.32), g)
        fine_[k] = ndimage.gaussian_filter(g, 0.8) - ndimage.gaussian_filter(g, 4.0)
        big_[k] = ndimage.gaussian_filter(g, 1.8) - ndimage.gaussian_filter(g, 13.0)
    seen = visible(v, f, v, h)
    r = ph.sample(md, v, n, seen, lambda k: np.dstack([fine_[k], big_[k]]))
    ant = np.max([ndimage.map_coordinates(q, ((v - md.lo) / md.vox).T, order=1, mode="nearest") for k, q in md.parts.items() if k.startswith("Horn")], 0)
    ant = step(-0.004 * h, 0.004 * h, ant - ndimage.map_coordinates(md.parts["Body"], ((v - md.lo) / md.vox).T, order=1, mode="nearest"))
    d = np.clip(r[:, 0], -0.14, 0.14) * sp["relief"][0] * h + np.clip(r[:, 1], -0.2, 0.2) * sp["relief"][1] * h * (1 - 0.75 * ant)
    d += fbm(v / h * 2.4, 40, 3, 3) * 0.0006 * h
    v2 = v + n * d[:, None]

    import pyfqmr
    sm = pyfqmr.Simplify()
    sm.setMesh(v2, f)
    sm.simplify_mesh(target_count=sp["tris"], aggressiveness=4, preserve_border=True, verbose=False)
    lv, lf, _ = sm.getMesh()
    lv, lf = np.asarray(lv, float), np.asarray(lf, np.int64)
    parts = [(lv, lf)]
    rng = np.random.default_rng(5)
    sh = []
    for a, b, rr in sp.get("shards", ()):
        sh.append(crystal(md.at(*a), md.at(*b), rr * md.s, rng))
    if sh:
        off = np.cumsum([0] + [len(q[0]) for q in sh])
        parts.append((np.concatenate([q[0] for q in sh]), np.concatenate([q[1] + o for q, o in zip(sh, off)])))
        sh_t = np.concatenate([q[2] for q in sh])
        sh_id = np.concatenate([np.full(len(q[0]), i) for i, q in enumerate(sh)])
    maps = unwrap(parts, size)
    vm, lf2, uv = maps[0]
    lv2, nn = lv[vm], sculpt.normals(lv, lf)[vm]

    # The carving, as Blender sees it: its normals and the shade in its hollows.
    hi = to_blender("high", v2, f, {"Col": np.ones((len(v2), 3)), "Glow": np.zeros((len(v2), 3))})
    shade, nrm, _ = bake(hi, lv2, lf2, uv, size, ao=0.05 * h, cage=0.012 * h, glow_size=64)
    bpy.data.objects.remove(hi)
    print("%s: %d triangles, carved and baked, %.0f s" % (name, len(lf2), time.time() - t0), flush=True)

    # Paint.
    tid, bary = raster.uvfill(uv, lf2, size)
    has = tid >= 0
    t, b = tid[has], bary[has]
    P = np.einsum("nk,nkj->nj", b, lv2[lf2[t]])
    N = np.einsum("nk,nkj->nj", b, nn[lf2[t]])
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    seen = visible(lv2, lf2, P, h)
    lamp = {k: np.dstack([im, ph.gold[k], violet(im) * step(0.34, 0.80, im.max(2)) ** 1.3, (ph.scar if k == "left" and ph.other is not None else np.zeros(im.shape[:2]))]) for k, im in ph.ext.items()}
    q = ph.sample(md, P, N, seen, lambda k: lamp[k])
    col, gold, viol, scar = q[:, :3], q[:, 3], q[:, 4], q[:, 5]
    ao = shade[has][:, 0]
    col = np.clip(col * sp.get("bright", 1.0), 0, 1) * (0.62 + 0.38 * np.clip(ao * 1.25, 0, 1))[:, None]
    wake = np.where(gold > 0.15, 0.15, 0.35 + 0.65 * noise(P / h, 7, 11))
    if ph.other is not None:
        # The Hart: more joints than the picture's can wake, and black glass where crystals grew.
        crack = step(0.05, 0.20, -np.dot(ph.sample(md, P, N, seen, lambda k: fine_[k][..., None] * 1.6), [1.0])) * (1 - step(0.02, 0.10, col[:, 1] - col[:, 2] - 0.06))
        gold = np.maximum(gold, crack * 0.8)
        warp = P / h + 0.012 * np.stack([fbm(P / h, 30, 60 + i, 2) for i in range(3)], 1)
        line = lambda fr, sd, w: 1 - step(w * 0.3, w, np.abs(fbm(warp, fr, sd, 2)))
        viol = np.clip(np.maximum(line(20, 64, 0.045) * step(0.10, 0.5, scar), line(44, 67, 0.07) * step(0.55, 0.95, scar) * 0.8), 0, 1)
        dark = np.array([0.10, 0.075, 0.13]) * (0.7 + 0.7 * noise(P / h, 60, 66))[:, None]
        k = step(0.25, 0.9, scar)[:, None] * 0.85
        col = col * (1 - k) + dark * k
        gold *= 1 - step(0.05, 0.4, scar)
    img, glo = np.zeros((size, size, 3), np.float32), np.zeros((size, size, 3), np.float32)
    gold = gold ** 1.7
    if sp.get("bad"):          # (Last, of the two stone lions: what was gold in his cracks is violet, with a stain round it)
        stain = np.clip(ndimage.map_coordinates(np.zeros((2, 2)), [[0], [0]])[0] + gold * 2.2, 0, 1)
        more = 1 - step(0.008, 0.030, np.abs(fbm(P / h + 0.012 * np.stack([fbm(P / h, 30, 60 + i, 2) for i in range(3)], 1), 13, 64, 2)))
        more = more * step(0.58, 0.72, noise(P / h, 5, 31))
        viol, gold = np.clip(np.maximum(gold, more * 0.85), 0, 1), gold * 0
        col = col * (1 - 0.55 * np.clip(np.maximum(stain, more * 0.8), 0, 1))[:, None] * np.array([0.97, 0.93, 1.03])
    img[has], glo[has] = col, np.stack([gold, viol, wake], 1)
    nrm = np.where(has[..., None], nrm, [0.5, 0.5, 1.0])
    v_all, n_all, uv_all, f_all = [lv2], [nn], [uv], [lf2]
    bones, j, w = sculpt.rig(md, lv2)
    J, W = [j], [w]
    if sh:
        vm2, sf, suv = maps[1]
        sv = parts[1][0][vm2]
        fn = np.cross(sv[sf[:, 1]] - sv[sf[:, 0]], sv[sf[:, 2]] - sv[sf[:, 0]])
        fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-9)
        sn = np.zeros_like(sv)
        sn[sf.ravel()] = np.repeat(fn, 3, 0)
        tid2, bary2 = raster.uvfill(suv, sf, size)
        on = (tid2 >= 0) & ~has
        tt = np.einsum("nk,nk->n", bary2[on], sh_t[vm2][sf[tid2[on]]])
        pp = np.einsum("nk,nkj->nj", bary2[on], sv[sf[tid2[on]]])
        tone = np.random.default_rng(2).random(len(sf))[tid2[on]]
        img[on] = crystal_colour(tt, tone, step(0.75, 0.95, noise(pp / h, 160, 70)))
        glo[on] = np.stack([np.zeros(on.sum()), 0.04 + 0.30 * tt ** 2, np.zeros(on.sum())], 1)
        has = has | on
        # Each crystal rides on the bones under its root.
        from scipy.spatial import cKDTree
        roots = np.array([md.at(*a) for a, _, _ in sp["shards"]])
        near = cKDTree(lv2).query(roots)[1]
        own = sh_id[vm2]
        J.append(j[near[own]])
        W.append(w[near[own]])
        v_all.append(sv)
        n_all.append(sn)
        uv_all.append(suv)
        f_all.append(sf + len(lv2))
    _, idx = ndimage.distance_transform_edt(~has, return_indices=True)       # bleed past the islands for mipmaps
    img, glo = np.clip(img[idx[0], idx[1]], 0, 1), np.clip(glo[idx[0], idx[1]], 0, 1)
    nrm = nrm[idx[0], idx[1]] if not sh else nrm
    va, na, ua, fa = np.concatenate(v_all), np.concatenate(n_all), np.concatenate(uv_all), np.concatenate(f_all)
    k = sp["total"] / h
    out = "/tmp/%s_draft.glb" % name if DRAFT else os.path.join(OUT, name + ".glb")
    bones = [(a, b_, np.asarray(c) * k) for a, b_, c in bones]
    own = None
    if "wounds" in sp:
        at = np.array([md.at(x, y, 45) for x, y in sp["wounds"]])
        q = np.linalg.norm(va[:, None] - at[None], axis=2)
        own = np.exp(-(q - q.min(1, keepdims=True)) / (0.03 * h))
        own /= own.sum(1, keepdims=True)
    rig.write_glb(out, name, va * k, na, ua, fa, np.concatenate(J), np.concatenate(W), bones, img, normal_img=nrm, jpeg_quality=91, color=own)
    g = cv2.resize(glo, (size // 2, size // 2), interpolation=cv2.INTER_AREA)
    cv2.imwrite(out.replace(".glb", "_glow.png"), (g[..., ::-1] * 255).astype(np.uint8))
    print("%s: %.2f m tall, %.2f m long, %d triangles, %d bones, %.0f s" % (name, np.ptp(va[:, 1]) * k, np.ptp(va[:, 2]) * k, len(fa), len(bones), time.time() - t0), flush=True)
    np.savez_compressed("/tmp/%s.npz" % name, v=va, f=fa, uv=ua, img=img, nrm=nrm, glo=glo)
    lit = glo.copy()
    lit[..., 0] *= 1 - step(0.2, 0.3, glo[..., 2])
    picture("/tmp/%s.jpg" % name, va, fa, ua, img, nrm, lit, views=((-48, 3), (-90, 2), (52, 5)), samples=10 if DRAFT else 20, dist=1.62, strength=1.6)


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for nm, spec in (("StoneHart", HART), ("BlightedStag", STAG)):
        if not want or nm in want:
            build(nm, spec)
