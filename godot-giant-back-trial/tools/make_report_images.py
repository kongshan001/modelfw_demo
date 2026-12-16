#!/usr/bin/env python3
"""汇总图：12 张截图拼成 25% 缩略 contact sheet + r01/r02 固定机位像素差统计。

用法：python3 tools/make_report_images.py
输出：docs/shots/contact_sheet.png、docs/iteration_diff.json
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SHOTS = ROOT / "docs" / "shots"

NAMES = [
    "concept_A_day", "concept_B_night", "concept_C_dusk", "r00_wide",
    "r01_fire", "r01_ribs", "r01_wide",
    "r02_fire", "r02_ribs", "r02_wide", "r02_ledge", "r02_follow_hud",
]


def img_diff(a: str, b: str):
    ia = np.asarray(Image.open(SHOTS / f"{a}.png").convert("RGB"), dtype=np.float64)
    ib = np.asarray(Image.open(SHOTS / f"{b}.png").convert("RGB"), dtype=np.float64)
    d = np.abs(ia - ib)
    return {
        "mean_abs_diff_0_255": round(float(d.mean()), 2),
        "pct_pixels_gt10": round(float((d.max(axis=2) > 10).mean() * 100.0), 1),
        "pct_pixels_gt25": round(float((d.max(axis=2) > 25).mean() * 100.0), 1),
    }


def main():
    # 25% 缩略 contact sheet：4 列 × 3 行，每格 320×180
    tw, th = 320, 180
    cols, rows = 4, 3
    sheet = Image.new("RGB", (cols * tw, rows * (th + 18)), (10, 14, 22))
    d = ImageDraw.Draw(sheet)
    for i, n in enumerate(NAMES):
        im = Image.open(SHOTS / f"{n}.png").convert("RGB").resize((tw, th), Image.LANCZOS)
        x = (i % cols) * tw
        y = (i // cols) * (th + 18)
        sheet.paste(im, (x, y))
        d.text((x + 6, y + th + 3), n, fill=(220, 228, 240))
    sheet.save(SHOTS / "contact_sheet.png")
    print("wrote", SHOTS / "contact_sheet.png", sheet.size)

    diff = {}
    for cam in ["fire", "ribs", "wide"]:
        diff[f"r01_vs_r02_{cam}"] = img_diff(f"r01_{cam}", f"r02_{cam}")
    for a, b in [("concept_A_day", "concept_B_night"), ("concept_B_night", "concept_C_dusk"), ("concept_A_day", "concept_C_dusk")]:
        diff[f"{a}_vs_{b}"] = img_diff(a, b)
    out = {"pairs": diff}
    (ROOT / "docs" / "iteration_diff.json").write_text(json.dumps(out, ensure_ascii=False, indent=2))
    print(json.dumps(out, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
