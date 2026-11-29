# materials · 第二批 shader / 材质索引（只索引，不复制）

本目录当前**没有** shader 资产文件。下面 7 组是从仓库中盘点出的原创、可复用候选；它们与具体场景、贴图、参数、灯光强耦合，直接复制 `.gdshader` 往往不可运行，所以第二批再按“可复用 + 来源清楚 + 有最小复现场景”逐个抽离。

抽离规则：
- 源项目 README/TECH/CREDITS 必须声明原创或明确许可；非商业参考只用于视觉语言，不复制其代码/贴图；
- 一组 shader 连同必需的 `.gdshaderinc`、贴图、默认 uniform、最小场景一起抽；
- 来源项目内原件保留，不移动、不改 `.import`；
- 复制前在 `MANIFEST.json` 加 id、license、source_project、notes。

| 组 | 路径 | 类型 / 用途 | 耦合与备注 | 状态 |
| --- | --- | --- | --- | --- |
| 池底焦散 | `godot-pool-caustics/shaders/caustics.gdshaderinc`、`pool_floor.gdshader`、`pool_rock.gdshader`、`water_veil.gdshader`、`vignette.gdshader` | 世界坐标 Voronoi F1/F2 焦散光网；池底卵石 + 圆石投影 + 水色衰减；水面微光叠加 | 需要 `caustics.gdshaderinc`、池底贴图、8 个圆石投影 uniform；项目声明全原创 | 候选 |
| 风格化海面 v2 | `godot-stylized-ocean-v2/shaders/water.gdshader`、`terrain.gdshader`、`rock.gdshader`、`sky_dome.gdshader`、`cloud.gdshader`、`foliage.gdshader`、`bird.gdshader` | Gerstner 波 + 深度色阶 + 岸距场泡沫 + 焦散 + 卡通日光 + 涟漪 | 1024² 岸距 SDF / 高度图 / 昼夜参数；项目声明原创，参考视频只作视觉语言 | 候选 |
| 像素海床 / 海面 | `godot-pixel-ocean/shaders/water.gdshader`、`seabed.gdshader`、`sky.gdshader` | 像素色阶海面、透水沙底、像素焦散、天空 | 像素化采样与调色板强耦合；项目声明原创 | 候选 |
| 水面（水面 Shader） | `godot-water-shader/shaders/water_surface.gdshader` | 水深色阶 / 透明沙底 / 焦散 / 双波前白沫 / 湿沙岸线 / 反射高光 | 16px mask、8 邻域 BFS、shore/reflection 贴图；项目声明原创 | 候选 |
| 3D 像素水景 | `godot-3d-pixel-water-fish/shaders/water_surface.gdshader`、`fish.gdshader`、`scene_toon.gdshader` | 深浅色阶 / 透明 / 屏幕折射 / 岸线泡沫 / 焦散 / 碎光 / 涟漪；鱼与场景 toon | t3ssel8r 概念致敬；几何/shader/程序化贴图原创（见项目 CREDITS） | 候选 |
| 2D 像素水体 | `godot-sea-water/assets/shaders/water.gdshader`、`character_water.gdshader` | 2D 像素水面、角色涉水交互 | 贴图/调色板耦合；项目声明原创 | 候选 |
| 法术 VFX | `godot-magic-vfx/shaders/flame_head.gdshader`、`flame_trail.gdshader`、`flame_trail_quad.gdshader`、`ground.gdshader`、`rune.gdshader`、`vignette.gdshader`、`backdrop.gdshader` | 火球头/尾焰/拖尾、地面、法阵、暗角、背景 | 贴图由 `tools/gen_assets.py` 程序化生成；教程只参考方法，未用素材 | 候选 |
| 连锁闪电 | —（`godot-chain-lightning-vfx/` 尚未产出） | 5 步直线→锯齿→分叉→辉光→连锁 | T-20261127-002 状态 queued；等实现后再评估抽离 | 空 |

## 暂不收录

- 与具体项目 UI/场景绑定的单次特效、调试 shader、只对某张贴图有效的后处理；
- 使用外部教程素材/贴图且许可不清的 shader；
- 需要付费插件/引擎版本锁定的效果（先记录，不复制）。

## 第二批验收建议

1. 每个 shader 组带一个 `demo.tscn` + 默认参数 + 1 张目标尺寸截图；
2. Godot 4.6 GL Compatibility 下 `--headless --import` 0 ERROR、最小场景 60 帧截图；
3. 记录依赖贴图/噪声的 sha256 与生成方式；
4. 源项目副本保留，库内只放可独立运行的版本。
