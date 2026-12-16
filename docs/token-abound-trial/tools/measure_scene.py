#!/usr/bin/env python3
"""T-20261216-006 量测工具：主体颜色 mask bbox、平均 L*、主色 ΔE2000。

用法:
  python3 tools/measure_scene.py palette --ref reference/ref_1280x720.png
  python3 tools/measure_scene.py compare --ref reference/ref_1280x720.png --render renders/v1_1280x720.png
"""
import argparse
import json
import sys

import numpy as np
from PIL import Image

# ---- 颜色科学（sRGB D65 → CIELAB → CIEDE2000）----

def srgb_to_linear(c):
    c = np.asarray(c, dtype=np.float64) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

def rgb_to_lab(rgb):
    rgb = np.asarray(rgb, dtype=np.float64)
    lin = srgb_to_linear(rgb)
    M = np.array([
        [0.4124564, 0.3575761, 0.1804375],
        [0.2126729, 0.7151522, 0.0721750],
        [0.0193339, 0.1191920, 0.9503041],
    ])
    xyz = lin @ M.T
    white = np.array([0.95047, 1.0, 1.08883])
    t = xyz / white
    eps = 216.0 / 24389.0
    kappa = 24389.0 / 27.0
    f = np.where(t > eps, np.cbrt(t), (kappa * t + 16.0) / 116.0)
    L = 116.0 * f[..., 1] - 16.0
    a = 500.0 * (f[..., 0] - f[..., 1])
    b = 200.0 * (f[..., 1] - f[..., 2])
    return np.stack([L, a, b], axis=-1)

def delta_e_2000(lab1, lab2):
    L1, a1, b1 = [float(x) for x in lab1]
    L2, a2, b2 = [float(x) for x in lab2]
    C1 = np.hypot(a1, b1)
    C2 = np.hypot(a2, b2)
    Cm = (C1 + C2) / 2.0
    G = 0.5 * (1.0 - np.sqrt(Cm ** 7 / (Cm ** 7 + 25.0 ** 7))) if Cm > 0 else 0.0
    a1p, a2p = (1 + G) * a1, (1 + G) * a2
    C1p, C2p = np.hypot(a1p, b1), np.hypot(a2p, b2)
    h1p = np.degrees(np.arctan2(b1, a1p)) % 360.0 if C1p > 1e-12 else 0.0
    h2p = np.degrees(np.arctan2(b2, a2p)) % 360.0 if C2p > 1e-12 else 0.0
    dLp = L2 - L1
    dCp = C2p - C1p
    if C1p * C2p == 0:
        dhp = 0.0
    elif abs(h2p - h1p) <= 180.0:
        dhp = h2p - h1p
    elif h2p - h1p > 180.0:
        dhp = h2p - h1p - 360.0
    else:
        dhp = h2p - h1p + 360.0
    dHp = 2.0 * np.sqrt(C1p * C2p) * np.sin(np.radians(dhp / 2.0))
    Lmp = (L1 + L2) / 2.0
    Cmp = (C1p + C2p) / 2.0
    if C1p * C2p == 0:
        hmp = h1p + h2p
    elif abs(h1p - h2p) <= 180.0:
        hmp = (h1p + h2p) / 2.0
    elif h1p + h2p < 360.0:
        hmp = (h1p + h2p + 360.0) / 2.0
    else:
        hmp = (h1p + h2p - 360.0) / 2.0
    T = (1 - 0.17 * np.cos(np.radians(hmp - 30)) + 0.24 * np.cos(np.radians(2 * hmp))
         + 0.32 * np.cos(np.radians(3 * hmp + 6)) - 0.20 * np.cos(np.radians(4 * hmp - 63)))
    dtheta = 30.0 * np.exp(-((hmp - 275.0) / 25.0) ** 2)
    Rc = 2.0 * np.sqrt(Cmp ** 7 / (Cmp ** 7 + 25.0 ** 7)) if Cmp > 0 else 0.0
    Sl = 1.0 + (0.015 * (Lmp - 50) ** 2) / np.sqrt(20.0 + (Lmp - 50) ** 2)
    Sc = 1.0 + 0.045 * Cmp
    Sh = 1.0 + 0.015 * Cmp * T
    Rt = -np.sin(np.radians(2 * dtheta)) * Rc
    return float(np.sqrt((dLp / Sl) ** 2 + (dCp / Sc) ** 2 + (dHp / Sh) ** 2
                         + Rt * (dCp / Sc) * (dHp / Sh)))

# ---- 量测口径 ----

# 主体 = 风车奶油色塔身；ROI 与颜色规则对参考帧/渲染帧使用同一套（见 shot-breakdown.md §2.1）
SUBJECT_ROI = (0.18, 0.407, 0.15, 0.86)  # x0,x1,y0,y1 (fractions)

def load_rgb(path):
    im = Image.open(path).convert("RGB")
    return np.asarray(im, dtype=np.int32)

def subject_mask(img):
    H, W, _ = img.shape
    R, G, B = img[:, :, 0], img[:, :, 1], img[:, :, 2]
    m = ((R > 170) & (G > 145) & (B < 190) & ((G - B) > 20) & ((R - G) < 40) & ((R - G) > 0))
    roi = np.zeros((H, W), dtype=bool)
    roi[int(SUBJECT_ROI[2] * H):int(SUBJECT_ROI[3] * H), int(SUBJECT_ROI[0] * W):int(SUBJECT_ROI[1] * W)] = True
    return m & roi

def bbox_stats(mask, shape):
    H, W = shape[:2]
    ys, xs = np.where(mask)
    if len(xs) == 0:
        return None
    return {
        "x0_pct": round(100.0 * xs.min() / W, 2),
        "x1_pct": round(100.0 * (xs.max() + 1) / W, 2),
        "y0_pct": round(100.0 * ys.min() / H, 2),
        "y1_pct": round(100.0 * (ys.max() + 1) / H, 2),
        "w_pct": round(100.0 * (xs.max() - xs.min() + 1) / W, 2),
        "h_pct": round(100.0 * (ys.max() - ys.min() + 1) / H, 2),
        "area_pct": round(100.0 * mask.sum() / (W * H), 3),
        "n_px": int(mask.sum()),
        "_rect": (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1),
    }

def bbox_iou(a, b):
    ax0, ay0, ax1, ay1 = a["_rect"]
    bx0, by0, bx1, by1 = b["_rect"]
    ix0, iy0 = max(ax0, bx0), max(ay0, by0)
    ix1, iy1 = min(ax1, bx1), min(ay1, by1)
    iw, ih = max(0, ix1 - ix0), max(0, iy1 - iy0)
    inter = iw * ih
    ua = (ax1 - ax0) * (ay1 - ay0) + (bx1 - bx0) * (by1 - by0) - inter
    return round(inter / ua, 3) if ua else 0.0

def dominant_color(img, y0_frac=0.0, y1_frac=1.0):
    """4-bit/通道量化直方图的最高 bin；返回该 bin 像素的平均 RGB 与占比。"""
    H, W, _ = img.shape
    sub = img[int(y0_frac * H):int(y1_frac * H), :, :]
    q = sub // 16
    flat = q.reshape(-1, 3)
    vals, counts = np.unique(flat, axis=0, return_counts=True)
    i = int(np.argmax(counts))
    mask = np.all(flat == vals[i], axis=1)
    sel = sub.reshape(-1, 3)[mask]
    mean_rgb = sel.mean(axis=0)
    return {
        "rgb": [round(float(x), 1) for x in mean_rgb],
        "hex": "#%02x%02x%02x" % tuple(int(round(x)) for x in mean_rgb),
        "share_pct": round(100.0 * float(counts[i]) / len(flat), 2),
    }

def subject_mean_lab(img, mask):
    sel = img[mask]
    mean_rgb = sel.mean(axis=0)
    lab = rgb_to_lab(mean_rgb)
    return mean_rgb, lab

def analyze(path):
    img = load_rgb(path)
    mask = subject_mask(img)
    bb = bbox_stats(mask, img.shape)
    out = {"path": path, "size": [int(img.shape[1]), int(img.shape[0])]}
    if bb is None:
        out["subject"] = None
    else:
        mean_rgb, lab = subject_mean_lab(img, mask)
        out["subject"] = {
            **{k: v for k, v in bb.items() if k != "_rect"},
            "mean_rgb": [round(float(x), 1) for x in mean_rgb],
            "mean_lab": [round(float(x), 2) for x in lab],
            "_rect": bb["_rect"],
        }
    out["dominant_overall"] = dominant_color(img, 0.0, 1.0)
    out["dominant_lower"] = dominant_color(img, 0.521, 1.0)
    out["mean_lstar_overall"] = round(float(rgb_to_lab(img.reshape(-1, 3)).mean(axis=0)[0]), 2)
    out["mean_rgb_overall"] = [round(float(x), 1) for x in img.reshape(-1, 3).mean(axis=0)]
    return out

def compare(ref_path, render_path):
    r = analyze(ref_path)
    n = analyze(render_path)
    res = {"ref": {k: v for k, v in r.items() if k != "subject"}, "render": {k: v for k, v in n.items() if k != "subject"}}
    thr = {"bbox_rel_err_pct": 15.0, "subject_mean_lstar_diff": 10.0, "dominant_delta_e2000": 15.0}
    if r["subject"] is None or n["subject"] is None:
        res["subject"] = {"error": "subject mask empty", "ref_mask_px": None if r["subject"] is None else r["subject"]["n_px"],
                          "render_mask_px": None if n["subject"] is None else n["subject"]["n_px"]}
        res["thresholds"] = thr
        res["pass"] = False
        return res
    rs, ns = r["subject"], n["subject"]
    w_err = abs(ns["w_pct"] - rs["w_pct"]) / rs["w_pct"] * 100.0
    h_err = abs(ns["h_pct"] - rs["h_pct"]) / rs["h_pct"] * 100.0
    cx_ref = (rs["x0_pct"] + rs["x1_pct"]) / 2.0
    cx_ren = (ns["x0_pct"] + ns["x1_pct"]) / 2.0
    cy_ref = (rs["y0_pct"] + rs["y1_pct"]) / 2.0
    cy_ren = (ns["y0_pct"] + ns["y1_pct"]) / 2.0
    lstar_diff = abs(ns["mean_lab"][0] - rs["mean_lab"][0])
    de_overall = delta_e_2000(rgb_to_lab(r["dominant_overall"]["rgb"]), rgb_to_lab(n["dominant_overall"]["rgb"]))
    de_lower = delta_e_2000(rgb_to_lab(r["dominant_lower"]["rgb"]), rgb_to_lab(n["dominant_lower"]["rgb"]))
    de_subject = delta_e_2000(rgb_to_lab(rs["mean_rgb"]), rgb_to_lab(ns["mean_rgb"]))
    res["subject"] = {
        "ref": {k: v for k, v in rs.items() if k != "_rect"},
        "render": {k: v for k, v in ns.items() if k != "_rect"},
        "bbox_w_rel_err_pct": round(w_err, 2),
        "bbox_h_rel_err_pct": round(h_err, 2),
        "bbox_center_offset_pct_pts": [round(cx_ren - cx_ref, 2), round(cy_ren - cy_ref, 2)],
        "bbox_iou": bbox_iou(rs, ns),
        "mean_lstar_diff": round(lstar_diff, 2),
        "subject_delta_e2000": round(de_subject, 2),
    }
    res["dominant_delta_e2000_overall"] = round(de_overall, 2)
    res["dominant_delta_e2000_lower"] = round(de_lower, 2)
    res["thresholds"] = thr
    res["checks"] = {
        "bbox_w_err_le_15pct": bool(w_err <= thr["bbox_rel_err_pct"]),
        "bbox_h_err_le_15pct": bool(h_err <= thr["bbox_rel_err_pct"]),
        "mean_lstar_diff_le_10": bool(lstar_diff <= thr["subject_mean_lstar_diff"]),
        "dominant_de2000_overall_le_15": bool(de_overall <= thr["dominant_delta_e2000"]),
        "dominant_de2000_lower_le_15": bool(de_lower <= thr["dominant_delta_e2000"]),
    }
    res["pass"] = all(res["checks"].values())
    return res

PALETTE_REGIONS = {
    "sky": (300, 20, 900, 80),
    "ground_mid": (700, 420, 1000, 500),
    "ground_low": (50, 620, 200, 700),
    "path": (640, 600, 720, 680),
    "tower_mid": (350, 300, 430, 450),
    "roof_dark": (360, 160, 420, 220),
    "tree_canopy": (900, 250, 1000, 350),
    "bush_leaf": (760, 470, 830, 520),
    "rock": (110, 520, 180, 570),
}

def palette(path):
    img = load_rgb(path)
    out = {}
    for name, (x0, y0, x1, y1) in PALETTE_REGIONS.items():
        reg = img[y0:y1, x0:x1].reshape(-1, 3)
        med = np.median(reg, axis=0)
        lab = rgb_to_lab(med)
        out[name] = {
            "rgb": [int(x) for x in med],
            "hex": "#%02x%02x%02x" % tuple(int(x) for x in med),
            "Lstar": round(float(lab[0]), 1),
        }
    return out

def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    p1 = sub.add_parser("palette")
    p1.add_argument("--ref", required=True)
    p2 = sub.add_parser("compare")
    p2.add_argument("--ref", required=True)
    p2.add_argument("--render", required=True)
    p2.add_argument("--out", default=None)
    a = ap.parse_args()
    if a.cmd == "palette":
        print(json.dumps(palette(a.ref), ensure_ascii=False, indent=2))
    else:
        res = compare(a.ref, a.render)
        res["ref"]["path"] = a.ref
        res["render"]["path"] = a.render
        txt = json.dumps(res, ensure_ascii=False, indent=2)
        print(txt)
        if a.out:
            with open(a.out, "w") as f:
                f.write(txt + "\n")
        return 0 if res["pass"] else 1

if __name__ == "__main__":
    sys.exit(main())
