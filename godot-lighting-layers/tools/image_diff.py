#!/usr/bin/env python3
"""十层光影截图差异：逐层累积 / 全开 vs 全关 / 动起来 temporal。

用法：python3 tools/image_diff.py
输出 shots/diff-report.json；逐层 mean<0.8 或 changed<=1.5% 视为失败。
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SHOTS = ROOT / "shots"
LAYERS = ["sun", "sky", "warmcool", "ao", "tonemap", "fog", "rim", "bloom", "motion", "grade"]


def load(name: str) -> np.ndarray:
    return np.asarray(Image.open(SHOTS / f"{name}.png").convert("RGB")).astype(np.float32)


def diff(a: np.ndarray, b: np.ndarray) -> tuple[float, float]:
    d = np.abs(a - b).mean(axis=2)
    return float(d.mean()), float((d > 4).mean() * 100.0)


def main() -> int:
    failures: list[str] = []
    report: dict = {"layers": {}, "checks": {}}

    prev = load("01_all_off")
    for i, key in enumerate(LAYERS, 1):
        cur = load(f"02_{i:02d}_{key}")
        mean, changed = diff(prev, cur)
        report["layers"][key] = {"mean": round(mean, 2), "changed_pct": round(changed, 2)}
        print(f"{key:9s} mean={mean:6.2f} changed>4={changed:6.2f}%")
        if mean < 0.8 or changed <= 1.5:
            failures.append(f"layer {key} not measurable ({mean:.2f}, {changed:.2f}%)")
        prev = cur

    off = load("00_clean_all_off")
    on = load("07_clean_stones")
    mean, changed = diff(off, on)
    report["checks"]["all_on_vs_off"] = {"mean": round(mean, 2), "changed_pct": round(changed, 2)}
    print(f"all_on_vs_off mean={mean:.2f} changed>4={changed:.2f}%")

    m_on = diff(load("90_motion_on_a"), load("91_motion_on_b"))
    m_off = diff(load("92_motion_off_a"), load("93_motion_off_b"))
    report["checks"]["motion_on"] = {"mean": round(m_on[0], 2), "changed_pct": round(m_on[1], 2)}
    report["checks"]["motion_off"] = {"mean": round(m_off[0], 2), "changed_pct": round(m_off[1], 2)}
    print(f"motion_on  mean={m_on[0]:.2f} changed>4={m_on[1]:.2f}%")
    print(f"motion_off mean={m_off[0]:.2f} changed>4={m_off[1]:.2f}%")

    if mean < 5.0 or changed < 20.0:
        failures.append(f"all-on vs all-off too small ({mean:.2f}, {changed:.2f}%)")
    if m_on[0] < 0.8 or m_on[1] < 1.0:
        failures.append(f"motion on not measurable ({m_on[0]:.2f}, {m_on[1]:.2f}%)")
    if m_off[1] > 0.2:
        failures.append(f"motion off should be static ({m_off[0]:.2f}, {m_off[1]:.2f}%)")

    report["failures"] = failures
    report["pass"] = len(failures) == 0
    (SHOTS / "diff-report.json").write_text(json.dumps(report, indent=2, ensure_ascii=False))
    print("DIFF_REPORT_OK" if not failures else "DIFF_REPORT_FAIL")
    for f in failures:
        print("FAIL", f)
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
