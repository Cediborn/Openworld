#!/usr/bin/env python3
"""Turns the Blender renders into NAMAROTH's textures, app icons and banner.

    python tools/brand/render_logo.py build/brand      # Blender module (bpy)
    python tools/brand/render_keyart.py build/brand    # Blender module (bpy)
    python tools/brand/render_buttons.py build/brand   # Blender module (bpy)
    python3 tools/brand/make_brand.py build/brand      # numpy, opencv, cairocffi, shapely, OpenEXR

Writes game/assets/ui/brand/, the app icons in game/ and docs/brand/. The rules
for using them are in design/art/namaroth-identity.md.
"""
import math
import os
import sys

import cairocffi as cairo
import cv2
import numpy as np

import shapes

SRC = os.path.abspath(sys.argv[1])
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
BRAND = os.path.join(ROOT, "game", "assets", "ui", "brand")
TOUCH = os.path.join(ROOT, "game", "assets", "ui", "touch")
ICONS = os.path.join(ROOT, "game", "icons")
DOCS = os.path.join(ROOT, "docs", "brand")

BASALT = (13, 20, 23)          # rgb
BASALT_LIFT = (34, 52, 57)
BONE = (222, 211, 188)
EMBER = (1.0, 0.40, 0.05)      # the light's edge, its body and its core
AMBER = (1.0, 0.60, 0.14)
CORE = (1.0, 0.83, 0.42)


# ---------- Helpers (float RGBA, straight alpha, RGB order) ----------

def load(name):
    a = cv2.imread(os.path.join(SRC, name + ".png"), cv2.IMREAD_UNCHANGED)
    return cv2.cvtColor(a, cv2.COLOR_BGRA2RGBA).astype(np.float32) / 255.0


def save(path, a):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    u = (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    u = cv2.cvtColor(u, cv2.COLOR_RGBA2BGRA if u.shape[2] == 4 else cv2.COLOR_RGB2BGR)
    cv2.imwrite(path, u, [cv2.IMWRITE_JPEG_QUALITY, 92] if path.endswith(".jpg") else [])


def resize(a, w, h):
    """Alpha-correct resize (no dark fringes)."""
    if a.shape[2] == 3:
        return cv2.resize(a, (w, h), interpolation=cv2.INTER_AREA)
    p = a.copy()
    p[..., :3] *= p[..., 3:]
    p = cv2.resize(p, (w, h), interpolation=cv2.INTER_AREA)
    p[..., :3] /= np.maximum(p[..., 3:], 1e-4)
    return p


def over(top, under):
    a = top[..., 3:]
    if under.shape[2] == 3:
        return top[..., :3] * a + under * (1 - a)
    oa = a + under[..., 3:] * (1 - a)
    rgb = (top[..., :3] * a + under[..., :3] * under[..., 3:] * (1 - a)) / np.maximum(oa, 1e-4)
    return np.concatenate([rgb, oa], -1)


def mask(geoms, w, h, s, cx, cy):
    """Antialiased coverage of polygons, s pixels to the unit, centred at (cx, cy)."""
    surf = cairo.ImageSurface(cairo.FORMAT_A8, w, h)
    c = cairo.Context(surf)
    c.set_fill_rule(cairo.FILL_RULE_EVEN_ODD)
    for g in geoms:
        for p in (g.geoms if hasattr(g, "geoms") else [g]):
            for ring in [p.exterior, *p.interiors]:
                pts = [(cx + x * s, cy - y * s) for x, y in ring.coords]
                c.move_to(*pts[0])
                for q in pts[1:]:
                    c.line_to(*q)
                c.close_path()
            c.fill()
    surf.flush()
    return np.frombuffer(surf.get_data(), np.uint8).reshape(h, surf.get_stride())[:, :w].astype(np.float32) / 255.0


def blur(a, sigma):
    """Wide blurs at quarter size."""
    if sigma < 6:
        return cv2.GaussianBlur(a, (0, 0), sigma)
    h, w = a.shape[:2]
    q = cv2.resize(a, (max(1, w // 4), max(1, h // 4)), interpolation=cv2.INTER_AREA)
    return cv2.resize(cv2.GaussianBlur(q, (0, 0), sigma / 4), (w, h), interpolation=cv2.INTER_CUBIC)


def light(w, h, s, cx, cy, halo=1.0):
    """The light in the cracks: white-hot in the middle, ember at the edges, with a halo."""
    body = mask([shapes.body().buffer(-1.0, join_style=2)], w, h, s, cx, cy)   # runs on under the stones' rough edges
    heart = mask([shapes.heart(1.6)], w, h, s, cx, cy)
    gap = mask([shapes.light()], w, h, s, cx, cy)
    hot = np.clip(blur(gap, 1.3 * s) * 1.9, 0, 1)[..., None]
    rgb = np.float32(EMBER) * (1 - hot) + np.float32(AMBER) * hot
    k = np.clip((hot - 0.62) / 0.38, 0, 1) ** 1.8
    rgb = rgb * (1 - k) + np.float32(CORE) * k
    solid = np.concatenate([rgb, body[..., None]], -1)
    g = np.clip(blur(gap, 5 * s) * 0.75 + blur(gap + heart * 0.5, 15 * s) * 1.1, 0, 1) * halo
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    g = g * np.clip(np.minimum.reduce([xx, yy, w - 1 - xx, h - 1 - yy]) / (6 * s), 0, 1) ** 0.7   # never a hard edge
    glow = np.concatenate([np.broadcast_to(np.float32(EMBER), rgb.shape), g[..., None]], -1)
    return solid, glow


def grade(a, lift=1.0):
    """The renders, a little brighter and crisper, paler towards the top as if the sky caught them."""
    out = a.copy()
    h = a.shape[0]
    top = np.linspace(1.14, 0.88, h, dtype=np.float32)[:, None, None]
    c = np.clip(a[..., :3] * 1.10 * lift * top, 0, 2)
    out[..., :3] = np.clip(c + (c - 0.40) * 0.22, 0, 1)
    out[..., 3] = np.clip((a[..., 3] - 0.04) / 0.92, 0, 1)
    return out


# ---------- The mark ----------

PX = 1024
S = PX / 160.0                  # render_logo.MARK_VIEW


def marks():
    cold, lit = grade(load("cold"), 0.92), grade(load("mark"), 1.04)
    out = 640
    for i, g in enumerate(shapes.mark()):
        m = mask([g.buffer(shapes.GAP * 0.48, join_style=2)], PX, PX, S, PX / 2, PX / 2)
        st = cold.copy()
        st[..., 3] *= m
        save(os.path.join(BRAND, "stone_%d.png" % i), resize(st, out, out))
    solid, glow = light(PX, PX, S, PX / 2, PX / 2)
    bound = over(lit, solid)
    save(os.path.join(BRAND, "mark.png"), resize(bound, out, out))
    save(os.path.join(BRAND, "mark_glow.png"), resize(glow, out // 2, out // 2))
    # The engine's own splash, before the loading screen can draw: the hollows the stones belong in.
    m = mask(shapes.mark(), 380, 380, 380 / 160.0, 190, 190) * 0.42
    splash = np.zeros((680, 380, 4), np.float32)     # taller than the mark: centred, it sits where the loading screen's does
    splash[:380, :, 3] = m
    save(os.path.join(BRAND, "boot_splash.png"), splash)
    return bound, glow


def words():
    w = grade(load("word"), 1.04)
    h, wd = w.shape[:2]
    s = wd / 800.0               # render_logo.WORD_VIEW
    x1 = max(g.bounds[2] for _, gs in shapes.word() for g in gs)
    nx = wd / 2 - (x1 - 54.0) / 2 * s
    solid, glow = light(wd, h, s, nx, h / 2, 0.8)
    full = over(w, solid)
    save(os.path.join(BRAND, "wordmark.png"), resize(full, 1600, 320))
    save(os.path.join(BRAND, "wordmark_glow.png"), resize(glow, 800, 160))
    return full, glow


# ---------- App icons ----------

def basalt(n, seed=3):
    """Dark stone with the light's warmth in its middle."""
    rng = np.random.default_rng(seed)
    tex = sum(cv2.resize(rng.random((k, k), np.float32), (n, n), interpolation=cv2.INTER_CUBIC) * a
              for k, a in ((5, 0.5), (14, 0.3), (60, 0.16), (220, 0.14)))
    tex = (tex - tex.mean()) / tex.std()
    gy, gx = np.gradient(cv2.GaussianBlur(tex, (0, 0), n / 512))
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n - 0.5
    r = np.sqrt(xx ** 2 + yy ** 2)
    k = np.clip(1.0 - r * 1.35, 0, 1) ** 1.3
    c = np.float32(BASALT) / 255 * (1 - k[..., None]) + np.float32(BASALT_LIFT) / 255 * k[..., None]
    c = c * (1 + tex[..., None] * 0.07) + ((gx + gy) * n / 512 * -0.05)[..., None]
    return np.clip(c + np.exp(-(r / 0.30) ** 2)[..., None] * np.float32(EMBER) * 0.085, 0, 1)


def icon_layer(bound, glow, n, size):
    """The mark (with its halo) centred on an n-pixel square, `size` of it tall."""
    k = int(n * size * 160.0 / (2 * shapes.TALL))
    both = over(bound, glow)
    m = resize(both, k, k)
    out = np.zeros((n, n, 4), np.float32)
    o = (n - k) // 2
    a, b = max(0, -o), max(0, o)
    t = min(n, k)
    out[b:b + t, b:b + t] = m[a:a + t, a:a + t]
    return out


def rounded(n, r):
    surf = cairo.ImageSurface(cairo.FORMAT_A8, n, n)
    c = cairo.Context(surf)
    for x, y, a in ((n - r, r, -90), (n - r, n - r, 0), (r, n - r, 90), (r, r, 180)):
        c.arc(x, y, r, math.radians(a), math.radians(a + 90))
    c.close_path()
    c.fill()
    surf.flush()
    return np.frombuffer(surf.get_data(), np.uint8).reshape(n, surf.get_stride())[:, :n].astype(np.float32) / 255.0


def small_icon(n):
    """Under 64 pixels the carved stone turns to mud: flat stones, wide cracks, the same light."""
    q = 8
    s = n * q * 0.86 / (2 * shapes.TALL)
    c = n * q / 2
    img = resize(basalt(256), n * q, n * q)
    body = mask([shapes.body()], n * q, n * q, s, c, c)
    img = img * (1 - body[..., None]) + np.float32((1.0, 0.56, 0.10)) * body[..., None]
    thin = 0.5 if n >= 32 else 1.1
    st = mask([g.buffer(-thin, join_style=2) for g in shapes.mark()], n * q, n * q, s, c, c)
    img = img * (1 - st[..., None]) + np.float32(BONE) / 255 * st[..., None]
    a = rounded(n * q, n * q * 0.2)
    return resize(np.concatenate([img, a[..., None]], -1), n, n)


def icons(bound, glow):
    n = 1024
    bg = basalt(n)
    tile = over(icon_layer(bound, glow, n, 0.74), bg)
    sq = np.concatenate([tile, rounded(n, n * 0.2)[..., None]], -1)
    save(os.path.join(ROOT, "game", "icon.png"), resize(sq, 256, 256))
    save(os.path.join(DOCS, "icon.png"), resize(sq, 512, 512))
    # Android: the launcher cuts its own shape out of two 108 dp layers; only the middle 66 dp always shows.
    save(os.path.join(ICONS, "android_main_192.png"), resize(sq, 192, 192))
    save(os.path.join(ICONS, "android_foreground_432.png"), resize(icon_layer(bound, glow, n, 0.50), 432, 432))
    save(os.path.join(ICONS, "android_background_432.png"), resize(bg, 432, 432))
    m = mask(shapes.mark(), 432, 432, 432 * 0.50 / (2 * shapes.TALL), 216, 216)
    save(os.path.join(ICONS, "android_monochrome_432.png"), np.dstack([np.ones((432, 432, 3), np.float32), m]))
    write_ico(os.path.join(ICONS, "namaroth.ico"),
              [(k, small_icon(k) if k < 64 else resize(sq, k, k)) for k in (16, 24, 32, 48, 64, 128, 256)])


def write_ico(path, images):
    import struct
    blobs = []
    for n, a in images:
        u = cv2.cvtColor((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8), cv2.COLOR_RGBA2BGRA)
        blobs.append((n, cv2.imencode(".png", u)[1].tobytes()))
    off = 6 + 16 * len(blobs)
    head, data = struct.pack("<HHH", 0, 1, len(blobs)), b""
    for n, b in blobs:
        head += struct.pack("<BBBBHHII", n % 256, n % 256, 0, 0, 1, 32, len(b), off + len(data))
        data += b
    with open(path, "wb") as f:
        f.write(head + data)


# ---------- Touch buttons ----------

def buttons():
    """render_buttons.py's rims round a see-through basalt face, plain and lit."""
    n = 512
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n - 0.5
    r = np.sqrt(xx ** 2 + yy ** 2) / 0.46
    a = np.arctan2(yy, xx)
    k = np.cos((a % (math.pi / 4)) - math.pi / 8)           # distance to the eight straight sides
    inside = np.clip((0.83 - r * k / math.cos(math.pi / 8) * 0.924) * 60, 0, 1)
    for name in ("rim_dark", "rim_dark_lit", "rim_pale", "rim_pale_lit"):
        lit = name.endswith("_lit")
        face = np.float32(BASALT) / 255 * (1.0 + 0.8 * (0.5 - yy[..., None]) * 0.5)
        alpha = 0.58 * inside
        if lit:
            g = np.clip(r * 1.15, 0, 1)[..., None] ** 2.2
            face = face * (1 - g * 0.85) + np.float32(EMBER) * g * 0.85
            alpha = 0.74 * inside
        top = grade(load(name), 1.15 if "dark" in name else 0.95)
        img = over(top, np.concatenate([face, alpha[..., None]], -1).astype(np.float32))
        sh = blur(img[..., 3], 12)                           # a soft dark edge, so it reads on snow and sky
        out = over(img, np.concatenate([np.zeros((n, n, 3), np.float32), (sh * 0.45)[..., None]], -1))
        save(os.path.join(TOUCH, name.replace("rim", "button") + ".png"), resize(out, 256, 256))


# ---------- Key art ----------

def keyart():
    """The Five Stones: the render, with a night sky, mist between the stones and the light's glow."""
    import OpenEXR
    img = cv2.cvtColor(cv2.imread(os.path.join(SRC, "keyart.png")), cv2.COLOR_BGR2RGB).astype(np.float32) / 255
    z = next(p for p in OpenEXR.File(os.path.join(SRC, "keyart.exr")).parts if p.header.get("name", "").endswith("Depth")).channels["ViewLayer.Depth.Z"].pixels.astype(np.float32)
    h, w = z.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    v, u = yy / h, xx / w
    sky = (z > 2000).astype(np.float32)
    rng = np.random.default_rng(21)

    def cloud(seed, ks, sx=1.0):
        r = np.random.default_rng(seed)
        t = sum(cv2.resize(r.random((max(2, int(k * 0.56)), max(2, int(k * sx))), np.float32), (w, h), interpolation=cv2.INTER_CUBIC) * a for k, a in ks)
        return (t - t.min()) / (t.max() - t.min())

    # Sky: deep at the top, a cold green-gold last light on the horizon, thin cloud, stars.
    t = np.clip(v / 0.66, 0, 1)[..., None]
    col = np.float32((0.016, 0.038, 0.058)) * (1 - t) ** 1.2 + np.float32((0.125, 0.225, 0.235)) * t ** 2.1
    col += np.float32((0.34, 0.23, 0.11)) * np.exp(-((v - 0.70) / 0.13) ** 2)[..., None] * np.exp(-((u - 0.5) / 0.34) ** 2)[..., None] * 0.62
    cl = np.clip(cloud(5, ((6, 0.5), (15, 0.3), (44, 0.16), (130, 0.08)), 0.5) * 1.9 - 0.75, 0, 1)
    col += np.float32((0.055, 0.085, 0.092)) * (cl * (0.3 + 0.9 * v))[..., None]
    stars = np.zeros((h, w), np.float32)
    for _ in range(1500):
        stars[int(h * 0.66 * rng.random() ** 1.3), int(rng.random() * w)] = rng.random() ** 5 * 1.1 + 0.10
    stars = cv2.GaussianBlur(stars, (0, 0), 0.62) * 2.4
    col += (stars * (1 - cl) * np.clip(1.05 - v * 1.6, 0, 1))[..., None] * np.float32((0.86, 0.94, 1.0))
    soft = cv2.GaussianBlur(sky, (0, 0), 0.7)[..., None]
    img = img * 1.12 * (1 - soft) + col * soft

    # Mist: thickens with distance and lies low; lit by the light where it is near it.
    hx, hy = w * 0.5, h * 0.633                                   # the light's place in the picture
    d = np.where(sky > 0, 900.0, np.minimum(z, 900.0))
    n1 = cloud(9, ((5, 0.5), (12, 0.35), (36, 0.15)), 0.35)
    low = np.clip(1.25 - np.abs(v - 0.70) / 0.30, 0, 1)
    mist = (1 - np.exp(-d / 330.0)) * (0.35 + 0.65 * low) * (1 - sky)
    mist = np.clip(mist + np.exp(-((v - 0.715) / 0.052) ** 2) * np.clip((d - 24) / 34, 0, 1) * (0.18 + 0.75 * n1), 0, 0.93)
    near = np.exp(-(((xx - hx) / (w * 0.20)) ** 2 + ((yy - hy) / (h * 0.21)) ** 2))[..., None]
    fog = np.float32((0.120, 0.200, 0.210)) * (1 - near * 0.75) + np.float32((0.46, 0.25, 0.09)) * near * 0.80
    img = img * (1 - mist[..., None]) + fog * mist[..., None]

    img += np.float32((0.20, 0.10, 0.03)) * near * soft * 0.9

    # The light itself.
    r = np.sqrt((xx - hx) ** 2 + ((yy - hy) * 1.0) ** 2) / h
    img += (np.exp(-(r / 0.050) ** 1.4) * 0.55 + np.exp(-(r / 0.17) ** 1.15) * 0.30)[..., None] * np.float32(EMBER)
    hot = np.clip(img - 0.82, 0, 1)
    img += blur(hot, 9) * 0.9
    # Embers going up.
    e = np.zeros((h, w), np.float32)
    for _ in range(90):
        a = rng.random() ** 0.7
        x, y = hx + rng.normal() * w * (0.012 + 0.085 * a), hy - a * h * 0.50
        if 0 <= int(x) < w and 0 <= int(y) < h:
            cv2.circle(e, (int(x), int(y)), 1 if rng.random() < 0.8 else 2, float(0.25 + 0.75 * rng.random() * (1 - a * 0.7)), -1, cv2.LINE_AA)
    img += (cv2.GaussianBlur(e, (0, 0), 0.8) + blur(e, 7) * 1.6)[..., None] * np.float32(AMBER)
    # Edges fall away, so text and the mark read over it.
    vig = 1 - np.clip(((u - 0.5) / 0.62) ** 2 * 0.62 + ((v - 0.52) / 0.66) ** 2 * 0.42, 0, 0.85)
    img = np.clip(img * vig[..., None], 0, 1)
    img = np.clip(img + (rng.random((h, w, 1), np.float32) - 0.5) / 160, 0, 1)   # no banding in the dark sky
    save(os.path.join(BRAND, "five_stones.jpg"), img)
    return img


def banner(art, word, glow):
    """README and store banner, 1280 x 640."""
    b = resize(art, 1280, 720)[40:680]
    k = np.linspace(1, 0, 640, dtype=np.float32)[:, None, None]
    b = b * (1 - 0.35 * k)
    w = resize(over(word, glow), 940, 188)
    y, x = 92, 170
    b[y:y + 188, x:x + 940] = over(w, b[y:y + 188, x:x + 940])
    save(os.path.join(DOCS, "banner.jpg"), b)


if __name__ == "__main__":
    bound, glow = marks()
    word, wglow = words()
    icons(bound, glow)
    buttons()
    with open(os.path.join(DOCS, "mark.svg"), "w") as f:
        f.write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 160"><path fill="#ffb648" d="%s"/><path fill="#ded3bc" fill-rule="evenodd" d="%s"/></svg>\n'
                % (shapes.svg_path(shapes.light(), 1, 80, 80), "".join(shapes.svg_path(g, 1, 80, 80) for g in shapes.mark())))
    if os.path.exists(os.path.join(SRC, "keyart.exr")):
        banner(keyart(), word, wglow)
    print("NAMAROTH brand assets written")
