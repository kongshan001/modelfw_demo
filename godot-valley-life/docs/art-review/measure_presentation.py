#!/usr/bin/env python3
"""河谷养成版视觉终审的量化脚本（只读截图，不改游戏）。

用法（仓库根目录）：
  python3 godot-valley-life/docs/art-review/measure_presentation.py

产物：
  godot-valley-life/docs/art-review/metrics.json
  godot-valley-life/docs/art-review/img/*.png

口径：
- L* 为 CIE L*a*b*（D65），S 为 HSV 饱和度；截图 sRGB。
- “近黑”= L*<10；“高光”= L*>90。
- 色簇 = 5 bit/通道量化后的 8 色（按占比），只说明“平/丰富”，不是越多越好。
- UI 覆盖率为面板矩形并集 / 1280×720，面板坐标来自 `scripts/main.gd` 的布局常量；
  截图可见性按实际截图标注。
- 角色 bbox 为人工标注（±6 px），用于尺寸/遮挡验收；每张的框都在证据图上画出。
"""
from __future__ import annotations

import json
import os
from dataclasses import dataclass

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.abspath(os.path.join(HERE, "..", ".."))
REPO = os.path.abspath(os.path.join(PROJECT, ".."))
SHOTS = os.path.join(PROJECT, "shots")
PROBE = os.path.join(HERE, "img", "probe")
OUT_IMG = os.path.join(HERE, "img")
LIED = os.path.join(REPO, "threejs-lighting-layers", "shots", "07_clean_stones.png")
SCENE_GODOT = os.path.join(REPO, "godot-lighting-layers", "shots", "07_clean_stones.png")
FONT = "/System/Library/Fonts/PingFang.ttc"

os.makedirs(OUT_IMG, exist_ok=True)

# ---------------------------------------------------------------- 基础度量
def load_rgb(path: str) -> np.ndarray:
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.float64)


def lab(rgb: np.ndarray):
    c = rgb / 255.0
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    r, g, b = lin[..., 0], lin[..., 1], lin[..., 2]
    x = 0.4124564 * r + 0.3575761 * g + 0.1804375 * b
    y = 0.2126729 * r + 0.7151522 * g + 0.0721750 * b
    z = 0.0193339 * r + 0.1191920 * g + 0.9503041 * b

    def f(t):
        return np.where(t > 216 / 24389, np.cbrt(t), (24389 / 27) * t / 116 + 16 / 116)

    fx, fy, fz = f(x / 0.95047), f(y), f(z / 1.08883)
    return 116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)


def hsv_s(rgb: np.ndarray) -> np.ndarray:
    mx = rgb.max(-1)
    mn = rgb.min(-1)
    return (mx - mn) / np.maximum(mx, 1e-6)


def metrics(path: str) -> dict:
    rgb = load_rgb(path)
    L, _, _ = lab(rgb)
    s = hsv_s(rgb)
    l_flat = L.ravel()
    s_flat = s.ravel()
    q = (rgb.astype(np.uint8) // 8).reshape(-1, 3)
    # 5-bit 量化色簇
    uniq, counts = np.unique(q, axis=0, return_counts=True)
    order = np.argsort(counts)[::-1][:8]
    total = q.shape[0]
    clusters = [
        {
            "hex": "#%02x%02x%02x" % tuple((uniq[i] * 8 + 4).tolist()),
            "share": round(float(counts[i]) / total, 4),
        }
        for i in order
    ]
    return {
        "file": os.path.relpath(path, REPO),
        "size": [int(rgb.shape[1]), int(rgb.shape[0])],
        "L_p5": round(float(np.percentile(l_flat, 5)), 1),
        "L_p50": round(float(np.percentile(l_flat, 50)), 1),
        "L_p95": round(float(np.percentile(l_flat, 95)), 1),
        "L_lt10": round(float((l_flat < 10).mean()), 4),
        "L_gt90": round(float((l_flat > 90).mean()), 4),
        "S_p50": round(float(np.percentile(s_flat, 50)), 3),
        "S_gt55": round(float((s_flat > 0.55).mean()), 4),
        "S_gt70": round(float((s_flat > 0.70).mean()), 4),
        "clusters": clusters,
    }


def roi_metrics(path: str, boxes: dict[str, tuple[int, int, int, int]]) -> dict:
    rgb = load_rgb(path)
    L, _, _ = lab(rgb)
    s = hsv_s(rgb)
    out = {}
    for name, (x0, y0, x1, y1) in boxes.items():
        region = rgb[y0:y1, x0:x1]
        lr = L[y0:y1, x0:x1]
        sr = s[y0:y1, x0:x1]
        out[name] = {
            "box": [x0, y0, x1, y1],
            "L_med": round(float(np.median(lr)), 1),
            "L_p90": round(float(np.percentile(lr, 90)), 1),
            "S_med": round(float(np.median(sr)), 3),
            "hex_med": "#%02x%02x%02x" % tuple(np.median(region.reshape(-1, 3), axis=0).astype(int).tolist()),
        }
    return out


def contrast(fg_hex: str, bg_hex: str) -> float:
    def lum(h):
        c = np.array([int(h[i : i + 2], 16) for i in (1, 3, 5)], dtype=np.float64) / 255.0
        c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
        return float(0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2])

    a, b = lum(fg_hex), lum(bg_hex)
    hi, lo = max(a, b), min(a, b)
    return round((hi + 0.05) / (lo + 0.05), 2)


# ---------------------------------------------------------------- UI / 角色
PANELS = {
    "status": (16, 14, 490, 150),
    "resource": (828, 14, 1264, 118),
    "guest": (936, 128, 1264, 458),
    "inventory": (16, 560, 576, 706),
    "action": (836, 602, 1264, 706),
    "prompt": (330, 486, 950, 530),
    "hint": (330, 534, 950, 556),
    "toast": (290, 70, 990, 122),
    "cook": (350, 140, 930, 560),
    "night": (270, 100, 1010, 620),
    "result": (320, 150, 960, 570),
}

# 实际截图中可见的面板（人工核对）
VISIBLE = {
    "01_morning_camp.png": ["status", "resource", "inventory", "action", "hint"],
    "02_gather_fish.png": ["status", "resource", "inventory", "action", "prompt", "hint"],
    "03_cook_panel.png": ["status", "resource", "inventory", "action", "cook", "toast"],
    "04_dusk_lamp_prompt.png": ["status", "resource", "guest", "inventory", "action", "prompt", "hint"],
    "05_dusk_guests_crossing.png": ["status", "resource", "guest", "inventory", "action", "prompt", "hint"],
    "06_dusk_serve.png": ["status", "resource", "guest", "inventory", "action", "prompt", "hint"],
    "07_night_upgrade.png": ["status", "resource", "inventory", "night"],
    "08_festival_guests.png": ["status", "resource", "guest", "inventory", "action", "prompt", "hint"],
    "09_festival_result.png": ["result"],
    "10_clean_dusk_wide.png": [],
    "r01_night_camp_clean.png": [],
    "r04_dusk_camp_proposed_a_ui.png": ["status", "resource", "guest", "inventory", "action", "prompt", "hint"],
}

# 人工角色框（±6 px），用于尺寸与 UI 遮挡验收
CHAR_BBOX = {
    "01_morning_camp.png": (612, 315, 700, 455),
    "10_clean_dusk_wide.png": (915, 255, 990, 385),
    "06_dusk_serve.png": (612, 330, 700, 440),
    "08_festival_guests.png": (900, 285, 985, 450),
    "r04_dusk_camp_proposed_a_ui.png": (930, 200, 990, 360),
    "r05_morning_follow_proposed.png": (600, 300, 700, 470),
    "r03_dusk_camp_proposed_b.png": (900, 145, 985, 300),
}


def union_area(names: list[str]) -> int:
    if not names:
        return 0
    mask = np.zeros((720, 1280), dtype=bool)
    for n in names:
        x0, y0, x1, y1 = PANELS[n]
        mask[y0:y1, x0:x1] = True
    return int(mask.sum())


def overlap(a, b):
    x0 = max(a[0], b[0])
    y0 = max(a[1], b[1])
    x1 = min(a[2], b[2])
    y1 = min(a[3], b[3])
    if x1 <= x0 or y1 <= y0:
        return 0
    return (x1 - x0) * (y1 - y0)


# ---------------------------------------------------------------- 证据图工具
def font(size: int):
    return ImageFont.truetype(FONT, size)


def label(draw: ImageDraw.ImageDraw, xy, text: str, size=22, fill=(255, 245, 225), bg=(18, 14, 10, 220)):
    f = font(size)
    bbox = draw.textbbox((0, 0), text, font=f)
    w, h = bbox[2] - bbox[0], bbox[3] - bbox[1]
    x, y = xy
    draw.rectangle([x - 6, y - 4, x + w + 6, y + h + 8], fill=bg)
    draw.text((x, y), text, font=f, fill=fill)
    return w, h


def header(w: int, title: str, sub: str = ""):
    im = Image.new("RGB", (w, 58), (24, 18, 12))
    d = ImageDraw.Draw(im)
    d.text((16, 8), title, font=font(22), fill=(245, 231, 200))
    if sub:
        d.text((16, 34), sub, font=font(13), fill=(190, 175, 150))
    return im


def paste_fit(canvas, img: Image.Image, box):
    x, y, w, h = box
    im = img.copy()
    im.thumbnail((w, h), Image.LANCZOS)
    canvas.paste(im, (x + (w - im.width) // 2, y + (h - im.height) // 2))


# ---------------------------------------------------------------- 主流程
def main():
    report = {"shots": {}, "roi": {}, "ui": {}, "char": {}, "palette": {}, "comparison": {}}

    shot_files = [
        "01_morning_camp.png",
        "02_gather_fish.png",
        "03_cook_panel.png",
        "04_dusk_lamp_prompt.png",
        "05_dusk_guests_crossing.png",
        "06_dusk_serve.png",
        "07_night_upgrade.png",
        "08_festival_guests.png",
        "09_festival_result.png",
        "10_clean_dusk_wide.png",
    ]
    for f in shot_files:
        report["shots"][f] = metrics(os.path.join(SHOTS, f))
    for f in ["r01_night_camp_clean.png", "r02_night_camp_proposed_a.png", "r03_dusk_camp_proposed_b.png",
              "r04_dusk_camp_proposed_a_ui.png", "r05_morning_follow_proposed.png", "r06_festival_night_clean.png"]:
        report["shots"][f] = metrics(os.path.join(PROBE, f))
    if os.path.exists(LIED):
        report["shots"]["LIED_threejs_07_clean_stones.png"] = metrics(LIED)
    if os.path.exists(SCENE_GODOT):
        report["shots"]["SCENE_godot_07_clean_stones.png"] = metrics(SCENE_GODOT)

    # UI 覆盖
    for f, names in VISIBLE.items():
        area = union_area(names)
        report["ui"][f] = {
            "panels": names,
            "area_px": area,
            "coverage": round(area / (1280 * 720), 4),
        }
        if f in CHAR_BBOX and "guest" in names:
            cb = CHAR_BBOX[f]
            ov = overlap(cb, PANELS["guest"])
            cb_area = (cb[2] - cb[0]) * (cb[3] - cb[1])
            report["ui"][f]["char_bbox"] = list(cb)
            report["ui"][f]["char_bbox_height_pct"] = round((cb[3] - cb[1]) / 720 * 100, 1)
            report["ui"][f]["guest_panel_overlap_px"] = ov
            report["ui"][f]["guest_panel_overlap_pct_of_char"] = round(ov / cb_area * 100, 1)

    for f, cb in CHAR_BBOX.items():
        path = os.path.join(SHOTS, f) if os.path.exists(os.path.join(SHOTS, f)) else os.path.join(PROBE, f)
        if os.path.exists(path):
            report["char"][f] = {
                "bbox": list(cb),
                "height_px": cb[3] - cb[1],
                "height_pct_of_720": round((cb[3] - cb[1]) / 720 * 100, 1),
                "width_pct_of_1280": round((cb[2] - cb[0]) / 1280 * 100, 1),
            }

    # ROI 材质/明度
    report["roi"]["10_clean_dusk_wide.png"] = roi_metrics(os.path.join(SHOTS, "10_clean_dusk_wide.png"), {
        "sky": (600, 0, 780, 60),
        "water": (30, 420, 260, 620),
        "grass": (800, 470, 1250, 700),
        "bridge_deck": (120, 205, 380, 265),
        "lamp": (592, 198, 700, 282),
        "camp": (560, 140, 1000, 520),
    })
    report["roi"]["r01_night_camp_clean.png"] = roi_metrics(os.path.join(PROBE, "r01_night_camp_clean.png"), {
        "sky": (700, 0, 900, 60),
        "water": (0, 380, 260, 520),
        "ground": (900, 550, 1250, 700),
        "lamp": (590, 80, 700, 210),
    })
    report["roi"]["r06_festival_night_clean.png"] = roi_metrics(os.path.join(PROBE, "r06_festival_night_clean.png"), {
        "sky": (700, 0, 900, 60),
        "water": (0, 380, 260, 520),
        "ground": (900, 550, 1250, 700),
        "lamp": (590, 150, 700, 280),
    })
    if os.path.exists(LIED):
        report["roi"]["LIED_threejs_07_clean_stones.png"] = roi_metrics(LIED, {
            "sky": (900, 0, 1270, 130),
            "water": (350, 380, 850, 680),
            "bridge_deck": (420, 295, 820, 340),
        })

    # UI 配色对比（实测/提案）
    report["palette"] = {
        "current_panel_bg_hex_measured": "#171310",
        "current_font_cream_hex": "#f5e3c2",
        "current_contrast_font_on_panel": contrast("#f5e3c2", "#171310"),
        "proposal_paper_hex": "#f2e3c6",
        "proposal_ink_hex": "#3a2a1f",
        "proposal_ink_on_paper": contrast("#3a2a1f", "#f2e3c6"),
        "proposal_secondary_hex": "#6a5a48",
        "proposal_secondary_on_paper": contrast("#6a5a48", "#f2e3c6"),
        "proposal_wood_hex": "#6e4a2f",
        "proposal_brass_hex": "#c8924a",
        "proposal_cream_on_wood": contrast("#f6e7c8", "#2b1d14"),
        "proposal_brass_on_wood": contrast("#c8924a", "#2b1d14"),
        "proposal_lamp_hex": "#ffb85c",
        "proposal_night_bg_hex": "#1b2433",
        "proposal_night_text_hex": "#f0e2c4",
        "proposal_night_contrast": contrast("#f0e2c4", "#1b2433"),
    }

    # ------------------------------------------------------------ 证据图
    # 1) 当前 vs 用户喜欢的河谷（均本项目自产，无参考视频帧）
    a = Image.open(os.path.join(SHOTS, "10_clean_dusk_wide.png")).convert("RGB")
    b = Image.open(LIED).convert("RGB")
    canvas = Image.new("RGB", (1920, 620), (24, 18, 12))
    canvas.paste(header(1920, "当前养成版 clean 宽景（左） vs 用户喜欢的河谷图（右，本项目 Three.js 版）",
                        "同一项目自产截图；右图只作构图/光感对照，不进入游戏资产"), (0, 0))
    paste_fit(canvas, a, (20, 70, 920, 530))
    paste_fit(canvas, b, (980, 70, 920, 530))
    d = ImageDraw.Draw(canvas)
    label(d, (30, 76), "当前：高俯视，草地占屏，营地=黑杆+锅", 20)
    label(d, (990, 76), "喜欢：低 3/4，桥/瀑布/水面成主角，人物更大", 20)
    canvas.save(os.path.join(OUT_IMG, "compare_current_vs_liked.png"))

    # 2) 25% 缩略 + 灰阶眯眼
    thumbs = [
        ("当前 clean", os.path.join(SHOTS, "10_clean_dusk_wide.png")),
        ("当前 上菜 UI", os.path.join(SHOTS, "06_dusk_serve.png")),
        ("喜欢（Three.js）", LIED),
        ("评审机位预演 B（黄昏）", os.path.join(PROBE, "r03_dusk_camp_proposed_b.png")),
    ]
    th_canvas = Image.new("RGB", (1360, 520), (24, 18, 12))
    th_canvas.paste(header(1360, "25% 缩略（320×180）与灰度眯眼：谁能一眼读出“河谷营地/灯/人”"), (0, 0))
    for i, (name, path) in enumerate(thumbs):
        im = Image.open(path).convert("RGB").resize((320, 180), Image.LANCZOS)
        x = 20 + i * 330
        th_canvas.paste(im, (x, 76))
        gray = im.convert("L").filter(ImageFilter.GaussianBlur(1.2))
        th_canvas.paste(gray.convert("RGB"), (x, 292))
        d = ImageDraw.Draw(th_canvas)
        d.text((x, 262), name, font=font(15), fill=(240, 225, 200))
        d.text((x, 482), "灰阶 25%", font=font(12), fill=(150, 140, 125))
    th_canvas.save(os.path.join(OUT_IMG, "thumb25_squint.png"))

    # 3) UI 覆盖标注（08 与 03）
    ui_canvas = Image.new("RGB", (1920, 660), (24, 18, 12))
    ui_canvas.paste(header(1920, "UI 覆盖：玩法 41.8% / 烹饪 53.9% / 夜间 59.0%",
                           "面板框来自 main.gd 布局常量；红框=主角，青框=与主角相交的面板"), (0, 0))
    for idx, fname in enumerate(["08_festival_guests.png", "03_cook_panel.png"]):
        base = Image.open(os.path.join(SHOTS, fname)).convert("RGB").resize((880, 495), Image.LANCZOS)
        d = ImageDraw.Draw(base)
        sx, sy = 880 / 1280, 495 / 720
        for name in VISIBLE[fname]:
            x0, y0, x1, y1 = PANELS[name]
            d.rectangle([x0 * sx, y0 * sy, x1 * sx, y1 * sy], outline=(255, 120, 60), width=2)
            d.text((x0 * sx + 4, y0 * sy + 2), name, font=font(11), fill=(255, 170, 90))
        if fname in CHAR_BBOX:
            x0, y0, x1, y1 = CHAR_BBOX[fname]
            d.rectangle([x0 * sx, y0 * sy, x1 * sx, y1 * sy], outline=(255, 60, 60), width=3)
        ui_canvas.paste(base, (20 + idx * 940, 70))
        cov = report["ui"][fname]["coverage"] * 100
        d2 = ImageDraw.Draw(ui_canvas)
        d2.text((20 + idx * 940, 574), f"{fname} · {cov:.1f}%", font=font(20), fill=(245, 231, 200))
    ui_canvas.save(os.path.join(OUT_IMG, "ui_coverage.png"))

    # 4) 夜晚缺口：公开“夜”截图 vs 真实夜晚 vs 河灯会夜
    night_canvas = Image.new("RGB", (1920, 600), (24, 18, 12))
    night_canvas.paste(header(1920, "夜间/河灯会缺口：公开 07 实际是黄昏；真实夜晚从未出现在交付媒体；河面 0 盏灯"),
                       (0, 0))
    for idx, (name, path) in enumerate([
        ("公开 07_night_upgrade（标注为夜，实为黄昏）", os.path.join(SHOTS, "07_night_upgrade.png")),
        ("真实夜晚（评审补拍，1.2 s 过渡后）", os.path.join(PROBE, "r01_night_camp_clean.png")),
        ("河灯会夜（评审补拍：0 盏河灯）", os.path.join(PROBE, "r06_festival_night_clean.png")),
    ]):
        im = Image.open(path).convert("RGB").resize((600, 338), Image.LANCZOS)
        night_canvas.paste(im, (20 + idx * 620, 80))
        d = ImageDraw.Draw(night_canvas)
        d.text((20 + idx * 620, 424), name, font=font(16), fill=(240, 225, 200))
    d = ImageDraw.Draw(night_canvas)
    d.text((1260, 500), "河面：0 盏河灯 / 无节日道具", font=font(22), fill=(255, 150, 110))
    d.text((20, 500), "水面/桥面亮度不随夜晚下降，灯池半径 <2 m", font=font(18), fill=(200, 210, 220))
    night_canvas.save(os.path.join(OUT_IMG, "night_gap.png"))

    # 5) 相机对照（当前 vs 预演）
    cam_canvas = Image.new("RGB", (1920, 1160), (24, 18, 12))
    cam_canvas.paste(header(1920, "相机/构图对照：当前（左） vs 评审机位预演（右）",
                            "预演只改相机，未改场景/资产；用于 brief 的机位参数，不是已实现"), (0, 0))
    cam_pairs = [
        ("当前跟随（UI）：人物 19.4%，地平线低", os.path.join(SHOTS, "01_morning_camp.png"),
         "预演跟随（无 UI）：人物 23.6%，河/桥/瀑布可见", os.path.join(PROBE, "r05_morning_follow_proposed.png")),
        ("预演营地机位 + 当前 UI：主角 90% 在客人面板下", os.path.join(PROBE, "r04_dusk_camp_proposed_a_ui.png"),
         "预演营地机位（无 UI）：灯/桌/客人成组", os.path.join(PROBE, "r03_dusk_camp_proposed_b.png")),
    ]
    for row, (ln, lp, rn, rp) in enumerate(cam_pairs):
        y = 76 + row * 540
        for col, (name, path) in enumerate([(ln, lp), (rn, rp)]):
            im = Image.open(path).convert("RGB").resize((900, 506), Image.LANCZOS)
            cam_canvas.paste(im, (20 + col * 940, y))
            d = ImageDraw.Draw(cam_canvas)
            d.text((20 + col * 940, y + 512), name, font=font(16), fill=(240, 225, 200))
    cam_canvas.save(os.path.join(OUT_IMG, "camera_compare.png"))

    # 6) 客人剪影（同身体换色）
    g_canvas = Image.new("RGB", (1180, 660), (24, 18, 12))
    d = ImageDraw.Draw(g_canvas)
    d.text((16, 8), "客人辨识度：同一身体，仅换帽子/围巾/外套色；25% 下并合", font=font(22), fill=(245, 231, 200))
    d.text((16, 36), "左：08 河灯会（3 位）；中：06 上菜（2 位）；右：夜（3 位）。裁掉 UI 面板，只看剪影/色块。",
           font=font(13), fill=(190, 175, 150))
    crops = [
        ("08 河灯会 3 位", os.path.join(SHOTS, "08_festival_guests.png"), (700, 280, 930, 470)),
        ("06 上菜 2 位", os.path.join(SHOTS, "06_dusk_serve.png"), (740, 300, 930, 470)),
        ("夜 3 位", os.path.join(PROBE, "r06_festival_night_clean.png"), (700, 270, 930, 470)),
    ]
    for i, (name, path, box) in enumerate(crops):
        im = Image.open(path).convert("RGB").crop(box)
        im = im.resize((300, 250), Image.LANCZOS)
        x = 20 + i * 380
        g_canvas.paste(im, (x, 80))
        small = im.resize((75, 62), Image.LANCZOS).resize((300, 250), Image.NEAREST)
        g_canvas.paste(small, (x, 370))
        d.text((x, 338), name, font=font(15), fill=(240, 225, 200))
        d.text((x, 626), "100%（上）/ 25% 放大示意（下）", font=font(11), fill=(150, 140, 125))
    g_canvas.save(os.path.join(OUT_IMG, "guest_silhouettes.png"))

    # 6b) 4×/2× 局部（材质/形状）
    c4 = Image.new("RGB", (1600, 1240), (24, 18, 12))
    d4 = ImageDraw.Draw(c4)
    d4.text((16, 10), "4×/2× 局部：主角、客人、营地、水/石", font=font(24), fill=(245, 231, 200))
    d4.text((16, 40), "100% 下材质/形状是否成立；4× 用 LANCZOS 放大，仅作形状/明度层检查。",
            font=font(13), fill=(190, 175, 150))
    crops4 = [
        ("主角 4×（10_clean）", os.path.join(SHOTS, "10_clean_dusk_wide.png"), (905, 250, 1000, 395), 4, (20, 80)),
        ("客人 4×（06）", os.path.join(SHOTS, "06_dusk_serve.png"), (760, 300, 870, 460), 4, (420, 80)),
        ("营地 2×（10_clean）", os.path.join(SHOTS, "10_clean_dusk_wide.png"), (560, 160, 900, 520), 2, (20, 700)),
        ("水/石 2×（10_clean）", os.path.join(SHOTS, "10_clean_dusk_wide.png"), (0, 340, 420, 720), 2, (820, 700)),
    ]
    for name, path, box, scale, pos in crops4:
        im = Image.open(path).convert("RGB").crop(box)
        im = im.resize((im.width * scale, im.height * scale), Image.LANCZOS)
        maxw = 760 if scale == 2 else 380
        maxh = 500 if scale == 2 else 600
        im.thumbnail((maxw, maxh), Image.LANCZOS)
        c4.paste(im, pos)
        d4.text((pos[0], pos[1] - 22), name, font=font(15), fill=(240, 225, 200))
    c4.save(os.path.join(OUT_IMG, "crops_4x.png"))

    # 7) 主角被客人面板遮挡（08）
    base = Image.open(os.path.join(SHOTS, "08_festival_guests.png")).convert("RGB")
    d = ImageDraw.Draw(base)
    for name in VISIBLE["08_festival_guests.png"]:
        x0, y0, x1, y1 = PANELS[name]
        d.rectangle([x0, y0, x1, y1], outline=(60, 220, 220), width=3)
    cb = CHAR_BBOX["08_festival_guests.png"]
    d.rectangle(cb, outline=(255, 50, 50), width=4)
    ov = report["ui"]["08_festival_guests.png"]
    label(d, (20, 458), f"主角 bbox 高 {report['char']['08_festival_guests.png']['height_pct_of_720']}%；"
                        f"客人面板覆盖主角 bbox 的 {ov['guest_panel_overlap_pct_of_char']}%", 20)
    base.save(os.path.join(OUT_IMG, "player_ui_overlap.png"))

    # 8) 场景 brief 衔接：godot-lighting-layers 当前 vs 养成版当前
    sg = Image.open(SCENE_GODOT).convert("RGB") if os.path.exists(SCENE_GODOT) else None
    if sg:
        sc_canvas = Image.new("RGB", (1920, 620), (24, 18, 12))
        sc_canvas.paste(header(1920, "同一场景基底：godot-lighting-layers 场景终审（左） vs 养成版当前（右）",
                               "养成版未消费 T-20261205-004 的 P0/P1；值域/彩度/水/瀑布/背景墙问题被继承"), (0, 0))
        paste_fit(sc_canvas, sg, (20, 70, 920, 530))
        paste_fit(sc_canvas, a, (980, 70, 920, 530))
        d = ImageDraw.Draw(sc_canvas)
        label(d, (30, 76), "场景版 07_clean_stones：L* 0/38/89，S 0.51", 18)
        label(d, (990, 76), "养成版 10_clean：高俯视+营地，底层同源", 18)
        sc_canvas.save(os.path.join(OUT_IMG, "scene_link.png"))

    report["evidence_images"] = [
        "img/compare_current_vs_liked.png",
        "img/thumb25_squint.png",
        "img/ui_coverage.png",
        "img/night_gap.png",
        "img/camera_compare.png",
        "img/guest_silhouettes.png",
        "img/crops_4x.png",
        "img/player_ui_overlap.png",
        "img/scene_link.png",
        "img/staging_05.png",
    ]

    with open(os.path.join(HERE, "metrics.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=2)
    print("wrote", os.path.join(HERE, "metrics.json"))
    for f, v in report["shots"].items():
        print(f"{f:44s} L* {v['L_p5']:5.1f}/{v['L_p50']:5.1f}/{v['L_p95']:5.1f} "
              f"<10 {v['L_lt10']*100:5.1f}%  S {v['S_p50']:.3f} >.55 {v['S_gt55']*100:5.1f}%")
    for f, v in report["ui"].items():
        print(f"UI {f:44s} {v['coverage']*100:5.1f}%")


if __name__ == "__main__":
    main()
