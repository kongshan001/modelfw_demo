#!/usr/bin/env python3
"""Measure fog look metrics for the ground-fog art review (T-20261201-014).

All inputs are local: repo screenshots + /tmp reference frames extracted from
BV1HJW36aEYT (reference frames are never committed). Prints JSON.

Usage:
  python3 measure_fog_look.py \
    --shots godot-interactive-ground-fog/docs/screenshots \
    --ref /tmp/fog_art_frames/ref
"""
import argparse
import json

import numpy as np
from PIL import Image


def srgb_to_linear(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def rgb_to_lab(rgb):
    lin = srgb_to_linear(np.asarray(rgb, dtype=np.float32))
    m = np.array([[0.4124564, 0.3575761, 0.1804375],
                  [0.2126729, 0.7151522, 0.0721750],
                  [0.0193339, 0.1191920, 0.9503041]])
    xyz = lin @ m.T
    white = np.array([0.95047, 1.0, 1.08883])
    t = xyz / white
    f = np.where(t > 0.008856, np.cbrt(t), (7.787 * t) + 16.0 / 116.0)
    L = 116.0 * f[..., 1] - 16.0
    a = 500.0 * (f[..., 0] - f[..., 1])
    b = 200.0 * (f[..., 1] - f[..., 2])
    return np.stack([L, a, b], axis=-1)


def hex_to_rgb(h):
    h = h.lstrip('#')
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32)


def delta_e76(rgb1, rgb2):
    return float(np.linalg.norm(rgb_to_lab(rgb1[None, None, :]) - rgb_to_lab(rgb2[None, None, :])))


def load(path):
    return np.asarray(Image.open(path).convert('RGB')).astype(np.float32)


def fmt_hex(rgb):
    return '#%02X%02X%02X' % tuple(int(round(float(v))) for v in rgb)


def patch_stats(img, box, name):
    x0, y0, x1, y1 = box
    p = img[y0:y1, x0:x1]
    lab = rgb_to_lab(p)
    L = lab[..., 0].ravel()
    rgb = p.reshape(-1, 3)
    hsv = np.asarray(Image.fromarray(p.astype(np.uint8)).convert('HSV')).astype(np.float32)
    med_rgb = np.median(rgb, axis=0)
    d = np.linalg.norm(rgb - med_rgb, axis=1)
    near_rgb = np.median(rgb[d <= np.percentile(d, 60)], axis=0)
    sat = hsv.reshape(-1, 3)[:, 1] / 255.0
    hsv_med = np.median(hsv.reshape(-1, 3), axis=0)
    return {
        'name': name,
        'box': box,
        'hex_median': fmt_hex(med_rgb),
        'hex_central60': fmt_hex(near_rgb),
        'hue_deg': round(float(hsv_med[0] * 360.0 / 255.0), 1),
        'L_median': round(float(np.median(L)), 1),
        'L_p05': round(float(np.percentile(L, 5)), 1),
        'L_p95': round(float(np.percentile(L, 95)), 1),
        'L_iqr': round(float(np.percentile(L, 75) - np.percentile(L, 25)), 1),
        'sat_median': round(float(np.median(sat)), 3),
        'hf_std': round(float(np.std(L - np.convolve(L, np.ones(9) / 9, mode='same'))), 2),
    }


def scene_stats(img, box, name):
    x0, y0, x1, y1 = box
    L = rgb_to_lab(img[y0:y1, x0:x1])[..., 0].ravel()
    return {
        'name': name,
        'box': box,
        'L_p05': round(float(np.percentile(L, 5)), 1),
        'L_p50': round(float(np.percentile(L, 50)), 1),
        'L_p95': round(float(np.percentile(L, 95)), 1),
        'L_range_p05_p95': round(float(np.percentile(L, 95) - np.percentile(L, 5)), 1),
        'frac_below_L30': round(float(np.mean(L < 30)), 3),
        'frac_above_L70': round(float(np.mean(L > 70)), 3),
    }


def veil_fraction(img, box, name):
    x0, y0, x1, y1 = box
    p = img[y0:y1, x0:x1]
    L = rgb_to_lab(p)[..., 0]
    h = np.asarray(Image.fromarray(p.astype(np.uint8)).convert('HSV')).astype(np.float32)
    sat = h[..., 1] / 255.0
    mask = (sat < 0.12) & (L > 50)
    return {'name': name, 'box': box,
            'veil_fraction': round(float(mask.mean()), 3),
            'L_median': round(float(np.median(L)), 1),
            'sat_median': round(float(np.median(sat)), 3)}


def fog_effect(before_path, after_path, name):
    a = load(before_path)
    b = load(after_path)
    la = rgb_to_lab(a)
    lb = rgb_to_lab(b)
    dE = np.sqrt(((lb - la) ** 2).sum(-1))
    mask = dE > 10
    total = a.shape[0] * a.shape[1]
    ys, xs = np.nonzero(mask)
    h = a.shape[0]
    return {
        'name': name,
        'fog_mask_fraction_frame': round(float(mask.sum() / total), 3),
        'fog_mask_fraction_top_third': round(float(mask[: h // 3].mean()), 3),
        'fog_mask_fraction_bottom_third': round(float(mask[2 * h // 3:].mean()), 3),
        'fog_added_hex': fmt_hex(np.median(b[mask], axis=0)),
        'fog_added_L_median': round(float(np.median(lb[mask][:, 0])), 1),
        'base_L_median': round(float(np.median(la[mask][:, 0])), 1),
        'delta_L_median': round(float(np.median((lb - la)[mask][:, 0])), 1),
        'bbox_mask': [int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())],
    }


def row_profile(img, box, name, step=16):
    x0, y0, x1, y1 = box
    L = rgb_to_lab(img[y0:y1, x0:x1])[..., 0]
    prof = np.median(L, axis=1)
    max_delta = 0.0
    at = None
    for i in range(step, len(prof)):
        d = float(prof[i] - prof[i - step])
        if abs(d) > abs(max_delta):
            max_delta = d
            at = y0 + i
    return {
        'name': name,
        'box': box,
        'rows_sampled': len(prof),
        'L_min': round(float(prof.min()), 1),
        'L_max': round(float(prof.max()), 1),
        'L_span': round(float(prof.max() - prof.min()), 1),
        'max_row_delta_per_%dpx' % step: round(max_delta, 1),
        'max_delta_at_y': at,
        'profile_step_24px': [round(float(prof[i]), 1) for i in range(0, len(prof), 24)],
    }


def phase_shift(a, b):
    a = a - a.mean()
    b = b - b.mean()
    A = np.fft.rfft2(a)
    B = np.fft.rfft2(b)
    R = A * np.conj(B)
    R /= np.abs(R) + 1e-6
    r = np.fft.irfft2(R, s=a.shape)
    idx = np.unravel_index(np.argmax(r), r.shape)
    dy, dx = idx
    if dy > a.shape[0] // 2:
        dy -= a.shape[0]
    if dx > a.shape[1] // 2:
        dx -= a.shape[1]
    return int(dx), int(dy), float(r.max())


def drift(path_a, path_b, box, name, dt_s):
    x0, y0, x1, y1 = box
    a = rgb_to_lab(load(path_a))[y0:y1, x0:x1, 0]
    b = rgb_to_lab(load(path_b))[y0:y1, x0:x1, 0]
    dx, dy, peak = phase_shift(a, b)
    return {'name': name, 'dt_s': dt_s, 'shift_px': [dx, dy], 'peak': round(peak, 3),
            'px_per_s': round(float(np.hypot(dx, dy) / dt_s), 2)}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--shots', required=True)
    ap.add_argument('--ref', required=True)
    ap.add_argument('--target-fog-hex', default='#8A9A97')
    args = ap.parse_args()
    S, R = args.shots, args.ref
    target = hex_to_rgb(args.target_fog_hex)

    after = load(f'{S}/02_fog_after.png')
    top = load(f'{S}/10_topdown.png')
    low = load(f'{S}/08_wake_low.png')
    over = load(f'{S}/09_wake_overhead.png')
    r30 = load(f'{R}/ref_t30.0.jpg')
    r55 = load(f'{R}/ref_t5.5.jpg')
    r70 = load(f'{R}/ref_t7.0.jpg')
    r80 = load(f'{R}/ref_t8.0.jpg')

    out = {
        'note': 'Reference frames live only in /tmp; boxes are [x0,y0,x1,y1] in source pixels. '
                'Ours 1280x720; reference 1920x1080.',
        'target_fog_hex': args.target_fog_hex,
        'ours_fog_effect_01_02': fog_effect(
            f'{S}/01_fog_before.png', f'{S}/02_fog_after.png', 'ours 01->02'),
        'ours_patches': [
            patch_stats(after, (940, 330, 1160, 470), 'ours fog over pavement (02 right-mid)'),
            patch_stats(after, (60, 560, 320, 700), 'ours clear pavement (02 foreground)'),
            patch_stats(top, (950, 30, 1200, 260), 'ours fog top-right (10 topdown)'),
            patch_stats(top, (20, 380, 380, 560), 'ours open lot (10 topdown left)'),
            patch_stats(low, (60, 330, 480, 420), 'ours low fog band (08)'),
            patch_stats(after, (0, 100, 1279, 220), 'ours far fog band (02)'),
        ],
        'ours_scene_stats': [
            scene_stats(after, (0, 100, 1279, 719), 'ours 02 play area below sky'),
            scene_stats(after, (0, 520, 1279, 719), 'ours 02 foreground'),
            scene_stats(top, (0, 0, 1279, 719), 'ours 10 topdown'),
        ],
        'ours_veil': [
            veil_fraction(top, (20, 380, 380, 560), 'ours open lot (10)'),
            veil_fraction(top, (950, 30, 1200, 260), 'ours fog top-right (10)'),
            veil_fraction(after, (60, 300, 1240, 700), 'ours ground half (02)'),
        ],
        'ours_wake_patches': [
            patch_stats(over, (600, 420, 760, 560), 'ours 09 wake below truck'),
            patch_stats(over, (250, 300, 500, 450), 'ours 09 fog left of truck'),
            patch_stats(over, (800, 300, 1100, 450), 'ours 09 fog right of truck'),
            patch_stats(over, (250, 500, 500, 650), 'ours 09 foreground lower-left'),
        ],
        'ours_rows': row_profile(low, (30, 250, 300, 650), 'ours 08 left strip rows (fog->foreground)'),
        'ref_patches': [
            patch_stats(r30, (360, 520, 600, 770), 'ref open field left (t=30s)'),
            patch_stats(r30, (700, 620, 950, 780), 'ref open field center (t=30s)'),
            patch_stats(r55, (350, 500, 700, 750), 'ref open field (t=5.5s)'),
            patch_stats(r55, (790, 520, 880, 600), 'ref trail (t=5.5s)'),
            patch_stats(r70, (850, 540, 940, 620), 'ref trail (t=7.0s)'),
            patch_stats(r80, (850, 540, 940, 620), 'ref trail (t=8.0s)'),
        ],
        'ref_scene_stats': [
            scene_stats(r30, (330, 80, 1360, 800), 'ref t=30s play area (UI excluded)'),
            scene_stats(r55, (330, 80, 1360, 800), 'ref t=5.5s play area (UI excluded)'),
        ],
        'ref_veil': [
            veil_fraction(r30, (360, 520, 600, 770), 'ref open field left (t=30)'),
            veil_fraction(r30, (700, 620, 950, 780), 'ref open field center (t=30)'),
        ],
        'ref_rows': row_profile(r30, (340, 150, 1260, 800), 'ref 30 game rows', step=16),
        'ref_drift': [
            drift(f'{R}/ref_t30.0.jpg', f'{R}/ref_t31.0.jpg', (380, 520, 680, 780),
                  'ref 30->31 field', 1.0),
            drift(f'{R}/ref_t30.0.jpg', f'{R}/ref_t32.0.jpg', (380, 520, 680, 780),
                  'ref 30->32 field', 2.0),
        ],
        'target_deltaE': {
            'ours_far_band': round(delta_e76(hex_to_rgb('#94A3AB'), target), 1),
            'ours_low_band': round(delta_e76(hex_to_rgb('#C4C6BD'), target), 1),
            'ref_open_field_left': round(delta_e76(hex_to_rgb('#7B8D8E'), target), 1),
            'ref_open_field_center': round(delta_e76(hex_to_rgb('#8A9A97'), target), 1),
        },
    }
    print(json.dumps(out, ensure_ascii=False, indent=1))


if __name__ == '__main__':
    main()
