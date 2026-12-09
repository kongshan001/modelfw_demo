# Agent Engineering · 拆解笔记

> 以公开演讲/工程实践为对象，拆解「怎么让 agent 产出的代码可信任」，并落成对本仓库流水线的可执行改造建议。结论先行、事实/主张/推断分层、短引用 + 时间码、不整段转录。

## 效果展示

![交互版首页（1440px）](shots/01-hero-1440.png)

![信任金字塔：点击分层查看约束写法（1440px）](shots/02-pyramid-1440.png)

![8 条改造建议：按 P0–P2 筛选、勾选进度（1440px）](shots/03-actions-1440.png)

![交互演示 GIF：筛选、分层、清单勾选](shots/demo.gif)

> 移动端 390px 已自检：无横向溢出（[shots/04-mobile-390.png](shots/04-mobile-390.png)）；单文件 HTML，0 外部请求，0 console error。

## 001 · Grok Bot 11000 PR/月

| 项 | 内容 |
| --- | --- |
| 主文 | [grok-bot-11000-prs.md](grok-bot-11000-prs.md) |
| 交互版 | [index.html](index.html)（信任金字塔分层、数字筛选、P0–P2 清单勾选，本机保存） |
| 视频 | B 站 [BV1BQs86jEP9](https://www.bilibili.com/video/BV1BQs86jEP9)（UP ChHsich，2026-11-19，17:31）；原演讲 [YouTube O_zcc6Xl12g](https://www.youtube.com/watch?v=O_zcc6Xl12g)（AI Engineer，2026-11-14） |
| 讲者 | Lauren Tan（@poteto），Grok Bot @ SpaceXSI |
| 取证 | 官方 talk 页逐字稿 + 幻灯片文本；B 站烧录双语字幕 OCR 抽查（±1–2s）；pstack 公开仓库核对 |
| 一句话 | 可复用的不是「自动合并」，而是它前面的六个月：把 review 意见变成 lint/API/目录约束，把验证变成可审产物；先打地基，再建软件工厂。 |

### 关键结论（摘要）

1. **数字分层**：10 月 10,926 个 PR（约 11k）、0.5% 回滚率、227 位贡献者、讲者个人 3,127 个——均为演讲者主张；0.5% 只计 revert，不含后续修复。
2. **70% token 验证**是 Cindy Sridharan 的数字，Tan 说自己也「大部分花在验证」；不是团队 KPI。
3. **两条禁令**：产品代码禁 `useEffect`（Dune API 白名单例外）、禁 99% 注释；理由是「不可强制执行 + 会教坏下一个 agent」。
4. **顺序最重要**：lint 规则 → 清理旧例子 → 强化验证 → 才自动化；内环产 slop，自动化只会放大 slop。
5. **对本仓库**：已有 34 个 `verify.sh`、72 个 smoke，但 dispatcher/publisher 不强制；8 条建议中 P0-1 是先接门禁，成本最低。

## 目录约定

- `index.html` 单文件交互版：无外部 CDN、无网络请求、响应式（1440/390 已自检）。
- `shots/`：交付截图与演示 GIF。
- 主文中的时间码以 B 站章节为准，与 YouTube 完全一致；引用误差约 ±1–2 秒。
