# CREDITS — PRISM VESSEL

## 运行时

| 组件 | 版本 / 来源 | 许可 | 使用方式 |
| --- | --- | --- | --- |
| three.js | **r180**，本地 `demo/vendor/three.module.js` + `three.core.js`，上游 <https://threejs.org> | **MIT**（见 `demo/vendor/LICENSE-three.txt`） | WebGL2 渲染器、RT、ShaderMaterial、DataTexture；无 CDN/无网络请求 |

## 原创

- 代码：`demo/src/main.js`、`shaders.js`、`noise.js`、`index.html`、`style.css`、`tools/verify.cjs`。
- 视觉：5 组 SDF 玻璃体（八面体/球/环/六棱柱/薄柱）、烟噪图集、三套调色板、黑镜地板、泛光/ACES 合成、暗室环境。
- UI/品牌：**PRISM VESSEL / 棱镜容器**、参数面板、FOV/配色/交互文案。
- 所有几何、纹理、颜色、字体组合、UI 版式均为本项目原创；无外部模型/贴图/音频/字体。

## 参考（只做抽象研究，未复制）

| 参考 | 作者/来源 | 使用边界 |
| --- | --- | --- |
| B 站 **BV1mF1ozBEeH**《AI & Three.js & 3D 每日精选 Top 20（第30期）》**Top 19** | UP **Web3D朋友圈**；原作者 **Luis Bizarro / @LuisBizarro** | 只提取“玻璃包烟 + 黑镜房间 + 指针扰动”的抽象视觉语言；未下载/反编译/复制其 WGSL/JS/几何/色板/模型/贴图/字体/UI/品牌。参考视频与抽帧只在 `/tmp/top20-recon/`，仓库 0 参考帧。 |
| `threejs-water-clouds`（本仓库） | T-20261119-005 | 复用“半分辨率 HDR 全屏 pass + ACES”的工程模式；没有复制其代码/资产。 |
| `threejs-marble-race`（本仓库） | T-20261130-008 | 复用 three.js r180 vendor（MIT）与 Playwright 验收/截图结构；没有复制其游戏代码/资产。 |
| `foliage-forge`（本仓库） | T-20261129-001 | 参考 headful 录屏 + ffmpeg MP4/GIF 的验收路径；未使用其生成器/资产。 |

## 开发/验收工具（不随运行时发布）

| 工具 | 许可/说明 |
| --- | --- |
| Playwright + Chromium | Apache-2.0；headful 真实 GPU 截图/交互/FPS/录屏 |
| ffmpeg / ffprobe | LGPL/GPL（按构建）；MP4/GIF/抽帧/尺寸校验 |
| Python `http.server` | PSF；本地静态服务器 |
| yt-dlp | Unlicense；参考视频下载到 `/tmp` |
| macOS Vision（`VNRecognizeTextRequest`） | 系统框架；仅用于本地 OCR 研究 |
| macOS / Intel HD Graphics 6000 | 性能测试设备；ANGLE OpenGL 4.1 |

## 许可结论

- 运行时代码只有 three.js（MIT）+ 本项目原创代码。
- 无第三方代码/模型/贴图/音频/字体/参考帧入库；运行时 0 外部请求。
- 参考作者/UP 的名称只出现在研究记录与拆解表中，不作为本项目品牌、商店页或宣传语。
- 如复用本项目代码/参数，请在 `CREDITS.md` 注明来源任务 **T-20261201-003** 与 `game-tech/GT-R14`。
