# 镜中雨 · Camera Rain Town

一个 Godot 4.6 / GL Compatibility 的 **2D 像素雨技术 demo**：雨只在相机视口里下，
相机移动时雨跟随并循环；石板有空间湿度（**6s 淋湿 / 40s 晾干**）、低洼处积水、
水花与扩散涟漪。**DEBUG 全景**里把整座原创像素小镇拉远，用黄色虚线相机框
直接证明「框内下雨、框外干」，旁边还有全局雨对比。

参考 B 站《独立游戏 | 雨是怎么下的》（UP 零号su，BV1F2ydzsEYU）的**技术/视觉语言**，
只做净室复刻：场景、角色、UI、美术、品牌全部原创，没有复制视频或作者游戏的任何素材。

## 效果展示

> **WIP**：任务（T-001）仍在验收中，以下为当前可运行版本的真实画面。

![相机限定雨](docs/shots/01_normal_rain.png)

![DEBUG 全景框内雨框外干](docs/shots/06_debug_camera_frame.png)

![低洼积水与涟漪](docs/shots/05_puddle_closeup.png)

10 秒演示：`docs/camera_rain_10s.mp4`（1280×720 / 30fps）与
`docs/camera_rain_10s.gif`（640×360 / 12fps）。

![演示 GIF](docs/camera_rain_10s.gif)

[完整视频（MP4）](docs/camera_rain_10s.mp4)

---

## 核心特性

- **相机限定雨**：CPU 动态 `ArrayMesh`，雨滴头/尾都夹在雨区矩形内；普通模式
  雨区 = 相机视口，全景调试 = 黄色虚线镜头框，全局对比 = 全镇。默认 800 基准密度，
  在 800×450 视图中约 **1169 条雨丝**，只占 1 个 draw call。无粒子节点。
- **空间湿度场**：1600×960 的镇子分 100×60 个 16px 格；淋到雨的格子按 `+1/6 每秒`
  变湿，离开雨区或停雨后按 `-1/40 每秒` 变干。6s 到 100%、40s 到 0%，淋湿/晾干
  时间可在 UI 里改，另带 ×6 快进演示。相机平移后会看到「旧区仍湿、新区开始湿」。
- **湿滑材质**：石板压暗约 44%、加饱和、冷色微高光、4 盏路灯的湿面镜面与竖倒影；
  低洼处出现灰蓝积水，带扩散环、雨点水花与灯光反射。
- **积水 mask**：400×240 低洼高度图（13 个盆地 + 噪声 + 道路沟），干湿切换时
  门槛抬高，浅水洼先消失、深水洼最后消失；干燥后水面完全消失。
- **水花 / 涟漪**：地面白色小水冠 0.30–0.40s；积水里的扩散环 0.6s 放大到约 1.2×
  （对照参考 30s 处的规则）。只在雨区与当前可见区域的交集内生成。
- **可开关雨幕**：屏幕空间斜向细纹 + 冷色薄雾，正好贴着雨区矩形；全局面板可开关。
- **中文 UI / 调试**：雨强、密度、风力、6s/40s、雨区模式、全景、雨幕、水花、热图、
  相机框、快进 ×6、重置；FPS、draw calls、雨区湿度、积水覆盖、雨区尺寸实时显示。
- **性能**：真实 GPU（Intel HD 6000）720p 平均 **92.3 FPS**、1080p 平均 **82.4 FPS**
  （VSync 关，默认 HUD）。

## 运行

```bash
godot --path godot-camera-rain-town
```

- 默认窗口 1280×720；世界层 640×360 最近邻放大 2×，UI 在 1280×720 原生分辨率。
- 1920×1080 截图用离屏 1920×1080，世界层 3×、HUD 1.5×。
- 目标环境 Godot 4.6 / GL Compatibility；Intel HD 6000 实测见上。

## 操作

| 操作 | 说明 |
| --- | --- |
| W A S D / 方向键 | 普通模式平移相机；全景模式移动黄色镜头框 |
| 鼠标左键/中键拖拽 | 普通模式拖动画面；全景模式拖动镜头框 |
| 滚轮 | 普通模式缩放（0.65–2.2×） |
| R | 开 / 停雨（停雨后地面仍湿，按 40s 曲线变干） |
| G | 雨区：相机限定 ↔ 全局雨（在全景里对比最直观） |
| B | 进入 / 退出 DEBUG 全景（普通模式不显示相机框） |
| H | 湿度 / 积水热图（蓝色=湿度，青色=积水 mask，细格=16px 湿度格） |
| V | 雨幕（屏幕空间斜纹薄雾） |
| F | 水花 / 涟漪开关 |
| K | 晾干快进 ×6（只加速湿度模拟，便于演示 40s） |
| T | 重置（干地、相机回中、相机限定、默认参数） |
| F1 | 隐藏 / 显示中文 UI |

左侧面板也可以完成以上全部操作；右下字幕层用于截图/视频，不受 UI 隐藏影响。

## 参数

| 参数 | 默认 | 范围 | 说明 |
| --- | --- | --- | --- |
| 雨强 | 0.90 | 0–1.20 | 雨丝透明度/条数权重，0 视为停雨 |
| 密度 | 800 | 120–900 | 以 640×360 视口为基准的雨丝数；随雨区面积缩放 |
| 风力 | -0.28 | -1–1 | 雨丝横向漂移；负值即参考里略向左斜的雨 |
| 淋湿 | 6.0s | 2–20s | 雨区内每格到 100% 的时间 |
| 晾干 | 40s | 5–120s | 离开雨区后到 0% 的时间 |
| 相机缩放 | 0.80 | 0.65–2.2 | 视口 800×450（默认）；雨量随面积变化 |
| 全景缩放 | 0.40 | 固定 | 640×360 视口显示 1600×900 世界，宽度铺满 |
| 雨丝 | 800 基准 / 1169 可见 | MAX 1800 | 动态 mesh，1 draw call |
| 水花 | 112/s（×雨强×面积） | 池 300 | 0.30–0.40s 生命周期 |
| 积水涟漪 | 34/s（×雨强×面积） | 池 300 | 0.6s，直径约 1.2× |
| 湿度网格 | 100×60 / 16px | 固定 | 任意与雨区相交的格子被淋到 |
| 积水图 | 400×240 / 4px texel | 固定 | 全局满湿覆盖 6.7%；默认机位约 15.2% |

## 验收

```bash
# 无头 smoke：边界 / 跟随 / 6s / 40s / 空间湿度 / 积水 / 全局雨 / 重置 / 中文 UI
godot --headless --path godot-camera-rain-town -s tools/smoke_camera_rain.gd
# → CHECKS 80
# → CAMERA_RAIN_SMOKE_OK

# 1920×1080 截图（10 张，写到 docs/shots/）
godot --path godot-camera-rain-town -s tools/screenshot_camera_rain.gd

# 720p / 1080p 性能探针（VSync 关）
godot --path godot-camera-rain-town --resolution 1280x720 -s tools/probe_camera_rain.gd
godot --path godot-camera-rain-town -s tools/probe_camera_rain_1080.gd

# 10s 视频（MP4 + GIF）
godot-camera-rain-town/tools/build_media.sh

# 一条龙
godot-camera-rain-town/tools/verify.sh
```

**已通过（2026-11-27，Intel HD Graphics 6000）**

- `CAMERA_RAIN_SMOKE_OK`（80 checks）
- headless 600 帧 / 真实 GPU 600 帧：0 `SCRIPT ERROR` / 0 `ERROR`
- 10 张 1920×1080 截图（`docs/shots/`）
- 10s MP4（5.7 MB）+ GIF（6.5 MB，640×360）
- `CAMERA_RAIN_VERIFY_OK`

### 性能实测（GL Compatibility，VSync 关，默认 HUD，1169 雨丝）

| 分辨率 | 平均 FPS | draw calls | 备注 |
| --- | --- | --- | --- |
| 1280×720 原生窗口 | **92.3** | 118 | `probe_camera_rain.gd`，300 帧 |
| 1920×1080 离屏 | **82.4** | 124 | `probe_camera_rain_1080.gd`，HUD 1.5×，300 帧 |

截图里的 HUD 使用 `Engine.max_fps = 60` 的实时值来避免截图阻塞造成的假低 FPS；
性能数字以上表探针为准。无 UI 世界层在 720p 下约 100–140 FPS。

## 目录

```
scenes/main.tscn          主场景（SubViewport 640×360 + WorldDisplay + HUD）
scripts/main.gd           构建/每帧/参数/输入/测试接口
scripts/camera_rig.gd     相机平移缩放、DEBUG 全景、虚拟镜头矩形
scripts/rain_field.gd     相机限定雨 mesh（边界夹紧、回收、风/密度）
scripts/wet_field.gd      100×60 空间湿度场 + 6s/40s
scripts/puddle_field.gd   低洼积水 mask / CPU 覆盖率
scripts/rain_splash.gd    水花 + 积水涟漪
scripts/camera_frame.gd   黄色虚线镜头框 + 标签
scripts/hud.gd            中文参数/统计面板 + 截图字幕层
shaders/ground.gdshader   湿滑/压暗/饱和/高光/积水/涟漪/灯反射
shaders/rain_veil.gdshader 雨幕
shaders/wet_debug.gdshader 湿度/积水热图
assets/art/               原创像素美术（make_art.py 生成，已提交）
tools/make_art.py         美术生成器（Pillow + numpy，仅构建期）
tools/smoke_camera_rain.gd / screenshot_camera_rain.gd / probe_*.gd
tools/video_camera_rain.gd / build_media.sh / verify.sh
docs/TECH.md              技术细节
docs/迭代记录.md           参考帧对照、假设、调参过程
docs/agency/              实现报告
```

## 已知边界

- 无音频（规格允许静音/程序化；未引入任何外部版权音频）。
- 没有玩家/NPC 角色；喷泉青蛙、鸭子和猫是原创小景。参考视频的角色/场景未被复制。
- 积水是美术低洼 mask，不是流体模拟；干燥时用门槛抬高近似「浅洼先干」。
- 2D 反射是风格化天空/路灯倒影，不是真实镜面反射。
- DEBUG 全景把湿滑显示裁剪在当前雨区内（`u_zone`），这是为了严格做到「框外干」；
  湿度数据本身仍在扩散/变干，移回镜头框会重新显示。
- 全局雨为对比模式，雨丝总数封顶 1800，故单位面积密度低于相机限定模式。
- 1920 截图里 HUD 为 1.5× 放大的 1280 设计，小字号会略软。

## 文档

- [技术说明](docs/TECH.md)
- [迭代记录 / 参考帧对照](docs/迭代记录.md)
- [来源与许可](CREDITS.md)
- 参考视频：<https://www.bilibili.com/video/BV1F2ydzsEYU>（仅技术分析，未复制素材）
