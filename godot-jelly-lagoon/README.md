# 果冻泻湖岛 · Atoll Jelly（Godot 复刻）

**一块方形切割的马尔代夫绿松石色果冻泻湖微缩场景。** 用 Godot **4.6 / GL Compatibility** 复刻 B 站《震惊瘫坐？DeepseekV4.1Flash 1214生成的果冻泻湖岛》里的场景规格：方块边长 **5.2**、海平面 **1.3**、白沙泻湖深 **0.30** 向前角蓝洞倾斜、**8 座珊瑚礁**（脑珊瑚/枝状珊瑚/海扇）、后左角沙岛（沙滩环/茅草伞/躺椅/**8 棵椰子树**）、木板栈桥斜穿泻湖（两侧交错 **5 间别墅 + 末端 1 间大别墅**）、方块切面 **4 层糖果分层**（沙/贝壳层/焦糖/巧克力）、按日程运行的**水上飞机**、果冻下的**鱼群/鳐**。

> 来源：B 站 **BV1DvC9zcETc**（UP 豆沙Paste，2026-12-14，76.6 s）· 任务 **T-20261215-005**
> 原作是「单个自包含 HTML + 原生 WebGPU + WGSL」；本项目按团队默认引擎用 **Godot 4.6 GL Compatibility** 重做 3D 场景，**全部几何/材质/shader/UI 程序化原创**，无外部模型/贴图/字体/音频文件，无 CDN，无第三方运行库。参考帧只存本地 `/tmp`，未入库。
> 相关文档：[参考拆解](docs/参考拆解.md) · [TECH](docs/TECH.md) · [复刻来源与效果对照](docs/复刻来源与效果对照.md) · [迭代记录](docs/迭代记录.md) · [CREDITS](CREDITS.md)

## 效果展示

### 全景（1280×720，真实 GPU）

![全景：果冻泻湖岛](shots/01_overview.png)

### 切面分层（4 层糖果切面 + 分层图例）

![切面分层](shots/02_strata_cut.png)

### 夜晚（暖窗自发光 + 蓝洞/月光调色）

![夜晚全景](shots/10_overview_night.png)

### 12 秒自动演示

![12 秒自动演示 GIF](media/jelly-lagoon-godot-12s.gif)

[完整视频（MP4，12 s，1280×720，30 fps）](media/jelly-lagoon-godot-12s.mp4)

> 截图/视频来自真实 GPU（Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility），不是 mockup。
> 视频序列（`-- --autoplay`）：全景 → 切面分层 → 沙岛 → 栈桥别墅 → 水下珊瑚 → 果冻特写 → 水上飞机 → 全景。
> 截图里的 FPS 是录制瞬间读数，**不是性能结论**；性能见下方独立 probe。
> 其余证据图（共 14 张）：`shots/03_island.png`（沙岛）、`04_boardwalk_villas.png`（栈桥别墅）、`05_underwater_reef.png`（水下珊瑚）、`06_seaplane.png`（水上飞机）、`07_jelly_closeup.png`（果冻特写）、`08_param_panel.png`（参数面板）、`09_overview_dusk.png`（黄昏）、`11_cut_clean.png`、`12_wobble_a/b.png`（果冻晃动 A/B）、`13_reef_clean.png`。

## 快速开始

```bash
cd godot-jelly-lagoon
godot --path . --resolution 1280x720
# 自动演示（12 s 巡演后自动退出）：
godot --path . --resolution 1280x720 -- --autoplay
```

- Godot **4.6 stable**；`project.godot` 使用 **GL Compatibility**；1280×720 逻辑画布，`canvas_items` 拉伸。
- 无外部字体文件：中文 UI 用 `SystemFont`（PingFang SC / Hiragino Sans GB / Noto Sans CJK SC 等）运行时回退。
- 本机 Intel HD 6000 的 GL Compatibility 直射光/SSAO 不可用；场景材质全部为 **unshaded 自算光照**（沿用 GT-R17 的 fallback 思路）+ 接触阴影贴片；同时保留规范 `DirectionalLight3D` 节点便于换机复测，详见 [TECH §5](docs/TECH.md)。

## 操作

| 操作 | 说明 |
| --- | --- |
| 左键拖拽 / 滚轮 / 右键拖拽 | 环绕旋转 / 缩放 / 平移（自由机位） |
| 单击水面 | 果冻晃一下（阻尼涟漪 + 自动打开果冻晃动） |
| `1`–`7` 或右侧按钮 | 机位：全景 / 切面 / 沙岛 / 别墅 / 珊瑚 / 飞机 / 果冻 |
| `J` / `W` / `P` | 开关：果冻晃动 / 波浪 / 水上飞机日程 |
| `C` | 切面分层查看（低角度切面机位 + 分层图例 + 色带边界提亮） |
| `T` / `Space` | 自动巡演（相机缓慢环绕） |
| `L` | 时间 / 光照：白天 → 黄昏 → 夜晚（0.9 s 平滑过渡） |
| `U` / `H` | 数据面板收起 / 隐藏全部 UI |
| `R` | 重置默认（开关/参数/时间/机位） |
| 右侧滑条 | 果冻弹性 / 波浪高度 / 果冻通透 / 果冻高光 |

## 场景规格（按提示词落地）

| 提示词规格 | 本项目实现 |
| --- | --- |
| 方块边长 5.2，海平面 1.3 | 方块 x,z ∈ [-2.6, 2.6]（5.2），底面 y=0，海平面 `SEA_Y=1.3`，泻湖底 `FLOOR_Y=1.0` |
| 白沙泻湖深度约 0.3 | 泻湖中心实测水深 0.30（smoke 检查 ±0.025） |
| 向“前方角落”蓝洞倾斜 | 蓝洞中心 (1.90, 1.90)、半径 0.70、最深约 0.76；水面/沙底/鱼/鳐按深度着色 |
| 8 座珊瑚礁隆起 + 脑珊瑚/枝状/海扇 | 8 个解析隆起（高 0.11–0.14）+ 16 脑珊瑚 + 16 枝状珊瑚 + 12 海扇 + 16 礁石 |
| 后左角沙岛：沙滩环/茅草伞/躺椅 + 8 椰子树 | 岛心 (-1.48,-1.48)，干沙+湿沙环+草斑；8 棵弯干羽状叶椰树、3 茅草伞、4 躺椅、2 沙滩巾、8 贝壳、草簇 |
| 木板栈桥斜穿泻湖，5 间别墅两侧交错 + 末端 1 间较大别墅 | 栈桥 40 块木板 + 纵梁 + 14 立柱；5 间小别墅 side=+1/-1 交替，末端大别墅甲板/屋顶更大，带甲板小泳池与双灯笼 |
| 方块切面 4 层糖果分层（沙/贝壳/焦糖/巧克力） | `strata.gdshader`：y 边界 0.66 / 0.56 / 0.30（带起伏），沙粒/贝壳圆点/焦糖旋纹/可可碎粒；水层切面为半透明果冻 |
| 按日程运行的水上飞机 | 34 s 周期：停泊 3 s → 滑行起飞 → 绕场巡航 → 降落进场 → 降落停泊；15 点闭合 Catmull-Rom 路径 + 滚转/螺旋桨 |
| 果冻下方的珊瑚礁生物 | 3 群鱼 46 条（MultiMesh，黄/橙/青，顶点摆尾）+ 2 条鳐（顶点扇翼）+ 7 海星 |
| 视频 UI 抽象（布局/计数/日程） | 原创中文 HUD：标题、方块笔记 4 层色卡+计数、水上飞机日程、控制面板、分层图例、统计 |

## 性能（真实 GPU）

采样口径：**Godot 4.6 / GL Compatibility / Intel HD Graphics 6000 / OpenGL 4.1 / SubViewport 1280×720 / vsync off / 预热 75 帧 + 采样 300 帧**；loadavg `{ 5.61 7.27 8.06 }`；原始数据 [`docs/perf.json`](docs/perf.json)。

| 场景 | 平均 FPS | 平均 | P95 | P99 | Draw calls | 三角面 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 白天全景（UI 开） | **83.0** | 12.06 ms | **19.98 ms** | 32.69 ms | 114 | 55,222 |
| 白天全景（UI 关） | **76.6** | 13.06 ms | **19.97 ms** | 41.00 ms | 14 | 50,904 |
| 果冻特写（UI 关） | **67.2** | 14.88 ms | **20.54 ms** | 29.54 ms | 14 | 51,608 |
| 夜晚全景（UI 关） | **76.1** | 13.14 ms | **19.09 ms** | 24.99 ms | 16 | 51,708 |

- 全部 P95 ≤ 33.3 ms（30 fps 硬线），平均 67–83 FPS（同机另一次采样 70.7–81.3 FPS / P95 17.58–20.25 ms）。世界本体仅 14–16 draw calls（合并网格 + MultiMesh）；UI 开时 +100 dc（Godot Control 节点），仍在预算内。
- 网格量：地形 11,025 verts / 水面 7,225 verts / 道具合并 17,534 verts；三角形约 5.2 万。

## 验收证据

| 项 | 命令 | 结果 |
| --- | --- | --- |
| headless 600 帧 | `godot --headless --path godot-jelly-lagoon --quit-after 600` | 0 ERROR / 0 SCRIPT ERROR |
| smoke（179 项） | `godot --headless --path godot-jelly-lagoon -s tools/smoke_jelly_lagoon.gd` | `checks=179 failures=0` → `JELLY_LAGOON_SMOKE_OK` |
| 真实 GPU 截图 ×14 | `godot --path godot-jelly-lagoon --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_jelly_lagoon.gd` | `JELLY_LAGOON_SHOTS_OK count=14` |
| 真实 GPU autoplay | `godot --path godot-jelly-lagoon --resolution 1280x720 -- --autoplay` | 0 ERROR，`JELLY_LAGOON_AUTOPLAY_DONE frames=461 elapsed=12.42` |
| 12 s 视频 | Movie Maker（`--fixed-fps 30 --write-movie /tmp/jelly_lagoon.avi --quit-after 500 -- --autoplay`）→ `bash tools/build_media.sh /tmp/jelly_lagoon.avi` | 373 帧 / 12.0 s；MP4 8.8 MB；GIF 6.4 MB（680 px / 10 fps / 128 色） |
| 果冻晃动 A/B 差异 | `shots/12_wobble_a.png` vs `12_wobble_b.png`（同机位隔 12 帧） | mean 5.11，p95 18.0，Δ>4 像素占 8.78% |
| 一键回归 | `bash tools/verify.sh` | `VERIFY_OK` |

## 复现命令

```bash
cd godot-jelly-lagoon
godot --headless --path . --editor --quit                        # 首次导入
godot --headless --path . --quit-after 600                       # 启动回归
godot --headless --path . -s tools/smoke_jelly_lagoon.gd         # 179 项 smoke
godot --path . --resolution 1280x720 -s tools/perf_jelly_lagoon.gd       # 性能 → docs/perf.json
godot --path . --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_jelly_lagoon.gd  # 14 张截图
godot --path . --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/jelly_lagoon.avi --quit-after 500 -- --autoplay
bash tools/build_media.sh /tmp/jelly_lagoon.avi                  # AVI → MP4 + GIF
bash tools/verify.sh                                             # 一键全跑
```

## 目录结构

```text
godot-jelly-lagoon/
  project.godot / scenes/main.tscn
  scripts/
    main.gd          主控：环境/天空/后处理/自动演示/输入/状态导出
    diorama.gd       世界构建：地形/切面/水/椰树/礁/栈桥/别墅/海星/阴影/材质调色
    terrain_field.gd 高度场与布局常量（5.2 / 1.3 / 0.3 / 蓝洞 / 岛 / 8 礁 / 栈桥 / 4 层）
    mesh_builder.gd  程序化几何累加器（box/cylinder/ellipsoid/脑珊瑚/海扇/棱锥/星形…）
    seaplane.gd      水上飞机网格 + 34 s 日程 + Catmull-Rom 路径
    creatures.gd     3 群鱼 MultiMesh + 2 条鳐
    camera_rig.gd    轨道相机 / 7 机位 / 自动巡演 / 跟随飞机
    hud.gd           原创中文 HUD（标题/方块笔记/日程/控制面板/分层图例/统计）
    palettes.gd      白天/黄昏/夜晚 三套调色板 + 插值
    tex_factory.gd   192² 高度/水深贴图烘焙
    pal.gd           颜色工具（sRGB→linear）
  shaders/           sky / lit_lowpoly / terrain / water / water_side / strata / creature / shadow_blob / post_grade
  tools/             smoke / screenshot / perf / build_media.sh / verify.sh
  shots/             14 张 1280×720 真实 GPU 截图
  media/             12 s MP4 + GIF
  docs/              参考拆解 / TECH / 迭代记录 / 复刻来源与效果对照 / perf.json
```

## 复用 / 新做

- `tech_refs`：**GT-R03**（风格化水面：深度色阶 / 泡沫 / 高光 / 透明浅水思路）；**GT-R17**（Godot GL Compatibility 直射光失效 → unshaded 自算光照、天空 shader、接触 AO/阴影贴片、ACES/glow/屏幕后处理 fallback）；**GT-R02**（Voronoi/干涉焦散思路，简化为解析光网）；**GT-T01**（README 媒体/验收流程）。
- `asset_ids`：**无**。未使用 `game-assets/` 的任何模型/贴图/字体；全部程序化生成。
- 真新做：地形高度场 + 方块切面 strata shader、果冻水面（顶点弹性模态 + 点击涟漪 + 切边亮带）、方块切面水层、水上飞机日程路径、鱼群/鳐顶点动画、中文 HUD、自动演示、smoke/截图/性能/媒体工具。
- 复用方式：只复用公式/思路/参数口径，**没有复制**其他项目的代码文件或素材。

## 已知限制

- 与参考视频相比：无 WebGPU 原作的流体/软体模拟细节；珊瑚/椰树/别墅为低多边形程序化造型（非写实）；未做参考视频里的水母/海鸥/手机竖屏幕间。
- 参考视频只拿到 640×360 全片 + 1280×720 前 ~10 MB（约 64 s 可解码帧）做研究；时间码与色值为抽帧估计（见参考拆解）。
- 本机 GL Compatibility 阴影/SSAO 不可用：使用接触影贴片 + 顶点/片元自算光照；换 Forward+/Mobile 可切回真实灯影但需重新调光。
- 性能数据采集时主机 loadavg 6–8（共享机器）；数字是实测值，同机复测可能波动。
- worker 自测：未派独立 QA / 美术复评（本任务由 game-engineer 角色完成并自测）。
