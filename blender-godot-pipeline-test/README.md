# Blender → Godot 零成本 3D 资产管线小样（T-20261210-001）

用 **Blender 3.4.1 headless Python** 程序化生成一个原创低模 **木提灯**，导出 GLB（apply transforms / Y-up / 内嵌贴图），在 **Godot 4.6** 中验证：单位、原点、朝向、材质、贴图、碰撞、LOD，以及“未 apply 变换”的常见错误对照。配套拆解文档：[`../docs/asset-pipeline/blender-godot-zero-cost.md`](../docs/asset-pipeline/blender-godot-zero-cost.md)。

## 效果展示

![Blender 3.4.1 预览](blender/preview_lantern.png)

![Godot 4.6 · Forward Mobile 灯光/阴影（本机 GL 不响应灯光）](docs/shots/04_overview_mobile_lighting.png)

![Godot 4.6 · GL Compatibility 导入 + 自动校验 HUD](docs/shots/01_overview_gl.png)

![转台 GIF（Forward Mobile，96 帧 / 4 s）](docs/lantern_orbit.gif)

[完整转台 MP4（1280×720，4.0 s）](docs/lantern_orbit.mp4)

更多证据：[碰撞对照（GL）](docs/shots/03_collision_debug_gl.png)、[正确资产近景（GL）](docs/shots/02_correct_closeup_gl.png)、[Mobile 近景/阴影](docs/shots/05_closeup_mobile_lighting.png)。

## 关键结果

| 项 | 结果 |
|---|---|
| 资产 | WoodLantern（原创）：**342 tris** LOD0 / 118 tris LOD1（Decimate 0.35，-65%） |
| 尺寸/原点 | 0.36 × **1.052** × 0.36 m；原点在底部中心（`min.y=0.0000`） |
| 导出 | GLB 25.9 KB（含 64×64 内嵌调色板贴图）；节点 TRS = 单位矩阵；Y-up |
| Godot 导入 | 342 tris；1 材质；64×64 albedo；AABB 与 Blender 侧 JSON 一致（1.0520 vs 1.0520） |
| 碰撞 | 运行时 trimesh 射线命中 y=1.052 m；朴素 BoxShape 在错误资产上 MISS |
| 错误对照 | 未 apply 变换：AABB 0.862×1.747×0.973 m，Δ中心 0.620 m，沉入地面 4 cm |
| 断言 | headless **23/23**；场景内 **11/11**；`check_3d_scene.gd` **0 problems**（current camera / 2 lights / ambient）；截图 1280×720；0 console ERROR |
| 渲染器 | 本机 GL Compatibility 无灯光（3 次开关 MD5 相同）；灯光/阴影用 **Forward Mobile** 验证 |

## 文件结构

```text
blender-godot-pipeline-test/
├── blender/
│   ├── build_lantern.py          # 原创程序化建模 + 4 个 GLB + 预览渲染 + 导出报告
│   ├── export_report.json        # GLB 解析事实（tris/AABB/节点 TRS/材质/贴图）
│   ├── lantern_build.blend       # 可继续编辑的工程
│   ├── lantern_palette.png       # 64×64 调色板源图
│   └── preview_lantern.png       # Blender 3.4.1 EEVEE Legacy 预览
├── assets/props/lantern/
│   ├── lantern_correct.glb       # 正确导出（Y-up、apply transforms、贴图内嵌）
│   ├── lantern_lod1.glb          # Decimate 0.35 的 LOD1
│   ├── lantern_wrong.glb         # 故意未 apply scale/rot/loc
│   ├── lantern_zup.glb           # 故意 export_yup=False
│   └── *.png / *.import          # Godot 抽取的内嵌贴图与导入设置
├── scenes/main.tscn              # 校验场景（灯光/地面/尺度参照/调试盒）
├── scripts/main.gd               # AABB/材质/碰撞断言 + HUD
├── tools/
│   ├── verify_import.gd          # headless 23 项导入断言
│   ├── capture_shots.gd          # GL 1280×720 截图
│   ├── capture_mobile.gd         # Mobile 灯光截图 + 96 帧转台
│   ├── diag_gl_lighting.gd       # 复现“本机 GL 灯光失效”
│   └── build_media.sh            # 一键重建导入/断言/截图/GIF/MP4
├── docs/shots/                   # 5 张 1280×720 证据图
├── docs/lantern_orbit.gif|mp4    # 4 s 转台（Mobile 渲染）
└── CREDITS.md
```

## 复现

```bash
# 1) 原创资产 + GLB（Blender 3.4.1）
/Applications/Blender.app/Contents/MacOS/Blender -b -P blender/build_lantern.py

# 2) Godot 导入 + 断言 + 截图 + GIF/MP4
bash tools/build_media.sh

# 3) 打开场景
godot --path blender-godot-pipeline-test
```

单独验证：

```bash
godot --headless --path . -s tools/verify_import.gd      # 期望 PIPELINE_VERIFY_OK checks=23 failures=0
godot --path . -s tools/diag_gl_lighting.gd              # 本机 GL 灯光失效复现
```

## 渲染器说明（重要）

- 本机（Intel Mac / Intel HD 6000）Godot 4.6 **GL Compatibility 下所有灯光节点不产生像素差异**（DirectionalLight、环境光、Omni 全试过；插入红盒子能改变画面，证明渲染在更新）。因此：
  - `01–03` 截图是 **GL Compatibility**：用于验证导入、材质、贴图、单位、原点、碰撞；
  - `04–05` 与转台 GIF/MP4 是 **Forward Mobile (Vulkan)**：用于验证太阳光与阴影（阴影清晰、材质受光正常）。
- 这与仓库 `game-tech` GT-R13 的“本机 GL 直射光异常，Mobile 才拿到真实方向光”一致；换机器/目标平台必须复测。
- 复现命令与证据：`tools/diag_gl_lighting.gd`（输出 `/tmp/diag_gl_*.png`，灯光开关图 MD5 相同）。

## 关键坑（详见拆解文档 §4/§6）

1. 导出前 **apply transforms**；否则节点 TRS 烘进 GLB，碰撞/包围盒/落地全错。
2. 保持 **Y-up**；`export_yup=False` 会躺倒。
3. **调色板贴图 + mipmap** 会串色 → 材质 Filter=Nearest（或 padding）。
4. Blender 生成图写 PNG 有 **sRGB 二次转换** → 直接写 sRGB 字节并逐色块采样校验。
5. Godot 4.6 会把 GLB 内嵌贴图**抽成外部 PNG**（`embedded_image_handling=1`）；碰撞生成默认关闭（`generate/physics` 在 Advanced Import Settings）。
6. 本机 GL 灯光失效；灯光/阴影验收按渲染器分开写。

## 许可

- 资产/代码：本项目原创（project-owned），任务 T-20261210-001。
- Blender 3.4.1（GPL）、Godot 4.6（MIT）；未使用第三方模型/贴图；文章仅作转述研究，不复制原文/图片。详见 [`CREDITS.md`](CREDITS.md)。
