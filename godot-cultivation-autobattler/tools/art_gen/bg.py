"""原创场景「熄脉地宫 · 长明炉道」1080x2400.

Three layers: back (opaque wall+floor), mid (furnace ring / braziers /
chains), fg (ash, foreground rocks, vignette). No purple/magenta; charcoal
basalt + amber cracks + mint spirit fire. HUD-safe dark gradients top/bottom.
"""
from __future__ import annotations

import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from theme import (
    AMBER, AMBER_HI, AMBER_LO, ASH, BASALT, BASALT_2, EMBER, EMBER_DEEP,
    GOLD, INK, MINT, MINT_HI, MINT_LO, PAPER, SLATE, VERMILION, rgba,
)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "art", "bg")
WIP = os.path.join(ROOT, "docs", "shots", "art-impl")
W, H = 1080, 2400


def gradient(w, h, top, bottom):
    arr = np.zeros((h, w, 4), dtype=np.float32)
    for i, c in enumerate((top, bottom)):
        pass
    t = np.linspace(0, 1, h)[:, None]
    for k in range(3):
        arr[..., k] = top[k] + (bottom[k] - top[k]) * t
    arr[..., 3] = 255
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def add_glow(img, blobs, blur=90):
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(glow)
    for cx, cy, rx, ry, c, a in blobs:
        d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=rgba(c, a))
    glow = glow.filter(ImageFilter.GaussianBlur(blur))
    out = img.copy()
    out.alpha_composite(glow)
    return out


def rock_poly(rng, cx, cy, rx, ry, n=9, rough=0.22):
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        rrx = rx * (1 + rng.uniform(-rough, rough))
        rry = ry * (1 + rng.uniform(-rough, rough))
        pts.append((cx + math.cos(a) * rrx, cy + math.sin(a) * rry))
    return pts


def make_back():
    rng = random.Random(21)
    img = gradient(W, H, (12, 15, 18), (7, 9, 11))
    # warm/cold ambient pools
    img = add_glow(img, [
        (540, 1500, 520, 340, AMBER, 44),
        (800, 480, 360, 320, AMBER, 26),
        (180, 1000, 220, 260, MINT, 20),
        (980, 1150, 240, 260, MINT, 14),
    ], 130)
    d = ImageDraw.Draw(img)

    # ---- cavern wall strata (0..980)
    for band in range(16):
        y0 = band * 64 - 40
        pts = [(0, y0)]
        for x in range(0, W + 80, 80):
            pts.append((x, y0 + math.sin(x * 0.01 + band) * 26 + rng.uniform(-16, 16)))
        pts += [(W, y0 + 90), (0, y0 + 90)]
        c = (18 + band % 3 * 3, 21 + band % 3 * 3, 25 + band % 3 * 3, 255)
        d.polygon(pts, fill=c)
    # wall side pillars
    for cx, wd in ((70, 150), (1010, 150), (300, 90), (780, 90)):
        d.polygon([(cx - wd / 2, 0), (cx + wd / 2, 0), (cx + wd / 3, 980),
                   (cx - wd / 3, 980)], fill=(24, 28, 31, 255))
        d.line([(cx - wd / 3, 0), (cx - wd / 3, 980)], fill=(34, 39, 42, 255), width=5)
        d.line([(cx + wd / 3, 0), (cx + wd / 3, 980)], fill=(15, 18, 20, 255), width=6)
        for k in range(7):
            yy = 120 + k * 130
            d.line([(cx - wd / 2.6, yy), (cx + wd / 2.6, yy + rng.randint(-8, 8))],
                   fill=(20, 23, 26, 255), width=3)
    # broken arch
    d.arc([180, 240, 900, 980], 180, 360, fill=(40, 44, 46, 255), width=26)
    d.arc([210, 270, 870, 950], 180, 360, fill=(26, 30, 33, 255), width=10)

    # ---- floor (980..2400)
    d.polygon([(0, 980), (W, 980), (W, H), (0, H)], fill=(24, 27, 30, 255))
    # floor plates
    for row in range(9):
        yy = 1000 + row * 170
        for col in range(6):
            xx = -40 + col * 210 + (row % 2) * 80
            pts = rock_poly(rng, xx, yy, 150, 76, 7, 0.16)
            d.polygon(pts, fill=(27 + row % 3 * 2, 30 + row % 3 * 2, 33 + row % 3 * 2, 255))
            d.line(pts + [pts[0]], fill=(17, 20, 22, 255), width=4, joint="curve")
            d.line([(xx - 120, yy - 60), (xx - 60, yy - 68), (xx, yy - 60)],
                   fill=(38, 43, 45, 255), width=2)
    # central furnace seal etched into floor
    cx, cy = 540, 1520
    for r, wd, a in ((360, 4, 38), (300, 2, 26), (210, 5, 48), (150, 2, 22)):
        d.arc([cx - r, cy - r, cx + r, cy + r], 0, 360, fill=rgba(AMBER_LO, a), width=wd)
    for i in range(12):
        a = i * math.pi / 6
        d.line([(cx + math.cos(a) * 156, cy + math.sin(a) * 156),
                (cx + math.cos(a) * 204, cy + math.sin(a) * 204)],
               fill=rgba(AMBER, 42), width=4)
    d.polygon([(cx, cy - 90), (cx + 78, cy), (cx, cy + 90), (cx - 78, cy)],
              outline=rgba(AMBER_LO, 60), width=3)
    # big amber fissures in the floor
    fissures = [
        [(540, 1040), (510, 1180), (548, 1300), (520, 1420), (566, 1580), (540, 1760)],
        [(300, 1820), (340, 1700), (310, 1580), (350, 1460)],
        [(800, 1880), (750, 1760), (782, 1620), (742, 1500)],
        [(120, 1320), (210, 1360), (290, 1330)],
        [(960, 1240), (880, 1290), (820, 1260)],
        [(480, 2100), (520, 2000), (500, 1920)],
    ]
    for fi, pts in enumerate(fissures):
        d.line(pts, fill=(58, 30, 16, 255), width=10, joint="curve")
        d.line(pts, fill=AMBER_LO, width=5, joint="curve")
        d.line([(x, y - 1) for x, y in pts], fill=AMBER, width=2, joint="curve")
    # stairs at the far end
    for i in range(5):
        yy = 960 + i * 26
        d.line([(330 - i * 18, yy), (750 + i * 18, yy)], fill=(39, 43, 45, 255), width=8)
    # rim light on floor plates near fissures
    img = add_glow(img, [
        (540, 1520, 320, 160, AMBER, 42),
        (300, 1700, 170, 90, AMBER, 26),
        (800, 1750, 150, 80, AMBER, 22),
    ], 70)
    # HUD-safe gradients
    top = Image.new("RGBA", (W, 520), (0, 0, 0, 0))
    dt = ImageDraw.Draw(top)
    for y in range(520):
        dt.line([(0, y), (W, y)], fill=(6, 8, 10, int(215 * (1 - y / 520))))
    img.alpha_composite(top)
    bottom = Image.new("RGBA", (W, 700), (0, 0, 0, 0))
    db = ImageDraw.Draw(bottom)
    for y in range(700):
        db.line([(0, y), (W, y)], fill=(6, 7, 9, int(235 * (y / 700) ** 0.8)))
    img.alpha_composite(bottom, (0, H - 700))
    return img


def make_mid():
    """Transparent: giant furnace ring, chains, braziers, hanging censers."""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(5)

    # ---- giant broken furnace ring (upper right)
    cx, cy, r = 790, 500, 340
    # glow behind ring
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([cx - 430, cy - 430, cx + 430, cy + 430], fill=rgba(AMBER, 36))
    glow = glow.filter(ImageFilter.GaussianBlur(100))
    img.alpha_composite(glow)
    # ring body arcs with gaps
    for a0, a1 in ((150, 330), (350, 430), (445, 500)):
        d.arc([cx - r, cy - r, cx + r, cy + r], a0, a1, fill=(58, 48, 36, 255), width=44)
        d.arc([cx - r, cy - r, cx + r, cy + r], a0, a1, fill=(112, 86, 52, 255), width=22)
        d.arc([cx - r, cy - r, cx + r, cy + r], a0, a1, fill=rgba(AMBER, 130), width=4)
    # rune teeth
    for i in range(16):
        a = math.radians(150 + i * 20)
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r
        d.line([(x - 9, y - 9), (x + 9, y + 9)], fill=AMBER_LO, width=5)
    d.line([(cx + 120, cy - r + 40), (cx + 140, cy - r - 60)], fill=(80, 64, 40, 255), width=8)
    # inner furnace mouth (dark) with mint flame
    d.ellipse([cx - 210, cy - 210, cx + 210, cy + 210], fill=(10, 12, 14, 200))
    d.arc([cx - 200, cy - 200, cx + 200, cy + 200], 0, 360, fill=rgba(AMBER_LO, 120), width=6)
    img.alpha_composite(glow)
    flame = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(flame)
    for i in range(3):
        fd.polygon([(cx - 60 + i * 18, cy + 120), (cx - 30 + i * 20, cy - 10 - i * 24),
                    (cx + 20 + i * 12, cy + 60 - i * 20), (cx + 60 - i * 10, cy + 130)],
                   fill=rgba(MINT, 80))
    flame = flame.filter(ImageFilter.GaussianBlur(18))
    img.alpha_composite(flame)

    # ---- hanging chains
    for x0 in (150, 930, 720):
        y = 0
        seg = 0
        while y < 360 + (x0 % 100):
            d.ellipse([x0 - 6, y + 4, x0 + 6, y + 22], outline=(67, 62, 54, 255), width=3)
            y += 22
            seg += 1

    # ---- braziers at both sides
    for bx, scale in ((108, 1.0), (972, 1.0)):
        by = 1010
        # tripod
        for dx in (-44, 0, 44):
            d.line([(bx + dx, by + 20), (bx + dx * 1.4, by + 150)], fill=(52, 48, 42, 255), width=8)
        d.ellipse([bx - 70, by - 20, bx + 70, by + 50], fill=(46, 42, 36, 255))
        d.ellipse([bx - 62, by - 14, bx + 62, by + 18], fill=(25, 23, 21, 255))
        d.arc([bx - 70, by - 20, bx + 70, by + 50], 0, 360, fill=GOLD, width=4)
        # flame
        fl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        fd = ImageDraw.Draw(fl)
        for i in range(3):
            fd.polygon([(bx - 24, by - 6), (bx - 8 + i * 6, by - 90 - i * 14),
                        (bx + 24 - i * 5, by - 10)], fill=rgba(AMBER if i else EMBER, 150))
        fl = fl.filter(ImageFilter.GaussianBlur(10))
        img.alpha_composite(fl)
        # ember glow
        glow2 = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(glow2).ellipse([bx - 160, by - 220, bx + 160, by + 100],
                                      fill=rgba(AMBER, 45))
        img.alpha_composite(glow2.filter(ImageFilter.GaussianBlur(60)))

    # ---- side censers / bones
    for x, y, rot in ((160, 760, -8), (920, 780, 6)):
        d.ellipse([x - 26, y - 18, x + 26, y + 22], fill=(54, 50, 44, 255))
        d.line([(x - 4, y - 22), (x + 2, y - 60)], fill=(70, 64, 54, 255), width=3)
        d.ellipse([x - 12, y - 70, x + 12, y - 48], fill=rgba(AMBER, 90))

    # fog drifting along the floor
    fog = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fog)
    for i in range(7):
        fd.ellipse([-200 + i * 220, 940 + (i % 3) * 60, 320 + i * 220, 1080 + (i % 3) * 60],
                   fill=(120, 130, 128, 12))
    fog = fog.filter(ImageFilter.GaussianBlur(40))
    img.alpha_composite(fog)
    return img


def make_fg():
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = random.Random(11)
    # foreground rock silhouettes at bottom corners
    for pts in ([(-40, 2400), (0, 2140), (120, 2210), (230, 2400)],
                [(W + 40, 2400), (W - 60, 2180), (W - 180, 2250), (W - 260, 2400)],
                [(0, 1980), (90, 2010), (140, 2150), (0, 2200)],
                [(W, 2000), (W - 110, 2030), (W - 150, 2160), (W, 2200)]):
        d.polygon(pts, fill=(6, 8, 10, 190))
    # floating ash motes (transparent)
    for _ in range(180):
        x = rng.randint(0, W)
        y = rng.randint(300, 2300)
        r = rng.choice([1, 1, 2, 2, 3])
        c = rng.choice([ASH, AMBER, EMBER])
        d.ellipse([x - r, y - r, x + r, y + r], fill=rgba(c, rng.randint(30, 120)))
    # vignette
    vig = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vig)
    for i in range(14):
        inset_x = i * 22
        inset_y = i * 40
        vd.rounded_rectangle([-inset_x, -inset_y, W + inset_x, H + inset_y],
                             radius=260 + i * 30, outline=(0, 0, 0, 14), width=34)
    vig = vig.filter(ImageFilter.GaussianBlur(40))
    img.alpha_composite(vig)
    return img


def build():
    os.makedirs(OUT, exist_ok=True)
    back = make_back()
    mid = make_mid()
    fg = make_fg()
    full = back.copy()
    full.alpha_composite(mid)
    full.alpha_composite(fg)
    back.save(os.path.join(OUT, "bg_back.png"))
    mid.save(os.path.join(OUT, "bg_mid.png"))
    fg.save(os.path.join(OUT, "bg_fg.png"))
    full.save(os.path.join(OUT, "bg_full_1080x2400.png"))
    # downscale preview
    os.makedirs(WIP, exist_ok=True)
    full.resize((432, 960), Image.LANCZOS).save(os.path.join(WIP, "wip_bg.png"))
    print("BG_OK 1080x2400")


if __name__ == "__main__":
    build()
