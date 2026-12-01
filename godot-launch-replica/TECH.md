# TECH · 灯湾旅店 / Lantern Bay Inn

> 任务：`T-20261201-006`（复刻 B 站 `BV1bNEy6pEtz`《我的游戏正式上线了！》的抽象玩法）
> 引擎：Godot **4.6 stable** · **GL Compatibility** · 1280×720 逻辑画布 · 无第三方运行时依赖
> `tech_refs`：GT-G01、GT-G02、GT-T01；`asset_ids`：kaykit-rogue / kaykit-knight / kaykit-mage / kaykit-rogue-hooded / khronos-fox / foliage-tree-chunju / foliage-bush-xiuqiu / foliage-rock-taiyan
> 参考拆解：`docs/参考拆解.md`；迭代与踩坑：`docs/迭代记录.md`；许可：`CREDITS.md`

## 1. 范围与 IP 边界

| 项 | 内容 |
| --- | --- |
| 参考 | B 站「我的游戏正式上线了！」shiloku，81.64 s，1920×1080/30fps，2026-06-12；游戏《梦境搁浅》Steam，轻度生存 + 旅店经营 |
| 只复刻抽象 | 采集/耕种/捕鱼 → 烹饪 → 旅店客人点单/上菜/结账/清洁；4 项生存状态；昼夜；羊皮纸 UI/圆形状态/圆形地图/世界内提示等信息层级 |
| 未实现（证据不足/超范围） | 船只航行、荷叶采集、牛/猪饲养、建造/室内家具、NPC 对话、石阵剧情、店员/分店、音频 |
| 原创 | 品牌「灯湾旅店」、全部代码/文案/数值/UI/程序化几何/材质/Shader/工具；CC0 角色与项目自有植被（见 CREDITS） |
| 平台例外 | 无。任务要求默认 Godot 4.6 + GL Compatibility；参考本身是低模风格化 3D，GL Compatibility 足够且更适合 Intel 集显 |

## 2. 复用与本任务新增

| 类别 | 内容 |
| --- | --- |
| `tech_refs` | **GT-G01**（扁平数组/共享材质/实例化/性能口径；本项目用 MultiMesh 批花草芦苇、共享 unshaded 材质、10Hz HUD）；**GT-G02**（RTS/经营闭环结构、HUD/输入优先级、峰值与预算口径；未复用其代码）；**GT-T01**（技能路由/验收/README 媒体流程） |
| 项目内复用 | `godot-marble-race`：SubViewport 截图/性能探针/Movie 帧采集/verify 脚本的流程模式（脚本重写）；`godot-garden`：`SystemFont` 中文字体回退与暖色程序化 Panel 风格（思路）；`game-assets/tools/import_asset.py`：资产复制与许可记录 |
| 直接复用 | Godot 4.6（MIT）；KayKit 4 角色（CC0）；Khronos Fox（CC0 + CC-BY 4.0）；Foliage Forge 树/灌木/岩石（项目自有）；系统字体（运行时不入库）；ffmpeg 仅媒体编码 |
| 真新做 | 纯逻辑 `InnSim`、主状态机、交互协议、客人 FSM、菜地/香草/鸡舍/鱼群/灶台/餐桌、弓箭射鱼、烹饪面板、四徽章 HUD/小地图/气泡/提示、程序化岛体/旅店/道具、湖面 Shader、昼夜、VFX 池、自动试玩机器人、smoke/截图/性能/采集工具、全部文档 |

## 3. 文件职责

| 文件 | 职责 |
| --- | --- |
| `scenes/main.tscn` + `scripts/main.gd` | 状态机 `title/playing/cooking/day_end/result`；天数、客人刷出、相机、输入、昼夜、VFX 接线、autoplay 钩子 |
| `scripts/sim.gd`（`InnSim`, RefCounted） | 纯逻辑：金币/食材/菜品/4 状态/天数/订单权重/价格/小费/胜负；无 Node，headless 可测 |
| `scripts/world.gd` | 岛体地形、湖面 Shader、旅店、露台餐桌、菜地、灶台、鸡舍、鱼群、花草 MultiMesh、灯笼、昼夜 |
| `scripts/player.gd` | CharacterBody3D：屏幕相对移动、冲刺、E 互动、按住左键瞄准水面射鱼、F 进食、bot API |
| `scripts/guest.gd` | 客人 FSM：入场→入座→点单→吃饭→付钱→离场/生气；KayKit 动画（Walking/Sit_Chair_Idle） |
| `scripts/crop_plot.gd` / `herb_patch.gd` / `chicken_coop.gd` / `fishing_spot.gd` / `cooking_station.gd` / `table_spot.gd` | 6 类交互对象，统一 `get_prompt()/is_available()/interact()` 协议，加入 `interactable` 组 |
| `scripts/ui.gd` | 中文 UI：标题卡、HUD（时间/金币进度/服务/4 徽章/快捷栏/小地图）、烹饪面板、打烊/结算、气泡、提示、flash、调试层 |
| `scripts/mesh_kit.gd`（`InnMesh`） | 顶点色低模构造器（盒/柱/锥/盘/屋顶/软粒子材质/贴地影）；sRGB→线性修正；双面渲染 |
| `scripts/assets.gd`（`InnAssets`） | GLB 加载、unshaded 材质改写、隐藏武器、程序化回退、动画查找、中文字体 |
| `scripts/vfx.gd` | 对象池：爆点粒子、飘字、水花环、箭矢；无每次新建 Node |
| `scripts/bot.gd` | 自动试玩：上菜 > 补菜 > 擦桌 > 备货 > 采集；与玩家共用交互 API |
| `shaders/water.gdshader` | 径向深浅、岸线泡沫、碎金、夜晚荧光 |
| `tools/` | smoke / screenshot / perf / capture / build_media / verify |
| `assets/shared/` | 8 个共享资产副本（见 CREDITS） |

## 4. 核心循环与数值

- 两天，单日 **150 s**（08:00→18:00），目标：两天结束（或健康归零提前结算）时 **金币 ≥ 150 且健康 > 0**。单局实测约 **5 分钟**（含开场/打烊/次日）。
- 客人：餐桌 3 张，单客 1 位；首单 4.5 s 后刷出，之后 **15 s（第 1 天）/ 13 s（第 2 天）** 一次（±2 s），最多 3 位活跃；打烊前 16 s 停止进客；耐心 **44 s**；用餐 **6 s**；生气离场心情 −7，服务成功心情 +4。
- 菜品：蔬菜汤（萝卜×2，12 金，饱食 +34）；香草烤鱼（湖鱼×1 + 香草×1，18 金，饱食 +44）；田园拼盘（番茄×1 + 鸡蛋×1，22 金，饱食 +52）。托盘上限 4；小费 = 心情 ≥55 时售价 ×18%。
- 食材来源：6 块菜地（浇水后 26 s 成熟，收获 2 个）；2 处香草（20 s 冷却，1–2 个）；鸡舍（12 s 一枚蛋）；3 处鱼群（8 s 刷新）；初始 萝卜4/番茄3/香草3/湖鱼2/鸡蛋2。
- 生存：饱食 −0.75/s；饱食为 0 时健康 −4/s；精力冲刺 −20/s、停下 +9/s；饥饿 <20 时心情 −0.12/s；进食恢复对应饱食并 +3 心情。健康归零立刻判负。
- 订单权重：第 1 天 汤45/鱼35/拼盘20；第 2 天 汤25/鱼40/拼盘35。
- 烹饪面板打开时**暂停日计时与客人耐心**（视频证据不足，按"看菜单不耗时"的休闲习惯推断；可在 TECH §9 的风险里复核）。

## 5. 操作与 UI（1280×720）

| 输入 | 行为 |
| --- | --- |
| `WASD/方向键` | 屏幕相对移动（相机 yaw 固定 45°） |
| `Shift` | 冲刺（消耗精力，带尘土 VFX） |
| `E` | 最近交互：浇水/收获/采香草/收蛋/烹饪/上菜/擦桌 |
| `按住左键 → 松开` | 站在湖边瞄准水面射鱼（落点半径 ≥7，玩家离岛心 ≥4.4） |
| `F` | 吃一份菜（优先饱食度最高的） |
| `1/2/3` | 烹饪面板选择菜谱 |
| `Enter` | 开始/继续/烹饪确认 |
| `Esc` | 关闭烹饪面板 |
| `R` | 结算后重开；`F3` 调试层（FPS/DC/状态） |

UI 位置（设计稿）：左上 18,16 状态卡（300 宽）；右上 966,16 操作提示；左下 18,606 四个状态徽章（76×96，环径 58）；底部 392,618 快捷栏（4×112×58）；右下 1092,532 圆形小地图 170；烹饪面板 184,96 / 912×528（左菜谱、中食材、右说明）；标题卡 64,100 / 478×500；结算 352,158 / 576×372。气泡与交互提示按世界坐标投影，带屏幕内夹取。

## 6. 视觉与渲染

- 参考为风格化低模 3D；本作坚持"程序化几何 + 共享材质"：岛体/旅店/道具全部由 `InnMesh` 生成 **顶点色 ArrayMesh**，一个共享 unshaded 材质，按面法线做假光照。
- **关键坑**：顶点色按线性空间写入，直接填 sRGB 十六进制会整体发白（首轮截图草地/屋顶变奶油色）；统一在 `InnMesh._shade()` 与地形里 `srgb_to_linear()` 后恢复正常。
- 三角面绕序：`add_disc/add_cyl 顶盖/add_quad` 的顺时针绕序在默认背面剔除下不可见，导致庭院/小路/桌面缺失；统一将顶点色材质设为 `CULL_DISABLED`（低模场景开销可接受），并在后续不依赖单面剔除。
- GLB：KayKit/Foliage 的 PBR 材质在本机 GL Compatibility 直射光下不可靠（仓库既有结论），统一替换为 **unshaded + 保留贴图/底色**；隐藏武器网格，角色缩放 0.72，狐狸 0.0065，树 0.82–1.05。
- 湖面：`water.gdshader` 径向深浅 + 岸线泡沫 + 网格碎金 + 夜晚荧光；不依赖深度纹理（GL SubViewport 下不可靠）。
- 昼夜：天空色 + 水 `night` uniform + 灯笼/窗户/睡莲 halo + UI 全屏色调叠加（第 2 天后 50%→90% 进入夜晚）；睡莲 6 朵发光 + 萤火虫粒子。
- 粒子/飘字/水花/箭矢全部对象池；粒子使用 **radial alpha + billboard** 软材质（首轮为实心方块，已修）。
- 反馈映射（无战斗的休闲经营）：**命中**=箭中鱼的水花环 + 爆点 + 飘字 + 轻震屏；**受击/受伤**=饱食为 0 时每 1.6 s 红色闪屏 + 震屏（健康持续下降）、客人流失红色闪烁；**拾取**=色点爆点 + "+N 食材"飘字；**技能/位移**=Shift 冲刺尘土 + 上菜金币/上菜特效；无音频（任务允许省略）。
- 中文字体：`SystemFont` 回退（PingFang SC/Hiragino/微软雅黑/Noto CJK），不随项目分发。

## 7. 性能

采样口径：**Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility / 1280×720 / vsync off / Engine.max_fps=0**；白天场景 3 位客人 + 完整 HUD；夜晚为第 2 天 17:20 湖景；预热 90 帧后按 **8 s** 采样。最终一次采样 loadavg **6.07 / 9.08 / 10.08**（共享机器）。

| 场景 | 采样帧 | avg | FPS | P95 | P99 | draw calls | 节点 | 图元 | 客人 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 白天（3 客人 + HUD） | 546 | 14.68 ms | **68.1** | 22.04 ms | 27.02 ms | 237 | 459 | 98,562 | 3 |
| 夜晚（第 2 天 17:20） | 546 | 14.67 ms | **68.2** | 22.38 ms | 27.36 ms | 247 | 459 | 98,608 | 3 |

- 结论：**平均 FPS ≥30、P95 ≤33.3 ms 达标**。多轮采样（loadavg 6–10）：白天 **59.6–68.1 FPS / P95 22.0–28.8 ms**，夜晚 **57.1–68.2 FPS / P95 22.4–27.3 ms**；`tools/verify.sh` 最终一次复跑为白天 66.0 FPS / P95 22.03 ms、夜晚 57.1 / 27.33 ms。发布前仍建议在空载机复测 P99 与全新进程首帧。
- 优化过程（实测）：
  1. **MSAA 2x → 0**：首测 720p 全场景只有 16–30 FPS；诊断脚本在"几乎隐藏全部内容"时 MSAA 开/关为 30.4 → 94.5 FPS，确认 Intel HD 6000 上 2×MSAA 是首要瓶颈。关掉后全场景白天 **59.6 FPS**。
  2. **湖面透明 → 不透明**：60×60 的半透明水面在 720p 覆盖大片像素；`ALPHA=1.0` 回到不透明队列，减少混合/排序开销。
  3. **KayKit 多网格身体合并为 1 个蒙皮主网格**：角色原本每个 12–15 个 MeshInstance3D；`SurfaceTool.append_from` 合并后每角色 1 个主身体网格（另有 2 个小件因不同 Skin 保留），蒙皮批次明显减少（诊断里"隐藏角色"曾把 55 → 90 FPS）。
  4. 花草/芦苇/睡莲用 MultiMesh；共享 unshaded 材质；HUD 10 Hz；气泡/提示按世界坐标投影、不重建 CanvasItem；粒子/飘字/水花/箭矢对象池。
- 未做：实时阴影（全部用贴地软影）、SSAO/Glow（Compatibility 限制）、LOD。当前图元 ~98k、dc ~235；若继续加内容，优先再压 UI dc 与角色材质分档。

### 诊断命令

```bash
godot --path . --resolution 1280x720 -s tools/perf_diag.gd   # 逐项隐藏 UI/水/角色/粒子测量
```

## 8. 验收命令与证据

```bash
cd godot-launch-replica
godot --headless --path . --editor --quit
godot --headless --path . --quit-after 600                  # 0 SCRIPT ERROR
godot --headless --path . -s tools/smoke_launch.gd          # 69 checks, LANTERN_BAY_SMOKE_OK / LAUNCH_SMOKE_OK
godot --path . --resolution 1280x720 -s tools/screenshot_launch.gd   # 10 张 1280×720
godot --path . --resolution 1280x720 -s tools/perf_launch.gd         # 白天/夜晚 8s 采样
godot --path . --resolution 1280x720 -- --autoplay --autoplay-quit   # 真实 GPU 完整一局
bash tools/build_media.sh                                   # 10s MP4 + GIF
```

- smoke **69/69**（启动/移动/冲刺/种菜/采集/鸡舍/射鱼/烹饪/客人上菜结账擦桌/生气离场/进食/打烊/第 2 天/胜负/重开/UI）。
- 截图 10 张：`shots/01_title.png … 09_result.png`（含 `04b_closeup` 细节）。
- autoplay 结果与性能数据见下方 §9 与 `docs/迭代记录.md`。

### 实测结果

| 项 | 结果 |
| --- | --- |
| 导入 / headless 600 帧 | 0 `SCRIPT ERROR` / 0 `ERROR` |
| smoke | **69/69**，failures=0，`LANTERN_BAY_SMOKE_OK / LAUNCH_SMOKE_OK` |
| 截图 | **10 张 1280×720**（`01_title … 09_result` + `04b_closeup`），`LANTERN_BAY_SHOTS_OK` |
| 媒体 | MP4 1280×720 / **10.0 s** / 3.6 MB；GIF 800×450 / 10.0 s / **4.6 MB**（≤8 MB） |
| 自动完整一局（headless） | `win=true gold=333 served=16 unhappy=0 health=100 mood=100 days=2 time_s=302.5 seed=18346`，exit 0，0 ERROR |
| 自动完整一局（真实 GPU） | **win=true，金币 352，服务 17 位，流失 0，健康 100，心情 100，302.9 s，seed 48524**，exit 0，0 ERROR（1280×720 窗口，最终构建） |
| 性能 | 多轮：白天 59.6–68.1 FPS / P95 22.0–28.8 ms；夜晚 57.1–68.2 FPS / P95 22.4–27.3 ms；dc 237/247；loadavg 6–10 |

> 说明：目标是 Intel 集显 30fps+；当前 P95 达标，但共享主机 loadavg ≈10，P99 偶发 45–50 ms。换空载机/发布前应复测。

## 9. 已知风险 / 限制

1. 视频没有完整一局的结算镜头；"两天/150 金/健康>0"是**推断**的目标结构，已在参考拆解标注。
2. 未实现（证据不足）：船只/荷叶/牛猪/建造家具/店员分店/NPC 对话/石阵剧情；室内仅作为外观，不进入。
3. 相机用正交而非参考的轻微透视；构图与可读性优先，未做像素级取色。
4. 客人入座动画直接播放 `Sit_Chair_Idle`，未做 `Sit_Chair_Down` 过渡；大帽子角色（法师）在某些角度会遮脸。
5. 自动试玩在单点卡住 >9 s 时会直接落到目标附近（仅 bot 路径），人类路径没有传送。
6. 无音频；无手柄/触控/存档/设置菜单。
7. 系统字体依赖 macOS 字体，换机/导出时需确认中文字体可用（可改为打包 OFL 子集）。
8. 水面为单层半透明平面，靠岸线泡沫遮盖接缝；换极端相机角度可能看到 beach 与水面的交叠。
9. 参考视频的像素抽色受压缩/光照影响，本作色板是"视觉语言近似"而非 1:1 取色。

## 10. 许可

见 `CREDITS.md`：KayKit 4 角色 CC0；Khronos Fox 模型 CC0 + 绑定/动画 CC-BY 4.0（需署名）；Foliage Forge 资产项目自有；其余代码/UI/文案/数值/几何/shader 原创；Godot MIT；无第三方运行时依赖。

---

## 11. T-008 美术整改（P0）技术档案 · 2026-12-01

> 任务：`T-20261201-008`（game-artist；父任务 T-006；依据 T-007 `docs/art-review/美术整改brief.md`）。
> 目标：按 brief P0 实施「暖光手绘玩具箱」表面/光照/比例/密度/UI/角色配件整改；不改玩法规则/数值/交互。
> 引擎/约束不变：Godot 4.6 stable · GL Compatibility · 1280×720 · Intel HD Graphics 6000 · 无实时阴影/SSAO/PBR 依赖。

### 11.1 新增文件与资产（全部原创，无参考素材）

| 文件 | 内容 | 许可 |
| --- | --- | --- |
| `assets/art/trim_env.png` | 1024² 手绘细节图集，4×4 格：灰泥/木/瓦/土/草/石/沙/布 ×2 变体（金属/玻璃第 16 格） | 项目自有（`tools/gen_art_textures.py` 程序化原创，seed 20261201） |
| `assets/art/ui_parchment.png` / `ui_panel.png` / `ui_panel_dark.png` / `ui_button*.png` | 羊皮纸、木框 9-slice、深色木/皮革、按钮 | 项目自有（同上） |
| `assets/art/ui_icons.png` | 1024² 图标图集，8×8；实际使用 24 个（4 状态 / 3 菜 / 5 食材 / 金币/锅/托盘/时钟/地图针/火/星/袋/杯/面包/奶酪/灯笼/弓） | 项目自有（同上） |
| `assets/art/ui_vignette.png` / `ui_grade.png` | 暗角 + 暖冷分级（CanvasLayer 2，不染 HUD） | 项目自有（同上） |
| `assets/fonts/LXGWWenKai-Medium-subset.ttf` | LXGW WenKai Medium 子集（1294 字符，559 KB），中文 UI | **OFL 1.1**（`assets/fonts/OFL.txt`；上流 v1.530；子集不改变许可） |
| `shaders/toon_env.gdshader` / `toon_flat.gdshader` / `toon_char.gdshader` / `flat_dark.gdshader` | 3 阶 toon / 顶点色 / 角色 / 近黑门洞 | 项目自有 |
| 玩家配件 / 客人身份道具 | 草帽、围裙、挎包、弓；酒杯、账本、鲁特琴、身份腰带 | 项目自有（程序化，`scripts/assets.gd`） |
| `tools/gen_art_textures.py` / `art_audit.gd` / `check_art_metrics.py` / `turntable.gd` / `make_compare.py` / `hero_shot.gd` / `art_probe.gd` | 资产生成 + 只读量化 + 转台/剪影 + 对比图 + hero | 项目自有 |

**未使用**：Blender/Tripo/生成式贴图模型/任何参考游戏资产。3D 仍为 T-006 的程序化几何 + CC0/项目自有 GLB；本轮的玩家/客人配件为原创程序化低模（约 100–800 tris/件），没有新增外部 3D 资产，因此没有 Tripo 环节。

### 11.2 渲染管线（P0-1）

- **图集与 UV**：`InnMesh` 生成 `UV = 世界尺寸 / tile_world_scale`、`UV2.x = 图集格号`；世界尺寸：灰泥 1.35m、木 0.75m、瓦 0.8m、土/草 1.3m、石 0.85m、沙 1.1m、布 0.8m、金属 1.0m。顶点色 RGB = 底色（sRGB→linear），**alpha = 顶点 AO**（顶面 1.0 / 侧面 0.84–0.98 / 底面 0.62–0.66）。
- **toon_env**：`ALBEDO = texture(trim, atlas(fract(UV))) × v_color × brightness(1.06) × macro(0.95–1.03)`；纹理 `pow(t, 0.78)` 提升中调；3 阶 `0.72 / 0.90 / 1.0`（smoothstep 0.22），冷暗部 tint `#d1dbff` × 32%，rim 6%，`night` uniform 把世界拉向蓝紫（`0.38/0.44/0.72 × lum`）。**不做实时阴影/SSAO/PBR**；fog 保留暖雾（density 0.0045）。
- **toon_flat**：小植被/作物/配件用顶点色同光向 toon；角色 `toon_char` 用 KayKit 1024 贴图 + 3 阶（0.76/0.90/1.0）+ rim + `night`，`ALPHA_SCISSOR_THRESHOLD=0.5` 保持不透明队列。
- **近黑门洞**：`flat_dark.gdshader`（`fog_disabled`）用于门板/门缝/把手底座，制造真正的深色核心；这是 Lmin 指标从 18.9 降到 0.5 的关键（**不是**靠全屏调色）。
- **方向接触影**：单一主光 `SUN_DIR=(-0.42,0.82,-0.46)`（屏幕左上→右下）；静态影 `InnMesh.add_shadow_ellipse` 合并为 **1 个 MeshInstance / 1 dc**，径向渐变 α 0.44、`#2a2433`，长轴 1.65×；角色/狐狸用同一方向的椭圆影（`blob_shadow`），共 4–5 dc。
- **画面分级**：`CanvasLayer 2` 放 multiply 暖冷 `ui_grade` + 黑 alpha 暗角 `ui_vignette`；`CanvasLayer 3` 才是 HUD，夜色不再染 UI。夜景由 toon/water 的 `night` uniform + 灯笼/窗户 halo 完成。
- **瓦/木/石细节**：瓦纹理 8 排 + 屋顶 7 道几何压条（明暗交替 `#dd8f68/#c4684a`）；木 5 板 + 3px 板缝 + 结疤；石 4 层错缝 + 3px 缝；灰泥 3px 裂缝 + 剥落斑；草大簇草叶 + 土斑；土大石/车辙/草根。所有格子无缝（3×3 wrap 绘制），2px 内缩防渗色。

### 11.3 环境造型/密度/构图（P0-2）

- **旅店重建**：footprint 3.4×2.4m，墙高 2.2m，四边檐口 0.5m，脊高 ~4.02m，坡度 35°；石基 0.28m、8 根木构（4 前柱 + 2 横梁 + 2 角柱）、5 竖板门（近黑门洞 + 金把手）、2 前窗 + 2 侧窗（2×2 蓝青玻璃 + 木框 + 花箱）、烟囱（石 + 烟粒子）、店招（木框 + 羊皮纸 + Label3D）、2 壁灯 + 3 灯柱、檐下暗带（假 AO）。世界宽 4.48m（含檐口）→ 屏宽 **405.6 px = 31.7%**；角色∶旅店世界高 **1∶2.09**。
- **18+ 微道具**：酒桶×4、木箱×3、麻袋×2、凳×3、土路/石阶、菜单牌、柴堆、水桶、锅架、香草串×2、晾鱼架、花盆×2、展示台×2（每台 6–8 件食物）、小栈桥；全部用同一图集合并为 **1 个 Props mesh + 1 个 Displays mesh**；新增 3 个碰撞盒（桶/箱堆）。
- **地面**：土路宽 0.9–1.15m，连接码头→旅店→菜地→灶台→鸡舍；庭院泥土地面 + 18 块路边石；草簇 2×~200、芦苇 84、花簇 7 处（白/奶油为主，粉 ≤10%，不再撒蓝花）；岸线岩石 6、睡莲 64 + 荷花 36 + 6 朵夜光睡莲。
- **构图**：相机正交 **10.35**、yaw 45°、pitch ≈41.7°；跟随目标 `player×0.55 + (-0.35, -0.55)`（把旅店留在画面左上，避免裁切）；标题相机 11.2。

### 11.4 角色/UI（P0-3 / P0-4）

- **角色**：KayKit 4 角色保留；`CHAR_SCALE=0.83`；玩家 1.98m（含帽）/ **屏高 104.2 px**（brief 104–112±5）；玩家配件：草帽（帽檐直径 0.86m、帽冠 0.25m）、围裙（0.37m 宽/带滚边）、挎包、弓；客人身份：酒杯（Knight）、账本（Mage）、鲁特琴（Bard，肩后）、身份腰带 `#c8564a/#7d6bb0/#5f9a6a`；入座 `Sit_Chair_Down` 0.28s → `Sit_Chair_Idle`，离席 `Sit_Chair_StandUp` 0.26s → Walk；玩家 `1H_Ranged_Shooting` / `Interact` 保留。
- **UI**：木框/羊皮纸 9-slice；24 图标；字体 LXGW WenKai Medium 子集（OFL）；正文 16–19、按钮 48–50、标题 28–50；HUD 面积 **15.7%**；文本对比：正文 7.94:1、muted 5.38:1、奶油/暗底 13.58:1、奶油/木按钮 6.77–8.36:1、绿大字 3.66:1、红大字 3.74:1；烹饪面板 860×500，纸面 >L80 **1.96%**；操作提示前 32s 后自动收起；夜间不再给 UI 叠色。

### 11.5 性能与量化（T-008 实测）

| 项 | 白天 | 夜晚 |
| --- | ---: | ---: |
| FPS / P95 / P99 | **69.9 / 19.83 / 22.38 ms** | **70.3 / 19.61 / 24.35 ms** |
| draw calls | **243** | **255** |
| prims | **93,205** | **93,991** |
| loadavg（共享机） | ≈5–7 | ≈5–7 |

**运行回归**：headless autoplay（T-008 最终构建，移除新增微道具碰撞后）`win=true gold=323 served=17 unhappy=0 health=100 mood=100 days=2 time_s=302.2 seed=71424`，exit 0；真实 GPU autoplay（最终构建）`win=true gold=345 served=16 unhappy=0 health=100 mood=100 days=2 time_s=313.5 seed=72085`，exit 0；T-006 基线 352/17/0、302.9 s，未回归（服务少 1 位、单局慢 ~10 s 为视觉道具/随机差异）。

美术门槛（`tools/art_audit.gd` + `tools/check_art_metrics.py`，全部 PASS）：

| 项 | after 值 | 目标 |
| --- | ---: | --- |
| 场景 L* p5 / p50 / p95 | 22.37 / **55.64** / 74.87 | 22–30 / 55–62 / 74–80 |
| >L82（昼 / 夜） | **1.97%** / 0.11% | ≤3% / ≤1% |
| Lmin（0.2%） | **0.49** | ≤8 |
| 平涂低方差（16×16，岛面） | **17.73%** | ≤20% |
| 角色屏高 / 世界高 | **104.2 px** / 1.98m | 104–112 px ±5 |
| 旅店屏宽 / 角色∶旅店高 | **31.7%** / 1∶2.09 | ≤32% / 1∶1.8–2.2 |
| HUD 面积 / 烹饪面板 >L80 | **15.7%** / 1.96% | ≤20% / ≤20% |
| 材质局部方差（木/墙/瓦/草/石） | 28.7–47.4 | >2.0（有表面） |

### 11.6 复现命令

```bash
cd godot-launch-replica
python3 tools/gen_art_textures.py                      # 重新生成 9 张原创贴图/图标
godot --path . --resolution 1280x720 -s tools/turntable.gd
godot --path . --resolution 1280x720 -s tools/hero_shot.gd
godot --path . --resolution 1280x720 -s tools/art_audit.gd
python3 tools/check_art_metrics.py docs/art-review/after/
godot --path . --resolution 1280x720 -s tools/screenshot_launch.gd
python3 tools/make_compare.py
bash tools/build_media.sh
```

### 11.7 T-008 已知限制 / 交给下一棒

1. **人工盲测 NOT ASSESSED**：材质 6 族可辨、图标 24px 可辨、玩家 3 特征/客人身份剪影的 3 人盲测需 art director/QA 用 `docs/art-review/after/silhouette_sheet.png`、`turntable_sheet_*.png` 与 25% 缩略执行；自动方差只是代理。
2. **角色仍是 KayKit 2.5–3 头身 + 原创配件**，不是 brief 的 4.5–5 头身原创玩家（L 包）；玩家世界高 1.98m（含帽）而不是 brief 文字里的 1.5m——这是为了同时满足 brief 的 104–112px 屏高与 1∶1.8–2.2 建筑比；已在 metrics 里量化。
3. **弓/围裙剪影**：草帽/兜帽/法师尖帽/骑士盔在纯黑剪影可辨；围裙在纯黑剪影内不外扩；弓在部分角度偏细。客人酒杯/账本/鲁特琴仅部分角度可见。
4. **阴影**：静态影是合批贴片（1 dc），不是实时阴影；在强光/浅色地面上对比偏轻；门洞黑核心使用 fog_disabled 的独立材质，是风格化深色，不是物理阴影。
5. **性能**：共享机 loadavg 5.5 下 P95 通过；P99 白天 45.5 ms 偶发；1080p、导出包、空载机未测（NOT ASSESSED）。
6. **UI/字体**：OFL 子集 1294 字符，覆盖当前文案；未来新增汉字需重新子集；导出机无 PingFang 也能显示。
7. **IP**：参考帧仍只存 `/tmp`；本轮没有使用任何参考游戏素材；新增全部原创/OFL；KayKit/Foliage 许可见 CREDITS。
