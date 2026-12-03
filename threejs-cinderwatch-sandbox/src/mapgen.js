// 微光沙盘 · 程序化沙盘地图生成（纯数据，可在 Node 中运行）
import {
  GRID, HALF, cellToWorld, mulberry32, valueNoise2
} from './data.js';

export function buildMap(def) {
  const seed = def.seed >>> 0;
  const rng = mulberry32(seed);
  const { radius, power, noise } = def.island;
  const cells = [];
  const pathWorld = def.path.map(([c, r]) => cellToWorld(c, r));

  // 路径采样（用于距离场 / 塔覆盖 / 格子判定）
  const dense = [];
  for (let i = 0; i < pathWorld.length - 1; i++) {
    const a = pathWorld[i], b = pathWorld[i + 1];
    const steps = Math.max(2, Math.ceil(Math.hypot(b.x - a.x, b.z - a.z) / 0.22));
    for (let s = 0; s < steps; s++) {
      const t = s / steps;
      dense.push({ x: a.x + (b.x - a.x) * t, z: a.z + (b.z - a.z) * t });
    }
  }
  dense.push(pathWorld[pathWorld.length - 1]);

  // 路径总长 + 采样表（供模拟按里程取点）
  const segmentLengths = [];
  let pathLength = 0;
  for (let i = 0; i < pathWorld.length - 1; i++) {
    const a = pathWorld[i], b = pathWorld[i + 1];
    const len = Math.hypot(b.x - a.x, b.z - a.z);
    segmentLengths.push(len);
    pathLength += len;
  }
  // 覆盖采样（塔 AI 评分用）沿路径均匀取点
  const coverage = [];
  for (let i = 0; i < pathWorld.length - 1; i++) {
    const a = pathWorld[i], b = pathWorld[i + 1];
    const len = segmentLengths[i];
    const n = Math.max(1, Math.ceil(len / 0.75));
    for (let s = 0; s < n; s++) {
      const t = s / n;
      coverage.push({ x: a.x + (b.x - a.x) * t, z: a.z + (b.z - a.z) * t, key: i + ':' + s });
    }
  }

  // 山脊格
  const ridgeSet = new Set();
  for (const line of def.ridges || []) {
    for (const [c, r] of line) {
      if (c >= 0 && r >= 0 && c < GRID && r < GRID) ridgeSet.add(c + ',' + r);
    }
  }

  function islandAt(col, row) {
    const x = (col - HALF) / radius;
    const z = (row - HALF) / radius;
    const m = Math.pow(Math.abs(x), power) + Math.pow(Math.abs(z), power);
    const n = valueNoise2(col * 0.47 + seed * 0.001, row * 0.47 - seed * 0.001) - 0.5;
    return m < 1 + n * noise * 2;
  }

  for (let row = 0; row < GRID; row++) {
    for (let col = 0; col < GRID; col++) {
      const island = islandAt(col, row);
      let dist = Infinity;
      if (island) {
        const p = cellToWorld(col, row);
        for (const s of dense) {
          const d = Math.hypot(p.x - s.x, p.z - s.z);
          if (d < dist) dist = d;
        }
      }
      const path = island && dist <= 0.74;
      const ridge = ridgeSet.has(col + ',' + row);
      const edge = island && (
        !islandAt(col - 1, row) || !islandAt(col + 1, row) ||
        !islandAt(col, row - 1) || !islandAt(col, row + 1)
      );
      let height = 0;
      if (ridge) height = 1.25;
      else if (edge && !path) {
        const n = valueNoise2(col * 0.9 + 11, row * 0.9 - 7);
        height = n > 0.58 ? 1.05 : 0.52;
      } else if (island && !path) {
        const n = valueNoise2(col * 0.55 + 3, row * 0.55 + 5);
        if (n > 0.82) height = 0.34;
      }
      cells.push({
        col, row, island, dist, path, ridge, edge, height,
        blocked: false, buildable: false, shade: valueNoise2(col * 0.8, row * 0.8)
      });
    }
  }

  const center = cellToWorld(HALF, HALF);
  const decorations = [];
  const grass = [];
  const blocked = new Set();

  // 草丛 / 小石子：不占格，只做视觉
  for (let i = 0; i < (def.decor.grass || 0) * 8; i++) {
    const col = Math.floor(rng() * GRID), row = Math.floor(rng() * GRID);
    const cell = cells[row * GRID + col];
    if (!cell.island || cell.path || cell.height > 0.4) continue;
    const p = cellToWorld(col, row);
    grass.push({
      x: p.x + (rng() - 0.5) * 0.7,
      z: p.z + (rng() - 0.5) * 0.7,
      y: cell.height,
      scale: 0.85 + rng() * 1.0,
      rot: rng() * Math.PI * 2,
      kind: rng() < 0.4 ? 'stone' : 'tuft'
    });
  }

  // 大型装饰占格
  const types = [
    ['pine', def.decor.pine || 0],
    ['crystal', def.decor.crystal || 0],
    ['dead', def.decor.dead || 0],
    ['rock', def.decor.rock || 0],
    ['mushroom', def.decor.mushroom || 0],
    ['ember', def.decor.ember || 0]
  ];
  const candidates = [];
  for (const cell of cells) {
    if (!cell.island || cell.path) continue;
    if (cell.height > 0.45) continue;
    if (cell.dist < 1.7) continue;
    candidates.push(cell);
  }
  // 稳定打乱
  for (let i = candidates.length - 1; i > 0; i--) {
    const j = Math.floor(rng() * (i + 1));
    [candidates[i], candidates[j]] = [candidates[j], candidates[i]];
  }
  let ci = 0;
  for (const [type, count] of types) {
    let placed = 0;
    while (placed < count && ci < candidates.length) {
      const cell = candidates[ci++];
      const key = cell.col + ',' + cell.row;
      if (blocked.has(key)) continue;
      // 与已有装饰保持一点距离，避免堆成一团
      const p = cellToWorld(cell.col, cell.row);
      let near = false;
      for (const d of decorations) {
        if (Math.hypot(d.x - p.x, d.z - p.z) < 1.15) { near = true; break; }
      }
      if (near) continue;
      blocked.add(key);
      cell.blocked = true;
      decorations.push({
        type, col: cell.col, row: cell.row, x: p.x, z: p.z,
        scale: 0.95 + rng() * 0.65,
        rot: rng() * Math.PI * 2,
        tone: rng()
      });
      placed++;
    }
  }

  // 可建造判定
  const buildable = [];
  for (const cell of cells) {
    if (!cell.island || cell.path || cell.blocked) continue;
    if (cell.height > 0.45) continue;
    if (cell.dist < 1.18) continue;
    cell.buildable = true;
    buildable.push(cell);
  }

  const goal = pathWorld[pathWorld.length - 1];
  const spawn = pathWorld[0];

  // 确保入口 / 灯塔附近有呼吸空间
  return {
    def, seed, cells, buildable, decorations, grass,
    pathWorld, pathLength, coverage,
    goal, spawn, center,
    pathCellCount: cells.filter(c => c.path).length
  };
}

export function pointAtDistance(map, dist) {
  const pts = map.pathWorld;
  if (dist <= 0) return { x: pts[0].x, z: pts[0].z, angle: 0 };
  let left = dist;
  for (let i = 0; i < pts.length - 1; i++) {
    const a = pts[i], b = pts[i + 1];
    const len = Math.hypot(b.x - a.x, b.z - a.z);
    if (left <= len) {
      const t = left / len;
      return {
        x: a.x + (b.x - a.x) * t,
        z: a.z + (b.z - a.z) * t,
        angle: Math.atan2(b.x - a.x, b.z - a.z)
      };
    }
    left -= len;
  }
  const a = pts[pts.length - 2], b = pts[pts.length - 1];
  return { x: b.x, z: b.z, angle: Math.atan2(b.x - a.x, b.z - a.z) };
}
