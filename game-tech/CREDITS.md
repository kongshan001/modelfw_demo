# game-tech · 许可与来源

> 本库**只包含文档/索引/模板**，不包含第三方代码、模型、贴图、音频、字体或参考视频帧。  
> 下面列出被**引用/链接**的第三方组件与许可边界；具体资产许可见 `game-assets/CREDITS.md` 与各源项目 `CREDITS.md`。

## 1. 引擎 / 运行时

| 组件 | 版本/来源 | 许可 | 使用方式 | 注意 |
| --- | --- | --- | --- | --- |
| Godot Engine | 4.6 stable | MIT | 所有 Godot 项目/代码链接 | 不复制引擎源码 |
| three.js | r180（本地 vendor） | MIT | Foliage Forge / threejs-water-clouds / threejs-top20-lab | 无 CDN；保留 `vendor/LICENSE-three.txt` |
| Blender | 3.4.1 / 4.2 | GPL | 资产后处理/预览/导出（工具） | 不复制 Blender 源码；输出资产按资产许可 |
| Tripo | CLI 0.11.2 / API v3 | 商业服务条款 | 原创参考图 → 生成 GLB | key 只走 `TRIPO_API_KEY`；生成物按服务条款 |
| MediaPipe | 0.10.9（Pose/Hand Landmarker） | Apache-2.0 | 动捕 fast-mode 复现 | 模型文件随 MediaPipe 分发，保留 notices |

## 2. 资产 / 字体

| 资产/字体 | 来源 | 许可 | 使用/署名 |
| --- | --- | --- | --- |
| KayKit Knight/Mage/Rogue/Rogue_Hooded | KayKit（`godot-garden/assets/models/kaykit/`） | **CC0-1.0** | 可商用/修改/再分发；不得用作者名义背书；CC0 不覆盖商标 |
| Khronos Fox | PixelMannen（模型）+ tomkranis / AsoboStudio / scurest（绑定/动画/glTF） | **CC0-1.0 + CC-BY-4.0** | 发布时必须保留 `game-assets/CREDITS.md` 的完整署名 |
| Tripo 跑车/卡丁车/风车 | 本项目原创参考图 + Tripo 输出 | 项目自有 + Tripo 服务条款 | 仅本项目及衍生；使用前确认条款 |
| 桃夭 / Foliage Forge 4 件 | 本项目原创 | Original (project-owned) | 可跨项目复用；二次修改注明来源 |
| Noto Sans SC / Noto Serif SC | Google | **OFL** | 子集化后仍保留许可；新增文案重新子集化 |
| Oxanium | 字体作者 | **OFL** | 数字/标题；随包保留许可 |
| 其他程序化美术 | 各项目 `tools/art_gen/` | 项目自有 | 无 AI 图像模型/外部图片（按项目 PROVENANCE） |

## 3. 工具 / 参考（不可商用或需确认）

| 工具/参考 | 许可/状态 | 在 game-tech 中的处理 |
| --- | --- | --- |
| **Action Forge** | 代码 © CGstuff，**闭源 Beta**；内置库动画 CC0（Quaternius）；导出受素材条款 | 只写实测/参数/坑；不复制代码/库资产；商业使用前确认条款 |
| **Mixamo 样例** | Adobe/Mixamo 条款；样例不得作为独立资产再分发 | 只在项目内做技术验证；`game-tech` 不提供资产/下载 |
| **Pose_AI 插件** | 许可未公开；本体无公开下载 | 只写“不可得/替代路径”；不伪造插件结果 |
| **ExMR / GVHMR / FootMR** | 教育/研究/非营利；衍生修改需开源且非商用 | 只写限制；不用于商业链 |
| **SMPL-X / SMPL / MANO** | 注册模型；不可随插件分发；商业需 Max Planck 许可 | 只写限制；不复制模型 |
| **Foliage 参考 `koerye/foliage-mass-prototype`** | **Non-Commercial Software License** | 只做功能层研究；未下载/复制/改写/再分发代码/资产/预设/UI/品牌 |
| **Vegetation Studio（Unity）** | 商业 Unity 资产 | **本仓库未使用**；不要把 Foliage Forge 写成 Vegetation Studio |
| **参考视频/游戏** | 版权归原作者 | 只研究抽象机制/视觉语言；参考帧只在 `/tmp`，不入库/不分发/不用于品牌 |
| **B 站/第三方 IP 派生测试** | 第三方 IP | 只在 `/tmp`；从未入库；`game-tech` 不引用素材 |

## 4. 媒体 / 工具链

| 工具 | 许可 | 使用 |
| --- | --- | --- |
| ffmpeg / ffprobe | LGPL/GPL（按构建） | GIF/MP4/抽帧/编码；不复制其源码 |
| yt-dlp | Unlicense（公共工具） | 参考视频下载到 `/tmp`；不提供参考素材 |
| Playwright | Apache-2.0 | 浏览器截图/交互/console 检查 |
| Pillow / NumPy | BSD / MIT | 像素采样/预览/拼版/结构图 |
| ImageMagick（可选） | ImageMagick License | 图像转换；按构建确认 |
| git / GitHub | 各自条款 | 提交/归档；仓库公开 |

## 5. IP / 商标边界

- 所有复刻项目只借鉴**抽象机制/视觉语言**；角色、场景、UI、图标、字体组合、文案、道具、VFX 具体形态、品牌名均为原创或 CC0/明确许可。
- 不使用参考游戏/作者的名字做提示词、品牌、商店页或 README 标题；CC0 只覆盖版权，不覆盖商标。
- 第三方 IP 派生测试（如有）只存在 `/tmp`，从未入库、不再分发、不进入任何项目资产。
- 本库不提供参考视频/游戏截图；README/结构图中的数字来自仓库文档，不使用参考画面。

## 6. 密钥 / 隐私

- 本库不含 API key、token、账号、会话 ID、内网地址；不复制 `~/.cc-connect/tasks` 的运行时数据。
- Tripo key 只从 `TRIPO_API_KEY` 环境变量/team secret 读取；不入库/日志/截图。
- 公开提交前跑 `grep -RInE 'ghp_|sk-|PRIVATE KEY|ou_|oc_' game-tech`；0 命中。

## 7. 复用署名建议

在目标项目 `CREDITS.md` 写：

```text
本项目的 <方案名> 参考了 game-tech/<ID>（来源任务 T-YYYYMMDD-NNN），
按文档重新实现；未复制第三方代码/资产。
```

涉及 KayKit/Fox/字体/three.js 等项目时，同时保留 `game-assets/CREDITS.md` 与原项目 `CREDITS.md` 的完整署名。
