#!/usr/bin/env python3
"""T-20261202-006 art-review measurements.

Reference frames stay in /tmp. Outputs JSON + small charts only.
"""
import glob
import json
import math

import numpy as np
from PIL import Image

OUT = "/tmp/art_review_006"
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
    if sigma <= 0:
        return a
    r = int(math.ceil(3 * sigma))
    x = np.arange(-r, r + 1, dtype=np.float32)
    k = np.exp(-0.5 * (x / sigma) ** 2)
    k /= k.sum()
    pad = np.pad(a.astype(np.float32), ((r, r), (r, r)), mode="edge")
    tmp = np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 1, pad)
    out = np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 0, tmp)
    return out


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
    }


def local_contrast(L, sigma=8):
    blur = gaussian_blur_np(L.astype(np.float32), sigma)
    return float(np.std(L - blur))


def flat_fraction(L, mask, half=5.0):
    v = L[mask] if mask is not None else L.ravel()
    med = np.median(v)
    return float(np.mean(np.abs(v - med) <= half))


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


def spatial_psd(img, mask):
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
    psd = psd / np.maximum(cnt, 1)
    freq = np.arange(nb) / float(nb)
    return psd, freq


def temporal_metrics(frames, mask, fps=15.0, label=""):
    gray = frames.mean(axis=-1)
    bp, detr = bandpass(gray, fps)
    mean_lum = float(gray[:, mask].mean())
    std_map = bp.std(axis=0)
    rel_std = float(std_map[mask].mean() / max(mean_lum, 1e-4))
    diffs = np.abs(np.diff(bp, axis=0)).mean(axis=(1, 2))
    frame_diff = float(diffs.mean() * fps)
    series = bp[:, mask].mean(axis=1)
    series = series - series.mean()
    ac = autocorr(series, len(series) // 2)
    tau = None
    for lag in range(1, len(ac)):
        if ac[lag] < 1.0 / math.e:
            tau = lag / fps
            break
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
    if psds:
        psd = np.mean(np.array(psds), axis=0)
        pk_hz = float(f[band][np.argmax(psd[band])])
    else:
        pk_hz = 0.0
    psd_sum = np.zeros((min(h, w) // 2,), dtype=np.float64)
    cnt = 0
    for fr in bp[::2]:
        psd, freq = spatial_psd(fr, mask)
        psd_sum[: len(psd)] += psd
        cnt += 1
    psd_sum /= max(cnt, 1)
    freq = np.arange(len(psd_sum)) / float(len(psd_sum))
    band2 = (freq >= 1.0 / 200.0) & (freq <= 1.0 / 12.0)
    pk_wave = float(1.0 / freq[band2][np.argmax(psd_sum[band2])]) if band2.any() else 0.0
    bmid = (freq >= 1.0 / 90.0) & (freq <= 1.0 / 60.0)
    mid_frac = float(psd_sum[bmid].sum() / max(psd_sum[band2].sum(), 1e-9))
    ac_peak = 0.0
    for lag in range(int(1.0 * fps), min(int(4.0 * fps), len(ac) - 1)):
        ac_peak = max(ac_peak, abs(float(ac[lag])))
    lag = int(0.5 * fps)
    d = np.abs(gray[lag:] - gray[:-lag])
    raw_diff = float(d.mean() * 100.0)
    raw_p95 = float(np.percentile(d, 95) * 100.0)
    return {
        "label": label,
        "frames": int(len(frames)),
        "mean_lum_0_1": mean_lum,
        "rel_bandpass_std_pct": rel_std * 100,
        "frame_diff_per_s_pct": frame_diff * 100,
        "corr_time_s": tau,
        "ac_local_peak": ac_peak,
        "psd_peak_hz": pk_hz,
        "evolving_wavelength_px": pk_wave,
        "evolving_wavelength_pct_width": pk_wave / w * 100,
        "midband_60_90px_power_frac": mid_frac,
        "raw_0p5s_mean_abs_diff_pct": raw_diff,
        "raw_0p5s_p95_abs_diff_pct": raw_p95,
    }


def scene_mask_ref(shape, exclude_right=False):
    h, w = shape
    m = np.ones((h, w), dtype=bool)
    m[:, : int(w * 0.205)] = False
    m[: int(h * 0.045), :] = False
    m[int(h * 0.83):, :] = False
    m[: int(h * 0.09), int(w * 0.88):] = False
    if exclude_right:
        m[:, int(w * 0.83):] = False
    return m


def grass_mask(mean_rgb, mask, grad_pct=88):
    r, g, b = mean_rgb[..., 0], mean_rgb[..., 1], mean_rgb[..., 2]
    mx = np.max(mean_rgb, axis=-1)
    mn = np.min(mean_rgb, axis=-1)
    sat = (mx - mn) / np.maximum(mx, 1e-5)
    greenish = (g >= r - 0.005) & (g >= b - 0.005)
    lum = mean_rgb.mean(axis=-1)
    gy, gx = np.gradient(lum)
    grad = np.hypot(gx, gy)
    m = mask & greenish & (sat < 0.38) & (lum > 0.14) & (lum < 0.78) \
        & (grad < np.percentile(grad[mask], grad_pct))
    e = m.copy()
    e[1:-1, 1:-1] = m[1:-1, 1:-1] & m[:-2, 1:-1] & m[2:, 1:-1] & m[1:-1, :-2] & m[1:-1, 2:]
    return e


def kmeans_colors(rgb, mask, k=6, iters=20, seed=3):
    rng = np.random.default_rng(seed)
    x = rgb[mask]
    if len(x) > 60000:
        x = x[rng.choice(len(x), 60000, replace=False)]
    c = x[rng.choice(len(x), k, replace=False)]
    for _ in range(iters):
        d = ((x[:, None, :] - c[None, :, :]) ** 2).sum(axis=-1)
        a = d.argmin(axis=1)
        for j in range(k):
            if (a == j).any():
                c[j] = x[a == j].mean(axis=0)
    d = ((x[:, None, :] - c[None, :, :]) ** 2).sum(axis=-1)
    a = d.argmin(axis=1)
    w = np.array([(a == j).mean() for j in range(k)])
    order = np.argsort(-w)
    return [{"rgb": [round(float(v) * 255, 1) for v in c[j]],
             "hex": "#%02X%02X%02X" % tuple(int(round(float(v) * 255)) for v in c[j]),
             "weight": round(float(w[j]), 3)} for j in order]


base = {}
ours_key = {
    "ours_open_34": f"{OUT}/ours15/o_015.png",
    "ours_topdown_5": f"{OUT}/ours15/o_060.png",
    "ours_low_5": f"{OUT}/ours15/o_105.png",
    "ours_debug_8": f"{OUT}/ours15/o_140.png",
}
for name, path in ours_key.items():
    rgb = load_rgb(path)
    L = srgb_to_lstar(rgb)
    if name == "ours_open_34":
        mask = np.zeros(L.shape, dtype=bool)
        mask[430:700, 60:880] = True
        mask[420:470, 120:360] = False
    elif name in ("ours_topdown_5", "ours_debug_8"):
        mask = np.ones(L.shape, dtype=bool)
        mask[300:410, 600:740] = False
    else:
        mask = np.ones(L.shape, dtype=bool)
        mask[340:460, 440:800] = False
        mask[:250, :] = False
    st = lstar_stats(L, mask)
    st["local_contrast_sigma8"] = local_contrast(L, 8)
    st["flat_frac_pm5L"] = flat_fraction(L, mask, 5)
    st["colors"] = kmeans_colors(rgb, mask, 6)
    base[name] = st

ref_key = {
    "ref_s2_17s": f"{OUT}/ref15/r_0256.png",
    "ref_s4_33s": f"{OUT}/ref15/r_0496.png",
}
for name, path in ref_key.items():
    rgb = load_rgb(path, (640, 360))
    L = srgb_to_lstar(rgb)
    sm = scene_mask_ref(L.shape)
    gm = grass_mask(rgb, sm)
    if gm.sum() < 2000:
        gm = sm
    st = lstar_stats(L, sm)
    st["grass_stats"] = lstar_stats(L, gm)
    st["grass_px"] = int(gm.sum())
    st["local_contrast_sigma8"] = local_contrast(L, 8)
    st["flat_frac_pm5L"] = flat_fraction(L, sm, 5)
    st["colors_scene"] = kmeans_colors(rgb, sm, 6)
    st["colors_grass"] = kmeans_colors(rgb, gm, 4)
    base[name] = st

temporal = {}

files = sorted(glob.glob(f"{OUT}/ours15/o_*.png"))
frames = [load_rgb(f, (640, 360)) for f in files[7:36]]
mask = np.zeros((360, 640), dtype=bool)
mask[215:350, 30:440] = True
temporal["ours_static_34"] = temporal_metrics(np.stack(frames), mask, FPS, "ours static 3/4 0.5-2.4s")

a = load_rgb("/Users/ks_128/Documents/modelfw_demo/godot-interactive-ground-fog/docs/screenshots_perturb_after/02_static_topdown_t0.png", (640, 360))
b = load_rgb("/Users/ks_128/Documents/modelfw_demo/godot-interactive-ground-fog/docs/screenshots_perturb_after/03_static_topdown_t1.png", (640, 360))
d = np.abs(a.mean(-1) - b.mean(-1))
m2 = np.ones((360, 640), dtype=bool)
m2[:, :120] = False
m2[:40, :] = False
temporal["ours_static_topdown_0p5s_pair"] = {
    "mean_abs_diff_pct": float(d[m2].mean() * 100),
    "p95_abs_diff_pct": float(np.percentile(d[m2], 95) * 100),
    "frac_gt_1pct": float(np.mean(d[m2] > 0.01)),
    "frac_gt_2pct": float(np.mean(d[m2] > 0.02)),
    "frac_gt_4pct": float(np.mean(d[m2] > 0.04)),
}

ref_files = sorted(glob.glob(f"{OUT}/ref15/r_*.png"))
for label, t0, t1, right in (("ref_s2_grass", 15.5, 21.0, False), ("ref_s4_grass", 30.5, 39.0, False)):
    i0, i1 = int(t0 * FPS), int(t1 * FPS)
    fr = [load_rgb(f, (640, 360)) for f in ref_files[i0:i1]]
    arr = np.stack(fr)
    sm = scene_mask_ref((360, 640), right)
    gm = grass_mask(arr.mean(axis=0), sm)
    if gm.sum() < 2000:
        gm = sm
    temporal[label] = temporal_metrics(arr, gm, FPS, label)
    temporal[label]["grass_px"] = int(gm.sum())

ia = int(33.0 * FPS)
ib = int(33.5 * FPS)
fa = load_rgb(ref_files[ia], (640, 360))
fb = load_rgb(ref_files[ib], (640, 360))
sm = scene_mask_ref((360, 640))
gm = grass_mask((fa + fb) / 2, sm)
d = np.abs(fa.mean(-1) - fb.mean(-1))
temporal["ref_s4_0p5s_pair"] = {
    "mean_abs_diff_pct": float(d[gm].mean() * 100),
    "p95_abs_diff_pct": float(np.percentile(d[gm], 95) * 100),
    "frac_gt_1pct": float(np.mean(d[gm] > 0.01)),
    "frac_gt_2pct": float(np.mean(d[gm] > 0.02)),
    "frac_gt_4pct": float(np.mean(d[gm] > 0.04)),
    "grass_px": int(gm.sum()),
}

low = load_rgb(f"{OUT}/ours15/o_105.png")
L = srgb_to_lstar(low)
prof = L.mean(axis=1)
k = np.ones(9) / 9.0
prof_s = np.convolve(prof, k, mode="same")
der = np.abs(np.diff(prof_s))
dy = der[10:-10]
bands = {
    "profile_p10_p90_L": [float(np.percentile(prof, 10)), float(np.percentile(prof, 90))],
    "profile_span_L": float(np.percentile(prof, 90) - np.percentile(prof, 10)),
    "max_adjacent_step_L": float(dy.max()),
    "max_step_y": int(np.argmax(dy) + 10),
    "steps_gt_2L_count": int(np.sum(dy > 2.0)),
    "steps_gt_3L_count": int(np.sum(dy > 3.0)),
}

top = load_rgb(f"{OUT}/ours15/o_060.png")
Lt = srgb_to_lstar(top)
wake_roi = Lt[400:620, 600:750]
amb_l = Lt[400:620, 300:500]
amb_r = Lt[400:620, 800:1000]
wake = {
    "wake_mean_L": float(wake_roi.mean()),
    "ambient_left_mean_L": float(amb_l.mean()),
    "ambient_right_mean_L": float(amb_r.mean()),
    "delta_vs_ambient_avg": float(wake_roi.mean() - (amb_l.mean() + amb_r.mean()) / 2),
    "wake_p10_L": float(np.percentile(wake_roi, 10)),
    "ambient_p10_L": float(np.percentile(np.concatenate([amb_l.ravel(), amb_r.ravel()]), 10)),
    "wake_local_contrast": local_contrast(wake_roi, 4),
    "ambient_local_contrast": local_contrast(np.concatenate([amb_l, amb_r], axis=1), 4),
}

top5 = load_rgb("/Users/ks_128/Documents/modelfw_demo/godot-interactive-ground-fog/docs/screenshots_perturb_after/05_wake5_topdown.png")
Lt5 = srgb_to_lstar(top5)
wake5 = {
    "wake_roi_mean_L": float(Lt5[400:620, 600:750].mean()),
    "side_roi_mean_L": float((Lt5[400:620, 300:500].mean() + Lt5[400:620, 800:1000].mean()) / 2),
    "delta_L": float(Lt5[400:620, 600:750].mean() - (Lt5[400:620, 300:500].mean() + Lt5[400:620, 800:1000].mean()) / 2),
}

out = {
    "base_look": base,
    "temporal": temporal,
    "low_banding": bands,
    "wake_5ms": wake,
    "wake_5ms_screenshot": wake5,
}
with open(f"{OUT}/measurements.json", "w") as f:
    json.dump(out, f, indent=2, ensure_ascii=False)
print(json.dumps(out, indent=2, ensure_ascii=False))
