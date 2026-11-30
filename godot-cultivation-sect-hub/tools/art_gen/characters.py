"""回焰坪 · 9 original chibi characters (8 NPC + player), 4 idle frames + avatars.

2.5-head paper-cut chibi, unified deep-teal contour, dawn key light + jade rim.
Frames: gentle breathing / sleeve sway / blink. All shapes are primitives.
"""
from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw, ImageFilter

from kit import (BRONZE, BRONZE_HI, BRONZE_LO, DAWN, DAWN_HI, EMBER, GOLD,
                 GOLD_DEEP, GOLD_HI, GOLD_LO, HAIR, HAIR_HI, INK, INK_DEEP,
                 INK_SOFT, JADE, JADE_DEEP, JADE_HI, LEAF, LEAF_HI, MOSS,
                 MOSS_HI, MOSS_LO, OUTLINE, PAPER, PAPER_HI, PAPER_LO, SKIN,
                 SKIN_SH, BLUSH, SOIL, SOIL_HI, STONE, STONE_HI, STONE_LO, TILE,
                 TILE_DEEP, TILE_HI, TILE_LO, VERMILION, VERMILION_DEEP,
                 VERMILION_HI, VERMILION_LO, WATER, WOOD, WOOD_HI, WOOD_LO,
                 Fig, bez, finish, glow_layer, mix, rgba, save)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ART = os.path.join(ROOT, "assets", "art")
W, H = 200, 260
GROUND = 248


def out(fig, outline=6, rims=None, top=1.04, bottom=0.9):
    img = fig.result(W * 2, H * 2)
    rims = rims or [(DAWN_HI, 0.22, 3, 0.85, 0.6),
                    (JADE_HI, 0.12, 2, 0.2, 0.25)]
    return finish(img, outline=outline, top=top, bottom=bottom, rims=rims,
                  grain_amt=1.8)


# ---------------------------------------------------------------------------
# generic chibi anatomy
# ---------------------------------------------------------------------------
def face_base(fig, hx, hy, cfg, blink=False):
    # hair back mass
    if cfg.get("back_hair", True):
        fig.ellipse(hx, hy + 2, 44, 42, fill=cfg["hair"])
    # ears
    for side in (-1, 1):
        fig.ellipse(hx + side * 39, hy + 8, 7, 9, fill=SKIN_SH)
    # face
    fig.ellipse(hx, hy + 5, 37, 35, fill=SKIN)
    fig.ellipse(hx - 9, hy + 2, 25, 24, fill=mix(SKIN, PAPER_HI, 0.22))
    # chin shade
    fig.ellipse(hx, hy + 31, 18, 7, fill=rgba(SKIN_SH, 90))

    # eyes
    ey = hy + 11
    for side in (-1, 1):
        ex = hx + side * 17
        if blink:
            fig.arc(ex, ey + 1, 9, 4, 195, 345, fill=INK_SOFT, width=2.6)
        else:
            fig.ellipse(ex, ey, 8.4, 9.6, fill=INK_SOFT)
            fig.ellipse(ex, ey + 1, 6.8, 8.2, fill=(28, 32, 34, 255))
            fig.ellipse(ex - 2.4, ey - 2.4, 3.2, 3.8, fill=WHITE_LOCAL)
            fig.circle(ex + 2.6, ey + 3.2, 1.6, fill=rgba(DAWN, 180))
            # upper lash
            fig.arc(ex, ey - 1, 10, 10, 195, 345, fill=INK, width=2.2)
            fig.line([(ex + side * 8, ey - 6), (ex + side * 12, ey - 7)],
                     fill=INK, width=2)
        # brow: inner end lower for a stern read, mirrored for both eyes
        brow_y = ey - 16
        tilt = cfg.get("brow_tilt", 0)
        ox = ex + side * 8
        ix = ex - side * 7
        fig.line([(ox, brow_y - tilt), (ix, brow_y + tilt)],
                 fill=cfg["hair"], width=2.4)
    # nose + mouth + blush
    fig.circle(hx + 1, hy + 22, 1.4, fill=rgba(SKIN_SH, 160))
    my = hy + 29
    mouth = cfg.get("mouth", "smile")
    if mouth == "smile":
        fig.arc(hx, my, 6.5, 4.2, 20, 160, fill=INK_SOFT, width=2.2)
    elif mouth == "grin":
        fig.arc(hx, my, 8, 5, 10, 170, fill=INK_SOFT, width=2.6)
        fig.line([(hx - 5, my), (hx + 5, my)], fill=PAPER_HI, width=1.2)
    else:  # flat
        fig.line([(hx - 5, my), (hx + 5, my)], fill=INK_SOFT, width=2.0)
    for side in (-1, 1):
        fig.ellipse(hx + side * 26, hy + 21, 7.5, 4.2, fill=rgba(BLUSH, 120))

    # hair fringe (style)
    style = cfg.get("hair_style", "part")
    if style == "spiky":
        fig.poly([(hx - 40, hy - 12), (hx - 32, hy - 33), (hx - 20, hy - 20),
                  (hx - 8, hy - 38), (hx + 4, hy - 22), (hx + 18, hy - 36),
                  (hx + 30, hy - 18), (hx + 40, hy - 28), (hx + 39, hy - 2),
                  (hx - 39, hy - 2)], fill=cfg["hair"])
        fig.poly([(hx - 28, hy - 24), (hx - 20, hy - 14), (hx + 2, hy - 18),
                  (hx + 20, hy - 10), (hx + 30, hy - 20), (hx + 14, hy - 4),
                  (hx - 10, hy - 4)], fill=cfg["hair"])
    elif style == "swept":
        fig.poly([(hx - 40, hy - 2), (hx - 38, hy - 26), (hx - 18, hy - 36),
                  (hx + 16, hy - 36), (hx + 39, hy - 20), (hx + 38, hy + 2),
                  (hx + 20, hy - 12), (hx + 2, hy - 18), (hx - 18, hy - 12),
                  (hx - 26, hy + 2)], fill=cfg["hair"])
        fig.poly([(hx - 34, hy - 20), (hx - 12, hy - 28), (hx + 14, hy - 26),
                  (hx + 30, hy - 16), (hx + 8, hy - 12), (hx - 12, hy - 10)],
                 fill=cfg["hair_hi"])
    elif style == "buns":
        fig.poly([(hx - 40, hy + 4), (hx - 38, hy - 22), (hx - 16, hy - 34),
                  (hx + 14, hy - 34), (hx + 38, hy - 22), (hx + 40, hy + 2),
                  (hx + 26, hy - 10), (hx + 8, hy - 16), (hx - 14, hy - 12),
                  (hx - 28, hy + 2)], fill=cfg["hair"])
        for side in (-1, 1):
            fig.circle(hx + side * 41, hy - 26, 13, fill=cfg["hair"])
            fig.circle(hx + side * 41 - 3, hy - 29, 5, fill=cfg["hair_hi"])
    elif style == "topknot":
        fig.poly([(hx - 40, hy + 4), (hx - 38, hy - 22), (hx - 14, hy - 34),
                  (hx + 16, hy - 34), (hx + 38, hy - 22), (hx + 40, hy + 2),
                  (hx + 24, hy - 10), (hx + 6, hy - 16), (hx - 12, hy - 10),
                  (hx - 28, hy + 0)], fill=cfg["hair"])
        fig.poly([(hx - 8, hy - 32), (hx + 8, hy - 32), (hx + 6, hy - 46),
                  (hx - 6, hy - 46)], fill=cfg["hair"])
        fig.circle(hx, hy - 48, 7, fill=cfg["hair"])
        if cfg.get("jade_pin"):
            fig.line([(hx - 14, hy - 44), (hx + 14, hy - 40)], fill=JADE_HI, width=3)
            fig.circle(hx + 14, hy - 40, 3.2, fill=JADE)
    else:  # part / short
        fig.poly([(hx - 40, hy + 2), (hx - 39, hy - 22), (hx - 16, hy - 35),
                  (hx + 16, hy - 35), (hx + 39, hy - 22), (hx + 40, hy + 2),
                  (hx + 26, hy - 12), (hx + 8, hy - 20), (hx - 10, hy - 14),
                  (hx - 28, hy + 0)], fill=cfg["hair"])
        fig.poly([(hx - 34, hy - 20), (hx - 8, hy - 28), (hx + 20, hy - 24),
                  (hx + 32, hy - 16), (hx + 8, hy - 14), (hx - 15, hy - 12)],
                 fill=cfg["hair_hi"])
    # side locks
    for side in (-1, 1):
        fig.poly([(hx + side * 36, hy - 8), (hx + side * 42, hy + 24),
                  (hx + side * 34, hy + 32), (hx + side * 30, hy + 6)],
                 fill=cfg["hair"])
    return


WHITE_LOCAL = (255, 255, 255, 255)


def body_base(fig, cfg, sh_y=140, hem=None, head_dy=0, sway=0, hand_dx=0):
    cx = 100
    hem = cfg.get("hem", hem or 232)
    # legs / boots
    if cfg.get("short_robe"):
        for side in (-1, 1):
            x = cx + side * 20
            fig.poly([(x - 15, 200), (x + 15, 200), (x + 14, 236), (x - 14, 236)],
                     fill=cfg.get("pants", WOOD_LO))
            fig.line([(x - 10, 210), (x - 10, 232)],
                     fill=rgba(PAPER_LO, 60), width=2)
        for side in (-1, 1):
            x = cx + side * 21
            fig.poly([(x - 12, 234), (x + 12, 234), (x + 12, 246), (x - 12, 246)],
                     fill=cfg["boot"])
            fig.ellipse(x, 246, 14, 4, fill=cfg["boot"])
    else:
        for side in (-1, 1):
            x = cx + side * 22
            fig.poly([(x - 11, 224), (x + 11, 224), (x + 12, 244), (x - 12, 244)],
                     fill=cfg["boot"])
            fig.ellipse(x, 244, 14, 5, fill=cfg["boot"])
            fig.ellipse(x - 2, 226, 6, 4, fill=rgba(PAPER_LO, 60))
    # robe silhouette
    wt = cfg.get("wtop", 56)
    wb = cfg.get("wbot", 96)
    fig.poly([(cx - wb / 2, hem), (cx + wb / 2, hem), (cx + wt / 2, sh_y),
              (cx - wt / 2, sh_y)], fill=cfg["robe"])
    # side shading
    fig.poly([(cx + 8, hem), (cx + wb / 2, hem), (cx + wt / 2, sh_y),
              (cx + 8, sh_y + 10)], fill=rgba(cfg["robe_lo"], 110))
    fig.poly([(cx - wb / 2 + 4, hem - 2), (cx - wb / 2 + 28, hem - 2),
              (cx - wt / 2 + 12, sh_y + 4), (cx - wt / 2 + 2, sh_y + 4)],
             fill=rgba(cfg["robe_hi"], 70))
    # rounded shoulders (softens the robe block)
    for side in (-1, 1):
        fig.ellipse(cx + side * 27, sh_y + 4, 17, 13, fill=cfg["robe"])
    # collar / cross-over
    fig.poly([(cx - 22, sh_y + 2), (cx + 22, sh_y + 2), (cx + 6, sh_y + 34),
              (cx - 6, sh_y + 34)], fill=cfg["inner"])
    fig.line([(cx - 22, sh_y + 3), (cx + 2, sh_y + 48)], fill=cfg["trim"], width=3)
    fig.line([(cx + 22, sh_y + 3), (cx + 8, sh_y + 40)], fill=cfg["trim"], width=2.4)
    # sash
    sy = sh_y + 48
    fig.poly([(cx - wb * 0.32, sy), (cx + wb * 0.32, sy),
              (cx + wb * 0.30, sy + 12), (cx - wb * 0.30, sy + 12)],
             fill=cfg["sash"])
    fig.line([(cx - wb * 0.30, sy + 2), (cx + wb * 0.30, sy + 2)],
             fill=rgba(GOLD_HI, 90), width=1.4)
    # sash knot + tails
    fig.ellipse(cx, sy + 8, 7, 6, fill=cfg["sash"])
    fig.line([(cx - 2, sy + 12), (cx - 8, sy + 26)], fill=cfg["sash"], width=3)
    fig.line([(cx + 2, sy + 12), (cx + 9, sy + 24)], fill=cfg["sash"], width=2.4)
    fig.circle(cx - 8, sy + 27, 2.2, fill=cfg["trim"])
    fig.circle(cx + 9, sy + 25, 2.0, fill=cfg["trim"])
    # hem trim
    fig.line([(cx - wb / 2 + 2, hem - 4), (cx + wb / 2 - 2, hem - 4)],
             fill=cfg["trim"], width=2.4)
    # fold lines
    for k in (-1, 1):
        fig.line([(cx + k * 24, sy + 20), (cx + k * 30, hem - 8)],
                 fill=rgba(cfg["robe_lo"], 80), width=1.4)
    # sleeves + arms
    hl = (cx - 44 - sway + hand_dx, 196)
    hr = (cx + 44 + sway + hand_dx, 196)
    hl_cfg = cfg.get("hand_l", hl)
    hr_cfg = cfg.get("hand_r", hr)
    for side, hand in ((-1, hl_cfg), (1, hr_cfg)):
        sx = cx + side * 24
        sy0 = sh_y + 4
        ex, ey = hand
        fig.poly([(sx, sy0 - 2), (sx + side * 16, sy0 + 2),
                  (ex + side * 9, ey + 8), (ex - side * 6, ey - 2),
                  (sx - side * 2, sy0 + 18)], fill=cfg["robe"])
        fig.poly([(sx + side * 4, sy0 + 4), (sx + side * 16, sy0 + 6),
                  (ex + side * 6, ey + 4), (ex, ey - 1)],
                 fill=rgba(cfg["robe_hi"], 80))
        # sleeve inner shade separates arm from the robe block
        fig.line([(sx + side * 2, sy0 + 8), (sx + side * 9, sy0 + 26),
                  (ex - side * 7, ey + 1)], fill=rgba(cfg["robe_lo"], 170), width=1.6)
        # cuff
        fig.line([(ex - side * 8, ey - 2), (ex + side * 9, ey + 6)],
                 fill=cfg["trim"], width=3)
        # hand
        fig.circle(ex + side * 1, ey + 4, 7, fill=SKIN)
        fig.circle(ex - 1, ey + 2, 4, fill=mix(SKIN, PAPER_HI, 0.25))
    # neck
    fig.poly([(cx - 9, sh_y - 10), (cx + 9, sh_y - 10), (cx + 8, sh_y + 3),
              (cx - 8, sh_y + 3)], fill=SKIN_SH)
    return hl_cfg, hr_cfg


# ---------------------------------------------------------------------------
# props / extras
# ---------------------------------------------------------------------------
def long_ponytail(fig, cfg, sway=0.0):
    pts = bez((112, 52), (176 + sway, 84), (162 + sway, 176), 12)
    fig.line(pts, fill=cfg["hair"], width=22)
    fig.line([(x + 6, y) for x, y in pts], fill=cfg["hair_hi"], width=6)
    fig.line([(x - 6, y) for x, y in pts[:-3]], fill=rgba(cfg["hair_hi"], 60), width=2)
    fig.line([(106, 50), (122, 52)], fill=GOLD_LO, width=4)
    fig.circle(114, 51, 3, fill=GOLD)


def sword_back(fig, cfg):
    # sheath behind, diagonal
    fig.poly([(45, 214), (58, 224), (148, 122), (138, 112)], fill=INK_SOFT)
    fig.poly([(50, 210), (56, 216), (144, 120), (138, 114)], fill=cfg.get("scab", TILE_LO))
    fig.line([(56, 214), (142, 120)], fill=rgba(GOLD, 120), width=2)
    # broken guard + hilt above right shoulder
    fig.line([(134, 132), (152, 112)], fill=GOLD_LO, width=6)
    fig.line([(138, 126), (158, 104)], fill=WOOD, width=7)
    fig.line([(142, 122), (160, 102)], fill=WOOD_HI, width=2.4)
    fig.circle(158, 104, 4, fill=GOLD)


def talisman_belt(fig, cfg):
    for i, (tx, ty) in enumerate([(72, 186), (86, 190), (114, 190), (128, 186)]):
        fig.line([(tx, ty), (tx - 2, ty + 26)], fill=GOLD_LO, width=1.2)
        fig.poly([(tx - 6, ty + 6), (tx + 6, ty + 5), (tx + 5, ty + 26),
                  (tx - 5, ty + 26)], fill=PAPER_HI)
        fig.line([(tx, ty + 10), (tx, ty + 20)], fill=VERMILION, width=2)
        fig.line([(tx - 3, ty + 14), (tx + 3, ty + 14)], fill=VERMILION, width=1.4)


def bell_hand(fig, cfg, hand):
    hx, hy = hand
    fig.line([(hx, hy + 6), (hx, hy + 14)], fill=GOLD_LO, width=2)
    fig.ellipse(hx, hy + 22, 9, 11, fill=BRONZE)
    fig.ellipse(hx - 2, hy + 18, 4, 5, fill=BRONZE_HI)
    fig.circle(hx, hy + 32, 2.2, fill=GOLD_HI)


def herb_basket_back(fig, cfg):
    # basket slung on the back-left
    fig.line([(70, 150), (54, 172), (58, 196)], fill=WOOD_LO, width=2)
    fig.poly([(32, 158), (78, 152), (82, 196), (38, 202)], fill=WOOD)
    fig.ellipse(57, 155, 25, 8, fill=WOOD_HI)
    for k in range(6):
        x = 38 + k * 7
        fig.line([(x, 154), (x - 4 + k, 122 + (k % 3) * 6)], fill=MOSS_LO, width=2)
        fig.ellipse(x - 4 + k, 124 + (k % 3) * 6, 8, 3, fill=LEAF if k % 2 else MOSS_HI)
    fig.line([(42, 178), (74, 174)], fill=GOLD_LO, width=2)


def straw_hat(fig, cfg, hx, hy):
    fig.ellipse(hx, hy - 25, 54, 12, fill=GOLD_LO)
    fig.ellipse(hx, hy - 28, 50, 10, fill=GOLD)
    fig.poly([(hx - 32, hy - 30), (hx, hy - 62), (hx + 32, hy - 30)],
             fill=GOLD_LO)
    fig.poly([(hx - 24, hy - 32), (hx, hy - 58), (hx + 24, hy - 32)],
             fill=GOLD)
    fig.line([(hx, hy - 62), (hx, hy - 68)], fill=GOLD_HI, width=2)
    fig.line([(hx - 40, hy - 28), (hx + 40, hy - 28)],
             fill=rgba(GOLD_HI, 110), width=1.6)
    fig.ellipse(hx, hy - 30, 33, 7, fill=rgba(WOOD_LO, 60))


def shoulder_pole(fig, cfg, hx, hy):
    # pole behind neck
    fig.line([(18, 168), (182, 154)], fill=WOOD, width=5)
    fig.line([(18, 164), (182, 150)], fill=WOOD_HI, width=2)
    for (bx, by) in [(30, 172), (170, 160)]:
        fig.line([(bx, by), (bx, by + 18)], fill=WOOD_LO, width=2)
        fig.poly([(bx - 20, by + 18), (bx + 20, by + 18), (bx + 14, by + 48),
                  (bx - 14, by + 48)], fill=WOOD)
        fig.ellipse(bx, by + 18, 20, 6, fill=WOOD_HI)
        for k in range(3):
            fig.ellipse(bx - 10 + k * 10, by + 24, 5, 4,
                        fill=MOSS if k % 2 else GOLD_LO)
        fig.line([(bx - 16, by + 34), (bx + 16, by + 34)],
                 fill=rgba(WOOD_LO, 120), width=1.2)


def hood_cloak(fig, cfg, hx, hy):
    # hood rim behind head
    fig.ellipse(hx, hy + 4, 48, 46, fill=cfg["robe_lo"])
    fig.ellipse(hx, hy + 8, 40, 38, fill=cfg["robe"])
    fig.poly([(hx - 48, hy + 12), (hx - 40, hy + 66), (hx - 20, hy + 54),
              (hx - 24, hy + 14)], fill=cfg["robe_lo"])
    fig.poly([(hx + 48, hy + 12), (hx + 40, hy + 66), (hx + 20, hy + 54),
              (hx + 24, hy + 14)], fill=cfg["robe_lo"])
    fig.line([(hx - 46, hy + 16), (hx - 34, hy + 58)], fill=cfg["trim"], width=2)


def apron(fig, cfg):
    fig.poly([(74, 186), (126, 186), (132, 228), (68, 228)], fill=cfg["apron"])
    fig.line([(74, 188), (126, 188)], fill=rgba(WOOD_LO, 100), width=2)
    fig.line([(100, 188), (100, 226)], fill=rgba(WOOD_LO, 60), width=1.2)
    fig.circle(88, 200, 2.4, fill=rgba(INK, 70))
    fig.circle(114, 214, 2, fill=rgba(INK, 60))


def lantern_hand(fig, cfg, hand):
    hx, hy = hand
    fig.line([(hx, hy + 8), (hx, hy + 20)], fill=WOOD_LO, width=2)
    fig.ellipse(hx, hy + 32, 13, 16, fill=VERMILION)
    fig.ellipse(hx - 3, hy + 27, 5, 7, fill=VERMILION_HI)
    fig.poly([(hx - 10, hy + 17), (hx + 10, hy + 17), (hx + 7, hy + 12),
              (hx - 7, hy + 12)], fill=GOLD_LO)
    fig.poly([(hx - 8, hy + 47), (hx + 8, hy + 47), (hx, hy + 54)], fill=GOLD)
    fig.line([(hx, hy + 54), (hx, hy + 60)], fill=GOLD_HI, width=2)
    glow = glow_layer((W, H), [(hx, hy + 32, 34, DAWN, 55),
                               (hx, hy + 32, 18, DAWN_HI, 45)], 9)
    fig.img.alpha_composite(glow.resize(fig.img.size, Image.LANCZOS))


def ledger_hands(fig, cfg, hl, hr):
    # open ledger held at chest
    fig.poly([(54, 170), (100, 166), (102, 194), (56, 198)], fill=JADE_DEEP)
    fig.poly([(100, 166), (146, 170), (144, 198), (102, 194)], fill=JADE_DEEP)
    fig.line([(100, 166), (100, 194)], fill=GOLD_LO, width=3)
    for page, x0, x1 in [("l", 62, 96), ("r", 104, 138)]:
        fig.poly([(x0, 174), (x1, 172), (x1 - 1, 190), (x0 + 2, 192)],
                 fill=PAPER_HI)
        for k in range(3):
            fig.line([(x0 + 5, 179 + k * 4), (x1 - 5, 178 + k * 4)],
                     fill=rgba(INK, 80), width=1)
    fig.line([(56, 168), (56, 198)], fill=GOLD_LO, width=2)
    fig.line([(144, 168), (144, 198)], fill=GOLD_LO, width=2)


def jade_plaque(fig, cfg):
    fig.line([(126, 176), (130, 206)], fill=GOLD_LO, width=1.4)
    fig.poly([(122, 204), (138, 204), (136, 224), (124, 224)], fill=JADE)
    fig.line([(122, 204), (138, 204)], fill=GOLD_HI, width=2)
    fig.circle(130, 214, 4, outline=GOLD_HI, width=1.6)


def tongs_hand(fig, cfg, hand):
    hx, hy = hand
    fig.line([(hx - 2, hy + 4), (hx + 8, hy + 36)], fill=BRONZE_LO, width=3)
    fig.line([(hx + 4, hy + 4), (hx - 4, hy + 36)], fill=BRONZE_LO, width=3)
    fig.circle(hx + 8, hy + 36, 3, fill=BRONZE_HI)
    fig.circle(hx - 4, hy + 36, 3, fill=BRONZE_HI)


def hoe_over_shoulder(fig, cfg, hand):
    hx, hy = hand
    # handle from hand up over right shoulder, blade behind
    fig.line([(hx, hy - 2), (hx - 54, hy - 84)], fill=WOOD_HI, width=4)
    fig.poly([(hx - 58, hy - 92), (hx - 42, hy - 100), (hx - 36, hy - 86),
              (hx - 54, hy - 78)], fill=STONE_LO)


def wooden_sword(fig, cfg, hand):
    hx, hy = hand
    fig.line([(hx - 4, hy + 8), (hx + 10, hy - 30)], fill=WOOD_HI, width=4)
    fig.line([(hx + 10, hy - 30), (hx + 14, hy - 40)], fill=WOOD_HI, width=4)
    fig.line([(hx - 10, hy + 2), (hx + 4, hy - 2)], fill=WOOD_LO, width=4)
    fig.circle(hx - 11, hy + 3, 3, fill=GOLD_LO)


def headband(fig, cfg, hx, hy):
    fig.poly([(hx - 38, hy - 22), (hx + 38, hy - 20), (hx + 36, hy - 12),
              (hx - 36, hy - 14)], fill=cfg.get("headband", VERMILION))
    fig.line([(hx - 37, hy - 18), (hx + 37, hy - 16)],
             fill=rgba(GOLD_HI, 100), width=1.2)
    for side in (-1, 1):
        fig.poly([(hx + side * 34, hy - 16), (hx + side * 48, hy - 2),
                  (hx + side * 42, hy + 12), (hx + side * 32, hy - 4)],
                 fill=cfg.get("headband", VERMILION))


def bandana(fig, cfg, hx, hy):
    fig.poly([(hx - 37, hy - 20), (hx + 37, hy - 18), (hx + 35, hy - 9),
              (hx - 35, hy - 11)], fill=cfg.get("bandana", TILE_LO))
    fig.poly([(hx + 32, hy - 14), (hx + 46, hy - 2), (hx + 40, hy + 12),
              (hx + 28, hy - 2)], fill=cfg.get("bandana", TILE_LO))


# ---------------------------------------------------------------------------
# character configs
# ---------------------------------------------------------------------------
CHARS = {
    "shen": dict(
        name="沈砚秋", robe=(52, 78, 74, 255), robe_hi=(82, 116, 108, 255),
        robe_lo=(32, 52, 50, 255), trim=GOLD_LO, inner=PAPER_LO, sash=INK_SOFT,
        boot=INK_SOFT, hair=HAIR, hair_hi=HAIR_HI, hair_style="topknot",
        mouth="flat", brow_tilt=2, long_ponytail=True,
    ),
    "cen": dict(
        name="岑灼", robe=VERMILION, robe_hi=VERMILION_HI, robe_lo=VERMILION_LO,
        trim=GOLD, inner=PAPER_HI, sash=INK_SOFT, boot=INK_SOFT,
        hair=HAIR, hair_hi=HAIR_HI, hair_style="spiky", mouth="grin",
        brow_tilt=3,
    ),
    "sang": dict(
        name="桑小满", robe=MOSS, robe_hi=MOSS_HI, robe_lo=MOSS_LO,
        trim=PAPER_HI, inner=PAPER_LO, sash=GOLD_LO, boot=WOOD_LO,
        hair=HAIR, hair_hi=HAIR_HI, hair_style="buns", mouth="smile",
    ),
    "lu": dict(
        name="陆青禾", robe=mix(SOIL, GOLD_LO, 0.30), robe_hi=mix(SOIL_HI, GOLD, 0.2),
        robe_lo=SOIL, trim=PAPER_LO, inner=PAPER_LO, sash=WOOD,
        boot=WOOD_LO, hair=HAIR, hair_hi=HAIR_HI, hair_style="short",
        mouth="smile", hat=True,
    ),
    "gu": dict(
        name="顾砺", robe=mix(SOIL, VERMILION_LO, 0.35), robe_hi=mix(SOIL_HI, GOLD_LO, 0.3),
        robe_lo=WOOD_LO, trim=GOLD_LO, inner=PAPER_LO, sash=INK_SOFT,
        boot=INK_SOFT, hair=HAIR, hair_hi=HAIR_HI, hair_style="spiky",
        mouth="flat", headband=VERMILION_LO, short_robe=True, hem=210,
        pants=mix(SOIL_HI, GOLD_LO, 0.45), wtop=58, wbot=90,
    ),
    "ying": dict(
        name="阿萤", robe=TILE, robe_hi=TILE_HI, robe_lo=TILE_LO,
        trim=GOLD, inner=PAPER_HI, sash=VERMILION, boot=WOOD_LO,
        hair=HAIR, hair_hi=HAIR_HI, hair_style="buns", mouth="smile",
        child=True, wtop=50, wbot=84, hand_l=(58, 168),
    ),
    "tao": dict(
        name="陶九", robe=WOOD, robe_hi=WOOD_HI, robe_lo=WOOD_LO,
        trim=PAPER_LO, inner=PAPER_LO, sash=SOIL, boot=INK_SOFT,
        hair=HAIR, hair_hi=HAIR_HI, hair_style="short", mouth="flat",
        apron=PAPER_LO, bandana=TILE_LO, stocky=True, wtop=62, wbot=104,
    ),
    "liu": dict(
        name="柳渡", robe=(62, 82, 78, 255), robe_hi=(90, 114, 106, 255),
        robe_lo=(38, 54, 52, 255), trim=GOLD_LO, inner=PAPER_LO, sash=INK_SOFT,
        boot=INK_SOFT, hair=HAIR, hair_hi=HAIR_HI, hair_style="short",
        mouth="smile", hood=True,
    ),
    "player": dict(
        name="执事", robe=(228, 218, 197, 255), robe_hi=PAPER_HI,
        robe_lo=(190, 178, 156, 255), trim=JADE_DEEP, inner=PAPER_HI,
        sash=JADE_DEEP, boot=INK_SOFT, hair=HAIR, hair_hi=HAIR_HI,
        hair_style="topknot", mouth="flat", jade_pin=True,
    ),
}


def draw_char(cid, frame=0):
    cfg = CHARS[cid]
    fig = Fig(W, H, s=3)
    head_dy = [0, -1.5, -2, -1][frame]
    sway = [0, 1.4, 0.6, -1.2][frame]
    hand_dx = [0, 1, 0, -1][frame]
    blink = frame == 2
    hx, hy = 100, 92 + head_dy
    sh_y = 140 + (head_dy * 0.3)

    # back layer
    if cid == "shen":
        long_ponytail(fig, cfg, sway=sway)
        sword_back(fig, cfg)
    if cid == "sang":
        herb_basket_back(fig, cfg)
    if cid == "liu":
        shoulder_pole(fig, cfg, hx, hy)
    if cfg.get("hood"):
        hood_cloak(fig, cfg, hx, hy)
    if cid == "ying":
        # short open cape behind the arms (visible at the sides, not over hands)
        fig.poly([(58, 146), (78, 146), (82, 190), (58, 204), (44, 196)],
                 fill=cfg["robe_lo"])
        fig.poly([(142, 146), (122, 146), (118, 190), (142, 204), (156, 196)],
                 fill=cfg["robe_lo"])
        fig.line([(58, 148), (78, 148)], fill=cfg["trim"], width=2)
        fig.line([(142, 148), (122, 148)], fill=cfg["trim"], width=2)

    hl, hr = body_base(fig, cfg, sh_y=sh_y, head_dy=head_dy, sway=sway,
                       hand_dx=hand_dx)
    # per-character held items / front details
    if cid == "cen":
        talisman_belt(fig, cfg)
        bell_hand(fig, cfg, (hl[0] - 1, hl[1] + 2))
    if cid == "lu":
        # short hoe held in the right hand, blade clear of the body
        hx2, hy2 = hr[0] + 6, hr[1] + 2
        fig.line([(hx2, hy2), (hx2 + 30, hy2 - 44)], fill=WOOD_HI, width=4)
        fig.line([(hx2 + 30, hy2 - 44), (hx2 + 36, hy2 - 58)], fill=WOOD_HI, width=4)
        fig.poly([(hx2 + 34, hy2 - 60), (hx2 + 50, hy2 - 54), (hx2 + 44, hy2 - 44),
                  (hx2 + 30, hy2 - 50)], fill=STONE_LO)
        # herb basket in the left hand
        bx, by = hl[0] - 4, hl[1] + 8
        fig.line([(bx, by), (bx - 4, by + 10)], fill=WOOD_LO, width=2)
        fig.poly([(bx - 20, by + 10), (bx + 12, by + 8), (bx + 10, by + 30),
                  (bx - 16, by + 32)], fill=WOOD)
        fig.ellipse(bx - 4, by + 10, 18, 5, fill=WOOD_HI)
        for k in range(4):
            fig.line([(bx - 14 + k * 7, by + 10), (bx - 16 + k * 8, by - 4)],
                     fill=MOSS_LO, width=2)
            fig.ellipse(bx - 16 + k * 8, by - 5, 6, 2.4, fill=LEAF)
    if cid == "gu":
        # wrist guards
        for hand in (hl, hr):
            fig.line([(hand[0] - 8, hand[1] - 2), (hand[0] + 8, hand[1] + 4)],
                     fill=INK_SOFT, width=5)
            fig.line([(hand[0] - 7, hand[1] - 1), (hand[0] + 7, hand[1] + 4)],
                     fill=GOLD_LO, width=1.6)
        # wooden sword angled outward in the left hand
        sx0, sy0 = hl[0] - 4, hl[1] + 3
        blade = [(sx0 - 3, sy0 - 4), (sx0 - 6, sy0 + 3), (sx0 - 34, sy0 - 30),
                 (sx0 - 30, sy0 - 37)]
        fig.poly(blade, fill=WOOD_HI)
        fig.line([(sx0 - 9, sy0 - 7), (sx0 - 30, sy0 - 30)],
                 fill=mix(WOOD_HI, PAPER_HI, 0.35), width=2)
        fig.line([(sx0 - 8, sy0 + 2), (sx0 + 2, sy0 - 8)], fill=GOLD_LO, width=5)
    if cid == "ying":
        lantern_hand(fig, cfg, (hl[0] - 2, hl[1] + 2))
    if cid == "tao":
        apron(fig, cfg)
        hx2, hy2 = hr[0] + 8, hr[1] + 2
        fig.line([(hx2 - 2, hy2), (hx2 + 26, hy2 - 34)], fill=BRONZE_LO, width=3)
        fig.line([(hx2 + 5, hy2 - 2), (hx2 + 22, hy2 - 38)], fill=BRONZE_LO, width=3)
        fig.line([(hx2 + 20, hy2 - 34), (hx2 + 30, hy2 - 42)],
                 fill=BRONZE, width=4)
        fig.line([(hx2 + 19, hy2 - 36), (hx2 + 26, hy2 - 44)],
                 fill=VERMILION_HI, width=2)
    if cid == "player":
        ledger_hands(fig, cfg, hl, hr)
        jade_plaque(fig, cfg)
    if cid == "liu":
        # abacus at the belt
        fig.poly([(118, 176), (146, 176), (146, 196), (118, 196)], fill=WOOD_LO)
        for k in range(3):
            fig.line([(120, 181 + k * 5), (144, 181 + k * 5)], fill=GOLD, width=1.6)
            for j in range(3):
                fig.circle(124 + j * 7, 181 + k * 5, 1.6, fill=PAPER_HI)

    # face + hair
    face_base(fig, hx, hy, cfg, blink=blink)
    if cid == "lu":
        straw_hat(fig, cfg, hx, hy)
    if cid == "gu":
        headband(fig, cfg, hx, hy)
    if cid == "tao":
        bandana(fig, cfg, hx, hy)
        # soot smudges
        fig.ellipse(hx + 24, hy + 14, 7, 3.4, fill=rgba(INK_SOFT, 80))
        fig.ellipse(hx - 26, hy + 18, 5, 2.6, fill=rgba(INK_SOFT, 70))
    if cid == "liu":
        # hood rim over the hair
        fig.poly([(hx - 48, hy + 4), (hx - 42, hy - 28), (hx, hy - 44),
                  (hx + 42, hy - 28), (hx + 48, hy + 4), (hx + 40, hy - 4),
                  (hx + 30, hy - 20), (hx - 30, hy - 20), (hx - 40, hy - 4)],
                 fill=cfg["robe_lo"])
        fig.line([(hx - 42, hy - 24), (hx + 42, hy - 24)], fill=cfg["trim"], width=2)
    if cid == "cen":
        fig.circle(hx + 27, hy + 19, 3.4, fill=VERMILION)
        fig.circle(hx + 27, hy + 19, 1.4, fill=VERMILION_HI)
    if cid == "sang":
        for k in range(3):
            fig.circle(hx + 20 + k * 5, hy + 16 + (k % 2) * 3, 1.2,
                       fill=rgba(SKIN_SH, 150))
        fig.line([(hx + 34, hy - 28), (hx + 44, hy - 40)], fill=MOSS_LO, width=2)
        fig.ellipse(hx + 44, hy - 41, 6, 2.4, fill=LEAF)
        fig.ellipse(hx + 40, hy - 36, 5, 2, fill=LEAF_HI)

    img = out(fig)
    if cfg.get("child"):
        # scale down around the feet
        small = img.resize((int(img.width * 0.84), int(img.height * 0.84)),
                           Image.LANCZOS)
        plate = Image.new("RGBA", img.size, (0, 0, 0, 0))
        plate.alpha_composite(small, ((img.width - small.width) // 2,
                                      img.height - small.height - 2))
        img = plate
    if cfg.get("stocky"):
        pass
    return img


# ---------------------------------------------------------------------------
# avatar (256, circular ink/paper frame)
# ---------------------------------------------------------------------------
def avatar(cid):
    frame = draw_char(cid, 0)
    # crop head + shoulders from 400x520
    crop = frame.crop((65, 22, 335, 292)).resize((240, 240), Image.LANCZOS)
    plate = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(plate)
    d.ellipse([2, 2, 254, 254], fill=INK_SOFT)
    # paper disc, slightly warm
    d.ellipse([8, 8, 248, 248], fill=(40, 56, 50, 255))
    # radial glow
    for i in range(20):
        a = int(30 * (1 - i / 20))
        d.ellipse([8 + i * 2, 8 + i * 2, 248 - i * 2, 248 - i * 2],
                  outline=rgba(TILE, a), width=2)
    mask = Image.new("L", (256, 256), 0)
    dm = ImageDraw.Draw(mask)
    dm.ellipse([12, 12, 244, 244], fill=255)
    plate.alpha_composite(Image.composite(crop, Image.new("RGBA", (240, 240), (0, 0, 0, 0)), mask.crop((8, 8, 248, 248)).resize((240, 240), Image.LANCZOS)).resize((236, 236), Image.LANCZOS), (10, 10))
    # jade ring + corner studs
    d = ImageDraw.Draw(plate)
    d.ellipse([2, 2, 254, 254], outline=OUTLINE, width=8)
    d.ellipse([10, 10, 246, 246], outline=JADE_DEEP, width=3)
    d.ellipse([16, 16, 240, 240], outline=rgba(GOLD_HI, 60), width=1)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        x = 128 + math.cos(a) * 112
        y = 128 + math.sin(a) * 112
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=GOLD_LO, outline=INK, width=1)
    return plate


def build_all():
    for cid in CHARS:
        for frame in range(4):
            img = draw_char(cid, frame)
            save(img, os.path.join(ART, "chars", f"{cid}_idle_{frame+1:02d}.png"))
        save(avatar(cid), os.path.join(ART, "avatars", f"avatar_{cid}_256.png"))
    print("CHARS_OK")


if __name__ == "__main__":
    build_all()
