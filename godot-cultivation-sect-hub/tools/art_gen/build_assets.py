"""Build every Hub asset and write the manifest + contact sheets.

Run: python3 tools/art_gen/build_assets.py
Then: godot --path . -s tools/screenshot_preview.gd
"""
from __future__ import annotations

import json
import os
import subprocess
import sys

from PIL import Image, ImageDraw

import buildings
import characters
import ground
import props
import ui
import vfx
from kit import font, save, SANS, SANS_BOLD, SERIF

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ART = os.path.join(ROOT, "assets", "art")
DOCS = os.path.join(ROOT, "docs")
SHOTS = os.path.join(DOCS, "shots")

LICENSE = "Original procedural art (project-owned); generated in-repo; no third-party/reference art"


def file_info(rel, pivot="(0.5, 1.0)", use="", anim="", source="", z_hint="world"):
    path = os.path.join(ART, rel)
    with Image.open(path) as im:
        w, h = im.size
    return {
        "file": "res://assets/art/" + rel.replace(os.sep, "/"),
        "size_px": [w, h],
        "pivot": pivot,
        "use": use,
        "anim": anim,
        "source": "tools/art_gen/" + source if source else "tools/art_gen/build_assets.py",
        "license": LICENSE,
        "layer_hint": z_hint,
    }


def build_manifest() -> dict:
    m = {"version": 1, "project": "拾烬行 · 回焰坪 · T-20261129-008 (retry T-20261130-009)",
         "design_resolution": [1080, 2400], "pixel_ratio": "2x for world sprites; UI at 1x",
         "groups": {}}

    m["groups"]["background"] = {
        "bg_plaza_1080x2400.png": file_info(
            "bg/bg_plaza_1080x2400.png", "(0,0)", "full-screen dawn plaza + mountain mist",
            source="ground.py"),
    }

    b = {}
    b["bld_chengjin_idle.png"] = {
        "anchor_px_1080": [540, 790], "display_scale": 0.5, **file_info(
            "build/bld_chengjin_idle.png", use="承烬殿 main hall (interactable in T-009)",
            source="buildings.py")}
    b["bld_chengjin_state_claim.png"] = {
        "anchor_px_1080": [540, 790], "display_scale": 0.5, "overlay": True, **file_info(
            "build/bld_chengjin_state_claim.png", use="gold 'claimable' ribbon overlay; label is a Godot Label",
            source="buildings.py")}
    b["bld_chengjin_state_l2.png"] = {
        "anchor_px_1080": [540, 790], "display_scale": 0.5, "overlay": True, **file_info(
            "build/bld_chengjin_state_l2.png", use="L2 upgraded roof lantern glow overlay",
            source="buildings.py")}
    b["bld_chengjin_shadow.png"] = {
        "anchor_px_1080": [540, 798], "display_scale": 0.5, **file_info(
            "build/bld_chengjin_shadow.png", pivot="(0.5,0.5)", use="contact shadow", z_hint="shadow",
            source="buildings.py")}
    for key, file, anchor, use in [
        ("danfang", "bld_danfang_idle.png", [240, 1250], "回春丹房 alchemy hut"),
        ("lifeng", "bld_lifeng_idle.png", [840, 1320], "砺锋台 training terrace"),
        ("qingwu", "bld_qingwu_idle.png", [250, 1690], "青芜田 herb terraces"),
        ("guishan", "bld_guishan_idle.png", [840, 1700], "归山渡 stone gate + teleport array"),
    ]:
        b[file] = {"anchor_px_1080": anchor, "display_scale": 0.5,
                   **file_info("build/" + file, use=use, source="buildings.py")}
        sh = file.replace("_idle", "_shadow")
        b[sh] = {"anchor_px_1080": [anchor[0], anchor[1] + 8], "display_scale": 0.5,
                 **file_info("build/" + sh, pivot="(0.5,0.5)", use="contact shadow",
                             z_hint="shadow", source="buildings.py")}
    b["bld_koipond.png"] = {
        "anchor_px_1080": [540, 1360], "display_scale": 0.5, **file_info(
            "build/bld_koipond.png", pivot="(0.5,0.5)", use="烬鲤池 koi pond (ground feature)",
            z_hint="ground", source="buildings.py")}
    b["bld_lamp_base.png"] = {
        "anchor_px_1080": [540, 1380], "display_scale": 0.5, **file_info(
            "build/bld_lamp_base.png", use="长明灯台 stone pedestal; flame is separate",
            source="buildings.py")}
    b["bld_lamp_shadow.png"] = {
        "anchor_px_1080": [540, 1388], "display_scale": 0.5, **file_info(
            "build/bld_lamp_shadow.png", pivot="(0.5,0.5)", use="contact shadow",
            z_hint="shadow", source="buildings.py")}
    m["groups"]["buildings"] = b

    pc = {}
    for n in sorted(os.listdir(os.path.join(ART, "props"))):
        if not n.endswith(".png"):
            continue
        pc[n] = file_info("props/" + n, use="courtyard prop", source="props.py")
    m["groups"]["props"] = pc

    ch = {}
    for cid in characters.CHARS:
        for f in range(1, 5):
            ch[f"chars/{cid}_idle_{f:02d}.png"] = file_info(
                f"chars/{cid}_idle_{f:02d}.png", pivot="(0.5, 0.962)",
                use=f"{characters.CHARS[cid]['name']} idle frame {f}/4",
                anim="idle_4f@4-6fps", source="characters.py")
        ch[f"avatars/avatar_{cid}_256.png"] = file_info(
            f"avatars/avatar_{cid}_256.png", pivot="(0.5,0.5)",
            use=f"{characters.CHARS[cid]['name']} avatar 256", source="characters.py")
    m["groups"]["characters"] = ch

    fx = {}
    for n in sorted(os.listdir(os.path.join(ART, "fx"))):
        if not n.endswith(".png"):
            continue
        if n.startswith("koi_"):
            anim = "swim_4f@6fps"
        elif n.startswith("vfx_flame"):
            anim = "flame_4f@10fps"
        elif n.startswith("vfx_smoke"):
            anim = "smoke_8f@8fps"
        elif n.startswith("vfx_ripple"):
            anim = "ripple_6f@12fps"
        elif n.startswith("vfx_lingchao"):
            anim = "lingchao_6f@8fps"
        elif n.startswith("vfx_ember"):
            anim = "ember_6f@10fps"
        elif n.startswith("vfx_leaf"):
            anim = "leaf_6f@8fps"
        elif n.startswith("vfx_sparkle"):
            anim = "sparkle_6f@12fps"
        elif n.startswith("vfx_ascend"):
            anim = "ascend_8f@10fps"
        else:
            anim = ""
        fx[n] = file_info("fx/" + n, pivot="(0.5,0.5)" if not n.startswith("fx_shadow") else "(0.5,0.5)",
                          use="VFX / glow / shadow", anim=anim,
                          z_hint="fx", source="vfx.py")
    m["groups"]["vfx"] = fx

    u = {}
    meta = {
        "ui_panel_dark.png": ((32, 32), "9-slice dark lacquer panel"),
        "ui_panel_inset.png": ((28, 28), "9-slice inset panel"),
        "ui_nameplate_paper.png": ((26, 16), "world nameplate paper 9-slice"),
        "ui_chip_dark.png": ((24, 16), "resource chip 9-slice"),
        "ui_chip_plain.png": ((24, 16), "plain chip 9-slice"),
        "ui_banner_quest.png": ((40, 32), "quest banner 9-slice"),
        "ui_chat_pill.png": ((40, 32), "chat pill 9-slice"),
        "ui_button_primary.png": ((26, 26), "primary button 9-slice"),
        "ui_button_secondary.png": ((26, 26), "secondary button 9-slice"),
        "ui_button_disabled.png": ((26, 26), "disabled button 9-slice"),
        "ui_nav_underline.png": ((0, 0), "selected nav underline"),
        "ui_avatar_frame.png": ((0, 0), "avatar ring"),
        "ui_progress_trough.png": ((14, 10), "progress trough 9-slice"),
        "ui_progress_fill.png": ((14, 10), "progress fill 9-slice"),
        "ui_red_dot.png": ((0, 0), "red dot 20px display"),
        "ui_top_fade.png": ((0, 0), "full-width top HUD fade (not a card)"),
        "ui_bottom_fade.png": ((0, 0), "full-width bottom nav fade (not a card)"),
    }
    for n, (margins, use) in meta.items():
        u[n] = file_info("ui/" + n, pivot="(0,0)", use=use, source="ui.py")
        u[n]["nine_slice_margins"] = list(margins)
    icon_meta = {
        "icon_lingshi.png": "灵石 (jade ore)", "icon_xianghuo.png": "香火 (censer + ember)",
        "icon_power.png": "战力 (sword + seal)", "icon_lingchao.png": "灵潮 (moon + waves)",
        "icon_affairs.png": "事务 (scroll + seal)", "icon_questknot.png": "quest knot",
        "nav_taofa.png": "讨伐 nav (gate + crossed swords)", "nav_xianyou.png": "仙友 nav (two friends + tea)",
        "nav_beibao.png": "背包 nav (cloth bundle)", "nav_chucheng.png": "出城 nav (pass + arrow)",
        "icon_claim.png": "claimable ribbon", "icon_lock.png": "locked",
        "icon_time.png": "timer", "icon_close.png": "close", "icon_arrow.png": "chevron",
        # T-20261130-009 retry: bag items / back / lamp buff
        "icon_herb.png": "青芜草 bag item (tied stalks)",
        "icon_pill.png": "辟谷丹 bag item (gourd + pills)",
        "icon_fish.png": "鱼食 bag item (koi + pellets)",
        "icon_pouch.png": "灵石袋 bag item (cloth pouch + jade ore)",
        "icon_talisman.png": "旧符纸 bag item (aged talisman + seal)",
        "icon_return.png": "返回 sheet back action (circular arrow)",
        "icon_lamp.png": "灯暖 long-life lamp buff",
    }
    for n, use in icon_meta.items():
        u[n] = file_info("ui/" + n, pivot="(0,0)", use="icon 128 display 48-72: " + use, source="ui.py")
    m["groups"]["ui"] = u
    return m


def write_manifest(m: dict):
    with open(os.path.join(ART, "asset_manifest.json"), "w", encoding="utf-8") as fh:
        json.dump(m, fh, ensure_ascii=False, indent=2)
    lines = ["# 回焰坪 · 资产清单 / ART MANIFEST", "",
             "- 任务：T-20261129-008（game-artist）；T-20261130-009 retry（+7 图标、NPC 站位修正、hero）",
             "- 设计基准：1080×2400；世界资产 2× 输出，场景内 `scale=0.5`；UI 资产 1×，按设计像素使用。",
             "- Pivot：世界建筑/道具/角色为脚底 `(0.5, 1.0)`（角色含 10px 底部透明，实际 pivot y=0.962）；地面/池/灯焰/UI 见下表。",
             "- 许可：全部为本仓库 `tools/art_gen/` 程序化原创；字体 OFL 1.1（见 CREDITS）；未使用参考游戏素材/描图/图生图。",
             "- 规格：PNG RGBA、sRGB、直通 alpha；无 JPG、无水印、无来源不明资产。", "",
             "## 建筑 / 焦点", "", "| file | size | anchor(1080) | use |", "| --- | --- | --- | --- |"]
    for n, d in m["groups"]["buildings"].items():
        a = d.get("anchor_px_1080", "-")
        lines.append(f"| `{d['file']}` | {d['size_px'][0]}×{d['size_px'][1]} | {a} | {d['use']} |")
    lines += ["", "## 道具（脚底锚点，scale 0.5）", "", "| file | size | use |", "| --- | --- | --- |"]
    for n, d in m["groups"]["props"].items():
        lines.append(f"| `{d['file']}` | {d['size_px'][0]}×{d['size_px'][1]} | {n.replace('prop_','').replace('.png','')} |")
    lines += ["", "## 角色（4 帧 idle + 头像）", "", "| id | frames | size | avatar |", "| --- | --- | --- | --- |"]
    for cid, cfg in characters.CHARS.items():
        img = Image.open(os.path.join(ART, "chars", f"{cid}_idle_01.png"))
        lines.append(f"| `{cid}` {cfg['name']} | `chars/{cid}_idle_01..04.png` | {img.width}×{img.height} ×4 | `avatars/avatar_{cid}_256.png` |")
    lines += ["", "## VFX", "", "| file | size | anim | use |", "| --- | --- | --- | --- |"]
    fx_seen = set()
    for n, d in m["groups"]["vfx"].items():
        base = n
        for i in range(1, 9):
            base = base.replace(f"_{i:02d}.png", "_**.png")
        if base in fx_seen:
            continue
        fx_seen.add(base)
        lines.append(f"| `{d['file'].rsplit('/',1)[0]}/{base}` | {d['size_px'][0]}×{d['size_px'][1]} | {d['anim'] or '-'} | {d['use']} |")
    lines += ["", "## UI", "", "| file | size | 9-slice | use |", "| --- | --- | --- | --- |"]
    for n, d in m["groups"]["ui"].items():
        mg = d.get("nine_slice_margins")
        ms = f"{mg}" if mg else "-"
        lines.append(f"| `{d['file']}` | {d['size_px'][0]}×{d['size_px'][1]} | {ms} | {d['use']} |")
    lines += ["", "## 自动校验", "",
              "- `python3 tools/art_gen/verify_assets.py` 校验：文件存在、尺寸与 manifest 一致、alpha 通道、命名、帧数、字体许可。",
              "- 任何无法追溯到 `tools/art_gen/` 的图像不得进入构建。", ""]
    with open(os.path.join(DOCS, "ART_MANIFEST.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines))


def contact_sheet(names, cols, cell, bg, out, labels=None):
    ims = []
    for n in names:
        im = Image.open(os.path.join(ART, n)).convert("RGBA")
        im.thumbnail((cell - 24, cell - 44), Image.LANCZOS)
        ims.append((n, im))
    rows = (len(ims) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell, rows * cell), bg)
    d = ImageDraw.Draw(sheet)
    f = font(SANS, 18)
    for i, (n, im) in enumerate(ims):
        x = (i % cols) * cell + 12
        y = (i // cols) * cell + 12
        sheet.paste(im, (x + (cell - 24 - im.width) // 2, y), im)
        label = labels.get(n, n) if labels else n
        d.text((x + 4, y + cell - 38), label[:28], font=f, fill=(60, 72, 66))
    sheet.save(out)
    return out


def make_contacts():
    os.makedirs(os.path.join(DOCS, "art"), exist_ok=True)
    bnames = ["build/bld_chengjin_idle.png", "build/bld_danfang_idle.png",
              "build/bld_lifeng_idle.png", "build/bld_qingwu_idle.png",
              "build/bld_guishan_idle.png", "build/bld_koipond.png",
              "build/bld_lamp_base.png"]
    contact_sheet(bnames, 4, 420, (239, 230, 210), os.path.join(DOCS, "art", "contact_buildings.png"),
                  {"build/bld_chengjin_idle.png": "承烬殿", "build/bld_danfang_idle.png": "回春丹房",
                   "build/bld_lifeng_idle.png": "砺锋台", "build/bld_qingwu_idle.png": "青芜田",
                   "build/bld_guishan_idle.png": "归山渡", "build/bld_koipond.png": "烬鲤池",
                   "build/bld_lamp_base.png": "长明灯台"})
    cids = list(characters.CHARS.keys())
    contact_sheet([f"chars/{c}_idle_01.png" for c in cids], 5, 300, (239, 230, 210),
                  os.path.join(DOCS, "art", "contact_chars.png"),
                  {f"chars/{c}_idle_01.png": characters.CHARS[c]["name"] for c in cids})
    pnames = ["props/" + n for n in sorted(os.listdir(os.path.join(ART, "props"))) if n.endswith(".png")]
    contact_sheet(pnames, 6, 260, (239, 230, 210), os.path.join(DOCS, "art", "contact_props.png"),
                  {n: n.split("prop_")[-1].replace(".png", "") for n in pnames})
    fx = ["fx/vfx_flame_01.png", "fx/vfx_ripple_03.png", "fx/vfx_lingchao_02.png",
          "fx/vfx_smoke_04.png", "fx/vfx_ember_02.png", "fx/vfx_leaf_01.png",
          "fx/vfx_sparkle_03.png", "fx/vfx_ascend_03.png", "fx/koi_gold_01.png",
          "fx/koi_white_02.png", "fx/koi_ink_03.png", "fx/fx_glow_warm.png"]
    contact_sheet(fx, 6, 220, (46, 66, 60), os.path.join(DOCS, "art", "contact_vfx.png"))


def main():
    ground.build(os.path.join(ART, "bg", "bg_plaza_1080x2400.png"))
    buildings.build_all()
    props.build_all()
    characters.build_all()
    vfx.build_all()
    ui.build_all()
    m = build_manifest()
    write_manifest(m)
    make_contacts()
    print("ASSETS_OK files=", sum(len(v) for v in m["groups"].values()))


if __name__ == "__main__":
    main()
