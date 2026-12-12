'use strict';

/**
 * 纯 Node 测试：不需要 wx-server-sdk，不需要真实微信云。
 * 运行：node cloudfunctions/api/logic.test.js
 */

const assert = require('assert');
const logic = require('./logic');

let passed = 0;
let failed = 0;

function check(name, fn) {
  try {
    fn();
    passed += 1;
    console.log('PASS ' + name);
  } catch (err) {
    failed += 1;
    console.error('FAIL ' + name);
    console.error('  ' + (err && err.message ? err.message : String(err)));
  }
}

function validInput(overrides) {
  return Object.assign(
    {
      type: 'income',
      title: '项目尾款',
      amount: '4800.00',
      date: '2026-12-10',
      note: '第二期'
    },
    overrides || {}
  );
}

console.log('# 白名单（默认拒绝）');

check('未设置 ALLOWED_OPENIDS 时默认拒绝', () => {
  assert.strictEqual(logic.isAllowed('oABC', ''), false);
  assert.strictEqual(logic.isAllowed('oABC', undefined), false);
  assert.strictEqual(logic.isAllowed('oABC', '   '), false);
});

check('openid 为空时拒绝', () => {
  assert.strictEqual(logic.isAllowed('', 'oABC'), false);
  assert.strictEqual(logic.isAllowed(null, 'oABC'), false);
  assert.strictEqual(logic.isAllowed(undefined, 'oABC,oDEF'), false);
});

check('逗号分隔、去空白、去重', () => {
  assert.deepStrictEqual(logic.parseAllowlist(' oABC , oDEF ,, oABC , '), ['oABC', 'oDEF']);
  assert.deepStrictEqual(logic.parseAllowlist(''), []);
  assert.deepStrictEqual(logic.parseAllowlist(null), []);
});

check('只做精确匹配，不做前缀/包含匹配', () => {
  assert.strictEqual(logic.isAllowed('oABC', 'oABC,oDEF'), true);
  assert.strictEqual(logic.isAllowed('oABC', 'oABCD,oDEF'), false);
  assert.strictEqual(logic.isAllowed('oAB', 'oABC'), false);
});

console.log('\n# 类型');

check('四种合法类型均通过', () => {
  logic.TYPES.forEach((type) => {
    const result = logic.validateRecordInput(validInput({ type: type }));
    assert.strictEqual(result.ok, true, type);
    assert.strictEqual(result.value.type, type);
  });
});

check('未知类型被拒绝', () => {
  ['salary', 'INCOME', '', null, 1].forEach((type) => {
    const result = logic.validateRecordInput(validInput({ type: type }));
    assert.strictEqual(result.ok, false);
    assert.strictEqual(result.code, 'INVALID_INPUT');
    assert.strictEqual(result.field, 'type');
  });
});

console.log('\n# 标题');

check('标题为空/纯空白被拒绝', () => {
  assert.strictEqual(logic.validateRecordInput(validInput({ title: '' })).ok, false);
  assert.strictEqual(logic.validateRecordInput(validInput({ title: '   ' })).ok, false);
});

check('标题必须是字符串', () => {
  assert.strictEqual(logic.validateRecordInput(validInput({ title: 123 })).ok, false);
  assert.strictEqual(logic.validateRecordInput(validInput({ title: null })).ok, false);
});

check('标题去空白并可保存', () => {
  const result = logic.validateRecordInput(validInput({ title: '  尾款  ' }));
  assert.strictEqual(result.ok, true);
  assert.strictEqual(result.value.title, '尾款');
});

check('标题 40 字通过、41 字拒绝', () => {
  const forty = '账'.repeat(40);
  const fortyOne = '账'.repeat(41);
  assert.strictEqual(logic.validateRecordInput(validInput({ title: forty })).ok, true);
  const result = logic.validateRecordInput(validInput({ title: fortyOne }));
  assert.strictEqual(result.ok, false);
  assert.strictEqual(result.field, 'title');
});

console.log('\n# 金额');

check('合法金额换算为分', () => {
  const cases = [
    ['0.01', 1],
    ['0.1', 10],
    ['12.5', 1250],
    ['12.50', 1250],
    [' 3.14 ', 314],
    ['100000000', 10000000000],
    [12.5, 1250]
  ];
  cases.forEach((item) => {
    assert.strictEqual(logic.parseAmountFen(item[0]), item[1], String(item[0]));
  });
});

check('非法金额返回 null', () => {
  const bad = [
    '0',
    '0.00',
    '-1',
    '+1',
    '12.345',
    '001.001',
    '1e3',
    '1,000',
    '.5',
    '1.',
    'abc',
    '',
    '   ',
    '100000000.01',
    '999999999.99',
    '0000000000.01',
    NaN,
    Infinity,
    -Infinity,
    null,
    undefined,
    true,
    {}
  ];
  bad.forEach((value) => {
    assert.strictEqual(logic.parseAmountFen(value), null, String(value));
  });
});

check('金额非法时返回 INVALID_INPUT + amount 字段', () => {
  const result = logic.validateRecordInput(validInput({ amount: '0' }));
  assert.strictEqual(result.ok, false);
  assert.strictEqual(result.field, 'amount');
});

console.log('\n# 日期');

check('合法日期（含闰日与边界）', () => {
  ['2024-02-29', '2026-12-12', '2000-01-01', '2100-12-31'].forEach((date) => {
    assert.strictEqual(logic.isValidDate(date), true, date);
  });
});

check('非法日期被拒绝', () => {
  [
    '2026-02-29',
    '2026-13-01',
    '2026-00-10',
    '2026-01-00',
    '2026-04-31',
    '2026-1-1',
    '20261212',
    '',
    '1999-12-31',
    '2101-01-01',
    20261212
  ].forEach((date) => {
    assert.strictEqual(logic.isValidDate(date), false, String(date));
  });
});

console.log('\n# 备注');

check('备注可省略，默认空字符串', () => {
  const a = logic.validateRecordInput(validInput({ note: undefined }));
  const b = logic.validateRecordInput(validInput({ note: null }));
  assert.strictEqual(a.ok && a.value.note, '');
  assert.strictEqual(b.ok && b.value.note, '');
});

check('备注去空白，100 字通过、101 字拒绝', () => {
  const okNote = '备'.repeat(100);
  const tooLong = '备'.repeat(101);
  const ok = logic.validateRecordInput(validInput({ note: '  云服务续费  ' }));
  assert.strictEqual(ok.value.note, '云服务续费');
  assert.strictEqual(logic.validateRecordInput(validInput({ note: okNote })).ok, true);
  assert.strictEqual(logic.validateRecordInput(validInput({ note: tooLong })).ok, false);
});

check('备注必须是字符串', () => {
  assert.strictEqual(logic.validateRecordInput(validInput({ note: 42 })).ok, false);
});

console.log('\n# 文档构造与 owner 隔离');

check('完整合法输入只保留白名单字段', () => {
  const result = logic.validateRecordInput(validInput());
  assert.strictEqual(result.ok, true);
  assert.deepStrictEqual(result.value, {
    type: 'income',
    title: '项目尾款',
    amountFen: 480000,
    date: '2026-12-10',
    note: '第二期'
  });
});

check('客户端伪造 _openid / createdAt 不会进入 value', () => {
  const result = logic.validateRecordInput(
    validInput({ _openid: 'attacker', createdAt: 'fake', id: 'fake' })
  );
  assert.strictEqual(result.ok, true);
  assert.strictEqual(result.value._openid, undefined);
  assert.strictEqual(result.value.createdAt, undefined);
  assert.strictEqual(result.value.id, undefined);
});

check('buildRecordDoc 使用服务端 openid 覆盖', () => {
  const value = logic.validateRecordInput(validInput()).value;
  const doc = logic.buildRecordDoc(Object.assign({}, value, { _openid: 'attacker' }), 'owner-A');
  assert.strictEqual(doc._openid, 'owner-A');
  assert.strictEqual(doc.type, 'income');
  assert.strictEqual(doc.amountFen, 480000);
  assert.strictEqual(doc.createdAt, undefined);
});

check('canDelete 只允许本人', () => {
  const record = { _id: 'r1', _openid: 'owner-A' };
  assert.strictEqual(logic.canDelete(record, 'owner-A'), true);
  assert.strictEqual(logic.canDelete(record, 'owner-B'), false);
  assert.strictEqual(logic.canDelete(record, ''), false);
  assert.strictEqual(logic.canDelete(null, 'owner-A'), false);
});

check('deleteWhere 同时约束 _id 与 _openid', () => {
  assert.deepStrictEqual(logic.deleteWhere('r1', 'owner-A'), {
    _id: 'r1',
    _openid: 'owner-A'
  });
});

check('记录 ID 校验', () => {
  assert.strictEqual(logic.isValidRecordId('a1B2c3D4_-'), true);
  assert.strictEqual(logic.isValidRecordId('0123456789abcdef0123456789abcdef'), true);
  assert.strictEqual(logic.isValidRecordId(''), false);
  assert.strictEqual(logic.isValidRecordId('a'.repeat(65)), false);
  assert.strictEqual(logic.isValidRecordId('a b'), false);
  assert.strictEqual(logic.isValidRecordId('a.b'), false);
  assert.strictEqual(logic.isValidRecordId(123), false);
  assert.strictEqual(logic.isValidRecordId(null), false);
});

console.log('\n# 汇总');

check('收入/支出/分成计入结余，其他不计入', () => {
  const summary = logic.summarize([
    { type: 'income', amountFen: 10000 },
    { type: 'expense', amountFen: 2500 },
    { type: 'share', amountFen: 5000 },
    { type: 'other', amountFen: 300 }
  ]);
  assert.strictEqual(summary.income, 10000);
  assert.strictEqual(summary.expense, 2500);
  assert.strictEqual(summary.share, 5000);
  assert.strictEqual(summary.other, 300);
  assert.strictEqual(summary.balance, 12500);
  assert.strictEqual(summary.count, 4);
  assert.strictEqual(summary.otherCount, 1);
});

check('非法类型与非法金额被忽略', () => {
  const summary = logic.summarize([
    { type: 'salary', amountFen: 9999 },
    { type: 'income', amountFen: '100' },
    { type: 'income', amountFen: 100 },
    null
  ]);
  assert.strictEqual(summary.count, 1);
  assert.strictEqual(summary.income, 100);
});

check('空数组汇总为零', () => {
  const summary = logic.summarize([]);
  assert.deepStrictEqual(summary, {
    income: 0,
    expense: 0,
    share: 0,
    other: 0,
    balance: 0,
    count: 0,
    otherCount: 0
  });
  assert.strictEqual(logic.summarize(undefined).count, 0);
});

check('集合名与类型常量', () => {
  assert.strictEqual(logic.COLLECTION, 'records');
  assert.deepStrictEqual(logic.TYPES.slice().sort(), ['expense', 'income', 'other', 'share']);
  assert.strictEqual(logic.MAX_AMOUNT_FEN, 10000000000);
});

if (failed > 0) {
  console.error('\nLOGIC_TEST_FAILED failures=' + failed + ' passed=' + passed);
  process.exit(1);
}

console.log('\nLOGIC_TEST_OK checks=' + passed);
