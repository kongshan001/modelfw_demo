# 不到 2MB、给 AI 重做的「Blender」：Sculta 调研拆解

> **一句话结论**：视频里说的是 GitHub 开源项目 **`wrong-nebula/sculta`**（原 Forma）——一个纯 Rust 编写的无头 3D 多面体建模内核，用声明式 `Sculta-Pipe` 语言 + 语义选择器 + 水密不变量/自动回滚，通过 **CLI / WASM(npm) / MCP server / HTTP** 给 AI 智能体用。
> 它不是 Blender 的复刻，而是「把硬表面参数化建模变成 AI 可写、可验证、可回滚的文本操作」的一次认真尝试。
> **本地实测跑通**（WASM 与 macOS 原生二进制都跑通；Godot 4.6 无错导入 GLB；Blender 3.4.1 桥导出 `.blend`），**结论：值得试用（限定在参数化硬表面零件/低模道具 + AI-agent 建模），不要替代 Blender / Tripo**。
>
> - 调研日期 / 访问日期：**2026-12-16**（GitHub API、npm registry、视频、仓库均为当天）
> - 视频：《不到2MB，我们给AI重做Blender #blender #开源…》，今日头条 `7719499566390723115`，作者 `Linux运维实训营`，**2m50s（170.04 s）**，720p 1356×720
> - 本地实测环境：macOS Intel x86_64（Darwin 21.6.0）/ Node 22.19.0 / Godot 4.6 stable / Blender 3.4.1 / Python 3.13
> - 参考帧、OCR 文本、仓库 clone、下载的产物**只存本地** `/tmp/ai_blender_ref/`、`/tmp/sculta/`、`/tmp/sculta_rel/`、`/tmp/sculta_test/`，**不入库**；仓库代码只做短引用并注明来源与许可（GPL-3.0-or-later）
> - 证据标签：**【事实】**= 本地/仓库/API 可复核；**【推断】**= 基于事实的经验外推；**【未验证】**= 作者或第三方自报，本次未复现

---

## 效果展示

![README Quickstart 示例：4 视图零 GPU 渲染（本机实测输出）](shots/quickstart-flange-quad.png)

![本机实测：多零件装配（齿轮 + 螺栓 + 倒角底板 + 旋钮），iso 视图 768px（本机实测输出）](shots/assembly-iso.png)

![本机实测：带孔板零件 iso 视图（倒角 + 5 孔 + 材质）（本机实测输出）](shots/ops-plate-iso.png)

![交互版演示（滚动 / 筛选 / 主题切换，Playwright 录制转 GIF）](shots/demo.gif)

> 交互版一页（无外部 CDN / 无外部请求，Playwright 自检 0 console error / 0 外部请求 / 1440 与 390px 无横向溢出）：[`index.html`](index.html) · 截图：[首页 1440](shots/01-hero-1440.png) · [视频时间线](shots/02-video-timeline-1440.png) · [技术原理](shots/03-tech-1440.png) · [本机实测](shots/04-tests-1440.png) · [对比](shots/05-compare-1440.png) · [移动端 390](shots/07-mobile-390.png) · [完整 shots/](shots/) · 上面三张模型图均由本机运行 sculta 0.4.7 生成（非视频截图，未使用参考帧）。

---

## 0. 结论先行

| 问题 | 结论 |
| --- | --- |
| 视频说的是什么项目？ | **Sculta** — [`github.com/wrong-nebula/sculta`](https://github.com/wrong-nebula/sculta)（2026-12-02 创建，原名 **Forma**，v0.4.6 之后全量改名 Sculta）【事实】 |
| 是什么？ | 纯 Rust 无头 3D **多面体（polyhedral mesh）建模内核** + 声明式语言 `Sculta-Pipe` + CLI / WASM(npm) / MCP server / HTTP，面向 AI agent 的「无头 Blender 替代」【事实】 |
| 为什么 <2MB？ | 纯 Rust、无 GUI/GPU 栈、无 C++ 几何内核（不用 OpenCASCADE）、npm 包**零依赖**；`opt-level="z"` + full LTO + `panic=abort` + strip + `wasm-opt -Oz`；只做多面体网格/CSG，不做完整 B-Rep 桌面套件【事实】 |
| 真的 <2MB 吗？ | **口径混用**：npm 包 `wasm/sculta.wasm` 实测 **1,702,671 B（1.70 MB）**，gzip 后 0.70 MB；macOS x86_64 release 里 `sculta` 二进制 **3,699,176 B（3.70 MB）**（gzip 1.81 MB）；仓库 HEAD 的 wasm 已 1.90 MB。README 自称「~1.7 MB native / ~0.8 MB WASM」，GitHub 简介写「1.2 MB」——三个数字互相打架【事实】 |
| 许可 | **GPL-3.0-or-later**（README/package.json/Cargo.toml 写明 or-later；GitHub 识别为 GPL-3.0）【事实】；只收 Issue、PR 已关闭【事实】 |
| 热度 | 2026-12-16 GitHub API：**27,787 stars / 2,148 forks / 262 open issues / 46 contributors / ~662 commits**；视频录制时（约 12-12）页面显示 18.9k stars、439 commits、v0.4.6【事实 + 推断】 |
| 本地能跑吗？ | **能**。WASM CLI、Node API、native 二进制、MCP stdio server、`.blend` 桥、多格式导出全部跑通；**Godot 4.6 headless 0 error 导入 4 个 GLB**（flange 672 tris / assembly 4 节点 4 材质 2104 tris）【事实】 |
| 和 Blender / Tripo 什么关系？ | **互补不替代**：Blender 是全套 DCC（建模/雕刻/UV/贴图/绑定/动画/渲染）；Tripo 是图/文生网格（有机体、美术资产）；Sculta 是**参数化硬表面几何 + 可验证水密 + 极快极小**，适合 AI agent 写精确尺寸的零件/道具/外壳/3D 打印件【推断】 |
| 建议 | **值得试用（限定场景）**：作为「AI 写参数化脚本 → GLB → Godot/Blender」的硬表面零件与低模道具生成器做一个小试点；**不要**引入动画/有机建模/贴图链路，**不要** vendor 它的代码（GPL）。最值得借鉴的是它的**设计模式**：语义选择器+面标签、strict 水密门禁+自动回滚+O(1) CoW 快照、~100 token 的紧凑 observation、MCP 4 工具+按需 topic 渐进披露、GBNF 约束解码【推断】 |

---

## 1. 项目速览

| 项 | 值 | 证据 |
| --- | --- | --- |
| 名称 | **Sculta**（前名 **Forma**；v0.4.4–v0.4.6 的 release 文件仍叫 `forma-*`） | 【事实】repo API / releases / README |
| 仓库 | <https://github.com/wrong-nebula/sculta>（主页 `homepage` 为空） | 【事实】API |
| 作者/组织 | GitHub 用户 `wrong-nebula`（显示名 Nebula；2026-02-25 注册；64 个公开仓库；695 followers） | 【事实】`api.github.com/users/wrong-nebula` |
| 许可 | `GPL-3.0-or-later`；GitHub license 字段 `gpl-3.0`；`CONTRIBUTING.md` 明确 **仅接受 GitHub Issues，PR 已禁用** | 【事实】 |
| 创建 / 最近 push / 最新 release | 2026-12-02T18:09:07Z 创建；HEAD `bdf8553`（2026-12-14T15:12:09Z）；最新 release **v0.4.7**（2026-12-14T08:53:40Z）；工作区版本号 `0.4.8-dev` | 【事实】 |
| Stars / Forks / Issues | **27,787** stars（调研中一度 27,803）/ **2,148** forks / **262** open issues / 86 watchers / **46** contributors（API 分页，含匿名）/ ~662 commits | 【事实】2026-12-16 API |
| 语言与代码量 | **Rust**，**95,738 行**（8 个 crate）。`sculta-core` 54,653；`sculta-print` 16,055；`sculta-lang` 13,150；`sculta-cad` 6,001；`sculta-mcp` 2,159；`sculta-cli` 1,942；`sculta-wasm` 921；`sculta-server` 857 | 【事实】本地 clone `wc -l` |
| 依赖 | Rust workspace（edition 2021，rust-version 1.82）；npm 包 `sculta-3d` **零运行时依赖**（仅 devDependency `@anomaly/tear`）；`sculta` 不需要 Node/Rust（native installer） | 【事实】`Cargo.toml` / `package.json` |
| npm 包 | `sculta-3d@0.4.7`（2026-12-14T08:58Z），tarball 827,314 B，解包 2,037,741 B / 36 files；共 3 个版本（`0.0.0-stage`、`0.4.6`、`0.4.7`） | 【事实】registry.npmjs.org |
| 实测体积 | WASM `wasm/sculta.wasm` **1,702,671 B**（gzip -9 **699,243 B**）；仓库 HEAD wasm **1,897,143 B**；macOS x86_64 `sculta` **3,699,176 B**（gzip 1,809,028 B）、`sculta-mcp` **3,641,856 B**；release tar.gz 3,597,185 B | 【事实】本地实测 |
| 运行形态 | ① native CLI `sculta` ② WASM npm CLI / JS API（`evalPipe`/`exportMesh`/`renderPng`/`drawSvg`/`loadSculta`）③ stdio MCP server `sculta-mcp`（4 tools）④ `sculta-server` HTTP/1.1 worker（opt-in）⑤ `sculta-wasm`、`sculta-print`、`sculta-cad` 等 opt-in crate | 【事实】 |
| 导入/导出 | 导出 `.glb`（含 PBR 因子 + LSCM UV）、`.obj`、`.stl`、`.3mf`、`.step`（AP214 解析 B-Rep/平面面片回退）、`.svg`（带尺寸三视图）、`.png`（4 视图/单视图）、`.blend`（走本地 Blender 桥）；导入 `.glb` / `.obj` / `.stl`（`load()`） | 【事实】README + docs + 本地实测 |
| 文档/给 AI 的材料 | `README.md`、`SKILL.md`（16 KB）、`AGENTS.md`、`llms.txt`、`docs/`（13 个文档 + tutorials/how-to/reference/explanation 子目录）、`grammar/sculta_pipe.gbnf`、`sculta spec`（核心语言手册 1,873 字符） | 【事实】 |
| 测试 | `tests/` 102 个文件（含 `.tear.ts` 快照回归与 npm smoke）；`bench/` 基准脚本与结果 JSON | 【事实】 |

### 1.1 视频宣称 vs 核实

| 视频宣称 | 核实 | 档次 |
| --- | --- | --- |
| 「不到 2MB」「体积只有 Blender 的约 1/300 ~ 1/500」 | WASM 1.70 MB ✔；native 原始二进制 3.70 MB、gzip 1.81 MB；本机 Blender 3.4.1 安装 636 MB、Blender 4.2 873 MB → 数量级成立（1/150–1/350），「953 MB → ~1.7 MB = ~530×」是作者拿 Blender 5.3 全量安装对比压缩后体积【事实】 | 部分成立，口径混用 |
| 「实测速度提升 89 倍」 | 作者自报 1,306.8 ms → 15.3 ms（77–89×）；本机原生 `sculta` 跑 README flange 示例 eval **8.3 ms** / 整进程 **20 ms**；WASM 冷启动 3.08 s（含 Node 启动）【事实】。89× 本身是作者 benchmark，未独立复现【未验证】 | 实测更快（单例），benchmark 未复验 |
| 「内存占用低至 1/36」 | 作者自报 223 MB → 6.1 MB（≈36.5×）；本次未复测 RSS【未验证】 | 未验证 |
| 「不需要独立显卡就能渲染」 | ✔ 纯 Rust 软件光栅 PNG + SVG，本机实测 512 px 渲染 32.7 ms（WASM）/ 768 px iso 正常出图【事实】 | 成立 |
| 「3 秒把整栋房子编译成 .glb 和 .obj」 | 来自视频里展示的第三方推文 `@bebuu_ai`（Qwen 4 35B + Sculta 搭「大雄的家」）；未拿到那套脚本，未复现【未验证】。同页推文说 Sculta「约 1.7 MB」 | 未验证 |
| 「开源十天」「超过 1.8 万星标」 | 2026-12-02 创建 → 录屏约 2026-12-12（画面显示 v0.4.6「5 days ago」，v0.4.6 发布于 12-07）【推断】；视频画面 Star 18.9k（现在是 27.8k）【事实】 | 成立 |
| 「1.2 MB 纯 Rust」 | 这个数字来自视频画面里的 GitHub About 描述；**当前** README 写「~1.7 MB native / ~0.8 MB WASM」，实测 1.70 / 3.70 MB | 旧数字，口径不一致 |
| 「B-rep 建模」 | 导出 `.step` 是解析 B-Rep（PLANE/CYLINDER/CONE/SPHERE/TORUS + 解析边）；**内部几何内核是 f64 多面体网格**，不是完整 B-Rep 内核。描述里「B-rep modeling」更接近「B-Rep CAD 导出」【事实+推断】 | 描述偏宽 |

---

## 2. 视频拆解摘要（时间码）

### 2.1 获取方式与元数据

- 页面：`https://m.toutiao.com/video/7719499566390723115/`（短链 `https://m.toutiao.com/is/pS3p5d5jZjU/` 302 到上述地址）；页面 `RENDER_DATA` 只有 `itemId/groupId`，没有播放地址；**`yt-dlp -J` 直接成功**并给出两个格式：480p 904×480（9.1 MB）与 720p **1356×720**（15,772,299 B，30 fps，H.264+AAC），无字幕轨。
- 2026-12-16 页面数据：播放 1,879、点赞 56、评论 2（yt-dlp 字段）。
- 抽帧：`ffmpeg -i ref720.mp4 -vf fps=1 frames/f_%03d.jpg` → **170 帧**；`contact.jpg` 4×4 缩略总览；OCR 用 macOS Vision（`VNRecognizeTextRequest`，zh-Hans + en-US，accurate），逐帧 170 份文本在 `/tmp/ai_blender_ref/ocr_all.txt`。
- **口播 = 画面烧录中文字幕**逐帧 OCR 重建（个别字 OCR 有误，已按上下文校正并标「推断」）——没有音频转写（本机无 whisper）。底字幕时间码 ±1 s。
- 所有帧/视频/OCR 只在 `/tmp/ai_blender_ref/`（不入库）；下文只引用文字与数字，不贴参考帧。

### 2.2 时间线表

| 时间 | 画面 / 口播要点 | 画面里的关键信息 |
| --- | --- | --- |
| 00:00–00:03 | 开场钩子：一张翻译成中文的推文截图（Oliver，`@oliviscusAI`／OCR 亦作 `@olivisCusAI`【推断】）「Blender 正式被干碎了」 | 「sculta，这是一个无界面版的 Blender，体积只有它的约 **1/300**」；去掉 AI 智能体不需要的一切；**1.2 MB，纯 Rust**；智能体通过 **CLI/MCP** 驱动；**不需要强劲 GPU**；接入 Claude Code 或任何支持 MCP 的智能体 |
| 00:04–00:17 | 切到 GitHub 仓库页 **`wrong-nebula / sculta`**；口播：几位开发者觉得 Blender 体积过于臃肿 → 用纯 Rust 写了专为 AI 智能体设计的「Blender」→ 就是开源项目 Sculta → 只保留真正用于构建 3D 内容的核心能力 | 页面（录屏时）：**Star 18.9k / Fork 1.5k / Watch 60 / 12 branches / 6 tags / 439 commits / Issues 60 / PR 140**；About 中文机翻「一个 **1.2 MB** 纯 Rust 3D 建模引擎，用于 AI 代理，是无头 Blender 的独立替代方案：支持 B-rep 建模、CLI 和 MCP 服务器」；latest release v0.4.6 |
| 00:18–00:25 | 口播数字三连：整个程序**不到 2 MB**、体积仅为 Blender 的 **1/500**；实测速度提升 **89 倍**；内存占用低至原来的 **1/36** | 画面为 README 的 benchmark 图：5-hole flange，「SAME PROMPT」；bpy 40 行 vs Pipe 4 行；**1,307 ms → 15.0 ms**；**~2,000 TOK → ~200 TOK**；**WT FALSE → WT OK** |
| 00:26–00:31 | 甚至不需要独立显卡就能完成模型渲染；项目刚开源十天，国内外反响不错 | 画面切换 README 渲染图 |
| 00:32–00:40 | 展示国外开发者用该项目从零免费「手搓」的**大雄的家**；口播：约 3 秒把整栋 3D 房子编译成 `.glb` 和 `.obj`；GitHub 超过 **1.8 万星标** | 第三方推文 `@bebuu_ai`：Qwen 4 35B + Sculta 离线搭「大雄的家」，.glb/.obj 可直接导入 3D 引擎；嫌 Blender MCP 工具定义/渲染太重撑爆上下文；Sculta「约 1.7 MB」；~3 秒；100% 本地 |
| 00:41–00:49 | 「那么这么小的建模引擎究竟能做什么？」首先，**传统 3D 建模基础操作**：倒角、抽壳、打孔等 | 代码/渲染演示（`bevel` / `shell` / `cut`） |
| 00:50–00:58 | 高级建模：**曲线建模、螺旋螺纹、齿轮生成、环形阵列** | 代码演示（`thread` / `gear` / `radial`） |
| 00:59–01:04 | **弯曲/扭曲、渐缩变形、网格简化、UV 展开** | 代码演示（`deform` / `decimate` / `unwrap`） |
| 01:05–01:14 | 适用：机械齿轮、螺栓螺母、机器人零部件；设备外壳、建筑模型、家具、各种游戏道具 | 多种渲染示例图 |
| 01:15–01:19 | 支持给模型设置**颜色、金属度、粗糙度**等材质属性 | `mat(...)` 演示 |
| 01:20–01:28 | 内置一套**完全不依赖 GPU 的模型预览渲染器** → 多视角预览图、甚至带尺寸标注的**工程图纸** | 4 视图 PNG / 尺寸标注 SVG 截图 |
| 01:29–01:35 | 如果 AI 建模产生不符合几何约束的结果，**严格模式下引擎自动回滚此次操作** | 错误/回滚演示 |
| 01:36–01:47 | 建模完成后导出 **GLB / STL / 3MF** 等主流格式；可导入游戏引擎、做工业设计、用于 3D 打印 | 导出演示 |
| 01:48–01:57 | 最核心的：我们真正想改变整个 **AI 3D 建模方式** → 专门设计了声明式建模语言 **Sculta-Pipe** | 代码演示 |
| 01:58–02:10 | 提供 **MCP 接口**；接入 Claude Code 等 AI 助手，用自然语言说想要什么模型；剩下的建模、修改、检查、预览、导出都交给 AI 智能体 | MCP 接入演示 |
| 02:11–02:38 | 理念：开发 Sculta **并不是为了复刻一个 Blender**；而是想「当软件的使用者从人类变成 AI 智能体，传统软件形态是否还有必要存在？」人类需要操作/交互/降低学习成本，对 AI 复杂界面反而是负担；AI 真正需要的是**足够轻量、足够高效、能够精准控制的底层工具** | 访谈/思考段落 |
| 02:39–02:46 | 项目已完全开源；「感兴趣的小伙伴可以让豆包帮你部署体验」；欢迎去 GitHub 点 Star | — |
| 02:47–02:50 | Sculta 未来能不能挑战 Blender 的地位？「我相信时间会给出答案」 | 片尾 |

> 作者身份说明：视频作者是 `Linux运维实训营`，口播用第一人称「我们」，与开源项目作者 `wrong-nebula` 是否同一人**无法确认**；开场推文、第三方推文与 README 截图说明这更像一条**二次解说/转发类短视频**【推断】。

### 2.3 视频里的项目识别链

1. 帧 1–3 出现项目名「**sculta**」→ 帧 4 出现 GitHub 仓库 `wrong-nebula / sculta` → 用 GitHub API `GET /repos/wrong-nebula/sculta` 核实（存在、仓库描述与视频 About 一致）。
2. 视频 About 文案（机翻）与仓库 `description` 一字不差：「A 1.2 MB pure-Rust 3D modeling engine for AI agents, an independent alternative to headless Blender: B-rep modeling, CLI, and MCP server」。
3. 仓库 docs/README 的 benchmark 图数字与视频 00:21 画面一致（1,307 ms → 15.0 ms；953 MB → 1.7 MB；~2,000 TOK → ~200 TOK；WT FALSE → WT OK）。

---

## 3. 它是什么 / 不是什么

### 3.1 能做（README + docs + 本机实测）

- **几何基元**：`box/cyl/cone/sphere/icosphere/torus/pipe/revolve/extrude2d/loft/sheet/gear/arc_tube/tube/thread/text3d`
- **操作**：`add/cut/intersect`、`mirror/array/radial`、`shell/solidify`、`subsurf`、`bevel(edges, w, segs)`、`extrude/inset`、`move/rot/scale/align/on`、`mat/color/smooth/flat`、`group/inst`、`deform("bend"|"twist"|"taper"|"curve"|"lattice")`、`unwrap`、`decimate`、`remesh/bisect`、`load("x.glb")`、`units("mm")`、`clearance/section/features`
- **查询/自检**：`clearance(a,b)`（BVH 加速间隙）、`section(part, z)`（2D 截面 loop/面积）、`features(part)`（平面/孔/凸台/对称/壁厚）、`sculta inspect`、`sculta lint --json`（工艺 lint + 零件接触图 `INTERSECTING/CONTACT/NEAR_GAP/DISJOINT`）
- **导出**：`.glb`（PBR 因子 + 可选 LSCM UV，多节点 `--scene`）、`.obj`、`.stl`、`.3mf`、`.step`（AP214，解析曲面 + 平面面片回退）、`.svg`（三视图+尺寸）、`.png`（quad/front/back/right/left/top/iso，零 GPU）、`.blend`（本地 Blender 桥）
- **导入**：`.glb`、`.obj`、`.stl`（`load()`；`.step` 核心不支持导入，opt-in `sculta-cad` crate）
- **AI 集成**：MCP stdio（`eval/inspect/tx/export` 4 工具；`inspect(topic)` 按需取 `deform|curves|uv|remesh|scene` 规格）、CLI、`SKILL.md`、`AGENTS.md`、`llms.txt`、GBNF 语法（`sculta spec --gbnf`）、JS/TS API、Cloudflare Workers/Edge、HTTP microservice、离线 sandbox Python 包装

### 3.2 不能做 / 边界

| 不做 | 说明 | 档次 |
| --- | --- | --- |
| GUI、视口交互 | 完全 headless；只有软件渲染 PNG/SVG | 【事实】README |
| 雕刻、笔刷、重拓扑编辑 | 无 sculpt / retopo 编辑；只有程序化 `remesh/decimate` | 【事实】文档目录 |
| 贴图绘制 / 图像材质 | 只有 PBR **因子**（颜色/金属度/粗糙度/自发光/透射）+ 生成 LSCM UV + 导入时保留 UV；没有图像贴图编辑 | 【事实】format 文档 + 实测 GLB 材质只有 factor |
| 骨骼、蒙皮、动画、物理 | 不在能力面内（同作者另有 `bonedry`、`hullyeahh`、`jolteon` 等 companion 项目，**未验证**） | 【事实 + 未验证】 |
| 完整 B-Rep 建模内核 | 内部是 f64 多面体网格；STEP 是「解析曲面导出」+ 平面面片回退 | 【事实】architecture 文档 |
| 有机造型 / 角色资产 | 能做程序化低模/硬表面；生物、角色、雕刻级资产不是它的目标 | 【推断】 |
| 兼容 Blender 修改器/插件/`.blend` 全量语义 | `.blend` 是导出目标（桥接 Blender 写文件），不读 `.blend` | 【事实】docs |
| 作为库直接闭源分发 | GPL-3.0-or-later | 【事实】LICENSE |

---

## 4. 技术原理拆解

### 4.1 为什么能做到 ~MB 级

1. **纯 Rust、零运行时依赖**：workspace 8 个 crate；npm 包 `dependencies` 为空（`@anomaly/tear` 只是 devDependency）；没有 C++ 几何内核（不依赖 OpenCASCADE/OCCT，STEP 解析曲面导出是自己写的）。
2. **只做 headless 建模**：无 GUI、无 OpenGL/Vulkan/GPU 栈、无 Python 运行时、无 Blender 插件生态。
3. **编译期体积优化**：`[profile.release] lto="thin", codegen-units=1, strip="symbols"`；`[profile.wasm-release] opt-level="z", lto=true, panic="abort", strip=true` + `wasm-opt -Oz`；WASM 为 `wasm32-unknown-unknown` **零导入**模块（无 WASI、无顶层 `node:*`）。
4. **几何表示极简**：双精度 `f64` 多面体网格（三角/多边形）+ 半边走查 + BVH，而不是 NURBS/B-Rep 全套数据结构。
5. **实测体积**（v0.4.7 产物，2026-12-16）：

| 产物 | 原始大小 | gzip -9 | 备注 |
| --- | ---: | ---: | --- |
| npm `wasm/sculta.wasm` | **1,702,671 B（1.70 MB）** | 699,243 B（0.70 MB） | README 称 ~0.8–0.99 MB |
| 仓库 HEAD `wasm/sculta.wasm`（0.4.8-dev） | 1,897,143 B（1.90 MB） | — | 在涨 |
| macOS x86_64 release `sculta` | **3,699,176 B（3.70 MB）** | 1,809,028 B（1.81 MB） | README 称 ~1.7–1.8 MB native |
| macOS x86_64 release `sculta-mcp` | 3,641,856 B（3.64 MB） | — | |
| release `sculta-macos-x86_64.tar.gz` | 3,597,185 B | — | 含两个二进制 |
| 对照：本机 Blender 3.4.1 / 4.2 安装 | 636 MB / 873 MB | — | 作者基准 Blender 5.3 = 953 MB |

> **口径结论**：README 的「~1.7 MB native」≈ 压缩后大小（1.81 MB gzip），「~0.8 MB WASM」≈ gzip 0.70 MB 或旧构建；「1.2 MB」是更早的简介语；视频「不到 2MB」对 WASM 原文件成立，对解压后的 native 二进制**不成立**（3.70 MB）。【事实】

### 4.2 架构：8 个 crate + 4 个运行面

```text
             ┌──────────────── sculta-lang（Sculta-Pipe / DSL / 内嵌 GBNF）───────────────┐
             │                                                                        │
 sculta-cli ─┤   eval/parse → O(1) CoW 快照 → PolyMesh 运算 / BVH 局部 CSG → 不变量门 → 观察值     ├─ sculta-mcp（stdio JSON-RPC，4 tools）
 sculta-wasm ┤                                     │                                          ├─ sculta-server（HTTP/1.1 worker）
             │                           sculta-core（f64 多面体内核 / 导出 / 渲染 / SVG）      │
             └──────────────────────────────────────────────────────────────────────────┘
     opt-in：sculta-print（3D 打印 DFM / 多色 3MF）、sculta-cad（STEP 导入/解析曲面）
```

| crate | 行数 | 职责（README/docs/architecture 描述） |
| --- | ---: | --- |
| `sculta-core` | 54,653 | f64 `PolyMesh`、语义选择器、BVH 局部 CSG 布尔、bevel/shell/deform/curve/UV/remesh、`Scene` 事务、`MeshInvariants`、软件 PNG 光栅器、SVG 制图、单位、导入导出 |
| `sculta-print` | 16,055 | opt-in：3D 打印 DFM / 多色 3MF |
| `sculta-lang` | 13,150 | `Sculta-Pipe`、行式 `Sculta-DSL`、内嵌 GBNF、核心/按需 topic 规格 |
| `sculta-cad` | 6,001 | opt-in：STEP B-Rep 相关 |
| `sculta-mcp` | 2,159 | native stdio MCP server（4 tools：`eval`、`inspect`、`tx`、`export`） |
| `sculta-cli` | 1,942 | 原生 `sculta` CLI（含 `.blend` 桥） |
| `sculta-wasm` | 921 | wasm32 绑定 / 零导入模块 |
| `sculta-server` | 857 | opt-in HTTP/1.1 worker（`allow_fs_import=false`、请求 16 MiB 上限、15 s 超时、队列 `workers*8`） |

> 上表行数来自本机 `find crates -name '*.rs' | xargs wc -l`；职责来自 `docs/explanation/architecture.md`（访问 2026-12-16）。【事实】

### 4.3 语言与内核：Sculta-Pipe

**① 声明式管道 + 语义选择器**（README Quickstart 原文，GPL-3.0-or-later 项目文档短引用）：

```sculta
flange = box(4, 2, 0.4)
  | mat("brushed_steel", color=(0.55, 0.68, 0.85), metallic=0.9, roughness=0.25)
  | cut(cyl(0.5, 1))
  | cut(cyl(0.25, 1), at=[(-1.4,-0.5,0), (-1.4,0.5,0), (1.4,-0.5,0), (1.4,0.5,0)])
section(flange, 0.0)
```

- 关键设计：**选择器是语义的**——`bevel(sharp, 0.08)`、`bevel(top_rim, 0.04, 2)`、`bevel(vertical, …)`、`top_rim/bottom_rim/outer_rim/seam/between(a,b)/all`；每个 primitive 与 op **维持拓扑血统并给面打语义标签**（`top/bottom/front/back/left/right/hole/bevel/side`，实测 `eval` 输出里直接有 `tags: top(172) side(320) …`）。这解决的是 bpy 里「布尔之后面下标全变、脚本静默错位」的结构性痛点。
- 还有：持久标量、宏 `def f(a=1)=expr`、列表推导 `[e for i in range(n)]` + 列表当 union、`_tmp` 局部变量、`del("name")`、`units("mm")`（内部无单位 f64、右手 Z-up，默认米；导出 `.glb` 自动转米/Y-up）。
- 渐进披露：核心手册 `sculta spec` 1,873 字符（README 称 ~485 token）；高级能力藏在 `sculta spec --topic deform|curves|uv|remesh|scene`。

**② 严格水密 + 事务**（`why-sculta.md` / `architecture.md` + 本机实测）：

- `MeshInvariants::compute`：半边分组 + 并查集，检查 watertight（`boundary_edges==0`）、`non_manifold_edges==0`、winding 一致、有限顶点、退化面、signed volume、表面积、compactness。
- **strict 默认**：不变量失败 → 自动回滚到上一个快照、不写输出、CLI **exit code 3**；`--no-strict` 才可导出并带 `boolean_approximate` 警告（本机实测见 §5）。
- **O(1) CoW 快照**：`Scene` 用 `BTreeMap<String, Arc<PolyMesh>>`，快照只 clone `Arc` 指针；`tx` 提供 `checkpoint/rollback/undo/reset`；MCP `eval` 返回 `sync:` 标记告知先前 render/export 是否 stale。
- **BVH 局部 CSG 布尔**：`LocalPatch` 只重算 tool 附近的面片并对缝做闭合证明；`split_tri_arrangement` 用约束 Delaunay 分割并做共面 tie-break；「增量自相交证书」与「流形证书」按几何指纹缓存；失败回退到整网格路径/扰动重试。目标：20–100 个孔的连续 `cut` 从 O(n²) 降到接近 O(n)（README 自报 100 场景 100/100 PASS）。
- **紧凑观察值**：每次 eval 只回 ~100 token 的 diff（`V/F/WT/NM/g/vol/bbox/size/tags` + `diff:`），不需要每步渲染看图；PNG/SVG 只在需要时生成。

**③ 零 GPU 渲染 / 制图**：

- 纯 Rust 软件光栅 PNG（512 px 4 视图 `quad` 或单视图；文档称 ~2.8 ms；branchless SSAO-lite + 深度剪影；自带纯 Rust Deflate）。
- `sculta draw` 输出 1200×900 三视图 SVG 工程图（带尺寸标注）。

**④ 给 AI 的接口**：

| 入口 | 形态 | 要点 |
| --- | --- | --- |
| MCP server | `npx -y -p sculta-3d sculta-mcp` 或 native `sculta-mcp`；stdio JSON-RPC 2.0；`--root DIR` 限制目录、`--log FILE` 记录 JSONL | 4 tools：`eval`（事务 + `out[]` 一次完成 build→render→export）、`inspect`（只读不变量 / `part=` / `lint` / `topic=`）、`tx`（checkpoint/rollback/undo/reset）、`export`（批量 `paths[]`、`scene`、`view`） |
| CLI | `sculta eval --strict --critique --out out.glb script.sculta` | 退出码 0/1/2/3；支持 stdin heredoc；`--json` 机器可读 |
| Skill / 文档 | `SKILL.md`（Agent Skill）、`AGENTS.md`、`llms.txt`、`docs/agent-setup.md` | 让 coding agent 自行安装与使用；`curl .../docs/agent-setup.md` 一键 setup 提示词 |
| 约束解码 | `grammar/sculta_pipe.gbnf` + `sculta spec --gbnf` | 给本地 LLM sampler 限制语法 |
| JS/TS/WASM | `sculta-3d` npm：`evalPipe/exportMesh/renderPng/drawSvg/loadSculta` | Node/Bun/Deno/Cloudflare Workers/Vercel Edge/浏览器；零依赖 |
| HTTP | `sculta-server`（opt-in crate） | `< 5 MB` scratch Docker；`allow_fs_import=false`、16 MiB 请求上限 |
| 离线 sandbox | `sculta-sandbox-linux-x86_64.zip`（二进制 + `sandbox/sculta.py` + `SKILL.md`） | 给 ChatGPT VM `/mnt/data` 无网络场景 |
| 跨引擎 goal planner | `examples/goal-planner` | 与同作者 `hullyeahh`（碰撞壳）、`bonedry`（绑定/动画）、`jolteon`（光照/渲染）、`RootCause`（环境）配合；**本次未验证这些项目** |

**⑤ 自报 benchmark（作者自测，未第三方复验）**：12 模型跨 9 模型家族（`low` reasoning）`bpy` vs Sculta — Pass@1 55.2%→67.2%、Pass@3 79.1%→95.5%、Completion Tokens 294,661→84,551（3.49×）、Mean IoU 0.768→0.944；cold-start eval+GLB 1,306.8 ms→15.3 ms；峰值 RSS 223 MB→6–14 MB；100 场景 stress 100/100 PASS、MCP 1.0 轮/场景；MCP schema「900 o200k tokens」（README）／「723」（architecture 文档）——**同一仓库两处数字不一致**，本机用 `chars/4` 粗估 3,455 字符 ≈ 864 token（未用 tiktoken 官方编码器）【事实+未验证】。

---

## 5. 本地实测记录

环境：macOS Intel x86_64（Darwin 21.6.0）、Node **v22.19.0**、Godot **4.6.stable**、Blender **3.4.1**（`/Applications/Blender.app`，636 MB）、Python 3.13。所有命令在 `/tmp/sculta_test` 等临时目录执行。

### 5.1 实测总表（全部本机 2026-12-16 跑出）

| # | 测试 | 命令/入口 | 实测结果 | 耗时 |
| --- | --- | --- | --- | --- |
| 1 | 视频下载 | `yt-dlp -f 720p … 7719499566390723115` | 1356×720 / 170.04 s / 15,772,299 B；无字幕轨 | — |
| 2 | npm 包 | `npm pack sculta-3d@0.4.7` | tgz 827,314 B；解包 2.0 MB / 36 files；**wasm 1,702,671 B** | — |
| 3 | CLI 版本 | `node bin/sculta.mjs --version` | `sculta 0.4.7 (WASM)` | — |
| 4 | README Quickstart（WASM CLI） | `node bin/sculta.mjs eval --strict --json --out flange.glb --render flange.png --draw flange.svg flange.sculta` | **rc=0**；`elapsed_ms=772.97`；V=328 F=672 **WT=ok NM=0** g=5 vol=2.576；`section` loops=6；glb 21,004 B / png 31,995 B / svg 78,745 B | 整进程 **3.08 s**（Node+WASM 冷启动） |
| 5 | Warm Node API（20 次） | `evalPipe` / `exportMesh` / `renderPng` | eval wall 中位 **21.8 ms**（p95 40.1 / min 18.8）；export glb 中位 **24.5 ms**；render 512 PNG 中位 **32.7 ms** | import 1.9 ms |
| 6 | 原生二进制（macOS x86_64） | `/tmp/sculta_rel/sculta eval --strict --json … flange.sculta` | `elapsed_ms=**8.34**`；WT ok；同命令整进程 **0.02 s** | **20 ms** |
| 7 | 原生 vs WASM 复杂脚本 | `adv.sculta`：thread + gear + mug(shell/bevel) + plate(bevel) + radial + body(bevel+5 孔+mat) | 6 parts 全 **WT=ok NM=0**；thread V=1820 F=1794；gear V=640 F=960；mug V=256 F=380 | native **25.6 ms** / WASM **223.85 ms** |
| 8 | 100 孔压力 | `box(20,20,1)` cut 100×`cyl(0.3,2)` | V=6747 F=13890 **WT=ok NM=0 g=100** vol=371.907 | native **343.7 ms** / WASM **1,341.8 ms** |
| 9 | 多格式导出 | `--out adv.{glb,stl,obj,3mf,step}` / `--render png --draw svg` | glb 22,912 / stl 35,284 / obj 19,671 / 3mf 44,265 / step 30,996 / png(768 iso) 49,060 / svg 85,991 B；全部 rc=0 | 0.44–0.75 s / 次（WASM CLI 整进程） |
| 10 | 严格回滚 | `p=box(2,2,2)&#124;add(box(1,1,1)&#124;rot(0,0,0.0000001),at=(1.499999,1,1.5))` | **rc=3，不生成输出文件**；错误 `SCULTA_BOOLEAN_APPROXIMATE: … displacement=5.584048711e-5 … (auto-rolled back)`；`--no-strict` → rc=0、输出 1,884 B、`boolean_approximate=true` + warning | — |
| 11 | 非法几何 | `box(1,1,1)&#124;cut(box(1,1,1))`；`box(1,1,1)&#124;shell(0.5, open_top=true)` | 前者 `invariant violation … empty result`；后者 `shell thickness exceeds part dimensions`；均不写输出 | — |
| 12 | MCP stdio server | `node bin/sculta-mcp.mjs` + JSON-RPC | `initialize` → serverInfo `sculta-mcp 0.4.7`；tools = **eval, inspect, tx, export**；schema **3,455 字符（≈864 token，chars/4 粗估）**；`eval` 2 parts 47.16 ms，自动 lint `PART_INTERSECTION` 警告；`export` scene → 10,676 B glb；`tx undo` → `sync: rev=r2 render=none export=r1(stale)` | — |
| 13 | lint / inspect / spec | `sculta lint --json`、`sculta inspect insp.stl`、`sculta spec` | lint `{"clean":true,"findings":[]}`；inspect：16 planes、5 cylinders(bore)、`wall_min=0.253`、`sym=XYZ`；spec 1,873 字符 | 4.72 ms |
| 14 | 多零件装配 + 场景导出 | `assembly.sculta`（mm；底板+20 齿齿轮+轴+旋钮；4 材质） | `--scene --unit mm --out assembly.glb --render assembly.png` → rc=0；glb 71,240 B；4 nodes（base/gear/knob/shaft）、4 meshes、4 materials（`steel/brass/red_alu/steel_dark`，PBR 因子正确转线性） | 12.3 ms eval |
| 15 | Godot 4.6 导入 | `godot --headless --editor --quit` + SceneTree 脚本 | **4/4 GLB 0 ERROR**：flange 1 mesh **672 tris**；mcp_out 2 nodes 2 meshes 288 tris；adv 1 mesh 704 tris；assembly 4 nodes 4 meshes **2,104 tris** | — |
| 16 | `.blend` 桥 | `BLENDER_BIN=/Applications/Blender.app/Contents/MacOS/Blender sculta eval --strict --out blend_test.blend flange.sculta` | rc=0；产出 **522,460 B** `.blend`（本机 Blender 3.4.1） | **5.41 s** |

### 5.2 文档声称 vs 实测

| 指标 | 仓库/视频宣称 | 本机实测 | 评价 |
| --- | --- | --- | --- |
| WASM 体积 | ~0.8–0.99 MB | **1.70 MB**（v0.4.7，gzip 0.70 MB） | 宣称偏乐观 ~2× |
| Native 体积 | ~1.7–1.8 MB | macOS x86_64 **3.70 MB**（gzip 1.81 MB；tar.gz 3.60 MB） | 「~1.7 MB」≈ gzip 口径；Linux musl「~1.3 MB」未测 |
| GitHub 简介 | 1.2 MB | 与现产物不符（旧数字） | 口径不一致 |
| eval+GLB cold start | 15.3 ms（8 模型套件，作者环境） | native 单例 **8.34 ms** / 整进程 20 ms；WASM CLI 整进程 3.08 s（Node 冷启动）；WASM warm eval 中位 **21.8 ms** | 方向一致；环境/模型不同 |
| 512 px 4 视图渲染 | ~2.8 ms | WASM warm **32.7 ms** | 本机老 Intel 慢 ~10× |
| MCP schema | 900 tokens（README）/ 723（architecture） | 3,455 字符 ≈ 864 token（chars/4 粗估） | 两处文档不一致；量级 ~800–900 对得上 |
| 100 孔切 | 作者 100 场景 stress 100/100 | **WT=ok NM=0 g=100**；native 0.34 s / WASM 1.34 s | 成立 |
| 严格回滚 | 「不符合几何约束自动回滚」 | **rc=3 + 不写文件 + `(auto-rolled back)`** | 成立 |
| Godot 互操作 | 未在 README 承诺（只说 glTF 2.0 导出） | Godot 4.6 headless 0 error，三角面数与 `F` 一致 | 成立（本机验证） |

### 5.3 未测 / 未验证

- Linux musl / Windows 二进制体积与运行（release 有 `sculta-linux-*-musl.tar.gz` 3.87 MB / 3.35 MB、`sculta-windows-x86_64.zip`——仅看了 asset 列表，未下载）。
- `sculta-server` HTTP、Cloudflare Workers / Edge、离线 sandbox Python 包装、`sculta-print` / `sculta-cad` / `sculta-wasm` crate 的独立构建。
- Cargo 从源码构建（未装 Rust 工具链；`cargo build --release` 的时间/产物大小未测）。
- STEP 用 OpenCASCADE 8.0 验证、`.step`/`.3mf` 在工业软件里的打开效果。
- 作者 benchmark 的 LLM pass-rate/token 对比（未复现）；RSS 内存对比（未测）。
- 视频里「Qwen 4 35B + Sculta 3 秒搭大雄的家」（第三方推文，脚本不可得）。
- 大场景（>100 零件）、复杂曲线/放样/曲面、`sculta-cad` STEP 导入。

### 5.4 最小复现命令（本机可跑）

```bash
# 1) 零安装：从 npm 拿 WASM 包（2026-12-16 实测 0.4.7）
mkdir -p /tmp/sculta_try && cd /tmp/sculta_try
npm pack sculta-3d@0.4.7 && tar xzf sculta-3d-0.4.7.tgz
cat > flange.sculta <<'EOF'
flange = box(4, 2, 0.4)
  | mat("brushed_steel", color=(0.55, 0.68, 0.85), metallic=0.9, roughness=0.25)
  | cut(cyl(0.5, 1))
  | cut(cyl(0.25, 1), at=[(-1.4,-0.5,0), (-1.4,0.5,0), (1.4,-0.5,0), (1.4,0.5,0)])
section(flange, 0.0)
EOF
node package/bin/sculta.mjs eval --strict --json --out flange.glb --render flange.png --draw flange.svg flange.sculta
# 期望：rc=0；WT=ok NM=0；flange.glb / flange.png（4 视图）/ flange.svg（工程图）

# 2) 原生二进制（macOS x86_64）
curl -fsSL -o sculta-macos-x86_64.tar.gz \
  https://github.com/wrong-nebula/sculta/releases/download/v0.4.7/sculta-macos-x86_64.tar.gz
tar xzf sculta-macos-x86_64.tar.gz && ./sculta eval --strict --json --out n.glb flange.sculta
# 期望：elapsed_ms ≈ 8 ms，整进程 ~0.02 s

# 3) MCP stdio server
node package/bin/sculta-mcp.mjs    # JSON-RPC: initialize → tools/list → tools/call(eval/export/tx)

# 4) 严格回滚（期望 rc=3 且不产生输出文件）
printf 'p=box(2,2,2)|add(box(1,1,1)|rot(0,0,0.0000001),at=(1.499999,1,1.5))\n' > shift.sculta
./sculta eval --strict --json --out shift.stl shift.sculta; echo "rc=$?"
```

---

## 6. 对比与评估

### 6.1 横向对比

| 维度 | **Sculta** | Blender 3.4.1 headless (`bpy`) | Godot 4.6 程序化建模 | Tripo（图/文生 3D） |
| --- | --- | --- | --- | --- |
| 定位 | AI-agent 的无头多面体建模内核 | 全套 DCC（建模/雕刻/UV/贴图/绑定/动画/渲染/合成） | 游戏引擎内运行时/编辑器程序化网格（CSG、ArrayMesh、SurfaceTool） | 生成式 3D 资产（图/文 → 网格 + 贴图） |
| 体积/启动 | WASM 1.70 MB；native 3.70 MB；启动 20 ms–3 s（CLI→WASM） | 本机 636 MB（3.4.1）/ 873 MB（4.2）；启动秒级 | 引擎本体 341 MB；无独立建模 CLI | 云端 API（需 key/credits） |
| 输入方式 | `Sculta-Pipe` 文本（语义选择器 + 标签血统） | Python `bpy`（整数下标/上下文切换/修改器栈） | GDScript/C# 或 `.tscn` | 自然语言/参考图 |
| 精确尺寸 | 强（参数化、mm/in/m、`section/clearance/features` 可查） | 强（可但脚本冗长、易错） | 中（手写顶点/CSG） | 弱（生成式，尺寸不可控） |
| 水密保证 | **strict 默认**：不变量门 + 自动回滚 + 证书 | 无默认保证（需手动检查/修补） | 无保证 | 不保证（生成网格常有非流形） |
| 硬表面/机械/齿轮/螺纹 | 强（内置 `gear/thread/bevel/shell/loft/sweep/revolve`） | 强（修改器/插件齐全） | 弱–中 | 一般（有机造型强） |
| 有机/角色/雕刻 | 弱（程序化 primitive 为主） | 极强（雕刻/多分辨率/重拓扑） | 弱 | **强**（图生 3D） |
| 贴图/UV | 只有 PBR 因子 + LSCM `unwrap()`；无贴图绘制 | 完整（UV 编辑/烘焙/节点材质/贴图绘制） | 材质/Shader 由 Godot 管 | 自带贴图 |
| 动画/骨骼 | 无 | 完整 | 引擎内 AnimationPlayer/Skeleton3D | 有时带绑定（服务侧） |
| 渲染 | 自带零 GPU 4 视图 PNG + 尺寸标注 SVG | EEVEE/Cycles/Workbench（GPU/CPU） | 引擎实时渲染 | 服务侧缩略图 |
| 导出/互通 | glb/obj/stl/3mf/step/svg/png/blend（桥） | 几乎所有格式 | glb、ArrayMesh、`.tscn` | glb/fbx 等 |
| AI/Agent 集成 | **原生**：MCP 4 tools + CLI + SKILL.md + GBNF + ~100 token 观察值 | 靠外部 MCP/脚本文档；上下文贵（bpy 脚本长、工具定义大） | 需自己包工具 | API 调用，不提供建模语言 |
| 许可 | **GPL-3.0-or-later** | GPL（工具） | MIT | 商业服务 |
| 适合场景 | 参数化零件/外壳/齿轮/支架/低模道具/3D 打印件/AI 批量生成 | 全流程美术生产 | 运行时程序化生成/游戏内几何 | 有机/角色/美术资产 |

### 6.2 它真正解决什么问题

1. **AI 写 3D 脚本的「上下文税」**：声明式管道 + 语义选择器把 flange 从 40 行 bpy 压到 4 行 Pipe（视频/README 示例）；作者自报 completion tokens 降 3.49×（最多 15.5×）。→ 对 agent 来说更便宜、更少上下文、更多轮次预算。
2. **「沉默的坏几何」**：bpy 布尔后索引失效、非流形不报错是实际痛点；Sculta 把水密/流形/退化面变成默认门禁 + 自动回滚，并回 ~100 token 的结构化观察值（`WT=ok NM=0 g vol bbox tags`），让 agent 不靠渲染看图也能自检。
3. **在 CI / Edge / 无 GPU / 无网络沙箱里做 3D**：1.7 MB WASM、零依赖 npm、~6–14 MB RSS（作者自报）、无需 GPU/Node 原生二进制，让「3D 生成」能像 lint 一样进 CI/Worker/Lambda。
4. **可复现的确定性**：纯文本脚本 + 固定输出，`--strict` 拒绝近似布尔；作者自报 11,000 次 fuzz byte-identical `.glb`（未复测）。

### 6.3 对我们团队的价值与可借鉴点

**可直接试用（Godot 3D 资产 / 复刻流程）**

- 参数化硬表面道具与场景件：栏杆、门/栅栏、灯柱、宝箱、齿轮机关、管道/支架、建筑构件、UI 里的 3D 图标/模型；写 `.sculta` → `.glb` → Godot 4.6（本机已验证 0 error 导入 4 个 GLB，材质为 PBR factor，Godot 可再套 toon shader）。
- 快速 previs / 占位模型 / 工程化零件（`gear/thread/bolt`）：比 bpy 脚本更短、更快（native eval 8–25 ms），且有 `section/clearance/features` 可直接做几何验收。
- 3D 打印 / STEP / 3MF 导出：对实物周边（道具打样、展示件）有直接价值。
- `.blend` 桥：需要进 Blender 3.4.1 做进一步编辑/渲染时可用（本机实测 5.4 s 出 522 KB `.blend`）。
- 作为 **AI-agent 的 3D 工具**：给 game-engineer 或美术流水线 agent 配 `sculta-mcp`（记得加 `--root` 白名单），让 agent 用自然语言 → Sculta-Pipe → GLB + 4 视图 PNG 自检。

**可借鉴的设计模式（即使不用它的代码）**

- 语义选择器 + 面标签血统（不靠整数下标）——可用在 Godot 程序化建模脚本/编辑器插件。
- 「水密/不变量门 + 自动回滚 + O(1) 快照」——对应我们 playbook 的 Gate/E0 证据：让工具自身 fail-closed，而不是靠事后 QA 发现。
- 紧凑文本 observation（~100 token 的结构化 `WT/NM/g/vol/bbox/tags`）+ `sync:` stale 标记——可搬到我们的程序化资产/关卡生成工具。
- MCP 4 工具 + `inspect(topic)` 渐进披露：核心 schema 只放最常用语法，长尾按需拉取——省上下文，值得抄到我们自己的 MCP/工具封装。
- GBNF 约束解码 + `sculta spec` 作为单一语言真源。

**局限（不适合的场景）**

- 有机造型/角色/NPC 模型 → 用 Tripo（图生 3D）或 Blender 手工/雕刻；
- 贴图绘制、骨骼/蒙皮/动画、渲染镜头、VFX 曲线 —— Sculta 不管，仍走 Blender/Godot；
- 已有 Godot 内程序化建模（CSG/ArrayMesh）够用的轻量场景，为它引入一条外部 Rust 工具链 + GPL 依赖不划算。

**建议（试点，不是全面引入）**

1. **小试点**（建议新开 follow-up 任务，godot 3D 资产线）：选 1 个复刻项目里需要用到的硬表面道具（如街灯/栅栏段/齿轮机关），写 ≤30 行 `.sculta` → `--scene --out .glb` + `--render .png` → Godot 4.6 导入 + 现有 toon 材质 + 真实 GPU 截图；与「bpy 脚本 / 手写 SurfaceTool」同题对比：脚本行数、生成耗时、面数、WT/NM、导入报错数、美术评审分数。
2. **验收口径**：0 导入 error；WT=ok NM=0；面数在项目预算内；Godot 截图过美术复评 ≥7.0（沿用现有门禁）；记录 `tech_refs`、`asset_ids` 与 `CREDITS`（工具 GPL 只在构建工具链使用，产出模型加入 `game-assets/` 前确认许可边界）。
3. **Kill criteria**：若主要道具仍无法在 ≤30 行脚本内达到美术要求，或生成网格无法直接套现有 toon/描边管线，或 GPL 合规评估认为不可接受 → 停在「只借鉴设计模式」。
4. **版本固定**：试点锁 `sculta-3d@0.4.7`（或 native v0.4.7 release + sha256），不追 `main`（0.4.8-dev 仍在快速变动，wasm 已从 1.70→1.90 MB）。

### 6.4 结论

- **对「Sculta 这个项目」**：值得试用（限定硬表面参数化 + AI-agent 建模场景）；它精准命中了「AI 写 3D 脚本贵、易错、不可验证」的真问题，但**不是 Blender 替代品**，作者自己也说不是要复刻 Blender。
- **对「我们的管线」**：列为 **P2 试点候选**（Godot 3D 资产/复刻工具链），优先度低于现用 Blender 3.4.1 + Tripo；**设计思路（语义标签、strict 回滚、紧凑 observation、MCP 渐进披露）现在就可以借鉴**，无需引入依赖。

---

## 7. 风险与局限

| 风险 | 说明 | 应对 |
| --- | --- | --- |
| **GPL-3.0-or-later** | 工具及其 crate 是 GPL；若把代码/库链接进我们分发的产品会触发 GPL 义务；「工具产生的 `.glb` 资产是否受 GPL 覆盖」一般不是（工具输出通常不视为衍生作品），但**无正式法律意见**；`README` 也写 or-later，GitHub 识别 gpl-3.0 | 只作为**外部 CLI/进程**调用，不拷贝/不 vendor 源码；对外分发/商用前法务确认；公共资产库 `CREDITS.md` 记录工具与版本 |
| **项目极新、变动快** | 2026-12-02 创建，12-14 刚发 v0.4.7，`main` 是 0.4.8-dev；10 天 27.8k star（热度极高但 API/行为可能变） | 锁版本 + sha256；试点前复测；不把其写进关键路径 |
| **文档数字口径不一致** | 1.2 MB（GitHub 简介）/ ~0.8 MB WASM / ~1.7 MB native / 实测 1.70 MB WASM、3.70 MB native；MCP schema 「900」vs「723」tokens | 以实测为准（本文 §5）；对外引用写清口径 |
| **benchmark 均为作者自报** | 12 模型 pass-rate、token、RSS、89× 等都来自仓库 `bench/` 自测，本次只复测了单例速度/正确性 | 需要团队内独立复测（试点任务里做） |
| **MCP 文件写入安全** | Issue #272（2026-12-06，thebestbradley）曾指出 MCP 可写任意路径、覆盖文件；该 issue 已 closed，0.4.7 CLI 有 `--root DIR`，server 端 `allow_fs_import=false` | MCP 运行必须带 `--root`；不在含敏感文件的目录跑；只看可信脚本 |
| **能力边界** | 无骨骼/动画/贴图绘制/雕刻/物理；无 `.blend` 导入；STEP 导入仅 opt-in crate；渲染只是预览级 | 美术成品仍走 Blender/Tripo；Sculta 只做硬表面/占位/帕拉米特里克件 |
| **视频/推文夸大风险** | 「3 秒大雄的家」「1/500 Blender」「1.2 MB」等来自短视频/第三方推文，非独立可复现；作者身份不可考 | 只信本机实测与可复核 API 数字；引用时标【未验证】 |
| **AI 生成合法性/版权** | 用 AI 产出模型用于商业项目需确认数据/工具条款（GPL 之外还有平台条款）；不要用其生成他人 IP 造型 | 沿用我们现有 IP 边界 + `CREDITS.md` 流程 |
| **单点依赖 / 长期维护** | 主要作者单一（wrong-nebula），issues 262 open，issues-only 贡献（PR 关闭） | 试点不绑定生产；把 `.sculta` 当一次性脚本，不作为核心资产源 |

---

## 8. 来源与访问日期（全部 2026-12-16）

**视频**
- 今日头条视频页：<https://www.toutiao.com/video/7719499566390723115/>（短链 <https://m.toutiao.com/is/pS3p5d5jZjU/>）；标题《不到2MB，我们给AI重做Blender #blender #开源 #我在聊科技 …》；作者 `Linux运维实训营`；时长 170.04 s；720p 1356×720；yt-dlp 元数据：play 1,879 / like 56 / comment 2。
- 视频内引用的推文：`Oliver @oliviscusAI`（OCR 不确定）、`@bebuu_ai`（画面截图文字，非原推链接）——**未直接访问原推**。

**项目**
- GitHub 仓库：<https://github.com/wrong-nebula/sculta>
- GitHub API：`/repos/wrong-nebula/sculta`、`/users/wrong-nebula`、`/repos/wrong-nebula/sculta/releases`、`/repos/wrong-nebula/sculta/contributors`、`/repos/wrong-nebula/sculta/issues/272`（均 2026-12-16 读取）
- 仓库文档（本机 clone HEAD `bdf8553`，2026-12-15）：`README.md`、`SKILL.md`、`AGENTS.md`、`llms.txt`、`docs/explanation/architecture.md`、`docs/explanation/why-sculta.md`、`docs/reference/language-and-formats.md`、`docs/reference/cli.md`、`docs/VERIFICATION_REPORT.md`、`docs/EXTENDED_BENCHMARK_REPORT.md`、`Cargo.toml`、`package.json`、`LICENSE`、`grammar/sculta_pipe.gbnf`
- npm：<https://www.npmjs.com/package/sculta-3d>（registry `sculta-3d@0.4.7`，2026-12-14T08:58Z）
- Release：<https://github.com/wrong-nebula/sculta/releases/tag/v0.4.7>（`sculta-macos-x86_64.tar.gz` 实测；v0.4.4–0.4.6 资产名仍为 `forma-*`）
- 第三方评论（仅搜索摘要可见，未作为事实依据）：`model-context-protocol.com` 的 Sculta 指南、`dev.to` 的「Sculta isn't a Blender rewrite. It's a type checker for 3D.」

**本地证据（不入库）**
- `/tmp/ai_blender_ref/`：`ref720.mp4`、`frames/f_001…f_170.jpg`、`contact.jpg`、`ocr_all.txt`、`ytdlp.json`、`page.html`、`render_data.json`
- `/tmp/sculta/`：仓库浅 clone（HEAD `bdf8553`）；`/tmp/sculta_rel/`：npm 包解包 + macOS release + 解压后二进制；`/tmp/sculta_test/`：全部实测脚本与输出（含 `flange.*`、`assembly.*`、`adv.*`、`holes.*`、`blend_test.blend`、`godot_import/`）

**证据分级**
- **【事实】**：GitHub API 数字、本机命令输出与文件大小、本地 clone 的源码/文档内容、npm registry 元数据。
- **【推断】**：作者身份/视频录制时间、业务影响与试点建议、Sculta vs 竞品适用场景判断、原 B-Rep 描述偏差。
- **【未验证】**：作者自报 benchmark（pass-rate/token/RSS/89×/530×）、视频第三方推文「3 秒大雄的家」、Linux/Windows 二进制体积、Cloudflare/HTTP/sandbox 运行、Rust 源码构建、companion 项目（hullyeah/bonedry/jolteon/RootCause）。
