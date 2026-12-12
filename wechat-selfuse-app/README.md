# 我的台账 · 自用微信小程序（云开发 CloudBase）

> **状态：源码级交付 · NOT RUN IN WECHAT / 待用户在开发者工具中部署验证。**
>
> 本工程没有登录微信开发者工具、没有创建云环境、没有部署云函数、没有真机运行、没有提交审核。
> 只使用 AppID `wxd918ed02c6c0cb2d`；**不包含 AppSecret、密钥或第三方素材**。

一个只给自己（也可以加家人）用的极简台账：**收入 / 支出 / 分成 / 其他**，手机随时记录，数据存进你自己的微信云开发环境。后端不跑在本地电脑上，不需要把电脑暴露到公网。

## 效果展示

> 以下为同款 UI 的**浏览器预览**（mock 数据，390×844），不是微信真机截图；真机效果待部署后验证。

![台账首屏：汇总 + 记一笔 + 记录列表](docs/shots/preview-ledger-390.png)

![记录列表：类型、日期、备注与删除入口](docs/shots/preview-records-390.png)

![未授权状态：展示 openid 与设置提示](docs/shots/preview-auth-390.png)

![交互演示：新增一笔、删除、汇总联动](docs/shots/preview-demo.gif)

原始录屏：[preview-demo.webm](docs/shots/preview-demo.webm)（6.9s，390×844）

## 功能

- **本期汇总**：收入、支出、分成、结余（收入 + 分成 − 支出）；「其他」单独计数，不计入结余。
- **记一笔**：类型（收入 / 支出 / 分成 / 其他）、标题、金额、日期、备注；金额按「分」存储，避免浮点误差。
- **记录列表**：按创建时间倒序；显示类型、日期、备注；删除前有确认弹窗。
- **下拉刷新 / 重试**：网络或配置变化后可重新拉取。
- **白名单默认拒绝**：第一次运行会显示当前微信的 openid，复制后填入云函数环境变量 `ALLOWED_OPENIDS` 才能读写。
- **owner 隔离**：列表与删除都按服务端拿到的 `_openid` 过滤；不能读写别人的记录。
- **中文、移动端、原生组件**：不引第三方 UI 库、不引 CDN。
- **设置指南页**：从创建云环境到体验版/发布的完整步骤与常见问题。

## 目录结构

```text
wechat-selfuse-app/
├── project.config.json          # AppID / miniprogramRoot / cloudfunctionRoot / libVersion
├── miniprogram/
│   ├── app.js / app.json / app.wxss / sitemap.json
│   ├── config.js                # cloudEnvId 占位：YOUR_CLOUD_ENV_ID
│   ├── utils/api.js             # wx.cloud.callFunction({ name: 'api' }) 封装
│   ├── utils/format.js          # 金额/日期/汇总格式化
│   └── pages/
│       ├── index/               # 我的台账：汇总、新增、列表、删除、下拉刷新
│       └── guide/               # 设置指南：云环境、部署、白名单、体验版、隐私
├── cloudfunctions/api/
│   ├── index.js                 # 单云函数：login / list / add / delete
│   ├── logic.js                 # 纯校验逻辑（不依赖微信云，可直接测试）
│   ├── logic.test.js            # Node 测试：白名单/金额/类型/日期/owner 隔离
│   └── package.json             # wx-server-sdk
├── preview/
│   ├── index.html               # 同款 UI 的 mock 预览（无外链/CDN）
│   └── check.mjs                # Playwright 验收：截图 + 交互 + 0 console error
└── docs/
    ├── shots/                   # 390×844 截图、GIF、录屏、preview-check.json
    └── 验证记录.md              # 真实执行过的命令与结果
```

## 架构

```text
小程序页面（miniprogram/pages）
  │  用户操作
  ▼
utils/api.js ── wx.cloud.callFunction({ name: 'api' })
  │
  ▼
云函数 api（cloudfunctions/api/index.js）
  │  cloud.getWXContext().OPENID  ← 微信注入，前端伪造无效
  │  process.env.ALLOWED_OPENIDS  ← 空 = 默认拒绝
  ▼
云数据库 records
     每条记录带 _openid；list/delete 都按 _openid 过滤
```

- **没有本地后端**：云函数和数据库都在腾讯云 CloudBase，手机在外网也能用。
- **没有 AppSecret**：云函数用 `cloud.getWXContext()` 拿 openid，不需要 `code2Session` 和 AppSecret。
- **不需要配置 request 合法域名**：`wx.cloud.callFunction` 不走 `wx.request` 的域名校验；「域名检查」提示不适用于云函数。

## 快速开始（约 15–30 分钟）

> 需要：微信开发者工具（已装 2.01.2510280）、AppID `wxd918ed02c6c0cb2d`、一个可登录的微信开发者账号。
> 云环境创建与登录必须由你本人完成；本仓库没有代替你登录或部署。

### 1. 导入项目

微信开发者工具 →「导入项目」→ 选择本目录 `wechat-selfuse-app`。
AppID 已写在 `project.config.json`，不需要填 AppSecret。

> `libVersion` 配置为 `3.11.3`。如果你的开发者工具提示该基础库不存在，在「详情 → 本地设置」切换为工具提供的稳定版本即可；本工程只用了 `wx.cloud`、picker、input 等基础能力。

### 2. 开通云开发并创建环境

工具栏点「云开发」→ 开通 → 新建环境（例如 `ledger`）。
套餐与免费额度以你开通时页面显示的**当前套餐**为准；个人自用数据量很小，通常远低于免费额度，但不承诺永久免费。

创建完成后，复制环境的「环境 ID」（形如 `ledger-1g2h3j4k`）。

### 3. 填写 cloudEnvId

打开 `miniprogram/config.js`：

```js
// 把
cloudEnvId: 'YOUR_CLOUD_ENV_ID'
// 改成
cloudEnvId: 'ledger-1g2h3j4k'
```

保存并重新编译。只填环境 ID，**不要**填 AppSecret 或任何密钥。

### 4. 部署云函数 api

开发者工具文件树 → 右键 `cloudfunctions/api` →「上传并部署：云端安装依赖」。
首次部署会安装 `wx-server-sdk`。运行时使用控制台默认的 Node.js 版本即可；本工程只调用 `cloud.init` / `database` / `getWXContext` 等基础 API。

### 5. 先运行一次，拿到自己的 openid

编译打开首页。此时 `ALLOWED_OPENIDS` 还是空的，**默认拒绝**所有数据操作，页面会显示：

> 这个微信还不在白名单
> 我的 openid（点击复制）

这是预期行为：先拿到 openid，才能把它配进白名单。点一下复制。

### 6. 配置 ALLOWED_OPENIDS

云开发控制台 → 云函数 → `api` → 版本与配置 → 环境变量 → 新增（不同工具版本菜单名可能略有差异，找到「环境变量」即可）：

```text
ALLOWED_OPENIDS = oX1a2b3c4d5e6f7g8h9i0j
```

- 多个微信（例如家人）用**英文逗号**分隔：`oX1...,oX2...`
- 保存后等 10–30 秒，回到首页点「重试」（必要时重新进入页面）。
- 若仍不生效：重新部署一次 `api`，再试。
- 白名单只影响数据读写；`login` 始终返回 openid，方便你查看并加入。

### 7. 验证数据

成功进入台账后：

1. 新增一笔（例如收入 12.50）→ 列表与汇总应更新。
2. 删除刚新增的记录 → 确认弹窗 → 列表与汇总应回落。
3. 云开发控制台 → 数据库 → 应看到 `records` 集合。

`records` 集合会在首次 list/add 时自动创建；如果自动创建失败，在控制台手动新建集合 `records` 再试。
记录变多后，建议为 `records` 建 `_openid + createdAt` 组合索引（控制台若有索引建议，按提示创建即可）。

### 8. 体验版：手机上随时用

1. 开发者工具点「上传」。
2. 打开 [mp.weixin.qq.com](https://mp.weixin.qq.com) → 管理 → 版本管理 → 把开发版本「选为体验版」。
3. 在成员管理里把自己（和需要的家人）加为体验成员。
4. 手机微信扫体验版二维码。

体验版**不需要提交审核**，适合自用；二维码和体验成员由你的小程序账号控制。电脑关机不影响手机使用。

### 9. 可选：正式发布

如果希望长期稳定、不依赖体验版名额，可在公众平台提交审核并发布。
个人主体可以发布多数工具类小程序，但能力有限：**不能接入微信支付、不能配置业务域名**，部分类目需要资质，也不能使用直播等企业能力。本台账不涉及支付，通常够用；具体以公众平台当前类目与审核规则为准。
若提审时要求「用户隐私保护指引」，按实际能力勾选；本工程只可能涉及剪切板写入（复制 openid），不采集手机号、位置、相册等。

## 云函数 API 合约

所有请求：`wx.cloud.callFunction({ name: 'api', data: { action, ... } })`
统一返回：`{ ok: true, ... }` 或 `{ ok: false, code, message, field? }`

| action | 参数 | 白名单 | 行为 |
| --- | --- | --- | --- |
| `login` | — | 不需要 | 返回 `{ openid, allowed }`；未授权也能看到 openid |
| `list` | — | 必须 | 仅返回 `_openid == 当前 openid` 的记录，按 `createdAt` 倒序，单次最多 500 条 |
| `add` | `type,title,amount,date,note` | 必须 | 服务端校验；写入 `_openid` 与 `serverDate`；`amount` 以元传入，存为整数分 |
| `delete` | `id` | 必须 | `where({ _id: id, _openid: openid })`，只能删自己的 |

错误码：`NOT_ALLOWED` / `INVALID_INPUT` / `NOT_FOUND` / `UNKNOWN_ACTION` / `INTERNAL`。

### 数据模型（集合 `records`）

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| `_openid` | string | 服务端写入，客户端伪造无效 |
| `type` | string | `income` / `expense` / `share` / `other` |
| `title` | string | 1–40 字 |
| `amountFen` | integer | 单位分；0.01–100,000,000 元；最多两位小数 |
| `date` | string | 严格 `YYYY-MM-DD`，2000–2100 的真实日历日期 |
| `note` | string | 0–100 字，可空 |
| `createdAt` | serverDate | 服务端时间 |

汇总规则：`结余 = 收入 + 分成 − 支出`；`其他` 只计数，不计入结余。
列表单次上限 500 条，汇总按本次加载到的记录计算；个人自用足够，超出时可加分页或归档。

## 安全与隐私

- **不存 AppSecret**：工程里没有、也不需要 AppSecret；如果看到任何要求把 AppSecret 写进小程序的教程，不要照做。
- **默认拒绝**：`ALLOWED_OPENIDS` 为空时，list/add/delete 一律拒绝。
- **服务端校验**：类型、标题、金额、日期、备注全部在云函数 `logic.js` 校验；前端校验只是体验优化。
- **owner 隔离**：写入时覆盖 `_openid`，读取与删除都带 `_openid` 条件，不能访问别人的记录。
- **数据位置**：只存在你自己账号下的 CloudBase 环境；没有第三方统计 SDK、没有外链 CDN。
- **日志**：云函数只在异常时记录 action 与错误消息，不打印账目内容。
- **备份**：重要账目请定期在云开发控制台导出，或后续加一个导出云函数。
- **openid 不是密钥**：它是微信给你的应用内标识；但 `ALLOWED_OPENIDS` 里的真实值仍建议只保存在云函数环境变量中，不要提交到公开仓库。

## 为什么不用 localhost / 本地电脑

- 手机在外网访问不到你电脑的 `localhost`；要做端口映射会引入公网暴露、IP 变化、电脑休眠、证书与防火墙问题。
- 云开发把数据库和函数放在腾讯云，手机随时可用；电脑关机不影响。
- 云函数调用不需要 request 域名配置；如果以后用 `wx.request` 调自建 API，才需要配置服务器域名和 HTTPS。

## 费用说明

- CloudBase 的免费额度、按量计费与套餐内容**以开通页面当前显示为准**，本文不写死数字。
- 个人自用（每天几笔到几十笔）的资源占用很小，通常落在免费额度内；如果长期大量使用，按控制台账单为准。
- 建议在云开发控制台关注资源使用与告警；不需要时可在控制台删除环境，避免继续计费。

## 测试与验证（真实执行）

环境：macOS + Node v22.19.0 + Playwright 1.61.1（Chromium 149）+ ffmpeg 8.0.1。

```bash
cd wechat-selfuse-app
node cloudfunctions/api/logic.test.js          # 28 checks → LOGIC_TEST_OK checks=28
find . -name '*.js' -not -path './node_modules/*' -print0 | xargs -0 -n1 node --check   # 全部通过
node -e "JSON.parse(...)"                      # project.config / app / sitemap / package.json 全部通过
node preview/check.mjs                         # 17 断言，0 console/page error，0 外部请求
```

- 逻辑测试：28 项通过（默认拒绝、精确匹配、类型、标题、金额边界、闰日、备注、owner 隔离、汇总）。
- 预览：390×844，17 项断言通过；新增/删除/重置/未授权状态均验证；0 外部请求。
- 截图：`docs/shots/preview-ledger-390.png`（139 KB）、`preview-records-390.png`（127 KB）、`preview-auth-390.png`（160 KB）。
- GIF：`preview-demo.gif`（2.3 MB，6.58s，360×780，12 fps）；原始 webm 508 KB。
- 详细记录：[docs/验证记录.md](docs/验证记录.md)；原始结果：[docs/shots/preview-check.json](docs/shots/preview-check.json)。

### 未执行（NOT RUN IN WECHAT）

以下必须由你在开发者工具中完成，本仓库没有声称已通过：

- [ ] 微信开发者工具编译 / 预览（需登录）
- [ ] 创建云环境、填写真实 `cloudEnvId`
- [ ] 部署 `cloudfunctions/api`
- [ ] 真机/体验版运行，实际拿到 openid 并配置 `ALLOWED_OPENIDS`
- [ ] 提交审核 / 发布

WXML/WXSS 未经过微信编译器；浏览器预览是 HTML 近似还原，不是微信渲染结果。

## 常见问题

**Q：页面提示「该微信不在白名单」/ `NOT_ALLOWED`？**
复制首页显示的 openid，按第 6 步加入云函数环境变量 `ALLOWED_OPENIDS`（英文逗号分隔），保存后点重试。

**Q：提示云环境未初始化 / 环境不存在 / `INVALID_ENV`？**
检查 `config.js` 是否填了正确的环境 ID、环境是否已创建、云函数是否部署在同一个环境。

**Q：提示 `FunctionName parameter could not be found` / 云函数无返回？**
`api` 还没部署成功，或部署到了另一个环境。右键 `cloudfunctions/api` 重新「上传并部署：云端安装依赖」。

**Q：提示集合不存在 / `collection not exists`？**
重新部署并调用一次，函数会尝试自动创建 `records`；也可以在云开发控制台手动新建集合 `records`。

**Q：修改了环境变量但没生效？**
等 10–30 秒再点重试；必要时重新部署一次 `api`。云函数新实例才会稳定读取新环境变量。

**Q：需要配置服务器域名 / 业务域名吗？**
用 `wx.cloud.callFunction` 不需要 request 合法域名；只有 `wx.request` 之类的网络请求才需要。「域名检查」提示不适用于云函数。

**Q：换手机 / 多个设备怎么办？**
同一个微信在不同设备上 openid 相同，数据自动同步；不同微信需要分别加入白名单。

**Q：数据超过 500 条怎么办？**
当前 list 单次最多 500 条，个人自用足够；超出时可在云函数里加 `skip/limit` 分页，或加导出/归档功能。

**Q：电脑关机后手机还能用吗？**
可以。云函数和数据库都在腾讯云，电脑只用于开发和上传体验版。

**Q：这个能商用/多人协作吗？**
这是个人自用设计：所有白名单 openid 共享同一个账本（通过 `_openid` 隔离的是「每个微信自己的记录」）。如果要做多人共享同一账本、角色权限、微信支付，需要重新设计数据模型并升级主体能力。

## 以后扩展 / 改用途

- **改类型名称或增删类型**：保持三处一致——`cloudfunctions/api/logic.js` 的 `TYPES` 与校验、`miniprogram/utils/format.js` 的 `TYPE_META`（标签/正负号/是否计入结余）、`miniprogram/pages/index/index.js` 的 `TYPES`（表单选项）。改完重新部署云函数并重新编译。
- 按月份筛选、分类标签、预算与超支提醒。
- 导出 CSV / 备份到自己的网盘（新增一个导出 action）。
- 多人共享账本：把 `_openid` 从 owner 改为账本成员，增加 `ledgerId` 与邀请机制。
- 加图标/主题：仍建议使用原生组件与自绘 CSS，不引第三方 UI 库。

## 许可与素材

- 代码为原创，无第三方 UI 库、无外链 CDN、无第三方图片/字体文件。
- 页面使用系统字体（PingFang SC / Songti SC 等），随系统提供。
- 预览截图/GIF 均为本项目页面自身的截图，不含他人版权素材。

## 你接下来需要做的 3 步

1. **导入 + 建环境**：用开发者工具导入 `wechat-selfuse-app`，开通云开发并创建环境，把环境 ID 填进 `miniprogram/config.js`。
2. **部署 + 白名单**：部署 `cloudfunctions/api`，编译运行一次并复制页面显示的 openid，加入云函数环境变量 `ALLOWED_OPENIDS`，点重试确认能新增/删除。
3. **手机上用**：上传版本 → 公众平台设为体验版 → 手机扫码；稳定自用后再考虑是否需要提交审核发布。
