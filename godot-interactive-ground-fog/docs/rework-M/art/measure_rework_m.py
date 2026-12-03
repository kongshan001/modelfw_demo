#!/usr/bin/env python3
"""T-20261203-004 M 档「场景/遮挡」美术测量。

输入：docs/rework-M/art/{before,after}/*.png（1280×720，真实 GPU，HUD 关闭）
      docs/rework-M/art/perf_{before,after}.json（draw calls / primitives / FPS）
输出：measurements.json + 打印关键数字。

口径与 T-006/T-20261203-001 一致：sRGB→CIELAB(D65) L*；σ8 局部对比；±5 L* 集中度；
25% 缩略图（320×180）σ8；地面掩膜用于 scene-only 俯视。
"""
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent
SETS = {"before": ROOT / "before", "after": ROOT / "after"}
COMPOSITED = ("01_34_hero", "02_topdown_default", "03_topdown_content", "04_34_props")
SCENE = ("05_scene_34", "06_scene_topdown")


def srgb_to_lstar(rgb):
    c = np.clip(rgb, 0, 1)
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    y = 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]
    return np.where(y > 0.008856, 116 * np.cbrt(y) - 16, 903.3 * y)


def load_rgb(path):
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.float32) / 255.0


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
        "p50": float(np.percentile(v, 50)),
        "p95": float(np.percentile(v, 95)),
        "span_p95_p5": float(np.percentile(v, 95) - np.percentile(v, 5)),
        "flat_pm5": float(np.mean(np.abs(v - np.median(v)) <= 5.0)),
    }


def local_contrast(L, sigma=8):
    return float(np.std(L - gaussian_blur_np(L.astype(np.float32), sigma)))


def chroma(rgb):
    mx = rgb.max(axis=-1)
    mn = rgb.min(axis=-1)
    return mx - mn


def ground_mask(rgb, L):
    m = (chroma(rgb) < 0.16) & (L > 8.0) & (L < 92.0)
    h, w = L.shape
    edge = np.zeros_like(m)
    edge[30:h - 30, 120:w - 120] = True
    return m & edge


def thumb_lstar(path, size=(320, 180)):
    im = Image.open(path).convert("RGB").resize(size, Image.BILINEAR)
    return srgb_to_lstar(np.asarray(im, dtype=np.float32) / 255.0)


def main():
    out = {"sets": {}, "perf": {}}
    for name, folder in SETS.items():
        st = {}
        for shot in COMPOSITED:
            p = folder / f"{shot}.png"
            if not p.exists():
                continue
            L = srgb_to_lstar(load_rgb(p))
            st[shot] = {
                "frame": lstar_stats(L),
                "frame_local_contrast_s8": local_contrast(L),
                "thumb25_local_contrast_s8": local_contrast(thumb_lstar(p)),
            }
        for shot in SCENE:
            p = folder / f"{shot}.png"
            if not p.exists():
                continue
            rgb = load_rgb(p)
            L = srgb_to_lstar(rgb)
            m = ground_mask(rgb, L)
            if shot.startswith("05"):
                m[:200, :] = False
            st[shot] = {
                "ground": lstar_stats(L, m),
                "frame_local_contrast_s8": local_contrast(L),
                "thumb25_local_contrast_s8": local_contrast(thumb_lstar(p)),
            }
        out["sets"][name] = st
    for name in SETS:
        p = ROOT / f"perf_{name}.json"
        if p.exists():
            d = json.loads(p.read_text())
            out["perf"][name] = {
                "composited": {k: d["composited"][k] for k in
                               ("avg_fps", "avg_ms", "p95_ms", "dc_avg", "dc_max", "prims_avg", "objects_avg")},
                "scene_only": {k: d["scene_only"][k] for k in
                               ("avg_fps", "avg_ms", "p95_ms", "dc_avg", "dc_max", "prims_avg")},
                "world_stats": d.get("world_stats", {}),
            }
    (ROOT / "measurements.json").write_text(json.dumps(out, indent=2, ensure_ascii=False))
    print(json.dumps(out, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
