#!/usr/bin/env python3
"""T-20261215-010 独立美术复评 · 自写测量脚本（Art Director 评审工具，只读，不改项目代码/资产）。

用途：对「我们的真实 GPU 截图 / 录屏抽帧」与「参考视频本地抽帧」做同一口径的量化对比，
输出 docs/art-review/T-20261215-010-metrics.json。

参考帧只在本地 /tmp，不入库；JSON 只保存测量数值（颜色锚点 / L* / 占比 / ΔE / 运动能量），
不保存任何参考图像像素。

用法（项目根目录）：
  python3 docs/art-review/measure_art_review_010.py \
      --ref-dir /tmp/creek_art_review_010/ref \
      --ref-anim-dir /tmp/creek_art_review_010/reftmp \
      --ours-anim-dir /tmp/creek_art_review_010/ours_mp4 \
      --out docs/art-review/T-20261215-010-metrics.json
不带 --ref-* 时只测我们自己的截图（参考段置空）。
"""
from __future__ import annotations

import argparse
import glob
import json
import math
import os
import sys

import numpy as np
from PIL import Image

# ----------------------------------------------------------------------------- 颜色数学


def srgb_to_linear(c: np.ndarray) -> np.ndarray:
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def linear_to_srgb(c: np.ndarray) -> np.ndarray:
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * (c ** (1 / 2.4)) - 0.055)


_M_RGB2XYZ = np.array([
    [0.4124564, 0.3575761, 0.1804375],
    [0.2126729, 0.7151522, 0.0721750],
    [0.0193339, 0.1191920, 0.9503041],
])
_M_XYZ2RGB = np.linalg.inv(_M_RGB2XYZ)
_WHITE = np.array([0.95047, 1.0, 1.08883])


def rgb_to_lab(rgb: np.ndarray) -> np.ndarray:
    """rgb float [0..1] (..., 3) -> Lab (..., 3) D65."""
    lin = srgb_to_linear(rgb)
    xyz = lin @ _M_RGB2XYZ.T / _WHITE
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    L = 116 * f[..., 1] - 16
    a = 500 * (f[..., 0] - f[..., 1])
    b = 200 * (f[..., 1] - f[..., 2])
    return np.stack([L, a, b], axis=-1)


def lab_to_rgb(lab: np.ndarray) -> np.ndarray:
    fy = (lab[..., 0] + 16) / 116
    fx = fy + lab[..., 1] / 500
    fz = fy - lab[..., 2] / 200
    f = np.stack([fx, fy, fz], axis=-1)
    xyz = np.where(f > 0.206893, f ** 3, (f - 16 / 116) / 7.787) * _WHITE
    lin = xyz @ _M_XYZ2RGB.T
    return linear_to_srgb(lin)


def lab_to_hex(lab) -> str:
    rgb = np.clip(lab_to_rgb(np.asarray(lab, dtype=float)), 0.0, 1.0)
    r, g, b = (int(round(v * 255)) for v in rgb)
    return f"#{r:02x}{g:02x}{b:02x}"


def rgb_to_hex(rgb) -> str:
    r, g, b = (int(round(float(v) * 255)) for v in rgb)
    return f"#{r:02x}{g:02x}{b:02x}"


def ciede2000(lab1, lab2) -> float:
    """CIEDE2000 (kL=kC=kH=1)。"""
    L1, a1, b1 = map(float, lab1)
    L2, a2, b2 = map(float, lab2)
    C1, C2 = math.hypot(a1, b1), math.hypot(a2, b2)
    Cbar = (C1 + C2) / 2
    C7 = Cbar ** 7
    G = 0.5 * (1 - math.sqrt(C7 / (C7 + 25.0 ** 7))) if Cbar > 0 else 0.0
    a1p, a2p = (1 + G) * a1, (1 + G) * a2
    C1p, C2p = math.hypot(a1p, b1), math.hypot(a2p, b2)

    def hp(ap, bp):
        if ap == 0 and bp == 0:
            return 0.0
        h = math.degrees(math.atan2(bp, ap))
        return h + 360 if h < 0 else h

    h1p, h2p = hp(a1p, b1), hp(a2p, b2)
    dLp = L2 - L1
    dCp = C2p - C1p
    if C1p * C2p == 0:
        dhp = 0.0
    else:
        dh = h2p - h1p
        if abs(dh) <= 180:
            dhp = dh
        elif dh > 180:
            dhp = dh - 360
        else:
            dhp = dh + 360
    dHp = 2 * math.sqrt(C1p * C2p) * math.sin(math.radians(dhp / 2))
    Lbp = (L1 + L2) / 2
    Cbp = (C1p + C2p) / 2
    if C1p * C2p == 0:
        hbp = h1p + h2p
    elif abs(h1p - h2p) <= 180:
        hbp = (h1p + h2p) / 2
    elif (h1p + h2p) < 360:
        hbp = (h1p + h2p + 360) / 2
    else:
        hbp = (h1p + h2p - 360) / 2
    T = (1 - 0.17 * math.cos(math.radians(hbp - 30))
         + 0.24 * math.cos(math.radians(2 * hbp))
         + 0.32 * math.cos(math.radians(3 * hbp + 6))
         - 0.20 * math.cos(math.radians(4 * hbp - 63)))
    dtheta = 30 * math.exp(-(((hbp - 275) / 25) ** 2))
    Cbp7 = Cbp ** 7
    Rc = 2 * math.sqrt(Cbp7 / (Cbp7 + 25.0 ** 7)) if Cbp > 0 else 0.0
    Sl = 1 + (0.015 * (Lbp - 50) ** 2) / math.sqrt(20 + (Lbp - 50) ** 2)
    Sc = 1 + 0.045 * Cbp
    Sh = 1 + 0.015 * Cbp * T
    Rt = -math.sin(math.radians(2 * dtheta)) * Rc
    return math.sqrt((dLp / Sl) ** 2 + (dCp / Sc) ** 2 + (dHp / Sh) ** 2
                     + Rt * (dCp / Sc) * (dHp / Sh))


def wcag_contrast(c1, c2) -> float:
    def rel_lum(c):
        lin = srgb_to_linear(np.asarray(c, dtype=float))
        return float(0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2])

    a, b = rel_lum(c1), rel_lum(c2)
    hi, lo = max(a, b), min(a, b)
    return (hi + 0.05) / (lo + 0.05)


# ----------------------------------------------------------------------------- 图像工具


def load_rgb(path: str) -> np.ndarray:
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0


def luma_star(lab: np.ndarray) -> np.ndarray:
    return lab[..., 0]


def hsv_from_rgb(rgb: np.ndarray):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = np.max(rgb, axis=-1)
    mn = np.min(rgb, axis=-1)
    d = mx - mn
    s = np.where(mx > 1e-5, d / np.maximum(mx, 1e-5), 0.0)
    h = np.zeros_like(mx)
    m = d > 1e-6
    rc = np.where(m, (mx - r) / np.maximum(d, 1e-6), 0.0)
    gc = np.where(m, (mx - g) / np.maximum(d, 1e-6), 0.0)
    bc = np.where(m, (mx - b) / np.maximum(d, 1e-6), 0.0)
    h = np.where(mx == r, bc - gc, np.where(mx == g, 2.0 + rc - bc, 4.0 + gc - rc))
    h = (h / 6.0) % 1.0 * 360.0
    return h, s, mx


def laplacian_rms(L: np.ndarray, mask: np.ndarray) -> float:
    lap = (4 * L[1:-1, 1:-1] - L[:-2, 1:-1] - L[2:, 1:-1] - L[1:-1, :-2] - L[1:-1, 2:])
    m = mask[1:-1, 1:-1]
    if m.sum() < 10:
        return 0.0
    return float(np.sqrt(np.mean(lap[m] ** 2)))


def highpass_rms(L: np.ndarray, mask: np.ndarray, rad: int = 4) -> float:
    """局部对比度：L - boxblur(L, 2r+1) 的 RMS（只算 mask 内）。"""
    k = 2 * rad + 1
    pad = np.pad(L, rad, mode="edge")
    c = np.cumsum(np.cumsum(pad, axis=0), axis=1)
    c = np.pad(c, ((1, 0), (1, 0)), mode="constant")
    H, W = L.shape
    box = (c[k:k + H, k:k + W] - c[0:H, k:k + W] - c[k:k + H, 0:W] + c[0:H, 0:W]) / (k * k)
    hp = (L - box)[rad:H - rad, rad:W - rad]
    m = mask[rad:H - rad, rad:W - rad]
    if m.sum() < 10:
        return 0.0
    return float(np.sqrt(np.mean(hp[m] ** 2)))


def sobel_edge_density(L: np.ndarray, mask: np.ndarray, thr: float = 22.0) -> float:
    gx = np.zeros_like(L)
    gy = np.zeros_like(L)
    gx[:, 1:-1] = (L[:, 2:] - L[:, :-2]) * 0.5
    gy[1:-1, :] = (L[2:, :] - L[:-2, :]) * 0.5
    mag = np.hypot(gx, gy)
    return float(np.mean(mag[mask] > thr)) if mask.sum() else 0.0


def unique_colors(rgb: np.ndarray, mask: np.ndarray, bits: int = 5) -> int:
    if mask.sum() == 0:
        return 0
    q = (np.clip(rgb[mask], 0, 1) * ((1 << bits) - 1)).astype(np.int32)
    packed = (q[:, 0] << (2 * bits)) | (q[:, 1] << bits) | q[:, 2]
    return int(np.unique(packed).size)


# ----------------------------------------------------------------------------- 河道带 mask（按 river_model.gd 的默认控制点/半宽）

# 第二轮（T-20261215-011）同步：河道加宽 ×1.45 + 11 石 + HUD 瘦身（默认折叠/底章节条）
CTRL = [(0, 352), (210, 282), (430, 384), (660, 452), (860, 340), (1080, 292), (1280, 348)]
HALF_W = [128.0, 140.0, 150.0, 144.0, 132.0, 126.0, 134.0]
ROCKS = [
    (350, 330, 56.0), (700, 470, 60.0), (1010, 330, 48.0),
    (170, 300, 26.0), (520, 420, 30.0), (790, 330, 28.0), (1160, 320, 24.0),
    (250, 152, 26.0), (400, 512, 30.0), (760, 276, 22.0), (1100, 414, 26.0),
]

# 我们截图上的 HUD 面板矩形（来自 scripts/hud.gd 的新布局：标题卡 / 折叠右面板 / 底章节条 / 提示条）
UI_RECTS = [
    (14, 10, 394, 86),      # 左上标题卡（26px 标题 + 12px 副标题 + 12px 统计）
    (986, 8, 1266, 44),     # 右上折叠标题条（280×36）
    (300, 648, 980, 670),   # 提示条（680×22，α0.55 暗底）
    (0, 678, 1280, 720),    # 底部横向章节条（1280×42，8 段）
]


def _catmull_rom(p0, p1, p2, p3, u):
    u2, u3 = u * u, u * u * u
    return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u2
                  + (-p0 + 3 * p1 - 3 * p2 + p3) * u3)


def river_samples(n_per_seg: int = 28):
    pts = np.array(CTRL, dtype=np.float64)
    hs = np.array(HALF_W, dtype=np.float64)
    out_p, out_w = [], []
    n = len(pts)
    for i in range(n - 1):
        p0 = pts[max(i - 1, 0)]
        p1 = pts[i]
        p2 = pts[i + 1]
        p3 = pts[min(i + 2, n - 1)]
        for k in range(n_per_seg):
            u = k / n_per_seg
            out_p.append(_catmull_rom(p0, p1, p2, p3, u))
            out_w.append(hs[i] + (hs[i + 1] - hs[i]) * u)
    out_p.append(pts[-1])
    out_w.append(hs[-1])
    return np.array(out_p), np.array(out_w)


def build_ours_masks(h: int = 720, w: int = 1280):
    sp, sw = river_samples()
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # 最近采样点距离（采样间距 ~8px，对 ~95px 半宽足够）
    dmin = np.full((h, w), 1e9, dtype=np.float32)
    wsel = np.zeros((h, w), dtype=np.float32)
    for i in range(len(sp)):
        dx = xx - sp[i, 0]
        dy = yy - sp[i, 1]
        d = np.hypot(dx, dy)
        m = d < dmin
        dmin = np.where(m, d, dmin)
        wsel = np.where(m, sw[i], wsel)
    band = dmin <= wsel
    depth01 = np.clip((wsel - dmin) / np.maximum(wsel, 1.0), 0.0, 1.0)
    ui = np.zeros((h, w), dtype=bool)
    for (x0, y0, x1, y1) in UI_RECTS:
        ui[max(0, y0):min(h, y1), max(0, x0):min(w, x1)] = True
    rock = np.zeros((h, w), dtype=bool)
    for (rx, ry, rr) in ROCKS:
        rock |= (xx - rx) ** 2 + (yy - ry) ** 2 <= (rr + 3) ** 2
    return band, depth01, ui, rock


def build_ref_mask(img: np.ndarray):
    r, g, b = img[..., 0], img[..., 1], img[..., 2]
    m = (b > r + 14 / 255.0) & (g > r + 4 / 255.0) & (b > 70 / 255.0)
    h, w = m.shape
    m[678:, :] = False  # 底部章节条
    return m


# ----------------------------------------------------------------------------- 统计


def water_anchor_stats(rgb, mask, lab, hue, sat):
    """按 L* 分位取 深/中/浅/高光 锚点，返回 Lab/hex + 占比 + 对比度。"""
    L = lab[..., 0][mask]
    if L.size < 200:
        return None
    order = np.argsort(L)
    n = L.size
    sel = lambda a, b: order[int(a * n):int(b * n)]

    def anchor(lo, hi):
        idx = sel(lo, hi)
        # 用该段像素的 Lab 中位数
        seg = lab[mask][idx]
        med = np.median(seg, axis=0)
        return {"hex": lab_to_hex(med), "lab": [round(float(v), 1) for v in med]}

    deep = anchor(0.05, 0.25)
    mid = anchor(0.40, 0.60)
    shallow = anchor(0.80, 0.95)
    hi_idx = sel(0.975, 1.0)
    hi_med = np.median(lab[mask][hi_idx], axis=0)
    # 白沫/高光：L*>86 且 S<0.30 的水域像素占比
    foam = float(np.mean((lab[..., 0][mask] > 86) & (sat[mask] < 0.30)))
    out = {
        "n_px": int(L.size),
        "L_median": round(float(np.median(L)), 1),
        "L_p10": round(float(np.percentile(L, 10)), 1),
        "L_p50": round(float(np.median(L)), 1),
        "L_p90": round(float(np.percentile(L, 90)), 1),
        "L_p99": round(float(np.percentile(L, 99)), 1),
        "L_std": round(float(np.std(L)), 1),
        "L_range_p10_p90": round(float(np.percentile(L, 90) - np.percentile(L, 10)), 1),
        "sat_mean": round(float(np.mean(sat[mask])), 3),
        "sat_p50": round(float(np.median(sat[mask])), 3),
        "chroma_mean": round(float(np.mean(np.hypot(lab[..., 1][mask], lab[..., 2][mask]))), 1),
        "hue_median_deg": round(float(np.median(hue[mask])), 1),
        "deep": deep,
        "mid": mid,
        "shallow": shallow,
        "highlight_hex": lab_to_hex(hi_med),
        "highlight_lab": [round(float(v), 1) for v in hi_med],
        "foam_or_white_share": round(foam, 4),
        "bright_L76_share": round(float(np.mean(L > 76)), 4),
        "dark_L20_share": round(float(np.mean(L < 20)), 4),
        "contrast_L_mid_vs_deep": round(float((mid["lab"][0] - deep["lab"][0])), 1),
        "contrast_L_shallow_vs_mid": round(float((shallow["lab"][0] - mid["lab"][0])), 1),
    }
    return out


def speck_stats(lab, sat, mask):
    """高光/白沫：L*>88 且 S<0.28 的占比；其中 4 邻域无亮点的孤立 1px 亮点占比。"""
    br = (lab[..., 0] > 88) & (sat < 0.28) & mask
    nb = np.zeros_like(br)
    nb[1:-1, 1:-1] = br[:-2, 1:-1] | br[2:, 1:-1] | br[1:-1, :-2] | br[1:-1, 2:]
    iso = br & (~nb)
    tot = max(int(mask.sum()), 1)
    return {
        "bright_L88_S28_share": round(float(br.sum()) / tot, 4),
        "isolated_1px_share": round(float(iso.sum()) / tot, 4),
        "isolated_over_bright": round(float(iso.sum()) / max(int(br.sum()), 1), 4),
    }


def detail_stats(lab, mask):
    L = lab[..., 0]
    return {
        "laplacian_rms_L": round(laplacian_rms(L, mask), 2),
        "highpass_rms_L_r4": round(highpass_rms(L, mask, 4), 2),
        "edge_density_sobel22": round(sobel_edge_density(L, mask, 22.0), 4),
    }


def scene_composition(rgb, water_mask, ui_mask=None):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    h, w = r.shape
    total = h * w
    warm = (r > g + 12 / 255.0) & (r > b + 25 / 255.0) & (r > 0.35)
    green = (g > r + 8 / 255.0) & (g > b + 12 / 255.0)
    lab = rgb_to_lab(rgb)
    out = {
        "water_share": round(float(water_mask.sum()) / total, 4),
        "warm_accent_share": round(float(warm.sum()) / total, 4),
        "green_share": round(float(green.sum()) / total, 4),
        "scene_L_median": round(float(np.median(lab[..., 0])), 1),
        "scene_L_p90": round(float(np.percentile(lab[..., 0], 90)), 1),
        "scene_L_p10": round(float(np.percentile(lab[..., 0], 10)), 1),
    }
    if ui_mask is not None:
        out["ui_share"] = round(float(ui_mask.sum()) / total, 4)
        out["scene_no_ui_L_median"] = round(float(np.median(lab[..., 0][~ui_mask])), 1)
    return out


def analyze_ours(path, band, depth01, ui, rock):
    rgb = load_rgb(path)
    lab = rgb_to_lab(rgb)
    hue, sat, val = hsv_from_rgb(rgb)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    bluish = (b > r + 8 / 255.0)
    wmask = band & (~ui) & (~rock) & bluish
    stats = {
        "file": os.path.relpath(path),
        "water": water_anchor_stats(rgb, wmask, lab, hue, sat),
        "water_detail": detail_stats(lab, wmask),
        "water_speck": speck_stats(lab, sat, wmask),
        "water_unique_colors_5bit": unique_colors(rgb, wmask),
        "scene": scene_composition(rgb, wmask, ui),
        "bands": {},
    }
    # 水深分段（按距岸深度 0..1）：浅(0.02-0.25) / 中(0.35-0.65) / 深(0.7-0.95)
    for name, lo, hi in (("shallow", 0.02, 0.25), ("mid", 0.35, 0.65), ("deep", 0.70, 0.95)):
        m = wmask & (depth01 >= lo) & (depth01 < hi)
        if m.sum() > 200:
            seg = lab[m]
            med = np.median(seg, axis=0)
            stats["bands"][name] = {
                "hex": lab_to_hex(med),
                "lab": [round(float(v), 1) for v in med],
                "L_p50": round(float(np.median(seg[:, 0])), 1),
                "sat_mean": round(float(np.mean(sat[m])), 3),
                "n_px": int(m.sum()),
            }
    # 岸线内侧 0–8px 带（depth01 0.015–0.065）
    m8 = wmask & (depth01 >= 0.015) & (depth01 <= 0.065)
    if m8.sum() > 50:
        seg8 = lab[m8]
        med8 = np.median(seg8, axis=0)
        stats["shore_0_8"] = {
            "hex": lab_to_hex(med8),
            "L_median": round(float(np.median(seg8[:, 0])), 1),
            "hue_median": round(float(np.median(hue[m8])), 1),
            "n_px": int(m8.sum()),
        }
    else:
        stats["shore_0_8"] = None
    # 石头水线 0–12px 环带白像素覆盖（L>86, S<0.3）；只统计水内石头
    ring_out = []
    Lall = lab[..., 0]
    rows = np.arange(lab.shape[0])[:, None]
    cols = np.arange(lab.shape[1])[None, :]
    for ri, (rx, ry, rr) in enumerate(ROCKS):
        cy, cx = int(round(ry)), int(round(rx))
        if not (0 <= cy < lab.shape[0] and 0 <= cx < lab.shape[1]):
            continue
        if depth01[cy, cx] < 0.12:
            continue
        d = np.hypot(cols - rx, rows - ry)
        rm = band & (~ui) & (d > rr + 1) & (d <= rr + 12)
        other = np.zeros_like(rm)
        for rj, (ox, oy, orr) in enumerate(ROCKS):
            if rj == ri:
                continue
            other |= ((cols - ox) ** 2 + (rows - oy) ** 2) <= (orr + 1) ** 2
        rm &= ~other
        if rm.sum() < 20:
            continue
        cov = float(np.mean((Lall[rm] > 86) & (sat[rm] < 0.30)))
        ring_out.append({"rock": ri, "coverage": round(cov, 3), "n_px": int(rm.sum())})
    stats["rock_foam_ring"] = ring_out
    stats["rock_foam_ok"] = sum(1 for r in ring_out if 0.15 <= r["coverage"] <= 0.45)
    return stats


def analyze_ref(path, name, water_mask_override=None):
    rgb = load_rgb(path)
    lab = rgb_to_lab(rgb)
    hue, sat, val = hsv_from_rgb(rgb)
    wmask = build_ref_mask(rgb) if water_mask_override is None else water_mask_override
    stats = {
        "frame": name,
        "water": water_anchor_stats(rgb, wmask, lab, hue, sat),
        "water_detail": detail_stats(lab, wmask),
        "water_speck": speck_stats(lab, sat, wmask),
        "water_unique_colors_5bit": unique_colors(rgb, wmask),
        "scene": scene_composition(rgb, wmask),
    }
    return stats


# ----------------------------------------------------------------------------- 运动/动画


def temporal_stats(frames, mask, step=3):
    """frames: list of L* arrays; step=3 帧（0.1 s @30fps）。返回平均 |ΔL|、RMS、变化像素占比。"""
    diffs = []
    for i in range(0, len(frames) - step, step):
        d = frames[i + step] - frames[i]
        diffs.append(np.abs(d[mask]))
    if not diffs:
        return None
    a = np.concatenate(diffs)
    return {
        "dt_s": step / 30.0,
        "mean_abs_dL": round(float(np.mean(a)), 2),
        "rms_dL": round(float(np.sqrt(np.mean(a ** 2))), 2),
        "p95_abs_dL": round(float(np.percentile(a, 95)), 2),
        "changed_px_share_dL_gt_4": round(float(np.mean(a > 4.0)), 4),
    }


def estimate_flow(f0, f1, mask, dt, search_x=48, search_y=14, step=2):
    """用高反差去均值 L* 的块匹配估计主位移（px/s）。只在 mask 内取一个水块。"""
    L0 = f0 - f0.mean()
    L1 = f1 - f1.mean()
    h, w = L0.shape
    # 选一个 128×72 的水块（mask 覆盖率最高）
    bw, bh = 128, 72
    best_cov, bx, by = 0.0, 0, 0
    for y in range(80, h - 60 - bh, 16):
        for x in range(230, w - 250 - bw, 24):
            c = mask[y:y + bh, x:x + bw].mean()
            if c > best_cov:
                best_cov, bx, by = c, x, y
    if best_cov < 0.7:
        return None
    p0 = L0[by:by + bh, bx:bx + bw]
    p0 = p0 - p0.mean()
    den0 = np.sqrt((p0 ** 2).sum()) + 1e-6
    best = (-1.0, 0, 0)
    for dy in range(-search_y, search_y + 1, step):
        for dx in range(-search_x, search_x + 1, step):
            x0, y0 = bx + dx, by + dy
            if x0 < 0 or y0 < 0 or x0 + bw > w or y0 + bh > h:
                continue
            p1 = L1[y0:y0 + bh, x0:x0 + bw]
            p1 = p1 - p1.mean()
            c = float((p0 * p1).sum() / (den0 * (np.sqrt((p1 ** 2).sum()) + 1e-6)))
            if c > best[0]:
                best = (c, dx, dy)
    c, dx, dy = best
    return {
        "corr": round(c, 3),
        "shift_px": [int(dx), int(dy)],
        "speed_px_s": round(math.hypot(dx, dy) / dt, 1),
        "reliable": bool(c >= 0.25),
        "patch_xy": [int(bx), int(by)],
    }


def analyze_anim_window(files, mask_builder, dt_frames=12):
    Ls = []
    mask = None
    for i, f in enumerate(files):
        rgb = load_rgb(f)
        lab = rgb_to_lab(rgb)
        Ls.append(lab[..., 0])
        if i == 0:
            mask = mask_builder(rgb)
    out = {"frames": len(files), "temporal": temporal_stats(Ls, mask)}
    if len(files) > dt_frames:
        out["flow"] = estimate_flow(Ls[0], Ls[dt_frames], mask, dt_frames / 30.0)
    return out


# ----------------------------------------------------------------------------- main


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--shots", default="shots")
    ap.add_argument("--ref-dir", default="")
    ap.add_argument("--ref-anim-dir", default="")
    ap.add_argument("--ours-anim-dir", default="")
    ap.add_argument("--out", default="docs/art-review/T-20261215-010-metrics.json")
    args = ap.parse_args()

    band, depth01, ui, rock = build_ours_masks()
    UI_TOTAL = ui.mean()
    res = {
        "meta": {
            "task": "T-20261215-012",
            "reviewed_build": "T-20261215-011 第二轮整改后（shots 17 张 / media 14.5 s）",
            "date": "2026-12-15",
            "resolution": "1280x720",
            "ours_source": "godot-creek-water-lab/shots/*.png（真实 GPU 截图）",
            "ref_source": "B 站 BV16zCRzjEaP 本地 720p 抽帧（/tmp，仅本地；未入库）",
            "mask_ours": "河道带（river_model.gd 第二轮：7 控制点 / 半宽 128–150px Catmull-Rom）+ 去 HUD 矩形（标题卡/右折叠条/提示条/底章节条）+ 去 11 石 + B>R+8",
            "mask_ref": "B>R+14, G>R+4, B>70，去底部章节条(y>=678)",
            "deltaE": "CIEDE2000 (kL=kC=kH=1)",
            "ui_share_nominal": round(float(UI_TOTAL), 4),
        },
        "ours": {},
        "ref": {},
        "comparisons": {},
        "cross_mode": {},
        "composition": {},
        "animation": {},
        "ui": {},
    }

    shot_map = {
        "01_mode1_sheet.png": "m1_sheet",
        "02_mode2_scroll.png": "m2_scroll",
        "03_mode3_noise.png": "m3_noise",
        "04_mode4_ribbon_mesh.png": "m4_ribbon",
        "05_mode5_flow_arrows.png": "m5_flow",
        "06_mode6_composite.png": "m6_composite",
        "07_mode7_height_interference.png": "m7_height",
        "08_mode8_shallow_gate.png": "m8_shallow",
    }
    for fn, key in shot_map.items():
        p = os.path.join(args.shots, fn)
        if os.path.exists(p):
            res["ours"][key] = analyze_ours(p, band, depth01, ui, rock)

    ref_frames = {
        "m1_sheet_t45": "t45.jpg",
        "m2_scroll_t95": "t95.jpg",
        "m3_noise_t140": "t140.jpg",
        "m4_curve_t170": "t170.jpg",
        "m6_composite_t345": "t345.jpg",
        "m6_composite_t390": "t390.jpg",
        "m7_height_t412": "t412.jpg",
        "m8_shallow_t480": "t480.jpg",
        "m8_shallow_t530": "t530.jpg",
        "open_t10": "t10.jpg",
        "final_t540": "t540.jpg",
    }
    if args.ref_dir:
        for key, fn in ref_frames.items():
            p = os.path.join(args.ref_dir, fn)
            if os.path.exists(p):
                res["ref"][key] = analyze_ref(p, key)

    # ---- 对比：水深锚点 ΔE（我们 vs 参考）
    pairs = [
        ("m6_composite", "m6_composite_t345"),
        ("m6_composite", "m6_composite_t390"),
        ("m3_noise", "m3_noise_t140"),
        ("m1_sheet", "m1_sheet_t45"),
        ("m2_scroll", "m2_scroll_t95"),
        ("m7_height", "m7_height_t412"),
        ("m8_shallow", "m8_shallow_t480"),
    ]
    for ok, rk in pairs:
        if ok in res["ours"] and rk in res["ref"]:
            o = res["ours"][ok]["water"]
            r = res["ref"][rk]["water"]
            d = {}
            for a in ("deep", "mid", "shallow"):
                d[f"dE_{a}"] = round(ciede2000(o[a]["lab"], r[a]["lab"]), 1)
            d["dE_L_median"] = round(abs(o["L_median"] - r["L_median"]), 1)
            d["dE_sat"] = round(o["sat_mean"] - r["sat_mean"], 3)
            d["ours_deep_hex"] = o["deep"]["hex"]
            d["ref_deep_hex"] = r["deep"]["hex"]
            d["ours_mid_hex"] = o["mid"]["hex"]
            d["ref_mid_hex"] = r["mid"]["hex"]
            d["ours_shallow_hex"] = o["shallow"]["hex"]
            d["ref_shallow_hex"] = r["shallow"]["hex"]
            d["ours_L_median"] = o["L_median"]
            d["ref_L_median"] = r["L_median"]
            d["ours_L_p10_p90_range"] = o["L_range_p10_p90"]
            d["ref_L_p10_p90_range"] = r["L_range_p10_p90"]
            d["ours_foam_share"] = o["foam_or_white_share"]
            d["ref_foam_share"] = r["foam_or_white_share"]
            d["ours_lap_rms"] = res["ours"][ok]["water_detail"]["laplacian_rms_L"]
            d["ref_lap_rms"] = res["ref"][rk]["water_detail"]["laplacian_rms_L"]
            res["comparisons"][f"{ok}_vs_{rk}"] = d

    # 06 综合：截图 06 的「水深分段」vs 参考全局锚点
    if "m6_composite" in res["ours"] and res["ref"]:
        for rk in ("m6_composite_t345", "m6_composite_t390"):
            if rk in res["ref"]:
                r = res["ref"][rk]["water"]
                b = res["ours"]["m6_composite"]["bands"]
                res["comparisons"][f"m6_bands_vs_{rk}"] = {
                    "ours_shallow_hex": b.get("shallow", {}).get("hex"),
                    "ref_shallow_hex": r["shallow"]["hex"],
                    "dE_shallow": round(ciede2000(b["shallow"]["lab"], r["shallow"]["lab"]), 1) if "shallow" in b else None,
                    "ours_mid_hex": b.get("mid", {}).get("hex"),
                    "ref_mid_hex": r["mid"]["hex"],
                    "dE_mid": round(ciede2000(b["mid"]["lab"], r["mid"]["lab"]), 1) if "mid" in b else None,
                    "ours_deep_hex": b.get("deep", {}).get("hex"),
                    "ref_deep_hex": r["deep"]["hex"],
                    "dE_deep": round(ciede2000(b["deep"]["lab"], r["deep"]["lab"]), 1) if "deep" in b else None,
                }

    # ---- 跨模式一致性：8 个模式的水体 L*/饱和度/色相 的离散度
    for name, src in (("ours", res["ours"]), ("ref", res["ref"])):
        keys = [k for k in src if k.startswith(("m1_", "m2_", "m3_", "m4_", "m6_", "m7_", "m8_")) and "t390" not in k]
        if name == "ref":
            keys = [k for k in keys if "t170" not in k]  # t170 是章节叠层演示帧（压暗背景+黄线），非水面原生观感
        if len(keys) >= 4:
            Lm = [src[k]["water"]["L_median"] for k in keys]
            Sa = [src[k]["water"]["sat_mean"] for k in keys]
            Hu = [src[k]["water"]["hue_median_deg"] for k in keys]
            res["cross_mode"][name] = {
                "modes": keys,
                "L_median_each": Lm,
                "L_median_std": round(float(np.std(Lm)), 2),
                "L_median_range": [round(float(min(Lm)), 1), round(float(max(Lm)), 1)],
                "sat_mean_each": Sa,
                "sat_std": round(float(np.std(Sa)), 3),
                "hue_median_each": Hu,
                "hue_std": round(float(np.std(Hu)), 2),
            }

    # ---- 构图/场景占比
    for k in ("m6_composite", "m3_noise"):
        if k in res["ours"]:
            res["composition"][f"ours_{k}"] = dict(res["ours"][k]["scene"], water_detail=res["ours"][k]["water_detail"],
                                                   water_unique_colors=res["ours"][k]["water_unique_colors_5bit"])
    for k in ("open_t10", "final_t540", "m6_composite_t345", "m3_noise_t140"):
        if k in res["ref"]:
            res["composition"][f"ref_{k}"] = dict(res["ref"][k]["scene"], water_detail=res["ref"][k]["water_detail"],
                                                  water_unique_colors=res["ref"][k]["water_unique_colors_5bit"])

    # ---- 动画：我们的 mp4 抽帧窗口 vs 参考窗口
    if args.ours_anim_dir and os.path.isdir(args.ours_anim_dir):
        ours_files = sorted(glob.glob(os.path.join(args.ours_anim_dir, "f_*.png")))
        windows = {
            "m1_sheet": (0.15, 0.95), "m2_scroll": (1.50, 2.30), "m3_noise": (2.85, 3.65),
            "m4_ribbon": (4.20, 5.00), "m5_flow": (5.55, 6.35), "m6_composite": (6.78, 7.30),
            "m7_height": (8.80, 9.55), "m8_shallow": (9.80, 11.60),
        }
        for key, (t0, t1) in windows.items():
            i0, i1 = int(round(t0 * 30)), min(len(ours_files), int(round(t1 * 30)))
            sel = ours_files[i0:i1]
            if len(sel) < 15:
                continue
            r = analyze_anim_window(sel, _ours_anim_mask)
            r["window_s"] = [t0, t1]
            res["animation"][f"ours_{key}"] = r
    if args.ref_anim_dir and os.path.isdir(args.ref_anim_dir):
        ref_windows = {"01_t65": "01", "01b_t70": "01b", "02_t95": "02", "03_t140": "03", "06_t340": "06", "07_t411": "07", "08_t484": "08"}
        for key, sub in ref_windows.items():
            files = sorted(glob.glob(os.path.join(args.ref_anim_dir, sub, "f_*.png")))[:24]
            if len(files) < 15:
                continue
            res["animation"][f"ref_{key}"] = analyze_anim_window(files, _ref_anim_mask)

    # ---- UI：覆盖率 + 文字对比度（用 hud.gd 第二轮的新颜色/尺寸）
    # 面板 bg (0.025,0.095,0.11,α=0.84) 叠加在草地上（用 06 截图草地中位色近似）
    lawn = np.array([0.30, 0.45, 0.24])
    panel_bg = 0.84 * np.array([0.025, 0.095, 0.11]) + 0.16 * lawn
    btn_bg = 0.88 * np.array([0.06, 0.16, 0.18]) + 0.12 * lawn
    # 提示条：13px 浅色文字 @ (0.020,0.055,0.070) α0.55 暗底条，叠加在草地上
    hint_bar_bg = 0.55 * np.array([0.020, 0.055, 0.070]) + 0.45 * lawn
    chapter_bg = 0.86 * np.array([0.020, 0.070, 0.085]) + 0.14 * lawn
    res["ui"] = {
        "hud_rect_area_share": round(float(UI_TOTAL), 4),
        "hud_rects_px": UI_RECTS,
        "hud_rects_detail": {
            "title_card": round((394 - 14) * (86 - 10) / (1280 * 720), 4),
            "right_collapsed": round((1266 - 986) * (44 - 8) / (1280 * 720), 4),
            "hint_bar": round((980 - 300) * (670 - 648) / (1280 * 720), 4),
            "chapter_bar": round(1280 * 42 / (1280 * 720), 4),
        },
        "font_sizes_px": {"button": 12, "mode_button": 14, "hint": 13, "panel_default": 13, "title": 26},
        "contrast": {
            "hint_text_over_bar_bg": round(wcag_contrast([0.95, 0.99, 0.97], hint_bar_bg), 2),
            "hint_text_over_lawn": round(wcag_contrast([0.95, 0.99, 0.97], hint_bar_bg), 2),
            "chapter_text_over_chapter_bg": round(wcag_contrast([0.86, 0.95, 0.93], chapter_bg), 2),
            "panel_text_over_panel_bg": round(wcag_contrast([0.86, 0.94, 0.92], panel_bg), 2),
            "button_text_over_btn_bg": round(wcag_contrast([0.88, 0.96, 0.94], btn_bg), 2),
            "level_up_text_over_panel_bg": round(wcag_contrast([0.98, 0.90, 0.62], panel_bg), 2),
        },
        "ref_ui": {
            "bottom_chapter_bar_height_px": 48,
            "top_left_chapter_label_px": 34,
            "note": "参考视频只有章节条+左上章节名+右上功能名（外加上/下字幕是视频字幕，非游戏 UI）",
        },
    }

    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(res, f, ensure_ascii=False, indent=2)
    print("METRICS_OK", args.out)


_OURS_MASK_CACHE = None


def _ours_anim_mask(rgb):
    global _OURS_MASK_CACHE
    if _OURS_MASK_CACHE is None:
        band, depth01, ui, rock = build_ours_masks()
        _OURS_MASK_CACHE = (band & (~ui) & (~rock))
    base = _OURS_MASK_CACHE
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return base & (b > r + 8 / 255.0)


def _ref_anim_mask(rgb):
    return build_ref_mask(rgb)


if __name__ == "__main__":
    main()
