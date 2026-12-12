const config = require('../config');

const PLACEHOLDER = 'YOUR_CLOUD_ENV_ID';

function isEnvConfigured() {
  const env = typeof config.cloudEnvId === 'string' ? config.cloudEnvId.trim() : '';
  return !!(env && env !== PLACEHOLDER && env.indexOf('YOUR_') !== 0);
}

function toReadableError(err) {
  const raw = (err && (err.errMsg || err.message)) || '未知错误';
  if (
    raw.indexOf('FunctionName parameter could not be found') >= 0 ||
    raw.indexOf('INVALID_ENV') >= 0 ||
    raw.indexOf('env not exists') >= 0 ||
    raw.indexOf('Environment not found') >= 0
  ) {
    return new Error('云环境或云函数未就绪：请确认已创建环境、填写 config.js，并部署 cloudfunctions/api');
  }
  if (raw.indexOf('collection not exists') >= 0) {
    return new Error('数据集合尚未创建：重新部署并调用一次云函数 api 即可自动创建');
  }
  if (raw.indexOf('timeout') >= 0 || raw.indexOf('TIME_LIMIT_EXCEEDED') >= 0) {
    return new Error('请求超时，请检查网络后重试');
  }
  if (raw.indexOf('cloud.init') >= 0 || raw.indexOf('Please call init') >= 0) {
    return new Error('云开发尚未初始化：请在 app.js 中检查 wx.cloud.init 是否执行');
  }
  return new Error('请求失败：' + raw);
}

/**
 * 调用唯一的云函数 api。
 * @param {string} action login | list | add | delete
 * @param {object} data   业务参数（不含 action）
 * @returns {Promise<object>} 云函数返回的 result（ok === true）
 */
function callApi(action, data) {
  if (!wx.cloud) {
    return Promise.reject(new Error('当前微信版本不支持云开发，请升级微信'));
  }
  if (!isEnvConfigured()) {
    return Promise.reject(new Error('云环境未配置：请在 miniprogram/config.js 填入云环境 ID'));
  }

  return wx.cloud.callFunction({
    name: 'api',
    data: Object.assign({ action: action }, data || {})
  }).then(
    function (res) {
      const result = res && res.result;
      if (!result || typeof result !== 'object') {
        throw new Error('云函数无返回：请确认 api 已成功部署');
      }
      if (!result.ok) {
        const err = new Error(result.message || '请求失败');
        err.code = result.code;
        throw err;
      }
      return result;
    },
    function (err) {
      throw toReadableError(err);
    }
  );
}

module.exports = {
  callApi: callApi,
  isEnvConfigured: isEnvConfigured
};
