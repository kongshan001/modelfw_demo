# 谁在看着你？· 空心脸 × 蒙娜丽莎效应

用一张**可以转动的原创凹面小恐龙面具**和一个**程序化纸偶肖像**，亲手验证两个视觉错觉：

- **空心脸错觉**：凹面面具被大脑读成凸脸；你绕到侧面，它好像还在转头看你。
- **蒙娜丽莎效应**：画中人的瞳孔没有动，但在几度的小偏差内，大脑会把「居中的视线」补成「在看我」。

单页 Three.js r180，无构建、无 CDN、无外部字体/贴图；桌面与手机均可操作，带中文分步讲解和可量化对照。

## 效果展示

![空心脸错觉 · 默认观察](shots/01_mask_illusion.png)

![线框揭示 · 真实几何是向内凹的](shots/03_mask_wire.png)

![蒙娜丽莎效应 · 真实追踪模式（误差 0.0°）](shots/08_portrait_tracking.png)

![10 秒演示 GIF：成立 → 线框 / 剖切 → 光照反转 → 固定失效 → 真实追踪](media/face-illusions-10s.gif)

[完整 MP4（1280×720 / 10.3 s）](media/face-illusions-10s.mp4)

> 全部截图来自真实 GPU（Intel HD Graphics 6000，headful Chromium，1280×720）；GIF/MP4 由 Playwright 录屏后 ffmpeg 转码。

## 快速开始

```bash
cd threejs-face-illusions
python3 -m http.server 8000
# 浏览器打开 http://127.0.0.1:8000/
```

- 需要静态 HTTP 服务（ES modules + import map；`file://` 会被浏览器拦截）。
- 需要 WebGL2；无 WebGL1 / Canvas 回退。
- 推荐 Chrome / Edge / Firefox / Safari 最新版；手机可直接在窄屏使用。

## 两个实验

### A · 空心脸错觉

- 拖动旋转、滚轮/双指缩放，或开启「自动环视」。
- 「揭示真实几何」：正常 / 线框 / 法线 / 剖切。
- 凹面 vs 凸面对照、凹深、光源方位/高度/强度、材质明暗。
- 状态 chip 会根据几何、光照、视角和揭示模式给出「成立 / 松动 / 失效」的演示判据。

### B · 蒙娜丽莎效应

- 头部偏转、观察者偏角、观察距离、自动巡视。
- **画中固定**：瞳孔固定在画面上；在 5° 左右的小偏差内仍像在看你，超过就露馅。
- **真实追踪**：瞳孔转向观察者，误差≈0°；两者可直接对比。
- 0–15° 误差计标出 5° 经验阈值；固定模式还可单独调整眼球朝向。

### 可调参数（≥6）

| 场景 | 参数 | 范围 |
| --- | --- | --- |
| A | 观察机位 / 高度 / 缩放 | ±70° / 2–62° / radius 3.6–8.5 |
| A | 面具凹深 / 凹凸切换 | 0.45–1.5× / 凹面·凸面 |
| A | 揭示模式 | 正常 / 线框 / 法线 / 剖切 |
| A | 光源方位 / 高度 / 强度 | ±160° / −40–85° / 0–3.6 |
| A | 材质明暗 / 自动环视 | 0.45–1.15× / 开·关 |
| B | 头部偏转 / 观察者偏角 | ±30° / ±30° |
| B | 眼球模式 / 眼球朝向 | 固定·真实追踪 / ±12°（固定模式） |
| B | 观察距离 / 自动巡视 | 4.2–6.6 / 开·关 |

快捷键：`A` / `B` 切换场景，`R` 重置全部。

## 原理一句话

大脑对「脸」有强先验：脸应当是凸的、正面朝我、从上方受光。于是凹面面具的阴影被反向解释成凸脸，横移产生的**反向运动视差**又让脸看起来在转头追你。蒙娜丽莎效应则是同一套「补全」策略作用在视线上：正面脸 + 居中瞳孔，在小角度内被读成「在看我」；超过约 5° 的误差，固定瞳孔就会露馅。

- 详细拆解（时间码证据、成立/失效条件、参考边界）：[`docs/原理拆解.md`](docs/原理拆解.md)
- 技术实现（为何用 Three.js、原理→实现映射、参数、性能、许可）：[`TECH.md`](TECH.md)
- 迭代与自测：[`docs/迭代记录.md`](docs/迭代记录.md)

## 验收

```bash
cd threejs-face-illusions
./verify.sh
# 无显示环境：HEADLESS=1 ./verify.sh（会记录 SwiftShader，性能结论不适用）
```

最近一次（真实 GPU，1280×720 页面，3 次采样中位）：

| 项 | 结果 |
| --- | --- |
| 检查 | **42 / 42 PASS**（`shots/verify-report.json`） |
| FPS | A **60** / P95 **18.6 ms**；B **60** / P95 **18.7 ms** |
| Draw calls / tris | A 10 / 20,460；B 21 / 280 |
| Console / pageerror | **0 / 0**（warning 0） |
| 外部请求 / CDN | 0 |
| 截图 | 9 × 1280×720 + 2 × 390×844 |
| 视频 | MP4 10.3 s / 0.7 MB；GIF 10.33 s / 3.53 MB |
| 移动端 | 无横向溢出；触摸线框、切场景通过 |

测试机：Intel HD Graphics 6000 / ANGLE OpenGL 4.1 / Chromium headful / vsync on；测试时 loadavg 约 7–10。

## 目录

```text
threejs-face-illusions/
├── index.html / styles.css
├── src/main.js           # 渲染器、循环、场景切换、指针交互、读数
├── src/mask.js           # 凹面面具、脸谱、灯光、揭示
├── src/portrait.js       # 纸偶肖像、瞳孔、视线、误差
├── vendor/               # three.js r180（MIT，本地，无 CDN）
├── tools/verify.cjs      # Playwright 验收 + 截图 + MP4/GIF
├── verify.sh
├── shots/                # 截图 + verify-report.json
├── media/                # MP4 + GIF
├── docs/原理拆解.md / docs/迭代记录.md
└── TECH.md / CREDITS.md
```

## 原创与许可

- 代码、几何、Canvas 贴图、小岩龙面具、鹿角纸偶、UI 与文案均为本项目原创；无第三方模型/贴图/字体/音频。
- three.js r180：MIT，本地 `vendor/`（`vendor/LICENSE-three.txt`）。
- 参考：B 站 **BV14j1QzpEF9**（19 s 科普短片）仅用于机制研究；**没有复制**其展品、角色、画面、文案、品牌/水印；参考帧只存 `/tmp`，不入库。
- 详细来源/许可见 [`CREDITS.md`](CREDITS.md)。

## 已知限制

- 空心脸错觉的强度因人而异；状态 chip 是演示判据，不是心理物理测量。
- 5° 是科普常用近似阈值，个体/屏幕/距离有差异。
- 场景 B 是 2.5D 纸偶，侧视会暴露平面；这也是失效条件的一部分。
- 需要 WebGL2 与静态 HTTP 服务；没有 WebGL1 回退。
- 手机只做了布局/触控回归，未做真机 FPS 与 Safari/Firefox 跨浏览器回归。
