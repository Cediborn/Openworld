"""Bigger building parts shared by the fort and the castle: stair wells, walk-in blocks with
floors, rooms, windows and roof terraces, domes, chhatris and battlement rims."""
import math

TAN = math.tan(math.radians(34))


def stair_well(S, x, y, yaw, w, z0, z1, mat, rail_mat=None):
    """Two flights with a half landing. Starts at (x, y) (the foot of flight 1, its left edge on the line),
    runs along yaw, turns, comes back beside it and arrives at z1 on the start line.
    Returns the well's rectangle (axis-aligned bounding box) for the slab above, and its frame."""
    ux, uy = math.cos(yaw), math.sin(yaw)
    sx, sy = -uy, ux                    # flight 2 lies to the left
    half = (z1 - z0) / 2
    run = half / TAN
    land = w
    c1 = (x + sx * w / 2, y + sy * w / 2)
    S.stairs(mat, c1[0], c1[1], yaw, w, z0, z0 + half, run)
    # landing
    lc = (x + ux * (run + land / 2) + sx * (w + 0.1), y + uy * (run + land / 2) + sy * (w + 0.1))
    S.box(mat, (lc[0], lc[1], (z0 + half) / 2 + 0.0), (land, 2 * w + 0.2, z0 + half - 0.0 if z0 + half > 0 else 0.2), yaw, collide=False)
    S.collide((lc[0], lc[1], z0 + half - 0.15), (land, 2 * w + 0.2, 0.3), yaw)
    S.floor(lc[0], lc[1], 2 * w + 0.2, land, z0 + half, yaw)
    # flight 2 starts at the landing, beside flight 1, and runs back
    c2 = (x + ux * run + sx * (w * 1.5 + 0.2), y + uy * run + sy * (w * 1.5 + 0.2))
    S.stairs(mat, c2[0], c2[1], yaw + math.pi, w, z0 + half, z1, run)
    # a spine wall between the flights
    m0 = (x + sx * (w + 0.1), y + sy * (w + 0.1))
    S.seg(rail_mat or mat, m0, (m0[0] + ux * run, m0[1] + uy * run), z0, z0 + half + 1.0, 0.2)
    pts = [(x, y), (x + ux * (run + land), y + uy * (run + land)), (x + ux * (run + land) + sx * (2 * w + 0.2), y + uy * (run + land) + sy * (2 * w + 0.2)), (x + sx * (2 * w + 0.2), y + sy * (2 * w + 0.2))]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    return (min(xs), min(ys), max(xs), max(ys)), pts


def well_rails(S, pts, z, w, mat=None):
    """Rails round a stair well's top at z: all sides except where flight 2 arrives (the start line's left half)."""
    p0, p1, p2, p3 = pts
    mid = ((p0[0] + p3[0]) / 2, (p0[1] + p3[1]) / 2)
    for (a, b) in ((p0, p1), (p1, p2), (p2, p3), (p0, mid)):
        S.rail(a, b, z)
        if mat:
            S.seg(mat, a, b, z, z + 0.95, 0.15, collide=False)


def dome(S, c, z, r, mat, kind="onion", finial="Gold", segs=24, drum=None, drum_mat=None):
    if drum:
        S.lathe(drum_mat or mat, [(r * 1.02, z), (r * 1.02, z + drum)], (c[0], c[1], 0), segs=segs, smooth=False)
        S.lathe(drum_mat or mat, [(r * 1.08, z + drum), (r * 1.1, z + drum + 0.2), (r, z + drum + 0.2)], (c[0], c[1], 0), segs=segs, smooth=False)
        z += drum + 0.2
    if kind == "onion":
        prof = [(r, 0), (r * 1.08, r * 0.3), (r * 1.05, r * 0.6), (r * 0.82, r * 0.98), (r * 0.5, r * 1.3), (r * 0.22, r * 1.5), (r * 0.08, r * 1.6), (0, r * 1.62)]
        top = r * 1.6
    elif kind == "flat":     # the ribbed umbrella domes of the bastions
        prof = [(r, 0), (r * 0.96, r * 0.22), (r * 0.8, r * 0.45), (r * 0.5, r * 0.62), (r * 0.2, r * 0.69), (0, r * 0.7)]
        top = r * 0.69
    else:                    # hemisphere
        prof = [(r * math.cos(a), r * math.sin(a)) for a in [i * math.pi / 2 / 6 for i in range(7)]]
        top = r
    S.lathe(mat, prof, (c[0], c[1], z), segs=segs, uround=1.0)
    fz = z + top
    fs = max(0.4, r * 0.22)
    S.lathe(finial, [(0.0, 0), (fs * 0.35, 0.05 * fs), (fs * 0.4, 0.4 * fs), (fs * 0.15, 0.6 * fs), (fs * 0.3, 0.9 * fs), (fs * 0.1, 1.2 * fs), (fs * 0.04, 2.0 * fs), (0.0, 2.1 * fs)], (c[0], c[1], fz - 0.02), segs=10)


def chhatri(S, c, z, r, dome_mat, col_mat, base_mat, n=8, h=2.6, kind="onion", collide=True, floor=True):
    """An open domed kiosk on n columns, with a stepped platform, lintel ring and sloping chhajja eave."""
    S.prism(base_mat, c, r * 1.12, z, z + 0.12, n=n)     # one easy step up (the player climbs ~0.14 m)
    if floor:
        S.floor(c[0], c[1], r * 1.6, r * 1.6, z + 0.12)
        if collide:
            S.collide((c[0], c[1], z + 0.06), (r * 1.6, r * 1.6, 0.12))
    for k in range(n):
        a = 2 * math.pi * k / n + math.pi / n
        p = (c[0] + r * math.cos(a), c[1] + r * math.sin(a))
        S.tube(col_mat, (p[0], p[1], z + 0.12), (p[0], p[1], z + 0.25 + h), max(0.1, r * 0.06), 8)
        S.prism(col_mat, p, max(0.16, r * 0.09), z + 0.12, z + 0.5, n=6)
        S.prism(col_mat, p, max(0.16, r * 0.09), z + h + 0.05, z + h + 0.25, n=6)
        if collide:
            S.collide((p[0], p[1], z + 0.25 + h / 2), (r * 0.13 + 0.12, r * 0.13 + 0.12, h))
    zt = z + 0.25 + h
    S.prism(base_mat, c, r * 1.05, zt, zt + 0.35, n=n)
    S.lathe(base_mat, [(r * 1.05, zt + 0.35), (r * 1.4, zt + 0.1), (r * 1.4, zt + 0.0), (r * 1.05, zt + 0.25)], (c[0], c[1], 0), segs=n * 2, smooth=False, inward=False)
    S.lathe(base_mat, [(r * 1.05, zt + 0.25), (r * 1.4, zt + 0.0)], (c[0], c[1], 0), segs=n * 2, smooth=False, inward=True)
    dome(S, c, zt + 0.35, r * 0.95, dome_mat, kind=kind)
    return zt


def rim(S, c, r, z, inside, outside, merlon_mat, rail_mat, segs=24):
    """Battlements round a round tower top at z: merlons where the rim is outside the curtain,
    a low rail where it overhangs the courtyard, nothing where it joins the wall walk."""
    for j in range(segs):
        a0, a1 = 2 * math.pi * j / segs, 2 * math.pi * (j + 1) / segs
        am = (a0 + a1) / 2
        p0 = (c[0] + r * math.cos(a0), c[1] + r * math.sin(a0))
        p1 = (c[0] + r * math.cos(a1), c[1] + r * math.sin(a1))
        pm = (c[0] + r * math.cos(am), c[1] + r * math.sin(am))
        if outside(pm):
            S.merlons(merlon_mat, p0, p1, z, 0.6, w=0.6, gap=0.5, h=1.0)
        elif inside(pm):
            S.seg(rail_mat, p0, p1, z, z + 1.0, 0.4, collide=True)


def round_tower(S, c, r, z0, z1, mat, cseg=8):
    """A solid round tower (its top a floor), with a colliding polygon of boxes."""
    S.lathe(mat, [(r * 1.06, z0), (r * 1.06, z0 + 1.2), (r, z0 + 1.4), (r, z1)], (c[0], c[1], 0), segs=28, smooth=True)
    S.disc(mat, (c[0], c[1], z1), r, segs=28)
    for k in range(cseg):   # slices across x: their depths follow the circle
        x = -r + 2 * r * (k + 0.5) / cseg
        d = 2 * math.sqrt(max(0.0, r * r - x * x))
        S.collide((c[0] + x, c[1], (z0 + z1) / 2), (2 * r / cseg + 0.01, d, z1 - z0))
    S.floor(c[0], c[1], r * 1.5, r * 1.5, z1)


SIDES = ("S", "E", "N", "W")


def side_line(x0, y0, x1, y1, side):
    return {"S": ((x0, y0), (x1, y0)), "N": ((x0, y1), (x1, y1)), "W": ((x0, y0), (x0, y1)), "E": ((x1, y0), (x1, y1))}[side]


def block(S, x0, y0, x1, y1, levels, ext, lining, floors, ceiling, t=0.8, doors=(), windows=None, partitions=None,
          stairs=None, roof="merlons", roof_mat=None, merlon_mat=None, parapet=1.1, win=(1.4, 2.4, 1.0), arch="cusped",
          door_h=3.0, steps_mat=None, roof_stair=True, trim=None, base=0.0, steps=True):
    """A walk-in building. levels: floor tops [z0 (ground floor, on its plinth), z1, ..., ztop (the roof terrace)].
    doors: [(side, at, w)] on the ground floor (steps down to the ground in front of each).
    windows: {level: step} or None (every 4 m). partitions: {level: [((ax, ay), (bx, by), [door ats])]}.
    stairs: {level: (x, y, yaw, w)} a stair well from that level to the next (the last one reaches the roof).
    floors: material per level. Returns a dict of useful numbers."""
    th = 0.35
    nlev = len(levels) - 1
    win_step = windows or {}
    out = {"wells": {}}
    holes = {i: [] for i in range(len(levels))}
    for lv, (sx_, sy_, yaw, w) in (stairs or {}).items():
        rect, pts = stair_well(S, sx_, sy_, yaw, w, levels[lv], levels[lv + 1], floors[min(lv, len(floors) - 1)], lining)
        holes[lv + 1].append(rect)
        out["wells"][lv] = pts
    # plinth + ground floor
    if levels[0] - base > 0.01:
        S.box(ext, ((x0 + x1) / 2, (y0 + y1) / 2, (base + levels[0]) / 2), (x1 - x0 + t - 0.04, y1 - y0 + t - 0.04, levels[0] - base), collide=True)
    S.slab(floors[0], x0 + t / 2, y0 + t / 2, x1 - t / 2, y1 - t / 2, levels[0] + 0.02, th=0.02, collide=False)
    for lv in range(1, len(levels)):
        mat_f = floors[min(lv, len(floors) - 1)] if lv < nlev else (roof_mat or floors[-1])
        S.slab(mat_f, x0 + t / 2 if lv < nlev else x0 - t / 2, y0 + t / 2 if lv < nlev else y0 - t / 2,
               x1 - t / 2 if lv < nlev else x1 + t / 2, y1 - t / 2 if lv < nlev else y1 + t / 2, levels[lv], th=th, holes=holes[lv], under=ceiling)
    for lv, pts in out["wells"].items():
        well_rails(S, pts, levels[lv + 1], 0, lining)
    for lv in range(nlev):
        zb = base if lv == 0 else levels[lv] - th
        zt = levels[lv + 1] - th if lv + 1 < nlev else levels[lv + 1]
        if lv + 1 == nlev:
            zt = levels[lv + 1] - th
        for side in SIDES:
            a, b = side_line(x0, y0, x1, y1, side)
            L = math.hypot(b[0] - a[0], b[1] - a[1])
            ops = []
            if lv == 0:
                for (sd, at, w) in doors:
                    if sd == side:
                        ops.append({"at": at, "w": w, "h": door_h, "sill": levels[0] - base, "block": False, "arch": arch})
            step = win_step.get(lv, 4.5)
            if step:
                n = max(1, int((L - 2) / step))
                for k in range(n):
                    at = (k + 0.5) * L / n
                    if any(abs(at - o["at"]) < (o["w"] / 2 + win[0] / 2 + 0.5) for o in ops):
                        continue
                    if at < 1.5 or at > L - 1.5:
                        continue
                    # keep clear of partitions meeting this wall
                    hit = False
                    for (pa, pb, _) in (partitions or {}).get(lv, []):
                        for q in (pa, pb):
                            d = math.hypot(q[0] - (a[0] + (b[0] - a[0]) * at / L), q[1] - (a[1] + (b[1] - a[1]) * at / L))
                            if d < win[0] / 2 + 0.6:
                                hit = True
                    if hit:
                        continue
                    sill = (levels[lv] - zb) + win[2]
                    ops.append({"at": at, "w": win[0], "h": win[1], "sill": sill, "arch": arch})
            # extend the walls past the corners so they close
            ux, uy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
            e = t / 2 if side in "SN" else -t / 2    # S/N run past the corners, E/W stop inside them (no coplanar overlap)
            ea = (a[0] - ux * e, a[1] - uy * e)
            eb = (b[0] + ux * e, b[1] + uy * e)
            ops2 = [dict(o, at=o["at"] + e) for o in ops]
            S.wall(ext, ea, eb, zb, zt, t, ops2, arch=arch, trim=trim)
            # inside lining
            nx, ny = -uy, ux
            cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
            mx, my = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
            sgn = 1 if (cx - mx) * nx + (cy - my) * ny > 0 else -1
            off = sgn * (t / 2 + 0.025)
            la = (a[0] + nx * off + ux * t / 2, a[1] + ny * off + uy * t / 2)
            lb = (b[0] + nx * off - ux * t / 2, b[1] + ny * off - uy * t / 2)
            ops3 = [dict(o, at=o["at"] - t / 2) for o in ops]
            S.wall(lining, la, lb, max(zb, levels[lv]), zt, 0.05, [dict(o, sill=max(0.0, o["sill"] - (levels[lv] - zb))) for o in ops3], collide=False, arch=arch)
        for (pa, pb, dats) in (partitions or {}).get(lv, []):
            L = math.hypot(pb[0] - pa[0], pb[1] - pa[1])
            S.wall(lining, pa, pb, levels[lv], zt, 0.5, [{"at": d, "w": 1.6, "h": min(2.9, zt - levels[lv] - 0.4), "sill": 0.0, "block": False} for d in dats], arch=arch)
    # roof parapet
    zr = levels[-1]
    pm = merlon_mat or ext
    for side in SIDES:
        a, b = side_line(x0 - t / 2 + 0.3, y0 - t / 2 + 0.3, x1 + t / 2 - 0.3, y1 + t / 2 - 0.3, side)
        if roof == "merlons":
            S.seg(ext, a, b, zr, zr + 0.5, 0.6, collide=False)
            S.merlons(pm, a, b, zr + 0.5, 0.6, w=0.6, gap=0.45, h=0.8, cap=trim)
        else:
            S.seg(ext, a, b, zr, zr + parapet, 0.5)
            if trim:
                S.seg(trim, a, b, zr + parapet, zr + parapet + 0.1, 0.62, collide=False)
    # steps down from each door
    for (sd, at, w) in doors:
        a, b = side_line(x0, y0, x1, y1, sd)
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        ux, uy = (b[0] - a[0]) / L, (b[1] - a[1]) / L
        px, py = a[0] + ux * at, a[1] + uy * at
        out_n = {"S": (0, -1), "N": (0, 1), "W": (-1, 0), "E": (1, 0)}[sd]
        rise = levels[0] - base
        if steps and rise > 0.15:
            run = rise / math.tan(math.radians(30))
            start = (px + out_n[0] * (t / 2 + run), py + out_n[1] * (t / 2 + run))
            yaw = math.atan2(-out_n[1], -out_n[0])
            S.stairs(steps_mat or ext, start[0], start[1], yaw, w + 1.2, base, levels[0], run)
            # cheeks
            for side_k in (-1, 1):
                q = (px + ux * side_k * (w / 2 + 0.85), py + uy * side_k * (w / 2 + 0.85))
                S.seg(ext, (q[0] + out_n[0] * t / 2, q[1] + out_n[1] * t / 2), (q[0] + out_n[0] * (t / 2 + run), q[1] + out_n[1] * (t / 2 + run)), base, levels[0] + 0.3, 0.5)
            S.floor(px + out_n[0] * (t / 2 + run / 2), py + out_n[1] * (t / 2 + run / 2), w + 1.2 if sd in "SN" else run, run if sd in "SN" else w + 1.2, (base + levels[0]) * 0.5)
    return out
