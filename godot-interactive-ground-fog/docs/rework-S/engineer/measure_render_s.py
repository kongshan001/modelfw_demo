#!/usr/bin/env python3
"""T-20261203-002 S 档「明度证明」渲染域测量。

输入（由 tools/capture_rework_s.gd 生成）：
  docs/rework-S/engineer/01_topdown_still.png      俯视静止（1280×720）
  docs/rework-S/engineer/02_topdown_wake.png       俯视 5 m/s 尾流
  docs/rework-S/engineer/02b_topdown_wake_ref.png  同步参考（同 fog seed/时间，车辆静止）
  docs/rework-S/engineer/03_tmap_still.png         雾体 RT（A=T）
  docs/rework-S/engineer/04_tmap_wake.png
  docs/rework-S/engineer/rework_s_meta.json
  /tmp/rework_s_static/s_*.png                     10s / 15fps 静止序列（640×360）
输出：measurements.json + 3 张对比图（before 用 T-003 同机位截图）。

指标口径与 T-006（art-review/evidence_t006/measure_t006.py）一致：
sRGB→CIELAB(D65) L*；σ8 局部对比；±5 L* 集中度；25% 缩略图（320×180）σ8；
0.1–3Hz 带通相对 std；25% 缩略图全画面；尾流用 A−B 同帧同 ROI 差。
参考视频帧不参与本脚本、不入库。
"""
import glob
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent
PROJECT = ROOT.parent.parent.parent
STATIC_DIR = Path("/tmp/rework_s_static")
FPS = 15.0


def srgb_to_lstar(rgb):
    c = np.clip(rgb, 0, 1)
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    y = 0.2126 * lin[..., 0] + 0.7152 * lin[..., 1] + 0.0722 * lin[..., 2]
    return np.where(y > 0.008856, 116 * np.cbrt(y) - 16, 903.3 * y)


def load_rgb(path, size=None):
    im = Image.open(path).convert("RGB")
    if size:
        im = im.resize(size, Image.BILINEAR)
    return np.asarray(im, dtype=np.float32) / 255.0


def gaussian_blur_np(a, sigma):
    r = int(math.ceil(3 * sigma))
    x = np.arange(-r, r + 1, dtype=np.float32)
    k = np.exp(-0.5 * (x / sigma) ** 2)
    k /= k.sum()
    pad = np.pad(a.astype(np.float32), ((r, r), (r, r)), mode="edge")
    tmp = np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 1, pad)
    return np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 0, tmp)


def lstar_stats(L, mask=None):
    v = L[mask] if mask is not None else L.ravel()
    return {
        "p5": float(np.percentile(v, 5)),
        "p25": float(np.percentile(v, 25)),
        "p50": float(np.percentile(v, 50)),
        "p75": float(np.percentile(v, 75)),
        "p95": float(np.percentile(v, 95)),
        "span_p95_p5": float(np.percentile(v, 95) - np.percentile(v, 5)),
        "mean": float(v.mean()),
        "std": float(v.std()),
        "flat_pm5": float(np.mean(np.abs(v - np.median(v)) <= 5.0)),
    }


def local_contrast(L, sigma=8):
    return float(np.std(L - gaussian_blur_np(L.astype(np.float32), sigma)))


def chroma(rgb):
    return np.max(rgb, axis=-1) - np.min(rgb, axis=-1)


def ground_mask(rgb, L, exclude_center=True):
    sat = chroma(rgb)
    m = (sat < 0.16) & (L > 8.0) & (L < 92.0)
    h, w = L.shape
    edge = np.zeros_like(m)
    edge[30:h - 30, 120:w - 120] = True
    m &= edge
    if exclude_center:
        m[310:445, 545:745] = False     # 玩家车（含奶油色驾驶室）
    return m


def thumb_lstar(path, size=(320, 180)):
    im = Image.open(path).convert("RGB").resize(size, Image.BILINEAR)
    return srgb_to_lstar(np.asarray(im, dtype=np.float32) / 255.0)


def bandpass(sub, fps, lo=0.10, hi=3.0):
    n = sub.shape[0]
    t = np.linspace(-1, 1, n, dtype=np.float32)
    mean = sub.mean(axis=0)
    slope = (sub * t[:, None, None]).mean(axis=0) / max((t * t).mean(), 1e-6)
    d = sub - mean[None] - slope[None] * t[:, None, None]
    F = np.fft.rfft(d, axis=0)
    freqs = np.fft.rfftfreq(n, 1.0 / fps)
    F *= ((freqs >= lo) & (freqs <= hi))[:, None, None]
    return np.fft.irfft(F, n=n, axis=0), d


def autocorr(x, max_lag):
    x = x - x.mean()
    v = np.correlate(x, x, mode="full")[len(x) - 1:]
    return v / max(v[0], 1e-12)


def temporal_metrics(frames, mask, fps=FPS):
    gray = frames.mean(axis=-1)
    bp, _ = bandpass(gray, fps)
    mean_lum = float(gray[:, mask].mean())
    std_map = bp.std(axis=0)
    rel_std = float(std_map[mask].mean() / max(mean_lum, 1e-4))
    diffs = np.abs(np.diff(bp, axis=0)).mean(axis=(1, 2))
    series = bp[:, mask].mean(axis=1)
    series = series - series.mean()
    ac = autocorr(series, len(series) // 2)
    tau = None
    for lag in range(1, len(ac)):
        if ac[lag] < 1.0 / math.e:
            tau = lag / fps
            break
    ac_peak = 0.0
    for lag in range(int(1.0 * fps), min(int(4.0 * fps), len(ac) - 1)):
        ac_peak = max(ac_peak, abs(float(ac[lag])))
    h, w = mask.shape
    psds = []
    th, tw = h // 4, w // 4
    for ty in range(0, h - th + 1, th):
        for tx in range(0, w - tw + 1, tw):
            m = mask[ty:ty + th, tx:tx + tw]
            if m.mean() < 0.4:
                continue
            s = bp[:, ty:ty + th, tx:tx + tw].mean(axis=(1, 2))
            if s.std() < 1e-7:
                continue
            s = (s - s.mean()) * np.hanning(len(s))
            psds.append(np.abs(np.fft.rfft(s)) ** 2)
    f = np.fft.rfftfreq(len(frames), 1.0 / fps)
    band = (f >= 0.12) & (f <= 3.0)
    pk_hz = float(f[band][np.argmax(np.mean(psds, axis=0)[band])]) if psds else 0.0
    return {
        "frames": int(len(frames)),
        "rel_bandpass_std_pct": rel_std * 100,
        "frame_diff_per_s_pct": float(diffs.mean() * fps * 100),
        "corr_time_s": tau,
        "ac_local_peak_1_4s": ac_peak,
        "psd_peak_hz": pk_hz,
    }


def tmap_stats(path):
    im = Image.open(path).convert("RGBA")
    t = np.asarray(im, dtype=np.float32)[..., 3] / 255.0
    return {
        "p10": float(np.percentile(t, 10)),
        "p50": float(np.percentile(t, 50)),
        "p90": float(np.percentile(t, 90)),
        "clear_gt_0.70": float(np.mean(t > 0.70)),
        "thin_0.35_0.70": float(np.mean((t >= 0.35) & (t <= 0.70))),
        "dense_lt_0.35": float(np.mean(t < 0.35)),
    }


def roi_rect(meta, rx0, rx1, rz0, rz1, size=(1280, 720)):
    """世界 (x,z) 相对玩家 → 俯视屏幕像素。相机北朝上：u=+x，v=+z。"""
    w, h = size
    cam_h = float(meta["camera_y"]) - 0.035
    fov = float(meta["camera_fov"])
    ppm = (h / 2.0) / (cam_h * math.tan(math.radians(fov) / 2.0))
    px, pz = meta["player_a"]
    u0 = int(round(w / 2.0 + (px + rx0 - px) * ppm))
    u1 = int(round(w / 2.0 + (px + rx1 - px) * ppm))
    v0 = int(round(h / 2.0 + (pz + rz0 - pz) * ppm))
    v1 = int(round(h / 2.0 + (pz + rz1 - pz) * ppm))
    return max(u0, 0), max(v0, 0), min(u1, w), min(v1, h), ppm


def wake_metrics():
    meta_path = ROOT / "rework_s_meta.json"
    if not meta_path.exists():
        return {}
    meta = json.loads(meta_path.read_text())
    wm = meta["wake"]
    a = srgb_to_lstar(load_rgb(ROOT / "02_topdown_wake.png"))
    b = srgb_to_lstar(load_rgb(ROOT / "02b_topdown_wake_ref.png"))
    # 车后 6.5–9.5m、横向 ±1.5m（尾流核心 0.45–0.95R）；避开车身与参考车静止排除半径。
    u0, v0, u1, v1, ppm = roi_rect(wm, -9.5, -6.5, -1.5, 1.5)
    wake_a = a[v0:v1, u0:u1]
    wake_b = b[v0:v1, u0:u1]
    # 对照：车头前 5–8m（同一参考车、同一环境；应≈0）。
    c0, cv0, c1, cv1, _ = roi_rect(wm, 5.0, 8.0, -1.5, 1.5)
    ctrl_a = a[cv0:cv1, c0:c1]
    ctrl_b = b[cv0:cv1, c0:c1]
    delta = float(np.median(wake_a) - np.median(wake_b))
    return {
        "roi_px": [int(u0), int(v0), int(u1), int(v1)],
        "px_per_m": float(ppm),
        "wake_median_L_a": float(np.median(wake_a)),
        "wake_median_L_b": float(np.median(wake_b)),
        "delta_L_median": delta,
        "wake_p10_L": float(np.percentile(wake_a, 10)),
        "ref_p10_L": float(np.percentile(wake_b, 10)),
        "wake_local_contrast_s4": local_contrast(wake_a, 4),
        "control_delta_L_median": float(np.median(ctrl_a) - np.median(ctrl_b)),
        "player_a": wm["player_a"],
        "player_b": wm["player_b"],
    }


def make_comparisons():
    before_dir = ROOT / "before"
    new_top = ROOT / "01_topdown_still.png"
    new_wake = ROOT / "02_topdown_wake.png"
    old_top = before_dir / "02_static_topdown_t0.png"
    old_wake = before_dir / "05_wake5_topdown.png"

    def sbs(a, b, out, la, lb):
        ia = Image.open(a).convert("RGB").resize((640, 360), Image.LANCZOS)
        ib = Image.open(b).convert("RGB").resize((640, 360), Image.LANCZOS)
        canvas = Image.new("RGB", (1280, 386), (18, 22, 22))
        canvas.paste(ia, (0, 26))
        canvas.paste(ib, (640, 26))
        d = ImageDraw.Draw(canvas)
        d.text((8, 6), la, fill=(220, 228, 226))
        d.text((648, 6), lb, fill=(220, 228, 226))
        canvas.save(out)

    if old_top.exists() and new_top.exists():
        sbs(old_top, new_top, ROOT / "cmp_topdown_before_after.png",
            "before: T-003 topdown (debug-free)", "after: S rework topdown 23.5m")
    if old_wake.exists() and new_wake.exists():
        sbs(old_wake, new_wake, ROOT / "cmp_wake_before_after.png",
            "before: T-003 5 m/s wake", "after: S rework 5 m/s wake")

    # 25% 缩略图对比（320×180）：上排俯视，下排尾流；左 before，右 after。
    if old_top.exists() and new_top.exists() and old_wake.exists() and new_wake.exists():
        canvas = Image.new("RGB", (640, 386), (18, 22, 22))
        for col, p in enumerate([old_top, new_top]):
            canvas.paste(Image.open(p).convert("RGB").resize((320, 180), Image.LANCZOS),
                         (col * 320, 26))
        for col, p in enumerate([old_wake, new_wake]):
            canvas.paste(Image.open(p).convert("RGB").resize((320, 180), Image.LANCZOS),
                         (col * 320, 206))
        d = ImageDraw.Draw(canvas)
        d.text((8, 6), "25% thumbnails  |  before (left)  vs  S rework (right)  |  top: topdown, bottom: wake",
               fill=(220, 228, 226))
        canvas.save(ROOT / "thumb25_compare.png")


def main():
    out = {"gates": {}, "images": {}}
    still_path = ROOT / "01_topdown_still.png"
    if still_path.exists():
        rgb = load_rgb(still_path)
        L = srgb_to_lstar(rgb)
        m = ground_mask(rgb, L)
        tL = thumb_lstar(still_path)
        out["images"]["01_topdown_still"] = {
            "frame": lstar_stats(L),
            "ground": lstar_stats(L, m),
            "ground_px": int(m.sum()),
            "frame_local_contrast_s8": local_contrast(L, 8),
            "ground_local_contrast_s8": float(
                np.std(L[m] - gaussian_blur_np(L.astype(np.float32), 8)[m])),
            "thumb25_local_contrast_s8": local_contrast(tL, 8),
            "thumb25_span_p95_p5": float(np.percentile(tL, 95) - np.percentile(tL, 5)),
        }
    if (ROOT / "03_tmap_still.png").exists():
        out["tmap_still"] = tmap_stats(ROOT / "03_tmap_still.png")
    if (ROOT / "04_tmap_wake.png").exists():
        out["tmap_wake"] = tmap_stats(ROOT / "04_tmap_wake.png")

    files = sorted(glob.glob(str(STATIC_DIR / "s_*.png")))
    if len(files) >= 100:
        frames = np.stack([load_rgb(f, (640, 360)) for f in files])
        mean_rgb = frames.mean(axis=0)
        Lm = srgb_to_lstar(mean_rgb)
        h, w = Lm.shape
        mask = (chroma(mean_rgb) < 0.16) & (Lm > 8.0) & (Lm < 92.0)
        edge = np.zeros_like(mask)
        edge[20:h - 20, 60:w - 60] = True
        mask &= edge
        out["static_10s"] = temporal_metrics(frames, mask)

    wake = wake_metrics()
    if wake:
        out["wake_5ms"] = wake

    # S 门槛（brief §8 S 行）：俯视 p5–p95 ≥18、局部对比 ≥5、带通 std ≥3%、
    # 25% 缩略图 ≥8、5 m/s 尾流 ΔL* ≤−4。
    g = out["gates"]
    if "01_topdown_still" in out["images"]:
        im = out["images"]["01_topdown_still"]
        g["p5_p95_ge_18"] = bool(im["ground"]["span_p95_p5"] >= 18.0)
        g["local_contrast_ge_5"] = bool(im["frame_local_contrast_s8"] >= 5.0)
        g["thumb25_ge_8"] = bool(im["thumb25_local_contrast_s8"] >= 8.0)
        g["flat_pm5_le_55"] = bool(im["ground"]["flat_pm5"] <= 0.55)
    if "static_10s" in out:
        g["bandpass_std_ge_3pct"] = bool(out["static_10s"]["rel_bandpass_std_pct"] >= 3.0)
    if wake:
        g["wake_delta_le_minus4"] = bool(wake["delta_L_median"] <= -4.0)
    out["gates"]["all_s_pass"] = bool(all(g.values())) if g else False

    (ROOT / "measurements.json").write_text(
        json.dumps(out, indent=2, ensure_ascii=False))
    make_comparisons()
    print(json.dumps(out, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
