"""Asset smoke check for the T-20261128-002 art pack.

Run: python3 tools/verify_assets.py
Checks file presence, dimensions, frame layout, manifest regions, fonts, and
the 1080x2400/720x1600 evidence shots. Prints ART_ASSETS_OK checks=N.
"""
from __future__ import annotations

import json
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "assets", "art")
SHOTS = os.path.join(ROOT, "docs", "shots")
checks = 0
fails = []


def check(cond, msg):
    global checks
    checks += 1
    if not cond:
        fails.append(msg)


def size(path, wh):
    p = os.path.join(ROOT, path)
    check(os.path.exists(p), f"missing {path}")
    if not os.path.exists(p):
        return
    im = Image.open(p)
    check(im.size == wh, f"{path} size {im.size} != {wh}")


def main():
    # font files
    for f in ("NotoSansSC-Regular.otf", "NotoSansSC-Bold.otf",
              "NotoSerifSC-Bold.otf", "NotoSerifSC-Black.otf",
              "OFL-NotoSansSC.txt", "OFL-NotoSerifSC.txt"):
        p = os.path.join(ROOT, "assets", "fonts", f)
        check(os.path.exists(p) and os.path.getsize(p) > 1000, f"font {f}")
    # characters
    for key in ("shen", "cen", "sang"):
        for anim in ("idle", "attack"):
            p = f"assets/art/chars/{key}_{anim}_4.png"
            size(p, (2048, 512))
        size(f"assets/art/chars/portrait_{key}_512.png", (512, 512))
        size(f"assets/art/chars/avatar_{key}_256.png", (256, 256))
    # enemies
    for key, second in (("gray_nightmare", "attack"), ("vein_spider", "attack"),
                        ("molten_lizard", "attack"), ("charcoal_puppet", "fuse")):
        for anim in ("idle", second):
            p = f"assets/art/enemies/{key}_{anim}_4.png"
            size(p, (1024, 256))
    # boss
    size("assets/art/boss/boss_chilu_idle_2.png", (1536, 768))
    size("assets/art/boss/boss_chilu_cast_2.png", (1536, 768))
    size("assets/art/boss/boss_chilu_portrait.png", (512, 512))
    # background
    for f in ("bg_back.png", "bg_mid.png", "bg_fg.png", "bg_full_1080x2400.png"):
        size(f"assets/art/bg/{f}", (1080, 2400))
    # ui
    for f, wh in (("ui/ui_logo_1024x512.png", (1024, 512)),
                  ("ui/ui_card_frame_shen.png", (600, 520)),
                  ("ui/ui_card_frame_cen.png", (600, 520)),
                  ("ui/ui_card_frame_sang.png", (600, 520)),
                  ("ui/ui_timer_frame.png", (600, 44)),
                  ("ui/ui_hp_boss_frame.png", (1040, 40)),
                  ("ui/ui_overlay_victory.png", (900, 420)),
                  ("ui/ui_overlay_defeat.png", (900, 420))):
        size(f"assets/art/{f}", wh)
    icons = os.listdir(os.path.join(ART, "ui", "icons"))
    check(len(icons) >= 24, f"icons {len(icons)} < 24")
    # vfx strips
    for name in ("sword_arc", "talisman_fire", "heal_petals", "shield_hex",
                 "hit_spark", "death_ember", "warn_circle", "fuse_pulse"):
        size(f"assets/art/vfx/{name}_8.png", (2048, 256))
    size("assets/art/vfx/vfx_atlas_2048.png", (2048, 2048))
    # atlases + manifest
    size("assets/art/atlas/atlas_battle_2048.png", (2048, 2048))
    size("assets/art/atlas/atlas_ui_1024.png", (1024, 1024))
    mp = os.path.join(ART, "atlas", "manifest.json")
    check(os.path.exists(mp), "manifest missing")
    if os.path.exists(mp):
        m = json.load(open(mp, encoding="utf-8"))
        check(len(m["atlases"]["battle"]["regions"]) >= 56, "battle regions")
        check(len(m["characters"]) == 3, "3 characters")
        check(len(m["enemies"]) == 4, "4 enemies")
        check(m["boss"]["size"] == [768, 768], "boss size")
        check(m["vfx"]["sword_arc"]["frames"] == 8, "vfx frames")
        check("pivots" in m and "ui" in m, "pivot/ui")
    # evidence shots
    for f, wh in (("01_gameplay_1080x2400.png", (1080, 2400)),
                  ("03_gameplay_720x1600.png", (720, 1600)),
                  ("04_gameplay_1080x2340.png", (1080, 2340)),
                  ("05_gameplay_25pct_270x600.png", (270, 600)),
                  ("06_art_board_1080x2400.png", (1080, 2400))):
        size(f"docs/shots/{f}", wh)
    check(os.path.exists(os.path.join(SHOTS, "art_preview_8s.gif")), "gif")
    check(os.path.exists(os.path.join(SHOTS, "07_silhouette_and_25pct.png")), "silhouette")
    # scene/scripts
    check(os.path.exists(os.path.join(ROOT, "scenes", "art_preview.tscn")), "scene")
    check(os.path.exists(os.path.join(ROOT, "scripts", "art_preview.gd")), "script")
    # report
    if fails:
        print("ART_ASSETS_FAIL")
        for f in fails:
            print(" -", f)
        sys.exit(1)
    print(f"ART_ASSETS_OK checks={checks}")


if __name__ == "__main__":
    main()
