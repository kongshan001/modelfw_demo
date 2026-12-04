// 像素呼吸实验室 · 原创像素美术
// 所有角色/场景/字体/粒子均为本项目原创，程序化绘制；不含参考视频/开源仓库素材。

export const C = {
  out: '#1a1024',
  out2: '#2b1c36',
  skin: '#f2c49b',
  skinSh: '#d9966e',
  skinHi: '#ffe0bd',
  blush: '#e98a7a',
  hair: '#f2c75c',
  hairSh: '#cf9a33',
  hairHi: '#ffe8a3',
  hairDeep: '#9c6a24',
  earIn: '#ff9a6b',
  tunic: '#2f7d78',
  tunicSh: '#1d5553',
  tunicHi: '#5cb2a4',
  scarf: '#e2573f',
  scarfSh: '#a83426',
  scarfHi: '#ff8a6a',
  pants: '#3b2b4d',
  boot: '#241a30',
  bootHi: '#4a3558',
  gold: '#f0c04a',
  goldSh: '#b07c28',
  tail: '#e8893f',
  tailSh: '#b45a24',
  tailHi: '#ffb86b',
  tailTip: '#ffe9c2',
  tailStripe: '#9c4620',
  blade: '#cfe8ee',
  bladeSh: '#8fb7c4',
  bladeHi: '#f2fbff',
  eye: '#241a30',
  eyeGlint: '#9df6df',
  cream: '#ffe9c2',
  stone: '#2b3047',
  stoneHi: '#3c4460',
  stoneSh: '#1b2033',
  moss: '#2f5a4a',
  mossHi: '#4c8064',
  grass: '#13241f',
  grassHi: '#1d3b31',
};

// ---- 绘制计数：每次实际像素写入/贴图记一次，用于性能报告 ----
export const opStats = { n: 0 };
export const countOp = (n = 1) => {
  opStats.n += n;
};
export const resetOps = () => {
  opStats.n = 0;
};

export function makeCanvas(w, h) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const g = c.getContext('2d');
  g.imageSmoothingEnabled = false;
  return { c, g };
}

// 整数矩形；所有坐标/尺寸四舍五入，保证像素边缘无抗锯齿。
export function r(ctx, color, x, y, w, h) {
  if (w <= 0 || h <= 0) return;
  ctx.fillStyle = color;
  ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
  countOp();
}

export function dot(ctx, color, x, y) {
  r(ctx, color, x, y, 1, 1);
}

export function pixelEllipse(ctx, color, cx, cy, rx, ry) {
  if (rx <= 0 || ry <= 0) return;
  for (let y = -Math.floor(ry); y <= Math.floor(ry); y++) {
    const t = 1 - (y * y) / (ry * ry);
    if (t < 0) continue;
    const half = Math.round(rx * Math.sqrt(t));
    if (half > 0) r(ctx, color, cx - half, cy + y, half * 2, 1);
  }
}

export function linePx(ctx, color, x0, y0, x1, y1) {
  x0 = Math.round(x0);
  y0 = Math.round(y0);
  x1 = Math.round(x1);
  y1 = Math.round(y1);
  const dx = Math.abs(x1 - x0);
  const dy = -Math.abs(y1 - y0);
  const sx = x0 < x1 ? 1 : -1;
  const sy = y0 < y1 ? 1 : -1;
  let err = dx + dy;
  for (;;) {
    dot(ctx, color, x0, y0);
    if (x0 === x1 && y0 === y1) break;
    const e2 = 2 * err;
    if (e2 >= dy) {
      err += dy;
      x0 += sx;
    }
    if (e2 <= dx) {
      err += dx;
      y0 += sy;
    }
  }
}

// 变半径胶囊：按行扫描，连续段一次 fillRect；像素边缘干净。
export function taperedCapsule(ctx, color, x0, y0, x1, y1, r0, r1) {
  const pad = Math.ceil(Math.max(r0, r1)) + 1;
  const minX = Math.floor(Math.min(x0, x1)) - pad;
  const maxX = Math.ceil(Math.max(x0, x1)) + pad;
  const minY = Math.floor(Math.min(y0, y1)) - pad;
  const maxY = Math.ceil(Math.max(y0, y1)) + pad;
  const dx = x1 - x0;
  const dy = y1 - y0;
  const L2 = dx * dx + dy * dy;
  for (let y = minY; y <= maxY; y++) {
    let start = -1;
    for (let x = minX; x <= maxX; x++) {
      const px = x - x0;
      const py = y - y0;
      let t = L2 > 0 ? (px * dx + py * dy) / L2 : 0;
      t = t < 0 ? 0 : t > 1 ? 1 : t;
      const cx = dx * t;
      const cy = dy * t;
      const rr = r0 + (r1 - r0) * t;
      const inside = (px - cx) * (px - cx) + (py - cy) * (py - cy) <= rr * rr;
      if (inside && start < 0) start = x;
      else if (!inside && start >= 0) {
        r(ctx, color, start, y, x - start, 1);
        start = -1;
      }
    }
    if (start >= 0) r(ctx, color, start, y, maxX + 1 - start, 1);
  }
}

// 3x5 像素字体（仅 ASCII，用于画布内标签；中文在 HTML UI）
const FONT = {
  A: ['010', '101', '111', '101', '101'],
  B: ['110', '101', '110', '101', '110'],
  C: ['011', '100', '100', '100', '011'],
  D: ['110', '101', '101', '101', '110'],
  E: ['111', '100', '110', '100', '111'],
  F: ['111', '100', '110', '100', '100'],
  G: ['011', '100', '101', '101', '011'],
  H: ['101', '101', '111', '101', '101'],
  I: ['111', '010', '010', '010', '111'],
  J: ['001', '001', '001', '101', '010'],
  K: ['101', '101', '110', '101', '101'],
  L: ['100', '100', '100', '100', '111'],
  M: ['101', '111', '111', '101', '101'],
  N: ['101', '111', '111', '101', '101'],
  O: ['010', '101', '101', '101', '010'],
  P: ['110', '101', '110', '100', '100'],
  Q: ['010', '101', '101', '110', '011'],
  R: ['110', '101', '110', '101', '101'],
  S: ['011', '100', '010', '001', '110'],
  T: ['111', '010', '010', '010', '010'],
  U: ['101', '101', '101', '101', '011'],
  V: ['101', '101', '101', '101', '010'],
  W: ['101', '101', '111', '111', '101'],
  X: ['101', '101', '010', '101', '101'],
  Y: ['101', '101', '010', '010', '010'],
  Z: ['111', '001', '010', '100', '111'],
  0: ['111', '101', '101', '101', '111'],
  1: ['010', '110', '010', '010', '111'],
  2: ['110', '001', '010', '100', '111'],
  3: ['110', '001', '010', '001', '110'],
  4: ['101', '101', '111', '001', '001'],
  5: ['111', '100', '110', '001', '110'],
  6: ['011', '100', '110', '101', '010'],
  7: ['111', '001', '010', '010', '010'],
  8: ['010', '101', '010', '101', '010'],
  9: ['010', '101', '011', '001', '110'],
  '+': ['000', '010', '111', '010', '000'],
  '-': ['000', '000', '111', '000', '000'],
  '.': ['000', '000', '000', '000', '010'],
  ':': ['000', '010', '000', '010', '000'],
  '/': ['001', '001', '010', '100', '100'],
  ' ': ['000', '000', '000', '000', '000'],
};

export function pixelText(ctx, text, x, y, scale, color) {
  let cx = Math.round(x);
  for (const chRaw of String(text).toUpperCase()) {
    const ch = FONT[chRaw] || FONT[' '];
    for (let row = 0; row < 5; row++) {
      for (let col = 0; col < 3; col++) {
        if (ch[row][col] === '1') r(ctx, color, cx + col * scale, y + row * scale, scale, scale);
      }
    }
    cx += 4 * scale;
  }
  return cx;
}

export function pixelTextWidth(text, scale = 1) {
  return String(text).length * 4 * scale;
}

// ---------------- 原创角色精灵 ----------------

function makeSprite(w, h, draw) {
  const { c, g } = makeCanvas(w, h);
  draw(g);
  return c;
}

function rowsShape(g, color, rows) {
  for (const row of rows) r(g, color, row.x, row.y, row.w, 1);
}

// 躯干：30x34，底部中心为髋。远处手臂画在躯干后面。
function drawTorso(g) {
  // 远处手臂（左）
  taperedCapsule(g, C.out, 5, 9, 3, 24, 4.2, 3.2);
  taperedCapsule(g, C.tunicSh, 5, 9, 3, 23, 3.2, 2.3);
  r(g, C.out, 1, 22, 6, 6);
  r(g, C.skinSh, 2, 22, 4, 4);

  // 躯干轮廓
  const outline = [
    { y: 2, x: 11, w: 8 },
    { y: 3, x: 9, w: 12 },
    { y: 5, x: 8, w: 14 },
    { y: 7, x: 7, w: 16 },
    { y: 10, x: 6, w: 18 },
    { y: 14, x: 6, w: 18 },
    { y: 17, x: 5, w: 20 },
    { y: 20, x: 4, w: 22 },
    { y: 23, x: 4, w: 24 },
    { y: 26, x: 3, w: 26 },
    { y: 28, x: 4, w: 24 },
    { y: 30, x: 6, w: 20 },
  ];
  for (const row of outline) {
    r(g, C.out, row.x - 1, row.y - 1, row.w + 2, 3);
  }
  const fill = outline.map((row) => ({ ...row }));
  rowsShape(g, C.tunic, fill);

  // 左侧高光 / 右侧阴影
  for (const row of fill.slice(2, 10)) {
    if (row.w > 12) r(g, C.tunicHi, row.x + 1, row.y, 2, 1);
    r(g, C.tunicSh, row.x + row.w - 3, row.y, 2, 1);
  }
  // 裙摆阴影与开衩
  r(g, C.tunicSh, 5, 24, 20, 5);
  r(g, C.out, 14, 24, 2, 7);
  r(g, C.tunicHi, 7, 23, 2, 1);
  for (let x = 4; x < 27; x += 3) r(g, C.out, x, 29, 1, 2);
  r(g, C.tunicHi, 5, 26, 2, 4);

  // 领口 + 围巾结
  r(g, C.out, 10, 1, 10, 5);
  r(g, C.cream, 11, 1, 8, 3);
  r(g, C.out, 14, 3, 2, 2);
  r(g, C.scarf, 12, 3, 6, 3);
  r(g, C.scarfHi, 12, 3, 2, 1);

  // 斜挎带 + 铜扣
  linePx(g, C.out, 8, 7, 22, 16);
  linePx(g, C.out, 9, 7, 23, 16);
  linePx(g, C.hairDeep, 9, 8, 22, 16);
  r(g, C.out, 17, 12, 4, 4);
  r(g, C.gold, 18, 13, 2, 2);

  // 腰带
  r(g, C.out, 5, 17, 20, 4);
  r(g, C.goldSh, 6, 18, 18, 2);
  r(g, C.gold, 6, 18, 18, 1);
  r(g, C.out, 14, 18, 3, 3);
  r(g, C.gold, 14, 18, 2, 2);

  // 下摆高光
  r(g, C.tunicHi, 6, 20, 1, 3);
  r(g, C.tunicSh, 25, 20, 1, 6);
}

// 头：44x42，底部中心为颈。狐耳 + 金色短发 + 刘海 + 青绿小花。
function drawHead(g) {
  // 颈
  r(g, C.out, 18, 33, 8, 7);
  r(g, C.skinSh, 19, 33, 6, 6);
  r(g, C.scarf, 17, 37, 10, 3);
  r(g, C.scarfSh, 17, 39, 10, 1);

  // 狐耳（先画，后被头发/脸盖住根部）
  const ear = (tipX, baseX, tipY, baseY, innerDir) => {
    const n = baseY - tipY + 2;
    for (let i = 0; i < n; i++) {
      const t = i / (n - 1);
      const cx = tipX + (baseX - tipX) * t;
      const w = 1 + Math.floor(t * 7);
      r(g, C.out, cx - w / 2 - 1, tipY + i, w + 2, 1);
      r(g, C.hair, cx - w / 2, tipY + i, w, 1);
      if (t > 0.42) {
        const iw = Math.max(1, Math.floor(w - 2));
        r(g, C.earIn, cx - iw / 2 + innerDir * 0.5, tipY + i, iw, 1);
      }
    }
  };
  ear(12, 7, 0, 15, 0);
  ear(32, 37, 0, 15, 0);
  r(g, C.hairHi, 11, 4, 2, 3);
  r(g, C.hairHi, 33, 4, 2, 3);

  // 后发（比脸大一圈）
  pixelEllipse(g, C.out, 22, 20, 18, 16);
  pixelEllipse(g, C.hairSh, 22, 20, 17, 15);
  pixelEllipse(g, C.hair, 21, 19, 15, 13);

  // 脸
  const faceRows = [
    { y: 13, x: 13, w: 18 },
    { y: 14, x: 11, w: 22 },
    { y: 15, x: 10, w: 24 },
    { y: 16, x: 9, w: 26 },
    { y: 17, x: 9, w: 26 },
    { y: 18, x: 9, w: 26 },
    { y: 19, x: 9, w: 26 },
    { y: 20, x: 9, w: 26 },
    { y: 21, x: 9, w: 26 },
    { y: 22, x: 9, w: 26 },
    { y: 23, x: 9, w: 26 },
    { y: 24, x: 9, w: 26 },
    { y: 25, x: 9, w: 26 },
    { y: 26, x: 10, w: 24 },
    { y: 27, x: 10, w: 24 },
    { y: 28, x: 11, w: 22 },
    { y: 29, x: 13, w: 18 },
    { y: 30, x: 15, w: 14 },
  ];
  for (const row of faceRows) r(g, C.out, row.x - 1, row.y, row.w + 2, 1);
  rowsShape(g, C.skin, faceRows);
  // 脸右侧阴影
  for (const row of faceRows.slice(8, 16)) r(g, C.skinSh, row.x + row.w - 2, row.y, 2, 1);
  r(g, C.skinHi, 13, 17, 3, 1);

  // 刘海：三束锯齿
  const bangs = [
    { x: 8, y: 11, w: 9, h: 8 },
    { x: 16, y: 10, w: 9, h: 10 },
    { x: 24, y: 11, w: 9, h: 8 },
    { x: 31, y: 13, w: 6, h: 7 },
  ];
  for (const b of bangs) {
    for (let i = 0; i < b.h; i++) {
      const t = i / b.h;
      const shrink = Math.floor(t * 3);
      r(g, C.out, b.x + shrink, b.y + i, b.w - shrink, 1);
    }
    for (let i = 1; i < b.h - 1; i++) {
      const t = i / b.h;
      const shrink = Math.floor(t * 3);
      r(g, C.hair, b.x + shrink + (i < 3 ? 1 : 0), b.y + i, b.w - shrink - 1, 1);
    }
    r(g, C.hairHi, b.x + 2, b.y + 1, Math.max(1, b.w - 5), 1);
  }
  // 鬓角
  r(g, C.out, 7, 13, 5, 17);
  r(g, C.hairSh, 8, 14, 3, 15);
  r(g, C.hair, 8, 14, 2, 12);
  r(g, C.out, 33, 14, 5, 15);
  r(g, C.hairSh, 34, 15, 3, 13);
  r(g, C.hair, 34, 15, 2, 10);

  // 眉毛
  r(g, C.hairSh, 15, 19, 4, 1);
  r(g, C.hairSh, 26, 19, 4, 1);

  // 眼睛（右眼略大，3/4 朝向）
  const eye = (x, y, w, h) => {
    r(g, C.out, x - 1, y - 1, w + 2, h + 2);
    r(g, C.eye, x, y, w, h);
    r(g, C.eyeGlint, x + w - 2, y + 1, 1, 1);
    r(g, C.eyeGlint, x + 1, y + h - 2, 1, 1);
  };
  eye(15, 21, 3, 4);
  eye(26, 21, 3, 4);
  r(g, C.out, 14, 20, 5, 1);
  r(g, C.out, 25, 20, 5, 1);

  // 鼻/嘴/腮红
  dot(g, C.skinSh, 25, 26);
  r(g, C.out, 23, 28, 3, 1);
  dot(g, C.out, 24, 29);
  r(g, C.blush, 12, 26, 3, 1);
  r(g, C.blush, 31, 26, 3, 1);

  // 青绿小花发饰（原创）
  r(g, C.out, 11, 12, 5, 5);
  r(g, C.eyeGlint, 12, 13, 3, 3);
  r(g, C.cream, 13, 14, 1, 1);
  r(g, C.gold, 12, 12, 1, 1);
  r(g, C.gold, 14, 16, 1, 1);

  // 头顶高光
  r(g, C.hairHi, 16, 8, 9, 2);
  r(g, C.hairHi, 12, 10, 3, 2);
}

// 腿：11x28，顶部中心为髋。
function drawLeg(g, near) {
  const pant = near ? C.pants : '#31243f';
  const boot = near ? C.boot : '#1d1527';
  const bootHi = near ? C.bootHi : '#372844';
  // 轮廓
  r(g, C.out, 2, 1, 8, 15);
  r(g, C.out, 1, 14, 10, 13);
  // 裤腿
  r(g, pant, 3, 2, 6, 13);
  r(g, near ? '#4a3760' : '#3b2c4c', 3, 2, 2, 10);
  // 靴
  r(g, boot, 2, 15, 8, 10);
  r(g, boot, 3, 25, 9, 2);
  r(g, bootHi, 3, 16, 2, 7);
  r(g, C.out, 2, 27, 10, 1);
  r(g, C.goldSh, 7, 18, 2, 1);
  // 鞋尖朝右
  r(g, boot, 8, 22, 3, 4);
  r(g, C.out, 10, 26, 1, 1);
}

// 武器：16x44，握把中心 (5,31)；0 弧度 = 刀尖朝上。
function drawWeapon(g) {
  // 刀身轮廓
  for (let i = 0; i < 22; i++) {
    const w = i < 4 ? 3 + i : Math.max(1, 7 - Math.floor((i - 4) * 0.22));
    const x = 5 - Math.floor(w / 2);
    r(g, C.out, x - 1, 2 + i, w + 2, 1);
  }
  for (let i = 0; i < 22; i++) {
    const w = i < 4 ? 3 + i : Math.max(1, 7 - Math.floor((i - 4) * 0.22));
    const x = 5 - Math.floor(w / 2);
    r(g, C.blade, x, 2 + i, w, 1);
    if (w >= 3) r(g, C.bladeHi, x, 2 + i, 1, 1);
    if (w >= 4) r(g, C.bladeSh, x + w - 1, 2 + i, 1, 1);
  }
  // 护手
  r(g, C.out, 0, 23, 13, 5);
  r(g, C.goldSh, 1, 24, 11, 3);
  r(g, C.gold, 1, 24, 11, 1);
  r(g, C.cream, 3, 24, 5, 1);
  // 握把
  r(g, C.out, 3, 27, 6, 10);
  r(g, C.hairDeep, 4, 27, 4, 9);
  r(g, C.out, 4, 30, 4, 1);
  r(g, C.out, 4, 33, 4, 1);
  // 柄尾宝石
  r(g, C.out, 2, 36, 8, 6);
  r(g, C.goldSh, 3, 37, 6, 4);
  r(g, C.gold, 3, 37, 6, 1);
  r(g, C.eyeGlint, 5, 38, 2, 2);
  // 红色小飘带
  r(g, C.scarf, 9, 34, 2, 5);
  r(g, C.scarfSh, 10, 38, 2, 4);
  r(g, C.scarfHi, 9, 34, 1, 2);
}

export function makeSprites() {
  return {
    torso: makeSprite(30, 34, drawTorso),
    head: makeSprite(44, 42, drawHead),
    legNear: makeSprite(11, 28, (g) => drawLeg(g, true)),
    legFar: makeSprite(11, 28, (g) => drawLeg(g, false)),
    weapon: makeSprite(16, 44, drawWeapon),
  };
}

// 带角度贴图：位置取整，最近邻采样，保持像素硬边。
export function stampSprite(ctx, spr, x, y, angle, pivotX, pivotY, alpha = 1) {
  ctx.save();
  ctx.imageSmoothingEnabled = false;
  ctx.globalAlpha = alpha;
  ctx.translate(Math.round(x), Math.round(y));
  if (angle) ctx.rotate(angle);
  ctx.drawImage(spr, -pivotX, -pivotY);
  ctx.restore();
  countOp();
}

// ---------------- 原创暮色驿站背景 ----------------

const LANTERNS = [
  { x: 62, y: 174, s: 1.0, cordTop: 118, seed: 0.3 },
  { x: 423, y: 194, s: 0.85, cordTop: 160, seed: 1.7 },
  { x: 352, y: 134, s: 0.62, cordTop: 98, seed: 3.1 },
];

const MOTES = (() => {
  let seed = 0x51f15e;
  const rnd = () => {
    seed = (seed * 1664525 + 1013904223) >>> 0;
    return seed / 4294967296;
  };
  return Array.from({ length: 26 }, (_, i) => ({
    x: 20 + rnd() * 450,
    y: 150 + rnd() * 170,
    amp: 2 + rnd() * 7,
    speed: 0.25 + rnd() * 0.55,
    phase: rnd() * Math.PI * 2,
    color: i % 4 === 0 ? '#7de8d0' : i % 5 === 0 ? '#ffb0a0' : '#ffd27a',
    size: rnd() < 0.18 ? 2 : 1,
  }));
})();

function hexRgb(hex) {
  const n = parseInt(hex.slice(1), 16);
  return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
}
function mix(a, b, t) {
  const ca = hexRgb(a);
  const cb = hexRgb(b);
  const c = ca.map((v, i) => Math.round(v + (cb[i] - v) * t));
  return `rgb(${c[0]},${c[1]},${c[2]})`;
}

function mulberry32(a) {
  return function () {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function drawTree(g) {
  // 剪影树干与枝条（原创枯树）
  taperedCapsule(g, '#070a12', 42, 306, 38, 205, 12, 9);
  taperedCapsule(g, '#0d1120', 42, 306, 39, 210, 9, 6);
  taperedCapsule(g, '#070a12', 39, 240, 17, 198, 6, 3.5);
  taperedCapsule(g, '#070a12', 39, 226, 67, 190, 5, 3);
  taperedCapsule(g, '#070a12', 38, 212, 27, 186, 4, 2.5);
  taperedCapsule(g, '#070a12', 40, 214, 60, 178, 4, 2.2);
  taperedCapsule(g, '#070a12', 41, 196, 45, 164, 3, 1.8);
  // 叶簇
  const clusters = [
    [16, 188, 18, 9],
    [33, 174, 20, 10],
    [56, 172, 17, 9],
    [24, 158, 13, 7],
    [45, 152, 15, 8],
    [68, 158, 11, 6],
  ];
  for (const [x, y, rx, ry] of clusters) {
    pixelEllipse(g, '#0a1320', x, y, rx + 2, ry + 2);
    pixelEllipse(g, '#10202a', x, y, rx, ry);
    pixelEllipse(g, '#17302f', x - 2, y - 2, Math.max(2, rx - 6), Math.max(2, ry - 4));
  }
  // 苔藓/光点
  let seed = 9;
  const rnd = () => {
    seed = (seed * 16807) % 2147483647;
    return seed / 2147483647;
  };
  for (let i = 0; i < 18; i++) {
    const x = 14 + rnd() * 60;
    const y = 150 + rnd() * 40;
    dot(g, rnd() < 0.3 ? '#d8a04a' : '#1d3b31', x, y);
  }
}

function drawArch(g) {
  // 原创残破石拱门（非特定游戏地标）
  const stone = C.stone;
  const sh = C.stoneSh;
  const hi = C.stoneHi;
  // 左柱
  r(g, sh, 383, 162, 20, 140);
  r(g, stone, 385, 158, 16, 142);
  r(g, hi, 386, 160, 3, 138);
  r(g, sh, 397, 160, 4, 140);
  // 右柱
  r(g, sh, 447, 170, 20, 132);
  r(g, stone, 449, 166, 16, 134);
  r(g, hi, 450, 168, 3, 128);
  r(g, sh, 461, 168, 4, 132);
  // 破拱梁
  r(g, sh, 378, 146, 44, 16);
  r(g, stone, 380, 149, 39, 10);
  r(g, hi, 381, 149, 34, 2);
  r(g, sh, 414, 151, 30, 12);
  r(g, stone, 418, 154, 24, 7);
  // 断口
  for (let i = 0; i < 7; i++) {
    const x = 414 + i * 4;
    const y = 140 + (i % 3) * 3;
    r(g, sh, x, y, 4, 3);
  }
  // 砖缝
  for (let y = 174; y < 296; y += 12) {
    r(g, sh, 385, y, 16, 1);
    r(g, sh, 449, y + 6, 16, 1);
  }
  // 苔藓
  for (const [x, y, w, h] of [
    [384, 220, 5, 22],
    [450, 246, 4, 18],
    [380, 150, 9, 3],
    [454, 156, 6, 3],
  ]) {
    r(g, C.moss, x, y, w, h);
    r(g, C.mossHi, x, y, Math.max(1, w - 2), 1);
  }
  // 藤蔓
  const vine = (x0, y0, x1, y1, n) => {
    for (let i = 0; i <= n; i++) {
      const t = i / n;
      const x = x0 + (x1 - x0) * t + Math.sin(t * 9) * 2;
      const y = y0 + (y1 - y0) * t;
      dot(g, '#1f3c33', x, y);
    }
  };
  vine(382, 160, 376, 236, 34);
  vine(460, 170, 466, 240, 30);
  vine(398, 158, 404, 206, 22);
  // 石台
  r(g, sh, 374, 300, 110, 8);
  r(g, stone, 378, 297, 102, 5);
  r(g, hi, 380, 297, 90, 1);
}

function drawGround(g) {
  // 地平线雾
  for (let y = 246; y < 272; y++) {
    const t = (y - 246) / 26;
    r(g, `rgba(90,110,150,${(0.05 + 0.1 * (1 - t)).toFixed(3)})`, 0, y, 640, 1);
  }
  // 远地面
  r(g, '#131425', 0, 266, 640, 94);
  r(g, '#181a2c', 0, 266, 640, 18);
  // 石板路
  for (let row = 0; row < 5; row++) {
    const y = 270 + row * 12;
    const w = 120 + row * 42;
    r(g, row % 2 ? '#1c1e30' : '#1a1c2d', 250 - w / 2, y, w, 10);
    r(g, '#24263b', 250 - w / 2, y, w, 1);
    for (let x = 250 - w / 2 + 8; x < 250 + w / 2; x += 26) {
      r(g, '#141624', x, y + 2, 1, 8);
    }
  }
  // 平台（三层）
  pixelEllipse(g, '#0b0c16', 244, 320, 208, 25);
  pixelEllipse(g, '#1b1c2d', 244, 314, 198, 22);
  pixelEllipse(g, '#252638', 244, 309, 176, 17);
  pixelEllipse(g, '#2e3046', 244, 305, 158, 13);
  pixelEllipse(g, '#383b54', 244, 302, 140, 9);
  // 原创“驿站法阵”：两道虚线椭圆 + 刻度，强化舞台感
  for (let a = 0; a < Math.PI * 2; a += 0.045) {
    const x = 244 + Math.cos(a) * 66;
    const y = 300 + Math.sin(a) * 17;
    const on = Math.floor(a / 0.045) % 3 !== 0;
    if (on) dot(g, Math.floor(a / 0.045) % 5 === 0 ? '#7d6a3a' : 'rgba(121,242,192,0.22)', x, y);
  }
  for (let a = 0; a < Math.PI * 2; a += 0.08) {
    const x = 244 + Math.cos(a) * 48;
    const y = 300 + Math.sin(a) * 12;
    dot(g, 'rgba(255,202,122,0.16)', x, y);
  }
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2;
    const x = 244 + Math.cos(a) * 57;
    const y = 300 + Math.sin(a) * 15;
    r(g, 'rgba(255,202,122,0.3)', x, y, 2, 1);
  }
  // 石缝与苔
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * Math.PI * 2;
    const x = 244 + Math.cos(a) * (110 + (i % 3) * 15);
    const y = 303 + Math.sin(a) * 9;
    dot(g, '#1a1b2a', x, y);
  }
  for (const [x, y, w] of [
    [170, 302, 8],
    [282, 306, 6],
    [218, 310, 5],
    [310, 299, 4],
  ]) {
    r(g, C.moss, x, y, w, 2);
    dot(g, C.mossHi, x + 1, y);
  }
  // 前景草/石
  for (let i = 0; i < 70; i++) {
    const x = (i * 53) % 640;
    const h = 3 + ((i * 7) % 9);
    const col = i % 5 === 0 ? C.grassHi : C.grass;
    r(g, col, x, 352 - h, 1, h);
  }
  pixelEllipse(g, '#080a12', 80, 358, 90, 18);
  pixelEllipse(g, '#080a12', 560, 360, 110, 22);
  pixelEllipse(g, '#0b1019', 480, 366, 70, 16);
}

export function buildScenery() {
  const { c, g } = makeCanvas(640, 360);
  // 暮色天空：分带 + 轻微抖动
  const top = '#070f1f';
  const mid = '#232846';
  const low = '#5c3655';
  const horizon = '#8a4d5a';
  const bands = 64;
  for (let i = 0; i < bands; i++) {
    const y = i * 4;
    const t = i / (bands - 1);
    const col = t < 0.55 ? mix(top, mid, t / 0.55) : t < 0.86 ? mix(mid, low, (t - 0.55) / 0.31) : mix(low, horizon, (t - 0.86) / 0.14);
    r(g, col, 0, y, 640, 4);
    // 2px 抖动带，弱化色带
    if (i > 0 && i % 2 === 0) {
      const prev = t < 0.55 ? mix(top, mid, (i - 1) / (bands - 1) / 0.55) : col;
      for (let x = (i % 4) * 2; x < 640; x += 8) dot(g, prev, x, y);
      for (let x = 2 + ((i + 1) % 4) * 2; x < 640; x += 8) dot(g, col, x, y - 1);
    }
  }
  const rnd = mulberry32(20261204);
  // 星
  for (let i = 0; i < 110; i++) {
    const x = Math.floor(rnd() * 640);
    const y = Math.floor(rnd() * 186);
    const b = rnd();
    const col = b < 0.15 ? '#ffdca8' : b < 0.45 ? '#c9d8ff' : '#8597c8';
    dot(g, col, x, y);
    if (b > 0.93) {
      dot(g, col, x + 1, y);
      dot(g, col, x, y + 1);
    }
  }
  // 月亮 + 光晕（移到角色右上，避开标题）
  const MX = 318;
  const MY = 96;
  for (let i = 6; i >= 1; i--) {
    pixelEllipse(g, `rgba(240,220,180,${(0.016 * i).toFixed(3)})`, MX, MY, 26 + i * 4, 26 + i * 4);
  }
  pixelEllipse(g, '#f0e2c4', MX, MY, 26, 26);
  pixelEllipse(g, '#f7edd6', MX - 1, MY - 1, 23, 23);
  pixelEllipse(g, '#e3d0ac', MX - 9, MY - 8, 4, 3);
  pixelEllipse(g, '#e3d0ac', MX + 8, MY + 7, 4, 3);
  pixelEllipse(g, '#d9c39f', MX + 7, MY - 10, 3, 2);
  pixelEllipse(g, '#e3d0ac', MX - 13, MY + 9, 3, 2);
  dot(g, '#cfb894', MX - 3, MY + 2);
  // 薄云
  const cloud = (y, x0, w, color) => {
    for (let i = 0; i < 5; i++) {
      const ww = Math.floor(w * (1 - i * 0.12));
      r(g, color, x0 + i * 4, y + i * 2, ww, 2);
    }
  };
  cloud(108, 150, 130, 'rgba(36,40,68,0.55)');
  cloud(130, 260, 180, 'rgba(46,42,72,0.45)');
  cloud(152, 60, 150, 'rgba(60,48,78,0.38)');
  // 远山（列填充）
  for (let x = 0; x < 640; x++) {
    const h = 18 + Math.round(10 * Math.sin(x * 0.013) + 7 * Math.sin(x * 0.031 + 1.4));
    r(g, '#1b2340', x, 214 - h, 1, h + 30);
  }
  for (let x = 0; x < 640; x++) {
    const h = 12 + Math.round(7 * Math.sin(x * 0.021 + 2.2) + 5 * Math.sin(x * 0.047));
    r(g, '#12182d', x, 234 - h, 1, h + 26);
  }
  // 远塔/断柱剪影
  r(g, '#101528', 560, 190, 8, 60);
  r(g, '#101528', 570, 202, 5, 48);
  r(g, '#0e1324', 600, 210, 6, 42);
  drawTree(g);
  drawArch(g);
  drawGround(g);
  // 灯笼绳（灯体逐帧画）
  for (const L of LANTERNS) {
    linePx(g, '#0c0b14', L.x, L.cordTop, L.x + Math.sin(L.seed) * 2, L.y - 10);
  }
  return { bg: c, lanterns: LANTERNS, motes: MOTES };
}

export function drawLantern(ctx, x, y, s, t, phase) {
  const sway = Math.sin(t * 0.8 + phase) * 1.6 * s;
  const px = Math.round(x + sway);
  const py = Math.round(y + Math.sin(t * 0.55 + phase + 1) * 0.8);
  // 光晕
  pixelEllipse(ctx, 'rgba(255,178,90,0.055)', px, py + 2, 22 * s, 20 * s);
  pixelEllipse(ctx, 'rgba(255,178,90,0.09)', px, py + 2, 14 * s, 13 * s);
  pixelEllipse(ctx, 'rgba(255,196,110,0.14)', px, py + 2, 8 * s, 7 * s);
  // 灯体
  const w = Math.round(7 * s);
  const h = Math.round(9 * s);
  r(ctx, '#1a1024', px - w / 2 - 1, py - h / 2 - 1, w + 2, h + 2);
  r(ctx, '#ffb347', px - w / 2, py - h / 2, w, h);
  r(ctx, '#ffd27a', px - w / 2 + 1, py - h / 2 + 1, Math.max(1, w - 2), Math.max(1, h - 2));
  r(ctx, '#fff0c0', px - w / 2 + 1, py - h / 2 + 2, 1, Math.max(1, h - 4));
  r(ctx, '#1a1024', px - w / 2 - 1, py - h / 2 - 2, w + 2, 2);
  r(ctx, '#1a1024', px - w / 2 - 1, py + h / 2, w + 2, 2);
  r(ctx, '#b07c28', px - w / 2, py - h / 2 - 1, w, 1);
  // 灯穗
  r(ctx, '#a83426', px, py + h / 2 + 2, 1, Math.round(4 * s));
  r(ctx, '#f0c04a', px, py + h / 2 + 2, 1, 1);
}

export function drawScenery(ctx, scenery, t) {
  ctx.drawImage(scenery.bg, 0, 0);
  countOp();
  // 灯笼
  for (const L of scenery.lanterns) drawLantern(ctx, L.x, L.y, L.s, t, L.seed);
  // 萤火/浮尘
  for (const m of scenery.motes) {
    const x = m.x + Math.sin(t * m.speed + m.phase) * m.amp;
    const y = m.y + Math.cos(t * m.speed * 0.7 + m.phase) * m.amp * 0.45;
    const a = 0.35 + 0.35 * Math.sin(t * 1.3 + m.phase);
    ctx.globalAlpha = a;
    r(ctx, m.color, x, y, m.size, m.size);
    ctx.globalAlpha = 1;
  }
  // 地面薄雾
  for (let i = 0; i < 3; i++) {
    const x = 40 + i * 190 + Math.sin(t * 0.15 + i) * 18;
    ctx.globalAlpha = 0.05;
    r(ctx, '#9fb4d8', x, 286 + i * 10, 170, 3);
    ctx.globalAlpha = 1;
  }
}

export function drawGroundShadow(ctx, x, y, w, alpha = 0.35) {
  ctx.globalAlpha = alpha;
  pixelEllipse(ctx, '#05060c', x, y, w, Math.max(3, w * 0.16));
  ctx.globalAlpha = 1;
}
