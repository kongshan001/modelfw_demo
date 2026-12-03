# 微光沙盘 · Glimmer Diorama

**单页 Three.js 程序化像素沙盘塔防：三座浮岛、四种塔、十波守望，可交给 AI 指挥官。**
无 CDN、无后端逻辑、无外部美术资产；three.js r180 使用仓库本地 `vendor/`。

## 效果展示

![苔灯岛 · 整岛沙盘](captures/shots/01-menu-moss.png)

![第 6 波 · 火光与单位](captures/shots/04-combat-moss.png)

![第 10 波 · 霜核巨像](captures/shots/06-boss-moss.png)

![10 秒演示 GIF](captures/glimmer-demo.gif)

[完整视频（MP4，1280×720 / 30fps / 10s / 9.76MB）](captures/glimmer-demo.mp4)

> 截图与视频来自本项目真实运行；无头/离屏取景使用确定性 QA 钩子，详见 `docs/TECH.md`。

## 直接开始

```bash
cd threejs-cinderwatch-sandbox
python3 -m http.server 8730
# 打开 http://127.0.0.1:8730/
```

- 页面无构建步骤、无 CDN、无外部图片/字体/音频、无外部网络请求；运行时只加载本地 `src/*.js` 与 `vendor/three.module.js`。
- 需要静态服务器：ES Module 在 `file://` 下会被浏览器拦截（这是浏览器安全限制，不是后端依赖）。
- 内部分辨率默认 **640×360**，以最近邻放大到 1280×720；HUD 为全分辨率 DOM，保持文字清晰。
- 顶端可切换画质：流畅 480×270 / 标准 640×360 / 清晰 960×540。

## 内容

- **三张原创地图**：苔灯岛（折返长道）/ 霜粟岛（多重发卡弯）/ 烬沙岛（螺旋长路），各有独立调色板与环境粒子（萤火/雪/余烬）。
- **四种塔 × 三级**：石弩哨塔（单体高射速）、焰壶炮台（范围溅射）、霜晶碑（减速控场）、灯税所（每波产金）。
- **四种敌人**：苔行者、幽羽蛾、壳甲兽（护甲 2）、霜核巨像（Boss，护甲 4 / 减速抗性 40%）。
- **10 波**，起始 150 金币 / 20 生命；击杀奖励 + 波次奖励 + 灯税；升级、出售（65% 返还）、提前召唤（奖励金币）、1×/2×/3×、暂停、重开。
- **AI 指挥官**：每 0.55s 决策，自动经济/建造/升级；与玩家共用金币与建造接口，不作弊；HUD 显示最近 3 条决策。可随时接管或交还。
- **程序化沙盘**：24×24 超椭圆岛屿、路径栅格化、三层地层侧壁、山脊、装饰/草丛、建造位圆环、灯塔/入口门/灯笼/环境粒子；全部由代码生成。
- **像素化渲染**：低分辨率 3D RT + 最近邻 + 20 色调色板 + Bayer 4×4 抖动 + 颗粒/暗角 + 屏幕空间移轴近似。

## 操作

| 输入 | 行为 |
| --- | --- |
| 点击塔卡 / `1`–`4` | 选择要建造的塔 |
| 点击地面 | 在可建格放置；悬停显示鬼影、射程与合法/非法颜色 |
| 点击已有塔 | 选中并查看属性、升级/出售按钮 |
| `U` / `X` | 升级 / 出售选中塔（出售返还 65%） |
| `Space` | 暂停 / 继续 |
| `F` / `Tab` | 1× → 2× → 3× 倍速 |
| `A` | AI 托管 ↔ 手动指挥 |
| 点击波次板的“提前召唤” | 立即开波并获得奖励金币 |
| `V` | 斜俯视 ↔ 俯视 |
| 滚轮 / 双指捏合 | 缩放 |
| 右键/中键拖动 | 旋转视角 |
| 方向键 | 平移视角 |
| `M` / `Esc` | 菜单 / 取消建造或选中 |
| `R` | 重开当前地图 |

## 验证与证据

```bash
# 纯逻辑冒烟/平衡（Node，无浏览器）
node tools/smoke_sim.mjs
# 末行 SMOKE OK

# Playwright 验收 + 截图 + 10s MP4/GIF
/opt/anaconda3/bin/python tools/verify_and_capture.py
# 结果：captures/verification.json
```

最近一次完整运行（2026-12-03，Intel HD Graphics 6000 / headful Chromium，1280×720）：

- **0 console error / 0 pageerror / 0 外部网络请求**；只加载本地页面与 `vendor/three.module.js`。
- **AI 无人值守三图全部胜利**：苔灯岛 8 生命 / 158 击杀 / 381.8s；霜粟岛 20 生命 / 161 击杀 / 446.7s；烬沙岛 20 生命 / 161 击杀 / 593.5s；同图两次结果一致。
- **性能**：标准 640×360 下，干净样本 rAF **153.2 FPS**（uncapped，P95 14.2ms，loadavg≈12.5）；最终验收在 loadavg 19–24 的高负载共享机上 best-of-5 仍为 **83.4 FPS**（平均 11.99ms/帧，P95 40.7ms 受 CPU 抢占），渲染提交 5.75ms / P95 20.2ms；均 ≥30 FPS 门槛。**88 draw calls / 39,108 tris**。普通浏览器默认 vsync 下按 60 FPS 封顶。
- **交互**：点击建造/选塔/升级/出售、建塔鬼影/射程、暂停、倍速、AI 开关、提前召唤、菜单选图均由 Playwright 实际点击验证。
- **截图 9 张 1280×720**，覆盖菜单/建造预览/第 6 波/暂停/Boss/霜粟/烬沙/胜利；响应式 1920×1080/1024×768 无溢出；媒体规格与完整检查见 `captures/verification.json`，人读版见 `docs/验收记录.md`。

## 目录

```
threejs-cinderwatch-sandbox/
  index.html                  # 页面/样式/import map/HUD
  src/
    data.js mapgen.js sim.js models.js scene.js ui.js main.js
  vendor/                     # three.module.js + three.core.js (r180, MIT)
  tools/
    smoke_sim.mjs             # 纯逻辑冒烟/平衡
    verify_and_capture.py     # Playwright 验收/截图/视频
  captures/
    shots/                    # 9 张 1280×720 截图
    glimmer-demo.mp4 / .gif   # 10s 演示
    verification.json         # 机器可读结果
  docs/
    参考拆解.md TECH.md 迭代记录.md 复刻来源与效果对照.md 验收记录.md
  CREDITS.md
```

## 已知限制

- 无音频；参考项目有程序化音效，本轮优先玩法/渲染/验收。
- 移轴是屏幕空间近似，不是深度感知 tilt-shift；无实时阴影（使用接触阴影/发光体）。
- 手机仅保证 pointer/双指缩放可用，未做专属按钮尺寸/安全区/竖屏重排。
- 苔灯岛路径较短，AI 终局可能让 Boss 漏到终点，但仍以 8 生命胜利；这是路径/塔位平衡取舍。
- 参考项目仅用于机制与视觉语言研究；本项目名称/地图/塔/敌/UI/代码均为原创。详见 `CREDITS.md` 与 `docs/复刻来源与效果对照.md`。
