# 流浪地球3 · 开场镜头程序化复刻（Blender 3.4.1）

> T-20261216-002 · Game Artist · 2026-12-16 · Blender **3.4.1**（EEVEE Legacy，Intel HD 6000）· 纯 `bpy` 程序化原创
> 参考：B 站《震惊瘫坐，GPT6.3 Astra 建模复刻《流浪地球3》》<https://www.bilibili.com/video/BV1HRC9z7ERo>（UP：CG快报）里被复刻的 **《流浪地球3》预告片开场镜头**（视频 7.1–19.0 s）。
> **《流浪地球3》预告片版权归原作者/片方所有；本项目为学习目的的非商用原创重建**，未使用/未入库任何原片帧、字幕、音乐、模型或贴图（边界见 [`CREDITS.md`](CREDITS.md)）。

用一条 Python 脚本从零建出并渲染 12 秒「**03 测地线穹顶 → 发射塔/吊架 → 行星发动机巨环**」开场镜头：
雪原雾海里的 `03` 球穹顶 → 左移推进掠过发射塔桁架、黄色履带车与 A 字吊架 → 巨环带肋外壁与齿冠 → 硬切环内：内壁 6 排点灯、26 座独石塔、门墩、环形车道与车队、风雪拉丝。全部几何/材质/灯光/相机/雾雪由代码生成（**62 对象 / 155,023 tris / 33 材质 / 0 张贴图**）。

## 效果展示

![03 穹顶 + 发射塔（f24）](docs/shots/02_dome_tower.png)

![发射塔 + A 字吊架 + 行星发动机巨环外壁（f44）](docs/shots/03_tower_crane_ring.png)

![硬切环内：内壁灯排 + 独石塔 + 门墩 + 环形车道（f84）](docs/shots/06_crater_wall_towers.png)

![12 秒动画 GIF（480px / 10 fps）](renders/we3_12s.gif)

- 完整视频（12.0 s · 1280×720 · 12 fps · H.264 · 无音轨）：[`renders/we3_12s.mp4`](renders/we3_12s.mp4)
- 12 张 1280×720 静帧 contact sheet：[`renders/contact_sheet.png`](renders/contact_sheet.png)（25% 缩略：[`contact_sheet_25pct.png`](renders/contact_sheet_25pct.png)）
- 更多关键帧：[`01_dome_wide.png`](docs/shots/01_dome_wide.png) · [`07_crater_push_in.png`](docs/shots/07_crater_push_in.png) · [`08_crater_oblique.png`](docs/shots/08_crater_oblique.png) · [`09_ring_topdown.png`](docs/shots/09_ring_topdown.png)
- 全部静帧：[`renders/01_dome_wide.png`](renders/01_dome_wide.png) … [`renders/12_crater_low.png`](renders/12_crater_low.png)

> 以上全部来自本机 Blender 3.4.1 EEVEE Legacy 实机渲染（非 AI 生成图、非 mockup）。含参考帧的并排对比图只存本地 `/tmp/wandering_earth3_ref/compare_local.jpg`，不入库。

## 镜头对照（参考 → 我们的实现）

| 时间 | 参考（预告片 7.1–19.0 s） | 我们的实现（12.0 s，12 fps，144 帧） |
| --- | --- | --- |
| 0.0–2.0 s | S1：雾海雪原远景，`03` 测地线球穹顶（平台 + 4 立柱）、左侧发射塔、雪山、飞行器 | f0–f24（CamA 关键帧 1–3）：穹顶 R=23 m / 1280 三角面板 / `03` 黑字 + 副标；平台 + 4 立柱 + 引桥；6 架飞行器；13 张雾片；远山 |
| 2.0–3.7 s | S1→S2：穹顶滑出右下，发射塔 + 平台 + 黄车入画 | f24–f44：穹顶右前景大特写 → 塔左 1/3 + 黄履带车 + A 字吊架 + 环壁 |
| 3.7–6.9 s | S2→S3：塔身掠过，吊架居中，行星发动机巨环横贯地平线 | f44–f83：塔出画 → 吊架 3/4 视角居中 → 巨环外壁（120 外肋 + 4 排灯点 + 8 m 齿冠齿肋）占 44% 画高 |
| 7.0–12.0 s | S3/S4：硬切环内壁：点灯排 + 独石塔列 + 斜撑 + 环底雪原/车队/风雪 | f84 硬切（CamB）：内壁 6 排×240 灯点 + 26 独石塔（58–86 m）+ 8 门墩 + 环形车道 + 车队 + 环心暗核 + 雾片 + 2550 片雪，缓慢前推 5 s |
| 附加静帧 | S5 斜俯视 / S6 顶视 | `08_crater_oblique.png`、`09_ring_topdown.png`、`12_crater_low.png`、`10_dome_detail.png`、`11_tower_detail.png` |

**差异（如实）**：程序化中低模 + 大气，不是原片影视级写实；远山/塔体棱角偏硬、灯点为方形 quad、雾是平面片而非体积雾；原片 S4–S6 的下坠动画与 S7–S10（地球弧线、青色光球、书法标题）未复刻。逐项差距见 [`docs/复刻来源与效果对照.md`](docs/复刻来源与效果对照.md)。

## 规格（实测）

| 项 | 数值 |
| --- | --- |
| Blender | 3.4.1 · EEVEE Legacy · Filmic + High Contrast · Bloom + GTAO |
| 场景 | 62 objects / 48 meshes / 33 materials / **155,023 tris** / 0 images / 1 builtin font |
| 世界布局 | 03 穹顶 (−75,60) R=23 m；发射塔 (−175,115) 96 m；A 字吊架 (−75,245) 44 m；巨环圆心 (20,900) 内壁 r 350–362、高 92 m、齿冠至 r=420、外壁 426–436、雪堤至 610；地形近 1040×1840 m + 远 5.8×6.1 km |
| 相机 | 7 个（CamA 9 关键帧 30 mm / CamB 3 关键帧 28 mm / 5 个静帧机位）；时间线标记 `shotA@0→CamA`、`shotB@84→CamB` 硬切 |
| 动画 | 帧 0–143 @ 12 fps = **12.0 s**；雪场 6 组线性下落；飞行器 6 架横移；合成器曝光 0 → −0.60 EV |
| 渲染 | 静帧 1280×720 / 16 samples（12 张）；动画 1280×720 / 8 samples / JPEG q92（144 帧） |
| 渲染耗时 | 静帧：首帧 15.99 s（另一次 82.69 s，机器并发负载），其余 **3.28–4.62 s/张**；动画：**342.6 s**（首帧 30.55 s 含编译，均 **2.38 s/帧**，1.54–3.6 s） |
| 媒体 | `we3_12s.mp4` 5,603,505 B（12.0 s）；`we3_12s.gif` 6,509,386 B（480 px / 10 fps / 96 色 / 12.0 s）；`contact_sheet.png` 2560×1080 |
| 工程文件 | `wandering_earth3.blend` 2.73 MB；`wandering_earth3.glb` 4.00 MB（17 mesh，复导入通过） |
| 断言 | 构建 `WE3_REPLICA_OK checks=22 failures=0`；验收 `WE3_VALIDATE_OK checks=102 failures=0`（含 GLB 复导入 17 mesh / 143,721 tris） |

## 复跑

```bash
cd blender-wandering-earth3
B=/Applications/Blender.app/Contents/MacOS/Blender

$B -b -P scripts/build_we3.py                 > logs/build.log 2>&1          # 4–16 s → WE3_REPLICA_OK checks=22 failures=0
$B -b -P scripts/render_we3.py -- --only stills > logs/render_stills.log 2>&1  # 12 张 1280×720，~1–2 min
$B -b -P scripts/render_we3.py -- --only video  > logs/render_video.log 2>&1   # 144 帧 → /tmp/we3_frames，~6 min
python3 scripts/make_media.py                                                   # MP4 + GIF + contact sheet + 本地对比图
$B -b -P scripts/validate_we3.py              > logs/validate.log 2>&1        # WE3_VALIDATE_OK checks=N failures=0
```

低清构图预览（17 张 640×360 → `/tmp/we3_test`）：`$B -b -P scripts/render_we3.py -- --only test`

## 目录

```text
blender-wandering-earth3/
├── README.md / CREDITS.md
├── wandering_earth3.blend / wandering_earth3.glb
├── scripts/
│   ├── we3_common.py      Geo 累加器 + 噪声 + 材质工厂（含径向噪声雾片）
│   ├── build_we3.py       程序化建模/材质/灯光/相机/合成器/GLB 导出 + 22 项断言
│   ├── render_we3.py      静帧 12 张 + 动画 144 帧 + 耗时记录
│   ├── make_media.py      MP4 / GIF / contact sheet / README 副本 / 本地对比图
│   └── validate_we3.py    .blend + GLB 复导入 + 文件/文档/README 链接断言
├── renders/               12 张 1280×720 PNG + we3_12s.mp4 + we3_12s.gif + contact_sheet(.png/_25pct.png)
├── docs/
│   ├── 参考拆解.md          视频时间线/逐镜头拆解/资产清单/推断参数/IP 边界
│   ├── TECH.md             资产清单/建模方法/材质/灯光/相机/渲染参数/坑/复用
│   ├── 迭代记录.md          5 轮迭代与实测
│   ├── 复刻来源与效果对照.md  来源 → 原效果 → 我们的实现 → 差距 → 边界
│   └── shots/              README 用 7 张 1280×720 静帧副本
└── logs/                  build / render / validate 日志与 JSON（耗时、媒体、构建报告）
```

## 复用 / 许可

- 复用（`tech_refs`）：`docs/Blender-Godot-FX-pipeline.md`（GT-S01：Blender 3.4.1 headless → GLB 导出约定与复导入断言、EEVEE Legacy 版本结论）、`game-tech/INDEX.md`（GT-S01 / GT-T01）、同仓库 `blender-wukong/`、`blender-anime-sister/` 的脚本组织与耗时/断言记录方式；`asset_ids=[]`（全程序化、无共享资产库条目）。
- Skills：`gamedev-router` → `create-game-assets` + `camera-systems`。
- 全部资产原创；不使用原片素材/第三方模型/贴图/字体；详见 [`CREDITS.md`](CREDITS.md) 与 [`docs/复刻来源与效果对照.md`](docs/复刻来源与效果对照.md)。
- 本任务角色为 game-artist：以上为**实现者自测**，独立 QA / 美术复评待另派 `game-qa-lead` / `game-art-director`。
