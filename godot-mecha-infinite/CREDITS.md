# CREDITS · 铁穹无垠 · 无限地图机甲巡弋

## 原创内容（本项目）

- 游戏名称《铁穹无垠》、区域名（霜岭/云脊/翠岫/苍岚/流霞/玄圃/白露/青冥/铁崖/浮光/寒岬/赤岩 × 空台/云渡/石关/风原/星阙/镜湖/环门/浮岛/长川/高垣）、全部 UI 文案、图标、HUD 版式。
- 全部程序化 3D 资产：机甲（白/红/青翼刃、能量球、推进器、飘带）、3 种敌机（无人机/炮塔/敌机甲）、地形、金环塔、蓝瓦亭阁、水晶簇、岩拱、浮岛、针叶/阔叶树、岩石、云海、天空烘焙云图。
- 全部代码与着色器：`scripts/*.gd`、`shaders/*.gdshader`、`tools/*`、`scenes/main.tscn`、`project.godot`。
- 生成方式：全部在运行时由 GDScript 用 `MeshBuf` 拼装 ArrayMesh 并写入顶点色；材质为本项目自写 spatial/sky shader；无任何外部模型/贴图/音频/字体文件、无 Blender、无 AI 图像模型。

## 引擎与运行时

| 组件 | 来源 / 许可 | 说明 |
| --- | --- | --- |
| Godot Engine 4.6（`4.6.stable.official.89cea1439`） | MIT — https://godotengine.org | 唯一运行时；无第三方插件/GDExtension/包 |
| 中文字体 | 运行时 `SystemFont` 回退（PingFang SC / Hiragino Sans GB / Noto Sans CJK SC / Microsoft YaHei / sans-serif） | 不打包、不分发字体文件；由用户操作系统提供 |
| 参考视频 | 今日头条《GPT-6.3 Astra 6 小时做的无限地图机甲游戏…》https://m.toutiao.com/video/7719016281650790962/ | **仅做抽象视觉语言研究**（见 docs/参考拆解.md）；参考帧只在本地 `/tmp/mecha_infinite_ref/`，未入库、未进构建/宣传；未复制其标题/地名/Logo/角色/素材/画面 |

## 复用方案（game-tech）

- `game-tech/SOLUTIONS/gameplay/G01-swarm-3000-units.md`（T-20261126-017 / T-20261126-026）：扁平 `Packed*Array` + MultiMesh 单 draw call + 连续缓冲 + 对象池 + 固定节点数思路。本项目重新实现，无代码复制。
- `game-tech/SOLUTIONS/rendering/R17-godot-gl-ten-layer-lighting-fallbacks.md`（T-20261205-001）：GL Compatibility 直射光/阴影不可用 → unshaded 自算光照 + shader 内距离雾 fallback 思路。本项目按此实现（未复制其代码/几何）。

## 资产库

- `game-assets/MANIFEST.json` 查过：无适配本作（机甲/3D 地形/道具）的现成程序化/CC0 资产 → `asset_ids=[]`，全程序化原创。

## 图片 / 视频

- `shots/*.png`（12 张 1280×720）与 `media/mecha-infinite-demo.mp4`（15.0s）/ `.gif`（6.9MB）均为本项目真实 GPU（Intel HD Graphics 6000 / OpenGL 4.1 / GL Compatibility）运行截图/录屏，版权归本项目。
