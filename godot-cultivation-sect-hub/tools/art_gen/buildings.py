"""回焰坪 · 5 buildings + 烬鲤池 + 长明灯台 (2x PNG, bottom-centre pivot).

Original silhouettes: 承烬殿 / 回春丹房 / 砺锋台 / 青芜田 / 归山渡.
青瓦 · 朱漆 · 青石 · 暖金; dawn key light from upper-left.
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

from kit import (BRONZE, BRONZE_HI, BRONZE_LO, DAWN, DAWN_HI, EMBER, EMBER_HI,
                 GOLD, GOLD_DEEP, GOLD_HI, GOLD_LO, INK, INK_DEEP, INK_SOFT, INK_TEAL,
                 JADE, JADE_DEEP, JADE_HI, LEAF, LEAF_GOLD, LEAF_HI, MIST, MOSS,
                 MOSS_HI, MOSS_LO, OUTLINE, PAPER, PAPER_HI, PAPER_LO, OLD_PAPER,
                 SKIN, SOIL, SOIL_HI, STONE, STONE_DEEP, STONE_HI, STONE_LO,
                 TILE, TILE_DEEP, TILE_HI, TILE_LO, VERMILION, VERMILION_DEEP,
                 VERMILION_HI, VERMILION_LO, WATER, WATER_DEEP, WATER_HI,
                 WATER_LO, WOOD, WOOD_HI, WOOD_LO, Fig, bez, finish, glow_layer,
                 mix, paste_glow, rgba, save, save_shadow)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ART = os.path.join(ROOT, "assets", "art")


def _out(fig: Fig, w: int, h: int, outline=6, rims=None, grain_amt=2.2,
         top=1.03, bottom=0.9):
    img = fig.result(w * 2, h * 2)
    rims = rims or [(DAWN_HI, 0.18, 3, 0.7, 0.55)]
    return finish(img, outline=outline, top=top, bottom=bottom, rims=rims,
                  grain_amt=grain_amt)


def eave(cx, y, w, lift=10, sag=6, n=25):
    pts = []
    for i in range(n):
        u = i / (n - 1)
        x = cx - w / 2 + w * u
        yy = y + sag - (sag + lift) * (2 * u - 1) ** 2
        pts.append((x, yy))
    return pts


def draw_roof(fig, cx, yr, w, ridge_w, h, color=TILE, shade=TILE_LO,
              deep=TILE_DEEP, lift=10, sag=6, ribs=16, courses=3,
              finial=True, seed=3):
    rng = random.Random(seed)
    ye = yr + h
    bot = eave(cx, ye, w, lift, sag)
    top_l = (cx - w / 2, ye - lift + 2)
    top_r = (cx + w / 2, ye - lift + 2)
    ridge_l = (cx - ridge_w / 2, yr)
    ridge_r = (cx + ridge_w / 2, yr)
    poly = [(top_l[0] + 2, top_l[1] + 3), ridge_l, ridge_r,
            (top_r[0] - 2, top_r[1] + 3)] + list(reversed(bot))
    fig.poly(poly, fill=color)

    # right slope in shade, left slope catches dawn
    mid_top = (cx, yr + 1)
    right = [mid_top, ridge_r, (top_r[0] - 2, top_r[1] + 3)] + \
            [p for p in reversed(bot) if p[0] >= cx]
    fig.poly(right, fill=rgba(shade, 120))
    left_hi = [mid_top, (cx - w * 0.30, yr + h * 0.42),
               (cx - w * 0.28, ye + sag * 0.2), (cx - w * 0.05, ye + sag * 0.5),
               (cx - w * 0.42, ye - lift * 0.1)]
    fig.poly(left_hi, fill=rgba(TILE_HI, 52))

    # tile ribs: converge toward the ridge
    for i in range(ribs + 1):
        u = i / ribs
        xb = cx - w / 2 + w * u
        yb = ye + sag - (sag + lift) * (2 * u - 1) ** 2
        xt = cx + (xb - cx) * (ridge_w / w) * 0.96
        col = rgba(deep, rng.randint(45, 80)) if i % 2 else rgba(TILE_HI, 55)
        fig.line([(xt, yr + 4), (xb, yb - 2)], fill=col, width=1.8)

    # horizontal tile courses following the eave
    for c in range(1, courses + 1):
        t = c / (courses + 1)
        pts = []
        half = (ridge_w / 2) + (w / 2 - ridge_w / 2) * t
        for k in range(17):
            u = k / 16
            x = cx - half + 2 * half * u
            y_top = yr + (ye - yr) * t
            pts.append((x, y_top + (sag * 0.6 - lift * (2 * u - 1) ** 2) * t))
        fig.line(pts, fill=rgba(TILE_DEEP, 55), width=1.5)

    # eave fascia + round tile ends
    fig.line(bot, fill=deep, width=7)
    for k in range(9, len(bot) - 9, 2):
        x, y = bot[k]
        fig.circle(x, y, 3.4, fill=mix(color, deep, 0.5))
        fig.arc(x, y, 3.4, 3.4, 180, 330, fill=rgba(TILE_HI, 140), width=1.0)

    # upturned corner horns + gold tips (start at the eave tip)
    for side in (-1, 1):
        ex, ey = (top_l if side < 0 else top_r)
        pts = bez((ex - side * 4, ey + 2), (ex + side * 16, ey + 1),
                  (ex + side * 12, ey - 20), 10)
        fig.line(pts, fill=deep, width=6)
        fig.line(pts[:-1], fill=rgba(TILE_HI, 120), width=1.8)
        tip = pts[-1]
        fig.circle(tip[0], tip[1] - 5, 4.2, fill=GOLD)
        fig.circle(tip[0] - 1, tip[1] - 6, 1.6, fill=GOLD_HI)

    # ridge cap + ridge-end curls
    fig.line([(ridge_l[0], yr), (ridge_r[0], yr)], fill=deep, width=8)
    fig.line([(ridge_l[0] + 6, yr - 2), (ridge_r[0] - 6, yr - 2)],
             fill=rgba(TILE_HI, 150), width=2.2)
    for side in (-1, 1):
        rx = ridge_l[0] if side < 0 else ridge_r[0]
        pts = bez((rx, yr), (rx + side * 12, yr - 12), (rx + side * 20, yr - 4), 8)
        fig.line(pts, fill=deep, width=5)
    if finial:
        fx, fy = cx, yr - 6
        fig.poly([(fx - 9, fy - 2), (fx, fy - 22), (fx + 9, fy - 2),
                  (fx, fy + 5)], fill=TILE_DEEP)
        fig.poly([(fx - 5, fy - 2), (fx, fy - 16), (fx + 5, fy - 2),
                  (fx, fy + 2)], fill=GOLD)
        fig.circle(fx, fy - 10, 2.2, fill=GOLD_HI)
    return bot


def draw_brackets(fig, cx, y, w, n=9, h=16, color=WOOD):
    for i in range(n):
        x = cx - w / 2 + w * (i + 0.5) / n
        fig.poly([(x - 7, y), (x + 7, y), (x + 5, y + h), (x - 5, y + h)],
                 fill=color)
        fig.line([(x - 7, y + 2), (x + 7, y + 2)], fill=rgba(PAPER, 60), width=1.2)


def draw_lantern(fig, x, y, r=17, glow=True, scale=1.0):
    if glow:
        fig.ellipse(x, y, r * 2.4 * scale, r * 2.4 * scale,
                    fill=rgba(DAWN, 26))
        fig.ellipse(x, y, r * 1.7 * scale, r * 1.7 * scale,
                    fill=rgba(DAWN_HI, 35))
    fig.line([(x, y - r * 2.6), (x, y - r)], fill=WOOD_LO, width=2)
    fig.ellipse(x, y, r, r * 1.18, fill=VERMILION)
    fig.ellipse(x - r * 0.3, y - r * 0.25, r * 0.55, r * 0.7,
                fill=rgba(VERMILION_HI, 110))
    fig.rect = None
    fig.poly([(x - r * 0.75, y - r * 1.12), (x + r * 0.75, y - r * 1.12),
              (x + r * 0.55, y - r * 1.42), (x - r * 0.55, y - r * 1.42)],
             fill=GOLD_LO)
    fig.poly([(x - r * 0.55, y + r * 1.12), (x + r * 0.55, y + r * 1.12),
              (x, y + r * 1.55)], fill=GOLD)
    for k in (-0.6, 0, 0.6):
        fig.line([(x + r * k, y - r * 0.95), (x + r * k, y + r * 0.95)],
                 fill=rgba(VERMILION_DEEP, 90), width=1.2)
    fig.line([(x, y + r * 1.55), (x, y + r * 2.2)], fill=GOLD_HI, width=2)


def plaque(fig, cx, y, w=170, h=54):
    fig.poly([(cx - w / 2, y), (cx + w / 2, y), (cx + w / 2 - 5, y + h),
              (cx - w / 2 + 5, y + h)], fill=INK_SOFT)
    fig.line([(cx - w / 2 + 3, y + 3), (cx + w / 2 - 3, y + 3)],
             fill=GOLD_LO, width=3)
    fig.line([(cx - w / 2 + 7, y + h - 4), (cx + w / 2 - 7, y + h - 4)],
             fill=GOLD_DEEP, width=2)
    for side in (-1, 1):
        fig.circle(cx + side * (w / 2 - 8), y + 8, 3, fill=GOLD)


def stone_base(fig, cx, y, w, h, steps_w=0, step_h=0, steps=0):
    fig.poly([(cx - w / 2 + 8, y), (cx + w / 2 - 8, y),
              (cx + w / 2, y + h), (cx - w / 2, y + h)], fill=STONE)
    fig.line([(cx - w / 2 + 8, y + 1), (cx + w / 2 - 8, y + 1)],
             fill=STONE_HI, width=2)
    fig.line([(cx - w / 2, y + h), (cx + w / 2, y + h)], fill=STONE_DEEP, width=2)
    # block joints
    for i in range(1, 6):
        x = cx - w / 2 + w * i / 6
        fig.line([(x, y + 3), (x + 2, y + h - 2)], fill=rgba(STONE_DEEP, 60), width=1.2)
    for s in range(steps):
        sw = steps_w + s * 34
        sy = y + h + s * step_h
        fig.poly([(cx - sw / 2, sy), (cx + sw / 2, sy),
                  (cx + sw / 2 + 8, sy + step_h), (cx - sw / 2 - 8, sy + step_h)],
                 fill=mix(STONE, STONE_LO, 0.15 + s * 0.08))
        fig.line([(cx - sw / 2, sy), (cx + sw / 2, sy)],
                 fill=rgba(STONE_HI, 170), width=2)
        fig.line([(cx - sw / 2 - 8, sy + step_h), (cx + sw / 2 + 8, sy + step_h)],
                 fill=rgba(STONE_DEEP, 120), width=2)


def wall_panel(fig, x0, y0, x1, y1, plaster=PAPER_LO, beams=True):
    fig.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], fill=plaster)
    fig.poly([(x0, y0), (x1, y0), (x1, y0 + 8), (x0, y0 + 8)],
             fill=rgba(WOOD_LO, 160))
    if beams:
        fig.line([(x0, (y0 + y1) / 2), (x1, (y0 + y1) / 2)],
                 fill=rgba(WOOD_LO, 90), width=3)
        for i in range(1, 4):
            x = x0 + (x1 - x0) * i / 4
            fig.line([(x, y0 + 10), (x, y1 - 2)], fill=rgba(WOOD_LO, 50), width=1.4)


def lattice(fig, x0, y0, x1, y1, color=WOOD, cell=14, lit=True):
    if lit:
        fig.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], fill=DAWN)
        fig.poly([(x0, y0), ((x0 + x1) / 2, y0), ((x0 + x1) / 2, y1), (x0, y1)],
                 fill=rgba(DAWN_HI, 80))
    else:
        fig.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], fill=INK_SOFT)
    n = max(2, int((x1 - x0) / cell))
    m = max(2, int((y1 - y0) / cell))
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        fig.line([(x, y0), (x, y1)], fill=color, width=2.4)
    for j in range(m + 1):
        y = y0 + (y1 - y0) * j / m
        fig.line([(x0, y), (x1, y)], fill=color, width=2.4)
    fig.line([(x0, y0), (x1, y0)], fill=rgba(PAPER_HI, 100), width=1.2)


def column(fig, x, y0, y1, w=26, color=VERMILION):
    fig.poly([(x - w / 2, y0), (x + w / 2, y0), (x + w / 2 - 2, y1), (x - w / 2 + 2, y1)],
             fill=color)
    fig.poly([(x - w / 2, y0), (x - w / 2 + 7, y0), (x - w / 2 + 5, y1),
              (x - w / 2 + 2, y1)], fill=rgba(VERMILION_HI, 120))
    fig.poly([(x + w / 2 - 7, y0), (x + w / 2, y0), (x + w / 2 - 2, y1),
              (x + w / 2 - 5, y1)], fill=rgba(VERMILION_DEEP, 90))
    fig.line([(x - w / 2 - 4, y0 + 2), (x + w / 2 + 4, y0 + 2)],
             fill=GOLD_LO, width=4)
    fig.line([(x - w / 2 - 3, y1 - 4), (x + w / 2 + 3, y1 - 4)],
             fill=GOLD_LO, width=3)


# ---------------------------------------------------------------------------
# 1. 承烬殿 main hall
# ---------------------------------------------------------------------------
def main_hall():
    W, H = 620, 420
    fig = Fig(W, H, s=3)
    cx = 310
    # rear banners
    for bx, col in [(58, VERMILION), (562, TILE_LO)]:
        fig.line([(bx, 150), (bx, 360)], fill=WOOD_LO, width=6)
        fig.line([(bx - 1, 150), (bx - 1, 358)], fill=WOOD_HI, width=2)
        fig.poly([(bx + 2, 162), (bx + 44, 174), (bx + 40, 282), (bx + 2, 270)],
                 fill=col)
        fig.poly([(bx + 2, 162), (bx + 30, 171), (bx + 28, 280), (bx + 2, 270)],
                 fill=rgba(GOLD, 34))
        fig.circle(bx + 21, 222, 13, outline=GOLD_HI, width=2)
        fig.poly([(bx + 21, 210), (bx + 27, 224), (bx + 21, 236),
                  (bx + 15, 224)], fill=GOLD)
        fig.line([(bx - 6, 150), (bx + 6, 150)], fill=GOLD_LO, width=4)

    # stone terrace + steps
    stone_base(fig, cx, 352, 566, 44, steps_w=250, step_h=13, steps=3)

    # hall body
    wall_panel(fig, 112, 226, 508, 356, plaster=PAPER_LO)
    # under-eave shadow band
    fig.poly([(105, 222), (515, 222), (515, 240), (105, 246)],
             fill=rgba(INK_TEAL, 60))
    # columns (three bays)
    for x in (124, 250, 370, 496):
        column(fig, x, 222, 354, w=26)
    # central double door
    lattice(fig, 262, 300, 358, 354, color=VERMILION_LO, cell=15)
    fig.line([(310, 300), (310, 354)], fill=VERMILION_DEEP, width=4)
    fig.circle(300, 328, 3.4, fill=GOLD_HI)
    fig.circle(320, 328, 3.4, fill=GOLD_HI)
    fig.poly([(250, 292), (370, 292), (370, 302), (250, 302)], fill=WOOD)
    # side windows
    for x0, x1 in [(148, 232), (388, 472)]:
        lattice(fig, x0, 300, x1, 340, color=WOOD_LO, cell=13)
        fig.poly([(x0 - 5, 294), (x1 + 5, 294), (x1 + 5, 301), (x0 - 5, 301)],
                 fill=WOOD_LO)
    # horizontal beam + brackets
    fig.poly([(100, 210), (520, 210), (520, 226), (100, 230)], fill=WOOD)
    draw_brackets(fig, cx, 196, 430, n=11, h=16)
    # plaque (blank gold-trim board; label is a Godot Label)
    plaque(fig, cx, 248, 176, 42)

    # lower roof + upper storey + upper roof
    draw_roof(fig, cx, 156, 592, 340, 82, lift=14, sag=9, ribs=18, seed=7)
    wall_panel(fig, 214, 132, 406, 168, plaster=PAPER_LO, beams=False)
    fig.line([(214, 150), (406, 150)], fill=WOOD_LO, width=4)
    fig.line([(214, 132), (406, 132)], fill=WOOD_LO, width=3)
    for x in (230, 310, 390):
        column(fig, x, 134, 166, w=16)
    draw_roof(fig, cx, 78, 486, 286, 74, lift=12, sag=7, ribs=15, seed=11)
    # lower eave lantern pair, hung clear of the door/window paper
    for x in (132, 488):
        draw_lantern(fig, x, 262, 14)

    # small stone pedestals flanking the steps (square, mossy)
    for sx in (184, 436):
        fig.poly([(sx - 22, 376), (sx + 22, 376), (sx + 22, 404), (sx - 22, 404)],
                 fill=STONE_LO)
        fig.poly([(sx - 24, 372), (sx + 24, 372), (sx + 22, 380), (sx - 22, 380)],
                 fill=STONE_HI)
        fig.ellipse(sx - 10, 374, 9, 4, fill=rgba(MOSS, 90))

    img = _out(fig, W, H, rims=[(DAWN_HI, 0.20, 3, 0.75, 0.55),
                                (JADE, 0.10, 2, 0.15, 0.4)])
    save(img, os.path.join(ART, "build", "bld_chengjin_idle.png"))
    save_shadow(os.path.join(ART, "build", "bld_chengjin_shadow.png"), 1240, 240,
                rx_frac=0.44, ry_frac=0.2, a=58)

    # claim overlay: gold ribbon + blank tag, softly glowing
    ov = Fig(W, H, s=3)
    pts = bez((58, 344), (180, 306), (302, 344), 14)
    ov.line(pts, fill=GOLD_LO, width=16)
    ov.line(pts, fill=GOLD, width=10)
    ov.line(pts[:-3], fill=rgba(GOLD_HI, 180), width=3)
    for px, py in [(78, 338), (284, 340)]:
        ov.poly([(px - 18, py - 8), (px + 14, py - 16), (px + 12, py + 14),
                 (px - 20, py + 10)], fill=GOLD)
        ov.line([(px - 8, py + 2), (px - 22, py + 18)], fill=GOLD_LO, width=5)
    # second bow + hanging tassels (the label is a world tag if needed)
    for px, py in [(146, 320), (250, 318)]:
        ov.poly([(px - 14, py - 6), (px + 10, py - 12), (px + 8, py + 10),
                 (px - 16, py + 8)], fill=GOLD)
        ov.line([(px - 6, py + 6), (px - 14, py + 24)], fill=GOLD_LO, width=4)
        ov.line([(px + 2, py + 6), (px - 2, py + 22)], fill=GOLD_LO, width=3)
    ov.ellipse(180, 324, 16, 12, fill=rgba(DAWN_HI, 40))
    img2 = _out(ov, W, H, outline=4, rims=[(GOLD_HI, 0.4, 3, 0.7, 0.6)],
                grain_amt=1.5)
    save(img2, os.path.join(ART, "build", "bld_chengjin_state_claim.png"))

    # L2 overlay: warm roof lanterns + gold roof edge
    ov2 = Fig(W, H, s=3)
    for x, y in [(150, 250), (470, 250), (310, 198)]:
        ov2.ellipse(x, y, 84, 84, fill=rgba(DAWN, 44))
        ov2.ellipse(x, y, 48, 48, fill=rgba(DAWN_HI, 64))
    pts2 = eave(cx, 238, 592, 14, 9)
    ov2.line(pts2, fill=rgba(GOLD_HI, 150), width=3)
    img3 = _out(ov2, W, H, outline=2, rims=[(GOLD_HI, 0.35, 3, 0.7, 0.6)],
                grain_amt=1.2)
    save(img3, os.path.join(ART, "build", "bld_chengjin_state_l2.png"))


# ---------------------------------------------------------------------------
# 2. 回春丹房
# ---------------------------------------------------------------------------
def dan_room():
    W, H = 360, 300
    fig = Fig(W, H, s=3)
    stone_base(fig, 180, 252, 300, 34, steps_w=0, step_h=8, steps=2)

    # left storehouse with a lean-to tile roof
    wall_panel(fig, 44, 166, 186, 258, plaster=PAPER_LO)
    # shelves with jars
    fig.poly([(56, 196), (176, 196), (176, 204), (56, 204)], fill=WOOD_LO)
    fig.poly([(56, 230), (176, 230), (176, 238), (56, 238)], fill=WOOD_LO)
    for i, (jx, jy, jw, jc) in enumerate([(68, 176, 20, BRONZE),
                                         (98, 172, 26, TILE_LO),
                                         (132, 178, 22, VERMILION),
                                         (156, 174, 18, PAPER_LO),
                                         (74, 210, 22, PAPER_LO),
                                         (104, 208, 26, BRONZE),
                                         (140, 210, 26, TILE_LO)]):
        fig.poly([(jx - jw / 2, jy), (jx + jw / 2, jy), (jx + jw / 2 - 2, jy + 18),
                  (jx - jw / 2 + 2, jy + 18)], fill=jc)
        fig.line([(jx - jw / 2 + 3, jy + 2), (jx + jw / 2 - 3, jy + 2)],
                 fill=rgba(PAPER_HI, 100), width=1.4)
        fig.poly([(jx - jw / 2 - 2, jy), (jx + jw / 2 + 2, jy),
                  (jx + jw / 2 - 2, jy - 5), (jx - jw / 2 + 2, jy - 5)],
                 fill=WOOD_LO)
    # roof
    pts = eave(120, 166, 190, 9, 5)
    fig.poly([(18, 154), (222, 154), (210, 176), (30, 176)] +
             list(reversed(pts)), fill=TILE)
    fig.line(pts, fill=TILE_DEEP, width=6)
    fig.line([(22, 154), (218, 154)], fill=TILE_DEEP, width=7)
    for i in range(9):
        x = 32 + i * 20
        fig.line([(x, 156), (x + 3, 176)], fill=rgba(TILE_LO, 80), width=2)

    # round furnace (dominant round silhouette)
    fx, fy = 252, 232
    fig.ellipse(fx, fy + 20, 82, 22, fill=STONE_LO)   # plinth
    fig.poly([(fx - 68, fy + 18), (fx + 68, fy + 18), (fx + 58, fy + 34),
              (fx - 58, fy + 34)], fill=STONE)
    fig.ellipse(fx, fy - 14, 62, 58, fill=BRONZE_LO)
    fig.ellipse(fx - 8, fy - 26, 52, 44, fill=BRONZE)
    fig.ellipse(fx - 20, fy - 38, 24, 15, fill=rgba(BRONZE_HI, 120))
    # brick bands
    for i in range(4):
        fig.arc(fx, fy - 12, 62 - i * 4, 57 - i * 4, 10, 170,
                fill=rgba(BRONZE_LO, 100), width=2)
    # fire mouth
    fig.ellipse(fx, fy + 8, 26, 17, fill=INK_DEEP)
    fig.ellipse(fx, fy + 10, 20, 12, fill=EMBER)
    fig.ellipse(fx - 4, fy + 12, 12, 8, fill=EMBER_HI)
    fig.poly([(fx - 34, fy + 8), (fx - 20, fy - 2), (fx - 8, fy + 18)],
             fill=rgba(DAWN, 50))
    # chimney + cap
    fig.poly([(fx + 8, fy - 72), (fx + 34, fy - 72), (fx + 28, fy - 118),
              (fx + 14, fy - 118)], fill=BRONZE_LO)
    fig.poly([(fx + 10, fy - 70), (fx + 32, fy - 70), (fx + 27, fy - 104),
              (fx + 15, fy - 104)], fill=BRONZE)
    fig.poly([(fx + 6, fy - 118), (fx + 38, fy - 118), (fx + 30, fy - 128),
              (fx + 12, fy - 128)], fill=TILE_DEEP)
    # gourd sign (no text; original emblem)
    fig.line([(196, 160), (196, 196)], fill=WOOD_LO, width=2)
    fig.ellipse(196, 208, 13, 18, fill=GOLD_LO)
    fig.ellipse(196, 194, 9, 12, fill=GOLD_LO)
    fig.ellipse(194, 190, 4, 5, fill=GOLD_HI)
    # drying rack with herb bundles
    fig.line([(36, 236), (86, 236)], fill=WOOD_LO, width=4)
    for x in (42, 56, 70, 84):
        fig.line([(x, 236), (x - 2, 214)], fill=WOOD_LO, width=2)
        for k in range(3):
            fig.line([(x - 2, 214 + k * 6), (x - 9, 222 + k * 6)],
                     fill=MOSS_LO if k % 2 else LEAF_GOLD, width=2)

    # warm glow from furnace mouth (baked soft)
    glow = glow_layer((W, H), [(fx, fy + 8, 52, DAWN, 55),
                               (fx, fy - 10, 28, DAWN_HI, 30)], 10)
    fig.img.alpha_composite(glow.resize(fig.img.size, Image.LANCZOS))
    img = _out(fig, W, H, rims=[(DAWN_HI, 0.22, 3, 0.8, 0.5)])
    save(img, os.path.join(ART, "build", "bld_danfang_idle.png"))
    save_shadow(os.path.join(ART, "build", "bld_danfang_shadow.png"), 720, 190,
                rx_frac=0.42, ry_frac=0.19, a=52)


# ---------------------------------------------------------------------------
# 3. 砺锋台
# ---------------------------------------------------------------------------
def arena():
    W, H = 420, 260
    fig = Fig(W, H, s=3)
    # stone dais (top + front face + step)
    fig.poly([(16, 210), (404, 204), (412, 230), (8, 238)], fill=STONE)
    fig.poly([(20, 208), (400, 202), (404, 214), (16, 220)], fill=STONE_HI)
    fig.poly([(58, 234), (362, 228), (350, 250), (70, 256)], fill=STONE_LO)
    fig.poly([(62, 232), (358, 226), (356, 234), (64, 240)], fill=STONE)
    fig.line([(16, 210), (404, 204)], fill=STONE_HI, width=3)
    fig.line([(8, 238), (412, 230)], fill=STONE_DEEP, width=3)
    for i in range(1, 7):
        x = 20 + 380 * i / 7
        fig.line([(x, 210), (x + 3, 234)], fill=rgba(STONE_DEEP, 50), width=1.0)
    # sand duel ring
    fig.ellipse(190, 214, 118, 22, fill=rgba(SOIL_HI, 42))
    fig.ellipse(190, 214, 118, 22, outline=rgba(GOLD_LO, 130), width=2.4)
    fig.ellipse(190, 214, 82, 14, outline=rgba(GOLD_LO, 80), width=1.6)

    # weapon rack (3 distinct silhouettes)
    for x in (70, 158):
        fig.line([(x, 156), (x, 222)], fill=WOOD_LO, width=6)
        fig.circle(x, 154, 4, fill=GOLD)
    fig.line([(60, 176), (168, 172)], fill=WOOD, width=5)
    fig.line([(62, 196), (166, 192)], fill=WOOD_LO, width=3)
    weapons = [(86, -10, "spear"), (110, -2, "sword"), (136, 8, "staff")]
    for x, ang, kind in weapons:
        fig.line([(x, 216), (x + ang, 150)], fill=WOOD_HI, width=3.4)
        if kind == "spear":
            fig.poly([(x + ang - 4, 156), (x + ang + 4, 156), (x + ang, 136)],
                     fill=VERMILION_HI)
            fig.line([(x + ang - 5, 158), (x + ang + 5, 158)], fill=GOLD, width=2)
        elif kind == "sword":
            fig.poly([(x + ang - 4, 158), (x + ang + 4, 158), (x + ang, 134)],
                     fill=PAPER_LO)
            fig.line([(x + ang - 7, 160), (x + ang + 7, 160)], fill=GOLD_LO, width=2.6)
        else:
            fig.circle(x + ang, 140, 7, outline=GOLD, width=2.4)
            fig.line([(x + ang - 6, 148), (x + ang + 6, 148)], fill=GOLD_LO, width=2)

    # straw training dummy (readable head / arms / straw skirt)
    dx = 300
    fig.line([(dx, 226), (dx, 160)], fill=WOOD_LO, width=5)
    fig.line([(dx - 30, 176), (dx + 30, 172)], fill=WOOD_LO, width=3.6)
    fig.circle(dx, 158, 11, fill=mix(GOLD_LO, SOIL, 0.3))
    fig.poly([(dx - 17, 166), (dx + 17, 166), (dx + 14, 196), (dx - 14, 196)],
             fill=mix(GOLD_LO, SOIL, 0.55))
    fig.line([(dx - 18, 172), (dx + 18, 170)], fill=GOLD, width=3)
    for k in range(4):
        fig.line([(dx - 15, 174 + k * 5), (dx + 14, 172 + k * 5)],
                 fill=rgba(SOIL, 120), width=1.1)
    for k in (-12, -4, 4, 12):
        fig.line([(dx + k, 194), (dx + k * 1.15, 208)], fill=GOLD_LO, width=2)
    fig.circle(dx - 4, 158, 1.8, fill=INK_SOFT)
    fig.circle(dx + 4, 158, 1.8, fill=INK_SOFT)
    # straw hat resting on the dummy
    fig.ellipse(dx, 148, 22, 6, fill=GOLD)
    fig.poly([(dx - 8, 146), (dx, 134), (dx + 8, 146)], fill=GOLD_LO)

    # war drum on a stand (front-left, clear of the rack)
    fig.ellipse(38, 240, 18, 7, fill=STONE_DEEP)
    fig.poly([(20, 218), (58, 218), (55, 240), (23, 240)], fill=VERMILION)
    fig.ellipse(39, 218, 19, 8, fill=PAPER)
    fig.ellipse(39, 218, 12, 5, outline=VERMILION_DEEP, width=2)
    fig.ellipse(39, 238, 16, 6, fill=VERMILION_LO)
    fig.line([(22, 218), (24, 238)], fill=GOLD_LO, width=2)
    fig.line([(56, 218), (54, 238)], fill=GOLD_LO, width=2)
    fig.line([(16, 242), (62, 242)], fill=WOOD_LO, width=4)

    # two tall banners (silhouette anchors)
    for i, (bx, col) in enumerate([(338, TILE_LO), (392, VERMILION)]):
        fig.line([(bx, 64), (bx, 226)], fill=WOOD_LO, width=6)
        fig.line([(bx - 1, 64), (bx - 1, 224)], fill=WOOD_HI, width=2)
        fig.poly([(bx + 2, 76), (bx + 40, 88), (bx + 38, 174), (bx + 2, 164)],
                 fill=col)
        fig.line([(bx + 2, 80), (bx + 36, 90)], fill=rgba(GOLD_HI, 70), width=2)
        fig.circle(bx + 21, 126, 12, outline=GOLD_HI, width=2)
        if i == 0:
            fig.line([(bx + 13, 134), (bx + 29, 116)], fill=GOLD, width=2.6)
            fig.line([(bx + 13, 116), (bx + 29, 134)], fill=GOLD, width=2.6)
        else:
            fig.poly([(bx + 21, 112), (bx + 28, 126), (bx + 21, 140),
                      (bx + 14, 126)], fill=GOLD)
        fig.line([(bx - 6, 64), (bx + 6, 64)], fill=GOLD_LO, width=4)
        fig.ellipse(bx, 62, 4.5, 4.5, fill=GOLD)

    img = _out(fig, W, H, rims=[(DAWN_HI, 0.20, 3, 0.8, 0.5)])
    save(img, os.path.join(ART, "build", "bld_lifeng_idle.png"))
    save_shadow(os.path.join(ART, "build", "bld_lifeng_shadow.png"), 840, 200,
                rx_frac=0.44, ry_frac=0.2, a=48)


# ---------------------------------------------------------------------------
# 4. 青芜田
# ---------------------------------------------------------------------------
def field():
    W, H = 420, 240
    fig = Fig(W, H, s=3)
    # three terraces, back to front: lit soil tops + dark retaining faces
    terraces = [
        (88, 344, 112, 116, 142, 156),
        (56, 374, 144, 148, 178, 192),
        (22, 400, 178, 182, 214, 232),
    ]
    for (x0, x1, top_l, top_r, face_y, face_b) in terraces:
        fig.poly([(x0, top_l), (x1, top_r), (x1 + 6, face_y), (x0 - 2, face_y + 2)],
                 fill=mix(SOIL_HI, (182, 152, 112, 255), 0.55))
        fig.poly([(x0 - 2, face_y), (x1 + 6, face_y), (x1 + 6, face_b + 2),
                  (x0 - 2, face_b + 4)], fill=mix(SOIL, SOIL_HI, 0.38))
        fig.line([(x0, top_l), (x1, top_r)], fill=rgba(SOIL_HI, 150), width=2.2)
        fig.line([(x0 - 2, face_y), (x1 + 6, face_y)], fill=rgba(WOOD_LO, 170), width=3)
        fig.line([(x0 - 2, face_b + 4), (x1 + 6, face_b + 2)],
                 fill=rgba(SOIL, 180), width=2)
        # row furrows
        for k in range(3):
            t = (k + 1) / 4
            yy = top_l + (face_y - top_l) * t
            fig.line([(x0 + 8, yy + 2), (x1 - 6, yy + 2)],
                     fill=rgba(SOIL_HI, 60), width=1.2)

    # sprouts: two staggered rows per terrace (reads as a tended field)
    rng = random.Random(8)
    for ti, (x0, x1, top_l, top_r, face_y, face_b) in enumerate(terraces):
        for row in range(2):
            n = 6 + ti * 2
            for j in range(n):
                sx = x0 + 16 + (x1 - x0 - 28) * (j + 0.5 + row * 0.5) / n
                sy = face_y - 5 - row * 11 - (j % 2) * 3
                h = 14 + ti * 2 + (j % 3)
                fig.line([(sx, sy + 2), (sx, sy - h)], fill=MOSS_LO, width=2.2)
                for side in (-1, 1):
                    fig.line([(sx, sy - h + 3), (sx + side * 8, sy - h - 3)],
                             fill=LEAF if j % 2 else MOSS_HI, width=2.6)
                fig.line([(sx, sy - h + 2), (sx + 1, sy - h - 6)],
                         fill=LEAF_HI, width=2)
                if (j + ti + row) % 4 == 0:
                    fig.circle(sx + 6, sy - h - 5, 1.6, fill=rgba(DAWN_HI, 160))

    # irrigation channel tucked into the left terrace edge
    chan = [(78, 118), (64, 154), (50, 188), (42, 224)]
    for i in range(len(chan) - 1):
        (ax, ay), (bx, by) = chan[i], chan[i + 1]
        fig.line([(ax, ay), (bx, by)], fill=mix(SOIL, SOIL_HI, 0.5), width=12)
        fig.line([(ax, ay), (bx, by)], fill=WATER_DEEP, width=7)
        fig.line([(ax - 1, ay), (bx - 1, by)], fill=WATER, width=3)
        fig.line([(ax - 1, ay - 1), (bx - 1, by - 1)],
                 fill=rgba(WATER_HI, 150), width=1.2)
    for k in range(4):
        fig.ellipse(74 - k * 10, 132 + k * 26, 3.0, 2.0, fill=STONE_LO)
    # small wooden gate posts at the channel head
    fig.line([(70, 122), (70, 106)], fill=WOOD_LO, width=4)
    fig.line([(86, 120), (86, 106)], fill=WOOD_LO, width=4)
    fig.line([(64, 112), (92, 110)], fill=WOOD, width=4)

    # scarecrow (modest, right-back)
    sx = 356
    fig.line([(sx, 176), (sx, 112)], fill=WOOD_LO, width=3.4)
    fig.line([(sx - 20, 130), (sx + 20, 126)], fill=WOOD_LO, width=3)
    fig.circle(sx, 118, 9, fill=mix(GOLD_LO, SOIL, 0.3))
    fig.poly([(sx - 12, 124), (sx + 12, 122), (sx + 9, 148), (sx - 9, 150)],
             fill=mix(GOLD_LO, SOIL, 0.5))
    fig.ellipse(sx, 108, 20, 5.5, fill=GOLD)
    fig.poly([(sx - 7, 107), (sx, 96), (sx + 7, 107)], fill=GOLD_LO)
    for k in (-8, -2, 4, 10):
        fig.line([(sx + k, 150), (sx + k * 1.1, 160)], fill=GOLD_LO, width=1.8)
    fig.circle(sx - 3, 118, 1.3, fill=INK_SOFT)
    fig.circle(sx + 3, 118, 1.3, fill=INK_SOFT)

    # harvest basket + small hoe at the front
    fig.ellipse(120, 222, 27, 9, fill=rgba(INK, 40))
    fig.poly([(96, 208), (144, 206), (138, 226), (102, 228)], fill=WOOD)
    fig.arc(120, 207, 22, 12, 200, 340, fill=WOOD_HI, width=3)
    for k in range(4):
        fig.line([(102 + k * 10, 210), (104 + k * 10, 226)], fill=rgba(WOOD_LO, 110), width=1.2)
    fig.line([(164, 226), (190, 184)], fill=WOOD_HI, width=3)
    fig.poly([(185, 186), (196, 180), (200, 192)], fill=STONE_LO)
    # harvested bundle tied with straw
    fig.line([(300, 226), (300, 198)], fill=MOSS_LO, width=8)
    fig.line([(292, 214), (308, 212)], fill=GOLD, width=2.4)

    img = _out(fig, W, H, rims=[(DAWN_HI, 0.24, 3, 0.85, 0.5)])
    save(img, os.path.join(ART, "build", "bld_qingwu_idle.png"))
    save_shadow(os.path.join(ART, "build", "bld_qingwu_shadow.png"), 840, 200,
                rx_frac=0.45, ry_frac=0.2, a=46)


# ---------------------------------------------------------------------------
# 5. 归山渡
# ---------------------------------------------------------------------------
def gate():
    W, H = 360, 280
    fig = Fig(W, H, s=3)
    # teleport array (ground, original rune pattern)
    cx, cy = 180, 252
    fig.ellipse(cx, cy, 118, 36, fill=STONE_LO)
    fig.ellipse(cx, cy, 104, 31, fill=WATER_DEEP)
    fig.ellipse(cx, cy, 94, 27, fill=mix(WATER_LO, WATER, 0.4))
    fig.ellipse(cx, cy, 70, 20, outline=rgba(WATER_HI, 140), width=2)
    fig.ellipse(cx, cy, 42, 12, outline=rgba(JADE_HI, 120), width=1.6)
    for k in range(8):
        a = k * math.pi / 4
        x = cx + math.cos(a) * 82
        y = cy + math.sin(a) * 23
        fig.line([(x - 5, y), (x + 5, y)], fill=rgba(JADE_HI, 160), width=2)
    fig.ellipse(cx, cy, 118, 36, outline=STONE_DEEP, width=3)

    # paifang pillars
    for px in (92, 268):
        fig.poly([(px - 20, 96), (px + 20, 96), (px + 18, 252), (px - 18, 252)],
                 fill=STONE)
        fig.poly([(px - 20, 96), (px - 10, 96), (px - 12, 252), (px - 18, 252)],
                 fill=rgba(STONE_HI, 150))
        fig.line([(px - 24, 250), (px + 24, 250)], fill=STONE_DEEP, width=5)
        for yy in (120, 168, 216):
            fig.line([(px - 18, yy), (px + 18, yy)], fill=rgba(STONE_DEEP, 60), width=1.2)
        # pillar caps
        fig.ellipse(px, 94, 24, 8, fill=TILE_LO)
    # lintel
    fig.poly([(60, 116), (300, 116), (300, 148), (60, 148)], fill=WOOD)
    fig.poly([(60, 116), (300, 116), (300, 124), (60, 124)], fill=WOOD_HI)
    fig.line([(60, 146), (300, 146)], fill=VERMILION_DEEP, width=4)
    # small tiled roof over the gate
    draw_roof(fig, 180, 60, 300, 170, 52, lift=10, sag=6, ribs=11,
              finial=False, seed=17)
    # plaque
    plaque(fig, 180, 154, 138, 40)
    # hanging bell
    fig.line([(180, 196), (180, 216)], fill=WOOD_LO, width=2)
    fig.ellipse(180, 234, 20, 24, fill=BRONZE_LO)
    fig.ellipse(176, 228, 10, 12, fill=rgba(BRONZE_HI, 120))
    fig.line([(160, 248), (200, 248)], fill=BRONZE, width=6)
    fig.circle(180, 258, 4, fill=BRONZE_HI)
    fig.line([(200, 242), (218, 270)], fill=GOLD_LO, width=2)
    # side lanterns on posts
    for px in (50, 310):
        fig.line([(px, 180), (px, 246)], fill=WOOD_LO, width=4)
        draw_lantern(fig, px, 166, 12)
    # stone steps under the gate
    for i in range(3):
        fig.poly([(96 - i * 8, 250 + i * 6), (264 + i * 8, 250 + i * 6),
                  (264 + i * 8, 256 + i * 6), (96 - i * 8, 256 + i * 6)],
                 fill=mix(STONE, STONE_LO, i * 0.15))

    # teal portal glow
    glow = glow_layer((W, H), [(cx, cy - 6, 96, JADE_HI, 34),
                               (cx, cy - 6, 56, WATER_HI, 30)], 12)
    fig.img.alpha_composite(glow.resize(fig.img.size, Image.LANCZOS))
    img = _out(fig, W, H, rims=[(DAWN_HI, 0.18, 3, 0.75, 0.5),
                                (JADE_HI, 0.16, 2, 0.3, 0.2)])
    save(img, os.path.join(ART, "build", "bld_guishan_idle.png"))
    save_shadow(os.path.join(ART, "build", "bld_guishan_shadow.png"), 720, 200,
                rx_frac=0.44, ry_frac=0.20, a=50)


# ---------------------------------------------------------------------------
# 6. 烬鲤池
# ---------------------------------------------------------------------------
def koi_pond():
    W, H = 560, 300
    fig = Fig(W, H, s=3)
    cx, cy = 280, 156
    # rim: irregular stones
    rng = random.Random(99)
    fig.ellipse(cx, cy, 272, 138, fill=STONE_LO)
    fig.ellipse(cx, cy + 4, 266, 132, fill=STONE)
    fig.ellipse(cx, cy - 2, 252, 122, fill=STONE_HI)
    for k in range(26):
        a = 2 * math.pi * k / 26
        x = cx + math.cos(a) * 258
        y = cy + math.sin(a) * 126
        rr = 10 + rng.uniform(-3, 5)
        fig.ellipse(x, y, rr, rr * 0.55,
                    fill=mix(STONE_LO, STONE_DEEP, rng.random() * 0.35))
        if rng.random() < 0.4:
            fig.ellipse(x - 2, y - 2, rr * 0.4, rr * 0.2, fill=rgba(MOSS_HI, 70))
    # water basin
    fig.ellipse(cx, cy + 2, 236, 112, fill=(30, 66, 64, 255))
    for i, (rx, ry, col) in enumerate([(228, 107, (44, 94, 90, 255)), (206, 95, (63, 124, 118, 255)),
                                      (170, 78, (86, 150, 142, 255)), (120, 54, (116, 176, 166, 255))]):
        fig.ellipse(cx, cy + 2, rx, ry, fill=col)
    # dawn reflection upper-left
    fig.ellipse(cx - 70, cy - 34, 120, 40, fill=rgba(DAWN, 30))
    fig.ellipse(cx - 50, cy - 38, 70, 18, fill=rgba(DAWN_HI, 36))
    # building reflection hints (soft vertical darks at top edge)
    for x, w_ in [(160, 40), (250, 30), (350, 46), (430, 26)]:
        fig.poly([(x, cy - 100), (x + w_, cy - 100), (x + w_ + 6, cy - 58),
                  (x - 6, cy - 58)], fill=rgba(TILE_DEEP, 26))
    # ripples
    for k in range(9):
        rx = 40 + k * 24
        ry = rx * 0.44
        fig.arc(cx - 20 + k * 6, cy + 12 - k * 4, rx, ry, 190, 330,
                fill=rgba(WATER_HI, 40 + k * 4), width=1.6)
    # lily pads + lotus
    for (px, py, r) in [(180, 196, 24), (220, 208, 18), (360, 200, 26),
                        (395, 188, 16), (150, 154, 14)]:
        fig.ellipse(px, py, r, r * 0.55, fill=MOSS_LO)
        fig.ellipse(px - 2, py - 2, r * 0.82, r * 0.42, fill=MOSS)
        fig.poly([(px + r * 0.55, py), (px + r * 0.95, py - 3),
                  (px + r * 0.85, py + 4)], fill=WATER_LO)
        fig.line([(px - 4, py - 2), (px + 4, py + 2)], fill=rgba(LEAF_HI, 60), width=1.2)
    for (px, py) in [(236, 206), (372, 202)]:
        fig.line([(px, py + 18), (px, py - 4)], fill=MOSS_LO, width=3)
        fig.poly([(px, py - 12), (px + 9, py - 1), (px + 2, py + 6)],
                 fill=PAPER_HI)
        fig.poly([(px, py - 12), (px - 8, py - 2), (px - 2, py + 6)],
                 fill=rgba(PAPER_HI, 180))
        fig.circle(px, py - 12, 3, fill=GOLD)
    # south stone steps into the pond
    for i in range(3):
        fig.poly([(250 - i * 10, 262 + i * 8), (310 + i * 10, 262 + i * 8),
                  (310 + i * 10 + 8, 268 + i * 8), (250 - i * 10 - 8, 268 + i * 8)],
                 fill=mix(STONE, STONE_LO, i * 0.18))
    # 3 small stone lanterns on the rim (original minimalist design)
    for (lx, ly, r) in [(44, 196, 7), (516, 196, 7), (280, 40, 7)]:
        fig.line([(lx, ly + 12), (lx, ly + 30)], fill=STONE_LO, width=5)
        fig.poly([(lx - 9, ly + 6), (lx + 9, ly + 6), (lx + 7, ly - 6),
                  (lx - 7, ly - 6)], fill=STONE)
        fig.ellipse(lx, ly - 3, 4, 5, fill=DAWN)
        fig.poly([(lx - 12, ly - 6), (lx + 12, ly - 6), (lx, ly - 16)],
                 fill=TILE_LO)
        fig.ellipse(lx, ly + 31, 10, 3, fill=rgba(INK, 40))
    # rim highlight
    fig.arc(cx, cy + 4, 250, 122, 190, 350, fill=rgba(STONE_HI, 160), width=2.4)
    img = _out(fig, W, H, outline=6, rims=[(DAWN_HI, 0.16, 3, 0.7, 0.45),
                                           (WATER_HI, 0.12, 2, 0.2, 0.2)])
    save(img, os.path.join(ART, "build", "bld_koipond.png"))


# ---------------------------------------------------------------------------
# 7. 长明灯台
# ---------------------------------------------------------------------------
def lamp_base():
    W, H = 180, 260
    fig = Fig(W, H, s=3)
    cx = 90
    # underwater plinth + steps
    fig.ellipse(cx, 246, 64, 14, fill=rgba(WATER_DEEP, 150))
    stone_base(fig, cx, 214, 120, 32, steps_w=0, step_h=0, steps=0)
    fig.poly([(cx - 42, 196), (cx + 42, 196), (cx + 36, 220), (cx - 36, 220)],
             fill=STONE_LO)
    fig.poly([(cx - 30, 176), (cx + 30, 176), (cx + 26, 200), (cx - 26, 200)],
             fill=STONE)
    # bronze lamp housing
    fig.poly([(cx - 40, 128), (cx + 40, 128), (cx + 32, 178), (cx - 32, 178)],
             fill=BRONZE_LO)
    fig.poly([(cx - 34, 132), (cx + 34, 132), (cx + 27, 172), (cx - 27, 172)],
             fill=BRONZE)
    # warm paper panels
    fig.rrect(cx - 27, 138, cx - 5, 166, 4, fill=DAWN)
    fig.rrect(cx + 5, 138, cx + 27, 166, 4, fill=DAWN)
    fig.rrect(cx - 10, 138, cx + 10, 166, 3, fill=DAWN_HI)
    # roof cap
    fig.poly([(cx - 56, 128), (cx + 56, 128), (cx + 34, 104), (cx - 34, 104)],
             fill=TILE_LO)
    fig.poly([(cx - 20, 104), (cx + 20, 104), (cx, 84)], fill=TILE)
    fig.line([(cx, 84), (cx, 70)], fill=GOLD_LO, width=4)
    fig.circle(cx, 68, 6, fill=GOLD)
    fig.circle(cx - 1, 66, 2.2, fill=GOLD_HI)
    # side rings + tassels
    for side in (-1, 1):
        fig.circle(cx + side * 40, 150, 5, outline=GOLD_HI, width=2)
        fig.line([(cx + side * 44, 154), (cx + side * 46, 182)],
                 fill=VERMILION, width=2)
    # base plaque / flame collar
    fig.poly([(cx - 18, 170), (cx + 18, 170), (cx + 12, 180), (cx - 12, 180)],
             fill=GOLD_LO)
    # baked warm glow
    glow = glow_layer((W, H), [(cx, 150, 66, DAWN, 60),
                               (cx, 150, 34, DAWN_HI, 45)], 10)
    fig.img.alpha_composite(glow.resize(fig.img.size, Image.LANCZOS))
    img = _out(fig, W, H, rims=[(DAWN_HI, 0.25, 3, 0.8, 0.4),
                                (JADE_HI, 0.1, 2, 0.2, 0.2)])
    save(img, os.path.join(ART, "build", "bld_lamp_base.png"))
    save_shadow(os.path.join(ART, "build", "bld_lamp_shadow.png"), 360, 120,
                rx_frac=0.36, ry_frac=0.24, a=40)


def build_all():
    main_hall()
    dan_room()
    arena()
    field()
    gate()
    koi_pond()
    lamp_base()


if __name__ == "__main__":
    build_all()
    print("BUILDINGS_OK")
