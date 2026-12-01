# 2026-12-01 · 2.5D 贴地交互雾（Godot GL Compatibility）

任务：T-20261201-012（B 站 BV1HJW36aEYT，Unity 原理讲解 → Godot 复刻）。项目：`godot-interactive-ground-fog/`。

## 结论

- 参考视频是 **2.5D 平流雾**：俯视 2D 密度/流速仿真（双纹理乒乓、semi-Lagrangian 反向追溯、风/推力/漩涡 + 基准噪声回弹）→ 3D 视线在贴地薄板内步进（高度带 + Beer–Lambert）。不是屏幕深度雾，也不是粒子雾片。
- 该方案性能可控、适合地面烟尘；结构性缺点是无法做上升烟柱（视频原话）。

## 可复用坑

1. **GL Compatibility 的非 HDR 2D SubViewport 是 RGB10_A2，alpha 仅 2 bit 且带抖动。**
   把透射率 T 存在 alpha 会得到规则网点/棋盘（constant 0.7 读回 0.667；正弦 alpha 读回 0.333/0.667 交替）。
   修复：`SubViewport.use_hdr_2d = true`（RGBA16F）后 0.7 → 0.698，正弦平滑；640×360 的额外开销可忽略。
2. **半分辨率效果 RT 是这类全屏 raymarch 的第一优化**：全分辨率 1280×720/16 步中档 34.5 FPS → 640×360/18 步 46.1 FPS（同负载），全分辨率合成只多一次纹理采样。
3. **乒乓调度**：两个 SubViewport，每帧只让目标 `UPDATE_ONCE`，读取另一张；主合成使用“上一帧已完成”的纹理（1 帧延迟），避免同帧读写。`PackedVector4Array` 可直接传 `vec4[8]`。
4. **半分辨率 raymarch 不要逐像素抖动**：逐像素 jitter 在 2× 放大后变成可见网点；固定半步 + 密度场自身的细节噪声更干净。
5. **无屏幕深度时**：用解析 y 薄板合成，对象级遮挡是近似；运动物体通过局部清雾保持清晰。

## 性能（Intel HD 6000 / 1280×720 / 共享负载 load≈3）

- 默认中档 46.1 FPS / P95 25.2ms / 191 dc / 7860 prims（640×360 fog RT / 18 步 / 60Hz 仿真）。
- 低档 69.4 FPS；仅场景 82.4；高档 29.1（可选，共享负载下 <30，未宣称 30+）。
- 场景：原创低模堆场，无实时阴影，4 盏全向灯 + 1 方向光，约 80–90 个 3D dc。

## 证据

- `godot-interactive-ground-fog/tools/smoke_ground_fog.gd`：111 checks，`GROUND_FOG_SMOKE_OK`。
- `tools/probe_interaction.gd`：读回 256² 仿真纹理，0.220→0.004→0.296；鼠标 0.248→0.009→0.218。
- `tools/probe_sim_pipeline.gd`：首步验证乒乓/数组/回弹（0.501→0.093→0.483）。
- `docs/verification.txt`、`docs/原理拆解.md`、`docs/TECH.md`、11 张截图、10s MP4/GIF。
