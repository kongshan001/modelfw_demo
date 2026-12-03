// 微光沙盘 · DOM UI：原创像素风 HUD / 菜单 / 结算
import {
  MAPS, TOWERS, TOWER_ORDER, earlyCallBonus, towerStats, SELL_RATIO, ENEMIES
} from './data.js';
import { buildMap } from './mapgen.js';

const $ = (sel) => document.querySelector(sel);
const fmtTime = (s) => {
  const m = Math.floor(s / 60), sec = Math.floor(s % 60);
  return `${m}:${String(sec).padStart(2, '0')}`;
};

export class UI {
  constructor(handlers) {
    this.h = handlers;
    this.selectedMapId = 'moss';
    this.aiOn = true;
    this.speed = 1;
    this.quality = 'standard';
    this.paused = false;
    this.lastToast = '';
    this.lastToastAt = 0;
    this.mapPreviews = new Map();
    this.dockCards = new Map();
    this.buildDock();
    this.buildMapCards();
    this.bind();
    this.lastPanelHtml = '';
  }

  // ---------- 图标 / 预览 ----------
  drawTowerIcon(canvas, type) {
    const g = canvas.getContext('2d');
    const w = canvas.width, h = canvas.height;
    g.clearRect(0, 0, w, h);
    g.imageSmoothingEnabled = false;
    const px = w / 18;
    const rect = (x, y, ww, hh, c) => { g.fillStyle = c; g.fillRect(Math.round(x * px), Math.round(y * px), Math.ceil(ww * px), Math.ceil(hh * px)); };
    // 基座
    rect(3, 14, 12, 2, '#3c3328');
    rect(4, 12, 10, 2, '#5a4d3b');
    rect(5, 10, 8, 2, '#2d251d');
    if (type === 'bolt') {
      rect(8, 5, 2, 6, '#8a5c34');
      rect(4, 5, 10, 1, '#b98a62');
      rect(3, 3, 1, 4, '#cfc3a8');
      rect(14, 3, 1, 4, '#cfc3a8');
      rect(7, 2, 4, 1, '#ffd9a0');
    } else if (type === 'ember') {
      rect(6, 7, 6, 5, '#5b4434');
      rect(7, 5, 4, 2, '#ff8a3c');
      rect(8, 3, 2, 2, '#ffd9a0');
      rect(5, 9, 1, 3, '#8b929c');
      rect(12, 9, 1, 3, '#8b929c');
    } else if (type === 'frost') {
      rect(8, 5, 2, 7, '#3d5470');
      rect(7, 3, 1, 1, '#9fe0ff');
      rect(10, 2, 1, 2, '#9fe0ff');
      rect(8, 1, 2, 2, '#e6f7ff');
      rect(5, 8, 1, 2, '#9fe0ff');
    } else {
      rect(7, 7, 2, 6, '#6b4a32');
      rect(4, 6, 2, 1, '#6b4a32');
      rect(4, 7, 3, 3, '#f0c16b');
      rect(5, 8, 1, 1, '#fff3c8');
      rect(11, 12, 3, 1, '#f0c16b');
      rect(12, 11, 1, 1, '#ffcf85');
    }
  }

  drawMapPreview(canvas, def) {
    if (this.mapPreviews.has(def.id)) {
      canvas.getContext('2d').drawImage(this.mapPreviews.get(def.id), 0, 0);
      return;
    }
    const map = buildMap(def);
    const pal = def.palette;
    const w = canvas.width, h = canvas.height;
    const g = canvas.getContext('2d');
    g.imageSmoothingEnabled = false;
    g.fillStyle = '#' + pal.bg.toString(16).padStart(6, '0');
    g.fillRect(0, 0, w, h);
    const size = Math.min(w, h) * 0.84;
    const ox = (w - size) / 2, oy = (h - size) / 2;
    const cellPx = size / 24;
    const hex = (n) => '#' + n.toString(16).padStart(6, '0');
    for (const c of map.cells) {
      if (!c.island) continue;
      let col = c.path ? pal.pathA : (c.ridge || c.edge ? pal.rockB : (c.shade > 0.5 ? pal.topA : pal.topB));
      if (c.path && (c.col + c.row) % 2 === 0) col = pal.pathB;
      g.fillStyle = hex(col);
      g.fillRect(Math.round(ox + c.col * cellPx), Math.round(oy + c.row * cellPx), Math.ceil(cellPx), Math.ceil(cellPx));
    }
    // 路径中心线
    g.strokeStyle = hex(pal.accent);
    g.globalAlpha = 0.6;
    g.lineWidth = Math.max(1, cellPx * 0.22);
    g.beginPath();
    map.pathWorld.forEach((p, i) => {
      const x = ox + (p.x + 11.5) * cellPx, y = oy + (p.z + 11.5) * cellPx;
      if (i === 0) g.moveTo(x, y); else g.lineTo(x, y);
    });
    g.stroke();
    g.globalAlpha = 1;
    // 灯塔
    g.fillStyle = hex(pal.glow);
    g.fillRect(ox + (map.goal.x + 11.5) * cellPx - 2, oy + (map.goal.z + 11.5) * cellPx - 2, 4, 4);
    // 边框
    g.strokeStyle = 'rgba(240,193,107,0.22)';
    g.strokeRect(0.5, 0.5, w - 1, h - 1);
    const cache = document.createElement('canvas');
    cache.width = w; cache.height = h;
    cache.getContext('2d').drawImage(canvas, 0, 0);
    this.mapPreviews.set(def.id, cache);
  }

  // ---------- 构建 DOM ----------
  buildDock() {
    const dock = $('#dock');
    dock.innerHTML = '';
    TOWER_ORDER.forEach((type, i) => {
      const def = TOWERS[type];
      const card = document.createElement('div');
      card.className = 'card';
      card.dataset.type = type;
      card.title = def.desc;
      card.innerHTML = `
        <canvas width="72" height="72"></canvas>
        <div class="name">${def.name}</div>
        <div class="meta"><span class="cost">◆ ${def.cost}</span><span class="key">${i + 1}</span></div>
        <div class="roleline">${def.role}</div>`;
      card.addEventListener('click', () => this.h.onBuildSelect(type));
      dock.appendChild(card);
      this.dockCards.set(type, card);
      this.drawTowerIcon(card.querySelector('canvas'), type);
    });
  }

  buildMapCards() {
    const wrap = $('#map-cards');
    wrap.innerHTML = '';
    for (const def of MAPS) {
      const card = document.createElement('div');
      card.className = 'mapcard' + (def.id === this.selectedMapId ? ' active' : '');
      card.dataset.map = def.id;
      card.innerHTML = `
        <canvas width="320" height="180"></canvas>
        <div class="mname"><span>${def.name}</span><span>${def.subtitle}</span></div>
        <div class="mdesc">${def.id === 'moss' ? '折返长道 · 适合起手经济' : def.id === 'frost' ? '多重发卡弯 · 减速收益高' : '螺旋长路 · 塔位紧俏'}</div>`;
      card.addEventListener('click', () => {
        this.selectedMapId = def.id;
        for (const el of wrap.children) el.classList.toggle('active', el.dataset.map === this.selectedMapId);
        this.drawMapPreview(card.querySelector('canvas'), def);
        this.h.onSelectMap(def.id);
      });
      wrap.appendChild(card);
      this.drawMapPreview(card.querySelector('canvas'), def);
    }
  }

  bind() {
    $('#start-btn').addEventListener('click', () => this.h.onStart(this.selectedMapId, this.aiOn));
    $('#watch-btn').addEventListener('click', () => this.h.onStart(this.selectedMapId, true, true));
    $('#ai-switch').addEventListener('click', () => {
      this.aiOn = !this.aiOn;
      $('#ai-switch').classList.toggle('on', this.aiOn);
    });
    $('#ai-btn').addEventListener('click', () => this.h.onToggleAI());
    $('#early-btn').addEventListener('click', () => this.h.onCallEarly());
    for (const b of document.querySelectorAll('.spd')) {
      b.addEventListener('click', () => this.h.onSpeed(Number(b.dataset.speed)));
    }
    $('#pause-btn').addEventListener('click', () => this.h.onPause());
    $('#resume-btn').addEventListener('click', () => this.h.onPause());
    $('#pause-restart-btn').addEventListener('click', () => this.h.onRestart());
    $('#pause-menu-btn').addEventListener('click', () => this.h.onMenu());
    $('#menu-btn').addEventListener('click', () => this.h.onMenu());
    $('#view-btn').addEventListener('click', () => this.h.onView());
    $('#quality-btn').addEventListener('click', () => this.h.onQuality());
    $('#result-restart-btn').addEventListener('click', () => this.h.onRestart());
    $('#result-menu-btn').addEventListener('click', () => this.h.onMenu());
    $('#panel').addEventListener('click', (e) => {
      const btn = e.target.closest('button[data-action]');
      if (!btn) return;
      if (btn.dataset.action === 'upgrade') this.h.onUpgrade();
      else if (btn.dataset.action === 'sell') this.h.onSell();
    });
  }

  // ---------- 状态切换 ----------
  showMenu(show, mapId) {
    $('#stage').classList.toggle('menu-open', show);
    $('#menu').classList.toggle('hidden', !show);
    if (mapId) {
      this.selectedMapId = mapId;
      for (const el of $('#map-cards').children) el.classList.toggle('active', el.dataset.map === mapId);
    }
    if (show) {
      $('#pause').classList.add('hidden');
      $('#result').classList.add('hidden');
    }
  }

  showPause(show) {
    this.paused = show;
    $('#pause').classList.toggle('hidden', !show);
  }

  showResult(win, state) {
    const el = $('#result');
    el.classList.toggle('hidden', false);
    el.classList.toggle('result-lose', !win);
    $('#result-title').textContent = win ? '守望成功' : '沙盘失守';
    $('#result-sub').textContent = win ? '十波清空，灯塔仍在燃烧' : `第 ${state.wave} 波突破防线`;
    const rows = [
      ['抵达波次', `${state.wave} / ${state.waveCount}`],
      ['击杀', state.kills],
      ['漏怪', state.leaked],
      ['剩余生命', state.lives],
      ['建成塔', state.towersBuilt],
      ['获得金币', state.goldEarned],
      ['战斗时长', fmtTime(state.time)],
      ['AI 决策', state.aiDecisions ?? '—']
    ];
    $('#result-stats').innerHTML = rows.map(([k, v]) => `<div><span>${k}</span><b>${v}</b></div>`).join('');
  }

  hideResult() { $('#result').classList.add('hidden'); }

  toast(text, tone = '') {
    const now = performance.now();
    if (text === this.lastToast && now - this.lastToastAt < 900) return;
    this.lastToast = text;
    this.lastToastAt = now;
    const wrap = $('#toasts');
    const el = document.createElement('div');
    el.className = 'toast ' + tone;
    el.textContent = text;
    wrap.appendChild(el);
    while (wrap.children.length > 4) wrap.removeChild(wrap.firstChild);
    setTimeout(() => { if (el.parentNode) el.parentNode.removeChild(el); }, 2400);
  }

  setSpeed(n) {
    this.speed = n;
    for (const b of document.querySelectorAll('.spd')) b.classList.toggle('active', Number(b.dataset.speed) === n);
  }

  setQuality(q) {
    this.quality = q;
    const label = q === 'low' ? '流畅' : q === 'high' ? '清晰' : '标准';
    $('#quality-btn').textContent = label;
  }

  setPaused(p) {
    this.paused = p;
    $('#pause-btn').textContent = p ? '继续' : '暂停';
  }

  setAI(on) {
    this.aiOn = on;
    $('#ai-btn').textContent = on ? '◆ 指挥官 · 托管' : '◇ 手动指挥';
    $('#ai-btn').classList.toggle('on', on);
    $('#ai-switch').classList.toggle('on', on);
  }

  setFps(fps) {
    $('#fps').textContent = fps ? `${Math.round(fps)} FPS` : '-- FPS';
  }

  clearToasts() {
    const wrap = $('#toasts');
    if (wrap) wrap.innerHTML = '';
    this.lastToast = '';
  }

  // ---------- 每帧/每 100ms 同步 ----------
  sync(sim, view, extra = {}) {
    const st = sim.state();
    $('#gold').textContent = Math.floor(sim.gold);
    $('#lives').textContent = sim.lives;
    const next = sim.nextWave();
    if (sim.phase === 'won') {
      $('#wave-num').textContent = '守望成功';
      $('#wave-sub').textContent = '十波已清空';
    } else if (sim.phase === 'lost') {
      $('#wave-num').textContent = '沙盘失守';
      $('#wave-sub').textContent = `第 ${sim.wave} 波`;
    } else if (sim.phase === 'prep') {
      $('#wave-num').textContent = `第 ${next} 波`;
      $('#wave-sub').textContent = `准备 ${Math.ceil(sim.prepTimer)}s`;
    } else {
      $('#wave-num').textContent = `第 ${sim.wave} 波`;
      $('#wave-sub').textContent = `场上 ${sim.enemies.length}`;
    }
    const early = $('#early-btn');
    const canEarly = sim.canCallEarly();
    early.disabled = !canEarly;
    $('#early-bonus').textContent = `+${earlyCallBonus(next)}`;
    early.style.opacity = canEarly ? '1' : '0.35';

    for (const type of TOWER_ORDER) {
      const card = this.dockCards.get(type);
      card.classList.toggle('selected', view.buildType === type);
      card.classList.toggle('off', sim.gold < TOWERS[type].cost);
    }

    if (!extra.menuMode) {
      this.setAI(sim.aiEnabled);
      this.setPaused(extra.paused ?? this.paused);
      this.setSpeed(extra.speed ?? this.speed);
    }
    this.setQuality(extra.quality ?? this.quality);

    const boss = sim.enemies.find(e => e.type === 'boss');
    if (boss) {
      $('#bossbar').classList.remove('hidden');
      $('#boss-fill').style.width = `${Math.max(0, boss.hp / boss.maxHp) * 100}%`;
      $('#boss-tag').textContent = `${ENEMIES.boss.name} · ${boss.hp} / ${boss.maxHp}`;
    } else {
      $('#bossbar').classList.add('hidden');
    }

    this.syncPanel(sim, view, st);
  }

  syncPanel(sim, view, st) {
    const tower = sim.towerById(sim.selectedTowerId);
    let html = '';
    if (tower) {
      const def = TOWERS[tower.type];
      const s = towerStats(tower.type, tower.level);
      const up = tower.level < 3 ? def.upgrade[tower.level - 1] : null;
      const refund = Math.floor(tower.totalInvested * SELL_RATIO);
      html += `<h3>${def.name} · L${tower.level}</h3>`;
      if (tower.type === 'mint') {
        html += `<div class="row"><span>每波产金</span><b>+${s.income}</b></div>`;
      } else {
        html += `<div class="row"><span>伤害</span><b>${s.damage}</b></div>`;
        html += `<div class="row"><span>射速</span><b>${s.rate.toFixed(2)}/s</b></div>`;
        html += `<div class="row"><span>射程</span><b>${s.range.toFixed(1)} 格</b></div>`;
        if (s.splash) html += `<div class="row"><span>溅射</span><b>${s.splash.toFixed(1)} 格</b></div>`;
        if (s.slow) html += `<div class="row"><span>减速</span><b>${Math.round(s.slow * 100)}% · ${s.slowTime.toFixed(1)}s</b></div>`;
        html += `<div class="row"><span>击杀</span><b>${tower.killed}</b></div>`;
      }
      html += `<div class="btns">
        <button data-action="upgrade" ${up === null || sim.gold < up ? 'disabled' : ''}>${up === null ? '已满级' : `升级 ◆${up}`}</button>
        <button data-action="sell" class="danger">出售 +${refund}</button>
      </div>`;
    } else {
      html += `<h3>${sim.aiEnabled ? '指挥官在岗' : '手动指挥'}</h3>`;
      html += `<div class="tip">${sim.aiEnabled
        ? 'AI 与玩家共用金币与建筑接口，不作弊。点击任意塔或在下方选塔建造，即可接管。'
        : '选择下方塔卡（1–4），点击地面建造；点击已有塔查看升级与出售。'}</div>`;
      if (sim.logs.length) {
        html += `<div class="ailog"><div class="lab">最近决策</div>`;
        for (const l of sim.logs.slice(0, 3)) {
          html += `<div class="line"><span class="kind k${l.kind}">${l.kind}</span><span>${l.text}</span></div>`;
        }
        html += `</div>`;
      } else {
        html += `<div class="ailog"><div class="lab">最近决策</div><div class="line"><span class="kind">·</span><span>${sim.aiEnabled ? '等待第一笔金币…' : '指挥官已离席'}</span></div></div>`;
      }
    }
    if (html !== this.lastPanelHtml) {
      $('#panel').innerHTML = html;
      this.lastPanelHtml = html;
    }
  }
}
