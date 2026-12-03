# 微光沙盘 / Glimmer Diorama · 技术方案

> 单页 Web（Three.js r180 本地 vendor）· 程序化像素沙盘 · 塔防 + AI 指挥官  
> 任务：T-20261203-009（T-20261126-022 的 follow-up）；参考：B 站 BV1h3yBzsEH6（Cinderwatch 拆解）

## 1. 目标、范围与 Three.js 例外

- 交付一个 **1280×720 单页 Web 塔防**：低分辨率 3D 沙盘、像素化后处理、中文 HUD、3 张地图、4 塔、4 敌、10 波、AI 托管、升级/出售/提前召唤/暂停/倍速/胜负/重开。
- 无 CDN、无后端逻辑、无外部图片/字体/音频；运行时只加载本地 `index.html`、`src/*.js`、`vendor/three.module.js`、`vendor/three.core.js`。
- **为什么用 Three.js（默认 Godot 的明确例外）**：
  1. 参考产物本身是“单个 HTML 的 Three.js 3D 塔防”，用户明确要求复刻其**单页 Web 形态**；
  2. 交付介质是浏览器、无构建步骤、复用仓库本地 three.js r180，与 Godot 项目不可互换；
  3. 任务描述明确要求 `index.html + JS/GLSL`、本地 `three.module.js`。  
  因此本项目不走 Godot；Godot 版 Emberhold 仍保留在 `godot-emberhold-3d/`，互不覆盖。
- 非目标：音频、联网、手机专属布局、存档、参考项目的 5 地貌/20 怪全量内容。

## 2. 复用 / 新做

### 2.1 复用的概念与代码

| 来源 | 复用什么 | 说明 |
| --- | --- | --- |
| `web-html-tower-defense/`（T-20261126-022） | 塔防循环与 AI **概念/参数**：4 塔 × 3 级、3 普通敌 + Boss、10 波、击杀奖励、出售 65%、波次奖励 `18+6w`、HP 缩放 `1+0.09(w-1)+0.004(w-1)²`、AI 决策间隔 **0.55s**、AI 优先级（起手火力 → 控制 → 经济 → 数量 → 升级 → 存钱）、共用金币/建造接口不作弊 | 纯逻辑重写为 ES Module；数值按 3D 沙盘重新平衡（Boss 820 基血、brute 120），不是复制文件 |
| `godot-emberhold-3d/`（T-20261126-029） | 逻辑/视图分离、低分辨率 3D、程序化低模、接触阴影/不做实时阴影、固定步长、QA 钩子思想 | 本轮用 Three.js 重做，未复制 GDScript |
| `game-tech` GT-R05（3D 像素渲染） | 低分辨率 RT + 最近邻放大 + 量化/抖动 + 暗角 | 新实现为 WebGL2 ShaderMaterial |
| `game-tech` GT-R14（three.js r180/WebGL2） | 本地 vendor、无 CDN、WebGL2 验证、性能口径 | 未使用其玻璃/烟雾 shader |
| `game-tech` GT-S03（three.js 净室程序化） | 本地 vendor、程序化几何、无外部资产 | 未使用植被生成器代码 |
| `game-tech` GT-G01/G02（实例化/dc 纪律） | InstancedMesh、共享几何、每帧 dc 预算 | 本项目 88 dc / 39,108 tris |

- **没有复用的**：Cinderwatch 源码/素材/名称/地图；任何第三方模型、贴图、字体文件、音频。
- `asset_ids`：无（不依赖 `game-assets/`；three.js 是 MIT 代码依赖，不是游戏资产）。
- `tech_refs`：GT-R05、GT-R14、GT-S03、GT-G01、GT-G02、GT-T01（见 `game-tech/INDEX.md`）。
- 实际使用的 Claude Skill：`gamedev-router`（路由）、`threejs-scene-setup`（渲染器/相机/循环/resize）、`threejs-materials-lighting`（Lambert/Basic/光照/无实时阴影取舍）、`performance-optimization`（RT 分辨率分档、dc/tris、rAF/P95 口径）、`tower-defense`（波次/经济/目标优先级设计）。

### 2.2 本轮新做

- Three.js 低分辨率 RT + 20 色调色板 + Bayer 4×4 抖动 + 屏幕空间移轴 + 暗角 + 颗粒的后处理链。
- 24×24 程序化沙盘：超椭圆岛屿遮罩、路径栅格化、地层侧壁、山脊、装饰/草丛、建造位圆环。
- 三张原创地图（苔灯岛 / 霜粟岛 / 烬沙岛）、四种原创塔模型、四种原创敌人模型、灯塔/门/灯笼/粒子。
- 正交相机旋转/俯视/缩放/平移、射线拾取、建造鬼影与射程预览、DOM 中文 HUD/菜单/结算。
- 纯逻辑模拟 `sim.js` + Node 平衡测试；Playwright 验收/截图/10s 视频；三档画质。

## 3. 运行时结构

```
threejs-cinderwatch-sandbox/
  index.html              # 页面/样式/import map/HUD DOM
  src/
    data.js               # 常量/塔/敌/波次/三图/调色板/随机与坐标
    mapgen.js             # 岛屿、路径、高度、装饰、可建格（纯数据）
    sim.js                # GameSim：固定步长、波次、塔/弹道、经济、AI（无 DOM/three）
    models.js             # 程序化几何：合并顶点色、塔/敌/装饰/灯塔/弹丸
    scene.js              # Three 渲染器、相机、灯光、RT/后处理、实例化地形、视图同步、拾取
    ui.js                 # DOM HUD/菜单/结算/图标/地图缩略图/Toast
    main.js               # 循环、输入、状态、QA 钩子
  vendor/                 # three.module.js + three.core.js (r180, MIT)
  tools/
    smoke_sim.mjs         # Node 纯逻辑冒烟/平衡（SMOKE OK）
    verify_and_capture.py # Playwright 验收/截图/视频
  captures/shots/         # 9 张 1280×720 截图
  captures/glimmer-demo.* # 10s MP4 + GIF
  captures/verification.json
```

- 模拟固定步长 **1/60s**；渲染独立。`speed` 仅乘到模拟累加器；暂停时不推进模拟。
- 逻辑（`GameSim`）无 three/DOM 依赖，Node 可直接跑 AI 整局；视图只读状态。
- 随机性：地图生成使用 `mulberry32` + 值噪声；战斗/AI 无随机，可复现。装饰/粒子使用种子随机（视觉）。

## 4. 像素化渲染管线

- **画布**：CSS 固定 1280×720；实际 drawing buffer 为内部 RT 分辨率，`image-rendering: pixelated` 放大；HUD 为 DOM，全分辨率清晰。
- **RT 分档**：
  - 流畅 `480×270`
  - 标准 `640×360`（默认，1280×720 的 1/2）
  - 清晰 `960×540`
- **后处理**（`scene.js` `makePostShader`）：
  1. 最近邻采样场景 RT；
  2. 屏幕空间移轴近似（按 |v-0.5| 做 4-tap 模糊混合，非深度相关，见限制）；
  3. Bayer 4×4 有序抖动（`uDither=0.09`）；
  4. 颗粒（hash，`uGrain=0.035`）；
  5. 暗角（`uVignette=0.36`）；
  6. 20 色 nearest-palette 量化（每图由调色板生成 20 色，`uPaletteMix=0.82`，保留少量光照层次）。
- **颜色管理**：关闭 `THREE.ColorManagement`，使用 sRGB 原始值 + Lambert 光照，得到可控的风格化色阶；后处理直接输出到 canvas。
- **3D 内容**：Lambert 顶点色材质（地形实例色、模型顶点色）、Basic additive 自发光、CanvasTexture 径向阴影/光晕；无外部纹理。
- **光照**：Hemisphere + 暖色 Directional key + 冷色 Directional fill + Beacon/灯笼 3–4 个 PointLight；**无实时阴影**，用接触阴影贴片；火炬/灯塔强度随时间闪烁。
- **性能取舍**：低分辨率 RT + 无实时阴影 + InstancedMesh + 合并几何 + 共享材质；后处理每像素 20 次调色板比较（640×360 下开销可接受）。

## 5. 程序化沙盘

- 网格 **24×24**，格边长 1 世界单位；岛屿遮罩为 4 次超椭圆 `(|x|/11.65)^4 + (|z|/11.65)^4 < 1 + noise`，边缘有噪声缺口。
- 路径：格坐标折线 → 0.22 间隔密采样 → 距离场；中心线距离 ≤0.74 的格为路径；`pathLength` 苔灯岛 53.8 / 霜粟岛 73.1 / 烬沙岛 108.0（世界单位）。
- 地形：顶面实例盒（高度 0.55–1.8），路径石板略高 0.06；岛边缘按 3 层内缩/不同色做**地层侧壁**；山脊格 1.25 高；可建格要求 non-path、非装饰、高度 ≤0.45、距路径中心 ≥1.18。可建格：237 / 209 / 106。
- 装饰：程序化松树/枯树/水晶/岩石/蘑菇/余烬/草/小石；占格装饰会阻止建造；每图 26–44 个占格装饰 + 100–270 个草丛/石子。
- 地标：入口门（最近路径格）、终点灯塔（最后路径点）、沿路径灯笼（约每 7.5 单位，3 个真实点光）；每图调色板/环境粒子不同（萤火/雪/余烬）。
- 全部几何一次性生成；地形/路径/地层/装饰/草/建造位环用 InstancedMesh；塔/敌人/弹丸用合并几何 + 共享材质。

## 6. 玩法与 AI

### 6.1 基础数值

| 项 | 值 |
| --- | --- |
| 网格 | 24×24；3 张地图 |
| 起始金币 / 生命 | 150 / 20 |
| 波次 | 10；Boss 第 10 波 |
| 波次奖励 | `18 + 6 × wave` |
| 提前召唤 | `+ (5 + min(6,wave)×2)` 金币并立即开波 |
| 出售返还 | 投入金币 × 65% |
| HP 缩放 | `1 + 0.09(w-1) + 0.004(w-1)²`（第 10 波 ×2.134） |

### 6.2 塔（4 × 3 级）

| 塔 | 造价 / 升级 | L1→L3 |
| --- | --- | --- |
| 石弩哨塔（单体） | 45 / 50,75 | 伤害 11→17→26；射速 1.15→1.45；射程 3.6→4.4 |
| 焰壶炮台（范围） | 70 / 65,90 | 伤害 14→21→31；溅射 1.1→1.5；射速 0.55→0.70 |
| 霜晶碑（减速） | 60 / 50,75 | 伤害 3→5→8；减速 45%→62%；时长 1.8→2.2s；射程 4.0→4.8 |
| 灯税所（经济） | 55 / 45,65 | 每波 +6→+10→+15 金 |

- 目标选择：**路径进度最靠前**的敌人；伤害 `max(1, round(dmg - armor))`；霜减速按 `slowResist` 削减（Boss 40%）。
- 经济塔计入波次结束收入；出售按总投入 65% 返还。

### 6.3 敌人与波次

| 敌人 | HP | 速度 | 奖励 | 漏怪伤害 | 护甲/特性 |
| --- | ---: | ---: | ---: | ---: | --- |
| 苔行者 | 34 | 2.35 | 7 | 1 | — |
| 幽羽蛾 | 22 | 3.65 | 6 | 1 | — |
| 壳甲兽 | 120 | 1.70 | 15 | 2 | 护甲 2 |
| 霜核巨像（Boss） | 820 | 1.25 | 140 | 8 | 护甲 4；减速抗性 40% |

- 10 波：行者 → 行者 → 蛾+行者 → 壳甲+行者 → 蛾+壳甲 → 壳甲+行者+蛾 → 蛾+壳甲 → 行者+壳甲+蛾 → 壳甲+蛾+行者 → Boss+壳甲+蛾（共 161 只）。
- AI 无人值守结果（本次实测）：
  - 苔灯岛：**胜利**，158 击杀，剩 8 生命，3 漏怪，12 塔，模拟 381.8s；
  - 霜粟岛：**胜利**，161 击杀，剩 20 生命，0 漏怪，12 塔，446.7s；
  - 烬沙岛：**胜利**，161 击杀，剩 20 生命，0 漏怪，12 塔，593.5s。
- AI 与玩家共用 `tryBuild/tryUpgrade/trySell`、金币、冷却；没有额外金币/免费塔/作弊接口。决策间隔 0.55s，日志显示“建/升/存/波”原因。

## 7. 相机与输入

- 正交相机：yaw 45°、pitch ≈56.7°（可切俯视 75.6°）、zoom 4.2–17；默认 zoom 11.9，整岛入画。
- 右键/中键拖动旋转；滚轮缩放；方向键平移；`V` 切换俯视/斜视；`F` 重置（保留）。
- 拾取：屏幕 NDC → Raycaster → y=0.18 平面 → 格坐标；悬停显示格框/鬼影/射程圈；点击已建塔选中；点击空地建造。
- 触屏：单指点击建造/选中，双指捏合缩放，单指拖动（指针事件，未做手机专属布局）。

## 8. UI

- 1280×720 DOM HUD；`#stage` 等比缩放适配窗口；像素风边框/色板/等宽字体（系统字体栈，无 Web 字体）。
- 顶部：金币/生命、波次与倒计时/场上数、提前召唤、AI 托管、1×/2×/3×、暂停、视角、画质、菜单。
- 底部：4 张塔卡（程序化 Canvas 图标、造价、角色、快捷键 1–4）；右侧详情面板（选中塔属性/升级/出售；无选中时显示提示 + 最近 3 条 AI 决策）。
- 菜单：原创标题/三张地图卡（程序化缩略图）/AI 开关/开始/看 AI 打一局/键位；暂停、胜利/失败结算、Toast、Boss 血条。
- UI 每 100ms 同步一次；3D 每帧渲染。

## 9. 性能（真实 GPU）

测试机：Intel HD Graphics 6000（ANGLE OpenGL 4.1），macOS，Playwright **headful** Chromium，`--disable-frame-rate-limit --disable-gpu-vsync`，1280×720 视口，战斗场景（第 6 波，12 敌，9 塔）。采样日期 2026-12-03，系统 loadavg 见 `captures/verification.json`。

| 指标 | 标准 640×360 | 流畅 480×270 | 清晰 960×540 |
| --- | ---: | ---: | ---: |
| rAF FPS（uncapped，干净样本 loadavg≈12.5） | **153.2** | — | — |
| rAF 平均 / P95（干净样本） | 6.53 / **14.2 ms** | — | — |
| 渲染提交 avg / P95（干净样本） | 2.72 / **6.0 ms** | 2.38 / 4.6 ms | 3.21 / 6.0 ms |
| rAF FPS（最终验收 loadavg 19–24，best-of-5） | **83.4** | — | — |
| rAF 平均 / P95（最终验收） | 11.99 / 40.7 ms | — | — |
| 渲染提交 avg / P95（最终验收） | 5.75 / 20.2 ms | 8.44 / 36.7 ms | 2.98 / 8.0 ms |
| draw calls | **88** | 88 | 88 |
| triangles | 39,108 | 39,108 | 39,108 |
| 质量档 | 标准 | 流畅 | 清晰 |

- 普通浏览器默认 vsync 下按 60 FPS 封顶；以上 uncapped 数字用于展示 30fps 门槛的余量。最终验收在 loadavg 19–24 的共享机上取 best-of-5 样本，平均仍 ≥30 FPS；P95 受其它 worker 的 CPU 抢占影响，原始 5 组样本见 `verification.json.perf.samples`。
- **无头 SwiftShader 不作为 GPU 证据**：headless Chromium 使用 SwiftShader（软件光栅），rAF 会被节流到约 10 FPS，且 `gl.finish` 同步测量会严重受共享机器负载影响；本项目验收使用 headful Intel GPU。
- 每帧 88 dc / 39k tris；无实时阴影；RT 低分辨率；后处理为单 pass 全屏 shader。

## 10. QA / 验收

```bash
# 纯逻辑冒烟 / 平衡（Node）
node tools/smoke_sim.mjs
# 37 项检查，末行 SMOKE OK

# 浏览器验收 + 9 张截图 + 10s MP4/GIF（headful，回退 headless）
/opt/anaconda3/bin/python tools/verify_and_capture.py
# 结果写入 captures/verification.json
```

- Playwright 检查覆盖：1280×720 布局、RT 分辨率、3 地图卡/4 塔卡、0 外部请求、0 console/pageerror、菜单选图、手动开局、点击建造/选塔/升级/出售、建塔鬼影/射程、暂停、倍速、AI 开关、提前召唤、战斗/Boss/三图取景、AI 三图无人值守胜利、同图确定性、胜利结算、三档性能。
- 截图 9 张（1280×720）：菜单（苔灯/霜粟）、建造预览、第 6 波战斗、暂停、Boss、霜粟/烬沙战斗、胜利。
- 视频：10.0s / 1280×720 / 30fps MP4（9.76MB）+ GIF（800×450 / 10fps / 5.15MB），由确定性 `step(1/30)` 逐帧截图合成；无头/离屏不影响游戏逻辑。
- QA 钩子（`window.__game`）：`start/menu/restart/setPaused/setSpeed/setQuality/setAI/selectBuild/build/upgrade/sell/callEarly/fastForward/step/freeze/stageForCapture/autoplayToVictory/autotest/benchmark/benchSubmit/measureFps/state/screenOfCell/screenOfTower/setCamera/hideFps`。这些钩子不参与正常 AI/经济；`stageForCapture` 只用于确定性取景。

## 11. 已知限制 / 风险

- **无音频**（参考项目有程序化音效；本轮优先玩法/渲染/验收）。
- 移轴模糊是**屏幕空间近似**，不是深度感知 tilt-shift；与参考的“depth-aware”不同。
- 无实时阴影；接触阴影/发光体承担体积感。
- 手机仅保证 pointer/双指缩放可用，未做专属按钮尺寸/安全区/竖屏重排。
- 苔灯岛 Boss 可能漏到终点（AI 仍以 8 生命胜利）；这是路径短 + 塔位分散的平衡取舍，不是 AI 作弊。
- `file://` 直接双击不可用（ES Module 限制）；需本地静态服务器（`python3 -m http.server`）。无后端逻辑。
- 参考项目参数未公开；我们的 dither/调色板/移轴/数值均为独立调校，不声称 1:1。
- 性能数字来自共享机器（loadavg 见 JSON）；Intel HD 6000 已满足 30fps+，其他低端设备需复测。

## 12. 许可与来源

- three.js r180：MIT，本地 `vendor/`，许可见 `vendor/LICENSE-three.txt`。
- 参考视频与 Cinderwatch：仅研究机制/视觉语言；未复制代码、素材、地图、名称、UI 文案；Cinderwatch MIT 声明见 `CREDITS.md`。
- 本项目代码/模型/地图/UI/文案：原创；无第三方运行时依赖；参考帧只存 `/tmp`，未入库。
