# CREDITS · 十层光影

## 运行时依赖

| 组件 | 版本 | 许可 | 来源 / 位置 |
| --- | --- | --- | --- |
| three.js | **r180** | **MIT** | 本地 `vendor/three.module.js`、`vendor/three.core.js`、`vendor/LICENSE-three.txt`；从仓库既有 `foliage-forge/vendor/` 复制；上游 <https://threejs.org> |

- 无 CDN、无网络请求、无第三方运行时库（没有 EffectComposer / UnrealBloomPass / SSAO / LUT / 字体/贴图包）。
- 无外部字体：UI 使用系统 `PingFang SC / Microsoft YaHei / Noto Sans SC / system-ui` 栈。
- 无音频素材。

## 原创内容

- **场景**：低模河谷、两岸地形、河流、瀑布、崖壁、远景渡槽、木桥、踏脚石、岩石、秋树、灌木、草丛、花、云、水边碎石；全部运行时程序化生成。
- **角色**：原创「小旅人」（草帽、芥黄外套、青绿围巾、背包、四肢枢轴）；不是参考视频的花生形角色，也没有护目镜/手持提灯等参考特征。
- **灯笼**：木柱吊灯（桥旁），程序化框架/玻璃/HDR 内核/点光。
- **代码**：十层控制器、自写后处理（深度 AO / 阈值+可分离高斯 Bloom / ACES + 黑位 / 调色+暗角 / FXAA-lite）、三机位过渡、中文 UI、Playwright 验收、像素差异脚本。
- **UI 文案/版式**：原创；没有复制参考的层名版式/图标/字体组合。

## 参考研究边界

| 项 | 说明 |
| --- | --- |
| 参考视频 | B 站 **BV1wKkCz7EGF**《AI做游戏  3D画面怎么做出高级感》，UP 做游戏的花生，2026-12-03，90.667 s |
| 研究内容 | 十层顺序、三处观察点、全关=环境光+顶光、分屏对比方法、每层一句话功能 |
| 未使用 | 参考的角色/场景/材质/贴图/UI/文案/音频/字幕/品牌/水印；没有下载或再分发其工程/资产 |
| 参考帧 | 仅 `/tmp/ref_lighting_layers/`，未入库、未进构建、未进宣传物料 |
| 参数 | 置顶评论参数与官方字幕需登录，未获取；我们的参数是按自己场景重新标定的，**不是参考的原值** |

## 工具（仅研究/验收，不是运行时依赖）

- `yt-dlp`（下载参考视频）、`ffmpeg`/`ffprobe`（抽帧、MP4/GIF）。
- Playwright + Chromium（headful、`--use-angle=gl`、真实 GPU 截图/性能/媒体）。
- Pillow + NumPy（逐层/动起来像素差异）。
- Python `http.server`（本地静态服务器）。
- 任务流程/门禁：`docs/workflows/game-replication-playbook.md`、`game-tech/GT-S03`、`GT-R14`、`GT-T01`。

## 许可结论

- 本项目代码、几何、材质、UI、文案、角色、截图、视频均为原创；three.js 为 MIT。
- 参考视频不是开源资产；只做机制/视觉语言研究，不复制其表达。
- 如需再分发本项目，请保留 `vendor/LICENSE-three.txt` 并注明 three.js r180（MIT）。
