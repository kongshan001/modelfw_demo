#!/usr/bin/env python3
"""逐层/动起来截图差异验收：读 shots/*.png，写 shots/diff-report.json。

用法：python3 tools/image_diff.py
失败条件：不足 3 层可测差异；动起来开启前后无差异；关闭后仍有明显差异。
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageChops

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, "shots")

LAYERS = [
    ("sun", "太阳和影子", "02_01_sun.png"),
    ("sky", "天光", "02_02_sky.png"),
    ("warmcool", "冷暖分离", "02_03_warmcool.png"),
    ("ao", "环境光遮蔽", "02_04_ao.png"),
    ("tonemap", "色调映射", "02_05_tonemap.png"),
    ("fog", "雾", "02_06_fog.png"),
    ("rim", "轮廓光", "02_07_rim.png"),
    ("bloom", "辉光", "02_08_bloom.png"),
    ("motion", "动起来", "02_09_motion.png"),
    ("grade", "调色+暗角", "02_10_grade.png"),
]


def load(name):
    path = os.path.join(SHOTS, name)
    if not os.path.exists(path):
        raise FileNotFoundError(path)
    return np.asarray(Image.open(path).convert("RGB"), dtype=np.int16)


def diff_stats(a, b):
    d = np.abs(a - b)
    mean = float(d.mean())
    changed = float((d.max(axis=2) > 4).mean() * 100.0)
    return {"mean": round(mean, 3), "changedPct": round(changed, 2)}


def main():
    report = {"layers": [], "checks": [], "failures": 0}
    if not os.path.isdir(SHOTS):
        print(f"missing shots dir: {SHOTS}")
        return 2

    prev = load("01_all_off.png")
    measurable = 0
    for key, cn, file in LAYERS:
        cur = load(file)
        stats = diff_stats(prev, cur)
        ok = stats["mean"] >= 0.8 and stats["changedPct"] >= 1.5
        measurable += 1 if ok else 0
        report["layers"].append({"key": key, "cn": cn, "file": f"shots/{file}", **stats, "measurable": ok})
        print(f"{cn:8s} vs 上一层: mean={stats['mean']:6.2f} changed>4={stats['changedPct']:5.2f}%  {'OK' if ok else 'WEAK'}")
        prev = cur

    all_on = load("03_all_on.png")
    off = load("01_all_off.png")
    total = diff_stats(off, all_on)
    report["all_on_vs_off"] = total
    print(f"全开 vs 全关: mean={total['mean']:.2f} changed>4={total['changedPct']:.2f}%")

    motion_on = diff_stats(load("90_motion_on_a.png"), load("91_motion_on_b.png"))
    motion_off = diff_stats(load("92_motion_off_a.png"), load("93_motion_off_b.png"))
    report["motion"] = {"on": motion_on, "off": motion_off}
    print(f"动起来开（0.65s 两帧）: mean={motion_on['mean']:.3f} changed>4={motion_on['changedPct']:.2f}%")
    print(f"动起来关（0.65s 两帧）: mean={motion_off['mean']:.3f} changed>4={motion_off['changedPct']:.2f}%")

    checks = [
        ("至少 3 层 toggle 有可测差异", measurable >= 3, f"{measurable}/10"),
        ("全开 vs 全关 有明显差异", total["mean"] >= 8.0 and total["changedPct"] >= 30.0, f"mean={total['mean']} changed={total['changedPct']}%"),
        ("动起来开启后画面随时间变化", motion_on["mean"] >= 1.0 and motion_on["changedPct"] >= 2.0, f"mean={motion_on['mean']} changed={motion_on['changedPct']}%"),
        ("动起来关闭后画面静止", motion_off["mean"] < 1.0 and motion_off["changedPct"] < 0.5, f"mean={motion_off['mean']} changed={motion_off['changedPct']}%"),
    ]
    for name, ok, detail in checks:
        report["checks"].append({"name": name, "ok": bool(ok), "detail": detail})
        if not ok:
            report["failures"] += 1
        print(f"{'PASS' if ok else 'FAIL'} · {name} — {detail}")

    out = os.path.join(SHOTS, "diff-report.json")
    with open(out, "w", encoding="utf-8") as f:
        json.dump(report, f, ensure_ascii=False, indent=2)
    print(f"\nwrote {os.path.relpath(out, ROOT)} · failures={report['failures']}")
    return 1 if report["failures"] else 0


if __name__ == "__main__":
    sys.exit(main())
