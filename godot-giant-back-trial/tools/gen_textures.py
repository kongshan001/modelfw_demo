#!/usr/bin/env python3
"""《眠岳脊行》最小试验 · 程序化贴图/叶卡/概念板生成（PIL + NumPy，固定种子）。

产出（assets/textures/，均为原创程序化图像，无外部素材）：
  moss_path.png        512² 无缝 · 苔藓石路（地面）
  canyon_rock.png      512² 无缝 · 峡谷岩壁/巨神皮肤
  ancient_bark.png     512² 无缝 · 古木树皮（栈道/木桩/篝火木）
  waterfall.png        512² 无缝 · 瀑布水流
  cloud_sea.png        512² 无缝 · 云海
  leaf_card_red.png    256² RGBA · 透明红叶卡
  leaf_card_green.png  256² RGBA · 透明青叶卡
  concept_board_B.png  1280×720 · 自绘概念板（B 方案：夜蓝峡谷 + 橙火 + 骨拱 + 红叶）
  palette_B.png        960×240 · 色板

用法：python3 tools/gen_textures.py
"""
from pathlib import Path
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "textures"
DOCS = ROOT / "docs" / "shots"
N = 512


def rgb(hexv):
    return np.array([(hexv >> 16) & 255, (hexv >> 8) & 255, hexv & 255], dtype=np.float64) / 255.0


def periodic_noise(sigma, seed, size=(N, N)):
    """FFT 高斯滤波噪声：频域滤波天然四边周期（无缝）。"""
    rng = np.random.default_rng(seed)
    w = rng.standard_normal((size[1], size[0]))
    fx = np.fft.fftfreq(size[0])[None, :]
    fy = np.fft.fftfreq(size[1])[:, None]
    filt = np.exp(-(fx * fx + fy * fy) / (2.0 * sigma * sigma))
    out = np.fft.ifft2(np.fft.fft2(w) * filt).real
    out -= out.min()
    out /= max(out.max(), 1e-9)
    return out


def ridge_noise(sigma, seed, size=(N, N)):
    n = periodic_noise(sigma, seed, size)
    return 1.0 - np.abs(n * 2.0 - 1.0)


def m3(m):
    return m[:, :, None]


def mix(a, b, t):
    if t.ndim == 2:
        t = t[:, :, None]
    return a * (1.0 - t) + b * t


def save_rgb(arr, name):
    img = Image.fromarray(np.clip(arr * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGB")
    img.save(OUT / name)
    print("wrote", OUT / name, img.size)


def tile_2x2(img, out_name):
    w, h = img.size
    sheet = Image.new("RGB", (w * 2, h * 2))
    for y in range(2):
        for x in range(2):
            sheet.paste(img, (x * w, y * h))
    sheet.save(DOCS / out_name)
    print("wrote", DOCS / out_name, sheet.size)


def noise_field(seed):
    return periodic_noise(0.0045, seed + 11, (N, N))


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------- 1 moss_path
def gen_moss_path():
    big = noise_field(100)
    mid = periodic_noise(0.018, 101)
    fine = periodic_noise(0.09, 102)
    speck = periodic_noise(0.22, 103)
    c_moss_dark, c_moss, c_moss_hi = rgb(0x2F4A3F), rgb(0x58765A), rgb(0x8FA56A)
    c_stone_dark, c_stone = rgb(0x3F4954), rgb(0x66727A)
    col = mix(c_moss_dark, c_moss, mid)
    # 石块斑块：低频阈值 + 暗边
    stone_mask = smoothstep(0.52, 0.64, big * 0.7 + ridge_noise(0.03, 104) * 0.3)
    stone_edge = smoothstep(0.48, 0.54, big * 0.7 + ridge_noise(0.03, 104) * 0.3)
    stone_col = mix(c_stone_dark, c_stone, mid * 0.8 + fine * 0.2)
    col = mix(col, stone_col, stone_mask)
    col *= m3(0.86 + 0.28 * smoothstep(0.90, 0.30, stone_edge) * (1.0 - stone_mask * 0.6))
    # 苔藓亮斑 + 细颗粒
    col = mix(col, c_moss_hi, smoothstep(0.66, 0.86, mid * 0.5 + speck * 0.5) * 0.35)
    col *= m3(0.88 + 0.24 * fine)
    col += m3(speck - 0.5) * 0.035
    save_rgb(col, "moss_path.png")
    tile_2x2(Image.fromarray(np.clip(col * 255, 0, 255).astype(np.uint8), "RGB"), "tex_moss_path_2x2.png")


# ---------------------------------------------------------------- 2 canyon_rock
def gen_canyon_rock():
    y = np.linspace(0.0, 2.0 * math.pi, N, endpoint=False)[:, None]
    x = np.linspace(0.0, 2.0 * math.pi, N, endpoint=False)[None, :]
    big = noise_field(200)
    mid = periodic_noise(0.016, 201)
    fine = periodic_noise(0.07, 202)
    # 竖向层理（周期整数频率，保证无缝）
    strata = 0.5 + 0.5 * np.sin(x * 5.0 + y * 1.0 + big * 5.0) * 0.55 + 0.25 * np.sin(x * 11.0 - y * 2.0 + mid * 4.0)
    crack = ridge_noise(0.035, 203)
    crack_line = smoothstep(0.90, 0.985, crack)
    c_dark, c_mid, c_hi = rgb(0x232B3A), rgb(0x46546A), rgb(0x73839A)
    c_warm = rgb(0x5A5568)
    col = mix(c_dark, c_mid, strata * 0.55 + big * 0.45)
    col = mix(col, c_hi, smoothstep(0.62, 0.95, big * 0.6 + fine * 0.4) * 0.45)
    col = mix(col, c_warm, smoothstep(0.55, 0.9, periodic_noise(0.02, 204)) * 0.30)
    # 裂痕压暗 + 边缘微亮
    col *= m3(1.0 - 0.62 * crack_line)
    rim = smoothstep(0.84, 0.90, crack) * (1.0 - crack_line)
    col += c_hi[None, None, :] * m3(rim) * 0.35
    col *= m3(0.86 + 0.26 * fine)
    save_rgb(col, "canyon_rock.png")
    tile_2x2(Image.fromarray(np.clip(col * 255, 0, 255).astype(np.uint8), "RGB"), "tex_canyon_rock_2x2.png")


# ---------------------------------------------------------------- 3 ancient_bark
def gen_ancient_bark():
    y = np.linspace(0.0, 2.0 * math.pi, N, endpoint=False)[:, None]
    x = np.linspace(0.0, 2.0 * math.pi, N, endpoint=False)[None, :]
    big = noise_field(300)
    mid = periodic_noise(0.03, 301)
    fine = periodic_noise(0.12, 302)
    # 纵向树皮沟壑：x 方向整数频正弦 + 噪声扭曲
    groove = 0.5 + 0.5 * np.sin(x * 9.0 + np.sin(y * 2.0 + big * 3.0) * 1.4) * 0.6 + 0.4 * np.sin(x * 17.0 + y * 1.0 + mid * 3.0)
    c_dark, c_mid, c_hi = rgb(0x231A17), rgb(0x4B372B), rgb(0x7A5B42)
    col = mix(c_dark, c_mid, smoothstep(0.18, 0.72, groove))
    col = mix(col, c_hi, smoothstep(0.70, 0.98, groove) * 0.55)
    col *= m3(0.78 + 0.44 * (big * 0.55 + fine * 0.45))
    col += m3(fine - 0.5) * 0.04
    save_rgb(col, "ancient_bark.png")
    tile_2x2(Image.fromarray(np.clip(col * 255, 0, 255).astype(np.uint8), "RGB"), "tex_ancient_bark_2x2.png")


# ---------------------------------------------------------------- 4 waterfall
def gen_waterfall():
    big = periodic_noise(0.006, 401)
    mid = periodic_noise(0.03, 402)
    fine = periodic_noise(0.10, 403)
    # 纵向拉丝：沿 y 低频、沿 x 高频（周期）
    rng = np.random.default_rng(404)
    streak = rng.standard_normal((1, N))
    # 横向平滑一下
    k = np.exp(-np.linspace(-3, 3, 9) ** 2)
    k /= k.sum()
    streak = np.convolve(streak[0], k, mode="same")[None, :]
    streak = (streak - streak.min()) / (streak.max() - streak.min())
    c_deep, c_mid, c_foam = rgb(0x1F3F5A), rgb(0x5E9DBE), rgb(0xD6F1FF)
    col = mix(c_deep, c_mid, np.clip(mid * 0.55 + big * 0.45, 0, 1))
    streak_field = np.tile(streak, (N, 1))
    col = mix(col, c_foam, smoothstep(0.58, 0.92, streak_field * 0.65 + mid * 0.35) * 0.85)
    col = mix(col, c_foam, smoothstep(0.72, 0.92, fine) * 0.25)
    col *= m3(0.86 + 0.28 * fine)
    save_rgb(col, "waterfall.png")
    tile_2x2(Image.fromarray(np.clip(col * 255, 0, 255).astype(np.uint8), "RGB"), "tex_waterfall_2x2.png")


# ---------------------------------------------------------------- 5 cloud_sea
def gen_cloud_sea():
    big = noise_field(500)
    mid = periodic_noise(0.02, 501)
    fine = periodic_noise(0.08, 502)
    c_deep, c_mid, c_hi = rgb(0x1C2C49), rgb(0x37527A), rgb(0x6D8CB5)
    puff = smoothstep(0.35, 0.78, big * 0.6 + mid * 0.4)
    col = mix(c_deep, c_mid, puff)
    col = mix(col, c_hi, smoothstep(0.58, 0.94, puff) * 0.65)
    col *= m3(0.88 + 0.22 * fine)
    save_rgb(col, "cloud_sea.png")


# ---------------------------------------------------------------- 6/7 leaf cards
def leaf_layer(draw, size, n_leaves, palette, seed, branch_color):
    rng = np.random.default_rng(seed)
    cx = size * 0.5
    # 枝条：从底部中心向上的 2–3 条弯曲主枝
    for b in range(3):
        pts = []
        x = cx + (b - 1) * size * 0.16
        ang = -math.pi / 2 + (b - 1) * 0.42 + rng.normal(0, 0.10)
        for i in range(14):
            pts.append((x, size * (0.97 - i * 0.062)))
            ang += rng.normal(0, 0.15) * 0.4
            x += math.cos(ang) * size * 0.045
        draw.line(pts, fill=branch_color, width=max(2, size // 90), joint="curve")
    # 叶片：围绕几条枝干分布
    for i in range(n_leaves):
        t = rng.uniform(0.05, 1.0)
        side = -1 if rng.random() < 0.5 else 1
        px = cx + side * (size * 0.10 + t * size * 0.30) * rng.uniform(0.35, 1.0)
        py = size * (0.94 - t * 0.80)
        ang = rng.uniform(0, math.tau)
        L = size * rng.uniform(0.055, 0.105)
        W = L * rng.uniform(0.36, 0.55)
        col = palette[rng.integers(0, len(palette))]
        leaf_pts = []
        for k in range(12):
            a = k / 12.0 * math.tau
            lx = math.cos(a) * L
            ly = math.sin(a) * W * (1.0 - 0.35 * abs(math.cos(a)))
            # 叶尖略尖
            lx *= 1.0 if math.cos(a) > 0 else 0.82
            rx = lx * math.cos(ang) - ly * math.sin(ang)
            ry = lx * math.sin(ang) + ly * math.cos(ang)
            leaf_pts.append((px + rx, py + ry))
        draw.polygon(leaf_pts, fill=col)
        # 叶脉
        ex = px + math.cos(ang) * L * 0.8
        ey = py + math.sin(ang) * L * 0.8
        vein = tuple(min(255, c + 34) for c in col[:3]) + (255,)
        draw.line([(px, py), (ex, ey)], fill=vein, width=1)


def gen_leaf_card(name, palette, seed, branch):
    S = 512
    img = Image.new("RGBA", (S, S), palette[0][:3] + (0,))
    d = ImageDraw.Draw(img)
    leaf_layer(d, S, 46, palette, seed, branch)
    img = img.resize((256, 256), Image.LANCZOS)
    # 轻微柔化边缘
    img.save(OUT / name)
    print("wrote", OUT / name, img.size)
    # 深底预览
    bg = Image.new("RGBA", (256, 256), (18, 26, 44, 255))
    bg.alpha_composite(img)
    bg.convert("RGB").save(DOCS / ("preview_" + name.replace(".png", ".jpg")))
    return img


# ---------------------------------------------------------------- concept board
def gen_moss_path_v2():
    """第二轮贴图：更大尺度、更低对比的苔藓路（去掉第一版的“四叶草”感）。"""
    big = periodic_noise(0.0030, 1100)
    mid = periodic_noise(0.010, 1101)
    fine = periodic_noise(0.05, 1102)
    speck = periodic_noise(0.18, 1103)
    c_moss_dark, c_moss, c_moss_hi = rgb(0x263A33), rgb(0x40574A), rgb(0x64765A)
    c_stone_dark, c_stone = rgb(0x39434F), rgb(0x596570)
    col = mix(c_moss_dark, c_moss, smoothstep(0.25, 0.75, mid))
    stone_mask = smoothstep(0.58, 0.70, big * 0.75 + mid * 0.25)
    stone_col = mix(c_stone_dark, c_stone, fine * 0.6 + mid * 0.4)
    col = mix(col, stone_col, stone_mask * 0.85)
    col = mix(col, c_moss_hi, smoothstep(0.62, 0.90, mid * 0.55 + fine * 0.45) * 0.22)
    col *= m3(0.92 + 0.16 * fine)
    col += m3(speck - 0.5) * 0.02
    save_rgb(col, "moss_path_v2.png")
    tile_2x2(Image.fromarray(np.clip(col * 255, 0, 255).astype(np.uint8), "RGB"), "tex_moss_path_v2_2x2.png")


def gen_canyon_rock_v2():
    """第二轮贴图：大尺度层理 + 柔斑 + 稀疏细裂（去掉第一版的“等高线”感）。"""
    y = np.linspace(0.0, 2.0 * math.pi, N, endpoint=False)[:, None]
    x = np.linspace(0.0, 2.0 * math.pi, N, endpoint=False)[None, :]
    big = periodic_noise(0.0025, 1200)
    mid = periodic_noise(0.010, 1201)
    fine = periodic_noise(0.06, 1202)
    strata = 0.5 + 0.5 * np.sin(x * 3.0 + big * 4.0 + y * 0.5) * 0.5 + 0.25 * np.sin(x * 7.0 + y * 1.0 + mid * 3.0)
    crack = ridge_noise(0.020, 1203)
    crack_line = smoothstep(0.965, 0.998, crack)
    c_dark, c_mid, c_hi = rgb(0x27314A), rgb(0x4A5873), rgb(0x7C8AA5)
    c_warm = rgb(0x635A78)
    col = mix(c_dark, c_mid, np.clip(strata * 0.6 + big * 0.4, 0, 1))
    col = mix(col, c_hi, smoothstep(0.58, 0.95, big * 0.55 + mid * 0.45) * 0.42)
    col = mix(col, c_warm, smoothstep(0.55, 0.9, periodic_noise(0.018, 1204)) * 0.28)
    col *= m3(1.0 - 0.30 * crack_line)
    col *= m3(0.90 + 0.18 * fine)
    save_rgb(col, "canyon_rock_v2.png")
    tile_2x2(Image.fromarray(np.clip(col * 255, 0, 255).astype(np.uint8), "RGB"), "tex_canyon_rock_v2_2x2.png")


def gen_concept_board():
    W, H = 1280, 720
    img = Image.new("RGB", (W, H), (12, 20, 38))
    d = ImageDraw.Draw(img)
    # 夜空渐变
    for y in range(H):
        t = y / H
        if t < 0.62:
            k = t / 0.62
            c = (int(14 + 34 * k), int(24 + 44 * k), int(48 + 58 * k))
        else:
            k = (t - 0.62) / 0.38
            c = (int(66 - 38 * k), int(100 - 58 * k), int(140 - 84 * k))
        d.line([(0, y), (W, y)], fill=c)
    # 星点 / 眠光
    rng = np.random.default_rng(77)
    for _ in range(110):
        x = rng.integers(0, W)
        y = rng.integers(0, int(H * 0.55))
        r = rng.choice([1, 1, 2])
        col = (rng.integers(150, 230), rng.integers(220, 255), rng.integers(200, 245))
        d.ellipse([x - r, y - r, x + r, y + r], fill=col)
    # 远山（巨神脊背）剪影
    def ridge(base_y, amp, freq, phase, fill):
        pts = [(0, H)]
        for x in range(0, W + 8, 8):
            t = x / W * math.tau
            y = base_y - amp * (0.55 + 0.45 * math.sin(t * freq + phase)) - amp * 0.18 * math.sin(t * freq * 3.1 + phase * 2)
            pts.append((x, y))
        pts.append((W, H))
        d.polygon(pts, fill=fill)
    ridge(430, 150, 1.3, 0.4, (26, 38, 62))
    ridge(470, 120, 1.7, 2.1, (18, 28, 48))
    # 左右峡谷壁
    def wall(side):
        pts = []
        for i in range(24):
            t = i / 23.0
            x = (0 if side < 0 else W) + side * (-1) * (0 if side < 0 else 0)
            px = 30 + t * 300 if side < 0 else W - 30 - t * 300
            py = 650 - t * 440 + math.sin(t * 9.0) * 26
            pts.append((px, py))
        pts.append((330 if side < 0 else W - 330, H))
        pts.append((0 if side < 0 else W, H))
        d.polygon(pts, fill=(23, 33, 52))
    wall(-1)
    wall(1)
    # 骨拱（三根弧形肋骨）
    for i, (cx, w, h, col) in enumerate([(640, 330, 430, (214, 200, 170)), (660, 290, 360, (184, 170, 142)), (700, 230, 300, (150, 138, 114))]):
        box = [cx - w, 640 - h, cx + w, 700]
        d.arc(box, 180, 360, fill=col, width=26 - i * 5)
    # 瀑布
    d.polygon([(880, 540), (1010, 540), (990, 690), (900, 690)], fill=(95, 150, 190))
    for i in range(6):
        x0 = 892 + i * 20
        d.line([(x0, 548), (x0 + 12 - i * 4, 682)], fill=(200, 235, 250), width=3)
    # 云海
    for i in range(26):
        x = rng.integers(-40, W)
        y = rng.integers(600, 710)
        w = rng.integers(120, 300)
        h = rng.integers(20, 46)
        d.ellipse([x, y, x + w, y + h], fill=(52, 78, 112))
    # 地面近景
    d.polygon([(0, 660), (W, 660), (W, H), (0, H)], fill=(24, 36, 44))
    # 栈道
    for i in range(11):
        y = 672 + i * 4
        d.rectangle([560 - i * 4, y, 720 + i * 4, y + 3], fill=(92, 68, 48))
    # 篝火 + 暖光
    for r, a in [(170, (110, 60, 25)), (110, (160, 86, 30)), (60, (250, 150, 55)), (28, (255, 224, 150))]:
        d.ellipse([300 - r, 640 - r * 0.62, 300 + r, 640 + r * 0.62], outline=None, fill=a)
    d.polygon([(300, 560), (322, 628), (278, 628)], fill=(255, 176, 72))
    d.polygon([(300, 585), (314, 630), (286, 630)], fill=(255, 230, 160))
    # 主角剪影（小守灯：斗篷 + 提灯）
    d.ellipse([412, 588, 446, 626], fill=(16, 22, 34))
    d.polygon([(400, 626), (458, 626), (450, 668), (408, 668)], fill=(16, 22, 34))
    d.line([(452, 622), (474, 646)], fill=(90, 70, 48), width=4)
    d.ellipse([466, 640, 486, 660], fill=(255, 196, 96))
    # 红叶树（左右各一）
    for bx, by in [(170, 520), (1090, 560)]:
        d.rectangle([bx - 8, by, bx + 8, by + 140], fill=(52, 36, 28))
        for k in range(26):
            ang = rng.uniform(0, math.tau)
            rad = rng.uniform(0, 86)
            lx = bx + math.cos(ang) * rad
            ly = by - 30 + math.sin(ang) * rad * 0.72
            c = [(166, 60, 42), (201, 86, 44), (224, 126, 60), (122, 44, 36)][rng.integers(0, 4)]
            d.ellipse([lx - 15, ly - 9, lx + 15, ly + 9], fill=c)
    # 暗角
    vign = Image.new("L", (W, H), 0)
    dv = ImageDraw.Draw(vign)
    for i in range(10):
        dv.rectangle([i * 26, i * 16, W - i * 26, H - i * 16], outline=int(255 - i * 22))
    img = Image.composite(img, Image.new("RGB", (W, H), (8, 12, 22)), vign.filter(ImageFilter.GaussianBlur(80)).point(lambda v: 255 - int(v * 0.55)))
    img.save(DOCS / "concept_board_B.png")
    print("wrote", DOCS / "concept_board_B.png", img.size)


def gen_palette():
    swatches = [
        ("#0F1B33", "夜空顶"), ("#3A4C6B", "夜空地平"), ("#243651", "雾"),
        ("#5A708F", "冷天光"), ("#D7C8A8", "眠岳骨"), ("#4A5568", "峡谷岩"),
        ("#58765A", "苔藓"), ("#FFB15C", "篝火"), ("#FF7A2E", "余烬"),
        ("#B5452B", "红叶"), ("#D1612F", "橙叶"), ("#8FE9D8", "眠光点"),
    ]
    W, H = 960, 220
    img = Image.new("RGB", (W, H), (12, 18, 30))
    d = ImageDraw.Draw(img)
    sw = W / len(swatches)
    for i, (hx, label) in enumerate(swatches):
        x = int(i * sw) + 6
        c = (int(hx[1:3], 16), int(hx[3:5], 16), int(hx[5:7], 16))
        d.rectangle([x, 24, int((i + 1) * sw) - 6, 150], fill=c)
        d.rectangle([x, 24, int((i + 1) * sw) - 6, 150], outline=(230, 230, 230))
        d.text((x + 6, 164), hx, fill=(230, 230, 230))
    img.save(DOCS / "palette_B.png")
    print("wrote", DOCS / "palette_B.png", img.size)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    DOCS.mkdir(parents=True, exist_ok=True)
    gen_moss_path()
    gen_canyon_rock()
    gen_moss_path_v2()
    gen_canyon_rock_v2()
    gen_ancient_bark()
    gen_waterfall()
    gen_cloud_sea()
    red = [(166, 60, 42), (201, 86, 44), (224, 126, 60), (122, 44, 36), (214, 150, 72)]
    green = [(47, 90, 69), (74, 122, 82), (127, 166, 106), (36, 70, 62), (95, 140, 96)]
    gen_leaf_card("leaf_card_red.png", red, 61, (70, 44, 34, 255))
    gen_leaf_card("leaf_card_green.png", green, 62, (40, 56, 40, 255))
    gen_concept_board()
    gen_palette()
    print("GEN_TEXTURES_OK")


if __name__ == "__main__":
    main()
