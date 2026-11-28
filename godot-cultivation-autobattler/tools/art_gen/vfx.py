"""原创 VFX sheets (8 effects x 8 frames, 256 px frames).

Effects: sword_arc, talisman_fire, heal_petals, shield_hex, hit_spark,
death_ember, warn_circle, fuse_pulse. Pool-friendly: every frame is a single
RGBA sprite, no full-screen flashes, alpha kept <= 0.75.
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

from theme import (
    AMBER, AMBER_HI, AMBER_LO, ASH, EMBER, EMBER_DEEP, GOLD, INK, MINT,
    MINT_HI, MINT_LO, PAPER, PAPER_HI, VERMILION, VERMILION_HI, WHITE,
    rgba,
)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "art", "vfx")
WIP = os.path.join(ROOT, "docs", "shots", "art-impl")
S = 256


def bloom(img, radius=10, strength=170):
    blurred = img.filter(ImageFilter.GaussianBlur(radius))
    a = blurred.getchannel("A").point(lambda v: int(v * strength / 255))
    blurred.putalpha(a)
    out = img.copy()
    out.alpha_composite(blurred)
    return out


def new():
    return Image.new("RGBA", (S * 3, S * 3), (0, 0, 0, 0))


def fin(big):
    return big.resize((S, S), Image.LANCZOS)


def scale_pts(pts, s=3):
    return [(x * s, y * s) for x, y in pts]


def sword_arc(f):
    p = f / 7
    img = new()
    d = ImageDraw.Draw(img)
    # crescent sweep
    a0 = -110 + 190 * p
    a1 = a0 + 70
    for i, (r, wd, col, a) in enumerate([(86, 26, MINT, 120), (86, 12, MINT_HI, 220),
                                         (64, 8, WHITE, 120)]):
        box = [(128 - r) * 3, (128 - r) * 3, (128 + r) * 3, (128 + r) * 3]
        d.arc(box, a0, a1, fill=rgba(col, int(a * (1 - 0.45 * p))), width=wd * 3)
    # tip sparks
    rng = random.Random(f + 3)
    tipa = math.radians(a1)
    tx, ty = 128 + math.cos(tipa) * 86, 128 + math.sin(tipa) * 86
    for _ in range(8):
        ang = tipa + rng.uniform(-0.5, 0.5)
        rr = rng.uniform(8, 44) * (1 - p * 0.4)
        x = tx + math.cos(ang) * rr
        y = ty + math.sin(ang) * rr
        d.ellipse([(x - 3) * 3, (y - 3) * 3, (x + 3) * 3, (y + 3) * 3],
                  fill=rgba(MINT_HI if _ % 2 else WHITE, 200))
    # ground dust
    for i in range(5):
        x = 128 + (i - 2) * 24 + p * 10
        d.ellipse([(x - 8) * 3, (196 - 4) * 3, (x + 8) * 3, (196 + 4) * 3],
                  fill=rgba(MINT, int(50 * (1 - p))))
    out = fin(img)
    return bloom(out, 8, 150)


def talisman_fire(f):
    p = f / 7
    img = new()
    d = ImageDraw.Draw(img)
    cx, cy = 128, 132
    # cream talisman spinning and burning down
    ang = 26 * p
    shrink = 1 - p * 0.55
    w, h = 20 * shrink, 38 * shrink
    pts = [(cx - w, cy - h), (cx + w, cy - h), (cx + w, cy + h), (cx - w, cy + h)]
    c, s = math.cos(math.radians(ang)), math.sin(math.radians(ang))
    pts2 = [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c) for x, y in pts]
    d.polygon(scale_pts(pts2), fill=rgba(PAPER_HI, int(235 * (1 - p * 0.8))))
    # red glyph
    gx0, gy0 = pts2[0]; gx1, gy1 = pts2[3]
    d.line([(cx * 3, (cy - 18 * shrink) * 3), (cx * 3, (cy + 14 * shrink) * 3)],
           fill=rgba(VERMILION, int(220 * (1 - p))), width=4 * 2)
    d.line([((cx - 10 * shrink) * 3, (cy - 4 * shrink) * 3),
            ((cx + 10 * shrink) * 3, (cy - 4 * shrink) * 3)],
           fill=rgba(VERMILION, int(220 * (1 - p))), width=3 * 2)
    d.line([((cx - 8 * shrink) * 3, (cy + 8 * shrink) * 3),
            ((cx + 8 * shrink) * 3, (cy + 10 * shrink) * 3)],
           fill=rgba(VERMILION, int(200 * (1 - p))), width=3 * 2)
    # flame tongues radiating outward
    rng = random.Random(9)
    for i in range(10):
        a = i * math.tau / 10 + 0.18 + p * 1.2
        r = 16 + 92 * (p ** 0.65) * rng.uniform(0.55, 1.0)
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r * 0.9
        size = (10 + 24 * (1 - p)) * rng.uniform(0.7, 1.15)
        col = [EMBER, AMBER, AMBER_HI, VERMILION_HI][i % 4]
        # teardrop pointing outward
        dx, dy = math.cos(a), math.sin(a)
        nx, ny = -dy, dx
        tip = (x + dx * size * 1.35, y + dy * size * 1.35)
        b1 = (x + nx * size * 0.55 - dx * size * 0.3, y + ny * size * 0.55 - dy * size * 0.3)
        b2 = (x - nx * size * 0.55 - dx * size * 0.3, y - ny * size * 0.55 - dy * size * 0.3)
        d.polygon(scale_pts([tip, b1, b2]), fill=rgba(col, int(225 * (1 - p) + 25)))
    # central flash
    flash = 60 * math.sin(min(1, p * 1.35) * math.pi)
    d.ellipse([(cx - flash) * 3, (cy - flash) * 3, (cx + flash) * 3, (cy + flash) * 3],
              fill=rgba(AMBER_HI, int(110 * (1 - p))))
    out = fin(img)
    return bloom(out, 12, 190)


def heal_petals(f):
    p = f / 7
    img = new()
    d = ImageDraw.Draw(img)
    cx, base = 128, 200
    # rising mint column
    for i in range(18):
        rng = random.Random(i * 7 + 1)
        t = (p + rng.random() * 0.8) % 1.0
        a = rng.uniform(0, math.tau) + t * 3
        r = rng.uniform(20, 70) * (1 - 0.3 * t)
        x = cx + math.cos(a) * r
        y = base - t * 130
        size = rng.uniform(5, 11) * (1 - t * 0.5)
        # rounded petal (4-point bezier-ish blossom)
        pts = [(x, y - size * 1.25), (x + size * 0.85, y - size * 0.25),
               (x + size * 0.35, y + size * 0.8), (x - size * 0.35, y + size * 0.8),
               (x - size * 0.85, y - size * 0.25)]
        d.polygon(scale_pts(pts), fill=rgba(MINT_HI if i % 3 else MINT, int(230 * (1 - t) + 25)))
        d.ellipse([(x - size * 0.3) * 3, (y - size * 0.3) * 3,
                   (x + size * 0.3) * 3, (y + size * 0.3) * 3],
                  fill=rgba(PAPER_HI, int(150 * (1 - t))))
    # ground ring
    rr = 30 + 50 * p
    d.ellipse([(cx - rr) * 3, (base - 14) * 3, (cx + rr) * 3, (base + 14) * 3],
              outline=rgba(MINT, int(160 * (1 - p))), width=3 * 3)
    out = fin(img)
    return bloom(out, 10, 170)


def shield_hex(f):
    p = f / 7
    img = new()
    d = ImageDraw.Draw(img)
    cx, cy = 128, 138
    r = 34 + 22 * min(1, p * 3)
    alpha = int(210 * (1.0 if p < 0.75 else (1 - (p - 0.75) / 0.25)))
    pts = [(cx + math.cos(math.pi / 2 + i * math.pi / 3) * r,
            cy + math.sin(math.pi / 2 + i * math.pi / 3) * r) for i in range(6)]
    d.polygon(scale_pts(pts), fill=rgba(AMBER, int(alpha * 0.16)))
    d.line(scale_pts(pts + [pts[0]]), fill=rgba(AMBER_HI, alpha), width=4 * 3, joint="curve")
    # inner hex
    r2 = r * 0.62
    pts2 = [(cx + math.cos(math.pi / 2 + i * math.pi / 3) * r2,
             cy + math.sin(math.pi / 2 + i * math.pi / 3) * r2) for i in range(6)]
    d.line(scale_pts(pts2 + [pts2[0]]), fill=rgba(AMBER_LO, int(alpha * 0.8)), width=2 * 3,
           joint="curve")
    # runes at vertices
    for i, (x, y) in enumerate(pts):
        d.line([(x * 3 - 9, y * 3 - 9), (x * 3 + 9, y * 3 + 9)],
               fill=rgba(PAPER_HI, alpha), width=3)
        d.line([(x * 3 - 9, y * 3 + 9), (x * 3 + 9, y * 3 - 9)],
               fill=rgba(PAPER_HI, alpha), width=3)
    # center glyph
    d.line([(cx * 3, (cy - 16) * 3), (cx * 3, (cy + 16) * 3)],
           fill=rgba(PAPER, int(alpha * 0.9)), width=3)
    out = fin(img)
    return bloom(out, 8, 200)


def hit_spark(f):
    p = f / 7
    img = new()
    d = ImageDraw.Draw(img)
    cx, cy = 128, 128
    rng = random.Random(2)
    # 8 rays
    for i in range(8):
        a = i * math.tau / 8 + rng.uniform(-0.2, 0.2)
        r0 = 8 + 20 * p
        r1 = 30 + 74 * (p ** 0.55) * (1.1 if i % 2 else 0.8)
        x0, y0 = cx + math.cos(a) * r0, cy + math.sin(a) * r0
        x1, y1 = cx + math.cos(a) * r1, cy + math.sin(a) * r1
        wd = max(1, int(6 * (1 - p)))
        d.line([(x0 * 3, y0 * 3), (x1 * 3, y1 * 3)],
               fill=rgba(PAPER_HI if i % 2 else AMBER_HI, int(230 * (1 - p ** 2))),
               width=wd * 3)
    # center core
    rr = 18 * (1 - p) + 4
    d.ellipse([(cx - rr) * 3, (cy - rr) * 3, (cx + rr) * 3, (cy + rr) * 3],
              fill=rgba(WHITE, int(240 * (1 - p))))
    out = fin(img)
    return bloom(out, 9, 210)


def death_ember(f):
    p = f / 7
    img = new()
    d = ImageDraw.Draw(img)
    cx, cy = 128, 160
    rng = random.Random(6)
    # ash puff
    for i in range(16):
        a = rng.uniform(0, math.tau)
        r = 10 + 92 * (p ** 0.7) * rng.uniform(0.4, 1.0)
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r * 0.7 - 32 * p
        size = rng.uniform(4, 13) * (1 - p * 0.5)
        col = [EMBER, AMBER, AMBER_HI, ASH][i % 4]
        d.ellipse([(x - size) * 3, (y - size) * 3, (x + size) * 3, (y + size) * 3],
                  fill=rgba(col, int(220 * (1 - p) + 20)))
    # rising embers
    for i in range(7):
        x = cx + (i - 3) * 14 + math.sin(p * 6 + i) * 8
        y = cy - p * (80 + i * 8)
        d.ellipse([(x - 2.5) * 3, (y - 2.5) * 3, (x + 2.5) * 3, (y + 2.5) * 3],
                  fill=rgba(AMBER_HI, int(220 * (1 - p))))
    # ground scorch ring
    rr = 20 + 40 * p
    d.ellipse([(cx - rr) * 3, (cy + 30 - 10) * 3, (cx + rr) * 3, (cy + 30 + 10) * 3],
              outline=rgba(EMBER_DEEP, int(160 * (1 - p))), width=2 * 3)
    out = fin(img)
    return bloom(out, 11, 180)


def warn_circle(f):
    p = f / 7
    img = new()
    d = ImageDraw.Draw(img)
    cx, cy = 128, 150
    pulse = 0.5 + 0.5 * math.sin(p * math.pi * 4)
    r = 82
    # amber fill + white edge
    d.ellipse([(cx - r) * 3, (cy - r * 0.55) * 3, (cx + r) * 3, (cy + r * 0.55) * 3],
              fill=rgba(AMBER, int(72 + 40 * pulse)))
    d.ellipse([(cx - r) * 3, (cy - r * 0.55) * 3, (cx + r) * 3, (cy + r * 0.55) * 3],
              outline=rgba(PAPER_HI, 235), width=3 * 3)
    d.ellipse([(cx - r * 0.82) * 3, (cy - r * 0.45) * 3, (cx + r * 0.82) * 3,
               (cy + r * 0.45) * 3], outline=rgba(AMBER_HI, 160), width=2 * 3)
    # ticks
    for i in range(12):
        a = i * math.tau / 12
        x0 = cx + math.cos(a) * r * 0.86
        y0 = cy + math.sin(a) * r * 0.50
        x1 = cx + math.cos(a) * r * 0.96
        y1 = cy + math.sin(a) * r * 0.56
        d.line([(x0 * 3, y0 * 3), (x1 * 3, y1 * 3)], fill=rgba(PAPER_HI, 190), width=3)
    # rune
    d.polygon(scale_pts([(cx, cy - 24), (cx + 20, cy + 12), (cx - 20, cy + 12)]),
              outline=rgba(INK, 220), width=3)
    d.line([(cx * 3, (cy - 10) * 3), (cx * 3, (cy + 2) * 3)], fill=rgba(INK, 220), width=4)
    d.ellipse([(cx - 3) * 3, (cy + 7) * 3, (cx + 3) * 3, (cy + 13) * 3], fill=rgba(INK, 220))
    out = fin(img)
    return bloom(out, 6, 120)


def fuse_pulse(f):
    p = f / 7
    img = new()
    d = ImageDraw.Draw(img)
    cx, cy = 128, 170
    # concentric warning rings
    for k in range(3):
        rr = 18 + (64 + k * 18) * p
        a = int(210 * (1 - p) * (1 - 0.2 * k))
        d.ellipse([(cx - rr) * 3, (cy - rr * 0.5) * 3, (cx + rr) * 3, (cy + rr * 0.5) * 3],
                  outline=rgba(VERMILION_HI if k == 0 else EMBER, a), width=3 * 3)
    # charring core
    d.ellipse([(cx - 22) * 3, (cy - 12) * 3, (cx + 22) * 3, (cy + 12) * 3],
              fill=rgba(EMBER, int(80 + 30 * math.sin(p * 10))))
    # fuse sparks
    rng = random.Random(f)
    for _ in range(10):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(20, 90) * (0.5 + p)
        x, y = cx + math.cos(a) * rr, cy + math.sin(a) * rr * 0.5
        d.ellipse([(x - 2) * 3, (y - 2) * 3, (x + 2) * 3, (y + 2) * 3],
                  fill=rgba(AMBER_HI, int(220 * (1 - p))))
    out = fin(img)
    return bloom(out, 8, 170)


EFFECTS = {
    "sword_arc": sword_arc,
    "talisman_fire": talisman_fire,
    "heal_petals": heal_petals,
    "shield_hex": shield_hex,
    "hit_spark": hit_spark,
    "death_ember": death_ember,
    "warn_circle": warn_circle,
    "fuse_pulse": fuse_pulse,
}
FPS = {"sword_arc": 24, "talisman_fire": 20, "heal_petals": 16, "shield_hex": 20,
       "hit_spark": 30, "death_ember": 20, "warn_circle": 10, "fuse_pulse": 12}


def build():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(WIP, exist_ok=True)
    orders = list(EFFECTS)
    atlas = Image.new("RGBA", (2048, 2048), (0, 0, 0, 0))
    for row, name in enumerate(orders):
        strip = Image.new("RGBA", (8 * S, S), (0, 0, 0, 0))
        for f in range(8):
            im = EFFECTS[name](f)
            strip.alpha_composite(im, (f * S, 0))
            atlas.alpha_composite(im, (f * S, row * S))
        strip.save(os.path.join(OUT, f"{name}_8.png"))
    atlas.save(os.path.join(OUT, "vfx_atlas_2048.png"))
    # preview sheet (2 rows of 4 effects, 3 frames each)
    preview = Image.new("RGBA", (4 * 270, 2 * 300), (24, 27, 30, 255))
    for i, name in enumerate(orders):
        for j, f in enumerate((2, 5)):
            im = EFFECTS[name](f).resize((256, 256), Image.LANCZOS)
            preview.alpha_composite(im, ((i % 4) * 270 + 7, (i // 4) * 300 + j * 4 + 8))
    preview.save(os.path.join(WIP, "wip_vfx.png"))
    print("VFX_OK", len(orders))


if __name__ == "__main__":
    build()
