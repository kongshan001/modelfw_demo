# 任务规划 · 3D 资产

## 进行中

## T-20261216-002 · 复刻「GPT6.3 Astra 建模复刻《流浪地球3》」（B 站 BV1HRC9z7ERo）Blender 3D 场景
- 来源: 飞书消息（2026-12-16，https://b23.tv/NmiV6Ln → https://www.bilibili.com/video/BV1HRC9z7ERo，180s，UP CG快报；简介：UP 把《流浪地球3》预告片剪一段作参考，让 ChatGPT（GPT6.3）生成了一段 Blender 建模复刻版；含开头+渲染约 4 小时，消耗 Pro 100X 13% 周额度；预告片版权归原作者，学习目的非商用）
- 类型: 3d-asset（Blender 程序化建模 / 场景复刻 / 渲染）
- 目标: 拆解视频里被复刻的《流浪地球3》预告片镜头与 Blender 复刻版（资产/场景/构图/灯光/相机/镜头运动/时长），用 Blender 3.4.1 程序化复刻该镜头的 3D 场景与动画：可辨识的原创重建模型 + 材质/灯光/渲染，尽量还原镜头观感
- 交付: `blender-wandering-earth3/`（.blend / 构建脚本 / 程序化材质 / 渲染帧 / MP4/GIF / 对比图 / 断言）；README 效果展示（截图 + GIF/MP4）；TECH/迭代/CREDITS/复刻来源与效果对照；自动断言 + 渲染耗时；媒体
- 约束: 参考预告片帧只存本地不入库；不复制/下载原片素材/模型；模型/场景全部自建原创；学习非商用，CREDITS 写清来源与版权边界；Blender 3.4.1（本机 Intel；4.2 会崩）；不改其他项目；不引入付费素材
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261216-002/result.md
- 验证: 参考拆解（scene cut 7.10/64.70/122.10 s；原片 S1–S3 开场 0–11.9 s → 主镜头 12.0 s 两段式）；62 objects / 155,023 tris / 33 materials / 0 images；`WE3_REPLICA_OK checks=22 failures=0` + `WE3_VALIDATE_OK checks=102 failures=0`（GLB 复导入 17 mesh / 143,721 tris）；静帧 3.28–4.62 s/张（首帧 15.99 s）、动画 144 帧 342.6 s（均 2.38 s/帧）；MP4 5.60 MB / 12.0 s、GIF 6.51 MB（480px/10fps/96c）
- 关键结论: 纯 `bpy` 程序化（无贴图/无第三方资产，唯一内置 Bfont 生 `03` 字）；EEVEE Legacy 无距离雾 → 用 `CameraData.View Z Depth` 在材质里混雾色（Mist pass 会被 BLEND 透明物体破坏）；雾片须抬高 ≥13 m 且径向渐变 0.22→0.88 才可见；时间线标记绑相机会覆盖 `scene.camera`（额外机位渲染需临时解绑）；环外壁做竖直带肋 + 齿冠齿肋高出环沿 + 内 6 排/外 4 排灯点（2080 quad）；Shot A 环外看壁 + f84 硬切 Shot B 环内（相机不低空越齿肋）；Depth fog、曝光斜坡 0→−0.60 EV 对齐原片压暗；未做 S4–S6 下坠动画与 S7–S10（地球/青球/标题）；独立 QA/美术复评待另派

## T-20261215-002 · Blender 原创「和风妹妹系」二次元少女建模（参考妹妹系气质，原创不复制 IP）
- 来源: 飞书消息（2026-12-15，“再弄一个新的一个任务，帮我用 Blender 去建模，然后你的建什么模型？可以考虑一下，参考一下那个鬼灭之刃的那个男主角的那个妹妹”）
- 类型: 3d-asset（Blender 角色建模 / 二次元 toon / 绑定 / 渲染）
- 目标: 用 Blender 3.4.1 从零建一个原创「和风妹妹系」二次元少女角色（原创名）：参考“男主角妹妹”的妹妹系气质/娇小身形/和风服饰方向，**不复制灶门祢豆子专有造型**（竹筒、标志耳饰、市松羽织等）；完整全身模型 + UV/贴图 + toon 材质/描边 + 16–24 骨骨架 + 可选眨眼 morph/idle；GLB 导出 + turnaround/脸部/线框渲染 + turntable GIF
- 交付: `blender-anime-sister/`（.blend / GLB / 贴图 / 渲染 / turntable GIF / 构建与断言脚本）；README（效果展示 + 规格表 + 复跑）、docs/TECH.md、CREDITS.md、docs/复刻来源与效果对照.md；自动断言 `SISTER_BUILD_OK`；媒体
- 约束: 纯原创资产与设计，不下载/使用任何第三方 IP 图片或素材，不把「鬼灭之刃」「祢豆子」用作产品名；Blender 3.4.1（本机 Intel；4.2 EEVEE 会崩）；不改其他项目；不引入付费素材
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261215-002/result.md
- 验证: 原创角色「小铃 / Xiaoling」5.4 头身（发顶 1.37 m，含呆毛 1.43 m）；107,752 tris 角色 + 106,056 描边壳（95.84% quads，0 退化面）；22 骨、权重 100% 覆盖（≤2 影响）；GLB 5 张嵌入贴图 + `Idle` 2.000 s 动画（66 通道，复导入骨位移 0.0369 m）；`SISTER_BUILD_OK` + `SISTER_VALIDATE_OK checks=41 failures=0`（Blender 3.4.1 复导入 + GLB JSON 契约）；渲染首帧 95.6 s（含 shader 编译）其余 6–12 s，turntable 24 帧 45.8 s；GIF 1.33 MB / MP4 2.0 s；全原创无 IP 专有元素、无第三方素材入库
- 关键结论: 面部 decal 改用 ray_cast 贴真实头部表面（修掉青禾侧视悬浮）；自写 panel/pleated_skirt/cloth_bag/star_leaf 四边面生成器（向下推进的环面序需 (a_i,b_i,b_j,a_j)）；球面头发 UV 需交换 u/v 才竖向；刘海须贴额前不能贴发帽；袖口用短管衬里替代 torus；导出仍用 `export_nla_strips=False` + `frame_start=0`；线框用 Wireframe 修改器（不用 Freestyle）；Emission toon 材质导出 GLB 须换 Principled 变体。复用青禾探针骨架 + 截图/导出工具链（tech_refs GT-S01/GT-T01），新做全部设计/几何/贴图/动画/文档

## T-20261213-001 · Blender FX 模型 → Godot 高质量特效管线测试（鲤鱼/飘带/拖尾）
- 来源: 飞书消息（2026-12-13，用户要求测试用 Blender 制作特效模型，在 Godot 生成高质量特效；例子自选：鲤鱼、飘带、拖尾等）
- 类型: 3d-asset / VFX 管线测试
- 目标: 用 Blender 3.4.1 做原创 FX 网格（鲤鱼、飘带/拖尾、刀光/法阵）→ GLB → Godot 4.6 GL Compatibility 特效场景：UV 滚动/渐变/溶解/叠加/粒子/骨骼或顶点动画；对比 Blender 网格 vs 纯程序化；参数 UI；性能
- 交付: `godot-blender-fx-lab/` 可运行 demo；`docs/Blender-Godot-FX-pipeline.md`（导出设置/坑/参数/对比）；README/TECH/迭代/CREDITS；截图 ≥6 + GIF/MP4；smoke + 30fps+
- 约束: 原创资产；不复制；Blender 3.4.1（Intel）；Godot 4.6 GL；1280×720；Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261213-001/result.md
- 验证: GLB 断言 61/61；smoke 35/35（`FX_LAB_SMOKE_OK`）；headless/GPU 600 帧 0 ERROR；1280×720 真实 GPU Blender 68.2 FPS / P95 18.74ms、程序化 105.3 FPS / P95 12.78ms、DC 136；`FX_LAB_VERIFY_OK`
- 关键结论: Blender 负责形状/UV/顶点色/骨骼动画，Godot 用 unshaded/加色 shader + 粒子完成特效；GL Compatibility 灯光节点无效，全部用 additive/Sprite fallback；动画名统一为 `Animation` 且需手动 `LOOP_LINEAR`；程序化鱼 MultiMesh 3 dc vs Blender 鱼 12 dc，A/B 同轨道/冻结时钟对照
- 技术复用: GT-S01（GLB 导出契约）、GT-R11（UV/极坐标/拖尾/衰减组织）、GT-R12（3D 拖尾分层）；`blender-godot-pipeline-test`（apply/Y-up/导入断言/GL 灯光）、`blender-hb7`（3.4.1）；真新做全部网格/动画/shader/场景/工具；新坑见项目 TECH §8，导出/导入契约见 `docs/Blender-Godot-FX-pipeline.md` §7（建议后续抽到 game-tech）

## T-20261210-001 · 拆解并验证 Blender→Godot 零成本 3D 资产管线（今日头条文章）
- 来源: 飞书消息（2026-12-10，https://m.toutiao.com/is/aDjoaiPJxIw/ → 文章 7684841589188903464，作者 伯衡君）
- 类型: 3d-asset（管线拆解 / 小样验证）
- 目标: 提取文章 Blender→Godot 资产工作流（建模/材质/GLB 导出/导入/缩放/碰撞/LOD/优化/许可），对照 GT-S01/Tripo→Blender→GLB、BlenderMCP/game-assets；用 Blender 3.4.1 + Godot 4.6 做原创低模道具 round-trip 并截图验证；给可落地建议
- 交付: `docs/asset-pipeline/blender-godot-zero-cost.md` + `blender-godot-pipeline-test/` 小样资产/Godot 场景 + 截图 + 清单；媒体
- 约束: 零成本/开源；不复制文章/他人资产；原创小样；记录许可/版本；Blender 3.4.1（Intel），Godot 4.6 GL；不改其他项目
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261210-001/result.md
- 验证: headless 23/23 + 场景 11/11；AABB 0.36×1.052×0.36 m、原点 min.y=0；未 apply 变换对照 Δ中心 0.620 m；trimesh 射线命中 y=1.052；本机 GL 灯光失效复现（MD5 相同），灯光/阴影用 Forward Mobile 验证
- 关键结论: 文章工作流可用但缺 apply transforms/单位/原点/Y-up/导入参数/碰撞/LOD 验收；Godot 4.6 默认 `generate_lods=true`、内嵌贴图抽取（`embedded_image_handling=1`）、碰撞需 `generate/physics`；调色板贴图有 sRGB 二次转换与 mipmap 串色两坑
- 技术复用: GT-S01（GLB/Blender 3.4.1）、GT-S02（朝向）、GT-S03（LOD）、GT-R13（GL/Mobile 灯光限制）、blender-hb7（3.4.1 渲染）；未新增 game-tech 条目（commit_paths 未含，建议 follow-up 沉淀 GT-S04）

## T-20261130-012 · Mesh2Motion 对接验证（鬼灭私有模型 + CC0 fallback）
- 来源: 飞书消息（B 站《Mesh2Motion免费开源Mixamo替代品大更新：道具、权重绘制与动画混剪》，https://b23.tv/T7Yl52r，2026-11-30，824s，UP 极客异想家；用户要求用上次生成的鬼灭模型对接验证）
- 类型: 3d-asset（动画工具实测 / 绑定 / 权重 / 道具 / 混剪）
- 目标: 本地自托管 Mesh2Motion（MIT/CC0），验证 GLB 导入、骨架/权重绘制、道具挂载、动画混剪、GLB 导出、Blender/Godot 播放；鬼灭模型仅本地私有；模型缺失时用 KayKit CC0 验证并给私有阻塞
- 交付: `mesh2motion-test/`（setup/报告/CC0 导出/Godot 预览/截图/GIF/MP4；不含 app 代码/鬼灭资产）；媒体
- 约束: 鬼灭模型不提交/不上传第三方/不再分发；只用 /tmp/本地；公开 media 只用 CC0/原创；MIT/CC0 署名；不登录/绕过
- 指派: game-engineer worker（dispatcher）
- 状态: queued

## T-20261129-005 · 建立 game-assets 共享美术资产库
- 来源: 飞书消息（2026-11-29，“通用美术资产放到跟游戏项目平级的目录，例如 game-assets 管理”）
- 类型: 3d-asset（共享资产库 / 许可与复用）
- 目标: 新建顶层 `game-assets/`，整理可复用原创/CC0 资产（Tripo 车/卡丁车/风车、KayKit 角色、原创角色、Foliage Forge 植物/石头等）；MANIFEST + 许可 + used_by；不破坏现有 demo
- 交付: `game-assets/README.md`、`MANIFEST.json`、`CREDITS.md`、首批 canonical 资产、`tools/import_asset.py`；更新 sync include 与工作流；提交并同步 game_task
- 约束: **复制不移动**；不包含第三方 IP/私有/无许可；保留来源/许可；不改游戏运行时引用；去重但保留项目内副本；资产需确实可复用
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261129-005/result.md

## T-20261129-001 · 原创“一键风格化植物”生成器（净室复刻）
- 来源: 飞书消息（B 站《一键生成风格化植物——Ai游戏的好伙伴V2.0》，https://b23.tv/QRF0D5e，2026-11-29，274s，UP 地编A_YYe阿业；参考 repo `koerye/foliage-mass-prototype`，**非商业许可**）
- 类型: 3d-asset（程序化植被生成 / 工具）
- 目标: 净室复刻抽象体验：一键生成/参数/预设/随机/实时 3D 预览/GLB 导出/LOD；树/竹/灌木/草/花/岩石至少 4 类；**不复制参考代码/资产/预设**
- 交付: `foliage-forge/` 单页 Web（Three.js 本地依赖，无外部 CDN）+ GLB + Godot 导入预览 + 截图/GIF/MP4 + README/TECH/CREDITS
- 约束: 原创代码/资产；参考仅抽象功能；非商业工具不可复用；three.js MIT 署名；Godot 4.6 GL Compatibility；30fps
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261129-001/result.md

## T-20261127-012 · 修动捕走路穿模（T-004 follow-up）
- 线程: T-20261127-004（Blender 动捕实测）
- 父任务: T-20261127-004（done）
- 类型: 3d-asset（动画修复 / IK / 碰撞）
- 目标: 修 MediaPipe→KayKit Rogue 走路预览的穿模：护腕/拳头/前臂穿躯干/腰带/披风、披风/武器穿插、脚底穿地/滑步；碰撞感知 IK/偏移 + 量化验证
- 交付: 更新 `blender-mocap-plugin-test/`；修复 GLB/FBX、Godot 预览、前后截图/GIF/MP4、docs；媒体
- 约束: 保留原动捕风格/输入；原创/CC0 资产；Godot 4.6；真实可复现；穿模帧有量化数据
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-012/result.md
  - 关键数字: 可见手区（hand.* + 腕 0.16 m 内 lowerarm.*）最大穿模 **L 253.3 mm (f111) / R 291.7 mm (f131) → L 11.8 / R 11.8 mm**；>4 mm 帧 L 36/R 34，每帧最多 6 顶点；骨净距最小 **-146.7 → +123.3 mm**；角色自带 Walking_A 参考 30 mm。脚 evaluated **mesh** 最低 **-174.36/-159.43 mm，148/145 帧 <0 → +1.0/+1.0 mm，0 帧 <0**；接触 **L64/R96、最长 17/29**；支撑滑 **0.2315 → 0.1696 m**（HUD 0.213；未脚锁）；髋 5.01→**6.35 cm**；root XZ 1.7 mm 不变；披风重绑帧 1 误差 0.000 mm；clean GLB **321 KB / 7 mesh / 41 骨 / 4.9333 s / 24 轨**，FBX 798 KB；Godot `MOCAP_SMOKE_OK`。
  - 方法: `scripts/fix_clipping.py` 2-bone arm IK + |wrist.x|≥0.55 corridor（保留源 y/z 摆动/肘极向）；foot/toes pitch cap 20° + hips 残留 lift（max 65.5 mm，mean 23.8 mm）；cape 由 bone-parent/object action 改为 chest 蒙皮（规避 glTF `matrix_parent_inverse` 90°/1.388 m 再导出坑）；5 件 handslot 武器从 locomotion clean 版移除（raw 保留 12 mesh）；`scripts/diagnose_clipping.py` 3-ray 多数内外测试 + 148 帧 + 8 帧表 + 体积代理/骨净距。
  - 交付: `exports/Rogue_MediaPipe_walk_fixed.glb/.fbx`、`godot/assets/`、`godot/scripts/preview.gd`（默认 fixed、`--flat`、`--phase` 修复）、`godot/tools/smoke.gd`（fixed=7 mesh）、`scripts/fix_clipping.py/.sh`、`scripts/diagnose_clipping.py`、`docs/blender-mocap-plugin-test.md §11`、`docs/迭代记录.md §T-012`、`docs/OPERATIONS.md`、`README.md`、`godot/README.md`、`screenshots/clip_*`、`recordings/clip_before_after_phases.mp4/.gif`。
  - 限制: 残余 11.8 mm；手臂比 raw 更外张；支撑滑 0.1696 m（HUD 0.213）未脚锁；脚 roll 被 20° cap 压平、hips lift 最高 65.5 mm、接触下压最多 26.1 mm、髋 6.35 cm；披风独立摆动丢失；无手指骨；武器在 clean 版不可见；HUD 骨 head +9.3 cm 与 mesh +0.1 cm 口径差异已注明。

## T-20261127-004 · 实测自制 Blender 动捕插件（视频→动作）
- 来源: 飞书消息（B 站《自制Blender动捕插件，免费分享》，https://b23.tv/JBFZB7h，2026-11-27，583s，UP 黑黑猴blender；简介：AI 整合开源动作识别模型，图片/视频生成动作，最快 1 秒识别，手脚预设/重定向/关键帧精简；模型自行下载，许可自理）
- 类型: 3d-asset（Blender 插件 / 视频动捕实测）
- 目标: 找到并安装插件，跑通“短视频/图片 → 动捕 → 重定向到原创/CC0 角色 → GLB/FBX → Godot 预览”，评估速度/质量/脚滑/抖动/许可/Blender 版本限制
- 交付: `blender-mocap-plugin-test/`（安装/测试脚本、导出动画、截图/录屏、Godot 预览、docs）；媒体
- 约束: 只测试，不提交插件/模型权重/源视频（许可/体积）；原创/CC0 角色；第三方 addon 先审代码；不登录/不绕过；真实可复现
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261127-004/result.md
- 后续: T-20261127-012 修走路穿模（手臂/护腕穿躯干、披风/武器、脚底）
  - 插件摸底: 视频中插件为 **Pose_AI**（Blender 3.3.2，中文；安装目录 `Blender_Addons/Pose_AI`）；**无公开下载**（简介/评论区无链接，私信/群分发；评论反馈未发），不登录/不绕过。准确模式包 `RGBMocap_CN`（上游 toyxyz_RGBMocap，MIT 代码 + ExMR/SAM2/SMPL-X/MANO，11G 显存，模型需注册，SMPL-X/MANO 不可再分发）；macOS 仅 Apple Silicon，Intel Mac 被 installer 明确拒绝 → 本机无法跑插件本体，出具可复现阻塞证据。
  - 替代验证（同款 fast-mode）: MediaPipe PoseLandmarker Heavy + HandLandmarker（与 Pose_AI 快速模式同模型）处理上游示例 148 帧/4.93s；**148/148 检测**，CPU 0.104 s/帧（p95 0.121），单图 0.166 s（init 0.83 s），手 0.079 s（10/15 帧双手）；18 骨 Mixamo 源骨架 → animation-retarget-kit → KayKit Rogue（41 骨/12 mesh/26 轨，4.9333 s，root XZ 1.7 mm，脚底 -0.84 cm，支撑滑 0.17–0.24 m（不同采样），髋起伏 4.8–5.0 cm，骨长偏差 ~1e-7）；关键帧精简 60,680→5,346（**-91.19%**，最大通道误差 0.002；导出 GLB 644→413 KB，Godot 轨 26→24）；Godot 4.6 headless 600 帧 0 SCRIPT ERROR，`MOCAP_SMOKE_OK`；Godot Movie Maker 1280×720 10 s 预览/5 s 骨骼预览/GIF/截图。
  - 结论: fast mode 可做原型/previs，不能当生产级；准确模式未测（插件不可得 + 平台/许可阻塞）；商业使用看模型许可（ExMR/GVHMR 非商用、SMPL-X/MANO 受限；MediaPipe Apache-2.0）。
  - 交付: `exports/Rogue_MediaPipe_walk_raw.glb`、`..._simplified.glb`、`...fbx`（Godot 导入 4.9000 s/24 轨）、`source/source_full.glb` + `map_mediapipe_rogue.json`、`godot/`（preview + smoke）、`scripts/`（setup/run/validate）、`docs/blender-mocap-plugin-test.md`、`docs/PLUGIN_AVAILABILITY.md`、`docs/迭代记录.md`、`CREDITS.md`、`recordings/`（10 s MP4/GIF/骨骼 MP4/骨架 GIF）、`screenshots/`（HUD/3/4/侧/正/相位/骨骼/骨架）。

## T-20261126-023 · 修走路朝向 + 追加原创偶像鸡舞（T-013 follow-up）
- 线程: T-20261126-009（Action Forge）
- 父任务: T-20261126-013（深度复测）
- 类型: 3d-asset（动画修复 / 创作）
- 目标: 修 `action-forge-test/` 走路动作与移动方向不一致；追加 6–8s 原创“偶像鸡舞”（偶像舞台/小鸡梗的通用氛围，有 IP 边界），Godot 预览可切换播放
- 交付: 更新 `action-forge-test/`（GLB、预览、录屏、截图、docs）；走路前后对比 + 舞蹈视频/GIF；媒体
- 约束: 原创舞蹈/动作；不使用任何艺人姓名/肖像/原曲/歌词/原编舞；只用 CC0/仓库资产；Godot 4.6；真实可复现
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-023/result.md
  - 关键数字: 模型 rest forward **+Z**；Quat Walk hips yaw **0.1°**、root 旋转 identity、root-motion **+Z 0.3371 m**；Michelle raw hips yaw **178°**（身体/靴 −Z）→ `glb_yaw_fix.py` 烘焙 **hips +180°** 输出 `Rogue_MichelleWalk_AF_inplace_yawfix.glb`；8 方向 smoke：FIXED body **1.2–6.4°**/boot 0.5–9.5°，RAW **173.3–179.2°/172.4–178.6°**，QUAT 0.1–2.0°/0.0–0.1°，位移点积 1.000；原创偶像鸡舞 **8.000 s / 30 fps**、4 小节、41 骨/12 mesh、Godot 27 轨、循环 seam **0.0010 rad**（最终；早期采样 0.0164）、scale dev 0、Blender 骨长偏差 **1e-06**；1280×720 真实 GPU **78.3 FPS**（min 77/max 80，Intel HD 6000）；walk/dance 各 600 帧 headless **0 ERROR**；`SMOKE_WALKMOVE_OK`。
  - 交付: `action-forge-test/exports/Rogue_MichelleWalk_AF_inplace_yawfix.glb`、`Rogue_IdolChickenDance_original.glb`、`source/*.blend`、`godot/walkmove.tscn` + `scripts/walkmove.gd`、诊断/smoke 工具、`scripts/glb_yaw_fix.py`、`scripts/blender_idol_dance.py`、`docs/WALK_FORWARD_CALIBRATION.md`、T-023 报告/README/CREDITS、`recordings/t023_walk_direction.mp4`（12 s）+ `t023_idol_dance.mp4`（10 s）+ GIF、`screenshots/t023_*`（1280/1920/contact）。
  - 结论: 走路方向错在 **Michelle clip 的 180° hips yaw**，不是模型/预览移动代码/导出根旋转；修正层为 hips，8 向验证通过。舞蹈为原创偶像鸡舞（展翅/摆胯/抖肩/按胸比心/360° 转圈/膝盖弹跳），不使用任何艺人姓名/肖像/原曲/歌词/原编舞、无音乐；舞蹈 GLB/Blend/脚本可复现。

## T-20261126-013 · Action Forge 深度复测：250+ 动画/分层/姿势/导出（T-009 follow-up）
- 来源: 飞书消息（B 站《终于有一款真正好用的免费3D动画工具了！》，https://b23.tv/X1qGE6U，2026-11-26，24:16，UP 海盗CG；ActionForge 250+ 动画、layering/posing/retargeting/export）
- 线程: T-20261126-009（Action Forge 实测）
- 父任务: T-20261126-009
- 类型: 3d-asset（动画工具深度实测）
- 目标: 在 T-009 基础上验证 250+ 动画库、分层/姿势、重定向与导出 Blender/Godot 的实际可用性；做一条分层合成（如走路 + 上半身姿势）的演示动画，给出是否替代 Mixamo 的结论
- 交付: 更新 `action-forge-test/`（导出 GLB、Godot 预览、Action Forge 录屏、截图、docs 追加）；媒体
- 约束: 只用 CC0/仓库样例；不登录/不绕过付费；真实可复现；不复制视频/软件素材
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-013/result.md
  - 关键数字: 库 UI 85 / manifest 89（250+ 不成立）；分层 upper-body mask 上半身差 0.40–1.26 rad、腿 ≤0.0008 rad；base Walk→Rogue root 0.3371 m（标称 1.30 m 的 26%）、脚底 +3.03 cm、支撑滑 0.417 m；Michelle 目标识别 Mixamo、52/62 骨映射全对，但 raw 导出 AABB 2.692 m（源 1.664 m 的 1.618×），0.618× 修正后 in-place 脚底 +1.1 cm/支撑滑 0.663 m，rootmotion 异常；GLB 41 骨/21 轨，FBX Godot 28 轨、Unity 2022.3.49f1 导入 1.3333 s/30 fps/Generic；Blender 骨长偏差 1e-06；`SMOKE_LAYERED_OK`、`BASE_SMOKE_OK`、600 帧 headless 0 ERROR。
  - 结论: 分层/导出可用但 composite root-motion 不烘焙；自动 17 骨映射仍限制 Rogue 步态；Michelle 有 1.618× 尺度 bug/rootmotion 异常；FBX 进 Blender/Godot/Unity、GLB 进 Blender/Godot 均已验证（Unity 仅 FBX 结构导入，未配 Humanoid）。
- 后续: T-20261126-023 走路朝向修复 + 原创偶像鸡舞（依赖 T-013 完成）

## T-20261126-009 · 实测 Action Forge（Mixamo 免费替代）动画效果
- 来源: 飞书消息（B 站《这款免费软件，可能要让Mixamo失业了》，https://b23.tv/6hQ7yHY，2026-11-26，16:29，UP 海盗CG；介绍 Action Forge https://actionforge.app/）
- 类型: 3d-asset（动画工具实测 / 重定向）
- 目标: 实测 Action Forge 的动画编辑/重定向效果：本地 CC0 角色 + 现有 Mixamo 样例动画，走通导入→调整→导出 GLB→Godot 预览；与 Mixamo 做同条件对比，给出可用性/质量/限制结论
- 交付: `action-forge-test/`（脚本、导出 GLB、Action Forge 录屏、Godot 预览工程、截图/GIF/MP4）+ 项目 docs（结论先行、步骤、参数、许可/账号限制、对比表）；媒体
- 约束: 只用原创/CC0 资产（KayKit/Mixamo 样例）；不把敏感/私有数据上传；遵守 Action Forge 条款，不绕过登录/付费；若需登录则记录阻塞并给可验证的替代；Godot 4.6 GL Compatibility，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261126-009/result.md
  - 关键数字: Rogue 41 骨/12 mesh/5901 verts；动画 `Michelle Walk_fit` 1.0333s；in-place root XZ 0 / root-motion 0.0197m；Blender 骨长偏差 1e-06；Godot 720p 平均 52.4 FPS（Intel HD 6000）；headless 600 帧 0 ERROR；smoke `SMOKE_OK`
  - 结论: 可完成重定向/编辑/GLB 导出，免登录免上传；自动映射 KayKit Rogue 仅 17 骨且行走屈膝/前倾，需手工修正；Speed 1.5× 不烘焙；仅动画 GLB 的 Godot 骨名坑；不替代 Mixamo 的自动绑定/库质量
  - 媒体: `recordings/af_operation.mp4`（14s）、`recordings/godot_preview.mp4`（12s）、`screenshots/godot_clean_pair.png`、`godot_clean_bones.png`、`rogue_retarget_ui.png`
- 后续: T-20261126-013 深度复测 250+ 动画/分层/姿势/导出（依赖 T-009 完成）

## T-20261125-011 · 原创角色眨眼动画能力测试（Blender 形态键）
- 来源: 飞书消息（2026-11-25，“一般模型做眨眼动画需要注意什么”→“可以试试”）
- 类型: 3d-asset（面部动画 / 形态键）
- 目标: 在原创 qinghe/taoyao 模型上实际做眨眼：眼睑形态键、随机节奏/双眨/左右错帧、GLB morph 导出、渲染验收；验证我们是否具备该能力
- 交付: Blender 脚本 + 更新模型/GLB；face close-up GIF/MP4 + 关键帧；docs/BLINK.md（眼睑路径/节奏/坑/导出）；README；媒体
- 约束: 仅用原创模型，不复制 IP/参考素材；Blender 3.4.1；眼睑不得穿模、高光稳定；形态键导出 glTF/Godot 可用；不改其他项目
- 指派: game-artist worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261125-011/result.md
  - 资产: `agent-probes/blink-test/qinghe_blink.blend`（4.45 MB）/ `qinghe_blink.glb`（7.33 MB，6 morph targets + 7 s clip）/ 6 张 1024² 关键帧 / `blink_face_loop.mp4`（512² 24fps 7.0s）/ `blink_face_loop.gif` / `target_size_blink.gif` / 节奏图 / 对照图
  - 工具: `tools/blender_blink/`（build / render / make_media / inspect_glb / reimport_check / validate / blink_schedule）
  - 文档: `docs/BLINK.md`（结构/眼睑路径/形态键/节奏/坑/导出/验证/复用清单）；`agent-probes/blink-test/README.md`；qinghe README、探针报告已补链接
  - 验证: 27/27 自动检查通过（`blink_validation.json`）；Godot 4.6 导入 6 blend shapes + 6 条轨道；Blender 回导帧 1→17 位移 73.9 mm
  - 关键数字: 上/下睑 81.98% / 18.02%；投影 Half 混合态最小离面 9.43 mm > 高光 8.2 mm；Open 保真 1.42/255；180 px 眼部 ROI 40.2% 像素变化 >30/255
  - 备注: 原始 qinghe 无眼睑骨/decal 眼；taoyao 同构未重复搭建；Godot 仅 headless 导入，未做 GPU 回放（handoff 给 engineer/QA）

## T-20261123-001 · 3D 角色动画方案对比（Mixamo vs 商业/开源/AI 动捕）
- 来源: 飞书消息（2026-11-23，“模型动画想更丰富，知道 Mixamo，但不确定是否有更好的方案”）
- 类型: 3d-asset（动画管线调研）
- 目标: 对比 2026 年可用的角色绑定与动画方案，给 Tripo 模型（尤其二次元）一条可落地的“更丰富动画”管线与决策矩阵
- 交付: `docs/3d-animation-solutions.md`（Mixamo/AccuRIG+ActorCore/Cascadeur/视频动捕/VRM+MMD/Blender Rigify/AI 等；许可/价格/质量/限制/导出/学习成本 + 推荐流程 + 测试计划）+ 截图；媒体
- 约束: 只调研/验证，不安装付费软件/不替用户登录；不复制 IP 素材；区分官方/社区/实测；优先能接 Blender/Godot 的方案
- 指派: general-purpose worker（dispatcher）
- 状态: failed

## T-20261121-045 · Tripo 高质量图生 3D 工作流调研 + 鬼灭主角私有测试
- 来源: 飞书消息（2026-11-23，“搜一张鬼灭主角图，让 Tripo 生成模型；调研外部如何用 Tripo 做高质量模型”）
- 类型: 3d-asset（Tripo 工作流 / 私有技术测试）
- 目标: 调研 Tripo 高质量图生 3D 的外部最佳实践；用一张公开鬼灭主角参考图做私有测试，评估 Tripo P2/高质量参数的实际效果与差距
- 交付: `docs/tripo-high-quality-workflow.md`（外部方法/来源/参数/预处/后处/评估/成本）+ 本地 `/tmp/tripo-demon-slayer/` 测试（GLB/渲染，**不入库**）+ 2–3 张渲染；媒体
- 约束: 仅私人技术评估，不把鬼灭参考图/衍生模型提交仓库、不商用、不再分发；预算 ≤250 credits；记录实际 credits；不伪造质量；后续要入库/展示必须换原创角色
- 指派: game-artist worker（dispatcher）
- 状态: done（worker API 中断，产物人工恢复；dispatcher 记录为 failed）
- 产出: `docs/tripo-high-quality-workflow.md`；P2/H3.1 私有测试在 `/tmp/tripo-demon-slayer/`（鬼灭 IP，不入库）；原创样片 `agent-probes/tripo-qinghe/`；`tools/tripo/`
- 备注: 实际消耗 185 credits（P2 125 + H3.1 60），余额 300；鬼灭参考图/衍生 GLB/渲染未提交仓库

## T-20261119-008 · 齐天大圣 · 极意（游戏级可玩版）
- 来源: 飞书消息（2026-11-19；接受原创方向，要求精美、游戏可用、可外放体验）
- 父任务: T-20261119-006（首版金发猴王）
- 类型: 3d-asset
- 目标: 原创「齐天大圣·极意」银发形态，达到游戏级质量；Blender 模型/骨骼/蒙皮/动画 + Godot 4.6 可玩展示，不 1:1 复刻版权角色
- 交付: Blender 源文件 + `.glb`（skin/animations）；`godot-wukong-ultimate/` 可玩展示（相机/移动/蓄力/气功波/靶子/HUD/VFX）；before/after 截图 + GIF/MP4；README/TECH/迭代记录/CREDITS；smoke/性能/导入验证
- 约束: 原创角色；银发/银白斗气/肌肉/破损橙裤/蓝腰带/猴尾；不复制悟空脸/服装/品牌；1280×720 GL Compatibility，Intel 30fps+
- 指派: game-engineer worker（dispatcher）
- 状态: done
- 产出: /Users/ks_128/.cc-connect/tasks/done/T-20261119-008/result.md

## 队列

（空）

## 已完成

## T-20261119-006 · 齐天大圣 · 斗战形态（首版）
- 来源: 飞书需求（2026-11-19，超级赛亚人孙悟空）
- 类型: 3d-asset
- 目标: Blender 程序化建模 + 25 骨骼 + 显式蒙皮 + 气功波 8 秒动画
- 交付: `blender-wukong/wukong.blend`、`wukong.glb`、`docs/wukong_ki.mp4`、GIF、poster、rig.png、README/TECH/迭代记录/CREDITS
- 约束: 原创金发猴王；未复制具体版权角色
- 指派: game-engineer（历史任务，非 dispatcher）
- 状态: done
- 产出: 24 deform joints / 1 skin / 1 animation / 8s GLB；视频 960×540/24fps；截图与骨架图
