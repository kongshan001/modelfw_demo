#!/usr/bin/env python3
"""T-20261203-006 AD independent re-review of M-grade.

Reference frames stay in /tmp (never committed). Outputs JSON + crops under
/tmp/art_review_007; only project-side crops/charts are copied to the repo.
"""
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

PROJ = Path("/Users/ks_128/Documents/modelfw_demo/godot-interactive-ground-fog")
ENG = PROJ / "docs/rework-M/engineer"
OUT = Path("/tmp/art_review_007")
REF = Path("/tmp/art_review_006/ref")
FPS = 15.0

for _d in (OUT, OUT / "cmp", OUT / "crops", OUT / "film15"):
    _d.mkdir(parents=True, exist_ok=True)
if not ((REF / "s4_04.png").exists() and (REF / "s2_04.png").exists()):
    raise SystemExit(
        f"Reference frames not found under {REF}. "
        "This script needs s4_04.png / s2_04.png for the reference columns; "
        "extract them locally (never commit) or run the project-only sections."
    )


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


def gaussian_blur(a, sigma):
    r = int(math.ceil(3 * sigma))
    x = np.arange(-r, r + 1, dtype=np.float32)
    k = np.exp(-0.5 * (x / sigma) ** 2)
    k /= k.sum()
    pad = np.pad(a.astype(np.float32), ((r, r), (r, r)), mode="edge")
    tmp = np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 1, pad)
    return np.apply_along_axis(lambda v: np.convolve(v, k, mode="valid"), 0, tmp)


def lstar_stats(L, mask=None):
    v = L[mask] if mask is not None else L.ravel()
    p5, p50, p95 = np.percentile(v, [5, 50, 95])
    return {
        "p5": float(p5), "p50": float(p50), "p95": float(p95),
        "span_p95_p5": float(p95 - p5),
        "flat_pm5": float(np.mean(np.abs(v - np.median(v)) <= 5.0)),
        "below_45": float(np.mean(v < 45.0)),
        "above_55": float(np.mean(v > 55.0)),
        "mean": float(v.mean()), "std": float(v.std()),
    }


def local_contrast(L, sigma=8):
    return float(np.std(L - gaussian_blur(L.astype(np.float32), sigma)))


def thumb_contrast(path, crop=None, size=(320, 180)):
    im = Image.open(path).convert("RGB")
    if crop:
        im = im.crop(crop)
    im = im.resize(size, Image.BILINEAR)
    L = srgb_to_lstar(np.asarray(im, dtype=np.float32) / 255.0)
    return local_contrast(L), L


def scene_mask_ref(shape):
    h, w = shape
    m = np.ones((h, w), dtype=bool)
    m[:, : int(w * 0.205)] = False
    m[: int(h * 0.045), :] = False
    m[int(h * 0.83):, :] = False
    m[: int(h * 0.09), int(w * 0.88):] = False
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


def fog_detail(rgb, L, mask):
    """High-pass detail std inside fog-ish mid/high values (proxy for 'texture vs medium')."""
    c = np.clip(rgb, 0, 1)
    sat = (np.max(c, -1) - np.min(c, -1)) / np.maximum(np.max(c, -1), 1e-5)
    m = mask & (L > 55) & (L < 80) & (sat < 0.16)
    if m.sum() < 500:
        return None
    hp = L - gaussian_blur(L, 2.0)
    return {
        "px": int(m.sum()),
        "mean_L": float(L[m].mean()),
        "hp_std": float(hp[m].std()),
        "hp_std_rel_pct": float(hp[m].std() / max(L[m].mean(), 1e-4) * 100),
        "hp_p95_abs": float(np.percentile(np.abs(hp[m]), 95)),
        "grad_p95": float(np.percentile(np.hypot(*np.gradient(L))[m], 95)),
    }


def kmeans_colors(rgb, mask, k=6, iters=18, seed=3):
    rng = np.random.default_rng(seed)
    x = rgb[mask]
    if len(x) > 60000:
        x = x[rng.choice(len(x), 60000, replace=False)]
    c = x[rng.choice(len(x), k, replace=False)].copy()
    for _ in range(iters):
        d = ((x[:, None, :] - c[None, :, :]) ** 2).sum(-1)
        a = d.argmin(1)
        for j in range(k):
            if (a == j).any():
                c[j] = x[a == j].mean(0)
    d = ((x[:, None, :] - c[None, :, :]) ** 2).sum(-1)
    a = d.argmin(1)
    w = np.array([(a == j).mean() for j in range(k)])
    order = np.argsort(-w)
    out = []
    for j in order:
        rgb255 = [round(float(v) * 255, 1) for v in c[j]]
        out.append({
            "rgb": rgb255,
            "hex": "#%02X%02X%02X" % tuple(int(round(v)) for v in rgb255),
            "L": round(float(srgb_to_lstar(np.array(rgb255) / 255.0)), 1),
            "weight": round(float(w[j]), 3),
        })
    return out


def crop_zoom(path, box, scale, out, label):
    im = Image.open(path).convert("RGB").crop(box)
    im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    canvas = Image.new("RGB", (im.width, im.height + 22), (16, 16, 16))
    canvas.paste(im, (0, 22))
    d = ImageDraw.Draw(canvas)
    d.text((6, 5), label, fill=(235, 235, 235))
    canvas.save(out)
    return out


def thumb_crop(path, box, out, label, size=(320, 180)):
    im = Image.open(path).convert("RGB").crop(box).resize(size, Image.BILINEAR)
    canvas = Image.new("RGB", (size[0], size[1] + 20), (16, 16, 16))
    canvas.paste(im, (0, 20))
    ImageDraw.Draw(canvas).text((6, 4), label, fill=(235, 235, 235))
    canvas.save(out)
    return out


def hstack(images, out, labels=None, scale=1.0):
    ims = [Image.open(p).convert("RGB") for p in images]
    if scale != 1.0:
        ims = [im.resize((int(im.width * scale), int(im.height * scale)), Image.LANCZOS) for im in ims]
    h = max(im.height for im in ims)
    w = sum(im.width for im in ims)
    canvas = Image.new("RGB", (w, h + 20), (16, 16, 16))
    x = 0
    for im in ims:
        canvas.paste(im, (x, 20))
        x += im.width
    d = ImageDraw.Draw(canvas)
    if labels:
        x = 0
        for im, lab in zip(ims, labels):
            d.text((x + 6, 4), lab, fill=(235, 235, 235))
            x += im.width
    canvas.save(out)
    return out


def diff_amp(arr_a, arr_b, gain=12.0):
    d = np.abs(arr_a - arr_b).mean(-1)
    return np.clip(d * gain, 0, 1)


# ---------- 1. Stills ----------
m_top = load_rgb(ENG / "01_topdown_still.png")
m_34 = load_rgb(ENG / "05_34_still.png")
m_top_L = srgb_to_lstar(m_top)
m_34_L = srgb_to_lstar(m_34)

ref_s4 = load_rgb(REF / "s4_04.png")
ref_s2 = load_rgb(REF / "s2_04.png")
ref_s4_L = srgb_to_lstar(ref_s4)
ref_s2_L = srgb_to_lstar(ref_s2)
sm4 = scene_mask_ref(ref_s4_L.shape)
sm2 = scene_mask_ref(ref_s2_L.shape)
gm4 = grass_mask(ref_s4, sm4)
gm2 = grass_mask(ref_s2, sm2)

# M ground mask same spirit as engineer (low chroma, exclude truck)
def ground_mask(rgb, L):
    c = np.clip(rgb, 0, 1)
    sat = (np.max(c, -1) - np.min(c, -1)) / np.maximum(np.max(c, -1), 1e-5)
    m = (sat < 0.16) & (L > 8) & (L < 92)
    h, w = L.shape
    e = np.zeros_like(m)
    e[30:h - 30, 120:w - 120] = True
    m &= e
    m[310:445, 545:745] = False
    return m


mg_top = ground_mask(m_top, m_top_L)
mg_34 = ground_mask(m_34, m_34_L)

th_m_top, _ = thumb_contrast(ENG / "01_topdown_still.png")
th_m_34, _ = thumb_contrast(ENG / "05_34_still.png")
# reference scene crop (strip HUD): 1018x566 scene => same aspect as full 16:9
ref_crop = (262, 32, 1280, 598)
th_r4, _ = thumb_contrast(REF / "s4_04.png", crop=ref_crop)
th_r2, _ = thumb_contrast(REF / "s2_04.png", crop=ref_crop)

res = {
    "still": {
        "m_topdown": {
            "frame": lstar_stats(m_top_L),
            "ground": lstar_stats(m_top_L, mg_top),
            "sigma8": local_contrast(m_top_L),
            "thumb25_sigma8": th_m_top,
            "fog_detail": fog_detail(m_top, m_top_L, np.ones_like(m_top_L, dtype=bool)),
            "colors": kmeans_colors(m_top, np.ones_like(m_top_L, dtype=bool), 6),
        },
        "m_34": {
            "frame": lstar_stats(m_34_L),
            "ground": lstar_stats(m_34_L, mg_34),
            "sigma8": local_contrast(m_34_L),
            "thumb25_sigma8": th_m_34,
            "fog_detail": fog_detail(m_34, m_34_L, np.ones_like(m_34_L, dtype=bool)),
            "colors": kmeans_colors(m_34, np.ones_like(m_34_L, dtype=bool), 6),
        },
        "ref_s4": {
            "frame": lstar_stats(ref_s4_L, sm4),
            "grass": lstar_stats(ref_s4_L, gm4),
            "sigma8": local_contrast(ref_s4_L),
            "thumb25_sigma8_whole": thumb_contrast(REF / "s4_04.png")[0],
            "thumb25_sigma8_scene": th_r4,
            "fog_detail_scene": fog_detail(ref_s4, ref_s4_L, sm4),
            "colors_scene": kmeans_colors(ref_s4, sm4, 6),
        },
        "ref_s2": {
            "frame": lstar_stats(ref_s2_L, sm2),
            "grass": lstar_stats(ref_s2_L, gm2),
            "sigma8": local_contrast(ref_s2_L),
            "thumb25_sigma8_scene": th_r2,
            "fog_detail_scene": fog_detail(ref_s2, ref_s2_L, sm2),
        },
    },
    "fog_relation": {},
    "wake": {},
}

# fog vs clear ground from kmeans on M topdown
cols = res["still"]["m_topdown"]["colors"]
res["fog_relation"]["m_topdown_colors"] = cols

# ---------- 2. Wake ----------
wake = load_rgb(ENG / "02_topdown_wake.png")
ctrl = load_rgb(ENG / "02b_topdown_wake_ref.png")
wake_L, ctrl_L = srgb_to_lstar(wake), srgb_to_lstar(ctrl)
roi = (360, 310, 459, 409)  # engineer ROI (x0,y0,x1,y1)
def roi_stats(L, box):
    x0, y0, x1, y1 = box
    v = L[y0:y1, x0:x1]
    return {"mean": float(v.mean()), "p10": float(np.percentile(v, 10)),
            "std": float(v.std()), "s4": local_contrast(v, 4)}
r_wake = roi_stats(wake_L, roi)
r_ctrl = roi_stats(ctrl_L, roi)
# tail ROI behind truck: 6.5-9.5m at 32.9 px/m behind center (left)
tail = (327, 330, 426, 390)
r_tail = roi_stats(wake_L, tail)
r_tail_ctrl = roi_stats(ctrl_L, tail)
# control far field ROI (no wake, no truck)
far = (950, 150, 1049, 249)
r_far = roi_stats(wake_L, far)
# detail contrast: is the -5 L* signal above the local texture?
res["wake"] = {
    "roi": {"wake": r_wake, "ctrl": r_ctrl, "delta_L": r_wake["mean"] - r_ctrl["mean"],
            "signal_to_texture": abs(r_wake["mean"] - r_ctrl["mean"]) / max(r_wake["s4"], 1e-6)},
    "tail": {"wake": r_tail, "ctrl": r_tail_ctrl, "delta_L": r_tail["mean"] - r_tail_ctrl["mean"],
             "signal_to_texture": abs(r_tail["mean"] - r_tail_ctrl["mean"]) / max(r_tail["s4"], 1e-6)},
    "far_control": {"wake": r_far},
}

# wake crops (control | wake) 3x, ROI+context
box = (250, 250, 800, 470)
im_a = Image.open(ENG / "02b_topdown_wake_ref.png").convert("RGB").crop(box)
im_b = Image.open(ENG / "02_topdown_wake.png").convert("RGB").crop(box)
scale = 2
im_a = im_a.resize((im_a.width * scale, im_a.height * scale), Image.LANCZOS)
im_b = im_b.resize((im_b.width * scale, im_b.height * scale), Image.LANCZOS)
canvas = Image.new("RGB", (im_a.width * 2, im_a.height + 24), (16, 16, 16))
canvas.paste(im_a, (0, 24)); canvas.paste(im_b, (im_a.width, 24))
d = ImageDraw.Draw(canvas)
d.text((8, 6), "control (truck still, same fog clock)", fill=(235, 235, 235))
d.text((im_a.width + 8, 6), "5 m/s wake (same ROI)", fill=(235, 235, 235))
# mark ROI
ox = (roi[0] - box[0]) * scale + im_a.width
oy = (roi[1] - box[1]) * scale + 24
d.rectangle([ox, oy, ox + (roi[2] - roi[0]) * scale, oy + (roi[3] - roi[1]) * scale], outline=(255, 210, 0), width=2)
canvas.save(OUT / "cmp" / "wake_ctrl_vs_M.png")

# difference map amplified
dd = diff_amp(wake, ctrl, 12.0)
dim = Image.fromarray((dd * 255).astype(np.uint8)).convert("RGB")
dim = dim.crop(box).resize(((box[2]-box[0]) * 2, (box[3]-box[1]) * 2), Image.NEAREST)
dim.save(OUT / "cmp" / "wake_diff_x12.png")

# 25% thumbnail of the wake area
thumb_crop(ENG / "02b_topdown_wake_ref.png", (420, 230, 900, 500), OUT / "cmp" / "wake_thumb25_ctrl.png",
           "25% thumb control", size=(320, 180))
thumb_crop(ENG / "02_topdown_wake.png", (420, 230, 900, 500), OUT / "cmp" / "wake_thumb25.png",
           "25% thumb 5 m/s wake", size=(320, 180))

# ---------- 3. Fog texture crops (no reference pixels; project only) ----------
crop_zoom(ENG / "01_topdown_still.png", (250, 90, 690, 400), 2,
          OUT / "crops" / "m_topdown_fog_2x.png", "M topdown fog 2x")
crop_zoom(ENG / "05_34_still.png", (300, 60, 760, 360), 2,
          OUT / "crops" / "m_34_fog_2x.png", "M 3/4 fog 2x")
crop_zoom(ENG / "05_34_still.png", (250, 280, 620, 520), 2,
          OUT / "crops" / "m_34_shadow_2x.png", "M 3/4 contact shadows 2x")

# reference fog crops for local comparison
Image.open(REF / "s4_04.png").convert("RGB").crop((500, 220, 1100, 560)).resize((600, 340), Image.LANCZOS).save(OUT / "cmp" / "ref_s4_fog.png")
Image.open(REF / "s2_04.png").convert("RGB").crop((330, 150, 930, 490)).resize((600, 340), Image.LANCZOS).save(OUT / "cmp" / "ref_s2_fog.png")

# ---------- 4. Side-by-side (local, not committed) ----------
# same size 640x360 center-scene crops
m_top_crop = Image.open(ENG / "01_topdown_still.png").convert("RGB").resize((640, 360), Image.LANCZOS)
r4 = Image.open(REF / "s4_04.png").convert("RGB").crop(ref_crop).resize((640, 360), Image.LANCZOS)
canvas = Image.new("RGB", (1280, 384), (16, 16, 16))
canvas.paste(r4, (0, 24)); canvas.paste(m_top_crop, (640, 24))
d = ImageDraw.Draw(canvas)
d.text((8, 6), "REF 星核 GPU FACTORY s4 (30.5-39s, 640x360)", fill=(235, 235, 235))
d.text((648, 6), "OURS M topdown 23.5m (640x360)", fill=(235, 235, 235))
canvas.save(OUT / "cmp" / "sbs_ref_vs_m_topdown.png")

m34 = Image.open(ENG / "05_34_still.png").convert("RGB").resize((640, 360), Image.LANCZOS)
r2 = Image.open(REF / "s2_04.png").convert("RGB").crop(ref_crop).resize((640, 360), Image.LANCZOS)
canvas = Image.new("RGB", (1280, 384), (16, 16, 16))
canvas.paste(r2, (0, 24)); canvas.paste(m34, (640, 24))
d = ImageDraw.Draw(canvas)
d.text((8, 6), "REF s2 (15.5-21s, scene crop)", fill=(235, 235, 235))
d.text((648, 6), "OURS M 3/4 16.2m", fill=(235, 235, 235))
canvas.save(OUT / "cmp" / "sbs_ref_vs_m_34.png")

# 25% thumbnails side-by-side (scene crops)
t_ref = Image.open(REF / "s4_04.png").convert("RGB").crop(ref_crop).resize((320, 180), Image.LANCZOS)
t_m = Image.open(ENG / "01_topdown_still.png").convert("RGB").resize((320, 180), Image.LANCZOS)
canvas = Image.new("RGB", (640, 204), (16, 16, 16))
canvas.paste(t_ref, (0, 24)); canvas.paste(t_m, (320, 24))
d = ImageDraw.Draw(canvas)
d.text((8, 6), "REF 25%", fill=(235, 235, 235))
d.text((328, 6), "OURS M 25%", fill=(235, 235, 235))
canvas.save(OUT / "cmp" / "sbs_thumb25_ref_vs_m.png")

# ---------- 5. Film frame checks ----------
# extracted 2fps already at /tmp/art_review_007/mframes; also extract 15fps 7.5-10s here
import subprocess
FR = OUT / "film15"
FR.mkdir(exist_ok=True)
subprocess.run(["ffmpeg", "-v", "error", "-ss", "7.5", "-t", "2.5", "-i",
                str(PROJ / "docs/rework-M/ground_fog_reworkM_10s.mp4"),
                "-vf", "fps=15", "-q:v", "2", str(FR / "g_%03d.png")], check=True)
files = sorted(FR.glob("g_*.png"))
frames = [load_rgb(f, (640, 360)) for f in files]
ws = []
if frames:
    arr = np.stack(frames)
    # ROI behind truck (truck roughly center 320,180 at 640x360): measure temporal variation ring
    def roi_var(box):
        x0, y0, x1, y1 = box
        sub = arr[:, y0:y1, x0:x1].mean(-1)
        return float(sub.std(axis=0).mean() * 100)
    res["wake"]["film_motion"] = {
        "frames": len(frames),
        "behind_truck_std_pct": roi_var((170, 160, 280, 210)),
        "front_truck_std_pct": roi_var((360, 160, 470, 210)),
        "far_field_std_pct": roi_var((20, 40, 130, 90)),
    }
    # 3-frame strip 8.4/8.6/8.8s
    idxs = [int(0.9 * 15), int(1.1 * 15), int(1.3 * 15)]
    strip = []
    for i in idxs:
        im = Image.fromarray((frames[i] * 255).astype(np.uint8)).crop((120, 110, 520, 280))
        strip.append(im)
    canvas = Image.new("RGB", (400, 170 * 3), (16, 16, 16))
    for k, im in enumerate(strip):
        canvas.paste(im, (0, k * 170))
    canvas.save(OUT / "cmp" / "film_wake_strip.png")

# ---------- 6. charts (PIL only) ----------
bins = np.arange(0, 102, 2)
h_ref, _ = np.histogram(ref_s4_L[sm4].ravel(), bins=bins, density=True)
h_m, _ = np.histogram(m_top_L.ravel(), bins=bins, density=True)
W, H = 760, 340
canvas = Image.new("RGB", (W, H), (18, 18, 18))
d = ImageDraw.Draw(canvas)
d.text((10, 6), "L* distribution, render domain: REF s4 scene (orange) vs OURS M topdown (blue)", fill=(235, 235, 235))
maxv = max(h_ref.max(), h_m.max())
x0, y0, pw, ph = 50, H - 40, W - 80, H - 80
for k in range(0, 101, 10):
    x = x0 + int(k / 100 * pw)
    d.line([x, y0, x, y0 + ph], fill=(50, 50, 50))
    d.text((x - 6, y0 + ph + 6), str(k), fill=(180, 180, 180))
for hist, col in ((h_ref, (217, 142, 58)), (h_m, (58, 142, 217))):
    pts = []
    for i, v in enumerate(hist):
        x = x0 + int((bins[i]) / 100 * pw)
        y = y0 + ph - int(v / maxv * (ph - 10))
        pts.append((x, y))
    if len(pts) > 1:
        d.line(pts, fill=col, width=2)
d.text((x0, 24), "y = density; x = L*", fill=(180, 180, 180))
canvas.save(OUT / "cmp" / "hist_L_ref_vs_m.png")

with open(OUT / "measurements.json", "w") as f:
    json.dump(res, f, indent=2, ensure_ascii=False)

print(json.dumps(res, indent=2, ensure_ascii=False))
