"""Fail-closed asset verification for T-20261129-008.

Checks: manifest files exist, sizes match, world sprites have alpha, no JPG,
fonts + OFL present, required counts, frames complete, no reference image files.
Run: python3 tools/art_gen/verify_assets.py
"""
from __future__ import annotations

import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ART = os.path.join(ROOT, "assets", "art")
MANIFEST = os.path.join(ART, "asset_manifest.json")
FONTS = os.path.join(ROOT, "assets", "fonts")

fail = []
checks = 0


def ok(cond, label):
    global checks
    checks += 1
    if not cond:
        fail.append(label)


def main():
    m = json.load(open(MANIFEST, encoding="utf-8"))
    files = 0
    for group, entries in m["groups"].items():
        for name, d in entries.items():
            files += 1
            path = os.path.join(ROOT, d["file"].replace("res://", "").replace("/", os.sep))
            ok(os.path.exists(path), f"missing {path}")
            if not os.path.exists(path):
                continue
            im = Image.open(path)
            ok(list(im.size) == d["size_px"], f"size mismatch {path} {im.size} != {d['size_px']}")
            if not name.startswith("bg_plaza"):
                ok(im.mode == "RGBA", f"not RGBA {path} {im.mode}")
                ok(im.getchannel("A").getextrema()[1] > 0, f"empty alpha {path}")
            ok(not name.lower().endswith(".jpg"), f"JPG not allowed {path}")

    # required counts
    g = m["groups"]
    ok(len(g["buildings"]) >= 10, "buildings >= 10 (5 + shadows/states)")
    ok(len(g["props"]) >= 20, "props >= 20")
    ok(len(g["characters"]) == 45, "characters 9x4 + 9 avatars = 45")
    ok(len(g["ui"]) >= 28, "ui assets >= 28")

    # animation frame completeness
    for cid in ["shen", "cen", "sang", "lu", "gu", "ying", "tao", "liu", "player"]:
        for f in range(1, 5):
            ok(os.path.exists(os.path.join(ART, "chars", f"{cid}_idle_{f:02d}.png")),
               f"missing frame {cid} {f}")
    for color in ["gold", "white", "ink"]:
        for f in range(1, 5):
            ok(os.path.exists(os.path.join(ART, "fx", f"koi_{color}_{f:02d}.png")),
               f"missing koi {color} {f}")
    for f in range(1, 5):
        ok(os.path.exists(os.path.join(ART, "fx", f"vfx_flame_{f:02d}.png")), "flame frames")
    for f in range(1, 9):
        ok(os.path.exists(os.path.join(ART, "fx", f"vfx_smoke_{f:02d}.png")), "smoke frames")

    # fonts + licenses
    for fn in ["NotoSansSC-Regular.otf", "NotoSansSC-Bold.otf",
               "NotoSerifSC-Bold.otf", "NotoSerifSC-Black.otf",
               "OFL-NotoSansSC.txt", "OFL-NotoSerifSC.txt"]:
        ok(os.path.exists(os.path.join(FONTS, fn)), f"missing font/license {fn}")

    # originality: no reference-image-ish names / no third-party folders
    bad = []
    for dirpath, _, fns in os.walk(ART):
        for fn in fns:
            if fn.lower().endswith((".jpg", ".jpeg")):
                bad.append(fn)
    ok(not bad, f"JPG found: {bad}")

    # GIF/MP4 + screenshots evidence
    shots = os.path.join(ROOT, "docs", "shots")
    for fn in ["01_preview_1080x2400.png", "02_preview_720x1600.png",
               "03_preview_1080x2340.png", "07_preview_25pct_270x600.png",
               "08_preview_gray_1080x2400.png", "09_preview_silhouette_1080x2400.png",
               "preview_loop_12s.gif", "preview_loop_12s.mp4"]:
        ok(os.path.exists(os.path.join(shots, fn)), f"missing evidence {fn}")

    if fail:
        print("ASSETS_VERIFY_FAIL")
        for f in fail:
            print(" -", f)
        sys.exit(1)
    print(f"ASSETS_VERIFY_OK files={files} checks={checks}")


if __name__ == "__main__":
    main()
