#!/usr/bin/env python3
"""生成 T-20261203-004 的 25% 缩略图与 before/after 对比拼版。"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent
BEFORE = ROOT / "before"
AFTER = ROOT / "after"
THUMB = ROOT / "thumb25"
THUMB.mkdir(exist_ok=True)


def thumb(src: Path, name: str) -> Path:
    im = Image.open(src).convert("RGB").resize((320, 180), Image.LANCZOS)
    out = THUMB / f"{name}.png"
    im.save(out)
    return out


def pair(a: Path, b: Path, label_a: str, label_b: str, out: Path) -> None:
    canvas = Image.new("RGB", (1280, 400), (12, 14, 14))
    draw = ImageDraw.Draw(canvas)
    for i, (path, label) in enumerate(((a, label_a), (b, label_b))):
        im = Image.open(path).convert("RGB").resize((640, 360), Image.LANCZOS)
        canvas.paste(im, (i * 640, 40))
        draw.text((i * 640 + 10, 12), label, fill=(235, 238, 236))
    canvas.save(out)


def main() -> None:
    shots = ("01_34_hero", "02_topdown_default", "03_topdown_content", "04_34_props",
             "05_scene_34", "06_scene_topdown")
    for name in shots:
        for folder, tag in ((BEFORE, "before"), (AFTER, "after")):
            src = folder / f"{name}.png"
            if src.exists():
                thumb(src, f"{tag}_{name}")
    pair(BEFORE / "01_34_hero.png", AFTER / "01_34_hero.png",
         "BEFORE 3/4 HERO (current fog)", "AFTER 3/4 HERO · service lanes / racks / containers / fence",
         ROOT / "cmp_hero_before_after.png")
    pair(BEFORE / "02_topdown_default.png", AFTER / "02_topdown_default.png",
         "BEFORE TOPDOWN 23.5m", "AFTER TOPDOWN 23.5m · south lane + crosswalk + office",
         ROOT / "cmp_topdown_default_before_after.png")
    pair(BEFORE / "03_topdown_content.png", AFTER / "03_topdown_content.png",
         "BEFORE TOPDOWN CONTENT", "AFTER TOPDOWN CONTENT · racks / tree row / mid lamps",
         ROOT / "cmp_topdown_content_before_after.png")
    pair(BEFORE / "04_34_props.png", AFTER / "04_34_props.png",
         "BEFORE PROPS 3/4", "AFTER PROPS 3/4 · fence / crates / hatch / shadows",
         ROOT / "cmp_props_before_after.png")
    pair(BEFORE / "05_scene_34.png", AFTER / "05_scene_34.png",
         "BEFORE SCENE ONLY 3/4", "AFTER SCENE ONLY 3/4",
         ROOT / "cmp_scene34_before_after.png")
    pair(BEFORE / "06_scene_topdown.png", AFTER / "06_scene_topdown.png",
         "BEFORE SCENE ONLY TOPDOWN", "AFTER SCENE ONLY TOPDOWN · lanes / rack / tree row",
         ROOT / "cmp_scene_topdown_before_after.png")

    # 25% 缩略图自检拼版：3/4 + 俯视各 before/after。
    canvas = Image.new("RGB", (1280, 480), (12, 14, 14))
    draw = ImageDraw.Draw(canvas)
    labels = ["BEFORE 3/4 25%", "AFTER 3/4 25%", "BEFORE TOPDOWN 25%", "AFTER TOPDOWN 25%"]
    items = ("before_01_34_hero", "after_01_34_hero",
             "before_02_topdown_default", "after_02_topdown_default")
    for i, tag in enumerate(items):
        im = Image.open(THUMB / f"{tag}.png").convert("RGB")
        x = (i % 2) * 640 + 0
        y = (i // 2) * 240 + 40
        canvas.paste(im.resize((640, 360), Image.LANCZOS), (x, y))
        draw.text((x + 8, y - 24), labels[i], fill=(235, 238, 236))
    canvas.save(ROOT / "thumb25_check_before_after.png")

    # 细节裁切：接触影/树冠/货架（after 场景图）。
    im = Image.open(AFTER / "05_scene_34.png").convert("RGB")
    im.crop((780, 380, 1100, 700)).resize((640, 640), Image.LANCZOS).save(
        ROOT / "evidence_tree_planter.png")
    im.crop((0, 240, 360, 560)).resize((720, 640), Image.LANCZOS).save(
        ROOT / "evidence_rack_shadow.png")
    im2 = Image.open(AFTER / "04_34_props.png").convert("RGB")
    im2.crop((250, 250, 700, 620)).resize((900, 740), Image.LANCZOS).save(
        ROOT / "evidence_fence_crates.png")
    print("SHEETS_OK")


if __name__ == "__main__":
    main()
