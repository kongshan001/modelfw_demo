#!/usr/bin/env python3
"""Original pixel-art generator for Camera Rain Town.

Everything here is drawn from scratch with Pillow + numpy: no reference frames,
no third-party art. Outputs PNGs into ../assets/art/ plus layout.json.

Run: python3 tools/make_art.py
"""
from __future__ import annotations

import json
import math
import os
import random

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, "..", "assets", "art"))
TOWN_W, TOWN_H = 1600, 960
R = random.Random(20261127)

OUTLINE = (40, 36, 48, 255)
SHADOW = (22, 24, 32, 74)
WHITE = (246, 242, 232, 255)


def hx(s: str, a: int = 255) -> tuple[int, int, int, int]:
    s = s.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def jitter(color, amount=8, rng=R):
    return tuple(max(0, min(255, int(c + rng.randint(-amount, amount)))) for c in color[:3]) + (color[3],)


def new_img(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def outlined_ellipse(d: ImageDraw.ImageDraw, box, fill, ow=2, outline=OUTLINE):
    x0, y0, x1, y1 = box
    d.ellipse((x0 - ow, y0 - ow, x1 + ow, y1 + ow), fill=outline)
    d.ellipse(box, fill=fill)


def outlined_rect(d: ImageDraw.ImageDraw, box, fill, ow=2, outline=OUTLINE):
    x0, y0, x1, y1 = box
    d.rectangle((x0 - ow, y0 - ow, x1 + ow, y1 + ow), fill=outline)
    d.rectangle(box, fill=fill)


def outlined_poly(d: ImageDraw.ImageDraw, pts, fill, ow=2, outline=OUTLINE):
    d.polygon(pts, fill=outline)
    d.line(pts + [pts[0]], fill=outline, width=ow * 2, joint="curve")
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    inner = [(int(cx + (x - cx) * 0.88), int(cy + (y - cy) * 0.88)) for x, y in pts]
    d.polygon(inner, fill=fill)
    return inner


def shadow_ellipse(d, cx, cy, rx, ry, alpha=74):
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(22, 24, 32, alpha))


def dither(img, color, density, box=None, rng=R):
    """Scatter tiny pixel clusters over the image."""
    x0, y0, x1, y1 = box or (0, 0, img.width, img.height)
    px = img.load()
    n = int((x1 - x0) * (y1 - y0) * density)
    for _ in range(n):
        x = rng.randrange(x0, x1)
        y = rng.randrange(y0, y1)
        px[x, y] = color
        if rng.random() < 0.35 and x + 1 < x1:
            px[x + 1, y] = color


def value_noise(w, h, cells, rng):
    """Bilinear value noise, low-res grid."""
    gw = max(2, w // cells + 2)
    gh = max(2, h // cells + 2)
    grid = np.random.default_rng(rng.randint(0, 2**31)).random((gh, gw))
    xs = np.linspace(0, gw - 2, w)
    ys = np.linspace(0, gh - 2, h)
    x0 = xs.astype(int)
    y0 = ys.astype(int)
    fx = xs - x0
    fy = ys - y0
    fx = fx * fx * (3 - 2 * fx)
    fy = fy * fy * (3 - 2 * fy)
    g00 = grid[y0][:, x0]
    g10 = grid[y0][:, x0 + 1]
    g01 = grid[y0 + 1][:, x0]
    g11 = grid[y0 + 1][:, x0 + 1]
    top = g00 * (1 - fx)[None, :] + g10 * fx[None, :]
    bot = g01 * (1 - fx)[None, :] + g11 * fx[None, :]
    return top * (1 - fy)[:, None] + bot * fy[:, None]


# ── lowland / puddle field ────────────────────────────────────────────────
BASINS = [
    # cx, cy, rx, ry, strength  (world px) — a handful of separate low spots
    (788, 608, 96, 46, 0.30),    # fountain spill
    (930, 545, 78, 38, 0.20),
    (690, 560, 66, 32, 0.17),
    (978, 664, 92, 36, 0.19),
    (602, 448, 68, 30, 0.15),
    (1118, 472, 88, 40, 0.16),
    (516, 746, 108, 30, 0.20),   # road pool
    (1402, 612, 88, 38, 0.14),
    (300, 656, 78, 30, 0.15),
    (1226, 856, 100, 34, 0.14),
    (762, 852, 78, 28, 0.13),
    (164, 792, 78, 28, 0.12),
    (1300, 402, 72, 30, 0.13),
]


def make_lowland():
    w, h = 400, 240
    yy, xx = np.mgrid[0:h, 0:w]
    wx = xx * 4.0 + 2.0
    wy = yy * 4.0 + 2.0
    noise = value_noise(w, h, 15, R) * 0.13 + value_noise(w, h, 5, R) * 0.08
    height = 0.40 + noise
    for cx, cy, rx, ry, strength in BASINS:
        d = ((wx - cx) / rx) ** 2 + ((wy - cy) / ry) ** 2
        height += strength * np.exp(-d * 1.55)
    # gutter along the two roads
    height += 0.10 * np.exp(-((wy - 742.0) / 26.0) ** 2) * (0.55 + 0.45 * value_noise(w, h, 22, R))
    height += 0.09 * np.exp(-((wx - 738.0) / 22.0) ** 2) * (0.55 + 0.45 * value_noise(w, h, 22, R))
    # keep a dry rim near town edges
    edge = np.minimum(np.minimum(wx, TOWN_W - wx), np.minimum(wy, TOWN_H - wy)) / 90.0
    height -= (1.0 - np.clip(edge, 0.0, 1.0)) * 0.18
    lo = np.quantile(height, 0.855)
    hi = np.quantile(height, 0.972)
    low = np.clip((height - lo) / max(1e-5, hi - lo), 0.0, 1.0)
    low_img = Image.fromarray((low * 255).astype(np.uint8), "L")
    low_img.save(os.path.join(OUT, "lowland.png"))
    coverage = float((low > 0.35).mean())
    print(f"lowland coverage={coverage:.3f} lo={lo:.3f} hi={hi:.3f}")
    return low_img


# ── ground ────────────────────────────────────────────────────────────────
GRASS = hx("617f4f")
GRASS_D = hx("526f43")
GRASS_L = hx("74905a")
GRASS_M = hx("688651")
STONE = hx("a59c8a")
STONE_D = hx("8c8372")
STONE_L = hx("bbb09a")
STONE_S = hx("756d5f")
BRICK = hx("a08f77")
BRICK_D = hx("7f7060")
DIRT = hx("8b7457")
DIRT_D = hx("715c46")


def road_mask():
    m = Image.new("L", (TOWN_W, TOWN_H), 0)
    d = ImageDraw.Draw(m)
    # horizontal main road (wavy edges)
    top = []
    bot = []
    for x in range(0, TOWN_W + 40, 40):
        top.append((x, 716 + int(7 * math.sin(x * 0.017) + R.randint(-3, 3))))
        bot.append((x, 772 + int(6 * math.sin(x * 0.021 + 1.4) + R.randint(-3, 3))))
    d.polygon(top + bot[::-1], fill=255)
    # vertical road
    left = []
    right = []
    for y in range(0, TOWN_H + 40, 40):
        left.append((704 + int(6 * math.sin(y * 0.016 + 0.5) + R.randint(-2, 2)), y))
        right.append((766 + int(5 * math.sin(y * 0.019 + 2.1) + R.randint(-2, 2)), y))
    d.polygon(left + right[::-1], fill=255)
    return m


def plaza_mask():
    m = Image.new("L", (TOWN_W, TOWN_H), 0)
    d = ImageDraw.Draw(m)
    cx, cy, rx, ry = 812, 515, 386, 222
    pts = []
    for i in range(64):
        a = i / 64.0 * math.tau
        wob = 1.0 + 0.10 * math.sin(a * 3 + 0.7) + 0.05 * math.sin(a * 7 + 2.2) + R.uniform(-0.02, 0.02)
        pts.append((int(cx + math.cos(a) * rx * wob), int(cy + math.sin(a) * ry * wob)))
    # flatten the bottom-left to meet the road
    d.polygon(pts, fill=255)
    d.ellipse((cx - 260, cy + 90, cx + 280, cy + 260), fill=255)
    # a smaller apron in front of the fountain
    d.ellipse((cx - 176, cy + 34, cx + 176, cy + 190), fill=255)
    return m


def flagstone_layer():
    layer = new_img(TOWN_W, TOWN_H)
    d = ImageDraw.Draw(layer)
    y = 236
    row = 0
    while y < 790:
        h = R.randint(22, 30)
        x = 392 - (row % 2) * 22 + R.randint(-4, 4)
        while x < 1260:
            w = R.randint(30, 52)
            pts = [
                (x + R.randint(0, 3), y + R.randint(0, 2)),
                (x + w - R.randint(0, 3), y + R.randint(0, 2)),
                (x + w - R.randint(0, 4), y + h - R.randint(0, 2)),
                (x + R.randint(0, 4), y + h - R.randint(0, 2)),
            ]
            base = jitter(STONE, 7)
            d.polygon(pts, fill=base)
            d.line(pts + [pts[0]], fill=(104, 96, 83, 230), width=1)
            # top-light and bottom-shadow pixels
            if R.random() < 0.55:
                d.line([pts[0], pts[1]], fill=jitter(STONE_L, 5), width=1)
            d.line([pts[3], pts[2]], fill=jitter(STONE_D, 5), width=1)
            if R.random() < 0.13:
                mx = x + R.randint(8, w - 8)
                my = y + R.randint(6, h - 5)
                d.line([(mx, my), (mx + R.randint(2, 8), my + R.randint(-3, 4))], fill=STONE_S, width=1)
            if R.random() < 0.17:
                d.point((x + R.randint(2, w - 2), y + h - 1), fill=(100, 114, 72, 230))
                if R.random() < 0.4:
                    d.point((x + R.randint(2, w - 2), y + h), fill=(92, 108, 66, 200))
            x += w + R.randint(1, 3)
        y += h + 2
        row += 1
    return layer


def brick_layer():
    layer = new_img(TOWN_W, TOWN_H)
    d = ImageDraw.Draw(layer)
    y = 0
    row = 0
    while y < TOWN_H:
        x = -20 if row % 2 else -10
        while x < TOWN_W:
            w = 26
            h = 12
            base = jitter(BRICK, 10)
            d.rectangle((x, y, x + w, y + h), fill=base)
            d.line([(x, y), (x + w, y)], fill=jitter(BRICK_D, 6), width=1)
            d.line([(x, y + h), (x + w, y + h)], fill=(98, 87, 74, 200), width=1)
            if R.random() < 0.15:
                d.point((x + R.randint(2, w - 2), y + R.randint(2, h - 2)), fill=(120, 105, 88, 255))
            x += w + 2
        y += h + 2
        row += 1
    return layer


def composite_masked(base, layer, mask, edge_dark=(70, 64, 54, 90)):
    lay = layer.copy()
    lay.putalpha(ImageChops.multiply(layer.getchannel("A"), mask))
    out = Image.alpha_composite(base, lay)
    # dark organic rim
    dil = mask.filter(ImageFilter.MaxFilter(5))
    rim = ImageChops.subtract(dil, mask)
    tint = Image.new("RGBA", base.size, edge_dark)
    tint.putalpha(ImageChops.multiply(tint.getchannel("A"), rim))
    out = Image.alpha_composite(out, tint)
    return out


def draw_flowerbed(img, d, cx, cy, rx, ry):
    shadow_ellipse(d, cx + 2, cy + 4, rx + 2, ry, 46)
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(92, 76, 55, 255))
    d.ellipse((cx - rx + 2, cy - ry + 2, cx + rx - 2, cy + ry - 2), fill=(108, 89, 61, 255))
    # leafy shrubs
    for _ in range(max(2, int(rx * ry / 260))):
        bx = cx + R.randint(-rx + 12, rx - 12)
        by = cy + R.randint(-ry + 8, ry - 8)
        br = R.randint(7, 13)
        outlined_ellipse(d, (bx - br, by - br * 0.8, bx + br, by + br * 0.8),
                         R.choice([hx("4f7a45"), hx("5d8a4e"), hx("457041")]), 1)
        d.ellipse((bx - br + 3, by - br * 0.8 + 3, bx + br - 5, by + br * 0.6), fill=hx("6f9a58"))
    # flowers: tight clusters with stem + 2px bloom
    palette = [hx("e9a0b0"), hx("f2d06b"), hx("f4f0dd"), hx("d97d6a"), hx("b9a3d8"), hx("e8b45c")]
    n = max(16, int(rx * ry / 55))
    for _ in range(n):
        fx = cx + R.randint(-rx + 6, rx - 6)
        fy = cy + R.randint(-ry + 5, ry - 5)
        if (fx - cx) ** 2 / max(1, rx * rx) + (fy - cy) ** 2 / max(1, ry * ry) > 0.88:
            continue
        col = R.choice(palette)
        d.line([(fx, fy + 1), (fx, fy + 3)], fill=hx("4d6c3f"), width=1)
        d.rectangle((fx, fy, fx + 1, fy + 1), fill=col)
        d.point((fx, fy), fill=(nonlocal_light := tuple(min(255, c + 26) for c in col[:3]) + (255,)))
        if R.random() < 0.35:
            d.point((fx + 1, fy + 2), fill=hx("e7d98a"))
    # little stones at the rim
    for _ in range(4):
        sx = cx + R.randint(-rx, rx)
        sy = cy + R.randint(-ry + 2, ry - 2)
        d.point((sx, sy), fill=hx("8f8574"))


def draw_medallion(d):
    cx, cy = 812, 548
    d.ellipse((cx - 184, cy - 104, cx + 184, cy + 104), fill=(140, 132, 116, 255))
    d.ellipse((cx - 176, cy - 99, cx + 176, cy + 99), fill=(176, 167, 148, 255))
    d.ellipse((cx - 148, cy - 83, cx + 148, cy + 83), fill=(168, 159, 140, 255), outline=(128, 120, 104, 255), width=2)
    d.ellipse((cx - 104, cy - 58, cx + 104, cy + 58), fill=(180, 171, 152, 255), outline=(138, 129, 112, 255), width=2)
    d.ellipse((cx - 58, cy - 33, cx + 58, cy + 33), fill=(172, 163, 144, 255), outline=(138, 129, 112, 255), width=1)
    for a in range(0, 360, 30):
        ang = math.radians(a)
        x0 = cx + int(math.cos(ang) * 60)
        y0 = cy + int(math.sin(ang) * 34)
        x1 = cx + int(math.cos(ang) * 146)
        y1 = cy + int(math.sin(ang) * 82)
        d.line([(x0, y0), (x1, y1)], fill=(142, 133, 116, 210), width=1)
    for _ in range(26):
        a = R.random() * math.tau
        rad = R.uniform(0.25, 0.95)
        sx = cx + int(math.cos(a) * 170 * rad)
        sy = cy + int(math.sin(a) * 96 * rad)
        d.point((sx, sy), fill=(160, 151, 132, 255))
    d.ellipse((cx - 158, cy - 90, cx + 158, cy + 90), outline=(150, 141, 123, 255), width=2)


def draw_ground(low_img):
    base = Image.new("RGBA", (TOWN_W, TOWN_H), GRASS)
    # coarse dapple from two noise octaves
    coarse = (value_noise(TOWN_W // 4, TOWN_H // 4, 9, R) * 255).astype(np.uint8)
    coarse = np.array(Image.fromarray(coarse).resize((TOWN_W, TOWN_H), Image.NEAREST))
    fine = (value_noise(TOWN_W // 2, TOWN_H // 2, 5, R) * 255).astype(np.uint8)
    fine = np.array(Image.fromarray(fine).resize((TOWN_W, TOWN_H), Image.NEAREST))
    arr = np.array(base)
    for y in range(TOWN_H):
        row = arr[y]
        n = coarse[y].astype(np.int16) + fine[y].astype(np.int16)
        dark = n > 310
        light = n < 205
        row[dark] = [int(v * 0.94) for v in GRASS[:3]] + [255]
        row[light] = [min(255, int(v * 1.03)) for v in GRASS_L[:3]] + [255]
    base = Image.fromarray(arr)
    d = ImageDraw.Draw(base)
    # grass tufts
    for _ in range(900):
        x, y = R.randrange(TOWN_W), R.randrange(TOWN_H)
        h = R.randint(2, 4)
        col = R.choice([GRASS_D, GRASS_L, GRASS_M])
        d.line([(x, y), (x, y - h)], fill=col, width=1)
        if R.random() < 0.5:
            d.point((x + 1, y - h + 1), fill=col)
    # dirt patches before paving
    for cx, cy, rx, ry in [(300, 400, 120, 48), (1090, 410, 110, 44), (1400, 680, 110, 46), (250, 890, 120, 40)]:
        d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(110, 92, 70, 255))
        d.ellipse((cx - rx + 5, cy - ry + 4, cx + rx - 5, cy + ry - 4), fill=(124, 103, 76, 255))
    # roads then plaza
    rm = road_mask()
    base = composite_masked(base, brick_layer(), rm, (78, 68, 54, 110))
    pm = plaza_mask()
    base = composite_masked(base, flagstone_layer(), pm, (88, 80, 68, 100))
    d = ImageDraw.Draw(base)
    # dirt fringe around plaza
    dil = pm.filter(ImageFilter.MaxFilter(11))
    rim = ImageChops.subtract(dil, pm)
    rim_img = Image.new("RGBA", base.size, (110, 92, 66, 150))
    base = Image.composite(rim_img, base, rim.filter(ImageFilter.GaussianBlur(1)))
    d = ImageDraw.Draw(base)
    # stone medallion under the fountain
    draw_medallion(d)
    # cracks and moss on stone
    for _ in range(120):
        x, y = R.randint(420, 1210), R.randint(300, 760)
        if pm.getpixel((x, y)) == 0:
            continue
        d.line([(x, y), (x + R.randint(2, 7), y + R.randint(-2, 4))], fill=(96, 90, 80, 160), width=1)
    # flowerbeds / planters on the ground
    for cx, cy, rx, ry in [(928, 305, 70, 30), (1240, 465, 58, 26), (515, 700, 54, 24), (333, 615, 44, 22), (1080, 780, 60, 26)]:
        ov = new_img(TOWN_W, TOWN_H)
        draw_flowerbed(ov, ImageDraw.Draw(ov), cx, cy, rx, ry)
        base = Image.alpha_composite(base, ov)
        d = ImageDraw.Draw(base)
    # scattered petals and leaves
    for _ in range(260):
        x, y = R.randrange(TOWN_W), R.randrange(TOWN_H)
        if R.random() < 0.5:
            d.point((x, y), fill=R.choice([hx("d9a552"), hx("c56f5f"), hx("e7c96a")]))
    # bake the low-land grey stains (where puddles will later form)
    low_full = low_img.resize((TOWN_W, TOWN_H), Image.NEAREST)
    la = np.array(low_full).astype(np.float32) / 255.0
    arr = np.array(base).astype(np.float32)
    stain = np.clip((la - 0.15) / 0.55, 0.0, 1.0) ** 1.35
    tint = np.array([104, 114, 116], dtype=np.float32)
    for ch in range(3):
        arr[..., ch] = arr[..., ch] * (1.0 - 0.26 * stain) + tint[ch] * (0.26 * stain)
    # darker rim around puddles
    rim_mask = (la > 0.18) & (la < 0.34)
    arr[rim_mask] *= 0.93
    base = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))
    # soft cloud shadows, low-res then nearest for pixel chunks
    sh = Image.new("L", (200, 120), 0)
    sd = ImageDraw.Draw(sh)
    for _ in range(10):
        x, y = R.randint(0, 200), R.randint(0, 120)
        rx, ry = R.randint(24, 60), R.randint(14, 32)
        sd.ellipse((x - rx, y - ry, x + rx, y + ry), fill=R.randint(30, 55))
    sh = sh.filter(ImageFilter.GaussianBlur(9)).resize((TOWN_W, TOWN_H), Image.NEAREST)
    dark = Image.new("RGBA", base.size, (30, 40, 52, 255))
    base = Image.composite(dark, base, sh.point(lambda v: int(v * 0.34)))
    # final sparse highlights
    d = ImageDraw.Draw(base)
    for _ in range(180):
        x, y = R.randrange(TOWN_W), R.randrange(TOWN_H)
        d.point((x, y), fill=(255, 248, 220, 46))
    base = Image.alpha_composite(Image.new("RGBA", base.size, GRASS), base)
    base.save(os.path.join(OUT, "ground.png"))
    print("ground.png", base.size)


# ── props ─────────────────────────────────────────────────────────────────
HOUSE_SCHEMES = {
    "house_blue": (hx("51718f"), hx("384f6b"), hx("e6d5ae"), hx("b26a58")),
    "house_red": (hx("b05f4d"), hx("824438"), hx("ecdcb8"), hx("4f7d8b")),
    "house_green": (hx("4e7d63"), hx("365c48"), hx("e4d2aa"), hx("bc7454")),
    "house_plum": (hx("7c5b7c"), hx("5a405c"), hx("e8d8b4"), hx("c29454")),
    "house_teal": (hx("4b7a7c"), hx("32585c"), hx("e6d4ae"), hx("b06b55")),
    "house_orange": (hx("bd7b49"), hx("8d5734"), hx("eddfc0"), hx("5a7d84")),
}
WINDOW_COL = hx("ffd481")
WINDOW_D = hx("d59a4c")
WOOD = hx("7a5236")
WOOD_D = hx("553a28")
WOOD_L = hx("9b6c46")


def draw_house(name, size=(230, 238), variant=0):
    roof, roof_d, wall, accent = HOUSE_SCHEMES[name]
    w, h = size
    img = new_img(w, h)
    d = ImageDraw.Draw(img)
    cx = w // 2
    base_y = h - 32
    shadow_ellipse(d, cx + 6, base_y + 10, int(w * 0.42), 24, 76)
    wall_w = int(w * 0.74)
    wall_h = 84
    wx0, wx1 = cx - wall_w // 2, cx + wall_w // 2
    wy1 = base_y
    wy0 = base_y - wall_h
    # stone foundation + wall
    outlined_rect(d, (wx0, wy0, wx1, wy1), wall, 2)
    d.rectangle((wx0 + 2, wy1 - 10, wx1 - 2, wy1 - 1), fill=hx("8f8778"))
    for i in range(wx0 + 6, wx1 - 4, 18):
        d.rectangle((i, wy1 - 10, i + 14, wy1 - 2), fill=jitter(hx("a39a88"), 8), outline=(96, 90, 80, 255))
    # timber framing
    d.line([(wx0 + 9, wy0 + 3), (wx0 + 9, wy1 - 10)], fill=WOOD_D, width=4)
    d.line([(wx1 - 9, wy0 + 3), (wx1 - 9, wy1 - 10)], fill=WOOD_D, width=4)
    d.line([(wx0 + 9, wy0 + 24), (wx1 - 9, wy0 + 24)], fill=WOOD_D, width=4)
    midx = cx + (12 if variant % 2 == 0 else -18)
    # diagonal braces
    d.line([(wx0 + 10, wy0 + 34), (midx - 20, wy1 - 16)], fill=WOOD, width=3)
    d.line([(wx1 - 10, wy0 + 34), (midx + 20, wy1 - 16)], fill=WOOD, width=3)
    # door
    door_w = 34
    dx0 = midx - door_w // 2
    dy0 = wy1 - 52
    outlined_rect(d, (dx0, dy0, dx0 + door_w, wy1 - 8), WOOD, 2)
    d.rectangle((dx0 + 4, dy0 + 6, dx0 + door_w - 4, dy0 + 26), fill=WINDOW_D)
    d.rectangle((dx0 + 7, dy0 + 9, dx0 + door_w - 7, dy0 + 23), fill=hx("e8b466"))
    d.rectangle((dx0 + door_w // 2, dy0 + 30, dx0 + door_w - 7, dy0 + 40), fill=WOOD_L)
    d.point((dx0 + door_w - 8, dy0 + 35), fill=hx("e4c46a"))
    # steps
    d.rectangle((dx0 - 6, wy1 - 9, dx0 + door_w + 6, wy1), fill=hx("b7ad9b"), outline=OUTLINE)
    d.line([(dx0 - 6, wy1 - 4), (dx0 + door_w + 6, wy1 - 4)], fill=(130, 122, 110, 255))
    # windows
    win_positions = [(wx0 + 20, wy0 + 34), (wx1 - 20 - 30, wy0 + 34)]
    for wxp, wyp in win_positions:
        outlined_rect(d, (wxp, wyp, wxp + 30, wyp + 30), WINDOW_D, 2)
        d.rectangle((wxp + 4, wyp + 4, wxp + 26, wyp + 26), fill=WINDOW_COL)
        d.line([(wxp + 15, wyp + 4), (wxp + 15, wyp + 26)], fill=WOOD_D, width=2)
        d.line([(wxp + 4, wyp + 15), (wxp + 26, wyp + 15)], fill=WOOD_D, width=2)
        d.line([(wxp + 6, wyp + 6), (wxp + 12, wyp + 6)], fill=WHITE, width=1)
        # flower box
        d.rectangle((wxp - 2, wyp + 30, wxp + 32, wyp + 40), fill=WOOD, outline=OUTLINE)
        for fx in range(wxp + 2, wxp + 31, 6):
            d.point((fx, wyp + 28), fill=R.choice([hx("e6a0b2"), hx("f0d06a"), hx("ede4d0")]))
            d.point((fx, wyp + 27), fill=hx("4e7a4d"))
    # roof geometry
    eave_y = wy0 - 4
    half = wall_w // 2 + 14
    ridge_half = int(half * 0.52)
    ridge_y = eave_y - (102 if variant % 3 != 1 else 88)
    eaves = [(cx - half, eave_y), (cx + half, eave_y)]
    roof_pts = [(cx - half, eave_y), (cx + half, eave_y),
                (cx + ridge_half, ridge_y), (cx - ridge_half, ridge_y)]
    outline_pts = [(p[0], p[1] + 2) for p in roof_pts]
    d.polygon(outline_pts, fill=OUTLINE)
    d.polygon(roof_pts, fill=roof)
    # shingle rows clipped to roof
    shingle = new_img(w, h)
    sd = ImageDraw.Draw(shingle)
    yy = ridge_y + 8
    idx = 0
    while yy < eave_y:
        sd.line([(cx - half, yy), (cx + half, yy)], fill=roof_d, width=1)
        off = 6 if idx % 2 else 0
        for sx in range(cx - half + off, cx + half - 4, 14):
            sd.line([(sx, yy), (sx + 5, yy + 5)], fill=(*roof_d[:3], 120), width=1)
        yy += 9
        idx += 1
    roof_mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(roof_mask).polygon(roof_pts, fill=255)
    shingle.putalpha(ImageChops.multiply(shingle.getchannel("A"), roof_mask))
    img.alpha_composite(shingle)
    d = ImageDraw.Draw(img)
    # ridge + eave highlights
    d.line([(cx - ridge_half, ridge_y), (cx + ridge_half, ridge_y)], fill=STONE_L[:3] + (190,), width=3)
    d.line([(cx - ridge_half + 2, ridge_y + 2), (cx + ridge_half - 2, ridge_y + 2)], fill=roof_d, width=2)
    d.line([(cx - half + 2, eave_y + 1), (cx + half - 2, eave_y + 1)], fill=roof_d, width=4)
    # scalloped tile edge along the eaves
    for sx in range(cx - half + 5, cx + half - 6, 12):
        d.arc((sx, eave_y - 5, sx + 12, eave_y + 5), 0, 180, fill=roof_d, width=2)
    # left slope sheen
    d.line([(cx - half + 16, eave_y - 10), (cx - ridge_half + 10, ridge_y + 10)], fill=(255, 252, 236, 46), width=5)
    d.line([(cx + half - 16, eave_y - 10), (cx + ridge_half - 10, ridge_y + 10)], fill=(24, 26, 34, 40), width=4)
    # moss patches
    for _ in range(22):
        mx = R.randint(cx - half + 6, cx + half - 6)
        my = R.randint(ridge_y + 6, eave_y - 4)
        if roof_mask.getpixel((mx, my)) > 0:
            d.point((mx, my), fill=R.choice([(96, 122, 76, 255), (78, 104, 66, 255), (112, 134, 84, 255)]))
    # dormer
    if variant != 2:
        dx = cx + (28 if variant % 2 == 0 else -46)
        dy = ridge_y + 34
        d.polygon([(dx - 20, dy + 22), (dx + 20, dy + 22), (dx + 14, dy - 2), (dx - 14, dy - 2)],
                  fill=roof_d, outline=OUTLINE)
        outlined_rect(d, (dx - 12, dy + 8, dx + 12, dy + 28), WINDOW_D, 1)
        d.rectangle((dx - 8, dy + 11, dx + 8, dy + 25), fill=WINDOW_COL)
        d.line([(dx, dy + 11), (dx, dy + 25)], fill=WOOD_D, width=1)
    # chimney
    chx = cx - 58 if variant % 2 == 0 else cx + 44
    chy = ridge_y + 4
    outlined_rect(d, (chx, chy - 34, chx + 26, chy + 14), hx("b8ad99"), 2)
    d.rectangle((chx - 4, chy - 38, chx + 30, chy - 30), fill=hx("8d8374"), outline=OUTLINE)
    for by in range(chy - 26, chy + 10, 8):
        d.line([(chx + 2, by), (chx + 24, by)], fill=(122, 112, 98, 255), width=1)
    # eave shadow on wall
    d.rectangle((wx0 + 2, wy0 + 2, wx1 - 2, wy0 + 8), fill=(40, 40, 50, 70))
    # hanging sign
    if variant % 3 == 0:
        sx = wx0 + 6
        sy = wy0 + 46
        d.line([(sx + 20, sy - 6), (sx + 20, sy + 4)], fill=WOOD_D, width=2)
        outlined_rect(d, (sx, sy + 2, sx + 34, sy + 24), WOOD_L, 2)
        d.point((sx + 17, sy + 13), fill=hx("e8c46a"))
    # warm window spill (baked, additive-ish alpha)
    glow = new_img(w, h)
    gd = ImageDraw.Draw(glow)
    for wxp, wyp in win_positions:
        gx, gy = wxp + 15, wyp + 15
        for gr, ga in [(34, 16), (26, 24), (18, 34), (11, 46)]:
            gd.ellipse((gx - gr, gy - gr * 0.8, gx + gr, gy + gr * 0.8), fill=(255, 196, 104, ga))
    gd.ellipse((dx0 + door_w // 2 - 20, dy0 + 12, dx0 + door_w // 2 + 20, dy0 + 44), fill=(255, 196, 104, 24))
    img.alpha_composite(glow)
    return img


def draw_tree(kind="round"):
    w, h = 148, 164
    img = new_img(w, h)
    d = ImageDraw.Draw(img)
    cx = w // 2
    base_y = h - 24
    shadow_ellipse(d, cx + 6, base_y + 8, 50, 16, 66)
    if kind == "pine":
        trunk_x = cx
        d.rectangle((trunk_x - 7, base_y - 38, trunk_x + 7, base_y), fill=WOOD, outline=OUTLINE)
        layers = [(base_y - 20, 62, 32), (base_y - 58, 52, 30), (base_y - 92, 40, 26), (base_y - 122, 26, 22)]
        for by, hw, hh in layers:
            pts = [(cx - hw, by), (cx + hw, by), (cx, by - hh - 20)]
            d.polygon(pts, fill=hx("3f6b52"), outline=OUTLINE)
            d.line([(cx - hw + 6, by - 4), (cx + 2, by - hh - 8)], fill=hx("5e8f6c"), width=4)
            d.line([(cx + hw - 6, by - 4), (cx + 2, by - hh - 8)], fill=hx("2f5440"), width=3)
        return img
    trunk_h = 54 if kind != "blossom" else 46
    outlined_rect(d, (cx - 8, base_y - trunk_h, cx + 8, base_y), WOOD, 2)
    d.line([(cx - 4, base_y - trunk_h), (cx - 16, base_y - trunk_h - 26)], fill=WOOD, width=6)
    d.line([(cx + 4, base_y - trunk_h), (cx + 15, base_y - trunk_h - 24)], fill=WOOD, width=6)
    d.line([(cx - 6, base_y - 10), (cx - 16, base_y - 1)], fill=WOOD_D, width=4)
    d.line([(cx + 6, base_y - 10), (cx + 16, base_y - 1)], fill=WOOD_D, width=4)
    if kind == "autumn":
        cols = [hx("c87c3e"), hx("e0a250"), hx("eab35f"), hx("9e522e")]
    elif kind == "blossom":
        cols = [hx("e6a9bb"), hx("f2c6d2"), hx("f6dde5"), hx("c97f98")]
    else:
        cols = [hx("5e8a52"), hx("74a05e"), hx("8ab46c"), hx("365f3b")]
    blobs = [(cx - 26, base_y - trunk_h - 48, 34, 30),
             (cx + 22, base_y - trunk_h - 50, 36, 32),
             (cx - 2, base_y - trunk_h - 72, 38, 34),
             (cx - 36, base_y - trunk_h - 26, 28, 24),
             (cx + 36, base_y - trunk_h - 24, 28, 24)]
    for bx, by, rx, ry in blobs:
        outlined_ellipse(d, (bx - rx, by - ry, bx + rx, by + ry), cols[3], 2)
        d.ellipse((bx - rx + 5, by - ry + 4, bx + rx - 6, by + ry - 6), fill=cols[0])
        # scattered light clusters
        for _ in range(3):
            hx0 = bx + R.randint(-rx + 10, rx - 16)
            hy0 = by + R.randint(-ry + 8, ry - 14)
            hw = R.randint(7, 15)
            d.ellipse((hx0 - hw, hy0 - hw * 0.8, hx0 + hw, hy0 + hw * 0.7),
                      fill=R.choice(cols[1:3]))
    # leaf speckles / petals
    for _ in range(150):
        x = R.randint(cx - 62, cx + 62)
        y = R.randint(base_y - trunk_h - 104, base_y - trunk_h - 2)
        if (x - cx) ** 2 / 4000 + (y - (base_y - trunk_h - 56)) ** 2 / 3400 < 1.0:
            d.point((x, y), fill=R.choice(cols))
    # a few twigs peeking out
    for _ in range(4):
        bx = cx + R.randint(-44, 44)
        by = base_y - trunk_h - R.randint(8, 24)
        d.line([(cx, by), (bx, by - R.randint(6, 16))], fill=WOOD_D, width=2)
    for _ in range(18):
        d.point((R.randint(cx - 50, cx + 50), R.randint(base_y - 20, base_y + 8)),
                fill=R.choice([hx("e4b96a"), hx("d4867e"), hx("f2e7cf")]))
    return img


STALL_SCHEMES = {
    "stall_blue": (hx("4e7ba3"), hx("e9ddc0")),
    "stall_coral": (hx("c26455"), hx("f0e6cd")),
    "stall_green": (hx("5f8a68"), hx("eadfc3")),
    "stall_plum": (hx("8b5f7d"), hx("eee2c8")),
}


def draw_stall(name):
    col_a, col_b = STALL_SCHEMES[name]
    w, h = 120, 150
    img = new_img(w, h)
    d = ImageDraw.Draw(img)
    cx = w // 2
    base_y = h - 20
    shadow_ellipse(d, cx + 4, base_y + 6, 46, 13, 64)
    # counter and shelves
    outlined_rect(d, (18, base_y - 62, 102, base_y), WOOD, 2)
    d.rectangle((22, base_y - 58, 98, base_y - 40), fill=WOOD_L)
    for i in range(26, 96, 12):
        d.line([(i, base_y - 58), (i, base_y - 41)], fill=WOOD_D, width=1)
    d.rectangle((22, base_y - 38, 98, base_y - 4), fill=(118, 83, 56, 255))
    # goods
    goods = [hx("d9635d"), hx("e0b24f"), hx("7fae69"), hx("8a6fb0"), hx("e6dfc4")]
    for i in range(26, 96, 10):
        gcol = R.choice(goods)
        d.rectangle((i, base_y - 36, i + 7, base_y - 26), fill=gcol, outline=(70, 54, 44, 255))
        d.point((i + 3, base_y - 33), fill=(255, 255, 240, 130))
    # posts
    outlined_rect(d, (16, base_y - 112, 22, base_y - 58), WOOD, 1)
    outlined_rect(d, (98, base_y - 112, 104, base_y - 58), WOOD, 1)
    # awning (striped, scalloped)
    top_y = base_y - 128
    bot_y = base_y - 94
    pts = [(2, bot_y), (12, top_y), (108, top_y), (118, bot_y)]
    d.polygon(pts, fill=col_a, outline=OUTLINE)
    stripes = 9
    for i in range(stripes):
        x0 = 12 + i * (96 / stripes)
        x1 = 12 + (i + 1) * (96 / stripes)
        if i % 2 == 0:
            d.polygon([(x0 + 2, top_y + 2), (x1 + 2, top_y + 2),
                       (x1 - 0.2, bot_y - 2), (x0 - 0.2, bot_y - 2)], fill=col_b)
    d.line([(2, bot_y), (118, bot_y)], fill=OUTLINE, width=2)
    for i in range(8):
        x0 = 2 + i * 14.5
        d.arc((x0, bot_y - 5, x0 + 14.5, bot_y + 7), 0, 180, fill=OUTLINE, width=2)
    d.line([(12, top_y + 2), (108, top_y + 2)], fill=(255, 255, 244, 80), width=2)
    # little hanging lamp
    d.line([(104, bot_y), (104, bot_y + 8)], fill=OUTLINE, width=1)
    d.rectangle((101, bot_y + 8, 107, bot_y + 16), fill=WINDOW_D, outline=OUTLINE)
    d.point((104, bot_y + 12), fill=WINDOW_COL)
    return img


def draw_fountain_frames():
    w, h = 220, 200
    frames = []
    base_y = h - 24
    for f in range(6):
        img = new_img(w, h)
        d = ImageDraw.Draw(img)
        cx = w // 2
        shadow_ellipse(d, cx + 4, base_y + 6, 82, 22, 76)
        # basin
        outlined_ellipse(d, (18, base_y - 66, 202, base_y + 2), (166, 158, 143, 255), 3)
        d.ellipse((24, base_y - 60, 196, base_y - 2), fill=(132, 124, 112, 255))
        d.ellipse((31, base_y - 56, 189, base_y - 5), fill=(78, 128, 138, 255))
        # water
        for i in range(3):
            rad = 62 - i * 16
            d.arc((cx - rad, base_y - 55 - (rad * 0.36), cx + rad, base_y - 55 + (rad * 0.16)),
                  200 + f * 18 + i * 40, 340 + f * 18 + i * 40, fill=(150, 208, 206, 190), width=2)
        for _ in range(8):
            sx = cx + R.randint(-62, 62)
            sy = base_y - 44 + R.randint(-8, 16)
            d.point((sx, sy), fill=(210, 240, 232, 200))
        # rim blocks
        for a in range(0, 360, 24):
            bx = cx + int(math.cos(math.radians(a)) * 87)
            by = base_y - 33 + int(math.sin(math.radians(a)) * 31)
            d.rectangle((bx - 5, by - 3, bx + 5, by + 3), fill=(192, 183, 165, 255), outline=(112, 104, 92, 255))
        # pedestal
        outlined_rect(d, (cx - 14, base_y - 102, cx + 14, base_y - 56), (176, 166, 148, 255), 2)
        d.rectangle((cx - 18, base_y - 62, cx + 18, base_y - 52), fill=(198, 188, 170, 255), outline=OUTLINE)
        d.ellipse((cx - 26, base_y - 112, cx + 26, base_y - 84), fill=(160, 151, 135, 255), outline=OUTLINE)
        # frog statue (eyes, legs, smile)
        d.ellipse((cx - 17, base_y - 129, cx + 17, base_y - 102), fill=(96, 154, 96, 255), outline=OUTLINE)
        d.ellipse((cx - 15, base_y - 126, cx + 15, base_y - 112), fill=(112, 172, 108, 255))
        for ex in (-8, 8):
            d.ellipse((cx + ex - 4, base_y - 130, cx + ex + 4, base_y - 122), fill=(232, 238, 204, 255), outline=OUTLINE)
            d.point((cx + ex, base_y - 127), fill=(38, 38, 42, 255))
        d.arc((cx - 9, base_y - 117, cx + 9, base_y - 104), 12, 168, fill=(56, 92, 58, 255), width=2)
        d.line([(cx - 14, base_y - 106), (cx - 20, base_y - 100)], fill=(72, 124, 76, 255), width=3)
        d.line([(cx + 14, base_y - 106), (cx + 20, base_y - 100)], fill=(72, 124, 76, 255), width=3)
        # water jets (animated droplets)
        for side in (-1, 1):
            for k in range(5):
                t = (k + 1) / 6
                jx = cx + side * int(18 + 34 * t)
                jy = base_y - 118 - int(28 * 4 * t * (1 - t)) + ((f * 2 + k) % 3)
                d.point((jx, jy), fill=(196, 234, 232, 210))
                d.point((jx, jy + 1), fill=(150, 200, 204, 170))
        # lily pads
        d.ellipse((cx - 54, base_y - 44, cx - 36, base_y - 36), fill=(76, 132, 76, 255), outline=(52, 92, 56, 255))
        d.ellipse((cx + 30, base_y - 34, cx + 48, base_y - 27), fill=(86, 142, 80, 255), outline=(52, 92, 56, 255))
        d.point((cx + 39, base_y - 33), fill=(236, 214, 240, 255))
        # two original ducks on the basin water (baked, gentle bob)
        for di, (dxp, dyp, flip) in enumerate([(cx - 44, base_y - 30, 1), (cx + 42, base_y - 24, -1)]):
            bob = 1 if (f + di) % 4 < 2 else 0
            px = dxp + flip * 0
            py = dyp + bob
            d.ellipse((px - 60, py + 4, px - 34, py + 10), outline=(166, 216, 212, 160), width=1)
            d.ellipse((px + 18, py + 4, px + 44, py + 10), outline=(166, 216, 212, 160), width=1)
            # body
            d.ellipse((px - 9, py - 6, px + 9, py + 3), fill=(240, 236, 220, 255), outline=OUTLINE)
            d.ellipse((px + 4, py - 12, px + 13, py - 4), fill=(248, 244, 228, 255), outline=OUTLINE)
            d.point((px + 9, py - 10), fill=OUTLINE)
            d.polygon([(px + 12, py - 9), (px + 17, py - 7), (px + 12, py - 6)], fill=(224, 158, 64, 255))
            d.point((px - 3, py - 2), fill=(200, 194, 176, 255))
        frames.append(img)
    return frames


def draw_lamp():
    w, h = 36, 124
    img = new_img(w, h)
    d = ImageDraw.Draw(img)
    cx = w // 2
    base_y = h - 14
    shadow_ellipse(d, cx + 2, base_y + 4, 14, 5, 76)
    d.rectangle((cx - 8, base_y - 5, cx + 8, base_y), fill=(84, 78, 72, 255), outline=OUTLINE)
    d.rectangle((cx - 3, base_y - 64, cx + 3, base_y - 4), fill=(66, 62, 68, 255), outline=OUTLINE)
    d.rectangle((cx - 6, base_y - 38, cx + 6, base_y - 34), fill=(96, 88, 80, 255), outline=OUTLINE)
    # lantern
    top = base_y - 104
    d.polygon([(cx - 12, top + 10), (cx + 12, top + 10), (cx + 15, top + 30),
               (cx + 10, top + 46), (cx - 10, top + 46), (cx - 15, top + 30)],
              fill=(52, 50, 58, 255), outline=OUTLINE)
    d.polygon([(cx - 9, top + 14), (cx + 9, top + 14), (cx + 10, top + 30),
               (cx + 6, top + 40), (cx - 6, top + 40), (cx - 10, top + 30)], fill=WINDOW_COL)
    d.point((cx - 4, top + 20), fill=(255, 247, 205, 255))
    d.point((cx + 4, top + 26), fill=(255, 247, 205, 255))
    d.line([(cx, top + 14), (cx, top + 40)], fill=(84, 68, 50, 255), width=1)
    d.polygon([(cx - 15, top + 10), (cx + 15, top + 10), (cx, top + 2)], fill=(66, 62, 60, 255), outline=OUTLINE)
    d.point((cx, top - 1), fill=(218, 186, 116, 255))
    return img


def draw_glow():
    w = 128
    yy, xx = np.mgrid[0:w, 0:w]
    r = np.sqrt((xx - w / 2) ** 2 + (yy - w / 2) ** 2) / (w / 2)
    a = np.clip(1.0 - r, 0.0, 1.0) ** 2.2
    arr = np.zeros((w, w, 4), dtype=np.uint8)
    arr[..., 0] = 255
    arr[..., 1] = 211
    arr[..., 2] = 138
    arr[..., 3] = (a * 160).astype(np.uint8)
    Image.fromarray(arr).save(os.path.join(OUT, "glow.png"))


def draw_bench():
    w, h = 116, 64
    img = new_img(w, h)
    d = ImageDraw.Draw(img)
    cx = w // 2
    base_y = h - 12
    shadow_ellipse(d, cx, base_y + 5, 48, 9, 62)
    # back
    d.rectangle((14, base_y - 40, 102, base_y - 26), fill=WOOD, outline=OUTLINE)
    for y in range(base_y - 38, base_y - 27, 4):
        d.line([(16, y), (100, y)], fill=WOOD_D, width=1)
    # seat
    d.rectangle((8, base_y - 22, 108, base_y - 12), fill=WOOD_L, outline=OUTLINE)
    for x in (16, 48, 80):
        d.line([(x, base_y - 22), (x, base_y - 12)], fill=WOOD_D, width=2)
    # arms/legs
    for x in (14, 100):
        d.rectangle((x - 2, base_y - 34, x + 2, base_y + 2), fill=(60, 60, 66, 255), outline=OUTLINE)
        d.line([(x - 6, base_y - 30), (x + 6, base_y - 30)], fill=(60, 60, 66, 255), width=2)
    return img


def draw_planter():
    w, h = 58, 48
    img = new_img(w, h)
    d = ImageDraw.Draw(img)
    cx, base_y = w // 2, h - 8
    shadow_ellipse(d, cx + 2, base_y + 4, 24, 6, 54)
    d.polygon([(8, base_y - 20), (50, base_y - 20), (46, base_y), (12, base_y)],
              fill=(126, 98, 74, 255), outline=OUTLINE)
    d.rectangle((8, base_y - 22, 50, base_y - 16), fill=WOOD_L, outline=OUTLINE)
    for _ in range(9):
        fx = R.randint(14, 44)
        fy = R.randint(base_y - 40, base_y - 24)
        d.line([(fx, fy + 4), (fx, base_y - 21)], fill=(67, 103, 61, 255), width=1)
        d.point((fx, fy), fill=R.choice([hx("e6a0b2"), hx("f0d06a"), hx("f1ead6"), hx("cb7f9c")]))
        d.point((fx + 1, fy), fill=R.choice([hx("e6a0b2"), hx("f0d06a"), hx("f1ead6")]))
    return img


def draw_notice():
    w, h = 64, 82
    img = new_img(w, h)
    d = ImageDraw.Draw(img)
    base_y = h - 8
    shadow_ellipse(d, 32, base_y + 4, 22, 5, 58)
    for x in (20, 44):
        d.rectangle((x - 2, base_y - 60, x + 2, base_y), fill=WOOD_D, outline=OUTLINE)
    outlined_rect(d, (8, base_y - 74, 56, base_y - 36), WOOD, 2)
    d.rectangle((12, base_y - 70, 52, base_y - 40), fill=(196, 174, 132, 255))
    d.rectangle((16, base_y - 66, 33, base_y - 48), fill=(240, 235, 218, 255), outline=(150, 138, 112, 255))
    d.rectangle((36, base_y - 66, 48, base_y - 52), fill=(226, 214, 188, 255), outline=(150, 138, 112, 255))
    d.point((18, base_y - 64), fill=(120, 100, 80, 255))
    d.point((38, base_y - 63), fill=(120, 100, 80, 255))
    return img


def draw_crate():
    img = new_img(32, 36)
    d = ImageDraw.Draw(img)
    base_y = 30
    shadow_ellipse(d, 18, base_y + 4, 13, 4, 54)
    d.rectangle((5, base_y - 24, 27, base_y), fill=WOOD_L, outline=OUTLINE)
    for y in (base_y - 20, base_y - 12, base_y - 4):
        d.line([(6, y), (26, y)], fill=WOOD_D, width=2)
    d.line([(6, base_y - 24), (26, base_y)], fill=WOOD_D, width=1)
    d.point((10, base_y - 20), fill=(220, 190, 130, 255))
    return img


def draw_barrel():
    img = new_img(28, 36)
    d = ImageDraw.Draw(img)
    base_y = 30
    shadow_ellipse(d, 15, base_y + 4, 11, 4, 54)
    d.ellipse((4, base_y - 26, 24, base_y - 16), fill=(142, 102, 66, 255), outline=OUTLINE)
    d.rectangle((4, base_y - 21, 24, base_y), fill=(126, 88, 58, 255), outline=OUTLINE)
    d.rectangle((3, base_y - 14, 25, base_y - 10), fill=(76, 66, 60, 255))
    d.rectangle((3, base_y - 4, 25, base_y), fill=(76, 66, 60, 255))
    d.ellipse((7, base_y - 24, 21, base_y - 17), fill=(160, 118, 76, 255))
    return img


def draw_fence():
    w, h = 104, 58
    img = new_img(w, h)
    d = ImageDraw.Draw(img)
    base_y = h - 12
    shadow_ellipse(d, 52, base_y + 5, 46, 6, 56)
    for x in (12, 50, 88):
        outlined_rect(d, (x - 3, base_y - 34, x + 3, base_y), WOOD, 1)
        d.point((x, base_y - 36), fill=WOOD_L)
    for y in (base_y - 28, base_y - 16):
        d.rectangle((6, y, 98, y + 5), fill=WOOD_L, outline=OUTLINE)
        for x in range(12, 94, 20):
            d.line([(x, y + 1), (x + 7, y + 1)], fill=(255, 246, 220, 90), width=1)
    for _ in range(7):
        d.point((R.randint(10, 94), R.randint(base_y - 26, base_y - 2)), fill=R.choice([hx("709457"), hx("e0b06a")]))
    return img


def draw_hedge():
    w, h = 104, 62
    img = new_img(w, h)
    d = ImageDraw.Draw(img)
    base_y = h - 12
    shadow_ellipse(d, 52, base_y + 5, 46, 7, 56)
    blobs = [(26, base_y - 18, 22, 18), (52, base_y - 24, 26, 20), (78, base_y - 18, 22, 18)]
    for bx, by, rx, ry in blobs:
        outlined_ellipse(d, (bx - rx, by - ry, bx + rx, by + ry), hx("3d653f"), 2)
        d.ellipse((bx - rx + 3, by - ry + 3, bx + rx - 3, by + ry - 3), fill=hx("527a4a"))
        for _ in range(3):
            hx0 = bx + R.randint(-rx + 6, rx - 8)
            hy0 = by + R.randint(-ry + 5, ry - 8)
            d.ellipse((hx0 - 5, hy0 - 4, hx0 + 5, hy0 + 4), fill=hx("669058"))
    for _ in range(20):
        d.point((R.randint(8, 96), R.randint(base_y - 36, base_y - 2)), fill=R.choice([hx("7da169"), hx("36573a"), hx("e3c26d")]))
    return img


def draw_cat():
    img = new_img(30, 22)
    d = ImageDraw.Draw(img)
    base_y = 18
    shadow_ellipse(d, 15, base_y + 2, 11, 3, 54)
    d.ellipse((6, base_y - 12, 24, base_y), fill=(196, 134, 74, 255), outline=OUTLINE)
    d.ellipse((19, base_y - 12, 27, base_y - 4), fill=(210, 150, 88, 255), outline=OUTLINE)
    d.point((23, base_y - 9), fill=OUTLINE)
    d.line([(7, base_y - 5), (2, base_y - 2)], fill=(176, 112, 62, 255), width=3)
    d.point((9, base_y - 8), fill=(226, 176, 112, 255))
    return img


def draw_duck():
    img = new_img(22, 18)
    d = ImageDraw.Draw(img)
    base_y = 14
    d.ellipse((3, base_y - 9, 17, base_y), fill=(238, 234, 218, 255), outline=OUTLINE)
    d.ellipse((12, base_y - 14, 20, base_y - 6), fill=(246, 242, 226, 255), outline=OUTLINE)
    d.polygon([(19, base_y - 11), (24, base_y - 9), (19, base_y - 8)], fill=(224, 158, 64, 255))
    d.point((16, base_y - 12), fill=OUTLINE)
    d.point((8, base_y - 4), fill=(202, 196, 178, 255))
    return img


def write_layout(meta):
    props = []
    # houses (base y = front wall / steps)
    houses = [
        ("house_blue", 300, 388), ("house_red", 640, 312), ("house_green", 1090, 402),
        ("house_plum", 1390, 660), ("house_teal", 255, 892), ("house_orange", 1200, 902),
    ]
    for t, x, y in houses:
        props.append({"type": t, "x": x, "y": y})
    for t, x, y in [
        ("tree_round", 430, 470), ("tree_round", 930, 330), ("tree_autumn", 1265, 340),
        ("tree_round", 1460, 810), ("tree_pine", 470, 868), ("tree_autumn", 710, 890),
        ("tree_blossom", 840, 270), ("tree_round", 170, 500), ("tree_pine", 1550, 500),
        ("tree_round", 1290, 760), ("tree_blossom", 1180, 852),
    ]:
        props.append({"type": t, "x": x, "y": y})
    for t, x, y in [
        ("stall_blue", 570, 618), ("stall_coral", 1050, 438),
        ("stall_green", 1120, 672), ("stall_plum", 672, 742),
    ]:
        props.append({"type": t, "x": x, "y": y})
    lamps = [(500, 648), (950, 650), (716, 400), (1150, 512)]
    for x, y in lamps:
        props.append({"type": "lamp", "x": x, "y": y})
    for t, x, y in [
        ("bench", 932, 588), ("bench", 648, 500), ("bench", 1315, 552),
        ("planter", 472, 420), ("planter", 762, 654), ("planter", 1050, 712),
        ("planter", 352, 706), ("planter", 1178, 482),
        ("crate", 604, 632), ("crate", 1090, 690), ("barrel", 650, 748),
        ("notice", 772, 566), ("cat", 938, 604),
        ("fence", 208, 470), ("fence", 1432, 380), ("fence", 1032, 918),
        ("hedge", 562, 222), ("hedge", 1290, 300),
    ]:
        props.append({"type": t, "x": x, "y": y})
    data = {
        "town": [TOWN_W, TOWN_H],
        "fountain": {"x": 812, "y": 568},
        "lamps": [{"x": x, "y": y} for x, y in lamps],
        "props": props,
        "meta": meta,
    }
    with open(os.path.join(OUT, "layout.json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)


def main():
    os.makedirs(OUT, exist_ok=True)
    low = make_lowland()
    draw_ground(low)
    meta = {}
    for name in HOUSE_SCHEMES:
        img = draw_house(name)
        img.save(os.path.join(OUT, name + ".png"))
        meta[name] = {"file": name + ".png", "ax": img.width // 2, "ay": img.height - 32}
        print(name, img.size)
    for kind, name in [("round", "tree_round"), ("pine", "tree_pine"),
                       ("autumn", "tree_autumn"), ("blossom", "tree_blossom")]:
        img = draw_tree(kind)
        img.save(os.path.join(OUT, name + ".png"))
        meta[name] = {"file": name + ".png", "ax": img.width // 2, "ay": img.height - 24}
    for name in STALL_SCHEMES:
        img = draw_stall(name)
        img.save(os.path.join(OUT, name + ".png"))
        meta[name] = {"file": name + ".png", "ax": img.width // 2, "ay": img.height - 20}
    for i, frame in enumerate(draw_fountain_frames()):
        frame.save(os.path.join(OUT, f"fountain_{i}.png"))
    meta["fountain"] = {"frames": 6, "ax": 110, "ay": 176}
    lamp = draw_lamp()
    lamp.save(os.path.join(OUT, "lamp.png"))
    meta["lamp"] = {"file": "lamp.png", "ax": lamp.width // 2, "ay": lamp.height - 14}
    draw_glow()
    for name, img in [("bench", draw_bench()), ("planter", draw_planter()),
                      ("notice", draw_notice()), ("crate", draw_crate()),
                      ("barrel", draw_barrel()), ("cat", draw_cat()),
                      ("fence", draw_fence()), ("hedge", draw_hedge())]:
        img.save(os.path.join(OUT, name + ".png"))
        meta[name] = {"file": name + ".png", "ax": img.width // 2,
                      "ay": img.height - (12 if name in ("fence", "hedge") else 8)}
    write_layout(meta)
    print("ART_OK", len(meta), "types")


if __name__ == "__main__":
    main()
