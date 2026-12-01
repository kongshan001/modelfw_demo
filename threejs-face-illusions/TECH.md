# TECH — 谁在看着你？· 空心脸 × 蒙娜丽莎效应

> 任务：T-20261201-013 · 2026-12-01 · three.js **r180**（本地 vendor，MIT）· 无构建、无 CDN、无第三方运行时依赖
> 参考：B 站 **BV14j1QzpEF9**（19 s 科普短片，仅机制研究；参考帧只在 `/tmp`，不入库）

## 1. 为什么是 Three.js（默认 Godot 的例外）

仓库默认「复刻 / 游戏 Demo 用 Godot 4.6 + GL Compatibility」。本项目明确使用 Three.js，理由：

1. **交付形态是交互式 Web 科普讲解**，不是游戏关卡：用户要能直接打开链接、在手机上拖动实验、分享给朋友；单页静态站点是最低成本的分发方式。
2. **内容全部由渲染/UI 驱动**：凹面几何、光照、线框/剖切揭示、固定/追踪瞳孔和 5° 误差计，不需要物理、场景流、导航或 Godot 资源管线。
3. **参考本身是科普/错觉演示**，没有需要移植到 Godot 的玩法规则；Godot 侧也没有对应的既有方案可复用。
4. 仓库已有 three.js r180 本地 vendor 与真实 GPU 验收模式（`GT-S03` / `GT-R14`）；直接复用，避免 CDN、避免重复造轮子。

如果后续需要把它做成游戏内关卡/展馆互动，应按默认路线迁到 Godot 4.6 GL Compatibility，并把面具/肖像作为原创 GLB/贴图资产重新导入（当前资产是运行时程序化生成，不直接复用为 GLB）。

## 2. 复用与新做（tech_refs / asset_ids）

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | `GT-S03`（three.js r180 本地 vendor、净室程序化资产、无 CDN/无外部请求、本地 http.server + Playwright 验收）；`GT-R14`（three.js WebGL2 真实 GPU 性能/截图口径）；`GT-T01`（任务→README 媒体→QA 门禁流程） |
| `asset_ids` | **无**。没有引入 `game-assets/` 资产；面具、脸谱、肖像、框架、展台、贴图全部运行时程序化生成。 |
| 直接复用 | `threejs-water-clouds/vendor/three.module.js`、`three.core.js`、`LICENSE-three.txt`（r180，MIT），复制到本项目 `vendor/`；无 addons。 |
| 复用模式 | 静态服务器 + headful Chromium/Playwright + 真实 GPU + console/外部请求检查 + 1280×720 截图 + MP4/GIF（来自 `threejs-marble-race`/`threejs-water-clouds` 的验收思路，重写为本项目 `tools/verify.cjs`）。 |
| 新做 | 凹面脸壳参数化几何、程序化脸谱、感知/实际朝向的教学提示、36×36 稀疏线框、剖切、固定/追踪瞳孔与视线夹角、误差计、双场景 UI、移动端布局、验收/媒体脚本。 |

## 3. 原理 → 实现映射

| 原理 | 实现 |
| --- | --- |
| 凹面脸壳被读成凸脸 | `maskPoint(u,v,sign,depth)`：同一张浮雕按 `sign=±1` 翻转 Z；`sign=-1` 为凹面（默认），`+1` 为凸面对照。96×96 网格，约 **20,460** tris。 |
| 五官先验 | 1024² Canvas 脸谱：玉青底、奶油吻部、竖瞳、眉骨、鼻孔、牙、头顶小角、鳞片纹理；用 UV 贴到凹/凸同一张脸上。 |
| 平滑明暗 | `MeshStandardMaterial`（roughness 0.82 / metalness 0.04，DoubleSide）；主光 + 补光 + 轮廓光 + 半球光；无阴影贴图（保证开销与稳定性）。 |
| 反向运动视差 | 相机环绕（拖动/滚轮/双指/自动环视），凹面在视角变化下产生与凸脸相反的视差；状态提示随视角/光照/揭示模式更新。 |
| 揭示真实几何 | 正常 → 贴图；线框 → 36×36 稀疏 `MeshNormalMaterial(wireframe)`；法线 → `MeshNormalMaterial`；剖切 → `THREE.Plane` + `renderer.localClippingEnabled`。 |
| 光照反转破坏错觉 | 光源方位/高度/强度滑杆；高度 <6° 时状态判为「光源在下方」。 |
| 固定瞳孔的蒙娜丽莎效应 | 1.6×2.0 透明纸偶 + 1024×1280 Canvas 角色；瞳孔是独立 3D 圆片，固定模式位置只受「眼球朝向」滑杆影响。 |
| 真实追踪 | 在角色局部空间把相机位置投影到眼球方向，`offset = normalize(dir.xy) × min(EYE_R·sinθ, MAX_PUPIL)`；瞳孔随观察者移动。 |
| 5° 阈值 | `error = |wrap(pan − yaw − eyeAim)|`（固定模式）；`≤5°` 成立、`>5°` 失效；误差计 0–15° 映射，5° 刻度高亮。 |
| 双眼/运动线索 | 拖动/滚轮/自动巡视改变观察者偏角；纸偶侧视会自然暴露平面；UI 说明何时失效。 |

## 4. 文件结构

```text
threejs-face-illusions/
├── index.html               # 双场景 UI、中文讲解、控件、无障碍标注
├── styles.css               # 深色展馆风格；响应式；无外部字体
├── src/main.js              # 渲染器/循环/场景切换/指针交互/读数/测试钩子
├── src/mask.js              # 场景 A：凹面曲面、脸谱、灯光、揭示、状态
├── src/portrait.js          # 场景 B：Canvas 肖像、瞳孔、视线、5° 误差
├── vendor/                  # three.js r180（MIT，本地，无 CDN）
├── tools/verify.cjs         # Playwright 验收 + 截图 + MP4/GIF
├── verify.sh                # 一键起服务器并验收
├── shots/                   # 9 张 1280×720 + 2 张移动端 + verify-report.json
├── media/                   # 10.3s MP4 + 10.33s GIF
├── docs/原理拆解.md          # 时间码证据、成立/失效条件、交互设计
├── docs/迭代记录.md
├── TECH.md / README.md / CREDITS.md
```

## 5. 关键参数

| 参数 | 值 |
| --- | --- |
| 面具网格 | 96×96（18,432 quads → 20,460 tris）+ 厚度环 320 tris |
| 面具尺度 | 宽约 1.96、高约 2.36；凹深 0.45–1.5×（默认 1.0×） |
| 相机 A | FOV 34°，az ±70°，el 2–62°，radius 3.6–8.5（默认 5.6）；按舞台宽高比 1.0/1.1/1.3/1.52 拉远 |
| 光照 A | 主光方位 −160…160°、高度 −40…85°、强度 0–3.6（默认 32°/52°/2.3）；补光 0.55；轮廓光 0.58；半球光 0.46 |
| 材质 A | roughness 0.82 / metalness 0.04 / DoubleSide / 贴图 1024² |
| 揭示 A | normal / wire(36×36) / normals / clip（Plane x=0.04） |
| 肖像 | 纸偶 1.6×2.0，1024×1280 透明 Canvas；画框 2.44×3.02；相机 FOV 38°，distance 4.2–6.6（默认 5.0） |
| 眼睛 | 眼中心 x=±0.1594、y=0.21875；EYE_R=0.055；MAX_PUPIL=0.036；虹膜 0.046、瞳孔 0.032 |
| 角度 B | yaw ±30°、pan ±30°（自动巡视为 ±16° 叠加）、eyeAim ±12° |
| 阈值 B | 5°（经验值）；固定模式误差 = `|pan − yaw − eyeAim|` |
| 渲染 | WebGLRenderer，antialias，DPR ≤1.5，ACESFilmic，exposure 1.06，无阴影、无后处理 |

## 6. 性能（真实 GPU）【事实】

采样口径：**Chromium headful / ANGLE OpenGL 4.1 / Intel HD Graphics 6000 / 1280×720 页面 / DPR 1 / 3D canvas 834×608 / vsync 开 / 3 次采样取中位 / 在截图和多上下文之前测量**。原始数据见 `shots/verify-report.json`。

| 场景 | 平均 FPS（3 次） | P50 | P95 | Draw calls | 三角面 |
| --- | --- | ---: | ---: | ---: | ---: |
| A 空心脸（默认） | 59.8 / **60** / 60（中位 60） | 16.6 ms | **18.6 ms**（18.8/18.4/18.6） | 10 | 20,460 |
| B 蒙娜丽莎（默认） | 58.9 / **60** / 59.5（中位 60） | 16.7 ms | **18.7 ms**（19.4/18.7/18.4） | 21 | 280 |

- 测试机 loadavg 约 **7.0–10.3**（另有其他任务）；仍达到 60 FPS 中位与 P95 < 20 ms。
- 优化措施：面具从 112² 降到 96²；舞台 HUD 去掉 `backdrop-filter`；无阴影/无后处理；无外部纹理/字体；线框模式使用 36² 稀疏网格；DPR 上限 1.5。
- 过程记录：早期在「几十次截图 + 多页面」之后测到 40–53 FPS / P95 33.5–53 ms，属测量污染 + 系统负载；改为截图前 fresh 测量并 3 次取中位后，得到上表。不以污染样本作为放行依据。
- 移动端只做 **390×844 布局 + 触控回归**（无横向溢出、可点线框、可切场景），未做真机 FPS 测量。

## 7. 验收与复现

```bash
cd threejs-face-illusions
./verify.sh
# 默认真实 GPU headful；无显示环境可 HEADLESS=1 ./verify.sh（会记录 SwiftShader，性能结论不适用）
```

- 一键脚本起 `python3 -m http.server` → Playwright → 9 张 1280×720 截图 + 2 张移动端 + 10.3 s MP4 + 10.33 s GIF + `shots/verify-report.json`。
- 最近一次：**全部 PASS（0 failures）**；console error / warning / pageerror **0 / 0 / 0**；外部请求 0；失败请求 0；截图尺寸全部 1280×720。
- 功能覆盖：拖拽旋转、滚轮缩放、凹深滑杆、凹/凸切换、线框/法线/剖切、光照反转、自动环视、一键重置、场景切换、固定/追踪瞳孔、5° 误差计、快捷键 A/B/R、移动端触摸线框、移动端切场景。
- 测试钩子：`window.__demo = { ready, frames, setScene, setParam, getState, reset, renderer, mask, portrait }`；`mask.debug` 暴露面/线框/rim，`portrait.debug` 暴露纸偶、瞳孔、视线箭头。

## 8. 许可与原创边界

- **three.js r180**：MIT；`vendor/three.module.js`、`three.core.js`、`LICENSE-three.txt` 从仓库既有 `threejs-water-clouds/vendor/` 复制，无 CDN/网络请求。
- **代码/几何/贴图/角色/UI/文案**：本项目原创；无第三方模型、贴图、字体、音频；Canvas 贴图在运行时生成。
- **参考视频**：仅做机制研究；没有下载/复用/再分发其展品、角色、画面、文案、Logo/水印；参考帧只在 `/tmp`，未入库。
- **game-assets**：`asset_ids` 为空；无 CC0/许可资产引入。
- 详见 `CREDITS.md`。

## 9. 已知限制 / 风险

1. 空心脸错觉的强度因人而异；「成立/失效」是启发式状态，不是心理物理测量。
2. 5° 是科普常用近似；不同脸、距离、屏幕与个体有差异。
3. 参考视频匿名流只拿到约 80%（可解码 ~14 s），没有字幕；14 s 后内容未作为事实引用。
4. 场景 B 是 2.5D 纸偶，不是完整 3D 头像；侧视暴露平面本身也是失效线索的一部分。
5. 需要 WebGL2 与静态 HTTP 服务；不支持 `file://`；无 WebGL1 回退。
6. 手机只做布局/触控回归，未做真机性能与跨浏览器回归（Safari/Firefox 未测）。
7. 无音频、无用户研究、无 A/B 主观阈值实验；下一步可加入「5° 阈值自测」与匿名统计。

## 10. 结论

- 参考的抽象机制被完整转成两个可操作的对照实验；视觉、角色、文案与实现均原创。
- Intel HD 6000 / 1280×720 达到 60 FPS 中位、P95 18.6 ms；桌面 9 张 1280×720 + 移动端 2 张、10.3 s MP4 / 10.33 s GIF；console 0。
- 未复制视频展品/品牌/画面；参考帧不入库；许可证链清晰（three.js MIT + 原创）。
