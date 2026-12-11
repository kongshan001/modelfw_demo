/**
 * 华为应用市场 / AppGallery 公开分成政策摘要
 *
 * 访问日期：2026-12-11
 * 口径：除特别标注外，比例均为「华为 : 开发者」；基数为 RSRA（收入分成总额）。
 * 来源：华为开发者联盟官方页面（协议 / 激励政策 / 活动页）。
 * 注意：本文件仅作信息展示，不构成法律意见；以华为最新政策与已签署协议为准。
 */

export const ACCESS_DATE: string = '2026-12-11';

export interface PolicyItem {
  id: string;
  category: string;
  title: string;
  ratio: string;
  condition: string;
  source: string;
  url: string;
  kind: string;
}

export interface NoteItem {
  id: string;
  title: string;
  detail: string;
}

export const POLICY_ITEMS: PolicyItem[] = [
  {
    id: 'game-iap-cn',
    category: '游戏',
    title: '游戏内购 / 数字内容（中国大陆）',
    ratio: '华为 50% : 开发者 50%',
    condition: '应用内购买的数字内容与服务；按 RSRA 计算；中国大陆标准档。',
    source: '《华为应用市场联运服务协议》§3.4 · 更新 2026-11-02',
    url: 'https://developer.huawei.com/consumer/cn/doc/doccenter-getting-started/hdc-agreement-20204-0000002735809104',
    kind: '官方'
  },
  {
    id: 'game-iap-intl',
    category: '游戏',
    title: '游戏内购 / 数字内容（中国大陆以外）',
    ratio: '华为 30% : 开发者 70%',
    condition: '其他国家或地区；按 RSRA 计算；标准分成比例。',
    source: '《华为应用市场联运服务协议》§3.4 · 更新 2026-11-02',
    url: 'https://developer.huawei.com/consumer/cn/doc/doccenter-getting-started/hdc-agreement-20204-0000002735809104',
    kind: '官方'
  },
  {
    id: 'non-game-iap',
    category: '应用',
    title: '非游戏应用内购 / 数字内容',
    ratio: '华为 30% : 开发者 70%',
    condition: '影音娱乐、工具、社交等列明品类；教育类为 20%:80%。',
    source: '《华为应用市场联运服务协议》§3.4 · 更新 2026-11-02',
    url: 'https://developer.huawei.com/consumer/cn/doc/doccenter-getting-started/hdc-agreement-20204-0000002735809104',
    kind: '官方'
  },
  {
    id: 'paid-app',
    category: '应用',
    title: '付费应用（下载付费）',
    ratio: '华为 30% : 开发者 70%',
    condition: '游戏与非游戏列明品类；教育类 20%:80%；中国大陆与海外同档。',
    source: '《华为应用市场联运服务协议》§3.4 · 更新 2026-11-02',
    url: 'https://developer.huawei.com/consumer/cn/doc/doccenter-getting-started/hdc-agreement-20204-0000002735809104',
    kind: '官方'
  },
  {
    id: 'subscription',
    category: '订阅',
    title: '自动续费订阅（非游戏 · 海外适用地区）',
    ratio: '开发者 85% : 华为 15%',
    condition: '仅非游戏、自动续费订阅商品；适用附件 A 第 II/III/IV 部分国家或地区；自 2024-06-01 起；不再扣支付渠道费。',
    source: '联运协议 §3.4.3 / 附件 C §5 · 更新 2026-11-02',
    url: 'https://developer.huawei.com/consumer/cn/doc/doccenter-getting-started/hdc-agreement-20204-0000002735809104',
    kind: '官方'
  },
  {
    id: 'incentive-2022',
    category: '激励',
    title: '2022 激励计划（海外）',
    ratio: '前 30 万美元/年：华为 15% : 开发者 85%',
    condition: '按开发者账号组汇总自然年 RSRA；超出 30 万美元后恢复标准比例；不再扣渠道费；适用附件 A 第 II/III/IV 部分国家或地区；持续有效（除非终止）。',
    source: '联运协议 附件 C §4 · 更新 2026-11-02',
    url: 'https://developer.huawei.com/consumer/cn/doc/doccenter-getting-started/hdc-agreement-20204-0000002735809104',
    kind: '官方激励'
  },
  {
    id: 'apptouch',
    category: '订阅',
    title: 'AppTouch 会员订阅（海外）',
    ratio: '华为 70% : 开发者 30%',
    condition: '仅海外；华为比例含 AppTouch 平台合作方分成；不参与附件 C 激励计划。',
    source: '《华为应用市场联运服务协议》§3.4 表 · 更新 2026-11-02',
    url: 'https://developer.huawei.com/consumer/cn/doc/doccenter-getting-started/hdc-agreement-20204-0000002735809104',
    kind: '官方'
  },
  {
    id: 'ad-intl',
    category: '广告',
    title: '广告变现：非中国大陆优质三方媒体',
    ratio: '<1M/日 30:70；≥1M/日 20:80',
    condition: '华为:开发者（页面表格未标注方向）；超出日均 1M 部分再 +10% 分成；需接入 ≥30 天、月流量质量 ≥98 分、展示率 ≥30%、无违规；激励期至 2026-12-31。',
    source: '鲸鸿动能《优质媒体阶梯分成激励》· 更新 2026-09-30',
    url: 'https://developer.huawei.com/consumer/cn/doc/monetize/liuliangzhiliangfenchengjiangli-0000001412921257',
    kind: '官方'
  },
  {
    id: 'ad-iaa',
    category: '广告',
    title: '广告变现：IAA 游戏新用户专项（中国大陆）',
    ratio: '华为 10% : 开发者 90%',
    condition: '2026-07-01 至 12-31；经鲸鸿动能竞价广告买量带来的 IAA 新用户，其游戏内广告变现收入；持续 180 天，到期恢复基础分成。',
    source: '鲸鸿动能激励政策（广告激励）· 更新 2026-07-08',
    url: 'https://developer.huawei.com/consumer/cn/doc/doccenter-games/games-policy-ads-0000002430513337',
    kind: '官方激励'
  },
  {
    id: 'cash-2026',
    category: '激励',
    title: '鸿蒙应用开发者激励计划 2026（现金）',
    ratio: '热门 1 万元/个；新应用 3000 元/个*',
    condition: '*3000 元/个来自官方 FAQ/攻略摘要，本次论坛页未能直接渲染（可能需登录），以活动页为准。热门应用含游戏；单个开发者上限 100 万元；报名 2026-04-15 至 12-25；上架 2026-03-12 至 12-31；先到先得。',
    source: '华为开发者联盟活动页 / 现金激励文档 · 访问 2026-12-11',
    url: 'https://developer.huawei.com/consumer/cn/activity/harmonyos-incentive/2026',
    kind: '官方激励'
  },
  {
    id: 'promo-2026',
    category: '激励',
    title: 'AppGallery 应用推广激励 2026（投放返利）',
    ratio: '首投 1 万 → 5 万；返利 25%',
    condition: '中国大陆注册并推广；HarmonyOS 5.0 及以上应用/游戏（不含元服务）；2026 全年；激励金不可提现、有有效期。属于投放返利，不是流水分成。',
    source: '2026 年 AppGallery 应用推广激励 · 更新 2026-10-21',
    url: 'https://developer.huawei.com/consumer/cn/doc/promotion/bp-jili-0000002504476484',
    kind: '官方激励'
  }
];

export const SETTLEMENT_NOTES: NoteItem[] = [
  {
    id: 'rsra',
    title: 'RSRA 是分成基数',
    detail: 'RSRA = 用户支付的含税价 − 折扣 − 适用增值税 − 退款 − 渠道费用。自 2022-01-01 起，适用标准分成或 2022 激励计划时，华为在计算 RSRA 时不再扣除渠道费用（适用附件 A 第 II/III/IV 部分国家或地区）。'
  },
  {
    id: 'cycle',
    title: '结算周期',
    detail: '每一日历月为一个结算周期，以北京时间计算。非话费渠道订单在次月出结算单；话费渠道订单再顺延一个月。'
  },
  {
    id: 'statement',
    title: '结算单与对账',
    detail: '华为通常在每个结算周期第 15 天发送上一周期结算单。差异未达结算款 3% 时以华为数据为准；达到 3% 可在收到结算单后 15 个日历日内提出异议。'
  },
  {
    id: 'minimum',
    title: '最低结算金额',
    detail: '中国大陆最低结算金额为 0 元人民币；中国大陆以外为 ¥1,000。未达到则顺延；累计半年仍未达到，则每半年结算一次。'
  },
  {
    id: 'payment',
    title: '付款与税费',
    detail: '确认结算单后 30 个日历日内付款（需开票的，为收到合规发票后 30 日）。适用增值税、预提税、个人所得税等按税法代扣代缴。'
  },
  {
    id: 'merchant',
    title: '开通商户服务',
    detail: '结算前需在华为开发者联盟开通商户服务，维护收款账户、税务信息与联系人信息；未开通将无法接收分成或激励款。'
  }
];

export const MEDIA_NOTES: NoteItem[] = [
  {
    id: 'first-year-return',
    title: '「NEXT 商用首年游戏分成全额返还」',
    detail: '媒体（GameLook 等）报道：2025-10-21 前上架并验收的鸿蒙游戏可享首年华为分成全额返还。官方协议正文未检索到该条款，且该时间窗口已过；不应作为当前政策依据。'
  },
  {
    id: 'tencent-rate',
    title: '「腾讯游戏抽成降至 10%–20%」',
    detail: '媒体报道，双方未公开确认具体比例；属于头部厂商商务议价，不能作为面向所有开发者的普遍标准。'
  },
  {
    id: 'overseas-85',
    title: '「海外前两年开发者最高拿 85% / 抽成低至 15%」',
    detail: '二手报道口径。官方现行协议可确认的是：非游戏自动续费订阅 85:15；2022 激励计划前 30 万美元/年 15:85；不存在面向所有开发者的统一 15% 抽成。'
  },
  {
    id: 'ad-base',
    title: '广告基础分成比例',
    detail: '《华为开发者商户服务协议》只给出结算公式（扣除渠道/返点成本、平台损耗费后按约定比例分成），未公布中国大陆广告变现的统一基础百分比；以签约协议与后台为准。'
  }
];
