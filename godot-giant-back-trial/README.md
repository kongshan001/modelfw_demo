# 眠岳脊行 · 巨神背上峡谷（最小 3D 美术原型）

> T-20261216-004 · 按《GPT-6.3 Astra 单日 3D 美术原型工作流》做的**最小端到端试验**（原创概念 / 美术，不沿用任何参考作品名称/素材）。
> Godot **4.6** · GL Compatibility · **1280×720** · Intel HD 6000 实测 64.3–72.6 FPS。
> 唯一玩法是 **WASD 跑图**：从火塘出发，沿栈道穿过眠岳骨廊，走到断崖看垂云瀑跌进云海。**不是可玩游戏**（按试验范围不做玩法）。

## 效果展示

![火塘近景 · r02](docs/shots/r02_fire.png)

![脊谷远景 · r02](docs/shots/r02_wide.png)

![断崖回望 · r02](docs/shots/r02_ledge.png)

![12 秒自动跑图 GIF](media/giant-back-trial-12s.gif)

- 完整视频：[`media/giant-back-trial-12s.mp4`](media/giant-back-trial-12s.mp4)（1280×720，12.0s，30fps，15.8MB）
- GIF：`media/giant-back-trial-12s.gif`（600px / 8fps / 96 色 / 5.7MB ≤8MB）
- 概念三选一：`docs/shots/concept_A_day.png` / `concept_B_night.png` / `concept_C_dusk.png` + 自绘概念板 `docs/shots/concept_board_B.png`
- 迭代前后：`docs/shots/r01_{fire,ribs,wide}.png` ↔ `r02_{fire,ribs,wide}.png`；25% 缩略总览 `docs/shots/contact_sheet.png`
- 所有截图来自本机真实 GPU（Intel HD Graphics 6000 / OpenGL 4.1 / Godot 4.6 gl_compatibility），无 mockup。

## 运行

```bash
godot --path godot-giant-back-trial
```

| 操作 | 按键 |
| --- | --- |
| 移动 | `W A S D` |
| 奔跑 | `Shift` |
| 切换机位 | `C`（跟随 → 火塘近景 → 眠岳骨廊 → 脊谷远景 → 断崖回望） |
| 切换迭代配置 | `1` 白模 r00 / `2` 初版 r01 / `3` 整改后 r02（默认 r02） |
| 隐藏 / 显示 HUD | `H` |

自动跑图演示（12s）：`godot --path godot-giant-back-trial --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/giant_back.avi --quit-after 360 -- --autoplay`

## 验收 / 复现

```bash
bash godot-giant-back-trial/tools/verify.sh            # 一键：导入→headless 600→smoke→perf→截图→媒体自检
godot --headless --path godot-giant-back-trial --quit-after 600           # 0 ERROR
godot --headless --path godot-giant-back-trial -s tools/smoke_giant_back.gd
godot --path godot-giant-back-trial --resolution 1280x720 -s tools/perf_giant_back.gd
godot --path godot-giant-back-trial --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_giant_back.gd
python3 godot-giant-back-trial/tools/gen_textures.py   # 重生成程序化贴图/叶卡/概念板
python3 godot-giant-back-trial/tools/make_report_images.py  # contact sheet + 像素差
```

实测结果（2026-12-16）：

| 项 | 结果 |
| --- | --- |
| headless 600 帧 | exit 0，0 `SCRIPT ERROR / SHADER ERROR / ERROR` |
| smoke | **`GIANT_BACK_SMOKE_OK checks=125 failures=0`** |
| 截图 | `GIANT_BACK_SHOTS_OK count=12`（12 张 1280×720） |
| 性能（`docs/perf.json`） | r02_follow **67.0 FPS** / P95 17.57ms / dc 212 / tris 126,175；r02_fire 64.3；r02_ribs 70.5；r02_ledge 72.6（阈值 avg≥30 & P95≤33.3ms，4/4 通过；loadavg 2.14） |
| 媒体 | MP4 12.0s 15.8MB；GIF 12.0s 5.7MB |
| 成本 | **¥0**（Tripo 0 调用——余额 25 credits ¥1.75 < 单次 40；2D/Blender 0；无付费/CDN） |

## 文档

- [`docs/TRIAL_REPORT.md`](docs/TRIAL_REPORT.md) — 试验报告：按工作流逐步执行结果 / 耗时 / 成本 / 迭代前后 / 自评 / 与视频差距 / 可复用结论 / 建议 / 自测输出 / 已知风险
- [`docs/概念brief.md`](docs/概念brief.md) — 一页概念 brief + 三选一（选 B）+ 色板
- [`docs/迭代记录.md`](docs/迭代记录.md) — r00 / r01 / r02 固定机位轮次表、毛病清单与参数改动、像素差
- [`docs/TECH.md`](docs/TECH.md) — 架构、GT-R17 GL 光照 fallback、场景参数、工具、性能、坑
- [`docs/复刻来源与效果对照.md`](docs/复刻来源与效果对照.md) — 来源 / 原效果 / 我们的实现 / 差异 / 许可边界
- [`CREDITS.md`](CREDITS.md) — 复用资产（CC0/项目原创）与工具许可
- [`docs/perf.json`](docs/perf.json) · [`docs/iteration_diff.json`](docs/iteration_diff.json) · [`docs/shots/`](docs/shots/)

## 目录

```text
godot-giant-back-trial/
├─ project.godot / scenes/main.tscn
├─ scripts/{main,world,player}.gd
├─ shaders/  (lighting.gdshaderinc + 9 个 shader)
├─ assets/shared/  (game-assets 复用)  assets/textures/ (程序化贴图/叶卡)
├─ tools/  (gen_textures / smoke / screenshot / perf / make_report_images / build_media.sh / verify.sh)
├─ docs/   (TRIAL_REPORT / TECH / 迭代记录 / 概念brief / 复刻来源与效果对照 / perf.json / shots/)
├─ media/  (giant-back-trial-12s.mp4 / .gif)
├─ README.md / CREDITS.md
```

## 范围与已知限制

- **做了什么**：原创概念《眠岳脊行》+ 概念板/色板；地形（巨神脊背峡谷 + 断崖）；骨廊（3 拱 + 5 侧肋）；22 板栈道 + 14 桩；火塘（火焰/光晕/光池/OmniLight）；瀑布（UV 滚动）+ 云海；复用树 10 / 岩 12 / 灌木 6；红 64 / 青 56 透明叶卡；150 眠光点；复用 KayKit Rogue_Hooded 主角（Idle / Walking_A / Running_A）+ 提灯微光 + 程序化回退；4 固定机位 + 跟随相机；中文 HUD；概念 grade A/B/C；2 轮迭代（r01→r02）；12s 视频。
- **没做什么**：玩法/战斗/存档/菜单；Tripo 生成资产（余额不足，0 调用）；2D AI 出图（用 PIL/NumPy 程序化替代）；Blender 有机雕刻；UE 两引擎对比（本机无 UE）；1080p/60fps；旁白；独立美术复评（单 worker 自审，见 `docs/TRIAL_REPORT.md` §8–10）。
- **限制**：GL Compatibility 无体积雾/SSAO/SDFGI，本机直射光不可用 → 光照为 GT-R17 自算 fallback；云海偏“水面”；程序化贴图笔触感仍强。
- **既有工具问题（未改）**：`game-assets/tools/import_asset.py import --id <字体>` 会 `KeyError: 'files'`（字体 manifest 条目无 `files` 字段）；本工程 HUD 改用 SystemFont。
- 参考视频/抽帧仅用于 T-003 方法拆解，**未入库**；本工程截图/媒体均为本机真实 GPU 原创渲染。
