// 微光沙盘 · 数据与常量
// 原创塔防数值 / 地图 / 波次。纯数据，无 DOM / three.js 依赖，可在 Node 中直接跑平衡测试。

export const GRID = 24;              // 24×24 格
export const CELL = 1.0;             // 世界单位 / 格
export const HALF = (GRID - 1) / 2;  // 11.5

export const START_GOLD = 150;
export const START_LIVES = 20;
export const WAVE_COUNT = 10;
export const SELL_RATIO = 0.65;
export const PREP_TIME = 8.0;        // 波次间自动开波倒计时
export const FIRST_PREP = 14.0;      // 开局准备时间
export const AI_INTERVAL = 0.55;     // AI 决策间隔（沿用父任务参数）
export const AI_MAX_TOWERS = 12;
export const AI_RESERVE = 16;

export const TOWER_ORDER = ['bolt', 'ember', 'frost', 'mint'];

export const TOWERS = {
  bolt: {
    id: 'bolt', name: '石弩哨塔', short: '弩塔', role: '单体 · 高射速',
    cost: 45, upgrade: [50, 75],
    range: [3.6, 4.0, 4.4],
    damage: [11, 17, 26],
    rate: [1.15, 1.30, 1.45],
    projSpeed: 15,
    splash: 0,
    slow: 0, slowTime: 0,
    color: 0xffcf85,
    desc: '优先射击走得最远的敌人；升级提升伤害与射程。'
  },
  ember: {
    id: 'ember', name: '焰壶炮台', short: '焰壶', role: '范围 · 溅射',
    cost: 70, upgrade: [65, 90],
    range: [3.4, 3.65, 3.9],
    damage: [14, 21, 31],
    rate: [0.55, 0.62, 0.70],
    projSpeed: 8,
    splash: [1.1, 1.3, 1.5],
    slow: 0, slowTime: 0,
    color: 0xff7a3d,
    desc: '抛掷焰壶，落点范围内的敌人一起受创。'
  },
  frost: {
    id: 'frost', name: '霜晶碑', short: '霜碑', role: '减速 · 控场',
    cost: 60, upgrade: [50, 75],
    range: [4.0, 4.4, 4.8],
    damage: [3, 5, 8],
    rate: [0.90, 1.00, 1.10],
    projSpeed: 11,
    splash: 0,
    slow: [0.45, 0.55, 0.62], slowTime: [1.8, 2.0, 2.2],
    color: 0x8fd8ff,
    desc: '冰晶命中后减速；巨像与壳甲兽有减速抗性。'
  },
  mint: {
    id: 'mint', name: '灯税所', short: '灯税', role: '经济 · 每波产金',
    cost: 55, upgrade: [45, 65],
    range: [2.6, 2.6, 2.6],
    damage: [0, 0, 0],
    rate: [0, 0, 0],
    projSpeed: 0,
    splash: 0, slow: 0, slowTime: 0,
    income: [6, 10, 15],
    color: 0xf0c16b,
    desc: '每波结束产出金币；越早建回本越快，不参与攻击。'
  }
};

export const ENEMIES = {
  walker: {
    id: 'walker', name: '苔行者', hp: 34, speed: 2.35, bounty: 7, leak: 1,
    armor: 0, slowResist: 0, radius: 0.30, color: 0xa9c08a, scale: 1.18
  },
  moth: {
    id: 'moth', name: '幽羽蛾', hp: 22, speed: 3.65, bounty: 6, leak: 1,
    armor: 0, slowResist: 0, radius: 0.26, color: 0xc9b7ff, scale: 0.9
  },
  brute: {
    id: 'brute', name: '壳甲兽', hp: 120, speed: 1.70, bounty: 15, leak: 2,
    armor: 2, slowResist: 0, radius: 0.40, color: 0xb98a62, scale: 1.42
  },
  boss: {
    id: 'boss', name: '霜核巨像', hp: 820, speed: 1.25, bounty: 140, leak: 8,
    armor: 4, slowResist: 0.4, radius: 0.62, color: 0x7f9fc4, scale: 2.25
  }
};

// 每波 HP 缩放：与父任务同构（线性 + 二次），便于复用平衡经验
export function hpScale(wave) {
  const w = Math.max(1, wave);
  return 1 + 0.09 * (w - 1) + 0.004 * (w - 1) * (w - 1);
}

// 10 波；group: {type, count, gap, delay}
export const WAVES = [
  { groups: [{ type: 'walker', count: 6, gap: 1.00, delay: 0.4 }] },
  { groups: [{ type: 'walker', count: 9, gap: 0.85, delay: 0.3 }] },
  { groups: [
    { type: 'moth', count: 8, gap: 0.70, delay: 0.3 },
    { type: 'walker', count: 3, gap: 1.00, delay: 4.2 }
  ] },
  { groups: [
    { type: 'brute', count: 3, gap: 1.60, delay: 0.8 },
    { type: 'walker', count: 8, gap: 0.80, delay: 5.0 }
  ] },
  { groups: [
    { type: 'moth', count: 12, gap: 0.55, delay: 0.3 },
    { type: 'brute', count: 2, gap: 2.00, delay: 5.5 }
  ] },
  { groups: [
    { type: 'brute', count: 4, gap: 1.40, delay: 0.6 },
    { type: 'walker', count: 10, gap: 0.80, delay: 4.0 },
    { type: 'moth', count: 6, gap: 0.70, delay: 9.5 }
  ] },
  { groups: [
    { type: 'moth', count: 14, gap: 0.50, delay: 0.3 },
    { type: 'brute', count: 4, gap: 1.60, delay: 5.0 }
  ] },
  { groups: [
    { type: 'walker', count: 16, gap: 0.55, delay: 0.4 },
    { type: 'brute', count: 3, gap: 1.70, delay: 8.0 },
    { type: 'moth', count: 8, gap: 0.65, delay: 8.0 }
  ] },
  { groups: [
    { type: 'brute', count: 6, gap: 1.20, delay: 0.5 },
    { type: 'moth', count: 12, gap: 0.60, delay: 5.0 },
    { type: 'walker', count: 8, gap: 0.75, delay: 10.0 }
  ] },
  { groups: [
    { type: 'boss', count: 1, gap: 1.0, delay: 1.0 },
    { type: 'brute', count: 6, gap: 1.30, delay: 6.0 },
    { type: 'moth', count: 12, gap: 0.55, delay: 9.0 }
  ] }
];

export function waveClearBonus(wave) {
  return 18 + 6 * wave;
}

export function earlyCallBonus(wave) {
  return 5 + Math.min(6, wave) * 2;
}

// ---------- 地图 ----------
// 坐标均为格坐标；x=col（右），z=row（下）。路径首点在岛外（暗处出怪），末点为灯塔。
export const MAPS = [
  {
    id: 'moss', name: '苔灯岛', subtitle: '苔痕与灯火',
    seed: 20261203,
    island: { radius: 11.65, power: 4, noise: 0.14 },
    path: [
      [0, 20], [6, 20], [6, 16], [11, 16], [11, 20], [17, 20], [17, 14],
      [12, 14], [12, 8], [17, 8], [17, 4], [19, 2]
    ],
    ridges: [
      [[2, 9], [3, 9], [3, 10], [2, 10]],
      [[19, 10], [20, 10], [20, 11], [19, 11]],
      [[7, 3], [8, 3], [8, 4]]
    ],
    decor: { pine: 16, rock: 16, mushroom: 12, grass: 34 },
    palette: {
      bg: 0x070b10, fog: 0x0a1410,
      topA: 0x4c7048, topB: 0x3a5c3a, topC: 0x60784a,
      pathA: 0x7d6b52, pathB: 0x665544, pathEdge: 0x493e30,
      cliffA: 0x4c4034, cliffB: 0x342b22, cliffC: 0x201a14,
      rockA: 0x6a6c60, rockB: 0x4f5148,
      accent: 0xf2bd6b, lamp: 0xffb050, glow: 0xff8a3c, cool: 0x8fd8ff,
      hemiSky: 0x9fb8d8, hemiGround: 0x2a2418, hemiIntensity: 0.85,
      key: 0xffd9a0, keyIntensity: 3.0,
      beacon: 0xffb050, ambient: 'fireflies'
    }
  },
  {
    id: 'frost', name: '霜粟岛', subtitle: '冻土与冷星',
    seed: 20261207,
    island: { radius: 11.65, power: 4, noise: 0.12 },
    path: [
      [24, 22], [22, 22], [22, 17], [17, 17], [17, 21], [12, 21],
      [12, 16], [7, 16], [7, 20], [3, 20], [3, 12], [8, 12],
      [8, 7], [3, 7], [3, 2], [9, 1]
    ],
    ridges: [
      [[13, 5], [14, 5], [14, 6], [13, 6]],
      [[19, 8], [20, 8], [20, 9]],
      [[5, 15], [6, 15], [6, 16]]
    ],
    decor: { pine: 12, crystal: 16, rock: 12, grass: 24 },
    palette: {
      bg: 0x070a13, fog: 0x0a1120,
      topA: 0x4d6580, topB: 0x3b5068, topC: 0x67809e,
      pathA: 0x5c6678, pathB: 0x4d5668, pathEdge: 0x323a4c,
      cliffA: 0x465068, cliffB: 0x323a4e, cliffC: 0x1e2330,
      rockA: 0x7a8b9e, rockB: 0x5a6a7c,
      accent: 0x9fe0ff, lamp: 0xffbf70, glow: 0x6fc8ff, cool: 0xd8ecff,
      hemiSky: 0xbcd6ff, hemiGround: 0x1a2030, hemiIntensity: 0.8,
      key: 0xcfe6ff, keyIntensity: 2.9,
      beacon: 0x8fd8ff, ambient: 'snow'
    }
  },
  {
    id: 'cinder', name: '烬沙岛', subtitle: '余温与旋沙',
    seed: 20261211,
    island: { radius: 11.65, power: 4, noise: 0.13 },
    path: [
      [24, 22], [4, 22], [4, 4], [20, 4], [20, 18], [8, 18],
      [8, 9], [15, 9], [15, 14], [11, 14], [11, 11]
    ],
    ridges: [
      [[9, 6], [10, 6], [10, 7]],
      [[17, 12], [18, 12], [18, 13], [17, 13]],
      [[2, 15], [3, 15], [3, 16]]
    ],
    decor: { dead: 14, rock: 18, ember: 12, grass: 18 },
    palette: {
      bg: 0x0d0708, fog: 0x160c0a,
      topA: 0x7d583a, topB: 0x63462f, topC: 0x967046,
      pathA: 0x8d674c, pathB: 0x715340, pathEdge: 0x4a3326,
      cliffA: 0x5a3828, cliffB: 0x3e261d, cliffC: 0x271711,
      rockA: 0x7a6250, rockB: 0x584238,
      accent: 0xffb04a, lamp: 0xff9a4a, glow: 0xff5a2a, cool: 0xffd9b0,
      hemiSky: 0xffb890, hemiGround: 0x2a1410, hemiIntensity: 0.9,
      key: 0xffc890, keyIntensity: 3.1,
      beacon: 0xff7a3c, ambient: 'embers'
    }
  }
];

export function getMap(id) {
  return MAPS.find(m => m.id === id) || MAPS[0];
}

// ---------- 确定性随机 / 噪声 ----------
export function mulberry32(seed) {
  let a = seed >>> 0;
  return function () {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function hash2(x, y) {
  let h = Math.imul(x | 0, 374761393) ^ Math.imul(y | 0, 668265263);
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  return ((h ^ (h >>> 16)) >>> 0) / 4294967296;
}

function smooth(t) { return t * t * (3 - 2 * t); }

export function valueNoise2(x, y) {
  const xi = Math.floor(x), yi = Math.floor(y);
  const xf = smooth(x - xi), yf = smooth(y - yi);
  const a = hash2(xi, yi), b = hash2(xi + 1, yi);
  const c = hash2(xi, yi + 1), d = hash2(xi + 1, yi + 1);
  return (a + (b - a) * xf) * (1 - yf) + (c + (d - c) * xf) * yf;
}

// ---------- 坐标 ----------
export function cellToWorld(col, row) {
  return { x: (col - HALF) * CELL, z: (row - HALF) * CELL };
}

export function towerStats(type, level) {
  const t = TOWERS[type];
  const i = level - 1;
  return {
    damage: t.damage[i],
    rate: t.rate[i],
    range: t.range[i],
    splash: t.splash ? t.splash[i] : 0,
    slow: t.slow ? t.slow[i] : 0,
    slowTime: t.slowTime ? t.slowTime[i] : 0,
    income: t.income ? t.income[i] : 0,
    projSpeed: t.projSpeed
  };
}
