# 验收证据 / Validation evidence

本目录保存 2026-11-29 的可复现验收结果；临时 webm 与自动生成的验证视频在转码后已清理以控制体积。

| 文件 | 内容 |
| --- | --- |
| `web-check.json` | Playwright 全流程：**45 checks / 0 failures / 0 console errors / 0 console warnings**；含 4 类 × 3 预设、DOM 参数、随机、LOD、自动 LOD、画廊、GLB/JSON、headless FPS。 |
| `shots/` | 自动化（headless）1920×1080 与 1080×1920 证据截图。最终交付截图见 `../media/`（headful 60 FPS）。 |
| `fps.json` | headless FPS 样本与 renderInfo。 |
| `fps-headful.json` / `fps-headful.txt` | Headful Chromium + `--disable-frame-rate-limit --disable-gpu-vsync` 的真实 GPU FPS：1280×720 中位 242，1920×1080 中位 116。 |
| `fps-headful-uncapped-raw.log` | 未截断的原始 FPS 控制台输出。 |
| `capture-media.json` | 交付截图的 headful 捕获记录（HUD 58–60 FPS、三角面、尺寸）。 |
| `capture-video.json` | 交付视频的 headful 录制参数、raw 时长、转码起点与文件大小。 |
| `blender-check.txt` | Blender 4.2.9 导入：对象数、三角面、尺寸（Blender Z-up）、材质、UV/颜色属性。 |
| `godot-check.txt` | Godot 4.6 headless 导入：Mesh/surface/三角面/尺寸/UV/材质。 |
| `godot-preview-run.log` | Godot 预览场景截图运行日志（无 SCRIPT ERROR）。 |
| `playwright-tree-*.glb` / `playwright-seed.json` | 自动化运行实际下载的 GLB 合并/分部件与 JSON。 |
| `fallback-webgl2.png` | 强制禁用 WebGL2 时的中文降级说明截图。 |
| `ui-extra.json` / `gallery-restore.json` | 帮助弹窗、WebGL2 降级、画廊恢复测试。 |

## 复现

```bash
cd foliage-forge
PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/verify.mjs
PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/fps-headful.mjs
PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/capture-media.mjs
PLAYWRIGHT_MODULE=/path/to/playwright/index.mjs node tests/capture-video.mjs
```

Godot / Blender：

```bash
godot --headless --path godot-preview --import
godot --headless --path godot-preview -s tools/check_import.gd
godot --path godot-preview -s scripts/screenshot_showcase.gd
/Applications/Blender-4.2.app/Contents/MacOS/Blender -b --python tests/blender_check.py -- samples/tree-chunju-lod0-merged.glb
```

> Headless Chromium 的合成器路径约为 21–32 FPS；真实窗口（headful）在同一台 Intel HD 6000 上为 60 FPS（VSync 开）或中位 116/242 FPS（关 VSync）。两种口径均在报告与文档中注明。
