"""回焰坪 · original VFX sprites: flame, ripple, smoke, embers, leaves,
claim sparkle, ascend column, koi frames, glows, shadows.

Performance budget (brief §7.5): CPUParticles2D ≤120, one-shot VFX stop.
All drawn from primitives; additive glows are plain RGBA for Add blend.
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

from kit import (BRONZE, DAWN, DAWN_HI, EMBER, EMBER_HI, GOLD, GOLD_HI,
                 GOLD_LO, INK, JADE, JADE_DEEP, JADE_HI, MOSS, MOSS_HI, MOSS_LO,
                 PAPER, PAPER_HI, PAPER_LO, STONE, TILE, TILE_DEEP, TILE_HI, TILE_LO, VERMILION, VERMILION_HI,
                 WATER, WATER_HI, WATER_LO, Fig, grain, mix, rgba, save)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FX = os.path.join(ROOT, "assets", "art", "fx")


def glow_radial(size, color, power=2.2, strength=1.0):
    w = h = size
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    c = size / 2
    for y in range(h):
        for x in range(w):
            d = math.hypot(x - c, y - c) / c
            if d >= 1:
                continue
            a = int(255 * strength * (1 - d) ** power)
            px[x, y] = (color[0], color[1], color[2], max(0, a))
    return img


def flame():
    for frame in range(4):
        fig = Fig(128, 128, s=3)
        ph = frame / 4 * math.tau
        cx, base = 64, 108
        w1 = math.sin(ph) * 5
        w2 = math.cos(ph + 0.8) * 6
        # outer ember flame with three licking tongues
        outer = [(cx - 27, base), (cx - 32, base - 24), (cx - 22, base - 38),
                 (cx - 26, base - 54 + w2), (cx - 12, base - 36),
                 (cx - 8 + w1 * 0.4, base - 70 + w2), (cx + 1, base - 42),
                 (cx + 9, base - 64 - w2 * 0.5), (cx + 13, base - 38),
                 (cx + 25, base - 48 + w1), (cx + 23, base - 22),
                 (cx + 27, base)]
        fig.poly(outer, fill=EMBER)
        mid = [(cx - 18, base), (cx - 20, base - 24), (cx - 10, base - 34),
               (cx - 8 + w1 * 0.3, base - 58 + w2), (cx + 2, base - 34),
               (cx + 10, base - 50 - w2 * 0.4), (cx + 15, base - 24),
               (cx + 17, base)]
        fig.poly(mid, fill=GOLD)
        inner = [(cx - 10, base - 2), (cx - 11, base - 20),
                 (cx - 2 + w1 * 0.2, base - 38 + w2 * 0.5), (cx + 5, base - 20),
                 (cx + 9, base - 2)]
        fig.poly(inner, fill=DAWN_HI)
        fig.ellipse(cx, base - 8, 12, 9, fill=PAPER_HI)
        rng = random.Random(100 + frame)
        for k in range(6):
            sx = cx + rng.uniform(-24, 24)
            sy = base - rng.uniform(34, 92)
            fig.circle(sx, sy, rng.uniform(1.4, 3.0), fill=DAWN_HI)
        fig.ellipse(cx, base - 34, 42, 52, fill=rgba(DAWN, 26))
        img = fig.result(128, 128)
        save(img, os.path.join(FX, f"vfx_flame_{frame+1:02d}.png"))


def ripple():
    for frame in range(6):
        t = frame / 6.0
        fig = Fig(256, 256, s=2)
        cx = cy = 128
        for k in range(3):
            r = 26 + (t * 88) + k * 26
            a = int(235 * (1 - t) * (1 - k * 0.18))
            fig.ellipse(cx, cy, r, r * 0.46, outline=rgba(WATER_HI, a), width=4.0)
        for k in range(8):
            ang = k / 8 * math.tau + t * 1.4
            d = 40 + t * 70
            x = cx + math.cos(ang) * d
            y = cy + math.sin(ang) * d * 0.46
            fig.ellipse(x, y, 8 * (1 - t) + 2, 3 * (1 - t) + 1,
                        fill=rgba(WATER_HI, int(140 * (1 - t))))
        save(fig.result(256, 256), os.path.join(FX, f"vfx_ripple_{frame+1:02d}.png"))


def lingchao_ring():
    for frame in range(6):
        t = frame / 6.0
        fig = Fig(512, 512, s=2)
        cx = cy = 256
        r = 90 + t * 150
        fig.ellipse(cx, cy, r, r * 0.5, outline=rgba(JADE_HI, int(230 * (1 - t))), width=6)
        fig.ellipse(cx, cy, r * 0.82, r * 0.41, outline=rgba(WATER_HI, int(180 * (1 - t))), width=4)
        for k in range(12):
            ang = k / 12 * math.tau + t * 0.7
            x = cx + math.cos(ang) * r
            y = cy + math.sin(ang) * r * 0.5
            fig.circle(x, y, 4 * (1 - t) + 1, fill=rgba(DAWN_HI, int(160 * (1 - t))))
        save(fig.result(512, 512), os.path.join(FX, f"vfx_lingchao_{frame+1:02d}.png"))


def smoke():
    for frame in range(8):
        fig = Fig(128, 128, s=2)
        rng = random.Random(200 + frame)
        for k in range(6):
            t = (frame / 8 + k / 6) % 1.0
            x = 64 + math.sin(t * 5.0 + k) * 18 + (t - 0.5) * 12
            y = 118 - t * 100
            r = 8 + t * 20
            a = int(48 * (1 - t) * (0.6 + 0.4 * math.sin(t * 9 + k)))
            fig.ellipse(x, y, r, r * 0.8, fill=rgba((210, 226, 214, 255), a))
        save(fig.result(128, 128), os.path.join(FX, f"vfx_smoke_{frame+1:02d}.png"))


def ember():
    for frame in range(6):
        fig = Fig(64, 64, s=3)
        ph = frame / 6 * math.tau
        cx = 32 + math.sin(ph) * 3
        cy = 34 + math.cos(ph * 1.3) * 4
        r = 9 + math.sin(ph * 2) * 2
        fig.ellipse(cx, cy, r * 1.9, r * 1.9, fill=rgba(DAWN, 40))
        fig.ellipse(cx, cy, r, r * 0.9, fill=EMBER_HI)
        fig.ellipse(cx - 2, cy - 2, r * 0.55, r * 0.5, fill=GOLD_HI)
        fig.circle(cx + 2, cy + 1, 1.6, fill=PAPER_HI)
        save(fig.result(64, 64), os.path.join(FX, f"vfx_ember_{frame+1:02d}.png"))


def leaf():
    for frame in range(6):
        fig = Fig(64, 64, s=3)
        ang = frame / 6 * math.tau
        cx, cy = 32, 32
        L, Wd = 20, 7
        pts = []
        for side in (-1, 1):
            for k in range(5):
                t = k / 4
                x = cx + math.cos(ang) * (L * (t - 0.5)) - math.sin(ang) * side * Wd * math.sin(t * math.pi)
                y = cy + math.sin(ang) * (L * (t - 0.5)) + math.cos(ang) * side * Wd * math.sin(t * math.pi)
                pts.append((x, y))
        fig.poly(pts, fill=GOLD_LO if frame % 2 else MOSS)
        fig.line([(cx - math.cos(ang) * L * 0.5, cy - math.sin(ang) * L * 0.5),
                  (cx + math.cos(ang) * L * 0.5, cy + math.sin(ang) * L * 0.5)],
                 fill=rgba(INK, 90), width=1.4)
        save(fig.result(64, 64), os.path.join(FX, f"vfx_leaf_{frame+1:02d}.png"))


def sparkle():
    for frame in range(6):
        t = frame / 6.0
        fig = Fig(128, 128, s=3)
        c = 64
        for k in range(6):
            a = k / 6 * math.tau + 0.2
            d = 12 + t * 44
            x = c + math.cos(a) * d
            y = c + math.sin(a) * d
            r = (1 - t) * 7 + 1.4
            fig.line([(x - math.cos(a) * r * 2, y - math.sin(a) * r * 2),
                      (x + math.cos(a) * r * 2, y + math.sin(a) * r * 2)],
                     fill=rgba(GOLD_HI, int(220 * (1 - t))), width=2.4)
            fig.circle(x, y, r * 0.5, fill=rgba(PAPER_HI, int(200 * (1 - t))))
        fig.circle(c, c, 10 + t * 10, outline=rgba(GOLD, int(160 * (1 - t))), width=3)
        save(fig.result(128, 128), os.path.join(FX, f"vfx_sparkle_{frame+1:02d}.png"))


def ascend():
    for frame in range(8):
        t = frame / 8.0
        fig = Fig(256, 512, s=2)
        cx = 128
        # light column
        for k in range(7):
            w = 70 - k * 6 + math.sin(t * 6 + k) * 6
            a = int(70 * (1 - t) * (1 - k / 8))
            fig.ellipse(cx, 430 - t * 90, w, 70, fill=rgba(DAWN, a))
        # ribbons
        for side in (-1, 1):
            pts = []
            for k in range(12):
                tt = k / 11
                x = cx + side * (30 + math.sin(tt * 6 + t * 8) * 18)
                y = 450 - tt * (360 + t * 60)
                pts.append((x, y))
            fig.line(pts, fill=rgba(GOLD_HI if side < 0 else JADE_HI, int(160 * (1 - t))), width=4)
        for k in range(16):
            y = 450 - ((k / 16 + t) % 1.0) * 400
            x = cx + math.sin(k * 2.3 + t * 5) * 56
            fig.circle(x, y, 2.2, fill=rgba(PAPER_HI, int(180 * (1 - t))))
        # base flare
        fig.ellipse(cx, 460, 110, 26, outline=rgba(GOLD_HI, int(150 * (1 - t))), width=4)
        save(fig.result(256, 512), os.path.join(FX, f"vfx_ascend_{frame+1:02d}.png"))


def koi():
    colors = {
        "gold": (GOLD, GOLD_HI, GOLD_LO),
        "white": (PAPER, PAPER_HI, mix(PAPER, GOLD_LO, 0.35)),
        "ink": (TILE_DEEP, TILE_LO, INK),
    }
    for name, (base, hi, lo) in colors.items():
        for frame in range(4):
            fig = Fig(128, 96, s=3)
            cx, cy = 64, 48
            phase = frame / 4 * math.tau
            swing = math.sin(phase) * 12
            # tail
            tail = [(cx + 30, cy - 2), (cx + 58, cy - 20 + swing),
                    (cx + 50, cy + 2), (cx + 60, cy + 22 - swing)]
            fig.poly(tail, fill=lo)
            fig.poly([(cx + 32, cy - 1), (cx + 52, cy - 12 + swing * 0.8),
                      (cx + 46, cy + 1), (cx + 52, cy + 14 - swing * 0.8)], fill=base)
            # body
            fig.ellipse(cx, cy, 34, 19, fill=base)
            fig.ellipse(cx - 2, cy - 5, 27, 11, fill=hi)
            fig.ellipse(cx + 4, cy + 4, 20, 8, fill=rgba(lo, 90))
            # fins
            for side in (-1, 1):
                fig.poly([(cx + 4, cy + side * 12), (cx - 10, cy + side * 24),
                          (cx + 6, cy + side * 20)], fill=hi)
            # head/eye
            fig.circle(cx - 24, cy - 4, 2.2, fill=INK)
            fig.circle(cx - 25, cy - 5, 0.9, fill=PAPER_HI)
            # kohaku patch / ink spots
            if name == "gold":
                fig.ellipse(cx - 8, cy + 2, 10, 5, fill=rgba(GOLD_HI, 160))
            elif name == "white":
                fig.ellipse(cx + 6, cy - 4, 9, 5, fill=rgba(VERMILION_HI, 160))
                fig.ellipse(cx - 12, cy + 4, 6, 4, fill=rgba(VERMILION, 120))
            else:
                fig.ellipse(cx - 4, cy, 8, 4, fill=rgba(PAPER_LO, 120))
            save(fig.result(128, 96), os.path.join(FX, f"koi_{name}_{frame+1:02d}.png"))


def glows_and_shadows():
    save(glow_radial(256, DAWN_HI, 2.4, 0.9), os.path.join(FX, "fx_glow_warm.png"))
    save(glow_radial(256, JADE_HI, 2.6, 0.8), os.path.join(FX, "fx_glow_jade.png"))
    save(glow_radial(256, PAPER_HI, 2.0, 0.7), os.path.join(FX, "fx_glow_paper.png"))
    # character contact shadow (soft ellipse)
    fig = Fig(240, 96, s=2)
    fig.ellipse(120, 48, 104, 26, fill=(10, 16, 14, 120))
    img = fig.result(240, 96).filter(ImageFilter.GaussianBlur(10))
    save(img, os.path.join(FX, "fx_shadow_char.png"))
    fig = Fig(320, 120, s=2)
    fig.ellipse(160, 60, 142, 34, fill=(10, 16, 14, 110))
    save(fig.result(320, 120).filter(ImageFilter.GaussianBlur(12)),
         os.path.join(FX, "fx_shadow_prop.png"))


def build_all():
    flame()
    ripple()
    lingchao_ring()
    smoke()
    ember()
    leaf()
    sparkle()
    ascend()
    koi()
    glows_and_shadows()
    print("VFX_OK")


if __name__ == "__main__":
    build_all()
