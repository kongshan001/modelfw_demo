# Gamedev skill router probe

T-20261129-006 的盲测工程：验证“79 个游戏开发技能 vendor 全量 + 项目只激活 24 个 + router 选 2–3 个”的实际效果。

- 上游：`gamedev-skills/awesome-gamedev-agent-skills` @ `c6ca6c41c839b68319ffc08430b99ab768debc32`（Apache-2.0）
- 项目文档：[`docs/workflows/game-dev-skill-router.md`](../../docs/workflows/game-dev-skill-router.md)
- 路由记录：[`ROUTING.md`](ROUTING.md)
- 许可/素材：[`CREDITS.md`](CREDITS.md)

## 效果展示

| 概览 | Active 子集 |
|---|---|
| ![router overview](../../docs/shots/gamedev-skill-router-hero.png) | ![active set](../../docs/shots/gamedev-skill-router-active.png) |

| 三个盲测 | three.js 实际运行 |
|---|---|
| ![blind tests](../../docs/shots/gamedev-skill-router-blindtest.png) | ![three.js GLB + OrbitControls](../../docs/shots/gamedev-skill-router-threejs.png) |

![三张概览 GIF](../../docs/shots/gamedev-skill-router-demo.gif)

## 工程与命令

```text
platformer-2d/       Godot 4.6：二段跳 + 土狼时间 + 跳跃缓冲 + 落地相机 shake
pool-caustics/       Godot 4.6：池底焦散 canvas_item shader（Voronoi F1/F2）
threejs-glb-orbit/   three.js r180：GLB cube + OrbitControls + Playwright smoke
visual/              概览 HTML + Playwright 截图脚本
```

```bash
# Godot platformer: 20 checks
godot --headless --path platformer-2d --script res://tests/test_feel.gd

# Godot caustics: compile check (grep SHADER ERROR too)
godot --headless --path pool-caustics --script res://tests/compile_shaders.gd

# three.js: local HTTP + headless Chromium
cd threejs-glb-orbit
python3 -m http.server 8765 --bind 127.0.0.1 &
node smoke.mjs http://127.0.0.1:8765/
kill %1
```

## 结果

| 盲测 | 选中 skills | 结果 |
|---|---|---|
| Godot 2D 二段跳/土狼/缓冲 | `godot-2d-movement` + `platformer` + `game-feel` | 20 passed / 0 failed；场景 smoke 0 ERROR |
| Godot 池底焦散 shader | `godot-shaders` + `shader-programming` | 1 shader compiled / 0 failed；无 SHADER ERROR |
| three.js GLB + OrbitControls | `threejs-scene-setup` + `threejs-gltf-loading` | meshes 1 / drawCalls 2 / triangles 76 / console errors 0 |

## 边界

- 本探针只做最小可运行验证，不是生产工程；Godot 4.6 与上游 4.7 的差异见主文档 §6。
- three.js 使用本地 r180 vendor（不是上游 r187）；没有测试 Draco/Meshopt/KTX2。
- caustics 只做 headless 编译检查，未做真实 GPU 目检。
