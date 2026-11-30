# CREDITS — Rolling Rush

## 运行时依赖

| 组件 | 版本 | 许可 | 位置 / 来源 |
| --- | --- | --- | --- |
| three.js | **r180** | MIT | `vendor/three.module.js`, `vendor/three.core.js`, `vendor/LICENSE-three.txt`；从本仓库 `threejs-water-clouds/vendor/` 复制（上游 <https://threejs.org>） |
| 浏览器/WebGL2 | — | — | 目标桌面 Chrome / Edge；无框架、无构建工具、无 CDN |

没有 cannon-es / rapier / ammo 等物理库；弹珠与赛道碰撞为原创解析实现。

## 原创内容

以下全部由本项目代码在运行时生成或手写，未使用外部模型/贴图/字体/音频：

- 赛道中心线、半管截面、护栏、裙边、加速带贴花、检查点/终点门架、隧道拱门；
- 四颗弹珠的几何、程序化 Canvas 旋涡纹理、玩家标记与贴地影；
- 峡谷地形、树/石/路桩实例化、远山、天空 GLSL、雾、粒子（尘土/火花/尾迹/彩带）；
- 中文 HUD、开始页、结算页、事件横幅、进度条、AI 名称（琥珀/青瓷/夜蓝）与配色；
- 品牌/工作名 **Rolling Rush / 滚珠冲刺**。

系统字体（PingFang SC / Microsoft YaHei / system-ui）仅通过 CSS `font-family` 回退使用，不随项目分发字体文件。

## 验证工具（不随游戏运行）

| 工具 | 许可 | 用途 |
| --- | --- | --- |
| Playwright（本机 `~/node_modules/playwright`） | Apache-2.0 | 真实 Chrome 交互、截图、视频、console/网络检查 |
| ffmpeg / ffprobe | LGPL/GPL（按构建） | WebM → MP4 / GIF、尺寸与时长检查 |

## 参考研究（只做机制层）

| 来源 | 使用方式 | 边界 |
| --- | --- | --- |
| B 站 **BV1AcyYzoEnu**《有趣的ThreeJS弹珠赛车小游戏》，UP 技术探客，207 s，<https://b23.tv/CADUUWM> | 观看机制/交互语言 | 未下载/再分发视频；未复制画面、音乐、模型、UI、文案或品牌 |
| <https://marbledescent.co.uk>（Marble Descent，2026-11-30 访问） | Playwright 实际试玩，记录控制、相机、检查点、HUD 信息与“变数少”的缺点 | 未复制其代码/模型/贴图/字体/UI/赛道/品牌；参考截图/录屏只在 `/tmp/marble-recon/`，未入库、未进构建、未进 README |

采用的控制动词（steer/jump/dive/dash/restart）与“下坡弹珠+检查点+排名”属于玩法机制；具体实现、视觉与内容均为原创。参考站使用雪地、红/蓝管、专属字体和深蓝/黄色 UI；本项目使用黄昏峡谷、珊瑚/青绿半管、奶油沙道和自有深紫/金色 UI，未复制其版式。

## 研究依据

- `docs/workflows/game-replication-playbook.md`（净室复刻、证据门禁、README 媒体规则）
- `game-tech/INDEX.md` → `GT-T01`（技能路由/任务交付流程）
- `threejs-water-clouds/TECH.md`、`threejs-water-clouds/verify.sh`（three.js r180 本地 vendor 与 Playwright 验收模式）
- `.claude/skills/threejs-scene-setup`、`threejs-materials-lighting`、`game-ui-ux`

## 备注

- 无生成式图像/模型资产；无第三方音频。
- 页面 favicon 为内联 SVG data URI。
- 参考站的一局时长约 1.5 分钟；本项目 headful 测试局 1:16.5（种子 9161；含验收脚本的人工跳跃/转向干扰，非最优成绩），目标 1–1.5 分钟。
