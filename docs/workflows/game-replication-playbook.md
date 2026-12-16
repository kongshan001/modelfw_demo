# 游戏复刻工作流 Playbook

> 版本：2026-11-29 · 适用：`modelfw_demo` 仓库内 Godot 4.6 / Three.js / Blender 游戏与 3D 复刻任务
>
> 证据基线：`docs/task-plans/*.md` 台账 151 条记录、`docs/experience/*.md`、各项目 README/TECH/迭代记录/QA/美术评审。文中每个数字都标了来源任务或文档；**【事实】** 表示可在仓库内复核，**【推断】** 表示经验外推，需要新任务实测。
>
> 一句话：**复刻是“研究机制与视觉语言 → 原创实现 → 用目标和缩略图证据验收”的工程流程，不是把参考视频/游戏再画一遍。**

---

## 效果展示

![Playbook 首页与八个阶段](../shots/game-replication-playbook-hero.png)

![案例库：可筛选、可排序、可展开](../shots/game-replication-playbook-cases.png)

![工具矩阵与阶段门禁](../shots/game-replication-playbook-tools.png)

交互版演示（筛选/排序/阶段切换）：[`game-replication-playbook.html`](game-replication-playbook.html)

![交互版操作演示](../shots/game-replication-playbook-demo.gif)

---

## 0. 结论先行

1. **先锁 IP 边界，再谈像不像。** 参考视频/游戏只用于机制与视觉语言研究；角色、UI、素材、品牌、文案必须原创或 CC0/明确许可。参考帧只放 `/tmp`，不入库、不进构建、不进宣传物料。
2. **先 MVP 后保真。** 先跑通核心循环、可测、可出片，再做美术与性能；不要第一轮就追 1:1。保真度只在“目标尺寸 + 25% 缩略 + 关键帧”上验收。
3. **一个任务一个角色。** 策划 → 美术 brief → 美术实现 → 工程 → QA → 独立美术复评；禁止实现者自审、禁止一个 engineer 同时做美术+程序+QA。
4. **证据驱动。** 每个视觉/性能主张都要有：目标尺寸截图、GIF/MP4、smoke/console、FPS/P95/draw calls、可复现命令。没有数字的“更精致/更自然”不算整改。
5. **失败可续跑，但不能无声消失。** 失败任务必须写最后状态、已落盘文件、可复现命令、下一步；续跑先盘点残留，再补功能，不重写可用部分。
6. **性能看 P95 与规模曲线，不看平均 FPS。** Intel HD 6000 上，平均 36.8 FPS 可能 P95 已跌破 30fps；压测要报 P95/P99、dc、对象/三角面、loadavg。
7. **实例化/批处理优先于“更多节点”。** Swarmforge 3000 单位 1080p 94.0 FPS / 125 dc 靠 MultiMesh + 打包字体；Legionfall 每单位 7.8 dc 导致 500 单位只有 2.0 FPS。
8. **参考拆解要留痕。** 抽帧时间点、逐段观察、采用的抽象机制、放弃的元素、许可证判断，都要写进项目文档；否则下一轮无法复核。
9. **交付不是“文件在那”。** README 必须有「效果展示」1–3 图 + 1 GIF + MP4 链接；`commit_paths` 必须覆盖媒体/QA/压测/计划文档；完成后同步 `game_task`。
10. **事实与推断分开写。** 工具宣称的 250+ 动画经实测只有 85/89；未验证的“可商用/高性能/1:1”一律标【推断/待实测】。

### 0.1 数据口径校正（必读，避免把 A 项目的指标套到 B 项目）

| 常见误写 | 仓库实际记录 | 证据 |
| --- | --- | --- |
| “Swarmforge T-019~022 美术 → T-023 压测；3000 单位 36.8fps / 714 dc” | **Swarmforge**：T-20261126-017 → T-025 brief → T-026 美术 → T-027/T-028 取消 → T-033 3D 压测（failed，WIP）。2D 最终 **3000 目标实际 2932 单位，1080p 94.0 FPS / 125 dc**；美术前为 739 dc、换字体前 61.5 FPS。**36.8 FPS / 714–727 dc 属于 Legionfall** T-20261127-018 的 720p/1080p 基线，T-020 美术后降到 292 dc / 41.1 FPS。 | `godot-swarm-autobattler/README.md`、`godot-swarm-autobattler/docs/TECH.md` §8、`godot-legion-td/docs/TECH.md`、`godot-legion-td/docs/迭代记录.md` |
| “Vegetation Studio T-20261129-001” | 仓库没有使用 Unity Vegetation Studio。T-20261129-001 的参考是 `koerye/foliage-mass-prototype`，**Non-Commercial Software License**；只做功能研究，代码/资产/预设/UI 全部净室原创，three.js r180 MIT 本地 vendor。 | `foliage-forge/README.md`、`foliage-forge/CREDITS.md`、`foliage-forge/docs/TECH.md` §9 |
| “水面 Shader T-006 QA 失败/重试 → T-007 复评” | T-006 **failed（aborted_tools，无 QA 报告）**，T-007 仍是 **queued**；这条链没有闭环。 | `docs/task-plans/game-demos.md` T-20261126-006/007 条目 |
| “3D 像素水景 T-018 黑点修复 → T-019 鱼/场景 → T-020 复评” | T-018 **failed（API Connection closed）**；只留下 `docs/shots_before_t018/` 与后处理/水下探针改动。T-019、T-020 仍 **queued**，黑点问题没有验收后的 after 证据。 | `docs/task-plans/game-demos.md` T-20261126-018~020；`godot-3d-pixel-water-fish/docs/` |
| “雨镇 T-20261127-001 失败 → 没有产物” | 台账状态是 **failed（API timeout）**，但仓库有 WIP 工程 `godot-camera-rain-town/`，README 明确标注 **WIP/T-001 仍在验收**；T-003 昼夜依赖它、仍 queued。**failed ≠ 无残留**，必须盘点。 | `godot-camera-rain-town/README.md`、`docs/task-plans/game-demos.md` |
| “Action Forge 250+ 动画” | 视频简介写 250+，当前 build 实测内置库 **85（UI）/ 89（manifest）**；不能把站点外 Quaternius 包算进工具内置库。 | `action-forge-test/docs/action-forge-test.md` |
| “Godot 4.6 有 Trail3D” | 4.6 **没有** `Trail3D`（4.8+）；`GPUParticles3D.trail_enabled` 仅 Forward+/Mobile，不支持 Compatibility。 | `docs/2d-map-3d-trail-options.md`（官方文档引用） |

---

## 1. 总原则

### 1.1 复刻 ≠ 复制

| 可以研究（只提取抽象） | 必须原创 | 禁止 |
| --- | --- | --- |
| 核心循环、波次/经济/成长结构、信息层级、镜头运动、节奏、视觉语言（色温/明度关系/材质语言） | 角色造型、场景布局、UI 版式/图标/字体组合、文案、道具、VFX 具体形态、品牌名 | 直接截取参考画面/音频/模型/贴图；描图；图生图喂参考角色；把参考图放进仓库/构建/宣传；用参考游戏名做提示词或品牌 |

- **参考帧只放 `/tmp`**：T-20261126-001/010/016、T-20261127-016 等都把抽帧放 `/tmp`，项目内只保留分析结论与原创资产。【事实】
- **CC0 也有边界**：Duelyst 式卡牌项目 T-20261121-013 使用 open-duelyst CC0 资产，但**不使用 Duelyst 名称/Logo 做品牌**（商标不在 CC0 内）。【事实】
- **可商用 ≠ 可复制**：T-20261129-001 参考工具是 Non-Commercial，只允许研究功能；不能下载/改写/再分发其代码或资产。【事实】
- **引擎默认 Godot 4.6**：复刻/游戏 Demo 默认 Godot 4.6 + GL Compatibility；Three.js/Unity/Unreal 仅在用户明确指定或参考/交付必须是 Web/其他引擎时使用，并在 task/TECH 记录例外。默认复用 `game-tech/` 的 Godot 方案，不另起同玩法其他引擎版本。【建议】

### 1.2 先 MVP 后保真

```
可运行核心循环 → 可测（smoke/固定种子）→ 可出片（截图/GIF/MP4）
→ 美术 brief/P0–P2 → 资产/材质/VFX → 性能与可读性 → 独立 QA/复评
```

- 反例：先做 3000 单位美术细节、再发现每单位 7.8 dc 结构性不可扩展（Legionfall T-20261127-019/023）。【事实】
- 正例：Swarmforge 先用扁平数组 + 空间哈希 + MultiMesh 跑通 3000 单位，再做 T-026 美术与字体批处理。【事实】
- **保真度分层**：机制 1:1 → 布局/比例可量 → 色值/字号可采 → 素材必须原创。T-20261121-015 的“1:1”指布局/比例/配色/交互，不包含复制参考图标/Logo。【事实】

### 1.3 证据驱动：三层证据

| 层 | 内容 | 通过标准 | 例子 |
| --- | --- | --- | --- |
| E0 逻辑 | headless smoke、固定种子、数值日志、0 console ERROR | 末行 `*_SMOKE_OK`；失败数 0 | `SWARM_BATTLER_SMOKE_OK` 123 项；`CULTIVATION_SMOKE_OK` 111 项 |
| E1 视觉 | 目标尺寸截图、25% 缩略、灰阶/剪影、GIF/MP4、前后同机位 | 每个 P0 有 before/after；媒体可打开 | 水面 T-005 的 `after/01_wide_hero…16_hero_lake`；Legionfall 9 张 1080p |
| E2 量化 | L*/WCAG/ΔE、剪影 IoU、亮斑计数、FPS/P95、draw calls、媒体时长 | 阈值 + 复现命令 + 原始 JSON | T-012 太阳闪点 0 个 >0.65（参考 2274）；Legionfall P95 36.73ms |

> **规则**：没有 E2 的视觉结论只能叫“观察”，不能作为放行依据；没有 E0 的“看起来能跑”不能作为交付。

### 1.4 任务链与文件所有权

- 新独立目标 → 新 `T-YYYYMMDD-NNN`；补充/重试/复测/文档沉淀 → 续父任务线程，JSON 带 `parent`/`followup_of`/`root_task`/`context_paths`。【事实】见 [`docs/task-routing.md`](../task-routing.md) §3.1。
- 并行任务先声明文件所有权：视觉文件归 `game-artist`，玩法/性能/渲染管线归 `game-engineer`；QA/复评只读。【事实】
- 失败重试 = 新任务，父任务指向 failed，prompt 要求“盘点残留 → 先可运行 → 再补功能”。【事实】

### 1.5 失败可续跑

必须写清：

```text
最后完成状态：
已落盘文件：
可复现命令：
已知残留/缺陷：
下一步（谁做什么）：
```

- T-20261127-017（Legionfall）API 断连留下 5200 行不可启动草稿 → T-018 续跑后 smoke 80/80、6 波通关、1080p 36.8 FPS。【事实】
- T-20261127-007（废墟花园）worker SIGTERM rc=143 → T-011 续跑完成，产出 contact sheet 与 10s 视频。【事实】
- 反例：T-20261126-006/018、T-20261127-001 的 result.md 只有错误码，没有残留盘点，后续任务无法直接复用。【事实】

### 1.6 事实/推断标注

- **【事实】**：仓库文件、命令输出、QA/评审报告可直接复核。
- **【推断】**：经验外推、跨项目建议、未实测的阈值；必须写“待实测”或给实验计划。
- **【提案】**：brief 中的目标值，不是已达成值；例如 T-20261128-001 的 Intel 30fps 是【提案，待实测】。

### 1.7 来源与效果对照文档（强制）

每个复刻工程必须在项目下维护 `docs/复刻来源与效果对照.md`，作为「来源 → 原游戏/原效果 → 我们的实现 → 差异」的唯一入口：

- **来源**：平台/标题/URL（短链解析后的 BV/Steam/官网）/UP 主/发布时间/时长/用户请求日期/任务 ID/线程。
- **原游戏/原效果**：游戏名、类型、核心玩法/效果、关键画面与时间码、可公开查证的信息；区分【事实】【推断】。
- **我们的复刻**：项目目录、运行方式、操作、复刻/改编/未实现清单、我们的截图/GIF/MP4（相对链接，需可打开）。
- **对照表**：维度 | 原效果（参数/时间码） | 我们的实现（参数/截图） | 差距 | 下一步；没有数据写 NOT ASSESSED，不编造。
- **边界**：参考帧只存本地（`/tmp` 或 gitignored），仓库不提交受版权保护的参考帧；原创/CC0 资产与许可见 `CREDITS.md`。
- **关联文档**：参考拆解、TECH、迭代记录、QA/美术复评链接。

新复刻任务的 result/TECH 必须链接该文档；没有该文档的复刻工程视为交付不完整。

---

## 2. 阶段流水线（8 阶段）

```text
0 参考拆解 → 1 机制/规格/MVP → 2 美术 brief → 3 资产/工具
→ 4 工程实现 → 5 真实 GPU 证据/QA → 6 独立美术复评
→ 7 交付/Git/README/同步
```

| # | 阶段 | 主角色 | 输入 | 输出 | Gate（不过就回退） | 常见失败 |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 参考拆解 | general-purpose | 视频/图文/试玩 | 抽帧、逐段机制表、视觉语言表、IP 边界 | ≥10 帧 + 机制清单 + 不能复制的元素清单 | 只看了封面；把宣发话术当机制；参考帧入库 |
| 1 | 机制/规格/MVP | game-designer | 拆解报告、目标玩家 | 核心循环、MVP/非目标、UX/内容规格、验收口径 | MVP 可在一轮实现；验收可量化；无代码/资产 | 范围蔓延；没有非目标；把“像 XX”当规格 |
| 2 | 美术 brief | game-art-director | 当前 build、目标尺寸、参考语言 | P0–P2 + 参数 + 验收矩阵 + 证据板 | 每个 P0 有指标/阈值/复现命令 | “更精致/更自然”；没有 25% 检查；没有 fail-closed |
| 3 | 资产/工具 | game-artist / engineer | brief、许可清单、game-tech 方案 | 原创/CC0 资产、材质、VFX、来源/许可、复用/新增方案 | CREDITS 可追溯；无未授权素材；复用有链接/参数 | 非商业工具进构建；参考图直接改；没有版本检查；重复造轮子 |
| 4 | 工程实现 | game-engineer | 规格、资产、性能预算 | 可运行工程、smoke、固定种子、性能工具 | headless 0 ERROR + smoke 通过 | 每单位 Node；逻辑/视图耦合；无固定步长 |
| 5 | 真实 GPU 证据/QA | game-qa-lead | 构建、brief、验收矩阵 | QA 报告、截图/GIF、FPS/P95/dc、PASS/REJECT | P0 全关；无回归；0 console；P95 达标 | 只看平均 FPS；截图 FPS 当性能；QA 改代码 |
| 6 | 独立美术复评 | game-art-director | QA 通过后的构建、brief | 复评报告、分数、P0–P2、APPROVE/REJECT | 外放 ≥7.0 且无 P0；否则 REJECT | 用实现者自评；只看 100%；不做剪影/灰阶 |
| 7 | 交付/Git/README/同步 | worker + git_publisher | 全部产物 | README 效果展示、媒体、commit、game_task 同步 | 链接可打开；commit_paths 完整；同步成功 | 只列路径；漏 QA/压测；未提交媒体 |

### 2.0 参考拆解

**命令模板**（只在 `/tmp` 操作）：

```bash
mkdir -p /tmp/ref_<slug> && cd /tmp/ref_<slug>
yt-dlp -f "bv*+ba/b" -o ref.mp4 "<URL>"            # 失败时见下方降级
ffprobe -v error -show_entries format=duration,size -of json ref.mp4
ffmpeg -i ref.mp4 -vf "fps=1/5,scale=480:-1,tile=4x3" -frames:v 1 contact.png
```

- B 站常见 `SSL: UNEXPECTED_EOF_WHILE_READING`；T-20261127-016 的降级做法：`curl --compressed` 取页面 → 找 `x/player/playurl` 匿名流 → `ffmpeg` 远程 seek 抽帧（实际只拿到 852×480）。【事实】
- 至少抽 0/5/10/15/20/25/30s，写“逐段观察表”：画面、机制、可复用抽象、放弃元素。【事实】
- 先确认视频实际做的游戏类型：T-20261124-004 原以为是射击，抽帧后确认是第三人称卡丁车竞速。【事实】
- **Gate**：参考帧只在 `/tmp`；文档有机制/视觉语言/IP 边界三张表；没有把参考图复制进项目。

### 2.1 机制/规格/MVP

- 由 `game-designer` 产出，不写代码/资产；必须包含：目标玩家/场景、核心动词、3 分钟决策、MVP 分界、非目标、验收口径、IP 边界、风险。【事实】参考 `docs/design/cultivation-autobattler-brief.md`。
- 修仙 auto-battler 的 brief 把“押阵接管”定义为核心差异：自动能通关、手动点卡可优化、托管连续再战；同时明确不做第二关/联网/养成/抽卡。【事实】
- **Gate**：brief 能被 artist/engineer/QA 直接当验收合同；“非目标”写清；没有不可验证的形容词。

### 2.2 美术 brief（P0–P2 + 参数）

- 由 `game-art-director` 在**目标显示尺寸**审查当前构建，输出：评分表、P0/P1/P2、每条的证据/根因/改法/验收、fail-closed 矩阵、资产清单、性能预算。【事实】
- 示例：Legionfall T-20261127-019 的 P0-1 要求“纯黑剪影 4 单位两两 IoU ≤0.60、25% 下 5 人盲测 5/5 说出兵种、敌人 vs 地表 ΔL* ≥18”；P0-5 要求“dc ≤450（硬 550）、P95 达标”。【事实】
- 示例：水面 T-20261126-004 的 12 维评分把“海深/浅 L*、焦散高通 p95、白沫像素占比、HUD 占屏、字幕对比度”写成可测项。【事实】
- **Gate**：每个 P0 都有“指标 + 阈值 + 证据路径 + 复现命令”；没有“看起来更好”。

### 2.3 资产/工具

- 资产优先级：原创程序化/手绘 > CC0/CC-BY（保留来源/许可）> 明确许可的付费/生成资产；非商业工具/模型不进商业链。
- 3D 默认管线：原创参考图 → Tripo 图生 3D → Blender 清理/重拓扑/绑骨/toon → GLB/VRM；key 只从 `TRIPO_API_KEY` 读取，不入库/日志/截图。【事实】
- 动画：Action Forge（免登录、浏览器内重定向）只能当补充；自动映射在非标准/chibi 骨架上仅 17 骨，需手工修。【事实】
- 动捕：Pose_AI 不可得时，用同款 MediaPipe fast-mode 复现，并在文档标注“不是插件本体”。【事实】
- **Gate**：`CREDITS.md` 记录每个资产/工具来源/许可/生成方式；非商业参考只用于功能研究；Blender/Godot 版本限制已记录。

#### 2.3.1 共享资产库（game-assets/）

- 2026-11-29 建立顶层 `game-assets/`：首批 **13 个 / 39.0 MiB payload**——KayKit 4 角色、原创 Tripo 跑车/卡丁车/风车、Foliage Forge 树/竹/灌木/岩石、原创探针桃夭、Khronos Fox。每项带 `MANIFEST.json`（id/files/sha256/bytes/license/used_by/source_project）、`CREDITS.md` 与 640² 预览。【事实】
- **先查库再生成**：可复用的原创/CC0/明确许可资产先入 `game-assets/<category>/<id>/`；源项目副本保留，**复制不移动**，不改源项目 `.import`/引用。任务里用 `asset_ids` + 许可/署名要求引用，不要从别的游戏项目随手复制。【建议】
- **接入**：`python3 game-assets/tools/import_asset.py import --id <id> --target <game>` → `<game>/assets/shared/<id>/`；哈希一致跳过、不一致默认报错；库内**不带** `.import`，由目标 Godot 项目导入。`import_asset.py verify` 校验路径/大小/sha256/预览/密钥/≤50 MiB。【事实】
- **去重**：KayKit/Fox 多项目副本只收一份 canonical（godot-garden），其他位置写进 `used_by`/`copy_locations`；`godot-chain-lightning-vfx` 未产出、Mixamo/鬼灭/无许可素材**不入库**。第二批 shader 只做索引（`game-assets/materials/INDEX.md`）。【事实】
- **验收**：库内 0 个 `.import`；Blender 3.4.1 复导入 13/13；Godot 4.6 headless 临时项目导入 `Knight.glb`（15 mesh / 6,952 tris / 1 AnimationPlayer）与 `car.glb`（1 mesh / 30,000 tris）0 ERROR；源项目未改。【事实】
- **Gate**：新增资产 `import_asset.py verify` 全绿 + 预览 + 许可/署名；`commit_paths` 含 `game-assets/`；`sync_game_task.py` 只读 HEAD，**先提交再 sync**。【建议】

#### 2.3.2 通用技术方案库（game-tech/）

- 2026-11-30 建立顶层 `game-tech/`：首批 **20 条**方案（rendering 13 / gameplay 3 / systems 3 / tools 1），从水体/焦散/海洋/雨积水/3D 像素/日照/影子/遮挡/雷达/拖尾/溪流、Swarmforge、Legionfall、修仙 auto-battler/Hub、Tripo/Blender、Action Forge/MediaPipe、Foliage Forge、工作流门禁中抽取。【事实】
- 每条统一格式：问题/适用场景 → 方案/公式/参数 → 参考实现（相对路径 + task ID）→ 引擎/版本 → 性能/证据 → 坑/限制 → 复用 checklist → 许可/来源。只链接现有代码，不整段复制，不复制第三方/非商业素材。【事实】
- **先查后做**：任务开工前查 `game-tech/INDEX.md`（按领域/引擎/任务），选 1–3 条写 `tech_refs`；不复用要写理由。【建议】
- **完成后抽取**：每个复刻任务完成后按 `game-tech/templates/tech-extraction.md` 抽取新方案/参数/坑；更新 `INDEX.md`/`CREDITS.md`；`commit_paths` 含 `game-tech/`。【建议】
- **QA/复评**：检查是否复用而非重复造轮子；新条目必须有参数/证据/限制；未实现项标“方案（未实现）”，不能当放行依据。【建议】
- **验收**：所有链接存在；无密钥/会话 ID/参考素材/第三方 IP；索引与条目一致；至少 3 条带真实性能/验收数据；`sync_game_task.py` include 已含 `game-tech/`。【事实】
- **Gate**：`game-tech/README.md` §6 自检通过（链接/密钥/索引）；先提交再 sync；`tech_refs` 在 result 与 task JSON 中真实存在。【建议】

### 2.4 工程实现

- **逻辑/视图分离**：修仙 auto-battler 的 `BattleSim`（RefCounted，无 Node）让 5 局平衡、111 项 smoke、截图/视频共用同一套规则。【事实】
- **实例化/批处理**：Swarmforge 单位用扁平 `Packed*Array` + 空间哈希 + MultiMesh；battle 视图 9 个子节点，100/1000/3000 不变。【事实】
- **固定步长**：Legionfall 压测用 `game.set_process(false)` + 每帧 `advance(1/60)`，低帧时游戏时间变慢但每帧成本满额，计数可复现。【事实】
- **Godot 4.6 坑**：`:=` 对未类型化 `Array/Dictionary`/`Node` 属性推断会直接 Parse Error；先跑 `godot --headless --editor --quit` 注册 `class_name`。【事实】
- **技能路由**：写代码前先走 `.claude/skills/gamedev-router/SKILL.md`，识别引擎/版本，选 **2–3 个 active skills** 并读 `SKILL.md`；不批量加载 79 个，不激活不用的引擎。Godot 4.6 与 three.js r180 的版本差异见 [`game-dev-skill-router.md`](game-dev-skill-router.md)。【建议】
- **Gate**：headless `--quit-after 600` 0 ERROR；smoke 末行通过；固定种子；文件所有权已声明；result 记录实际 skill。

### 2.5 真实 GPU 证据/QA

- QA 只验收，不改美术/实现；必须重跑 smoke、真实 GPU 截图、720/1080 性能、交互/回归、console。【事实】
- 性能口径：vsync off、`Engine.max_fps=0`（仅工具）、60 帧预热 + 8s 采样、报 avg/P95/P99/1% low、draw calls、对象/三角面、loadavg；截图里的 FPS 不能当性能结论。【事实】
- 正例：T-20261128-004 用 122 项真实 GUI 验收发现 VFX 池生命周期 P1：`after_title_enter_vfx_active=0`，2s 后 warn 仍 `t=0.0/visible=true`。【事实】
- 反例：Legionfall 1080p 平均 36.8 FPS 看似过 30，P95 36.73ms 已低于 30fps 硬线。【事实】
- **Gate**：P0 全关；无回归；0 console ERROR；P95 达标；每个失败都有最小复现。

### 2.6 独立美术复评

- 必须由**未参与实现**的 `game-art-director` 执行；先看 25%/灰度/纯黑剪影，再看 100%；量化 L*/IoU/WCAG/亮斑/白像素；最后给加权分与 P0–P2。【事实】
- 示例：T-20261127-022 独立重跑发现 QA 未发现的“Q 截图无 Q 特效”（HUD 显示 Q 冷却 20s），因此 Q VFX 判 NOT ASSESSED。【事实】
- 示例：T-20261126-012 在 6.2/10 时仍列出“岸线整改有效部分”，但 P0 太阳闪点/礁石白环未过，结论 REJECT——**通过项不能抵消失败项**。【事实】
- **Gate**：外放 ≥7.0 且无 P0；内部 demo 可带 CONCERNS；REJECT 必须给下一轮可执行 P0/P1。

### 2.7 交付/Git/README/同步

- README 必须有「效果展示」：1–3 张关键截图 + 1 个 GIF（或视频链接）+ 完整 MP4 相对链接；没有 GIF 时从 MP4 转；不要只写路径或 CDN。【事实】见 [`docs/readme-media-index.md`](../readme-media-index.md)。
- 视觉/游戏任务完成后用 `cc-connect send --image/--video` 发 1–3 个代表性附件；纯代码/调研有图也发。【事实】
- `commit_paths` 至少包含：项目目录 + `docs/task-plans/*.md`；有 QA/压测/迭代记录/媒体时也要覆盖，避免工作区尾巴。【事实】
- 发布：`tools/git_publisher.py` 按 `commit_paths` add/commit/push，不 force；最终归档用 `tools/sync_game_task.py` 同步到 `game_task`（PUBLIC，唯一最终归档）。【事实】
- **Gate**：README 链接存在；媒体已发；`git status` 无遗漏；`game_task` 同步成功或报告最后命令/错误。

---

## 3. 角色与门禁

### 3.1 角色表

| 角色 | 职责 | 产出 | 禁止 |
| --- | --- | --- | --- |
| `game-designer` | 竞品拆解、核心循环、MVP/优先级、UX/内容规格、验收口径 | 设计 brief、一页循环图、playtest/kill criteria | 写代码/画资产/做 QA/独立评审 |
| `game-art-director` | 在目标尺寸审查、P0–P2 + 参数、fail-closed 矩阵、独立复评 | 美术 brief/评审报告、证据板 | 改代码/资产；做实现 |
| `game-artist` | 色板/线/材质/角色/UI/VFX/展示物料；按 brief 实现 | 资产、预览、before/after、GIF/MP4 | 改玩法/做 QA/独立评审 |
| `game-engineer` | 玩法/系统/渲染管线/性能/AA/导入/工具 | 可运行工程、smoke、性能数据 | 兼做美术方向/独立评审 |
| `game-qa-lead` | 独立验收、回归、证据、放行/打回 | QA 报告、可复现证据、PASS/REJECT | 改美术方向/实现 |
| `game-red-team` | 在 QA/美术签字后对抗审查；找可复现的质量/证据/性能/逻辑/文档问题 | 红队报告、kill/iterate 建议 | 做实现/替代 QA |
| `general-purpose` | 调研、拆解、文档、工具实测、HTML/图表、跨项目沉淀 | 报告、模板、交互 HTML、截图 | 越权做游戏实现/美术 |

### 3.2 默认流水线

```text
game-designer 规格
  → game-art-director brief
  → game-artist 资产/视觉实现
  → game-engineer 技术/性能/集成
  → game-qa-lead 独立验收
  → game-art-director 独立复评
  → （需要时）game-red-team 对抗审查
```

- **一任务一角色**；同一个大功能拆成有依赖的多个任务（`depends_on`），不要一个 worker 全包。【事实】
- 并行时先声明文件所有权；视觉文件归 artist，玩法/性能归 engineer；QA/复评只读。【事实】
- 角色失败/不可用时，换角色重派，不让实现者自审。反例：T-20261120-008 让 engineer 做美术整改，被停止后改由 T-20261120-009 artist 执行。【事实】

### 3.3 门禁（Gate）

| Gate | 问题 | 通过标准 | 失败动作 |
| --- | --- | --- | --- |
| G0 规格门 | 做什么、给谁、MVP/非目标、验收？ | brief 可执行、可量化、IP 边界明确 | 回 designer，不派实现 |
| G1 可运行门 | headless 能启动、0 ERROR、smoke 通过？ | `--quit-after 600` + smoke 末行 OK | 回 engineer，不进入美术/QA |
| G2 回归门 | 核心循环、输入、重开、存档无回归？ | QA 用例全绿；固定种子可复现 | 打回实现，不签样 |
| G3 性能门 | 目标尺寸 P95/规模/dc 达标？ | P95 ≤33.3ms（30fps 硬线）；dc/规模在预算内 | 回 engineer 做结构优化 |
| G4 视觉门 | 目标尺寸 + 25% + 灰阶/剪影可读？ | 每个 P0 有 before/after + 量化；失败项优先 | 回 artist/engineer |
| G5 独立门 | QA 与美术复评是否独立？ | 非实现者签字；P0 全关；外放 ≥7.0 | REJECT/CONCERNS，列 P0–P2 |
| G6 交付门 | README/媒体/commit/sync 完整？ | 链接可打开；媒体已发；commit_paths 无遗漏；game_task 同步 | 补交付，不宣布完成 |
| G7 沉淀门 | 可复用方案是否抽取？ | `game-tech/` 条目/INDEX/`tech_refs` 更新；链接/密钥/索引自检通过 | 补沉淀，不宣布完成 |

> **fail-closed**：任一 P0 红，整体 REJECT；加权分再高也不能抵消 P0。T-20261127-022 的 6.4/10 仍是 REJECT（外放门槛 7.0 + 5 个红灯）。【事实】

### 3.4 视觉任务的媒体要求

- worker 完成时发 1–3 个代表性附件（截图/GIF/视频），不要发中间产物或只发路径。【事实】
- README 的「效果展示」：1–3 张关键截图 + 1 个 GIF（或视频链接）+ 完整 MP4 相对链接；GIF ≤8MB（索引最大 7.4MB）。【事实】
- 截图必须来自真实 GPU/真实浏览器；标注 WIP/failed/无媒体，不伪造。【事实】

---

## 4. 最佳实践案例（11 个）

| # | 案例 | 任务链 | 类型 | 最终状态 | 关键证据 | 可复用结论 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 2D 水面 Shader | T-20261126-001 → 004 → 005 → 006（failed）→ 007（queued） | Shader/视觉整改 | 整改完成，QA/复评未闭环 | 海深/浅 L* 42/43.2 → 34.1/71.4；焦散 p95 +1.12 → 4.52 L* | 先量化诊断，再按 P0 参数整改；QA 失败必须重试 |
| 2 | 3D 像素水景 | T-20261126-008 → 018（failed）→ 019/020（queued） | 3D 像素/渲染 | 首版可运行；修复未验收 | 640×360 RT；1280 64.3 FPS / 1920 44.4 FPS；before 截图 11 张 | failed 可能仍有可用诊断；GL Compatibility 深度纹理坑 |
| 3 | 风格化海洋 | T-20261126-010 → 021 → 011 QA → 012 复评 | 3D 水景/岸线 | QA + AD 双 REJECT | 6.2/10；太阳闪点 0 个 >0.65（参考 2274）；礁石白环 50% vs 1% | 局部整改≠全局通过；目标尺寸+25%+量化 |
| 4 | Swarmforge 百倍单位 | T-20261126-017 → 025 → 026 → 033（failed/WIP） | 自走棋/大规模单位 | 2D 生产级；3D WIP | 3000 目标 2932 单位 1080p 94.0 FPS / 125 dc；3D 41.3 FPS / 165 dc | MultiMesh + 字体批处理；2D 与 3D 实验分开验收 |
| 5 | Legionfall | T-20261127-017（failed）→ 018 → 019 → 020 → 021 → 022 → 023 | 3D RTS+TD+rogue | 内部 demo；外放 REJECT | 基线 36.8 FPS/727 dc → 41.1/292；峰值 22.4/642；6.4/10 | 美术合并改善基线，峰值需结构优化；P95 不是平均 |
| 6 | 修仙 auto-battler | T-20261128-001 → 002 → 003 → 004 → 005 | 竖屏 auto-battler | 可玩；QA/AD REJECT | 111 smoke/122 QA；720 113.5 FPS/P95 13.52ms；6.8/10；VFX 池 P1 | brief-first + 角色分离有效；性能好≠视觉过；P0 未修不签样 |
| 7 | 池底光斑 | T-20261127-016 | Shader/Voronoi | done | 93 smoke；1280 105.9 FPS/143 dc；1080 58.2/143 | 先做 F1/F2/gap 调试视图；单格教学对照；离线帧步进 |
| 8 | 雨镇/昼夜/遮挡/闪电取舍 | T-20261127-001（failed/WIP）→ 003（queued）；005/002（queued） | 2D VFX/光照 | 1 个 WIP，其余未开始 | 雨镇 92.3/82.4 FPS；1169 雨丝/1 dc；依赖未解除 | 失败父任务阻塞子任务；先重试父任务，不要同时开四条视觉线 |
| 9 | Action Forge 实测 | T-20261126-009 → 013 → 023 | 动画工具 | done | 库 85/89 非 250+；自动映射 17 骨；走路 hips yaw 178°；原创舞 8s/30fps | 工具宣称要实测；区分 clip 自带朝向；许可边界 |
| 10 | Blender 动捕 | T-20261127-004 → 012 | 动捕/动画修复 | done | 148/148 检测；关键帧 -91.19%；穿模 253.3/291.7 → 11.8/11.8mm | 插件不可得写阻塞；同款模型替代；量化穿模 |
| 11 | 净室植被生成 | T-20261129-001 | 程序化资产/Web | done | 45/45 Web 检查；headful 58–60 FPS；1920 关 vsync 116 FPS | 非商业参考只做功能研究；代码/资产/预设/UI 全原创 |

### 4.1 水面 Shader：诊断 → 参数整改 → QA 断链

**事实链**

- T-20261126-001：单水面 shader、16px 手绘 mask、8 邻域水深、BFS 分海/河/湖，1080p 世界 148 FPS / 带 HUD 131.2 FPS，dc 4/67。【事实】
- T-20261126-004：美术总监在 1920/1280 审查，2.0/5（加权 1.8），4 P0 / 3 P1 / 1 P2；结论“算法合格、画面像程序化调试图”。【事实】
- T-20261126-005：按 brief 整改，P0 全关；`WATER_SHADER_SMOKE_OK checks=151`；720p 默认 HUD 156.1 FPS，1080p 122.7 FPS；dc 11/14/75。【事实】
- T-20261126-006：**failed（aborted_tools）**，没有 QA 报告；T-20261126-007 仍 **queued**。这条链没有独立签样。【事实】

**可复用数据（before → after）**

| 指标 | T-004 before | T-005 after |
| --- | ---: | ---: |
| 海深 / 浅 L* | 42.0 / 43.2（近岸 +1.2） | 34.1 / 71.4 |
| 透沙浅水带 | 无 | ≥60 逻辑 px 沙底 |
| 河心 vs 草 L* | 47 vs 40–46（Δ1–7） | 35.0 vs 47.2（Δ12.2） |
| 焦散 9×9 高通 p95 | +1.12 L* | 4.52 L*，>2 L* 8.3% |
| 湿沙 / 干沙 L* | 湿沙不可见 | 61.6 / 83.7 |
| HUD 占屏 | 18.5% | 16.19% |

**可复用做法**：先让美术总监把“像调试图”拆成 11 条根因（平涂 teal、无沙底、硬切岸线、白沫连续线、无光照、构图无 hero…），再逐条给参数；artist 只改视觉层，保留单水面节点/无额外网格；QA 用同一机位 + 25%/4× 复测。**教训**：T-006 失败后没有重试就排 T-007，导致“整改完成”被误读成“已验收”。正确做法是先建 T-006 retry，再排复评。

**复现命令**

```bash
godot --headless --path godot-water-shader -s tools/smoke_water_shader.gd
godot --path godot-water-shader --resolution 1280x720 -s tools/probe_water_shader.gd
godot --path godot-water-shader -s tools/probe_water_shader_1080.gd
python3 godot-water-shader/tools/make_after_evidence.py
```

### 4.2 3D 像素水景：两段式 Viewport 与 failed 残留

**事实链**

- T-20261126-008：640×360 内部 RT + 2×/3× 最近邻 + 两段式 viewport；1280×720 avg 64.3 FPS / draw 137，1920×1080 SubViewport avg 44.4 FPS。【事实】
- 关键兼容性坑：GL Compatibility + SubViewport 下 `hint_depth_texture` 恒 0；“水体厚度”恒 0 导致接触泡沫铺满；后期读屏幕纹理会拿到早于水面的 backbuffer，水面消失。解法：WorldViewport 只渲染 3D，CompositeViewport 用 `canvas_item` 采样世界纹理做描边/量化；深度/法线调试改材质覆盖。【事实】
- T-20261126-018：**failed（API Connection closed）**；只留下 `docs/shots_before_t018/` 11 张与后处理/水下探针改动；黑点/脏噪修复没有 after 验收。【事实】
- T-20261126-019/020：仍 **queued**；没有鱼/场景修复与独立复评。【事实】

**可复用做法**：低分辨率 RT + 最近邻 + 顶点像素吸附 + 颜色/亮度描边；先做“上一帧/下一帧”对比和深度/法线/低分辨率调试视图；failed 任务先盘点 `git status`/残留分支/工具脚本，再决定续跑范围。

**复现命令**

```bash
godot --path godot-3d-pixel-water-fish --headless --quit-after 600
godot --path godot-3d-pixel-water-fish --headless -s tools/smoke_water_fish.gd
godot --path godot-3d-pixel-water-fish -s tools/probe_fps.gd
```

### 4.3 风格化海洋：岸线专项有效，但两个 P0 让整体 REJECT

**事实链**

- T-20261126-010 done：Gerstner 多层浪、深度色阶、泡沫、鼠标涟漪/落石、昼夜/雨；1280 96 FPS，1080 53.1 FPS。【事实】
- T-20261126-021 岸线专项：硬切色块/旧青色平板光晕消失；湿沙 3.6–6.0 m、透明浅水沙底、三带泡沫、拍岸进退、接触阴影成立；代价是 1080 从 53.1 降到 31.9 FPS（仍过 30）。【事实】
- T-20261126-011 QA：功能/交互/性能/版权 PASS，视觉 **REJECT**；P0 太阳高光 0 个 >0.8 亮斑；P0 礁石白环过亮过完整。【事实】
- T-20261126-012 AD 复评：**6.2/10，REJECT**；俯视水面 `L>0.65` 0 个（参考同区 2274），礁石白核角覆盖 50%（参考 1%）；浅水色 `#78aca2` vs 参考 `#1985ab`、焦散对比 0.049 vs 0.084。【事实】

**可复用做法**：局部专项整改要单独报“有效项/新 P0/P1”，不要用“岸线变好了”掩盖全局光照失败；用 25% 缩略图看白环是否变成白点；用角分箱统计白核覆盖率，而不是肉眼说“有点亮”。

**复现命令**

```bash
godot --headless --path godot-stylized-ocean-v2 -s tools/smoke_stylized_ocean.gd
godot --path godot-stylized-ocean-v2 -s tools/probe_stylized_ocean.gd
godot --path godot-stylized-ocean-v2 -s tools/qa_acceptance_stylized_ocean.gd
godot --path godot-stylized-ocean-v2 -s tools/qa_glint_sweep.gd
```

### 4.4 Swarmforge：3000 单位的正确指标是 94.0 FPS / 125 dc

**事实链**

- T-20261126-017 done：商店/升本/三合一/英雄/AI/贪婪潮/阵容码 + 扁平数组 + 空间哈希 + MultiMesh；3000 目标在每边 1500 上限下实际 2932 单位。【事实】
- T-20261126-025 brief → T-026 美术：单位/卡牌/棋盘/VFX/UI/字体全部重做；**3000 单位 1080p 94.0 FPS / 125 dc**（720p 126.5 FPS）；换字体前同构建 61.5 FPS；原型 739 dc。【事实】
- T-20261126-027/028：2D QA/AD 取消；T-20261126-033 3D 压测 **failed（API timeout）**，但留下 WIP 3D 模式与 `perf_3d.json`：1080p 3000 单位 41.3 FPS / 165 dc（无阴影），开阴影 23.0 FPS / 185 dc；720p 52.8 FPS；44 个 3D 节点 / 8 个 MultiMesh。【事实】

**可复用做法**：先做数据布局（扁平数组 + 连续侧区间 + 自适应逻辑步），再做 MultiMesh/字体批处理；把“2D 生产级”和“3D 实验”分成不同任务与验收，不把 WIP 指标当已验收。**口径校正**：36.8 FPS/714 dc 是 Legionfall，不是 Swarmforge。

**复现命令**

```bash
godot --headless --path godot-swarm-autobattler -s tools/smoke_swarm_battler.gd
godot --path godot-swarm-autobattler -s tools/perf_swarm.gd
godot --path godot-swarm-autobattler -s tools/perf_swarm_3d.gd
```

### 4.5 Legionfall：美术合并救不了峰值结构

**事实链**

- T-20261127-017 failed（API Connection closed）→ T-20261127-018 续跑：从 5200 行不可启动草稿修到 smoke 80/80、6 波 core 100、131 kills；720p 38.2 FPS / 714 dc，1080p 36.8 / 727 dc。【事实】
- T-20261127-019 brief：3.0/10，REJECT；P0-5 明确“714–727 dc、每单位多 MeshInstance、P95 已跌破 30fps”。【事实】
- T-20261127-020 美术 pass：顶点色合并把 727 → 292 dc，1080p 41.1 FPS，720p 55.6；但峰值 44 单位 + 8 塔仍 639 dc / 25.2 FPS。【事实】
- T-20261127-021 QA REJECT；T-20261127-022 AD **6.4/10 REJECT**；T-20261127-023 压测：720 基线 36.5–45.7 FPS / 295 dc；10 单位 26.4、100 单位 10.7、500 单位 2.0；HUD 5.2 vs HUD off 13.8；max build 16.8；VFX 6.7。【事实】

**可复用做法**：美术 pass 先做“结构合并”（顶点色/单 Mesh），但要在 brief 里写明“基线通过 ≠ 峰值通过”；压测作为独立任务，固定逻辑步长、保持计数、重场景最后跑、720/1080 分 fresh 进程、记录 loadavg。**预算建议**：720p 30fps 按“10 单位 + 10 敌人 + 3 塔”承诺；8 塔 + 20 敌人按 ~20fps 预算；峰值要 MultiMesh/全局血条/UI 缓存后才谈 30fps。【事实/推断】

**复现命令**

```bash
godot --headless --path godot-legion-td --quit-after 600
godot --headless --path godot-legion-td -s tools/smoke_legion_td.gd
godot --headless --path godot-legion-td -s tools/probe_legion_run.gd
LEGION_PERF_1080=1 godot --path godot-legion-td -s tools/perf_legion_td.gd
godot --path godot-legion-td -s tools/stress_legion_td.gd
```

### 4.6 修仙 auto-battler：brief-first + 独立角色链的完整样本

**事实链**

- T-20261128-001（designer）：原创修仙竖屏 3 人 auto-battler brief；明确“押阵接管”差异、MVP/非目标、竖屏 9:19.5、IP 边界、验收口径。【事实】
- T-20261128-002（artist）：3 chibi + 4 蚀灵 + Boss + 三层场景 + UI kit + 8 组 VFX；`ART_ASSETS_OK checks=120`。【事实】
- T-20261128-003（engineer）：`BattleSim` 逻辑/视图分离；`CULTIVATION_SMOKE_OK` 111；5/5 胜 77.87–78.53s；720×1600 avg 113.5 FPS / P95 13.52ms；1080×2400 avg 75.6 / P95 20.39ms；dc ~188。【事实】
- T-20261128-004（QA）：**REJECT**；122 项真实 GUI 验收发现 P1 VFX 池生命周期：`after_title_enter_vfx_active=0`，2s 后 warn 仍 `t=0.0/visible=true`。【事实】
- T-20261128-005（AD 复评）：**REJECT 6.8/10**；P0 VFX 未修；L* Δ（沈 +10.7/Boss +7.8/炭傀 +0.7）、剪影 IoU 0.630–0.742、UI 文本对比 5.1–16.6:1。【事实】

**可复用做法**：先 brief 再实现，角色链完整；QA 用独立探针发现运行期对象池 bug（静态资产检查发现不了）；性能达标不等于视觉可放行；P0 未修不签样。**教训**：数值调整合并了 ATK/Boss HP 多个变量，未按单变量；QA 若要严谨复测应回到单变量。【事实】

**复现命令**

```bash
godot --path godot-cultivation-autobattler -s tools/smoke_cultivation.gd
godot --headless --path godot-cultivation-autobattler -s tools/balance_sim.gd
godot --path godot-cultivation-autobattler -s tools/perf_battle.gd
godot --path godot-cultivation-autobattler -s tools/qa_acceptance.gd
godot --path godot-cultivation-autobattler -s tools/qa_probe_vfx.gd
```

### 4.7 池底光斑：Voronoi F1/F2 的可调试实现

**事实链**

- T-20261127-016 done：3×3 邻域 F1/F2/F3；`gap = max(F2−F1−threshold,0)`，`core = exp(-(gap/width)^2)`；宽柔光、F3 交点鼓结、domain warp、低频 gather、鼠标聚焦；单格教学对照。【事实】
- 先输出 F1/F2/gap 调试图，再做平面 shader，最后上池底/圆石；scale 从 2.35 → 1.18 → 1.02 → 0.72（约 17–20 个主格宽）。【事实】
- 93 项 smoke；1280×720 105.9 FPS / 143 dc；1920×1080 58.2 FPS / 143 dc；GIF 29MB → 16MB（800px/12fps/160 色）。【事实】
- 参考视频实际只拿到 852×480（匿名接口），高清 1440p 细节对比不可得；已在文档写限制。【事实】

**可复用做法**：Shader 类任务先做“中间量可视化”（F1/F2/gap/单格 vs 3×3），再做最终材质；离线帧步进（显式写 `u_time` 与相机位姿）保证视频节奏不受渲染速度影响；截图批量写盘会让 FPS 显示失真，正式性能用 probe。

**复现命令**

```bash
godot --headless --path godot-pool-caustics -s tools/smoke_pool_caustics.gd
godot --path godot-pool-caustics -s tools/probe_pool_caustics.gd
./tools/verify.sh
```

### 4.8 雨镇/昼夜/遮挡/连锁闪电：队列取舍与依赖

**事实链**

- T-20261127-001（雨只下在镜头里）台账 **failed（API timeout）**；仓库有 WIP `godot-camera-rain-town/`：1169 条雨丝 / 1 dc，720p 92.3 FPS、1080p 82.4 FPS；README 标注 WIP/T-001 仍在验收。【事实】
- T-20261127-003（昼夜/窗户灯光）**queued**，父任务 T-001；T-20261127-005（角色遮挡 4 种）、T-20261127-002（连锁闪电）**queued**，仓库暂无对应工程。【事实】

**可复用做法**：视觉 demo 也有依赖关系；父任务 failed 时，先建 retry 把父任务跑通，再启动子任务。不要同时开四条视觉线导致队列拥塞。雨镇+昼夜可以合并成一个 vertical slice（同一场景、同一像素管线），减少重复搭建。**推断**：先做雨镇 retry（保留 WIP 工程）→ 再加昼夜 → 最后做遮挡/闪电；每条线单独 QA/媒体。

**复现命令**

```bash
godot --path godot-camera-rain-town
godot --headless --path godot-camera-rain-town --quit-after 600
```

### 4.9 Action Forge：工具实测要拆穿“250+”

**事实链**

- T-20261126-009：Action Forge Beta `20261125.274ae9a7`，免登录、文件本地读取；把 Michelle Walk（65 骨）重定向到 KayKit Rogue（41 骨），自动映射 17 骨；Godot 720p 52.4 FPS；`SMOKE_OK`。【事实】
- T-20261126-013：库 UI 85 / manifest 89，**250+ 不成立**；分层 upper-body mask 上半身差 0.40–1.26 rad、腿 ≤0.0008 rad；Walk root 0.3371 m（标称 1.30 m 的 26%）、支撑滑 0.417 m；Michelle raw AABB 2.692 m（源 1.664 m 的 1.618×），需手动 0.618×。【事实】
- T-20261126-023：走路方向错在 Michelle clip 的 **180° hips yaw**（实测 178°），不是模型/预览代码/导出根旋转；`glb_yaw_fix.py` 烘焙后 8 方向 body 1.2–6.4°、boot 0.5–9.5°，位移点积 1.000；原创偶像鸡舞 8.000s/30fps、41 骨/12 mesh、seam 0.0010 rad；1280×720 78.3 FPS。【事实】
- 许可：Action Forge 代码 © CGstuff，闭源；内置库动画 CC0（Quaternius）；Mixamo 样例沿用仓库条款，公开/再分发前需确认。【事实】

**可复用做法**：工具评测必须区分“宣称/内置/站点外资源”；对每个 clip 单独记录 rest forward；走路朝向用 8 方向定量表，不靠看视频；工具只能当补充，不能替代 Mixamo 的自动绑定/库质量。

**复现命令**

```bash
godot --headless --path action-forge-test/godot -s tools/smoke.gd
godot --headless --path action-forge-test/godot -s tools/smoke_layered.gd
godot --headless --path action-forge-test/godot -s tools/smoke_walkmove.gd
```

### 4.10 Blender 动捕：插件不可得时的可复现替代

**事实链**

- T-20261127-004：Pose_AI 无公开下载；准确模式依赖 ExMR/SAM2/SMPL-X/MANO，约 11GB 显存、模型需注册；macOS 仅 Apple Silicon，Intel Mac 被 installer 拒绝。→ 出具可复现阻塞报告，不做登录/绕过。【事实】
- 替代：MediaPipe PoseLandmarker Heavy + HandLandmarker（与 Pose_AI fast-mode 同模型）处理 148 帧/4.93s；148/148 检测，CPU 0.104 s/帧；18 骨源骨架 → animation-retarget-kit → KayKit Rogue（41 骨/12 mesh/26 轨）；关键帧 60,680 → 5,346（-91.19%）；GLB 644 → 413 KB；`MOCAP_SMOKE_OK`。【事实】
- T-20261127-012 穿模修复：可见手区最大穿模 L 253.3 / R 291.7 mm → L 11.8 / R 11.8 mm；脚 mesh 最低 -174.36/-159.43 mm、148/145 帧 <0 → +1.0/+1.0 mm、0 帧 <0；支撑滑 0.2315 → 0.1696 m（仍高于 HUD 0.213）；髋 5.01 → 6.35 cm；clean GLB 321 KB/7 mesh/41 骨/4.9333s/24 轨。【事实】
- 许可：Pose_AI 许可未公开；ExMR/GVHMR 非商用；SMPL-X/MANO 受限；MediaPipe Apache-2.0；导出动画仅为技术验证。【事实】

**可复用做法**：工具不可得时，先写“阻塞证据 + 替代路径”，不要伪造成功；替代验证要标“不是插件本体”；穿模/脚滑用射线/骨净距/逐帧表量化；fast mode 只做原型/previs，不当生产级。

**复现命令**

```bash
bash blender-mocap-plugin-test/scripts/setup_env.sh
python3 blender-mocap-plugin-test/scripts/run_mediapipe.py
godot --headless --path blender-mocap-plugin-test/godot -s tools/smoke.gd
```

### 4.11 净室植被生成：非商业参考的边界

**事实链**

- T-20261129-001 done：参考 B 站“一键生成风格化植物”与 `koerye/foliage-mass-prototype`（**Non-Commercial Software License**）；只提取功能清单，未下载/复制/改写/再分发其代码、资产、预设、UI、品牌。【事实】
- 实现：Three.js r180 本地 vendor（MIT）、无 CDN/无网络请求；树/竹/灌木/草/花/岩石至少 4 类；参数/预设/随机/实时预览/LOD0–2/GLB 导出；45/45 Web 检查、0 console error/warning；headful 58–60 FPS，1920 关 vsync 116 FPS；无头 Chromium 21–32 FPS 仅回归参考。【事实】
- `CREDITS.md` 记录 three.js MIT 与参考边界；GLB 是静态 PBR 资产，风动/描边不写入 GLB。【事实】

**可复用做法**：非商业工具只能做“功能层研究”；净室实现要记录“没有下载/复用/再分发”；许可证矩阵写进 CREDITS；浏览器性能要分 headful/headless，headless 数字不能当用户体验。

**复现命令**

```bash
python3 -m http.server 8722 --directory foliage-forge
node foliage-forge/tests/web-check.js
```

---

## 5. 反模式与失败教训

| 反模式 | 症状 | 证据/案例 | 修复 |
| --- | --- | --- | --- |
| 一个 engineer 做美术+程序+QA | 美术方向由实现者自定、QA 自签 | T-20261120-008 stopped；改由 T-20261120-009 artist | 一任务一角色；QA/复评分派独立 agent |
| 用“看起来更好”代替指标 | 整改后无法判断是否通过 | T-20261126-004 的 11 条根因/12 维评分是正例 | 每个 P0 写指标+阈值+复现命令 |
| 不做参考帧/前后对照 | 改完不知道变了什么 | T-20261126-005 同机位 before/after；T-20261127-022 独立重跑 | 固定机位/时间/分辨率；25%/4×/灰阶 |
| 只看平均 FPS | 平均过 30，P95 已跌破 | Legionfall 1080p 36.8 FPS / P95 36.73ms | 报 P95/P99/1% low + dc + 规模曲线 |
| 在负载机器上测 FPS | 同场景差 15–50% | T-20261127-023 记录 load 2.6–9.1 | 记录 loadavg；fresh 进程；重场景最后跑 |
| 截图里的 FPS 当性能 | 截图写盘把 FPS 拖到 3–19 | T-20261126-029、T-20261127-016 | 正式性能用独立 probe；截图只作 UI 证据 |
| commit_paths 漏媒体/QA/压测 | 工作区留尾巴、归档缺证据 | 任务 JSON 规则见 [`docs/task-routing.md`](../task-routing.md) §6 | `commit_paths` 覆盖项目+计划+QA+媒体 |
| README 只列路径无图/GIF | 用户看不到效果 | T-20261129-002 修 62/65 项目 | 1–3 图 + 1 GIF + MP4；相对路径 |
| 失败任务无声消失 | 后续任务不知道残留/能否续跑 | T-20261126-006/018、T-20261127-001 | result 写最后状态/残留/命令/下一步 |
| 非商业工具/第三方 IP 混入 | 许可风险 | foliage 参考 Non-Commercial；Pose_AI 模型受限 | CREDITS + 净室 + 许可矩阵 |
| 不检查引擎/工具版本 | 用不存在的 API/崩溃 | Godot 4.6 无 Trail3D；GPUParticles trails 仅 Forward+/Mobile；Blender 4.2 EEVEE 在 Intel SIGSEGV | 版本表 + 降级方案 + 实测 |
| 每单位 Node / 每帧全量 HUD | 规模一上来就崩 | Legionfall 7.8 dc/单位；HUD 5.2 vs 13.8 FPS | MultiMesh/合批/10Hz HUD/缓存文本 |
| 参考帧/素材入库 | 版权与仓库体积风险 | 各项目参考帧均放 `/tmp` | `/tmp` + 只写结论 |
| 任务链另起孤岛文档 | 后续找不到上下文 | follow-up 规则 | 续父任务线程；写回原项目 docs |
| 重复造轮子/不沉淀 | 每个项目重写水/影/UI，坑重复踩 | T-20261126-006 后仍排 T-007；多项目同水面 | 先查 `game-tech/INDEX.md`；完成后抽取条目 + `tech_refs` |
| Godot `:=` 推断踩坑 | 满屏 Parse Error | T-20261125-003、T-20261127-018 | 显式类型；先 `--headless --editor --quit` |

**最贵的三个教训**

1. **性能结构问题不能靠美术修。** Legionfall 从 727 dc 降到 292 dc 是真实进步，但峰值仍 642 dc/22.4 FPS；要 30fps 必须 MultiMesh/全局血条/UI 合批/LOD。【事实】
2. **运行期 bug 只有运行期证据能抓。** 修仙 auto-battler 静态资产检查 120 项通过，QA 的 VFX 池探针才发现每次开局 VFX 冻结。【事实】
3. **“失败”不等于“没产物”。** T-20261126-033、T-20261127-001 都 failed，但留下可用的 WIP 工程/性能数据；续跑前先盘点，能省一轮重写。【事实】

---

## 6. 工具矩阵（内部 + 外部）

### 6.1 内部任务流水线

| 工具 | 用途 | 命令/入口 | 许可 | 已知坑/边界 |
| --- | --- | --- | --- | --- |
| `tools/task_dispatcher.py` | 排队、依赖、detached worker、结果通知 | `enqueue --file` / `list` / `status <id>` | 仓库内部 | 默认 3 并行（`CC_TASK_WORKERS`）；`depends_on` 需父任务 done + Git 发布；cc-connect 单会话串行，主 Agent 必须秒回 |
| `tools/git_publisher.py` | 按 `commit_paths` 提交/推送 | `publish <id>` / `publish-all` / `status` / `daemon` | 仓库内部 | 只 add 声明路径；不 force；并发用 `git.lock`；冲突需人工 |
| `tools/task_monitor.py` | 队列/worker/Git 发布巡检 | `--force` / `--json` / `--reset-state` | 仓库内部 | 只覆盖生命周期，不替代 QA；阈值 `--cpu-stall-min 30`、`--max-run-min 120`、`--blocked-min 180` |
| `tools/sync_game_task.py` | 把 `modelfw_demo` tracked HEAD 同步到 `game_task` | `--target ../game_task --dry-run` / `--commit --push` | 仓库内部 | 只同步 `git archive HEAD`；白名单+密钥扫描；单文件 >100MB 拒绝；不 force |

### 6.2 参考拆解/媒体

| 工具 | 用途 | 命令/入口 | 许可 | 已知坑/边界 |
| --- | --- | --- | --- | --- |
| `yt-dlp` | 下载参考视频到 `/tmp` | `yt-dlp -f "bv*+ba/b" -o ref.mp4 "<URL>"` | Unlicense/公共工具 | B 站常见 SSL EOF；换 UA/Referer/代理可能仍失败；T-20261127-016 用 `curl`+匿名流降级 |
| `ffmpeg` / `ffprobe` | 抽帧、contact sheet、GIF/MP4、时长校验 | `ffmpeg -i ref.mp4 -vf fps=1/5,...`；`ffprobe -show_entries format=duration` | LGPL/GPL（按构建） | GIF 调色板 `palettegen` + bayer；GIF 时间单位 10ms，24fps 用 40/50ms 交替 |
| Playwright（MCP/CLI） | 浏览器交互、file:// HTML 截图、console/网络检查 | `browser_navigate` / `browser_take_screenshot` / `browser_console_messages` | Apache-2.0 | `file://` 无 CDN 时也要检查外部请求；首次 canvas 读回可能为空（PNG<20KB 视为空帧重试） |
| `Pillow`/`NumPy` | L*/WCAG/像素采样/白核统计/剪影 IoU | 项目内 `art_check.py`/`measure_*.py` | BSD/MIT | WCAG 用相对亮度 Y，不要拿 L* 直接代；25% 必须用真实背景 |

### 6.3 引擎/DCC/资产生成

| 工具 | 用途 | 命令/入口 | 许可 | 已知坑/边界 |
| --- | --- | --- | --- | --- |
| Godot 4.6 headless | smoke、启动回归、固定步长压测 | `godot --headless --path <proj> --quit-after 600`；`-s tools/smoke_*.gd` | MIT | `:=` 对 Variant/未类型化容器会 Parse Error；先 `--headless --editor --quit` 注册 `class_name` |
| Godot SubViewport | 1920×1080 离屏截图/性能、720 真实视口 | `SubViewport(size=1920×1080)` + `size_2d_override` | MIT | SubViewport 不含 HUD（world_3d only）；截图读回会拖低 HUD FPS；GL Compatibility 下 `hint_depth_texture` 在 SubViewport 可能恒 0 |
| Godot Movie Maker | 10s MP4/GIF 录屏 | `--write-movie` / 项目 `video_*.gd` | MIT | 录制环境 FPS 不是性能基准；离线采集要显式写时间/相机位姿 |
| Godot 粒子/拖尾 | VFX | `GPUParticles3D.trail_enabled` + `RibbonTrailMesh` | MIT | **4.6 无 `Trail3D`（4.8+）**；粒子 trails 仅 Forward+/Mobile，不支持 Compatibility；Compatibility 用 `Line2D`/`ArrayMesh`/flipbook |
| Blender 3.4.1 | 建模/绑骨/形态键/渲染 | `/Applications/Blender.app/Contents/MacOS/Blender -b -P script.py` | GPL | 3.4 glTF：`export_nla_strips=False` 才合并 active action；形态键不能 `export_apply`；`frame_start=0` 才得干净 0s 起点 |
| Blender 4.2 | 新版本工具/插件 | 同上 | GPL | **EEVEE Next 在 Intel HD 6000 上 SIGSEGV**；本机渲染用 3.4.1 EEVEE Legacy；插件兼容性要单独验 |
| Tripo（图生 3D） | 原创参考图 → GLB | `tools/tripo/`；`TRIPO_API_KEY` 只走 env/team secret | 商业服务条款 | 预算 credits；原创参考图；不复制 IP；生成物要清理/重拓扑/绑骨后再进游戏 |
| Action Forge | 动画重定向/分层/导出 | `https://actionforge.app/`（Beta） | 代码 © CGstuff，闭源；库动画 CC0；导出受素材条款 | 免登录/本地读取；自动映射 17 骨；250+ 不成立（85/89）；root-motion/尺度需后处理 |
| MediaPipe / Pose_AI | 视频动捕 | MediaPipe `PoseLandmarker`/`HandLandmarker`；Pose_AI 插件 | MediaPipe Apache-2.0；Pose_AI 许可未公开 | Pose_AI 无公开下载、Intel Mac 被拒；准确模式 ExMR/GVHMR 非商用、SMPL-X/MANO 受限；fast mode 只做 previs |
| three.js r180（本地 vendor） | Web 3D/程序化资产 | `foliage-forge/vendor/` | MIT | 无 CDN；GLB 是静态 PBR；风动/描边只存在预览，不写入 GLB |

---

## 7. Checklists / 模板

### 7.1 新复刻任务一页 checklist

**A. 开工前（G0）**

- [ ] 参考链接、时长、分辨率、UP/作者、访问日期已记录
- [ ] 抽帧 ≥10 张，逐段机制/视觉语言表已写
- [ ] 只复刻抽象机制/视觉语言；角色/UI/素材/品牌原创或 CC0/许可
- [ ] 先查 `game-assets/`：能复用的写 `asset_ids` + 许可/署名，不重复生成/下载
- [ ] 先查 `game-tech/INDEX.md`：选 1–3 条写 `tech_refs`；不复用写理由，不重复造轮子
- [ ] 目标玩家、核心动词、MVP、非目标、验收口径已写
- [ ] 目标分辨率/设备/性能预算已写（默认 1280×720 最低、1920×1080 目标、Intel HD 6000 30fps+）
- [ ] 任务 JSON 的 `category`/`plan_file`/`agent`/`commit_paths` 已填；follow-up 带 `parent`/`followup_of`/`root_task`/`context_paths`
- [ ] 游戏任务已把 `gamedev-router` → 2–3 个 active skills 的约束写进 prompt；版本核对（Godot 4.6 / three r180）已看

**B. 实现中（G1/G2）**

- [ ] 逻辑/视图分离；固定种子；headless 可跑
- [ ] 已读 `gamedev-router` + 2–3 个 active `SKILL.md`；没有批量加载/加载未激活引擎
- [ ] smoke 覆盖核心循环/输入/重开/边界；末行 `*_SMOKE_OK`
- [ ] 真实 GPU 启动 0 ERROR；console 0 SCRIPT ERROR
- [ ] 性能工具：vsync off、预热 60 帧、8s 采样、P95/P99/dc/对象数/loadavg
- [ ] 60 帧以上时没有每单位 Node；大规模用 MultiMesh/合批/空间哈希/自适应步长
- [ ] 复用的 `game-tech` 条目已读参数/坑；偏离默认值记录原因与实测
- [ ] 视觉文件归 artist，玩法/性能归 engineer；没有跨角色自审

**C. 验收/交付（G3–G6）**

- [ ] 每个 P0 有目标尺寸 before/after + 量化指标 + 复现命令
- [ ] 25% 缩略、灰阶、纯黑剪影、4× 局部都看过
- [ ] QA 独立签字；美术复评独立签字；P0 全关；外放 ≥7.0
- [ ] README「效果展示」：1–3 图 + 1 GIF（或视频）+ MP4 相对链接
- [ ] 媒体已用 `cc-connect send --image/--video` 发 1–3 个代表性附件
- [ ] 新方案/参数/坑已按 `game-tech/templates/tech-extraction.md` 抽取；INDEX/CREDITS 已更新
- [ ] `commit_paths` 覆盖项目/计划/QA/压测/媒体/game-tech；`git status` 无尾巴
- [ ] `python3 tools/sync_game_task.py --target ../game_task --commit --push` 成功，或报告最后命令/错误

### 7.2 参考拆解模板

```markdown
# 参考拆解 · <项目>
- 来源：<URL/UP/时长/分辨率/访问日期>
- 抽帧：<时间点列表>；存放 /tmp/<slug>（不入库）
- 逐段表：时间 | 画面 | 机制 | 可复用抽象 | 放弃元素
- 视觉语言：色温/明度关系/材质/构图/镜头/节奏
- IP 边界：只借鉴 <列表>；禁止复制 <列表>
- 待确认：<不确定处，标推断>
```

### 7.3 原创/许可 checklist

- [ ] 每个资产有来源/作者/许可/生成工具；写入 `CREDITS.md`
- [ ] CC0 资产保留 LICENSE/SOURCE；商标/品牌不随 CC0 授权
- [ ] 非商业工具/模型只做研究；未进入构建/宣传/商业链
- [ ] 参考图/视频/抽帧只在 `/tmp`；仓库无版权素材
- [ ] 字体 OFL/Apache 等许可可再分发；子集化后仍保留许可
- [ ] 生成式资产（Tripo/图像/音频）记录模型/版本/提示词/参考图来源

### 7.4 美术 brief 模板

```markdown
# 美术 brief · <项目> · <build/commit>
- 目标显示：1920×1080 / 1280×720；25% 缩略 480×270
- 参考语言：只写抽象（色温/明度/材质/构图），不贴参考画面
- 评分表：维度 | 权重 | 当前 | 门槛 | 目标 | 证据
- P0-1：问题/证据/根因/改法（参数）/验收（阈值+命令）
- P1/P2：同上
- fail-closed 矩阵：任一 P0 红 → REJECT
- 资产清单/性能预算/文件所有权
- NOT ASSESSED：<没测的项>
```

### 7.5 性能预算模板

```markdown
# 性能预算 · <项目>
- 设备/引擎/渲染器：Intel HD 6000 / Godot 4.6 / GL Compatibility / vsync off
- 分辨率：1280×720（最低）/ 1920×1080（目标）
- 规模：<单位/敌人/塔/VFX/UI>
- 目标：avg ≥30 FPS；P95 ≤33.3ms；1% low ≥30fps
- draw calls：<预算>；每单位 ≤<n> dc；峰值 ≤<n> dc
- 内存/显存/三角面/节点数：<预算>
- 采样：预热 60 帧 + 8s；fresh 进程；记录 loadavg；重场景最后跑
- 降级：720p / 每边上限 / 关阴影 / 关 VFX / 降低 UI 刷新率
```

### 7.6 QA / 美术复评 checklist

**QA**

- [ ] smoke/回归/输入/重开/存档/边界
- [ ] 是否复用 `game-tech` 已有方案？重复造轮子/偏离参数有理由？
- [ ] 真实 GPU 720/1080 截图；0 console ERROR
- [ ] FPS/P95/P99/dc/对象/三角面/loadavg
- [ ] 每个 P0 的复现命令与证据路径
- [ ] NOT ASSESSED 写清楚；不臆造
- [ ] 结论 PASS/REJECT；失败给最小复现

**美术复评**

- [ ] 是否复用 `game-tech` 已有视觉方案？偏离/重写有理由？
- [ ] 目标尺寸 100% + 25% + 灰阶 + 纯黑剪影 + 4× 局部
- [ ] L*/WCAG/ΔE/剪影 IoU/亮斑/白核/字号/点击区
- [ ] 每个 P0 有 before/after；通过项不能抵消失败项
- [ ] 加权分 + 外放门槛（≥7.0）+ P0 全关
- [ ] 结论 APPROVE/CONCERNS/REJECT；REJECT 给下一轮 P0–P2

### 7.7 媒体 / README checklist

- [ ] `## 效果展示` 位于标题/简介之后、运行说明之前
- [ ] 1–3 张关键截图（相对路径，文件存在）
- [ ] 1 个 GIF（≤8MB，5–6s，640–880 宽，10–12fps）或视频链接
- [ ] 完整 MP4 相对链接；没有 GIF 时从 MP4 转
- [ ] 不用外链 CDN；WIP/failed/无媒体明确标注
- [ ] 媒体来自真实 GPU/真实浏览器，不是 mockup

### 7.8 Git / 同步 checklist

- [ ] task JSON `commit_paths` 覆盖项目/计划/QA/压测/媒体/经验文档/game-tech
- [ ] 新增/修改 `game-assets/` 时 `import_asset.py verify` 全绿；sync 前已提交
- [ ] 新增/修改 `game-tech/` 时 README §6 链接/密钥/索引自检全绿；sync 前已提交
- [ ] `git status` 无遗漏；无密钥/会话 ID/参考素材
- [ ] `git_publisher` 提交/推送成功；不 force
- [ ] `sync_game_task.py --target ../game_task --commit --push` 成功
- [ ] 计划文件状态改为 done，产出路径填写

**模板链接**

- 任务 JSON 模板：[`docs/workflows/agent-routing.md`](agent-routing.md) §5
- 任务记录/规划格式：[`docs/task-routing.md`](../task-routing.md) §3
- worker prompt 模板：[`docs/task-routing.md`](../task-routing.md) §4
- 玩法创新模板：[`docs/templates/gameplay-idea-brief.md`](../templates/gameplay-idea-brief.md)、[`docs/templates/gameplay-innovation-scorecard.md`](../templates/gameplay-innovation-scorecard.md)
- 打击感审计模板：[`docs/templates/hit-feel-audit.md`](../templates/hit-feel-audit.md)
- 单日 3D 美术原型工作流（GPT-6.3 Astra 四步法，2026-12-16）：[`gpt63-astra-game-day.md`](gpt63-astra-game-day.md)
- Token 管够 × AI 办公室工作流（视频拆解 + 7 环工作流 + T-20261216-006 最小试验方案，2026-12-16）：[`token-abound-office.md`](token-abound-office.md)

---

## 8. 指标建议

> 只给范围；每条标来源。新项目先用“基线 + 预算”，跑完再按实测调整。

### 8.1 性能

| 指标 | 建议范围 | 来源/说明 |
| --- | --- | --- |
| 平均 FPS | Intel HD 6000 / GL Compatibility：≥30 FPS；2D/轻 3D 目标 60+ | 所有项目的硬门槛；Swarmforge 2D 94–190，水面 113–172，池底 58–106 |
| P95 帧时间 | 30fps 硬线 ≤33.3ms；目标 ≤28ms；60fps 目标 ≤16.7ms | Legionfall T-019/T-023 的严格口径 |
| 1% low | ≥30fps（33.3ms） | Legionfall 1080p 36.8 avg 但 P95 36.73ms → 不达标 |
| Draw calls | 2D 实例化 ≤150（Swarmforge 125）；低模 3D 基线 ≤300（Legionfall 292）；峰值硬上限 450–550 | T-20261127-019 P0-5；T-20261127-023 |
| 每单位 dc | 合并后 ≤6；目标 ≤2–4 | Legionfall 7.8 → 292 dc/44 单位；Swarmforge 单位+FX 2 dc |
| 节点数 | 战斗视图不随单位数增长（Swarmforge 100/1000/3000 都是 9 个子节点） | `godot-swarm-autobattler/docs/TECH.md` |
| 规模曲线 | 至少 10/100/500/峰值；报全部点，不只报通过点 | T-20261127-023 的 units/enemies/towers 矩阵 |
| 测量环境 | vsync off、`Engine.max_fps=0`、预热 60 帧、8s 采样、记录 loadavg、fresh 进程 | T-20261127-023；T-20261126-029 |

### 8.2 视觉/可读性

| 指标 | 建议范围 | 来源/说明 |
| --- | --- | --- |
| 角色/敌人 vs 背景 ΔL* | ≥10–18（角色 18–20；敌人 18；小怪可 10–12） | Cultivation T-005：沈 +10.7 最弱、岑 +38.4；Legionfall T-019 要求敌人 ≥18、玩家 ≥20 |
| 剪影 IoU | 不同兵种两两 ≤0.60–0.74；同模必须拆 | Legionfall 0.586 通过；Cultivation 0.630–0.742 偏高；T-20261121-043 同模退化成团块 |
| 文本对比 | 正文 ≥4.5:1；大字 ≥3:1；Cultivation 实测 5.1–16.6:1 | WCAG；T-20261121-043；T-20261128-005 |
| 字号 | 1080p 关键信息 ≥24px；720p 物理 ≥16px；按钮 ≥44（720：32） | Legionfall T-019 P0-4 |
| 高光/闪点 | 目标：水面 L≥0.80 ≥300px、L≥0.90 ≥100px（1280）；参考对比 | Stylized ocean T-012 P0-1；参考 30s 有 2274 个 >0.65 |
| 白核/白环 | 25% 下不能成白点；角分箱白核 ≤1–5% | Stylized ocean T-012：50% → REJECT |
| 焦散/细节对比 | p95−p50 ≥2–4 L*；>2 L* 像素 ≥8% | 水面 T-005：4.52 L*、8.3% |
| 过曝 | 全屏 >245 ≤2%；HUD 面积 ≤25% | Legionfall T-019 P0-4/P1-1 |
| 25% 缩略 | 480×270/320×180；关键单位/塔/卡可辨 | 所有视觉评审；Swarmforge 25% 只保证稀有度/费用/×N |

### 8.3 证据/交付

| 指标 | 建议范围 | 来源/说明 |
| --- | --- | --- |
| Smoke | 小项目 53–93；大项目 111–123；0 failures | 水面 151、池底 93、Swarmforge 123、Cultivation 111、Legionfall 80 |
| Console | 0 SCRIPT ERROR / 0 ERROR / 0 WARNING（允许平台警告需注明） | 各项目验收 |
| 截图 | 1920×1080 ≥6–14 张；1280×720 ≥4–6 张；25%/4×/剪影/灰度 | 水面 16 张、Legionfall 9 张、Cultivation 11 张 |
| 视频 | 10s MP4（1280/1920，15–30fps）+ GIF（5–10s，≤8MB） | 各项目 README |
| README 效果展示 | 1–3 图 + 1 GIF + 1 MP4 链接 | T-20261129-002：62/65 已更新，63 含 GIF |
| 任务回退率 | 台账快照 151 条：failed 14 + stopped 1 ≈ 9.9%；可追踪续跑成功 7 组 | 2026-11-29 统计；目标 <15%【推断】 |
| 依赖阻塞 | 父任务 failed 时不启动子任务；阻塞超过 180 分钟告警 | `task_monitor` `--blocked-min 180` |
| 技术沉淀 | 每个复刻任务完成后新增/更新 `game-tech` 条目；至少 3 条有真实性能/验收数据 | 2026-11-30 首批 20 条；`tech_refs` 写进 task JSON；QA/复评检查复用 |

### 8.4 任务台账快照（2026-11-29）

| 状态 | 数量 | 说明 |
| --- | ---: | --- |
| done | 122 | 含所有角色/类型 |
| failed | 14 | API 断连/超时/aborted_tools/SIGTERM |
| stopped | 1 | T-20261120-008 engineer 做美术被停止 |
| canceled | 5 | 目标误判/计划取消（如 T-20261126-027/028） |
| queued | 8 | 视觉依赖未解除（如 T-20261127-003/005/002） |
| running | 1 | 本 playbook 任务 |
| **合计** | **151** | 跨 game-demos/3d-assets/research-docs/infra |

> 统计口径：按规划文件 `## T-...` 块与 `- 状态:` 行计数；同一任务重复块只计一次。**【事实】** 任务回退率 = (failed+stopped)/总数 ≈ 9.9%；续跑成功至少 7 组（T-20261121-008→009、T-20261121-020→040、T-20261121-028→041、T-20261121-039→T-20261125-003、T-20261120-004→006、T-20261127-007→011、T-20261127-017→018）。【事实】

---

## 9. 来源

### 9.1 任务/文档

| 来源 | 用途 |
| --- | --- |
| `docs/task-plans/game-demos.md` | 151 条台账中的游戏任务、状态、指标、失败链 |
| `docs/task-plans/3d-assets.md` | Action Forge、Blender 动捕、Tripo、Blender 能力测试 |
| `docs/task-plans/infra.md` | dispatcher/git/sync/README 任务 |
| `docs/task-plans/research-docs.md` | 调研/文档/交互 HTML 方法 |
| `docs/experience/*.md` | 13 篇可复用经验（长安评审、眨眼、波次救援、Emberhold 3D、走路标定、3渲2 GIF、修仙、Legionfall） |
| `docs/readme-media-index.md` | 65 项目、62 已更新、63 GIF、57 MP4 的媒体统计 |
| `docs/workflows/agent-routing.md` | 路由架构、任务 JSON、Git/同步流程、game-tech 规则 |
| `docs/task-routing.md` | follow-up、worker prompt、媒体/README/Git 规则 |
| `game-tech/` | 20 条通用方案、`INDEX.md`、`templates/`、`CREDITS.md`；`tech_refs` 复用与完成后抽取 |
| `godot-water-shader/docs/art-review-T-20261126-004.md`、`docs/迭代记录.md` §7/§12、`docs/TECH.md` §9 | 水面 before/after、性能 |
| `godot-3d-pixel-water-fish/docs/TECH.md`、`docs/迭代记录.md`、`docs/verification.txt` | 两段式 viewport、性能、兼容性坑 |
| `godot-stylized-ocean-v2/docs/qa-T-20261126-011.md`、`docs/art-review-final-T-20261126-012.md`、`docs/迭代记录.md` §7 | 岸线整改、P0、6.2/10 |
| `godot-swarm-autobattler/docs/TECH.md` §7–§8、`README.md`、`docs/perf_3d.json` | 3000 单位 94.0/125、3D WIP 41.3/165 |
| `godot-legion-td/docs/TECH.md`、`docs/art-review-T-20261127-019.md`、`docs/art-pass-T-20261127-020.md`、`docs/qa-T-20261127-021.md`、`docs/art-review-final-T-20261127-022.md`、`docs/stress_T-20261127-023.md` | 36.8/727 → 41.1/292、峰值 22.4/642、6.4/10、压测 |
| `godot-cultivation-autobattler/docs/qa-T-20261128-004.md`、`docs/art-review-final-T-20261128-005.md`、`docs/TECH.md`、`README.md` | 111/122 checks、113.5/75.6 FPS、VFX 池 P1、6.8/10 |
| `godot-pool-caustics/docs/TECH.md`、`docs/迭代记录.md` | Voronoi F1/F2/F3、93 smoke、105.9/58.2 FPS |
| `godot-camera-rain-town/README.md` | WIP 雨镇、1169 雨丝、92.3/82.4 FPS |
| `action-forge-test/docs/action-forge-test.md`、`README.md`、`CREDITS.md` | 85/89 库、17 骨、yaw 178°、原创舞、许可 |
| `blender-mocap-plugin-test/docs/blender-mocap-plugin-test.md`、`docs/PLUGIN_AVAILABILITY.md`、`CREDITS.md` | Pose_AI 阻塞、MediaPipe 替代、穿模数据、许可 |
| `foliage-forge/README.md`、`CREDITS.md`、`docs/TECH.md`、`validation/web-check.json` | 净室边界、45/45、58–60 FPS |
| `docs/2d-map-3d-trail-options.md` | Godot 4.6 无 Trail3D、粒子 trails 仅 Forward+/Mobile |
| `docs/BLINK.md`、`docs/experience/2026-11-25-blender-blink.md` | Blender 3.4/4.2、glTF morph、GIF 坑 |

### 9.2 工具官方链接（访问日期 2026-11-29）

- Godot 4.6 RibbonTrailMesh: <https://docs.godotengine.org/en/4.6/classes/class_ribbontrailmesh.html>
- Godot 4.6 GPUParticles3D: <https://docs.godotengine.org/en/4.6/classes/class_gpuparticles3d.html>
- Godot 3D particle trails: <https://docs.godotengine.org/en/4.6/tutorials/3d/particles/trails.html>
- Godot latest Trail3D（4.8+）: <https://docs.godotengine.org/en/latest/tutorials/3d/using_trail_3d.html>
- Action Forge: <https://actionforge.app/>
- MediaPipe: <https://ai.google.dev/edge/mediapipe/solutions/vision/pose_landmarker>
- three.js: <https://threejs.org/>
- Tripo: <https://www.tripo3d.ai/>
- awesome-gamedev-agent-skills（Apache-2.0，vendor commit `c6ca6c4`）: <https://github.com/gamedev-skills/awesome-gamedev-agent-skills>

### 9.3 标注说明

- 本文所有任务 ID/数字优先引用仓库内文件；工具官方链接只用于版本/能力边界，不引用营销数字。
- **【事实】** = 仓库可复核；**【推断】** = 经验外推；**【提案】** = brief 目标值。
- 未评估项（音频、手柄、本地化、无障碍、真实玩家盲测）在对应项目报告中已标 NOT ASSESSED，本文不替它们下结论。
- 本文不复制任何参考视频/游戏素材、角色、UI 或品牌；工具截图/录屏只在对应项目 `CREDITS.md` 记录的研究范围内使用。

---

## 附：一页执行顺序（可直接贴给 worker）

```text
1. 读任务 JSON / 父任务 result.md / context_paths；确认 commit_paths。
2. 参考拆解：yt-dlp/ffmpeg 到 /tmp，≥10 帧，写逐段表/IP 边界；不复制素材。
3. 规格/MVP：核心循环、非目标、验收口径；先跑通再保真。
4. 美术 brief：目标尺寸审查，P0–P2 + 参数 + fail-closed 矩阵。
5. 资产/工具：先查 game-assets/game-tech；原创/CC0/许可；CREDITS；版本检查（Godot 4.6/Blender 3.4.1）；task JSON 写 asset_ids/tech_refs。
6. 工程：先走 gamedev-router 选 2–3 个 active skills；逻辑/视图分离；headless smoke；固定种子；性能工具。
7. QA：真实 GPU 720/1080；P95/dc/console；每个 P0 复现命令。
8. 独立美术复评：25%/灰阶/剪影/4×；P0 全关；≥7.0 才外放。
9. 交付：README 效果展示；媒体发送；game-tech 抽取（新方案/参数/坑 + INDEX + tech_refs）；git_publisher；sync_game_task。
10. 失败：写最后状态/残留/命令/下一步；续跑先盘点，不重写。
```
