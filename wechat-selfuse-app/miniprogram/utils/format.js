const TYPE_META = {
  income: { label: '收入', sign: '+', inBalance: true },
  expense: { label: '支出', sign: '-', inBalance: true },
  share: { label: '分成', sign: '+', inBalance: true },
  other: { label: '其他', sign: '', inBalance: false }
};

/** 分 → 带千分位的金额字符串（不带 ¥ 符号） */
function formatFen(fen) {
  const n = Number(fen);
  const safe = Number.isFinite(n) ? Math.round(n) : 0;
  const negative = safe < 0;
  const abs = Math.abs(safe);
  const yuan = Math.floor(abs / 100);
  const cents = String(abs % 100).padStart(2, '0');
  const grouped = String(yuan).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  return (negative ? '-' : '') + grouped + '.' + cents;
}

function pad2(value) {
  return value < 10 ? '0' + value : String(value);
}

function todayString(date) {
  const d = date || new Date();
  return d.getFullYear() + '-' + pad2(d.getMonth() + 1) + '-' + pad2(d.getDate());
}

function decorateRecord(record) {
  const meta = TYPE_META[record.type] || TYPE_META.other;
  return Object.assign({}, record, {
    typeLabel: meta.label,
    sign: meta.sign,
    amountText: formatFen(record.amountFen)
  });
}

function summarize(records) {
  const totals = { income: 0, expense: 0, share: 0, other: 0 };
  let count = 0;
  let otherCount = 0;

  (records || []).forEach(function (record) {
    const meta = record && TYPE_META[record.type];
    if (!meta) return;
    const fen = Number(record.amountFen);
    totals[record.type] += Number.isFinite(fen) ? fen : 0;
    count += 1;
    if (record.type === 'other') otherCount += 1;
  });

  const balance = totals.income + totals.share - totals.expense;
  return {
    incomeText: formatFen(totals.income),
    expenseText: formatFen(totals.expense),
    shareText: formatFen(totals.share),
    otherText: formatFen(totals.other),
    balanceText: formatFen(balance),
    balanceNegative: balance < 0,
    count: count,
    otherCount: otherCount
  };
}

module.exports = {
  TYPE_META: TYPE_META,
  formatFen: formatFen,
  todayString: todayString,
  decorateRecord: decorateRecord,
  summarize: summarize
};
