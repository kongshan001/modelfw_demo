// 微光沙盘 · 入口：循环 / 输入 / 状态 / QA 钩子
import { GameSim, runAutotest } from './sim.js';
import { WorldView } from './scene.js';
import { UI } from './ui.js';
import { TOWERS, cellToWorld } from './data.js';

const STEP = 1 / 60;
const stage = document.querySelector('#stage');
const canvas = document.querySelector('#gl');

const view = new WorldView(canvas);
let sim = new GameSim('moss', { ai: false });
let menuMode = true;
let started = false;
let paused = false;
let frozen = false;
let speed = 1;
let menuAuto = true;
let fps = 0;
let resultOpen = false;

const ui = new UI({
  onStart: (mapId, ai, watch) => startGame(mapId, ai, watch),
  onWatch: (mapId) => startGame(mapId, true, true),
  onSelectMap: (mapId) => setupMenuMap(mapId),
  onToggleAI: () => toggleAI(),
  onCallEarly: () => { if (!menuMode && !paused) sim.callEarly(); },
  onSpeed: (n) => setSpeed(n),
  onPause: () => setPaused(!paused),
  onRestart: () => restartGame(),
  onMenu: () => showMenu(),
  onView: () => { view.togglePitch(); ui.toast(view.cam.pitch > 1.15 ? '俯视视角' : '斜俯视视角'); },
  onQuality: () => cycleQuality(),
  onBuildSelect: (type) => selectBuild(type),
  onUpgrade: () => { const t = sim.towerById(sim.selectedTowerId); if (t) sim.tryUpgrade(t.id); },
  onSell: () => { const t = sim.towerById(sim.selectedTowerId); if (t) sim.trySell(t.id); }
});

// ---------- 舞台自适应（1280×720 逻辑；整数倍时像素最清晰） ----------
function fitStage() {
  const s = Math.min(window.innerWidth / 1280, window.innerHeight / 720);
  const x = (window.innerWidth - 1280 * s) / 2;
  const y = (window.innerHeight - 720 * s) / 2;
  stage.style.transform = `translate(${x}px, ${y}px) scale(${s})`;
}
window.addEventListener('resize', fitStage);
fitStage();

// ---------- 菜单 / 开局 ----------
function bestCells(sim) {
  const list = sim.map.buildable.filter(c => {
    const w = cellToWorld(c.col, c.row);
    return c.dist > 1.4 && c.dist < 3.4 && Math.hypot(w.x, w.z) < 8;
  });
  const out = [];
  for (const c of list) {
    if (out.every(o => Math.hypot(o.col - c.col, o.row - c.row) > 4)) out.push(c);
    if (out.length >= 3) break;
  }
  return out.length ? out : sim.map.buildable.slice(0, 3);
}

function setupMenuMap(mapId) {
  menuMode = true;
  started = false;
  paused = false;
  frozen = false;
  sim = new GameSim(mapId, { ai: false });
  sim.gold = 400;
  const spots = bestCells(sim);
  const types = ['bolt', 'frost', 'mint'];
  spots.forEach((c, i) => sim.tryBuild(c.col, c.row, types[i] || 'bolt', true));
  sim.drainEvents();
  sim.gold = 150;
  view.menuMode = true;
  view.rebuild(sim);
  view.resetCamera();
  menuAuto = true;
  ui.selectedMapId = mapId;
  view.buildType = null;
  if (view.ghost) view.ghost.visible = false;
  sim.selectedTowerId = null;
  stage.classList.add('menu-open');
  ui.sync(sim, view, { paused: false, speed, quality: view.quality, menuMode: true });
  ui.setFps(0);
}

function showMenu() {
  resultOpen = false;
  ui.showMenu(true, sim.mapId);
  ui.hideResult();
  ui.showPause(false);
  ui.setPaused(false);
  setupMenuMap(ui.selectedMapId || sim.mapId);
}

function startGame(mapId, ai, watch = false) {
  sim = new GameSim(mapId, { ai: !!ai });
  menuMode = false;
  started = true;
  paused = false;
  frozen = false;
  speed = watch ? 2 : 1;
  view.menuMode = false;
  view.rebuild(sim);
  view.resetCamera();
  view.buildType = null;
  if (view.ghost) view.ghost.visible = false;
  resultOpen = false;
  ui.hideResult();
  ui.showMenu(false);
  ui.showPause(false);
  ui.setPaused(false);
  ui.setSpeed(speed);
  ui.setAI(sim.aiEnabled);
  ui.toast(ai ? 'AI 指挥官接管 · 可随时点击右上角接手' : '手动指挥 · 先选塔卡再点地面', 'good');
}

function restartGame() {
  startGame(sim.mapId || ui.selectedMapId, sim.aiEnabled, speed > 1);
}

function toggleAI() {
  if (menuMode) {
    ui.aiOn = !ui.aiOn;
    ui.setAI(ui.aiOn);
    return;
  }
  sim.aiEnabled = !sim.aiEnabled;
  ui.setAI(sim.aiEnabled);
  ui.toast(sim.aiEnabled ? '指挥官接管' : '手动指挥', 'good');
}

function setSpeed(n) {
  speed = n;
  ui.setSpeed(n);
}

function setPaused(p) {
  if (!started) return;
  paused = p;
  ui.setPaused(p);
  ui.showPause(p);
}

function cycleQuality() {
  const order = ['low', 'standard', 'high'];
  const idx = order.indexOf(view.quality);
  const next = order[(idx + 1) % order.length];
  if (view.setQuality(next)) {
    ui.setQuality(next);
    ui.toast(`画质：${next === 'low' ? '流畅 480×270' : next === 'high' ? '清晰 960×540' : '标准 640×360'}`);
  }
}

function selectBuild(type) {
  if (menuMode || paused) { ui.toast('先回到战场'); return; }
  if (view.buildType === type) {
    view.clearBuildType(sim);
    ui.toast('取消建造');
    return;
  }
  view.setBuildType(type, sim);
  ui.toast(`${TOWERS[type].name} · ◆${TOWERS[type].cost} · 点击地面放置`);
}

// ---------- 输入 ----------
const pointers = new Map();
let drag = null;
let pinch = null;

canvas.addEventListener('contextmenu', (e) => e.preventDefault());

canvas.addEventListener('pointerdown', (e) => {
  if (menuMode || paused) return;
  pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
  if (pointers.size === 1) {
    drag = { x: e.clientX, y: e.clientY, button: e.button, moved: 0, orbit: e.button === 2 || e.button === 1 };
    canvas.setPointerCapture(e.pointerId);
  } else if (pointers.size === 2) {
    const [a, b] = [...pointers.values()];
    pinch = { dist: Math.hypot(a.x - b.x, a.y - b.y), zoom: view.cam.zoom };
    drag = null;
  }
});

canvas.addEventListener('pointermove', (e) => {
  if (pointers.has(e.pointerId)) pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
  if (pinch && pointers.size === 2) {
    const [a, b] = [...pointers.values()];
    const d = Math.hypot(a.x - b.x, a.y - b.y);
    if (d > 10) {
      view.cam.zoom = Math.min(17, Math.max(4.2, pinch.zoom * (pinch.dist / d)));
      view.updateCamera();
    }
    return;
  }
  if (drag && drag.orbit) {
    view.orbit(e.clientX - drag.x, e.clientY - drag.y);
    drag.x = e.clientX; drag.y = e.clientY;
    return;
  }
  if (drag) {
    drag.moved = Math.max(drag.moved, Math.hypot(e.clientX - drag.x, e.clientY - drag.y));
  }
  if (!menuMode && started) {
    const hit = view.pick(e.clientX, e.clientY, sim);
    view.hoverCell = hit ? { col: hit.col, row: hit.row } : null;
    view.updateHover(sim);
  }
});

canvas.addEventListener('pointerup', (e) => {
  pointers.delete(e.pointerId);
  if (pinch) { if (pointers.size < 2) pinch = null; return; }
  if (!drag) return;
  const wasOrbit = drag.orbit;
  const moved = drag.moved;
  drag = null;
  if (wasOrbit || moved > 6 || menuMode || paused) return;
  const hit = view.pick(e.clientX, e.clientY, sim);
  if (!hit || !hit.inside) {
    view.clearBuildType(sim);
    sim.selectedTowerId = null;
    return;
  }
  const tower = sim.towerByCell(hit.col, hit.row);
  if (tower) {
    sim.selectedTowerId = tower.id;
    view.buildType = null;
    if (view.ghost) view.ghost.visible = false;
    view.updateHover(sim);
    ui.toast(`${TOWERS[tower.type].name} · L${tower.level}`);
    return;
  }
  if (view.buildType) {
    const res = sim.tryBuild(hit.col, hit.row, view.buildType);
    if (res.ok) {
      view.updateHover(sim);
      ui.toast(`${TOWERS[view.buildType].name} 建成`, 'good');
    }
    return;
  }
  sim.selectedTowerId = null;
  view.updateHover(sim);
});

canvas.addEventListener('pointercancel', (e) => { pointers.delete(e.pointerId); drag = null; pinch = null; });

canvas.addEventListener('wheel', (e) => {
  if (menuMode) return;
  e.preventDefault();
  view.zoom(e.deltaY);
  const hit = view.pick(e.clientX, e.clientY, sim);
  view.hoverCell = hit ? { col: hit.col, row: hit.row } : null;
  view.updateHover(sim);
}, { passive: false });

window.addEventListener('keydown', (e) => {
  if (resultOpen) {
    if (e.key === 'r' || e.key === 'R') { restartGame(); return; }
    if (e.key === 'm' || e.key === 'M') { showMenu(); return; }
    if (e.key === 'Enter') { restartGame(); return; }
    return;
  }
  if (menuMode) {
    if (e.key === 'Enter') startGame(ui.selectedMapId, ui.aiOn);
    return;
  }
  if (e.key === 'Escape') {
    if (paused) { setPaused(false); return; }
    view.clearBuildType(sim);
    sim.selectedTowerId = null;
    view.updateHover(sim);
    return;
  }
  if (e.key === ' ') { e.preventDefault(); setPaused(!paused); return; }
  if (e.key === 'Tab' || e.key === 'f' || e.key === 'F') {
    e.preventDefault();
    setSpeed(speed === 1 ? 2 : speed === 2 ? 3 : 1);
    return;
  }
  if (e.key === 'a' || e.key === 'A') { toggleAI(); return; }
  if (e.key === 'v' || e.key === 'V') { view.togglePitch(); return; }
  if (e.key === 'r' || e.key === 'R') { restartGame(); return; }
  if (e.key === 'm' || e.key === 'M') { showMenu(); return; }
  if (e.key === 'u' || e.key === 'U') {
    const t = sim.towerById(sim.selectedTowerId);
    if (t) sim.tryUpgrade(t.id);
    return;
  }
  if (e.key === 'x' || e.key === 'X') {
    const t = sim.towerById(sim.selectedTowerId);
    if (t) sim.trySell(t.id);
    return;
  }
  const num = '1234'.indexOf(e.key);
  if (num >= 0) {
    selectBuild(['bolt', 'ember', 'frost', 'mint'][num]);
    return;
  }
  if (e.key === 'q' || e.key === 'Q') view.orbit(40, 0);
  if (e.key === 'e' || e.key === 'E') view.orbit(-40, 0);
  if (e.key === 'ArrowUp') view.pan(0, 8);
  if (e.key === 'ArrowDown') view.pan(0, -8);
  if (e.key === 'ArrowLeft') view.pan(-8, 0);
  if (e.key === 'ArrowRight') view.pan(8, 0);
});

// ---------- 事件消费 ----------
function handleSimEvents(events) {
  view.handleEvents(events);
  for (const ev of events) {
    if (ev.type === 'toast') ui.toast(ev.text, ev.tone);
    else if (ev.type === 'waveStart') ui.toast(`第 ${ev.wave} 波来袭 · ${sim.spawnQueue.length} 只`, 'warn');
    else if (ev.type === 'waveClear') {
      const income = ev.income ? ` + 灯税 ${ev.income}` : '';
      ui.toast(`第 ${ev.wave} 波清空 · +${ev.bonus}${income}`, 'good');
    } else if (ev.type === 'win') {
      paused = true;
      resultOpen = true;
      ui.showResult(true, { ...sim.state(), aiDecisions: sim.aiDecisions });
      ui.setFps(fps);
    } else if (ev.type === 'lose') {
      paused = true;
      resultOpen = true;
      ui.showResult(false, { ...sim.state(), aiDecisions: sim.aiDecisions });
    }
  }
}

// ---------- 主循环 ----------
let last = performance.now();
let acc = 0;
let hudAcc = 0;
let fpsAcc = 0;
let frames = 0;
let firstFrame = true;

function frame(now) {
  requestAnimationFrame(frame);
  const dt = Math.min(0.1, (now - last) / 1000);
  last = now;

  if (menuMode) {
    if (menuAuto) {
      view.cam.yaw = Math.PI * 0.25 + Math.sin(now * 0.00012) * 0.16;
      view.updateCamera();
    }
    view.sync(sim, dt);
  } else {
    if (started && !paused && !frozen) {
      acc += dt * speed;
      let n = 0;
      while (acc >= STEP && n < 10) {
        sim.update(STEP);
        acc -= STEP;
        n++;
      }
      if (n === 10) acc = 0;
      const events = sim.drainEvents();
      if (events.length) handleSimEvents(events);
    }
    view.sync(sim, dt);
  }
  view.render();

  hudAcc += dt;
  if (hudAcc >= 0.1) {
    hudAcc = 0;
    ui.sync(sim, view, { paused, speed, quality: view.quality, menuMode });
  }
  frames++;
  fpsAcc += dt;
  if (fpsAcc >= 0.5) {
    fps = frames / fpsAcc;
    frames = 0;
    fpsAcc = 0;
    ui.setFps(menuMode ? 0 : fps);
  }
}

// ---------- QA / 自动化钩子 ----------
function snapshot() {
  return {
    ...sim.state(),
    aiDecisions: sim.aiDecisions,
    speed, paused, frozen, menuMode, started,
    quality: view.quality,
    render: view.info(),
    fps: Number(fps.toFixed(1)),
    towersList: sim.towers.map(t => ({ id: t.id, type: t.type, level: t.level, col: t.col, row: t.row })),
    buildable: sim.map.buildable.length,
    pathLength: Number(sim.map.pathLength.toFixed(1))
  };
}

function findBuildCell() {
  let best = null;
  for (const c of sim.map.buildable) {
    if (sim.towerByCell(c.col, c.row)) continue;
    if (c.dist < 1.4 || c.dist > 3.4) continue;
    const s = view.screenOfCell(c.col, c.row);
    if (s.x < 240 || s.x > 900 || s.y < 210 || s.y > 520) continue;
    const score = Math.hypot(s.x - 640, s.y - 360);
    if (!best || score < best.score) best = { col: c.col, row: c.row, x: s.x, y: s.y, score };
  }
  if (best) return { col: best.col, row: best.row, x: best.x, y: best.y };
  const c = sim.map.buildable.find(c => !sim.towerByCell(c.col, c.row));
  if (!c) return null;
  const s = view.screenOfCell(c.col, c.row);
  return { col: c.col, row: c.row, x: s.x, y: s.y };
}

function bench(frames = 240) {
  const gl = view.renderer.getContext();
  for (let i = 0; i < 20; i++) view.render();
  gl.finish();
  const times = [];
  for (let i = 0; i < frames; i++) {
    const t0 = performance.now();
    view.render();
    gl.finish();
    times.push(performance.now() - t0);
  }
  const sorted = [...times].sort((a, b) => a - b);
  const avg = times.reduce((a, b) => a + b, 0) / times.length;
  const p95 = sorted[Math.floor(sorted.length * 0.95)];
  const p99 = sorted[Math.floor(sorted.length * 0.99)];
  return {
    quality: view.quality,
    rt: `${view.renderW}×${view.renderH}`,
    frames,
    avgMs: Number(avg.toFixed(2)),
    p95Ms: Number(p95.toFixed(2)),
    p99Ms: Number(p99.toFixed(2)),
    maxMs: Number(sorted[sorted.length - 1].toFixed(2)),
    fpsAvg: Number((1000 / avg).toFixed(1)),
    calls: view.lastSceneCalls,
    triangles: view.lastSceneTris
  };
}

function benchSubmit(frames = 180) {
  for (let i = 0; i < 20; i++) view.render();
  const times = [];
  for (let i = 0; i < frames; i++) {
    const t0 = performance.now();
    view.render();
    times.push(performance.now() - t0);
  }
  const gl = view.renderer.getContext();
  const tf = performance.now();
  gl.finish();
  const flushMs = performance.now() - tf;
  const sorted = [...times].sort((a, b) => a - b);
  const avg = times.reduce((a, b) => a + b, 0) / times.length;
  return {
    quality: view.quality, rt: `${view.renderW}×${view.renderH}`, frames,
    avgMs: Number(avg.toFixed(2)),
    p95Ms: Number(sorted[Math.floor(sorted.length * 0.95)].toFixed(2)),
    p99Ms: Number(sorted[Math.floor(sorted.length * 0.99)].toFixed(2)),
    maxMs: Number(sorted[sorted.length - 1].toFixed(2)),
    submitFps: Number((1000 / avg).toFixed(1)),
    flushMs: Number(flushMs.toFixed(2)),
    calls: view.lastSceneCalls, triangles: view.lastSceneTris
  };
}

function measureFps(ms = 3000) {
  return new Promise((resolve) => {
    const deltas = [];
    let frames = 0;
    let last = performance.now();
    const t0 = last;
    function tick(t) {
      frames++;
      deltas.push(t - last);
      last = t;
      if (t - t0 >= ms) {
        const sorted = [...deltas].sort((a, b) => a - b);
        const avg = deltas.reduce((a, b) => a + b, 0) / deltas.length;
        resolve({
          fps: Number((frames / ((t - t0) / 1000)).toFixed(1)),
          frames,
          avgFrameMs: Number(avg.toFixed(2)),
          p95FrameMs: Number(sorted[Math.floor(sorted.length * 0.95)].toFixed(2)),
          p99FrameMs: Number(sorted[Math.floor(sorted.length * 0.99)].toFixed(2)),
          wallMs: Number((t - t0).toFixed(0))
        });
      } else {
        requestAnimationFrame(tick);
      }
    }
    requestAnimationFrame(tick);
  });
}

function autoplayToVictory(mapId) {
  const test = new GameSim(mapId, { ai: true });
  let guard = 0;
  while (test.phase !== 'won' && test.phase !== 'lost' && guard < 120000) {
    test.update(STEP);
    test.drainEvents();
    guard++;
  }
  sim = test;
  sim.drainEvents();
  menuMode = false;
  started = true;
  paused = true;
  frozen = true;
  resultOpen = true;
  view.menuMode = false;
  view.rebuild(sim);
  view.resetCamera();
  view.sync(sim, 0.016);
  ui.showMenu(false);
  ui.clearToasts();
  ui.sync(sim, view, { paused, speed, quality: view.quality });
  ui.showResult(sim.phase === 'won', { ...sim.state(), aiDecisions: sim.aiDecisions });
  return snapshot();
}

function stageForCapture(kind, mapId = 'moss') {
  if (kind === 'victory') return autoplayToVictory(mapId);
  if (kind === 'build') {
    sim = new GameSim(mapId, { ai: false });
    menuMode = false; started = true; paused = false; frozen = true;
    view.menuMode = false;
    view.rebuild(sim);
    view.resetCamera();
    const cells = bestCells(sim);
    cells.slice(0, 2).forEach((c, i) => sim.tryBuild(c.col, c.row, i === 0 ? 'bolt' : 'frost', true));
    const target = sim.map.buildable.find(c => !sim.towerByCell(c.col, c.row) && c.dist > 1.4 && c.dist < 3);
    if (target) {
      view.setBuildType('ember', sim);
      view.hoverCell = { col: target.col, row: target.row };
      view.updateHover(sim);
    }
    sim.drainEvents();
    view.sync(sim, 0.2);
    ui.showMenu(false);
    ui.hideResult();
    ui.clearToasts();
    ui.sync(sim, view, { paused, speed, quality: view.quality });
    return snapshot();
  }
  sim = new GameSim(mapId, { ai: true });
  menuMode = false; started = true; paused = false; frozen = false;
  view.menuMode = false;
  view.rebuild(sim);
  view.resetCamera();
  const targetKind = kind;
  let guard = 0;
  while (guard < 240000 && sim.phase !== 'won' && sim.phase !== 'lost') {
    sim.update(STEP);
    sim.drainEvents();
    guard++;
    if (targetKind === 'combat') {
      if (sim.wave >= 4 && sim.phase === 'wave' && sim.enemies.length >= 12) break;
    } else if (targetKind === 'boss') {
      const boss = sim.enemies.find(e => e.type === 'boss');
      if (boss && (boss.dist > sim.map.pathLength * 0.25 || boss.hp < boss.maxHp * 0.6)) break;
    } else if (targetKind === 'ai') {
      if (sim.wave >= 5 && sim.towers.length >= 6) break;
    }
  }
  frozen = true;
  view.sync(sim, 0.016);
  ui.showMenu(false);
  ui.hideResult();
  ui.clearToasts();
  ui.sync(sim, view, { paused, speed, quality: view.quality });
  if (targetKind === 'combat' || targetKind === 'boss' || targetKind === 'ai') {
    // 取景：战斗居中；Boss 特写
    let focus = sim.towers[0];
    if (sim.enemies.length) {
      let sx = 0, sz = 0;
      for (const e of sim.enemies) { sx += e.x; sz += e.z; }
      focus = { x: sx / sim.enemies.length, z: sz / sim.enemies.length };
    }
    if (targetKind === 'boss') {
      focus = sim.enemies.find(e => e.type === 'boss') || focus;
    }
    if (targetKind === 'combat') {
      view.cam.target.set(0, -0.4, 0);
      view.cam.zoom = 10.7;
    } else if (targetKind === 'boss') {
      view.cam.target.set(focus.x, -0.4, focus.z);
      view.cam.zoom = 8.0;
    } else {
      view.cam.target.set(focus.x, -0.4, focus.z);
      view.cam.zoom = 9.4;
    }
    view.updateCamera();
    document.querySelector('#fps').style.display = 'none';
  }
  view.render();
  return snapshot();
}

window.__game = {
  ready: false,
  version: 'glimmer-diorama-1.0',
  start(mapId, ai) { startGame(mapId, !!ai); },
  menu() { showMenu(); },
  restart() { restartGame(); },
  setPaused(p) { setPaused(!!p); },
  setSpeed(n) { setSpeed(n); },
  setQuality(q) { if (view.setQuality(q)) ui.setQuality(q); },
  setAI(b) { sim.aiEnabled = !!b; ui.setAI(sim.aiEnabled); },
  selectBuild(type) { selectBuild(type); },
  clearBuild() { view.clearBuildType(sim); },
  build(col, row, type) {
    const r = sim.tryBuild(col, row, type);
    handleSimEvents(sim.drainEvents());
    view.sync(sim, 0.016);
    ui.sync(sim, view, { paused, speed, quality: view.quality });
    return r;
  },
  upgrade() {
    const t = sim.towerById(sim.selectedTowerId);
    const r = t ? sim.tryUpgrade(t.id) : { ok: false };
    handleSimEvents(sim.drainEvents());
    return r;
  },
  sell() {
    const t = sim.towerById(sim.selectedTowerId);
    const r = t ? sim.trySell(t.id) : { ok: false };
    handleSimEvents(sim.drainEvents());
    return r;
  },
  selectTowerAt(col, row) {
    const t = sim.towerByCell(col, row);
    sim.selectedTowerId = t ? t.id : null;
    if (t) view.buildType = null;
    view.updateHover(sim);
    return t ? { id: t.id, type: t.type, level: t.level } : null;
  },
  callEarly() { const ok = sim.callEarly(); handleSimEvents(sim.drainEvents()); return ok; },
  fastForward(seconds) {
    let left = seconds;
    while (left > 0) {
      sim.update(STEP);
      left -= STEP;
      if (sim.phase === 'won' || sim.phase === 'lost') break;
    }
    handleSimEvents(sim.drainEvents());
    view.sync(sim, 0.016);
    ui.sync(sim, view, { paused, speed, quality: view.quality });
    return snapshot();
  },
  step(dt = STEP) {
    sim.update(dt);
    handleSimEvents(sim.drainEvents());
    view.sync(sim, dt);
    view.render();
    ui.sync(sim, view, { paused, speed, quality: view.quality });
    return snapshot();
  },
  freeze(b) { frozen = !!b; },
  findBuildCell,
  screenOfCell(col, row) { return view.screenOfCell(col, row); },
  screenOfTower(id) { const t = sim.towerById(id); return t ? view.screenOfTower(t) : null; },
  setHoverCell(col, row) {
    view.hoverCell = col == null ? null : { col, row };
    view.updateHover(sim);
  },
  setCamera(yaw, pitch, zoom, tx = null, tz = null) {
    if (yaw != null) view.cam.yaw = yaw;
    if (pitch != null) view.cam.pitch = pitch;
    if (zoom != null) view.cam.zoom = zoom;
    if (tx !== null) view.cam.target.x = tx;
    if (tz !== null) view.cam.target.z = tz;
    view.updateCamera();
  },
  togglePitch() { return view.togglePitch(); },
  resetCamera() { view.resetCamera(); },
  stageForCapture,
  autoplayToVictory,
  autotest(mapId, maxSeconds = 1500) { return runAutotest(mapId, { maxSeconds }); },
  benchmark: bench,
  benchSubmit,
  measureFps,
  state: snapshot,
  renderInfo() { return view.info(); },
  hideOverlays() { ui.showMenu(false); ui.hideResult(); ui.showPause(false); paused = false; resultOpen = false; ui.setPaused(false); stage.classList.remove('menu-open'); },
  hideFps() { document.querySelector('#fps').style.display = 'none'; },
  showFps() { document.querySelector('#fps').style.display = 'block'; },
  showResult(win) { ui.showResult(!!win, { ...sim.state(), aiDecisions: sim.aiDecisions }); },
  toast(text, tone) { ui.toast(text, tone); },
  clearToasts() { ui.clearToasts(); },
  captureReady() { view.render(); return true; },
  _view: view
};

// 开局停在菜单，先渲染沙盘背景
setupMenuMap('moss');
requestAnimationFrame((t) => {
  last = t;
  requestAnimationFrame(frame);
  view.render();
  window.__game.ready = true;
});
