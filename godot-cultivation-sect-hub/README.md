# 《拾烬行 · 回焰坪》原创修仙宗门 Hub · 美术 / UI pass

- 任务：T-20261129-008（game-artist）+ T-20261130-009 retry（hero keyframe / 站位修复 / 背包图标补齐）+ **T-20261130-010 收尾验证**（资产/证据复跑、UI 渐隐修复、提交）；父线程 T-20261129-007（brief）。
- 状态：**美术 / UI / 场景 / VFX 预览已交付并经 T-010 复跑（189 资产 / 1022 checks / 3 分辨率 / 真实 GPU / console 0）；不是可玩版本，未自批。** 交互、数值、存档、sheet 行为由 engineer 实现，QA 独立验收，美术复评独立完成；`preview.tscn` 仍无点击/无玩法。
- 引擎：Godot 4.6 · GL Compatibility · 竖屏 `1080×2400` 设计，验收 `720×1600` / `1080×2340`。
- 资产：全部为本仓库 `tools/art_gen/` 程序化原创；未使用/描摹/图生图参考游戏素材、角色、UI、字体、Logo。详见 `docs/CREDITS.md`、`docs/ART_MANIFEST.md`、`assets/art/asset_manifest.json`。
- 与原 brief 的材质差异：brief 建议「3 渲 2」；本 pass 按任务允许的「原创低模或 2D 等轴素材」选择了 **2D 手绘式 2.5D 资产**（可直接 Y-Sort，不跑运行时 3D），pivot / 锚点已写入 manifest；未使用 Tripo/Blender。

## 效果展示

![Hero keyframe · 回焰坪 1080×2400（5 建筑 + 烬鲤池/长明灯 + 玩家 + 8 NPC + UI shell）](docs/art/hub_hero_1080x2400.png)

![回焰坪 · 720×1600 真实 GPU 预览](docs/shots/02_preview_720x1600.png)

![UI 套件 · 9-slice / 22 图标 + 4 导航 / 红点规则](docs/art/ui_kit_board.png)

![12 秒环境循环 GIF](docs/shots/preview_loop_12s.gif)

[1080×2400 默认原图](docs/shots/01_preview_1080x2400.png) · [T-009 站位 before/after](docs/art/contact_retry_fix.png) · [T-010 渐隐/副标题修复 before/after](docs/art/contact_fade_fix.png) · [12 秒 MP4（备用）](docs/shots/preview_loop_12s.mp4) · [9:19.5 裁切](docs/shots/03_preview_1080x2340.png) · [25% 缩略](docs/shots/07_preview_25pct_270x600.png) · [灰度](docs/shots/08_preview_gray_1080x2400.png)

## 1. 交付内容

| 模块 | 交付 |
| --- | --- |
| 场景 | 1080×2400 清晨回焰坪：远山雾、石坪、两段台阶、火盆/夯土/苔痕、清晨暖光；5 建筑 + 烬鲤池 + 长明灯台 + 22 件道具 |
| 建筑 | 承烬殿（重檐/朱漆/匾额/金绸“可领取”）、回春丹房（圆炉/药柜/烟）、砺锋台（石台/兵器架/草人/旗）、青芜田（三级灵田/水渠/嫩芽/草人）、归山渡（石牌坊/钟/传送阵） |
| 角色 | 8 名 NPC + 玩家执事：9 × 4 帧 idle（呼吸/袖摆/眨眼），脚底 pivot；9 × 256 头像；沈砚秋/岑灼/桑小满沿用《拾烬行》原创设定，陆青禾/顾砺/阿萤/陶九/柳渡为新增原创剪影 |
| UI | 深色墨漆高对比 UI：顶部**恰好 5 项**（境界/灵石/香火/战力/灵潮）、右侧**仅 1 个“事务”**、**1 条任务横幅**、**4 个等权底部导航**、可收起本地聊天（收起态）、**全屏红点恰好 3 个且只标可领取** |
| VFX | 灯焰 4 帧、水波 6 帧、灵潮环 6 帧、盘香烟 8 帧、余烬 6 帧、落叶 6 帧、领取星光 6 帧、升阶光柱 8 帧、**3 色锦鲤 ×4 帧（7 个实例；7 条独立设计 deferred）**；加法 glow / 接触阴影 |
| 资源 | 7 组 UI 9-slice、**22 个 128px UI 图标 + 4 导航**（资源/事务/任务/关闭/锁定/计时/可领取 + 返回/灯暖 + 青芜草/辟谷丹/鱼食/灵石袋/旧符纸）、avatar ring、进度条、红色 20px 点、顶部/底部渐隐 |
| 文档 | `docs/ART_MANIFEST.md`（尺寸/Pivot/9-slice/动画）、`docs/ART_HANDOFF.md`（engineer 交接）、`docs/art/ui_kit_board.png`、`docs/CREDITS.md`、`docs/迭代记录.md`、`docs/art/ART_SELFCHECK_T-20261129-008.md` |

场景内未放置部分库资产（茶桌、告示牌、鱼食罐、货担等）以降低拥挤度；它们仍在 manifest 中，供 engineer 按交互需要摆放。

**T-20261130-009 retry 增量**：① `docs/art/hub_hero_1080x2400.png` hero keyframe；② 顾砺/阿萤/柳渡站位修复（顾/柳原 x=1010 被右边缘裁切 30px；阿萤名牌压“归山渡”匾），见 `docs/art/contact_retry_fix.png`；③ 7 个背包/操作图标 + 字体子集 410→702 字形（新增文案必须有字形，否则 Godot fallback）；④ 以最终构图重出 3 分辨率截图、局部、GIF/MP4 与性能日志。`ASSETS_VERIFY_OK files=189 checks=1022`。

**T-20261130-010 收尾增量**：① 按 manifest 复核：92 条具体路径全部存在且尺寸一致；pivot 分组 30 条脚底 `(0.5,1.0)` / 36 条角色 `(0.5,0.962)` / 83 条中心 `(0.5,0.5)` / 40 条 UI/背景 `(0,0)`；VFX 行使用 `**` 通配（67 个帧文件），由 verify 脚本逐帧校验；② 强制 Godot reimport 后复跑三分辨率、GIF、perf，console 0；③ **修复 UI 顶部/底部渐隐方向反置**：原 top fade 在 y=520 以 alpha≈118 硬切，形成全宽横缝并压低 HUD 副标题对比；现顶部 118→0、底部 0→118，见 `docs/art/contact_fade_fix.png`。只改 2 个渐隐 PNG（`ui_top_fade.png` / `ui_bottom_fade.png`），未重画任何场景/角色；④ **HUD 副标题可读性**：`拾烬宗 · 新任执事` 原为 JADE 30px 无描边，1080p 实测与天空对比约 1.7:1；改为 JADE_HI + 2px 墨色描边，逐字边缘与天空分离。只改 `scripts/hud.gd` 一行；⑤ 以修复后构图重出 hero/截图/GIF/MP4 并发飞书。deferred 项仍见 §5.1。

## 2. 打开与查看

```bash
godot --path godot-cultivation-sect-hub
# 指定窗口尺寸（设计画布仍为 1080×2400）
godot --path godot-cultivation-sect-hub --resolution 720x1600
```

- 默认窗口 540×1200；竖屏。`preview.tscn` 是**静态美术预览**（无点击、无数值、无存档）；F3 显示 FPS/draw calls。
- 预览中唯一的“动”是装饰：NPC 待机、锦鲤游动、灯焰/烟/涟漪/落叶/余烬/红点呼吸、灵潮水环；不是在模拟玩法。
- 交互版由后续 engineer 任务建立 `scenes/hub.tscn` / `scripts/` / `data/`；请不要把 `preview.gd`、`hud.gd` 当作玩法层。

## 3. 生成、验证与证据

```bash
# 资产全量重建（Pillow + NumPy；字体子集见 tools/art_gen/build_fonts.py）
python3 tools/art_gen/build_fonts.py
python3 tools/art_gen/build_assets.py
python3 tools/art_gen/verify_assets.py     # 末行必须 ASSETS_VERIFY_OK

# 资产重建/修改后必须重导入；否则 Godot 会继续用 .godot/imported 里的旧纹理
godot --path godot-cultivation-sect-hub --headless --import

# 真实 GPU 截图（1080×2400 / 720×1600 / 1080×2340 裁切由 post_shots 完成）
godot --path godot-cultivation-sect-hub -s tools/screenshot_preview.gd
python3 tools/post_shots.py

# 12 秒 / 20fps 环境 GIF + MP4（确定性 set_time 逐帧）
godot --path godot-cultivation-sect-hub -s tools/gif_preview.gd
ffmpeg -y -framerate 20 -i docs/shots/frames/f_%03d.png \
  -vf "scale=540:1200,split[s0][s1];[s0]palettegen=max_colors=128:stats_mode=diff[p];[s1][p]paletteuse=dither=bayer:bayer_scale=3" \
  -loop 0 docs/shots/preview_loop_12s.gif
ffmpeg -y -framerate 20 -i docs/shots/frames/f_%03d.png \
  -c:v libx264 -pix_fmt yuv420p -crf 20 docs/shots/preview_loop_12s.mp4

# 真实 GPU 性能快照
godot --path godot-cultivation-sect-hub -s tools/perf_preview.gd
```

### 已验证（2026-11-30，本地真实 GPU）

| 项 | 结果 |
| --- | --- |
| 资产校验 | `ASSETS_VERIFY_OK files=189 checks=1022`（T-010 复跑；manifest 具体路径/尺寸/pivot 全部一致） |
| 真实 GPU | Intel(R) HD Graphics 6000 / OpenGL 4.1 Compatibility / Godot 4.6 |
| Headless | `godot --headless --quit-after 120`：0 script error / 0 exception（`docs/shots/headless_preview.log`） |
| 720×1600 预览 | **avg 71.6–134.6 FPS / P95 11.56–29.16 ms**（3 次采样；本机并发 worker 时 load avg 最高 10.4）；draw calls 130–131 |
| 1080×2400 预览 | **avg 70.8–95.2 FPS / P95 16.91–25.56 ms**；draw calls 130–131 |
| 分辨率 | 1080×2400、真实 720×1600、由 1080×2400 上下裁 30px 得 1080×2340；25% / 灰度 / 剪影 |
| 证据 | 3 张分辨率截图 + 3 张局部 540×900 + GIF（540×1200, 12s, 20fps, 240 帧）+ MP4 + 日志 + 渐隐 before/after |

> 说明：draw calls 130–131 高于 brief 的「≤100」目标；engineer 可在接入交互时通过图集/合并静态道具/合并名牌降低（视觉资产本身无需重做）。所有采样的 **P95 均 <33.3 ms（≥30 FPS）**，平均帧率 70 FPS 以上；单帧 min 在共享机器负载下可跌破 30（本机同时跑其他 worker），因此 30fps 口径按 avg/P95，正式 QA 仍需空闲机复测。P95 取自 preview 的 6 秒真实渲染采样，非 QA 正式门禁。T-010 复跑前需 `godot --headless --import`，否则 `.godot/imported` 可能保留旧纹理（本轮曾因此让渐隐修复“看起来没生效”）。

## 4. 场景 / UI 规格速览

### 4.1 场景锚点（1080×2400，脚底/中心）

| 对象 | 锚点 | 显示尺寸 | 备注 |
| --- | ---: | ---: | --- |
| 承烬殿 | (540, 790) | 620×420 | 重檐，金绸 claim overlay + “可领取”纸签 + 匾额 |
| 回春丹房 | (240, 1250) | 360×300 | 圆炉/烟/药柜 |
| 砺锋台 | (840, 1320) | 420×260 | 石台/兵器架/草人/双旗 |
| 青芜田 | (250, 1690) | 420×240 | 三级田/水渠/嫩芽/草人 |
| 归山渡 | (840, 1700) | 360×280 | 牌坊/钟/传送阵 |
| 烬鲤池 | (540, 1360) 中心 | 560×300 | 池中灯台优先热区（engineer 实现） |
| 长明灯台 | (540, 1380) | 180×260 | 火焰/暖 glow 单独层 |
| 玩家执事 | (540, 1580) | 200×260 | 池南，玉色脚环标记；P0 固定 |
| 沈/桑/岑/陶/顾/陆/阿萤/柳 | 见 `scripts/preview.gd` NPCS | 200×260 | 8 名牌；陆/阿萤/柳在下方活动区 |

- **T-009 retry 站位修正**：顾砺 `(1010,1480)→(965,1530)`；阿萤 `(610,1840)→(660,1885)`；柳渡 `(1010,1840)→(955,1890)`。安全区 x=36–1044；柳渡脚底 1890 在任务横幅 1896 之上，名牌不与“归山渡”匾重叠。see `docs/art/contact_retry_fix.png`。

层序（预览）：地面 -30 / 池 -20 / 锦鲤 -18 / 水波 -17 / 灵潮 -16 / 阴影 -14 / 世界 Y-Sort 0 / 加法 glow 30 / 粒子 40 / HUD CanvasLayer 3。角色 `400×520 @0.5`，脚底在纹理 y=248（中心偏移 -124）；名牌在脚底上方 ~274px。

### 4.2 UI（深色墨漆，与晨光场景分离）

- 顶部（1080）：头像环 (24,92,120) + 96 头像；`炼气七层` 38px；`拾烬宗 · 新任执事` 30px；灵石 chip (500,112,260,76)、香火 (776,112,260,76)、战力 (36,216,300,76)、灵潮 (352,216,420,76)。资源是展示，不是按钮，无“+”。
- 右侧：**仅 1 个“事务”** (918,360,132,132)，卷轴+印章，红点 20px；内含 3 行在本 pass 的 UI board 中展示。
- 任务横幅 (36,1896,1008,132)：绳结 72、32px 文案、箭头、红点；只有 1 条，不轮播。
- 底部 4 导航：x=24 + i×252，y=2052；72 图标 + 36px 文字；等权，无中央大按钮；讨伐红点。
- 聊天：收起态 (36,1740,456,132)，标题 `山门闲话 · 本地` 30px，正文 30px；无输入/未读。
- 红点：**恰好 3 个**（事务/讨伐/任务横幅），只表示“可领取”；无数字、无嵌套、领取后清；呼吸 ≤1.2Hz。
- 9-slice：panel 128(edge 32)、chip 128×64(24,16)、banner 256×132(40,32)、chat 256×132(40,32)、button 256×96(26)、nameplate 128×64(26,16)。
- 顶部/底部渐隐：`ui_top_fade.png` 1080×480（绘制到 520px，alpha 118→0）、`ui_bottom_fade.png` 1080×480（0→118，绘制在 y=1920）；T-010 修正方向后 y=520 不再有硬边。
- 字体：Noto Serif SC / Noto Sans SC（OFL 1.1，T-009 retry 子集 **702 字形**；新增文案必须重跑 `tools/art_gen/build_fonts.py`），`assets/fonts/`。
- 颜色：墨 `#1C2422`、宣纸 `#EFE6D2`、青瓦 `#3E7A6E`、青玉 `#8FB7A8`、朱漆 `#A8452F`、烬红 `#C84B31`、暖金 `#D9A441`、晨光 `#F2C98A`、青石 `#C9C0AC`、水青 `#7FB8AD`。
- **深色 UI 说明**：本任务要求“暗色/高对比 UI 与场景分离”，因此 HUD 使用墨漆底+纸色字+细金线，而不是 brief §7.2 的浅纸面板；材质色板仍来自 brief（纸/墨/青玉/朱漆/暖金），没有白圆角卡/黄条/绿胶囊/图标农场。

## 5. 范围与交接

- **P0 美术已做**：5 建筑、池/灯、8 NPC + 玩家、22 道具、HUD/横幅/导航/事务/聊天收起、红点、7 组 VFX、22 图标 + 4 导航、3 分辨率证据、hero keyframe、manifest/CREDITS。
- **不在本 pass**：点击/交互/数值/计时/存档/讨伐占位/sheet 展开/聊天展开/导航切换/音效/第二 Hub/环境弟子；全部归 engineer。`preview.tscn` 没有 `Button`/热区/`action_id`，不冒充可玩版本。
- **已知美术缺口**：仅承烬殿/归山渡有建筑文字匾；丹房/砺锋台/青芜田依赖剪影与道具识别（工程面板可补名称）；NPC 名牌 26px（brief 建议 32px），在拥挤位置牺牲字号换可读；丹房被树/炉工遮挡部分，仍可凭圆炉/药柜识别；draw calls 130–131（>brief ≤100，工程图集可降）。
- **交接**：`docs/ART_HANDOFF.md` 给 engineer；`docs/ART_MANIFEST.md` 给实现/QA/美术复评；`docs/art/ui_kit_board.png` 是 UI 状态参考（选中导航、按钮态、图标全集）；红点规则、9-slice、锚点、层序都在文档。
- 本 pass 未自批；是否可外放由 `game-art-director` 独立复评。

### 5.1 Deferred（P1 / 后续，未交齐，不假装完成）

> T-010 复核结论：以下 deferred 项本次**没有新增/补画**，仍按下表状态交付；不要把 preview 当作已实现。侧走、全 claim、7 条独立鲤鱼、45+ 完整 UI、音频仍缺。
> 本项目暂无 `docs/TECH.md`（由 engineer 后续建立）；deferred 以本节为准。

| 项 | 当前 | Deferred |
| --- | --- | --- |
| NPC 动画 | 9 角色 ×4 帧正面 idle（5fps） | 8 NPC 侧走 4 帧、派遣走路、收获弯腰、玩家拱手、阿萤跳 |
| 建筑状态 overlay | 承烬殿：金绸 claim + L2 灯亮；其余 normal | 其余 4 建筑 claim/计时/完成 overlay（P1 或工程按需） |
| 鲤鱼 | 3 色 ×4 帧（金/白/墨），场景 7 个实例 | 7 条独立设计/花色、跃水帧 |
| UI | 22 图标 + 4 导航 + 17 个 9-slice/状态件（39 文件） | 45+ 完整 UI：13 张 sheet 内部、8 仙友卡、背包 4×3 格、滚动/禁用态、行内标签等 |
| 道具 | 22 件（场景内 18） | 额外道具状态（空货担/晒药/灯笼点亮）、P1 环境道具 |
| VFX | 7 组 + koi + glow/shadow（67 文件） | 灵潮多档、升阶更长、减少动效开关（P1） |
| 音频 | 0 | 1 BGM + 4 SFX（P1，原创/CC0） |
| 管线 | 2D 程序化 2.5D（Pillow + NumPy） | 3 渲 2（Blender/Tripo）如 brief 原案；需重做 manifest/复评 |
| 工程 | 静态预览 | 交互/数值/存档/离线计时/占位讨伐/QA 证据（engineer + QA） |
| 性能 | 130 draw calls | 图集/合并静态/合并名牌降到 ≤100（engineer） |
| 文案 | 面板/按钮 | 新文案必须先跑 `build_fonts.py` 扩充 702 字形子集，否则 Godot fallback |

## 6. 原创与许可

- 所有图像由 `tools/art_gen/*.py`（Pillow + NumPy）从基本图形生成；没有参考游戏截图/角色/UI/图标/Logo/BGM/字体进入仓库或构建。
- T-20261130-010 未新增第三方/外部资产；仅修正 `ui.py` 顶部/底部渐隐 alpha 方向并重建 2 个 PNG（两者内容互换），未重画场景/角色/建筑。
- 字体：Noto Sans SC / Noto Serif SC，SIL OFL 1.1；许可文件在 `assets/fonts/OFL-*.txt`。
- 参考图：本轮只在 brief 中做抽象信息层级分析；未入仓、未喂模型、未描图、未做图生图。
- 世界/角色：`拾烬行 / 拾烬宗 / 沈砚秋 / 岑灼 / 桑小满` 来自项目 T-20261128 原创 IP；`回焰坪 / 承烬殿 / 回春丹房 / 砺锋台 / 青芜田 / 归山渡 / 烬鲤池 / 长明灯台 / 陆青禾 / 顾砺 / 阿萤 / 陶九 / 柳渡 / 新任执事` 为新增原创或新组合。发布前仍需 owner 做商标/角色名检索。
- 工具：Python 3.13 / Pillow 12 / NumPy / fontTools；Godot 4.6；ffmpeg；没有 Blender/Tripo/第三方素材。完整来源审计见 `docs/CREDITS.md`。
