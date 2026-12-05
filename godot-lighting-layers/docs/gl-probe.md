# GL Compatibility 探针（Intel HD Graphics 6000）

> 2026-12-05 · Godot 4.6 stable · OpenGL API 4.1 INTEL-18.8.16 · GL Compatibility
> 探针工程只在 `/tmp/glprobe/`，未入库；下面命令可复现。结论用于决定十层里 AO/太阳/辉光的实现路径。

## 1. 直射光与阴影

**场景 A**：地面 PlaneMesh + 红球/蓝盒 + `DirectionalLight3D`（rotation -50/-140，energy 2.5，cast shadow）+ `WorldEnvironment`（ProceduralSky，ambient source = COLOR/disabled）。

- 结果：球/地只有平色；阴影不可见；把 ambient 关掉后满屏黑（说明直射光没有贡献）。
- 追加：自写 spatial shader `light() { DIFFUSE_LIGHT += ... }` 的球也没有方向性；加 ambient 后仍是平光。
- 追加：ambient 0.35 时所有面均匀变亮，没有一侧亮一侧暗。
- **结论**：本机 GL Compatibility 的 `DirectionalLight3D`/`OmniLight3D` 对 StandardMaterial 与自写 light() 都不产生可测直射照明。与 `godot-garden/docs/2026-10-29-废墟花园技术方案.md` §7.1、`godot-fairway-nine/README.md` 的记录一致。

## 2. SSAO

- 在 Environment 里设 `ssao_enabled = true`（半径/强度默认），同一场景开关对比：无画面变化，无报错。
- **结论**：GL Compatibility 不支持 SSAO；第 4 层改用顶点烘焙 AO + 接触 AO 贴片。

## 3. 天空 / Glow / ACES / 屏幕纹理

**场景 B**：`Environment.BG_SKY` + `Sky` + 自定义 `shader_type sky`（渐变 + 太阳盘）、emissive 球（unshaded shader `ALBEDO = vec3(4,2,0.6)` 与 StandardMaterial emission）、`TONE_MAPPER_ACES`、`glow_enabled=true`、一个 CanvasLayer ColorRect + `hint_screen_texture` 暗角 shader。

- 结果：
  - 天空 shader 正常（蓝顶/暖地平线、太阳盘 + 光晕）。
  - 自写 unshaded HDR（ALBEDO>1）和 StandardMaterial emission 都触发 Environment glow。
  - ACES 正常出图。
  - CanvasLayer 屏幕纹理暗角正常（四角压暗，3D 内容被采样）。
- **结论**：sky shader / glow / ACES / 屏幕纹理后处理可用；第 2/5/8/10 层直接使用。

## 4. 环境雾

- 第一版 probe 用 `Environment.fog_enabled`，草地远处退淡可见；但世界材质改为自写 unshaded 后，引擎雾不会自动作用到自定义 shader。
- **结论**：统一在 shader 内实现距离雾（第 6 层），避免“部分物体有雾、部分没有”的双重雾。

## 5. 复现命令（探针工程未入库）

```bash
# 在 /tmp/glprobe 建最小 project.godot + probe.tscn/probe.gd：
godot --path /tmp/glprobe --resolution 640x360
# 每次改场景后读取 /tmp/glprobe/probe_shot.png
```

（探针使用 `get_viewport().get_texture().get_image()` 在真实 GPU 窗口里截图；不是 headless/dummy。）

## 6. 对本项目的影响

| 层 | 原计划 | 实际 |
| --- | --- | --- |
| 01 太阳+影子 | DirectionalLight3D + 阴影贴图 | 保留节点/参数；unshaded 自算光 + 贴合地形投影条带 |
| 04 AO | SSAO | 顶点烘焙 + 接触贴片 |
| 08 辉光 | Glow 或 additive fallback | 原生 Environment glow + additive 光晕球 |
| 02 天空 | Environment sky/ambient | sky shader + 自算 hemisphere ambient |
| 05 色调映射 | Environment ACES | Environment ACES/LINEAR |
| 10 调色 | CanvasLayer 后处理 | 屏幕纹理 canvas_item |
