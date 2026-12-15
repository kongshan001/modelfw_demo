#!/usr/bin/env python3
"""T-20261215-012 独立美术复评 · fail-closed 阈值自动判定（只读，不改项目代码/资产）。

读取 T-20261215-012-metrics.json（同一 measure_art_review_010.py 复测口径）与 docs/perf.json，
按 T-20261215-010 brief §B（P0）/§C（P1）逐项判定 PASS/FAIL，输出 T-20261215-012-checks.json。

用法（项目根）：
  python3 docs/art-review/check_rereview_012.py \
      --metrics docs/art-review/T-20261215-012-metrics.json \
      --perf docs/perf.json \
      --out docs/art-review/T-20261215-012-checks.json

不判定的项（需人工/外部）：4× 放大目检、25% 缩略图盲测（2 人）、功能回归点测、日志类工程回归
——这些在 T-20261215-012-rereview.md 里逐条记录证据。
"""
from __future__ import annotations

import argparse
import json
import sys


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--metrics", default="docs/art-review/T-20261215-012-metrics.json")
    ap.add_argument("--perf", default="docs/perf.json")
    ap.add_argument("--out", default="docs/art-review/T-20261215-012-checks.json")
    args = ap.parse_args()

    m = json.load(open(args.metrics, encoding="utf-8"))
    o, r, c, cm, anim, ui = m["ours"], m["ref"], m["comparisons"], m["cross_mode"], m["animation"], m["ui"]
    checks = []

    def add(section: str, cid: str, label: str, value, rule: str, passed: bool):
        checks.append({"section": section, "id": cid, "label": label, "value": value,
                       "rule": rule, "pass": bool(passed)})

    # ---------------- B · P0 指标 ----------------
    s6 = o["m6_composite"]
    w6 = s6["water"]
    sc6 = s6["scene"]
    add("B/P0-1", "water_share", "06 可见水面占比", sc6["water_share"], ">= 0.30", sc6["water_share"] >= 0.30)
    add("B/P0-1", "green_share", "06 绿色占比", sc6["green_share"], "<= 0.35", sc6["green_share"] <= 0.35)
    add("B/P0-1", "warm_accent_share", "06 暖色点缀占比", sc6["warm_accent_share"], ">= 0.08", sc6["warm_accent_share"] >= 0.08)
    add("B/P0-1", "scene_L_p90", "06 场景 L* p90（含 UI 全幅，去 UI 更高）", sc6["scene_L_p90"], ">= 70", sc6["scene_L_p90"] >= 70.0)
    sh = s6.get("shore_0_8") or {}
    add("B/P0-1", "shore_L", "06 岸线内侧 0–8px L* 中位", sh.get("L_median"), ">= 45", (sh.get("L_median") or 0) >= 45.0)
    add("B/P0-1", "shore_hue", "06 岸线内侧 0–8px 色相中位", sh.get("hue_median"), "185–200°", 185.0 <= (sh.get("hue_median") or 0) <= 200.0)
    add("B/P0-1", "rock_foam_ok", "06 石头水线环带白像素 15–45% 的石头数", s6.get("rock_foam_ok"), ">= 5", (s6.get("rock_foam_ok") or 0) >= 5)
    cmp6 = c["m6_composite_vs_m6_composite_t345"]
    add("B/P0-2", "dE_deep", "06 深水锚点 ΔE2000 vs t345", cmp6["dE_deep"], "<= 6", cmp6["dE_deep"] <= 6.0)
    add("B/P0-2", "dE_mid", "06 中水锚点 ΔE2000 vs t345", cmp6["dE_mid"], "<= 5", cmp6["dE_mid"] <= 5.0)
    add("B/P0-2", "dE_shallow", "06 浅水锚点 ΔE2000 vs t345", cmp6["dE_shallow"], "<= 6", cmp6["dE_shallow"] <= 6.0)
    add("B/P0-2", "L_median", "06 水 L* 中位", w6["L_median"], "52–56", 52.0 <= w6["L_median"] <= 56.0)
    add("B/P0-2", "L_span", "06 水 L* p10–p90 跨度", w6["L_range_p10_p90"], "26–38", 26.0 <= w6["L_range_p10_p90"] <= 38.0)
    add("B/P0-2", "L_p10", "06 水 L* p10", w6["L_p10"], ">= 42", w6["L_p10"] >= 42.0)
    add("B/P0-2", "L_p90", "06 水 L* p90", w6["L_p90"], "<= 76", w6["L_p90"] <= 76.0)
    add("B/P0-2", "foam_high", "06 白/高光占比（L>86,S<0.3）", w6["foam_or_white_share"], "<= 0.035", w6["foam_or_white_share"] <= 0.035)
    add("B/P0-2", "isolated_1px", "06 孤立 1px 亮点（L>88,S<0.28）", s6["water_speck"]["isolated_1px_share"],
        "<= 0.0010", s6["water_speck"]["isolated_1px_share"] <= 0.0010)
    add("B/P0-2", "laplacian_rms", "06 Laplacian RMS", s6["water_detail"]["laplacian_rms_L"], "<= 10.5",
        s6["water_detail"]["laplacian_rms_L"] <= 10.5)
    add("B/P0-3", "hud_rect_area_share", "默认 HUD 矩形覆盖", ui["hud_rect_area_share"], "<= 0.12", ui["hud_rect_area_share"] <= 0.12)

    # ---------------- C · P1 指标 ----------------
    a2 = anim["ours_m2_scroll"]
    add("C/P1", "m2_dx", "02 块匹配 dx（向右>0）", a2["flow"]["shift_px"][0], "> 0", a2["flow"]["shift_px"][0] > 0)
    add("C/P1", "m2_speed", "02 流速 px/s", a2["flow"]["speed_px_s"], "45–65", 45.0 <= a2["flow"]["speed_px_s"] <= 65.0)
    e = {k: anim[f"ours_{k}"]["temporal"]["mean_abs_dL"] for k in
         ("m1_sheet", "m2_scroll", "m3_noise", "m4_ribbon", "m5_flow", "m6_composite")}
    add("C/P1", "E_m1", "01 运动能量 mean|ΔL|/0.1s", e["m1_sheet"], ">= 2.2", e["m1_sheet"] >= 2.2)
    add("C/P1", "E_m2", "02 运动能量", e["m2_scroll"], "2.2–3.5", 2.2 <= e["m2_scroll"] <= 3.5)
    add("C/P1", "E_m3", "03 运动能量", e["m3_noise"], "2.2–3.5", 2.2 <= e["m3_noise"] <= 3.5)
    add("C/P1", "E_m4", "04 运动能量", e["m4_ribbon"], ">= 1.8", e["m4_ribbon"] >= 1.8)
    add("C/P1", "E_m5", "05 运动能量", e["m5_flow"], ">= 2.0", e["m5_flow"] >= 2.0)
    add("C/P1", "E_m6", "06 运动能量", e["m6_composite"], "1.0–1.9", 1.0 <= e["m6_composite"] <= 1.9)
    cmp7 = c["m7_height_vs_m7_height_t412"]
    add("C/P1", "m7_L", "07 水 L* 中位", o["m7_height"]["water"]["L_median"], "56–62",
        56.0 <= o["m7_height"]["water"]["L_median"] <= 62.0)
    add("C/P1", "m7_dE_mid", "07 ΔE mid vs t412", cmp7["dE_mid"], "<= 6", cmp7["dE_mid"] <= 6.0)
    w8 = o["m8_shallow"]["water"]
    add("C/P1", "m8_sat", "08 饱和均值", w8["sat_mean"], "0.34–0.40", 0.34 <= w8["sat_mean"] <= 0.40)
    add("C/P1", "m8_L", "08 L* 中位", w8["L_median"], "62–66", 62.0 <= w8["L_median"] <= 66.0)
    add("C/P1", "m8_lap", "08 Laplacian RMS", o["m8_shallow"]["water_detail"]["laplacian_rms_L"], "<= 9",
        o["m8_shallow"]["water_detail"]["laplacian_rms_L"] <= 9.0)
    cmp1 = c["m1_sheet_vs_m1_sheet_t45"]
    add("C/P1", "m1_dE", "01 ΔE 深/中/浅", [cmp1["dE_deep"], cmp1["dE_mid"], cmp1["dE_shallow"]], "各 <= 8",
        max(cmp1["dE_deep"], cmp1["dE_mid"], cmp1["dE_shallow"]) <= 8.0)
    add("C/P1", "m1_hue", "01 色相中位", o["m1_sheet"]["water"]["hue_median_deg"], "190–200",
        190.0 <= o["m1_sheet"]["water"]["hue_median_deg"] <= 200.0)
    add("C/P1", "m1_span", "01 L* p10–p90 跨度", o["m1_sheet"]["water"]["L_range_p10_p90"], ">= 24",
        o["m1_sheet"]["water"]["L_range_p10_p90"] >= 24.0)
    co = cm["ours"]
    lr = co["L_median_range"][1] - co["L_median_range"][0]
    sr = max(co["sat_mean_each"]) - min(co["sat_mean_each"])
    add("C/P1", "cross_L_range", "7 可比模式 L* 中位极差", round(lr, 1), "<= 12", lr <= 12.0)
    add("C/P1", "cross_sat_range", "7 可比模式 sat 均值极差", round(sr, 3), "<= 0.08", sr <= 0.08)
    con = ui["contrast"]
    add("C/P1", "hint_contrast", "提示条文字对比", con["hint_text_over_bar_bg"], ">= 7.0", con["hint_text_over_bar_bg"] >= 7.0)
    fs = ui["font_sizes_px"]
    add("C/P1", "font_min", "UI 字号下限", min(fs.values()), ">= 12", min(fs.values()) >= 12)

    # ---------------- A · 性能（来自 docs/perf.json） ----------------
    try:
        p = json.load(open(args.perf, encoding="utf-8"))
        res = p["results"]
        req = [k for k, v in res.items() if not v.get("optional")]
        min_fps = min(res[k]["fps"] for k in req)
        max_p95 = max(res[k]["p95_ms"] for k in req)
        add("A/perf", "min_fps", "默认模式（含 6+雨）最低平均 FPS", min_fps, ">= 30", min_fps >= 30.0)
        add("A/perf", "max_p95", "默认模式（含 6+雨）最高 P95 ms", max_p95, "<= 33.3", max_p95 <= 33.3)
    except Exception as ex:  # noqa: BLE001
        add("A/perf", "perf_json", "docs/perf.json 可读", str(ex), "可读", False)

    b = [x for x in checks if x["section"].startswith("B/")]
    cc = [x for x in checks if x["section"].startswith("C/")]
    aa = [x for x in checks if x["section"].startswith("A/")]
    summary = {
        "B_passed": sum(x["pass"] for x in b), "B_total": len(b),
        "C_passed": sum(x["pass"] for x in cc), "C_total": len(cc),
        "C_pass_rate": round(sum(x["pass"] for x in cc) / max(len(cc), 1), 3),
        "A_passed": sum(x["pass"] for x in aa), "A_total": len(aa),
        "failed": [x["id"] for x in checks if not x["pass"]],
        "note": "不含人工项：4× 放大 facet 目检、25% 缩略图盲测（2 人）、功能回归点测、日志类工程回归（见 rereview.md）。",
    }
    out = {"task": "T-20261215-012", "metrics": args.metrics, "summary": summary, "checks": checks}
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=2)
    for x in checks:
        print(("PASS " if x["pass"] else "FAIL ") + f"[{x['section']}] {x['id']}: {x['value']} ({x['rule']})")
    print("SUMMARY", json.dumps(summary, ensure_ascii=False))
    print("CHECKS_OK" if not summary["failed"] else "CHECKS_FAIL")
    return 0 if not summary["failed"] else 1


if __name__ == "__main__":
    sys.exit(main())
