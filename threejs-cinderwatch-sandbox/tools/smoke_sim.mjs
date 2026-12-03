// 纯逻辑冒烟 / 平衡测试：node tools/smoke_sim.mjs
import { MAPS, WAVES, TOWERS, ENEMIES, GRID, START_GOLD, START_LIVES } from '../src/data.js';
import { GameSim, runAutotest } from '../src/sim.js';

let checks = 0, fails = 0;
function ok(cond, label, detail = '') {
  checks++;
  if (!cond) { fails++; console.error('FAIL', label, detail); }
  else console.log('ok  ', label, detail);
}

console.log('== 地图 ==');
for (const def of MAPS) {
  const sim = new GameSim(def.id);
  const m = sim.map;
  ok(m.buildable.length >= 50, `${def.id} 可建格 ≥50`, `buildable=${m.buildable.length}`);
  ok(m.pathLength > 25, `${def.id} 路径长度 >25`, `len=${m.pathLength.toFixed(1)}`);
  ok(m.pathCellCount > 20, `${def.id} 路径格 >20`, `pathCells=${m.pathCellCount}`);
  ok(m.decorations.length >= 12, `${def.id} 装饰 ≥12`, `decor=${m.decorations.length}`);
  ok(m.goal && Math.abs(m.goal.x) < 12 && Math.abs(m.goal.z) < 12, `${def.id} 灯塔在岛内`);
}

console.log('== 建造 / 升级 / 出售 ==');
{
  const sim = new GameSim('moss');
  const cell = sim.map.buildable.find(c => c.dist > 1.5 && c.dist < 3);
  const g0 = sim.gold;
  const r = sim.tryBuild(cell.col, cell.row, 'bolt');
  ok(r.ok, '建造石弩', JSON.stringify({ col: cell.col, row: cell.row }));
  ok(sim.gold === g0 - TOWERS.bolt.cost, '建造扣费', `${g0}->${sim.gold}`);
  const t = r.tower;
  const up = sim.tryUpgrade(t.id);
  ok(up.ok && t.level === 2, '升级到 L2');
  const refund = sim.sellRefund(t);
  const g1 = sim.gold;
  const sold = sim.trySell(t.id);
  ok(sold.ok && sim.gold === g1 + refund, '出售返还 65%', `refund=${refund}`);
  ok(sim.tryBuild(cell.col, cell.row, 'bolt').ok, '出售后格子可再建');
}

console.log('== 护甲 / 减速 ==');
{
  const sim = new GameSim('frost');
  sim.phase = 'wave'; sim.wave = 1; sim.waveClock = 999; sim.spawnQueue = [];
  const e = sim.spawnEnemy('brute');
  e.dist = 2;
  // 手工塞入一发霜弹并解析命中
  const p = {
    towerId: 0, towerType: 'frost', level: 1, x: e.x, z: e.z,
    targetId: e.id, damage: 999, splash: 0, slow: 0.45, slowTime: 1.8
  };
  const hp0 = e.hp;
  sim.resolveHit(p);
  ok(e.hp === hp0 - Math.max(1, Math.round(TOWERS.frost.damage[0] - e.armor)), '护甲减伤生效');
  ok(e.slow > 0 && e.slowTime > 0, '减速生效', `slow=${e.slow.toFixed(2)}`);
  const boss = sim.spawnEnemy('boss');
  boss.slow = 0; boss.slowTime = 0;
  sim.resolveHit({ ...p, level: 3, targetId: boss.id });
  ok(Math.abs(boss.slow - 0.62 * 0.6) < 1e-6, 'Boss 减速抗性 40%', `slow=${boss.slow.toFixed(3)}`);
}

console.log('== AI 无人值守（三图） ==');
const results = [];
for (const def of MAPS) {
  const t0 = Date.now();
  const r = runAutotest(def.id);
  results.push(r);
  ok(r.won, `${def.id} AI 胜利`, JSON.stringify({
    wave: r.wave, kills: r.kills, lives: r.lives, leaked: r.leaked,
    towers: r.towers, time: r.simTime.toFixed(1), decisions: r.aiDecisions
  }));
  ok(r.aiDecisions > 0 && r.towersBuilt >= 2, `${def.id} AI 确实行动`, `builds=${r.towersBuilt}`);
  console.log('    wall', ((Date.now() - t0) / 1000).toFixed(2) + 's', r.towersList.map(t => t.type + t.level).join(' '));
}

console.log('== 确定性 ==');
{
  const a = runAutotest('moss', { maxSeconds: 600 });
  const b = runAutotest('moss', { maxSeconds: 600 });
  ok(a.wave === b.wave && a.kills === b.kills && a.lives === b.lives && a.towers === b.towers, '同图两次结果一致');
}

console.log('== 基本规则 ==');
{
  const sim = new GameSim('moss');
  ok(sim.gold === START_GOLD && sim.lives === START_LIVES, '初始金币/生命', `${sim.gold}/${sim.lives}`);
  ok(sim.callEarly(), '提前召唤成功');
  ok(sim.wave === 1 && sim.phase === 'wave', '提前召唤立即开波');
  ok(!sim.tryBuild(-1, -1, 'bolt').ok, '界外建造被拒');
  const pcell = sim.map.cells.find(c => c.path);
  ok(!sim.tryBuild(pcell.col, pcell.row, 'bolt').ok, '路径上建造被拒');
  ok(sim.tryBuild(sim.map.buildable[0].col, sim.map.buildable[0].row, 'mint').ok, '经济塔可建');
  // 漏怪扣血
  const before = sim.lives;
  const e = sim.spawnEnemy('walker');
  e.dist = sim.map.pathLength - 0.01;
  sim.update(0.1);
  ok(sim.lives === before - ENEMIES.walker.leak, '漏怪扣生命', `${before}->${sim.lives}`);
}

console.log(`\nSMOKE ${fails === 0 ? 'OK' : 'FAILED'} checks=${checks} fails=${fails}`);
console.log(JSON.stringify(results, null, 2));
process.exit(fails ? 1 : 0);
