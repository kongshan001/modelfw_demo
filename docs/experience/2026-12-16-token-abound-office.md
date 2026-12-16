# 2026-12-16 · 「Token 管够 × AI」办公室工作流（T-20261216-005）

> 拆解对象：B 站 `BV1eUCRzgEhW`《太离谱了，Token管够办公室人人都成大师了》（UP 赛文乔伊，242.8 s，竖屏 1080×1920，2026-12-14 发布）
> 产出：`docs/workflows/token-abound-office.md`（视频拆解 / 7 环工作流 / 模板 / 环境映射 / T-20261216-006 试验方案）；交互版 `docs/workflows/token-abound-office.html` + `docs/shots/token-abound-office-*`；参考帧/OCR 只在 `/tmp/token_abound_ref/`，未入库。

## 6 条可复用结论

1. **「Token 管够」= 用时间/轮次换质量，不是一次提示词出片。** 复刻项目口播：**40 分钟做到 70% 模型，再用 10 小时精修**材质光影细节；F1 一轮 **1 小时 10 分 17 秒**。全片**没有披露 token / 费用数字**——「管够」是前提，不是账单。
2. **中间产物结构化：镜头表 + 资产数据库。** 不是「给我做个视频」：先拆出 **21 个镜头**卡片（起止秒 / 帧号 / 切点 / 主·次要素 / 差异备注，S01 0.00–2.27s·0–135·开场），再把官方设定素材库（F00–F48，含分辨率）+ 自制模型综合成数据库，然后才 Blender 建模。
3. **验收页自动化：同帧对照页 + 交互 viewer。** 同帧对照页（参考静帧 vs 成片静帧、**121 组对照静帧**、18 帧号按钮、六处重点复核、三版叠放）让非技术的人一眼验收；F1 的本地 viewer（方向盘 10.69° → 前轮转向 -4.40° / 车身侧倾 0.91°）把「结构」变成可操作检查。
4. **一切皆可复用 3D 资产。** 交付含 **12 个独立 GLB 模型** + Blender 工程 + 渲染源码与脚本 + 4K 成片/1080p 预览；原话「所有你在画面中看到的资产全部都是可以复用的 3D 资产」「这个镜头你可以自己去拖拽」。
5. **迭代是一句话 + 局部重渲染。** 用户只说「**视频开头向这个风格靠近一些**」（+ 一张参考图）→ agent 只重渲染前 **4.46 秒**，后半段与上一版一致；版本号 V17/V18/V19 + 第三轮历史静帧——与我们的 `docs/迭代记录.md` + 同机位 before/after 同构。
6. **映射到我们环境：方法可用，工具要换。** 没有 GPT-6.3 Astra / Codex「持续」→ `tools/task_dispatcher.py` worker（deepseek-flash）+ 角色链；没有不限量额度 → 必须设时间盒/轮次/预算（`docs/cost-analysis/2026-12-deepseek-usage.md`：16 天 worker 11.1B tokens，98% 是上下文缓存）；Blender 用本机 **3.4.1**（4.2 EEVEE Next 在 Intel HD 6000 会崩）；资产复用 `game-assets/`（15 个）；验收沿用 playbook 三层证据。视频拿《流浪地球》原片 + 官方素材库做 1:1 复刻——**我们只做原创/CC0**。

## 对下游的直接约束

- **T-20261216-006** 按 `docs/workflows/token-abound-office.md` §5 执行「一镜 1:1 复刻 + 同帧对照 + 可复用 GLB」：1 worker、≤90 min 墙钟、¥0（Tripo 25 credits 不动）、≤1 轮迭代、context_paths ≤5；参考帧用 `game-assets` + Godot 4.6 自拍原创静帧；产出 `docs/token-abound-trial/`（shot-breakdown.md / asset-db.json / build_scene.py / models/*.glb ≥5 / renders/ / compare.html / verification.json / README 效果展示）。
- Kill：25 min 无参考帧→用现成原创截图；45 min 无第一张 Blender 渲染→砍运镜视频；70 min 仍 <3 GLB→降级 Godot 内复刻；90 min 硬停并写残留/下一步。
- 版权红线：不出现《流浪地球》/电影截图/视频原画面；外部参考只在 `/tmp`，不入库。

## 一句话

视频里「会做」的门槛被 agent 拉低（人人都是艺术家/工业设计师）；护城河迁移到 **镜头表、资产数据库、同帧对照页、可复用 GLB** 这些中间产物 + 验收机制上——这也正是我们 playbook 已经在做、但还没模板化的部分。

## 关联

- 工作流全文：`docs/workflows/token-abound-office.md` · 交互版：`docs/workflows/token-abound-office.html`
- 同日拆解（同一模型 GPT-6.3 Astra）：`docs/workflows/gpt63-astra-game-day.md`、`docs/experience/2026-12-16-gpt63-astra-game-day.md`
- 方法：`docs/experience/2026-12-03-bilibili-caption-ocr.md`（烧录字幕 OCR）、`docs/workflows/game-replication-playbook.md`（门禁/三层证据）
