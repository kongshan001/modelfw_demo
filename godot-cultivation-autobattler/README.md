# 《拾烬行》· 原创修仙竖屏自动战斗 · 美术 pass（T-20261128-002）

> 任务：把 T-20261128-001 的玩法/界面 brief 变成**原创可导入美术资产**。
> 状态：**美术预览 pass，供 T-20261128-003（engineer）接入；未做玩法、未做 QA、未自我批准风格。**
> 引擎：Godot 4.6（GL Compatibility）· 竖屏 1080×2400 / 720×1600。
> 参考图仅用于抽象信息层级分析；仓库内**没有**参考游戏图片/角色/UI/素材/品牌。

## 结果

| 交付 | 内容 |
| --- | --- |
| 3 角色 | 沈砚秋（宗主/护阵）、岑灼（符修/远程）、桑小满（药修/辅助）；512px × 4 idle + 4 attack、立绘/头像/卡面、宗主印 |
| 4 杂兵 + Boss | 灰魇、蚀脉蛛、熔壳蜥、炭傀；噬脉傀·赤炉 768px（idle/cast）+ 头像 |
| 竖屏 HUD | 顶部境界/战力/关卡/计时/Boss 血条；战报条、托管/自动/×2/返回、三张牌位卡 |
| 场景 | 熄脉地宫·长明炉道，1080×2400 三层（背景/炉环火盆/前景灰烬） |
| VFX | 8 组 × 8 帧 256px：剑弧/符火/治疗/护盾/受击/死亡/预警/引信 |
| 图集 | `atlas_battle_2048.png`、`atlas_ui_1024.png`、`manifest.json` |
| 预览 | `scenes/art_preview.tscn` + 真实 GPU 截图 + 8 秒 GIF/MP4 |
| 文档 | `docs/ART_MANIFEST.md`、`docs/迭代记录.md`、`CREDITS.md` |

## 打开与验证

```bash
godot --path godot-cultivation-autobattler          # 1080x2400 美术预览（540x1200 窗口）
godot --path godot-cultivation-autobattler -s tools/screenshot_art.gd   # 01–05 截图
godot --path godot-cultivation-autobattler -s tools/gif_art.gd          # GIF 帧
python3 tools/verify_assets.py                      # 资产 smoke：ART_ASSETS_OK checks=120
```

生成资产（全部原创程序化）：

```bash
cd godot-cultivation-autobattler/tools/art_gen
python3 build_fonts.py      # OFL Noto 子集
python3 chibi.py            # 3 角色 WIP 表
python3 enemies.py          # 4 敌 + Boss
python3 bg.py               # 三层场景
python3 ui.py               # UI/图标/Logo/结算
python3 vfx.py              # 8 组 VFX
python3 build_assets.py     # 角色帧表/头像/立绘/图集/ manifest
python3 board.py            # 全资产板 + 剪影/25% 自检
```

## 证据（`docs/shots/`）

- `01_gameplay_1080x2400.png`：展示用战斗 HUD（3 角色 + 4 敌 + Boss + VFX + 三卡）
- `02_gameplay_alt_1080x2400.png`：另一时间点
- `03_gameplay_720x1600.png`：720 等比缩放可读性证据（真实锚点适配由 engineer 做）
- `04_gameplay_1080x2340.png`：9:19.5 安全区裁切检查
- `05_gameplay_25pct_270x600.png`：25% 缩略
- `06_art_board_1080x2400.png`：角色/敌人/Boss/UI/VFX/图集全览
- `07_silhouette_and_25pct.png`：纯黑剪影 + 25% 自检
- `art_preview_8s.gif` / `.mp4`：程序化摆动 + VFX + 计时/冷却动画

## 目录与所有权

```
art_preview.tscn / scripts/art_preview.gd   # 美术预览合成（非玩法实现）
assets/art/{chars,enemies,boss,bg,ui,vfx,atlas}
assets/fonts/                               # OFL Noto 子集
tools/art_gen/                              # 程序化生成器（本项目原创）
tools/{screenshot_art,gif_art}.gd           # 真实 GPU 证据工具
tools/verify_assets.py
docs/{ART_MANIFEST.md,迭代记录.md} + docs/shots
```

- 本 pass 只改美术/UI/场景/VFX 与预览脚本；**不改玩法/数值/AI/经济**。
- T-003 engineer 接手 `scenes/`、`scripts/`（做正式战斗场景时可复用本预览的布局参数）、
  `data/`、性能；T-004 QA 独立验收；T-005 美术总监独立复评。
- `art_preview.gd` 的布局是 1080 设计稿的绝对坐标；正式实现请按
  `docs/ART_MANIFEST.md` §6 锚点化，勿直接当战斗场景。

## 已知缺口

- 720/9:19.5 的真实锚点适配、性能实测（720p ≥30 FPS）未做。
- 攻击预警/受击/死亡时序只给资产与规范，需 engineer 接入。
- 音频 P1；聊天 P1（本 pass 用系统战报替代，未做假聊天）。
- 风格未自批；商标未检索。
