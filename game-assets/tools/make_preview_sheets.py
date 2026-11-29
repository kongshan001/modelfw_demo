#!/usr/bin/env python3
"""Compose game-assets contact sheets and the turntable GIF.

    python3 game-assets/tools/make_preview_sheets.py \
      --manifest game-assets/MANIFEST.json --root game-assets

Requires Pillow (ships with this repo's tooling) and ffmpeg for the GIF.
Reads previews/<id>.png + previews/turntable/kaykit-knight/frame_*.png.
"""
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

BG = (18, 22, 29)
CARD = (27, 32, 40)
TEXT = (243, 241, 234)
MUTED = (159, 176, 182)
ACCENT = (111, 214, 196)
FONT = "/System/Library/Fonts/PingFang.ttc"

LICENSE_TAG = {
    "kaykit-knight": "CC0",
    "kaykit-mage": "CC0",
    "kaykit-rogue": "CC0",
    "kaykit-rogue-hooded": "CC0",
    "khronos-fox": "CC0 + CC-BY",
    "taoyao": "Original · prototype",
    "tripo-car": "Original · Tripo",
    "tripo-kart": "Original · Tripo",
    "tripo-windmill": "Original · Tripo",
}


def font(size):
    return ImageFont.truetype(FONT, size)


def label(asset):
    lic = LICENSE_TAG.get(asset["id"], asset["license"].split(" (")[0])
    tris = asset.get("stats", {}).get("triangles")
    tris_txt = f"{tris:,} tris" if tris else ""
    return asset["id"], lic, tris_txt


def draw_sheet(assets, preview_dir, out, cols, cell, header, info_tile=None, manifest=None):
    rows = (len(assets) + (1 if info_tile else 0) + cols - 1) // cols
    bar = 58
    width = cols * cell
    height = header + rows * (cell + bar)
    sheet = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(sheet)
    d.text((28, 20), "game-assets", fill=TEXT, font=font(30))
    d.text((28, 54), "共享美术资产库 · 首批可复用资产", fill=MUTED, font=font(15))
    d.line([(0, header - 1), (width, header - 1)], fill=(48, 56, 66), width=1)
    d.text((width - 28, 28), "MANIFEST.json", fill=ACCENT, font=font(14), anchor="ra")

    for i, asset in enumerate(assets):
        col = i % cols
        row = i // cols
        x = col * cell
        y = header + row * (cell + bar)
        d.rectangle([x + 6, y + 6, x + cell - 6, y + cell + bar - 6], fill=CARD)
        img = Image.open(preview_dir / f"{asset['id']}.png").convert("RGB")
        img = img.resize((cell - 16, cell - 16), Image.LANCZOS)
        sheet.paste(img, (x + 8, y + 8))
        aid, lic, tris = label(asset)
        d.text((x + 14, y + cell + 8), aid, fill=TEXT, font=font(17))
        d.text((x + 14, y + cell + 31), lic, fill=MUTED, font=font(13))
        if tris:
            d.text((x + cell - 14, y + cell + 31), tris, fill=ACCENT, font=font(12), anchor="ra")

    if info_tile:
        idx = len(assets)
        col = idx % cols
        row = idx // cols
        x = col * cell
        y = header + row * (cell + bar)
        d.rectangle([x + 6, y + 6, x + cell - 6, y + cell + bar - 6], fill=CARD)
        n = manifest["asset_count"]
        n_glb = sum(1 for a in manifest["assets"] for f in a["files"] if f["path"].endswith(".glb"))
        d.text((x + 24, y + 28), f"{n} assets", fill=ACCENT, font=font(28))
        d.text((x + 24, y + 68), f"{manifest['total_bytes'] / 1e6:.1f} MB · {n_glb} GLB entries", fill=TEXT, font=font(14))
        lines = [f"{cat} {v['assets']}" for cat, v in manifest["categories"].items()]
        yy = y + 104
        for line in lines:
            d.text((x + 24, yy), line, fill=MUTED, font=font(14))
            yy += 21
        d.text((x + 24, yy + 12), "CC0 / CC-BY / Original", fill=TEXT, font=font(13))
        d.text((x + 24, yy + 34), "sha256 校验 · 无 .import", fill=MUTED, font=font(13))

    sheet.save(out, optimize=True)
    print(f"SHEET {out} {sheet.size}")


def make_gif(root: Path):
    frames_dir = root / "previews" / "turntable" / "kaykit-knight"
    frames = sorted(frames_dir.glob("frame_*.png"))
    if not frames:
        print("GIF skipped: no turntable frames")
        return
    out = root / "previews" / "turntable-kaykit-knight.gif"
    if shutil.which("ffmpeg"):
        vf = ("scale=384:384:flags=lanczos,split[s0][s1];"
              "[s0]palettegen=max_colors=128[p];[s1][p]paletteuse=dither=bayer")
        subprocess.run([
            "ffmpeg", "-y", "-loglevel", "error", "-framerate", "12",
            "-i", str(frames_dir / "frame_%03d.png"), "-vf", vf, "-loop", "0", str(out),
        ], check=True)
    else:
        imgs = [Image.open(f).convert("RGB").resize((384, 384), Image.LANCZOS) for f in frames]
        imgs[0].save(out, save_all=True, append_images=imgs[1:], duration=83, loop=0, optimize=True)
    print(f"GIF {out} {out.stat().st_size} bytes")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--manifest", required=True)
    p.add_argument("--root", required=True)
    args = p.parse_args()
    root = Path(args.root).resolve()
    manifest = json.loads(Path(args.manifest).read_text(encoding="utf-8"))
    assets = manifest["assets"]
    by_id = {a["id"]: a for a in assets}
    chars = [by_id[i] for i in ["kaykit-knight", "kaykit-mage", "kaykit-rogue",
                                "kaykit-rogue-hooded", "taoyao"]]
    others = [by_id[i] for i in ["khronos-fox", "tripo-car", "tripo-kart",
                                 "tripo-windmill", "foliage-tree-chunju",
                                 "foliage-bamboo-qingyu", "foliage-bush-xiuqiu",
                                 "foliage-rock-taiyan"]]
    draw_sheet(chars, root / "previews", root / "previews" / "characters-contact-sheet.png",
               cols=3, cell=460, header=96, info_tile=True, manifest=manifest)
    draw_sheet(others, root / "previews", root / "previews" / "props-nature-contact-sheet.png",
               cols=4, cell=400, header=96)
    make_gif(root)


if __name__ == "__main__":
    main()
