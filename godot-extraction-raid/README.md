# 残响中继站 · Afterwave Relay

原创 2D 俯视角「搜打撤」vertical slice：蓝调时分潜入停播十一年的第七中继站，搜刮器材、避开或击破三种守卫，在信号衰减前从南侧升降台撤离。阵亡或超时只丢当局背包；器材柜、回响点与升级永久保留。

- **Godot 4.6**，GL Compatibility，逻辑分辨率 **1280×720**（可拉伸到 1920×1080）。
- 纯 GDScript / 程序化矢量绘制，**无第三方运行时依赖**，无外部贴图/模型/音频。
- 单局 5 分钟；撤离点 01:30 后或搜完 2 个箱子激活；站入升降台 3 秒完成撤离。
- 6×4 背包、9 类战利品、3 种敌人 FSM、3 项永久升级、`user://` 存档、小地图、暮色光照 shader。
- **2D SDF 手电筒 + 软阴影潜行视野**（T-20261215-004）：手电光锥按距离场 Ray Marching 实时投出近实远柔的半影；`F` 开关手电影响敌人侦测范围，墙体/掩体/箱子后的软阴影可藏身；`F2` 可 A/B 切回旧暮色 shader，`F3` 查看 SDF/可见度调试视图。

> 原创声明：本作只使用「搜打撤」这一通用玩法循环；名称、世界观、地图、角色、图标、UI、文案、数值均为本项目原创（见 [CREDITS.md](CREDITS.md) 与 [docs/复刻来源与效果对照.md](docs/复刻来源与效果对照.md)）。未复制任何具体游戏的角色/UI/Logo/素材。

## 效果展示

### 2D SDF 手电软阴影（T-20261215-004）

| 手电光锥（木箱/基座投出软阴影） | 墙角近实远柔半影 |
| --- | --- |
| ![SDF 手电光锥](docs/shots/stealth_01_beam_1280x720.png) | ![墙角半影](docs/shots/stealth_02_corner_penumbra_1280x720.png) |

| 潜行暴露 HUD（手电开/关 + 暴露条） | SDF 距离场调试视图（F3） |
| --- | --- |
| ![潜行暴露](docs/shots/stealth_08_stealth_detected_1280x720.png) | ![SDF 调试](docs/shots/stealth_04_sdf_debug_1280x720.png) |

- **10 秒 SDF 手电演示 MP4（1280×720 / 30fps）**：[docs/stealth_demo.mp4](docs/stealth_demo.mp4)
- **GIF（720 宽 / 10fps / 5.9 MB）**：[docs/stealth_demo.gif](docs/stealth_demo.gif)

![SDF 手电演示 GIF](docs/stealth_demo.gif)

- 全部 12 张 SDF 截图：[docs/shots/](docs/shots/) `stealth_01..12`（光锥 / 墙角半影 / 关灯 / SDF / 可见度 / 原始光锥 / A-B 暮色 / 潜行暴露 / 潜行隐蔽 / 交火 / k48 硬边 / k6 松软）

### 基础玩法（T-20261214-002）

![行动地图：第七中继站](docs/shots/02_map_1280x720.png)

| 交火：猎犬 / 哨兵 / 守夜人 | 6×4 网格背包 |
| --- | --- |
| ![交火](docs/shots/04b_combat_1280x720.png) | ![背包](docs/shots/05_backpack_1280x720.png) |

- **10 秒实机 MP4（1280×720 / 30fps）**：[docs/extraction_demo.mp4](docs/extraction_demo.mp4)
- **GIF（800 宽 / 10fps / 6.2 MB）**：[docs/extraction_demo.gif](docs/extraction_demo.gif)
- 全部 9 张 1280×720 截图：[docs/shots/](docs/shots/)（基地 / 地图 / 搜箱 / 交火 ×2 / 背包 / 撤离 / 成功结算 / 阵亡结算）

![演示 GIF](docs/extraction_demo.gif)

## 跑起来

需要 Godot 4.6（本机实测 `4.6.stable.official.89cea1439`）。

```bash
cd godot-extraction-raid
godot --headless --path . --editor --quit   # 首次导入
godot --path .                              # 1280×720 窗口
# 或
godot --path . --resolution 1920x1080       # 1920 窗口，逻辑画布仍是 1280×720
```

没有外部模型/贴图/音频依赖；地图、角色、图标、光效都在运行时生成。

## 核心循环

```
行动大厅（器材柜 / 3 项升级 / 回响点 / 任务简报）
  ↓ 部署行动
第七中继站（05:00）
  ├─ 搜补给箱：按住 E 0.85 秒，把装得下的物资放进 6×4 背包
  ├─ 交火：拾音猎犬 / 调频哨兵 / 主控守夜人；FOV 受墙体遮挡，警觉会传给 260px 内友军
  ├─ 潜行：手电光锥按 2D 距离场投软阴影；F 关灯降低侦测范围（×0.55），躲在墙角半影/掩体后可避免被发现
  ├─ 撤离点：01:30 后或搜完 2 个箱子激活；站入南侧升降台 3 秒 → 撤离成功
  └─ 阵亡 / 超时 → 行动失败
  ↓ 结算
成功：回响晶片 → 回响点；其余物资 → 器材柜（满了按单价溢出折现）
失败：当局背包全部遗失；器材柜、回响点、升级不变
  ↓
返回大厅，升级后再次部署
```

## 操作

| 输入 | 作用 |
| --- | --- |
| `W A S D` / 方向键 | 移动 |
| 鼠标 | 瞄准（手电光锥朝向鼠标） |
| `F` | 开关手电（关灯：敌人有效侦测范围 ×0.55；HUD 显示 手电●开/○关） |
| `F2` | A/B 切换光照：SDF 手电软阴影 ↔ 经典暮色 shader |
| `F3` | 循环调试视图：关 / SDF 距离场 / 360° 软阴影可见度 / 原始手电光锥 |
| 鼠标左键 | 射击（hitscan，12 发弹匣 / 84 备弹，按住连发） |
| `R` | 换弹（1.25 秒；空弹匣开火会自动换弹） |
| `Shift` | 冲刺 0.16 秒，冷却 1.0 秒，冲刺期间短暂无敌 |
| 按住 `E` | 搜索 68px 内的补给箱（0.85 秒；松手或走远清零） |
| `Tab` / `I` | 打开 / 关闭背包（打开时暂停世界与行动计时） |
| `Esc` | 关闭背包 / 结算页返回基地 |
| 背包内 `方向键` / `WASD` / 鼠标 | 选择格子 |
| 背包内 `U` / `Enter` | 使用急救凝胶（回复 45 生命） |
| 背包内 `X` / `Delete` | 丢弃整组物资（掉在脚边，0.6 秒后可自动拾回） |
| 大厅 / 结算 `Enter` | 部署 / 再次部署 |

- 丢弃的物资生成世界拾取物；靠近自动拾回，背包满时留在地上。
- 撤离无需按键：站入激活后的升降台 3 秒即可。

## 内容

### 战利品（9 类）

| 物品 | 稀有度 | 价值 | 占格 | 堆叠 | 说明 |
| --- | --- | ---: | --- | ---: | --- |
| 回响晶片 | 普通 | 22 | 1×1 | 8 | 撤离时自动兑换为回响点 |
| 急救凝胶 | 普通 | 26 | 1×1 | 3 | 背包内使用，回复 45 生命 |
| 漆包铜线 | 普通 | 36 | 1×1 | 5 | 材料 |
| 真空管 | 精良 | 78 | 1×1 | 3 | 材料 |
| 镉镍电池组 | 精良 | 88 | 1×1 | 2 | 材料 |
| 母带磁带 | 精良 | 96 | 1×1 | 3 | 材料 |
| 便携示波器 | 稀有 | 168 | 2×1 | 1 | 占两格 |
| 蓝色信号芯 | 稀有 | 232 | 1×1 | 2 | 材料 |
| 主控母盘 | 绝密 | 470 | 2×2 | 1 | 占四格，价值最高 |

- 稀有度颜色：普通 `#9aa6c4`、精良 `#5fe3c0`、稀有 `#ffb86b`、绝密 `#ff7aa8`。
- 9 个补给箱（3 个精英箱）分布在 4 个搜刮区：A 播音室（2）、B 器材库（3）、C 电池仓（2）、D 塔基机房（2）。
- 每次搜箱抽 2–3 次；精英箱保底至少一件稀有及以上；装不下的物资留在箱内，腾出空间后可再搜。

### 敌人（3 种，FSM：巡逻 → 警觉 → 追击 → 攻击 → 硬直 → 死亡）

| archetype | HP | 速度 | 侦测（×0.86 暮色） | 攻击 | 备注 |
| --- | ---: | ---: | ---: | --- | --- |
| 拾音猎犬 `hound` | 58 | 126 | 255 → 219 | 近战 14，前摇 0.45s | 直冲、绕行 |
| 调频哨兵 `gunner` | 72 | 94 | 350 → 301 | 单发弹丸 9，前摇 0.58s，弹速 610 | 保持约 245px 中距、横向绕行 |
| 主控守夜人 `warden` | 185 | 102 | 430 → 370 | 三连发 8×3（间隔 0.12s）/ 近战 18 | 精英，守塔基机房，弹速 670 |

- 视野受墙体/掩体/箱子射线遮挡；T-20261215-004 起额外用与手电 shader 同构的 SDF 软阴影可见度判定——躲在墙角半影深处（`vis<0.35`）即使射线擦边也算隐身；关手电时有效侦测距离 ×0.55。丢失视线 3.2 秒后回到巡逻。
- 前摇有红色瞄准线/近战扇形、枪口亮点；警觉有 `!` 与脉冲圈；受击有闪白、击退、血条。
- 一只敌人进入警觉会唤醒 260px 内仍在巡逻的友军。
- HUD 左上新增潜行面板：手电开关状态 + 隐蔽/警戒/暴露 + 暴露条（20Hz 刷新）。

### 基地与升级

| 升级 | 效果 | 3 级价格 |
| --- | --- | --- |
| 器材柜扩容 | 器材柜 +6 格（20 → 38） | 110 / 210 / 350 |
| 急救凝胶配额 | 每局初始急救凝胶 +1（1 → 4） | 70 / 150 / 250 |
| 发射器校准 | 脉冲发射器伤害 +3 / 级（17 → 26） | 130 / 230 / 370 |

- 回响点来源：回响晶片（面值）、器材柜溢出折现、回收器材柜全部器材。
- 存档：`user://afterwave_save.json`（升级/回收/撤离/阵亡后写入）；重开后保留。
- 大厅可直接回收器材柜（全按单价换成回响点），再买升级或部署。

## 验证

```bash
cd godot-extraction-raid

# 首次导入
godot --headless --path . --editor --quit

# 1) 600 帧无 ERROR
godot --headless --path . --quit-after 600

# 2) headless smoke（286 项 = 原 210 + SDF/潜行 76）
godot --headless --path . -s tools/smoke_extraction.gd
# 末行：EXTRACTION_SMOKE_OK checks=286 failures=0

# 3) 真实 GPU 1280×720 截图（旧 9 张）
godot --path . --resolution 1280x720 -s tools/screenshot_extraction.gd
# 末行：EXTRACTION_SHOTS_OK count=9

# 3b) 真实 GPU 1280×720 SDF 手电/半影/调试/A-B/潜行截图（12 张）
godot --path . --resolution 1280x720 -s tools/screenshot_stealth.gd
# 末行：EXTRACTION_STEALTH_SHOTS_OK count=12

# 4) 真实 GPU 自动演示完整一局（20 项）
godot --path . --resolution 1280x720 -s tools/autoplay_extraction.gd
# 末行：EXTRACTION_AUTOPLAY_OK

# 5) 10 秒 30fps 源帧（300 帧）→ MP4 / GIF
godot --path . --resolution 1280x720 --fixed-fps 30 -s tools/capture_extraction.gd
ffmpeg -y -framerate 30 -i /tmp/extraction_frames/frame_%04d.jpg \
  -c:v libx264 -pix_fmt yuv420p -crf 20 -preset medium -movflags +faststart \
  docs/extraction_demo.mp4
ffmpeg -y -i docs/extraction_demo.mp4 \
  -vf "fps=10,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" \
  -loop 0 docs/extraction_demo.gif

# 5b) SDF 手电演示 10 秒源帧 → docs/stealth_demo.mp4 / .gif
godot --path . --resolution 1280x720 --fixed-fps 30 -s tools/capture_stealth.gd
# 末行：EXTRACTION_STEALTH_VIDEO_FRAMES_OK frames=300
ffmpeg -y -framerate 30 -i /tmp/stealth_frames/frame_%04d.jpg \
  -c:v libx264 -pix_fmt yuv420p -crf 20 -preset medium -movflags +faststart \
  docs/stealth_demo.mp4
ffmpeg -y -i docs/stealth_demo.mp4 \
  -vf "fps=10,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" \
  -loop 0 docs/stealth_demo.gif

# 6) 真实窗口性能 → docs/perf.json
godot --path . --resolution 1280x720 -s tools/perf_extraction.gd
```

本机实测（Intel Core i7-5650U / Intel HD Graphics 6000，共享 macOS 主机）：

- 首次导入 0 ERROR；600 帧 headless 0 ERROR / 0 WARNING。
- `EXTRACTION_SMOKE_OK checks=286 failures=0`（原 210 项 + T-20261215-004 新增 76 项）。
- 真实 GPU 截图：旧 9 张 + SDF 手电 12 张（1280×720）；10 秒 1280×720/30fps MP4（1.51 MB）+ GIF（720 宽/10fps/5.87 MB）。
- 真实 GPU autoplay 完整一局 20/20 通过，0 ERROR。
- **性能（1280×720，vsync off，loadavg 6.57）**：行动交火场景 **avg 51.04 FPS / median 53.95 / P95 28.46 ms / 1% low 25.93 FPS / draw calls avg 200（max 230）**；基地大厅 avg 68.09 FPS。对比父任务（旧暮色 shader，loadavg 5.24）：avg 52.88 / P95 27.71ms；仍满足 ≥30fps 与 P95 ≤33.33ms。详见 [docs/perf.json](docs/perf.json)。
- 完整原始日志：[docs/verification.txt](docs/verification.txt)；算法拆解：[docs/参考拆解.md](docs/参考拆解.md)；实现细节：[docs/TECH.md](docs/TECH.md) §17。

## 项目结构

```text
godot-extraction-raid/
├── project.godot
├── scenes/main.tscn            # 只挂 main.gd 的 Node2D
├── scripts/
│   ├── main.gd                 # 基地/行动/结算状态机、光照接线（SDF/暮色 A/B + F/F2/F3）、demo API
│   ├── sdf_field.gd            # 2D SDF 距离场（62 障碍矩形 EDT，384×240）+ CPU 软阴影可见度
│   ├── game_state.gd           # 回响点 / 器材柜 / 升级 / 统计 + user:// JSON 存档
│   ├── items.gd                # 9 类战利品、稀有度、箱子权重
│   ├── inventory.gd            # 6×4 网格、堆叠、2×1/2×2 占格、使用/丢弃
│   ├── raid_rules.gd           # 5:00 / 激活条件 / 3 秒撤离 / 超时
│   ├── station_map.gd          # 程序化地图数据 / 碰撞 / 静态美术 / 灯光锚点
│   ├── player.gd               # WASD、鼠标瞄准、hitscan、换弹、冲刺、绘制
│   ├── enemy.gd                # 3 archetype + FSM + 视野遮挡 + 前摇/血条/闪白
│   ├── enemy_bullet.gd         # 敌方弹丸（射线墙体 + 线段命中）
│   ├── loot_chest.gd           # 确定性掉落 + 按住 E 搜索 + 剩余物资
│   ├── extraction_zone.gd      # 升降台状态、脉冲与倒计时环
│   ├── pickup.gd               # 丢弃后的地面拾取
│   ├── fx.gd                   # 曳光/粒子/浮字/环/弧/残影池
│   ├── hud.gd                  # HUD + 小地图 + 撤离倒计时 + 受击红边
│   ├── backpack_panel.gd       # 6×4 背包 UI（Tab 暂停）
│   ├── base_screen.gd          # 行动大厅（简报 / 器材柜 / 升级 / 部署）
│   ├── result_screen.gd        # 成功 / 失败结算
│   ├── crosshair.gd            # 屏幕准星（后坐力扩散）
│   ├── ui_theme.gd             # 色板、系统 CJK 字体、切角面板、文本/条形
│   └── item_art.gd             # 9 个原创矢量小图标
├── shaders/sdf_flashlight.gdshader # 2D SDF 安全圆步进 + k·h/t 软阴影手电 + 调试视图（默认）
├── shaders/dusk_overlay.gdshader # 单 pass 暮色 + 灯池 + 瞄准锥 + 扫描带（F2 A/B 保留）
├── tools/
│   ├── smoke_extraction.gd     # 286 项 headless 验收（原 210 + SDF/潜行 76）
│   ├── screenshot_extraction.gd
│   ├── screenshot_stealth.gd   # 12 张 SDF 手电/半影/调试/A-B/潜行截图
│   ├── autoplay_extraction.gd
│   ├── capture_extraction.gd
│   ├── capture_stealth.gd      # 300 帧 SDF 手电演示
│   └── perf_extraction.gd
├── docs/
│   ├── TECH.md
│   ├── 迭代记录.md
│   ├── 参考拆解.md              # 视频/课程算法拆解（时间码/公式/参数/差异）
│   ├── 复刻来源与效果对照.md
│   ├── verification.txt        # 验收原始输出
│   ├── perf.json               # 性能采样（含父任务对比）
│   ├── agency/T-20261214-002.md / T-20261215-004.md
│   ├── shots/                  # 9 张基础截图 + 12 张 stealth_*.png（1280×720）
│   └── extraction_demo.mp4 / .gif、stealth_demo.mp4 / .gif
├── CREDITS.md
└── README.md
```

## 实现取舍

- **逻辑 / 视图分离**：`game_state / inventory / raid_rules / items` 为纯 RefCounted，不依赖场景树；smoke 直接实例化测试。
- **一次性预烘焙地图**：2400×1500 的程序化静态地图先渲染到 SubViewport，再烘焙成单个 `ImageTexture` 的 Sprite2D（约 100+ 地图绘制命令 → 1 个精灵）；headless 或烘焙失败时回退到实时 `_draw` 节点。
- **单 pass 暮色 shader**：不用 `PointLight2D` 多 pass；一个全屏 pass 同时处理暗色遮罩、3 个最近灯池、玩家径向光、瞄准锥、撤离点光、暗角、移动扫描带与颗粒。无纹理采样。
- **SDF 手电软阴影**（T-20261215-004）：`station_map` 的 33 墙 + 20 掩体 + 9 箱 → 384×240 有符号距离场纹理（Felzenszwalb EDT，约 0.32–0.76s 构建）；shader 在光锥内做安全圆 Ray Marching（默认 32 步，`k=12`），`res=min(res,k·h/t)` 产生近实远柔半影；光晕 120→200px 渐隐窗 + 区域步进控制开销；旧 `dusk_overlay` 保留 F2 A/B；距离场分辨率/步数/`k`/半角/射程可调。
- **镜头 1.25×**：角色与掩体在 1280×720 下更清晰；光照 shader 的 UV 按 `VIEW_SIZE / zoom` 换算。
- **HUD 20 Hz 重绘 + 独立准星**：降低 draw calls；准星单独每帧绘制以保持跟手。
- **离屏裁剪**：敌人/补给箱按相机距离（880px）每 0.12 秒切换可见性，AI 照常运行。
- **反馈层**：射击后坐（枪身后移 + 准星扩散）、相机 trauma 震屏（角度/位移叠加正弦，实时衰减）、命中闪白 0.14s、命中飞溅粒子 + 扩散环、浮动伤害/拾取文字、击杀环、冲刺残影、受击红边。
- **命中判定**：玩家 hitscan 射线（mask 1|4）；敌人弹丸手动步进 + 墙体射线 + 线段-圆判定。

## 已知限制

- 无音效/音乐；面向键鼠，无触控/手柄。
- 中文 UI 使用系统 CJK 字体（PingFang / Hiragino Sans GB / Noto Sans CJK / 微软雅黑回退），未打包字体；无 CJK 字体的系统会回退。
- 只有一张手工布局地图（4 区 + 中庭 + 南侧升降台）、固定 9 箱 / 8 敌；无随机地图。
- 敌人 AI 为直接转向 + 碰撞滑动 + 侧向避障，无寻路网格；复杂凹角可能绕行不完美。
- 默认 SDF 手电光照是屏幕空间 2D 方案：手电/光晕按距离场投影与软遮挡；灯池/撤离光只做衰减叠加不投影。`F2` 可切回旧 `dusk_overlay`（无投影）。距离场绑定当前固定地图，换图需重建。
- 手电 shader 32 步默认在 Intel HD 6000 上约 51 FPS（loadavg 6.57）；更低负载可用 `demo_set_quality("low")`（192×120 / 16 步）。
- 参考视频/课程抽帧仅本地保存，未入库（见 `docs/参考拆解.md`）。
- 武器/护甲无变种；弹药只在开局发放；敌人不掉落物资。
- 丢弃物资 0.6 秒后会在脚边自动拾回（若背包有空位）。背包打开时世界与撤离倒计时一起暂停。
- 存档为直接覆盖写（非原子）；损坏 JSON 会按空档启动（已在测试中覆盖）。

## 版权与来源

所有程序化美术、物品/敌人/区域名称、UI 与文案均为本项目原创；只借鉴「搜打撤」通用玩法循环。详见 [CREDITS.md](CREDITS.md) 与 [docs/复刻来源与效果对照.md](docs/复刻来源与效果对照.md)。
