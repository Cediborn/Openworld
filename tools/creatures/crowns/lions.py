"""First and Last, the two stone lions at the gate above Tsukimi (act 2), from the user's own sheet (First Lion.jpg):

  StoneLionFirst   its mouth open, to say the first word. Gold in its cracks.
  StoneLionLast    its mouth shut, to keep the last one: the same sheet with the jaw closed. Violet in its
                   cracks: the blight is in him.

Built like the Stone Hart (stags.py): the outline blown up to the measured widths, legs through their joints, the photo's
own light and dark carved in, colours from the photos.

Run (Blender's Python module):  python lions.py [StoneLionFirst StoneLionLast] [--draft]
Writes game/assets/creatures/<Name>.glb and <Name>_glow.png. Author: Claude (NAMAROTH).
"""
import sys

import stags
from carve import cut, np, sculpt
from stags import cv2, drawn
from PIL import Image
from scipy import ndimage
from scipy.interpolate import RBFInterpolator

SHEET = "First Lion"
LION = dict(
    sheet=SHEET, bright=1.12, total=2.75, height=2.5, ground=571, crown=219, span=(506, 814), mid=655, half=92, voxel=0.0125, tris=13000, tex=1024, melt=0.011, open=2,
    cut=[(560, 428), (580, 446), (603, 456), (640, 459), (670, 460), (700, 453), (718, 461), (745, 470), (776, 463), (793, 442), (792, 405), (786, 392), (770, 360), (746, 350), (735, 346)],
    wide=[(514, 280, 17), (526, 272, 27), (540, 262, 39), (555, 248, 46), (585, 262, 57), (612, 292, 63), (645, 285, 58), (537, 334, 24), (556, 338, 34), (585, 345, 62), (560, 390, 66), (600, 400, 76), (640, 400, 78), (690, 400, 66), (742, 400, 71), (776, 402, 52)],
    fin=dict(shape=[(728, 240), (818, 240), (818, 398), (787, 396), (771, 364), (746, 352), (728, 344)], wide=15),
    F=dict(pts=[(618, 412, 45), (625, 468, 28), (618, 500, 24), (616, 528, 21.5), (606, 550, 22), (584, 560, 15)], side=(48, 55), joints=(0, 1, 3, 4), foot=1.30),
    H=dict(pts=[(752, 405, 50), (741, 462, 34), (767, 491, 24), (783, 508, 18), (776, 530, 18), (768, 551, 20), (744, 560, 15)], side=(44, 50), joints=(0, 1, 3, 5), foot=1.25),
    heads=[dict(pts=[(596, 243, 42, 14), (590, 238, 58, 12), (586, 233, 69, 4)], flat=(1.25, 1, 0.55))],
    bones=dict(hips=(752, 400), chest=(628, 402), neck=(622, 335), head=(588, 290), nose=(512, 278)),
    front=dict(mid=134.5, rows=[(219, 217), (270, 272), (346, 348), (456, 462), (571, 573)]),
    back=dict(mid=1219, rows=[(219, 220), (346, 346), (456, 462), (571, 572)], trust=0.7),
    relief=(0.013, 0.030),
    # gold in the cracks, marked by hand (the rope is as yellow as they are): on the side view, the front, the back
    light=[(2.0, (640, 408), (660, 398), (672, 393), (686, 390), (690, 380), (701, 373)), (1.1, (686, 392), (690, 403), (697, 412)), (1.2, (691, 372), (688, 360), (682, 357)), (1.2, (700, 374), (712, 374), (723, 361)),
           (2.0, (587, 437), (597, 430), (601, 418)), (1.0, (601, 418), (612, 404), (636, 386)), (2.2, (735, 445), (748, 433), (755, 418), (757, 408), (770, 401), (781, 392)), (1.1, (757, 408), (749, 409)), (1.4, (603, 501), (615, 487), (625, 470), (634, 461)),
           (1.2, (735, 445), (729, 460), (733, 470))],
    light_front=[(1.4, (90, 500), (94, 511)), (1.0, (62, 478), (74, 497), (90, 500)), (1.9, (186, 440), (196, 433), (202, 424)), (1.7, (172, 514), (183, 503), (200, 497)), (1.1, (145, 420), (153, 412)), (1.0, (112, 410), (122, 424), (134, 418))],
)
# Where the jaw goes when it shuts: (where it is, where it comes to), side view and front view.
SHUT = [((530, 319), (521, 301)), ((531, 331), (524, 316)), ((541, 346), (536, 335)), ((552, 347), (549, 339)), ((553, 313), (551, 299)), ((560, 330), (559, 326)), ((545, 316), (538, 299)), ((562, 299), (563, 297)),
        ((508, 275), (508, 275)), ((513, 291), (513, 290)), ((525, 298), (525, 297)), ((545, 295), (546, 294)), ((560, 287), (560, 287)), ((555, 362), (555, 362)), ((570, 330), (570, 330)), ((575, 300), (575, 300)), ((570, 270), (570, 270)), ((545, 370), (545, 370))]
SHUT_FRONT = [((134, 321), (134, 300)), ((134, 333), (134, 316)), ((134, 348), (134, 337)), ((113, 322), (113, 302)), ((155, 322), (155, 302)), ((108, 340), (108, 328)), ((160, 340), (160, 328)), ((98, 318), (99, 304)), ((171, 318), (170, 304)),
              ((134, 297), (134, 296)), ((110, 292), (110, 292)), ((158, 292), (158, 292)), ((90, 300), (90, 300)), ((178, 300), (178, 300)), ((86, 340), (86, 340)), ((182, 340), (182, 340)), ((134, 366), (134, 366)), ((100, 362), (100, 362)), ((168, 362), (168, 362)), ((134, 270), (134, 270))]


def shut(rgb, m, pairs, box):
    """Pulls part of the picture over: what is at the first place of each pair comes to the second."""
    a, b = np.array([p[0] for p in pairs], float), np.array([p[1] for p in pairs], float)
    x0, y0, x1, y1 = box
    edge = np.array([(x, y) for x in np.linspace(x0, x1, 9) for y in (y0, y1)] + [(x, y) for y in np.linspace(y0, y1, 9) for x in (x0, x1)], float)
    a, b = np.concatenate([a, edge]), np.concatenate([b, edge])
    yy, xx = np.mgrid[y0:y1, x0:x1]
    q = RBFInterpolator(b, a, kernel="thin_plate_spline", smoothing=0.5)(np.stack([xx.ravel(), yy.ravel()], 1).astype(float))
    mx, my = q[:, 0].reshape(xx.shape).astype(np.float32), q[:, 1].reshape(xx.shape).astype(np.float32)
    rgb, m = rgb.copy(), m.astype(np.float32)
    rgb[y0:y1, x0:x1] = cv2.remap(rgb, mx, my, cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
    m[y0:y1, x0:x1] = cv2.remap(m, mx, my, cv2.INTER_LINEAR)
    return np.clip(rgb, 0, 1), m > 0.5


class Lion(stags.Photos):
    """The sheet with its gold where it was marked, and the rope out of it."""
    last = False

    def __init__(self, sp):
        super().__init__(sp)
        self.ext = {k: sculpt.extend(a, ndimage.binary_erosion(b, iterations=3)) for k, (a, b) in self.im.items()}      # (no wall in the stone's edge)
        side, front = drawn(self.gold["left"].shape, sp["light"]), drawn(self.gold["left"].shape, sp["light_front"])
        self.gold = {"left": side, "right": side, "front": front, "back": np.zeros_like(side)}


def figure(im):
    """The lions without the wall behind them. The wall is a smooth grey, the floor has their shadows on it: what is close to
    the wall's own colour there, and smooth, is wall."""
    f = im.astype(np.float32)
    h, w = f.shape[:2]
    yy, xx = np.mgrid[:h, :w] / np.array([h, w]).reshape(2, 1, 1) - 0.5
    A = np.stack([np.ones_like(xx), xx, yy, xx * yy, xx ** 2, yy ** 2, yy ** 3, xx ** 2 * yy, xx * yy ** 2, yy ** 4], -1)
    free = np.zeros((h, w), bool)
    free[:200], free[600:], free[:, :25], free[:, -25:], free[215:560, 815:830], free[215:560, 232:240], free[215:540, 1125:1138] = [True] * 7
    wall = np.stack([A.reshape(-1, 10) @ np.linalg.lstsq(A[free], f[..., c][free], rcond=None)[0] for c in range(3)], -1).reshape(h, w, 3)
    d = np.abs(f - wall).max(2)
    g = cv2.cvtColor(im, cv2.COLOR_RGB2GRAY).astype(np.float32)
    rough = cv2.GaussianBlur((g - cv2.GaussianBlur(g, (0, 0), 1.6)) ** 2, (0, 0), 2.0) ** 0.5
    sure = (d > 34) & (rough > 2.2) | (d > 60)
    m = np.full((h, w), cv2.GC_PR_BGD, np.uint8)
    m[(d < 9) & (rough < 2.0)] = cv2.GC_BGD
    m[(d > 20) & (rough > 1.8)] = cv2.GC_PR_FGD
    m[ndimage.binary_erosion(sure, iterations=2)] = cv2.GC_FGD
    m[:205], m[585:] = cv2.GC_BGD, cv2.GC_BGD
    m[528:][rough[528:] < 2.1] = cv2.GC_BGD          # (their shadows on the floor)
    cv2.grabCut(im[..., ::-1].copy(), m, None, np.zeros((1, 65)), np.zeros((1, 65)), 6, cv2.GC_INIT_WITH_MASK)
    m = (m == cv2.GC_FGD) | (m == cv2.GC_PR_FGD)
    m = ndimage.binary_opening(m, iterations=1)
    hole = ndimage.label(~m)
    size = ndimage.sum(~m, hole[0], range(1, hole[1] + 1))
    m |= np.isin(hole[0], [i + 1 for i in range(hole[1]) if size[i] < 60])
    lab, k = ndimage.label(m)
    size = ndimage.sum(m, lab, range(1, k + 1))
    return np.isin(lab, [i + 1 for i in range(k) if size[i] > 3000])


def sheet(last):
    im = np.asarray(Image.open(cut.REF / (SHEET + ".jpg")).convert("RGB"))
    m = figure(im)
    rgb = im.astype(np.float32) / 255
    if last:
        rgb, m = shut(rgb, m, SHUT, (498, 255, 585, 385))
        rgb, m = shut(rgb, m, SHUT_FRONT, (78, 262, 190, 380))
    return rgb, m


def make(name):
    last = name.endswith("Last")
    cut.sheet = lambda _n: sheet(last)
    stags.Photos = Lion
    stags.violet_of = None
    sp = dict(LION)
    if last:          # the light in him has gone bad: drawn as gold, written as violet (Creature's shader has both)
        sp["bad"] = True
    stags.build(name, sp)


if __name__ == "__main__":
    want = [a for a in sys.argv[1:] if not a.startswith("-")]
    for nm in ("StoneLionFirst", "StoneLionLast"):
        if not want or nm in want:
            make(nm)
