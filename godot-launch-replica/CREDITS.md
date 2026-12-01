# CREDITS · 灯湾旅店 / Lantern Bay Inn

> 本项目是 T-20261201-006 的原创复刻实现。参考视频（B 站 `BV1bNEy6pEtz`，《梦境搁浅》上线预告/实机剪辑）**只用于机制与视觉语言研究**；没有复制原游戏的名称、角色、UI、美术、音频或任何画面素材。参考帧仅存放于 `/tmp`，未进入仓库与构建。

## 引擎 / 工具

| 项 | 许可/说明 |
| --- | --- |
| Godot Engine 4.6 stable | MIT；无第三方运行时依赖（`load()` 直接加载 glTF，无插件） |
| ffmpeg / yt-dlp | 仅用于参考拆解与媒体转码，不随项目分发 |
| 系统中文字体（PingFang SC 等，`SystemFont` 运行时回退） | 不随项目分发，仅本机显示使用 |

## 共享资产库（`game-assets/`，经 `import_asset.py` 复制到 `assets/shared/`）

| asset_id | 用途 | 许可 | 署名 / 来源 |
| --- | --- | --- | --- |
| `kaykit-rogue` | 玩家角色（unshaded 材质改写、缩放 0.72、隐藏武器） | **CC0-1.0** | Kay Lousberg (KayKit)，`game-assets/characters/kaykit-rogue` |
| `kaykit-knight` | 客人「旅人」 | **CC0-1.0** | Kay Lousberg (KayKit)，`game-assets/characters/kaykit-knight` |
| `kaykit-mage` | 客人「行商」 | **CC0-1.0** | Kay Lousberg (KayKit)，`game-assets/characters/kaykit-mage` |
| `kaykit-rogue-hooded` | 客人「吟游诗人」 | **CC0-1.0** | Kay Lousberg (KayKit)，`game-assets/characters/kaykit-rogue-hooded` |
| `khronos-fox` | 岛上狐狸环境生物 | 模型 **CC0**；绑定/动画/glTF **CC-BY-4.0** | 模型 PixelMannen；绑定/动画 tomkranis；glTF @AsoboStudio/@scurest；`game-assets/creatures/khronos-fox` |
| `foliage-tree-chunju` | 春榉树 ×3 | **原创（项目自有）** | Foliage Forge 净室生成器，T-20261129-001 |
| `foliage-bush-xiuqiu` | 绣球灌木 ×3 | **原创（项目自有）** | Foliage Forge 净室生成器，T-20261129-001 |
| `foliage-rock-taiyan` | 苔岩 ×2 | **原创（项目自有）** | Foliage Forge 净室生成器，T-20261129-001 |

> 按 CC-BY 4.0 要求：Khronos Fox 的绑定/动画部分在发布、宣传或再分发时须保留上述署名。仓库内 `game-assets/creatures/khronos-fox/` 保留来源与许可文件。

## 本项目原创

- 全部 GDScript（状态机、模拟、交互、UI、VFX、自动试玩、验收工具）。
- 岛体/旅店/餐桌/菜地/灶台/鸡舍/展示台/灯笼/围栏/餐桌椅等程序化低模几何与顶点色材质。
- 湖面 shader、昼夜色调、UI 视觉（羊皮纸/木框/圆形徽章/圆形小地图）、文案、菜谱/数值、品牌「灯湾旅店 / Lantern Bay Inn」。
- 所有截图/GIF/MP4 均为本实现真实运行捕获（Godot 4.6 / GL Compatibility / Intel HD Graphics 6000）。

## 未使用

- 原游戏《梦境搁浅》的任何素材、名称、UI、音频、截图或 Steam 页面资源。
- 第三方运行时库、CDN、外部字体文件、外部图片/音频。
- 参考视频帧：仅 `/tmp/ref_launch`，不入库。

## 音频说明

本垂直切片**未包含音频**（任务允许音频省略）；未使用参考视频音频或任何第三方音乐/音效。
