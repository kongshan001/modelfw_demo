# Blender × Godot 特效实验室（T-20261213-001）

用 **Blender 3.4.1 headless Python** 生成原创低模特效资产（3 款鲤鱼、6 骨飘带、刀光弧、法阵环），导出 GLB，在 **Godot 4.6 GL Compatibility** 里做成可交互的池塘特效场景：鱼群游动、剑士飘带 + 剑尖拖尾、点击刀光/法阵、7 项参数台，以及「Blender 网格 vs 纯程序化网格」一键对照。

## 效果展示

![池塘全景：鱼群、石灯、月与剑士](docs/shots/01_pond_wide.png)

![鱼群 A/B：Blender 网格 vs 纯程序化 MultiMesh（同机位/冻结时钟）](docs/shots/13_fish_comparison.png)

![刀光/飘带 A/B：Blender 网格 vs 程序化（同一姿态）](docs/shots/14_slash_comparison.png)

![10 秒演示 GIF](docs/fx_lab_10s.gif)

[完整 10 秒 MP4（1280×720 / 30fps / 4.7 MB）](docs/fx_lab_10s.mp4)

更多证据：[鲤鱼近景](docs/shots/02_koi_school.png) · [Blender 飘带](docs/shots/03_ribbon_blender.png) · [刀光](docs/shots/04_slash_arc.png) · [法阵俯视](docs/shots/05_magic_ring.png) · [参数台](docs/shots/06_parameter_panel.png) · [程序化飘带](docs/shots/07_ribbon_procedural.png) · [混合展示](docs/shots/10_combined_showreel.png) · [鱼群 Blender](docs/shots/11_fish_blender.png) / [程序化](docs/shots/12_fish_procedural.png)

## 关键结果

| 项 | 结果 |
| --- | --- |
| 原创 Blender 资产 | 6 个 GLB：3 款鲤鱼（各 746 tris / 3 骨 / 1.667s 游泳）、飘带（38 tris / 6 骨 / 2.5s）、刀光（256 tris）、法阵（736 tris） |
| 导出契约 | apply transforms、Y-up、UV + `COLOR_0`、材质、动画打包；`blender/export_report.json` 含 tri/AABB/skin/anim/复导入 |
| Godot 导入断言 | **61/61**，失败 0（尺寸/朝向/材质/UV/顶点色/骨骼/动画时长） |
| 功能 smoke | **35/35**，失败 0，末行 `FX_LAB_SMOKE_OK` |
| 启动回归 | headless 600 帧 / 真实 GPU 600 帧：**0 SCRIPT ERROR / ERROR** |
| 性能（Intel HD 6000 / 1280×720 / vsync off） | Blender 模式 **68.2 FPS，P95 18.74 ms**；程序化模式 **105.3 FPS，P95 12.78 ms**；DC 136（含 UI/粒子）；详见 [`docs/perf.json`](docs/perf.json) |
| 证据 | 12 张 1280×720 截图 + 2 张标注 A/B；10.0s MP4 + 7.7MB GIF |
| 兼容性 | GL Compatibility；无真实直射光/Glow 依赖，使用 unshaded + 加色贴片 + CPUParticles3D fallback |

## 运行

```bash
cd godot-blender-fx-lab
godot --path . --resolution 1280x720
```

> 建议 1280×720 运行。本机是 Intel HD 6000 / OpenGL 4.1；项目固定 GL Compatibility。

### 操作

| 输入 | 功能 |
| --- | --- |
| 鼠标左键 / `Q` | 刀光（同时挥剑、剑尖拖尾、屏幕轻反馈） |
| 鼠标右键 / `E` | 法阵（脚下魔法环 + 光尘） |
| `B` / 右侧按钮 | 切换「Blender 网格 ↔ 纯程序化网格」 |
| `P` / `1`–`4` | 相机预设：池塘全景 / 鱼群低机位 / 剑士与飘带 / 法阵俯视 |
| `A` | 自动演示开关（默认开） |
| `R` | 重置 7 项参数 |
| `H` | 隐藏/显示 UI |
| 右侧参数台 | 冷暖色调 / 亮度 / 拖尾长度 / UV 速度 / 粒子数量 / 透明度 / 溶解 |

## 文件结构

```text
godot-blender-fx-lab/
├── blender/
│   ├── build_fx_assets.py       # 原创程序化建模 + UV/顶点色/骨骼/动画 + GLB 导出 + 复导入报告
│   ├── fx_lab_assets.blend      # 可继续编辑的源工程
│   └── export_report.json       # tri/AABB/skin/anim/material/复导入事实
├── assets/
│   ├── koi/koi_{kohaku,showa,ogon}.glb
│   └── fx/{ribbon,slash_arc,magic_ring}.glb
├── scenes/main.tscn             # 主场景（脚本构建世界/相机/UI）
├── scenes/demo.tscn             # 10s Movie Maker 时间线
├── scripts/
│   ├── fx_lab.gd                # 主控/相机/输入/参数/自动演示/测试 API
│   ├── arena.gd                 # 池塘、岛、石灯、月/星、气泡/花瓣
│   ├── koi_school.gd            # 12 条 Blender 鱼 + 3 个程序化 MultiMesh + 涟漪槽
│   ├── hero.gd                  # 程序化剑士 + 挥剑 + 剑尖/飘带挂点
│   ├── ribbon_fx.gd             # Blender 飘带 vs 程序化飘带
│   ├── sword_trail.gd           # 相机朝向的剑尖 ribbon trail（运行时 ArrayMesh）
│   ├── fx_spawner.gd            # 刀光/法阵生命周期、粒子、A/B 网格
│   ├── fx_ui.gd                 # 中文参数台/按钮/FPS/DC
│   └── proc_mesh.gd             # 程序化鱼/飘带/刀光/法阵/水面/荷叶/贴图工厂
├── shaders/                     # water / koi / ribbon / slash / ring / sword trail
├── tools/
│   ├── verify_import.gd         # 61 项 GLB 断言
│   ├── smoke_fx_lab.gd          # 35 项功能 smoke
│   ├── probe_fx_lab.gd          # 1280×720 FPS/P95/DC → docs/perf.json
│   ├── capture_shots.gd         # 12 张 1280×720 截图
│   ├── make_comparison.py       # 标注 A/B 拼图
│   ├── build_media.sh           # 10s AVI → MP4/GIF + A/B 图
│   └── verify.sh                # 全量验收
├── docs/
│   ├── Blender-Godot-FX-pipeline.md   # 管线/导出设置/坑/质量-工时-可控性对比
│   ├── TECH.md                  # 工程实现/参数/性能/已知问题
│   ├── 迭代记录.md               # 每轮问题与修复
│   ├── perf.json                # 性能原始数据
│   ├── fx_lab_10s.mp4 / .gif
│   └── shots/                   # 14 张证据图
└── CREDITS.md
```

## 管线一句话

| 层 | 职责 |
| --- | --- |
| Blender | 形状、UV、顶点色、3/6 骨蒙皮、游泳/飘带动画、GLB |
| Godot 导入 | `MeshInstance3D` + `Skeleton3D` + `AnimationPlayer`；动画设线性循环 |
| Godot 特效 | unshaded/加色 shader：UV 滚动、渐变、溶解、边缘光、加色；CPUParticles3D；相机/闪屏反馈 |
| A/B | 同参数鱼路线；Blender 骨骼鱼（12 dc）vs 程序化 MultiMesh 鱼（3 dc）；飘带/刀光/法阵同步切换 |

完整说明（含 GLB 导出参数、骨骼局部轴、顶点色线性、导入断言、GL fallback、性能）：[`docs/Blender-Godot-FX-pipeline.md`](docs/Blender-Godot-FX-pipeline.md)。

## 验收

```bash
cd godot-blender-fx-lab
/Applications/Blender.app/Contents/MacOS/Blender -b -P blender/build_fx_assets.py
godot --headless --path . --editor --quit
godot --headless --path . -s tools/verify_import.gd     # FX_LAB_VERIFY_OK checks=61 failures=0
godot --headless --path . -s tools/smoke_fx_lab.gd      # FX_LAB_SMOKE_OK checks=35 failures=0
godot --path . --resolution 1280x720 -s tools/probe_fx_lab.gd
bash tools/verify.sh                                    # 期望 FX_LAB_VERIFY_OK
```

## 已知限制

- 本机 GL Compatibility 的灯光节点对标准材质不生效（GT-R13/既有提灯管线结论）；全部观感用 unshaded + 加色贴片/粒子，不使用真实 Bloom/SSAO。
- 鱼群 12 条 + Blender 骨骼在 30 FPS 门槛内；同屏 50+ 条应走程序化 MultiMesh。
- 本任务角色是 game-engineer，截图/性能为自测证据；外放前仍需独立 QA/美术复评。
- 更详细的坑与限制见 TECH §7 与管线文档 §7。

## 许可

- 网格/顶点色/UV/骨骼/动画/着色器/UI/截图/视频：本项目原创（T-20261213-001）。
- Blender 3.4.1（GPL）、Godot 4.6（MIT）、ffmpeg（LGPL/GPL 按构建）、Pillow（MIT）仅作工具；系统字体运行时回退，不随项目分发。
- 未使用任何第三方模型/贴图/字体文件/付费插件。详见 [`CREDITS.md`](CREDITS.md)。
