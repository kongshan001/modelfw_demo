#!/usr/bin/env python3
"""生成 T-20261203-001 的 25% 缩略图与 before/after 对比图。"""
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
    for name in ("01_34_open", "02_topdown_open", "03_34_props",
                 "05_scene_34_open", "06_scene_topdown_open",
                 "09_previewS_34_open", "10_previewS_topdown_open",
                 "11_previewS_topdown_props"):
        for folder, tag in ((BEFORE, "before"), (AFTER, "after")):
            src = folder / f"{name}.png"
            if src.exists():
                thumb(src, f"{tag}_{name}")
    pair(BEFORE / "01_34_open.png", AFTER / "01_34_open.png",
         "BEFORE 34 (current fog)", "AFTER 34 (current fog)  dark ground + new palette",
         ROOT / "cmp_34_before_after.png")
    pair(BEFORE / "02_topdown_open.png", AFTER / "02_topdown_open.png",
         "BEFORE TOPDOWN (current fog)", "AFTER TOPDOWN (current fog)",
         ROOT / "cmp_topdown_before_after.png")
    pair(BEFORE / "03_34_props.png", AFTER / "03_34_props.png",
         "BEFORE PROPS 34", "AFTER PROPS 34  crates/trees/contacts",
         ROOT / "cmp_props_before_after.png")
    pair(BEFORE / "05_scene_34_open.png", AFTER / "05_scene_34_open.png",
         "BEFORE SCENE ONLY 34 (value base)", "AFTER SCENE ONLY 34 (value base)",
         ROOT / "cmp_scene34_before_after.png")
    pair(BEFORE / "06_scene_topdown_open.png", AFTER / "06_scene_topdown_open.png",
         "BEFORE SCENE ONLY TOPDOWN", "AFTER SCENE ONLY TOPDOWN  concrete/asphalt+lines",
         ROOT / "cmp_scene_topdown_before_after.png")
    pair(BEFORE / "09_previewS_34_open.png", AFTER / "09_previewS_34_open.png",
         "BEFORE S-FOG PREVIEW 34", "AFTER S-FOG PREVIEW 34  (density 0.60 / fog 74-79L*)",
         ROOT / "cmp_preview34_before_after.png")
    pair(BEFORE / "10_previewS_topdown_open.png", AFTER / "10_previewS_topdown_open.png",
         "BEFORE S-FOG PREVIEW TOPDOWN", "AFTER S-FOG PREVIEW TOPDOWN",
         ROOT / "cmp_preview_topdown_before_after.png")

    # 25% 缩略图自检拼版：成片俯视 before / after / S 预览 after
    canvas = Image.new("RGB", (960, 220), (12, 14, 14))
    draw = ImageDraw.Draw(canvas)
    labels = ["BEFORE TOPDOWN 25%", "AFTER TOPDOWN 25%", "AFTER S-PREVIEW TOPDOWN 25%"]
    for i, tag in enumerate(("before_02_topdown_open", "after_02_topdown_open",
                             "after_10_previewS_topdown_open")):
        im = Image.open(THUMB / f"{tag}.png").convert("RGB")
        canvas.paste(im, (i * 320, 40))
        draw.text((i * 320 + 8, 12), labels[i], fill=(235, 238, 236))
    canvas.save(ROOT / "thumb25_check_topdown.png")

    # 接触影局部证据（3/4 道具区 2× 裁切）
    im = Image.open(AFTER / "05_scene_34_open.png").convert("RGB")
    im.crop((0, 150, 330, 480)).resize((660, 660), Image.LANCZOS).save(
        ROOT / "evidence_contact_shadow_crates.png")
    im2 = Image.open(AFTER / "06_scene_topdown_open.png").convert("RGB")
    im2.crop((40, 120, 230, 470)).resize((570, 1050), Image.LANCZOS).save(
        ROOT / "evidence_contact_shadow_warehouse.png")
    print("SHEETS_OK")


if __name__ == "__main__":
    main()
