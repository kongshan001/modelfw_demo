# Blind routing log — T-20261129-006

> 方法：按上游 `router/SKILL.md` 的确定性引擎识别 + 任务分类表选择技能；读取选中
> `SKILL.md` 后实现/验证。未使用嵌套 `claude -p`，因此“模型实际加载了哪些技能”无法从外部
> 观测；本日志记录确定性选择、实际读取的文件与可复现输出，不伪造 LLM 内部行为。

## 0. 引擎/版本探测

```text
godot --version -> 4.6.stable.official.89cea1439
project.godot (platformer-2d, pool-caustics) -> config/features 4.6
threejs-glb-orbit/vendor/three.core.js -> const REVISION = '180'
```

## 1. Prompt: Godot 2D 角色二段跳 + 土狼时间 + 跳跃缓冲

- 引擎识别：`project.godot` → Godot 4.6
- 分类：2D movement + platformer genre + game-feel
- 选中：`godot-2d-movement`、`platformer`、`game-feel`
- 验证附加：`godot-gdscript-headless-testing`（测试子任务）
- 读取（active 副本，与 vendor 文本一致，仅多署名/项目注记）：
  - `.claude/skills/godot-2d-movement/SKILL.md`
  - `.claude/skills/platformer/SKILL.md`
  - `.claude/skills/game-feel/SKILL.md`
  - `.claude/skills/godot-gdscript-headless-testing/SKILL.md`
- 产物：`platformer-2d/{player.gd,player.tscn,camera_shake.gd,main.gd,tests/test_feel.gd}`
- 关键参数：60 Hz；coyote 0.10 s（6 ticks）；buffer 0.12 s（7 ticks）；2 jumps；jump cut 0.45；
  rise 1150 / fall 1900 px/s²；trauma² shake。
- 输出（`godot --headless --path platformer-2d --script res://tests/test_feel.gd`）：

```text
PASS double jump: spawn lands
PASS double jump: ground jump counts 1
PASS double jump: rising after ground jump
PASS double jump: air jump counts 2
PASS double jump: air jump resets upward speed
PASS double jump: third press blocked
PASS double jump: gained height
PASS coyote: walked off ledge
PASS coyote: jump accepted inside window
PASS coyote: classified as ground jump
PASS coyote: walked off ledge (expiry case)
PASS coyote: expired press rejected
PASS coyote: still falling after expired press
PASS buffer: pressed before landing
PASS buffer: jump fired on landing
PASS buffer: landing jump consumed one
PASS shake: trauma set
PASS shake: offset applied
PASS shake: decays to zero
PASS shake: offset resets
Results: 20 passed, 0 failed
exit=0
```

- 场景 smoke：`godot --headless --path platformer-2d --quit-after 180 res://main.tscn` → exit 0，
  日志无 `SCRIPT ERROR` / `ERROR:` / `SHADER ERROR`。

## 2. Prompt: Godot 池底焦散 shader

- 引擎识别：Godot 4.6
- 分类：shader syntax/pipeline + 效果数学（Voronoi F1/F2）
- 选中：`godot-shaders`、`shader-programming`
- 读取：
  - `.claude/skills/godot-shaders/SKILL.md`
  - `.claude/skills/shader-programming/SKILL.md`
- 产物：`pool-caustics/{pool_caustics.gdshader,main.tscn,tests/compile_shaders.gd}`
- 输出：

```text
compiling res://pool_caustics.gdshader
  uniforms: 6
Compiled 1 shaders, 0 failed
exit=0
grep SHADER ERROR -> none
```

- 负向对照：临时加入 `COLOR = vec4(undefined_symbol, 1.0);`，日志出现
  `SHADER ERROR: Unknown identifier in expression: 'undefined_symbol'.`，删除后恢复 0 错误。
  这证明必须 grep 日志；编译 runner 的 exit code 不代表 shader 编译成功。
- 未做：真实 GPU 目检。

## 3. Prompt: Three.js 加载 GLB + OrbitControls

- 引擎识别：本地 `three.module.js`（r180，`const REVISION = '180'`）
- 分类：scene setup + glTF loading
- 选中：`threejs-scene-setup`、`threejs-gltf-loading`
- 读取：
  - `.claude/skills/threejs-scene-setup/SKILL.md`
  - `.claude/skills/threejs-gltf-loading/SKILL.md`
- 产物：`threejs-glb-orbit/{index.html,main.js,smoke.mjs,assets/probe-cube.glb,vendor/}`
- 输出（本地 HTTP + Playwright Chromium）：

```json
{
  "ready": true,
  "error": null,
  "meshes": 1,
  "clips": 0,
  "drawCalls": 2,
  "triangles": 76,
  "canvas": [960, 540],
  "threeRevision": "180",
  "errors": []
}
exit=0
```

- 截图：`threejs-glb-orbit/docs/smoke-threejs.png`（副本 `docs/shots/gamedev-skill-router-threejs.png`）。
- 未做：Draco/Meshopt/KTX2 压缩模型、动画混合、r187 专有行为。

## 4. 版本探测（Godot 4.6）

```text
godot_version=4.6-stable (official)
AreaLight3D_class=false
CollisionShape2D_one_way_collision_direction=false
CollisionPolygon2D_one_way_collision_direction=false
CharacterBody2D_get_gravity=true
physics_interpolation_setting=true
Environment_TONE_MAPPER_AGX=true
Shader_get_shader_uniform_list=true
SceneTree_physics_frame=true
Input_action_press=true
RenderingServer_set_default_clear_color=true
VirtualJoystick_class=false
Control_offset_transform_scale=false
SceneTree_scene_changed=true
SceneTree_change_scene_to_node=true
AnimationMixer_class=true
```

## 5. 限制

1. 未运行嵌套 `claude -p`；无法观察模型内部实际加载了哪些 skill。选择来自确定性路由表。
2. three.js 本地 vendor r180 ≠ 上游 r187；GLTFLoader/OrbitControls 使用 r180 匹配版本。
3. caustics 只验证 headless 编译，未在真实 GPU/手机上看效果。
4. 未测试 56 个 vendor-only 技能；激活前需单独版本/安全检查。
