// 微光沙盘 · 塔防模拟（纯逻辑，无 three.js / DOM）
import {
  GRID, START_GOLD, START_LIVES, WAVE_COUNT, SELL_RATIO, PREP_TIME, FIRST_PREP,
  AI_INTERVAL, AI_MAX_TOWERS, AI_RESERVE, TOWERS, ENEMIES, WAVES,
  hpScale, waveClearBonus, earlyCallBonus, getMap,
  cellToWorld, towerStats
} from './data.js';
import { buildMap, pointAtDistance } from './mapgen.js';

let nextTowerId = 1;

export class GameSim {
  constructor(mapId = 'moss', opts = {}) {
    this.mapId = mapId;
    this.map = buildMap(getMap(mapId));
    this.aiEnabled = !!opts.ai;
    this.reset();
  }

  reset() {
    this.gold = START_GOLD;
    this.lives = START_LIVES;
    this.wave = 0;
    this.phase = 'prep';
    this.prepTimer = FIRST_PREP;
    this.enemies = [];
    this.towers = [];
    this.towerAt = new Map();
    this.projectiles = [];
    this.spawnQueue = [];
    this.waveClock = 0;
    this.time = 0;
    this.kills = 0;
    this.leaked = 0;
    this.goldEarned = 0;
    this.towersBuilt = 0;
    this.aiTimer = 0.3;
    this.aiDecisions = 0;
    this.events = [];
    this.logs = [];
    this.lastSaveLogAt = -99;
    this.selectedTowerId = null;
    this.stats = { waveTimes: [] };
    this.startedAt = 0;
  }

  setMap(mapId) {
    this.mapId = mapId;
    this.map = buildMap(getMap(mapId));
    this.reset();
  }

  emit(type, data = {}) {
    this.events.push({ ...data, type });
  }

  drainEvents() {
    const out = this.events;
    this.events = [];
    return out;
  }

  log(kind, text) {
    this.logs.unshift({ kind, text, wave: Math.max(1, this.wave), t: this.time });
    if (this.logs.length > 24) this.logs.length = 24;
  }

  // ---------- 建造 / 升级 / 出售 ----------
  cellAt(col, row) {
    if (col < 0 || row < 0 || col >= GRID || row >= GRID) return null;
    return this.map.cells[row * GRID + col];
  }

  towerByCell(col, row) {
    return this.towerAt.get(col + ',' + row) || null;
  }

  towerById(id) {
    return this.towers.find(t => t.id === id) || null;
  }

  canBuild(col, row, type) {
    if (!TOWERS[type]) return { ok: false, reason: '未知塔型' };
    if (this.phase === 'won' || this.phase === 'lost') return { ok: false, reason: '对局已结束' };
    const cell = this.cellAt(col, row);
    if (!cell || !cell.buildable) return { ok: false, reason: '这里不能建造' };
    if (this.towerByCell(col, row)) return { ok: false, reason: '已有塔' };
    if (this.gold < TOWERS[type].cost) return { ok: false, reason: '金币不足' };
    return { ok: true };
  }

  tryBuild(col, row, type, silent = false) {
    const check = this.canBuild(col, row, type);
    if (!check.ok) {
      if (!silent) this.emit('toast', { text: check.reason, tone: 'warn' });
      return check;
    }
    const def = TOWERS[type];
    this.gold -= def.cost;
    const p = cellToWorld(col, row);
    const tower = {
      id: nextTowerId++, type, level: 1, col, row, x: p.x, z: p.z,
      cd: 0.2, angle: 0, totalInvested: def.cost, shots: 0, killed: 0, builtAt: this.time
    };
    this.towers.push(tower);
    this.towerAt.set(col + ',' + row, tower);
    this.towersBuilt++;
    this.emit('build', { tower });
    return { ok: true, tower };
  }

  tryUpgrade(towerId, silent = false) {
    const tower = this.towerById(towerId);
    if (!tower) return { ok: false, reason: '未选中塔' };
    if (tower.level >= 3) {
      if (!silent) this.emit('toast', { text: '已是最高级', tone: 'warn' });
      return { ok: false, reason: '已满级' };
    }
    const cost = TOWERS[tower.type].upgrade[tower.level - 1];
    if (this.gold < cost) {
      if (!silent) this.emit('toast', { text: '金币不足', tone: 'warn' });
      return { ok: false, reason: '金币不足' };
    }
    this.gold -= cost;
    tower.level++;
    tower.totalInvested += cost;
    this.emit('upgrade', { tower });
    return { ok: true, tower };
  }

  sellRefund(tower) {
    return Math.floor(tower.totalInvested * SELL_RATIO);
  }

  trySell(towerId, silent = false) {
    const tower = this.towerById(towerId);
    if (!tower) return { ok: false, reason: '未选中塔' };
    const refund = this.sellRefund(tower);
    this.gold += refund;
    this.towers = this.towers.filter(t => t.id !== towerId);
    this.towerAt.delete(tower.col + ',' + tower.row);
    if (this.selectedTowerId === towerId) this.selectedTowerId = null;
    this.emit('sell', { tower, refund });
    return { ok: true, refund };
  }

  // ---------- 波次 ----------
  nextWave() { return Math.min(WAVE_COUNT, this.wave + 1); }

  canCallEarly() {
    return this.phase === 'prep' && this.wave < WAVE_COUNT;
  }

  callEarly() {
    if (!this.canCallEarly()) return false;
    const bonus = earlyCallBonus(this.nextWave());
    this.gold += bonus;
    this.goldEarned += bonus;
    this.emit('toast', { text: `提前召唤 +${bonus} 金币`, tone: 'good' });
    this.startWave();
    return true;
  }

  startWave() {
    if (this.phase !== 'prep') return false;
    const w = this.wave + 1;
    if (w > WAVE_COUNT) return false;
    this.wave = w;
    this.phase = 'wave';
    this.waveClock = 0;
    this.spawnQueue = [];
    const def = WAVES[w - 1];
    for (const g of def.groups) {
      for (let i = 0; i < g.count; i++) {
        this.spawnQueue.push({
          type: g.type,
          t: (g.delay || 0) + i * g.gap,
          index: i
        });
      }
    }
    this.spawnQueue.sort((a, b) => a.t - b.t);
    this.emit('waveStart', { wave: w });
    if (this.aiEnabled) this.log('波', `第 ${w} 波来袭 · ${this.spawnQueue.length} 只`);
    return true;
  }

  spawnEnemy(type) {
    const base = ENEMIES[type];
    const scale = hpScale(this.wave);
    const hp = Math.round(base.hp * scale);
    const enemy = {
      id: nextTowerId++, type, hp, maxHp: hp,
      speed: base.speed, dist: 0, x: this.map.spawn.x, z: this.map.spawn.z,
      angle: 0, armor: base.armor, slowResist: base.slowResist,
      slow: 0, slowTime: 0, dead: false, scale: base.scale
    };
    this.enemies.push(enemy);
    return enemy;
  }

  finishWave() {
    const w = this.wave;
    let bonus = waveClearBonus(w);
    let income = 0;
    for (const tower of this.towers) {
      if (tower.type === 'mint') income += towerStats('mint', tower.level).income;
    }
    this.gold += bonus + income;
    this.goldEarned += bonus + income;
    this.stats.waveTimes.push({ wave: w, t: this.time });
    this.emit('waveClear', { wave: w, bonus, income });
    if (w >= WAVE_COUNT) {
      this.phase = 'won';
      this.emit('win', { wave: w, kills: this.kills, lives: this.lives, time: this.time });
    } else {
      this.phase = 'prep';
      this.prepTimer = PREP_TIME;
      this.emit('prep', { next: w + 1, time: PREP_TIME });
    }
  }

  // ---------- 主更新 ----------
  update(dt) {
    if (this.phase === 'won' || this.phase === 'lost') return;
    this.time += dt;

    if (this.phase === 'prep') {
      if (this.aiEnabled) this.updateAI(dt);
      this.prepTimer -= dt;
      if (this.prepTimer <= 0) this.startWave();
      return;
    }

    // 出怪
    this.waveClock += dt;
    while (this.spawnQueue.length && this.spawnQueue[0].t <= this.waveClock) {
      const s = this.spawnQueue.shift();
      this.spawnEnemy(s.type);
    }

    // 敌人移动
    for (const e of this.enemies) {
      if (e.dead) continue;
      if (e.slowTime > 0) {
        e.slowTime -= dt;
        if (e.slowTime <= 0) e.slow = 0;
      }
      const slowFactor = 1 - e.slow * (1 - e.slowResist);
      e.dist += e.speed * slowFactor * dt;
      const pos = pointAtDistance(this.map, e.dist);
      e.x = pos.x; e.z = pos.z; e.angle = pos.angle;
      if (e.dist >= this.map.pathLength) {
        e.dead = true;
        e.leaked = true;
        this.lives -= ENEMIES[e.type].leak;
        this.leaked++;
        this.emit('leak', { x: e.x, z: e.z, damage: ENEMIES[e.type].leak, enemyType: e.type });
        if (this.lives <= 0) {
          this.lives = 0;
          this.phase = 'lost';
          this.emit('lose', { wave: this.wave, kills: this.kills, time: this.time });
        }
      }
    }
    // 清理漏怪 / 死亡
    this.enemies = this.enemies.filter(e => !e.dead);
    if (this.phase === 'lost') return;

    // 塔开火
    for (const tower of this.towers) {
      if (tower.type === 'mint') continue;
      const st = towerStats(tower.type, tower.level);
      tower.cd -= dt;
      if (tower.cd > 0) continue;
      const target = this.findTarget(tower.x, tower.z, st.range);
      if (!target) continue;
      tower.cd = 1 / st.rate;
      tower.angle = Math.atan2(target.x - tower.x, target.z - tower.z);
      tower.shots++;
      this.projectiles.push({
        id: nextTowerId++, towerId: tower.id, towerType: tower.type, level: tower.level,
        x: tower.x, z: tower.z, y: 0.9,
        targetId: target.id, tx: target.x, tz: target.z,
        speed: st.projSpeed || 10,
        damage: st.damage, splash: st.splash, slow: st.slow, slowTime: st.slowTime,
        armorPierce: 0, life: 0, maxLife: 3.5
      });
      this.emit('shot', {
        towerType: tower.type, x: tower.x, z: tower.z,
        tx: target.x, tz: target.z, targetId: target.id
      });
    }

    // 弹道
    for (const p of this.projectiles) {
      p.life += dt;
      const target = this.enemies.find(e => e.id === p.targetId && !e.dead);
      if (target) { p.tx = target.x; p.tz = target.z; }
      const dx = p.tx - p.x, dz = p.tz - p.z;
      const dist = Math.hypot(dx, dz);
      const step = p.speed * dt;
      if (dist <= Math.max(0.18, step)) {
        p.x = p.tx; p.z = p.tz;
        p.done = true;
        this.resolveHit(p);
      } else {
        p.x += dx / dist * step;
        p.z += dz / dist * step;
      }
      if (p.life > p.maxLife) p.done = true;
    }
    this.projectiles = this.projectiles.filter(p => !p.done);

    if (this.aiEnabled) this.updateAI(dt);

    // 波次结束：队列空 + 场上无敌人
    if (this.phase === 'wave' && this.spawnQueue.length === 0 && this.enemies.length === 0) {
      this.finishWave();
    }
  }

  findTarget(x, z, range) {
    let best = null;
    for (const e of this.enemies) {
      if (e.dead) continue;
      const d = Math.hypot(e.x - x, e.z - z);
      if (d > range) continue;
      if (!best || e.dist > best.dist) best = e;
    }
    return best;
  }

  resolveHit(p) {
    const st = towerStats(p.towerType, p.level);
    const hit = [];
    if (st.splash > 0) {
      for (const e of this.enemies) {
        if (e.dead) continue;
        if (Math.hypot(e.x - p.x, e.z - p.z) <= st.splash + ENEMIES[e.type].radius * 0.5) hit.push(e);
      }
    } else {
      const target = this.enemies.find(e => e.id === p.targetId && !e.dead);
      if (target) hit.push(target);
    }
    this.emit('impact', {
      x: p.x, z: p.z, towerType: p.towerType, splash: st.splash > 0, hit: hit.length
    });
    for (const e of hit) {
      const dmg = Math.max(1, Math.round(st.damage - e.armor));
      e.hp -= dmg;
      if (st.slow > 0) {
        const amount = st.slow * (1 - e.slowResist);
        if (amount >= e.slow) e.slow = amount;
        e.slowTime = Math.max(e.slowTime, st.slowTime);
      }
      if (e.hp <= 0 && !e.dead) {
        e.dead = true;
        this.kills++;
        const bounty = ENEMIES[e.type].bounty;
        this.gold += bounty;
        this.goldEarned += bounty;
        const owner = this.towerById(p.towerId);
        if (owner) owner.killed++;
        this.emit('kill', {
          x: e.x, z: e.z, enemyType: e.type, bounty,
          boss: e.type === 'boss'
        });
      }
    }
  }

  // ---------- AI 指挥官（与玩家共用同一套建造/升级/金币） ----------
  updateAI(dt) {
    this.aiTimer -= dt;
    if (this.aiTimer > 0) return;
    this.aiTimer += AI_INTERVAL;
    this.aiDecisions++;
    this.aiThink();
  }

  attackTowers() {
    return this.towers.filter(t => t.type !== 'mint');
  }

  towerCount(type) {
    return this.towers.filter(t => t.type === type).length;
  }

  chooseBuildType() {
    const next = this.nextWave();
    const comp = WAVES[Math.min(WAVES.length - 1, next - 1)].groups;
    let moths = 0, brutes = 0, total = 0;
    for (const g of comp) {
      total += g.count;
      if (g.type === 'moth') moths += g.count;
      if (g.type === 'brute' || g.type === 'boss') brutes += g.count;
    }
    if (this.towerCount('frost') === 0 && (brutes > 0 || next >= 4)) return 'frost';
    if (this.towerCount('ember') === 0 && (moths >= 6 || total >= 8)) return 'ember';
    if (moths >= 10) return 'ember';
    if (brutes >= 4) return 'frost';
    return 'bolt';
  }

  bestBuildCell(type) {
    const attack = this.towers.filter(t => t.type !== 'mint');
    const range = TOWERS[type].range[0];
    let best = null;
    for (const cell of this.map.buildable) {
      if (this.towerByCell(cell.col, cell.row)) continue;
      const p = cellToWorld(cell.col, cell.row);
      let score = 0;
      let covered = 0;
      for (const s of this.map.coverage) {
        if (Math.hypot(s.x - p.x, s.z - p.z) > range) continue;
        let stack = 0;
        for (const t of attack) {
          if (Math.hypot(t.x - s.x, t.z - s.z) <= towerStats(t.type, t.level).range) stack++;
        }
        score += 1 / (1 + stack * 0.85);
        covered++;
      }
      if (type === 'mint') {
        // 经济塔：优先找覆盖最低、靠内的空位，不抢火力位
        score = -score + (4 - Math.min(4, Math.hypot(p.x, p.z) * 0.18));
        for (const t of this.towers) {
          const d = Math.hypot(t.x - p.x, t.z - p.z);
          if (d < 2.6) score -= 3;
        }
        if (this.lives < 8) score -= 2;
      } else {
        for (const t of attack) {
          if (Math.hypot(t.x - p.x, t.z - p.z) < 2.2) score -= 2.5;
        }
        if (covered < 3) continue;
      }
      const key = score * 1000 - cell.row * 0.01 - cell.col * 0.001;
      if (!best || key > best.key) best = { cell, key, p };
    }
    return best ? best.cell : null;
  }

  aiBuild(type, reason) {
    const cell = this.bestBuildCell(type);
    if (!cell) return false;
    const res = this.tryBuild(cell.col, cell.row, type, true);
    if (res.ok) {
      this.log('建', `${TOWERS[type].name} · ${cell.col},${cell.row} · ${reason}`);
      return true;
    }
    return false;
  }

  aiTryUpgrade() {
    const candidates = this.attackTowers()
      .filter(t => t.level < 3)
      .sort((a, b) => {
        if (a.level !== b.level) return a.level - b.level;
        const pri = { ember: 0, frost: 1, bolt: 2 };
        return (pri[a.type] ?? 3) - (pri[b.type] ?? 3);
      });
    for (const t of candidates) {
      const cost = TOWERS[t.type].upgrade[t.level - 1];
      if (this.gold >= cost + AI_RESERVE) {
        const res = this.tryUpgrade(t.id, true);
        if (res.ok) {
          this.log('升', `${TOWERS[t.type].name} 升至 L${t.level} · 覆盖 ${t.col},${t.row}`);
          return true;
        }
      }
    }
    return false;
  }

  aiThink() {
    const wave = this.nextWave();
    const attacks = this.attackTowers();
    // 1. 起手火力
    if (attacks.length < 2) {
      this.aiBuild('bolt', '起手火力');
      return;
    }
    // 2. 必需控制（第 3 波前）
    if (wave >= 3 && this.towerCount('frost') === 0) {
      if (this.gold >= TOWERS.frost.cost) { this.aiBuild('frost', '需要减速'); return; }
    }
    if (wave >= 4 && this.towerCount('ember') === 0) {
      if (this.gold >= TOWERS.ember.cost) { this.aiBuild('ember', '需要范围火力'); return; }
    }
    // 3. 经济塔（2–7 波，至多 1 座）
    if (wave >= 3 && wave <= 8 && attacks.length >= 4 && this.towerCount('mint') === 0) {
      if (this.gold >= TOWERS.mint.cost + 25) {
        if (this.aiBuild('mint', '早期经济')) return;
      }
    }
    // 4. 数量目标
    const target = Math.min(AI_MAX_TOWERS, 4 + Math.ceil(this.wave * 0.7));
    if (attacks.length < target) {
      const type = this.chooseBuildType();
      if (this.gold >= TOWERS[type].cost) {
        if (this.aiBuild(type, `第 ${wave} 波需要`)) return;
      }
    }
    // 5. 升级
    if (this.aiTryUpgrade()) return;
    // 6. 存钱（限频，避免刷屏）
    if (this.time - this.lastSaveLogAt > 9) {
      const need = attacks.length < target ? TOWERS[this.chooseBuildType()].cost : 0;
      if (need > 0 && this.gold < need) {
        this.log('存', `攒 ${this.gold}/${need} 金币 · 等下一座塔`);
        this.lastSaveLogAt = this.time;
      } else if (this.gold >= 40) {
        this.log('存', `留 ${this.gold} 金币 · 等升级窗口`);
        this.lastSaveLogAt = this.time;
      }
    }
  }

  // ---------- 状态快照 ----------
  state() {
    return {
      mapId: this.mapId,
      phase: this.phase,
      wave: this.wave,
      nextWave: this.nextWave(),
      waveCount: WAVE_COUNT,
      prepTimer: Math.max(0, this.prepTimer),
      gold: this.gold,
      lives: this.lives,
      enemies: this.enemies.length,
      kills: this.kills,
      leaked: this.leaked,
      towers: this.towers.length,
      ai: this.aiEnabled,
      time: this.time,
      aiLogs: this.logs.slice(0, 3),
      goldEarned: this.goldEarned,
      towersBuilt: this.towersBuilt
    };
  }
}

// 无人值守：AI 自动打完整局（供 Node smoke / 浏览器 autotest）
export function runAutotest(mapId, { maxSeconds = 1500, dt = 1 / 60 } = {}) {
  const sim = new GameSim(mapId, { ai: true });
  let steps = 0;
  const limit = Math.ceil(maxSeconds / dt);
  while (sim.phase !== 'won' && sim.phase !== 'lost' && steps < limit) {
    sim.update(dt);
    steps++;
    sim.drainEvents();
  }
  return {
    mapId,
    won: sim.phase === 'won',
    lost: sim.phase === 'lost',
    wave: sim.wave,
    kills: sim.kills,
    leaked: sim.leaked,
    lives: sim.lives,
    gold: sim.gold,
    towers: sim.towers.length,
    towersBuilt: sim.towersBuilt,
    simTime: sim.time,
    aiDecisions: sim.aiDecisions,
    steps,
    towersList: sim.towers.map(t => ({ type: t.type, level: t.level, col: t.col, row: t.row }))
  };
}
