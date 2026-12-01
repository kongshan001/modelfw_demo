#!/usr/bin/env python3
"""灯湾旅店 · 原创手绘风贴图/图标生成器（T-20261201-008 / game-artist）。

确定性（seed=20261201）生成，全部项目自有，不依赖任何第三方素材或生成模型：
  assets/art/trim_env.png      1024×1024 环境细节图集（4×4 格，每格 256²，16 个材质变体）
  assets/art/ui_parchment.png   512×512 可拉伸羊皮纸（纤维 + 污渍 + 边缘暗角）
  assets/art/ui_panel.png       256×128 木框羊皮纸 9-slice 面板
  assets/art/ui_panel_dark.png  256×128 深色木/皮革 9-slice 面板
  assets/art/ui_button.png      128×64  木按钮 9-slice
  assets/art/ui_button_hover.png
  assets/art/ui_icons.png      1024×1024 图标图集（8×8 格，每格 128²，24 个图标）
  assets/art/ui_vignette.png    512×288 暗角（alpha）
  assets/art/ui_grade.png       512×288 暖冷分级（multiply）

风格：detail-multiplier —— 环境图集以 0.55–1.08 的明度细节为主，颜色由顶点色控制，
保证色板一致；纸/木框/图标为全彩手绘风。运行：python3 tools/gen_art_textures.py
"""
from __future__ import annotations

import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SEED = 20261201
RNG = np.random.default_rng(SEED)
S = 256
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "art")


# ---------------------------------------------------------------- helpers

def periodic_noise(size: int, cells: int, rng: np.random.Generator) -> np.ndarray:
    """周期值噪声（可无缝平铺），双线性 + smoothstep。"""
    grid = rng.random((cells, cells)).astype(np.float32)
    ys = np.arange(size, dtype=np.float32) * cells / size
    y0 = np.floor(ys).astype(np.int32) % cells
    y1 = (y0 + 1) % cells
    fy = ys - np.floor(ys)
    fy = fy * fy * (3.0 - 2.0 * fy)
    xs = np.arange(size, dtype=np.float32) * cells / size
    x0 = np.floor(xs).astype(np.int32) % cells
    x1 = (x0 + 1) % cells
    fx = xs - np.floor(xs)
    fx = fx * fx * (3.0 - 2.0 * fx)
    a = grid[np.ix_(y0, x0)]
    b = grid[np.ix_(y0, x1)]
    c = grid[np.ix_(y1, x0)]
    d = grid[np.ix_(y1, x1)]
    top = a + (b - a) * fx[None, :]
    bot = c + (d - c) * fx[None, :]
    return top + (bot - top) * fy[:, None]


def fbm(size: int, octaves: int, rng: np.random.Generator, base_cells: int = 4) -> np.ndarray:
    out = np.zeros((size, size), dtype=np.float32)
    amp = 0.5
    total = 0.0
    for o in range(octaves):
        out += periodic_noise(size, base_cells * (2 ** o), rng) * amp
        total += amp
        amp *= 0.5
    return out / total


def wrapped_draw(size: int, fn) -> np.ndarray:
    """fn(draw, ox, oy) 在 3×3 平铺画布上绘制；裁剪中心格，保证跨边界无缝。"""
    n = size * 3
    img = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(img)
    for ox in (-size, 0, size):
        for oy in (-size, 0, size):
            fn(d, size + ox, size + oy)
    arr = np.asarray(img.crop((size, size, size * 2, size * 2)), dtype=np.float32) / 255.0
    return arr


def mix(base: np.ndarray, mask: np.ndarray, value, strength: float = 1.0) -> np.ndarray:
    m = np.clip(mask * strength, 0.0, 1.0)[..., None]
    if isinstance(value, tuple):
        v = np.array(value, dtype=np.float32)[None, None, :]
    else:
        v = float(value)
    return base * (1.0 - m) + v * m


def solid(size: int, rgb) -> np.ndarray:
    a = np.ones((size, size, 3), dtype=np.float32)
    return a * np.array(rgb, dtype=np.float32)[None, None, :]


def to_img(arr: np.ndarray) -> Image.Image:
    return Image.fromarray(np.clip(arr * 255.0, 0, 255).astype(np.uint8), "RGB")


def rnd_line(draw, x0, y0, x1, y1, fill, width=1):
    draw.line([(x0, y0), (x1, y1)], fill=int(fill), width=width)


# ---------------------------------------------------------------- trim sheet cells
# 每个 cell 返回 256×256 的 RGB 细节乘数（均值约 0.9），由顶点色着色。

def cell_plaster(rng, variant=0) -> np.ndarray:
    base = solid(S, (0.97, 0.95, 0.90))
    n = fbm(S, 3, rng, 2)
    base *= (0.93 + 0.14 * n)[..., None]
    # 大块粉刷斑驳（存活于 mipmap 下采样）
    mott = fbm(S, 3, rng, 3)
    base = mix(base, mott, 0.80, 0.30)
    grain = rng.normal(0, 0.012, (S, S)).astype(np.float32)
    base += grain[..., None]

    def cracks(d, ox, oy):
        seeds = [(20, 30), (170, 12)] if variant == 0 else [(60, 210), (210, 120)]
        for (sx, sy) in seeds:
            x, y = sx, sy
            for seg in range(6):
                nx = x + int(rng.integers(-30, 34))
                ny = y + int(rng.integers(10, 34))
                d.line([(ox + x, oy + y), (ox + nx, oy + ny)], fill=255, width=int(rng.integers(2, 5)))
                x, y = nx, ny
        # 剥落斑块
        for _ in range(2):
            x = int(rng.integers(20, S - 20))
            y = int(rng.integers(20, S - 20))
            rx = int(rng.integers(8, 22))
            d.ellipse([ox + x - rx, oy + y - rx // 2, ox + x + rx, oy + y + rx // 2], fill=210)

    crack = wrapped_draw(S, cracks)
    crack = np.asarray(Image.fromarray((crack * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.5))) / 255.0
    base = mix(base, crack, 0.55, 0.9)

    def specks(d, ox, oy):
        for _ in range(28):
            x = rng.integers(0, S)
            y = rng.integers(0, S)
            r = rng.integers(1, 4)
            d.ellipse([ox + x, oy + y, ox + x + r, oy + y + r], fill=int(rng.integers(130, 190)))

    base = mix(base, wrapped_draw(S, specks), 0.78, 0.7)
    if variant == 1:
        base *= 0.96
    return base


def cell_wood(rng, vertical=False) -> np.ndarray:
    base = solid(S, (0.94, 0.90, 0.84))
    n = fbm(S, 3, rng, 3)
    base *= (0.88 + 0.20 * n)[..., None]
    planks = 5
    pw = S / planks

    def seams(d, ox, oy):
        for i in range(planks + 1):
            if vertical:
                x = int(i * pw)
                d.line([(ox + x, oy + 0), (ox + x, oy + S)], fill=255, width=4)
            else:
                y = int(i * pw)
                d.line([(ox + 0, oy + y), (ox + S, oy + y)], fill=255, width=4)
        for i in range(34):
            if vertical:
                x = int(rng.integers(0, S))
                y0 = int(rng.integers(0, S))
                length = int(rng.integers(50, 170))
                d.line([(ox + x, oy + y0), (ox + x + int(rng.integers(-4, 5)), oy + y0 + length)], fill=int(rng.integers(120, 185)), width=int(rng.integers(1, 4)))
            else:
                y = int(rng.integers(0, S))
                x0 = int(rng.integers(0, S))
                length = int(rng.integers(60, 190))
                d.line([(ox + x0, oy + y), (ox + x0 + length, oy + y + int(rng.integers(-4, 5)))], fill=int(rng.integers(120, 190)), width=int(rng.integers(1, 4)))
        for _ in range(3):
            x = int(rng.integers(20, S - 20))
            y = int(rng.integers(20, S - 20))
            for rr, val in [(16, 165), (10, 125), (4, 85)]:
                d.ellipse([ox + x - rr, oy + y - rr // 2, ox + x + rr, oy + y + rr // 2], outline=val, width=3)

    base = mix(base, wrapped_draw(S, seams), 0.50, 0.95)
    shade = np.ones((S, S, 1), dtype=np.float32)
    for i in range(planks):
        v = 0.88 + 0.16 * rng.random()
        if vertical:
            shade[:, int(i * pw):int((i + 1) * pw)] = v
        else:
            shade[int(i * pw):int((i + 1) * pw), :] = v
    base *= shade
    return base


def cell_roof(rng, variant=0) -> np.ndarray:
    base = solid(S, (0.96, 0.90, 0.83))
    n = fbm(S, 2, rng, 3)
    base *= (0.92 + 0.14 * n)[..., None]
    rows = 8
    th = S / rows
    tw = 44

    def tiles(d, ox, oy):
        for r in range(rows):
            y = int(r * th)
            off = (tw * 0.5) if (r % 2) else 0.0
            x = -tw + off
            row_shade = 1.0 - 0.06 * (r % 2)
            while x < S + tw:
                shade = int(rng.integers(175, 238) * row_shade)
                d.rounded_rectangle([ox + x, oy + y + 6, ox + x + tw - 4, oy + y + th - 1],
                                    radius=5, fill=shade)
                d.line([(ox + x, oy + y + 3), (ox + x + tw - 4, oy + y + 3)], fill=70, width=4)
                d.line([(ox + x + 3, oy + y + th - 3), (ox + x + tw - 6, oy + y + th - 3)], fill=248, width=3)
                d.line([(ox + x + 2, oy + y + 8), (ox + x + 2, oy + y + th - 4)], fill=120, width=2)
                if rng.random() < 0.07:
                    d.rectangle([ox + x + 5, oy + y + 9, ox + x + tw - 9, oy + y + th - 5], fill=55)
                x += tw
        for _ in range(14):
            x = int(rng.integers(0, S))
            y = int(rng.integers(0, S))
            r = int(rng.integers(3, 9))
            d.ellipse([ox + x, oy + y, ox + x + r, oy + y + int(r * 0.6)], fill=int(rng.integers(85, 125)))

    base = mix(base, wrapped_draw(S, tiles), 0.55, 0.95)
    if variant == 1:
        base *= 0.96
    return base


def cell_dirt(rng, variant=0) -> np.ndarray:
    base = solid(S, (0.94, 0.89, 0.82))
    n = fbm(S, 4, rng, 3)
    base *= (0.86 + 0.24 * n)[..., None]
    grain = rng.normal(0, 0.022, (S, S)).astype(np.float32)
    base += grain[..., None]

    def stones(d, ox, oy):
        for _ in range(30):
            x = int(rng.integers(0, S))
            y = int(rng.integers(0, S))
            rx = int(rng.integers(3, 9))
            ry = max(2, int(rx * rng.uniform(0.6, 1.0)))
            v = int(rng.integers(130, 205))
            d.ellipse([ox + x - rx, oy + y - ry, ox + x + rx, oy + y + ry], fill=v)
            d.arc([ox + x - rx, oy + y - ry, ox + x + rx, oy + y + ry], 170, 330, fill=242, width=2)
        for i in range(4):
            y = int(rng.integers(0, S))
            d.line([(ox - 10, oy + y), (ox + S + 10, oy + y + int(rng.integers(-10, 10)))], fill=105, width=5)
        for _ in range(26):
            x = int(rng.integers(0, S))
            y = int(rng.integers(0, S))
            d.line([(ox + x, oy + y), (ox + x + int(rng.integers(-5, 6)), oy + y - int(rng.integers(6, 18)))], fill=int(rng.integers(110, 170)), width=2)

    base = mix(base, wrapped_draw(S, stones), 0.66, 0.8)
    if variant == 1:
        base *= 0.93
    return base


def cell_grass(rng, variant=0) -> np.ndarray:
    base = solid(S, (0.94, 0.97, 0.86))
    n = fbm(S, 3, rng, 3)
    base *= (0.86 + 0.22 * n)[..., None]
    patches = fbm(S, 2, rng, 2)
    base = mix(base, patches, 0.74, 0.42)

    def blades(d, ox, oy):
        # 大簇草叶（下采样后仍可见）
        for _ in range(34):
            cx0 = int(rng.integers(0, S))
            cy0 = int(rng.integers(0, S))
            for _ in range(7):
                x = cx0 + int(rng.integers(-14, 15))
                y = cy0 + int(rng.integers(-10, 11))
                h = int(rng.integers(14, 42))
                lean = int(rng.integers(-8, 9))
                v = int(rng.integers(120, 240))
                d.line([(ox + x, oy + y), (ox + x + lean, oy + y - h)], fill=v, width=int(rng.integers(2, 5)))
        # 土斑 / 苔痕
        for _ in range(18):
            x = int(rng.integers(0, S))
            y = int(rng.integers(0, S))
            rx = int(rng.integers(8, 26))
            d.ellipse([ox + x - rx, oy + y - rx // 2, ox + x + rx, oy + y + rx // 2], fill=int(rng.integers(105, 155)))
        # 小花点
        for _ in range(26):
            x = int(rng.integers(0, S))
            y = int(rng.integers(0, S))
            r = int(rng.integers(1, 4))
            d.ellipse([ox + x, oy + y, ox + x + r, oy + y + r], fill=int(rng.integers(220, 255)))

    base = mix(base, wrapped_draw(S, blades), 0.82, 0.65)
    if variant == 1:
        base *= 0.95
    return base


def cell_stone(rng, variant=0) -> np.ndarray:
    base = solid(S, (0.95, 0.95, 0.93))
    n = fbm(S, 3, rng, 4)
    base *= (0.90 + 0.16 * n)[..., None]
    rows = 4
    bh = S / rows

    def blocks(d, ox, oy):
        for r in range(rows):
            y = r * bh
            x = 0
            if r % 2:
                x = -30
            while x < S:
                w = int(rng.integers(46, 84))
                v = int(rng.integers(165, 235))
                d.rectangle([ox + x + 4, oy + y + 4, ox + x + w - 4, oy + y + bh - 4], fill=v)
                d.line([(ox + x + 4, oy + y + bh - 4), (ox + x + w - 4, oy + y + bh - 4)], fill=248, width=3)
                d.line([(ox + x + w - 4, oy + y + 4), (ox + x + w - 4, oy + y + bh - 4)], fill=110, width=3)
                for _ in range(7):
                    px = int(rng.integers(x + 6, max(x + 7, x + w - 7)))
                    py = int(rng.integers(y + 6, max(y + 7, y + bh - 6)))
                    pr = int(rng.integers(1, 5))
                    d.ellipse([ox + px, oy + py, ox + px + pr, oy + py + pr], fill=int(rng.integers(130, 185)))
                x += w

    base = mix(base, wrapped_draw(S, blocks), 0.52, 0.95)
    if variant == 1:
        base *= 0.96
    return base


def cell_sand(rng, variant=0) -> np.ndarray:
    base = solid(S, (0.95, 0.91, 0.82))
    n = fbm(S, 3, rng, 5)
    base *= (0.93 + 0.12 * n)[..., None]
    grain = rng.normal(0, 0.018, (S, S)).astype(np.float32)
    base += grain[..., None]

    def details(d, ox, oy):
        for i in range(6):
            y0 = int(rng.integers(0, S))
            pts = []
            for x in range(0, S + 8, 8):
                pts.append((ox + x, oy + y0 + int(4 * math.sin(x * 0.06 + i))))
            d.line(pts, fill=int(rng.integers(180, 210)), width=1)
        for _ in range(10):
            x = int(rng.integers(0, S))
            y = int(rng.integers(0, S))
            r = int(rng.integers(1, 3))
            d.ellipse([ox + x, oy + y, ox + x + r, oy + y + r], fill=int(rng.integers(135, 175)))

    base = mix(base, wrapped_draw(S, details), 0.85, 0.5)
    if variant == 1:
        base *= 0.96
    return base


def cell_cloth(rng, variant=0) -> np.ndarray:
    base = solid(S, (0.90, 0.88, 0.83))
    n = fbm(S, 2, rng, 4)
    base *= (0.92 + 0.13 * n)[..., None]

    def weave(d, ox, oy):
        for y in range(0, S, 7):
            d.line([(ox, oy + y), (ox + S, oy + y)], fill=195, width=1)
        for x in range(0, S, 7):
            d.line([(ox + x, oy), (ox + x, oy + S)], fill=165, width=1)
        for y in range(3, S, 7):
            for x in range(3, S, 7):
                if (x // 7 + y // 7) % 2 == 0:
                    d.rectangle([ox + x, oy + y, ox + x + 2, oy + y + 2], fill=225)
        # 补丁 + 针脚
        px, py = int(rng.integers(20, 150)), int(rng.integers(20, 150))
        d.rectangle([ox + px, oy + py, ox + px + 54, oy + py + 44], fill=185, outline=120)
        for i in range(6):
            d.line([(ox + px + 6 + i * 8, oy + py + 4), (ox + px + 6 + i * 8, oy + py + 8)], fill=90, width=1)
            d.line([(ox + px + 6 + i * 8, oy + py + 36), (ox + px + 6 + i * 8, oy + py + 40)], fill=90, width=1)

    base = mix(base, wrapped_draw(S, weave), 0.68, 0.85)
    if variant == 1:
        base *= 0.95
    return base


def cell_metal(rng, variant=0) -> np.ndarray:
    base = solid(S, (0.90, 0.91, 0.93))
    n = fbm(S, 3, rng, 4)
    base *= (0.86 + 0.16 * n)[..., None]

    def metal(d, ox, oy):
        for i in range(8):
            x = int(rng.integers(0, S))
            d.line([(ox + x, oy), (ox + x + int(rng.integers(-6, 7)), oy + S)], fill=int(rng.integers(150, 195)), width=1)
        for i in range(3):
            y = int(rng.integers(0, S))
            d.line([(ox, oy + y), (ox + S, oy + y + 12)], fill=230, width=2)
        for _ in range(8):
            x = int(rng.integers(0, S))
            y = int(rng.integers(0, S))
            rr = int(rng.integers(2, 4))
            d.ellipse([ox + x - rr, oy + y - rr, ox + x + rr, oy + y + rr], fill=120)
            d.ellipse([ox + x - rr + 1, oy + y - rr + 1, ox + x + rr - 1, oy + y + rr - 1], fill=190)

    base = mix(base, wrapped_draw(S, metal), 0.72, 0.75)
    if variant == 1:
        base *= 0.96
    return base


def build_trim_sheet() -> Image.Image:
    cells = [
        cell_plaster(RNG, 0), cell_wood(RNG, False), cell_roof(RNG, 0), cell_dirt(RNG, 0),
        cell_grass(RNG, 0), cell_stone(RNG, 0), cell_sand(RNG, 0), cell_cloth(RNG, 0),
        cell_plaster(RNG, 1), cell_wood(RNG, True), cell_roof(RNG, 1), cell_dirt(RNG, 1),
        cell_grass(RNG, 1), cell_stone(RNG, 1), cell_sand(RNG, 1), cell_metal(RNG, 0),
    ]
    sheet = Image.new("RGB", (1024, 1024))
    for i, arr in enumerate(cells):
        img = to_img(arr)
        # 2px 内缩留边，防图集渗色
        sheet.paste(img.crop((2, 2, S - 2, S - 2)).resize((S, S), Image.Resampling.NEAREST), ((i % 4) * S, (i // 4) * S))
    return sheet


# ---------------------------------------------------------------- UI paper / panels

def paper_texture(size=512) -> Image.Image:
    rng = np.random.default_rng(SEED + 7)
    base = solid(size, (0.838, 0.772, 0.646))  # #d6c5a5（压到 L*≈78，面板 >L80 ≤20%）
    n = fbm(size, 5, rng, 4)
    base *= (0.95 + 0.07 * n)[..., None]
    # 纤维
    fib_n = fbm(size, 3, rng, 32)
    base *= (0.985 + 0.03 * fib_n)[..., None]
    img = to_img(base)

    ov = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(ov)
    for _ in range(420):
        x, y = rng.integers(0, size), rng.integers(0, size)
        length = int(rng.integers(4, 22))
        ang = rng.uniform(-0.35, 0.35)
        dx, dy = int(math.cos(ang) * length), int(math.sin(ang) * length)
        c = int(rng.integers(110, 150))
        d.line([(x, y), (x + dx, y + dy)], fill=(c, c - 10, c - 30, int(rng.integers(18, 40))), width=1)
    # 污渍
    for _ in range(4):
        x, y = rng.integers(40, size - 40), rng.integers(40, size - 40)
        r = int(rng.integers(24, 70))
        d.ellipse([x - r, y - r // 2, x + r, y + r // 2], fill=(120, 92, 58, 26))
    ov = ov.filter(ImageFilter.GaussianBlur(0.6))
    img = Image.alpha_composite(img.convert("RGBA"), ov)
    # 边缘暗角
    arr = np.asarray(img).astype(np.float32) / 255.0
    yy, xx = np.mgrid[0:size, 0:size]
    edge = np.minimum.reduce([xx, yy, size - 1 - xx, size - 1 - yy]) / (size * 0.5)
    dark = np.clip(1.0 - edge * 2.2, 0.0, 1.0) ** 2 * 0.10
    arr[..., :3] *= (1.0 - dark)[..., None]
    return Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), "RGBA")


def wood_panel(size=(256, 128), dark=False, button=False) -> Image.Image:
    w, h = size
    rng = np.random.default_rng(SEED + (11 if dark else 3))
    if dark:
        wood_base = np.array([0.20, 0.15, 0.11])
        border = np.array([0.30, 0.22, 0.15])
        line = np.array([0.72, 0.55, 0.26])
    elif button:
        wood_base = np.array([0.42, 0.27, 0.16])
        border = np.array([0.33, 0.21, 0.13])
        line = np.array([0.78, 0.60, 0.30])
    else:
        wood_base = np.array([0.36, 0.24, 0.15])
        border = np.array([0.28, 0.18, 0.11])
        line = np.array([0.75, 0.57, 0.27])
    img = np.zeros((h, w, 3), dtype=np.float32)
    img[:] = wood_base
    # 木纹
    for y in range(h):
        img[y] *= 0.94 + 0.10 * (0.5 + 0.5 * math.sin(y * 0.45 + math.sin(y * 0.07) * 3.0))
    grain = rng.normal(0, 0.012, (h, w, 1)).astype(np.float32)
    img += grain
    pil = to_img(img)
    d = ImageDraw.Draw(pil)
    b = 10 if not button else 6
    # 外框 / 内框
    d.rectangle([0, 0, w - 1, h - 1], outline=tuple(int(c * 255) for c in border), width=b)
    d.rectangle([b, b, w - 1 - b, h - 1 - b], outline=tuple(int(c * 255) for c in line), width=2)
    # 四角铆钉
    for cx, cy in [(7, 7), (w - 8, 7), (7, h - 8), (w - 8, h - 8)]:
        d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(196, 160, 84), outline=(70, 48, 26))
    if not dark and not button:
        # 中央羊皮纸
        paper = paper_texture(512).resize((w - 2 * (b + 4), h - 2 * (b + 4)), Image.Resampling.LANCZOS)
        pil.paste(paper, (b + 4, b + 4))
        d = ImageDraw.Draw(pil)
        d.rectangle([b + 3, b + 3, w - b - 4, h - b - 4], outline=(90, 62, 36), width=1)
    elif dark:
        d.rectangle([b + 4, b + 4, w - b - 5, h - b - 5], fill=(42, 32, 24), outline=(22, 16, 12), width=1)
    else:
        # 按钮中央的高光条
        d.rectangle([b + 4, b + 4, w - b - 5, h - b - 5], outline=(120, 82, 46), width=1)
        d.line([(b + 8, 9), (w - b - 9, 9)], fill=(150, 112, 64), width=1)
    return pil


def build_vignette(w=512, h=288) -> Image.Image:
    yy, xx = np.mgrid[0:h, 0:w]
    cx, cy = (w - 1) / 2, (h - 1) / 2
    d = np.sqrt(((xx - cx) / cx) ** 2 + ((yy - cy) / cy) ** 2) / math.sqrt(2)
    alpha = np.clip((d - 0.42) / 0.58, 0, 1) ** 1.7 * 0.34
    rgb = np.zeros((h, w, 3), dtype=np.float32)
    rgb[:] = np.array([0.05, 0.04, 0.08])
    arr = np.concatenate([rgb, alpha[..., None]], axis=2)
    return Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), "RGBA")


def build_grade(w=512, h=288) -> Image.Image:
    yy, xx = np.mgrid[0:h, 0:w]
    u = xx / (w - 1)
    v = yy / (h - 1)
    t = np.clip(u * 0.55 + v * 0.45, 0, 1)
    warm = np.array([1.06, 1.00, 0.90])
    cool = np.array([0.90, 0.96, 1.07])
    arr = warm[None, None, :] * (1 - t[..., None]) + cool[None, None, :] * t[..., None]
    # 限制幅度：靠近 1 的乘数
    arr = 1.0 + (arr - 1.0) * 0.65
    arr = np.clip(arr, 0, 1)
    return Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), "RGB")


# ---------------------------------------------------------------- icon atlas

ICON_GRID = 8
ICON_CELL = 128
INK = (42, 28, 18, 255)
HI = (255, 246, 224, 255)


def icon_canvas():
    img = Image.new("RGBA", (ICON_CELL, ICON_CELL), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def outline_ellipse(d, box, fill, outline=INK, width=5):
    d.ellipse(box, fill=fill, outline=outline, width=width)


def outline_poly(d, pts, fill, outline=INK, width=5):
    d.polygon(pts, fill=fill)
    d.line(pts + [pts[0]], fill=outline, width=width, joint="curve")


def icon_heart():
    img, d = icon_canvas()
    d.ellipse([22, 26, 66, 72], fill=(219, 92, 92, 255), outline=INK, width=5)
    d.ellipse([62, 26, 106, 72], fill=(219, 92, 92, 255), outline=INK, width=5)
    d.polygon([(26, 58), (102, 58), (64, 108)], fill=(219, 92, 92, 255))
    d.line([(26, 58), (64, 108), (102, 58)], fill=INK, width=5, joint="curve")
    d.arc([30, 32, 58, 58], 200, 280, fill=HI, width=4)
    return img


def icon_bowl():
    img, d = icon_canvas()
    d.pieslice([20, 48, 108, 112], 0, 180, fill=(226, 196, 140, 255), outline=INK, width=5)
    d.rectangle([24, 48, 104, 58], fill=(198, 158, 104, 255), outline=INK, width=4)
    d.arc([30, 40, 42, 70], 90, 270, fill=(170, 120, 62, 255), width=4)
    d.arc([86, 40, 98, 70], 270, 90, fill=(170, 120, 62, 255), width=4)
    for x in (48, 64, 80):
        d.line([(x, 30), (x, 42)], fill=(240, 228, 204, 255), width=4)
    return img


def icon_bolt():
    img, d = icon_canvas()
    pts = [(72, 14), (38, 66), (62, 66), (52, 114), (92, 54), (66, 54)]
    outline_poly(d, pts, (232, 196, 74, 255))
    d.line([(72, 24), (48, 60)], fill=HI, width=4)
    return img


def icon_smile():
    img, d = icon_canvas()
    outline_ellipse(d, [20, 20, 108, 108], (232, 202, 148, 255))
    d.ellipse([42, 46, 52, 60], fill=INK)
    d.ellipse([76, 46, 86, 60], fill=INK)
    d.arc([38, 52, 90, 96], 20, 160, fill=INK, width=5)
    d.arc([30, 28, 58, 54], 200, 290, fill=HI, width=4)
    return img


def icon_soup():
    img, d = icon_canvas()
    d.pieslice([18, 44, 110, 112], 0, 180, fill=(180, 132, 72, 255), outline=INK, width=5)
    d.ellipse([30, 46, 98, 78], fill=(226, 148, 70, 255), outline=INK, width=4)
    d.arc([30, 46, 98, 78], 200, 340, fill=(246, 196, 120, 255), width=4)
    d.line([(86, 38), (106, 18)], fill=(200, 170, 120, 255), width=5)
    d.ellipse([100, 12, 112, 24], fill=(214, 190, 146, 255), outline=INK, width=3)
    d.rectangle([24, 44, 104, 54], fill=(198, 158, 104, 255), outline=INK, width=3)
    return img


def icon_fish():
    img, d = icon_canvas()
    d.ellipse([22, 44, 96, 90], fill=(112, 178, 196, 255), outline=INK, width=5)
    d.polygon([(94, 67), (120, 44), (120, 90)], fill=(88, 150, 170, 255), outline=INK, width=4)
    d.ellipse([38, 58, 46, 68], fill=INK)
    for x in (56, 70, 84):
        d.line([(x, 48), (x + 6, 86)], fill=(70, 118, 134, 255), width=3)
    d.arc([30, 50, 70, 76], 200, 300, fill=(190, 232, 240, 255), width=3)
    return img


def icon_platter():
    img, d = icon_canvas()
    outline_ellipse(d, [16, 64, 112, 100], (226, 196, 140, 255))
    d.ellipse([46, 46, 82, 74], fill=(226, 148, 70, 255), outline=INK, width=4)
    d.rectangle([28, 58, 52, 72], fill=(140, 178, 96, 255), outline=INK, width=3)
    d.rectangle([76, 56, 100, 72], fill=(211, 92, 70, 255), outline=INK, width=3)
    return img


def icon_radish():
    img, d = icon_canvas()
    d.polygon([(48, 54), (80, 54), (72, 110), (56, 110)], fill=(221, 118, 126, 255), outline=INK, width=5)
    for dx, sx in [(-18, 0), (0, 2), (18, 3)]:
        d.ellipse([60 + dx - 6, 22, 60 + dx + 10, 56], fill=(120, 164, 86, 255), outline=INK, width=4)
    d.line([(58, 60), (58, 92)], fill=(246, 174, 170, 255), width=4)
    return img


def icon_tomato():
    img, d = icon_canvas()
    outline_ellipse(d, [24, 36, 104, 110], (211, 84, 63, 255))
    pts = [(64, 24), (76, 44), (94, 38), (82, 54), (64, 50), (46, 54), (34, 38), (52, 44)]
    d.polygon(pts, fill=(116, 150, 82, 255))
    d.arc([38, 46, 66, 74], 200, 300, fill=(240, 136, 120, 255), width=4)
    return img


def icon_herb():
    img, d = icon_canvas()
    d.line([(64, 108), (64, 34)], fill=(92, 122, 64, 255), width=5)
    for y, side in [(44, -1), (58, 1), (72, -1), (86, 1)]:
        d.ellipse([64 + (side * 12) - 12, y - 8, 64 + (side * 12) + 12, y + 8], fill=(136, 176, 96, 255), outline=INK, width=3)
    d.ellipse([52, 22, 76, 40], fill=(160, 196, 112, 255), outline=INK, width=3)
    return img


def icon_fish_raw():
    img, d = icon_canvas()
    d.ellipse([18, 50, 94, 92], fill=(126, 172, 210, 255), outline=INK, width=5)
    d.polygon([(92, 71), (120, 48), (120, 94)], fill=(100, 144, 184, 255), outline=INK, width=4)
    d.ellipse([34, 64, 42, 74], fill=INK)
    d.arc([26, 54, 62, 78], 200, 300, fill=(206, 232, 244, 255), width=4)
    return img


def icon_egg():
    img, d = icon_canvas()
    d.ellipse([34, 24, 94, 108], fill=(242, 224, 178, 255), outline=INK, width=5)
    d.arc([42, 32, 70, 64], 200, 300, fill=HI, width=5)
    return img


def icon_coin():
    img, d = icon_canvas()
    outline_ellipse(d, [22, 22, 106, 106], (217, 164, 65, 255))
    outline_ellipse(d, [36, 36, 92, 92], (238, 194, 100, 255), width=4)
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        r = 22 if i % 2 == 0 else 10
        pts.append((64 + math.cos(a) * r, 64 + math.sin(a) * r))
    d.polygon(pts, fill=(150, 100, 30, 255))
    return img


def icon_pot():
    img, d = icon_canvas()
    d.pieslice([24, 48, 104, 100], 0, 180, fill=(70, 70, 78, 255), outline=INK, width=5)
    d.rectangle([18, 52, 28, 64], fill=(60, 60, 68, 255), outline=INK, width=3)
    d.rectangle([100, 52, 110, 64], fill=(60, 60, 68, 255), outline=INK, width=3)
    d.line([(28, 52), (18, 44)], fill=INK, width=4)
    d.line([(100, 52), (110, 44)], fill=INK, width=4)
    for x in (50, 64, 78):
        d.arc([x - 6, 14, x + 6, 42], 90, 270, fill=(226, 220, 208, 255), width=3)
    return img


def icon_tray():
    img, d = icon_canvas()
    outline_ellipse(d, [16, 42, 112, 92], (176, 128, 76, 255))
    d.ellipse([30, 52, 98, 82], fill=(206, 160, 104, 255), outline=INK, width=3)
    d.rectangle([44, 58, 60, 70], fill=(226, 148, 70, 255), outline=INK, width=2)
    d.rectangle([70, 58, 86, 70], fill=(140, 178, 96, 255), outline=INK, width=2)
    return img


def icon_clock():
    img, d = icon_canvas()
    outline_ellipse(d, [22, 22, 106, 106], (236, 216, 176, 255))
    d.line([(64, 64), (64, 40)], fill=INK, width=5)
    d.line([(64, 64), (84, 74)], fill=INK, width=5)
    d.ellipse([60, 60, 68, 68], fill=INK)
    return img


def icon_pin():
    img, d = icon_canvas()
    d.polygon([(64, 112), (34, 62), (94, 62)], fill=(206, 92, 70, 255), outline=INK, width=5)
    outline_ellipse(d, [32, 16, 96, 80], (220, 108, 82, 255))
    d.ellipse([54, 38, 74, 58], fill=(246, 226, 190, 255), outline=INK, width=3)
    return img


def icon_fire():
    img, d = icon_canvas()
    pts = [(64, 12), (86, 44), (78, 66), (96, 72), (84, 108), (48, 108), (34, 84), (46, 58), (58, 40)]
    outline_poly(d, pts, (232, 128, 48, 255))
    pts2 = [(64, 46), (76, 70), (66, 96), (52, 84)]
    d.polygon(pts2, fill=(248, 196, 92, 255))
    return img


def icon_star():
    img, d = icon_canvas()
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        r = 46 if i % 2 == 0 else 20
        pts.append((64 + math.cos(a) * r, 64 + math.sin(a) * r))
    outline_poly(d, pts, (238, 198, 90, 255))
    d.line([(64, 32), (70, 52)], fill=HI, width=4)
    return img


def icon_bag():
    img, d = icon_canvas()
    d.polygon([(34, 46), (94, 46), (104, 104), (24, 104)], fill=(186, 150, 98, 255), outline=INK, width=5)
    d.rectangle([46, 24, 82, 48], fill=(150, 116, 72, 255), outline=INK, width=4)
    d.line([(44, 62), (84, 62)], fill=(130, 98, 60, 255), width=3)
    d.arc([36, 70, 92, 100], 20, 160, fill=(206, 172, 118, 255), width=3)
    return img


def icon_mug():
    img, d = icon_canvas()
    d.rectangle([30, 40, 80, 104], fill=(228, 210, 174, 255), outline=INK, width=5)
    d.arc([76, 52, 106, 88], 270, 90, fill=(190, 160, 110, 255), width=8)
    d.arc([76, 52, 106, 88], 270, 90, fill=INK, width=2)
    d.ellipse([34, 36, 76, 48], fill=(150, 98, 52, 255), outline=INK, width=3)
    d.line([(40, 56), (40, 92)], fill=HI, width=3)
    return img


def icon_bread():
    img, d = icon_canvas()
    d.rounded_rectangle([22, 46, 106, 100], radius=20, fill=(196, 138, 76, 255), outline=INK, width=5)
    for x in (40, 58, 76, 94):
        d.arc([x - 8, 56, x + 8, 80], 250, 290, fill=(150, 96, 48, 255), width=3)
    d.line([(32, 52), (60, 44)], fill=(236, 184, 118, 255), width=4)
    return img


def icon_cheese():
    img, d = icon_canvas()
    d.polygon([(18, 98), (110, 98), (110, 44)], fill=(236, 190, 96, 255), outline=INK, width=5)
    for x, y, r in [(44, 82, 6), (72, 86, 8), (90, 66, 5)]:
        d.ellipse([x - r, y - r, x + r, y + r], fill=(196, 146, 62, 255))
    return img


def icon_lantern():
    img, d = icon_canvas()
    d.rectangle([56, 12, 72, 26], fill=(120, 82, 44, 255), outline=INK, width=3)
    d.rounded_rectangle([34, 26, 94, 92], radius=12, fill=(244, 182, 92, 255), outline=INK, width=5)
    d.line([(64, 30), (64, 88)], fill=(206, 132, 54, 255), width=3)
    d.line([(38, 58), (90, 58)], fill=(206, 132, 54, 255), width=3)
    d.rectangle([50, 92, 78, 104], fill=(120, 82, 44, 255), outline=INK, width=3)
    d.arc([40, 32, 60, 52], 200, 300, fill=HI, width=3)
    return img


def icon_bow():
    img, d = icon_canvas()
    d.arc([16, 18, 84, 110], 300, 60, fill=(120, 84, 48, 255), width=8)
    d.line([(74, 26), (44, 64), (74, 102)], fill=(228, 216, 184, 255), width=3)
    d.line([(44, 64), (112, 64)], fill=(120, 90, 58, 255), width=4)
    d.polygon([(112, 64), (100, 58), (100, 70)], fill=(180, 150, 100, 255), outline=INK, width=2)
    return img


ICONS = [
    ("heart", icon_heart), ("bowl", icon_bowl), ("bolt", icon_bolt), ("smile", icon_smile),
    ("soup", icon_soup), ("fish_dish", icon_fish), ("platter", icon_platter), ("radish", icon_radish),
    ("tomato", icon_tomato), ("herb", icon_herb), ("fish", icon_fish_raw), ("egg", icon_egg),
    ("coin", icon_coin), ("pot", icon_pot), ("tray", icon_tray), ("clock", icon_clock),
    ("pin", icon_pin), ("fire", icon_fire), ("star", icon_star), ("bag", icon_bag),
    ("mug", icon_mug), ("bread", icon_bread), ("cheese", icon_cheese), ("lantern", icon_lantern),
]


def build_icon_atlas() -> Image.Image:
    atlas = Image.new("RGBA", (ICON_GRID * ICON_CELL, ICON_GRID * ICON_CELL), (0, 0, 0, 0))
    for i, (_, fn) in enumerate(ICONS):
        img = fn()
        atlas.paste(img, ((i % ICON_GRID) * ICON_CELL, (i // ICON_GRID) * ICON_CELL))
    # 额外一格：弓（第 25 个）
    atlas.paste(icon_bow(), ((len(ICONS) % ICON_GRID) * ICON_CELL, (len(ICONS) // ICON_GRID) * ICON_CELL))
    return atlas


# ---------------------------------------------------------------- main

def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    trim = build_trim_sheet()
    trim.save(os.path.join(OUT, "trim_env.png"))
    paper_texture().save(os.path.join(OUT, "ui_parchment.png"))
    wood_panel().save(os.path.join(OUT, "ui_panel.png"))
    wood_panel(dark=True).save(os.path.join(OUT, "ui_panel_dark.png"))
    wood_panel(size=(128, 64), button=True).save(os.path.join(OUT, "ui_button.png"))
    wood_panel(size=(128, 64), button=True).save(os.path.join(OUT, "ui_button_hover.png"))
    build_icon_atlas().save(os.path.join(OUT, "ui_icons.png"))
    build_vignette().save(os.path.join(OUT, "ui_vignette.png"))
    build_grade().save(os.path.join(OUT, "ui_grade.png"))
    print("ART_TEXTURES_OK", OUT)


if __name__ == "__main__":
    main()
