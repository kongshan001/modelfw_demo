/**
 * 云开发环境配置。
 *
 * 使用步骤：
 * 1. 微信开发者工具 → 云开发 → 开通并创建环境（例如 ledger）。
 * 2. 复制环境的「环境 ID」（形如 ledger-1g2h3j4k），替换下面的占位符。
 * 3. 重新编译。未替换时页面会提示「云环境还没配置」，不会发起任何请求。
 *
 * 注意：这里只放环境 ID，不要放 AppSecret、密钥或任何私密凭证。
 */
const cloudEnvId = 'YOUR_CLOUD_ENV_ID';

module.exports = {
  cloudEnvId: cloudEnvId,
  // 仅用于前端输入提示，真正的金额校验在云函数 api/logic.js 中
  amountHint: '0.01 – 100,000,000'
};
