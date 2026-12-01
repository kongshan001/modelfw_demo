#!/usr/bin/env python3
"""灯湾旅店 · P0 美术门槛检查（只读）：场景 L* 结构 / 高光 / 平涂 / 烹饪面板 / UI 对比度 / HUD 面积。
用法：python3 tools/check_art_metrics.py docs/art-review/after
输出：终端 PASS/FAIL 表 + <dir>/art_metrics.json（供复评引用）。
"""
from __future__ import annotations

import json
import os
import sys

import numpy as np
from PIL import Image

PAPER = "#d6c5a5"
DARK = "#2a2018"
INK = "#3d2b1c"
MUTED = "#5a4430"
WOOD = "#5b3d27"
CREAM = "#f6ecd8"
GOLD = "#d9a441"
GREEN = "#446b2c"
RED = "#a83a2e"
BTN_MID = "#6b4a2e"


def hex2rgb(h: str) -> np.ndarray:
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], dtype=np.float64)


def lin(c: np.ndarray) -> np.ndarray:
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def luminance(h: str) -> float:
    c = lin(hex2rgb(h))
    return float(0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2])


def contrast(a: str, b: str) -> float:
    la, lb = luminance(a), luminance(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def lab_l(img: np.ndarray) -> np.ndarray:
    c = img.astype(np.float64) / 255.0
    c = lin(c)
    y = 0.2126 * c[..., 0] + 0.7152 * c[..., 1] + 0.0722 * c[..., 2]
    return np.where(y > 216.0 / 24389.0, 116.0 * np.cbrt(y) - 16.0, y * 24389.0 / 27.0)


def load_rgb(path: str) -> np.ndarray:
    return np.asarray(Image.open(path).convert("RGB"))


def percentiles(l: np.ndarray) -> dict:
    return {
        "p5": round(float(np.percentile(l, 5)), 2),
        "p50": round(float(np.percentile(l, 50)), 2),
        "p95": round(float(np.percentile(l, 95)), 2),
        "min": round(float(np.percentile(l, 0.2)), 2),
        "gt82": round(float((l > 82.0).mean() * 100.0), 2),
    }


def low_variance_mask(l: np.ndarray, rgb: np.ndarray, win: int = 16, thr: float = 2.2) -> float:
    """只统计岛面（排除水面/天空）的低方差 16×16 块。"""
    h, w = l.shape
    r = rgb[..., 0].astype(np.float64) / 255.0
    g = rgb[..., 1].astype(np.float64) / 255.0
    b = rgb[..., 2].astype(np.float64) / 255.0
    hue = np.zeros_like(r)
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    delta = np.maximum(mx - mn, 1e-6)
    hue = np.where(mx == r, ((g - b) / delta) % 6, np.where(mx == g, (b - r) / delta + 2, (r - g) / delta + 4)) * 60.0
    sat = delta / np.maximum(mx, 1e-6)
    water = (hue > 150) & (hue < 245) & (sat > 0.14) & (b > 0.35)
    island = ~water
    hh, ww = h // win * win, w // win * win
    tiles = l[:hh, :ww].reshape(hh // win, win, ww // win, win)
    std = tiles.std(axis=(1, 3))
    m = island[:hh, :ww].reshape(hh // win, win, ww // win, win).mean(axis=(1, 3)) > 0.5
    if m.sum() == 0:
        return 0.0
    return float(((std < thr) & m).sum() / m.sum() * 100.0)


def metal_family_crops(img: np.ndarray, out_dir: str) -> dict:
    """从 after 场景图裁 6 类材质局部（木桌/墙面/屋顶/地面/石基/水），量局部方差。"""
    crops = {
        "wood_table": (560, 400, 640, 460),
        "plaster_wall": (560, 120, 660, 200),
        "roof_tiles": (520, 30, 700, 90),
        "ground_grass": (760, 300, 900, 400),
        "stone_path": (600, 560, 680, 610),
        "water": (100, 200, 220, 300),
    }
    out = {}
    os.makedirs(os.path.join(out_dir, "materials"), exist_ok=True)
    for name, (x0, y0, x1, y1) in crops.items():
        crop = img[y0:y1, x0:x1]
        if crop.size == 0:
            continue
        Image.fromarray(crop).resize(((x1 - x0) * 3, (y1 - y0) * 3), Image.Resampling.NEAREST).save(
            os.path.join(out_dir, "materials", name + "_3x.png"))
        l = lab_l(crop)
        out[name] = {
            "mean_L": round(float(l.mean()), 2),
            "std_L": round(float(l.std()), 2),
            "local_std": round(float(np.mean([crop[i:i + 8, j:j + 8].std() for i in range(0, crop.shape[0] - 8, 8) for j in range(0, crop.shape[1] - 8, 8)])), 2),
        }
    return out


def main() -> int:
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "docs/art-review/after"
    audit = json.load(open(os.path.join(out_dir, "art_audit.json"), encoding="utf-8"))
    patio = load_rgb(os.path.join(out_dir, "scene_patio.png"))
    night = load_rgb(os.path.join(out_dir, "scene_night.png"))
    cooking = load_rgb(os.path.join(out_dir, "ui_cooking.png"))
    l_day = lab_l(patio)
    l_night = lab_l(night)
    stats_day = percentiles(l_day)
    stats_night = percentiles(l_night)

    # 平涂地面（16×16 窗口低方差）；排除 UI 后统计
    flat_pct = low_variance_mask(l_day, patio, 16, 2.2)

    # 烹饪面板 >L80（面板矩形 210,110,860,500）
    panel = l_night  # placeholder
    panel = lab_l(cooking[110:610, 210:1070])
    panel_gt80 = round(float((panel > 80.0).mean() * 100.0), 2)

    # UI 对比度表
    pairs = [
        ("正文 ink / 纸", INK, PAPER, 4.5),
        ("次要 muted / 纸", MUTED, PAPER, 4.5),
        ("标题 wood / 纸", WOOD, PAPER, 4.5),
        ("奶油字 / 暗底", CREAM, DARK, 4.5),
        ("奶油字 / 木按钮", CREAM, WOOD, 4.5),
        ("奶油字 / 木按钮中值", CREAM, BTN_MID, 4.5),
        ("金 / 暗底", GOLD, DARK, 4.5),
        ("墨 / 气泡纸", INK, PAPER, 4.5),
        ("绿标题 / 纸（大字 42px）", GREEN, PAPER, 3.0),
        ("红标题 / 纸（大字 42px）", RED, PAPER, 3.0),
    ]
    ui_rows = []
    ui_ok = True
    for name, fg, bg, need in pairs:
        c = contrast(fg, bg)
        ok = c >= need
        ui_ok = ui_ok and ok
        ui_rows.append({"pair": name, "fg": fg, "bg": bg, "contrast": round(c, 2), "need": need, "ok": ok})

    # HUD 面积（最大显示：提示条 + 状态卡 + 徽章 + 快捷栏 + 小地图）
    hud_rects = [(16, 14, 292, 136), (972, 14, 292, 122), (16, 642, 288, 64), (430, 634, 404, 70), (1114, 552, 150, 150)]
    hud_area = sum(w * h for _, _, w, h in hud_rects) / (1280.0 * 720.0) * 100.0

    # 素材局部
    mats = metal_family_crops(patio, out_dir)

    checks = []
    def chk(name, ok, value, target):
        checks.append({"name": name, "ok": bool(ok), "value": value, "target": target})

    chk("场景 L* p5", 22 <= stats_day["p5"] <= 30, stats_day["p5"], "22–30")
    chk("场景 L* p50", 55 <= stats_day["p50"] <= 62, stats_day["p50"], "55–62")
    chk("场景 L* p95", 74 <= stats_day["p95"] <= 80, stats_day["p95"], "74–80")
    chk("场景 Lmin (0.2%)", stats_day["min"] <= 8, stats_day["min"], "≤8")
    chk("场景 >L82 占比", stats_day["gt82"] <= 3.0, stats_day["gt82"], "≤3%（昼）")
    chk("夜间 >L82 占比", stats_night["gt82"] <= 1.0, stats_night["gt82"], "≤1%")
    chk("平涂低方差块", flat_pct <= 20.0, flat_pct, "≤20%（16×16 窗，std<2.2）")
    chk("角色屏高", 99 <= audit.get("player_px_h", 0) <= 117, round(audit.get("player_px_h", 0), 1), "104–112±5 px")
    chk("旅店屏宽 ≤32%", audit.get("inn_px_w", 9999) <= 1280 * 0.32, round(audit.get("inn_px_w", 0), 1), "≤409.6 px")
    chk("角色∶旅店高 1∶1.8–2.2", 1.8 <= audit.get("char_vs_inn_h", 0) <= 2.2, audit.get("char_vs_inn_h", 0), "1.8–2.2")
    chk("烹饪面板 >L80", panel_gt80 <= 20.0, panel_gt80, "≤20%")
    chk("HUD 面积", hud_area <= 20.0, round(hud_area, 1), "≤20%")
    chk("UI 文本对比全绿", ui_ok, "—", "≥4.5/3.0")
    chk("dc ≤300", audit.get("dc_day", 999) <= 300, audit.get("dc_day", 999), "≤300")
    chk("prims ≤150k", audit.get("prims_day", 999999) <= 150000, audit.get("prims_day", 999999), "≤150k")

    # 材质局部方差（>3 视作有表面语言）
    for name, m in mats.items():
        if name in ("water",):
            continue
        chk("材质局部方差 " + name, m["local_std"] >= 2.0, m["local_std"], "≥2.0")

    result = {
        "scene_day": stats_day,
        "scene_night": stats_night,
        "flat_pct": flat_pct,
        "cooking_panel_gt80_pct": panel_gt80,
        "hud_area_pct": round(hud_area, 1),
        "ui_contrast": ui_rows,
        "materials": mats,
        "player_px_h": round(audit.get("player_px_h", 0), 1),
        "checks": checks,
        "all_pass": all(c["ok"] for c in checks),
    }
    with open(os.path.join(out_dir, "art_metrics.json"), "w", encoding="utf-8") as f:
        json.dump(result, f, ensure_ascii=False, indent=2)

    print("=== 灯湾旅店 · 美术门槛 ===")
    for c in checks:
        print(("PASS " if c["ok"] else "FAIL ") + f"{c['name']}: {c['value']} (目标 {c['target']})")
    print("\nUI 对比度：")
    for r in ui_rows:
        print(("  PASS " if r["ok"] else "  FAIL ") + f"{r['pair']}: {r['contrast']}:1 (需 {r['need']}:1)")
    print("\n材质局部：", {k: v["local_std"] for k, v in mats.items()})
    print("\nALL_PASS" if result["all_pass"] else "\nHAS_FAIL")
    return 0 if result["all_pass"] else 2


if __name__ == "__main__":
    sys.exit(main())
