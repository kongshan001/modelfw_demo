# game-tech · 方案索引

> 21 条方案：**rendering 14 / gameplay 3 / systems 3 / tools 1**。R14 为 2026-12-01 新增。状态口径见 [`README.md`](README.md) §4；每条的统一结构见 [`templates/tech-extraction.md`](templates/tech-extraction.md)。
>
> 检索方式：先看 §1 总表，再按 §2 领域、§3 引擎、§4 来源任务/线程过滤。代码位置只给**主入口**，完整文件列表在条目内。

## 1. 总表

| ID | 领域 | 方案 | 引擎/版本 | 来源任务 | 主代码/文档 | 状态 | 关键证据 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| [GT-R01](SOLUTIONS/rendering/R01-water-2d-multibody.md) | rendering | 2D 海/河/湖/积水共用 1 个水面 Shader | Godot 4.6 · GL Compatibility | T-20261126-001 / 004 / 005 / 006 | [`water_pipeline.gd`](../godot-water-shader/scripts/water_pipeline.gd) | 已实现；独立 QA 未闭环 | 151 checks；720p 156.1 / 1080p 122.7 FPS |
| [GT-R02](SOLUTIONS/rendering/R02-pool-caustics-voronoi.md) | rendering | Voronoi F1/F2/F3 池底焦散 | Godot 4.6 · GL Compatibility | T-20261127-016 | [`pool_floor.gdshader`](../godot-pool-caustics/shaders/pool_floor.gdshader) | 已验证 | 93 checks；105.9 / 58.2 FPS；143 dc |
| [GT-R03](SOLUTIONS/rendering/R03-stylized-ocean-gerstner-sdf.md) | rendering | 风格化海洋：6 层 Gerstner + 岸距 SDF + 湿沙/泡沫 | Godot 4.6 · GL Compatibility | T-20261126-010 / 021 / 011 / 012 | [`water.gdshader`](../godot-stylized-ocean-v2/shaders/water.gdshader) | 已实现；外放 REJECT | 77.3 / 31.9 FPS；6.2/10；闪点 0 个 >0.8 |
| [GT-R04](SOLUTIONS/rendering/R04-rain-puddles-2d.md) | rendering | 2D 雨丝 / 积水 / 双环涟漪 / 离线倒影 | Godot 4.6 · GL Compatibility | T-20261125-004 | [`rain_field.gd`](../godot-rain-puddles/scripts/rain_field.gd) | 已验证 | 73 checks；217.9 / 153.8 FPS；雨/涟漪各 1 dc |
| [GT-R05](SOLUTIONS/rendering/R05-3d-pixel-render-pipeline.md) | rendering | 3D 低分辨率 RT / 两段式 Viewport / 量化 | Godot 4.6 · GL Compatibility | T-20261126-008 / 018 / 019 / 020 | [`post_pixel.gdshader`](../godot-3d-pixel-water-fish/shaders/post_pixel.gdshader) | 首版已验证；修复链未闭环 | 64.3 / 44.4 FPS；137 / 232 dc |
| [GT-R06](SOLUTIONS/rendering/R06-pixel-ocean-mirror.md) | rendering | 像素海面：Gerstner + 动态镜像相机 + 碎金 | Godot 4.6 · GL Compatibility | T-20261120-002 / 005 | [`ocean.gd`](../godot-pixel-ocean/scripts/ocean.gd) | 已验证 | 111.4 FPS；88 dc；104,604 primitives |
| [GT-R07](SOLUTIONS/rendering/R07-2d-normal-water-reflection.md) | rendering | 2D 法线受光 + 单相机图集倒影 | Godot 4.6 · GL Compatibility | T-20261125-008 | [`lit_sprite.gdshader`](../godot-pixel-normal-water/shaders/lit_sprite.gdshader) | 已验证 | 160 checks；314.9 / 119.0 FPS；17 dc |
| [GT-R08](SOLUTIONS/rendering/R08-2d-sun-shadows-daynight.md) | rendering | 2D 日照 / 影长公式 / 两段树影 / 昼夜窗户 | Godot 4.6 · GL Compatibility | T-20261125-007；T-20261125-010；T-20261127-003（queued） | [`sun_model.gd`](../godot-sakura-sunlight/scripts/sun_model.gd) | 已验证；窗户专项 queued | 136 / 75 checks；159.2 / 195.1 FPS |
| [GT-R09](SOLUTIONS/rendering/R09-sun-moon-union-shadows.md) | rendering | 日月接力 + 顶点坍缩并集影 + R8 高度图遮挡 | Godot 4.6 · GL Compatibility | T-20261126-002 | [`shadow_builder.gd`](../godot-sun-moon-shadows/scripts/shadow_builder.gd) | 已验证 | 280 checks；112.6–183.0 / 62.6–68.5 FPS |
| [GT-R10](SOLUTIONS/rendering/R10-occlusion-4-approaches.md) | rendering | 2D 角色遮挡 4 种处理（剪影/透明/挖洞/镜头） | Godot 4.6 · GL Compatibility | T-20261127-005 | 无（queued，无工程） | 方案（未实现） | 无实现/无性能；只做决策表 |
| [GT-R11](SOLUTIONS/rendering/R11-radar-scan-afterglow.md) | rendering | 雷达扫描 / 角度窗口 / 解析命中 / 指数余辉 | Godot 4.6 · GL Compatibility | T-20261130-003；T-20261127-002（queued） | [`radar_scan.gdshader`](../godot-radar-scan-afterglow/shaders/radar_scan.gdshader) | 已验证；连锁闪电未实现 | 88 checks；151.6 FPS / 6.60 ms / 140 dc |
| [GT-R12](SOLUTIONS/rendering/R12-3d-trail-3to2.md) | rendering | 3D 拖尾 / 3渲2 角色 R1–R5 落层 | 引擎无关（Godot 映射） | T-20261127-013 / 014 / 015 | [`docs/2d-map-3d-trail-3to2-pipeline.md`](../docs/2d-map-3d-trail-3to2-pipeline.md) | 研究/决策；无生产实现 | PoC：跨相机 Δ145px → 10.5px；GIF 96 帧 |
| [GT-R13](SOLUTIONS/rendering/R13-forest-stream-full-render.md) | rendering | 溪流完整渲染对照（Mobile/Vulkan） | Godot 4.6 · Forward Mobile | T-20261130-001 / 004 / 002 | [`main.gd`](../godot-forest-stream-render/scripts/main.gd) | 已实现；外放 REJECT | 54.7 / 32.3 FPS；79 dc；5.6/10 |
| [GT-R14](SOLUTIONS/rendering/R14-glass-smoke-raymarch.md) | rendering | 玻璃烟雾实时 raymarch + 黑镜地板 + 半分辨率泛光 | three.js r180 · WebGL2 | T-20261201-003 | [`shaders.js`](../threejs-top20-lab/demo/src/shaders.js) | 已验证 | 19/19 检查；1280p 59.5–60 FPS；5 dc；0 console |
| [GT-G01](SOLUTIONS/gameplay/G01-swarm-3000-units.md) | gameplay | Swarmforge 3000 单位实例化 / 压测 | Godot 4.6 · GL Compatibility | T-20261126-017 / 025 / 026 / 033 | [`swarm_battle_view.gd`](../godot-swarm-autobattler/scripts/swarm_battle_view.gd) | 2D 已验证；3D WIP | 2932 单位 1080p 94.0 FPS / 125 dc；123 checks |
| [GT-G02](SOLUTIONS/gameplay/G02-legionfall-rts-td-rogue.md) | gameplay | Legionfall：RTS + TD + 肉鸽 | Godot 4.6 · GL Compatibility | T-20261127-017 → 023 | [`legion_game.gd`](../godot-legion-td/scripts/legion_game.gd) | 已实现；外放 REJECT | 36.8/727 → 41.1/292；峰值 22.4/642；6.4/10 |
| [GT-G03](SOLUTIONS/gameplay/G03-cultivation-battle-hub.md) | gameplay | 修仙 auto-battler + 宗门 Hub | Godot 4.6 · GL Compatibility | T-20261128-001 → 005；T-20261129-007 → 011 | [`battle_sim.gd`](../godot-cultivation-autobattler/scripts/battle_sim.gd) | 已实现；QA/AD REJECT；Hub 美术 pass | 111/122 checks；720p 113.5 FPS；Hub 1080 95.3 FPS |
| [GT-S01](SOLUTIONS/systems/S01-tripo-blender-asset-pipeline.md) | systems | Tripo → Blender → GLB 资产管线 | Tripo CLI 0.11.2 / Blender 3.4.1 | T-20261121-045；T-20261129-005 | [`tripo-high-quality-workflow.md`](../docs/tripo-high-quality-workflow.md) | 已验证；资产库 13 项 | 185 credits；13 assets / 39.0 MiB；sha256 全通过 |
| [GT-S02](SOLUTIONS/systems/S02-animation-retarget-mocap.md) | systems | Action Forge + MediaPipe 动捕 / 重定向 | Action Forge Beta；MediaPipe 0.10.9；Blender 3.4.1 | T-20261126-009 / 013 / 023；T-20261127-004 / 012 | [`glb_yaw_fix.py`](../action-forge-test/scripts/glb_yaw_fix.py) | 已验证；原型级质量 | 85/89 clips；148/148 帧；关键帧 -91.19% |
| [GT-S03](SOLUTIONS/systems/S03-foliage-procedural.md) | systems | Foliage Forge 程序化植被 / LOD / GLB | three.js r180；Blender 4.2 | T-20261129-001 | [`generator.js`](../foliage-forge/src/generator.js) | 已验证 | 45/45 检查；58–60 / 116 FPS；LOD 6432→2308 tris |
| [GT-T01](SOLUTIONS/tools/T01-skill-routing-task-delivery.md) | tools | 技能路由 + 任务调度 + 资产库 + README 媒体 + QA 门禁 | Godot/three.js/通用 | T-20261129-004 / 005 / 006；infra 线程 | [`task_dispatcher.py`](../tools/task_dispatcher.py) | 流程 | 151 任务快照；回退率 9.9%；7 组续跑成功 |

> 注：FPS/dc 来自不同项目/设备/负载，**不可直接横比**；每个条目内写明了采样口径。GT-G03 的 Hub 数字来自当前**未跟踪**工作区（T-20261129-009 queued），以 T-009 提交为准。GT-R10 与 GT-R11 的连锁闪电部分**没有实现/性能数据**。

## 2. 按领域

| 领域 | 条目 | 说明 |
| --- | --- | --- |
| 2D 水体 | R01, R04, R06, R07, R13 | 单 shader 多水体、雨/积水、像素海、法线受光、溪流 |
| 3D 水体 / 焦散 | R02, R03, R05, R13 | Voronoi 焦散、Gerstner 海洋、3D 像素水景、溪流 |
| 光照 / 影子 | R08, R09 | 2D 日照/影长；日月接力/并集影/高度图遮挡 |
| 遮挡 / 拖尾 | R10, R12 | 4 种角色遮挡（未实现）；3渲2 拖尾 R1–R5 |
| VFX / 扫描 | R02, R11 | 池底光斑；雷达扫描/余辉；连锁闪电可复用角度扫描（未实现） |
| 体积玻璃 / 烟雾 | R14 | 2D FBM 三投影烟 + SDF 玻璃 + 镜面地板 + 半分辨率泛光 |
| 大规模实体 | G01, G02 | MultiMesh/扁平数组；RTS+TD 的 Node/dc 结构问题 |
| 玩法/场景 | G02, G03 | RTS+TD+rogue；auto-battler + 宗门 Hub |
| 资产/动画 | S01, S02, S03 | Tripo/Blender；Action Forge/MediaPipe；程序化植被 |
| 流程/交付 | T01 | 技能路由、任务调度、共享资产、README 媒体、QA 门禁 |

## 3. 按引擎 / 工具链

| 引擎/工具 | 条目 | 版本提醒 |
| --- | --- | --- |
| Godot 4.6 · GL Compatibility | R01–R12, G01–G03 | `Trail3D` 4.8+ 才有；GL SubViewport 下 `hint_depth_texture` 可能恒 0；`:=` 对 Variant 容器会 Parse Error |
| Godot 4.6 · Forward Mobile (Vulkan) | R13 | 本机 GL 直射光/阴影异常，Mobile 才拿到真实方向光；换环境需复测 |
| three.js r180（本地 vendor） | S03, R14 | 上游基线 r187；`DRACO_GLTF_CONFIG` r185+，r180 不可用；R14 用 WebGL2 GLSL，不是 WebGPU |
| Blender 3.4.1 / 4.2 | S01, S02, S03 | 3.4.1 用于 Intel Mac 渲染/导出；4.2 EEVEE Next 在 Intel HD 6000 会崩 |
| Tripo CLI / H3.1 / P2 | S01 | 生成结果需重拓扑/UV/绑骨才能进游戏；key 只走 env |
| Action Forge Beta / MediaPipe | S02 | Action Forge 闭源 Beta；MediaPipe Apache-2.0；Mixamo 样例不可再分发 |
| 引擎无关 / 流程 | R12, T01 | R12 是调研与决策树，不绑定引擎；T01 是任务/交付流程 |

## 4. 按来源任务 / 线程

| 线程 | 条目 | 状态提醒 |
| --- | --- | --- |
| T-20261120-002/005 像素海 | R06 | done |
| T-20261121-045 Tripo | S01 | 私有测试的参考图未入库；只用原创/许可资产 |
| T-20261125-004 雨天积水 | R04 | done |
| T-20261125-007 樱花日照 | R08 | done |
| T-20261125-008 法线受光/倒影 | R07 | done |
| T-20261125-010 HD-2D 光照 | R08 | done |
| T-20261126-001→007 2D 水面 | R01 | T-006 failed；T-007 queued，QA 未闭环 |
| T-20261126-002 日月影 | R09 | done |
| T-20261126-008→020 3D 像素水景 | R05 | T-018 failed；T-019/020 queued |
| T-20261126-009/013/023 Action Forge | S02 | done |
| T-20261126-010/021/011/012 海洋 | R03 | QA/AD REJECT（6.2/10） |
| T-20261126-017/025/026/033 Swarmforge | G01 | 2D done；3D T-033 failed/WIP |
| T-20261127-001/002/003/005 雨镇/闪电/窗户/遮挡 | R08, R10, R11 | 父任务 failed；子任务 queued |
| T-20261127-004/012 动捕 | S02 | done |
| T-20261127-013/014/015 3渲2 拖尾 | R12 | 研究 done；无生产实现 |
| T-20261127-016 池底光斑 | R02 | done |
| T-20261127-017→023 Legionfall | G02 | QA/AD REJECT（6.4/10） |
| T-20261128-001→005 修仙 auto-battler | G03 | QA/AD REJECT（6.8/10） |
| T-20261129-001 Foliage Forge | S03 | done |
| T-20261129-004/005/006 工作流/资产/技能路由 | T01 | done |
| T-20261129-007→011 宗门 Hub | G03 | 美术 pass done；玩法/QA/复评按计划 |
| T-20261130-001/004/002 溪流渲染 | R13 | T-001 failed → T-004 续跑；AD 5.6/10 REJECT |
| T-20261130-003 雷达 | R11 | done |
| T-20261201-003 Top20 玻璃烟雾 | R14 | done；19/19；Intel HD 6000 59.5–60 FPS |

## 5. 未实现 / 排除项（不要把方案当已验收）

| 项 | 原因 | 处理 |
| --- | --- | --- |
| 2D 遮挡 4 种（T-20261127-005） | queued；仓库无 `godot-occlusion-lab/` | R10 只给决策表与实现路径，无性能/验收 |
| 连锁闪电（T-20261127-002） | queued；仓库无 `godot-chain-lightning-vfx/`；`game-assets/materials/INDEX.md` 也标“空” | R11 只写角度窗口/解析命中的可复用关系 |
| 昼夜窗户专项（T-20261127-003） | queued；父任务 T-20261127-001 failed/WIP | R08 用已经实现的 `godot-hd2d` 窗户光作为参考，不冒充雨镇 follow-up |
| 雨镇相机限定雨（T-20261127-001） | failed（API timeout），有 WIP 工程；92.3/82.4 FPS | 未抽为方案；等父任务 retry 后再评估 |
| Mixamo 样例 | 许可限制，不可作为独立资产再分发 | S02 只写技术验证；不复制资产 |
| Foliage 参考实现 `koerye/foliage-mass-prototype` | Non-Commercial Software License | S03 只做净室功能研究；不下载/改写/再分发 |
| Pose_AI 插件本体 / ExMR/GVHMR/SMPL-X/MANO | 许可未公开/非商用/模型受限 | S02 只用 MediaPipe fast-mode 复现；标注不是插件本体 |
| 第三方 IP 派生测试 | 只在 `/tmp`，从未入库 | 不入 `game-tech`，不引用素材 |

## 6. 模板

| 模板 | 用途 |
| --- | --- |
| [`templates/tech-extraction.md`](templates/tech-extraction.md) | 任务完成后抽取/更新一条方案 |
| [`templates/perf-budget.md`](templates/perf-budget.md) | 性能预算与采样口径 |
| [`templates/art-brief.md`](templates/art-brief.md) | 美术 brief（P0–P2 + 参数 + fail-closed） |
| [`templates/qa-gate.md`](templates/qa-gate.md) | QA + 独立美术复评门禁 |
| [`templates/task-prompt-addendum.md`](templates/task-prompt-addendum.md) | 新复刻任务 prompt 追加段（`tech_refs`/复用/抽取） |
