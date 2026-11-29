# 2026-11-26 · 走路朝向标定 + 原创偶像鸡舞（T-20261126-023）

## 背景

T-009/T-013 的 Action Forge 预览只做静态对照；用户看到走路像侧走/倒走。T-023 要“真的移动”定位是模型、动画、导出根旋转，还是移动代码没转身，并追加 6–8 s 原创偶像鸡舞。结论：**动画能播 ≠ 朝向对**；根因是 Mixamo→KayKit 的 clip 自带 180° hips yaw。

## 可复用的具体结论

1. **先量“脚往哪、身体往哪、实际往哪”，不要靠看视频猜。** 三个量：`up × (upperleg.r − upperleg.l)` 的身体朝向；`toes−foot` 的靴子方向；`foot` 相对 rest 的旋转增量（skeleton-local 算完再乘 actor yaw，否则会把 actor yaw 抵掉，得到固定 +Z 的假象）。再用 foot 位置随时间的位移判断倒走/正走。
2. **模型 rest forward 可能是 +Z。** KayKit Rogue 实测 +Z；Godot 相机/`look_at` 用 −Z。控制器用 `atan2(dir.x, dir.z)` 时 +Z 模型才正；用 `look_at` 或 `atan2(-x,-z)` 会整体反 180°。
3. **每个 clip 的 forward 要单独记录。** 同一角色、同一导出器：Quaternius Walk = 0°；Mixamo Michelle Walk = 180°（hips yaw 178°、身体/靴 −Z、root 旋转 identity）。修复层选 **hips**（骨盆枢轴）：旋转 hips 会带动全身与腿摆，root 转会导致中心偏移，mesh 转会掩盖问题，只转上半身会留下“侧走”腿。
4. **`root` rotation identity 不代表方向对。** 本次三个 clip 的 root 都是 identity，问题全在 hips rotation + 源 clip 的朝向约定。
5. **“能播”还要测 8 方向。** `smoke_walkmove.gd` 用 actor yaw = atan2 + 0.65 s/方向：FIXED 1–7°、RAW 173–179°、QUAT 0–2°，位移点积 1.000。这个表比任何肉眼评价有用。
6. **AF 骨架 rest 旋转匹配、位置不匹配。** 原 Rogue 与 AF 导出 41/41 骨旋转差 ≤0.04°，但位置差最大 0.27 m —— AF 把 0.8032× 烘进骨骼 rest。嫁接 idle/其他 clip 时 rotation track 可直拷，`TYPE_POSITION_3D` 要乘 0.8032；否则角色浮空/下沉。
7. **Godot 4.6 加动画要用 library API**：`AnimationPlayer.get_animation_library("").add_animation(name, anim)`；`AnimationPlayer.add_animation()` 不存在。轨道 path 用目标骨架前缀（从目标自己的 clip 第一轨取 `path.get_slice(":",0)`）重写。
8. **Blender 3.4 GLB 导出的两个坑**：① 关键帧从 frame 1 开始会让 glTF 时间从 0.0333 s 开始；设 `scene.frame_start=0`、帧 0..240 才得到干净 0..8.0 s。② `export_nla_strips=False` 只导 active action，但动画名默认 "Animation"；设 `export_nla_strips_merged_animation_name="IdolChickenDance_original"` 才有可读名。
9. **Blender 骨骼局部轴先打印再 K 帧。** 对 KayKit：躯干 X=pitch/Y=yaw/Z=侧倾；上臂 X=抬落/Y=扭/Z=前后；腿 X=摆/Z=外展；小腿 X=屈膝。用 local Euler 逐帧 K，比用 global 轴换算稳；360° 转圈按 90° 分段（每 0.3 s）并逐帧采样，避免四元数最短路径跳变。
10. **循环 seam 用 quaternion 角差测。** 本次 8 s：`SMOKE_DANCE_SEAM 0.0010–0.0164 rad`、scale dev 0；Blender 里 hips yaw 0→360 的 raw 角差是 360°，但四元数等价，不要用数值角差误判。
11. **Godot SubViewport 截图不含 HUD**（`world_3d` only）。要带 HUD 的证据图用 1280 窗口截图；1080p 干净图用 SubViewport。两者都出。
12. **灯光要按模式分组。** 走/舞共用环境时，舞蹈舞台灯会把角色打爆；把 `cam_dir/cam_spot` 与舞台 spot/omni 分组，`_set_dance_stage(on)` 切换能量；影子侧再用 `AMBIENT_SOURCE_COLOR` 常量环境光兜底，比 sky ambient 稳。
13. **视频验收**：walk 12 s @30fps 1280×720、dance 10 s；1280×720 Intel HD 6000 实测 **78.3 FPS**（min 77/max 80，2 角色 + 舞台 + 路径）；walk/dance 各 600 帧 headless 0 ERROR；Blender 骨长 1e-06。

## 产物

`action-forge-test/`：yawfix GLB、原创舞蹈 GLB+Blend+脚本、`walkmove.tscn`、诊断/smoke 工具、标定文档、12 s/10 s MP4+GIF、1280/1920 截图。用户媒体：walk 对照 + 舞蹈 + 数据静帧。
