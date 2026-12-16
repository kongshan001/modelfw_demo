# CREDITS · 《眠岳脊行》最小试验

## 复用资产（来源 `game-assets/MANIFEST.json`，均经 `tools/import_asset.py` 复制到 `assets/shared/`）

| asset_id | 文件 | 许可 | 署名 | 用途 |
| --- | --- | --- | --- | --- |
| `kaykit-rogue-hooded` | `Rogue_Hooded.glb` + 贴图 | **CC0-1.0** | Kay Lousberg (KayKit) | 主角「小守灯」（Idle / Walking_A / Running_A） |
| `kaykit-rogue` | `Rogue.glb` + 贴图 | **CC0-1.0** | Kay Lousberg (KayKit) | 保留为同骨架/缺图回退用（本场景加载 hooded） |
| `foliage-tree-chunju` | `tree-chunju-lod0-merged.glb` | 项目原创（Original, project-owned） | modelfw_demo（Foliage Forge） | 场景树 ×10 |
| `foliage-rock-taiyan` | `rock-taiyan-lod0-merged.glb` | 项目原创（Original, project-owned） | modelfw_demo（Foliage Forge） | 场景岩 ×12 |
| `foliage-bush-xiuqiu` | `bush-xiuqiu-lod0-merged.glb` | 项目原创（Original, project-owned） | modelfw_demo（Foliage Forge） | 场景灌木 ×6 |

> 复用方式：GLB 原网格不改；逐 surface 用 `shaders/lit_foliage.gdshader`（植被）或 `lit_surface.gdshader`（角色）替换材质做自算光照；角色隐藏武器节点（Knife/Crossbow/Throwable）。

## 本项目原创 / 程序化生成（无外部素材）

| 内容 | 生成方式 | 许可 |
| --- | --- | --- |
| 概念《眠岳脊行》、名称/设定/文案 | 原创 | 本项目 |
| `docs/shots/concept_board_B.png`、`palette_B.png` | `tools/gen_textures.py`（PIL 程序化自绘） | 本项目 |
| `assets/textures/*.png`（moss_path / canyon_rock / ancient_bark / waterfall / cloud_sea / v2 两版 / leaf_card_red / leaf_card_green） | `tools/gen_textures.py`（NumPy FFT 周期噪声 + PIL） | 本项目（程序化生成，无参考图、无 AI 出图） |
| 地形 / 骨廊 / 栈道 / 火塘 / 瀑布 / 云海 / 眠光点 / 叶卡网格；所有 `.gdshader`；GDScript；HUD | 本任务代码（原创） | 本项目 |
| 全部截图 / contact sheet / MP4 / GIF | 本机真实 GPU（Intel HD 6000，Godot 4.6） | 本项目 |

## 引擎与工具

| 工具 | 版本 | 许可 | 用途 |
| --- | --- | --- | --- |
| Godot Engine | 4.6.stable.official.89cea1439 | MIT | 运行时 / headless / Movie Maker |
| Python + Pillow + NumPy | 3.13 / PIL 12.2.0 / NumPy 2.4.4 | PSF / HPND / BSD-3 | 程序化贴图、概念板、像素差/contact sheet |
| ffmpeg / ffprobe | 系统已装 | LGPL/GPL（按构建） | AVI→MP4/GIF、抽帧检查 |
| Tripo CLI | 0.11.6（`npx --no-install`） | 商业服务 | **仅查询余额**：25 credits（¥1.75, frozen 0）→ 0 次生成、0 花费；未调用生成/绑骨 |

## 参考与边界

- 方法参考：`docs/workflows/gpt63-astra-game-day.md`（T-20261216-003 对 B 站 BV1aEUczfE2z 的拆解）、`docs/workflows/game-replication-playbook.md`。
- 参考视频/抽帧/OCR **未入库**（T-003 仅存本地 `/tmp/gpt63_game_day_ref/`）；本项目未下载、未复制任何视频画面/角色/贴图/文案。
- 设计语言参考：GT-R17（`game-tech/SOLUTIONS/rendering/R17-godot-gl-ten-layer-lighting-fallbacks.md`）。
- HUD 字体：运行时 `SystemFont`（PingFang SC / Hiragino Sans GB / Heiti SC / Microsoft YaHei / Noto Sans CJK SC 回退），仓库内未打包字体文件。
