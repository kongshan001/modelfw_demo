#!/usr/bin/env python3
"""Original art generator for the 云璃 · 人物属性 demo.

Everything under assets/bg, assets/ui and assets/icons (except the hand-written
assets/char/yunli.svg) is generated here from primitives: gradients, ellipses,
bezier silhouettes and SVG templates. No reference-game pixels are used.

Run: python3 tools/gen_assets.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
BG_DIR = ROOT / "assets" / "bg"
UI_DIR = ROOT / "assets" / "ui"
ICON_DIR = ROOT / "assets" / "icons"
for d in (BG_DIR, UI_DIR, ICON_DIR):
    d.mkdir(parents=True, exist_ok=True)

random.seed(20261215)
np.random.seed(20261215)


# ---------------------------------------------------------------- helpers
def vgrad(w, h, stops):
    """Vertical gradient RGBA. stops = [(pos, (r,g,b,a)), ...]"""
    ys = np.linspace(0.0, 1.0, h)
    out = np.zeros((h, 4), dtype=np.float32)
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]
        p1, c1 = stops[i + 1]
        m = (ys >= p0) & (ys <= p1)
        t = np.clip((ys[m] - p0) / max(1e-6, p1 - p0), 0, 1)[:, None]
        out[m] = np.array(c0, dtype=np.float32) * (1 - t) + np.array(c1, dtype=np.float32) * t
    arr = np.repeat(out[:, None, :], w, axis=1)
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8), "RGBA")


def radial(size, inner, outer, power=1.6):
    h = w = size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx = cy = (size - 1) / 2.0
    r = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (size / 2.0)
    t = np.clip(r, 0, 1) ** power
    a = np.array(inner, dtype=np.float32) * (1 - t[..., None]) + np.array(outer, dtype=np.float32) * t[..., None]
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def blur(img, radius):
    return img.filter(ImageFilter.GaussianBlur(radius))


def composite(base, layer):
    return Image.alpha_composite(base.convert("RGBA"), layer.convert("RGBA"))


def roof(draw, cx, top_y, w, h, fill, eave=0.22, tiers=1):
    """Upturned Chinese roof silhouette (simple bezier-like polygon)."""
    for t in range(tiers):
        ty = top_y + t * h * 0.55
        tw = w * (1.0 + 0.28 * t)
        pts = [(cx - tw / 2, ty + h), (cx - tw * eave, ty + h * 0.62), (cx - tw * 0.16, ty + h * 0.28),
               (cx - tw * 0.10, ty), (cx + tw * 0.10, ty), (cx + tw * 0.16, ty + h * 0.28),
               (cx + tw * eave, ty + h * 0.62), (cx + tw / 2, ty + h)]
        draw.polygon(pts, fill=fill)
        # ridge highlight
        draw.line([(cx - tw * 0.12, ty + 2), (cx + tw * 0.12, ty + 2)], fill=(255, 214, 140, 180), width=max(2, int(h * 0.04)))


def blossom_tree(draw, cx, base_y, size, tone=(244, 158, 186)):
    trunk = (96, 72, 92, 255)
    draw.line([(cx, base_y), (cx + size * 0.04, base_y - size * 0.55)], fill=trunk, width=max(4, int(size * 0.07)))
    draw.line([(cx + size * 0.02, base_y - size * 0.38), (cx - size * 0.28, base_y - size * 0.72)], fill=trunk, width=max(3, int(size * 0.05)))
    draw.line([(cx + size * 0.03, base_y - size * 0.46), (cx + size * 0.34, base_y - size * 0.80)], fill=trunk, width=max(3, int(size * 0.05)))
    rng = random.Random(int(cx * 3 + base_y))
    for _ in range(26):
        ang = rng.uniform(0, math.tau)
        rr = rng.uniform(0, size * 0.52)
        px = cx + math.cos(ang) * rr * 1.15
        py = base_y - size * 0.72 + math.sin(ang) * rr * 0.72
        r = rng.uniform(size * 0.10, size * 0.20)
        c = (min(255, tone[0] + rng.randint(-10, 18)), min(255, tone[1] + rng.randint(-14, 24)),
             min(255, tone[2] + rng.randint(-8, 20)), 235)
        draw.ellipse([px - r, py - r * 0.85, px + r, py + r * 0.85], fill=c)


def make_background():
    W, H = 2560, 1440
    sky = vgrad(W, H, [(0.0, (86, 158, 224, 255)), (0.42, (150, 205, 244, 255)),
                       (0.66, (214, 236, 250, 255)), (0.80, (255, 236, 206, 255)), (1.0, (236, 214, 190, 255))])
    img = sky

    # sun glow
    glow = radial(1100, (255, 246, 214, 210), (255, 246, 214, 0))
    img = composite(img, glow) if False else img
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    layer.paste(glow, (W - 1180, -420), glow)
    img = composite(img, layer)

    # far mountains (three layers)
    d = ImageDraw.Draw(img, "RGBA")
    for k, (base, amp, col) in enumerate([(0.66, 190, (126, 170, 216, 150)), (0.72, 150, (96, 144, 196, 170)),
                                          (0.80, 110, (70, 118, 172, 190))]):
        pts = [(0, H)]
        x = 0
        while x <= W:
            y = H * base - amp * (0.5 + 0.5 * math.sin(x * 0.0021 + k * 1.7)) * (0.7 + 0.3 * math.sin(x * 0.006 + k))
            pts.append((x, y))
            x += 40
        pts.append((W, H))
        d.polygon(pts, fill=col)

    # mist bands
    mist = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    md = ImageDraw.Draw(mist)
    for y, a in [(H * 0.70, 90), (H * 0.76, 70), (H * 0.83, 60)]:
        md.ellipse([-300, y - 60, W + 300, y + 90], fill=(255, 255, 255, a))
    img = composite(img, blur(mist, 26))
    d = ImageDraw.Draw(img, "RGBA")

    # plaza floor
    floor_y = int(H * 0.84)
    fl = vgrad(W, H - floor_y, [(0.0, (226, 214, 198, 255)), (1.0, (176, 160, 150, 255))])
    img.paste(fl, (0, floor_y))
    d = ImageDraw.Draw(img, "RGBA")
    for i in range(14):
        y = floor_y + int((H - floor_y) * (i / 14.0) ** 1.4)
        d.line([(0, y), (W, y)], fill=(120, 104, 100, 70), width=3)
    for i in range(-8, 9):
        d.line([(W / 2 + i * 90, floor_y), (W / 2 + i * 330, H)], fill=(120, 104, 100, 55), width=3)

    # pavilions left & right (background silhouettes)
    roof(d, 300, 150, 720, 300, (52, 72, 112, 255), tiers=2)
    d.rectangle([80, 470, 520, 780], fill=(70, 86, 124, 255))
    roof(d, 2300, 110, 760, 320, (52, 72, 112, 255), tiers=2)
    d.rectangle([2070, 470, 2530, 790], fill=(70, 86, 124, 255))
    # mid pavilion behind the window header
    roof(d, 1280, 90, 900, 260, (64, 86, 130, 255), tiers=2)
    d.rectangle([1080, 400, 1480, 760], fill=(84, 100, 140, 255))

    # blossom trees
    blossom_tree(d, 720, 1230, 420)
    blossom_tree(d, 1860, 1230, 380)
    blossom_tree(d, 120, 1280, 340, tone=(250, 176, 200))
    blossom_tree(d, 2440, 1260, 360, tone=(250, 176, 200))

    # lanterns
    for (lx, ly, r) in [(620, 620, 44), (760, 560, 34), (1900, 580, 42), (2040, 640, 34), (1240, 470, 38), (1360, 470, 38)]:
        lg = radial(r * 6, (255, 170, 90, 150), (255, 170, 90, 0))
        img.alpha_composite(lg, (lx - r * 3, ly - r * 3)) if False else img.paste(lg, (lx - r * 3, ly - r * 3), lg)
        d = ImageDraw.Draw(img, "RGBA")
        d.line([(lx, ly - r * 2.6), (lx, ly - r)], fill=(80, 50, 40, 200), width=4)
        d.ellipse([lx - r, ly - r * 1.2, lx + r, ly + r * 1.2], fill=(236, 92, 74, 255), outline=(150, 44, 40, 255), width=4)
        d.rectangle([lx - r * 0.5, ly - r * 1.42, lx + r * 0.5, ly - r * 1.12], fill=(240, 190, 90, 255))
        d.rectangle([lx - r * 0.5, ly + r * 1.12, lx + r * 0.5, ly + r * 1.42], fill=(240, 190, 90, 255))
        d.line([(lx, ly + r * 1.42), (lx, ly + r * 2.5)], fill=(220, 170, 70, 230), width=5)

    # soft white clouds in the sky
    cl = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    cd = ImageDraw.Draw(cl)
    rng = random.Random(7)
    for _ in range(10):
        cx = rng.uniform(0, W)
        cy = rng.uniform(120, 520)
        for _ in range(9):
            r = rng.uniform(50, 130)
            ox = cx + rng.uniform(-170, 170)
            oy = cy + rng.uniform(-34, 34)
            cd.ellipse([ox - r, oy - r * 0.6, ox + r, oy + r * 0.6],
                       fill=(255, 255, 255, 120))
    img = composite(img, blur(cl, 22))

    img.convert("RGB").save(BG_DIR / "scene_bg.png")
    print("bg", img.size)


def make_header_strip():
    """1280x60 logical strip rendered at 2560x120 (2x)."""
    W, H = 2560, 120
    base = vgrad(W, H, [(0.0, (9, 38, 72, 240)), (0.45, (22, 56, 98, 244)), (0.80, (16, 44, 82, 246)),
                        (1.0, (8, 30, 60, 250))])
    d = ImageDraw.Draw(base, "RGBA")
    # wide roof + clouds silhouette left area
    roof(d, 150, 26, 380, 120, (26, 70, 118, 210), tiers=2)
    roof(d, 560, 22, 460, 126, (30, 78, 128, 180), tiers=2)
    roof(d, 2450, 18, 420, 130, (26, 66, 112, 200), tiers=2)
    d.rectangle([30, 78, 260, 170], fill=(24, 64, 108, 200))
    d.rectangle([2330, 76, 2560, 170], fill=(24, 60, 102, 200))
    # mist
    mist = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    md = ImageDraw.Draw(mist)
    for (x0, y0, x1, y1, a) in [(180, 82, 760, 140, 70), (1700, 88, 2380, 146, 60), (760, 98, 1400, 150, 40)]:
        md.ellipse([x0, y0, x1, y1], fill=(190, 225, 250, a))
    base = composite(base, blur(mist, 12))
    d = ImageDraw.Draw(base, "RGBA")
    # gold sparkles
    rng = random.Random(42)
    for _ in range(46):
        x = rng.uniform(0, W)
        y = rng.uniform(10, H - 10)
        r = rng.uniform(1.5, 4.0)
        a = rng.randint(120, 230)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 226, 150, a))
        if r > 3.2:
            d.line([(x - r * 3, y), (x + r * 3, y)], fill=(255, 236, 180, a // 2), width=1)
            d.line([(x, y - r * 3), (x, y + r * 3)], fill=(255, 236, 180, a // 2), width=1)
    # bottom edge line
    d.rectangle([0, H - 6, W, H], fill=(120, 176, 232, 90))
    base.save(UI_DIR / "header_strip.png")
    print("header_strip", base.size)


def make_glow():
    g = radial(256, (255, 255, 255, 255), (255, 255, 255, 0), power=1.8)
    g.save(UI_DIR / "glow.png")
    print("glow")


def make_watermark_lotus():
    S = 640
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, "RGBA")
    cx, cy = S // 2, int(S * 0.60)
    line = (255, 255, 255, 255)

    def petal(angle_deg, length, width, alpha, fill=None):
        a = math.radians(angle_deg)
        # petal as two quadratic curves from base to tip
        pts = []
        n = 28
        for i in range(n + 1):
            t = i / n
            # left edge
            px = -width * math.sin(math.pi * t) * (0.45 + 0.55 * t)
            py = -length * t
            pts.append((px, py))
        for i in range(n, -1, -1):
            t = i / n
            px = width * math.sin(math.pi * t) * (0.45 + 0.55 * t)
            py = -length * t
            pts.append((px, py))
        ca, sa = math.cos(a), math.sin(a)
        poly = [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]
        if fill is not None:
            d.polygon(poly, fill=fill)
        d.line(poly + [poly[0]], fill=(255, 255, 255, alpha), width=3)

    # outer petals
    for ang, ln, wd, al in [(-64, 210, 60, 70), (64, 210, 60, 70), (-38, 250, 62, 90), (38, 250, 62, 90),
                            (-13, 270, 58, 110), (13, 270, 58, 110), (0, 285, 54, 130)]:
        petal(ang, ln, wd, al, fill=(255, 255, 255, 12))
    # inner petals
    for ang, ln, wd, al in [(-48, 150, 46, 95), (48, 150, 46, 95), (-22, 175, 44, 120), (22, 175, 44, 120), (0, 190, 40, 140)]:
        petal(ang, ln, wd, al, fill=(255, 255, 255, 16))
    # seed pod
    d.ellipse([cx - 46, cy - 26, cx + 46, cy + 30], outline=line[:3] + (120,), width=3)
    for i in range(-2, 3):
        d.ellipse([cx + i * 16 - 5, cy - 8, cx + i * 16 + 5, cy + 2], fill=(255, 255, 255, 110))
    # ripples
    for k, (rx, ry) in enumerate([(250, 70), (330, 92)]):
        d.ellipse([cx - rx, cy + 40 - ry, cx + rx, cy + 40 + ry], outline=(255, 255, 255, 60 - k * 22), width=3)
    img = blur(img, 0.6)
    img.save(UI_DIR / "watermark_lotus.png")
    print("watermark_lotus")


def make_pavilion():
    W, H = 320, 280
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, "RGBA")
    # base platform
    d.rounded_rectangle([40, 228, 280, 268], 10, fill=(122, 104, 132, 255), outline=(70, 52, 84, 255), width=4)
    d.rounded_rectangle([62, 240, 258, 262], 6, fill=(160, 138, 160, 255))
    # walls + pillars
    d.rectangle([78, 150, 242, 232], fill=(246, 232, 214, 255), outline=(120, 84, 70, 255), width=4)
    for px in (86, 152, 222):
        d.rectangle([px, 150, px + 16, 232], fill=(196, 78, 68, 255), outline=(120, 40, 40, 255), width=3)
    d.rectangle([118, 176, 152, 232], fill=(120, 70, 62, 255))
    d.rectangle([168, 176, 202, 232], fill=(140, 206, 236, 255), outline=(90, 60, 60, 255), width=3)
    # lanterns
    for lx in (104, 236):
        d.line([(lx, 164), (lx, 178)], fill=(90, 50, 40, 255), width=2)
        d.ellipse([lx - 7, 178, lx + 7, 196], fill=(240, 120, 80, 255), outline=(140, 50, 40, 255), width=2)
    # golden roofs (two tiers)
    def gold_roof(cx, top, w, h):
        pts = [(cx - w / 2, top + h), (cx - w * 0.34, top + h * 0.72), (cx - w * 0.2, top + h * 0.42),
               (cx - w * 0.12, top + h * 0.16), (cx - w * 0.05, top), (cx + w * 0.05, top),
               (cx + w * 0.12, top + h * 0.16), (cx + w * 0.2, top + h * 0.42), (cx + w * 0.34, top + h * 0.72),
               (cx + w / 2, top + h)]
        d.polygon(pts, fill=(232, 178, 72, 255), outline=(112, 66, 24, 255))
        d.line([(cx - w * 0.5, top + h), (cx + w * 0.5, top + h)], fill=(112, 66, 24, 255), width=5)
        d.line([(cx - w * 0.3, top + h * 0.58), (cx + w * 0.3, top + h * 0.58)], fill=(255, 226, 140, 190), width=4)
        for i in range(-3, 4):
            d.line([(cx + i * w * 0.09, top + h * 0.30), (cx + i * w * 0.11, top + h * 0.92)], fill=(170, 112, 40, 150), width=2)
        # upturned tips
        d.line([(cx - w / 2, top + h), (cx - w / 2 - 16, top + h - 16)], fill=(112, 66, 24, 255), width=5)
        d.line([(cx + w / 2, top + h), (cx + w / 2 + 16, top + h - 16)], fill=(112, 66, 24, 255), width=5)

    gold_roof(160, 96, 250, 66)
    gold_roof(160, 28, 160, 56)
    d.rectangle([150, 10, 170, 30], fill=(232, 178, 72, 255), outline=(112, 66, 24, 255), width=3)
    d.ellipse([155, 2, 165, 14], fill=(246, 206, 96, 255), outline=(112, 66, 24, 255), width=2)
    img.save(UI_DIR / "pavilion.png")
    print("pavilion")


def make_scroll_deco():
    W, H = 200, 340
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img, "RGBA")
    # bamboo pole
    d.rounded_rectangle([86, 16, 116, 262], 12, fill=(212, 156, 74, 255), outline=(104, 60, 22, 255), width=4)
    for y in (70, 130, 190):
        d.rectangle([84, y, 118, y + 8], fill=(150, 98, 38, 255))
    d.rectangle([80, 8, 122, 28], fill=(240, 196, 96, 255), outline=(104, 60, 22, 255), width=4)
    # red banner wrapped around
    d.polygon([(30, 86), (86, 96), (86, 188), (30, 196), (44, 142)], fill=(196, 62, 70, 255), outline=(110, 28, 40, 255))
    d.line([(46, 104), (60, 158), (46, 186)], fill=(250, 206, 110, 240), width=5)
    d.ellipse([52, 126, 74, 148], fill=(250, 206, 110, 255), outline=(110, 28, 40, 255), width=3)
    # tassel knot
    d.ellipse([84, 258, 118, 286], fill=(224, 80, 70, 255), outline=(110, 28, 40, 255), width=4)
    for i in range(7):
        x = 88 + i * 5
        d.line([(x, 284), (x + (i - 3) * 3, 330)], fill=(214, 72, 66, 255), width=4)
    d.rectangle([96, 280, 106, 312], fill=(246, 206, 96, 255), outline=(104, 60, 22, 255), width=2)
    img.save(UI_DIR / "scroll_deco.png")
    print("scroll_deco")


def make_icons():
    defs = {
        "stat_hp": ("#ff8ea3", "#ef4f70", "#b53253",
                    '<path d="M24 38 C9 28 7 17 14.5 12.5 C19 10 23 12 24 15.5 C25 12 29 10 33.5 12.5 C41 17 39 28 24 38 Z" fill="#fff"/>'),
        "stat_mp": ("#9fd2ff", "#4f9ff2", "#245fae",
                    '<path d="M24 8 C18 17 12 23 12 29.5 A12 12 0 0 0 36 29.5 C36 23 30 17 24 8 Z" fill="#fff"/>'
                    '<path d="M18 29 C18 32.5 20 35 23 36" fill="none" stroke="#4f9ff2" stroke-width="2.6" stroke-linecap="round"/>'),
        "stat_atk": ("#ffe58a", "#f5b924", "#a8680a",
                     '<path d="M24 8 L38 24 H30.5 V40 H17.5 V24 H10 Z" fill="#fff"/>'),
        "stat_def": ("#ffc48a", "#f37f2c", "#a84d10",
                     '<path d="M24 8 L39 13 V25 C39 33 32 38.5 24 41 C16 38.5 9 33 9 25 V13 Z" fill="#fff"/>'
                     '<path d="M24 15 V34" stroke="#f37f2c" stroke-width="2.4" stroke-linecap="round"/>'),
        "stat_spd": ("#96f2c0", "#2fc477", "#147a48",
                     '<path d="M28 6 L11 27 H21.5 L18.5 42 L37 19 H25.5 Z" fill="#fff"/>'),
        "stat_spi": ("#efb4fa", "#c968e0", "#7c2e9a",
                     '<path d="M24 7 L29.5 18.5 L41 24 L29.5 29.5 L24 41 L18.5 29.5 L7 24 L18.5 18.5 Z" fill="#fff"/>'
                     '<circle cx="24" cy="24" r="4" fill="#c968e0"/>'),
        "stat_xin": ("#9fd2ff", "#3f8fe8", "#1e4f9e",
                     '<path d="M24 7 L29.5 18.5 L41 24 L29.5 29.5 L24 41 L18.5 29.5 L7 24 L18.5 18.5 Z" fill="#fff"/>'),
    }
    for name, (c_light, c_mid, c_dark, glyph) in defs.items():
        svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48">
  <defs>
    <linearGradient id="g" x1="0.2" y1="0" x2="0.8" y2="1">
      <stop offset="0" stop-color="{c_light}"/><stop offset="0.55" stop-color="{c_mid}"/><stop offset="1" stop-color="{c_dark}"/>
    </linearGradient>
  </defs>
  <g stroke-linejoin="round" stroke-linecap="round">
    <path d="M24 3.5 L34.5 7 L41.5 15.5 L41.5 32.5 L34.5 41 L24 44.5 L13.5 41 L6.5 32.5 L6.5 15.5 L13.5 7 Z"
          fill="url(#g)" stroke="{c_dark}" stroke-width="2.2"/>
    <path d="M24 7.2 L31.8 9.8 L37 15.8 L30 13.4 L24 11.2 L18 13.4 L11 15.8 L16.2 9.8 Z" fill="#ffffff" opacity="0.38"/>
    {glyph}
  </g>
</svg>
'''
        (ICON_DIR / f"{name}.svg").write_text(svg, encoding="utf-8")
    print("icons", len(defs))


if __name__ == "__main__":
    make_background()
    make_header_strip()
    make_glow()
    make_watermark_lotus()
    make_pavilion()
    make_scroll_deco()
    make_icons()
    print("GEN_ASSETS_OK")
