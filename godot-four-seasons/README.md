# 四季山谷 · 昼夜与春夏秋冬（Godot 4.6 / GL Compatibility）

原创 3D 自然场景 vertical slice：山谷林间空地 + 池塘/溪流 + 木桥 + 石灯 + 树/岩石/花草 + 远山。
第三人称角色（WASD 移动、Shift 跑、鼠标环绕/缩放、J 斩击、K 起舞）；连续昼夜循环 + 手动时段；
春夏秋冬平滑过渡；晴/雨/雪/风天气；中文状态/切换面板；一键自动巡演（方便录视频）。
1280×720，Intel HD 6000 实测 59.7–80.8 FPS（`docs/perf.json`），0 第三方运行时依赖。

## 效果展示

![春 · 正午 · 晴](shots/01_spring_noon.png)

![夏 · 正午 · 阵雨（雨丝 + 涟漪 + 闪电）](shots/03_summer_noon_rain.png)

![冬 · 夜晚 · 雪（星空 + 石灯 + 积雪）](shots/08_winter_night_snow.png)

![自动巡演 GIF（春夏秋冬 / 昼夜 / 天气）](media/four-seasons-tour.gif)

完整巡演视频：[four-seasons-tour-13s.mp4](media/four-seasons-tour-13s.mp4)（13.5 s / 1280×720 / 30 fps / 7.9 MB）

更多 1280×720 截图（12 张）见 `shots/`：春/夏/秋/冬、黎明/正午/黄昏/夜晚、雨/雪/风、UI 面板、斩击动作。

> 角色说明：公开版本使用 **CC0 KayKit Rogue**（回退角色，见 `CREDITS.md`）。用户指定的私有 Tripo 角色因 Tripo 云端 7 天保留期到期（2026-12-09 删除）且本地 `/tmp` 已清空，**未能恢复**——
> 未花 credits 重新生成；私有角色接入逻辑已实现并验证（外部路径自动加载 + AABB 归一化 + 动作映射），但仓库/截图/视频中**不包含任何该 IP 资产或画面**。详见 `docs/TECH.md` §7。

## 运行

```bash
godot --path godot-four-seasons --resolution 1280x720          # 直接游玩
godot --path godot-four-seasons --resolution 1280x720 -- --autoplay   # 一键自动巡演（14 s，结束后退出）
```

首次导入 / 自测：

```bash
godot --headless --path godot-four-seasons --editor --quit
godot --headless --path godot-four-seasons --quit-after 600
godot --headless --path godot-four-seasons -s tools/smoke_four_seasons.gd      # FOUR_SEASONS_SMOKE_OK checks=374 failures=0
godot --path godot-four-seasons --resolution 1280x720 -s tools/perf_four_seasons.gd   # PERF_FOUR_SEASONS_OK
godot --path godot-four-seasons --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_four_seasons.gd  # FOUR_SEASONS_SHOTS_OK count=12
godot --path godot-four-seasons --resolution 1280x720 --fixed-fps 30 --write-movie /tmp/fs_tour.avi --quit-after 1500 -- --autoplay
bash godot-four-seasons/tools/build_media.sh /tmp/fs_tour.avi
```

## 操作

| 键/鼠标 | 作用 |
| --- | --- |
| `WASD` / 方向键 | 移动（相机相对方向） |
| `Shift` | 跑步 |
| 鼠标拖动 / 滚轮 | 环绕相机 / 缩放（3–12 m） |
| `1` `2` `3` `4` | 春 / 夏 / 秋 / 冬 |
| `Z` `X` `C` `V` | 黎明 / 正午 / 黄昏 / 夜晚（暂停自动昼夜） |
| `F` `G` `B` `N` | 晴 / 雨 / 雪 / 风 |
| `P` | 自动昼夜 开/关（默认开，一整轮 180 s） |
| `O` | 自动巡演（14 s，依次展示四季/昼夜/天气） |
| `J` / `K` | 斩击 / 起舞（动作期间不移动） |
| `H` | 隐藏/显示 UI |
| `R` | 重置为 春·晴·自动昼夜 |

UI 左侧面板同样可点选 时段/季节/天气/自动昼夜/自动巡演，并显示当前时段+时钟、季节、天气。

## 功能清单

- **原创 3D 场景**：程序化溪流/池塘（蜿蜒河道 + 池塘鼓包，水面正弦波/岸线/流动带/高光/涟漪/结冰）、木桥、2 座石灯（HDR 灯芯 + 光晕 + OmniLight）、18 棵树 + 10 灌木 + 24 岩石 + 7 远山、1700 草丛 + 80 花、水面/地形合并网格、投影条带 + 接触 AO。
- **昼夜**：0–24 h 连续循环（180 s/轮），6 关键帧（夜 0 → 黎明 6.2 → 正午 12 → 黄昏 17.8 → 夜 20.4–24）；日月轨迹、天空渐变、主光（太阳/月光）色温与能量、天光冷暖、补光、雾色/雾密度、曝光、星空/月亮、石灯/萤火虫/花瓣/落叶；投影条带随主光方向滑移（0.5 s 节流重建）。
- **四季**：权重过渡 1.4 s；春=嫩绿+粉花+花瓣雨+满花；夏=深绿+阵雨+夏季雷暴闪电；秋=金红+落叶+薄雾+偏金地表；冬=枯枝（shader discard 落叶）+积雪+结冰水面+雪天。
- **天气**：权重过渡 1.0 s；晴/雨/雪/风。雨=雨丝粒子 640 + 水面雨点涟漪 + 雾+闪电（夏）；雪=雪粒子 300 + 积雪/结冰；风=草/叶风摆增强 + 落叶/花瓣更多 + 雾略增。
- **角色**：外部私有 GLB 优先 → CC0 KayKit Rogue → 程序化低模旅人三级回退；统一 AABB 缩放到 1.72 m、脚底 y=0、xz 居中、朝向校正；动画映射 idle/walk/run/slash/dance；角色材质换成自算光照 shader（不依赖 GL 直射光）。
- **中文 UI + 自动巡演**：状态面板 / 14 个按钮 / 统计面板 / Toast；11 步 14.0 s 巡演覆盖四季 + 晴雨雪风 + 黎明/正午/黄昏/夜晚 + 昼夜流转快进。

## 性能（真实 GPU，`docs/perf.json`）

Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility / SubViewport 1280×720 / vsync off / 预热 75 + 采样 300 帧 / UI 可见 / loadavg 10.07 8.07 7.69：

| 状态 | 平均 FPS | P50 | P95 | P99 | dc | tris |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 春·正午·晴 | **80.8** | 12.31 ms | 14.91 ms | 18.62 ms | 74 | 35,531 |
| 夏·正午·雨 | **75.0** | 13.13 ms | 16.85 ms | 20.71 ms | 74 | 35,587 |
| 秋·黄昏·风 | **62.6** | 15.80 ms | 22.18 ms | 31.21 ms | 76 | 34,155 |
| 冬·夜晚·雪 | **59.7** | 16.20 ms | 23.84 ms | 31.59 ms | 75 | 34,197 |

目标 30 FPS+ / P95 ≤ 33.3 ms，四个状态均通过。共享构建机负载高时曾出现 OS 抢占尖峰（已重测；见 `docs/迭代记录.md`）。

## 文档

- [docs/TECH.md](docs/TECH.md)：复用/新做、架构、公式与参数、角色加载、GL fallback、私有模型阻塞、验收。
- [docs/迭代记录.md](docs/迭代记录.md)：逐轮改动、调参与证据。
- [docs/复刻来源与效果对照.md](docs/复刻来源与效果对照.md)：原创场景（非特定作品复刻）、需求→实现对照、许可边界。
- [CREDITS.md](CREDITS.md)：资产/工具/许可。
- [docs/perf.json](docs/perf.json)：性能原始数据。
