"""Procedural textures for 小铃 / Xiaoling (numpy + math only, no external art).

7 generated PNGs (256²): T_Hair, T_Haori (seigaiha 青海波), T_Hakama (pleat cloth +
gold hem + diamond motifs), T_Obi (woven gold lattice), T_EyeIris (teal gradient),
T_Shadow (contact shadow, alpha), T_Backdrop (studio gradient).
The first 5 are mapped onto character materials and embedded in the GLB.
"""

import math
import os

import bpy
import numpy as np

from sis_common import TEX, PAL, hx

TAU = math.pi * 2.0


def _clamp(v):
    return 0.0 if v < 0.0 else (1.0 if v > 1.0 else v)


def _lerp3(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t,
            a[2] + (b[2] - a[2]) * t)


def _smooth(e0, e1, x):
    t = _clamp((x - e0) / (e1 - e0))
    return t * t * (3.0 - 2.0 * t)


def make_image(name, size, fn, alpha=False):
    img = bpy.data.images.new(name, width=size, height=size, alpha=alpha)
    px = np.zeros((size, size, 4), dtype=np.float32)
    for y in range(size):
        v = y / (size - 1)
        for x in range(size):
            u = x / (size - 1)
            r, g, b, a = fn(u, v)
            px[y, x] = (r, g, b, a)
    img.pixels.foreach_set(px.ravel())
    img.update()
    img.filepath_raw = os.path.join(TEX, name + '.png')
    img.file_format = 'PNG'
    img.save()
    img.pack()
    return img


# ── individual textures ─────────────────────────────────────────────────────

def tex_hair(u, v):
    """Indigo 藍染 hair: strands run along u (blade length), shades across v."""
    base = hx(PAL['hair'])
    hi = hx(PAL['hair_hi'])
    dark = hx(PAL['hair_dark'])
    s1 = math.sin(v * 151.0 + math.sin(u * 7.0) * 1.6)
    s2 = math.sin(v * 63.0 + math.sin(u * 3.0) * 0.9)
    s3 = math.sin(v * 309.0 + u * 2.0)
    t = 0.5 + 0.5 * (0.46 * s1 + 0.34 * s2 + 0.20 * s3)
    sheen = 0.5 + 0.5 * math.sin(u * 11.0 + 0.6)       # highlight band along length
    t = t * 0.86 + sheen * 0.14
    if t < 0.42:
        c = _lerp3(dark, base, _smooth(0.0, 0.42, t))
    else:
        c = _lerp3(base, hi, _smooth(0.42, 1.0, t) * 0.85)
    return (c[0], c[1], c[2], 1.0)


def tex_haori(u, v):
    """Seigaiha 青海波 waves (traditional motif, tileable in u and v)."""
    base = hx(PAL['haori'])
    line = hx(PAL['haori_line'])
    gold = hx(PAL['haori_gold'])
    S = R = 8
    h = 1.0 / R
    rad = h * 1.30
    col = base
    hit = False
    for j in range(R - 1, -1, -1):              # top rows drawn first (overlap)
        cy = (j + 0.55) * h
        off = (0.5 * ((j + R) % 2)) / S
        for i in range(S):
            cx = (i + 0.5) / S + off
            dx = u - cx
            dx -= round(dx)
            dy = v - cy
            dy -= round(dy)
            r = math.hypot(dx, dy)
            if r < rad:
                hit = True
                q = r / rad
                if q > 0.90:
                    col = line
                elif q > 0.80:
                    col = _lerp3(base, line, 0.55)
                else:
                    band = (q * 4.2) % 1.0
                    if band < 0.20:
                        col = gold if q < 0.62 else line
                    else:
                        shade = 0.88 + 0.12 * q
                        col = (base[0] * shade, base[1] * shade, base[2] * shade)
                break
        if hit:
            break
    weave = 0.965 + 0.035 * math.sin((u + v) * 260.0)
    return (min(1.0, col[0] * weave), min(1.0, col[1] * weave),
            min(1.0, col[2] * weave), 1.0)


def tex_hakama(u, v):
    """Vermilion pleated hakama cloth; v=0 at hem, v=1 at waist."""
    base = hx(PAL['hakama'])
    dark = hx(PAL['hakama_dark'])
    gold = hx(PAL['hakama_gold'])
    cream = hx('#F8E9D2')
    col = base
    # soft fold shading (supports the geometric pleats)
    shade = 0.90 + 0.10 * math.cos(u * TAU * 7.0 + 0.6)
    # vertical gradient: slightly deeper near the obi, brighter toward hem
    shade *= (1.06 - 0.20 * _smooth(0.10, 1.0, v))
    col = (col[0] * shade, col[1] * shade, col[2] * shade)
    # subtle fabric weave
    wv = 0.97 + 0.03 * math.sin(u * 330.0) * math.sin(v * 330.0)
    col = (col[0] * wv, col[1] * wv, col[2] * wv)
    # hem: gold band + thin cream piping
    if v < 0.040:
        col = gold
    elif v < 0.062:
        col = cream
    elif 0.075 < v < 0.090:
        col = _lerp3(col, gold, 0.85)
    # row of gold diamonds (菱) + dots, 7 motifs around
    if 0.11 < v < 0.21:
        k = (u * 7.0) % 1.0 - 0.5
        dv = (v - 0.16) / 0.050
        if abs(k) / 0.26 + abs(dv) < 1.0:
            col = gold
        elif abs(k) / 0.15 + abs(dv * 1.08) < 1.0 and False:
            col = cream
    # small dots strip above
    if 0.255 < v < 0.295:
        k = (u * 14.0 + 0.5) % 1.0 - 0.5
        if math.hypot(k * 0.86, (v - 0.275) / 0.020) < 0.30:
            col = _lerp3(col, cream, 0.9)
    return (min(1.0, col[0]), min(1.0, col[1]), min(1.0, col[2]), 1.0)


def tex_obi(u, v):
    """Crimson obi sash with woven gold diamond lattice (7 across, 1 row)."""
    base = hx(PAL['obi'])
    gold = hx(PAL['obi_gold'])
    deep = hx(PAL['red_dark'])
    col = base
    shade = 0.94 + 0.06 * math.sin(v * math.pi)        # lighter in the middle
    col = (col[0] * shade, col[1] * shade, col[2] * shade)
    # top/bottom borders
    if v < 0.10 or v > 0.90:
        col = deep
    elif v < 0.14 or v > 0.86:
        col = gold
    # diamond lattice: 7 diamonds around the circumference
    ku = (u * 7.0) % 1.0 - 0.5
    dv = (v - 0.50) / 0.26
    d = abs(ku) / 0.30 + abs(dv)
    if d < 1.0:
        if d > 0.80:
            col = gold
        elif abs(ku) / 0.13 + abs(dv) / 0.55 < 1.0:
            col = _lerp3(col, gold, 0.8)
        else:
            col = _lerp3(col, gold, 0.14)
    # thin gold threads
    if abs(v - 0.50) < 0.022:
        col = _lerp3(col, gold, 0.7)
    weave = 0.96 + 0.04 * math.sin(u * 300.0) * math.sin(v * 40.0)
    return (min(1.0, col[0] * weave), min(1.0, col[1] * weave),
            min(1.0, col[2] * weave), 1.0)


def tex_iris(u, v):
    """Teal-emerald iris: light lower crescent, radial fibers, dark limbal ring."""
    dx, dy = (u - 0.5) * 2.0, (v - 0.5) * 2.0
    r = min(1.0, math.hypot(dx, dy))
    ang = math.atan2(dy, dx)
    light = hx(PAL['iris_light'])
    base = hx(PAL['iris'])
    deep = hx(PAL['iris_deep'])
    t = _smooth(0.10, 0.80, r)
    col = _lerp3(light, base, t)
    fiber = 0.5 + 0.5 * math.sin(ang * 20.0 + r * 7.0)
    col = (col[0] * (0.88 + 0.18 * fiber), col[1] * (0.88 + 0.18 * fiber),
           col[2] * (0.88 + 0.18 * fiber))
    # bright lower crescent (anime eye glow)
    if dy < -0.18 and 0.30 < r < 0.96:
        k = _clamp((-dy - 0.18) * 0.85) * (1.0 - max(0.0, (r - 0.80) / 0.16))
        col = _lerp3(col, light, min(1.0, k * 0.75))
    # dark limbal ring
    if r > 0.84:
        col = _lerp3(col, deep, _smooth(0.84, 0.98, r))
    # darken centre behind the pupil
    if r < 0.36:
        col = (col[0] * 0.52, col[1] * 0.55, col[2] * 0.58)
    return (col[0], col[1], col[2], 1.0)


def tex_shadow(u, v):
    dx, dy = (u - 0.5) * 2.0, (v - 0.5) * 2.0
    d = min(1.0, math.hypot(dx, dy))
    a = max(0.0, 1.0 - d) ** 1.8
    return (0.10, 0.075, 0.10, a * 0.70)


def tex_backdrop(u, v):
    top = hx('#C7D2EC')
    mid = hx('#EDE7E4')
    bot = hx('#F8EDDD')
    if v > 0.5:
        c = _lerp3(mid, top, _smooth(0.5, 1.0, v))
    else:
        c = _lerp3(bot, mid, _smooth(0.0, 0.5, v))
    # faint paper grain
    g = 0.985 + 0.015 * math.sin(u * 310.0) * math.sin(v * 270.0)
    return (c[0] * g, c[1] * g, c[2] * g, 1.0)


TEX_FUNCS = [
    ('hair', 'T_Hair', tex_hair, 1.0, False),
    ('haori', 'T_Haori', tex_haori, 1.0, False),
    ('hakama', 'T_Hakama', tex_hakama, 1.0, False),
    ('obi', 'T_Obi', tex_obi, 1.0, False),
    ('iris', 'T_EyeIris', tex_iris, 1.0, False),
    ('shadow', 'T_Shadow', tex_shadow, 1.0, True),
    ('backdrop', 'T_Backdrop', tex_backdrop, 1.0, False),
]


def build_textures():
    out = {}
    for key, name, fn, scale, alpha in TEX_FUNCS:
        out[key] = make_image(name, 256, fn, alpha=alpha)
    return out
