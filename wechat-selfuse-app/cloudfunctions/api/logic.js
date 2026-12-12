'use strict';

/**
 * 纯校验逻辑：不依赖 wx-server-sdk / 微信云，可直接用 Node 跑测试。
 * 云函数 index.js 只负责编排；所有输入校验与 owner 规则都放在这里。
 */

const COLLECTION = 'records';
const TYPES = ['income', 'expense', 'share', 'other'];
const MAX_AMOUNT_FEN = 10000000000; // 100,000,000.00 元
const MAX_TITLE_LENGTH = 40;
const MAX_NOTE_LENGTH = 100;
const MIN_YEAR = 2000;
const MAX_YEAR = 2100;

/** 解析 ALLOWED_OPENIDS（英文逗号分隔，允许空白与重复） */
function parseAllowlist(raw) {
  if (typeof raw !== 'string' || !raw.trim()) return [];
  const seen = {};
  const result = [];
  raw.split(',').forEach(function (part) {
    const value = part.trim();
    if (value && !seen[value]) {
      seen[value] = true;
      result.push(value);
    }
  });
  return result;
}

/** 默认拒绝：openid 缺失或不在名单中一律 false；只做精确匹配 */
function isAllowed(openid, raw) {
  if (typeof openid !== 'string' || !openid) return false;
  return parseAllowlist(raw).indexOf(openid) >= 0;
}

function isSupportedType(type) {
  return TYPES.indexOf(type) >= 0;
}

/**
 * 金额（元）→ 分。
 * 只接受普通十进制字符串/数字，最多两位小数，范围 0.01–100,000,000.00。
 * 返回 null 表示不合法。
 */
function parseAmountFen(raw) {
  let value = raw;
  if (typeof value === 'number') {
    if (!Number.isFinite(value)) return null;
    value = String(value);
  }
  if (typeof value !== 'string') return null;

  const text = value.trim();
  if (!/^\d{1,9}(\.\d{1,2})?$/.test(text)) return null;

  const parts = text.split('.');
  const yuan = parts[0];
  const cents = (parts[1] || '') + '00';
  const fen = Number(yuan) * 100 + Number(cents.slice(0, 2));

  if (!Number.isSafeInteger(fen)) return null;
  if (fen <= 0 || fen > MAX_AMOUNT_FEN) return null;
  return fen;
}

/** 严格 YYYY-MM-DD，且必须是真实存在的日历日期 */
function isValidDate(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;

  const year = Number(value.slice(0, 4));
  const month = Number(value.slice(5, 7));
  const day = Number(value.slice(8, 10));
  if (year < MIN_YEAR || year > MAX_YEAR) return false;
  if (month < 1 || month > 12 || day < 1 || day > 31) return false;

  const dt = new Date(Date.UTC(year, month - 1, day));
  return (
    dt.getUTCFullYear() === year &&
    dt.getUTCMonth() === month - 1 &&
    dt.getUTCDate() === day
  );
}

function fail(code, message, field) {
  const result = { ok: false, code: code, message: message };
  if (field) result.field = field;
  return result;
}

/**
 * 校验新增记录输入。
 * 入参来自客户端，但这里会丢弃除白名单字段以外的一切内容。
 */
function validateRecordInput(input) {
  const src = input || {};

  if (!isSupportedType(src.type)) {
    return fail('INVALID_INPUT', '类型需为 income / expense / share / other', 'type');
  }

  if (typeof src.title !== 'string') {
    return fail('INVALID_INPUT', '标题不能为空', 'title');
  }
  const title = src.title.trim();
  if (!title) {
    return fail('INVALID_INPUT', '标题不能为空', 'title');
  }
  if (title.length > MAX_TITLE_LENGTH) {
    return fail('INVALID_INPUT', '标题最多 40 个字', 'title');
  }

  const amountFen = parseAmountFen(src.amount);
  if (amountFen === null) {
    return fail('INVALID_INPUT', '金额需为 0.01–100000000 之间的数字，最多两位小数', 'amount');
  }

  if (!isValidDate(src.date)) {
    return fail('INVALID_INPUT', '日期需为真实的 YYYY-MM-DD（2000–2100）', 'date');
  }

  let note = '';
  if (src.note !== undefined && src.note !== null && src.note !== '') {
    if (typeof src.note !== 'string') {
      return fail('INVALID_INPUT', '备注格式不正确', 'note');
    }
    note = src.note.trim();
    if (note.length > MAX_NOTE_LENGTH) {
      return fail('INVALID_INPUT', '备注最多 100 个字', 'note');
    }
  }

  return {
    ok: true,
    value: {
      type: src.type,
      title: title,
      amountFen: amountFen,
      date: src.date,
      note: note
    }
  };
}

/**
 * 构造要写入数据库的文档。
 * _openid 必须由服务端覆盖，客户端伪造的同名字段会被丢弃。
 */
function buildRecordDoc(value, openid) {
  return {
    _openid: openid,
    type: value.type,
    title: value.title,
    amountFen: value.amountFen,
    date: value.date,
    note: value.note || ''
  };
}

/** 记录 ID 只接受云数据库自动生成的那类安全字符 */
function isValidRecordId(id) {
  return typeof id === 'string' && /^[A-Za-z0-9_-]{1,64}$/.test(id);
}

/** 删除条件同时带 _id 与 _openid，确保只能删自己的记录 */
function deleteWhere(id, openid) {
  return { _id: id, _openid: openid };
}

function canDelete(record, openid) {
  return !!(
    record &&
    typeof openid === 'string' &&
    openid &&
    record._openid === openid
  );
}

/** 汇总：income / expense / share 计入结余；other 只计数，不计入 */
function summarize(records) {
  const totals = { income: 0, expense: 0, share: 0, other: 0 };
  let count = 0;
  let otherCount = 0;

  (Array.isArray(records) ? records : []).forEach(function (record) {
    if (!record || !isSupportedType(record.type)) return;
    if (!Number.isInteger(record.amountFen)) return;
    totals[record.type] += record.amountFen;
    count += 1;
    if (record.type === 'other') otherCount += 1;
  });

  return {
    income: totals.income,
    expense: totals.expense,
    share: totals.share,
    other: totals.other,
    balance: totals.income + totals.share - totals.expense,
    count: count,
    otherCount: otherCount
  };
}

module.exports = {
  COLLECTION: COLLECTION,
  TYPES: TYPES,
  MAX_AMOUNT_FEN: MAX_AMOUNT_FEN,
  MAX_TITLE_LENGTH: MAX_TITLE_LENGTH,
  MAX_NOTE_LENGTH: MAX_NOTE_LENGTH,
  parseAllowlist: parseAllowlist,
  isAllowed: isAllowed,
  isSupportedType: isSupportedType,
  parseAmountFen: parseAmountFen,
  isValidDate: isValidDate,
  validateRecordInput: validateRecordInput,
  buildRecordDoc: buildRecordDoc,
  isValidRecordId: isValidRecordId,
  deleteWhere: deleteWhere,
  canDelete: canDelete,
  summarize: summarize
};
