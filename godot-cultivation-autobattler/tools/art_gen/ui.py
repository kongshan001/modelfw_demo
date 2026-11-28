"""原创 UI kit: ink panels, memorial-tablet cards, furnace gauge, seal chips,
buttons, bars, 24 icons and the 拾烬行 logo. No white rounded cards, no yellow
timer bar, no green realm pills — the anti-reference language from the brief.
"""
from __future__ import annotations

import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from theme import (
    AMBER, AMBER_HI, AMBER_LO, ASH, BASALT, BASALT_2, BONE, EMBER, EMBER_DEEP,
    GOLD, GOLD_HI, INK, INK_2, INK_SOFT, MINT, MINT_HI, MINT_LO, MOSS,
    MOSS_HI, PAPER, PAPER_HI, PAPER_LO, SERIF, SERIF_BLACK, SANS, SANS_BOLD,
    SLATE, VERMILION, VERMILION_DEEP, VERMILION_HI, WHITE, Fig, font, mix,
    rgba, save,
)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "art", "ui")
ICON_OUT = os.path.join(OUT, "icons")
WIP = os.path.join(ROOT, "docs", "shots", "art-impl")


def grain_img(w, h, amount=8, seed=3):
    rng = np.random.default_rng(seed)
    arr = np.zeros((h, w, 4), dtype=np.int16)
    n = rng.normal(0, amount, (h, w, 1))
    arr[..., :3] = np.clip(120 + n, 0, 255)
    arr[..., 3] = 255
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def paper_texture(w, h, alpha=14, seed=5):
    tex = grain_img(w, h, 12, seed).convert("L").filter(ImageFilter.GaussianBlur(0.4))
    tex = Image.merge("RGBA", (tex, tex, tex, tex.point(lambda v: alpha)))
    return tex


def chamfer(w, h, cut=18, top_cut=0):
    pts = [(0, cut), (cut, 0), (w - cut, 0), (w, cut), (w, h - cut),
           (w - cut, h), (cut, h), (0, h - cut)]
    if top_cut:
        pts = [(0, top_cut + cut), (top_cut, 0), (w - top_cut, 0),
               (w, top_cut + cut), (w, h - cut), (w - cut, h), (cut, h),
               (0, h - cut)]
    return pts


def panel(w, h, fill=(13, 16, 19, 235), edge=AMBER_LO, accent=None, cut=20,
          top_cut=0, seed=1):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = chamfer(w, h, cut, top_cut)
    d.polygon(pts, fill=fill)
    # inner gradient
    grad = Image.new("L", (1, h), 0)
    for y in range(h):
        grad.putpixel((0, y), int(18 * (1 - y / h)))
    grad = grad.resize((w, h))
    img.alpha_composite(Image.merge("RGBA", (Image.new("L", (w, h), 0),
                                             Image.new("L", (w, h), 0),
                                             Image.new("L", (w, h), 0),
                                             grad.point(lambda v: int(v * 0.8)))))
    # paper grain
    img.alpha_composite(paper_texture(w, h, 10, seed))
    # bevel edges
    d.line(pts + [pts[0]], fill=edge, width=3, joint="curve")
    inset = [(x + (8 if x < w / 2 else -8), y + (8 if y < h / 2 else -8)) for x, y in pts]
    d.line(inset + [inset[0]], fill=rgba(edge, 90), width=1, joint="curve")
    if accent:
        d.line([(0, h * 0.22), (0, h * 0.78)], fill=accent, width=6)
    # corner studs
    for x, y in ((cut + 8, cut + 8), (w - cut - 8, cut + 8),
                 (cut + 8, h - cut - 8), (w - cut - 8, h - cut - 8)):
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=GOLD)
        d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=INK)
    return img


# ---------------------------------------------------------------------------
# panels / cards
# ---------------------------------------------------------------------------
def gen_panels():
    os.makedirs(OUT, exist_ok=True)
    # generic ink panel 512 (9-slice margins 56)
    save(panel(512, 512, cut=26), os.path.join(OUT, "ui_panel_ink.png"))
    # battle-report strip
    save(panel(1000, 200, fill=(11, 14, 17, 220), cut=14), os.path.join(OUT, "ui_report_strip.png"))
    # bottom card rail backdrop
    rail = Image.new("RGBA", (2160, 760), (0, 0, 0, 0))
    d = ImageDraw.Draw(rail)
    for y in range(760):
        a = int(200 * (y / 760) ** 0.6)
        d.line([(0, y), (2160, y)], fill=(10, 12, 15, a))
    d.line([(0, 2), (2160, 2)], fill=rgba(AMBER_LO, 120), width=2)
    rail.alpha_composite(paper_texture(2160, 760, 12, 9))
    save(rail, os.path.join(OUT, "ui_bottom_rail.png"))


def gen_cards():
    accent = {"shen": (92, 132, 134, 255), "cen": VERMILION, "sang": MOSS_HI}
    for role, col in accent.items():
        w, h = 600, 520
        img = panel(w, h, fill=(15, 18, 21, 242), edge=AMBER_LO if role != "cen" else (150, 68, 46, 255),
                    accent=col, cut=22, top_cut=16, seed={"shen": 11, "cen": 27, "sang": 43}[role])
        d = ImageDraw.Draw(img)
        # memorial-tablet top ledge
        d.polygon([(60, 34), (540, 34), (566, 56), (566, 92), (34, 92), (34, 56)],
                  fill=(23, 27, 30, 255))
        d.line([(60, 34), (540, 34)], fill=AMBER, width=3)
        d.line([(34, 90), (566, 90)], fill=rgba(AMBER_LO, 160), width=2)
        # corner flames
        for sx in (54, 546):
            d.polygon([(sx - 14, 60), (sx, 34), (sx + 14, 60), (sx, 74)], fill=col)
        # faint central seal watermark
        d.arc([w // 2 - 168, h // 2 + 30 - 168, w // 2 + 168, h // 2 + 30 + 168],
              0, 360, fill=rgba(col, 40), width=4)
        d.arc([w // 2 - 130, h // 2 + 30 - 130, w // 2 + 130, h // 2 + 30 + 130],
              0, 360, fill=rgba(col, 30), width=2)
        # base pedestal
        d.polygon([(150, h - 34), (450, h - 34), (486, h - 8), (114, h - 8)],
                  fill=(20, 24, 27, 255))
        d.line([(150, h - 34), (450, h - 34)], fill=AMBER_LO, width=2)
        # ready-state breathing rim
        d.line(chamfer(w, h, 22, 16) + [chamfer(w, h, 22, 16)[0]],
               fill=rgba(AMBER, 80), width=2)
        save(img, os.path.join(OUT, f"ui_card_frame_{role}.png"))


def gen_portrait_frame():
    N = 320
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = cy = N // 2
    oct_pts = []
    for i in range(8):
        a = math.pi / 8 + i * math.pi / 4
        oct_pts.append((cx + math.cos(a) * 150, cy + math.sin(a) * 150))
    # transparent center: only the facet ring is drawn, so portraits show through
    d.line(oct_pts + [oct_pts[0]], fill=(26, 30, 33, 255), width=20, joint="curve")
    d.line(oct_pts + [oct_pts[0]], fill=AMBER_LO, width=7, joint="curve")
    d.arc([cx - 138, cy - 138, cx + 138, cy + 138], 0, 360, fill=rgba(AMBER, 90), width=3)
    d.arc([cx - 118, cy - 118, cx + 118, cy + 118], 0, 360, fill=rgba(GOLD, 60), width=2)
    # cut the inside transparent
    hole = Image.new('L', (N, N), 0)
    ImageDraw.Draw(hole).ellipse([cx - 126, cy - 126, cx + 126, cy + 126], fill=255)
    r, g, b, a = img.split()
    a = Image.composite(Image.new('L', (N, N), 0), a, hole)
    img = Image.merge('RGBA', (r, g, b, a))
    for i in range(8):
        a = math.pi / 8 + i * math.pi / 4
        x = cx + math.cos(a) * 146
        y = cy + math.sin(a) * 146
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=GOLD)
    save(img, os.path.join(OUT, "ui_portrait_frame.png"))


def gen_seals():
    # captain seal 128 (display 56): vermilion stone stamp
    N = 256
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([8, 8, N - 8, N - 8], radius=22, fill=VERMILION_DEEP)
    d.rounded_rectangle([16, 16, N - 16, N - 16], radius=16, fill=VERMILION)
    # chipped edges
    rng = random.Random(8)
    for _ in range(26):
        x = rng.choice([12, N - 12]) + rng.randint(-6, 6)
        y = rng.randint(12, N - 12)
        d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=(0, 0, 0, 0))
    f = font(SERIF_BLACK, 92)
    d.text((N // 2, N // 2 + 4), "宗主", font=f, fill=PAPER_HI, anchor="mm",
           stroke_width=4, stroke_fill=VERMILION_DEEP)
    # seal border pattern
    d.rectangle([26, 26, N - 26, N - 26], outline=rgba(PAPER_HI, 190), width=4)
    for i in range(6):
        x = 26 + i * 34
        d.line([(x, 26), (x + 12, 38)], fill=rgba(PAPER_HI, 110), width=2)
    save(img, os.path.join(OUT, "ui_seal_captain.png"))

    # realm chip 320x96 (9-slice margin 40): vermilion seal chip
    w, h = 320, 96
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([2, 2, w - 2, h - 2], radius=12, fill=(24, 17, 16, 238),
                        outline=VERMILION, width=3)
    d.rounded_rectangle([10, 10, w - 10, h - 10], radius=8,
                        outline=rgba(VERMILION_HI, 120), width=1)
    d.polygon([(8, h // 2), (22, h // 2 - 10), (22, h // 2 + 10)], fill=VERMILION)
    d.polygon([(w - 8, h // 2), (w - 22, h // 2 - 10), (w - 22, h // 2 + 10)], fill=VERMILION)
    # faint lattice
    for i in range(4):
        x = 40 + i * 66
        d.line([(x, 16), (x - 16, h - 16)], fill=rgba(VERMILION, 25), width=2)
    save(img, os.path.join(OUT, "ui_chip_realm.png"))

    # enemy chip (muted gray-violet)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([2, 2, w - 2, h - 2], radius=12, fill=(19, 18, 22, 238),
                        outline=(91, 83, 100, 255), width=3)
    d.rounded_rectangle([10, 10, w - 10, h - 10], radius=8,
                        outline=rgba((128, 119, 137, 255), 120), width=1)
    d.polygon([(8, h // 2), (22, h // 2 - 10), (22, h // 2 + 10)], fill=(91, 83, 100, 255))
    d.polygon([(w - 8, h // 2), (w - 22, h // 2 - 10), (w - 22, h // 2 + 10)],
              fill=(91, 83, 100, 255))
    save(img, os.path.join(OUT, "ui_chip_enemy.png"))

    # stage plaque 360x160
    w, h = 360, 160
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(34, 6), (w - 34, 6), (w - 8, 40), (w - 18, h - 12), (18, h - 12),
               (8, 40)], fill=(17, 20, 23, 240))
    d.line([(34, 6), (w - 34, 6), (w - 8, 40), (w - 18, h - 12), (18, h - 12), (8, 40)],
           fill=AMBER_LO, width=4, joint="curve")
    d.line([(46, 20), (w - 46, 20)], fill=rgba(AMBER, 80), width=2)
    d.arc([w // 2 - 64, h // 2 + 8 - 64, w // 2 + 64, h // 2 + 8 + 64], 0, 360,
          fill=rgba(AMBER, 40), width=2)
    save(img, os.path.join(OUT, "ui_plaque_stage.png"))

    # captain banner above head (48 display -> 96px)
    N = 192
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(52, 20), (140, 20), (152, 40), (152, 128), (96, 168), (40, 128),
               (40, 40)], fill=VERMILION_DEEP)
    d.line([(52, 20), (140, 20), (152, 40), (152, 128), (96, 168), (40, 128),
            (40, 40), (52, 20)], fill=AMBER, width=4, joint="curve")
    f = font(SERIF_BLACK, 52)
    d.text((96, 88), "宗", font=f, fill=PAPER_HI, anchor="mm")
    save(img, os.path.join(OUT, "ui_captain_banner.png"))


def gen_buttons():
    specs = [
        ("ui_button_trust_off", (17, 21, 24, 238), AMBER_LO, PAPER),
        ("ui_button_trust_on", (201, 120, 38, 255), AMBER_HI, (30, 20, 12, 255)),
        ("ui_button_auto_off", (17, 21, 24, 238), AMBER_LO, PAPER),
        ("ui_button_auto_on", (201, 120, 38, 255), AMBER_HI, (30, 20, 12, 255)),
        ("ui_button_speed_1", (17, 21, 24, 238), AMBER_LO, PAPER),
        ("ui_button_speed_2", (201, 120, 38, 255), AMBER_HI, (30, 20, 12, 255)),
        ("ui_button_back", (17, 21, 24, 238), AMBER_LO, PAPER),
        ("ui_button_title", (24, 29, 33, 245), AMBER, PAPER_HI),
    ]
    for name, fill, edge, ink in specs:
        w, h = 260, 188
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        pts = [(26, 8), (w - 26, 8), (w - 8, 30), (w - 8, h - 30), (w - 26, h - 8),
               (26, h - 8), (8, h - 30), (8, 30)]
        d.polygon(pts, fill=fill)
        img.alpha_composite(paper_texture(w, h, 12, 4))
        d.line(pts + [pts[0]], fill=edge, width=4, joint="curve")
        d.line([(30, 24), (w - 30, 24)], fill=rgba(edge, 110), width=2)
        # forge studs
        for x in (30, w - 30):
            d.ellipse([x - 7, h - 34, x + 7, h - 20], fill=GOLD)
            d.ellipse([x - 3, h - 30, x + 3, h - 24], fill=(40, 28, 18, 255))
        save(img, os.path.join(OUT, f"{name}.png"))


def gen_bars():
    # ally HP 240x24 (display 120x12)
    def bar(name, w, h, color, glow, notch="diamond", frame_scale=1):
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle([0, 0, w - 1, h - 1], radius=h // 2, fill=(12, 14, 16, 245),
                            outline=(210, 205, 190, 220), width=max(2, frame_scale))
        # end notches
        if notch == "diamond":
            d.polygon([(0, h // 2), (10, 4), (20, h // 2), (10, h - 4)], fill=(12, 14, 16, 255),
                      outline=(210, 205, 190, 220))
            d.polygon([(w, h // 2), (w - 10, 4), (w - 20, h // 2), (w - 10, h - 4)],
                      fill=(12, 14, 16, 255), outline=(210, 205, 190, 220))
        elif notch == "tri":
            d.polygon([(0, 4), (16, h // 2), (0, h - 4)], fill=(12, 14, 16, 255),
                      outline=(210, 205, 190, 200))
        # inner groove
        d.rounded_rectangle([6, 5, w - 7, h - 6], radius=h // 3, fill=(27, 29, 31, 255))
        save(img, os.path.join(OUT, f"{name}_frame.png"))
        # fill strip
        fill = Image.new("RGBA", (w - 12, h - 10), (0, 0, 0, 0))
        df = ImageDraw.Draw(fill)
        for x in range(fill.width):
            t = x / fill.width
            c = mix(color, glow, 0.25 + 0.35 * (1 - t))
            df.line([(x, 0), (x, fill.height)], fill=c)
        # leading highlight
        df.line([(0, 2), (fill.width, 2)], fill=rgba(WHITE, 90), width=2)
        save(fill, os.path.join(OUT, f"{name}_fill.png"))

    bar("ui_hp_ally", 240, 24, MINT_LO, MINT_HI, "diamond")
    bar("ui_hp_enemy", 192, 20, EMBER_DEEP, EMBER, "tri")
    bar("ui_hp_boss", 1040, 40, EMBER_DEEP, AMBER_HI, "tri", 2)
    # shield overlay strip
    w, h = 240, 24
    sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=h // 2, fill=(12, 14, 16, 0),
                        outline=rgba(AMBER_HI, 210), width=3)
    for i in range(int(w / 14)):
        d.line([(i * 14 + 6, 2), (i * 14 + 12, h - 2)], fill=rgba(AMBER_HI, 90), width=2)
    save(sh, os.path.join(OUT, "ui_hp_shield_overlay.png"))

    # timer furnace gauge 600x40 (display 300x20)
    w, h = 600, 44
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 2, w - 1, h - 3], radius=12, fill=(12, 14, 16, 240),
                        outline=AMBER_LO, width=3)
    for i in range(11):
        x = 12 + i * (w - 24) / 10
        d.line([(x, 4), (x, 12 if i % 5 else 18)], fill=rgba(PAPER, 150), width=2)
    d.polygon([(6, h // 2), (16, 8), (26, h // 2), (16, h - 8)], fill=AMBER_LO)
    d.polygon([(w - 6, h // 2), (w - 16, 8), (w - 26, h // 2), (w - 16, h - 8)], fill=AMBER_LO)
    save(img, os.path.join(OUT, "ui_timer_frame.png"))
    fill = Image.new("RGBA", (w - 16, h - 14), (0, 0, 0, 0))
    df = ImageDraw.Draw(fill)
    for x in range(fill.width):
        t = x / fill.width
        c = mix(AMBER_LO, AMBER_HI, 0.25 + 0.75 * t)
        df.line([(x, 0), (x, fill.height)], fill=c)
    df.line([(0, 2), (fill.width, 2)], fill=rgba(WHITE, 110), width=2)
    save(fill, os.path.join(OUT, "ui_timer_fill.png"))
    # danger overlay (red pulse)
    danger = Image.new("RGBA", (w - 16, h - 14), (0, 0, 0, 0))
    dd = ImageDraw.Draw(danger)
    dd.rectangle([0, 0, danger.width, danger.height], fill=(220, 64, 40, 70))
    save(danger, os.path.join(OUT, "ui_timer_danger.png"))

    # cooldown ring 128
    N = 128
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.arc([8, 8, N - 8, N - 8], 0, 360, fill=rgba(PAPER, 80), width=7)
    d.arc([8, 8, N - 8, N - 8], -90, 30, fill=AMBER_HI, width=7)
    save(img, os.path.join(OUT, "ui_cd_ring.png"))

    # star ember pips 48
    for on in (True, False):
        N = 96
        img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        pts = []
        for i in range(12):
            a = -math.pi / 2 + i * math.pi / 6
            r = 40 if i % 2 == 0 else 16
            pts.append((N / 2 + math.cos(a) * r, N / 2 + math.sin(a) * r))
        if on:
            d.polygon(pts, fill=AMBER)
            d.polygon([(x * 0.72 + N * 0.14, y * 0.72 + N * 0.14) for x, y in pts],
                      fill=AMBER_HI)
            d.ellipse([N / 2 - 10, N / 2 - 10, N / 2 + 10, N / 2 + 10], fill=PAPER_HI)
        else:
            d.polygon(pts, fill=(39, 44, 47, 255))
            d.polygon(pts, outline=(74, 82, 83, 255), width=2)
        save(img, os.path.join(OUT, f"ui_star_{'on' if on else 'off'}.png"))


# ---------------------------------------------------------------------------
# icons (128 px, cream line art + accent)
# ---------------------------------------------------------------------------
def _icon_canvas():
    S = 4
    img = Image.new("RGBA", (128 * S, 128 * S), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img), S


def _ln(d, S, pts, color, w=9):
    d.line([(x * S, y * S) for x, y in pts], fill=color, width=w * S, joint="curve")
    for x, y in (pts[0], pts[-1]):
        d.ellipse([(x - w / 2) * S, (y - w / 2) * S, (x + w / 2) * S, (y + w / 2) * S],
                  fill=color)


def _poly(d, S, pts, color, fill=None, w=8):
    pp = [(x * S, y * S) for x, y in pts]
    if fill:
        d.polygon(pp, fill=fill)
    d.line(pp + [pp[0]], fill=color, width=w * S, joint="curve")


def _circ(d, S, cx, cy, r, color, w=8, fill=None):
    d.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S],
              outline=color, width=w * S, fill=fill)


def _arc(d, S, cx, cy, r, a0, a1, color, w=8):
    d.arc([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], a0, a1,
          fill=color, width=w * S)


def gen_icons():
    os.makedirs(ICON_OUT, exist_ok=True)
    P = PAPER_HI
    icons = {}

    def icon(name, fn):
        img, d, S = _icon_canvas()
        fn(d, S)
        img = img.resize((128, 128), Image.LANCZOS)
        save(img, os.path.join(ICON_OUT, f"{name}.png"))
        icons[name] = img

    def power(d, S):
        _poly(d, S, [(64, 14), (106, 38), (106, 90), (64, 114), (22, 90), (22, 38)], P, w=8)
        _poly(d, S, [(64, 38), (72, 58), (64, 66), (58, 52), (50, 64), (54, 82),
                     (64, 92), (76, 80), (78, 64)], AMBER_HI, fill=AMBER, w=4)

    def timer(d, S):
        _poly(d, S, [(38, 22), (90, 22), (64, 54), (64, 74), (90, 106), (38, 106),
                     (64, 74), (64, 54)], P, w=8)
        _ln(d, S, [(44, 30), (84, 30)], AMBER, 6)
        _ln(d, S, [(44, 98), (84, 98)], AMBER, 6)
        _ln(d, S, [(64, 80), (50, 92)], MINT_HI, 6)

    def guard(d, S):
        _poly(d, S, [(64, 16), (102, 32), (96, 74), (64, 112), (32, 74), (26, 32)], P, w=8)
        _ln(d, S, [(64, 38), (64, 88)], MINT_HI, 8)
        _ln(d, S, [(46, 56), (82, 56)], MINT_HI, 8)

    def talisman(d, S):
        _poly(d, S, [(42, 14), (86, 14), (86, 114), (42, 114)], P, w=8)
        _ln(d, S, [(64, 30), (64, 72)], VERMILION, 7)
        _ln(d, S, [(50, 46), (78, 46)], VERMILION, 6)
        _ln(d, S, [(50, 62), (78, 62)], VERMILION, 6)
        _ln(d, S, [(56, 92), (72, 100)], VERMILION_DEEP, 5)

    def heal(d, S):
        _circ(d, S, 64, 78, 30, P, 8, fill=None)
        _circ(d, S, 64, 44, 20, P, 8)
        _ln(d, S, [(64, 26), (70, 14)], MOSS_HI, 6)
        _ln(d, S, [(70, 28), (84, 18)], MOSS_HI, 6)
        _ln(d, S, [(64, 70), (64, 92)], MINT, 7)
        _ln(d, S, [(52, 80), (76, 80)], MINT, 7)

    def star(d, S):
        pts = []
        for i in range(12):
            a = -math.pi / 2 + i * math.pi / 6
            r = 46 if i % 2 == 0 else 18
            pts.append((64 + math.cos(a) * r, 64 + math.sin(a) * r))
        _poly(d, S, pts, AMBER_HI, fill=AMBER, w=4)

    def trust(d, S):
        _circ(d, S, 64, 64, 40, P, 8)
        _poly(d, S, [(64, 36), (80, 50), (78, 76), (64, 88), (50, 76), (48, 50)], AMBER, w=4,
              fill=AMBER_LO)
        _ln(d, S, [(52, 66), (62, 76), (80, 54)], PAPER_HI, 7)

    def auto(d, S):
        _arc(d, S, 64, 64, 36, 20, 160, P, 8)
        _arc(d, S, 64, 64, 36, 200, 340, P, 8)
        _poly(d, S, [(92, 36), (102, 52), (82, 56)], AMBER_HI, fill=AMBER, w=4)
        _poly(d, S, [(36, 92), (26, 76), (46, 72)], AMBER_HI, fill=AMBER, w=4)

    def speed(d, S):
        _poly(d, S, [(30, 30), (62, 64), (30, 98)], P, w=9)
        _poly(d, S, [(60, 30), (92, 64), (60, 98)], AMBER_HI, w=9)

    def back(d, S):
        _ln(d, S, [(96, 84), (62, 84), (62, 46), (42, 46)], P, 9)
        _poly(d, S, [(42, 30), (18, 46), (42, 62)], AMBER_HI, fill=AMBER, w=4)

    def sword(d, S):
        _ln(d, S, [(32, 100), (90, 34)], P, 9)
        _poly(d, S, [(90, 34), (104, 18), (98, 42), (82, 40)], AMBER_HI, fill=AMBER, w=3)
        _ln(d, S, [(28, 84), (48, 104)], AMBER, 8)

    def burn(d, S):
        _poly(d, S, [(64, 16), (80, 44), (74, 62), (94, 52), (88, 82), (64, 112),
                     (40, 82), (34, 56), (52, 62), (56, 42)], EMBER, fill=(190, 70, 36, 255), w=5)
        _poly(d, S, [(64, 58), (72, 76), (64, 92), (56, 76)], AMBER_HI, fill=AMBER, w=3)

    def shield(d, S):
        _poly(d, S, [(64, 16), (102, 32), (96, 74), (64, 112), (32, 74), (26, 32)], P, w=8)
        d.polygon([(64 * S, 30 * S), (88 * S, 42 * S), (82 * S, 72 * S), (64 * S, 90 * S),
                   (46 * S, 72 * S), (40 * S, 42 * S)], fill=rgba(AMBER, 60))
        _ln(d, S, [(64, 40), (64, 76)], AMBER_HI, 6)

    def warn(d, S):
        _poly(d, S, [(64, 12), (116, 108), (12, 108)], EMBER, fill=(60, 34, 24, 230), w=8)
        _ln(d, S, [(64, 44), (64, 78)], PAPER_HI, 10)
        d.ellipse([(64 - 6) * S, (90 - 6) * S, (64 + 6) * S, (90 + 6) * S], fill=PAPER_HI)

    def boss(d, S):
        _poly(d, S, [(26, 44), (44, 20), (64, 32), (84, 20), (102, 44), (96, 76),
                     (64, 112), (32, 76)], (128, 119, 137, 255), fill=(46, 41, 52, 255), w=7)
        _poly(d, S, [(40, 62), (58, 56), (54, 68)], EMBER, fill=EMBER, w=2)
        _poly(d, S, [(88, 62), (70, 56), (74, 68)], EMBER, fill=EMBER, w=2)
        for i in range(3):
            _ln(d, S, [(48 + i * 16, 84), (48 + i * 16, 96)], AMBER_LO, 3)

    def hp(d, S):
        _poly(d, S, [(64, 102), (26, 66), (26, 44), (44, 30), (64, 44), (84, 30),
                     (102, 44), (102, 66)], (230, 95, 80, 255), fill=(150, 45, 36, 255), w=7)

    def atk(d, S):
        _circ(d, S, 64, 64, 38, P, 6)
        _ln(d, S, [(34, 94), (88, 40)], AMBER_HI, 9)
        _poly(d, S, [(88, 40), (102, 26), (96, 48)], AMBER_HI, fill=AMBER, w=3)
        _ln(d, S, [(30, 80), (48, 98)], PAPER, 6)

    def captain(d, S):
        _poly(d, S, [(40, 20), (88, 20), (88, 108), (64, 92), (40, 108)], VERMILION_HI,
              fill=VERMILION_DEEP, w=6)
        _ln(d, S, [(64, 38), (64, 70)], PAPER_HI, 6)
        _ln(d, S, [(50, 52), (78, 52)], PAPER_HI, 5)

    def pause(d, S):
        _ln(d, S, [(48, 24), (48, 104)], P, 14)
        _ln(d, S, [(80, 24), (80, 104)], P, 14)

    def wave(d, S):
        for i, x in enumerate((34, 58, 82)):
            _poly(d, S, [(x, 28), (x + 24, 64), (x, 100)], AMBER if i == 2 else P, w=9)

    def phase(d, S):
        _poly(d, S, [(64, 12), (112, 44), (96, 104), (32, 104), (16, 44)], P, w=8)
        _poly(d, S, [(64, 34), (86, 52), (80, 86), (48, 86), (42, 52)], EMBER,
              fill=(120, 50, 30, 255), w=4)
        _ln(d, S, [(64, 20), (64, 10)], AMBER_HI, 5)

    def victory(d, S):
        _ln(d, S, [(28, 96), (64, 40), (100, 96)], AMBER_HI, 8)
        _poly(d, S, [(64, 16), (76, 34), (58, 42)], AMBER, fill=AMBER, w=3)
        _poly(d, S, [(24, 96), (104, 96), (90, 112), (38, 112)], PAPER, fill=(30, 34, 36, 255), w=4)

    def defeat(d, S):
        _ln(d, S, [(28, 100), (66, 62)], P, 9)
        _ln(d, S, [(66, 62), (80, 76)], (150, 140, 130, 255), 7)
        _ln(d, S, [(52, 60), (36, 44)], P, 8)
        _poly(d, S, [(92, 100), (104, 82), (84, 80)], (200, 70, 50, 255), fill=(110, 40, 30, 255), w=3)

    def target(d, S):
        _circ(d, S, 64, 64, 40, P, 6)
        _circ(d, S, 64, 64, 14, AMBER_HI, 6)
        _ln(d, S, [(64, 8), (64, 26)], P, 6)
        _ln(d, S, [(64, 102), (64, 120)], P, 6)
        _ln(d, S, [(8, 64), (26, 64)], P, 6)
        _ln(d, S, [(102, 64), (120, 64)], P, 6)

    def armor(d, S):
        _poly(d, S, [(64, 16), (104, 36), (96, 84), (64, 110), (32, 84), (24, 36)], P, w=8)
        for i in range(3):
            _ln(d, S, [(40, 48 + i * 16), (88, 48 + i * 16)], AMBER_LO, 4)

    def rng_icon(d, S):
        _arc(d, S, 40, 96, 56, -90, 0, P, 6)
        _arc(d, S, 40, 96, 38, -90, 0, AMBER, 6)
        _poly(d, S, [(96, 24), (112, 40), (88, 48)], AMBER_HI, fill=AMBER, w=3)
        _ln(d, S, [(40, 96), (100, 36)], PAPER, 5)

    for name, f in {
        "power": power, "timer": timer, "guard": guard, "talisman": talisman,
        "heal": heal, "star": star, "trust": trust, "auto": auto, "speed": speed,
        "back": back, "sword": sword, "burn": burn, "shield": shield, "warn": warn,
        "boss": boss, "hp": hp, "atk": atk, "captain": captain, "pause": pause,
        "wave": wave, "phase": phase, "victory": victory, "defeat": defeat,
        "target": target, "armor": armor, "range": rng_icon,
    }.items():
        icon(name, f)
    return icons


# ---------------------------------------------------------------------------
# logo
# ---------------------------------------------------------------------------
def gen_logo():
    W, H = 1024, 512
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    # glow behind
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for cx, cy, r, a in ((512, 250, 330, 60), (512, 250, 220, 50)):
        gd.ellipse([cx - r, cy - r, cx + r, cy + r], fill=rgba(AMBER, a))
    glow = glow.filter(ImageFilter.GaussianBlur(80))
    img.alpha_composite(glow)
    d = ImageDraw.Draw(img)
    # ink plaque silhouette with rough cut
    rng = random.Random(12)
    pts = [(60, 120), (140, 60), (880, 56), (964, 122), (948, 390), (868, 452),
           (150, 454), (74, 386)]
    pts = [(x + rng.randint(-4, 4), y + rng.randint(-4, 4)) for x, y in pts]
    d.polygon(pts, fill=(12, 15, 18, 238))
    d.line(pts + [pts[0]], fill=AMBER_LO, width=5, joint="curve")
    inner = [(x * 0.94 + 512 * 0.06, y * 0.94 + 256 * 0.06) for x, y in pts]
    d.line(inner + [inner[0]], fill=rgba(AMBER, 80), width=2, joint="curve")
    img.alpha_composite(paper_texture(W, H, 16, 2))
    # furnace ring arc
    d.arc([512 - 400, 256 - 290, 512 + 400, 256 + 290], 200, 340,
          fill=rgba(AMBER, 70), width=6)
    d.arc([512 - 360, 256 - 250, 512 + 360, 256 + 250], 200, 340,
          fill=rgba(AMBER, 40), width=3)
    # title
    f = font(SERIF_BLACK, 208)
    title = "拾烬行"
    # letter spacing
    widths = [d.textlength(ch, font=f) for ch in title]
    gap = 22
    total = sum(widths) + gap * (len(title) - 1)
    x = (W - total) / 2
    for ch, wd in zip(title, widths):
        d.text((x, 176), ch, font=f, fill=PAPER_HI, anchor="lm",
               stroke_width=7, stroke_fill=(34, 18, 12, 255))
        d.text((x, 172), ch, font=f, fill=AMBER_HI, anchor="lm")
        x += wd + gap
    # subtitle with seal
    fs = font(SERIF, 62)
    sub = "一 炉 不 熄"
    d.text((512, 372), sub, font=fs, fill=PAPER, anchor="mm",
           stroke_width=3, stroke_fill=(20, 15, 12, 255))
    # seal
    sx, sy, sr = 820, 366, 58
    d.rounded_rectangle([sx - sr, sy - sr, sx + sr, sy + sr], radius=10, fill=VERMILION)
    d.rectangle([sx - sr + 10, sy - sr + 10, sx + sr - 10, sy + sr - 10],
                outline=rgba(PAPER_HI, 200), width=3)
    fseal = font(SERIF_BLACK, 40)
    d.text((sx, sy - 22), "拾烬", font=fseal, fill=PAPER_HI, anchor="mm")
    d.text((sx, sy + 24), "宗", font=fseal, fill=PAPER_HI, anchor="mm")
    # embers
    rng2 = random.Random(4)
    for _ in range(46):
        ex = rng2.randint(80, 940)
        ey = rng2.randint(80, 460)
        r = rng2.choice([1, 1, 2, 3])
        col = rng2.choice([AMBER, AMBER_HI, EMBER])
        d.ellipse([ex - r, ey - r, ex + r, ey + r], fill=rgba(col, rng2.randint(90, 220)))
    save(img, os.path.join(OUT, "ui_logo_1024x512.png"))



def gen_overlays():
    for key, title, sub, accent in (
            ("victory", "炉火不熄", "通关 01:12 · 炉火时计", AMBER),
            ("defeat", "灯灭", "时限耗尽 · 全员倒地", (150, 70, 58))):
        w, h = 900, 420
        img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        # glow
        glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glow)
        gd.ellipse([90, 10, w - 90, h - 10], fill=rgba(accent, 45))
        img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(60)))
        d = ImageDraw.Draw(img)
        d.polygon([(70, 40), (w - 70, 40), (w - 30, 90), (w - 44, h - 40),
                   (44, h - 40), (30, 90)], fill=(12, 15, 18, 242))
        d.line([(70, 40), (w - 70, 40), (w - 30, 90), (w - 44, h - 40),
                (44, h - 40), (30, 90), (70, 40)], fill=rgba(accent, 230),
               width=5, joint="curve")
        d.line([(90, 60), (w - 90, 60)], fill=rgba(accent, 100), width=2)
        f = font(SERIF_BLACK, 128)
        d.text((w // 2, 150), title, font=f, fill=PAPER_HI, anchor="mm",
               stroke_width=6, stroke_fill=(30, 16, 10, 255))
        fs = font(SANS_BOLD, 34)
        d.text((w // 2, 260), sub, font=fs, fill=PAPER, anchor="mm")
        # seal
        d.rounded_rectangle([w // 2 - 54, 306, w // 2 + 54, 386], radius=10,
                            fill=VERMILION if key == "victory" else (86, 44, 38, 255))
        d.text((w // 2, 346), "胜" if key == "victory" else "败", font=font(SERIF_BLACK, 62),
               fill=PAPER_HI, anchor="mm")
        save(img, os.path.join(OUT, f"ui_overlay_{key}.png"))


def build_all():
    os.makedirs(OUT, exist_ok=True)
    gen_panels()
    gen_cards()
    gen_portrait_frame()
    gen_seals()
    gen_buttons()
    gen_bars()
    icons = gen_icons()
    gen_logo()
    gen_overlays()
    print("UI_OK icons=", len(icons))


if __name__ == "__main__":
    build_all()
