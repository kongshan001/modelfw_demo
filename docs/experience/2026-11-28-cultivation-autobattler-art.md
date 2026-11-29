# 2026-11-28 · 《拾烬行》原创修仙 auto-battler 美术 pass（T-20261128-002）

- 交付 `godot-cultivation-autobattler/`：3 chibi（512×8 帧）+ 4 蚀灵（256×8）+ Boss 768 + 三层场景
  1080×2400 + UI kit（牌位卡 300×260、炉火计时 300×20、26 图标）+ 8 组 VFX + 2048/1024 图集 + manifest。
- Godot 4.6 `TextureRect` 坑：先设 `expand_mode=IGNORE_SIZE`、`stretch_mode=STRETCH_SCALE`、
  `custom_minimum_size=0`，**再**设 `size`；否则尺寸被原生纹理钳住，1080 竖屏 UI 会整体溢出。
- GDScript 无元组：`for x in ("a","b")` 报错，用数组；默认参数用 `x: float = 1.0`，不能 `:=`。
- 头像框必须**先画框、后画头像**（或框透明中心）；否则卡面圆形区域全黑。
- 校准：`python3 tools/verify_assets.py` → `ART_ASSETS_OK checks=120`；
  `godot --path . -s tools/screenshot_art.gd` 真实 GPU 出 1080/720/2340/25% 证据；GIF 5MB/8s。
- 经验：程序化 chibi 的关键是“统一墨色外描边 + 内缩 3px 的底部琥珀光”；rim 贴到轮廓会显得像贴纸。
