"""Post-process real-GPU screenshots: 9:19.5 crop, 25%, grayscale, silhouette.

Run after tools/screenshot_preview.gd:
    python3 tools/post_shots.py
"""
from __future__ import annotations

import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, "docs", "shots")
ART = os.path.join(ROOT, "docs", "art")


def main():
    main_p = os.path.join(SHOTS, "01_preview_1080x2400.png")
    im = Image.open(main_p).convert("RGB")
    assert im.size == (1080, 2400), im.size

    # 9:19.5 = crop 30 px top & bottom from the 9:20 design (bleed crop, no reflow)
    im.crop((0, 30, 1080, 2370)).save(os.path.join(SHOTS, "03_preview_1080x2340.png"))

    # 25% and grayscale
    small = im.resize((270, 600), Image.LANCZOS)
    small.save(os.path.join(SHOTS, "07_preview_25pct_270x600.png"))
    gray = im.convert("L")
    gray.save(os.path.join(SHOTS, "08_preview_gray_1080x2400.png"))

    # silhouette / value-cluster check (ink threshold; not a shipping asset)
    sil = gray.point(lambda v: 22 if v < 96 else 235)
    sil.save(os.path.join(SHOTS, "09_preview_silhouette_1080x2400.png"))

    # contact sheet of 1080 / 720 / 25% / grayscale for quick review
    tile_w, tile_h = 360, 800
    canvas = Image.new("RGB", (tile_w * 4 + 100, 900), (22, 30, 28))
    d = ImageDraw.Draw(canvas)
    labels = ["1080×2400", "720×1600", "25% (270×600)", "灰度 / grayscale"]
    srcs = [im, Image.open(os.path.join(SHOTS, "02_preview_720x1600.png")).convert("RGB"),
            small, gray.convert("RGB")]
    x = 20
    for lab, src in zip(labels, srcs):
        thumb = src.copy()
        thumb.thumbnail((tile_w, tile_h), Image.LANCZOS)
        canvas.paste(thumb, (x, 56))
        d.text((x, 24), lab, fill=(239, 230, 210))
        x += tile_w + 20
    canvas.save(os.path.join(ART, "contact_preview_evidence.png"))

    # close-up 2x crop for text/face inspection (real render, nearest)
    crop = im.crop((380, 1040, 760, 1700)).resize((760, 1320), Image.LANCZOS)
    crop.save(os.path.join(ART, "detail_center_2x.png"))

    print("POST_OK 1080x2340 / 25% / gray / silhouette / contact / detail")
    for f in sorted(os.listdir(SHOTS)):
        if f.endswith(".png"):
            print(" ", f, Image.open(os.path.join(SHOTS, f)).size)


if __name__ == "__main__":
    main()
