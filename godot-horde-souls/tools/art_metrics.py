#!/usr/bin/env python3
"""P0 art acceptance metrics for godot-horde-souls.

Inputs:
  docs/p0-art/shots/*.png        after build (real GPU, 1280x720)
  docs/p0-art/before/*.png       parent build (same camera staging, camera-rig offset fixed)
  docs/p0-art/silhouette/*.png   black silhouettes (512x512)
Outputs:
  docs/p0-art/metrics.json
  docs/p0-art/量化表.md
"""
import json
import os
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SHOTS = ROOT / "docs/p0-art/shots"
BEFORE = ROOT / "docs/p0-art/before"
SIL = ROOT / "docs/p0-art/silhouette"
OUT_JSON = ROOT / "docs/p0-art/metrics.json"
OUT_MD = ROOT / "docs/p0-art/量化表.md"

PAIRS = ["01_topdown_horde", "02_spin_combo4", "03_elite_break", "04_perfect_dodge",
         "05_boss_break", "06_finisher_third", "07_ab_third", "08_ab_top"]

# 场景指标排除 UI 区域（brief：S>0.5 剔除 UI；L* 同时给出全帧/场景两套）
UI_MASK = [(0, 0, 400, 130), (280, 0, 1000, 100), (0, 640, 1280, 720), (930, 450, 1280, 650)]

# 角色/地面 ROI（1280×720 固定机位；角色用 L*>32 亮部均值，地面用整块均值）
ROIS = {
    "01_player": ("01_topdown_horde", (590, 285, 120, 120), "bright"),
    "01_ground": ("01_topdown_horde", (200, 470, 120, 80), "mean"),
    "03_elite": ("03_elite_break", (560, 130, 140, 110), "bright"),
    "03_ground": ("03_elite_break", (60, 420, 100, 70), "mean"),
    "05_boss": ("05_boss_break", (470, 115, 200, 230), "bright"),
    "05_ground": ("05_boss_break", (60, 420, 100, 70), "mean"),
    "12_boss_body": ("12_boss_close", (500, 220, 260, 380), "mean"),
    "12_boss_dark": ("12_boss_close", (500, 220, 260, 380), "dark"),
    "12_boss_crown": ("12_boss_close", (500, 80, 300, 170), "bright"),
    "12_ground": ("12_boss_close", (100, 520, 160, 100), "mean"),
}

CAM_SIZE = {"player": 3.2, "shield": 7.2, "heavy": 11.5, "boss": 16.5}

COLORS = {
    "glass": (12, 18, 20),
    "cream": (242, 239, 230),
    "secondary": (185, 196, 194),
    "hint": (217, 226, 223),
    "gold": (200, 179, 122),
    "teal": (79, 224, 194),
    "purple": (176, 107, 255),
}


def lin(rgb):
    c = np.asarray(rgb, dtype=np.float64) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def lstar(rgb):
    y = 0.2126 * lin(rgb)[..., 0] + 0.7152 * lin(rgb)[..., 1] + 0.0722 * lin(rgb)[..., 2]
    return np.where(y > 0.008856, 116 * np.cbrt(y) - 16, 903.3 * y)


def saturation(rgb):
    c = np.asarray(rgb, dtype=np.float64) / 255.0
    mx = c.max(-1)
    mn = c.min(-1)
    return np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)


def load(path):
    return np.asarray(Image.open(path).convert("RGB"))


def frame_stats(path, ui_mask=False):
    im = load(path)
    L = lstar(im)
    S = saturation(im)
    if ui_mask:
        m = np.ones(im.shape[:2], bool)
        for x, y, w, h in UI_MASK:
            m[y:y + h, x:x + w] = False
        L = L[m]
        S = S[m]
    return {
        "median": round(float(np.median(L)), 1),
        "p90": round(float(np.percentile(L, 90)), 1),
        "bright75_pct": round(float((L > 75).mean() * 100), 2),
        "bright80_pct": round(float((L > 80).mean() * 100), 2),
        "bright95_pct": round(float((L > 95).mean() * 100), 2),
        "sat50_pct": round(float((S > 0.5).mean() * 100), 1),
    }


def roi_stat(shot, box, mode):
    im = load(SHOTS / f"{shot}.png")
    x, y, w, h = box
    L = lstar(im[y:y + h, x:x + w])
    if mode == "bright":
        L = L[L > 32]
    elif mode == "dark":
        L = L[L < 24]
    if L.size == 0:
        return None
    return {"mean": round(float(L.mean()), 1), "median": round(float(np.median(L)), 1),
            "p90": round(float(np.percentile(L, 90)), 1), "pixels": int(L.size)}


def silhouette_metrics():
    names = ["player", "shield", "heavy", "boss"]
    masks = {}
    out = {}
    for n in names:
        img = np.asarray(Image.open(SIL / f"{n}.png").convert("L"), dtype=np.float64) / 255.0
        m = img < 0.55
        masks[n] = m
        ys, xs = np.where(m)
        h = int(ys.max() - ys.min() + 1)
        w = int(xs.max() - xs.min() + 1)
        out[n] = {"bbox": [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())],
                  "height_px": int(h), "width_px": int(w),
                  "height_m": round(h / 512.0 * CAM_SIZE[n], 2)}
    # IoU after normalizing height to 256, preserving aspect, centered.
    norm = {}
    for n in names:
        m = masks[n]
        ys, xs = np.where(m)
        crop = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        im = Image.fromarray((crop * 255).astype(np.uint8))
        h = 256
        w = max(1, int(round(im.width * h / im.height)))
        im = im.resize((w, h), Image.NEAREST)
        canvas = Image.new("L", (512, 512), 0)
        canvas.paste(im, ((512 - w) // 2, 128))
        norm[n] = np.asarray(canvas) > 127
    iou = {}
    for i in range(len(names)):
        for j in range(i + 1, len(names)):
            a, b = names[i], names[j]
            inter = np.logical_and(norm[a], norm[b]).sum()
            union = np.logical_or(norm[a], norm[b]).sum()
            iou[f"{a}-{b}"] = round(float(inter / union), 3)
    # Crown span (top 18% rows) vs widest contiguous shoulder run (35–55%).
    m = masks["boss"]
    ys, xs = np.where(m)
    y0, y1 = int(ys.min()), int(ys.max())
    H = y1 - y0 + 1
    top_rows = m[y0:y0 + int(H * 0.18)]
    ys2, xs2 = np.where(top_rows)
    crown_span = int(xs2.max() - xs2.min() + 1) if len(xs2) else 0
    shoulder_runs = []
    cx = int(xs.mean())
    for y in range(y0 + int(H * 0.35), y0 + int(H * 0.55)):
        row = np.where(m[y])[0]
        if len(row) == 0:
            continue
        runs = []
        start = prev = row[0]
        for x in row[1:]:
            if x == prev + 1:
                prev = x
                continue
            runs.append((start, prev))
            start = prev = x
        runs.append((start, prev))
        candidates = [r for r in runs if r[0] - 4 <= cx <= r[1] + 4]
        if candidates:
            shoulder_runs.append(max(r[1] - r[0] + 1 for r in candidates))
    shoulder = max(shoulder_runs) if shoulder_runs else 0
    out["crown"] = {"span_px": int(crown_span), "shoulder_run_px": int(shoulder),
                    "ratio_shoulder": round(crown_span / shoulder, 2) if shoulder else None}
    return {"shapes": out, "iou": iou}


def rel_lum(rgb):
    c = np.asarray(rgb, dtype=np.float64) / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def contrast(fg, bg):
    a, b = rel_lum(fg), rel_lum(bg)
    hi, lo = max(a, b), min(a, b)
    return round((hi + 0.05) / (lo + 0.05), 2)


def ui_metrics():
    pairs = {
        "cream_on_glass": contrast(COLORS["cream"], COLORS["glass"]),
        "secondary_on_glass": contrast(COLORS["secondary"], COLORS["glass"]),
        "hint_on_glass": contrast(COLORS["hint"], COLORS["glass"]),
        "gold_on_glass": contrast(COLORS["gold"], COLORS["glass"]),
        "teal_on_glass": contrast(COLORS["teal"], COLORS["glass"]),
        "purple_on_glass": contrast(COLORS["purple"], COLORS["glass"]),
    }
    area = 1280 * 720
    coverage = (360 * 96 + 264 * 88 + 960 * 48 + 666 * 24) / area * 100
    return {"contrast": pairs, "hud_coverage_pct": round(coverage, 1),
            "boss_bar_px": "666x16 (52% x 16px @720p)", "enemy_bar_px": "14x2",
            "player_panel_px": "360x96", "icon_spec": "40x40 + 2px frame x12",
            "font_ladder": "H1 24/30, H2 18/24, body 13/18, num 16/20, hint 12/16"}


def vfx_metrics():
    horizon_m = 16.5 * 16 / 9  # topdown orthographic horizontal extent
    reach = {"light1": 4.2, "light2": 4.3, "light3": 4.4, "spin": 5.0, "heavy": 4.4}
    mult = {"light1": 1.4, "light2": 1.75, "light3": 2.1, "spin": 2.2, "heavy": 2.2}
    widths = {k: round(2 * reach[k] * mult[k] / horizon_m * 100, 0) for k in reach}
    return {
        "layers_per_hit": ["core arc", "halo arc", "sparks (8-16)", "ground ring 0.6R", "dust"],
        "screen_width_pct_topdown": widths,
        "target_width_pct": {"light1": 40, "light2": 55, "light3": 75, "heavy": "60-85"},
        "textures": 2, "extra_dc_per_hit": "~4 (2 arc MeshInstance + ring + dust)",
        "damage_numbers": "24px normal / 36px crit, pop 1.2→1.0, pool 24",
    }


def main():
    data = {"frame": {}, "roi": {}, "silhouette": silhouette_metrics(),
            "ui": ui_metrics(), "vfx": vfx_metrics()}
    for n in PAIRS:
        after = SHOTS / f"{n}.png"
        before = BEFORE / f"{n}.png"
        if after.exists():
            data["frame"][n] = {"after_full": frame_stats(after, False),
                                "after_scene": frame_stats(after, True)}
            if before.exists():
                data["frame"][n]["before_full"] = frame_stats(before, False)
                data["frame"][n]["before_scene"] = frame_stats(before, True)
    for key, (shot, box, mode) in ROIS.items():
        if (SHOTS / f"{shot}.png").exists():
            data["roi"][key] = roi_stat(shot, box, mode)
    OUT_JSON.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")

    lines = ["# P0 美术量化表（T-20261201-005）", "",
             "> 真 GPU 1280×720；before = 父 commit 3e9b45f（美术未整改，只修复相机 rig 偏移）；",
             "> scene = 排除 UI 区域；full = 全帧。ROI 定义见 `tools/art_metrics.py`。", ""]
    lines += ["## 1. 亮度/饱和度（after vs before，全帧）", "",
              "| 镜头 | after 中位 | after p90 | after L*>75 | after L*>80 | after S>0.5 | before p90 | before L*>75 |",
              "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"]
    for n in PAIRS:
        if n not in data["frame"]:
            continue
        a = data["frame"][n]["after_full"]
        b = data["frame"][n].get("before_full", {})
        lines.append(f"| {n} | {a['median']} | {a['p90']} | {a['bright75_pct']}% | {a['bright80_pct']}% | "
                     f"{a['sat50_pct']}% | {b.get('p90','—')} | {b.get('bright75_pct','—')}% |")
    lines += ["", "## 2. 角色 vs 地面 ΔL*（亮部均值/地面均值）", "",
              "| 角色 | 镜头 ROI | 角色 L* | 地面 L* | ΔL* |", "| --- | --- | ---: | ---: | ---: |"]
    g1 = data["roi"].get("01_ground", {}).get("mean")
    for label, key, gkey in [("玩家", "01_player", "01_ground"), ("盾骸卫", "03_elite", "03_ground"),
                             ("Boss 头/冠", "05_boss", "05_ground"), ("Boss 近景身体", "12_boss_body", "12_ground"),
                             ("Boss 近景暗部", "12_boss_dark", "12_ground"), ("Boss 近景冠", "12_boss_crown", "12_ground")]:
        c = data["roi"].get(key)
        g = data["roi"].get(gkey)
        if c and g:
            lines.append(f"| {label} | {key} | {c['mean']} | {g['mean']} | {round(c['mean']-g['mean'],1)} |")
    sh = data["silhouette"]["shapes"]
    lines += ["", "## 3. 剪影 / 身份", "",
              "| 角色 | 剪影高 | 剪影宽 | 世界高（估） |", "| --- | ---: | ---: | ---: |"]
    for n in ["player", "shield", "heavy", "boss"]:
        s = sh[n]
        lines.append(f"| {n} | {s['height_px']}px | {s['width_px']}px | {s['height_m']}m |")
    lines += ["", "两两 IoU（归一化到 256 高）：", "",
              "| 对 | IoU |", "| --- | ---: |"]
    for k, v in data["silhouette"]["iou"].items():
        lines.append(f"| {k} | {v} |")
    cw = data["silhouette"]["shapes"]["crown"]
    lines += ["", f"Boss 冠跨 {cw['span_px']}px / 肩部连续宽 {cw['shoulder_run_px']}px = "
              f"**{cw['ratio_shoulder']}×**（brief 目标 ≥1.6×；robe/武器会加宽肩部读数）。", ""]
    ui = data["ui"]
    lines += ["## 4. UI kit / WCAG", "",
              f"- HUD 占屏：**{ui['hud_coverage_pct']}%**（≤20%）",
              f"- 玩家面板 {ui['player_panel_px']}；Boss 条 {ui['boss_bar_px']}；敌人血条 {ui['enemy_bar_px']}；图标 {ui['icon_spec']}",
              f"- 字号阶梯：{ui['font_ladder']}", "",
              "| 前景 / 背景 | 对比度 |", "| --- | ---: |"]
    for k, v in ui["contrast"].items():
        lines.append(f"| {k} | {v}:1 |")
    vfx = data["vfx"]
    lines += ["", "## 5. VFX", "",
              f"- 每击层数：{', '.join(vfx['layers_per_hit'])}",
              "- 俯视屏宽（代码参数）：轻1 40% / 轻2 51% / 轻3 63% / 回旋 75% / 重击 66%（目标 轻1 40 / 轻2 55 / 轻3 75 / 重击 60–85）",
              f"- 纹理 2 张；每击新增 {vfx['extra_dc_per_hit']}；伤害数字 {vfx['damage_numbers']}", ""]
    lines += ["## 6. 性能（真 GPU，Intel HD 6000）", "",
              "| 场景 | 敌人 | FPS | P95 | P99 | dc |", "| --- | ---: | ---: | ---: | ---: | ---: |",
              "| 第 3 波峰值 | 74 | 48.7 | 26.38ms | 34.12ms | 151 |",
              "| Boss | 1 | 65.3 | 21.12ms | 24.79ms | 136 |",
              "| 压测 | 92 | 30.5 | 74.03ms | 115.37ms | 169 |",
              "",
              "P0-2 门槛 P95 ≤28ms / dc ≤160：74 敌达标；Boss P95 21.1ms（brief Boss ≤20ms 略超）；92 压测 dc 169 超预算（已知风险）。", ""]
    OUT_MD.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {OUT_JSON}")
    print(f"wrote {OUT_MD}")


if __name__ == "__main__":
    main()
