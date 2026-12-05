#!/usr/bin/env python3
"""美术终审量化脚本（T-20261205-004）。

只读截图，不改工程；用于复现报告里的 L*/饱和度/近黑占比/局部对比/色板。
用法：
  python3 measure_scene.py shots/07_clean_stones.png
  python3 measure_scene.py ../../threejs-lighting-layers/shots/07_clean_stones.png
  python3 measure_scene.py --ref /tmp/ref_lighting_layers/key_74.jpg \
      --ref-crop 480,95,960,440 --json /tmp/ref.json
可选 ROI：--far x0,y0,x1,y1 --near x0,y0,x1,y1（像素坐标，输出远/近边缘能量比）。

依赖：Pillow + NumPy（仓库验收环境已有）。参考帧只用于本地研究，不随项目分发。
"""
import argparse
import json

import numpy as np
from PIL import Image


def load_rgb(path, crop=None):
    im = Image.open(path).convert("RGB")
    if crop:
        im = im.crop(crop)
    return np.asarray(im, dtype=np.float32) / 255.0


def lstar(rgb):
    lin = np.where(rgb <= 0.04045, rgb / 12.92, ((rgb + 0.055) / 1.055) ** 2.4)
    m = np.array(
        [
            [0.4124564, 0.3575761, 0.1804375],
            [0.2126729, 0.7151522, 0.0721750],
            [0.0193339, 0.1191920, 0.9503041],
        ],
        dtype=np.float32,
    )
    xyz = lin.reshape(-1, 3) @ m.T
    xyz /= np.array([0.95047, 1.0, 1.08883], dtype=np.float32)
    f = np.where(xyz > 0.008856, np.cbrt(xyz), (903.3 * xyz + 16) / 116)
    return (116 * f[:, 1] - 16).reshape(rgb.shape[:2])


def hsv_sat(rgb):
    mx = rgb.max(axis=2)
    mn = rgb.min(axis=2)
    return np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)


def edge_energy(gray):
    gx = np.abs(np.diff(gray, axis=1)).mean()
    gy = np.abs(np.diff(gray, axis=0)).mean()
    return float((gx + gy) / 2)


def laplacian_contrast(gray):
    g = gray.astype(np.float32)
    lap = np.abs(
        4 * g[1:-1, 1:-1]
        - g[:-2, 1:-1]
        - g[2:, 1:-1]
        - g[1:-1, :-2]
        - g[1:-1, 2:]
    )
    return float(lap.mean())


def kmeans_palette(rgb, k=8, iters=16, seed=0):
    x = rgb.reshape(-1, 3)
    rng = np.random.RandomState(seed)
    if x.shape[0] > 60000:
        x = x[rng.choice(x.shape[0], 60000, replace=False)]
    c = x[rng.choice(x.shape[0], k, replace=False)].copy()
    for _ in range(iters):
        d = ((x[:, None, :] - c[None, :, :]) ** 2).sum(axis=2)
        lab = d.argmin(axis=1)
        for j in range(k):
            m = lab == j
            if m.any():
                c[j] = x[m].mean(axis=0)
    d = ((x[:, None, :] - c[None, :, :]) ** 2).sum(axis=2)
    lab = d.argmin(axis=1)
    share = np.bincount(lab, minlength=k) / len(lab)
    order = np.argsort(share)[::-1]
    return [
        {"hex": "#%02x%02x%02x" % tuple(c[j].astype(int)), "share": round(float(share[j] * 100), 1)}
        for j in order
    ]


def parse_box(text):
    x0, y0, x1, y1 = [int(v) for v in text.split(",")]
    return (x0, y0, x1, y1)


def measure(path, crop=None, far=None, near=None):
    rgb = load_rgb(path, crop)
    l = lstar(rgb)
    s = hsv_sat(rgb)
    out = {
        "file": path,
        "crop_xyxy": list(crop) if crop else None,
        "size": [int(rgb.shape[1]), int(rgb.shape[0])],
        "L": {
            "p5": round(float(np.percentile(l, 5)), 1),
            "p50": round(float(np.percentile(l, 50)), 1),
            "p95": round(float(np.percentile(l, 95)), 1),
            "std": round(float(l.std()), 1),
            "below10_pct": round(float((l < 10).mean() * 100), 1),
            "above90_pct": round(float((l > 90).mean() * 100), 1),
        },
        "sat": {
            "p50": round(float(np.percentile(s, 50)), 3),
            "p95": round(float(np.percentile(s, 95)), 3),
            "s_gt_055_pct": round(float((s > 0.55).mean() * 100), 1),
            "s_gt_070_pct": round(float((s > 0.70).mean() * 100), 1),
        },
        "edge_energy": round(edge_energy(l), 2),
        "laplacian": round(laplacian_contrast(l), 2),
        "palette_k8": kmeans_palette(rgb),
    }
    if far and near:
        fy0, fx0, fy1, fx1 = far[1], far[0], far[3], far[2]
        ny0, nx0, ny1, nx1 = near[1], near[0], near[3], near[2]
        fe = edge_energy(l[fy0:fy1, fx0:fx1])
        ne = edge_energy(l[ny0:ny1, nx0:nx1])
        out["far_near"] = {
            "far_box": list(far),
            "near_box": list(near),
            "far_edge": round(fe, 2),
            "near_edge": round(ne, 2),
            "ratio": round(fe / max(ne, 1e-6), 2),
        }
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("shot", nargs="?", help="截图路径")
    ap.add_argument("--ref", help="参考帧路径（只用本地 /tmp）")
    ap.add_argument("--ref-crop", help="参考帧裁剪 x0,y0,x1,y1")
    ap.add_argument("--crop", help="截图裁剪 x0,y0,x1,y1")
    ap.add_argument("--far", help="远景 ROI x0,y0,x1,y1")
    ap.add_argument("--near", help="近景 ROI x0,y0,x1,y1")
    ap.add_argument("--json", help="写出 JSON 路径")
    args = ap.parse_args()
    rows = []
    if args.shot:
        rows.append(measure(
            args.shot,
            parse_box(args.crop) if args.crop else None,
            parse_box(args.far) if args.far else None,
            parse_box(args.near) if args.near else None,
        ))
    if args.ref:
        rows.append(measure(args.ref, parse_box(args.ref_crop) if args.ref_crop else None))
    text = json.dumps(rows, ensure_ascii=False, indent=2)
    print(text)
    if args.json:
        with open(args.json, "w") as f:
            f.write(text)


if __name__ == "__main__":
    main()
