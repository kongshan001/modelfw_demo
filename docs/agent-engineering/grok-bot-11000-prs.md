# Grok Bot 11000 PR/月：把约束写进代码，把 token 花在验证

> **一句话结论**：这场演讲真正可复用的不是「让 agent 自动合并」这个动作，而是它前面的六个月——**把反复出现的 review 意见变成 lint/API/目录约束，把运行时与形式化验证变成可审的产物，人只审产物和少量代码**。没有这层地基就开放自动合并，只会把 slop 自动化。
>
> **视频**：B 站《Lauren@poteto 分享：Grok Bot 团队 1 个月 11000 个 PR 的秘诀丨70% 的 token 用于验证 Agent 代码》，UP 主 ChHsich，2026-11-19 发布，17:31（1052 秒）。<https://www.bilibili.com/video/BV1BQs86jEP9>（短链 <https://b23.tv/hhKZ4G7>）。
> **原始演讲**：Lauren Tan（@poteto）《All Code Is Slop (Except Mine)》，AI Engineer Code Summit 2026，YouTube 2026-11-14，17:31。<https://www.youtube.com/watch?v=O_zcc6Xl12g>；官方逐字稿/幻灯片：<https://ai.engineer/talks/O_zcc6Xl12g-all-code-is-slop-except-mine>（`.md` 版本可达）。
> **取证方式**：B 站 `x/player/v2` 字幕为空 → 用官方 talk 页逐字稿 + 幻灯片文本做主证，B 站烧录双语字幕做交叉核对（macOS Vision OCR，抽 23 帧，时间码误差约 ±1–2 秒）。正文只做短引用与转述，不整段转录；参考帧只存本地 `/tmp`，未入库。
> **边界**：本文是观点/机制拆解 + 对本仓库流程的改造建议，不是逐字稿；【事实】【主张】【推断】逐条标注；公司内部数字无法独立核实。
> **交互版**：[index.html](index.html)（单文件、无外部 CDN、响应式；金字塔分层、数字筛选、P0–P2 清单勾选）。

---

## 效果展示

![交互版首页（1440px）](shots/01-hero-1440.png)

![信任金字塔与机制图（1440px）](shots/02-pyramid-1440.png)

![改造建议清单与对照（1440px）](shots/03-actions-1440.png)

![交互演示 GIF](shots/demo.gif)

> 移动端 390px 已自检：无横向溢出（[shots/04-mobile-390.png](shots/04-mobile-390.png)）。

---

## 0. 结论先行

1. **「11000」是 10 月数据 10,926 的四舍五入，「0.5%」只是回滚率。** 演讲说的是「上个月合入 1.1 万个生产 PR」「回滚率稳定在约 0.5%」；官方文章明确：**在后续 PR 里修掉的 bug 不计入这个数**。它是发布风险指标，不是缺陷率（[13:30–13:40]、[14:22–14:27]）。
2. **70% token 用于验证是 Cindy Sridharan 的数字，讲者说自己也「大部分花在验证上」。** 视频标题把它写成团队结论，属于压缩表达；准确说法是「Cindy：约 70% 验证 / 20–30% 生成；Tan：大部分 token 用于验证」（[11:51–12:22]）。
3. **信任金字塔的杠杆顺序是：代码库/API → 静态分析 → 验证 → prose → 人审。** 越靠塔尖成本越高；工程时间应优先投在能「一次写死、永久生效」的层。代码是 agent 最大的输入，也是会被下一个 agent 模仿的「记忆」（[2:03–4:55]）。
4. **两条禁令的本质是「拒绝不可强制执行的知识」。** 产品代码禁 `useEffect`（Dune API 白名单例外）；禁 99% 注释。理由不是洁癖：注释会过期、没人读、无法强制，还会给 agent 一个「论证 quick fix 合理」的逃生口；lint 诊断则能在违规发生的那一刻把 agent 拉回根因（[5:24–6:08]、[8:18–9:35]）。
5. **timer 事故是「注释+复制」的复合失败。** Cursor 里一个零延时 `setTimeout` 修闪烁，被复制进共享模块，一个多月后变成 183 个定时器；每个都带着「为什么合理」的注释，最终 GC 抖动拖垮性能（[7:27]）。
6. **验证分为运行时与形式化两层，但都要求「证据可审」。** 运行时：feature map + 自定义 CLI + Chrome DevTools + 截图/录屏；形式化：TLA+ 查跨设备通知流、Lean 证明虚拟化库无闪烁/抖动、Bombadil 做 UI 性质测试。讲者明确说形式化「不是银弹」，只是又一层（[9:40–11:50]）。
7. **自动合并是地基的产物，不是起点。** 顺序是：lint 规则 → 清理旧模式 → 强化验证 → 才自动化。发版触发全应用 fuzz，发现问题就开修复 PR 并自动合入；前提是「代码库足够好，PR 默认就是合格的」，且自动合并的修复仍然继承 Dune 的约束、有工具可验证（[15:11–16:56]）。
8. **对我们仓库，最大的差距不是「没有验证」，而是「验证没有接在流水线上」。** 仓库里已有 **34 个 `verify.sh`、72 个 Godot smoke 脚本**，但 `task_dispatcher.py` 不执行它们、`git_publisher.py` 不检查它们、`task_monitor.py` 只看进程与状态。把「已写好的验收」变成「发布门禁」，是成本最低、收益最大的第一步（见 §9 P0-1）。

---

## 1. 材料与取证

| 项 | 内容 |
| --- | --- |
| 主视频 | B 站 BV1BQs86jEP9，UP ChHsich，2026-11-19，17:31；抓取时 3,721 播放 / 77 赞 / 204 收藏 / 22 转发（2026-12-09 08:20 CST） |
| 原视频 | YouTube `O_zcc6Xl12g`，AI Engineer 频道，2026-11-14，2,476,001 播放 / 35,456 赞（2026-12-09 抓取） |
| 官方材料 | AI Engineer talk 页：完整转写 + 逐页幻灯片文本 + 时间码；章节在 B 站与 YouTube 完全一致（0/123/300/416/580/650/711/812/911 秒） |
| 公开产物 | pstack 插件仓库（`github.com/cursor/plugins/tree/main/pstack`）：`no-comments`、`create-verification-skill`、`create-formal-verification-skill`、`statechart`、多条 `principle-*` 技能均实际存在 |
| 字幕取证 | `x/player/v2` 返回 `subtitles: []`；B 站为烧录双语字幕。用 ffmpeg 从 480p 流按秒抽 23 帧 → macOS Vision OCR（zh-Hans+en）→ 关键数字逐条比对；11,000 / 0.5% / 227 / 70% / 183 timers 等均与官方幻灯片一致 |
| 未做 | 不逐字转录；不搬运幻灯片图片；不把参考帧写入仓库；不做泛化行业调研（成本从简） |

**引用规则**：正文短引用每条 ≤25 字，均附时间码；转述与推断单独标注。

---

## 2. 团队与结果：哪些是数字，哪些是主张

### 2.1 数字清单

| # | 说法 | 视频/幻灯片原文（转述） | 时间码 | 类型 | 公开可核实？ |
| --- | --- | --- | --- | --- | --- |
| 1 | 团队 10 月合入 **10,926** 个生产 PR（约 11k） | 幻灯片柱状图：jun 809 / jul 1,784 / aug 4,203 / sep 5,648 / oct 10,926；五个月合计 23,370 | [13:30–13:40] | 主张（演讲者自述+幻灯片） | 否，公司内部数据 |
| 2 | 回滚率稳定在 **约 0.5%** | 「被回滚的 PR 占比……稳定在 0.5% 左右」 | [14:22–14:27] | 主张 | 否；且口径只计 revert（官方文章明确） |
| 3 | 讲者个人 10 月 **3,127** 个 PR（约 3,000） | 幻灯片柱状图：3 月 68 → 10 月 3,127；合计 10,732 | [0:47–1:00] | 主张 | 否 |
| 4 | 10 月约 **227 人**至少贡献 1 个 PR | 「10 月约 227 人」 | [14:06–14:10] | 主张 | 否 |
| 5 | 每天发一个稳定版 | 「约每天一个稳定版」 | [13:47–13:50] | 主张 | 否 |
| 6 | 注释从 **65,824 → 1,227** | 幻灯片两根柱 | [8:18] | 主张（幻灯片） | 否 |
| 7 | Cursor 定时器从 1 个到 **183 个**（9/9 → 10/3 → 10/17） | 幻灯片时间线 | [7:27] | 主张（幻灯片，案例发生在 Cursor） | 否 |
| 8 | 团队 lint 规则从 **7 → 167** 条（7/1 → 11/1） | 幻灯片阶梯图 7/17/38/90/139/149/157/167 | [9:28] | 主张（幻灯片） | 否 |
| 9 | **70% token 验证 / 20–30% 生成** | Cindy Sridharan 推文，11 月 5 日 | [11:51–12:22] | 第三方主张（幻灯片引用） | 推文为公开帖子；未独立抓取核验 |
| 10 | 讲者自己「大部分 token 用于验证」 | 「大部分 token 用于验证」 | [12:16–12:20] | 主张 | 否 |
| 11 | 花 **6 个月**才习惯这个节奏 | 「took me 6 months」 | [1:42–1:55] | 主张 | 否 |
| 12 | 启动/打字/开切换会话比发布时更快 | 「启动、打字、切换更快」 | [14:34–14:51] | 主张 | 否，无公开 benchmark |
| 13 | 「很多 PR 是睡着时合的」 | 「a lot of them in my sleep」 | [1:45–1:47] | 主张 | 否 |

### 2.2 能公开交叉验证的部分

- **演讲存在且内容可核对**：YouTube 官方频道、官方 talk 页完整转写与幻灯片文本。
- **方法对应的公开产物存在**：pstack 仓库中的 `no-comments`、`create-verification-skill`、`create-formal-verification-skill`、`statechart` 等技能，与演讲提到的做法一一对应。
- **身份自述**：演讲幻灯片标注 Lauren Tan / Principal Engineer / SpaceX；pstack README 自述曾在 Meta、Netflix、Cursor 工作、在 React 核心团队。
- **热度**：YouTube 约 247.6 万播放、3.5 万赞；B 站搬运约 3.7 千播放。

### 2.3 三个口径陷阱（容易被标题带偏）

1. **「11000 PR/月」≠ 每个月都 11000**：10 月是 10,926；6 月只有 809。它是加速后的峰值，不是稳态。
2. **「0.5% 回滚」≠ 0.5% 缺陷**：只统计被 revert 的 PR；在后续 PR 里修掉的 bug 不计入。它衡量的是「发布风险」，不是「正确率」。
3. **「70% token 验证」不是团队规定**：是 Cindy 的个人观察，Tan 说自己的体验一致；没有说团队按 70/30 做预算。**把它当方向，不要当 KPI 配额。**

---

## 3. 信任金字塔：把时间投在「会一直生效」的层

### 3.1 结构（倒金字塔，越往下成本越高）

```mermaid
flowchart TB
    A["codebase 代码库<br/>好 API / 架构 / 重构"] --> B["static analysis 静态分析<br/>lint / 类型 / 编译器 / 测试 / CI"]
    B --> C["verification 验证<br/>formal + runtime"]
    C --> D["prose 文字<br/>rules / skills / AGENTS.md"]
    D --> E["human review 人工审查（塔尖，成本最高）"]
    F["cost ↑ 越往下越贵"] -.-> E
```

- 前两层是**确定性的**：用代码本身「强迫 agent 默认做对的事」。
- 验证层回答两个问题：**重要性质是否成立**、**agent 是否理解了你的意图**。
- prose（规则/技能/AGENTS.md）只留给「仍需判断」的事；人审是最后一道，不是第一道（[2:03–2:59]）。

### 3.2 约束怎么写进代码：四个实例

| 约束 | 写法 | 效果 |
| --- | --- | --- |
| 不懂就别用 `useEffect` | 产品代码禁用；仅 Dune 框架 API 内部白名单可用 | 审查者不再需要逐次判断「这次 effect 是否合理」 |
| renderer 不能碰 main 代码 | 顶层目录 `electron-renderer/` 与 `electron-main/`；依赖图分析器 + lint 禁止互 import（**连类型也不行**，共享类型放 `shared/`） | 目录名本身给 agent 上下文；越界在检查层被拦 |
| 高频代码别分配内存 | 文件名 `tick.hot.ts` 即约定（讲者的副项目 tibo.dog） | 命名即文档，但可被 review 检查 |
| 反复出现的 review 意见 | 「每次纠正 agent，就加一条 lint 或从 API 上消灭问题」；规则数 7→167 | 同类问题不再进入人审 |

### 3.3 「code is memory」：花园隐喻

- agent 的输出取决于输入，**代码库是最大的输入**；仓库里的 workaround、废弃代码、反模式都会被下一个 agent 当作「既定模式」复制（[2:57–4:55]）。
- 讲者的比喻：代码库是花园，杂草（workaround）会在你发现前蔓延；所以「清理旧例子」和「加新规则」同等重要。
- 一句重要提醒：**「是的，你有时还是应该读代码」**（[4:49]）——不是因为不信任 agent，而是因为你保留的代码会变成下一个 agent 的教材。

---

## 4. 两条反直觉禁令与 timer 事故

### 4.1 禁 `useEffect`（产品代码）

- **理由**：`useEffect` 需要大量 nuance 才能用好，而「细微差别往往变成 slop」；agent 不擅长。团队直接在产品代码禁用，只在 Dune API 的少数位置放行（[5:24–6:08]）。
- **本质**：不是讨厌这个 API，而是**把「判断是否该用」从每次 review 变成一次性的架构决策**。
- **例外**：框架作者仍可在 API 内部实现需要 effect 的行为；产品 feature 的审查者不再需要判断某个 effect 是否值得例外。

### 4.2 禁 99% 注释

- **数字**：注释从 65,824（7/31）降到 1,227（演讲时）（[8:18]）。
- **四条理由**（按演讲顺序）：
  1. 会过期；
  2. 人根本不读「comment slop」；
  3. 给 agent 一个「因为难所以不做对的事」的逃生口；
  4. **不可强制执行**——「告诉下一个 agent 别这么做」听起来善意，但无法被信任。
- **替代品**：lint 诊断，错误信息直接指向根因，在违规发生的那一刻告诉 agent 怎么修（[8:56–9:08]）。
- **注意边界**：这是「99%」，不是「全部」；讲者没有说所有注释都有害，也没有给出保留 1% 的具体判据。

### 4.3 timer 事故：注释如何把 quick fix 变成模式

| 时间 | 事件 |
| --- | --- |
| 9 月 9 日 | Cursor 里一个零延时 `setTimeout` 修复闪烁；agent 备注「改动更小」 |
| 10 月 3 日 | 该写法被复制进共享模块 |
| 10 月 17 日 | 仓库里有 **183 个定时器**；每个都带着「为什么合理」的注释 |

- 机制：VS Code 的命令式风格与 React 的声明式风格冲突 → agent 用 timer 把冲突「推迟」而非解决 → 注释为每个 local patch 提供合理性 → 下一个 agent 看到的是「大家都这么写」。
- 后果：大量定时器快速创建/销毁 → major GC → 卡顿。注释解释了每个个体决策，却放过了整体的架构成本（[7:22–8:18]）。
- **对我们的直接映射**：worker 在 `result.md`/注释里「论证为什么这次可以跳过验证」是最危险的 slop 信号，应优先被检查脚本拦截，而不是被人审反复阅读。

---

## 5. 70% token 与验证栈：钱花在「证明它对」

### 5.1 数字的来龙去脉

- Cindy Sridharan（@copyconstruct）5 月 15 日：多个 AI 生成的 PR 带着 subtle bug 被合入，修复花了数天与大量人工验证。
- 11 月 5 日回访：接入验证流程后问题消失；**约 70% 日常 token 用于验证 patch，约 20–30% 用于生成**（[11:51–12:22]）。
- Tan：「这跟我的观察一致，我的大部分 token 也花在验证上。」
- **为什么现在可行**：这些验证手段并不新——单测、fuzz、形式化、性能测试都是「好软件工程」；过去贵在**写和维护**，agent 把这项成本打下来了，于是进入「软件测试的黄金时代」（[12:22–12:54]）。

### 5.2 运行时验证（runtime verification）

- 定义很朴素：**给 agent 一个能自己跑起来的应用，以及人类开发者也在用的调试工具**（如 Chrome DevTools Protocol）（[9:40–10:14]）。
- **feature map**：从用户视角列出「有哪些功能、用户怎么到达、什么能证明它工作」，相当于应用的站点地图；它给需求方与 agent 一套共同词汇（不用说「左边那个东西」）（[10:17–10:35]）。
- **自定义 CLI**：例如 `app aria-click --accessible-name "Settings"` → `app snapshot` → `app screenshot proof.png`；同一套 driver 可复用、可测试，省掉每次重新摸索怎么操作应用的 token（[10:36–10:48]）。
- **证据产物**：视频、截图、状态图、形式化证明成为 review 的主要对象；代码审查「收缩为看验证产物」（[9:52–9:58]）。

### 5.3 形式化验证（formal verification）

| 工具 | 用法 | 进展/边界 |
| --- | --- | --- |
| **TLA+** | 对跨设备、跨平台通知等关键用户流做模型检查，验证状态机规则在所有状态下成立 | 一次真实运行只覆盖一种可能，模型检查覆盖状态空间（[10:50–11:01]） |
| **Lean** | 为自研虚拟化库证明算法性质，检查闪烁/抖动类问题 | 证明的是算法性质；集成后的 UI 行为仍需运行时验证（[11:01–11:18]） |
| **Bombadil** | 属性化 UI 测试：按预期成立的性质驱动界面操作 | 已抓到几个 UI bug；早期实验（[11:35–11:48]） |

- 讲者原话定性：**「不是银弹」**，只是 agent 环境里的又一层（[11:18–11:35]）。
- 额外产物：pstack 的 `statechart` 技能把状态机从用户视角画出来，与视频/截图一起审，更容易发现「agent 理解错了下一步」的问题（[12:54–13:18]）。

### 5.4 验证预算的含义

- 不是「生成越少越好」，而是**验证必须被计入成本并可见**：如果只统计生成，就会误以为 agent 很便宜；真正的账在验证与返工。
- 与 0.5% 回滚率配合看：**发布风险低，不等于验证便宜**；讲者团队把大量 token 花在证明「可以合」。

---

## 6. 自动合并 / 回滚 / 人审的边界

### 6.1 发版外环（outer loop）

```mermaid
flowchart LR
    R["切新版本<br/>约每天一次"] --> P["自动创建 Cursor 项目"]
    P --> F["像真实用户一样 fuzz 整个 build"]
    F --> B["发现 bug"]
    B --> PR["为每个 bug 开修复 PR"]
    PR --> M["自动合并"]
    M --> R
    F -.->|继承| C["Dune 约束 + 验证工具 + 证据"]
    C -.-> M
```

- 触发链路：connectors / routines 启动 Cursor cloud agents；项目可编排数百到数千个 agent；发版就是其中一个 trigger（[16:07–16:21]）。
- 自动合并的理由：修复 PR 走的是同一条已修好的路——继承 Dune 限制、有运行时工具、有可审证据；「代码库足够好，PR 默认就是合格的」（[16:21–16:56]）。

### 6.2 人审收缩到哪里

- 大多数产品改动**不再需要深度人审**；review 的对象变成验证产物（视频、截图、状态图、证明）（[9:52–9:58]、[16:44–16:56]）。
- 但人审没有归零：讲者专门强调「有时还是要读代码」（[4:49]）；发版修复也需要 reviewer 能检查行为。
- **边界判断**：演讲举的自动合并例子是**发版 fuzz 产生的修复 PR**，但前文也说过 agent 可以合并「大多数自己的 PR」。演讲没有给出「哪些 PR 必须人审」的明确清单；可确定的边界是：**修复路径必须被约束覆盖、有验证工具、有可审证据**。

### 6.3 失败模式与限制（演讲明说或可推断）

| 限制 | 依据 | 对我们的含义 |
| --- | --- | --- |
| 0.5% 只计 revert | 官方文章原文；视频未展开 | 不能拿它当「缺陷率」宣传 |
| 形式化是早期实验、非银弹 | [11:18–11:35] | 不要为了「像 Grok Bot」硬上 TLA+/Lean |
| 6 个月才建立信任 | [1:42–1:55] | 地基是长期投入，不是一周配置 |
| Electron 有性能天花板 | [14:51–15:01] | 性能结论有适用边界 |
| 自动合并依赖代码库质量 | [16:44–16:50] | 先有 lint/API/验证，再谈 automerge |
| 未给出：误合并率、回滚自动化细节、验证成本绝对值 | 演讲未提 | 标【未提及】，不要补脑 |

---

## 7. 可验证性核对表

| 对象 | 来源 | 状态 |
| --- | --- | --- |
| 演讲标题/讲者/时长/章节 | YouTube 官方元数据 + talk 页 + B 站章节 | 【事实】已核对，三处章节一致 |
| 逐字内容与幻灯片数字 | talk 页 Markdown（含逐页幻灯片文本与时间码） | 【事实】已读取；本文引用均能在此定位 |
| B 站中文字幕数字 | 烧录双语字幕 OCR（23 帧） | 【事实】与官方幻灯片一致，时间码 ±1–2 秒 |
| 10,926 / 0.5% / 227 / 3,127 | 演讲与幻灯片 | 【主张】无公开数据源可交叉验证 |
| 65,824→1,227 / 183 timers / 7→167 lint | 幻灯片 | 【主张】无可公开复现的仓库 |
| 70% 验证 token | Cindy 推文（幻灯片引用） | 【第三方主张】推文公开但未独立抓取 |
| pstack 技能存在 | GitHub 仓库目录 | 【事实】已列出 `no-comments`、`create-verification-skill`、`create-formal-verification-skill` 等 |
| 「SpaceXSI / Grok Bot」组织与产品 | 演讲自述 + 幻灯片 | 【主张】按演讲陈述记录，未独立核实内部事实 |
| 视频热度 | YouTube/B 站抓取 | 【事实】抓取时点数据，会变化 |

---

## 8. 对照本仓库：结构相似，门禁未上锁

### 8.1 逐项对照

| 维度 | Grok Bot（演讲） | 本仓库现状 | 证据 |
| --- | --- | --- | --- |
| 约束位置 | 代码库/API/目录/lint，可强制执行 | 主要是 prose：CLAUDE.md、task JSON prompt、playbook 门禁表 | `docs/workflows/game-replication-playbook.md` §3.3 G0–G7 |
| 验收执行 | CI/验证 gates 在合并前跑 | `verify.sh` 有 34 个、smoke 72 个，但 dispatcher 不跑、publisher 不查 | `tools/task_dispatcher.py` 无 verify/usage 逻辑；`tools/git_publisher.py:74-121` 只 add/commit/push |
| 合并门禁 | 自动合并前有 lint/类型/验证 | 任务 done 后 git_publisher 直接推送；QA 是另一个任务，不阻塞发布 | `tools/task_routing.md` §6；`tools/task_monitor.py` 只看生命周期 |
| 任务粒度 | 一个月 10,926 个小 PR | 单任务常见 100–254M tokens；雾气线程 858M / 12 任务 / 10 轮 | `docs/cost-analysis/2026-12-deepseek-usage.md` §3–§5 |
| 验证预算 | 验证约占大头（Cindy 70%） | 98%+ 是上下文/缓存读取；没有按任务的 token/费用记录 | 同上 §1、§6.7 |
| 证据审查 | 视频/截图/状态图/证明是主要 review 面 | 媒体/截图要求写在 prompt 与 playbook，工具不校验 | `docs/task-routing.md` §5；dispatcher notify |
| 旧模式清理 | 先加 lint 再清理旧例子 | failed/WIP 工程与重复技术栈仍留在仓库；playbook §0.1 专门纠正跨项目数据混用 | playbook §0.1、§4 |
| 运行时验证 | feature map + 复用 CLI + DevTools | 有零散 probe（`pipeline_probe.gd`、`shadow_receive_probe.gd`）但无统一 feature map/CLI | 仓库 `tools/` 与各项目 `tools/` |
| 上下文 | 代码库是最大输入，尽量让代码自解释 | worker prompt 很长，context_paths 可能塞大量文档；主会话长期高上下文 | `task_dispatcher.py:265-286`；cost doc §5 |

### 8.2 我们其实已经有的（不用重造）

- **分层验收语言**：playbook 的 E0（逻辑）/E1（视觉）/E2（量化）与 G0–G7 门禁，思想和 Grok Bot 的「静态分析→运行时→形式化」一致，只是没被工具强制执行。
- **每项目 verify 脚本**：34 个项目已有 `tools/verify.sh`，覆盖 import、headless smoke、600 帧启动、真实 GPU 截图、性能矩阵（例如 `godot-pool-caustics/tools/verify.sh`）。
- **角色分离**：designer / art-director / artist / engineer / QA / red-team，避免实现者自审——这比「一个 agent 全包」更接近高信任流水线。
- **发布与回执**：dispatcher + git_publisher + cc-connect send 已经实现了「异步执行→结果回传→提交推送」的外环骨架。

### 8.3 我们比 Grok Bot 更难的地方

- **对象不同**：Grok Bot 是单一 Electron 产品 + TypeScript 生态，lint/类型/依赖图天然强；我们是 67 个 Godot/Web demo 的集合，视觉/性能/可玩性验收更依赖截图、视频、人工判读。
- **执行器不同**：对方是 Cursor cloud agents + 数百人贡献；我们是 3 个 deepseek-flash worker + 单机 macOS + 飞书单会话桥。
- **因此**：不要照搬 TLA+/Lean、99% 禁注释、每天 11k PR 这些**结果或重手段**；照搬它们的**机制与顺序**：约束进代码 → 清理旧模式 → 验证可审 → 再自动化。

---

## 9. 改造建议（P0–P2，8 条）

> 原则：**先接门禁，再谈自动化；先做小 PR，再谈并行规模。** 每条都给改动点、验收方式、收益/成本、对应视频机制。本文只给建议，不改代码。

### P0-1 · 把 verify 接进流水线（发布门禁）

- **改动点**：
  - task JSON 新增 `verify_cmd`（默认 `./tools/verify.sh`，可覆盖）与 `required_artifacts`（截图/GIF/MP4/结果 JSON 的 glob）。
  - `task_dispatcher.py` 在 worker 退出后、写 `done` 前执行 `verify_cmd`；失败 → `failed`/`needs_fix`，不进入 git 发布。
  - `git_publisher.py` 增加一道检查：`verify.json` 不存在或 `status != passed` 时拒绝 publish（可配置 `allow_unverified` 仅用于纯文档任务）。
  - `task_monitor.py` 报告「done 但未验证」的存量任务。
- **验收**：连续 10 个任务中，0 个未验证任务被发布；至少 1 个故意失败的任务被拦下并通知。
- **收益/成本**：直接复用已有 34 个 verify.sh；把「QA 另开任务」变成「发布前必过」。成本约 1–2 天工程 + 给缺脚本的项目补 verify。
- **对应视频**：静态分析/验证在合并前生效；0.5% 回滚的前提是门禁，而不是勇气。

### P0-2 · token 记账与预算（让验证成本可见）

- **改动点**：
  - dispatcher 从 `claude -p --output-format json` 的返回中解析 `usage`、`total_cost_usd`（字段以实际返回为准），写入 `result.json`；
  - `task_monitor.py` 汇总按任务/线程/角色的 token 与费用；
  - task JSON 增加软预算（如 `max_tokens`、`max_rounds`），超限时通知而不是静默继续。
- **验收**：任取一个任务能回答「花了多少 token、其中多少轮是返工」；雾气类线程能在第 2–3 轮触发预算告警。
- **收益/成本**：成本分析已指出 `result.json` 没有 usage 统计（§6.7）；改动小、杠杆大。让「验证预算 ≥ 生成预算」从口号变成可观测指标。
- **对应视频**：70% token 花在验证的前提是**知道 token 花在哪**；否则只会盲目加并行。

### P0-3 · 任务原子化 + 线程轮次上限

- **改动点**：
  - 一个任务只允许一个交付物、一个角色、一个主要目录；task JSON 增加 `deliverable`、`file_ownership`、`max_rounds`（默认 2–3）。
  - dispatcher/monitor 对「跨 3 个以上项目」「commit_paths 过多」「同一线程第 4 轮」发出告警/拒绝。
  - follow-up 优先拆成小任务（例如「只改色板」「只补 QA」），而不是把整包上下文再跑一遍。
- **验收**：单任务 token 中位数下降；同一线程不超过 3 轮；每个任务可独立回滚。
- **收益/成本**：直接针对 cost doc 的「上下文复利」与雾气 10 轮；主要是策略与少量校验代码。
- **对应视频**：一个月 10,926 个小 PR 的可回滚性，来自「小步 + 门禁」，不是「大步 + 祈祷」。

### P1-4 · 发布后自动巡检（outer loop 的本地版）

- **改动点**：
  - 新增 `tools/post_release_audit.py`（或扩展 task_monitor）：对最近发布的项目按顺序跑 `verify.sh` + smoke + 关键性能探针；
  - 失败时自动 enqueue 一个带上下文（日志、截图、commit）的修复任务；
  - 先「自动开任务」，暂不「自动合并」；等 P0-1 稳定后再考虑自动合入。
- **验收**：连续两周夜间巡检覆盖 ≥10 个项目；至少捕获 1 个回归并自动建单。
- **收益/成本**：复用 verify.sh；需要 cron/调度与去重。对应 Grok Bot 的「发版 → fuzz → 修复 PR」，但降级为「巡检 → 修复任务」。
- **对应视频**：外环自动化必须建立在内环稳定之上；「内环产 slop，自动化只会放大 slop」（[15:32–15:46]）。

### P1-5 · feature map + 可复用 CLI（运行时验证标配）

- **改动点**：
  - 每个活跃项目补 `docs/feature-map.md`：用户视角功能清单、如何到达、如何证明其工作（截图/状态/日志）。
  - 提供 `tools/cli` 或 Godot 驱动脚本：启动场景、模拟输入、快照状态、截图/录像；固定参数、可重复。
  - QA/美术/工程师共用同一套 driver，证据落到 `docs/shots/`。
- **验收**：新任务不再花大段时间「研究怎么跑起来」；同一功能可由不同角色用同一命令复现证据。
- **收益/成本**：一次性投入，长期省 token；直接对应视频里的 feature map + CLI。
- **对应视频**：[10:17–10:48]「共同词汇 + 可复用 driver + 可测试」。

### P1-6 · 把反复出现的 review 意见编码成检查

- **改动点**：
  - 建立全局 `tools/checks/` 或各项目 `checks/`，每条检查对应一次真实 review 意见（如：每单位 Node、平均 FPS 当性能、NEAREST 回退、跨项目复制素材、截图无 before/after）。
  - `verify.sh` 调用这些检查；新增模板：`docs/templates/review-to-check.md`（问题 → 检查方式 → 错误信息 → 例外）。
  - 每轮 QA/美术复评的 P0/P1 至少沉淀 1 条检查（能自动化的），不能自动化的写清判据。
- **验收**：连续 5 个任务没有重复出现同一 P0；lint/检查数量随任务增长。
- **收益/成本**：增量投入；对应视频里 7→167 的 lint 曲线。
- **注意**：不是把所有意见都变 lint；只做「可判定」的部分，判断类留给 rubric。

### P2-7 · prose 瘦身：规则能执行就别只写文档

- **改动点**：
  - 把「skills 行、媒体附件、README 效果展示、commit_paths 完整性」等硬规则从 prompt/文档移到 dispatcher 检查；
  - `CLAUDE.md`/`task-routing.md` 只保留判断类规则与索引；context_paths 默认最小集（父 result + brief + 当前证据）；
  - 禁止用注释/result 文字论证「本次跳过验证」；这类理由必须转为检查或明确例外。
- **验收**：worker prompt 体积下降；新成员按文档操作不会被漏项坑到；「未带 skills/未发媒体」为零。
- **收益/成本**：主要是编辑与检查脚本；对应「prose 是金字塔最窄的一层」与「注释不可强制执行」。
- **对应视频**：[2:43–2:56]、[8:18–9:35]。

### P2-8 · 目录/边界与「可信基线」注册表

- **改动点**：
  - 明确顶层边界：`game-tech/` 只做方案索引、`game-assets/` 只经 `import_asset.py` 进入项目、failed/WIP 项目在注册表中标注「不可作为模板」。
  - 增加一个轻量依赖/复制检查：禁止项目间相对路径 import；禁止把 failed 项目的代码整段拷进新项目。
  - 维护 `docs/baselines.md`：当前推荐基座（引擎版本、渲染路径、验证脚本、已知坑）。
- **验收**：新任务不再从 WIP/failed 工程复制模式；playbook §0.1 类「跨项目数据混用」不再发生。
- **收益/成本**：一次审计 + 持续维护；对应 ElectronRenderer/Main 的目录约束与「清理旧例子」。
- **对应视频**：[6:28–6:54]、[15:11–15:29]。

### 优先级汇总

| 优先级 | 建议 | 一句话收益 | 主要成本 |
| --- | --- | --- | --- |
| P0-1 | verify 接进发布门禁 | 34 个现成验收立刻生效 | 1–2 天 + 补脚本 |
| P0-2 | token 记账/预算 | 看见真实验证成本，能踩刹车 | 小改 dispatcher/monitor |
| P0-3 | 任务原子化/轮次上限 | 降低上下文复利与返工 | 策略 + 校验 |
| P1-4 | 发布后自动巡检 | 回归早发现，自动建单 | 中，复用 verify |
| P1-5 | feature map + CLI | 运行时验证可复用、省 token | 每项目一次 |
| P1-6 | review → 检查 | 同类 P0 不再复发 | 增量 |
| P2-7 | prose 瘦身 | 少而可执行的规则 | 编辑 |
| P2-8 | 边界/可信基线 | 防止复制 slop | 一次审计 |

---

## 10. 不要照搬：语境差异清单

| 演讲语境 | 本仓库语境 | 结论 |
| --- | --- | --- |
| 单一 Electron 产品，TypeScript 强类型 + 成熟 lint 生态 | 67 个 Godot/Web demo，GDScript/JS，视觉验收为主 | 优先做「可执行的验收脚本」，而不是追求 lint 规则数量 |
| Cursor cloud agents，数百贡献者 | 3 个 deepseek-flash worker，单机 + 飞书 | 先限并发/预算，再谈规模化 |
| 形式化验证有专职工程投入 | 单人/小团队，GPU 证据成本高 | TLA+/Lean 只用于真正高价值的算法点；多数项目用 smoke+性质测试 |
| 禁 99% 注释有框架/团队共识支撑 | 文档是协作主界面 | 不 literal 禁注释；改为「禁止用注释/文字为跳过验证辩护」 |
| 每天 11k PR 是六个月地基后的结果 | 单任务百 M token、10 轮迭代 | 先做小 PR 与门禁，不要先加并行 |

**可以照搬的三件事**：① 每次纠正 → 一条检查/一个 API 改动；② 验证产物成为 review 主界面；③ 先清理旧模式，再自动化。

---

## 11. 章节与时间码（B 站 = YouTube 章节）

| 时间 | 章节 | 本文对应 |
| --- | --- | --- |
| 0:00 | 把 slop 变成金子 | §2、§3.3 |
| 2:03 | 信任金字塔与代码库质量 | §3 |
| 5:00 | Dune 与可强制架构 | §3.2、§4.1 |
| 6:56 | lint 规则取代注释（含 timer 事故） | §4.2、§4.3 |
| 9:40 | 运行时验证与功能地图 | §5.2 |
| 10:50 | 形式化验证与 UI 测试 | §5.3 |
| 11:51 | token 花在验证上 | §5.1、§5.4 |
| 13:32 | PR 量与回滚率 | §2 |
| 15:11 | 先打地基，再建软件工厂 | §6、§9 |

> 时间码为 B 站视频章节（与 YouTube 完全一致）；引用位置经烧录字幕 OCR 核对，误差约 ±1–2 秒。

---

## 12. 来源

1. B 站视频：<https://www.bilibili.com/video/BV1BQs86jEP9>（UP ChHsich，2026-11-19；抓取 2026-12-09）。
2. YouTube 原视频：<https://www.youtube.com/watch?v=O_zcc6Xl12g>（AI Engineer，2026-11-14）。
3. 官方 talk 页（逐字稿/幻灯片/时间码）：<https://ai.engineer/talks/O_zcc6Xl12g-all-code-is-slop-except-mine>；Markdown：`…-all-code-is-slop-except-mine.md`。
4. pstack 插件仓库：<https://github.com/cursor/plugins/tree/main/pstack>（技能列表核对：`no-comments`、`create-verification-skill`、`create-formal-verification-skill`、`statechart` 等）。
5. Lauren Tan：<https://x.com/poteto>、<https://github.com/poteto>。
6. Cindy Sridharan 推文（幻灯片引用，2026-05-15 / 2026-11-05）：@copyconstruct；本文未独立抓取原帖，按幻灯片转述。
7. 本仓库证据：`tools/task_dispatcher.py`、`tools/git_publisher.py`、`tools/task_monitor.py`、`docs/task-routing.md`、`docs/workflows/game-replication-playbook.md`、`docs/cost-analysis/2026-12-deepseek-usage.md`。

---

## 附：本仓库统计口径

- `godot-*` 项目目录：67 个；含 `tools/verify.sh` 的项目：34 个；`smoke_*.gd`：72 个（2026-12-09 本地 `find` 统计，非台账数字）。
- dispatcher 默认并发 3（`CC_TASK_WORKERS`）、模型 `deepseek-flash`、`bypassPermissions`；无 `verify_cmd`/usage/预算字段（`tools/task_dispatcher.py:45-47`、`:287-300`）。
- git_publisher 仅按 `commit_paths` 执行 add/commit/push，无测试门禁（`tools/git_publisher.py:74-121`）。
- 费用数据引自 `docs/cost-analysis/2026-12-deepseek-usage.md`：16 天 worker 约 11.12B tokens；雾气线程 858M / 12 任务 / 10 轮；`result.json` 无 token 统计（§6.7）。
