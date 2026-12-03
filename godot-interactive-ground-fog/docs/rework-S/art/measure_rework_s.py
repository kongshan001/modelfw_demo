#!/usr/bin/env python3
"""T-20261203-001 S 档「明度证明」美术底座测量。

输入：docs/rework-S/art/{before,after}/*.png（1280×720，真实 GPU 截图，HUD 关闭）
输出：measurements.json + 关键数字打印。

指标口径与 T-006（docs/art-review/evidence_t006/measure_t006.py）一致：
sRGB→CIELAB(D65) L*；σ8 局部对比；±5 L* 集中度；25% 缩略图（320×180）σ8。
地面掩膜：场景-only 俯视，排除高饱和物体（teal/orange 车/箱）、图像边缘墙体和 HUD。
"""
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
SETS = {"before": ROOT / "before", "after": ROOT / "after"}


def srgb_to_lstar(rgb):
    c = np.clip(rgb, 0, 1)
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    y = 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]
    return np.where(y > 0.008856, 116 * np.cbrt(y) - 16, 903.3 * y)


def load_rgb(path):
    im = Image.open(path).convert("RGB")
    return np.asarray(im, dtype=np.float32) / 255.0


def gaussian_blur_np(a, sigma):
    r = int(math.ceil(3 * sigma))
    x = np.arange(-r, r + 1, dtype=np.float32)
    k = np.exp(-0.5 * (x / sigma) ** 2)
    k /= k.sum()
    pad = np.pad(a.astype(np.float32), ((r, r), (r, r)), mode="edge")
    tmp = np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 1, pad)
    return np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 0, tmp)


def lstar_stats(L, mask=None):
    v = L[mask] if mask is not None else L.ravel()
    return {
        "p5": float(np.percentile(v, 5)),
        "p25": float(np.percentile(v, 25)),
        "p50": float(np.percentile(v, 50)),
        "p75": float(np.percentile(v, 75)),
        "p95": float(np.percentile(v, 95)),
        "span_p95_p5": float(np.percentile(v, 95) - np.percentile(v, 5)),
        "mean": float(v.mean()),
        "flat_pm5": float(np.mean(np.abs(v - np.median(v)) <= 5.0)),
    }


def local_contrast(L, sigma=8):
    blur = gaussian_blur_np(L.astype(np.float32), sigma)
    return float(np.std(L - blur))


def chroma(rgb):
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    return mx - mn


def ground_mask(rgb, L):
    # 场景-only 俯视：去掉高饱和车/箱、极暗车轮、极亮 HUD/白件边缘、图像边缘墙体。
    sat = chroma(rgb)
    m = (sat < 0.16) & (L > 8.0) & (L < 92.0)
    h, w = L.shape
    edge = np.zeros_like(m)
    edge[30:h - 30, 120:w - 120] = True
    return m & edge


def thumb_lstar(path, size=(320, 180)):
    im = Image.open(path).convert("RGB").resize(size, Image.BILINEAR)
    return srgb_to_lstar(np.asarray(im, dtype=np.float32) / 255.0)


def shadow_ring_drop(L, cx, cy, r_in, r_out, r_ref, a0=0.0, a1=2 * np.pi, samples=24):
    """以屏幕像素为单位的环形采样：阴影环 vs 远处参考环的 L* 中位数差。"""
    h, w = L.shape
    ang = np.linspace(a0, a1, samples, endpoint=False)
    drops = []
    for a in ang:
        dx, dy = math.cos(a), math.sin(a)
        vals = []
        for rad in (r_in, (r_in + r_out) * 0.5, r_out):
            x = int(round(cx + dx * rad))
            y = int(round(cy + dy * rad))
            if 0 <= x < w and 0 <= y < h:
                vals.append(L[y, x])
        xr = int(round(cx + dx * r_ref))
        yr = int(round(cy + dy * r_ref))
        if vals and 0 <= xr < w and 0 <= yr < h:
            drops.append(np.median(vals) - L[yr, xr])
    return float(np.median(drops)) if drops else float("nan")


def main():
    out = {"sets": {}}
    for name, folder in SETS.items():
        st = {}
        # 场景-only 俯视：地面明度分布（开敞区 06 / 道具+草带 08）
        for shot in ("06_scene_topdown_open", "08_scene_topdown_props"):
            p = folder / f"{shot}.png"
            if not p.exists():
                continue
            rgb = load_rgb(p)
            L = srgb_to_lstar(rgb)
            m = ground_mask(rgb, L)
            st[shot] = {
                "ground": lstar_stats(L, m),
                "ground_px": int(m.sum()),
                "frame_local_contrast_s8": local_contrast(L, 8),
                "thumb25_local_contrast_s8": local_contrast(thumb_lstar(p), 8),
            }
        # 场景-only 3/4：地面（下半幅；上部含仓库/天空）
        p = folder / "05_scene_34_open.png"
        if p.exists():
            rgb = load_rgb(p)
            L = srgb_to_lstar(rgb)
            m = ground_mask(rgb, L)
            m[:160, :] = False
            st["05_scene_34_open"] = {
                "ground": lstar_stats(L, m),
                "frame_local_contrast_s8": local_contrast(L, 8),
                "thumb25_local_contrast_s8": local_contrast(thumb_lstar(p), 8),
            }
        # 成片/预览：全画面 span、σ8、25% 缩略图、±5
        for shot in ("01_34_open", "02_topdown_open", "03_34_props",
                     "09_previewS_34_open", "10_previewS_topdown_open",
                     "11_previewS_topdown_props"):
            p = folder / f"{shot}.png"
            if not p.exists():
                continue
            L = srgb_to_lstar(load_rgb(p))
            st[shot] = {
                "frame": lstar_stats(L),
                "frame_local_contrast_s8": local_contrast(L, 8),
                "thumb25_local_contrast_s8": local_contrast(thumb_lstar(p), 8),
            }
        # 接触影：西仓库东缘长影带（06，player (0,0,8) 俯视；影带 x -19.45…-17.65，
        # 邻近参考地 x -16.8…-15.8；两块都在混凝土场坪上，避开白边线与灯柱）。
        p = folder / "06_scene_topdown_open.png"
        if p.exists():
            rgb = load_rgb(p)
            L = srgb_to_lstar(rgb)
            xs = np.linspace(-18.75, -18.35, 6)
            zs = np.linspace(-5.0, 5.0, 21)
            xr = np.linspace(-16.8, -16.2, 6)
            u = (640.0 + (xs + 0.0) * 28.6).astype(int)
            ur = (640.0 + (xr + 0.0) * 28.6).astype(int)
            v = (360.0 + (zs - 8.0) * 28.6).astype(int)
            sh = L[np.ix_(v, u)]
            rf = L[np.ix_(v, ur)]
            st["warehouse_edge_shadow_dlstar"] = float(np.median(sh) - np.median(rf))
            st["warehouse_edge_shadow_samples"] = {
                "shadow_median": float(np.median(sh)),
                "ref_median": float(np.median(rf)),
            }
        out["sets"][name] = st

    # 调色板空间：雾色 vs 地面 p50
    fog_low = float(srgb_to_lstar(np.array([[[0.682, 0.725, 0.718]]], dtype=np.float32))[0, 0])
    fog_high = float(srgb_to_lstar(np.array([[[0.737, 0.776, 0.769]]], dtype=np.float32))[0, 0])
    out["palette"] = {"fog_low_lstar": fog_low, "fog_high_lstar": fog_high}
    try:
        after_g = out["sets"]["after"]["06_scene_topdown_open"]["ground"]
        before_g = out["sets"]["before"]["06_scene_topdown_open"]["ground"]
        out["palette"]["after_ground_p50"] = after_g["p50"]
        out["palette"]["before_ground_p50"] = before_g["p50"]
        out["palette"]["fog_ground_delta_after"] = {
            "low_minus_p50": fog_low - after_g["p50"],
            "high_minus_p50": fog_high - after_g["p50"],
            "low_minus_p95": fog_low - after_g["p95"],
        }
    except KeyError:
        pass

    (ROOT / "measurements.json").write_text(json.dumps(out, indent=2, ensure_ascii=False))
    print(json.dumps(out, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
