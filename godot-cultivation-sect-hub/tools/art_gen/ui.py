"""回焰坪 · UI kit: dark ink-lacquer panels, chips, icons, nav, red dot.

Dark high-contrast UI over the dawn scene; paper/ink/jade/vermilion/gold only.
No white rounded cards, no yellow task bars, no green capsules, no "+" badges.
All icons are original primitives, readable at 48 px and in grayscale.
"""
from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw, ImageFilter

from kit import (BRONZE, BRONZE_HI, BRONZE_LO, DAWN, DAWN_HI, EMBER, EMBER_HI,
                 GOLD, GOLD_DEEP, GOLD_HI, GOLD_LO, INK, INK_DEEP, INK_SOFT,
                 INK_TEAL, JADE, JADE_DARK, JADE_DEEP, JADE_HI, MIST, MOSS,
                 MOSS_HI, MOSS_LO, OUTLINE, PAPER, PAPER_HI, PAPER_LO, STONE,
                 STONE_HI, STONE_LO,
                 TILE, TILE_DEEP, TILE_HI, TILE_LO, VERMILION, VERMILION_DEEP,
                 VERMILION_HI, VERMILION_LO, WATER, WATER_HI, WATER_LO, WOOD,
                 WOOD_HI, WOOD_LO, Fig, finish, font, grain, mix, rgba, save,
                 SERIF, SERIF_BLACK, SANS, SANS_BOLD)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
UI = os.path.join(ROOT, "assets", "art", "ui")
DOCS = os.path.join(ROOT, "docs", "art")

PANEL = (20, 29, 27, 242)
PANEL_HI = (34, 47, 43, 242)
EDGE = (11, 17, 16, 255)
HAIR = (217, 164, 65, 120)


def icon_finish(fig, size=128, outline=4):
    img = fig.result(size, size)
    return finish(img, outline=outline, top=1.0, bottom=1.0, grain_amt=0)


def cut_panel(fig, x0, y0, x1, y1, cut, fill, edge=EDGE, hair=HAIR,
              hair_w=1.5, studs=False):
    pts = [(x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1 - cut),
           (x1 - cut, y1), (x0 + cut, y1), (x0, y1 - cut), (x0, y0 + cut)]
    fig.poly(pts, fill=fill)
    fig.poly(pts, outline=edge, width=3)
    inset = 5
    hp = [(x0 + cut + inset, y0 + inset), (x1 - cut - inset, y0 + inset),
          (x1 - inset, y0 + cut + inset), (x1 - inset, y1 - cut - inset),
          (x1 - cut - inset, y1 - inset), (x0 + cut + inset, y1 - inset),
          (x0 + inset, y1 - cut - inset), (x0 + inset, y0 + cut + inset)]
    fig.poly(hp, outline=hair, width=hair_w)
    if studs:
        for px, py in [(x0 + cut + 2, y0 + cut + 2), (x1 - cut - 2, y0 + cut + 2),
                       (x0 + cut + 2, y1 - cut - 2), (x1 - cut - 2, y1 - cut - 2)]:
            fig.circle(px, py, 3.0, fill=JADE_DEEP)
            fig.circle(px - 0.8, py - 0.8, 1.2, fill=JADE_HI)


def build_panels():
    # dark lacquer panel (9-slice): 128x128, cut corners, gold hairline
    fig = Fig(128, 128, s=4)
    cut_panel(fig, 4, 4, 124, 124, 12, PANEL, hair=HAIR, studs=True)
    # top sheen
    fig.line([(22, 10), (106, 10)], fill=rgba(PAPER_HI, 26), width=2)
    save(icon_finish(fig, 128, outline=3), os.path.join(UI, "ui_panel_dark.png"))

    # lighter inset panel
    fig = Fig(128, 128, s=4)
    cut_panel(fig, 4, 4, 124, 124, 10, PANEL_HI, hair=rgba(JADE, 90))
    save(icon_finish(fig, 128, outline=3), os.path.join(UI, "ui_panel_inset.png"))

    # paper nameplate / bubble (world layer)
    fig = Fig(128, 64, s=4)
    pts = [(12, 6), (116, 6), (124, 14), (124, 50), (116, 58), (12, 58),
           (4, 50), (4, 14)]
    fig.poly(pts, fill=PAPER)
    fig.poly(pts, outline=EDGE, width=3)
    fig.poly([(16, 12), (112, 12), (116, 16), (116, 48), (112, 52), (16, 52),
              (12, 48), (12, 16)], outline=rgba(INK, 60), width=1.4)
    save(icon_finish(fig, 128, outline=3), os.path.join(UI, "ui_nameplate_paper.png"))
    # same at 256x64 for chat/pill? separate chat asset below

    # chip (9-slice 128x64)
    fig = Fig(128, 64, s=4)
    cut_panel(fig, 3, 3, 125, 61, 9, (26, 37, 34, 238), hair=rgba(GOLD_LO, 90))
    # jade left notch
    fig.poly([(3, 20), (9, 20), (9, 44), (3, 44)], fill=JADE_DEEP)
    save(icon_finish(fig, 128, outline=3), os.path.join(UI, "ui_chip_dark.png"))
    # chip w/o notch
    fig = Fig(128, 64, s=4)
    cut_panel(fig, 3, 3, 125, 61, 9, (26, 37, 34, 238), hair=rgba(GOLD_LO, 70))
    save(icon_finish(fig, 128, outline=3), os.path.join(UI, "ui_chip_plain.png"))

    # quest banner 9-slice 256x132
    fig = Fig(256, 132, s=4)
    cut_panel(fig, 4, 4, 252, 128, 14, (18, 27, 25, 244), hair=rgba(GOLD, 110))
    # woven top cord
    pts = [(10, 16), (128, 10), (246, 16)]
    fig.line(pts, fill=GOLD_LO, width=3)
    for k in range(11):
        x = 18 + k * 21
        fig.line([(x, 11), (x + 11, 17)], fill=rgba(GOLD, 90), width=1.2)
    # side stitch marks
    for x in (20, 236):
        for y in (44, 66, 88, 110):
            fig.line([(x - 3, y), (x + 3, y)], fill=rgba(PAPER_LO, 100), width=1.4)
    save(icon_finish(fig, 256, outline=3), os.path.join(UI, "ui_banner_quest.png"))

    # chat pill 256x132
    fig = Fig(256, 132, s=4)
    cut_panel(fig, 4, 4, 252, 128, 12, (19, 29, 27, 236), hair=rgba(JADE, 80))
    fig.ellipse(30, 34, 13, 10, fill=rgba(JADE_DEEP, 160))
    fig.line([(24, 38), (36, 38)], fill=PAPER, width=2)
    fig.line([(28, 30), (32, 30)], fill=PAPER, width=2)
    save(icon_finish(fig, 256, outline=3), os.path.join(UI, "ui_chat_pill.png"))

    # primary button 256x96, vermilion lacquer
    fig = Fig(256, 96, s=4)
    pts = [(26, 6), (230, 6), (250, 26), (250, 70), (230, 90), (26, 90),
           (6, 70), (6, 26)]
    fig.poly(pts, fill=VERMILION)
    fig.poly([(30, 10), (226, 10), (244, 28), (244, 68), (226, 86), (30, 86),
              (12, 68), (12, 28)], fill=mix(VERMILION, VERMILION_LO, 0.28))
    fig.poly(pts, outline=EDGE, width=4)
    fig.poly([(26, 12), (230, 12), (244, 28), (244, 68), (230, 84), (26, 84),
              (12, 68), (12, 28)], outline=GOLD_LO, width=2)
    # side seals
    for x in (26, 230):
        fig.circle(x, 48, 8, outline=GOLD_HI, width=2)
        fig.poly([(x, 42), (x + 5, 48), (x, 54), (x - 5, 48)], fill=GOLD)
    save(icon_finish(fig, 256, outline=3), os.path.join(UI, "ui_button_primary.png"))
    # secondary / disabled
    for name, fill, hair, txtc in [
        ("ui_button_secondary.png", (42, 58, 52, 245), JADE_DEEP, PAPER),
        ("ui_button_disabled.png", (46, 48, 46, 235), (120, 120, 112, 90), (150, 148, 138, 255)),
    ]:
        fig = Fig(256, 96, s=4)
        cut_panel(fig, 12, 8, 244, 88, 14, fill, hair=rgba(hair, 120), studs=False)
        for x in (34, 222):
            fig.circle(x, 48, 6, outline=rgba(txtc, 100), width=2)
        save(icon_finish(fig, 256, outline=3), os.path.join(UI, name))

    # nav underline 160x14
    fig = Fig(160, 14, s=4)
    fig.rrect(6, 3, 154, 11, 4, fill=rgba(JADE, 210))
    fig.rrect(16, 5, 144, 9, 2, fill=rgba(JADE_HI, 160))
    save(icon_finish(fig, 160, outline=2), os.path.join(UI, "ui_nav_underline.png"))

    # avatar frame 160
    fig = Fig(160, 160, s=4)
    fig.circle(80, 80, 75, outline=EDGE, width=6)
    fig.circle(80, 80, 69, outline=JADE_DEEP, width=4)
    fig.circle(80, 80, 64, outline=rgba(GOLD, 100), width=1.6)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        x = 80 + math.cos(a) * 70
        y = 80 + math.sin(a) * 70
        fig.circle(x, y, 4.5, fill=GOLD_LO)
        fig.circle(x - 1, y - 1, 1.6, fill=GOLD_HI)
    save(icon_finish(fig, 160, outline=3), os.path.join(UI, "ui_avatar_frame.png"))

    # progress trough + fill 64x32 (9-slice)
    fig = Fig(64, 32, s=4)
    fig.rrect(2, 6, 62, 26, 6, fill=(12, 18, 17, 255))
    fig.rrect(2, 6, 62, 26, 6, outline=EDGE, width=3)
    fig.rrect(6, 10, 58, 22, 4, fill=(40, 54, 48, 255))
    save(icon_finish(fig, 64, outline=2), os.path.join(UI, "ui_progress_trough.png"))
    fig = Fig(64, 32, s=4)
    fig.rrect(2, 6, 62, 26, 6, fill=JADE_DEEP)
    fig.rrect(2, 6, 62, 18, 6, fill=rgba(JADE, 160))
    for x in (14, 32, 50):
        fig.line([(x, 9), (x, 23)], fill=rgba(PAPER_HI, 70), width=1.2)
    save(icon_finish(fig, 64, outline=2), os.path.join(UI, "ui_progress_fill.png"))

    # full-width fades for HUD separation (not cards)
    # T-20261130-010: the top fade must be opaque at the top edge and 0 at its
    # bottom edge (bottom fade inverse). The previous flags were swapped, which
    # left a hard 118-alpha cut at y=520 behind the top HUD (visible seam).
    for name, h, flip in [("ui_top_fade.png", 480, True), ("ui_bottom_fade.png", 480, False)]:
        fade = Image.new("RGBA", (1080, h), (0, 0, 0, 0))
        px = fade.load()
        for y in range(h):
            t = y / (h - 1)
            if flip:
                t = 1 - t
            a = int(118 * t ** 1.4)
            for x in range(1080):
                px[x, y] = (10, 16, 14, a)
        save(fade, os.path.join(UI, name))

    # red dot (40 -> 20 display)
    fig = Fig(40, 40, s=4)
    fig.circle(20, 20, 17, fill=VERMILION_HI)
    fig.circle(20, 20, 14, fill=EMBER)
    fig.circle(15, 15, 5, fill=rgba(PAPER_HI, 160))
    fig.circle(20, 20, 18.5, outline=PAPER, width=2.4)
    save(icon_finish(fig, 40, outline=1.5), os.path.join(UI, "ui_red_dot.png"))


# ---------------------------------------------------------------------------
# icons (128, display 48-72)
# ---------------------------------------------------------------------------
def icon_lingshi():
    fig = Fig(128, 128, s=4)
    # jade ore cluster
    fig.poly([(24, 92), (38, 50), (58, 62), (62, 94)], fill=JADE_DEEP)
    fig.poly([(46, 96), (62, 34), (86, 52), (88, 98)], fill=JADE)
    fig.poly([(78, 96), (92, 58), (108, 70), (110, 96)], fill=JADE_DEEP)
    fig.poly([(62, 34), (78, 44), (70, 66), (58, 58)], fill=JADE_HI)
    fig.poly([(38, 50), (50, 44), (48, 68), (38, 62)], fill=JADE_HI)
    # gold base band
    fig.poly([(18, 92), (110, 92), (102, 106), (26, 106)], fill=WOOD_LO)
    fig.line([(24, 94), (104, 94)], fill=GOLD_LO, width=2)
    fig.circle(88, 40, 3, fill=GOLD_HI)
    fig.circle(46, 46, 2.2, fill=GOLD_HI)
    return icon_finish(fig, 128, outline=4)


def icon_xianghuo():
    fig = Fig(128, 128, s=4)
    # bronze censer bowl
    fig.ellipse(64, 96, 42, 14, fill=BRONZE_LO)
    fig.poly([(24, 74), (104, 74), (94, 100), (34, 100)], fill=BRONZE)
    fig.ellipse(64, 74, 40, 11, fill=BRONZE_HI)
    fig.ellipse(64, 74, 30, 7, fill=BRONZE_LO)
    # incense sticks + ember
    for x, h in [(52, 38), (64, 26), (76, 42)]:
        fig.line([(x, 74), (x + 2, 74 - h)], fill=WOOD_LO, width=3)
        fig.circle(x + 2, 74 - h, 4, fill=EMBER_HI)
        fig.circle(x + 2, 74 - h, 2, fill=GOLD_HI)
    # rising smoke curl
    pts = [(64, 22), (58, 12), (68, 6)]
    fig.line(pts, fill=rgba(MIST, 160), width=3)
    fig.arc(64, 20, 10, 8, 180, 360, fill=rgba(MIST, 120), width=2.4)
    # warm halo
    fig.circle(64, 48, 40, fill=rgba(DAWN, 24))
    return icon_finish(fig, 128, outline=4)


def icon_power():
    fig = Fig(128, 128, s=4)
    # sword
    fig.poly([(60, 18), (70, 18), (74, 80), (64, 86), (56, 80)], fill=PAPER_LO)
    fig.line([(65, 22), (65, 78)], fill=PAPER_HI, width=2)
    fig.line([(44, 82), (84, 82)], fill=GOLD_LO, width=6)
    fig.line([(64, 86), (64, 104)], fill=WOOD_LO, width=7)
    fig.circle(64, 108, 4, fill=GOLD)
    # seal square
    fig.rrect(78, 62, 112, 96, 5, fill=VERMILION)
    fig.rrect(82, 66, 108, 92, 3, outline=VERMILION_DEEP, width=2)
    fig.poly([(95, 72), (101, 84), (95, 96), (89, 84)], fill=GOLD_HI)
    return icon_finish(fig, 128, outline=4)


def icon_lingchao():
    fig = Fig(128, 128, s=4)
    # crescent moon (punch a transparent bite)
    fig.circle(64, 54, 36, fill=GOLD)
    fig.d.ellipse([48 * fig.S, 14 * fig.S, 108 * fig.S, 74 * fig.S],
                  fill=(0, 0, 0, 0))
    # waves
    for k in range(3):
        y = 86 + k * 12
        fig.arc(64, y, 46 - k * 4, 12, 190, 350, fill=WATER_HI if k == 0 else WATER,
                width=5)
        fig.arc(64, y - 4, 36 - k * 4, 8, 200, 340, fill=rgba(PAPER_HI, 90), width=2)
    fig.circle(98, 30, 4, fill=GOLD_HI)
    fig.circle(34, 44, 2.6, fill=GOLD_HI)
    return icon_finish(fig, 128, outline=4)


def icon_affairs():
    fig = Fig(128, 128, s=4)
    # scroll
    fig.rrect(26, 28, 98, 104, 7, fill=PAPER)
    fig.rrect(31, 33, 93, 99, 5, outline=rgba(INK, 70), width=1.6)
    for k in range(4):
        fig.line([(40, 48 + k * 12), (82, 48 + k * 12)], fill=rgba(INK, 110), width=2)
    # rolled ends
    fig.rrect(18, 22, 106, 38, 7, fill=PAPER_LO)
    fig.rrect(18, 94, 106, 110, 7, fill=PAPER_LO)
    fig.line([(22, 30), (102, 30)], fill=rgba(WOOD_LO, 110), width=2)
    # seal
    fig.rrect(72, 72, 102, 102, 4, fill=VERMILION)
    fig.rrect(77, 77, 97, 97, 2, outline=GOLD_HI, width=1.6)
    fig.circle(87, 87, 4, fill=GOLD_HI)
    return icon_finish(fig, 128, outline=4)


def icon_knot():
    fig = Fig(128, 128, s=4)
    # center diamond
    fig.poly([(64, 50), (82, 64), (64, 78), (46, 64)], fill=VERMILION)
    fig.poly([(64, 56), (75, 64), (64, 72), (53, 64)], fill=GOLD)
    # loops
    for side in (-1, 1):
        fig.arc(64 + side * 28, 48, 20, 16, 180, 360, fill=VERMILION, width=7)
        fig.arc(64 + side * 28, 80, 20, 16, 0, 180, fill=VERMILION, width=7)
        fig.line([(64 + side * 8, 78), (64 + side * 22, 100),
                  (64 + side * 12, 108)], fill=VERMILION, width=6)
    fig.circle(64, 64, 6, fill=GOLD_LO)
    return icon_finish(fig, 128, outline=4)


def nav_taofa():
    fig = Fig(128, 128, s=4)
    # gate
    fig.line([(24, 106), (24, 52)], fill=VERMILION, width=9)
    fig.line([(104, 106), (104, 52)], fill=VERMILION, width=9)
    fig.line([(14, 50), (114, 50)], fill=VERMILION, width=9)
    fig.poly([(10, 46), (118, 46), (98, 30), (30, 30)], fill=TILE_LO)
    fig.line([(18, 50), (110, 50)], fill=GOLD_LO, width=2)
    # crossed swords
    for side in (-1, 1):
        fig.line([(64 - side * 18, 104), (64 + side * 26, 68)], fill=PAPER_LO, width=5)
        fig.poly([(64 + side * 24, 70), (64 + side * 32, 64), (64 + side * 30, 74)],
                 fill=GOLD)
        fig.line([(64 - side * 22, 96), (64 - side * 14, 102)], fill=GOLD_LO, width=4)
    return icon_finish(fig, 128, outline=4)


def nav_xianyou():
    fig = Fig(128, 128, s=4)
    # two seated friends + tea
    for side, col in [(-1, JADE), (1, VERMILION)]:
        cx = 64 + side * 28
        fig.circle(cx, 52, 14, fill=SKIN_LOCAL)
        fig.poly([(cx - 18, 88), (cx + 18, 88), (cx + 12, 66), (cx - 12, 66)],
                 fill=col)
        fig.circle(cx - 4, 50, 1.6, fill=INK)
        fig.circle(cx + 4, 50, 1.6, fill=INK)
    # tea table + cup
    fig.rrect(28, 92, 100, 104, 3, fill=WOOD)
    fig.ellipse(64, 92, 14, 5, fill=PAPER_HI)
    fig.ellipse(64, 90, 9, 3, fill=WATER_LO)
    fig.arc(64, 78, 5, 4, 200, 340, fill=rgba(MIST, 140), width=2)
    return icon_finish(fig, 128, outline=4)


SKIN_LOCAL = (246, 214, 184, 255)


def nav_beibao():
    fig = Fig(128, 128, s=4)
    # cloth bundle
    fig.poly([(26, 70), (102, 66), (96, 108), (34, 110)], fill=(206, 188, 160, 255))
    fig.poly([(26, 70), (66, 60), (102, 66), (78, 82), (58, 76)],
             fill=(222, 206, 178, 255))
    fig.poly([(26, 70), (58, 76), (52, 84), (30, 78)], fill=(184, 163, 132, 255))
    # knot + loops
    fig.line([(64, 62), (64, 78)], fill=VERMILION_DEEP, width=4)
    for side in (-1, 1):
        fig.arc(64 + side * 12, 60, 12, 9, 180, 360, fill=VERMILION, width=4)
    fig.circle(64, 78, 5, fill=VERMILION)
    fig.line([(34, 88), (50, 84)], fill=rgba(WOOD_LO, 90), width=2)
    fig.line([(78, 86), (94, 90)], fill=rgba(WOOD_LO, 90), width=2)
    return icon_finish(fig, 128, outline=4)


def nav_chucheng():
    fig = Fig(128, 128, s=4)
    # mountain-pass gate seen from the front
    fig.line([(30, 104), (30, 58)], fill=VERMILION, width=9)
    fig.line([(76, 104), (76, 58)], fill=VERMILION, width=9)
    fig.poly([(20, 52), (86, 52), (78, 40), (28, 40)], fill=TILE_LO)
    fig.line([(18, 54), (88, 54)], fill=GOLD_LO, width=3)
    fig.poly([(36, 58), (70, 58), (70, 104), (36, 104)], fill=(23, 33, 30, 255))
    for k in range(3):
        fig.line([(44 + k * 9, 68 + k * 11), (52 + k * 9, 74 + k * 11)],
                 fill=rgba(PAPER_LO, 150), width=2)
    # outward arrow
    fig.line([(84, 88), (108, 74)], fill=GOLD, width=5)
    fig.poly([(104, 62), (122, 70), (110, 84)], fill=GOLD)
    fig.line([(94, 98), (110, 90)], fill=GOLD_LO, width=3)
    return icon_finish(fig, 128, outline=4)


def icon_close():
    fig = Fig(96, 96, s=4)
    fig.circle(48, 48, 36, fill=(30, 42, 38, 245))
    fig.circle(48, 48, 36, outline=EDGE, width=3)
    fig.line([(34, 34), (62, 62)], fill=PAPER, width=6)
    fig.line([(62, 34), (34, 62)], fill=PAPER, width=6)
    return icon_finish(fig, 96, outline=3)


def icon_arrow():
    fig = Fig(64, 64, s=4)
    fig.line([(18, 32), (46, 32)], fill=PAPER, width=6)
    fig.line([(34, 18), (48, 32), (34, 46)], fill=PAPER, width=6)
    return icon_finish(fig, 64, outline=2)


def icon_lock():
    fig = Fig(80, 80, s=4)
    fig.arc(40, 32, 16, 16, 180, 360, fill=GOLD_LO, width=6)
    fig.rrect(20, 32, 60, 70, 6, fill=GOLD_LO)
    fig.rrect(25, 37, 55, 65, 4, outline=GOLD_HI, width=2)
    fig.circle(40, 49, 5, fill=INK_SOFT)
    fig.line([(40, 53), (40, 60)], fill=INK_SOFT, width=3)
    return icon_finish(fig, 80, outline=3)


def icon_time():
    fig = Fig(80, 80, s=4)
    fig.circle(40, 42, 28, fill=(34, 48, 43, 255))
    fig.circle(40, 42, 28, outline=GOLD_LO, width=3)
    fig.line([(40, 42), (40, 24)], fill=PAPER, width=4)
    fig.line([(40, 42), (54, 48)], fill=PAPER, width=3)
    fig.circle(40, 42, 3, fill=GOLD)
    for k in range(12):
        a = k * math.pi / 6
        x0 = 40 + math.cos(a) * 22
        y0 = 42 + math.sin(a) * 22
        x1 = 40 + math.cos(a) * 25
        y1 = 42 + math.sin(a) * 25
        fig.line([(x0, y0), (x1, y1)], fill=rgba(PAPER_LO, 140), width=1)
    return icon_finish(fig, 80, outline=3)


def icon_claim():
    fig = Fig(96, 96, s=4)
    # golden ribbon + blank tag
    pts = [(8, 72), (32, 44), (62, 44), (88, 70)]
    fig.line(pts, fill=GOLD_LO, width=10)
    fig.line(pts, fill=GOLD, width=6)
    for x, y in [(10, 72), (86, 70)]:
        fig.poly([(x - 9, y - 6), (x + 7, y - 10), (x + 6, y + 8), (x - 10, y + 5)],
                 fill=GOLD)
        fig.line([(x - 4, y), (x - 12, y + 12)], fill=GOLD_LO, width=4)
    fig.poly([(34, 48), (62, 48), (60, 78), (36, 78)], fill=PAPER)
    fig.poly([(34, 48), (62, 48), (60, 78), (36, 78)], outline=GOLD_LO, width=2)
    fig.circle(48, 62, 6, outline=GOLD_LO, width=2)
    return icon_finish(fig, 96, outline=3)


# --- T-20261130-009 retry: backpack / action icons (additive, same 128 grid) --
def icon_herb():
    """青芜草: three tied stalks (bag item)."""
    fig = Fig(128, 128, s=4)

    def leaf(x, y, ang, L=16, W=5, col=MOSS_HI):
        a = math.radians(ang)
        dx, dy = math.cos(a), math.sin(a)
        px, py = -dy, dx
        fig.poly([(x, y),
                  (x + dx * L * 0.45 + px * W, y + dy * L * 0.45 + py * W),
                  (x + dx * L, y + dy * L),
                  (x + dx * L * 0.45 - px * W, y + dy * L * 0.45 - py * W)],
                 fill=col)

    for (x0, y0), (x1, y1) in [((56, 106), (44, 38)), ((64, 106), (64, 22)),
                               ((72, 106), (86, 42))]:
        fig.line([(x0, y0), (x1, y1)], fill=MOSS_LO, width=5)
        for t, ang, col in [(0.34, -36, MOSS_HI), (0.58, 28, MOSS),
                            (0.82, -24, MOSS_HI)]:
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            leaf(x, y, ang, 15, 5, col)
    fig.line([(46, 96), (82, 96)], fill=VERMILION, width=7)
    fig.line([(48, 104), (80, 104)], fill=GOLD_LO, width=3)
    fig.circle(64, 100, 4, fill=GOLD)
    return icon_finish(fig, 128, outline=4)


def icon_pill():
    """辟谷丹: gourd + two elixir pills (bag item)."""
    fig = Fig(128, 128, s=4)
    fig.ellipse(60, 86, 26, 27, fill=PAPER_LO)
    fig.ellipse(60, 86, 21, 22, fill=PAPER)
    fig.ellipse(60, 48, 17, 18, fill=PAPER_LO)
    fig.ellipse(60, 48, 12, 13, fill=PAPER_HI)
    fig.rrect(54, 24, 66, 40, 5, fill=WOOD)
    fig.rrect(55, 20, 65, 30, 4, fill=WOOD_HI)
    fig.line([(46, 66), (74, 66)], fill=VERMILION, width=7)
    fig.poly([(60, 74), (68, 86), (60, 98), (52, 86)], fill=VERMILION)
    fig.poly([(60, 79), (64, 86), (60, 93), (56, 86)], fill=GOLD_HI)
    for x, y, r in [(96, 94, 11), (107, 83, 8)]:
        fig.circle(x, y, r, fill=GOLD_HI)
        fig.circle(x - r * 0.3, y - r * 0.3, r * 0.35, fill=GOLD)
    return icon_finish(fig, 128, outline=4)


def icon_fish():
    """鱼食: koi + feed pellets (bag item)."""
    fig = Fig(128, 128, s=4)
    fig.poly([(44, 78), (20, 58), (24, 94)], fill=GOLD_LO)
    fig.ellipse(68, 76, 32, 17, fill=GOLD)
    fig.ellipse(70, 72, 22, 10, fill=GOLD_HI)
    fig.poly([(56, 60), (74, 48), (82, 64)], fill=GOLD_LO)
    fig.poly([(70, 90), (84, 100), (92, 88)], fill=GOLD_LO)
    fig.circle(92, 72, 3, fill=INK)
    for x, y, r in [(44, 34, 6), (58, 26, 5), (72, 34, 6), (86, 27, 4)]:
        fig.circle(x, y, r, fill=BRONZE_HI)
        fig.circle(x - r * 0.35, y - r * 0.35, r * 0.3, fill=GOLD_HI)
    return icon_finish(fig, 128, outline=4)


def icon_pouch():
    """灵石袋: cloth pouch with jade ore (bag item)."""
    fig = Fig(128, 128, s=4)
    fig.poly([(44, 52), (52, 34), (64, 44), (58, 58)], fill=JADE_DEEP)
    fig.poly([(58, 50), (68, 30), (80, 42), (72, 56)], fill=JADE)
    fig.poly([(74, 52), (86, 38), (94, 52), (84, 62)], fill=JADE_DEEP)
    fig.poly([(68, 30), (76, 36), (70, 46), (62, 40)], fill=JADE_HI)
    fig.poly([(26, 60), (102, 60), (94, 108), (34, 108)], fill=PAPER_LO)
    fig.poly([(30, 64), (98, 64), (92, 100), (36, 100)],
             fill=(206, 188, 160, 255))
    fig.poly([(26, 60), (44, 50), (84, 50), (102, 60), (82, 70), (46, 70)],
             fill=PAPER)
    fig.line([(40, 70), (88, 70)], fill=VERMILION_DEEP, width=4)
    fig.circle(64, 70, 5, fill=VERMILION)
    fig.poly([(64, 80), (74, 90), (64, 102), (54, 90)], fill=VERMILION)
    fig.circle(64, 90, 4, fill=GOLD_HI)
    fig.line([(30, 82), (46, 78)], fill=rgba(WOOD_LO, 120), width=2)
    return icon_finish(fig, 128, outline=4)


def icon_talisman():
    """旧符纸: aged paper strip + vermilion seal (bag item)."""
    fig = Fig(128, 128, s=4)
    old = (226, 205, 142, 255)
    old_lo = (196, 172, 112, 255)
    fig.poly([(46, 16), (82, 13), (86, 112), (50, 114)], fill=old)
    fig.poly([(46, 16), (60, 16), (56, 114), (50, 114)], fill=old_lo)
    fig.poly([(82, 13), (86, 22), (76, 21)], fill=PAPER_LO)
    fig.poly([(50, 114), (60, 106), (56, 114)], fill=old_lo)
    fig.rrect(56, 70, 84, 98, 4, fill=VERMILION)
    fig.rrect(60, 74, 80, 94, 2, outline=GOLD_HI, width=1.6)
    fig.circle(70, 84, 4, fill=GOLD_HI)
    for y0, y1 in [(30, 38), (44, 52), (58, 64)]:
        fig.line([(58, y0), (78, y1)], fill=rgba(INK, 150), width=3)
    fig.line([(68, 26), (68, 62)], fill=rgba(INK, 110), width=2)
    return icon_finish(fig, 128, outline=4)


def icon_return():
    """返回: circular return arrow (sheet back action)."""
    fig = Fig(128, 128, s=4)
    fig.arc(64, 66, 34, 34, 30, 330, fill=JADE, width=9)
    a = math.radians(30)
    x = 64 + math.cos(a) * 34
    y = 66 + math.sin(a) * 34
    fig.poly([(x + 3, y + 4), (x + 20, y - 2), (x + 13, y - 17)], fill=GOLD)
    fig.circle(64, 66, 11, fill=rgba(JADE_DEEP, 220))
    fig.poly([(64, 56), (72, 66), (64, 76), (56, 66)], fill=JADE_HI)
    return icon_finish(fig, 128, outline=4)


def icon_lamp():
    """灯暖: long-life lamp with warm halo (lamp buff)."""
    fig = Fig(128, 128, s=4)
    fig.circle(64, 58, 42, fill=rgba(DAWN, 36))
    fig.poly([(40, 112), (88, 112), (82, 98), (46, 98)], fill=STONE)
    fig.poly([(46, 98), (82, 98), (78, 90), (50, 90)], fill=STONE_HI)
    fig.rrect(56, 82, 72, 100, 4, fill=STONE_LO)
    fig.rrect(40, 46, 88, 82, 8, fill=BRONZE)
    fig.rrect(46, 52, 82, 76, 5, fill=PAPER_HI)
    fig.poly([(32, 46), (96, 46), (82, 30), (46, 30)], fill=TILE_LO)
    fig.poly([(38, 42), (90, 42), (80, 34), (48, 34)], fill=TILE)
    fig.circle(64, 26, 5, fill=GOLD)
    fig.poly([(64, 58), (73, 70), (64, 80), (55, 70)], fill=EMBER)
    fig.poly([(64, 64), (69, 71), (64, 77), (59, 71)], fill=GOLD_HI)
    fig.circle(40, 64, 4, fill=GOLD_LO)
    fig.circle(88, 64, 4, fill=GOLD_LO)
    return icon_finish(fig, 128, outline=4)


def build_icons():
    icons = {
        "icon_lingshi.png": icon_lingshi(),
        "icon_xianghuo.png": icon_xianghuo(),
        "icon_power.png": icon_power(),
        "icon_lingchao.png": icon_lingchao(),
        "icon_affairs.png": icon_affairs(),
        "icon_questknot.png": icon_knot(),
        "nav_taofa.png": nav_taofa(),
        "nav_xianyou.png": nav_xianyou(),
        "nav_beibao.png": nav_beibao(),
        "nav_chucheng.png": nav_chucheng(),
        "icon_close.png": icon_close(),
        "icon_arrow.png": icon_arrow(),
        "icon_lock.png": icon_lock(),
        "icon_time.png": icon_time(),
        "icon_claim.png": icon_claim(),
        # T-20261130-009 retry additions (bag items / back / lamp buff)
        "icon_herb.png": icon_herb(),
        "icon_pill.png": icon_pill(),
        "icon_fish.png": icon_fish(),
        "icon_pouch.png": icon_pouch(),
        "icon_talisman.png": icon_talisman(),
        "icon_return.png": icon_return(),
        "icon_lamp.png": icon_lamp(),
    }
    for name, img in icons.items():
        save(img, os.path.join(UI, name))


# ---------------------------------------------------------------------------
# UI kit board (evidence / design reference)
# ---------------------------------------------------------------------------
def build_board():
    W, H = 1920, 2600
    board = Image.new("RGB", (W, H), (24, 33, 30))
    d = ImageDraw.Draw(board)
    # paper grain
    board = grain(board.convert("RGBA"), 3, 5).convert("RGB")
    d = ImageDraw.Draw(board)
    # border
    d.rectangle([26, 26, W - 26, H - 26], outline=(217, 164, 65, 255), width=2)
    d.rectangle([34, 34, W - 34, H - 34], outline=(90, 122, 109, 255), width=1)

    serif = font(SERIF, 52)
    serif_s = font(SERIF, 34)
    sans = font(SANS, 24)
    sans_m = font(SANS_BOLD, 26)
    sans_s = font(SANS, 20)

    d.text((70, 58), "回焰坪 · UI 套件", font=serif, fill=(239, 230, 210))
    d.text((72, 122), "dark ink-lacquer UI over the dawn plaza · 1080×2400 设计基准 · 纸/墨/青玉/朱漆/暖金",
           font=sans, fill=(199, 216, 210))
    d.text((72, 152), "UI KIT · T-20261129-008 · 原创程序化生成", font=sans_s,
           fill=(143, 183, 168))

    y = 210
    # --- section: HUD mock ---------------------------------------------------
    d.text((70, y), "顶部 HUD · 恰好 5 项（头像/炼气七层、灵石、香火、战力、灵潮）",
           font=serif_s, fill=(239, 230, 210))
    y += 58
    hud = Image.new("RGB", (1780, 300), (34, 47, 42))
    hd = ImageDraw.Draw(hud)
    # scene sliver behind
    hd.rectangle([0, 0, 1780, 300], fill=(52, 74, 67))
    hd.ellipse([-300, -260, 900, 380], fill=(78, 104, 92))
    hd.ellipse([1100, -220, 2100, 400], fill=(57, 82, 74))
    # avatar
    av = Image.open(os.path.join(ROOT, "assets", "art", "avatars", "avatar_player_256.png")).convert("RGBA")
    av = av.resize((96, 96), Image.LANCZOS)
    hud.paste(av, (36, 52), av)
    frame = Image.open(os.path.join(UI, "ui_avatar_frame.png")).convert("RGBA")
    frame = frame.resize((120, 120), Image.LANCZOS)
    hud.paste(frame, (24, 40), frame)
    hd = ImageDraw.Draw(hud)
    hd.text((152, 62), "炼气七层", font=font(SERIF, 38), fill=(239, 230, 210))
    hd.text((154, 110), "拾烬宗 · 新任执事", font=font(SANS, 24), fill=(143, 183, 168))

    def chip(x, y0, w, icon, label, value):
        img = Image.new("RGBA", (w, 78), (0, 0, 0, 0))
        panel = Image.open(os.path.join(UI, "ui_chip_dark.png")).convert("RGBA").resize((w, 78), Image.LANCZOS)
        img.alpha_composite(panel, (0, 0))
        ic = Image.open(os.path.join(UI, icon)).convert("RGBA")
        ic.thumbnail((52, 52), Image.LANCZOS)
        img.alpha_composite(ic, (18, (78 - ic.height) // 2))
        dd = ImageDraw.Draw(img)
        dd.text((84, 12), label, font=font(SANS, 26), fill=(180, 205, 192))
        dd.text((84, 38), value, font=font(SANS_BOLD, 32), fill=(248, 241, 224))
        hud.paste(img, (x, y0), img)
        return x + w

    x = 500
    x = chip(x, 48, 260, "icon_lingshi.png", "灵石", "1,280") + 16
    x = chip(x, 48, 260, "icon_xianghuo.png", "香火", "310") + 16
    chip(36, 150, 300, "icon_power.png", "战力", "12,480")
    chip(352, 150, 420, "icon_lingchao.png", "灵潮", "02:14:36")
    # 事务 button
    aff = Image.open(os.path.join(UI, "icon_affairs.png")).convert("RGBA")
    aff.thumbnail((86, 86), Image.LANCZOS)
    hud.paste(aff, (1610, 150), aff)
    hd = ImageDraw.Draw(hud)
    hd.rounded_rectangle([1592, 132, 1728, 262], radius=10, outline=(217, 164, 65), width=2)
    hd.text((1614, 234), "事务", font=font(SANS_BOLD, 30), fill=(239, 230, 210))
    hd.ellipse([1692, 140, 1716, 164], fill=(200, 75, 49), outline=(239, 230, 210), width=2)
    board.paste(hud, (70, y))
    y += 330

    # --- section: panels / buttons / banner / chat ---------------------------
    d = ImageDraw.Draw(board)
    d.text((70, y), "面板 / 按钮 / 横幅 / 聊天 · 纸墨 9-slice，无白圆角卡", font=serif_s,
           fill=(239, 230, 210))
    y += 58
    # panel sample
    panel = Image.open(os.path.join(UI, "ui_panel_dark.png")).convert("RGBA").resize((520, 300), Image.LANCZOS)
    board.paste(panel, (70, y), panel)
    d = ImageDraw.Draw(board)
    d.text((100, y + 28), "宗门事务", font=font(SERIF, 38), fill=(239, 230, 210))
    d.line([(100, y + 80), (560, y + 80)], fill=(217, 164, 65), width=2)
    rows = [("今日悬赏", "宗门初立 · 1/3", (200, 75, 49)), ("灵潮", "02:14:36", None),
            ("宗门图鉴", "8 人", None)]
    for i, (a, b, dot) in enumerate(rows):
        ry = y + 100 + i * 58
        d.text((100, ry), a, font=font(SANS_BOLD, 28), fill=(239, 230, 210))
        d.text((430, ry), b, font=font(SANS, 24), fill=(143, 183, 168))
        if dot:
            d.ellipse([383, ry + 2, 403, ry + 22], fill=dot, outline=(239, 230, 210), width=2)
    # buttons
    btn = Image.open(os.path.join(UI, "ui_button_primary.png")).convert("RGBA").resize((400, 120), Image.LANCZOS)
    board.paste(btn, (640, y), btn)
    d = ImageDraw.Draw(board)
    d.text((760, y + 40), "领取开山香火", font=font(SANS_BOLD, 30), fill=(248, 241, 224))
    btn2 = Image.open(os.path.join(UI, "ui_button_disabled.png")).convert("RGBA").resize((400, 120), Image.LANCZOS)
    board.paste(btn2, (640, y + 150), btn2)
    d = ImageDraw.Draw(board)
    d.text((735, y + 190), "升阶 300 香火（还需 90）", font=font(SANS_BOLD, 24), fill=(178, 174, 164))
    # banner sample
    banner = Image.open(os.path.join(UI, "ui_banner_quest.png")).convert("RGBA").resize((760, 160), Image.LANCZOS)
    board.paste(banner, (1080, y), banner)
    knot = Image.open(os.path.join(UI, "icon_questknot.png")).convert("RGBA")
    knot.thumbnail((72, 72), Image.LANCZOS)
    board.paste(knot, (1100, y + 44), knot)
    d = ImageDraw.Draw(board)
    d.text((1180, y + 42), "宗门初立 · 大殿领香火 1/3", font=font(SANS_BOLD, 30), fill=(239, 230, 210))
    d.text((1180, y + 88), "点击查看任务 · 奖励 500 灵石 + 50 香火", font=font(SANS, 22), fill=(170, 195, 182))
    arrow = Image.open(os.path.join(UI, "icon_arrow.png")).convert("RGBA").resize((44, 44), Image.LANCZOS)
    board.paste(arrow, (1780, y + 54), arrow)
    d = ImageDraw.Draw(board)
    d.ellipse([1770, y + 22, 1794, y + 46], fill=(200, 75, 49), outline=(239, 230, 210), width=2)
    # chat
    chat = Image.open(os.path.join(UI, "ui_chat_pill.png")).convert("RGBA").resize((560, 150), Image.LANCZOS)
    board.paste(chat, (1080, y + 190), chat)
    d = ImageDraw.Draw(board)
    d.text((1110, y + 210), "山门闲话 · 本地", font=font(SANS_BOLD, 26), fill=(143, 183, 168))
    d.text((1110, y + 250), "守灯人：灯芯换过了，今晚风小。", font=font(SANS, 24), fill=(239, 230, 210))
    # 9-slice grid markers
    for gx in (70, 590):
        for gy in (y, y + 300):
            pass
    d.text((70, y + 320), "9-slice: panel 128 (边 32) · chip 128×64 (边 24) · banner 256×132 (边 28) · button 256×96 (边 26)",
           font=font(SANS, 20), fill=(143, 183, 168))
    y += 380

    # --- section: icons ------------------------------------------------------
    d = ImageDraw.Draw(board)
    d.text((70, y), "图标 · 128 画布 / 2px 墨线 + 纸/青玉/朱漆/暖金；灰度可辨 · 22 图标 + 4 导航",
           font=serif_s, fill=(239, 230, 210))
    y += 56
    names = [("icon_lingshi.png", "灵石"), ("icon_xianghuo.png", "香火"),
             ("icon_power.png", "战力"), ("icon_lingchao.png", "灵潮"),
             ("icon_affairs.png", "事务"), ("icon_questknot.png", "任务"),
             ("nav_taofa.png", "讨伐"), ("nav_xianyou.png", "仙友"),
             ("nav_beibao.png", "背包"), ("nav_chucheng.png", "出城"),
             ("icon_claim.png", "可领取"), ("icon_lock.png", "锁定"),
             ("icon_time.png", "计时"), ("icon_close.png", "关闭"),
             ("icon_return.png", "返回"), ("icon_lamp.png", "灯暖"),
             ("icon_herb.png", "青芜草"), ("icon_pill.png", "辟谷丹"),
             ("icon_fish.png", "鱼食"), ("icon_pouch.png", "灵石袋"),
             ("icon_talisman.png", "旧符纸")]
    for i, (fn, label) in enumerate(names):
        x = 84 + (i % 7) * 190
        yy = y + (i // 7) * 170
        ic = Image.open(os.path.join(UI, fn)).convert("RGBA")
        ic.thumbnail((112, 112), Image.LANCZOS)
        board.paste(ic, (x + 32, yy), ic)
        d = ImageDraw.Draw(board)
        d.text((x + 52, yy + 120), label, font=font(SANS_BOLD, 24),
               fill=(199, 216, 210))
        # tile box
        d.rounded_rectangle([x + 8, yy - 8, x + 168, yy + 152], radius=6,
                            outline=(74, 96, 87), width=1)
    y += 530

    # --- bottom nav states ---------------------------------------------------
    d = ImageDraw.Draw(board)
    d.text((70, y), "底部导航 · 4 个等权 · 选中=青玉下划线 + 8% 纸光", font=serif_s,
           fill=(239, 230, 210))
    y += 60
    # nav strip
    hd2 = Image.new("RGB", (1780, 260), (30, 42, 38))
    h2 = ImageDraw.Draw(hd2)
    h2.rectangle([0, 0, 1780, 260], fill=(26, 36, 33))
    for i, (fn, label) in enumerate([("nav_taofa.png", "讨伐"), ("nav_xianyou.png", "仙友"),
                                     ("nav_beibao.png", "背包"), ("nav_chucheng.png", "出城")]):
        x = 40 + i * 440
        sel = i == 1
        ic = Image.open(os.path.join(UI, fn)).convert("RGBA")
        ic.thumbnail((100, 100), Image.LANCZOS)
        if not sel:
            a = ic.getchannel("A").point(lambda v: int(v * 0.72))
            ic.putalpha(a)
        hd2.paste(ic, (x + 90, 40), ic)
        if sel:
            h2.rounded_rectangle([x + 60, 200, x + 220, 244], radius=6, fill=(52, 72, 64))
            hd2.paste(ic, (x + 90, 40), ic)
        h2.text((x + 78, 160), label, font=font(SANS_BOLD, 36),
                fill=(248, 241, 224) if sel else (150, 172, 160))
        if sel:
            h2.rounded_rectangle([x + 58, 220, x + 222, 230], radius=5, fill=(143, 183, 168))
    board.paste(hd2, (70, y))
    d = ImageDraw.Draw(board)
    d.text((70, y + 280), "红点 ≤3 · 只标可领取；事务/讨伐/任务横幅；20px 烬红 + 纸色描边 + ≤1.2Hz 呼吸",
           font=font(SANS, 22), fill=(199, 216, 210))
    y += 330

    # --- palette + rules -----------------------------------------------------
    d = ImageDraw.Draw(board)
    d.text((70, y), "色板与材质规则", font=serif_s, fill=(239, 230, 210))
    pal = [("墨", "#1C2422", (28, 36, 34)), ("宣纸", "#EFE6D2", (239, 230, 210)),
           ("青瓦", "#3E7A6E", (62, 122, 110)), ("青玉", "#8FB7A8", (143, 183, 168)),
           ("朱漆", "#A8452F", (168, 69, 47)), ("烬红", "#C84B31", (200, 75, 49)),
           ("暖金", "#D9A441", (217, 164, 65)), ("晨光", "#F2C98A", (242, 201, 138)),
           ("青石", "#C9C0AC", (201, 192, 172)), ("水青", "#7FB8AD", (127, 184, 173))]
    for i, (label, hexv, col) in enumerate(pal):
        x = 80 + (i % 5) * 350
        yy = y + 54 + (i // 5) * 92
        d.rounded_rectangle([x, yy, x + 64, yy + 64], radius=4, fill=col,
                            outline=(239, 230, 210), width=2)
        d.text((x + 78, yy + 4), label, font=font(SANS_BOLD, 26), fill=(239, 230, 210))
        d.text((x + 78, yy + 34), hexv, font=font(SANS, 20), fill=(170, 195, 182))
    rules = [
        "· 顶部恰好 5 项；资源不是按钮，无“+”",
        "· 右侧仅 1 个“事务”；行内“可领取”文字标签",
        "· 全屏红点 ≤3，只标可领取，领取即清",
        "· 同一时间 1 张 bottom sheet；无死按钮",
        "× 白圆角卡 / 黄色任务条 / 绿色胶囊 / 8 红点图标农场",
    ]
    for i, tx in enumerate(rules):
        d.text((70, y + 250 + i * 34), tx, font=font(SANS, 22),
               fill=(199, 216, 210) if tx.startswith("·") else (226, 150, 128))
    os.makedirs(DOCS, exist_ok=True)
    save(board, os.path.join(DOCS, "ui_kit_board.png"))


def build_all():
    build_panels()
    build_icons()
    build_board()
    print("UI_OK")


if __name__ == "__main__":
    build_all()
