// 像素呼吸实验室 · 主循环 / UI / 验收钩子
// 640×360 内部像素画布，CSS 2× 最近邻到 1280×720；固定 1/120 s 物理子步。

import {
  buildScenery,
  drawScenery,
  makeSprites,
  makeCanvas,
  pixelText,
  pixelTextWidth,
  r,
  countOp,
  resetOps,
  opStats,
} from './art.js';
import { CharacterRig, DEFAULT_PARAMS } from './character.js';

const INTERNAL_W = 640;
const INTERNAL_H = 360;
const FIXED_DT = 1 / 120;

const stage = document.getElementById('stage');
const canvas = document.getElementById('scene');
const ctx = canvas.getContext('2d');
ctx.imageSmoothingEnabled = false;

const scenery = buildScenery();
const sprites = makeSprites();
const rig = new CharacterRig(sprites, 246, 300);

// 对照模式的“静态角色”只随姿势/节数变化，缓存成一张图，避免每帧重画两条链。
const staticCache = makeCanvas(INTERNAL_W, INTERNAL_H);
let staticCacheKey = '';
function staticCharacter() {
  const key = `${rig.pose}|${rig.params.segments}`;
  if (key !== staticCacheKey) {
    staticCache.g.clearRect(0, 0, INTERNAL_W, INTERNAL_H);
    rig.draw(staticCache.g, 150, 300, { static: true });
    staticCacheKey = key;
  }
  return staticCache.c;
}

const ui = {
  fps: document.getElementById('fps'),
  ms: document.getElementById('frameMs'),
  ops: document.getElementById('ops'),
  state: document.getElementById('stateLine'),
  pause: document.getElementById('pauseBtn'),
  reset: document.getElementById('resetBtn'),
  compare: document.getElementById('compareBtn'),
  debug: document.getElementById('debugBtn'),
  dragHint: document.getElementById('dragHint'),
  shake: document.getElementById('shakeToggle'),
  poseButtons: [...document.querySelectorAll('[data-pose]')],
  params: {},
};

for (const el of document.querySelectorAll('[data-param]')) {
  ui.params[el.dataset.param] = el;
}

const SLIDER_FORMAT = {
  stiffness: (v) => v.toFixed(2),
  damping: (v) => v.toFixed(2),
  segments: (v) => String(Math.round(v)),
  amplitude: (v) => v.toFixed(2) + '×',
  frequency: (v) => v.toFixed(2) + ' Hz',
  tailDepth: (v) => v.toFixed(2),
  inertia: (v) => v.toFixed(2),
  zThreshold: (v) => v.toFixed(2),
};

let paused = false;
let compare = false;
let debug = false;
let lastT = performance.now();
let accumulator = 0;
let frames = 0;
let ready = false;
let lastFrameOps = 0;

const frameTimes = [];
const measureState = { active: false, buf: [], start: 0, duration: 0, resolve: null };

// ---- 布局缩放：内部 1280×720，等比适配窗口 ----
function fitStage() {
  const s = Math.min(window.innerWidth / 1280, window.innerHeight / 720);
  stage.style.transform = `translate(-50%, -50%) scale(${s})`;
}
window.addEventListener('resize', fitStage);
fitStage();

// ---- 参数/UI ----
function formatParam(name, value) {
  const fmt = SLIDER_FORMAT[name] || ((v) => String(v));
  return fmt(Number(value));
}

function applyParam(name, value, fromUI = false) {
  rig.setParam(name, value);
  const el = ui.params[name];
  if (el && !fromUI) el.value = String(value);
  const out = document.getElementById(name + 'V');
  if (out) out.textContent = formatParam(name, rig.params[name]);
}

function syncUI() {
  for (const [name, el] of Object.entries(ui.params)) {
    if (name === 'screenShake') {
      el.checked = !!rig.params[name];
      continue;
    }
    el.value = String(rig.params[name]);
    const out = document.getElementById(name + 'V');
    if (out) out.textContent = formatParam(name, rig.params[name]);
  }
  if (ui.shake) ui.shake.checked = !!rig.params.screenShake;
  updatePoseButtons();
  updateModeUI();
}

function updatePoseButtons() {
  for (const b of ui.poseButtons) {
    const pose = b.dataset.pose;
    const on = pose === 'attack' ? rig.attack.active : rig.pose === pose;
    b.classList.toggle('on', on);
    b.setAttribute('aria-pressed', on ? 'true' : 'false');
  }
}

function updateModeUI() {
  ui.pause.textContent = paused ? '播放' : '暂停';
  ui.pause.setAttribute('aria-pressed', paused ? 'true' : 'false');
  ui.compare.classList.toggle('on', compare);
  ui.debug.classList.toggle('on', debug);
  ui.compare.setAttribute('aria-pressed', compare ? 'true' : 'false');
  ui.debug.setAttribute('aria-pressed', debug ? 'true' : 'false');
  if (ui.dragHint) {
    ui.dragHint.textContent = compare ? '对照模式：拖拽已暂停' : '在画面里按住拖动，拉出弹簧目标';
  }
}

for (const [name, el] of Object.entries(ui.params)) {
  if (name === 'screenShake') continue;
  el.addEventListener('input', () => applyParam(name, Number(el.value), true));
}
if (ui.shake) {
  ui.shake.addEventListener('change', () => applyParam('screenShake', ui.shake.checked, true));
}

ui.pause.addEventListener('click', () => {
  paused = !paused;
  lastT = performance.now();
  accumulator = 0;
  updateModeUI();
});
ui.reset.addEventListener('click', () => resetAll());
ui.compare.addEventListener('click', () => setCompare(!compare));
ui.debug.addEventListener('click', () => {
  debug = !debug;
  updateModeUI();
});
for (const b of ui.poseButtons) {
  b.addEventListener('click', () => {
    rig.setPose(b.dataset.pose);
    updatePoseButtons();
  });
}

function setCompare(v) {
  compare = !!v;
  if (compare) rig.endDrag();
  updateModeUI();
  updatePoseButtons();
}

function resetAll() {
  rig.reset();
  paused = false;
  compare = false;
  debug = false;
  accumulator = 0;
  lastT = performance.now();
  syncUI();
  updateModeUI();
}

// ---- 指针拖拽 ----
function pointerPos(e) {
  const rect = canvas.getBoundingClientRect();
  return {
    x: ((e.clientX - rect.left) / rect.width) * INTERNAL_W,
    y: ((e.clientY - rect.top) / rect.height) * INTERNAL_H,
  };
}

canvas.addEventListener('pointerdown', (e) => {
  if (compare || paused) return;
  const p = pointerPos(e);
  rig.startDrag(clampX(p.x), clampY(p.y));
  canvas.setPointerCapture(e.pointerId);
  canvas.classList.add('dragging');
});
canvas.addEventListener('pointermove', (e) => {
  if (!rig.drag.active || compare || paused) return;
  const p = pointerPos(e);
  rig.setDragTarget(clampX(p.x), clampY(p.y));
});
const endPointer = () => {
  if (rig.drag.active) {
    rig.endDrag();
    canvas.classList.remove('dragging');
  }
};
canvas.addEventListener('pointerup', endPointer);
canvas.addEventListener('pointercancel', endPointer);
canvas.addEventListener('pointerleave', endPointer);
function clampX(x) {
  return Math.max(12, Math.min(compare ? 630 : 468, x));
}
function clampY(y) {
  return Math.max(40, Math.min(336, y));
}

// ---- 键盘 ----
window.addEventListener('keydown', (e) => {
  const tag = (e.target && e.target.tagName) || '';
  if (tag === 'INPUT' || tag === 'SELECT' || tag === 'TEXTAREA') return;
  if (e.code === 'Space') {
    e.preventDefault();
    paused = !paused;
    lastT = performance.now();
    accumulator = 0;
    updateModeUI();
  } else if (e.key === '1') {
    rig.setPose('idle');
    updatePoseButtons();
  } else if (e.key === '2') {
    rig.setPose('run');
    updatePoseButtons();
  } else if (e.key === '3') {
    rig.triggerAttack();
    updatePoseButtons();
  } else if (e.key.toLowerCase() === 'r') {
    resetAll();
  } else if (e.key.toLowerCase() === 'd') {
    debug = !debug;
    updateModeUI();
  } else if (e.key.toLowerCase() === 'c') {
    setCompare(!compare);
  }
});

// ---- 渲染 ----
function labelBox(text, cx, y, color) {
  const w = pixelTextWidth(text, 2) + 8;
  const x = Math.round(cx - w / 2);
  r(ctx, 'rgba(8,12,22,0.74)', x, y - 4, w, 16);
  r(ctx, color, x, y - 4, w, 1);
  r(ctx, color, x, y + 11, w, 1);
  pixelText(ctx, text, x + 4, y, 2, color);
}

function render(t) {
  resetOps();
  const shake = rig.getShake();
  ctx.save();
  ctx.translate(shake.x, shake.y);
  drawScenery(ctx, scenery, t);

  if (compare) {
    for (let y = 80; y < 332; y += 8) {
      r(ctx, 'rgba(121,242,192,0.28)', 250, y, 1, 3);
    }
    ctx.drawImage(staticCharacter(), 0, 0);
    countOp();
    rig.draw(ctx, 350, 300);
  } else {
    rig.draw(ctx, 246, 300);
    if (debug) rig.drawDebug(ctx);
  }
  ctx.restore();

  if (!compare && rig.drag.active) {
    const tx = Math.round(rig.drag.tx);
    const ty = Math.round(rig.drag.ty);
    const hx = Math.round(rig._hand.x);
    const hy = Math.round(rig._hand.y);
    r(ctx, 'rgba(121,242,192,0.22)', tx - 5, ty, 11, 1);
    r(ctx, 'rgba(121,242,192,0.22)', tx, ty - 5, 1, 11);
    r(ctx, 'rgba(121,242,192,0.9)', tx - 3, ty, 7, 1);
    r(ctx, 'rgba(121,242,192,0.9)', tx, ty - 3, 1, 7);
    for (let i = 1; i < 8; i++) {
      const t = i / 8;
      r(ctx, 'rgba(121,242,192,0.28)', hx + (tx - hx) * t, hy + (ty - hy) * t, 1, 1);
    }
  }

  if (compare) {
    labelBox('STILL', 150, 176, '#c9d8ff');
    labelBox('LIVE', 350, 176, '#79f2c0');
  }
  lastFrameOps = opStats.n;
}

// ---- 统计 ----
let statTimer = 0;
function updateStatsDom(force = false) {
  const avgMs = frameTimes.length
    ? frameTimes.reduce((a, b) => a + b, 0) / frameTimes.length
    : 16.7;
  const fps = avgMs > 0 ? 1000 / avgMs : 0;
  if (ui.fps) ui.fps.textContent = `${Math.round(fps)} FPS`;
  if (ui.ms) ui.ms.textContent = `${avgMs.toFixed(1)} ms`;
  if (ui.ops) ui.ops.textContent = `${lastFrameOps} ops`;
  if (ui.state) {
    const poseName = rig.pose === 'idle' ? '待机' : rig.pose === 'run' ? '奔跑' : rig.pose;
    const tailName = rig.tailLayer === 'front' ? '尾巴在前' : '尾巴在后';
    const atk = rig.attack.active ? ' · 挥击' : '';
    const drag = rig.drag.active ? ' · 拖拽中' : '';
    ui.state.textContent = `${paused ? '已暂停 · ' : ''}${poseName}${atk}${drag} · ${tailName} · ${rig.params.segments} 节`;
  }
  if (force) {
    updatePoseButtons();
  }
}

function frame(now) {
  const dtReal = Math.min(0.05, (now - lastT) / 1000);
  lastT = now;
  if (dtReal > 0) {
    frameTimes.push(dtReal * 1000);
    if (frameTimes.length > 180) frameTimes.shift();
  }
  if (measureState.active) {
    measureState.buf.push(dtReal * 1000);
    if (now - measureState.start >= measureState.duration) {
      const buf = measureState.buf;
      measureState.active = false;
      const sorted = [...buf].sort((a, b) => a - b);
      const avg = buf.reduce((a, b) => a + b, 0) / Math.max(1, buf.length);
      const p95 = sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * 0.95))] || 0;
      measureState.resolve({
        frames: buf.length,
        avgMs: +avg.toFixed(2),
        p95Ms: +p95.toFixed(2),
        fps: +(1000 / Math.max(0.001, avg)).toFixed(1),
        ops: lastFrameOps,
        durationMs: Math.round(now - measureState.start),
      });
    }
  }

  if (!paused) {
    accumulator += dtReal;
    let steps = 0;
    while (accumulator >= FIXED_DT && steps < 8) {
      rig.update(FIXED_DT);
      accumulator -= FIXED_DT;
      steps++;
    }
    if (steps === 8) accumulator = 0;
  }

  // 场景时间：暂停时冻住；尾部/灯笼/浮尘与物理同一时间源
  const sceneT = rig.time;
  render(sceneT);

  frames++;
  if (!ready) {
    ready = true;
    document.body.dataset.ready = '1';
    window.__demo.ready = true;
  }
  statTimer += dtReal;
  if (statTimer > 0.2) {
    statTimer = 0;
    updateStatsDom();
    updatePoseButtons();
  }
  requestAnimationFrame(frame);
}

// ---- 验收钩子 ----
window.__demo = {
  ready: false,
  frames: 0,
  rig,
  getState() {
    const avgMs = frameTimes.length
      ? frameTimes.reduce((a, b) => a + b, 0) / frameTimes.length
      : 16.7;
    return {
      ...rig.getState(),
      paused,
      compare,
      debug,
      fps: +(1000 / Math.max(0.001, avgMs)).toFixed(1),
      avgMs: +avgMs.toFixed(2),
      ops: lastFrameOps,
      frames,
    };
  },
  setParam(name, value) {
    applyParam(name, value, false);
    return rig.params[name];
  },
  setPose(name) {
    rig.setPose(name);
    updatePoseButtons();
  },
  triggerAttack() {
    rig.triggerAttack();
    updatePoseButtons();
  },
  setCompare(v) {
    setCompare(v);
  },
  setDebug(v) {
    debug = !!v;
    updateModeUI();
  },
  setPaused(v) {
    paused = !!v;
    lastT = performance.now();
    accumulator = 0;
    updateModeUI();
  },
  setPhase(p) {
    rig.phase = p;
  },
  startDrag(x, y) {
    rig.startDrag(x, y);
  },
  moveDrag(x, y) {
    rig.setDragTarget(x, y);
  },
  endDrag() {
    rig.endDrag();
  },
  reset() {
    resetAll();
  },
  measure(ms = 3000) {
    return new Promise((resolve) => {
      measureState.active = true;
      measureState.buf = [];
      measureState.start = performance.now();
      measureState.duration = ms;
      measureState.resolve = resolve;
    });
  },
  defaults: { ...DEFAULT_PARAMS },
};
window.__demo.frames = () => frames;

syncUI();
updateStatsDom(true);
requestAnimationFrame(frame);
