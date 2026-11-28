"""Portraits, avatars, atlases and the machine-readable manifest."""
from __future__ import annotations

import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter

from chibi import draw_cen, draw_sang, draw_shen
from enemies import draw_boss
from theme import (
    AMBER, AMBER_LO, GOLD, INK, MINT, MOSS, PAPER, PAPER_HI, VERMILION,
    VERMILION_HI, font, rgba, save, SERIF_BLACK,
)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ART = os.path.join(ROOT, "assets", "art")
CH = os.path.join(ART, "chars")
EN = os.path.join(ART, "enemies")
BOSS = os.path.join(ART, "boss")
UI = os.path.join(ART, "ui")
ATL = os.path.join(ART, "atlas")
DOCS = os.path.join(ROOT, "docs")
WIP = os.path.join(DOCS, "shots", "art-impl")

ALLIES = {
    "shen": ("沈砚秋", "剑修·护阵", draw_shen, (45, 74, 80)),
    "cen": ("岑灼", "符修·焚阵", draw_cen, (208, 67, 43)),
    "sang": ("桑小满", "药修·回春", draw_sang, (110, 139, 90)),
}


def circle_bg(role_rgb, size=512):
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = cy = size // 2
    R = size // 2 - 6
    # ink wash backdrop
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=(17, 21, 24, 255))
    # emissive under-glow
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([cx - R, cy + R * 0.05, cx + R, cy + R * 1.1], fill=rgba(AMBER, 60))
    gd.ellipse([cx - R * 0.8, cy - R * 0.9, cx + R * 0.35, cy], fill=rgba(MINT, 22))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(40)))
    # seal watermark
    d = ImageDraw.Draw(img)
    d.arc([cx - R * 0.8, cy - R * 0.8, cx + R * 0.8, cy + R * 0.8], 0, 360,
          fill=rgba(role_rgb, 70), width=3)
    d.arc([cx - R * 0.64, cy - R * 0.64, cx + R * 0.64, cy + R * 0.64], 0, 360,
          fill=rgba(role_rgb, 45), width=2)
    for i in range(12):
        a = i * math.tau / 12
        d.line([(cx + math.cos(a) * R * 0.8, cy + math.sin(a) * R * 0.8),
                (cx + math.cos(a) * R * 0.88, cy + math.sin(a) * R * 0.88)],
               fill=rgba(PAPER, 60), width=2)
    # role rim
    d.arc([cx - R, cy - R, cx + R, cy + R], 110, 250, fill=rgba(role_rgb, 200), width=6)
    d.arc([cx - R, cy - R, cx + R, cy + R], 20, 70, fill=rgba(AMBER, 160), width=4)
    # vignette
    vig = Image.new("L", (size, size), 0)
    vd = ImageDraw.Draw(vig)
    vd.ellipse([cx - R, cy - R, cx + R, cy + R], fill=255)
    vd.ellipse([cx - R * 0.7, cy - R * 0.7, cx + R * 0.7, cy + R * 0.7], fill=255)
    return img


def cut_circle(img, R):
    mask = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(mask)
    c = img.size[0] // 2
    d.ellipse([c - R, c - R, c + R, c + R], fill=255)
    out = img.copy()
    out.putalpha(mask)
    return out


def portraits():
    os.makedirs(CH, exist_ok=True)
    for key, (name, role, fn, rgb) in ALLIES.items():
        idle = fn(0, "idle").resize((1024, 1024), Image.LANCZOS)
        crop = idle.crop((140, 26, 884, 770)).resize((512, 512), Image.LANCZOS)
        bg = circle_bg(rgb)
        bg.alpha_composite(crop)
        # subtle warm rim on shoulders
        rim = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
        save(bg, os.path.join(CH, f"portrait_{key}_512.png"))
        # avatar medallion 256 with bronze ring
        av = bg.copy()
        av = cut_circle(av, 244)
        d = ImageDraw.Draw(av)
        d.arc([6, 6, 506, 506], 0, 360, fill=(70, 56, 36, 255), width=10)
        d.arc([6, 6, 506, 506], 200, 340, fill=GOLD, width=5)
        av = av.resize((256, 256), Image.LANCZOS)
        save(av, os.path.join(CH, f"avatar_{key}_256.png"))
        # card portrait 400 (same art, fits card slot)
        bg.resize((400, 400), Image.LANCZOS).save(os.path.join(CH, f"card_{key}_400.png"))
        print("portrait", key)
    # boss portrait & avatar
    boss = draw_boss(0, "idle")
    crop = boss.crop((120, 30, 648, 558)).resize((512, 512), Image.LANCZOS)
    bg = circle_bg((120, 110, 130))
    bg.alpha_composite(crop)
    save(bg, os.path.join(BOSS, "boss_chilu_portrait.png"))
    av = cut_circle(bg, 244)
    d = ImageDraw.Draw(av)
    d.arc([6, 6, 506, 506], 0, 360, fill=(70, 56, 36, 255), width=10)
    d.arc([6, 6, 506, 506], 200, 340, fill=(147, 135, 158, 255), width=5)
    av.resize((256, 256), Image.LANCZOS).save(os.path.join(BOSS, "boss_chilu_avatar_256.png"))
    print("portrait boss")


def frame_from_sheet(path, f, cell):
    sheet = Image.open(path).convert("RGBA")
    return sheet.crop((f * cell, 0, (f + 1) * cell, min(sheet.height, cell)))


def build_battle_atlas():
    os.makedirs(ATL, exist_ok=True)
    atlas = Image.new("RGBA", (2048, 2048), (0, 0, 0, 0))
    regions = {}
    row = 0
    for key in ("shen", "cen", "sang"):
        for anim in ("idle", "attack"):
            path = os.path.join(CH, f"{key}_{anim}_4.png")
            for f in range(4):
                cell = frame_from_sheet(path, f, 512).resize((256, 256), Image.LANCZOS)
                x, y = f * 256, row * 256
                atlas.alpha_composite(cell, (x, y))
                regions[f"{key}_{anim}_{f}"] = [x, y, 256, 256]
        row += 1
    enemy_map = {
        "gray_nightmare": "attack", "vein_spider": "attack",
        "molten_lizard": "attack", "charcoal_puppet": "fuse",
    }
    for key, second in enemy_map.items():
        for anim in ("idle", second):
            path = os.path.join(EN, f"{key}_{anim}_4.png")
            for f in range(4):
                cell = frame_from_sheet(path, f, 256)
                x, y = f * 256, row * 256
                atlas.alpha_composite(cell, (x, y))
                regions[f"{key}_{anim}_{f}"] = [x, y, 256, 256]
        row += 1
    # last row: ally 3/4 busts and boss silhouette reference thumbnails
    for i, key in enumerate(("shen", "cen", "sang")):
        av = Image.open(os.path.join(CH, f"avatar_{key}_256.png")).convert("RGBA")
        atlas.alpha_composite(av, (i * 256, 7 * 256))
        regions[f"avatar_{key}"] = [i * 256, 7 * 256, 256, 256]
    boss_av = Image.open(os.path.join(BOSS, "boss_chilu_avatar_256.png")).convert("RGBA")
    atlas.alpha_composite(boss_av, (3 * 256, 7 * 256))
    regions["avatar_boss_chilu"] = [3 * 256, 7 * 256, 256, 256]
    atlas.save(os.path.join(ATL, "atlas_battle_2048.png"))
    print("atlas battle 2048")
    return regions


def build_ui_atlas(battle_regions):
    atlas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    regions = {}
    # 2x2 portraits 256
    for i, key in enumerate(("shen", "cen", "sang")):
        im = Image.open(os.path.join(CH, f"card_{key}_400.png")).convert("RGBA").resize((256, 256))
        x, y = (i % 2) * 256, (i // 2) * 256
        atlas.alpha_composite(im, (x, y))
        regions[f"portrait_{key}_256"] = [x, y, 256, 256]
    boss_p = Image.open(os.path.join(BOSS, "boss_chilu_portrait.png")).convert("RGBA").resize((256, 256))
    atlas.alpha_composite(boss_p, (256, 256))
    regions["portrait_boss_256"] = [256, 256, 256, 256]
    # icons 8x4 grid at x=512
    icons = sorted(os.listdir(os.path.join(UI, "icons")))
    for i, name in enumerate(icons):
        im = Image.open(os.path.join(UI, "icons", name)).convert("RGBA").resize((128, 128))
        x = 512 + (i % 8) * 128
        y = (i // 8) * 128
        atlas.alpha_composite(im, (x, y))
        regions[f"icon_{name[:-4]}"] = [x, y, 128, 128]
    # lower-left: boss portrait larger and stars, seal, banner
    atlas.alpha_composite(boss_p.resize((256, 256)), (0, 512))
    regions["portrait_boss_256b"] = [0, 512, 256, 256]
    seal = Image.open(os.path.join(UI, "ui_seal_captain.png")).convert("RGBA").resize((256, 256))
    atlas.alpha_composite(seal, (256, 512))
    regions["seal_captain_256"] = [256, 512, 256, 256]
    star_on = Image.open(os.path.join(UI, "ui_star_on.png")).convert("RGBA").resize((96, 96))
    star_off = Image.open(os.path.join(UI, "ui_star_off.png")).convert("RGBA").resize((96, 96))
    atlas.alpha_composite(star_on, (512, 512))
    atlas.alpha_composite(star_off, (512 + 96, 512))
    regions["star_on"] = [512, 512, 96, 96]
    regions["star_off"] = [608, 512, 96, 96]
    banner = Image.open(os.path.join(UI, "ui_captain_banner.png")).convert("RGBA").resize((128, 128))
    atlas.alpha_composite(banner, (720, 512))
    regions["captain_banner"] = [720, 512, 128, 128]
    cd = Image.open(os.path.join(UI, "ui_cd_ring.png")).convert("RGBA")
    atlas.alpha_composite(cd, (848, 512))
    regions["cd_ring"] = [848, 512, 128, 128]
    # empty area at 512..1024, 640..1024: ally idle frame 0 thumbnails for docs
    for i, key in enumerate(("shen", "cen", "sang")):
        im = Image.open(os.path.join(CH, f"{key}_idle_4.png")).convert("RGBA").crop((0, 0, 512, 512)).resize((256, 256))
        atlas.alpha_composite(im, (512 + i * 160, 700))
    atlas.save(os.path.join(ATL, "atlas_ui_1024.png"))
    print("atlas ui 1024")
    return regions


def write_manifest(battle_regions, ui_regions):
    manifest = {
        "project": "拾烬行 · 原创修仙竖屏自动战斗",
        "version": "T-20261128-002",
        "source": "procedural art generated by tools/art_gen (Pillow); no external image assets",
        "palette": {
            "ink": "#0A0C0F", "basalt": "#22272B", "paper": "#E9DFC8",
            "amber": "#F2A33C", "amber_hi": "#FFC970", "ember": "#FF7A34",
            "mint": "#7FE6C3", "mint_lo": "#389C80", "vermilion": "#D0432B",
            "ink_teal": "#2D4A50", "moss": "#6E8B5A", "enemy_gray_purple": "#5B5364",
        },
        "design": {
            "base_resolution": [1080, 2400], "safe_area": [1080, 2340],
            "adaptations": [[720, 1600], [1080, 2340], [1080, 2400]],
            "fps": 30, "engine": "Godot 4.6", "orientation": "portrait",
        },
        "characters": {
            "shen": {"name": "沈砚秋", "role": "剑修·护阵", "captain": True,
                     "color": "#2D4A50", "skill_color": "#7FE6C3",
                     "sprite": "assets/art/chars/shen_idle_4.png",
                     "attack": "assets/art/chars/shen_attack_4.png",
                     "portrait": "assets/art/chars/portrait_shen_512.png",
                     "avatar": "assets/art/chars/avatar_shen_256.png",
                     "pivot": [0.5, 0.969], "frame_size": [512, 512], "frames": 4},
            "cen": {"name": "岑灼", "role": "符修·焚阵", "captain": False,
                    "color": "#D0432B", "skill_color": "#FF7A34",
                    "sprite": "assets/art/chars/cen_idle_4.png",
                    "attack": "assets/art/chars/cen_attack_4.png",
                    "portrait": "assets/art/chars/portrait_cen_512.png",
                    "avatar": "assets/art/chars/avatar_cen_256.png",
                    "pivot": [0.5, 0.969], "frame_size": [512, 512], "frames": 4},
            "sang": {"name": "桑小满", "role": "药修·回春", "captain": False,
                     "color": "#6E8B5A", "skill_color": "#7FE6C3",
                     "sprite": "assets/art/chars/sang_idle_4.png",
                     "attack": "assets/art/chars/sang_attack_4.png",
                     "portrait": "assets/art/chars/portrait_sang_512.png",
                     "avatar": "assets/art/chars/avatar_sang_256.png",
                     "pivot": [0.5, 0.969], "frame_size": [512, 512], "frames": 4},
        },
        "enemies": {
            "gray_nightmare": {"name": "灰魇", "anim2": "attack", "color": "#5B5364",
                               "sprite": "assets/art/enemies/gray_nightmare_idle_4.png",
                               "pivot": [0.5, 0.953], "frame_size": [256, 256]},
            "vein_spider": {"name": "蚀脉蛛", "anim2": "attack", "color": "#5B5364",
                            "sprite": "assets/art/enemies/vein_spider_idle_4.png",
                            "pivot": [0.5, 0.953], "frame_size": [256, 256]},
            "molten_lizard": {"name": "熔壳蜥", "anim2": "attack", "color": "#5B5364",
                              "sprite": "assets/art/enemies/molten_lizard_idle_4.png",
                              "pivot": [0.5, 0.953], "frame_size": [256, 256]},
            "charcoal_puppet": {"name": "炭傀", "anim2": "fuse", "color": "#5B5364",
                                "sprite": "assets/art/enemies/charcoal_puppet_idle_4.png",
                                "pivot": [0.5, 0.953], "frame_size": [256, 256]},
        },
        "boss": {"id": "chilu", "name": "噬脉傀·赤炉", "size": [768, 768],
                 "idle": "assets/art/boss/boss_chilu_idle_2.png",
                 "cast": "assets/art/boss/boss_chilu_cast_2.png",
                 "portrait": "assets/art/boss/boss_chilu_portrait.png",
                 "avatar": "assets/art/boss/boss_chilu_avatar_256.png",
                 "pivot": [0.5, 0.961], "display_height_1080": 420},
        "background": {
            "full": "assets/art/bg/bg_full_1080x2400.png",
            "layers": ["assets/art/bg/bg_back.png", "assets/art/bg/bg_mid.png",
                       "assets/art/bg/bg_fg.png"],
            "size": [1080, 2400],
            "safe_dark_top_px": 520, "safe_dark_bottom_px": 700,
        },
        "ui": {
            "logo": "assets/art/ui/ui_logo_1024x512.png",
            "panel_ink": {"file": "assets/art/ui/ui_panel_ink.png", "nine_slice_margin": 56},
            "report_strip": "assets/art/ui/ui_report_strip.png",
            "cards": {
                "shen": "assets/art/ui/ui_card_frame_shen.png",
                "cen": "assets/art/ui/ui_card_frame_cen.png",
                "sang": "assets/art/ui/ui_card_frame_sang.png",
                "display_size": [300, 260], "nine_slice_margin": 60,
            },
            "portrait_frame": "assets/art/ui/ui_portrait_frame.png",
            "seal_captain": "assets/art/ui/ui_seal_captain.png",
            "chip_realm": "assets/art/ui/ui_chip_realm.png",
            "chip_enemy": "assets/art/ui/ui_chip_enemy.png",
            "plaque_stage": "assets/art/ui/ui_plaque_stage.png",
            "captain_banner": "assets/art/ui/ui_captain_banner.png",
            "buttons": {
                "trust_off": "assets/art/ui/ui_button_trust_off.png",
                "trust_on": "assets/art/ui/ui_button_trust_on.png",
                "auto_off": "assets/art/ui/ui_button_auto_off.png",
                "auto_on": "assets/art/ui/ui_button_auto_on.png",
                "speed_1": "assets/art/ui/ui_button_speed_1.png",
                "speed_2": "assets/art/ui/ui_button_speed_2.png",
                "back": "assets/art/ui/ui_button_back.png",
                "display_min": [120, 88],
            },
            "bars": {
                "ally": {"frame": "assets/art/ui/ui_hp_ally_frame.png",
                         "fill": "assets/art/ui/ui_hp_ally_fill.png", "display": [120, 12]},
                "enemy": {"frame": "assets/art/ui/ui_hp_enemy_frame.png",
                          "fill": "assets/art/ui/ui_hp_enemy_fill.png", "display": [96, 10]},
                "boss": {"frame": "assets/art/ui/ui_hp_boss_frame.png",
                         "fill": "assets/art/ui/ui_hp_boss_fill.png", "display": [520, 18]},
                "shield": "assets/art/ui/ui_hp_shield_overlay.png",
                "timer": {"frame": "assets/art/ui/ui_timer_frame.png",
                          "fill": "assets/art/ui/ui_timer_fill.png",
                          "danger": "assets/art/ui/ui_timer_danger.png", "display": [300, 20]},
            },
            "stars": {"on": "assets/art/ui/ui_star_on.png", "off": "assets/art/ui/ui_star_off.png",
                      "display": 24},
            "cooldown_ring": "assets/art/ui/ui_cd_ring.png",
            "icons": {n[:-4]: f"assets/art/ui/icons/{n}" for n in sorted(os.listdir(os.path.join(UI, "icons")))},
        },
        "vfx": {
            name: {"sheet": f"assets/art/vfx/{name}_8.png", "frames": 8,
                   "frame_size": [256, 256], "fps": fps, "anchor": [0.5, 0.7],
                   "additive_ok": name not in ("warn_circle", "fuse_pulse"),
                   "max_concurrent": 6}
            for name, fps in {
                "sword_arc": 24, "talisman_fire": 20, "heal_petals": 16,
                "shield_hex": 20, "hit_spark": 30, "death_ember": 20,
                "warn_circle": 10, "fuse_pulse": 12,
            }.items()
        },
        "atlases": {
            "battle": {"file": "assets/art/atlas/atlas_battle_2048.png",
                       "size": [2048, 2048], "cell": 256, "regions": battle_regions},
            "ui": {"file": "assets/art/atlas/atlas_ui_1024.png",
                   "size": [1024, 1024], "regions": ui_regions},
        },
        "pivots": {"ally_feet": [0.5, 0.969], "enemy_feet": [0.5, 0.953],
                   "boss_feet": [0.5, 0.961], "vfx_anchor": [0.5, 0.7]},
        "performance_notes": {
            "max_additive_vfx_layers": 3, "max_floating_numbers": 8,
            "alpha_cap": 0.75, "atlas_material": "CanvasItem / AtlasTexture",
            "frame_fps_note": "idle 8fps, attack 16fps, vfx per-effect fps",
        },
    }
    os.makedirs(ATL, exist_ok=True)
    with open(os.path.join(ATL, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    print("manifest written")


def contact_sheet():
    os.makedirs(WIP, exist_ok=True)
    sheet = Image.new("RGBA", (1080, 1400), (24, 27, 30, 255))
    for i, key in enumerate(("shen", "cen", "sang")):
        im = Image.open(os.path.join(CH, f"portrait_{key}_512.png")).convert("RGBA").resize((320, 320))
        sheet.alpha_composite(im, (30 + i * 350, 30))
        av = Image.open(os.path.join(CH, f"avatar_{key}_256.png")).convert("RGBA")
        sheet.alpha_composite(av, (30 + i * 350, 370))
    boss = Image.open(os.path.join(BOSS, "boss_chilu_portrait.png")).convert("RGBA").resize((320, 320))
    sheet.alpha_composite(boss, (30, 650))
    for i, key in enumerate(("gray_nightmare", "vein_spider", "molten_lizard", "charcoal_puppet")):
        im = Image.open(os.path.join(EN, f"{key}_idle_4.png")).convert("RGBA").crop((0, 0, 256, 256)).resize((240, 240))
        sheet.alpha_composite(im, (380 + (i % 3) * 230, 650 + (i // 3) * 240))
    sheet.save(os.path.join(WIP, "wip_portraits.png"))


def main():
    portraits()
    br = build_battle_atlas()
    ur = build_ui_atlas(br)
    write_manifest(br, ur)
    contact_sheet()
    print("ASSETS_OK")


if __name__ == "__main__":
    main()
