# 小铃 / Xiaoling — Blender 原创「和风妹妹系」二次元少女

T-20261215-002 · Game Artist · 2026-12-15 · Blender 3.4.1（EEVEE Legacy）全程序化建模
**原创角色**：见习巫女小铃——靛蓝（藍染）低位双马尾 + 楓叶发簪、青碧大眼、白振袖小袖 + 朱红交领 + 靛蓝青海波短羽織、金色铃铛、朱红帯与背后蝴蝶结、绯色及膝百褶袴裙、白足袋 + 草履。
约 **5.4 头身**、发顶高 **1.37 m**（含呆毛 1.43 m）；全部造型/配色/命名原创，**不复制任何 IP 专有造型**（边界见 `CREDITS.md` 与 `docs/复刻来源与效果对照.md`）。

## 效果展示

![小铃 正面 turnaround](renders/front.png)

![小铃 3/4 视角](renders/three_quarter.png)

![小铃 脸部特写](renders/face_closeup.png)

![小铃 四视图 contact sheet](renders/contact_sheet.png)

![360° turntable（24 帧，12 fps，2.0 s）](renders/turntable.gif)

完整四视图 + 侧/背 + 线框：[`renders/contact_sheet.png`](renders/contact_sheet.png) · [`renders/back.png`](renders/back.png) · [`renders/side.png`](renders/side.png) · [`renders/wireframe.png`](renders/wireframe.png) · [`renders/wireframe_face.png`](renders/wireframe_face.png) · [`renders/silhouette_front.png`](renders/silhouette_front.png)
Turntable 视频：[`renders/turntable.mp4`](renders/turntable.mp4)（640×800，24 fps，2.0 s，H.264）

> 以上全部来自本机 Blender 3.4.1 EEVEE Legacy 实机渲染（非 AI 生成图、非 mockup）；GIF 1.33 MB ≤ 8 MB。

## 设计摘要

| 部位 | 设计（原创组合） |
|---|---|
| 名字 | 小铃 / Xiaoling（身上 4 粒金铃：胸前、双马尾×2、巾着） |
| 头发 | 靛蓝 `#2C3A63`（藍染）：发帽 + 8 片刘海 + 5 片头顶覆片 + 侧扫 + 贴颊侧发 + 鬓发 + 后颈发 + **低位双马尾**（各 4 片，垂至腰侧）+ 呆毛；红/白二重束绳 + 金铃 |
| 发饰 | 左侧 5 瓣 **楓叶发簪**（`#DE4A2E` / `#F29A3B` + 金珠） |
| 脸 | 大眼小脸：眼白 66×79 mm、青碧渐变虹膜 `#1E9E8F→#A9F2DD` + 双高光 + 粗上睫毛 + 细眉 + 腮红 + 微笑 |
| 上衣 | 白色振袖风小袖（袖筒 + 垂袖袋 + 朱红袖口衬里）+ **朱红交领** |
| 外层 | **靛蓝短羽織**（无袖、前开、及腰）`: #2E4272` + **青海波**纹 `#8FA6DA/#D9B465` + 朱红襟边 |
| 腰 | 朱红帯 `#A82A28`（金菱格）+ 金帯締め + 垂坠铃/楓叶 + **背后大蝴蝶结** |
| 下装 | **绯色及膝百褶袴裙** `#C7362F`（14 褶；下摆金边 + 金菱纹 + 点纹） |
| 足 | 膝下白足袋（朱红袜口绳）+ 草履（深漆底 + 朱红鼻绪） |
| 配饰 | 右腰巾着袋（橙金布 + 红绳 + 金铃 + 楓叶） |
| 色板 | 详见 [`docs/design.md`](docs/design.md) §3（16 组 sRGB hex） |

**未做/避开**：竹筒口衔、花札耳饰、粉绿市松棋盘格、黑发橙梢、任何官方/同人参考图（见 `CREDITS.md`）。

## 规格（实测，`logs/validation.json` / `logs/build.log`）

| 项 | 数值 |
|---|---|
| Blender 版本 | 3.4.1（EEVEE Legacy，本机 Intel Mac；不用 4.2 EEVEE Next） |
| 网格 | `Xiaoling`：54,551 verts / **107,752 tris** / 54,980 faces（**95.84% quads**，40 ngons，0 退化面） |
| 描边壳 | `Xiaoling_Outline`：反壳法（沿法线外扩 3.2 mm + 翻面 + 跳过 9 种 decal 材质）：53,448 verts / 106,056 tris |
| 骨架 | `XiaolingRig`：**22 骨**（root + 21 deform：hips/spine/chest/neck/head + shoulder/upper_arm/forearm/hand ×2 + thigh/shin/foot/toe ×2），A-pose |
| 权重 | 全部顶点覆盖：min 权重和 **1.0000**，0 未覆盖顶点，最多 2 影响/顶点（`weight_nearest k=2`） |
| 动画 | `Idle`：**48 帧 @ 24 fps = 2.000 s** 循环（呼吸 + 摆身 + 头侧倾 + 双臂轻摆；GLB 内 66 通道，复导入最大骨位移 0.0369 m） |
| 材质 | 25 个（EEVEE toon：Diffuse→Shader-to-RGB→3 段 Ramp×底色→Emission；decal 用 Emission）；GLB 内 26 个 Principled 变体 |
| 贴图 | 共 **7 张** 256² 程序化 PNG：`T_Hair / T_Haori(青海波) / T_Hakama / T_Obi / T_EyeIris`（**5 张嵌入 GLB**）+ `T_Shadow / T_Backdrop`（舞台） |
| 尺寸（bind pose） | bounds x [-0.300, 0.300]、y [-0.145, 0.227]、z [0.004, 1.427]；宽 0.600 × 深 0.372 × 高 **1.423 m**（复导入高 1.429 m） |
| 头身比 / 身高 | 5.4 头身（头高 0.252 m）；发顶 1.37 m，含呆毛 1.43 m |
| `xiaoling.glb` | **7,481,664 B**（7.13 MiB）：2 meshes / 26 primitives / 22 joints / 5 嵌入贴图 / 1 动画 (`Idle`)；Y-up；Blender 3.4.1 复导入通过 |
| `xiaoling.blend` | 21,471,156 B（20.48 MiB，贴图已打包） |
| 渲染 | 8 张静帧 + 24 帧 turntable：四视图/线框 1440×1800、特写 1440×1440、剪影 720×900、turntable 640×800@12fps |
| 渲染耗时 | 首帧 95.6 s（含 shader 编译）；其余：3/4 8.4 s、侧 6.6 s、背 6.7 s、特写 6.1 s、线框 12.2 s、线框特写 6.8 s、剪影 1.6 s；turntable 24 帧共 45.8 s（均 1.9 s/帧）；整轮 189.8 s |
| 媒体 | `turntable.gif` 1,325,922 B（480×600，24 帧×83 ms）；`turntable.mp4` 339,458 B（2.000 s）；剪影黑像素 13.18% |
| 验证 | `SISTER_BUILD_OK`（build）+ `SISTER_VALIDATE_OK checks=41 failures=0`（validate），headless 日志 0 ERROR |

## 复跑

```bash
cd blender-anime-sister

# 1) 构建 .blend + GLB + 7 张贴图（Blender 3.4.1，约 40 s；打印 SISTER_BUILD_OK）
/Applications/Blender.app/Contents/MacOS/Blender -b -P scripts/build_sister.py > logs/build.log 2>&1

# 2) 全量渲染：四视图 / 特写 / 线框 / 剪影 / 24 帧 turntable（约 3 分钟）
/Applications/Blender.app/Contents/MacOS/Blender -b -P scripts/render_sister.py > logs/render.log 2>&1

# 3) contact sheet / 25% 缩略 / 纯黑剪影 / turntable GIF+MP4（系统 Python + Pillow + ffmpeg）
python3 scripts/make_sheets.py
python3 scripts/make_turntable.py

# 4) 验收断言（GLB JSON 契约 + Blender 3.4.1 复导入 + 文件/媒体/README 链接）
/Applications/Blender.app/Contents/MacOS/Blender -b -P scripts/validate_sister.py > logs/validate.log 2>&1
grep SISTER_VALIDATE logs/validate.log     # → SISTER_VALIDATE_OK checks=41 failures=0
```

快速预览（640×800，8 samples，约 20 s）：

```bash
/Applications/Blender.app/Contents/MacOS/Blender -b -P scripts/render_sister.py -- --preview
```

只重渲某一段：`-- --only views` / `-- --only wireframe` / `-- --only turntable`。

## 目录

```text
blender-anime-sister/
├── xiaoling.blend / xiaoling.glb      角色（含骨架、Idle 动画、打包贴图）
├── README.md / CREDITS.md
├── docs/
│   ├── design.md                      角色设计稿（概念/比例/色板/造型清单/IP 边界）
│   ├── TECH.md                        技术文档（几何/材质/骨架/动画/导出/渲染/坑/复用）
│   └── 复刻来源与效果对照.md            来源→参考方向→实现→差异→边界
├── scripts/
│   ├── sis_common.py                  共享 helper（材质/网格/面部投影/骨架/权重/描边/导出）
│   ├── sis_textures.py                7 张程序化贴图生成
│   ├── build_sister.py                建模 + 绑定 + Idle + 舞台 + GLB导出 + 构建断言
│   ├── render_sister.py               四视图/特写/线框/剪影/turntable 渲染
│   ├── make_sheets.py                 contact sheet / 25% 缩略 / 纯黑剪影
│   ├── make_turntable.py              turntable GIF + MP4
│   └── validate_sister.py             GLB JSON + 复导入 + 交付物断言（41 项）
├── textures/                          T_Hair / T_Haori / T_Hakama / T_Obi / T_EyeIris / T_Shadow / T_Backdrop
├── renders/
│   ├── front / three_quarter / side / back .png     1440×1800
│   ├── face_closeup.png               1440×1440
│   ├── wireframe.png / wireframe_face.png           线框/拓扑图
│   ├── contact_sheet.png / contact_sheet_25pct.png
│   ├── silhouette_front.png           纯黑剪影（白底）
│   ├── turntable.gif / turntable.mp4 / turntable/frame_00..23.png
│   └── _silhouette_raw.png            alpha plate（可再生）
└── logs/                              build.log / render.log / validate.log / validation.json / render_times.json / turntable.json
```

## 已知边界与下一步

- **眼是贴片 decal**（按头部表面射线投影，贴合不悬浮）：正面/3-4 极佳；**正侧面只露虹膜窄边**（无眼球体/眼睑）。眨眼 morph 未做（本轮做的是 `Idle` 动画）；如需眨眼可照 `docs/BLINK.md` 加眼睑网格 + 2–4 个 target。
- **头/身为 voxel remesh 拓扑**（quad 为主但无动画级环线）；权重为最近骨 `k=2` 自动权重，无手指骨、无 IK、双马尾/振袖无独立骨或物理。
- **反壳描边使几何翻倍**（+106k tris）；GLB 同时带描边壳，生产使用可按需在 Godot 里禁用 outline 材质或出无描边 LOD。
- 细看有低模棱角（手掌为基本体拼合、草履/巾着为简化体块）；属探针级 → 演示级资产，非量产拓扑级。
- 未在 Godot 4.6 中实机运行（本轮只做 Blender 3.4.1 复导入与 GLB JSON 契约）；下一棒可导入 Godot 验证 `Idle` 播放与材质。
- 渲染为 Blender EEVEE Legacy toon（非引擎实机）；GLB 内为 Principled 近似底色（LinearFactor），toon 分层着色以 `.blend` 为准。

## 授权

全部原创（角色设计、网格、贴图、动画、渲染）；未使用第三方 IP 或付费素材。详见 [`CREDITS.md`](CREDITS.md)。
