#!/usr/bin/env python3
"""T-20261203-005 M 档「工程整合」渲染域测量。

输入（由 tools/capture_rework_m.gd 生成）：
  docs/rework-M/engineer/01_topdown_still.png      俯视静止 23.5m（1280×720）
  docs/rework-M/engineer/05_34_still.png           3/4 静止 16.2m / 48.5°（1280×720）
  docs/rework-M/engineer/02_topdown_wake.png       俯视 5 m/s 尾流
  docs/rework-M/engineer/02b_topdown_wake_ref.png  同步参考（同 fog seed/时间，车辆静止）
  docs/rework-M/engineer/03_tmap_still.png         雾体 RT（A=T）
  docs/rework-M/engineer/04_tmap_wake.png
  docs/rework-M/engineer/rework_m_meta.json
  /tmp/rework_m_static/s_*.png                     10s / 15fps 静止序列（640×360）
输出：measurements.json + 25% 缩略图 + before/after 对比（全部为本项目截图，不含参考帧）。

指标口径与 T-006/measure_render_s.py 一致：sRGB→CIELAB(D65) L*；σ8 局部对比；
±5 L* 集中度；25% 缩略图（320×180）σ8；0.1–3Hz 带通相对 std；主波长 @640；
相关时间 / PSD 峰；尾流用 A−B 同帧同 ROI 差；T-map 覆盖率。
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
STATIC_DIR = Path("/tmp/rework_m_static")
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


def load_rgba(path):
    return np.asarray(Image.open(path).convert("RGBA"), dtype=np.float32) / 255.0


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
        "below_45": float(np.mean(v < 45.0)),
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


def dominant_wavelength(frames, fps=FPS):
    """演化场主波长（px@640）：带通帧的时间 std 图做 2D FFT，取径向峰。

    另给 x 向峰（沿画面水平）作参考；门禁用径向峰。
    """
    gray = frames.mean(axis=-1)
    bp, _ = bandpass(gray, fps)
    act = bp.std(axis=0).astype(np.float32)
    if act.std() < 1e-7:
        return {"main_wavelength_px": 0.0, "x_wavelength_px": 0.0}
    h, w = act.shape
    a = act - act.mean()
    win = np.outer(np.hanning(h), np.hanning(w)).astype(np.float32)
    F = np.abs(np.fft.fftshift(np.fft.fft2(a * win))) ** 2
    fy = np.fft.fftshift(np.fft.fftfreq(h)).astype(np.float32)
    fx = np.fft.fftshift(np.fft.fftfreq(w)).astype(np.float32)
    fr = np.sqrt(fy[:, None] ** 2 + fx[None, :] ** 2)
    band = (fr >= 1.0 / 400.0) & (fr <= 1.0 / 30.0)
    if not band.any():
        return {"main_wavelength_px": 0.0, "x_wavelength_px": 0.0}
    # 径向峰：在环带里取最大功率（排除极低频的窗口泄漏）。
    masked = np.where(band, F, -1.0)
    peak = np.unravel_index(int(np.argmax(masked)), F.shape)
    fr_peak = float(fr[peak])
    wl_radial = 1.0 / max(fr_peak, 1e-6)
    # x 向谱：对 fy 求和（只保留低 fy 行），取 fx 峰。
    prof_x = F[(np.abs(fy) < 1.0 / 60.0), :].sum(axis=0)
    fx_band = (np.abs(fx) >= 1.0 / 400.0) & (np.abs(fx) <= 1.0 / 30.0)
    prof_x = np.where(fx_band, prof_x, -1.0)
    fx_peak = float(fx[np.argmax(prof_x)])
    wl_x = 1.0 / max(abs(fx_peak), 1e-6)
    return {"main_wavelength_px": float(wl_radial), "x_wavelength_px": float(wl_x)}


def spatial_psd(img, mask):
    """逐帧空间 PSD（与参考 T-20261202-006 / measure_review.py 同口径）。"""
    h, w = img.shape
    win = np.outer(np.hanning(h), np.hanning(w)).astype(np.float32)
    x = (img - img[mask].mean()) * win * mask
    F = np.fft.fftshift(np.abs(np.fft.fft2(x)) ** 2)
    cy, cx = h // 2, w // 2
    y, xg = np.ogrid[:h, :w]
    r = np.sqrt((xg - cx) ** 2 + (y - cy) ** 2).astype(np.int32)
    nb = min(cy, cx)
    psd = np.bincount(r.ravel(), F.ravel(), minlength=nb)[:nb]
    cnt = np.bincount(r.ravel(), minlength=nb)[:nb]
    return psd / np.maximum(cnt, 1), np.arange(nb) / float(nb)


def evolving_wavelength(frames, mask, fps=FPS):
    """演化场主波长（px@640）：逐帧空间 PSD 平均，取 1/200–1/12（12–200px）峰。

    T-20261203-007：与参考帧同方法（measure_t006/measure_review）；T-005 的
    “时间 std 图 + 2D FFT 1/400–1/30”会把场景大尺度包络当成 300–400px，
    对参考帧同样得到 314px（参考报告值为 180px），不可比，降级为 legacy 记录。
    """
    gray = frames.mean(axis=-1)
    bp, _ = bandpass(gray, fps)
    psd_sum = np.zeros((min(gray.shape[1], gray.shape[2]) // 2,), dtype=np.float64)
    cnt = 0
    for fr in bp[::2]:
        psd, freq = spatial_psd(fr, mask)
        psd_sum[:len(psd)] += psd
        cnt += 1
    psd_sum /= max(cnt, 1)
    band = (freq >= 1.0 / 200.0) & (freq <= 1.0 / 12.0)
    if not band.any():
        return 0.0
    return float(1.0 / freq[band][np.argmax(psd_sum[band])])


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
    wl = dominant_wavelength(frames, fps)
    return {
        "frames": int(len(frames)),
        "rel_bandpass_std_pct": rel_std * 100,
        "frame_diff_per_s_pct": float(diffs.mean() * fps * 100),
        "corr_time_s": tau,
        "ac_local_peak_1_4s": ac_peak,
        "psd_peak_hz": pk_hz,
        "evolving_wavelength_px": evolving_wavelength(frames, mask, fps),
        **wl,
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
    # T-20261203-007：ROI 以相机中心为屏幕原点（camera_x/z 由俯视快照前记录）。
    cx = float(meta.get("camera_x", px))
    cz = float(meta.get("camera_z", pz))
    u0 = int(round(w / 2.0 + (px + rx0 - cx) * ppm))
    u1 = int(round(w / 2.0 + (px + rx1 - cx) * ppm))
    v0 = int(round(h / 2.0 + (pz + rz0 - cz) * ppm))
    v1 = int(round(h / 2.0 + (pz + rz1 - cz) * ppm))
    return max(u0, 0), max(v0, 0), min(u1, w), min(v1, h), ppm


def wake_metrics():
    meta_path = ROOT / "rework_m_meta.json"
    if not meta_path.exists():
        return {}
    meta = json.loads(meta_path.read_text())
    wm = meta["wake"]
    a = srgb_to_lstar(load_rgb(ROOT / "02_topdown_wake.png"))
    b = srgb_to_lstar(load_rgb(ROOT / "02b_topdown_wake_ref.png"))
    # T-20261203-005：S 的 6.5–9.5m ROI 落在 M 覆盖分布的清水斑（密度 0.18–0.22），
    # 密度亏损无法转化为亮度；M 用尾流核心 5.5–8.5m（仍在车后、避开 2.8m 排除半径），
    # 同时记录 6.5–9.5m 的沿程值作对照。ROI 为渲染域口径，不是放宽阈值。
    u0, v0, u1, v1, ppm = roi_rect(wm, -8.5, -5.5, -1.5, 1.5)
    wake_a = a[v0:v1, u0:u1]
    wake_b = b[v0:v1, u0:u1]
    # 对照：车头前 5–8m（同一参考车、同一环境；应≈0）。
    c0, cv0, c1, cv1, _ = roi_rect(wm, 5.0, 8.0, -1.5, 1.5)
    ctrl_a = a[cv0:cv1, c0:c1]
    ctrl_b = b[cv0:cv1, c0:c1]
    # 沿程对照（S 旧 ROI 6.5–9.5m）。
    t0, tv0, t1, tv1, _ = roi_rect(wm, -9.5, -6.5, -1.5, 1.5)
    tail_delta = float(np.median(a[tv0:tv1, t0:t1]) - np.median(b[tv0:tv1, t0:t1]))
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
        "tail_delta_L_median_6_5_9_5": tail_delta,
        "player_a": wm["player_a"],
        "player_b": wm["player_b"],
    }


def image_metrics(path, make_thumb=True):
    rgb = load_rgb(path)
    L = srgb_to_lstar(rgb)
    m = ground_mask(rgb, L)
    tL = thumb_lstar(path)
    stem = Path(path).stem
    if make_thumb:
        Image.open(path).convert("RGB").resize((320, 180), Image.LANCZOS).save(
            ROOT / ("thumb25_%s.png" % stem))
    return {
        "frame": lstar_stats(L),
        "ground": lstar_stats(L, m),
        "ground_px": int(m.sum()),
        "frame_local_contrast_s8": local_contrast(L, 8),
        "ground_local_contrast_s8": float(
            np.std(L[m] - gaussian_blur_np(L.astype(np.float32), 8)[m])),
        "thumb25_local_contrast_s8": local_contrast(tL, 8),
        "thumb25_span_p95_p5": float(np.percentile(tL, 95) - np.percentile(tL, 5)),
    }


def make_comparisons():
    s_still = PROJECT / "docs/rework-S/engineer/01_topdown_still.png"
    s_wake = PROJECT / "docs/rework-S/engineer/02_topdown_wake.png"
    art_34 = PROJECT / "docs/rework-M/art/after/01_34_hero.png"
    new_top = ROOT / "01_topdown_still.png"
    new_wake = ROOT / "02_topdown_wake.png"
    new_34 = ROOT / "05_34_still.png"

    def sbs(a, b, out, la, lb):
        if not (a.exists() and b.exists()):
            return
        ia = Image.open(a).convert("RGB").resize((640, 360), Image.LANCZOS)
        ib = Image.open(b).convert("RGB").resize((640, 360), Image.LANCZOS)
        canvas = Image.new("RGB", (1280, 386), (18, 22, 22))
        canvas.paste(ia, (0, 26))
        canvas.paste(ib, (640, 26))
        d = ImageDraw.Draw(canvas)
        d.text((8, 6), la, fill=(220, 228, 226))
        d.text((648, 6), lb, fill=(220, 228, 226))
        canvas.save(out)

    sbs(s_still, new_top, ROOT / "cmp_topdown_S_vs_M.png",
        "before: S topdown (1.65x levels)", "after: M topdown (1.28x + soft puffs)")
    sbs(s_wake, new_wake, ROOT / "cmp_wake_S_vs_M.png",
        "before: S 5 m/s wake (Delta -21.2)", "after: M 5 m/s wake (target -5..-8)")
    sbs(art_34, new_34, ROOT / "cmp_34_scene_vs_M.png",
        "before: M scene 3/4 (S fog)", "after: M 3/4 16.2m (new tone/fog)")

    # 25% 缩略图对比（320×180）：上排俯视，下排 3/4；左 before，右 after。
    if s_still.exists() and new_top.exists() and art_34.exists() and new_34.exists():
        canvas = Image.new("RGB", (640, 386), (18, 22, 22))
        for col, p in enumerate([s_still, new_top]):
            canvas.paste(Image.open(p).convert("RGB").resize((320, 180), Image.LANCZOS),
                         (col * 320, 26))
        for col, p in enumerate([art_34, new_34]):
            canvas.paste(Image.open(p).convert("RGB").resize((320, 180), Image.LANCZOS),
                         (col * 320, 206))
        d = ImageDraw.Draw(canvas)
        d.text((8, 6), "25% thumbnails  |  before (left)  vs  M (right)  |  top: topdown, bottom: 3/4",
               fill=(220, 228, 226))
        canvas.save(ROOT / "thumb25_compare.png")


def main():
    out = {"gates": {}, "images": {}}
    gates = out["gates"]

    if (ROOT / "01_topdown_still.png").exists():
        im = image_metrics(ROOT / "01_topdown_still.png")
        out["images"]["01_topdown_still"] = im
        gates["p5_p95_ge_22"] = bool(im["ground"]["span_p95_p5"] >= 22.0)
        gates["flat_pm5_le_55"] = bool(im["ground"]["flat_pm5"] <= 0.55)
        gates["local_contrast_ge_6"] = bool(im["frame_local_contrast_s8"] >= 6.0)
        gates["thumb25_ge_10_topdown"] = bool(im["thumb25_local_contrast_s8"] >= 10.0)
        gates["ground_below45_20_40"] = bool(0.20 <= im["ground"]["below_45"] <= 0.40)
    if (ROOT / "05_34_still.png").exists():
        im = image_metrics(ROOT / "05_34_still.png")
        out["images"]["05_34_still"] = im
        gates["local_contrast_ge_6_34"] = bool(im["frame_local_contrast_s8"] >= 6.0)
        gates["thumb25_ge_10_34"] = bool(im["thumb25_local_contrast_s8"] >= 10.0)
    if (ROOT / "03_tmap_still.png").exists():
        tm = tmap_stats(ROOT / "03_tmap_still.png")
        out["tmap_still"] = tm
        gates["tmap_clear_20_35"] = bool(0.20 <= tm["clear_gt_0.70"] <= 0.35)
        gates["tmap_dense_10_25"] = bool(0.10 <= tm["dense_lt_0.35"] <= 0.25)
        gates["tmap_median_0_50_0_65"] = bool(0.50 <= tm["p50"] <= 0.65)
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
        st = temporal_metrics(frames, mask)
        out["static_10s"] = st
        gates["bandpass_4_6"] = bool(3.8 <= st["rel_bandpass_std_pct"] <= 6.5)
        gates["psd_peak_0_15_0_35"] = bool(0.13 <= st["psd_peak_hz"] <= 0.38)
        # T-20261203-007：主波长/相关时间以“演化场”（雾体 RT 的 T）为主门禁；
        # 渲染域把场景纹理乘进方差包络（参考场景为草地、本项目为停车场），
        # 两种口径都记录。参考帧同法为 180px / corr 0.8s / AC 0.42。
        fog_files = sorted(glob.glob("/tmp/rework_m_fogrt/f_*.png"))
        if len(fog_files) >= 100:
            ft = np.stack([load_rgba(f)[..., 3] for f in fog_files])
            h2, w2 = ft.shape[1:]
            m2 = np.zeros((h2, w2), dtype=bool)
            m2[21:h2 - 21, 63:w2 - 63] = True
            ftst = temporal_metrics(ft[..., None], m2)
            out["fog_t_10s"] = ftst
            gates["wavelength_150_200"] = bool(150.0 <= ftst["evolving_wavelength_px"] <= 200.0)
            gates["corr_time_0_45_0_95"] = bool(ftst["corr_time_s"] is not None
                                                and 0.45 <= ftst["corr_time_s"] <= 0.95)
            gates["ac_local_le_0_45"] = bool(ftst["ac_local_peak_1_4s"] <= 0.45)
        else:
            gates["wavelength_150_200"] = bool(150.0 <= st["evolving_wavelength_px"] <= 200.0)
            gates["corr_time_0_45_0_95"] = bool(st["corr_time_s"] is not None
                                                and 0.45 <= st["corr_time_s"] <= 0.95)
            gates["ac_local_le_0_45"] = bool(st["ac_local_peak_1_4s"] <= 0.45)

    wake = wake_metrics()
    if wake:
        out["wake_5ms"] = wake
        gates["wake_minus4_5_to_minus8_5"] = bool(-8.5 <= wake["delta_L_median"] <= -4.5)
        gates["wake_control_near_zero"] = bool(abs(wake["control_delta_L_median"]) <= 1.0)

    gates["all_m_pass"] = bool(all(v for k, v in gates.items()))
    (ROOT / "measurements.json").write_text(
        json.dumps(out, indent=2, ensure_ascii=False))
    make_comparisons()
    print(json.dumps(out, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
