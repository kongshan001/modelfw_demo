# 鸿蒙应用分成速览 · HarmonyOS Revenue Share

> 一个可导入 DevEco Studio 的最小 ArkTS/ArkUI 工程 + 独立 HTML 预览 + 政策调研。
> **SOURCE ONLY / NOT BUILD-VERIFIED**：本机未安装 HarmonyOS SDK，工程未编译、未在鸿蒙设备运行；不要把它当成已上架应用。
> 官方来源访问日期：**2026-12-11**。非官方、非法律意见，以华为最新政策与签署协议为准。

---

## 效果展示

### 1280×720 预览（HTML）

![预览 1280×720](preview/preview-1280x720.png)

### 整页内容（政策表 + 结算条件 + 媒体口径 + 免责声明）

![整页预览](preview/preview-full.png)

### 交互演示：按类别筛选政策

![筛选演示 GIF](preview/demo.gif)

> 截图与 GIF 来自本机 Playwright + Chromium 渲染 `preview/index.html`，不是鸿蒙设备截图；HTML 预览已通过 0 console/page error 校验。

---

## 这个项目是什么

| 交付 | 路径 | 状态 |
| --- | --- | --- |
| 可导入的 ArkTS/ArkUI 工程 | `AppScope/`、`entry/`、`build-profile.json5`、`hvigorfile.ts`、`oh-package.json5` | **源码级**；未编译验证 |
| 政策数据（可更新） | `entry/src/main/ets/data/policy.ets` | 11 条政策/激励 + 6 条结算条件 + 4 条媒体口径 |
| 主页面 | `entry/src/main/ets/pages/Index.ets` | 中文 UI；官方链接可点击打开浏览器 |
| 独立 HTML 预览 | `preview/index.html` | 无外部 CDN；响应式；已用 Chromium 验证 |
| 政策报告 | [`../docs/harmonyos/分成政策-2026-12.md`](../docs/harmonyos/分成政策-2026-12.md) | 官方来源 + 日期 + 媒体口径边界 |
| 环境与上架指南 | [`../docs/harmonyos/环境与上架指南.md`](../docs/harmonyos/环境与上架指南.md) | macOS Intel 阻塞、方案、安装/签名/提交步骤 |

---

## 政策速览（2026-12，华为 : 开发者）

| 场景 | 中国大陆 | 海外适用地区 | 备注 |
| --- | --- | --- | --- |
| 游戏内购 / 数字内容 | **50 : 50** | **30 : 70** | 中国大陆游戏 IAP 是最大例外 |
| 非游戏 IAP（列明品类） | 30 : 70 | 30 : 70 | 教育类 20 : 80 |
| 付费应用（下载付费） | 30 : 70 | 30 : 70 | 教育类 20 : 80 |
| 非游戏自动续费订阅 | 标准档（不适用 85:15） | **开发者 85 : 华为 15** | 附件 A II/III/IV；自 2024-06-01 |
| 2022 激励（前 30 万美元/年） | 不适用 | **华为 15 : 开发者 85** | 超出后标准档；需申请/激活 |
| 广告变现 | IAA 游戏新用户专项 1:9（180 天，2026 下半年） | 优质三方媒体 30:70 / 20:80 | 基础分成以签约协议为准 |
| AppTouch 会员订阅 | 不涉及 | 华为 70 : 开发者 30 | 含 AppTouch 伙伴分成 |

**结算**：基数为 RSRA（含税价 − 折扣 − 增值税 − 退款 − 渠道费用）；按月结算；结算单通常次月 15 日；差异 3% 为对账分界；最低结算金额中国大陆 0 元、海外 ¥1,000。

**媒体口径（未获官方协议确认）**：
- “NEXT 商用首年游戏分成全额返还（截至 2025-10-21）”——媒体/历史，官方协议正文未检索到，窗口已过。
- “腾讯游戏抽成 10%–20%”——媒体未确认，不能当普遍标准。
- “海外前两年最高 85% / 抽成低至 15%”——二手口径；官方只确认订阅 85:15 与 2022 激励前 30 万美元 15:85。
- 中国大陆广告基础分成——商户协议只给公式，未公布统一百分比。

> 完整来源、页面更新时间与媒体/官方对照见 [`docs/harmonyos/分成政策-2026-12.md`](../docs/harmonyos/分成政策-2026-12.md)。

---

## 导入 DevEco Studio（环境就绪后）

> 前置条件（官方）：macOS x86 11–26、**8 GB RAM+**、**100 GB 磁盘+**；或 Windows 10/11 64 位、16 GB RAM+、100 GB 磁盘+。Intel Mac **没有本地模拟器**，需要 HarmonyOS 真机；模拟器仅 Apple Silicon/Windows。详见 [`docs/harmonyos/环境与上架指南.md`](../docs/harmonyos/环境与上架指南.md)。

1. 打开 DevEco Studio → `File > Open` → 选择本目录。
2. Sync；选择 `compatibleSdkVersion` 5.0.0(12) 或更高兼容版本。
3. 连接真机/可用模拟器，Run `entry`。
4. 点击任意「官方原文」按钮，应通过系统浏览器打开 `developer.huawei.com` 页面。
5. 正式上架前，把 `AppScope/app.json5` 的 `bundleName` `com.example.revenueshare` 改成你在 AGC 创建的唯一包名。

> 本工程按 API 12 语法编写；由于本机无 SDK，未做编译验证。若 IDE 报错，优先检查 SDK 版本、资源名与 API 兼容性。

---

## 更新政策数据

两处需要同步：

1. `entry/src/main/ets/data/policy.ets`：应用内数据（标题、比例、条件、来源 URL）。
2. `preview/index.html`：HTML 预览的对应条目。

更新原则：

- 每个数字必须能指向**官方 URL + 页面更新时间**；
- 媒体/二手口径放“媒体口径”区，不混入官方表格；
- 更新后重跑预览校验（见下）。

---

## 预览验证（本机实测）

```bash
node /Users/ks_128/verify_preview.mjs
```

最近一次结果：

| 检查 | 结果 |
| --- | --- |
| 页面标题 | 鸿蒙应用分成速览 · HTML 预览 |
| 政策条目 | 11 条 |
| 筛选（全部/游戏/应用/订阅/广告/激励） | 11 / 2 / 2 / 2 / 2 / 3，全部通过 |
| 官方链接 | 11 个 |
| console errors | **0** |
| page errors | **0** |
| failed requests | **0**（无外部 CDN/请求） |
| 截图 | `preview/preview-1280x720.png`（1280×720）、`preview/preview-full.png`（整页） |
| GIF | `preview/demo.gif`（960×540，3 s，6 帧，约 376 KB） |

---

## 本机阻塞（为什么没有“运行/上架”）

| 阻塞 | 实测 |
| --- | --- |
| 磁盘 | 根盘仅 **5.7 GB** 可用；官方要求 **100 GB** |
| 模拟器 | 官方：macOS 模拟器仅 **Apple Silicon**，Intel Mac 不支持 |
| 真机 | 未发现 Huawei/Honor USB 设备 |
| 账号/签名 | 未登录华为开发者账号；无发布证书/Profile |
| 结果 | **未安装 DevEco/SDK、未运行、未提交上架** |

可选方案：清理出 ≥100 GB + 真机；或换 Apple Silicon Mac / Windows PC；或咨询云调试。详见环境指南。

---

## 目录结构

```text
harmonyos-revenue-share-app/
├── AppScope/
│   ├── app.json5
│   └── resources/base/
│       ├── element/string.json
│       └── media/app_icon.png
├── entry/
│   ├── build-profile.json5
│   ├── hvigorfile.ts
│   ├── oh-package.json5
│   └── src/main/
│       ├── module.json5
│       ├── ets/
│       │   ├── entryability/EntryAbility.ets
│       │   ├── data/policy.ets
│       │   └── pages/Index.ets
│       └── resources/base/
│           ├── element/color.json
│           ├── element/string.json
│           ├── media/startIcon.png
│           └── profile/main_pages.json
├── preview/
│   ├── index.html
│   ├── preview-1280x720.png
│   ├── preview-full.png
│   └── demo.gif
├── build-profile.json5
├── hvigorfile.ts
├── oh-package.json5
├── .gitignore
└── README.md
```

---

## 官方来源（访问 2026-12-11）

- [华为应用市场联运服务协议](https://developer.huawei.com/consumer/cn/doc/doccenter-getting-started/hdc-agreement-20204-0000002735809104)（更新 2026-11-02）
- [华为开发者商户服务协议](https://developer.huawei.com/consumer/cn/doc/doccenter-getting-started/hdc-agreement-merchant-0000002765488435)（更新 2026-10-27）
- [鸿蒙应用开发者激励计划 2026](https://developer.huawei.com/consumer/cn/activity/harmonyos-incentive/2026)
- [鲸鸿动能激励政策（广告激励）](https://developer.huawei.com/consumer/cn/doc/doccenter-games/games-policy-ads-0000002430513337)（更新 2026-07-08）
- [优质媒体阶梯分成激励](https://developer.huawei.com/consumer/cn/doc/monetize/liuliangzhiliangfenchengjiangli-0000001412921257)（更新 2026-09-30）
- [2026 年 AppGallery 应用推广激励](https://developer.huawei.com/consumer/cn/doc/promotion/bp-jili-0000002504476484)（更新 2026-10-21）
- [下载与安装 DevEco Studio](https://developer.huawei.com/consumer/cn/doc/doccenter-deveco-studio/ide-software-install?docScope=all)（更新 2026-11-30）
- [模拟器使用环境](https://device.harmonyos.com/cn/docs/apiref/harmonyos-guides/ide-emulator-requirements)（更新 2026-11-11）

---

## 许可与边界

- 本工程代码、文案、图标、截图与 GIF 为本次任务原创；不包含任何第三方应用/游戏素材、Logo、参考帧或受版权保护的 UI。
- 官方政策文本仅做摘要与引用，版权归华为；引用处保留官方 URL 与更新时间。
- 本工程不构成华为官方应用，不代表华为立场；不构成法律/税务/财务意见。
- 未安装大 SDK、未登录账号、未提交上架；所有“可运行/可上架”结论均需在满足官方环境的机器上重新验证。
