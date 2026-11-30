# 美术自检 · 回焰坪 · T-20261129-008（+ T-20261130-009 retry）

> **性质**：artist 自检，**不是** QA 验收，也**不是**美术总监复评。可玩性/交互/存档/性能门禁由 engineer + `game-qa-lead` 独立完成；风格放行由 `game-art-director` 独立完成。
> 设计输入：`docs/design/cultivation-sect-hub-brief.md`（T-20261129-007）§7 色板/描边/2.5 头身/资产清单。
> 资产全部由 `tools/art_gen/*.py` 程序化原创；未使用参考游戏素材/描图/图生图/参考图取色。

## 1. 交付与可追溯

| 项 | 结果 | 证据 |
| --- | --- | --- |
| 资产清单 | 189 files / 1022 checks | `python3 tools/art_gen/verify_assets.py` → `ASSETS_VERIFY_OK files=189 checks=1022` |
| 分组 | bg 1 / buildings 15 / props 22 / characters 45 / vfx 67 / ui 39 | `assets/art/asset_manifest.json` |
| 规格 | PNG RGBA、sRGB、直通 alpha；world 2×、UI 1×；脚底 pivot；无 JPG/水印/来源不明 | manifest + verify |
| 字体 | Noto Sans SC / Noto Serif SC，OFL 1.1；子集 **702 字形**（T-009 retry 从 410 扩充） | `assets/fonts/` + `OFL-*.txt` |
| 角色 | 9 ×4 帧 idle（8 NPC + 玩家）+ 9 ×256 头像 | `assets/art/chars/`、`avatars/` |
| 图标 | 22 个 128px UI 图标 + 4 导航 | `docs/art/ui_kit_board.png` |
| 三分辨率 | 1080×2400、真实 720×1600、1080×2340（上下裁 30px） | `docs/shots/01..03` |
| 缩略/灰度/剪影 | 25%（270×600）、L、ink 阈值 | `docs/shots/07..09` |
| 动图/视频 | 540×1200、12s、20fps、240 帧 | `docs/shots/preview_loop_12s.gif/.mp4` |
| Hero | 1080×2400 最终合成 | `docs/art/hub_hero_1080x2400.png` |
| 修复对照 | before/after 右缘裁切 + 名牌位置 | `docs/art/contact_retry_fix.png` |

## 2. Brief §7 自检（可见项）

| 检查 | 结果 | 说明 |
| --- | --- | --- |
| 色板 | 通过（有偏移） | 墨 `#1C2422`、纸 `#EFE6D2`、青瓦 `#3E7A6E`、青玉 `#8FB7A8`、朱漆 `#A8452F`、烬红 `#C84B31`、暖金 `#D9A441`、晨光 `#F2C98A`、青石 `#C9C0AC`、水青 `#7FB8AD`；场景色偏深青/暖光 |
| 描边 | 通过 | 角色/建筑深青墨外描边（约 3–4px 视觉），UI 2px 墨线；25% 仍可辨 |
| 比例 | 通过 | Q 版 2.5 头身；NPC 显示约 200×260；玩家 200×260 |
| 建筑剪影 | 通过 | 承烬殿重檐、丹房圆炉+药柜、砺锋台开放台+兵器架+双旗、青芜田梯田+水渠、归山渡牌坊+钟+阵；25% 可区分 |
| 焦点 | 通过 | 烬鲤池 + 长明灯台居中；灯焰 4 帧、池水 4 层、灵潮环 6 帧 |
| UI 减法 | 通过 | 顶部恰好 5 项；右侧仅 1 事务；1 横幅；4 等权导航；聊天收起；全屏红点 3 个（事务/讨伐/横幅），只标可领取 |
| 无白卡/黄条/绿胶囊/图标农场 | 通过 | 深色墨漆 + 细金线 + 纸色字；无“+”、体力、商城、七日 |
| 可读性 | 通过（有已知缺口） | 35 个 UI 图标/头像、5 资源、4 导航、任务文案在 1080/720 可读；名牌 26px（brief 建议 32px，拥挤处折中） |
| 灰度 | 通过 | `08_preview_gray` 可读出资源/导航/建筑层级；红点有纸色描边 |
| 原创/许可 | 通过 | 程序化原创；字体 OFL；无参考图进仓；发布前仍需商标/角色名检索 |
| 性能 | 通过（按 P95） | T-010 复跑 Intel HD 6000：720p avg 71.6–134.6 / P95 11.56–29.16ms；1080p avg 70.8–95.2 / P95 16.91–25.56ms；draw calls 130–131（>brief 100；并发 load avg 最高 10.4；P95 均 <33.3ms，见 §6） |

### 已知偏差（需美术总监判断，不在 artist 自检里自批）

1. **深色 UI vs brief 浅纸面板**：HUD 用墨漆底 + 纸色字；色板仍来自 brief。工程若要求浅纸，需要重做 9-slice/对比度。
2. **名牌 26px**：brief 建议 32px；为不遮脸/匾额降到 26px。
3. **丹房/砺锋台/青芜田无文字匾**：靠剪影/道具识别；工程 sheet 补名称。
4. **2D 程序化 2.5D 而非 3 渲 2**：brief 原案是 Blender 正交渲染；本 pass 用 2D 绘制，pivot/锚点已对齐，未跑运行时 3D。
5. **draw calls 130–131** > 100：静态预览可接受；工程图集/合并后可降。
6. **NPC 4 帧 idle，无侧走**：P1 补。

## 3. T-20261130-009 retry 增量

| 项 | before | after |
| --- | --- | --- |
| 顾砺 | (1010,1480)，200px 宽 sprite 右侧裁切 30px | (965,1530)，完整可见，仍属砺锋台 |
| 柳渡 | (1010,1840)，名牌贴右屏幕边 | (955,1890)，完整可见；脚底在任务横幅 1896 之上 |
| 阿萤 | (610,1840)，名牌浮在未标名玩家脚边并压“归山渡”匾 | (660,1885)，名牌离匾额 36px，与玩家分离 |
| 图标 | 15 + 4 导航 | **22 + 4 导航**（新增青芜草/辟谷丹/鱼食/灵石袋/旧符纸/返回/灯暖） |
| 字体子集 | 410 字形 | **702 字形**（新图标标签/后续 UI 文案不回退系统字体） |
| 证据 | 旧构图 | 3 分辨率 + 局部 + GIF/MP4 + perf 全部按最终构图重出 |

- 修复参数：安全区 x=36–1044；角色 400×520 @0.5、脚底 pivot；柳渡 y=1890 < 1896；阿萤 y=1885。
- 对照图：`docs/art/contact_retry_fix.png`；hero：`docs/art/hub_hero_1080x2400.png`。

## 4. Deferred（P1/后续，不假装完成）

NPC 侧走/派遣走路/收获弯腰/玩家拱手；其余 4 建筑 claim overlay；7 条独立鲤鱼设计；45+ 完整 UI sheet/仙友卡/背包格；额外道具状态；音频；3 渲 2 管线；环境弟子/第二 Hub；交互/数值/存档/离线计时/占位讨伐（engineer）；QA 门禁/独立美术复评。

## 5. 复现命令

```bash
cd godot-cultivation-sect-hub
python3 tools/art_gen/build_fonts.py      # 新增文案后必须
python3 tools/art_gen/build_assets.py
python3 tools/art_gen/verify_assets.py    # ASSETS_VERIFY_OK
godot --path . -s tools/screenshot_preview.gd
python3 tools/post_shots.py
godot --path . -s tools/gif_preview.gd
# ffmpeg GIF/MP4 命令见 README §3
godot --path . -s tools/perf_preview.gd
```

## 6. T-20261130-010 收尾复跑

| 项 | 结果 | 证据 |
| --- | --- | --- |
| 残留盘点 | 403M = `.godot` 163M + `docs/shots/frames` 194M（两者 gitignore）+ 资产 18M + shots 17M；hero/contact/预览/GIF 均在 | `du -sh`、`git status` |
| 资产校验 | `ASSETS_VERIFY_OK files=189 checks=1022`；92 条具体路径/尺寸一致；pivot 30/36/83/40 | verify 输出、ART_MANIFEST |
| Headless | 120 帧 0 script error / 0 exception | `docs/shots/headless_preview.log` |
| 3 分辨率 | 1080×2400 / 真实 720×1600 / 1080×2340 裁切；25%/灰度/剪影全部重出 | `docs/shots/01..09` |
| 性能 | 720p avg 71.6–134.6 / P95 11.56–29.16；1080p avg 70.8–95.2 / P95 16.91–25.56；dc 130–131；P95 均 <33.3ms（并发 load avg 最高 10.4） | `docs/shots/perf_preview.log` |
| GIF/MP4 | 540×1200 · 12s · 20fps · 240 帧；MP4 备用 | `docs/shots/preview_loop_12s.*` |
| 修复 | ① UI 顶部/底部渐隐方向反置 → y=520 硬边；② HUD 副标题 JADE 1.7:1 → JADE_HI + 2px 描边；before/after | `docs/art/contact_fade_fix.png` |
| 导入 | 资产修改后需 `--headless --import`；否则旧 `.godot/imported` 会让修复“不生效” | README §3 |
| console | 截图/GIF/perf 运行 0 error；0 `SHOT_FAIL` / `GIF_FRAME_FAIL` | 本轮日志 |

- 性质不变：这是 artist 自检/收尾，**不是** QA 验收或美术总监复评；未自批。
- Deferred 未变：见 `README.md` §5.1（NPC 侧走、全建筑 claim、7 条独立鲤鱼、45+ UI、音频）。

*Self-check 版本：2026-11-30 · T-20261130-010 收尾复跑；仍待 QA / 美术总监独立结论。*
