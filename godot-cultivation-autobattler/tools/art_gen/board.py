"""Art board 1080x2400 (characters / enemies / boss / UI / VFX / atlas)
and a silhouette + 25% readability proof."""
from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw, ImageFilter

from theme import (
    AMBER, AMBER_HI, AMBER_LO, EMBER, GOLD, INK, MINT, MOSS, PAPER, PAPER_HI,
    SANS, SANS_BOLD, SERIF, SERIF_BLACK, VERMILION, font, rgba,
)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ART = os.path.join(ROOT, "assets", "art")
SHOTS = os.path.join(ROOT, "docs", "shots")
OUT = os.path.join(SHOTS, "06_art_board_1080x2400.png")
SIL = os.path.join(SHOTS, "07_silhouette_and_25pct.png")


def tex(path):
    return Image.open(os.path.join(ART, path)).convert("RGBA")


def sprite_from_sheet(path, frame, cell):
    im = tex(path)
    return im.crop((frame * cell, 0, (frame + 1) * cell, cell))


def fit_h(im, h):
    w = int(im.width * h / im.height)
    return im.resize((w, h), Image.LANCZOS)


def bg(W=1080, H=2400):
    img = Image.new("RGBA", (W, H), (17, 21, 25, 255))
    d = ImageDraw.Draw(img)
    for x in range(0, W, 60):
        d.line([(x, 0), (x, H)], fill=(255, 255, 255, 6))
    for y in range(0, H, 60):
        d.line([(0, y), (W, y)], fill=(255, 255, 255, 6))
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([-300, -400, 700, 900], fill=rgba(AMBER, 24))
    gd.ellipse([600, 900, 1500, 2100], fill=rgba(MINT, 14))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(140)))
    return img


def text(d, xy, s, size, color=PAPER, f=SANS_BOLD, anchor="la", stroke=0):
    d.text(xy, s, font=font(f, size), fill=color, anchor=anchor,
           stroke_width=stroke, stroke_fill=(8, 10, 12, 255))


def plate(img, box, border=(58, 74, 78, 255), fill=(21, 26, 30, 235), accent=None):
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = box
    d.rounded_rectangle([x0, y0, x1, y1], radius=14, fill=fill, outline=border, width=2)
    if accent:
        d.rectangle([x0 + 1, y0 + 16, x0 + 5, y1 - 16], fill=accent)


def label_section(img, y, num, title, sub=""):
    d = ImageDraw.Draw(img)
    d.line([(48, y), (1032, y)], fill=(120, 104, 78, 120), width=1)
    text(d, (48, y + 14), f"{num} · {title}", 27, AMBER_HI, SERIF_BLACK)
    if sub:
        text(d, (1032, y + 20), sub, 18, (150, 144, 132, 255), SANS, anchor="ra")


def put_center(img, im, cx, foot_y):
    img.alpha_composite(im, (int(cx - im.width / 2), int(foot_y - im.height)))


def build_board():
    W, H = 1080, 2400
    img = bg(W, H)
    d = ImageDraw.Draw(img)
    # header
    text(d, (48, 36), "T-20261128-002 · GAME ART PASS", 19, AMBER, SANS_BOLD)
    text(d, (48, 66), "拾烬行 · 原创美术", 56, PAPER_HI, SERIF_BLACK)
    text(d, (48, 138), "3 chibi 角色 · 4 蚀灵 + 1 Boss · 竖屏 HUD · 8 组 VFX · 2048 战斗图集",
         20, (198, 190, 172, 255), SANS)
    text(d, (48, 168), "1080×2400 设计 / 720×1600 适配 / 30 FPS 目标 · 未调用参考图素材",
         18, (150, 144, 132, 255), SANS)
    logo = tex("ui/ui_logo_1024x512.png")
    logo = logo.resize((260, 130), Image.LANCZOS)
    img.alpha_composite(logo, (790, 24))

    # ---------- allies
    label_section(img, 210, "01", "我方小队 / ALLIES", "3 人 · 2.5 头身 · 512px")
    allies = [
        ("shen", "沈砚秋", "剑修 · 护阵 · Lv12", "★★★★ · HP 4200", (92, 132, 134, 255),
         "chars/shen_idle_4.png", "chars/avatar_shen_256.png", "宗主"),
        ("cen", "岑灼", "符修 · 焚阵 · Lv11", "★★★ · HP 2600", VERMILION,
         "chars/cen_idle_4.png", "chars/avatar_cen_256.png", ""),
        ("sang", "桑小满", "药修 · 回春 · Lv11", "★★★★ · HP 3000", (150, 176, 112, 255),
         "chars/sang_idle_4.png", "chars/avatar_sang_256.png", ""),
    ]
    for i, (key, name, role, stat, accent, sheet, avatar, cap) in enumerate(allies):
        x0 = 48 + i * 332
        plate(img, (x0, 255, x0 + 312, 635), border=accent, accent=accent)
        av = tex(avatar).resize((86, 86), Image.LANCZOS)
        img.alpha_composite(av, (x0 + 16, 272))
        text(d, (x0 + 114, 276), name, 28, PAPER_HI, SERIF_BLACK)
        text(d, (x0 + 114, 314), role, 18, (190, 184, 168, 255), SANS)
        text(d, (x0 + 114, 340), stat, 17, AMBER_HI, SANS)
        text(d, (x0 + 114, 362), "512px · idle4 + attack4", 14, (130, 126, 116, 255), SANS)
        if cap:
            seal = tex("ui/ui_seal_captain.png").resize((44, 44), Image.LANCZOS)
            img.alpha_composite(seal, (x0 + 260, 266))
        sp = fit_h(sprite_from_sheet(os.path.join(ART, sheet), 0, 512), 235)
        put_center(img, sp, x0 + 156, 618)
        plate_h = 0

    # ---------- enemies
    label_section(img, 630, "02", "蚀灵 / ENEMIES", "灰魇 · 蚀脉蛛 · 熔壳蜥 · 炭傀")
    enemies = [
        ("灰魇", "近战 · 直冲", "gray_nightmare_idle_4.png"),
        ("蚀脉蛛", "远程 · 0.4s 前摇", "vein_spider_idle_4.png"),
        ("熔壳蜥", "重甲 · 20% 护甲", "molten_lizard_idle_4.png"),
        ("炭傀", "自爆 · 1.2s 引信", "charcoal_puppet_idle_4.png"),
    ]
    for i, (name, role, file) in enumerate(enemies):
        x0 = 48 + i * 252
        plate(img, (x0, 675, x0 + 228, 940), border=(76, 68, 86, 255), accent=(91, 83, 100, 255))
        text(d, (x0 + 14, 686), name, 24, PAPER_HI, SERIF_BLACK)
        text(d, (x0 + 14, 716), role, 16, (170, 162, 178, 255), SANS)
        sp = fit_h(sprite_from_sheet(os.path.join(ART, "enemies", file), 0, 256), 168)
        put_center(img, sp, x0 + 114, 924)
        text(d, (x0 + 14, 738), "256px · 4帧", 14, (120, 116, 110, 255), SANS)

    # ---------- boss
    plate(img, (48, 960, 1032, 1310), border=(112, 78, 48, 255), accent=AMBER_LO)
    boss = fit_h(tex("boss/boss_chilu_idle_2.png").crop((0, 0, 768, 768)), 330)
    put_center(img, boss, 205, 1298)
    text(d, (400, 984), "噬脉傀 · 赤炉", 38, PAPER_HI, SERIF_BLACK)
    text(d, (400, 1034), "BOSS · 蚀灵 · 炼气六层 · HP 10,000 · 护甲 15%", 19, AMBER_HI, SANS)
    text(d, (400, 1070), "熔核坠（1.8s 预警 / 3.2m 圆）· 脉爆（1.2s 预警 / 4m 环）", 18,
         (200, 192, 175, 255), SANS)
    text(d, (400, 1100), "炉心裂：50% HP 召唤 2 灰魇 + 永久 +20% 攻速", 18,
         (200, 192, 175, 255), SANS)
    text(d, (400, 1146), "768×768 · idle/cast 2帧 · 显示高度 420px（1080 基准）", 16,
         (140, 134, 124, 255), SANS)
    # small portrait + palette strip
    bp = tex("boss/boss_chilu_portrait.png").resize((120, 120), Image.LANCZOS)
    img.alpha_composite(bp, (880, 1000))
    for i, c in enumerate([(10, 12, 15), (242, 163, 60), (127, 230, 195),
                           (208, 67, 43), (91, 83, 100)]):
        d.ellipse([400 + i * 34, 1190, 422 + i * 34, 1212], fill=c + (255,))
    text(d, (400, 1220), "炭黑 / 琥珀 / 薄荷 / 朱砂 / 灰紫", 15, (150, 144, 132, 255), SANS)

    # ---------- UI
    label_section(img, 1330, "03", "竖屏 UI / HUD", "墨色面板 · 炉火刻度 · 宗门印章")
    logo2 = tex("ui/ui_logo_1024x512.png").resize((300, 150), Image.LANCZOS)
    img.alpha_composite(logo2, (48, 1372))
    buttons = [("ui_button_trust_off.png", "trust", "托管", PAPER_HI),
               ("ui_button_auto_on.png", "auto", "自动", (30, 20, 12, 255)),
               ("ui_button_speed_2.png", "speed", "×2", (30, 20, 12, 255)),
               ("ui_button_back.png", "back", "返回", PAPER_HI)]
    for i, (btn, icon, name, ink) in enumerate(buttons):
        bx = 370 + i * 120
        b = tex("ui/" + btn).resize((110, 80), Image.LANCZOS)
        img.alpha_composite(b, (bx, 1372))
        ic = tex(f"ui/icons/{icon}.png").resize((34, 34), Image.LANCZOS)
        img.alpha_composite(ic, (bx + 7, 1395))
        text(d, (bx + 46, 1406), name, 17, ink, SANS_BOLD)
    # bars
    # bars (right column) — boss gauge + ally/enemy small
    bars = [("ui_hp_boss_frame.png", "ui_hp_boss_fill.png", 380, 1524, "Boss HP 520×18", 0.68, 22),
            ("ui_hp_ally_frame.png", "ui_hp_ally_fill.png", 180, 1460, "我方 HP 120×12", 0.9, 16),
            ("ui_hp_enemy_frame.png", "ui_hp_enemy_fill.png", 180, 1488, "敌方 HP 96×10", 0.75, 14)]
    for (f, fi, w, by, cap, ratio, hgt) in bars:
        fr = tex("ui/" + f).resize((w, hgt), Image.LANCZOS)
        img.alpha_composite(fr, (620, by))
        fl = tex("ui/" + fi).resize((w - 12, hgt - 6), Image.LANCZOS)
        img.alpha_composite(fl.crop((0, 0, max(1, int(fl.width * ratio)), fl.height)),
                            (626, by + 3))
        text(d, (620, by - 18), cap, 13, (140, 134, 124, 255), SANS)
    # chips stacked below logo/buttons
    chip1 = tex("ui/ui_chip_realm.png").resize((186, 56), Image.LANCZOS)
    chip2 = tex("ui/ui_chip_enemy.png").resize((220, 56), Image.LANCZOS)
    img.alpha_composite(chip1, (370, 1460))
    img.alpha_composite(chip2, (370, 1518))
    text(d, (463, 1478), "炼气七层", 20, PAPER_HI, SANS_BOLD, anchor="ma")
    text(d, (480, 1536), "蚀灵·炼气六层", 19, (216, 208, 226, 255), SANS_BOLD, anchor="ma")
    seal = tex("ui/ui_seal_captain.png").resize((64, 64), Image.LANCZOS)
    img.alpha_composite(seal, (886, 1372))
    banner = tex("ui/ui_captain_banner.png").resize((64, 64), Image.LANCZOS)
    img.alpha_composite(banner, (962, 1372))
    # cards row
    for i, key in enumerate(("shen", "cen", "sang")):
        card = tex(f"ui/ui_card_frame_{key}.png").resize((230, 200), Image.LANCZOS)
        img.alpha_composite(card, (48 + i * 252, 1608))
        av = tex(f"chars/avatar_{key}_256.png").resize((70, 70), Image.LANCZOS)
        img.alpha_composite(av, (60 + i * 252, 1628))
        name = {"shen": "沈砚秋", "cen": "岑灼", "sang": "桑小满"}[key]
        text(d, (140 + i * 252, 1630), name, 21, PAPER_HI, SERIF_BLACK)
        text(d, (140 + i * 252, 1660), {"shen": "Lv12 ★★★★", "cen": "Lv11 ★★★",
                                         "sang": "Lv11 ★★★★"}[key], 16, AMBER_HI, SANS)
        text(d, (140 + i * 252, 1684), {"shen": "烬壁", "cen": "流火符", "sang": "回春引"}[key],
             16, (200, 192, 175, 255), SANS)
        if key == "shen":
            se = tex("ui/ui_seal_captain.png").resize((38, 38), Image.LANCZOS)
            img.alpha_composite(se, (48 + i * 252 + 214, 1608 + 10))
        text(d, (48 + i * 252, 1814), "300×260 · 牌位卡框 + 宗主印章", 14, (130, 126, 116, 255), SANS)

    # ---------- VFX
    label_section(img, 1840, "04", "VFX / 8 组 × 8 帧", "256px · 单层 alpha ≤0.75 · 对象池")
    vfx = ["sword_arc", "talisman_fire", "heal_petals", "shield_hex",
           "hit_spark", "death_ember", "warn_circle", "fuse_pulse"]
    for i, name in enumerate(vfx):
        im = tex(f"vfx/{name}_8.png").crop((5 * 256, 0, 6 * 256, 256)).resize((96, 96), Image.LANCZOS)
        x = 48 + i * 122
        img.alpha_composite(im, (x, 1880))
        text(d, (x + 48, 1984), name, 13, (160, 154, 142, 255), SANS, anchor="ma")

    # ---------- footer: atlases + dimensions + credits
    d.line([(48, 2030), (1032, 2030)], fill=(120, 104, 78, 120), width=1)
    text(d, (48, 2044), "05 · 图集与清单 / ATLAS & MANIFEST", 27, AMBER_HI, SERIF_BLACK)
    at1 = tex("atlas/atlas_battle_2048.png").resize((240, 240), Image.LANCZOS)
    at2 = tex("atlas/atlas_ui_1024.png").resize((180, 180), Image.LANCZOS)
    img.alpha_composite(at1, (48, 2090))
    img.alpha_composite(at2, (312, 2090))
    text(d, (48, 2338), "battle 2048² · 256 cell", 16, (170, 164, 150, 255), SANS)
    text(d, (312, 2282), "ui 1024² · icons 128", 16, (170, 164, 150, 255), SANS)
    text(d, (520, 2092), "清单：assets/art/atlas/manifest.json", 19, PAPER_HI, SANS_BOLD)
    lines = [
        "角色 512px · 4 帧 idle + 4 帧 attack；敌人 256px；Boss 768px",
        "图标 26 个 128px · 9-slice 面板/血条/计时 · OFL Noto 字体",
        "VFX 8 组 2048×256 strip + 2048² atlas；关卡背景 3 层 1080×2400",
        "全部原创程序化生成（Pillow + NumPy），未使用参考图素材",
        "交接：engineer 按 manifest 接 AtlasTexture / 9-slice / pivot；",
        "QA 按 brief A1–A12 验收；美术复评由 game-art-director 独立执行。",
    ]
    for i, line in enumerate(lines):
        text(d, (520, 2136 + i * 32), line, 17, (190, 184, 168, 255), SANS)
    text(d, (48, 2368), "T-20261128-002 · 原创美术 / UI / 场景 / VFX · Godot 4.6 · 2026-11-28",
         16, (120, 116, 108, 255), SANS)
    img.convert("RGB").save(OUT)
    print("board ->", OUT)


def _sil(path, h, frame=0, cell=256):
    im = fit_h(sprite_from_sheet(os.path.join(ART, path), frame, cell), h)
    a = im.getchannel("A").point(lambda v: 255 if v > 40 else 0)
    sil = Image.new("RGBA", im.size, (20, 20, 22, 255))
    sil.putalpha(a)
    return sil


def build_silhouette():
    W, H = 1080, 1210
    img = Image.new("RGBA", (W, H), (205, 198, 184, 255))
    d = ImageDraw.Draw(img)
    text(d, (40, 34), "剪影自检 / 纯黑轮廓（同屏显示比例）", 24, (40, 38, 34, 255), SERIF_BLACK)
    text(d, (40, 74), "25% 缩略 + 全部单位剪影：角色靠肩宽/马尾/双髻，敌人靠体型/腿数/引信区分", 17,
         (70, 66, 58, 255), SANS)
    # allies row
    for i, (path, h, name) in enumerate((
            ("chars/shen_idle_4.png", 200, "沈砚秋 · 宽肩+马尾+断剑"),
            ("chars/cen_idle_4.png", 190, "岑灼 · 窄袖+符纸"),
            ("chars/sang_idle_4.png", 195, "桑小满 · 双髻+药篓+短杖"))):
        im = _sil(path, h, frame=1, cell=512)
        cx = 90 + i * 165
        img.alpha_composite(im, (cx - im.width // 2, 380 - h))
        text(d, (cx, 400), name.split(" · ")[0], 20, (40, 38, 34, 255), SANS_BOLD, anchor="ma")
        text(d, (cx, 426), name.split(" · ")[1], 14, (80, 74, 64, 255), SANS, anchor="ma")
    # enemies 2x2
    for i, (file, h, name, tag) in enumerate((
            ("gray_nightmare_idle_4.png", 140, "灰魇", "无面+烟尾"),
            ("vein_spider_idle_4.png", 125, "蚀脉蛛", "八足+腹纹"),
            ("molten_lizard_idle_4.png", 115, "熔壳蜥", "厚甲+宽体"),
            ("charcoal_puppet_idle_4.png", 140, "炭傀", "桶身+引信"))):
        im = _sil("enemies/" + file, h, frame=0, cell=256)
        cx = 560 + (i % 2) * 165
        foot = 270 + (i // 2) * 200
        img.alpha_composite(im, (cx - im.width // 2, foot - h))
        text(d, (cx, foot + 26), name, 19, (40, 38, 34, 255), SANS_BOLD, anchor="ma")
        text(d, (cx, foot + 48), tag, 13, (80, 74, 64, 255), SANS, anchor="ma")
    # boss
    boss = _sil("boss/boss_chilu_idle_2.png", 290, frame=0, cell=768)
    img.alpha_composite(boss, (930 - boss.width // 2, 470 - boss.height))
    text(d, (930, 494), "赤炉 · 炉腹 + 三烟囱", 20, (40, 38, 34, 255), SANS_BOLD, anchor="ma")
    # 25% shot
    shot = Image.open(os.path.join(SHOTS, "05_gameplay_25pct_270x600.png")).convert("RGBA")
    img.alpha_composite(shot, (790, 570))
    text(d, (790, 1174), "25% 竖屏缩略（270×600）", 18, (40, 38, 34, 255), SANS_BOLD)
    img.convert("RGB").save(SIL)
    print("silhouette ->", SIL)


if __name__ == "__main__":
    build_board()
    build_silhouette()
