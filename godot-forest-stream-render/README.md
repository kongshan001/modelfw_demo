# 溪湾 · 渲染对照 · Forest Stream

原创低模溪湾的渲染研究 Demo：**同一片场景、同一机位、同一参数**，按 `M` 在「纯模型」与「完整渲染」之间切换，直观看清材质、日光、树影、雾、光束、景深、溪水、火与风尘各自贡献了什么。

Godot 4.6 / Mobile (Vulkan) / 程序化几何与着色器 / 无外部模型贴图。

![Before / After](docs/shots/00_before_after_split_1920x1080.png)

## 效果展示

| 完整渲染（1920×1080） | 雾 · 光束（1920×1080） |
| --- | --- |
| ![full](docs/shots/01_full_wide_1920x1080.png) | ![fog beams](docs/shots/03_fog_beams_1920x1080.png) |

| 水面 / 焦散特写（1920×1080） | 火堆特写（1920×1080） |
| --- | --- |
| ![water](docs/shots/04_water_close_1920x1080.png) | ![fire](docs/shots/05_fire_close_1920x1080.png) |

10 秒演示（完整渲染 → 纯模型 → 水/火近景 → 雾光束收尾）：

![10s demo](docs/media/forest_stream_10s.gif)

[MP4 原片](docs/media/forest_stream_10s.mp4) · [纯模型 / 完整 3840×1080 全幅对照](docs/shots/00_before_after_3840x1080.png) · [真实窗口 HUD 截图（1280×720，57–59 FPS）](docs/shots/09_debug_window_1280x720.png)

## 运行

```bash
# 在仓库根目录
godot --path godot-forest-stream-render

# 或在项目目录
cd godot-forest-stream-render && godot --path .
```

默认 1280×720 窗口；可拉伸到 1920×1080。默认进入 **完整渲染**。

## 操作

- **M**：纯模型 / 完整渲染切换；也可点击底部模式徽标
- **R**：重置相机、模式、六层效果与日光
- **C**：隐藏 / 显示 HUD
- 左键拖拽：环绕相机；滚轮：缩放
- HUD 左下：雾 / 光束 / 景深 / 水 / 火 / 风尘六个分层开关；日光滑块（08:00–18:00）
- HUD 右上：实时 FPS、帧时间、draw calls、三角面数

## 两种模式

- **完整渲染**：暖色 DirectionalLight3D + 软阴影；天空/环境/深度雾；additive 伪体积光束与雾片；屏幕边缘径向模糊近似 DOF；溪水流动/泡沫/屏幕折射/解析反射/焦散；火苗/余烬/烟/暖光；草与树冠风摆、风动光尘；Filmic tonemap + 暖高光/冷暗部调色。
- **纯模型**：所有物体换为统一暖灰陶土材质，关闭阴影、雾、光束、DOF、水、火、风尘与后处理；保留同一几何、同一机位、同一日光方向。

## 渲染器说明（重要）

任务首选 GL Compatibility，但在本机 **Godot 4.6 + Intel HD Graphics 6000 / macOS** 上实测：
`gl_compatibility` 的 DirectionalLight3D / OmniLight3D **不产生直射照明与阴影**（最小复现场景中环境光可见、太阳灯能量 3.0 时地/盒仍为黑；同类 GL 项目截图也偏平）。同一场景切到 **Mobile / Vulkan** 后直射光与阴影正常。

因此本 Demo 交付使用 **Mobile (Vulkan)**，仍保持 GL 限制下所需的近似方案（伪体积光束/雾片、屏幕空间 DOF、无 SSR/体积雾）。完整证据、效果矩阵和参数见 **[docs/TECH.md](docs/TECH.md)**。

## 性能

真实 GPU：Intel Iris/HD Graphics 6000（i7-5650U，macOS），Vsync off，`Engine.max_fps=0`，SubViewport 离屏采样。详见 [docs/fps.txt](docs/fps.txt)。

| 场景 | 分辨率 | 平均 FPS | p95 帧时间 | draw calls | 三角面 |
| --- | --- | ---: | ---: | ---: | ---: |
| 完整渲染 | 1280×720 | **54.7** | 26.5 ms | 79 | 105.3K |
| 纯模型 | 1280×720 | **125.2** | 13.8 ms | 30 | 78.2K |
| 完整渲染 | 1920×1080 | **32.3** | 37.0 ms | 79 | 105.3K |

质量策略：宽度 < 1600 时 2× MSAA，≥1600 时关闭 MSAA；方向光阴影 1024 / 1 split；后处理 DOF 4 taps；草 2200、树 20。共享主机有负载波动（720p 历史 46.7–60.9 FPS）；T-004 加宽光束后透明 overdraw 增加，本次复测略低于历史峰值，但仍满足 30 FPS+。以 `tools/probe_forest_stream.gd` 的重复采样为准。

## 自测

```bash
# headless 600 帧：无 ERROR
godot --headless --path . --quit-after 600

# 冒烟：模式 / 分层 / 日光 / 重置 / shader 编译 / 无泄漏
godot --headless --path . -s tools/smoke_forest_stream.gd
# → checks=77 failures=0 / FOREST_STREAM_SMOKE_OK

# 真实 GPU 帧率
godot --path . --disable-vsync -s tools/probe_forest_stream.gd
# → FOREST_STREAM_FPS_OK

# 1920×1080 截图（真实 GPU，SubViewport）
godot --path . -s tools/screenshot_forest_stream.gd
# → docs/shots/01..06_*.png / FOREST_STREAM_SHOTS_OK

# 真实窗口 HUD 截图（1280×720）
godot --path . --resolution 1280x720 -s tools/screenshot_hud_window.gd

# 10 秒 30fps 源帧（再用 ffmpeg 编码）
godot --path . --fixed-fps 30 -s tools/capture_forest_stream.gd
# → /tmp/forest_stream_frames/frame_0000..0299.jpg
```

真实 GPU `--quit-after 300` 控制台 0 个脚本/着色器错误（已关闭 MoltenVK pipeline cache 写盘警告）。

## 资产与版权

- 场景、低模网格、材质、shader、UI 全部为本次任务原创程序化生成；未使用 `game-assets/` 或其他项目资产。
- 参考视频：B 站《AI生成好看的3D场景》（`BV1pAyWzeEHz`，UP 我胡一统YiTongHu）。仅用 `yt-dlp` 在 `/tmp` 抽 0/8/16/24/32/40 秒帧研究构图/光照语言；**未复制**其字节、资产、角色、UI 或品牌。
- 未见第三方运行时依赖；Godot 系统字体回退（PingFang/黑体）不打包。
- 详见 [CREDITS.md](CREDITS.md) 与 [docs/TECH.md](docs/TECH.md)。

## 目录

```text
scenes/main.tscn              主场景（运行时构建）
scripts/main.gd               主控：环境/日光/模式/分层/HUD 接线/工具 API
scripts/world_builder.gd      地形、溪水、桥、树、草、石、蘑菇、倒木、火堆底座、叶隙投影
scripts/fx.gd                 火/余烬/烟/光尘/伪光束/雾片
scripts/camera_rig.gd         环绕相机（阻尼、截图瞬移）
scripts/hud.gd                中文 HUD（模式徽标/分层/日光/FPS/按键）
scripts/mesh_lib.gd           程序化低模几何工具
scripts/post_fx.gd            屏幕后处理层
shaders/*.gdshader            12 个原创 shader（表面/树皮/树叶/草/水/焦散/火/光束/雾片/天空/后处理/陶土）
tools/                        smoke / probe / screenshot / window HUD / 10s capture
docs/shots/                   1920×1080 截图 + before/after 对照
docs/media/                   10s MP4 + GIF
docs/TECH.md                  渲染器决策、效果矩阵、限制与命令
docs/迭代记录.md              技术迭代与失败尝试
docs/agency/                  实现报告
```
