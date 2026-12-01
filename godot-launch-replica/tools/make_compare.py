#!/usr/bin/env python3
"""T-008 证据拼图：before/after 同机位并排、25% 缩略、4× 局部、转台/剪影接触表。
输入：docs/art-review/before/*.png（T-006）、shots/*.png（T-008）、docs/art-review/after/turntable_*/silhouette_*
输出：docs/art-review/after/{pairs,thumbs,crops,turntable_sheet.png,silhouette_sheet.png}
"""
from __future__ import annotations

import glob
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BEFORE = os.path.join(ROOT, "docs/art-review/before")
AFTER = os.path.join(ROOT, "shots")
OUT = os.path.join(ROOT, "docs/art-review/after")
FONT_PATH = os.path.join(ROOT, "assets/fonts/LXGWWenKai-Medium-subset.ttf")

PAIRS = ["02_patio", "04b_closeup", "05_serve_pay", "06_cooking", "07_fishing", "08_night", "01_title", "09_result"]


def font(size: int) -> ImageFont.FreeTypeFont:
    try:
        return ImageFont.truetype(FONT_PATH, size)
    except Exception:
        return ImageFont.load_default()


def label_bar(w: int, h: int, text: str, bg=(42, 32, 24), fg=(246, 236, 216)) -> Image.Image:
    bar = Image.new("RGB", (w, h), bg)
    d = ImageDraw.Draw(bar)
    d.text((14, (h - 28) // 2), text, font=font(22), fill=fg)
    return bar


def make_pairs() -> list[str]:
    os.makedirs(os.path.join(OUT, "pairs"), exist_ok=True)
    made = []
    for name in PAIRS:
        a = os.path.join(BEFORE, name + ".png")
        b = os.path.join(AFTER, name + ".png")
        if not (os.path.exists(a) and os.path.exists(b)):
            continue
        ia = Image.open(a).convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
        ib = Image.open(b).convert("RGB").resize((960, 540), Image.Resampling.LANCZOS)
        canvas = Image.new("RGB", (1920, 600), (30, 24, 20))
        canvas.paste(label_bar(960, 60, "BEFORE · T-006 3.6/10"), (0, 0))
        canvas.paste(label_bar(960, 60, "AFTER · T-008 P0（同机位）"), (960, 0))
        canvas.paste(ia, (0, 60))
        canvas.paste(ib, (960, 60))
        path = os.path.join(OUT, "pairs", "compare_" + name + ".png")
        canvas.save(path)
        made.append(path)
    return made


def make_thumbs() -> list[str]:
    os.makedirs(os.path.join(OUT, "thumbs"), exist_ok=True)
    made = []
    for name in ["02_patio", "06_cooking", "08_night", "01_title"]:
        p = os.path.join(AFTER, name + ".png")
        if os.path.exists(p):
            im = Image.open(p).convert("RGB").resize((320, 180), Image.Resampling.LANCZOS)
            out = os.path.join(OUT, "thumbs", name + "_25pct.png")
            im.save(out)
            made.append(out)
    hero = os.path.join(OUT, "hero_1920x1080.png")
    if os.path.exists(hero):
        Image.open(hero).convert("RGB").resize((480, 270), Image.Resampling.LANCZOS).save(os.path.join(OUT, "thumbs", "hero_25pct.png"))
        made.append(os.path.join(OUT, "thumbs", "hero_25pct.png"))
    return made


def make_crops() -> list[str]:
    os.makedirs(os.path.join(OUT, "crops"), exist_ok=True)
    crops = {
        "player_closeup_4x": ("04b_closeup.png", (920, 170, 1130, 470), 4),
        "inn_wall_roof_2x": ("02_patio.png", (470, 0, 900, 330), 2),
        "cooking_ui_2x": ("06_cooking.png", (210, 100, 1080, 610), 2),
        "props_cluster_3x": ("02_patio.png", (540, 300, 900, 600), 3),
        "night_lantern_2x": ("08_night.png", (500, 0, 1050, 400), 2),
    }
    made = []
    for name, (src, box, scale) in crops.items():
        p = os.path.join(AFTER, src)
        if not os.path.exists(p):
            continue
        im = Image.open(p).convert("RGB").crop(box)
        im = im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)
        out = os.path.join(OUT, "crops", name + ".png")
        im.save(out)
        made.append(out)
    return made


def sheet(images: list[Image.Image], cols: int, cell: int, labels: list[str], bg=(226, 213, 186)) -> Image.Image:
    rows = (len(images) + cols - 1) // cols
    label_h = 26
    canvas = Image.new("RGB", (cols * cell, rows * (cell + label_h)), bg)
    d = ImageDraw.Draw(canvas)
    for i, im in enumerate(images):
        x = (i % cols) * cell
        y = (i // cols) * (cell + label_h)
        thumb = im.convert("RGB").resize((cell, cell), Image.Resampling.LANCZOS)
        canvas.paste(thumb, (x, y))
        d.text((x + 6, y + cell + 4), labels[i], font=font(16), fill=(42, 32, 24))
    return canvas


def make_turntables() -> list[str]:
    made = []
    for kind, views in [("player", 8), ("knight", 4), ("mage", 4), ("bard", 4)]:
        imgs, labs = [], []
        for i in range(views):
            p = os.path.join(OUT, "turntable_%s_%02d.png" % (kind, i))
            if os.path.exists(p):
                imgs.append(Image.open(p))
                labs.append("%s %02d" % (kind, i))
        if imgs:
            s = sheet(imgs, 4, 256, labs)
            out = os.path.join(OUT, "turntable_sheet_%s.png" % kind)
            s.save(out)
            made.append(out)
    return made


def make_silhouettes() -> str | None:
    imgs, labs = [], []
    for i in range(8):
        p = os.path.join(OUT, "silhouette_player_%02d.png" % i)
        if os.path.exists(p):
            imgs.append(Image.open(p))
            labs.append("player %02d" % i)
    for kind in ["knight", "mage", "bard"]:
        for i in range(4):
            p = os.path.join(OUT, "silhouette_%s_%02d.png" % (kind, i))
            if os.path.exists(p):
                imgs.append(Image.open(p))
                labs.append("%s %02d" % (kind, i))
    if not imgs:
        return None
    s = sheet(imgs, 8, 170, labs)
    out = os.path.join(OUT, "silhouette_sheet.png")
    s.save(out)
    return out


def main() -> None:
    made = []
    made += make_pairs()
    made += make_thumbs()
    made += make_crops()
    made += make_turntables()
    sil = make_silhouettes()
    if sil:
        made.append(sil)
    print("COMPARE_EVIDENCE_OK")
    for p in made:
        print(p)


if __name__ == "__main__":
    main()
