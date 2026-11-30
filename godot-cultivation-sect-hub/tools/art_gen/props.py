"""回焰坪 · 20+ original props (2x PNG, bottom-centre pivot).

青瓦/朱漆/夯土/石/竹/苔; dawn key light upper-left; unified deep-teal ink.
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

from kit import (BRONZE, BRONZE_HI, BRONZE_LO, DAWN, DAWN_HI, EMBER, EMBER_HI, GOLD,
                 GOLD_DEEP, GOLD_HI, GOLD_LO, INK, INK_DEEP, INK_SOFT, JADE,
                 JADE_HI, JADE_DEEP, LEAF, LEAF_GOLD, LEAF_HI, MOSS, MOSS_HI,
                 MOSS_LO, MIST, OUTLINE, PAPER, PAPER_HI, PAPER_LO, SKIN, SOIL,
                 SOIL_HI, STONE, STONE_DEEP, STONE_HI, STONE_LO, TILE, TILE_DEEP,
                 TILE_HI, TILE_LO, VERMILION, VERMILION_DEEP, VERMILION_HI,
                 VERMILION_LO, WATER, WATER_DEEP, WATER_HI, WATER_LO, WOOD,
                 WOOD_HI, WOOD_LO, Fig, bez, finish, glow_layer, mix, rgba,
                 save)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ART = os.path.join(ROOT, "assets", "art", "props")


def out(fig, w, h, outline=5, top=1.03, bottom=0.9, rims=None):
    img = fig.result(w * 2, h * 2)
    rims = rims or [(DAWN_HI, 0.20, 3, 0.8, 0.55)]
    img = finish(img, outline=outline, top=top, bottom=bottom, rims=rims,
                 grain_amt=2.0)
    return img


def shadow(fig, cx, cy, rx, ry, a=48):
    fig.ellipse(cx, cy, rx, ry, fill=(12, 20, 18, a))


# ---------------------------------------------------------------------------
# trees / greenery
# ---------------------------------------------------------------------------
def tree():
    W, H = 320, 420
    fig = Fig(W, H, s=3)
    shadow(fig, 160, 400, 96, 20, 52)
    # trunk with branches
    trunk = [(146, 392), (150, 330), (142, 270), (154, 210)]
    fig.poly([(132, 392), (162, 396), (166, 300), (158, 238), (172, 196),
              (156, 194), (142, 244), (138, 302), (126, 392)],
             fill=WOOD)
    fig.line([(140, 340), (120, 300), (104, 262)], fill=WOOD_LO, width=7)
    fig.line([(160, 330), (184, 292), (198, 260)], fill=WOOD_LO, width=6)
    fig.line([(150, 370), (136, 340), (130, 316)], fill=rgba(WOOD_HI, 90), width=3)
    for (sx, sy, ex, ey) in [(156, 246, 214, 196), (146, 254, 96, 210),
                             (150, 290, 196, 260), (152, 292, 108, 288)]:
        fig.line([(sx, sy), (ex, ey)], fill=WOOD_LO, width=5)
    # foliage lobes: layered, light upper-left
    rng = random.Random(21)
    lobes = [(120, 186, 56), (164, 160, 62), (212, 180, 52), (88, 226, 46),
             (140, 224, 50), (196, 226, 48), (168, 208, 55), (232, 218, 38),
             (64, 196, 34), (250, 250, 30), (110, 156, 40)]
    for (cx, cy, r) in lobes:
        base = mix(MOSS_LO, MOSS, rng.random() * 0.5)
        fig.ellipse(cx, cy + 8, r * 0.95, r * 0.72, fill=rgba(MOSS_LO, 80))
        fig.ellipse(cx, cy, r, r * 0.76, fill=base)
        fig.ellipse(cx - r * 0.22, cy - r * 0.18, r * 0.62, r * 0.46,
                    fill=mix(base, LEAF_HI, 0.32))
        # leaf clusters
        for k in range(6):
            a = rng.uniform(0, math.tau)
            d = rng.uniform(0.2, 0.75) * r
            lx = cx + math.cos(a) * d
            ly = cy + math.sin(a) * d * 0.7
            rr = rng.uniform(3, 7)
            col = LEAF_HI if (lx < cx and ly < cy) else LEAF
            fig.ellipse(lx, ly, rr, rr * 0.62, fill=col)
    # warm dawn tips
    for k in range(10):
        lx = rng.uniform(70, 255)
        ly = rng.uniform(135, 210)
        fig.ellipse(lx, ly, rng.uniform(3, 6), rng.uniform(2, 4),
                    fill=rgba(LEAF_GOLD, 110))
    # hanging little lantern in the tree (sect flavour)
    fig.line([(244, 252), (244, 268)], fill=WOOD_LO, width=2)
    fig.ellipse(244, 276, 8, 10, fill=VERMILION)
    fig.ellipse(242, 274, 3, 4, fill=VERMILION_HI)
    fig.poly([(240, 266), (248, 266), (246, 262), (242, 262)], fill=GOLD_LO)
    fig.line([(244, 286), (244, 292)], fill=GOLD, width=2)
    img = out(fig, W, H, outline=5)
    save(img, os.path.join(ART, "prop_tree_chunju.png"))


def bamboo():
    W, H = 240, 360
    fig = Fig(W, H, s=3)
    shadow(fig, 120, 344, 64, 16, 44)
    rng = random.Random(5)
    stalks = [(84, -8), (112, 4), (144, -3), (172, 8), (62, 6)]
    for i, (bx, lean) in enumerate(stalks):
        top = 40 + i * 12
        pts = [(bx, 344), (bx + lean * 0.4, 250), (bx + lean, 160),
               (bx + lean * 1.4, top)]
        fig.line(pts, fill=mix(MOSS_LO, JADE_DEEP, 0.4), width=9)
        fig.line([(x - 1, y) for x, y in pts], fill=JADE,
                 width=3.4)
        for k in range(6):
            t = 0.15 + k * 0.14
            yy = 344 + (top - 344) * t
            xx = bx + lean * t
            fig.line([(xx - 6, yy), (xx + 6, yy)], fill=JADE_DEEP, width=3)
            # leaves
            side = -1 if k % 2 else 1
            for j in range(3):
                lx = xx + side * (16 + j * 12)
                ly = yy - 8 - j * 8
                fig.line([(xx, yy), (lx, ly)], fill=MOSS_LO, width=2)
                fig.ellipse(lx, ly, 11, 3.4, fill=LEAF if j % 2 else MOSS_HI)
                fig.ellipse(lx - 2, ly - 1, 5, 1.6, fill=LEAF_HI)
    # moss base
    for k in range(6):
        fig.ellipse(rng.uniform(60, 190), 340 + rng.uniform(-4, 4),
                    rng.uniform(8, 18), rng.uniform(3, 6), fill=rgba(MOSS, 80))
    img = out(fig, W, H, outline=5)
    save(img, os.path.join(ART, "prop_bamboo.png"))


def hydrangea():
    W, H = 180, 140
    fig = Fig(W, H, s=3)
    shadow(fig, 90, 128, 56, 10, 44)
    for (cx, cy, r) in [(62, 84, 28), (98, 66, 32), (128, 92, 24), (82, 96, 22)]:
        fig.ellipse(cx, cy + 10, r, r * 0.55, fill=MOSS_LO)
        for k in range(9):
            a = k / 9 * math.tau
            px = cx + math.cos(a) * r * 0.6
            py = cy + math.sin(a) * r * 0.42 - 4
            petal = JADE_HI if (px < cx and py < cy) else mix(JADE, MIST, 0.35)
            for j in range(4):
                aa = j / 4 * math.tau
                fig.ellipse(px + math.cos(aa) * 5, py + math.sin(aa) * 4,
                            3.6, 2.8, fill=petal)
            fig.circle(px, py, 1.8, fill=GOLD_HI)
    # leaves under
    for (lx, ly, ang) in [(40, 110, -20), (140, 114, 15), (70, 122, 0)]:
        fig.ellipse(lx, ly, 20, 7, fill=MOSS_LO)
        fig.ellipse(lx - 4, ly - 2, 13, 4, fill=MOSS)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_hydrangea.png"))


def rock():
    W, H = 160, 100
    fig = Fig(W, H, s=3)
    shadow(fig, 80, 90, 58, 10, 42)
    pts = [(20, 78), (30, 46), (56, 26), (98, 22), (130, 40),
                    (140, 68), (120, 86), (58, 88)]
    fig.poly(pts, fill=STONE_LO)
    fig.poly([(26, 76), (36, 48), (62, 32), (96, 28), (86, 44), (48, 58),
              (34, 78)], fill=STONE)
    fig.poly([(52, 30), (92, 26), (120, 44), (96, 44)], fill=rgba(STONE_HI, 150))
    for (mx, my, r) in [(44, 56, 10), (98, 40, 7), (120, 66, 8), (70, 78, 6)]:
        fig.ellipse(mx, my, r, r * 0.45, fill=rgba(MOSS, 130))
        fig.ellipse(mx - 2, my - 1, r * 0.5, r * 0.25, fill=rgba(MOSS_HI, 120))
    fig.line([(56, 38), (74, 62), (102, 70)], fill=rgba(STONE_DEEP, 110), width=1.6)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_rock.png"))


# ---------------------------------------------------------------------------
# stone lantern / flags / railings / steps
# ---------------------------------------------------------------------------
def stone_lantern():
    W, H = 110, 180
    fig = Fig(W, H, s=3)
    shadow(fig, 55, 170, 40, 8, 42)
    # base + post
    fig.poly([(22, 168), (88, 168), (82, 154), (28, 154)], fill=STONE_LO)
    fig.poly([(34, 154), (76, 154), (72, 144), (38, 144)], fill=STONE)
    fig.poly([(46, 144), (64, 144), (62, 86), (48, 86)], fill=STONE)
    fig.poly([(48, 144), (54, 144), (54, 86), (48, 86)], fill=rgba(STONE_HI, 130))
    # light box
    fig.poly([(30, 88), (80, 88), (76, 56), (34, 56)], fill=STONE)
    fig.poly([(38, 82), (72, 82), (69, 62), (41, 62)], fill=DAWN)
    fig.poly([(38, 82), (54, 82), (54, 62), (41, 62)], fill=DAWN_HI)
    fig.line([(55, 62), (55, 82)], fill=STONE_DEEP, width=2)
    fig.line([(41, 72), (69, 72)], fill=STONE_DEEP, width=2)
    # cap + finial
    fig.poly([(20, 56), (90, 56), (70, 34), (40, 34)], fill=TILE_LO)
    fig.poly([(32, 34), (78, 34), (68, 20), (42, 20)], fill=TILE)
    fig.line([(20, 56), (90, 56)], fill=TILE_DEEP, width=3)
    fig.circle(55, 16, 6, fill=GOLD_LO)
    fig.circle(54, 14, 2.2, fill=GOLD_HI)
    # moss
    for (mx, my, w_, h_) in [(30, 152, 12, 4), (72, 158, 10, 3), (78, 92, 5, 4)]:
        fig.ellipse(mx, my, w_, h_, fill=rgba(MOSS, 110))
    glow = glow_layer((W, H), [(55, 70, 40, DAWN, 45), (55, 70, 22, DAWN_HI, 40)], 8)
    fig.img.alpha_composite(glow.resize(fig.img.size, Image.LANCZOS))
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_stone_lantern.png"))


def flag():
    W, H = 110, 260
    fig = Fig(W, H, s=3)
    shadow(fig, 55, 250, 28, 7, 38)
    fig.line([(50, 250), (50, 18)], fill=WOOD_LO, width=6)
    fig.line([(48, 250), (48, 18)], fill=WOOD_HI, width=2)
    fig.ellipse(50, 16, 5, 5, fill=GOLD)
    fig.poly([(53, 34), (102, 46), (98, 156), (53, 146)], fill=VERMILION)
    fig.poly([(53, 34), (80, 41), (78, 150), (53, 146)], fill=rgba(GOLD, 30))
    fig.line([(53, 36), (100, 47)], fill=GOLD_HI, width=2)
    # emblem: ember diamond
    fig.poly([(76, 78), (88, 96), (76, 114), (64, 96)], outline=GOLD_HI, width=2)
    fig.poly([(76, 86), (82, 96), (76, 106), (70, 96)], fill=GOLD)
    # tassels
    for k in (-1, 0, 1):
        fig.line([(70 + k * 6, 150), (70 + k * 6, 166)], fill=VERMILION_LO, width=2)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_flag.png"))


def railing():
    W, H = 220, 90
    fig = Fig(W, H, s=3)
    fig.line([(8, 64), (212, 58)], fill=WOOD, width=7)
    fig.line([(8, 34), (212, 28)], fill=WOOD, width=5)
    for x in (14, 62, 110, 158, 206):
        fig.line([(x, 30), (x, 82)], fill=VERMILION_LO, width=5)
        fig.circle(x, 27, 3.4, fill=GOLD)
    fig.line([(8, 32), (212, 26)], fill=rgba(WOOD_HI, 150), width=2)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_railing.png"))


def steps():
    W, H = 280, 70
    fig = Fig(W, H, s=3)
    for i in range(3):
        y = 16 + i * 16
        inset = i * 20
        fig.poly([(10 + inset, y), (270 - inset, y),
                  (270 - inset + 7, y + 18), (10 + inset - 7, y + 18)],
                 fill=mix(STONE, STONE_LO, i * 0.17))
        fig.line([(10 + inset, y), (270 - inset, y)], fill=STONE_HI, width=2)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_steps.png"))


# ---------------------------------------------------------------------------
# courtyard objects
# ---------------------------------------------------------------------------
def incense_burner():
    W, H = 120, 150
    fig = Fig(W, H, s=3)
    shadow(fig, 60, 140, 36, 8, 42)
    # stand
    for x in (28, 60, 92):
        fig.line([(x, 138), (x + (x - 60) * 0.1, 100)], fill=BRONZE_LO, width=6)
    fig.poly([(18, 98), (102, 98), (94, 124), (26, 124)], fill=BRONZE_LO)
    fig.poly([(24, 100), (96, 100), (90, 118), (30, 118)], fill=BRONZE)
    fig.ellipse(60, 98, 42, 12, fill=BRONZE_HI)
    fig.ellipse(60, 97, 34, 9, fill=BRONZE_LO)
    # incense sticks + glow
    for x in (50, 60, 70):
        fig.line([(x, 96), (x + 2, 76)], fill=WOOD_LO, width=2)
        fig.circle(x + 2, 76, 2.4, fill=EMBER_HI)
    # handles
    for side in (-1, 1):
        fig.arc(60, 104, 48, 20, 190 if side < 0 else 350,
                350 if side < 0 else 550, fill=BRONZE_HI, width=3)
    glow = glow_layer((W, H), [(60, 80, 30, DAWN, 40)], 8)
    fig.img.alpha_composite(glow.resize(fig.img.size, Image.LANCZOS))
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_incense_burner.png"))


def water_vat():
    W, H = 120, 120
    fig = Fig(W, H, s=3)
    shadow(fig, 60, 110, 38, 8, 42)
    fig.poly([(18, 62), (102, 62), (96, 106), (24, 106)], fill=WOOD)
    fig.line([(22, 72), (98, 72)], fill=GOLD_LO, width=3)
    fig.line([(22, 94), (98, 94)], fill=WOOD_LO, width=3)
    fig.ellipse(60, 62, 42, 12, fill=WOOD_HI)
    fig.ellipse(60, 64, 34, 9, fill=WATER_LO)
    fig.ellipse(60, 64, 28, 7, fill=WATER)
    fig.ellipse(50, 61, 12, 3.4, fill=rgba(WATER_HI, 120))
    fig.line([(60, 62), (60, 42)], fill=WOOD_LO, width=3)
    fig.ellipse(60, 40, 8, 10, fill=BRONZE_LO)
    fig.ellipse(58, 38, 3, 4, fill=BRONZE_HI)
    for x in (30, 90):
        fig.ellipse(x, 58, 6, 4, fill=rgba(MOSS, 100))
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_water_vat.png"))


def fish_jar():
    W, H = 80, 94
    fig = Fig(W, H, s=3)
    shadow(fig, 40, 86, 26, 6, 42)
    fig.poly([(14, 40), (66, 40), (62, 82), (18, 82)], fill=PAPER_LO)
    fig.ellipse(40, 40, 26, 8, fill=PAPER)
    fig.ellipse(40, 40, 20, 6, fill=PAPER_HI)
    fig.line([(24, 56), (56, 56)], fill=JADE_DEEP, width=2)
    fig.poly([(34, 64), (40, 58), (46, 64), (40, 72)], fill=GOLD_LO)
    fig.ellipse(40, 37, 12, 4, fill=rgba(GOLD_HI, 160))
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_fish_jar.png"))


def herb_tray():
    W, H = 160, 74
    fig = Fig(W, H, s=3)
    fig.poly([(10, 48), (150, 44), (144, 68), (16, 72)], fill=WOOD)
    fig.ellipse(80, 46, 70, 12, fill=WOOD_HI)
    rng = random.Random(3)
    for k in range(12):
        x = 30 + k * 8
        fig.line([(x, 52), (x + rng.uniform(-8, 8), 32 + rng.uniform(-6, 4))],
                 fill=LEAF_GOLD if k % 2 else MOSS_LO, width=2)
        fig.ellipse(x + 4, 38 + rng.uniform(-4, 4), 6, 2.4,
                    fill=LEAF if k % 2 else MOSS_HI)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_herb_tray.png"))


def notice_board():
    W, H = 160, 180
    fig = Fig(W, H, s=3)
    shadow(fig, 80, 170, 48, 8, 40)
    for x in (36, 124):
        fig.line([(x, 168), (x, 44)], fill=WOOD_LO, width=6)
    fig.poly([(18, 40), (142, 34), (144, 118), (20, 124)], fill=WOOD)
    fig.poly([(26, 46), (134, 41), (136, 112), (28, 117)], fill=PAPER_LO)
    # posted papers with original scribbles
    for (px, py, w_, h_, rot) in [(44, 56, 40, 44, -3), (94, 60, 32, 38, 2),
                                  (46, 92, 30, 16, 1)]:
        fig.poly([(px, py), (px + w_, py + rot), (px + w_ - 2, py + h_),
                  (px - 2, py + h_ - rot)], fill=PAPER_HI)
        for k in range(3):
            fig.line([(px + 5, py + 8 + k * 9), (px + w_ - 7, py + 7 + k * 9)],
                     fill=rgba(INK, 70), width=1.2)
    fig.poly([(18, 40), (142, 34), (144, 46), (20, 52)], fill=TILE_LO)
    fig.line([(18, 42), (142, 36)], fill=TILE_DEEP, width=2)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_notice_board.png"))


def vendor_cart():
    W, H = 250, 190
    fig = Fig(W, H, s=3)
    shadow(fig, 125, 180, 86, 12, 44)
    # cart body
    fig.poly([(26, 122), (212, 116), (204, 158), (34, 164)], fill=WOOD)
    fig.line([(28, 136), (208, 130)], fill=GOLD_LO, width=3)
    fig.line([(32, 148), (206, 142)], fill=WOOD_LO, width=2)
    # wheels
    for cx in (64, 186):
        fig.circle(cx, 162, 22, fill=WOOD_LO)
        fig.circle(cx, 162, 17, fill=WOOD)
        fig.circle(cx, 162, 5, fill=BRONZE_LO)
        for k in range(6):
            a = k * math.pi / 3
            fig.line([(cx, 162), (cx + math.cos(a) * 16, 162 + math.sin(a) * 16)],
                     fill=WOOD_LO, width=2)
    # awning
    fig.line([(34, 120), (34, 34)], fill=WOOD_LO, width=5)
    fig.line([(210, 118), (210, 32)], fill=WOOD_LO, width=5)
    fig.poly([(12, 38), (232, 32), (224, 52), (20, 58)], fill=VERMILION)
    for k in range(6):
        x = 22 + k * 36
        fig.line([(x, 40), (x + 2, 56)], fill=VERMILION_DEEP, width=3)
    fig.line([(12, 38), (232, 32)], fill=GOLD_HI, width=2)
    # baskets + goods
    for (bx, by, r) in [(66, 112, 22), (126, 110, 18), (170, 114, 20)]:
        fig.ellipse(bx, by, r, r * 0.45, fill=WOOD_HI)
        fig.ellipse(bx, by - 4, r * 0.85, r * 0.4, fill=WOOD)
        for k in range(6):
            a = k / 6 * math.tau
            fig.ellipse(bx + math.cos(a) * r * 0.5, by - 6 + math.sin(a) * r * 0.25,
                        3.4, 2.6, fill=MOSS if k % 2 else GOLD_LO)
    # hanging small lantern
    fig.line([(204, 52), (204, 66)], fill=WOOD_LO, width=2)
    fig.ellipse(204, 74, 9, 11, fill=VERMILION)
    fig.ellipse(202, 72, 3, 4, fill=VERMILION_HI)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_vendor_cart.png"))


def broom():
    W, H = 70, 150
    fig = Fig(W, H, s=3)
    shadow(fig, 35, 142, 18, 5, 38)
    fig.line([(30, 138), (40, 20)], fill=WOOD_HI, width=4)
    fig.ellipse(40, 20, 4, 4, fill=GOLD_LO)
    fig.poly([(26, 138), (44, 136), (52, 128), (36, 128)], fill=GOLD_LO)
    for k in range(8):
        x = 24 + k * 3.4
        fig.line([(x, 130), (x - 4 + k * 0.8, 148)], fill=GOLD, width=2)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_broom.png"))


def lantern_string():
    W, H = 330, 110
    fig = Fig(W, H, s=3)
    rope = bez((6, 20), (165, 66), (324, 16), 18)
    fig.line(rope, fill=WOOD_LO, width=2.4)
    for t in (0.18, 0.5, 0.82):
        i = int(t * (len(rope) - 1))
        x, y = rope[i]
        fig.line([(x, y), (x, y + 12)], fill=WOOD_LO, width=2)
        fig.ellipse(x, y + 26, 13, 17, fill=VERMILION)
        fig.ellipse(x - 4, y + 20, 5, 7, fill=VERMILION_HI)
        fig.poly([(x - 10, y + 11), (x + 10, y + 11), (x + 7, y + 7),
                  (x - 7, y + 7)], fill=GOLD_LO)
        fig.poly([(x - 8, y + 42), (x + 8, y + 42), (x, y + 50)], fill=GOLD)
        fig.line([(x, y + 50), (x, y + 58)], fill=GOLD_HI, width=2)
    img = out(fig, W, H, outline=3)
    save(img, os.path.join(ART, "prop_lantern_string.png"))


def grass_tuft():
    W, H = 100, 62
    fig = Fig(W, H, s=3)
    rng = random.Random(12)
    for k in range(18):
        x = 12 + k * 4.6
        h = 18 + rng.uniform(0, 26)
        lean = rng.uniform(-10, 10)
        fig.line([(x, 58), (x + lean * 0.4, 58 - h * 0.6), (x + lean, 58 - h)],
                 fill=MOSS_LO if k % 2 else MOSS, width=2)
    for k in range(5):
        fig.ellipse(30 + k * 12, 56, 8, 3, fill=rgba(MOSS_HI, 90))
    img = out(fig, W, H, outline=3)
    save(img, os.path.join(ART, "prop_grass_tuft.png"))


def tea_table():
    W, H = 130, 110
    fig = Fig(W, H, s=3)
    shadow(fig, 65, 102, 42, 8, 40)
    fig.poly([(14, 54), (116, 52), (110, 64), (20, 66)], fill=WOOD)
    for x in (26, 102):
        fig.line([(x, 62), (x + 2, 96)], fill=WOOD_LO, width=5)
    fig.poly([(22, 96), (112, 94), (104, 102), (30, 104)], fill=WOOD_LO)
    # teapot + cups
    fig.ellipse(62, 44, 18, 12, fill=TILE_LO)
    fig.ellipse(60, 40, 11, 7, fill=TILE)
    fig.poly([(78, 42), (90, 36), (88, 46)], fill=TILE_LO)
    fig.circle(62, 30, 4, fill=TILE_LO)
    for x in (38, 92):
        fig.ellipse(x, 46, 8, 5, fill=PAPER_HI)
        fig.ellipse(x, 45, 5, 3, fill=WATER_LO)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_tea_table.png"))


def wood_pile():
    W, H = 150, 96
    fig = Fig(W, H, s=3)
    shadow(fig, 75, 88, 58, 8, 40)
    rng = random.Random(4)
    for row in range(3):
        for k in range(3 - row):
            cx = 30 + row * 15 + k * 34
            cy = 78 - row * 16
            fig.rrect(cx - 18, cy - 8, cx + 18, cy + 8, 7, fill=WOOD)
            fig.ellipse(cx + 18, cy, 8, 8, fill=WOOD_HI)
            fig.ellipse(cx + 18, cy, 4, 4, fill=WOOD_LO)
            fig.line([(cx - 14, cy - 3), (cx + 10, cy - 3)],
                     fill=rgba(WOOD_HI, 100), width=1.4)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_wood_pile.png"))


def stone_basin():
    W, H = 140, 92
    fig = Fig(W, H, s=3)
    shadow(fig, 70, 84, 52, 8, 40)
    fig.ellipse(70, 64, 56, 20, fill=STONE_LO)
    fig.ellipse(70, 58, 52, 18, fill=STONE)
    fig.ellipse(70, 58, 44, 14, fill=STONE_DEEP)
    fig.ellipse(70, 59, 40, 12, fill=WATER_LO)
    fig.ellipse(70, 59, 33, 9, fill=WATER)
    fig.ellipse(56, 56, 12, 3, fill=rgba(WATER_HI, 120))
    fig.poly([(56, 72), (84, 72), (80, 88), (60, 88)], fill=STONE_LO)
    for (mx, my, r) in [(26, 62, 8), (108, 66, 7)]:
        fig.ellipse(mx, my, r, r * 0.4, fill=rgba(MOSS, 130))
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_stone_basin.png"))


def signpost():
    W, H = 120, 190
    fig = Fig(W, H, s=3)
    shadow(fig, 60, 180, 26, 6, 40)
    fig.line([(60, 176), (60, 22)], fill=WOOD_LO, width=6)
    fig.poly([(24, 34), (96, 30), (104, 52), (28, 56)], fill=WOOD)
    fig.line([(24, 34), (96, 30)], fill=WOOD_HI, width=2)
    fig.poly([(28, 64), (92, 60), (94, 74), (30, 78)], fill=WOOD)
    # carved arrow + marks
    fig.line([(38, 44), (76, 42)], fill=GOLD_LO, width=3)
    fig.line([(76, 42), (68, 36)], fill=GOLD_LO, width=3)
    fig.line([(76, 42), (68, 48)], fill=GOLD_LO, width=3)
    for k in range(2):
        fig.line([(42, 68 + k * 4), (74, 67 + k * 4)], fill=rgba(GOLD, 120), width=2)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_signpost.png"))


def firewood_basket():
    W, H = 100, 90
    fig = Fig(W, H, s=3)
    shadow(fig, 50, 82, 32, 6, 40)
    fig.poly([(16, 44), (84, 42), (78, 78), (22, 80)], fill=WOOD)
    fig.arc(50, 44, 34, 14, 200, 340, fill=WOOD_HI, width=3)
    for k in range(5):
        fig.line([(26 + k * 12, 46), (30 + k * 11, 74)], fill=rgba(WOOD_LO, 150), width=1.6)
    for k in range(4):
        fig.line([(34 + k * 10, 40), (48 + k * 8, 24)], fill=WOOD_HI, width=3)
        fig.ellipse(48 + k * 8, 24, 4, 4, fill=WOOD_LO)
    img = out(fig, W, H, outline=4)
    save(img, os.path.join(ART, "prop_firewood_basket.png"))


def build_all():
    tree()
    bamboo()
    hydrangea()
    rock()
    stone_lantern()
    flag()
    railing()
    steps()
    incense_burner()
    water_vat()
    fish_jar()
    herb_tray()
    notice_board()
    vendor_cart()
    broom()
    lantern_string()
    grass_tuft()
    tea_table()
    wood_pile()
    stone_basin()
    signpost()
    firewood_basket()


if __name__ == "__main__":
    build_all()
    print("PROPS_OK")
