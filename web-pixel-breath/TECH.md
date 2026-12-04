# TECH · 像素呼吸实验室

> 任务 T-20261204-006 · 2026-12-04 · 单页 Web / Canvas 2D · 640×360 → 1280×720（×2 最近邻）· 无第三方运行时依赖
> 参考：B 站 **BV1Z51CzDEo1**（79.183 s，仅机制研究）+ 开源 [FGTCA/PixelBreath](https://github.com/FGTCA/PixelBreath) commit `e27ad508`（Apache-2.0，只读研究，未复制代码/资产）。

## 1. 为什么是 Web（默认 Godot 的例外）

仓库默认「复刻 / 游戏 Demo 用 Godot 4.6 + GL Compatibility」。本项目明确使用 Web 单页，理由：

1. **交付形态是交互式动画实验**，不是关卡/游戏：用户要能直接打开、拖动、调滑杆、看静/动对照；单页静态站点是最低成本分发。
2. **参考本身是浏览器工具**（PixelBreath 在线版），核心是 Canvas/像素级 2D 动画，不涉及物理、场景流、导航、资源管线，Godot 没有可复用的对应方案。
3. **所有画面是 2D 像素绘制**：角色精灵、场景、3×5 字体、链式软体全部运行时生成；Canvas 2D + ES modules 足够，且无 CDN、无构建。
4. 仓库已有 Web 单页的验收模式（`threejs-face-illusions/TECH.md`、`GT-S03`、`GT-R14`、`GT-T01`）：本地 http.server + Playwright + 真实 GPU + 0 外部请求 + GIF/MP4。本项目沿用该模式，避免重复造轮子。

如果后续要把这套物理放进游戏关卡，应按默认路线迁到 Godot 4.6 GL Compatibility，把角色/场景作为原创贴图/精灵资产导入，物理公式保持。

## 2. 复用与新做

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | **`GT-T01`**（任务 → README 媒体 → QA 门禁流程）；**`GT-R15`**（本次新增：实时像素弹簧链/伪 3D 尾巴，见 `game-tech/SOLUTIONS/rendering/R15-realtime-pixel-spring-chain.md`）；`threejs-face-illusions/TECH.md`（单页 Playwright + 截图/GIF/MP4 + 0 外部请求的验收模式） |
| `asset_ids` | **无**。没有引入 `game-assets/` 资产；角色/场景/UI/字体全部程序化原创。 |
| 直接复用 | 无第三方运行时代码；无 three.js/引擎。开发工具：Playwright（Apache-2.0）、ffmpeg、python http.server。 |
| 新做 | 实时 Canvas 弹簧/链/伪 3D 物理、原创分层像素角色「灯笼驿使·阿烬」、暮色驿站场景、拖拽/摆姿/挥击、参数 UI、调试视图、静态对照缓存、Playwright 验收与性能脚本、GIF/MP4 物料。 |
| 参考机制 | 阻尼弹簧、软硬映射、多节链、伪 3D 深度/切层、摆姿跟随、命中顿帧；公式/参数来源已在 `CREDITS.md` 署名，未复制实现代码。 |

**Active skills（实际使用）**：`game-feel`（命中顿帧/震屏/火花/回弹的层次）、`performance-optimization`（fresh 进程、P95、反节流、ops 统计）、`game-docs`（README/TECH/迭代/来源对照的结构与“一个事实一个家”）。`frontend-design` 在本仓库未激活，UI 为自写 CSS + 无外部字体。

## 3. 物理模型 → 实现

### 3.1 固定步长与驱动

- 内部画布 **640×360**，CSS **1280×720** 最近邻 ×2；所有绘制坐标取整，`imageSmoothingEnabled=false`。
- 物理固定 **Δt = 1/120 s**，rAF 累加器最多补 8 步；暂停时冻结物理与场景时间；渲染不受物理步长影响。
- 驱动源：呼吸 `breath = 0.5−0.5·cos(φ_breath)`，整像素 `round`；虚拟摆动 `φ` 以 `frequency` 推进；奔跑时提高呼吸频率/振幅并加入腿部交替与身体前倾。

### 3.2 阻尼弹簧

```
v += (−ω₀² (x − target) − 2ζω₀ v) · Δt
x += v · Δt
```

| 映射 | 公式 |
| --- | --- |
| 刚度滑杆 → 固有频率 | `ω₀ = 2π · (0.75 + 2.7 · stiffness)`（0.75–3.45 Hz） |
| 阻尼滑杆 → 阻尼比 | `ζ = 0.18 + 0.85 · damping`（0.18–1.03） |
| 惯性 | 行波振幅 × `(0.55 + 0.45·inertia)`；ω₀ × `(1.1 − 0.1·inertia)` |

参考源码（`tools/sprite_rig.py`）的曲线为 `f₀=3.2e^(−1.52·soft)`、`ζ=0.7−0.45·soft`、根部→末梢延迟 `0.02+0.18·soft`；本项目按实时可调重写为上面的线性映射，保留“软=低频+低阻尼+大延迟”的语义。

### 3.3 多节弹簧链

每节是独立阻尼弹簧，目标为**绝对角**：

```
target_i = baseAngle + curl · i + amp · decay^i · sin(φ − i · lag)
ω₀_i = ω₀ · (1 − 0.38 · u)
ζ_i  = ζ  · (1 + 0.18 · u)
u = i / (n − 1)
```

- 节点角度直接决定第 i 段的世界方向；相邻差就是弯曲。
- `curl · i` 是**累计卷曲**：这是本项目最大的一个修正——最初写成 `curl · u` 只让整条链从 base 到 base+curl 变 20°，尾巴像光滑胡萝卜；改成按节累计后才是狐尾的 C 形。
- `decay<1` 让振幅向梢部衰减；`lag` 让行波一节一节传；`ω₀_i` 递减让梢部更慢、更软。
- 链参数：尾巴 `n=5–8, amp=0.20, lag=0.30, decay=0.89, ω₀×0.95`；后发 `n=6, amp=0.125, lag=0.34, decay=0.90, ω₀×1.25`；侧发 `n=4, amp=0.075, lag=0.28, decay=0.85, ω₀×1.40`；围巾 `n=5, amp=0.20, lag=0.40, decay=0.92, ω₀×0.90`；呆毛 `n=3, amp=0.13, lag=0.30, ω₀×1.55`。
- 预热 300 步（+ 180 步让首屏尾巴在后），避免首帧“炸开”。

### 3.4 尾巴伪 3D 与层切换

```
z_tip = depth · cos(φ)
z_i   = depth · cos(φ − 0.16·i) · (0.2 + 0.8·u)
scale_i = 1 + 0.12 · z_i
y_i    += 1.2 · z_i
```

- 横向是 `sin(φ)`，深度是 `cos(φ)`——相差 1/4 周期，合起来是椭圆。
- 近（z>0）放大 12%、下移；远（z<0）缩小、上移。
- 层切换迟滞：`z_tip > threshold → front`，`z_tip < −threshold → back`，否则**保持**；默认 0.12，可调 0–0.3。`depth=0` 时 z=0，保持当前层。
- 前层绘制顺序：躯干/头/侧发之后、手臂/武器之前；后层在躯干之前。前层会真实遮挡身体，后层被躯干遮住根部。

### 3.5 摆姿 / 挥击 / 拖拽

- 姿势：`idle` / `run` 两组基准角（lean、arm、weapon、head、tail/braid/lock/scarf 的 base+curl、腿）。
- 挥击时间线（1.25 s）：0–0.30 蓄力（easeOutCubic）→ 0.30–0.42 挥击（easeInCubic）→ 0.42–0.52 保持 → 0.52–1.25 恢复（easeOutCubic）。武器角度用独立弹簧追目标（ω₀×1.2、ζ×0.85），所以会滞后/过头；手/臂用更快的弹簧（ω₀×1.55）。
- 命中：`t≈0.40` 触发 **55 ms 顿帧**（物理/攻击时间冻结，震屏/火花按真实时间衰减）、`trauma=0.9`、14 颗火花、武器残影（α≤0.16，最多 4 帧）。
- 震屏：`offset = 2.2/1.6 px · trauma² · sin(realTime·37/29)`；可关闭，仅作用于画面。
- 拖拽：目标相对胸口 ±110 px 映射为 `aim/lift ∈ [−1,1]`；身体 `lean +0.36·aim`、横移 5 px、抬升 4.2 px、手 +0.7、武器 +0.95、链根 −0.25…−0.55；松手后弹簧回位；画布内画青色目标十字与虚线。

### 3.6 绘制与像素完美

- 角色精灵：躯干/头/双腿/武器用离屏 canvas 程序化绘制，贴图旋转时 `drawImage` + 最近邻 + 位置取整；软链用**扫描线变半径胶囊**（逐行连续段一次 `fillRect`），无抗锯齿。
- 尾巴轮廓：关节椭圆 + 胶囊 + 外缘毛簇 + 深色环纹 + 奶油尾尖；纯胶囊会读成“胡萝卜”，关节椭圆/毛簇是必要的轮廓破碎。
- 3×5 像素字（仅 ASCII）用于画布内 STILL/LIVE/SEG/PHASE/Z；中文 UI 用系统字体，无外部字体请求。
- 对照模式：静态角色只随姿势/节数变化，缓存成 640×360 离屏图，每帧 1 次贴图；对比模式 ops 只从 2082 → 2195。
- 绘制 ops 统计：每次 `fillRect`/`drawImage` 计数，用于回归；不是 GPU draw call。

## 4. 参数总表（默认）

| 参数 | 默认 | 范围 | 说明 |
| --- | ---: | ---: | --- |
| stiffness | 0.52 | 0–1 | ω₀ 映射 |
| damping | 0.42 | 0–1 | ζ 映射 |
| segments | 8 | 5–8 | 尾巴节数 |
| amplitude | 1.0 | 0–2 | 行波振幅 |
| frequency | 0.55 | 0.2–1.2 Hz | 摆动频率 |
| tailDepth | 0.60 | 0–1 | 伪 3D 深度 |
| inertia | 1.0 | 0–2 | 惯性混合 |
| zThreshold | 0.12 | 0–0.3 | 前后层迟滞 |
| screenShake | true | on/off | 命中震屏 |

## 5. 性能【事实】

详见 [`shots/perf.json`](shots/perf.json) 与 [`shots/verify-report.json`](shots/verify-report.json)。

采样口径：headful Chromium（真实 GPU）/ 1280×720 / DPR 1 / vsync off / 反后台节流参数 / fresh 进程 / 1.5 s 预热 / 5 s 采样。

| 场景 | avg | P95 | FPS | ops |
| --- | ---: | ---: | ---: | ---: |
| 待机 | 16.78 ms | 18.5 ms | 59.6 | 2 082 |
| 左静/右动 | 16.67 ms | 18.5 ms | 60.0 | 2 195 |

- loadavg 28.9 → 24.2（机器有其他任务）；仍 60 FPS 中位。
- `verify.cjs` 同进程：待机 59.3 FPS / P95 18.8 ms；对照模式在截图后测到 43.1 FPS（读回/负载污染），不作为结论。
- Headless Chromium（SwiftShader/CPU）25–36 FPS，仅回归。
- 所有验收：45/45 PASS；0 console error/warning/pageerror；0 外部请求；9 张截图；10.2 s MP4；2.31 MB GIF。

## 6. 许可 / 原创边界

- 代码/角色/场景/UI/文案：原创，项目自有。
- 参考视频：仅机制研究；参考帧/源码在 `/tmp`，不入库；未复制角色（黑发女仆/鲨鱼尾/巨大剪刀）、示例角色（含同人）、UI、Logo、媒体。
- PixelBreath（Apache-2.0，commit e27ad508）：只读研究公式/参数语义；**未复制/再分发代码或资产**；`CREDITS.md` 记录来源、commit、许可。
- 运行时第三方依赖：无；开发工具 Playwright/ffmpeg 不进入页面。
- 详见 [`CREDITS.md`](CREDITS.md) 与 [`docs/复刻来源与效果对照.md`](docs/复刻来源与效果对照.md)。

## 7. 已知风险 / 限制

1. 内部 640×360 只在 1280×720 严格 ×2；其他窗口尺寸是 CSS 等比缩放（可能非整数倍）。
2. 只测 Chromium（macOS Intel）；Safari/Firefox/移动端真机未测。
3. 无音频；无单图导入/自动补洞/GIF/精灵表导出（参考工具的完整编辑器能力，本项目非目标）。
4. 角色/尾巴为原创程序化像素造型，不追求与参考角色 1:1。
5. 后台/被遮挡窗口会触发 rAF 节流（~30 FPS）；性能脚本用反节流参数 + 前台采样，用户正常前台使用不受影响。
6. 震屏/火花无系统级“减少动态”偏好接入；震屏可手动关闭。
7. 参考视频无字幕轨道，时间码/机制来自抽帧与开源源码复核；推断项在拆解文档中标注。
