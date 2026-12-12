const config = require('./config');
const api = require('./utils/api');

App({
  globalData: {
    openid: '',
    allowed: false
  },

  onLaunch() {
    if (!wx.cloud) {
      console.error('当前基础库不支持云开发，请在开发者工具中升级基础库');
      return;
    }
    const options = { traceUser: true };
    // 未填写环境 ID 时退回默认环境，方便开发者工具里调试；
    // 页面仍会提示先配置，避免把数据写到意料之外的环境。
    if (api.isEnvConfigured()) {
      options.env = String(config.cloudEnvId).trim();
    }
    wx.cloud.init(options);
  }
});
