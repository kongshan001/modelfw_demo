# CREDITS · 同一条河 · 8 种 2D 水面做法

- 任务：T-20261215-008（2026-12-15，game-engineer）→ 第二轮视觉整改 T-20261215-011（2026-12-15）
- 引擎：Godot Engine 4.6 stable（MIT）· GL Compatibility
- 类型：原创程序化复刻 / 机制研究 Demo

## 参考来源（只做机制与视觉语言研究）

| 项 | 内容 |
| --- | --- |
| 视频 | 《同一条河，8 种做法！Godot 4 的 2D 水面是怎么动起来的？》 · B 站 **BV16zCRzjEaP** · UP 主 **左右互搏猫** · 601 s（10:01） · https://www.bilibili.com/video/BV16zCRzjEaP |
| 插件地址（简介给出） | https://github.com/waitingfy/godot-creeklight-2d.git —— **仓库无 license 文件** |
| 使用边界 | 视频只用于拆机制/时间码/UI 交互研究；**参考帧/联系表只存本地 `/tmp/creek_water_ref/`，未入库**；**未下载/未读取/未复制插件源码与任何视频素材/贴图/字体/音频/文案**。本项目 8 种水面实现、河道模型、美术、UI、文案全部原创。 |

## 原创内容（本项目内生成，无外部资产文件）

| 资产 | 生成方式 | 位置 |
| --- | --- | --- |
| 河床/岸景美术（苔绿地表/光斑/暖落叶/湿沙/岸石/断水线/河床卵石） | GDScript 逐像素程序化 + 固定种子（20261215）盖章（固定公式，全部原创） | `scripts/river_model.gd::build_ground` + `_stamp_*` |
| 场纹理 / 流场 / 离线倒影 | GDScript 程序化（控制点 Catmull-Rom + 距离场 + 石绕流 + 镜像对岸） | `scripts/river_model.gd` |
| 噪声 / 4×4 序列帧图集（512×512，128px/帧斜向白浪脊）/ 双环涟漪贴图 | GDScript 程序化（周期晶格 FBM、周期正弦波脊、双环） | `scripts/texture_lib.gd` |
| 前景美术（11 石多面体受光/苔藓/暖叶/石基白沫环+尾迹/灌木/蕨/芦苇/睡莲/花/木栈桥/树冠剪影/木闸门） | 单个带顶点色 ArrayMesh 程序化几何（原创） | `scripts/river_art.gd` |
| 11 个 shader（+1 include） | 原创编写（`shaders/`） | `mode1..8`、`rain`、`ripple`、`post`、`common.gdshaderinc` |
| UI / 选型表 / 选型文案 / 模式说明 | 原创中文文案与布局 | `scripts/hud.gd`、`scripts/mode_info.gd` |
| 中文 UI 字体 | 运行时 `SystemFont`（PingFang SC / Hiragino Sans GB / Microsoft YaHei / Noto Sans CJK SC 回退），**不分发字体文件** | `scripts/hud.gd` |

## 复用（思路/参数，代码重写；来自本项目仓库 `game-tech/`）

- `game-tech/SOLUTIONS/rendering/R01-water-2d-multibody.md`（GT-R01，T-20261126-005）：全屏单水面 shader + 场纹理裁切 + 2 层 Voronoi 焦散（56/23 px 边距）+ 水深色阶/透底混合思路。
- `game-tech/SOLUTIONS/rendering/R04-rain-puddles-2d.md`（GT-R04，T-20261125-004）：离线镜像倒影图 + mask 裁切；固定池 MultiMesh 双环涟漪（1 dc）；雨滴节奏。
- `game-tech/SOLUTIONS/rendering/R07-2d-normal-water-reflection.md`（GT-R07，T-20261125-008）：单相机离线倒影；时间由 GDScript 注入 `u_time`（暂停冻结）。
- `godot-water-shader/docs/TECH.md`：数据纹理/固定种子 smoke 断言的组织方式。

## 运行时与工具

- 无第三方运行库；无 CDN；无非 Godot 运行时依赖。
- 工具：Godot 4.6、yt-dlp、ffmpeg/ffprobe、Python 3（工具脚本/文档）。
- 共享资产库 `game-assets/`：**未使用**（`asset_ids = []`）。

## 许可

- 本项目代码/文档/截图/GIF/MP4：原创，随本仓库同许可使用（与仓库其余原创工程一致）。
- 参考视频版权归原作者（左右互搏猫）所有；本项目不含其任何画面帧/音频/代码。
- Godot Engine 为 MIT 许可。
