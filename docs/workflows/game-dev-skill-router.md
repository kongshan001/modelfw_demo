# 游戏开发技能路由（gamedev-router）

> 版本：2026-11-29 · 任务：T-20261129-006 · 角色：game-engineer
>
> 一句话：**vendor 全量 79 个技能，项目只激活 24 个；worker 开工先走 `gamedev-router`，读 2–3 个 `SKILL.md`，再写代码。**
> 这是“技能路由”，不是飞书消息路由；消息 → worker 仍由 `team-task-routing` / `docs/workflows/agent-routing.md` 负责。

![Router overview](../shots/gamedev-skill-router-hero.png)

## 0. 结论先行

| 项 | 结果 |
|---|---|
| 上游 | `gamedev-skills/awesome-gamedev-agent-skills`，固定 commit `c6ca6c41c839b68319ffc08430b99ab768debc32`（2026-11-12） |
| 许可证 | Apache-2.0；保留 `LICENSE` / `NOTICE`；激活副本增加署名与项目注记 |
| Vendor | `third_party/awesome-gamedev-agent-skills/`，79 skills + router + 必要 docs；去掉 `.git`、`docs/assets`、上游站点脚本 |
| 激活 | 24 个：router 1 + Godot 7 + three.js 3 + disciplines 8 + genres 3 + workflows 2 |
| 未激活 | 56 个，留在 vendor；不加载、不假装可用 |
| 盲测 | 3/3 完成：Godot platformer 20/20；caustics 1 shader 编译通过；three.js GLB+OrbitControls 0 console error |
| 版本 | 本仓库 Godot **4.6**（上游基线 4.7.2）；three.js 本地 vendor **r180**（上游基线 r187） |
| 安全 | 激活子集无强制外联/密钥采集/`sudo`/`curl | sh`；未运行上游安装脚本或 `npx` |

**已知限制**：路由使用的是上游 router 的确定性引擎/任务表，不是嵌套 `claude -p` 的 LLM 黑盒；
caustics 只做了 headless 编译检查，未做真实 GPU 目检；three.js 用 r180 本地 vendor，不是 r187。

## 1. 为什么 vendor + 子集，而不是全量安装

- **可复现**：固定 commit，不依赖 `npx skills add` 的实时网络和版本漂移。
- **可控**：只把项目实际用的 24 个放进 `.claude/skills/`；其余 56 个在 vendor 里可查、可按需激活。
- **不污染**：不全局安装、不改用户级 skills、不激活 Unity/Unreal/Roblox 等不用的引擎。
- **可审计**：技能文本、许可证、NOTICE、版本差异都进仓库；review 时有据可查。

## 2. 来源与许可证

| 项 | 值 |
|---|---|
| URL | https://github.com/gamedev-skills/awesome-gamedev-agent-skills |
| Commit | `c6ca6c41c839b68319ffc08430b99ab768debc32` |
| Commit date | 2026-11-12 |
| Vendor date | 2026-11-29 |
| License | Apache License 2.0（`LICENSE`） |
| Attribution | `NOTICE`（上游版权 + 商标说明） |
| Upstream baseline | Godot 4.7.2 / three.js r187 / Unity 6.3 / Unreal 5.8（`docs/VERSION-SUPPORT.md`） |

Vendor 保留：`LICENSE`、`NOTICE`、`README.md`、`router/`、`skills/`（79 个）、
`docs/VERSION-SUPPORT.md`、`docs/COMPATIBILITY.md`、`docs/INSTALLATION.md`、`docs/SKILL-FORMAT.md`、
`evals/RESULTS.md`、`evals/README.md`。

Vendor 去掉：`.git/`、`docs/assets/`（2.1 MB 站点图片）、顶层 `scripts/`、`tests/`、
`templates/`、`.github/`、`evals/triggers.json`。`SOURCE.md` 记录完整清单和审计说明。

激活副本的署名：每个 `.claude/skills/<name>/SKILL.md` frontmatter 后有一行 HTML 注释；
`.claude/skills/NOTICE`、`LICENSE-Apache-2.0`、`ACTIVATION-NOTES.md` 记录来源、修改和激活范围。

## 3. 目录

```text
third_party/awesome-gamedev-agent-skills/   # 上游全量（固定 commit）
├── SOURCE.md                               # URL / commit / 日期 / 许可证 / 删减 / 审计
├── LICENSE, NOTICE
├── router/                                 # 上游 master router（未改）
├── skills/                                 # 79 个 SKILL.md + references/scripts/assets
├── docs/                                   # 版本/兼容/安装/格式（无大媒体）
└── evals/                                  # RESULTS.md + README.md

.claude/skills/
├── gamedev-router/                         # 项目本地 router（改名+项目适配）
├── godot-*/                                # 7 个 Godot 4.6 技能
├── threejs-*/                              # 3 个 three.js 技能
├── create-game-assets/ ...                 # 8 个 disciplines
├── platformer/ tower-defense/ roguelike/   # 3 个 genres
├── prototype-fast/ game-docs/              # 2 个 workflows
├── NOTICE, LICENSE-Apache-2.0, ACTIVATION-NOTES.md
└── team-task-routing/ ...                  # 原有消息路由/其他技能
```

## 4. 激活清单（24）

### 4.1 Active

| 组 | 技能 |
|---|---|
| Router | `gamedev-router` |
| Godot 4.6（7） | `godot-gdscript`, `godot-nodes-scenes`, `godot-2d-movement`, `godot-3d-essentials`, `godot-shaders`, `godot-ui-control`, `godot-gdscript-headless-testing` |
| three.js（3） | `threejs-scene-setup`, `threejs-gltf-loading`, `threejs-materials-lighting` |
| Disciplines（8） | `create-game-assets`, `game-feel`, `game-ui-ux`, `performance-optimization`, `shader-programming`, `camera-systems`, `save-systems`, `input-systems` |
| Genres（3） | `platformer`, `tower-defense`, `roguelike` |
| Workflows（2） | `prototype-fast`, `game-docs` |

### 4.2 Vendor-only（56）

| 组 | 数量 | 例子 |
|---|---:|---|
| Unity | 9 | `unity-csharp-scripting`, `unity-input-system`, `unity-physics` … |
| Unreal | 6 | `unreal-blueprints`, `unreal-cpp-gameplay`, `unreal-niagara` … |
| Godot 未激活 | 9 | `godot-animation`, `godot-audio`, `godot-physics`, `godot-tilemap`, `godot-export` … |
| 其他引擎 | 12 | Bevy, Defold, LÖVE, pygame, Roblox（8） |
| Ebitengine | 1 | `ebitengine-game` |
| Web 未激活 | 3 | `phaser-core`, `phaser-arcade-physics`, `pixijs-rendering` |
| Disciplines 未激活 | 7 | `game-ai`, `procedural-gen`, `level-design`, `dialogue-systems`, `audio-design`, `physics-tuning`, `ai-behavior-trees-utility-ai` |
| Genres 未激活 | 6 | `rpg`, `fps-shooter`, `card-game`, `puzzle`, `visual-novel`, `survival-crafting` |
| Workflows 未激活 | 3 | `game-jam`, `steam-publish`, `itch-publish` |

**规则**：未激活技能不是“不能用”，而是“不能假装已经加载”。需要时按 §7 激活，不要直接让 agent
读 vendor 文件后当 active 用。

## 5. 路由规则（worker 内）

### 5.1 固定顺序

1. **识别引擎与版本**：`project.godot` → Godot；`package.json` dep `three` / 本地 `three.module.js` → three.js；
   其他引擎 → 明确说“未激活”，不要加载 Unity/Unreal 技能。
2. **分类任务**：引擎技能 + discipline(s) + 最多一个 genre + workflow（仅在需要时）。
3. **选最小集**：核心 2–3 个 active skill；测试/CI 子任务可额外读 `godot-gdscript-headless-testing`。
4. **读文件**：只读选中的 `SKILL.md`；`references/` 按需读，不批量。
5. **再写代码**：先按技能里的检查清单实现，再跑 headless/浏览器验证。
6. **记录**：result 的“关键 skills / 工具”写实际读过的 active skill；没读就写“未调用 Skill”，不要编造。

### 5.2 项目快速路由卡

| 请求信号 | 选择 |
|---|---|
| 2D platformer / 跳跃 / 土狼 / 缓冲 | `godot-2d-movement` + `platformer` + `game-feel` |
| 2D top-down / CharacterBody2D / 斜坡 | `godot-2d-movement`（+ `input-systems`） |
| 3D 场景 / 相机 / 灯光 / 环境 | `godot-3d-essentials`（+ `camera-systems`） |
| `.gdshader` / 编译错误 / 效果数学 | `godot-shaders` + `shader-programming` |
| HUD / 菜单 / Control 布局 | `godot-ui-control` + `game-ui-ux` |
| headless 测试 / CI | `godot-gdscript-headless-testing`（+ `godot-gdscript`） |
| three.js 场景 / OrbitControls | `threejs-scene-setup`（+ `threejs-materials-lighting`） |
| GLB / glTF / 动画 | `threejs-gltf-loading` + `threejs-scene-setup` |
| 资产族 / 精灵 / tileset | `create-game-assets`（+ 引擎导入技能） |
| 存档 / 槽位 | `save-systems` |
| 塔防 / roguelike | 对应 genre + 引擎；AI/程序生成类技能未激活，按 §7 处理 |
| 快速原型 / GDD | `prototype-fast` / `game-docs` |

### 5.3 不做什么

- 不一次性读 79 个技能；不把 vendor 全量复制进 `.claude/skills`。
- 不让 `gamedev-router` 替代 `team-task-routing`：前者在 worker 内选技能，后者在飞书入口分派任务。
- 不因为 router 提到某个技能就自动加载 Unity/Unreal/其他引擎技能。
- 不运行技能里的安装/下载命令（见 §10）。

## 6. 版本核对（Godot 4.6 vs 4.7；three.js r180 vs r187）

### 6.1 Godot 4.6 实测

用本地 `godot --version` = `4.6.stable.official.89cea1439`，通过 `ClassDB` / `ProjectSettings` 实测：

| API / 设置 | 4.6 状态 | 结论 |
|---|---|---|
| `AreaLight3D` | `false` | **不可直接用**；用 `OmniLight3D` / `SpotLight3D` / `DirectionalLight3D` |
| `CollisionShape2D.one_way_collision_direction` | `false` | **不可直接用**；用 `one_way_collision` + 旋转 shape，或代码处理 |
| `CollisionPolygon2D.one_way_collision_direction` | `false` | 同上 |
| `VirtualJoystick`（4.7 新节点） | `false` | **不可直接用**；用 `TouchScreenButton` 或自绘 |
| `Control.offset_transform_scale` 等（4.7 新属性） | `false` | **不可直接用**；按 4.6 的 anchor/offset API |
| `CharacterBody2D.get_gravity()` | `true` | 可用（4.3+） |
| `Environment.TONE_MAPPER_AGX` | `true` | 可用（4.4+） |
| `physics/common/physics_interpolation` | `true` | 可用 |
| `SceneTree.scene_changed` | `true` | 可用（4.5+） |
| `SceneTree.change_scene_to_node()` | `true` | 可用（4.6+） |
| `Shader.get_shader_uniform_list()` | `true` | 可用于 headless 编译检查 |
| `@abstract` / typed dictionary | 可用（4.5/4.4+） | 但仅当项目确认 4.6 支持 |

**需要按 4.6 核对、不能照抄 4.7 示例的**：

- `godot-3d-essentials` 的 `AreaLight3D` 段、`references/scene-and-environment.md` 中 `AreaLight3D` 行；
- `godot-2d-movement` 的 `one_way_collision_direction` 段；
- `godot-ui-control` 的 `offset_transform_*` / `VirtualJoystick` 段；
- `godot-shaders` 中任何“4.7 render mode/built-in”的具体条目（本项目的 caustics 已实测，不代表全部）；
- 4.7 编辑器专属的 MeshLibrary 工作流不是 API，但 4.6 编辑器菜单可能不同。

### 6.2 three.js r180 实测（本地 vendor）

| 项 | r180 | 上游 r187 说明 | 结论 |
|---|---|---|---|
| `THREE.Timer` | 存在，`connect(document)` 可用 | r183+ 推荐替代 `Clock` | 本仓库可用 `Timer` |
| `DRACO_GLTF_CONFIG` | 不存在 | r185+ | **不可直接用**；显式 `setDecoderPath()` |
| `KTX2Loader` 默认 decoder | 旧行为 | r185+ 默认 bundled | 需显式路径 |
| `PCFSoftShadowMap` | 旧语义 | r182 起 `PCFShadowMap` 已 soft | r180 阴影软硬需实测 |
| `RoomEnvironment` 位置 | 旧路径 | r183 调整 | 不从 r187 示例直接抄 |
| PMREM / 环境贴图 | 旧实现 | r187 重构 | 不从 r187 示例直接抄 |
| `renderer.setAnimationLoop` | 可用 | 可用 | 本仓库可用 |
| `GLTFLoader` / `OrbitControls` | 本地 vendor r180 addons | r187 | 版本必须与 `three.module.js` 匹配 |

本仓库的 three.js 探针使用 **r180** 本地 vendor；不要把它当成 r187 的验证结果。

## 7. 如何按需激活更多技能

1. 从 `third_party/awesome-gamedev-agent-skills/skills/<category>/<name>/` 复制整个目录到
   `.claude/skills/<name>/`（保留 `references/`、`scripts/`、`assets/`）。
2. 在 `SKILL.md` frontmatter 后加一行来源注释（commit + Apache-2.0 + `../NOTICE`）。
3. 按本文 §6 做版本核对；在 `SKILL.md` 里加项目注记，禁止直接照抄不兼容 API。
4. 更新 `.claude/skills/ACTIVATION-NOTES.md`、`docs/workflows/game-dev-skill-router.md` 的 active/inactive 表。
5. 跑该技能自带的最小验证（headless / 浏览器 / 编译器），把命令和结果写进项目文档。
6. 不要一次激活多个引擎；一次只加当前项目要用的。

## 8. 盲测记录（3 个真实 prompt）

### 8.1 方法

- 使用上游 router 的**确定性引擎识别 + 任务分类表**（`router/SKILL.md` §1–§3）选择技能，不是 LLM 黑盒。
- 实际读取选中的 `SKILL.md`，记录文件、代码、测试输出。
- 没有嵌套 `claude -p` 会话；因此“模型是否真的按 router 读取”无法从外部观测，本文只记录确定性表和产物。
- 不伪造：未跑的验证写“未跑”；失败保留日志。

### 8.2 Prompt 1 — Godot 2D 角色二段跳 + 土狼时间 + 跳跃缓冲

| 项 | 内容 |
|---|---|
| 引擎识别 | `project.godot` → Godot；`config/features` / `godot --version` = 4.6 |
| 分类 | 2D movement + platformer genre + game-feel |
| 选中（3） | `godot-2d-movement`, `platformer`, `game-feel` |
| 验证附加 | `godot-gdscript-headless-testing`（测试子任务；不算实现集） |
| 读取 | `.claude/skills/godot-2d-movement/SKILL.md`、`.claude/skills/platformer/SKILL.md`、`.claude/skills/game-feel/SKILL.md` |
| 产物 | `agent-probes/gamedev-skill-router/platformer-2d/player.gd`、`player.tscn`、`camera_shake.gd`、`main.gd`、`tests/test_feel.gd` |
| QA | `godot --headless --path ... --script res://tests/test_feel.gd` → **20 passed, 0 failed**（exit 0） |
| 场景 smoke | `godot --headless --path ... --quit-after 180 res://main.tscn` → exit 0，`SCRIPT ERROR/ERROR/SHADER ERROR` 均无 |
| 关键参数 | 60 Hz；coyote 0.10 s（6 ticks）；jump buffer 0.12 s（7 ticks）；2 jumps；jump cut 0.45；rise 1150 / fall 1900 px/s²；camera trauma² shake |

### 8.3 Prompt 2 — Godot 池底焦散 shader

| 项 | 内容 |
|---|---|
| 引擎识别 | Godot 4.6（`project.godot`） |
| 分类 | shader syntax/pipeline + 效果数学（Voronoi F1/F2） |
| 选中（2） | `godot-shaders`, `shader-programming` |
| 读取 | `.claude/skills/godot-shaders/SKILL.md`、`.claude/skills/shader-programming/SKILL.md` |
| 产物 | `agent-probes/gamedev-skill-router/pool-caustics/pool_caustics.gdshader`、`main.tscn`、`tests/compile_shaders.gd` |
| QA | `godot --headless --path ... --script res://tests/compile_shaders.gd` → `Compiled 1 shaders, 0 failed`；日志无 `SHADER ERROR` |
| 负向对照 | 临时放入 `COLOR = vec4(undefined_symbol, 1.0);` 的坏 shader，日志出现 `SHADER ERROR: Unknown identifier`，删除后恢复 0 错误 |
| 注意 | 编译 runner 的 exit code 只覆盖资源加载失败；**必须 grep `SHADER ERROR`**，不能只看 exit 0 |
| 未做 | 真实 GPU 目检（headless dummy renderer 只验证编译/内置符号） |

### 8.4 Prompt 3 — three.js 加载 GLB + OrbitControls

| 项 | 内容 |
|---|---|
| 引擎识别 | 本地 three.js vendor（`three.module.js`，r180） |
| 分类 | scene setup + glTF loading |
| 选中（2） | `threejs-scene-setup`, `threejs-gltf-loading` |
| 读取 | `.claude/skills/threejs-scene-setup/SKILL.md`、`.claude/skills/threejs-gltf-loading/SKILL.md` |
| 产物 | `agent-probes/gamedev-skill-router/threejs-glb-orbit/index.html`、`main.js`、`smoke.mjs`、`assets/probe-cube.glb`、`vendor/`（r180 + matching addons） |
| QA | 本地 HTTP + Playwright `chromium`：`meshes=1`, `clips=0`, `drawCalls=2`, `triangles=76`, `canvas=960×540`, `threeRevision=180`, **`errors=[]`**, exit 0 |
| 截图 | `agent-probes/.../docs/smoke-threejs.png`；副本 `docs/shots/gamedev-skill-router-threejs.png` |
| 未做 | Draco/Meshopt/KTX2 压缩模型、动画混合、r187 专有行为 |

## 9. 与 `team-task-routing` 的分工

| 层 | 负责 | 不负责 |
|---|---|---|
| `team-task-routing`（主 Agent / 飞书） | 解析消息、分类、建单、写 task JSON、enqueue、结果/媒体/Git 规则 | 不选具体游戏技能，不写游戏代码 |
| `gamedev-router`（worker 内） | 识别引擎/任务、选 2–3 个 active skill、读 `SKILL.md`、按技能检查清单实现 | 不派任务、不改角色分工、不替代 QA |
| `game-qa-lead` | 独立验收、回归、证据、放行/打回 | 不选实现技能、不改代码 |
| `game-art-director` | 美术 brief/复评 | 不改代码/资产 |

worker 开工顺序：**读任务 → `gamedev-router` → 选 2–3 active → 读技能 → 实现 → QA**。
`result` 的“关键 skills / 工具”只写实际读过的 active skill 和实际用的工具。

## 10. 安全审阅

| 检查 | 结果 |
|---|---|
| 激活子集 `sudo` / `curl | sh` / `wget | sh` / `rm -rf /` | 无 |
| 激活子集密钥采集 | 无；`save-systems`/`threejs` 等只讲代码模式 |
| 可选安装命令 | `threejs-*` 提到 `npm i` / `npx` 用于构建/验证；`create-game-assets` 提到可选 `pip install`；**项目不自动执行**，需要人工批准 |
| 非激活 vendor 文本 | 有 Unity/Unreal/Ebitengine/itch/steam 的安装/发布命令；**未激活、未执行**，仅作文档保留 |
| 第三方安装脚本 | 未运行；上游顶层 `scripts/` 未 vendor |
| `npx` | 未盲跑；three.js addons 按 r180 版本从 jsDelivr 下载后本地 vendor（MIT，见 `LICENSE-three.txt`） |

> 未来激活 `threejs-gltf-loading` / `itch-publish` / `steam-publish` 等技能时，先人工审阅其中的
> CLI/CI 命令；不要因为技能文本写了就自动执行。

## 11. 复现命令

```bash
# 1) Godot platformer feel
godot --headless --path agent-probes/gamedev-skill-router/platformer-2d --script res://tests/test_feel.gd
godot --headless --path agent-probes/gamedev-skill-router/platformer-2d --quit-after 180 res://main.tscn

# 2) Godot caustics shader
godot --headless --path agent-probes/gamedev-skill-router/pool-caustics --script res://tests/compile_shaders.gd
grep -nE "SHADER ERROR|Shader compilation failed" /tmp/caustics_test.log

# 3) three.js GLB + OrbitControls
cd agent-probes/gamedev-skill-router/threejs-glb-orbit
python3 -m http.server 8765 --bind 127.0.0.1 &
node smoke.mjs http://127.0.0.1:8765/
kill %1

# 4) 版本审计（4.6）
godot --headless --path /tmp/godot46-audit --script res://audit.gd
```

## 12. 附件与效果展示

| 图 | 说明 |
|---|---|
| ![hero](../shots/gamedev-skill-router-hero.png) | 79 → 24 → 2–3 的总体流程 |
| ![active](../shots/gamedev-skill-router-active.png) | active 24 / vendor-only 56 分组 |
| ![blindtest](../shots/gamedev-skill-router-blindtest.png) | 3 个盲测与证据 |
| ![threejs](../shots/gamedev-skill-router-threejs.png) | three.js r180 真实运行截图（GLB cube + OrbitControls） |
| ![demo](../shots/gamedev-skill-router-demo.gif) | 三张概览图的 GIF |

## 13. 已知风险 / 未覆盖

1. **router 不是可执行程序**：上游只提供文本规则；本文用确定性表人工路由。若要严格验证“LLM 是否按 router 加载”，需要带 `.claude/skills` 的嵌套 `claude -p` 会话并抓取工具调用；本次未做。
2. **Godot 4.7-only API**：已实测屏蔽/标注 3 组（AreaLight3D、one_way_collision_direction、VirtualJoystick/offset_transform）。其他 4.7 专属细节未逐条核对；使用前查 4.6 文档。
3. **three.js r180 不是 r187**：本地 vendor 较旧；DRACO_GLTF_CONFIG、RoomEnvironment、PMREM、PCFSoftShadowMap 等 r182+ 行为未验证。需要 r187 时先升级 vendor 并重跑探针。
4. **无真实 GPU 的 caustics 目检**：headless 只证明编译通过；手机/桌面观感需在目标机上截图确认。
5. **未全量测试 56 个 vendor-only 技能**：它们保留文本，不代表已验证；激活前必须按 §7 做版本/安全检查。
6. **`create-game-assets` 的可选脚本未安装/未跑**：只使用其 brief/manifest/QA 规则；不运行 `pip install`。
7. **`docs/workflows/game-replication-playbook.html` 未同步新增技能路由段**（本次只改 md，避免大改生成物）；以 md 为准。

## 14. 相关文件

- `.claude/skills/gamedev-router/SKILL.md`
- `.claude/skills/ACTIVATION-NOTES.md`
- `.claude/skills/NOTICE` / `LICENSE-Apache-2.0`
- `third_party/awesome-gamedev-agent-skills/SOURCE.md`
- `.claude/skills/team-task-routing/SKILL.md`
- `docs/workflows/agent-routing.md`
- `docs/workflows/game-replication-playbook.md`
- `agent-probes/gamedev-skill-router/README.md` / `ROUTING.md`
- `tools/sync_game_task.py`（include `third_party/`）
