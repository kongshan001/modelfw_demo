# 铁穹无垠 · 无限地图机甲巡弋（MECHA INFINITE）

**纯代码程序化原创 3D 无限地图机甲游戏**（Godot **4.6 / GL Compatibility**，1280×720，中文 UI）。
分块流式台地无限地形 + 白/红/青翼刃机甲（第三人称追尾镜头、加力冲刺残影、喷跳）+ 过热机炮/追踪导弹 + 三种敌机波次 + HUD/雷达 + `--autoplay` 自动演示。
**无外部模型 / 贴图 / 音频 / 字体文件，无第三方运行时依赖。** 全部网格、材质、天空/云海/发光、UI 均由 GDScript + 自写 `.gdshader` 运行时生成。

> 原创声明：本作只借鉴公开参考视频（今日头条 7719016281650790962）的**抽象视觉语言**（无限台地云海、白红青翼刃机甲、金环塔/水晶/岩拱、追尾相机与 HUD 版式）。
> **没有**使用原视频的标题、地名、Logo、文案、模型、贴图、音频或画面；参考帧只存本地 `/tmp/mecha_infinite_ref/`，未入库。详见 [CREDITS.md](CREDITS.md)、[docs/复刻来源与效果对照.md](docs/复刻来源与效果对照.md)。

## 效果展示

![标题：铁穹无垠 + 环门与机甲](shots/01_title.png)

![无限地形远景：环门塔、云海、浮岛、台地](shots/03_vista_infinite.png)

![战斗 HUD：机炮命中、击毁计分、敌机与雷达](shots/05_combat_hud.png)

| 机甲特写 | 加力残影 |
| --- | --- |
| ![机甲特写](shots/02_mecha_closeup.png) | ![加力残影](shots/08_mecha_boost.png) |

- **15 秒实机 GIF**：![演示 GIF](media/mecha-infinite-demo.gif)
- **完整 15 秒 MP4（1280×720 / 30fps）**：[media/mecha-infinite-demo.mp4](media/mecha-infinite-demo.mp4)
- 全部 12 张 1280×720 截图（标题 / 特写 / 远景 / 环门 / 战斗 / 爆炸 / 三种敌机 / 加力 / 参数面板 / 损毁 / 暂停 / 干净远景）：[shots/](shots/)

> 截图与视频来自真实 GPU（Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility），不是 mockup；视频为 `--autoplay` 录制。
> 截图/视频中的 FPS 数字是录制瞬间读数，**不是性能结论**；性能见下方独立采样。

## 快速开始

需要 Godot **4.6**（本机实测 `4.6.stable.official.89cea1439`）。

```bash
cd godot-mecha-infinite
godot --headless --path . --editor --quit      # 首次导入/注册 class_name
godot --path . --resolution 1280x720           # 正常游玩
godot --path . --resolution 1280x720 -- --autoplay   # 自动演示（前进/瞄准/射击/导弹/加力）
```

## 操作

| 输入 | 动作 |
| --- | --- |
| `W A S D` | 相对镜头移动 / 转向（机甲朝移动方向） |
| 鼠标 | 转动视角 / 准星瞄准（点击开始后捕获鼠标） |
| 左键 | 机炮（≈11.7 发/秒，连续射击会过热锁死，冷却到 35 以下恢复；双臂双炮收敛到准星锁定的敌机） |
| 右键 | 追踪导弹（45 范围伤害，冷却 0.85s，弹药 8，自动回补） |
| `Shift` | 加力（按住持续加力耗能；按下瞬间触发 0.42s 冲刺 + 蓝色残影，冷却 1.6s，消耗 14 能量） |
| `空格` | 喷跳（短暂升空 8m，冷却 1.4s） |
| `Esc` / `P` | 暂停 / 继续 |
| `R` | 重新部署（重开） |
| `Q` | 暂停/标题界面返回标题或退出 |
| `F3` | 参数 / 性能面板（块/池/节点/FPS/dc/三角面） |
| `Enter` / 鼠标左键 | 标题界面开始；损毁界面重新部署 |

## 核心特性

### 1. 无限地图（真正流式生成 / 回收）
- **96m 分块**，每块 16×16 格地形 + 确定性特征（金环塔 30% / 蓝瓦亭阁 36% / 青色水晶簇 42% / 岩拱 28% / 1–2 个浮岛）+ 针叶/阔叶树与岩石（全局 3 个 MultiMesh）。
- 玩家周围 **5×5（半径 2）固定 25 槽**：跨块时按距离排队，每 2 帧最多构建 1 块；离开视野的块回收进空闲槽并重建，**节点数永久固定 85、存活块恒为 25、内存有界**。
- 地形 = FastNoiseLite 低频台地噪声 + 高频细节，再经 `11m` 阶梯量化（`smoothstep(0.88,1.0)`）形成台地/悬崖；按坡度与生物群系噪声着色（草/岩/雪）。
- 确定性：同种子同坐标→同高度/法线/网格/道具数量（smoke 验证重建同签名）。
- 边界隐藏：世界 shader 内距离雾（30→210m）+ 跟随玩家的程序化云海平面 + 天空。

### 2. 机甲（程序化拼装）
- 白色/银色装甲 + 红色条带/飘带 + 金色尾翼 + 4 片青色发光刃边机翼 + 双发光能量球 + 双推进器尾焰 + 头部目镜。
- 全部部件由 `MeshBuf` 程序化生成（盒/柱/锥/球/环/八面体，顶点色 + 双表面：实体自算光照 / 加法发光）。
- 程序化动画：悬浮起伏、前倾/侧倾随速度与转向、腿部摆动/后掠、机翼加力展开、推进尾焰伸缩、能量球脉动、红色飘带 3 段链式波动、开火后坐。
- 第三人称追尾相机（FOV 62°，后上方 12.5m 弹簧跟随，爆炸/受伤屏幕震动）。

### 3. 战斗
- **主武器**：机炮弹丸（115 m/s），命中反馈 = 命中标记 + 0.035s hitstop + 闪白 + 火花 + 伤害数字；过热 100 锁死、冷却到 35 恢复。
- **副武器**：追踪导弹（转向 4.2 rad/s、7.5m 爆炸半径、45 伤害、对象池 8 发、2.4s 回补 1 发）。
- **三种敌机**：无人机（32 HP，绕飞/镖弹 8）· 炮塔（70 HP，固定/12）· 敌机甲（140 HP，逼近/14）；FSM = 巡逻 → 警觉(0.45s) → 追击(0.2s) → 攻击（绕行/点射）。
- **波次**：第 1 波 5 无人机；第 2 波加入炮塔；第 3 波加入敌机甲；清场 +25 分并 2.0s 后下一波；击杀 +100/150/300。
- **环门**：靠近 14m 激活 +50 分并记录；顶部罗盘航点指向最近环门并显示距离。
- **玩家**：机体 100 + 护盾 60（脱战 3.5s 后 12/s 回充）+ 能量 100；损毁 → 结算界面 → `R` 重开。

### 4. HUD / UI（单 Control 自绘，无逐项节点）
- 左上：翼形 Logo + 「铁穹无垠」+ 区域名（如「流霞·浮岛」）；顶部：方位刻度罗盘 + 航向角 + 环门航点/距离；右上：5 图标 + 波次/击毁/分数/环门数 + **圆形雷达**（敌机红点、环门金菱形、水晶十字、玩家箭头，130m 量程）。
- 左下：状态标签（悬停/巡航/加力/喷跳/过热）+ 速度大字 + 分段条；右下：海拔 + 航程；底部中央：机体/护盾/能量条 + 过热条 + 导弹弹药 + 机炮状态；中央：准星（锁定敌机变红/圆环）、命中 X、伤害数字、波次/环门横幅、受击红闪。
- 标题 / 暂停 / 机体损毁 / F3 参数面板；所有文字为中文。

### 5. 性能优化（标题重点）
- 扁平数组 + 对象池 + MultiMesh：玩家弹 64 / 敌弹 64 / 导弹 8 / 粒子 256（单 MultiMesh）/ 敌机 3 类型 MultiMesh（16+8+6）/ 树 600 / 阔叶 400 / 岩 450 / 残影 6。
- 世界材质统一 **unshaded 自算光照**（ambient + N·L + rim + 距离雾），不依赖本机 GL 失效的直射光/阴影（复用 GT-R17 fallback 思路）。
- 天空云层在启动时程序化**烘焙为 128×64 可平铺纹理**（sky shader 仅 2 次采样；并关闭 TIME 驱动的天空 cubemap 每帧重烘焙）→ 该项从 ~10.5ms 降到 ~0.1ms。
- 地形网格法线由邻点差分（少 4.5× 噪声调用）；环门 Torus 降段；HUD draw 命令 105→~60（`draw_multiline` 合批 + 30Hz 重绘）→ HUD 成本 ~8ms→~2ms。
- 环境辉光只保留 2 个 mip level（7 levels→2）；雾在 shader 内完成，不依赖 Environment fog。

### 性能（真实 GPU，Intel HD Graphics 6000 / GL Compatibility / 1280×720 SubViewport / vsync off / 预热 90 帧 + 采样 480 帧）

| 场景 | 平均 FPS | 平均 ms | P95 ms | P99 ms | 1% low FPS | dc 平均/峰值 | 三角面 | 节点 | 敌机峰值 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 标题待机（相机环绕） | **109.0** | 9.17 | **14.65** | 18.09 | 55.3 | 88.5 / 89 | 58,283 | 85 | 0 |
| autoplay 战斗（第 1 波） | **79.1** | 12.64 | **22.52** | 26.55 | 37.7 | 125.0 / 134 | 59,996 | 85 | 3 |

- 原始数据：[docs/perf.json](docs/perf.json)（loadavg `4.16 4.98 4.49`，共享机器；此前一次采样 86.6 FPS / P95 17.50ms，两次均通过 30fps 硬线与 P95 ≤ 33.3ms）。
- 单帧最大 162ms 为偶发（分块重建 + 共享机负载），P99=26.55ms 在 30fps 硬线内；已知风险与改进方向见 [docs/TECH.md](docs/TECH.md) §7。
- 复现：`godot --path godot-mecha-infinite --resolution 1280x720 -s tools/perf_mecha_infinite.gd`
- 分项测量（同机，autoplay）：基线 9.9ms → 关 HUD 8.0ms → 关辉光 7.8ms → 再关世界 4.4ms（详见 `tools/perf_breakdown.gd` 与迭代记录）。

## 验收 / 自测

```bash
godot --headless --path godot-mecha-infinite --editor --quit          # 首次导入
godot --headless --path godot-mecha-infinite --quit-after 600         # 600 帧 0 ERROR
godot --headless --path godot-mecha-infinite -s tools/smoke_mecha_infinite.gd
godot --path godot-mecha-infinite --resolution 1280x720 -s tools/perf_mecha_infinite.gd
godot --path godot-mecha-infinite --resolution 1280x720 -s tools/screenshot_mecha_infinite.gd
bash godot-mecha-infinite/tools/verify.sh                             # 一键全跑 → ALL_PASS
```

实测（2026-12-15）：
- headless 600 帧：**0 ERROR / 0 SCRIPT ERROR**；
- smoke：**`MECHA_INFINITE_SMOKE_OK checks=184 failures=0`**（分块确定性/生成/回收/节点恒定/循环重建同签名、30s 飞行 > 300m 穿越多块、移动/加力残影/喷跳冷却、机炮/过热/命中反馈/击杀计分、导弹追踪爆炸/冷却/回补、敌机 FSM/敌弹/护盾/死亡重开/波次 1→2→3 组成、环门 +50、对象池上限、HUD 数值、autoplay 12s+10s）；
- 真实 GPU：autoplay 15s 录制 0 ERROR；12 张 1280×720 截图 + 15.0s MP4（13MB）+ GIF（6.9MB）。

## 文档

- [docs/参考拆解.md](docs/参考拆解.md) · 视频逐段拆解 / 视觉语言 / IP 边界（参考帧只在本地）
- [docs/复刻来源与效果对照.md](docs/复刻来源与效果对照.md) · 来源 → 原效果 → 我们的实现 → 差异 → 许可边界
- [docs/TECH.md](docs/TECH.md) · 架构 / 无限地图 / 机甲 / 战斗 / 渲染 / 性能 / 复用与新做 / 限制
- [docs/迭代记录.md](docs/迭代记录.md) · 关键决策、性能迭代与 bug 修复
- [docs/agency/T-20261215-013.md](docs/agency/T-20261215-013.md) · 实现说明（交付清单 / 证据 / 已知风险）
- [CREDITS.md](CREDITS.md) · 原创声明与许可

## 许可 / 来源

- 代码 / 网格 / 着色器 / UI / 文案：本项目原创；Godot Engine 4.6（MIT）。
- 无外部模型/贴图/音频/字体文件；中文使用运行时系统字体回退（PingFang SC / Noto Sans CJK 等，系统自带，不随仓库分发）。
- 复用方案思路（参数与坑）：`game-tech/GT-G01`（MultiMesh/扁平数组/对象池）与 `game-tech/GT-R17`（GL Compatibility 自算光照/雾 fallback）。`asset_ids=[]`（全程序化原创）。
- 参考视频只做抽象视觉语言研究；参考帧只在本地 `/tmp/mecha_infinite_ref/`，未入库。
