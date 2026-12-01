// 谁在看着你？· 主控
// 单页 Three.js 演示：场景切换、参数联动、指针交互、读数与测试钩子。

import * as THREE from 'three';
import { createMaskScene } from './mask.js';
import { createPortraitScene } from './portrait.js';

const DEFAULTS = {
  mask: {
    az: 16,
    el: 18,
    radius: 5.6,
    depth: 1.0,
    geometry: 'concave',
    reveal: 'normal',
    lightAz: 32,
    lightEl: 52,
    lightInt: 2.3,
    matLum: 1.0,
    autoRotate: false,
  },
  portrait: {
    yaw: 3,
    pan: 0,
    eyeMode: 'fixed',
    eyeAim: 0,
    dist: 5.0,
    autoPan: false,
  },
};

const state = {
  mask: { ...DEFAULTS.mask },
  portrait: { ...DEFAULTS.portrait },
};
let activeScene = 'mask';

const PRESETS = {
  'mask-illusion': { mask: { geometry: 'concave', reveal: 'normal', az: 18, el: 18, depth: 1.0, lightAz: 32, lightEl: 52, lightInt: 2.3, autoRotate: true } },
  'mask-wire': { mask: { geometry: 'concave', reveal: 'wire', az: 26, el: 20, autoRotate: false } },
  'mask-light': { mask: { geometry: 'concave', reveal: 'normal', az: 8, el: 24, lightAz: 18, lightEl: -28, lightInt: 2.6, autoRotate: false } },
  'mask-clip': { mask: { geometry: 'concave', reveal: 'clip', az: 40, el: 18, autoRotate: false } },
  'portrait-hold': { portrait: { eyeMode: 'fixed', yaw: 0, pan: 3, eyeAim: 0, autoPan: false } },
  'portrait-break': { portrait: { eyeMode: 'fixed', yaw: 0, pan: 13, eyeAim: 0, autoPan: false } },
  'portrait-track': { portrait: { eyeMode: 'tracking', yaw: 12, pan: 24, eyeAim: 0, autoPan: false } },
};

const canvas = document.getElementById('stage');
const stageShell = canvas.parentElement;

const renderer = new THREE.WebGLRenderer({
  canvas,
  antialias: true,
  powerPreference: 'high-performance',
  alpha: false,
});
renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.06;
renderer.localClippingEnabled = true;

const mask = createMaskScene();
const portrait = createPortraitScene();

// ---------- 视图尺寸 ----------

function resize() {
  const rect = stageShell.getBoundingClientRect();
  const w = Math.max(1, Math.floor(rect.width));
  const h = Math.max(1, Math.floor(rect.height));
  renderer.setSize(w, h, false);
  const aspect = w / h;
  for (const entry of [mask, portrait]) {
    entry.camera.aspect = aspect;
    entry.camera.updateProjectionMatrix();
  }
}

new ResizeObserver(resize).observe(stageShell);
window.addEventListener('resize', resize, { passive: true });
resize();

// ---------- 文案 ----------

const COPY = {
  mask: {
    kicker: '场景 A · 凹面面具',
    title: '凹面面具，为什么看起来像凸脸？',
    eyebrow: '／ 01',
  },
  portrait: {
    kicker: '场景 B · 纸偶肖像',
    title: '画里的眼睛，真的在跟着你吗？',
    eyebrow: '／ 02',
  },
};

const sceneTitle = document.getElementById('scene-title');
const stageKicker = document.getElementById('stage-kicker');
const eyebrowNum = document.querySelector('.panel-eyebrow span');

// ---------- UI 同步 ----------

const rangeInputs = Array.from(document.querySelectorAll('input[type="range"][data-scene]'));
const segmentButtons = Array.from(document.querySelectorAll('.segmented button[data-key]'));
const toggleInputs = Array.from(document.querySelectorAll('input[type="checkbox"][data-scene]'));
const presetButtons = Array.from(document.querySelectorAll('.preset'));
const aimInput = document.querySelector('input[data-scene="portrait"][data-key="eyeAim"]');
const aimCtl = document.getElementById('aim-ctl');

function formatValue(value, input) {
  const digits = Number(input.dataset.digits ?? 0);
  const unit = input.dataset.unit ?? '';
  return `${value.toFixed(digits)}${unit}`;
}

function syncRange(input) {
  const scene = input.dataset.scene;
  const key = input.dataset.key;
  const value = state[scene][key];
  input.value = value;
  const min = Number(input.min);
  const max = Number(input.max);
  const pct = max > min ? ((value - min) / (max - min)) * 100 : 0;
  input.style.setProperty('--pct', `${pct}%`);
  const output = input.closest('.ctl')?.querySelector('output');
  if (output) output.textContent = formatValue(Number(value), input);
}

function syncSegments() {
  for (const button of segmentButtons) {
    const scene = button.dataset.scene;
    const key = button.dataset.key;
    const on = String(state[scene][key]) === button.dataset.value;
    button.setAttribute('aria-pressed', on ? 'true' : 'false');
  }
}

function syncToggles() {
  for (const input of toggleInputs) {
    const scene = input.dataset.scene;
    input.checked = Boolean(state[scene][input.dataset.key]);
  }
}

function syncAll() {
  for (const input of rangeInputs) syncRange(input);
  syncSegments();
  syncToggles();
  if (aimInput) {
    const disabled = state.portrait.eyeMode === 'tracking';
    aimInput.disabled = disabled;
    aimCtl?.classList.toggle('is-disabled', disabled);
  }
}

function syncSceneChrome() {
  const copy = COPY[activeScene];
  sceneTitle.textContent = copy.title;
  stageKicker.textContent = copy.kicker;
  if (eyebrowNum) eyebrowNum.textContent = copy.eyebrow;
}

function clearPresetActive(scene) {
  for (const button of presetButtons) {
    if (button.dataset.preset.startsWith(scene)) button.classList.remove('is-active');
  }
}

for (const input of rangeInputs) {
  input.addEventListener('input', () => {
    const scene = input.dataset.scene;
    const key = input.dataset.key;
    state[scene][key] = parseFloat(input.value);
    syncRange(input);
    clearPresetActive(scene);
    if (scene === 'portrait' && key === 'eyeMode') syncAll();
  });
}

for (const button of segmentButtons) {
  button.addEventListener('click', () => {
    const scene = button.dataset.scene;
    const key = button.dataset.key;
    state[scene][key] = button.dataset.value;
    syncSegments();
    if (scene === 'portrait' && key === 'eyeMode' && aimInput) {
      aimInput.disabled = state.portrait.eyeMode === 'tracking';
      aimCtl?.classList.toggle('is-disabled', aimInput.disabled);
    }
    clearPresetActive(scene);
  });
}

for (const input of toggleInputs) {
  input.addEventListener('change', () => {
    state[input.dataset.scene][input.dataset.key] = input.checked;
    clearPresetActive(input.dataset.scene);
  });
}

for (const button of presetButtons) {
  button.addEventListener('click', () => {
    const preset = PRESETS[button.dataset.preset];
    if (!preset) return;
    if (preset.mask) Object.assign(state.mask, preset.mask);
    if (preset.portrait) Object.assign(state.portrait, preset.portrait);
    syncAll();
    clearPresetActive('mask');
    clearPresetActive('portrait');
    button.classList.add('is-active');
  });
}

// ---------- 场景切换 ----------

const sceneTabs = Array.from(document.querySelectorAll('[data-scene-tab]'));

function setActiveScene(name) {
  if (name !== 'mask' && name !== 'portrait') return;
  activeScene = name;
  document.body.classList.toggle('scene-mask', name === 'mask');
  document.body.classList.toggle('scene-portrait', name === 'portrait');
  for (const tab of sceneTabs) {
    const on = tab.dataset.sceneTab === name;
    tab.classList.toggle('is-active', on);
    tab.setAttribute('aria-pressed', on ? 'true' : 'false');
  }
  syncSceneChrome();
  updateChromeForScene();
}

for (const tab of sceneTabs) {
  tab.addEventListener('click', () => setActiveScene(tab.dataset.sceneTab));
}

// ---------- 指针交互 ----------

const pointers = new Map();
let dragStart = null;
let pinchStart = null;

function clamp(v, lo, hi) {
  return Math.min(hi, Math.max(lo, v));
}

function syncCameraUI(scene) {
  for (const input of rangeInputs) {
    if (input.dataset.scene !== scene) continue;
    const key = input.dataset.key;
    if (key === 'az' || key === 'el' || key === 'pan' || key === 'dist') syncRange(input);
  }
}

canvas.addEventListener('pointerdown', (event) => {
  pointers.set(event.pointerId, { x: event.clientX, y: event.clientY });
  canvas.setPointerCapture(event.pointerId);
  if (pointers.size === 1) {
    dragStart = { x: event.clientX, y: event.clientY };
    pinchStart = null;
  } else if (pointers.size === 2) {
    const pts = Array.from(pointers.values());
    pinchStart = {
      dist: Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y),
      radius: state.mask.radius,
      camDist: state.portrait.dist,
    };
    dragStart = null;
  }
  event.preventDefault();
});

canvas.addEventListener('pointermove', (event) => {
  if (!pointers.has(event.pointerId)) return;
  pointers.set(event.pointerId, { x: event.clientX, y: event.clientY });

  if (pointers.size === 2 && pinchStart) {
    const pts = Array.from(pointers.values());
    const dist = Math.hypot(pts[0].x - pts[1].x, pts[0].y - pts[1].y);
    const ratio = pinchStart.dist > 0 ? dist / pinchStart.dist : 1;
    if (activeScene === 'mask') {
      state.mask.radius = clamp(pinchStart.radius / ratio, 3.6, 8.5);
    } else {
      state.portrait.dist = clamp(pinchStart.camDist / ratio, 4.2, 6.6);
      syncCameraUI('portrait');
    }
    return;
  }

  if (pointers.size === 1 && dragStart) {
    const dx = event.clientX - dragStart.x;
    const dy = event.clientY - dragStart.y;
    dragStart = { x: event.clientX, y: event.clientY };
    if (activeScene === 'mask') {
      state.mask.az = clamp(state.mask.az - dx * 0.24, -70, 70);
      state.mask.el = clamp(state.mask.el - dy * 0.18, 2, 62);
      syncCameraUI('mask');
    } else {
      state.portrait.pan = clamp(state.portrait.pan - dx * 0.16, -30, 30);
      syncCameraUI('portrait');
    }
    clearPresetActive(activeScene);
  }
});

function endPointer(event) {
  pointers.delete(event.pointerId);
  if (pointers.size === 0) {
    dragStart = null;
    pinchStart = null;
  } else if (pointers.size === 1) {
    const remaining = Array.from(pointers.values())[0];
    dragStart = { x: remaining.x, y: remaining.y };
    pinchStart = null;
  }
  if (canvas.hasPointerCapture?.(event.pointerId)) canvas.releasePointerCapture(event.pointerId);
}
canvas.addEventListener('pointerup', endPointer);
canvas.addEventListener('pointercancel', endPointer);

canvas.addEventListener('wheel', (event) => {
  event.preventDefault();
  if (activeScene === 'mask') {
    state.mask.radius = clamp(state.mask.radius + event.deltaY * 0.0016, 3.6, 8.5);
  } else {
    state.portrait.dist = clamp(state.portrait.dist + event.deltaY * 0.0018, 4.2, 6.6);
    syncCameraUI('portrait');
  }
}, { passive: false });

// ---------- 重置 / 快捷键 ----------

function resetAll() {
  Object.assign(state.mask, DEFAULTS.mask);
  Object.assign(state.portrait, DEFAULTS.portrait);
  syncAll();
  clearPresetActive('mask');
  clearPresetActive('portrait');
  setActiveScene('mask');
}

document.getElementById('reset-all').addEventListener('click', resetAll);

window.addEventListener('keydown', (event) => {
  if (event.metaKey || event.ctrlKey || event.altKey) return;
  const key = event.key.toLowerCase();
  if (key === 'a') setActiveScene('mask');
  else if (key === 'b') setActiveScene('portrait');
  else if (key === 'r') resetAll();
});

// ---------- 读数 ----------

const dom = {
  maskStatus: document.getElementById('mask-status'),
  maskStatusText: document.getElementById('mask-status-text'),
  maskView: document.getElementById('mask-view'),
  maskGeom: document.getElementById('mask-geom'),
  maskLight: document.getElementById('mask-light'),
  portraitStatus: document.getElementById('portrait-status'),
  portraitStatusText: document.getElementById('portrait-status-text'),
  pYaw: document.getElementById('p-yaw'),
  pPan: document.getElementById('p-pan'),
  pError: document.getElementById('p-error'),
  gaugeValue: document.getElementById('gauge-value'),
  gaugeFill: document.getElementById('gauge-fill'),
  gaugeTrack: document.querySelector('.gauge-track'),
  fps: document.getElementById('perf-fps'),
  dc: document.getElementById('perf-dc'),
  tris: document.getElementById('perf-tris'),
  gestureHint: document.getElementById('gesture-hint'),
};

let maskReadout = { view: 16, geom: '凹面', light: '32° / 52°', level: 'ok', status: '错觉成立：大脑把凹面补成凸脸' };
let portraitReadout = { yaw: 3, pan: 0, error: 3, mode: '画中固定', level: 'ok', status: '错觉成立：误差 3.0°（≤5°）', clamped: false };

const steps = Array.from(document.querySelectorAll('.step'));

function setActiveStep(id) {
  for (const step of steps) {
    const inScene = step.dataset.step.startsWith(activeScene);
    step.classList.toggle('is-active', inScene && step.dataset.step === id);
  }
}

let lastReadoutAt = 0;

function updateReadouts(now) {
  if (now - lastReadoutAt < 90) return;
  lastReadoutAt = now;

  if (activeScene === 'mask') {
    dom.maskStatus.dataset.level = maskReadout.level;
    dom.maskStatusText.textContent = maskReadout.status;
    dom.maskView.textContent = `${maskReadout.view}°`;
    dom.maskGeom.textContent = maskReadout.geom;
    dom.maskLight.textContent = maskReadout.light;

    if (maskReadout.level === 'off') setActiveStep('mask-4');
    else if (Math.abs(maskReadout.view) > 34) setActiveStep('mask-3');
    else if (state.mask.geometry === 'convex') setActiveStep('mask-2');
    else setActiveStep('mask-2');
  } else {
    dom.portraitStatus.dataset.level = portraitReadout.level;
    dom.portraitStatusText.textContent = portraitReadout.status;
    dom.pYaw.textContent = `${portraitReadout.yaw}°`;
    dom.pPan.textContent = `${portraitReadout.pan}°`;
    dom.pError.textContent = `${portraitReadout.error.toFixed(1)}°`;
    dom.gaugeValue.textContent = `${portraitReadout.error.toFixed(1)}°`;
    const pct = Math.max(2, Math.min(100, (portraitReadout.error / 15) * 100));
    dom.gaugeFill.style.width = `${pct}%`;
    dom.gaugeTrack.classList.toggle('is-over', portraitReadout.error > 5);

    if (portraitReadout.error > 5 && state.portrait.eyeMode === 'fixed') setActiveStep('portrait-4');
    else setActiveStep('portrait-2');
  }
}

function updateChromeForScene() {
  dom.gestureHint.textContent = activeScene === 'mask'
    ? '拖动旋转 · 滚轮 / 双指缩放'
    : '拖动平移视角 · 滚轮 / 双指远近';
}

// ---------- 性能采样 ----------

const frameTimes = [];
let fpsSmoothed = 60;
let lastFpsAt = performance.now();
let framesThisWindow = 0;

function updatePerf(now, dt) {
  frameTimes.push(dt * 1000);
  if (frameTimes.length > 150) frameTimes.shift();
  framesThisWindow += 1;
  const elapsed = now - lastFpsAt;
  if (elapsed >= 500) {
    fpsSmoothed = (framesThisWindow * 1000) / elapsed;
    framesThisWindow = 0;
    lastFpsAt = now;
    const info = renderer.info.render;
    dom.fps.textContent = `${Math.round(fpsSmoothed)} FPS`;
    dom.dc.textContent = `${info.calls} dc`;
    dom.tris.textContent = `${(info.triangles / 1000).toFixed(1)}k tris`;
  }
}

// ---------- 循环 ----------

const timer = new THREE.Timer();
timer.connect(document);
let frameCount = 0;
let smoothedDt = 1 / 60;

function tick() {
  timer.update();
  const dt = Math.min(Math.max(timer.getDelta(), 0), 0.06);
  smoothedDt = smoothedDt * 0.92 + dt * 0.08;

  if (activeScene === 'mask') {
    maskReadout = mask.update(state.mask, dt);
  } else {
    portraitReadout = portrait.update(state.portrait, dt);
  }

  renderer.render(activeScene === 'mask' ? mask.scene : portrait.scene, activeScene === 'mask' ? mask.camera : portrait.camera);
  frameCount += 1;

  const now = performance.now();
  updatePerf(now, dt);
  updateReadouts(now);
  if (window.__demo) window.__demo.frames = frameCount;
}

renderer.setAnimationLoop(tick);
syncAll();
syncSceneChrome();
updateChromeForScene();

// 先跑一帧，保证截图/测试读到有效状态
maskReadout = mask.update(state.mask, 0);
portraitReadout = portrait.update(state.portrait, 0);
renderer.render(mask.scene, mask.camera);

// ---------- 测试钩子 ----------

window.__demo = {
  ready: true,
  frames: 0,
  renderer,
  mask,
  portrait,
  setScene: (name) => {
    setActiveScene(name);
    return activeScene;
  },
  setParam: (scene, key, value) => {
    if (!state[scene]) return null;
    if (typeof value === 'boolean' || typeof value === 'string') {
      state[scene][key] = value;
    } else {
      const num = Number(value);
      state[scene][key] = Number.isFinite(num) ? num : value;
    }
    syncAll();
    clearPresetActive(scene);
    return state[scene][key];
  },
  getState: () => ({
    scene: activeScene,
    mask: { ...state.mask, readout: { ...maskReadout } },
    portrait: { ...state.portrait, readout: { ...portraitReadout } },
    perf: {
      fps: Math.round(fpsSmoothed),
      p95FrameMs: frameTimes.length ? percentile(frameTimes, 0.95) : 0,
      drawCalls: renderer.info.render.calls,
      triangles: renderer.info.render.triangles,
      frames: frameCount,
    },
    webgl2: renderer.capabilities.isWebGL2,
  }),
  reset: resetAll,
};

function percentile(arr, p) {
  if (!arr.length) return 0;
  const sorted = [...arr].sort((a, b) => a - b);
  const idx = Math.min(sorted.length - 1, Math.floor(p * sorted.length));
  return sorted[idx];
}
