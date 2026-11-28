#!/usr/bin/env python3
"""Render the T-20261127-023 stress summary chart from the Godot JSON.

PIL only (no matplotlib). Reads docs/stress_legion_td.json and writes
docs/shots/stress/stress_summary.png.

Usage:
  python3 tools/stress_plot.py
  python3 tools/stress_plot.py --json docs/stress_legion_td.json \
      --out docs/shots/stress/stress_summary.png
"""

import argparse
import json
import os
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

BG = (13, 17, 20)
PANEL = (18, 25, 28)
BORDER = (42, 59, 56)
INK = (239, 230, 212)
MUTED = (142, 135, 121)
TEAL = (95, 224, 192)
GOLD = (255, 198, 90)
RED = (255, 92, 116)
BLUE = (111, 168, 255)
ORANGE = (255, 138, 60)
GREEN = (114, 227, 155)

FPS_TARGET = 30.0
P95_TARGET = 33.34
DC_REF = 550


def load_font(size, mono=False):
    candidates = (
        [
            "/System/Library/Fonts/Supplemental/Menlo.ttc",
            "/System/Library/Fonts/Menlo.ttc",
            "/System/Library/Fonts/Supplemental/Courier New.ttf",
        ]
        if mono
        else [
            "/System/Library/Fonts/Helvetica.ttc",
            "/System/Library/Fonts/Supplemental/Arial.ttf",
            "/System/Library/Fonts/Supplemental/Arial Unicode.ttf",
            "/System/Library/Fonts/SFNS.ttf",
        ]
    )
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except OSError:
                continue
    return ImageFont.load_default()


def text(draw, xy, s, font, fill=INK):
    draw.text(xy, s, font=font, fill=fill)


def dashed(draw, xy0, xy1, fill, dash=8, gap=6, width=1):
    x0, y0 = xy0
    x1, y1 = xy1
    if x0 == x1:
        y = min(y0, y1)
        while y < max(y0, y1):
            draw.line((x0, y, x0, min(y + dash, max(y0, y1))), fill=fill, width=width)
            y += dash + gap
    elif y0 == y1:
        x = min(x0, x1)
        while x < max(x0, x1):
            draw.line((x, y0, min(x + dash, max(x0, x1)), y0), fill=fill, width=width)
            x += dash + gap
    else:
        draw.line((x0, y0, x1, y1), fill=fill, width=width)


def panel(draw, rect, title, font_title, font_small):
    x0, y0, x1, y1 = rect
    draw.rounded_rectangle(rect, radius=8, fill=PANEL, outline=BORDER, width=1)
    text(draw, (x0 + 16, y0 + 10), title, font_title, INK)
    if font_small:
        pass


def axes(draw, rect, x_labels, y_max, y_ticks, font_small, x_label, y_label):
    x0, y0, x1, y1 = rect
    ml, mr, mt, mb = 52, 16, 44, 38
    px0, py0, px1, py1 = x0 + ml, y0 + mt, x1 - mr, y1 - mb
    draw.line((px0, py1, px1, py1), fill=BORDER, width=1)
    draw.line((px0, py0, px0, py1), fill=BORDER, width=1)
    for i in range(y_ticks + 1):
        val = y_max * i / y_ticks
        y = py1 - (py1 - py0) * i / y_ticks
        dashed(draw, (px0, y), (px1, y), (34, 44, 42), 3, 5)
        label = f"{val:.0f}" if y_max >= 10 else f"{val:.1f}"
        draw.text((x0 + 8, y - 6), label, font=font_small, fill=MUTED)
    n = len(x_labels)
    for i, label in enumerate(x_labels):
        x = px0 if n == 1 else px0 + (px1 - px0) * i / (n - 1)
        draw.line((x, py1, x, py1 + 4), fill=BORDER, width=1)
        tw = draw.textlength(label, font=font_small)
        draw.text((x - tw / 2, py1 + 7), label, font=font_small, fill=MUTED)
    draw.text((px0 - 40, y0 + 12), y_label, font=font_small, fill=MUTED)
    tw = draw.textlength(x_label, font=font_small)
    draw.text(((px0 + px1) / 2 - tw / 2, y1 - 18), x_label, font=font_small, fill=MUTED)
    return px0, py0, px1, py1


def ypos(py0, py1, y_max, val):
    return py1 - (py1 - py0) * (val / y_max if y_max else 0)


def series_points(px0, px1, labels, values, py0, py1, y_max):
    pts = []
    n = len(labels)
    for i, value in enumerate(values):
        x = px0 if n == 1 else px0 + (px1 - px0) * i / (n - 1)
        pts.append((x, ypos(py0, py1, y_max, value)))
    return pts


def find(rows, rid, res):
    for row in rows:
        if row.get("id") == rid and row.get("res") == res:
            return row
    return None


def series(rows, key, res, scale_key="scale"):
    out = []
    for row in rows:
        if row.get("res") == res and row.get("series") == key:
            out.append(row)
    out.sort(key=lambda r: r[scale_key])
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", default="docs/stress_legion_td.json")
    ap.add_argument("--out", default="docs/shots/stress/stress_summary.png")
    args = ap.parse_args()

    with open(args.json, "r", encoding="utf-8") as f:
        data = json.load(f)
    rows = data.get("rows", [])
    summary = data.get("summary", {})
    env = data.get("environment", {})

    W, H = 1600, 1520
    img = Image.new("RGB", (W, H), BG)
    draw = ImageDraw.Draw(img)
    f_title = load_font(30, mono=False)
    f_sub = load_font(16)
    f_panel = load_font(19)
    f_small = load_font(13)
    f_tiny = load_font(11)
    f_mono = load_font(13, mono=True)

    text(draw, (28, 20), "Legionfall stress matrix — T-20261127-023", f_title, INK)
    sub = (
        f"Intel HD Graphics 6000 · GL Compatibility · vsync off · "
        f"sample {data.get('method', {}).get('sample_seconds', '?')}s/scene · "
        f"load {env.get('loadavg_start', 'n/a')} -> {env.get('loadavg_end', 'n/a')} · {data.get('created', '')}"
    )
    text(draw, (30, 58), sub, f_sub, MUTED)

    # --- row 1: fps vs unit / enemy scale -----------------------------------
    def fps_panel(x0, y0, x1, y1, key, title, x_label):
        panel(draw, (x0, y0, x1, y1), title, f_panel, f_small)
        inner = (x0, y0 + 4, x1, y1 - 4)
        labels = sorted({int(r["scale"]) for r in rows if r.get("series") == key})
        labels = [str(v) for v in labels]
        if not labels:
            text(draw, (x0 + 20, y0 + 60), "no rows", f_small, MUTED)
            return
        px0, py0, px1, py1 = axes(draw, inner, labels, 60, 6, f_small, x_label, "avg FPS")
        y = ypos(py0, py1, 60, FPS_TARGET)
        dashed(draw, (px0, y), (px1, y), RED, 7, 5)
        draw.text((px1 - 60, y - 16), "30 fps", font=f_tiny, fill=RED)
        colors = {"720": TEAL, "1080": GOLD}
        for res in ("720", "1080"):
            sr = series(rows, key, res)
            if not sr:
                continue
            vals = [float(r["avg_fps"]) for r in sr]
            pts = series_points(px0, px1, labels, vals, py0, py1, 60)
            draw.line(pts, fill=colors[res], width=3)
            for (x, yy), r in zip(pts, sr):
                draw.ellipse((x - 4, yy - 4, x + 4, yy + 4), fill=colors[res])
                draw.text((x - 10, yy - 20), f"{r['avg_fps']:.0f}", font=f_tiny, fill=colors[res])
            draw.text((px1 - 52, y0 + 26 if res == "720" else y0 + 40), res, font=f_small, fill=colors[res])
        s = summary.get("720", {}).get(key, {})
        if s:
            txt = f"720 max ≥30fps: {s.get('max_30fps', -1)}  (p95≤33ms: {s.get('max_30fps_p95_33ms', -1)})"
            text(draw, (x0 + 18, y0 + 30), txt, f_tiny, MUTED)

    fps_panel(24, 92, 790, 418, "units", "Avg FPS vs player-unit scale", "player units")
    fps_panel(810, 92, 1576, 418, "enemies", "Avg FPS vs enemy scale", "enemies")

    # --- row 2 left: draw calls ----------------------------------------------
    panel(draw, (24, 434, 790, 760), "Draw calls vs scale (550 = T-020 hard cap)", f_panel, f_small)
    labels_u = sorted({int(r["scale"]) for r in rows if r.get("series") == "units"})
    labels_e = sorted({int(r["scale"]) for r in rows if r.get("series") == "enemies"})
    labels = sorted(set(labels_u) | set(labels_e))
    if labels:
        px0, py0, px1, py1 = axes(
            draw, (24, 438, 790, 756), [str(v) for v in labels], 2800, 7, f_small, "units / enemies", "draw calls"
        )
        y = ypos(py0, py1, 2800, DC_REF)
        dashed(draw, (px0, y), (px1, y), RED, 7, 5)
        draw.text((px1 - 92, y - 16), "550 dc", font=f_tiny, fill=RED)
        spec = [("units", "units", BLUE), ("enemies", "enemies", ORANGE)]
        for key, legend, col in spec:
            for res, style in (("720", 3), ("1080", 1)):
                sr = [r for r in rows if r.get("res") == res and r.get("series") == key]
                if not sr:
                    continue
                sr.sort(key=lambda r: r["scale"])
                pts = []
                for r in sr:
                    x = px0 + (px1 - px0) * labels.index(int(r["scale"])) / max(1, len(labels) - 1)
                    yy = ypos(py0, py1, 2800, float(r["draw_calls_avg"]))
                    pts.append((x, yy))
                if len(pts) > 1:
                    draw.line(pts, fill=col, width=style)
                for (x, yy), r in zip(pts, sr):
                    draw.ellipse((x - 3, yy - 3, x + 3, yy + 3), fill=col)
        text(draw, (50, 754), "solid=720p  thin=1080p", f_tiny, MUTED)
        text(draw, (290, 754), "blue=units  orange=enemies", f_tiny, MUTED)

    # --- row 2 right: tower scale -------------------------------------------
    panel(draw, (810, 434, 1576, 760), "Tower scale: FPS and draw calls", f_panel, f_small)
    tower_ids = [("towers_3", 3), ("towers_8", 8), ("towers_20", 20)]
    present = [t for t in tower_ids if find(rows, t[0], "720") or find(rows, t[0], "1080")]
    if present:
        px0, py0, px1, py1 = axes(
            draw, (810, 438, 1576, 756), [str(t[1]) for t in present], 60, 6, f_small, "towers Lv3", "avg FPS"
        )
        y = ypos(py0, py1, 60, FPS_TARGET)
        dashed(draw, (px0, y), (px1, y), RED, 7, 5)
        colors = {"720": TEAL, "1080": GOLD}
        for res in ("720", "1080"):
            vals = []
            raw = []
            for tid, _ in present:
                r = find(rows, tid, res)
                vals.append(float(r["avg_fps"]) if r else 0.0)
                raw.append(r)
            pts = series_points(px0, px1, [str(t[1]) for t in present], vals, py0, py1, 60)
            draw.line(pts, fill=colors[res], width=3)
            for (x, yy), r in zip(pts, raw):
                if not r:
                    continue
                draw.ellipse((x - 4, yy - 4, x + 4, yy + 4), fill=colors[res])
                tag = f"{r['avg_fps']:.0f}fps\n{r['draw_calls_avg']}dc"
                draw.multiline_text((x - 24, yy - 34), tag, font=f_tiny, fill=colors[res], spacing=1)
        s = summary.get("720", {}).get("towers", {})
        if s:
            txt = f"720 max ≥30fps: {s.get('max_30fps', -1)}  (p95≤33ms: {s.get('max_30fps_p95_33ms', -1)})"
            text(draw, (826, 470), txt, f_tiny, MUTED)

    # --- row 3: frame p95 budget key scenes ---------------------------------
    panel(draw, (24, 776, 1576, 1058), "Frame-time p95 budget: sim (CPU logic) vs rest (render)", f_panel, f_small)
    keys = [
        "baseline", "max_build", "units_200", "units_500", "enemies_500",
        "swarm_500", "vfx_projectiles", "ui_hud", "ui_off", "ui_upgrade",
    ]
    pairs = []
    for key in keys:
        r720 = find(rows, key, "720")
        r1080 = find(rows, key, "1080")
        if r720 or r1080:
            pairs.append((key, r720, r1080))
    if pairs:
        all_p95 = [float(r["p95_ms"]) for _, a, b in pairs for r in (a, b) if r]
        y_max = max(45.0, max(all_p95) * 1.12)
        px0, py0, px1, py1 = axes(
            draw, (24, 780, 1576, 1038), [], y_max, 6, f_tiny, "", "p95 ms"
        )
        n = len(pairs) * 2
        bar_w = (px1 - px0) / max(1, n) * 0.62
        for i, (key, r720, r1080) in enumerate(pairs):
            for j, (res, r) in enumerate((("720", r720), ("1080", r1080))):
                if not r:
                    continue
                idx = i * 2 + j
                x = px0 + (px1 - px0) * (idx + 0.5) / n
                p95 = float(r["p95_ms"])
                sim = min(p95, float(r["sim_p95_ms"]))
                col = TEAL if res == "720" else GOLD
                total_h = (py1 - py0) * p95 / y_max
                sim_h = (py1 - py0) * sim / y_max
                draw.rectangle((x - bar_w / 2, py1 - total_h, x + bar_w / 2, py1), fill=col)
                draw.rectangle((x - bar_w / 2, py1 - sim_h, x + bar_w / 2, py1), fill=ORANGE)
                draw.text((x - 9, py1 - total_h - 13), f"{p95:.0f}", font=f_tiny, fill=col)
            cx = px0 + (px1 - px0) * (i + 0.5) / len(pairs)
            short = {
                "vfx_projectiles": "vfx", "ui_upgrade": "ui_upg",
                "enemies_500": "e500", "units_200": "u200", "units_500": "u500",
                "swarm_500": "swarm500", "max_build": "max", "baseline": "base",
                "ui_hud": "ui_hud", "ui_off": "ui_off",
            }.get(key, key)
            tw = draw.textlength(short, font=f_tiny)
            draw.text((cx - tw / 2, py1 + 7), short, font=f_tiny, fill=MUTED)
        y = ypos(py0, py1, y_max, P95_TARGET)
        dashed(draw, (px0, y), (px1, y), RED, 7, 5)
        draw.text((px1 - 82, y - 16), "33.3 ms", font=f_tiny, fill=RED)
        text(draw, (44, 1044), "teal=720p  gold=1080p  orange=sim p95 (rest is rendering)", f_tiny, MUTED)

    # --- row 4: table -------------------------------------------------------
    panel(draw, (24, 1074, 1576, 1462), "Key scenes", f_panel, f_small)
    table_keys = [
        "baseline", "max_build", "units_100", "units_200", "units_500",
        "enemies_200", "enemies_500", "swarm_500", "vfx_projectiles",
        "ui_hud", "ui_off", "ui_pad", "ui_upgrade",
    ]
    cols = [
        ("scene", 220), ("720 fps", 82), ("720 p95", 82), ("720 dc", 82),
        ("1080 fps", 82), ("1080 p95", 82), ("1080 dc", 82), ("sim p95 720/1080", 150), ("verdict", 240),
    ]
    x = 44
    y = 1108
    for name, width in cols:
        text(draw, (x, y), name, f_mono, MUTED)
        x += width
    draw.line((40, y + 20, 1560, y + 20), fill=BORDER, width=1)
    y += 28
    for key in table_keys:
        r720 = find(rows, key, "720")
        r1080 = find(rows, key, "1080")
        if not r720 and not r1080:
            continue
        x = 44
        text(draw, (x, y), key, f_mono, INK)
        x += cols[0][1]
        for r in (r720, r1080):
            if r:
                fps = float(r["avg_fps"])
                col = GREEN if fps >= FPS_TARGET and float(r["p95_ms"]) <= P95_TARGET else RED
                text(draw, (x, y), f"{fps:.1f}", f_mono, col)
            x += cols[1][1]
            if r:
                text(draw, (x, y), f"{float(r['p95_ms']):.1f}", f_mono, INK)
            x += cols[2][1]
            if r:
                text(draw, (x, y), f"{int(r['draw_calls_avg'])}", f_mono, INK)
            x += cols[3][1]
        sim_txt = "—"
        if r720 and r1080:
            sim_txt = f"{float(r720['sim_p95_ms']):.1f} / {float(r1080['sim_p95_ms']):.1f}"
        elif r720:
            sim_txt = f"{float(r720['sim_p95_ms']):.1f}"
        elif r1080:
            sim_txt = f"{float(r1080['sim_p95_ms']):.1f}"
        text(draw, (x, y), sim_txt, f_mono, INK)
        x += cols[7][1]
        verdict = ""
        if r720:
            fps = float(r720["avg_fps"])
            verdict += "720 OK" if fps >= FPS_TARGET and float(r720["p95_ms"]) <= P95_TARGET else "720 FAIL"
        if r1080:
            fps = float(r1080["avg_fps"])
            verdict += "  1080 OK" if fps >= FPS_TARGET and float(r1080["p95_ms"]) <= P95_TARGET else "  1080 FAIL"
        text(draw, (x, y), verdict, f_mono, GREEN if "FAIL" not in verdict else RED)
        y += 23

    text(
        draw,
        (28, H - 56),
        "720 rows: fresh 720-only run (host load 4.37 -> 2.63); 1080 rows: fresh 1080 append run (2.80 -> 3.03); shared-host run-to-run variance is large.",
        f_tiny,
        MUTED,
    )
    text(
        draw,
        (28, H - 36),
        "Stable = avg FPS ≥30 and p95 ≤33.3 ms. Fixture: logic stepped 1/60 per rendered frame; actors/core kept alive; counts held.",
        f_tiny,
        MUTED,
    )
    text(draw, (28, H - 18), f"source: {args.json}  ·  tool: godot-legion-td/tools/stress_legion_td.gd", f_tiny, MUTED)

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    img.save(out)
    print(f"wrote {out} ({img.width}x{img.height}) rows={len(rows)}")


if __name__ == "__main__":
    main()
