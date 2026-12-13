#!/usr/bin/env python3
"""Build labeled A/B evidence sheets from the captured screenshots."""

import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SHOTS = os.path.join(ROOT, "docs", "shots")
BAR = 54
CELL = (640, 360)


def load_font(size):
    for path in ("/System/Library/Fonts/PingFang.ttc",
                 "/System/Library/Fonts/Hiragino Sans GB.ttc",
                 "/System/Library/Fonts/Supplemental/Arial Unicode.ttf"):
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                continue
    return ImageFont.load_default()


def pair(name_a, name_b, out_name, label_a, label_b, sub):
    a = Image.open(os.path.join(SHOTS, name_a)).convert("RGB")
    b = Image.open(os.path.join(SHOTS, name_b)).convert("RGB")
    a = a.resize(CELL, Image.LANCZOS)
    b = b.resize(CELL, Image.LANCZOS)
    canvas = Image.new("RGB", (CELL[0] * 2, CELL[1] + BAR), (7, 13, 22))
    canvas.paste(a, (0, BAR))
    canvas.paste(b, (CELL[0], BAR))
    draw = ImageDraw.Draw(canvas)
    font = load_font(20)
    small = load_font(12)
    draw.text((14, 7), label_a, font=font, fill=(244, 210, 154))
    draw.text((CELL[0] + 14, 7), label_b, font=font, fill=(120, 232, 212))
    draw.text((14, 33), sub, font=small, fill=(150, 172, 190))
    out = os.path.join(SHOTS, out_name)
    canvas.save(out)
    print("COMPARISON", out, canvas.size)


def main():
    pair("11_fish_blender.png", "12_fish_procedural.png", "13_fish_comparison.png",
         "A · Blender 网格：鱼群", "B · 纯程序化：MultiMesh",
         "同一机位 + 冻结鱼群时钟 · 12 尾 · 746 tris/3 骨/12 dc  vs  546 tris/顶点摆动/3 dc")
    pair("08_comparison_blender.png", "09_comparison_proc.png", "14_slash_comparison.png",
         "A · Blender 刀光/飘带", "B · 程序化刀光/飘带",
         "刀光 256 tris/65 段 + 6 骨飘带  vs  192 tris/49 段 + 顶点波飘带（同一姿态）")


if __name__ == "__main__":
    main()
