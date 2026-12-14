# Video to Game 评估：能否辅助复刻《科恩 1939》与近期视频复刻任务

> **一句话结论**：`lovisdotio/video-to-game`（MIT，840★）**值得引入的是「研究方法」而不是「引擎与资产流水线」**——`study_video.py`（抽帧/拼图/调色板/切镜）、`side_by_side.py`（参考 vs 实现并排）、`best_window.py`（高光窗）三件纯标准库脚本可直接用于我们的 Godot 复刻 QA；而它的 **fal 全资产生成（需 `FAL_KEY`、付费、外发）+ Three.js 单 `index.html` + 无 HUD 文本** 与我们的「Godot 4.6 默认 / 无付费 API / 原创或 CC0 资产」冲突，**不引入**。对《科恩 1939》：**不适合**用它复刻 63 s 商业游戏叙事/美术；**适合**借它的拆解与验收方法，另起一个 **10–15 s 原创俯视角「一击必杀 + 拾敌械 + 视野/噪音」Godot 单机制小样**。
>
> **任务**：`T-20261215-007`（`docs/task-plans/research-docs.md`）· **调研/访问日期**：2026-12-15
> **来源**：GitHub `lovisdotio/video-to-game`（commit `d1a24fd8a47576ec4b3c36388b30deda0631def9`，MIT）；B 站 `BV1C7bg6kEio`（63 s）；GitHub `Recreate-AAA/Recreate-AAA`（Apache-2.0，对比参照）。完整链接与访问日期见 §8。
> **边界**：只调研 + 本地小试，**未注册/未付费/未消耗 fal 额度**；参考视频帧、contact sheet、抽帧全部只在本地 `/tmp/cohen1939_ref/`（未入库）；本文与交互页只含文字规格、表格与自绘图表，不含任何参考画面/角色/Logo。
> **标注**：【事实】= 仓库/文件/命令输出可复核；【推断】= 经验外推/未实测；【提案】= 建议目标值。
> **交互版**：[`index.html`](index.html)（单文件、无外部 CDN；Playwright 自检 0 console error / 0 外部请求 / 1440 与 390px 无横向溢出）。

---

## 效果展示

> 以下为本文交互页的真实 Chromium 截图（Playwright 渲染，无外部请求）。

![交互页首屏：结论 + 关键数字（1440px）](shots/01-hero-1440.png)

![《科恩 1939》63s 交互时间轴拆解（1440px）](shots/02-timeline-1440.png)

![可行性评估表（1440px）](shots/03-feasibility-1440.png)

![31 个示例游戏 fal 成本分布（1440px）](shots/05-cost-chart-1440.png)

![移动端 390px 无横向溢出](shots/04-mobile-390.png)

---

## 0. 结论先行

1. **它是什么**：一个 agent skill（`skills/video-to-game/`）+ 31 个示例游戏（`gallery/`）+ 游玩视频提示词（`prompts/`）。流水线：`study_video.py` 把视频变成帧/contact sheet/调色板/切镜 → 写 SPEC → `fal_asset.py` 调 fal 生成全部图像/3D/音效/音乐 → 从 `templates/game.html` 写 **Three.js 单 `index.html`**（three@0.160.0 importmap）→ `side_by_side.py` 与视频同时间点并排 → `record_play.mjs` 用键盘 scenario 读 `window.__game` 自动试玩并录屏 → `best_window.py` 选最活跃片段。**【事实：README/SKILL.md/脚本源码】**
2. **数字核实通过**：仓库元数据 840★ / 112 forks / MIT / 2026-10-29 建库且仅 1 个 commit（`d1a24fd`）/ 仓库约 25 MB；README 宣称 31 个游戏、1,013 次 fal 调用（594 图 + 194 3D + 290 音效/音乐）、$202、约 $6/游戏——**我按 31 个 `gallery/*/README.md` 的成本行独立求和：31 个、1,013 calls、$202.01、中位 $6.13、区间 $0.79（paper-dragon）–$15.48（train-painter）、每游戏 16–75 calls，图片/模型/音效合计 594/194/290，全部一致**。**【事实：本地核算】**
3. **硬边界写得很清楚**：`SKILL.md` front-matter 明写 `Not for game engines (Unity, Unreal, Godot) or for copying existing commercial games.`；硬规则含 `Original worlds only.`、`Every asset comes from fal`、`No text on screen beyond a minimal title and one controls line.`、`Play before you ship.`（0 console error、无死秒、关键瞬间可见）。**【事实：SKILL.md 第 10–11、60–75 行】**
4. **本地 hands-on 结果**：`study_video.py` 在《科恩 1939》63 s 720p 视频上 **20.58 s 跑完**，产出 **252 帧（每 0.25 s，960 宽）+ 24 格 `sheet.jpg` + 10 色 `palette` + `cuts=[3.02]`**；纯 Python 标准库（依赖只有 ffmpeg/ffprobe）。逐项看：**帧 ✓；contact sheet ✓ 但无时间码；调色板 ⚠ 近黑 `#020202` 占 32.2% 且按整片统计，读不出「暖红/青绿」双主色；切镜 ✗ 0.35 阈值只抓到 1 个硬切，漏掉 15+ 处淡入淡出/叠化/快闪**。我们另用「逐帧帧差峰 + 分段 luma/暗像素占比 + 饱和色相分布」补齐，得到可用规格（§3）。**【事实：命令输出】**
5. **对《科恩 1939》的可行性**：
   - **适合**：用它的「视频即设计文档」方法和三件工具，做一个 **10–15 s 原创单机制 Godot 小样**（俯视角 + 一击必杀 + 拾取敌械 + 视野盲区/噪音诱饵 + 雨夜青光氛围），机制只取抽象，素材/名称/剧情/角色全部原创。
   - **不适合**：用它的 fal + Three.js 流水线去复刻 63 s 商业游戏的叙事、3D 近景过场、美术与角色（引擎不符、IP 禁止、需 FAL_KEY、成本与质量都不可控）。**【推断】**
   - 若试小样：**$0 API 成本**（本地程序化资产；需要 3D 可走已有 `TRIPO_API_KEY` 管线），【推断】1 个 worker 轮次约 30–90 分钟（参照 T-20261214-002 同类 2D 俯视角实测墙钟 ~24 分钟 + 6 轮返工）。
6. **对近期"上述"任务**：`godot-astra-vfx`（T-001）、`godot-side-action`（T-003）、`godot-jelly-lagoon`（T-005）、`godot-paint-process`（T-006）、`godot-extraction-raid`（T-004 潜行手电）都可**直接复用**三件抽帧/对比/选窗脚本做参考拆解与 QA 证据；`window.__game` 只读状态 + `?autostart&seed` + 仅按键 scenario 的思路可映射为 Godot autoplay + state probe（我们已有 `autoplay_extraction.gd` 等）；**冲突点在 Three.js/单 HTML/CDN/fal/无 HUD 文本**（§5）。
7. **阻塞点**：本机 `env` 无 `FAL_KEY`（`env | grep -i fal` 为空），`fal_client` 未安装 → `fal_asset.py` **未运行**（只读源码 + `--help` 验证）；按约束不注册/不付费。替代：本地程序化/原创资产 + `game-assets/` 共享库（15 项，含 CC0 KayKit 角色、原创 Tripo 载具、OFL 字体）+ Tripo（仅 env key）——**完全不需要 fal**。
8. **先试什么**：① 零成本先把三件脚本的流程用于手头任务；② 若立项，先试 **Godot「雨夜清算」单机制小样**（原创名），验收量化口径见 §6。**不引入** fal 资产流水线、`templates/game.html`、`prompts/gameplay-video-prompts.md` 的「AI 视频当起点」做法与 Recreate-AAA 的「复刻商业游戏」用法。

---

## 1. 项目解构：lovisdotio/video-to-game

### 1.1 事实卡

| 项 | 值 | 来源 |
| --- | --- | --- |
| 仓库 | `lovisdotio/video-to-game`，作者 Lovis Odin | GitHub API（访问 2026-12-15） |
| License | **MIT**（Copyright (c) 2026 Lovis Odin） | `LICENSE` |
| Stars / Forks / Issue | **840 / 112 / 1 open** | GitHub API（访问 2026-12-15） |
| 建库 / 最后 push / commit | 2026-10-29T03:46:38Z / 2026-10-29T03:46:55Z / **仅 1 个 commit** `d1a24fd8a47576ec4b3c36388b30deda0631def9`（"Video to Game: gameplay video to playable Three.js game skill, 31-game gallery"） | GitHub API |
| 仓库大小 / 文件 | 25,306 KB；218 个 tree 条目（31 个 `gallery/<game>/` + `skills/video-to-game/` + `prompts/` + `examples/plays/` 2 个 + `tests/check_repo.py`） | GitHub API tree |
| 交付形态 | 每个游戏 = **单个 `index.html` + `assets/`**（Three.js via importmap，无 engine/模板/其他库/构建步）+ README（概念/操作/每次 fal 调用）+ side-by-side 对 + 最佳 take + 与视频差异清单 | README / `references/game-loop.md` |
| 依赖 | Python 3.9+（`study_video.py` / `side_by_side.py` / `best_window.py` **纯标准库**）、ffmpeg/ffprobe、Node 18+ + `playwright-core`（`record_play.mjs`）、`pip install fal-client` + `FAL_KEY`（仅 `fal_asset.py`） | README / 脚本 import 检查 |
| 安装 | Claude Code 插件市场 `claude plugin marketplace add lovisdotio/video-to-game` + `claude plugin install video-to-game@video-to-game`；或拷 `skills/video-to-game` 到 `~/.claude/skills/`；其他 agent `npx skills add lovisdotio/video-to-game` | README §Install |
| 成本（自报 + 核算） | 31 游戏共 **1,013 calls / $202 / 约 $6/游戏**；核算：**$202.01**，中位 **$6.13**，区间 **$0.79–$15.48**，每游戏 16–75 calls；资产合计 594 图 / 194 3D / 290 音效音乐 | README + 31 个 gallery README 逐项求和（§1.4） |
| 视频来源（它的流程） | 用 MiniMax H3 Max（`minimax/h3-max/text-to-video`，30 次）或 Seedance 2.5（1 次）生成 **10–15 s / 1080P / 16:9** 的「一条机制可见、无 HUD 文本」的玩法视频，再据此复刻 | `prompts/gameplay-video-prompts.md` |
| 许可注意 | 代码 MIT 可复用（保留版权声明）；**它没有在仓库里放 gallery 的 fal 资产**（资产在演示站，体积 10–100 MB/游戏）；生成物受 fal 模型条款约束 | gallery README / README |

### 1.2 工作流 7 步（SKILL.md）

```text
① 拿到/生成视频（10–15s，一机制、可见、可玩相机、无 HUD 文本、强美术方向）
② study_video.py → frames(0.25s)/sheet.jpg/palette/cuts → 写 SPEC（相机/主角/核心机制/关键瞬间/世界/观感/人数）
③ fal_asset.py → 全部资产走 fal（image→cutout→image-to-3D→rigging→SFX→music），逐次记录 fal_log.json
④ 从 templates/game.html 写 index.html：Three.js only、真游戏循环（操作/目标/进程/反馈/结束/重开）、键鼠+手柄、?autostart&?seed=N、window.__game
⑤ 观感即规格：色调映射/一个 grade/fog/bloom/vignette/grain；每次改动后 side_by_side.py 在固定 3 个时间点并排对比
⑥ 自己玩自己：写 play.mjs（仅键盘 + 读 window.__game.state）→ record_play.mjs 真实帧率录屏 → best_window.py 找最活跃窗口 → 看帧修「死秒/撞墙/掉落」
⑦ 交付：index.html + assets/ + README + side-by-side 对 + 最佳 take + 诚实的差异清单
```

### 1.3 文件清单与职责（均来自仓库，MIT）

| 文件 | 大小 | 做什么 | 依赖 | 我们这边可用性 |
| --- | ---: | --- | --- | --- |
| `scripts/study_video.py` | 4.1 KB | `ffprobe` 探元数据；每 `--every` 秒抽 960 宽帧；6 列 × N 行 contact sheet（24 格，480 宽，白边 6px）；调色板（16 帧→64×36→每通道 4bit 量化→top-k 均色+占比）；切镜（ffmpeg `select='gt(scene,threshold)'`，默认 0.35）；写 `study.json` | ffmpeg/ffprobe（stdlib） | **直接用**；小改见 §5 |
| `scripts/side_by_side.py` | 2.3 KB | 左参考视频（`-ss` 抽帧）右实现（录屏或静帧），同高 540px `hstack` 输出 `pair_<t>.jpg` | ffmpeg | **直接用**（静态截图/录屏都行） |
| `scripts/best_window.py` | 2.6 KB | ffmpeg scene score 给每帧打分 → 滑动窗（mean+median）排名 → 打印 top 窗口，`--cut` 可剪出最佳段 | ffmpeg | **直接用** |
| `scripts/record_play.mjs` | 3.9 KB | playwright-core 起 headless Chromium（优先系统 Chrome，`--use-angle=metal`）→ CDP `Page.startScreencast`（jpeg q90，带真实时间戳）→ 按每帧真实时长 concat 编码 `libx264 crf20`、`fps=60`，打印帧数/时长/fps/console error 数 | Node 18+、playwright-core、ffmpeg | **需改造**：我们 Godot 用 `--write-movie` + autoplay；Web 项目才直接用 |
| `scripts/fal_asset.py` | 4.6 KB | 读 `FAL_KEY`（无则 `sys.exit('FAL_KEY is not set')`）→ `fal_client.upload_file`/`subscribe` → 下载所有返回 URL → 追加 `fal_log.json`（endpoint/name/seconds/arguments/prompt/files） | fal-client + FAL_KEY | **不引入**（本机无 key；不付费） |
| `templates/game.html` | 7.0 KB | Three.js 骨架：importmap `three@0.160.0`（**jsDelivr CDN**）、ACES、UnrealBloom、自写 grade+vignette+grain、WASD+手柄、`?autostart`、`window.__game.state` getter | 浏览器 + CDN | **不直接用**（CDN/无引擎/无 HUD 文本）；只借鉴 post 参数与 state 契约 |
| `templates/play.mjs` / `examples/plays/*.mjs` | 1.6 KB / 2 个 | 只按键、只读 `window.__game.state`；两派：定时脚本（skyfarer 按秒按放）与状态驱动（kite-rider 读 gates/turbines/WORLD 算转向） | playwright | **思路可迁移**到 Godot autoplay |
| `references/*.md`（5 篇） | ~14 KB | `study-the-video.md`（SPEC 七问 + 4 个坑）、`fal-assets.md`、`game-loop.md`、`look-and-post.md`（固定 3 点并排 routine + 调色/雾/后处理清单）、`playtest.md` | — | **方法论直接读** |
| `prompts/gameplay-video-prompts.md` | 9.1 KB | 31 条 AI 玩法视频提示词 + 6 条「可被复刻的视频」规则 | — | 仅参考（方向相反：我们是从现成视频拆解） |
| `tests/check_repo.py` | 2.2 KB | 静态检查：markdown 链接、py/mjs 语法、密钥/家目录正则、gif>4MB、仓库>40MB、gallery 三件套 | — | 可借鉴 CI 自检 |

### 1.4 31 个示例游戏成本核算（从 `gallery/*/README.md` 的成本行求和）

| 排名 | 最低 3 个 | calls / USD | 最高 3 个 | calls / USD |
| --- | --- | --- | --- | ---: |
| 1 | paper-dragon | 30 / **$0.79** | train-painter | 44 / **$15.48** |
| 2 | bubble-balloon | 18 / $2.18 | tidebound | 40 / $11.01 |
| 3 | glass-greenhouse | 26 / $2.34 | skyhook-rescue | 45 / $10.43 |

- 合计 **31 个 / 1,013 calls / $202.01 / 中位 $6.13**；平均 **$6.52**；资产合计 **594 图 + 194 3D + 290 音效音乐 = 1,078 个产物**（调用数 1,013 < 产物数，因单次调用可返回多个文件）。**【事实：本地求和】**
- 端点分布（README + `fal-assets.md` 自报，全部 31 游戏合计）：`fal-ai/nano-banana-pro/edit` 388、`fal-ai/nano-banana-pro` 73、`fal-ai/birefnet/v2` 74、`fal-ai/bria/background/remove` 12、`meshy/v7.1/image-to-3d` 81、`tripo3d/h3.1/image-to-3d` 40、Trellis 2 23、`fal-ai/hunyuan-3d/v3.1/pro/image-to-3d` 17、Rodin 15、`fal-ai/meshy/rigging/multi-animation` 24、`fal-ai/elevenlabs/sound-effects/v2` 165、Stable Audio 3 SFX 41、Sonilo SFX 26、`elevenlabs/music/v2.5` 22、`google/lyria-3.5` 8、`minimax/h3-max/text-to-video` 30、`bytedance/seedance-2.5/text-to-video` 1。**【事实：自报，未逐项调用核验】**
- 交互页里有 31 个游戏的完整成本柱状图（§8 来源）。

### 1.5 案例读法：它怎么写 `window.__game`、怎么拆机制、怎么录 playtest

**（a）`window.__game` 契约**（4 种实际写法，均为短引用，MIT，来源 `gallery/*/game`）：

| 案例 | 代码 | 含义 |
| --- | --- | --- |
| 模板 `templates/game.html:103` | `window.__game = { get state() { return { phase, x, y, z, speed, grounded, t }; } }` | 只读 getter；scenario 只读不写 |
| `kite-rider`（单文件） | `window.__game = { G, player, state: () => state, gates, turbines, chunks, renderer, scene, camera, KITE, startGame };` | 暴露世界对象（闸门/涡轮/地形函数）+ 状态函数 |
| `skyhook-rescue`（单文件） | `window.__game = { G, ships, rope, groups, storm, startGame, camera, islands, solids, deliver, soft: SOFT, renderer: (...) }` | 暴露实体/碰撞体/交付函数 + 渲染器信息 |
| `clockwork-heist`（多模块） | `window.__game = this;`（Game 实例，含 `state`/`thieves`/`stats`…） | 多文件版本直接挂 Game 实例 |

**（b）playtest 两种写法**（`examples/plays/`）：`skyfarer.mjs` 是**定时脚本**（`at(2.45)` 按秒按放 W/Shift/Space，靠时间表卡跳跃点）；`kite-rider.mjs` 是**状态驱动**（`page.evaluate(sense, ...)` 读 `player.pos/yaw`、下一闸门、地形高度，算 `steer`、上/下/加速键，用 `held` Set 做按键沿）。共同规则：**只 `page.keyboard.down/up/press`，只读 `window.__game`，不传送/不写状态**。

**（c）录屏与选窗**：`record_play.mjs` 用 CDP `Page.startScreencast` 收 jpeg 帧 + `metadata.timestamp`，按真实帧间隔写 concat 列表再 `ffmpeg` 编码（所以慢帧不会被拉伸）；结束时打印 `N frames, X s, Y fps, Z console errors`。`best_window.py` 用 ffmpeg `scene` 分数（mean+median 加权的滑动窗）找最活跃窗口（我们实测在《科恩 1939》63 s 上：`16.77–21.77 / 10.27–15.27 / 26.27–31.27` 得分 0.0324/0.0313/0.0301，恰好落在酒吧混战、街巷爆炸、舞厅血腥爆发段）。

**（d）SPEC 七问**（`references/study-the-video.md`）：Camera / Hero / The mechanic / Key moment / World / Look / Players —— 每问必须「指向一个命名帧」，并给了 4 个坑：① 只取最长稳定镜头（不要取切镜）；② 忽略视频模型编造的假 HUD 文字；③ 2 秒 stunt 改成奖励而非整个循环；④ 颜色从调色板/帧里量，不靠形容词。

### 1.6 对照：Recreate-AAA（同类，另一条路线）

| 项 | video-to-game | Recreate-AAA |
| --- | --- | --- |
| 元数据（访问 2026-12-15） | 840★ / 112 forks / **MIT** / 1 commit（2026-10-29） | **107★** / 14 forks / **Apache-2.0** / 建库 2026-11-30，push 2026-12-02（commit `a58f3a11…`） |
| 目标 | 把 10–15 s 原创 AI 视频做成 Three.js 浏览器小游戏 | 从**现成商业游戏**录制重建可玩浏览器游戏（「Same input. Same game.」） |
| 方法 | 抽帧→SPEC→fal 全资产→Three.js→并排→键盘 playtest→best window | 录制 + 原输入重放 → Video Agent 契约 → Agent Build（规则探针/Tripo 资产/场景重建/调色）→ 同输入重放 → Compare 出 fix list 循环 |
| 依赖/门槛 | fal-client + FAL_KEY；Python/ffmpeg/Node/playwright | Tripo 等；可选的 Gaussian-splat 重建需 NVIDIA CUDA（推荐 24GB，16GB 约 1 分钟素材） |
| 展示 | 31 个原创小游戏（skyfarer、kite-rider、clockwork-heist…） | Elden Ring / GTA VI / NieR / 刺客信条奥德赛 / 悟空 / 只狼 / SF6 等商业游戏片段复刻 |
| 对我们 | **可借用方法 + 三脚本** | **只借「同输入重放 + 差异 fix list 循环」的验收思路**；其「复刻现有商业游戏」定位与我们的 IP 边界冲突，不采纳 |

---

## 2. 本地 hands-on：在《科恩 1939》上跑 `study_video.py`

### 2.1 环境与下载（事实）

- 本机：macOS（Intel）· Python 3.13.2 · Node v22.19.0 · ffmpeg 8.0.1 · yt-dlp 2026.08.19 · Playwright 1.61.1（Chromium 已装）· Pillow 12.2.0 / numpy 2.4.4；`env` 无 `FAL_KEY`；`fal_client` 未安装。
- **yt-dlp 直连 B 站失败**：`[BiliBili] ... Unable to download webpage: [SSL: UNEXPECTED_EOF_WHILE_READING]`（与 playbook §2.0 记录的坑一致）。
- **降级路线（本次实测有效，全程只用公开匿名接口）**：
  1. `https://api.bilibili.com/x/web-interface/view?bvid=BV1C7bg6kEio` → 拿到 `cid=41682537229`、`duration=63`、简介、UP、统计；
  2. `https://api.bilibili.com/x/player/playurl?bvid=...&cid=...&qn=64&fnval=1&platform=html5&high_quality=1` → `quality 64 / format mp4720`，单条 `durl`（10,128,316 B，62,921 ms）；
  3. `curl -C -` 带 `Referer: https://www.bilibili.com/video/BV1C7bg6kEio` 断点续传下载（CDN 分段限速，约 4 次重试下完）。
- 下载物：`/tmp/cohen1939_ref/ref.mp4` — **1280×720 / 30 fps / H.264 High / 1,043,120 bps / 1,887 帧 / 62.921 s / 10,128,316 B**；音频 AAC 48 kHz 立体声 234 kb/s（mean −13.1 dB / max 0.0 dB）。**只在 `/tmp`，未入库。**

### 2.2 `study_video.py` 运行结果（事实）

```bash
cd /tmp/video-to-game/skills/video-to-game
python3 scripts/study_video.py /tmp/cohen1939_ref/ref.mp4 -o /tmp/cohen1939_ref/study/
# 1280x720 30.0 fps 62.921 s, 252 frames, 1 cuts, palette #020202 #151717 #243939 #162627 #0b1416
#   #140905 #1a3437 #262626 #241b16 #574638
# open /tmp/cohen1939_ref/study/sheet.jpg first
# /usr/bin/time: real 20.58s  user 48.10s  sys 1.94s
```

| 产出 | 规格 | 对复刻有用吗 | 问题/怎么补 |
| --- | --- | --- | --- |
| `f_001..f_252.jpg`（252 帧） | 每 0.25 s，960 宽 JPEG q3，12 MB | **✓ 有用**：覆盖 63 s 全部镜头，做逐段表/关键帧足够；playbook 要求「≥10 帧」被自动超额完成 | 无时间码烧录 —— 文件名序号需按 `(序号−1)×0.25s` 换算；关键帧要回原视频取 1280 宽 |
| `sheet.jpg`（6×4=24 格） | 480 宽/格，白边 6px，22 s 内任一秒一格 | **✓ 有用**：10 秒看懂全片结构（开场过场→街道→室内混战→过场→雨夜街→标题卡） | **无时间码**、等间隔不按镜头切点 → 我们用 PIL 自绘了 1 fps 带时间码的 63 格时间轴拼图（仅 `/tmp`） |
| `palette`（10 色） | `#020202` 32.2%、`#151717` 6.7%、`#243939` 3.7%、`#162627` 3.4%、`#0b1416` 2.8%、`#140905` 2.6%、`#1a3437` 2.5%、`#262626` 2.4%、`#241b16` 1.9%、`#574638` 1.7% | **⚠ 半有用**：确认「极暗底 + 青绿 + 暖棕」；对复刻 brief 的「主色/强调色」不够 | ① 近黑吃掉 32% 且把青绿/暖棕挤到 4 位以下；② 全片一个 palette，混掉了雨夜青绿与室内暖红 → 需**分段 + 饱和色相统计**（§3.3） |
| `cuts` | `[3.02]`（阈值 0.35） | **✗ 不够用**：63 s 尾部有 15+ 处镜头切换/过场/淡出，只抓到 1 个 | 0.35 只对硬切敏感；本片大量叠化/淡黑 → 改用**逐帧帧差峰 + 低阈值**（我们补算：14.25 s 帧差 43.5 为全片峰值；3.00/5.75 s 41+；15.0–15.25 32+；17.0/28.25/32.0/36.0/41.75/44.5 s 均为 26–31） |
| `study.json` | `width/height/fps/duration/palette/cuts/frames[]/sheet` | ✓ 机器可读，方便后续脚本消费 | 无分段字段 |

### 2.3 另外两个脚本的本地验证（事实）

- `best_window.py /tmp/cohen1939_ref/ref.mp4 --length 5 --top 3 --skip 3` → **`16.77–21.77 s`（0.0324）/ `10.27–15.27 s`（0.0313）/ `26.27–31.27 s`（0.0301）**；与人工看时间轴的高动感段（舞厅混战 / 街巷爆炸 / 血腥爆发）吻合 ✓。
- `side_by_side.py ref.mp4 study/f_069.jpg -o pairs_test/ --times 4,17 --height 360` → 正常生成 `pair_004.00.jpg` / `pair_017.00.jpg`（70 KB / 50 KB）✓（用静帧当「实现截图」做的接口测试）。
- `--help`：4 个 py 脚本均 OK；`node --check scripts/record_play.mjs` OK；`record_play.mjs` 未实跑（需要 Web 游戏 + 起静态服务器；本机没有可直接跑的 video-to-game 游戏，gallery 的资产不在仓库里）。
- 依赖检查（AST）：`study_video.py`/`side_by_side.py`/`best_window.py` 只 import `argparse/collections/json/os/re/subprocess`；`fal_asset.py` 多 `fal_client` + `urllib`。
- **FAL_KEY 阻塞确认**：`fal_asset.py --help` 可用（未 import fal_client），但实际运行会 `sys.exit('FAL_KEY is not set')`；**没有运行任何 fal 调用**。

---

## 3. 《科恩 1939》视频拆解（可直接当复刻 brief 的规格要点）

### 3.1 视频事实基线（Bilibili API，访问 2026-12-15）

| 项 | 值 |
| --- | --- |
| 标题 | `3D俯视角一击必杀战术射击《科恩 1939》战场捡取敌械  英伦黑帮复仇叙事` |
| BV / aid / cid | `BV1C7bg6kEio` / `117233162460574` / `41682537229` |
| UP | `硬核玩家sevokk`（mid 515374156） |
| 发布时间 | `pubdate 1788919200` → **2026-09-09 10:00（北京时间）**（ctime 2026-09-08） |
| 时长/规格 | 63 s（流 62.921 s）；1280×720 / 30 fps / H.264 High / 1.887k 帧；AAC 立体声 |
| 互动（抓取时） | 播放 5,321 · 点赞 69 · 收藏 150 · 弹幕 4 · 评论 11 · 投币 3 · 分享 4 |
| 简介要点（**厂商/UP 口径，非独立核实**） | 中国 Cube of Cube 开发、2P Games 发行；融合《迈阿密热线》高强度战斗与《浴血黑帮》时代氛围；**2026-09-30 登陆 Steam**，免费 Demo；1939 年英国伯明翰；黑帮头目科恩遭内部背叛暗杀，遗孀**艾莉莎**踏上雨夜复仇；核心：敌我**一击必杀**、**拾取敌遗枪械匕首**、**噪音诱饵**、**视野盲区迂回**、**滑铲**、**近战处决**、空枪可**投掷眩晕**、多阶段**头目 BOSS**、多类据点（酒吧/地下仓库/工厂厂区/雨夜街巷/私人庄园）、全程中文本地化 |

> 简介中的「玩法机制」是宣发文案；**视频画面里直接可见的机制有限**——下表严格区分「画面可见」和「仅简介声称」。

### 3.2 63 s 时间轴（本地 0.25 s 抽帧 + 1 fps 带码拼图 + 帧差峰定位；时间码 ±0.25 s）

| # | 时间 | 类型 | 画面（事实观察） | 可复刻的抽象 | 不照搬的元素 |
| --- | --- | --- | --- | --- | --- |
| 1 | 0.0–3.0 | 过场·叙事 | 俯拍 3D 近景：石板路/落叶上的遗孀（宽檐礼帽、绿色大衣低头），旁有吊唁者；1.5–2.75 s 双语字幕「理查德，我会找到凶手 / Richard, I will find them.」 | 开场一句誓言立动机；近景+双语字幕；镜头从遗物/人物俯拍起 | 角色造型、服装、台词、场景布局 |
| 2 | 3.0–8.0 | 雨夜·氛围 | 青色光池里的雨夜水洼 + 遗孀宽檐帽/大衣俯视身影 + 碎砖，雨点涟漪；5.75 s 切到店铺门口：棋盘格地砖 + 灯泡灯牌（店招文字仅占位）+ 遗孀走过 | 冷青反光水洼 + 雨点涟漪做冷色锚点；灯泡灯牌/棋盘格地砖做暖色锚点 | 招牌文字/店名/建筑布局 |
| 3 | 8.0–12.0 | 实机·战斗 | 切顶俯视多房间酒吧（青绿调）：尸体与血迹、**黄色描边武器**散落（长枪/步枪/手枪）、敌人头顶**黄色 `!` 警戒标记**、玻璃碎片 | 娃娃屋切顶室内；掉落物黄描边高亮拾取；敌人 `!` 警戒反馈 | 房间家具/地毯/墙纸布局、角色 |
| 4 | 12.0–16.5 | 实机·战斗 | 街巷俯视交火：枪口火光、红色弹道/溅血、白闪；14.25 s 起**多段爆炸**（火球+烟+瓦砾）、爆炸后地上多把黄描边武器 + 绿色发光球（拾取物）；帧差峰 14.25 s=43.5 全片最高 | 枪口光+白闪+烟；爆炸连锁清场；战后掉一地武器；拾取物发光 | 具体道具造型/贴图 |
| 5 | 16.5–30.0 | 实机·战斗 | 舞厅/红毯大厅（红毯+花纹+吊灯+棋盘格地板）、霓虹粉红房间、餐厅隔间：人群敌人（棕/白西装）、枪战、26.5–27.0 s **夸张血腥爆发**（红/白/金大溅射）、门洞/过道动线、帧差峰 17.0/28.25 s | 强饱和局部光（暖红/霓虹粉）与暗底对比；血腥爆发做即时正反馈；多房间门洞连通 | 地毯花纹/家具/装修/角色 |
| 6 | 30.0–36.0 | 实机·战斗 | 仓库/后厨：蓝白棋盘格、木地板、货架彩色箱罐（红/绿/奶酪/酒瓶）、白描边敌人、帧差峰 31.25/32.0/34.0 s | 道具密度差（战斗区密/通道疏）；货架做掩体+可破坏物 | 货品/标识/贴图 |
| 7 | 36.0–39.5 | 过场·叙事 | 3D 近景：纹身大汉沙发抽烟（橙褐马甲/白衬衫/棕外套），手下持棒在旁；台灯暖光 | 反派/头目近景过场；暖台灯单光源 | 角色/服装/沙发/房间 |
| 8 | 40.0–41.7 | 实机·战斗 | 巷道俯视：遗孀草帽+褐大衣开火（枪口火光），黄描边武器、蓝白玻璃/水花粒子、白描边敌人、窗格暖光楼体 | 雨夜巷道宽景战斗；粒子（玻璃/水花）；窗户暖光网格 | 建筑立面/窗格布局 |
| 9 | 41.7–42.6 | 过场·叙事 | 3D 近景：红光里的屠夫型 Boss 举刀叉、桌上隆起肉块 | Boss 过场以红光定调；道具暗示身份 | 角色/道具/场景 |
| 10 | 42.7–45.3 | 实机·战斗 | 屠宰/后厨：不锈钢台面、挂肉/血渍、红光；粉红描边角色移动+血痕拖尾 | 红光区与冷绿区色温切换；血痕作路径反馈 | 屠宰间布局/材质 |
| 11 | 45.3–46.5 | 过场·叙事 | 3D 近景：棕色军装/帽青年军官挠脸奸笑，背后墙上海报 | 反派过场（亮调紫门框 vs 暖墙） | 角色/海报/文案 |
| 12 | 46.5–53.0 | 雨夜·氛围 | 雨夜街巷：遗孀草帽+褐大衣+胸前**青色提灯**；湿鹅卵石水洼青色反光；斜向雨丝；瓦砾木板；画面 54.5 s 起淡黑；帧差峰 47 s | **雨丝 + 水洼反光 + 单点冷光源**（提灯/煤气灯）；俯视近景跟随（角色约占屏高 1/4） | 街区布局/角色造型 |
| 13 | 53.0–56.0 | 过场·叙事 | 黑场淡出 + 红色余烬/白色飞溅粒子 | 黑场过渡的粒子残留 | 粒子素材原样 |
| 14 | 56.0–63.0 | 标题卡 | 「科恩 1939」白刷痕+红字、「2026」、红底「欢迎添加愿望单!」按钮；黑底 + 红火星/白飞溅 | 黑底白刷痕+单红色的标题卡结构 | **Logo/片名/文案/按钮样式** |

- 段落占比（约）：实机战斗 ~28 s（44%）· 过场叙事 ~12 s（19%）· 雨夜氛围 ~12 s（19%）· 标题卡 ~7 s（11%）· 黑场/过渡 ~4 s。**【事实：按上表时间码求和】**
- 帧差峰（160×90 灰度、相邻 0.25 s 帧均值差，0–255）：14.25 s **43.5**（爆炸）· 3.00 s 41.4（黑→水洼）· 5.75 s 41.3（→店铺门口）· 15.00/15.25 s 32.4/32.1（爆炸）· 17.00/28.25 s 30.9（→红毯厅）· 32.00/31.25/34.00/36.00 s 29.1/28.4/26.4/28.0（仓库+过场）· 44.50/41.75/46.00 s 27.9/26.6/25.8（过场切换）。**【事实：本地计算】**

### 3.3 视觉语言量化（本地计算；帧为 960 宽抽帧）

**（a）分段亮度与色彩**（每段 1 fps 采样）：

| 段 | 时间 | 平均亮度 (0–1) | 暗像素占比 (L<0.10) | 饱和像素色相 Top3 |
| --- | --- | ---: | ---: | --- |
| 开场过场 | 0–3 s | 0.183 | 36% | 橙/琥珀 92% · 红 7% |
| 雨夜水洼/酒吧外 | 3–8 s | 0.128 | 60% | **青/蓝绿 80%** · 琥珀 18% |
| 室内/街巷混战 | 8–30 s | 0.141 | 43% | **红 55%** · 琥珀 32% · 青 7% |
| 仓库+沙发过场 | 30–39.5 s | 0.133 | 44% | 红 48% · 琥珀 42% · 蓝紫 7% |
| 巷道/屠宰间/过场 | 40–46.5 s | 0.105 | 58% | 红 61% · 琥珀 23% · 蓝紫 8% |
| 雨夜街巷 | 47.5–53 s | **0.072** | **70%** | **青/蓝绿 47%** · 琥珀 39% · 黄 12% |
| 标题卡 | 56–62.5 s | 0.046 | 93% | 红 100% |

**（b）调色板与主色结论**：

- 整片基调：**极暗底**（study.json 头号色 `#020202` 占 32.2%；分段暗像素 36–70%，标题卡 93%）。
- **三套语义色**（【事实：分段统计 + ROI 采样】）：
  - **青绿冷调** `#1b393a`–`#243939`（酒吧地面/雨夜水洼）→ 用于「潜行/雨夜/安全区」；
  - **暖红/琥珀** `#51322b` 红毯、`#60514f` 灯光晕、`#574638` 木墙 → 用于「室内战斗/暖光源/头目」；
  - **高饱和红**（血/霓虹/标题 CTA）→ 只给「杀戮反馈/标题」。
- ROI 平均色（含阴影，只做参考）：红毯 `#51322b`（L 0.22）· 街道灯晕 `#60514f`（L 0.33）· 水洼青 `#2e4647`（L 0.26）· 雨夜水洼 `#1d3432`（L 0.19）· 酒吧青地 `#1b393a`（L 0.20）· 仓库木地 `#211714`（L 0.10）。
- **结论（给美术 brief）**：黑/近黑底 ≥50%，局部光源（灯/霓虹/枪火/爆炸）承担 90% 亮度与色彩；冷段与暖段**分区硬切**而非同框混色；强调色只 1 个功能（血/交互黄描边/警戒黄）。

**（c）镜头与构图（【事实：抽帧观察】）**：

- **俯视切顶「娃娃屋」**：近垂直俯视（≈75–90° pitch，固定朝向不随角色旋转），去掉屋顶/天花板看室内墙体立面；房间间以门洞/过道相连；街道为同风格俯视实景。
- **两种景别**：室内广角看 3–4 个房间（角色约占屏高 1/12–1/8）；街巷/雨夜潜行更近（角色约占屏高 1/4–1/5）。
- **UI/标记世界化**：武器掉落地上的**黄色描边**、敌人头顶 **`!`** 警戒、玩家与敌人脚下/身上的细描边；没有血条/小地图/字幕条等 HUD 堆叠（仅 1 处剧情双语字幕）。
- **光与粒子**：枪口火光、白闪、烟、火球与瓦砾、血腥大溅射、玻璃/水花碎粒、雨丝、水洼涟漪、余烬粒子；墙脚一排小圆暖灯做室内轮廓光。

**（d）节奏（【事实：时间码】）**：开场 3 s 立叙事 → 5 s 雨夜氛围 → 22 s 最长混战段（含 1 次爆炸、1 次血腥爆发、1 次场景跳切）→ 过场 3.5 s → 2 s 巷道 → 过场 0.9 s → 2.6 s 屠宰间 → 过场 1.2 s → 6.5 s 雨夜潜行 → 3 s 黑场 → 7 s 标题卡。战斗镜内以 0.25–0.5 s 快闪为主（爆炸/溅射峰值间隔 ~0.5–1 s）。

### 3.4 机制清单：简介声称 vs 画面可见（给复刻的边界）

| 机制（简介原文口径） | 简介声称 | 63 s 视频里可见证据 | 复刻建议（原创抽象） |
| --- | :---: | --- | --- |
| 敌我**一击必杀** | ✅ | 无直接死亡帧；可见爆炸一帧清场、无血条 UI（【推断】） | 核心规则：玩家 1 HP、敌人 1 击；击杀即时、重开 ≤1 s |
| **拾取敌械**（枪/匕） | ✅ | **可见**：9.0 s、13.5 s、15.5 s、40.0 s 地上**黄色描边**武器（长枪/步枪/手枪） | 核心机制：击杀→掉枪→走近自动/按键拾取，弹药有限 |
| **噪音诱饵** | ✅ | 视频未直接确认（玻璃碎裂/爆炸声只在音轨） | 程序化噪音事件（枪声/投掷瓶/爆炸）→ 圆形噪声半径吸引巡逻 |
| **视野盲区/潜行** | ✅ | 可见：9.0 s 敌人头顶**黄色 `!`** 警戒标记（视野判定存在的直接证据）；掩体/门洞/转角布局处处可见 | 2D/3D 视野锥 + 遮蔽（可复用 T-20261215-004 的 SDF 软阴影视线思路） |
| **滑铲** | ✅ | 0.25 s 采样未直接确认 | 冲刺+滑铲（短位移、低姿态、短暂无敌/穿过子弹） |
| **近战处决** | ✅ | 未直接确认 | 贴身一击处决 + 顿帧/镜头推近 |
| 空枪**投掷眩晕** | ✅ | 未直接确认 | 可选项（优先级低） |
| 多阶段 **Boss 战** | ✅ | 只见过场 Boss（37 s 沙发男、42 s 屠夫）；无 Boss 战画面 | 小样不做；只做「精英敌人」1 个 |
| 多类型关卡 | ✅ | 可见 5 类空间：青绿酒吧、红毯舞厅、餐厅/仓库、屠宰间、雨夜街巷 | 小样只做 1 张小图：「雨夜街巷 ↔ 酒吧内景」二合一 |
| **雨夜/煤气灯** | ✅ | **可见**：4–6 s 水洼青光、49–52 s 雨夜街（提灯青光、水洼反光、雨丝、暖窗） | 氛围核心：冷青水洼反光 + 暖窗/招牌 + 雨丝粒子 |
| 多枪械（霰弹/步枪/冲锋枪/手枪） | ✅ | 可见多种黄描边枪型（远看轮廓） | 小样 3 把：手枪/霰弹/步枪（射程/射速/散布不同） |

> **给复刻 brief 的一句话**：视频真正「教会」我们的是**镜头语言 + 光色 + 反馈密度 + 掉落/警戒标记**；玩法机制的精确规则（噪音半径、视野角、处决判定）在视频里看不全，需要**我们自己定义**（这正是原创空间，也是避免复刻痕迹的地方）。

### 3.5 IP 边界（复刻《科恩 1939》时强制）

| 可以借鉴（抽象） | 必须原创（禁止照搬） |
| --- | --- |
| 俯视角切顶室内/雨夜街巷的构图逻辑；一击必杀/拾械/噪音/视野/滑铲的规则抽象；冷暖分区色温、暗底+局部光的明度关系、黄描边交互高亮、`!` 警戒标记的**功能**；63 s 预告片的段落节奏结构；「雨夜+提灯+水洼反光」氛围语言 | 游戏名/「科恩 1939」/「艾莉莎」/任何角色名与造型（礼帽遗孀、纹身沙发男、屠夫 Boss、军装青年）；酒吧/舞厅/屠宰间的地图布局与装修；Logo、标题字体、刷痕图形、按钮、「欢迎添加愿望单」文案；双语字幕台词；任何贴图/模型/音频/UI/图标；1939 伯明翰/真实人物/帮派名；用参考帧做图生图 |

---

## 4. 可行性评估：Video to Game 能辅助我们做什么？

### 4.1 总表（可直接用 / 需改造 / 不引入）

| 能力/脚本 | 它原本做什么 | 结论 | 理由与改造 |
| --- | --- | --- | --- |
| `study_video.py` 抽帧 | 0.25 s 抽 960 宽帧 + study.json | **✅ 直接用** | 纯标准库；本次 63 s/20.58 s 跑完；建议小改：① `--every` 对短片段可 0.1–0.25；② sheet 加时间码（PIL/ffmpeg drawtext）；③ palette 排除近黑（L<0.08）并输出**饱和 accent 色相占比**；④ cuts 换帧差峰 + 淡出检测（或 `--cut-threshold 0.12` 两档） |
| `side_by_side.py` | 参考视频 vs 实现（录屏/静帧）同高并排 | **✅ 直接用** | 正好接我们 playbook 的「参考 vs 实现对照」要求；参考帧放 `/tmp`、pair 图只放本地或仅用于 QA 证据（不入库参考帧） |
| `best_window.py` | scene score 找最活跃片段 | **✅ 直接用** | 用它从我们的 autoplay 录屏里挑 10 s 做 README MP4/GIF；本次在参考视频上选出的窗口与人工判断一致 |
| SPEC 七问 / `look-and-post.md` | 写规格的方法与固定 3 点并排 routine | **✅ 直接用（读）** | 与我们 `docs/参考拆解.md` 模板互补；补「Camera/Hero/Mechanic/Key moment/World/Look/Players」七问清单 |
| `window.__game` 只读状态契约 + `?autostart&seed` + 仅按键 scenario | Web 游戏自动化试玩 | **🔧 需改造** | 映射到 Godot：`state_snapshot()` 探针 + 固定种子 + `autoplay_*.gd`（我们已有 `autoplay_extraction.gd` 20/20）；规则保留「只按键 + 只读状态 + 不改游戏」 |
| `record_play.mjs` | Playwright/CDP 真实帧率录屏 + console 计数 | **🔧 需改造 / 多数场景不用** | Godot 端直接用 `--write-movie` 固定 fps + ffmpeg（`build_media.sh` 已有）；但其「按真实帧间隔计时编码、打印 fps/console error」思路可借；只在 Web/three.js 项目直接用 |
| `templates/game.html` + Three.js 单 `index.html` | 游戏骨架 + 后处理栈 | **❌ 不引入** | 违背「默认 Godot 4.6 + GL Compatibility」；importmap 走 jsDelivr CDN（与我们无 CDN 要求冲突）；「无 HUD 文本」与中文游戏 UI 验收冲突；只借 post 参数思路（ACES/单一 grade/fog/bloom/vignette/grain） |
| `fal_asset.py` + fal 全资产流水线 | 图/3D/音效/音乐全走 fal | **❌ 不引入** | 需 `FAL_KEY`（本机无）+ 按量付费（$0.79–$15.48/游戏）+ 数据外发；与我们「原创程序化/CC0 共享库/Tripo env key」资产路线冲突；**替代**：Godot 程序化绘制（如 astra-vfx / side-action 全矢量）+ `game-assets/` 共享库 + 需要 3D 时走既有 Tripo 管线 |
| `prompts/gameplay-video-prompts.md` | 用 AI 视频当复刻起点 | **❌ 不采用** | 方向相反：我们是从用户给的参考视频拆解复刻；其中「一概念一动词/无 HUD/可玩相机」的筛选规则可当 brief 自检 |
| Recreate-AAA | 用原始输入重放对比商业游戏录屏 | **❌ 不采纳用法** | 其「同输入重放 + compare→fix list 循环」可借；「复刻商业游戏」定位与我们 IP 边界冲突 |
| 许可 | MIT 代码 | **可用** | 如拷贝脚本进我们 `tools/`，需保留 MIT 版权与许可文本（CREDITS 记录来源、commit、访问日期）；引用原文只短引用并注明 |

### 4.2 对《科恩 1939》：适合 / 不适合 / 如果试一个小样

| 方案 | 适配 | 说明 |
| --- | :---: | --- |
| A. 用 video-to-game 原流水线（fal 全资产 + Three.js 单 `index.html`）复刻 63 s 商业游戏叙事/美术 | **❌ 不适合** | ① 引擎不符（Three.js，我们默认 Godot 4.6 GL Compatibility）；② SKILL.md 明确 `Not for ... copying existing commercial games` + `Original worlds only`；③ 63 s 里有 3D 近景过场+4 个角色+5 类场景，远超「10–15 s 单机制」的适用范围；④ 无 `FAL_KEY`，且按 gallery 成本口径单游戏 $0.79–$15.48 + 多次 playtest take；⑤ 素材 IP 风险 |
| B. 用它的「方法」+ 我们的 Godot 管线做 **10–15 s 原创单机制小样** | **✅ 适合（推荐）** | 只取抽象机制「俯视角 + 一击必杀 + 拾敌械 + 视野/噪音」+ 视觉语言「暗底+冷青/暖红分区+黄描边交互+雨夜水洼反光」；名称/角色/场景/文案/资产全原创；Godot 4.6 GL Compatibility；本地程序化/共享库资产；`$0` fal 费用 |
| C. 用它复刻《科恩 1939》的 1 个机制画面（截图对比向） | **⚠️ 仅内部参考** | 参考帧只能 `/tmp`，不能进仓库/宣传；对比图也不能公开含有参考帧；只做「同构图/同明度关系」的抽象对照 |

**如果做 B，用它的哪些步骤/脚本 + 改什么 + 花多少**：

| 步骤 | 用它的什么 | 在 Godot 端怎么落 | 改造/成本 |
| --- | --- | --- | --- |
| 1 拆解 | `study_video.py`（已完成：252 帧/拼图/palette/cuts）+ SPEC 七问 | 写 `docs/参考拆解.md` + `docs/复刻来源与效果对照.md`（已有模板） | 0（已做过）；把 §3 直接搬进 brief |
| 2 规格/MVP | `study-the-video.md` 的「2 秒 stunt 改奖励」「忽略假 HUD」等坑 | 1 张小图（雨夜街巷+酒吧）+ 1 个核心循环：潜入→噪音诱敌/视野绕后→一击必杀→拾枪→继续 | — |
| 3 资产 | **不用 fal** | 程序化矢量/几何 + `game-assets/`（KayKit CC0 / 原创 Tripo / OFL 字体） | $0 API；【推断】1 个 worker 轮次 30–90 min（参照 T-20261214-002 实测 ~24 min 墙钟 + 6 轮返工） |
| 4 实现 | 只借 `game-loop.md` 的「真循环：目标/进程/反馈/结束/重开」 | Godot 4.6 `scripts/` + `shaders/`（目标帧 1280×720，P95 ≤33.3 ms，dc ≤300） | — |
| 5 对比 | `side_by_side.py` + 固定 3 个「同类型瞬间」（雨夜街/交火/拾械） | 参考帧在 `/tmp`、实现截图在项目；pair 只做本地 QA，不入库 | 0 |
| 6 试玩/录屏 | `record_play.mjs` 的契约（只按键+读 state）→ **改 Godot autoplay**；`best_window.py` 选高光 10 s | `autoplay_*.gd`（读 `state_snapshot()`，按关键事件计时）+ `--write-movie` 30 fps + ffmpeg（`build_media.sh`） | 0 |
| 7 交付 | `check_repo` 式自检 | README 效果展示（3 图 + GIF + MP4）+ CREDITS + 来源对照 + smoke/perf | — |

### 4.3 对近期「上述」视频复刻任务：逐项可复用/冲突

| 任务 | 项目 | 可直接复用的工具/方法 | 与 Godot / 无付费的冲突点 | 建议 |
| --- | --- | --- | --- | --- |
| T-20261215-001 Godot 特效（BV17kyPzKETN） | `godot-astra-vfx`（17 条特效、21 张截图、13 s MP4） | `study_video.py` 定特效触发时间码；`side_by_side.py` 做「原视频时间点 vs 实现帧」并排；`best_window.py` 从 13 s showreel 里挑 5–10 s 高光窗 | 不产 Godot 特效；fal 的生成图/音效不引入 | 用三脚本把「参考 vs 实现」证据标准化（pair 图本地） |
| T-20261215-003 2D 横版动作（BV1gcC2z3Ej8） | `godot-side-action`（208 smoke、14 图、14.03 s MP4） | 已有 0.25 s 抽帧思路；可用 `--every 0.1` 抓连招帧；`side_by_side.py` 对齐 3 个招式瞬间；`best_window.py` 选连招窗 | 无（它不写 Godot 代码） | 高适配：把 `docs/参考拆解.md` 的 4 fps 抽帧升级为脚本化 + pair 证据 |
| T-20261215-005 果冻泻湖岛（BV1DvC9zcETc） | `godot-jelly-lagoon`（running） | `study_video.py` 抽帧/调色板；`side_by_side.py` 对场景构图；SPEC 七问里「Look=调色板命名」 | 原作是 WebGPU 单 HTML；我们是 Godot 3D + 程序化 | 仅用方法；**不要**套 `game.html` 的 three CDN |
| T-20261215-006 直出绘画过程（BV1fNUczBELn） | `godot-paint-process`（running） | `study_video.py` 抽帧看笔触顺序/节奏；`best_window.py` 选过程高光段；`side_by_side.py` 对比阶段帧 | 原作是 2D 动画过程；无 | 仅用方法（抽帧/对比/选窗） |
| T-20261215-004 潜行手电筒（BV1EmCfztE8J，follow-up T-20261214-002） | `godot-extraction-raid`（286 smoke、12 张 stealth 图、10 s MP4/GIF） | `window.__game.state` 只读状态思路 → Godot `state_snapshot()`；`play.mjs` 的「只按键+状态驱动+不写状态」；`record_play` 的真实帧率+console 计数原则 | `record_play.mjs` 是 Playwright/Web；我们已有 `autoplay_extraction.gd`（20/20）+ `--write-movie` | 契约与验收口径对齐即可，无需换引擎/换录屏 |
| T-20261214-002 2D 俯视角搜打撤（`godot-extraction-raid` 基础版） | 同上 | 拆解 → brief → 验收结构与本评估 §4.2-B 同构 | 无 | 后续若立项的「科恩 like」可复用它的背包/敌 FSM/SDF 视线组件 |

**一句话**：**这些 Godot 任务用它的「抽帧→SPEC→同点并排→活跃窗」四件事就够；它的 fal/Three.js 部分一律不碰。**

---

## 5. 可复用脚本/改造清单（给落地任务照抄）

| # | 文件（来源：`lovisdotio/video-to-game`，MIT） | 引入方式 | 改造项（具体到参数） | 优先级 |
| --- | --- | --- | --- | --- |
| 1 | `scripts/study_video.py` | 拷贝到 `tools/video_eval/`（保留 MIT 头/CREDITS 署名） | ① `sheet()` 用 PIL/ffmpeg `drawtext` 在每格左上角写时间码；② `palette()` 过滤 `L < 0.08` 的近黑像素，并新增 `accent_hues`（sat>0.35 的色相分桶）；③ `cuts()` 增加帧差峰（resize 160×90 灰度相邻帧 | P0 |
| 2 | `scripts/side_by_side.py` | 拷贝/直接调用 | 无（或加 `--label` 给左右写「参考/实现」） | P0 |
| 3 | `scripts/best_window.py` | 拷贝/直接调用 | 无（可把输出写 `best_window.json`） | P0 |
| 4 | `references/study-the-video.md` 的 SPEC 七问 | 写入 `docs/参考拆解.md` 模板（并入 playbook §7.2） | 增加「IP 边界」与「可见 vs 仅文字声称」两栏 | P1 |
| 5 | `window.__game` + `?autostart&seed` + 仅按键 scenario | 写进 Godot 模板约定（不拷 JS） | Godot：`state_snapshot() -> Dictionary`（只读）、`--seed`、`autoplay_*.gd` 用 `Input.action_press/release` 而不是直接改坐标 | P1 |
| 6 | `templates/game.html` 的 post stack | 只记参数（不拷代码） | ACES / 单一 grade（lift/gain/vignette/grain）/ fog；对应 `game-tech` 的 R16/R17 | P2 |
| 7 | `record_play.mjs` | 只有 Web/three.js 项目才直接用 | Godot 用 `--write-movie` + `build_media.sh`；借鉴「真实帧间隔编码 + console error 计数」 | P2 |
| 8 | `fal_asset.py` | **不拷** | —（无 FAL_KEY；替代见 §4.1） | — |
| 9 | `templates/game.html` / `prompts/*` | **不拷** | — | — |

**许可合规**：若拷贝脚本，在 `docs/video-to-game-eval/` 或 `CREDITS.md` 写明 `lovisdotio/video-to-game (MIT, commit d1a24fd, accessed 2026-12-15)` + MIT 全文；不整仓 vendor（仓库 25 MB 且 gallery 含演示 GIF）；文中引用 `SKILL.md` / README 仅短句并标注来源。

---

## 6. 试点建议（先试哪一个 + 怎么量化验收）

### 6.1 建议路线

- **试点 0（零成本，立即可做）**：把 §5 的 P0 三件脚本（加时间码/非黑调色板/帧差）合进 `tools/video_eval/`，在下一个视频复刻任务（如 T-20261215-006 绘画过程或 T-20261215-005 泻湖）出一次「`study_video.py` → `side_by_side.py` 3 点对 → `best_window.py` 选 10 s」的标准证据链，验证省时且不增错误。
- **试点 1（如立项）：「雨夜清算」Godot 俯视角单机制小样（原创名/原创素材）**
  - **范围（MVP）**：1 张小图（雨夜街巷 + 小酒吧内景，切顶俯视）；主角 1（原创）；敌人 3 种状态（巡逻/警觉 `!`/搜索）；核心动词：**噪音诱敌 → 视野盲区绕后 → 一击必杀 → 拾取敌械（手枪/霰弹/步枪 3 把）→ 弹药有限**；死亡即重开（≤1 s）；雨丝 + 水洼反光 + 暖窗/招牌冷暖分区；**不做** Boss/多关卡/3D 过场/叙事。
  - **流程**：§3 拆解（已完成）→ brief（G0）→ Godot 4.6 实现（gamedev-router 选 skill）→ `side_by_side.py` 固定 3 点（雨夜街 / 交火 / 拾械）本地对比 → `autoplay_*.gd` 全流程 → `--write-movie` 10–15 s 30 fps → `best_window.py --length 10 --cut` 出 README 片段 → QA/美术复评（按 playbook 角色分离）。
  - **量化验收**（【提案】，待实测）：
    - E0：`*_SMOKE_OK` 0 failures；headless 600 帧 0 ERROR；autoplay 日志至少命中：拾械 ≥1、一击必杀 ≥1、噪音诱敌 ≥1、视野绕后偷袭 ≥1、死亡重开 ≥1；
    - E1：1280×720 真实 GPU 截图 ≥8（含 `!` 警戒、黄描边掉落、雨夜水洼）；10–15 s MP4 30 fps + GIF ≤8 MB；`side_by_side` 3 点对（仅本地）；
    - E2：720p P95 ≤33.3 ms、平均 ≥30 FPS、dc ≤300（Intel HD 6000 口径，照 playbook §8.1）；0 console error；`best_window.py` 选中窗口覆盖「拾械 + 击杀」。
  - **预算**：fal $0；若需 3D 模型走现有 Tripo（env `TRIPO_API_KEY`，另计 credits）；【推断】工时 1 个 worker 轮次 30–90 分钟 + 1 轮独立 QA/复评。

### 6.2 明确「不引入」

- ❌ 不引入 fal 全资产流水线 / `fal_asset.py` / FAL_KEY 注册（无 key、不付费、不外发参考帧）；
- ❌ 不引入 `templates/game.html` 与 Three.js 单 `index.html`（违背 Godot 默认 + CDN 冲突 + 无 HUD 文本规则）；
- ❌ 不采用 `prompts/gameplay-video-prompts.md` 的「先做 AI 视频」起点；
- ❌ 不采用 Recreate-AAA 的「复刻商业游戏」用法；
- ❌ 不复制《科恩 1939》任何角色/场景/Logo/文案/音频；不当「科恩 like」命名；参考帧不入库。

---

## 7. 风险与边界

| 风险 | 等级 | 说明 / 缓解 |
| --- | --- | --- |
| IP（《科恩 1939》） | 高 | 只借机制抽象与视觉语言；名称原创；不复制角色/场景/UI/Logo/字幕/音频；参考帧只 `/tmp`；不用参考图做图生图 |
| 许可能力误用 | 中 | video-to-game 为 MIT：可拷脚本但须署名；gallery 演示 GIF/资产不在仓库且来自 fal；Recreate-AAA（Apache-2.0）仅借方法 |
| 无 FAL_KEY | 中（已确认） | 不注册不付费；`fal_asset.py` 未运行；替代：程序化/共享库/Tripo env；若将来启用 fal 需单独评估成本（$0.79–$15.48/游戏量级）与数据外发 |
| 网络/B 站下载 | 中 | 本机 `yt-dlp` B 站 SSL EOF（复现 playbook 记录）；本次用 Bilibili 公开 API `view`+`playurl(html5)` 匿名 720p + curl 断点续传；URL 带时效，不固化到脚本 |
| 统计口径误读 | 中 | 调色板/分段亮度/帧差均来自 63 s 720p 压缩视频 + 0.25 s 采样；时间码 ±0.25 s；「可见机制」≠ 完整游戏规则；简介为厂商口径；均已在正文标注【事实】/【推断】 |
| 工具漂移 | 低 | 仓库仅 1 个 commit（2026-10-29），无后续更新；若采用需 pin commit `d1a24fd` 并自测脚本（本次已实测 3 个 py 脚本） |
| 「视频被当作设计文档」的局限 | 低 | video-to-game 假设视频是 10–15 s 单机制无 HUD；《科恩 1939》是 63 s 多机制预告片 → 不套 SPEC 的「单一机制」模板，拆成「可见/仅文字声称」两表 |

---

## 8. 来源与访问日期（全部访问于 2026-12-15）

| 来源 | URL / 标识 | 用途 |
| --- | --- | --- |
| GitHub 仓库 | <https://github.com/lovisdotio/video-to-game>（commit `d1a24fd8a47576ec4b3c36388b30deda0631def9`，MIT） | 元数据、README、LICENSE、SKILL.md、references、scripts、templates、`prompts/gameplay-video-prompts.md`、`tests/check_repo.py`、`examples/plays/*`、gallery README/代码 |
| GitHub API | <https://api.github.com/repos/lovisdotio/video-to-game>、`/git/trees/main?recursive=1`、`/commits?per_page=1` | stars/forks/license/时间/文件树 |
| 演示站 | <https://fal-video-to-game.vercel.app>（README 链接，未访问） | 31 游戏可玩入口（未实测） |
| Recreate-AAA | <https://github.com/Recreate-AAA/Recreate-AAA>（Apache-2.0，commit `a58f3a115a35…`）；README 原文 | 同类对照 |
| B 站视频 | <https://www.bilibili.com/video/BV1C7bg6kEio>（短链 <https://b23.tv/QoZnVIo>）；`BV1C7bg6kEio` / aid `117233162460574` / cid `41682537229` | 参考视频本体（仅本地 `/tmp`） |
| B 站 API | `api.bilibili.com/x/web-interface/view?bvid=BV1C7bg6kEio`；`api.bilibili.com/x/player/playurl?...&qn=64&fnval=1&platform=html5` | 元数据/简介/统计；匿名 720p 流 URL |
| 我们仓库（复用文档） | `docs/workflows/game-replication-playbook.md` §2.0/§7.2/§8；`game-tech/INDEX.md`；`game-assets/MANIFEST.json`；`docs/experience/2026-12-03-bilibili-caption-ocr.md` | 抽取规范、既有并行坑、资产/技术库 |
| 近期项目 | `godot-astra-vfx/README.md` + `tools/build_media.sh`；`godot-side-action/docs/参考拆解.md`；`godot-extraction-raid/README.md`；`godot-jelly-lagoon/`、`godot-paint-process/`（目录存在，running）；`docs/task-plans/game-demos.md`（T-20261214-002 等） | §4.3 对照 |
| 本地小试产物（**未入库**） | `/tmp/video-to-game/`（仓库关键文件 54 个 + 4 个案例源码）；`/tmp/cohen1939_ref/ref.mp4`、`study/`（252 帧 + `sheet.jpg` + `study.json`）、`timeline_1fps.jpg`、`keys_*.jpg`、`dense_*.jpg`、`pairs_test/` | 复现命令见 §2.1/§2.2 |

**复现命令（本次实际执行，均在 `/tmp`）**：

```bash
# 1) 取仓库关键文件（GitHub API 文件树 + raw.githubusercontent，代理 127.0.0.1:7897；tarball 25MB 经代理超时未用）
# 2) 取 B 站元数据与匿名 720p 流
curl -s "https://api.bilibili.com/x/web-interface/view?bvid=BV1C7bg6kEio"
curl -s "https://api.bilibili.com/x/player/playurl?bvid=BV1C7bg6kEio&cid=41682537229&qn=64&fnval=1&platform=html5&high_quality=1"
curl -C - -H "Referer: https://www.bilibili.com/video/BV1C7bg6kEio" -o /tmp/cohen1939_ref/ref.mp4 "<durl>"
# 3) 跑 video-to-game 脚本
python3 /tmp/video-to-game/skills/video-to-game/scripts/study_video.py /tmp/cohen1939_ref/ref.mp4 -o /tmp/cohen1939_ref/study/
python3 /tmp/video-to-game/skills/video-to-game/scripts/best_window.py /tmp/cohen1939_ref/ref.mp4 --length 5 --top 3 --skip 3
python3 /tmp/video-to-game/skills/video-to-game/scripts/side_by_side.py /tmp/cohen1939_ref/ref.mp4 /tmp/cohen1939_ref/study/f_069.jpg -o /tmp/cohen1939_ref/pairs_test/ --times 4,17 --height 360
```

---

## 9. 复用-新做（本任务沉淀）

- **复用的仓库内资产/方案**：`docs/workflows/game-replication-playbook.md`（§2.0 参考拆解命令、§7.2 模板、§8 指标口径）；`game-tech/INDEX.md`（索引格式/对照）；`docs/experience/2026-12-03-bilibili-caption-ocr.md`（B 站无字幕/下载坑）；`docs/model-evals/deepseek-latest.html` 的交互页设计系统（深色 + 橙/绿/黄/蓝 accent）；`game-assets/MANIFEST.json`（15 项可复用资产概览，本任务 `asset_ids=[]` 未实际使用资产）；`docs/task-plans/research-docs.md` 记录格式。`tech_refs=[GT-T01, playbook §2.0/§7.2]`（流程/门禁）；未新建 `game-tech/` 条目（本任务是工具评估，非引擎方案）。
- **新做**：对 video-to-game 的事实核验与成本核算（1013 calls/$202.01 独立求和）；本地 hands-on（B 站 API 匿名流下载路线、`study_video.py` 在 63 s 视频的产出逐项评估 + 补测帧差/分段亮度/色相）；《科恩 1939》63 s 时间轴/机制/视觉语言/IP 边界拆解；可行性评估表、可复用/改造清单、试点建议与验收口径；交互页 `index.html` + 4 张截图。
- **实际使用 skills / 工具**：`dataviz`（成本柱状图/时间轴配色校验：`validate_palette.js` 通过）；工具：curl + GitHub API / Bilibili API、`study_video.py` / `best_window.py` / `side_by_side.py`（来自 video-to-game）、ffmpeg/ffprobe、Python(Pillow/numpy)、Playwright Chromium、`cc-connect send`。
