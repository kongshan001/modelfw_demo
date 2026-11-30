# GT-S02 · Action Forge + MediaPipe 动捕 / 重定向动画管线

- 领域：systems · 动画 / 重定向 / 动捕
- 工具/版本：Action Forge Beta `20261125.274ae9a7`（网页）、MediaPipe 0.10.9（PoseLandmarker Heavy + HandLandmarker）、Blender 3.4.1、Godot 4.6
- 来源任务：T-20261126-009（Action Forge 实测）→ T-20261126-013（深度复测）→ T-20261126-023（走路朝向修复）；T-20261127-004（动捕替代）→ T-20261127-012（穿模修复）
- 状态：**已验证；质量是原型/previs 级**（不是生产级主角动画）
- 适用：已有 Mixamo/UE/Reallusion clip，想套到自有骨架并快速出 GLB；或只有一段单人物视频，需要“视频→动作→GLB→Godot”的预演。
- 不适用：生产级主角动作、精细手指/面部、脚锁定/大根运动、多人/遮挡/镜头切换、商业项目直接使用受限模型。

## 1. 问题

动画来源常见三选一：Mixamo（库大但账号/上传限制）、Action Forge（免账号/本地/可编辑，但自动映射在 chibi 骨架上差）、自制动捕（Pose_AI 插件不可得，准确模式依赖受限模型）。需要把“工具能做什么/不能做什么”量化，并给出一条可复现的替代管线。

## 2. 方案 / 公式 / 参数

### 2.1 Action Forge：实测结论

- 网页 Beta、免登录、文件在浏览器本地读取（官方 privacy/help；未独立抓包）；导入 FBX/GLB；自动/手动重定向；In place 导出 GLB/FBX；骨架可选 Default/UE5/UE4/Reallusion/Mixamo。
- 本次把 **KayKit Rogue**（41 骨）当目标、**Michelle_Walk**（Mixamo 65 骨，1.033s）当源：自动映射 **17 骨**，识别为 UE4 Mannequin；导出 41 骨/12 mesh/5901 verts；Godot 4.6 可播放；Blender 骨长偏差 **1e-06**。
- 质量：Rogue 是 chibi（腿短/头大），源 Michelle 正常比例；自动映射未做 rest pose/步幅缩放 → **明显屈膝、前倾、步幅变小**；髋部 Y 起伏源世界约 **7.7cm** → 目标约 **1.9–2.0cm**。可播，但不能直接替代 Mixamo。
- in-place：root XZ 0.0000m（勾选）vs **0.0197m**（不勾）；源片本身几乎无位移，不足以证明大位移 in-place 质量。
- **Speed 滑杆只影响预览**：设 1.50× 导出仍 1.0333s；变速要在引擎/Blender 后处理。
- **仅动画 GLB 在 Godot 有坑**：41 骨节点没有 Skeleton3D，Godot 把 `upperarm.l` 清洗成 `upperarm_l`（36 个带点骨骼），动画路径也变；不能直接绑到 Rogue 的 Skeleton3D。用“角色+骨架+动画”GLB，或自行重映射。
- 库审计（T-013）：UI 显示 `LIBRARY · 85`，manifest **89**（85 身体 + 3 零时长手指 pose + 1 FPS 测试）；**“250+”不成立**（站点外 Quaternius 包不算内置库）。分类：interaction 28、locomotion 23、combat 19、aim 6、Reactions 5、gestures 2、未分类 5、fps 1；loops=true 58；带 root motion 27。
- 分层：base Walk Loop + layer Idle Talking Loop，mask 到 Head/Neck1/Spine3/2/1/Clavicle L/R/Upperarm L/R/Lowerarm L/R/Hand L/R；weight 100% 时上半身旋转差 **0.40–1.26 rad**，腿部 ≤0.0008 rad；weight 0% 与 base ≤0.001 rad。限制：layer 被裁到 base 长度（2.93s 的 Idle Talking 在 1.33s 的 Walk 里只保留 0.45 cycle）；拖 strip 到另一 layer 会把 mask 重置 Full body；composite 的 root-motion 不烘焙；未保存 strip/layer 重载会丢。
- 内置 Walk Loop → Rogue：41 骨/12 mesh/5901 verts，1.3333s，root-motion 仅 **0.337m**（库标称 1.30m 的 26%），脚底 +3.03cm，支撑滑 **0.417m**；自动映射仍 17 骨级，chibi 步态部分相位低/屈膝。
- **走路方向 bug**：不是模型/预览/导出根旋转，而是 Michelle clip 的 **180° hips yaw**（实测 **178°**）；`scripts/glb_yaw_fix.py` 烘焙后 8 方向 body 1.2–6.4°、boot 0.5–9.5°，位移点积 1.000；原创偶像鸡舞 8.000s/30fps、41 骨/12 mesh、seam 0.0010 rad；720p 78.3 FPS。
- 许可：代码 © CGstuff 闭源；内置库动画 CC0（Quaternius）；导出的用户作品归用户/受素材条款；Mixamo 样例沿用仓库条款，公开/再分发前确认。

### 2.2 MediaPipe 动捕替代（Pose_AI 不可得）

- Pose_AI 插件本体：无公开下载/仓库；演示 Blender 3.3.2；准确模式 `RGBMocap_CN` 依赖 ExMR/SAM2/SMPL-X/MANO，约 11GB 显存，模型需注册；macOS 仅 Apple Silicon，Intel Mac 被 installer 拒绝。**本机无法安装/运行**，不伪造插件结果。
- 替代：与 Pose_AI fast-mode 同款的 **MediaPipe PoseLandmarker Heavy + HandLandmarker**；输入上游示例 148 帧/4.93s，裁 680×1200→340×600。
- 速度（Intel HD 6000 / CPU XNNPACK）：148/148 帧检测；推理 **0.104 s/帧**（9.6fps），p95 0.121s，总计 17.3s；初始化 0.78s；单图 0.166s（warm）；手部 0.079s，15 抽样帧 10 双手/5 单手/0 无手。
- 管线：

```text
视频 → ffmpeg 裁切/抽帧 → MediaPipe pose.json（33 world landmarks/帧）
→ build_motion.py（canonical + 3 帧平滑 + 最低脚接地）
→ 18 骨 Mixamo 命名源骨架 → animation-retarget-kit（显式 18 骨 map）
→ KayKit Rogue（41 骨/12 mesh/26 轨/4.9333s）
→ simplify_action.py（逐通道 RDP ε=0.002）→ GLB
→ Godot 4.6 / Blender 3.4.1 验证
```

- 结果：root XZ 漂移 **1.7mm**；脚底 **-0.84cm**（轻微穿地）；支撑滑 **0.17–0.24m**（不同采样）；髋起伏 **4.8–5.0cm**；骨长偏差 ~1e-7；scale 偏差 0；关键帧 **60,680 → 5,346（-91.19%）**，最大通道误差 0.002，时长不变；GLB 644→413KB；`MOCAP_SMOKE_OK`。
- 穿模修复（T-012）：手/前臂/护腕 vs 躯干/头/披风最大深度 **253.3/291.7mm → 11.8/11.8mm**（全 148 帧；≤12mm 阈值，角色自带 Walking_A 参考 30mm）；脚 mesh 最低 **-174.4mm → +1.0mm**（0 帧穿地）；支撑滑 **0.2315 → 0.1696m**（HUD 0.213）；髋 5.01→6.35cm；clean GLB 321KB/7 mesh/41 骨/4.9333s/24 轨。
- 关键坑：MediaPipe world landmarks 以髋为中心，原始 hip 几乎不动 → 必须用“最低脚接地”重建 root bounce（5cm）；头骨瞄准鼻子会让头前倾 ~60° → 瞄准 ears+up；glTF 默认逐帧采样会把精简 action 重新采样，需 `export_force_sampling=False` + `export_optimize_animation_size=True`，但通道 key 数不一致仍会烘焙；validator 默认 24fps 会把 4.93s 显示成 [0,118]，以 30fps inspect/Godot 4.9333s 为准。

### 2.3 选型建议

| 场景 | 推荐 | 说明 |
| --- | --- | --- |
| 已有 Mixamo 动画、角色比例接近 | Mixamo / Godot `RetargetModifier3D` | 库大/自动绑定成熟；注意账号/上传 |
| 免账号、本地、可编辑、短 clip | Action Forge | 自动映射 17 骨；chibi 需手工修；仅动画 GLB 有骨名坑 |
| 只有单人物视频、可接受手工重定向 | MediaPipe fast-mode + animation-retarget-kit | CPU 0.1s/帧；脚滑/穿模需修；previs 级 |
| 生产级主角/手指/大根运动 | Mixamo/商业动捕/手工 K | 本条不承诺 |

## 3. 参考实现

| 文件 | 作用 |
| --- | --- |
| [`action-forge-test/docs/action-forge-test.md`](../../../action-forge-test/docs/action-forge-test.md) | T-009/T-013 实测、库审计、分层、重定向、导出/坑 |
| [`action-forge-test/scripts/glb_inspect.py`](../../../action-forge-test/scripts/glb_inspect.py) | GLB 结构/时长/root 位移 |
| [`action-forge-test/scripts/glb_yaw_fix.py`](../../../action-forge-test/scripts/glb_yaw_fix.py) | 180° hips yaw 烘焙修复 |
| [`action-forge-test/scripts/af_library_audit.py`](../../../action-forge-test/scripts/af_library_audit.py) | 85/89 库审计 |
| [`blender-mocap-plugin-test/docs/blender-mocap-plugin-test.md`](../../../blender-mocap-plugin-test/docs/blender-mocap-plugin-test.md) | Pose_AI 阻塞、MediaPipe 替代、数据/坑/许可 |
| [`blender-mocap-plugin-test/docs/PLUGIN_AVAILABILITY.md`](../../../blender-mocap-plugin-test/docs/PLUGIN_AVAILABILITY.md) | 插件可得性证据 |
| [`blender-mocap-plugin-test/scripts/build_motion.py`](../../../blender-mocap-plugin-test/scripts/build_motion.py) / [`simplify_action.py`](../../../blender-mocap-plugin-test/scripts/simplify_action.py) / [`fix_clipping.py`](../../../blender-mocap-plugin-test/scripts/fix_clipping.py) | 接地/精简/穿模修复 |
| [`animation-retarget-kit/tools/blender_retarget.py`](../../../animation-retarget-kit/tools/blender_retarget.py) | 显式骨骼映射/重定向 |
| [`docs/MIXAMO_RETARGET.md`](../../../docs/MIXAMO_RETARGET.md) | Mixamo/`RetargetModifier3D` 基线 |
| [`action-forge-test/docs/WALK_FORWARD_CALIBRATION.md`](../../../action-forge-test/docs/WALK_FORWARD_CALIBRATION.md) | 8 方向走路标定 |

## 4. 性能与证据【事实】

| 项 | 结果 | 来源 |
| --- | --- | --- |
| Action Forge 库里数 | UI 85 / manifest 89（非 250+） | T-20261126-013 |
| 自动映射 | Rogue 17 骨；识别 UE4 Mannequin | T-20261126-009 |
| 走路 yaw | Michelle clip 178°（不是模型/导出根） | T-20261126-023 |
| Action Forge 预览 | 1280×720 **52.4 FPS**（min 17 启动瞬时） | T-20261126-009 |
| MediaPipe 检测 | **148/148** 帧；0.104s/帧；p95 0.121s | T-20261127-004 |
| 关键帧精简 | 60,680 → 5,346（**-91.19%**）；GLB 644→413KB | 同上 |
| 穿模修复 | 253.3/291.7mm → **11.8/11.8mm**；脚 -174.4→**+1.0mm**；滑 0.2315→**0.1696m** | T-20261127-012 |
| 最终 GLB | 321KB / 7 mesh / 41 骨 / 4.9333s / 24 轨 | 同上 |

- smoke：`SMOKE_OK`（Action Forge 预览）、`MOCAP_SMOKE_OK`（动捕）；headless 600 帧 0 SCRIPT/engine ERROR。
- 质量是“可辨认的走路/可播放”，不是生产级；屈膝/前倾/脚滑仍在（无 foot IK）。

## 5. 坑 / 限制

1. **Action Forge 自动映射在 chibi 上差**：17 骨、屈膝/前倾/步幅小；需手工修映射/rest/缩放或换比例接近的目标。
2. **Speed 不烘焙**：预览滑杆不等于导出时长。
3. **仅动画 GLB 的骨名坑**：Godot 清洗 `.`→`_` 且无 Skeleton3D；导角色 GLB。
4. **分层限制**：layer 被裁到 base 长度；拖 strip 重置 mask；composite root-motion 不烘焙；未保存会丢。
5. **MediaPipe 髋不动**：必须重建 root bounce；否则滑步无起伏。
6. **头骨瞄准**：瞄鼻子会让头前倾 ~60°；瞄 ears+up。
7. **glTF 逐帧采样**：精简 action 会被重新采样；需关 force sampling/开 optimize，但仍可能烘焙。
8. **validator 24fps**：显示帧数会与 30fps 源不同；以 Godot 时长/30fps inspect 为准。
9. **脚滑/穿地**：走步机原地输入必然滑；没有 foot IK；修复后仍有 0.17m 级滑移。
10. **许可**：Action Forge 代码闭源；库动画 CC0；Mixamo 样例不可再分发；Pose_AI 许可未公开；ExMR/GVHMR 非商用；SMPL-X/MANO 受限；MediaPipe Apache-2.0。
11. **不要把 fast-mode 当生产级**：适合 previs/blocking/短视频；主角动作需人工 K/商业动捕。

## 6. 复用 checklist

- [ ] 先明确目标：已有 clip 重定向 / 视频动捕 / 生产级？按 §2.3 选型。
- [ ] Action Forge：先审库（85/89）、再试 17 骨映射；chibi 必须人工修/验收；导角色 GLB。
- [ ] 检查 Speed/In place 是否真的写进导出；用 glb_inspect 看时长/root。
- [ ] 走路朝向用 8 方向定量表；不要靠看视频。
- [ ] MediaPipe：148/148 覆盖 + 最低脚接地 + 头骨 ears+up；RDP 精简后检查误差。
- [ ] 穿模/脚滑用射线/骨净距/逐帧表量化；修复后仍要报剩余滑移。
- [ ] 导出 GLB 后 Godot/Blender 双验；骨长/scale/时长/轨数。
- [ ] 许可矩阵写进 `CREDITS.md`；Mixamo/受限模型不公开再分发。
- [ ] 质量结论写“previs/原型”，不冒充生产级。

## 7. 许可 / 来源

- 调查报告/脚本/重定向/修复：本项目原创；参考视频只研究流程/抽象，未复制视频/插件/软件素材。
- KayKit Rogue：CC0-1.0；Fox 如使用需 CC-BY 署名；Mixamo 样例沿用仓库条款，公开/再分发前确认。
- Action Forge：代码 © CGstuff，闭源 Beta；内置库动画 CC0（Quaternius）；导出受素材条款。
- MediaPipe：Apache-2.0；模型文件随 MediaPipe 分发，保留 notices。
- Pose_AI：许可未公开、本体不可得；ExMR/GVHMR 教育/研究/非营利；SMPL-X/MANO 注册模型，不可随插件分发；商业需单独授权。
- 复用管线/参数时，在目标项目 `CREDITS.md` 注明 `game-tech/GT-S02` 与 T-20261126-013 / T-20261127-012。
