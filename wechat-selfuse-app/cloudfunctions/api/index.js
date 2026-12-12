'use strict';

const cloud = require('wx-server-sdk');
const logic = require('./logic');

cloud.init({ env: cloud.DYNAMIC_CURRENT_ENV });

const db = cloud.database();
const MAX_LIST = 500;

let collectionChecked = false;

function ok(data) {
  return Object.assign({ ok: true }, data || {});
}

function fail(code, message, field) {
  const result = { ok: false, code: code, message: message };
  if (field) result.field = field;
  return result;
}

/**
 * 首次调用时自动创建 records 集合。
 * 集合已存在时 createCollection 会报错，这里忽略；真正的权限问题会在后续读写时暴露。
 */
async function ensureCollection() {
  if (collectionChecked) return;
  collectionChecked = true;
  try {
    await db.createCollection(logic.COLLECTION);
  } catch (err) {
    // 已存在或无需创建
  }
}

exports.main = async function main(event) {
  const action = event && typeof event.action === 'string' ? event.action : '';
  const wxContext = cloud.getWXContext();
  const openid = wxContext && wxContext.OPENID ? wxContext.OPENID : '';
  const allowlistRaw = process.env.ALLOWED_OPENIDS || '';

  try {
    // login 永远可用：未授权时也要把 openid 显示给用户，方便加入白名单
    if (action === 'login') {
      return ok({
        openid: openid,
        allowed: logic.isAllowed(openid, allowlistRaw)
      });
    }

    if (action !== 'list' && action !== 'add' && action !== 'delete') {
      return fail('UNKNOWN_ACTION', '未知操作：' + (action || '(空)'));
    }

    // 所有数据操作默认拒绝；白名单在服务端判断，前端无法绕过
    if (!logic.isAllowed(openid, allowlistRaw)) {
      return fail(
        'NOT_ALLOWED',
        '该微信不在 ALLOWED_OPENIDS 白名单中，请先复制首页的 openid 并按设置指南添加'
      );
    }

    await ensureCollection();

    if (action === 'list') {
      const res = await db
        .collection(logic.COLLECTION)
        .where({ _openid: openid })
        .orderBy('createdAt', 'desc')
        .limit(MAX_LIST)
        .get();
      return ok({ records: res.data || [], limit: MAX_LIST });
    }

    if (action === 'add') {
      const validated = logic.validateRecordInput(event);
      if (!validated.ok) {
        return fail(
          validated.code || 'INVALID_INPUT',
          validated.message || '输入不合法',
          validated.field
        );
      }

      const doc = logic.buildRecordDoc(validated.value, openid);
      doc.createdAt = db.serverDate();

      const res = await db.collection(logic.COLLECTION).add({ data: doc });
      return ok({ id: res._id });
    }

    // delete：where 同时带 _id 和 _openid，删不到别人的记录
    if (!logic.isValidRecordId(event.id)) {
      return fail('INVALID_INPUT', '记录 ID 不合法', 'id');
    }

    const res = await db
      .collection(logic.COLLECTION)
      .where(logic.deleteWhere(event.id, openid))
      .remove();

    const removed = res && res.stats ? res.stats.removed : 0;
    if (!removed) {
      return fail('NOT_FOUND', '记录不存在，或这条记录不属于你');
    }

    return ok({ removed: removed });
  } catch (err) {
    // 只记录动作与错误消息，不打印用户账目内容
    console.error('api error:', action, err && err.message);
    return fail('INTERNAL', '服务暂时不可用，请稍后重试');
  }
};
