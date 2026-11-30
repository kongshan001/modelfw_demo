# Rolling Rush · 滚珠冲刺

原创 Three.js 弹珠下坡竞速小游戏。只复刻参考作品的抽象玩法（下坡弹珠、转向/跳跃/俯冲/侧冲、检查点与排名），代码、赛道、弹珠、环境、UI 与品牌均为本项目原创；不包含参考站点/视频的代码、模型、贴图、字体、UI 或品牌素材。

一局约 **65–90 秒**：1 颗玩家弹珠 + 3 颗 AI 弹珠，在一条原创蛇形半管赛道上比赛。加速带、滚石、侧风与 AI 变速会不断改变局势。

## 效果展示

![发车倒计时：4 颗弹珠在原创峡谷赛道起点](shots/02-countdown-1920.png)

![加速带、滚石标记与名次面板](shots/05-boost-pad-1920.png)

![高空跟随视角：蛇形半管赛道与隧道拱门](shots/08-aerial-1920.png)

![比赛实况 GIF](shots/rolling-rush-race.gif)

10 秒完整 MP4（1920×1080，4.9 MB）：[`shots/rolling-rush-race.mp4`](shots/rolling-rush-race.mp4)

> 全部截图/视频来自真实 Chrome GPU（ANGLE / Intel HD 6000），非 mockup。更多证据见 [`shots/`](shots/) 与 [`shots/verify-report.json`](shots/verify-report.json)。

## 玩法

| 操作 | 键位 | 说明 |
| --- | --- | --- |
| 转向 | `A` `D` / `←` `→` | 左右修正线路；半管会自然把你推回中间 |
| 跳跃 | `Space` / `W` / `↑` | 沿赛道法线起跳，可越过滚石 |
| 俯冲 | `S` / `↓`（空中） | 空中下压，落地换一点速度 |
| 侧向冲刺 | `Q` / `E` | 左右瞬移式修正，冷却 3.4 秒 |
| 回到检查点 | `R` | 比赛中回到上一个检查点；结算页再按则重开 |
| 切换视角 | `C` | 追尾 / 高空跟随 |
| 开始 / 重开 | `Enter` / 按钮 | 开始页与结算页 |

- 按参考站映射：下坡动力来自重力与加速带，不设单独油门/刹车；`W/↑/Space` 跳，`S/↓` 空中俯冲。

- **加速带**：金色箭头贴片，压中后获得向前冲量 + 1.25 秒持续加速与尾迹；共 8 条。
- **滚石**：6 颗横向摆动的滚石，带地面警示环和漂浮标记；撞上会减速与弹开，玩家可以跳过去。
- **侧风**：每 15–23 秒随机刮起 3.2 秒侧风，方向随机，全场弹珠都会被推；HUD 会显示“侧风来袭”。
- **AI 变速**：三名对手会按各自节奏/车道行驶，并使用加速带、侧向冲刺与间歇冲刺；领先不保证稳赢。
- **检查点 / 出界**：3 个检查点 + 终点；飞出护栏或跌落会重置到最近检查点（时间不暂停，作为惩罚）。
- **结算**：显示名次、总用时、三个检查点分段、四名选手成绩（未完赛显示完成百分比）。

赛道为手写 Catmull-Rom 蛇形下降曲线：全长 2,014 个世界单位、终点在 1,904 处，含 S 弯、发卡弯、两处跳台、两处隧道式拱门、半管护栏与 110 单位长的终点缓冲区。

## 运行

无构建、无 `npm install`、无外部 CDN。依赖仅本地 `vendor/three.module.js`（three.js r180，MIT）。

```bash
cd threejs-marble-race
python3 -m http.server 8765
# 浏览器打开 http://127.0.0.1:8765/
```

需要支持 WebGL2 的桌面 Chrome / Edge；`file://` 会因 ES module CORS 无法加载，请用本地 HTTP 服务。触屏设备会显示左右/跳跃/俯冲按钮（触控为可选支持）。

固定种子（便于复现）：

```text
http://127.0.0.1:8765/?seed=12345
```

## 验证

```bash
./verify.sh
```

脚本会启动本地静态服务器、用 Playwright 驱动真实 Chrome，并检查：

- 开始页 → 倒计时 → 比赛 → 跳跃 → 转向 → 加速带/侧风 → 终点结算 → 重开 → 回到标题；
- 出界重置、`R` 回检查点、console 0 error、网络 0 外部请求；
- 1920×1080 截图 11 张 + 1280×720 布局图；10 秒 MP4 + 7 秒 GIF；
- FPS：**headful 1920×1080 = 59.5 FPS，P95 帧时间 18.6 ms**（多次运行 59.5–60.0 FPS；Intel HD 6000 / ANGLE OpenGL 4.1，76 draw calls / 58,088 triangles，loadavg ≈ 2.8–6.5）；headless 环境 rAF 被系统节流（空白页基线也只有 ~15 FPS），因此不作为玩法帧率结论。

最近一次完整报告：[`shots/verify-report.json`](shots/verify-report.json)。所有检查项均为 `true`。

## 目录

```text
threejs-marble-race/
├─ index.html / style.css      # 开始页、HUD、结算页（中文）
├─ src/
│  ├─ main.js                  # 渲染循环、输入、相机、测试钩子
│  ├─ track.js                 # 原创赛道曲线、半管网格、解析碰撞查询
│  ├─ race.js                  # 弹珠物理、AI、检查点、事件、结算
│  ├─ world.js                 # 低模峡谷、树/石、门架、拱门、弹珠外观
│  ├─ particles.js             # 尘土/火花/加速尾迹粒子池
│  └─ ui.js                    # DOM HUD 与结算 UI
├─ tools/verify.cjs            # Playwright 验收 + 截图/视频
├─ verify.sh                   # 一键验收
├─ shots/                      # 截图、GIF、MP4、验收 JSON
├─ vendor/                     # three.js r180（MIT）+ license
├─ TECH.md / CREDITS.md / docs/迭代记录.md
```

## 实现要点

- **自写球-赛道碰撞**，不依赖 cannon-es/rapier：球心投影到最近中心线样本，转成 `(s, u, h)` 局部坐标；半管截面 `H(u)=1.75·(u/5.6)²`，用解析法线做接触、反弹与滚动阻力，护栏和飞越边界单独处理。
- **固定步长 1/120**，最多 12 个子步/帧；球-球与滚石碰撞带冷却，避免粘滞和事件风暴。
- **逻辑/视图分离**：`Race` 拥有全部比赛状态，渲染层只读取；Playwright 可通过 `window.__game.simulate()` 以同一套物理快进，验收与演示共享规则。
- **性能**：无阴影贴图（弹珠用贴地软影）、环境用 Lambert、树/石/路桩实例化、赛道单网格、粒子池 900、UI 面板 10 Hz 刷新；1080p 60 FPS 目标在真实窗口达成。

## 已知限制

- AI 在玩家冲线时若尚未完成，会以“完成百分比”结算；没有继续模拟到全部冲线。
- 仅支持键盘 + 简易触控；没有音频、手柄、暂停、排行榜持久化或联机。
- headless Chromium 在本机被系统限制到 ~15 FPS，性能结论以 headful 为准；不同 GPU/浏览器需重测。
- 侧风与 AI 间歇冲刺是“可控变数”，不是强 rubber-band；领先仍需要稳定线路。

## 原创与许可

- 玩法研究参考：B 站 `BV1AcyYzoEnu`（技术探客，207 s）与体验地址 <https://marbledescent.co.uk>，2026-11-30 访问；只提取机制与交互语言，参考截图/录屏仅存 `/tmp`，未入库。
- 未复制参考站点/视频的代码、模型、贴图、字体、UI、文案、赛道数据或品牌名。
- three.js r180 (MIT) 本地 vendor，许可见 [`vendor/LICENSE-three.txt`](vendor/LICENSE-three.txt)；其余全部内容为原创/程序化生成。详见 [`CREDITS.md`](CREDITS.md)。
- 技术细节与复现命令见 [`TECH.md`](TECH.md)；改动/踩坑记录见 [`docs/迭代记录.md`](docs/迭代记录.md)。

任务：`T-20261130-008`（复刻 Three.js 弹珠下坡赛车）。
