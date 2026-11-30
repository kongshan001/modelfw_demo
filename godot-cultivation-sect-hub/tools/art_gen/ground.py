"""回焰坪 · 1080x2400 background: dawn sky, mountain mist, stone plaza.

Original procedural painting; no reference-game pixels are sampled.
"""
from __future__ import annotations

import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from kit import (DAWN, DAWN_HI, GOLD, GOLD_HI, INK, INK_SOFT, JADE, JADE_DEEP,
                 LEAF_GOLD, MIST, MIST_HI, MOSS, MOSS_HI, MOSS_LO, OUTLINE,
                 PAPER_LO, SKY_LOW, SKY_MID, SKY_TOP, STONE, STONE_DEEP,
                 STONE_HI, STONE_LO, TILE, TILE_DEEP, TILE_LO, WATER_DEEP,
                 Fig, bez, glow_layer, grain, mix, rgba, save, wobble_outline)

W, H = 1080, 2400
S = 2

PLAZA_TOP = [(0, 790), (0, 770), (120, 756), (300, 748), (780, 748),
             (960, 756), (1080, 770), (1080, 790)]
PLAZA_BOTTOM = [(1080, 2400), (0, 2400)]


def vgrad(size, top, mid, low, split=0.62):
    w, h = size
    arr = np.zeros((h, w, 4), dtype=np.uint8)
    for y in range(h):
        t = y / max(1, h - 1)
        if t < split:
            c = mix(top, mid, t / split)
        else:
            c = mix(mid, low, (t - split) / (1 - split))
        arr[y, :, :] = c
    return Image.fromarray(arr, "RGBA")


def soft_blob(img, cx, cy, rx, ry, color, a=60, blur=40):
    w, h = img.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=rgba(color, a))
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    img.alpha_composite(layer)


def ridge(points_y, color, base_y, w, alpha=255):
    """Mountain silhouette polygon; points_y = [(x,y),...] ridge line."""
    img = Image.new("RGBA", (w * 3, 900 * 3), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = [(x * 3, y * 3) for x, y in points_y]
    poly = pts + [(w * 3, base_y * 3), (0, base_y * 3)]
    d.polygon(poly, fill=rgba(color, alpha))
    return img.resize((w, 900), Image.LANCZOS)


def build_sky(base):
    sky = vgrad((W, 900), SKY_TOP, SKY_MID, SKY_LOW, 0.70)
    base.paste(sky, (0, 0), sky)

    # sun glow upper-left (dawn key light)
    soft_blob(base, 250, 300, 350, 265, DAWN_HI, 118, 90)
    soft_blob(base, 250, 300, 165, 125, DAWN_HI, 145, 45)

    # thin dawn cloud bands
    for (cx, cy, rx, ry, a) in [(780, 260, 330, 26, 52), (380, 420, 420, 22, 48),
                                (900, 470, 300, 18, 40), (180, 520, 260, 16, 30)]:
        soft_blob(base, cx, cy, rx, ry, MIST_HI, a, 22)

    # far mountain layers
    far = [(0, 520), (90, 470), (170, 500), (260, 440), (330, 470), (420, 420),
           (520, 466), (610, 430), (700, 470), (800, 428), (900, 470),
           (990, 446), (1080, 480)]
    r1 = ridge(far, mix(MIST, TILE_LO, 0.14), 620, W, 190)
    base.alpha_composite(r1, (0, 40))

    mid = [(0, 570), (110, 520), (210, 556), (310, 500), (400, 540), (520, 492),
           (640, 540), (760, 500), (860, 542), (970, 512), (1080, 548)]
    r2 = ridge(mid, mix(MIST, TILE_DEEP, 0.30), 660, W, 230)
    base.alpha_composite(r2, (0, 60))

    near = [(0, 640), (80, 610), (170, 632), (260, 596), (360, 624), (470, 592),
            (600, 626), (710, 598), (820, 628), (940, 606), (1080, 636)]
    r3 = ridge(near, mix(JADE_DEEP, TILE_DEEP, 0.45), 760, W, 250)
    base.alpha_composite(r3, (0, 70))

    # distant pagoda hints in the mist (original silhouettes)
    for (px, py, sc, a) in [(128, 566, 0.9, 120), (948, 548, 1.05, 110)]:
        layer = Image.new("RGBA", (200, 260), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        col = rgba(TILE_DEEP, a)
        d.rectangle([px if False else 92, 214, 108, 252], fill=col)
        for i, (yy, hw) in enumerate([(150, 34), (176, 48), (204, 62)]):
            d.polygon([(100 - hw, yy + 18), (100, yy), (100 + hw, yy + 18)], fill=col)
            d.line([(100 - hw, yy + 18), (100 + hw, yy + 18)], fill=col, width=3)
        img = layer.resize((int(200 * sc), int(260 * sc)), Image.LANCZOS)
        img = img.filter(ImageFilter.GaussianBlur(2.2))
        base.alpha_composite(img, (px - img.width // 2, py - img.height + 40))

    # birds
    bd = ImageDraw.Draw(base)
    for (bx, by, s_) in [(700, 300, 1.0), (746, 322, 0.8), (816, 282, 0.7)]:
        for side in (-1, 1):
            bd.arc([bx + side * 12 * s_ - 10 * s_, by - 8 * s_,
                    bx + side * 12 * s_ + 10 * s_, by + 8 * s_],
                   200 if side < 0 else 340, 340 if side < 0 else 480,
                   fill=rgba(INK_SOFT, 80), width=2)
    return base


def courtyard_mask():
    m = Image.new("L", (W * S, H * S), 255)
    return m


def build_plaza(base):
    rng = random.Random(20261129)
    fig = Fig(W, H, s=S)
    # stone base fill
    fig.poly(PLAZA_TOP + PLAZA_BOTTOM, fill=STONE)

    # perspective flagstone grid (rows grow toward the viewer)
    y = 756.0
    row = 0
    while y < 2390:
        rh = 34 + (y - 740) * 0.030
        n = 11 if row % 2 == 0 else 12
        x0, x1 = -30, 1110
        cw = (x1 - x0) / n
        for i in range(n):
            tx0 = x0 + i * cw + (0 if row % 2 == 0 else cw * 0.5)
            tx1 = tx0 + cw
            if tx1 < -20 or tx0 > 1100:
                continue
            j = rng.randint(-5, 5)
            col = mix(STONE, STONE_HI if j > 0 else STONE_LO, abs(j) / 22)
            top = y + rng.uniform(-1.0, 1.0)
            bot = y + rh + rng.uniform(-1.0, 1.0)
            pts = [(tx0 + 1, top), (tx1 - 1, top + 0.6), (tx1, bot), (tx0, bot - 0.8)]
            fig.poly(pts, fill=col)
            # bevel: lit top edge, shaded lower-right (soft, low contrast)
            fig.line([pts[0], pts[1]], fill=rgba(STONE_HI, 110), width=1.1)
            fig.line([pts[1], pts[2]], fill=rgba(STONE_LO, 70), width=1.0)
            fig.line([pts[2], pts[3]], fill=rgba(STONE_DEEP, 60), width=1.1)
            if rng.random() < 0.05:
                cx = (tx0 + tx1) / 2
                cy = (top + bot) / 2
                fig.line([(cx - 12, cy), (cx + 2, cy + 5), (cx + 18, cy + 1)],
                         fill=rgba(STONE_DEEP, 50), width=1.0)
        y += rh
        row += 1

    # central avenue: slightly warmer, lit paving
    fig.poly([(390, 800), (690, 800), (750, 1220), (720, 1700), (660, 1960),
              (420, 1960), (360, 1700), (330, 1220)],
             fill=rgba(DAWN, 26))
    # faint carved ring frames the pond focal point
    for rr, ry, a in [(342, 168, 56), (320, 156, 34)]:
        fig.ellipse(540, 1368, rr, ry, outline=rgba(STONE_HI, a), width=2.4)
    for k in range(12):
        import math as _m
        ang = k * _m.tau / 12
        mx = 540 + _m.cos(ang) * 331
        my = 1368 + _m.sin(ang) * 162
        fig.circle(mx, my, 5.2, fill=rgba(STONE_LO, 90))
        fig.circle(mx - 1, my - 1, 2.2, fill=rgba(STONE_HI, 120))

    # moss along joints / edges (low contrast, warm green)
    for _ in range(90):
        cx = rng.uniform(60, 1020)
        cy = rng.uniform(700, 2010)
        if 300 < cx < 780 and 1180 < cy < 1580:
            continue
        rx = rng.uniform(8, 34)
        ry = rng.uniform(3, 10)
        fig.ellipse(cx, cy, rx, ry, fill=rgba(MOSS, rng.randint(18, 48)))
        if rng.random() < 0.4:
            fig.ellipse(cx + rx * 0.4, cy + 1, rx * 0.4, ry * 0.5,
                        fill=rgba(MOSS_HI, rng.randint(16, 30)))

    # scattered fallen leaves
    for _ in range(60):
        cx = rng.uniform(80, 1000)
        cy = rng.uniform(760, 2020)
        c = LEAF_GOLD if rng.random() < 0.35 else MOSS_LO
        ang = rng.uniform(0, 3.14)
        L = rng.uniform(5, 11)
        fig.line([(cx, cy), (cx + math.cos(ang) * L, cy + math.sin(ang) * L)],
                 fill=rgba(c, rng.randint(45, 90)), width=rng.uniform(1.2, 2.2))

    # apply courtyard mask
    floor = fig.result(W, H)
    mask = courtyard_mask().resize((W, H), Image.LANCZOS)
    alpha = floor.getchannel("A").point(lambda v: v)
    from PIL import ImageChops
    floor.putalpha(ImageChops.multiply(alpha, mask))

    # ambient occlusion around pond + building footprints
    shade = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shade)
    sd.ellipse([540 - 350, 1370 - 215, 540 + 350, 1370 + 215],
               fill=rgba(TILE_DEEP, 34))
    for (cx, cy, rx, ry) in [(540, 800, 330, 70), (240, 1260, 210, 46),
                             (840, 1330, 240, 50), (250, 1700, 230, 46),
                             (840, 1760, 200, 44)]:
        sd.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=rgba(INK, 30))
    shade = shade.filter(ImageFilter.GaussianBlur(22))
    base.alpha_composite(shade)
    base.alpha_composite(floor)
    return base


def build_walls(base):
    """Rear/side retaining walls + stone rim, original sect-courtyard language."""
    fig = Fig(W, H, s=S)
    # rear wall band (center hidden by the main hall; reads as sect enclosure)
    for x0, x1 in [(-20, 360), (720, 1100)]:
        top = 690
        fig.poly([(x0, top + 24), (x1, top + 10), (x1, top + 78), (x0, top + 96)],
                 fill=STONE_LO)
        fig.poly([(x0, top + 10), (x1, top - 4), (x1, top + 26), (x0, top + 42)],
                 fill=TILE_LO)
        fig.line([(x0, top + 10), (x1, top - 4)], fill=TILE_DEEP, width=3)
        fig.line([(x0, top + 42), (x1, top + 26)], fill=rgba(STONE_HI, 120), width=1.6)
        # wall blocks
        for i in range(7):
            bx = x0 + (x1 - x0) * i / 6.0
            fig.line([(bx, top + 20), (bx, top + 92)], fill=rgba(STONE_DEEP, 80), width=1.2)
        # tile caps with tiny upturn at the ends
        caps = bez((x0 - 8, top + 6), ((x0 + x1) / 2, top - 18), (x1 + 8, top - 8), 14)
        fig.line(caps, fill=TILE_DEEP, width=9)
        fig.line(caps, fill=TILE, width=5)

    # side walls (low, mossy, partly broken)
    for side in (-1, 1):
        x = 44 if side < 0 else 1036
        fig.poly([(x - 16, 860), (x + 16, 860), (x + 16, 1880), (x - 16, 1910)],
                 fill=STONE_LO)
        fig.poly([(x - 24, 856), (x + 24, 856), (x + 24, 882), (x - 24, 890)],
                 fill=TILE_LO)
        fig.line([(x, 860), (x, 1890)], fill=rgba(STONE_DEEP, 80), width=1.4)
        for i in range(18):
            yy = 900 + i * 54
            fig.line([(x - 14, yy), (x + 14, yy)], fill=rgba(STONE_DEEP, 55), width=1.0)
        for i in range(8):
            yy = 910 + i * 110
            fig.ellipse(x + (12 if side > 0 else -12), yy, 9, 18,
                        fill=rgba(MOSS, 48))

    # wide two-step terrace between pond courtyard and the lower field/gate level
    for i, (yy, inset, hgt) in enumerate([(1584, 40, 26), (1612, 18, 28)]):
        fig.poly([(98 + inset, yy), (982 - inset, yy),
                  (982 - inset + 8, yy + hgt), (98 + inset - 8, yy + hgt)],
                 fill=mix(STONE, STONE_LO, 0.10 + i * 0.10))
        fig.line([(98 + inset, yy), (982 - inset, yy)],
                 fill=rgba(STONE_HI, 190), width=2.4)
        fig.line([(98 + inset - 8, yy + hgt), (982 - inset + 8, yy + hgt)],
                 fill=rgba(STONE_DEEP, 120), width=2.0)
        for k in range(6):
            mx = 130 + k * 155 + i * 30
            fig.ellipse(mx, yy + 4, 12, 4, fill=rgba(MOSS, 60))
        for k in range(1, 10):
            x = 98 + inset + (884 - inset * 2) * k / 10
            fig.line([(x, yy + 4), (x + 3, yy + hgt - 3)],
                     fill=rgba(STONE_DEEP, 45), width=1.0)

    # south lower steps out of the plaza
    for i, (yy, inset) in enumerate([(1938, 0), (1968, 18), (1998, 40)]):
        fig.poly([(260 + inset, yy), (820 - inset, yy),
                  (820 - inset - 18, yy + 24), (260 + inset + 18, yy + 24)],
                 fill=mix(STONE, STONE_LO, i * 0.22))
        fig.line([(260 + inset, yy), (820 - inset, yy)],
                 fill=rgba(STONE_HI, 160), width=2)

    # rim stones around the courtyard edge
    rng = random.Random(44)
    for side_pts in (PLAZA_TOP[1:4], PLAZA_TOP[4:7]):
        for i in range(len(side_pts) - 1):
            (ax, ay), (bx, by) = side_pts[i], side_pts[i + 1]
            for k in range(4):
                t = (k + 0.5) / 4
                cx = ax + (bx - ax) * t
                cy = ay + (by - ay) * t
                fig.ellipse(cx, cy + 4, 13 + rng.uniform(-3, 3), 7,
                            fill=mix(STONE_LO, STONE_DEEP, rng.random() * 0.4))

    img = fig.result(W, H)
    base.alpha_composite(img)
    return base


def build_foreground(base):
    img = base.copy()
    # cool shadow falling from the right side (opposite the dawn key)
    soft_blob(img, 1060, 1500, 220, 620, TILE_DEEP, 34, 70)
    soft_blob(img, 40, 1600, 180, 480, TILE_DEEP, 24, 70)
    # warm dawn pool on upper-left plaza
    soft_blob(img, 350, 900, 380, 200, DAWN, 34, 80)

    # bottom UI legibility gradient + vignette
    w, h = img.size
    grad = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(grad)
    for y in range(1880, h):
        t = (y - 1880) / (h - 1880)
        d.line([(0, y), (w, y)], fill=rgba(INK, int(6 + 92 * t ** 1.6)))
    img.alpha_composite(grad)
    # side vignette
    vg = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vg)
    for i in range(90):
        a = int(30 * (1 - i / 90))
        vd.line([(i, 0), (i, h)], fill=rgba(INK, a))
        vd.line([(w - 1 - i, 0), (w - 1 - i, h)], fill=rgba(INK, a))
    img.alpha_composite(vg)
    return img


def build(path):
    base = Image.new("RGBA", (W, H), (0, 0, 0, 255))
    build_sky(base)
    # mist band between mountains and courtyard
    for (cx, cy, rx, ry, a) in [(540, 700, 560, 70, 120), (240, 720, 300, 44, 80),
                                (880, 690, 300, 40, 80)]:
        soft_blob(base, cx, cy, rx, ry, MIST_HI, a, 30)
    build_plaza(base)
    build_walls(base)
    # warm dawn wash across the upper plaza (soft, no hard edges)
    warm = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    wd = ImageDraw.Draw(warm)
    wd.ellipse([540 - 520, 820 - 260, 540 + 520, 820 + 260], fill=rgba(DAWN, 30))
    wd.ellipse([540 - 420, 1120 - 300, 540 + 420, 1120 + 300], fill=rgba(DAWN_HI, 16))
    warm = warm.filter(ImageFilter.GaussianBlur(80))
    base.alpha_composite(warm)
    base = build_foreground(base)
    base = grain(base, 2.6, 2026)
    save(base.convert("RGB"), path)
    return path


if __name__ == "__main__":
    import os
    here = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    build(os.path.join(here, "assets", "art", "bg", "bg_plaza_1080x2400.png"))
