// PRISM VESSEL — clean-room Three.js / GLSL study.
// Abstract reference: "smoke sealed inside glass, black mirror room" (Top 19
// of the Bilibili compilation BV1mF1ozBEeH). All code, shaping, palette and UI
// here are original; no reference frames, models or textures are used.

import * as THREE from 'three';
import { createSmokeNoiseTexture } from './noise.js';
import {
  fullscreenVert,
  sceneFrag,
  brightFrag,
  blurFrag,
  compositeFrag,
} from './shaders.js';

const canvas = document.getElementById('scene');
const loading = document.getElementById('loading');
const loadingText = document.getElementById('loading-text');
const fallback = document.getElementById('fallback');
const hud = document.getElementById('hud');
const fpsEl = document.getElementById('fps');
const scaleEl = document.getElementById('scale');
const stepsEl = document.getElementById('steps');
const toastEl = document.getElementById('toast');
const panel = document.getElementById('panel');
const panelToggle = document.getElementById('panel-toggle');
const pauseBtn = document.getElementById('pause');
const resetBtn = document.getElementById('reset');
const cursorGlow = document.getElementById('cursor-glow');

const PRESETS = {
  low: { scale: 0.46, maxSteps: 64, smokeSteps: 10, reflSteps: 0, label: '低' },
  medium: { scale: 0.58, maxSteps: 96, smokeSteps: 16, reflSteps: 28, label: '中' },
  high: { scale: 0.62, maxSteps: 104, smokeSteps: 18, reflSteps: 32, label: '高' },
};

const PALETTES = [
  { name: '极光', label: 'AURORA' },
  { name: '冰蓝', label: 'GLACIER' },
  { name: '余烬', label: 'EMBER' },
];

const state = {
  paused: false,
  adaptive: true,
  scale: PRESETS.medium.scale,
  quality: 'medium',
  palette: 0,
  density: 1.0,
  flow: 0.7,
  refraction: 0.75,
  bloom: 0.3,
  exposure: 0.95,
  time: 0,
  frames: [],
  perf: { fps: 60, avgMs: 16.7, p95Ms: 16.7, count: 0 },
  readyFrames: 0,
};

let renderer;
try {
  renderer = new THREE.WebGLRenderer({
    canvas,
    antialias: false,
    alpha: false,
    depth: false,
    stencil: false,
    powerPreference: 'high-performance',
  });
} catch (error) {
  showFallback('无法创建 WebGL2 上下文。');
  throw error;
}

if (!renderer.capabilities.isWebGL2) {
  showFallback('需要 WebGL2。请使用最新版 Chrome / Edge / Firefox / Safari。');
  throw new Error('WebGL2 is required');
}

renderer.setPixelRatio(1);
renderer.setSize(window.innerWidth, window.innerHeight, false);
renderer.outputColorSpace = THREE.LinearSRGBColorSpace;
renderer.toneMapping = THREE.NoToneMapping;
renderer.setClearColor(0x000000, 1);
renderer.info.autoReset = false;

const noiseTex = createSmokeNoiseTexture(256);

const uniforms = {
  uResolution: { value: new THREE.Vector2(1, 1) },
  uTime: { value: 0 },
  uCamPos: { value: new THREE.Vector3(0, 1.5, 4.8) },
  uCamRight: { value: new THREE.Vector3(1, 0, 0) },
  uCamUp: { value: new THREE.Vector3(0, 1, 0) },
  uCamFwd: { value: new THREE.Vector3(0, 0, -1) },
  uTanHalfFov: { value: Math.tan(THREE.MathUtils.degToRad(20)) },
  uAspect: { value: 16 / 9 },
  uNoise: { value: noiseTex },
  uPointer: { value: new THREE.Vector3(0, 1.1, 0.55) },
  uPointerStrength: { value: 0 },
  uDensity: { value: state.density },
  uFlow: { value: state.flow },
  uRefraction: { value: state.refraction },
  uPalette: { value: 0 },
  uMaxSteps: { value: PRESETS.medium.maxSteps },
  uSmokeSteps: { value: PRESETS.medium.smokeSteps },
  uReflSteps: { value: PRESETS.medium.reflSteps },
};

const sceneMat = new THREE.ShaderMaterial({
  vertexShader: fullscreenVert,
  fragmentShader: sceneFrag,
  uniforms,
  depthTest: false,
  depthWrite: false,
});

const brightUniforms = {
  tSrc: { value: null },
  uThreshold: { value: 1.2 },
};
const brightMat = new THREE.ShaderMaterial({
  vertexShader: fullscreenVert,
  fragmentShader: brightFrag,
  uniforms: brightUniforms,
  depthTest: false,
  depthWrite: false,
});

const blurUniforms = {
  tSrc: { value: null },
  uDir: { value: new THREE.Vector2() },
};
const blurMat = new THREE.ShaderMaterial({
  vertexShader: fullscreenVert,
  fragmentShader: blurFrag,
  uniforms: blurUniforms,
  depthTest: false,
  depthWrite: false,
});

const compositeUniforms = {
  tScene: { value: null },
  tBloom: { value: null },
  uBloom: { value: state.bloom },
  uExposure: { value: state.exposure },
  uTime: { value: 0 },
  uResolution: { value: new THREE.Vector2(1, 1) },
};
const compositeMat = new THREE.ShaderMaterial({
  vertexShader: fullscreenVert,
  fragmentShader: compositeFrag,
  uniforms: compositeUniforms,
  depthTest: false,
  depthWrite: false,
});
compositeUniforms.uExposure.value = state.exposure;

const rtOptions = {
  type: THREE.HalfFloatType,
  minFilter: THREE.LinearFilter,
  magFilter: THREE.LinearFilter,
  depthBuffer: false,
  stencilBuffer: false,
};
const sceneRT = new THREE.WebGLRenderTarget(2, 2, rtOptions);
const bloomA = new THREE.WebGLRenderTarget(2, 2, rtOptions);
const bloomB = new THREE.WebGLRenderTarget(2, 2, rtOptions);

const quadScene = new THREE.Scene();
const quadCamera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), sceneMat);
quad.frustumCulled = false;
quadScene.add(quad);

const WORLD_UP = new THREE.Vector3(0, 1, 0);
const view = {
  az: 0.08,
  polar: 1.50,
  radius: 4.3,
  target: new THREE.Vector3(0.03, 0.84, 0),
};
const camera = {
  pos: new THREE.Vector3(),
  right: new THREE.Vector3(1, 0, 0),
  up: new THREE.Vector3(0, 1, 0),
  fwd: new THREE.Vector3(0, 0, -1),
};
const fov = 40;

const pointers = new Map();
let dragging = false;
let lastPointer = { x: 0, y: 0 };
let pinchDistance = 0;
const pointerNDC = new THREE.Vector2(0.15, 0.1);
const pointerTarget = new THREE.Vector3(0, 1.1, 0.55);
const pointerSmooth = new THREE.Vector3(0, 1.1, 0.55);
let pointerStrength = 0;
let pointerStrengthTarget = 0;
let pointerHold = false;
let lastPointerMove = 0;
let lastInput = performance.now();
let lastAutoScale = performance.now();

// ---------- sizing ----------
function updateTargetSizes() {
  const w = Math.max(2, Math.round(window.innerWidth * state.scale));
  const h = Math.max(2, Math.round(window.innerHeight * state.scale));
  sceneRT.setSize(w, h);
  uniforms.uResolution.value.set(w, h);
  uniforms.uAspect.value = window.innerWidth / window.innerHeight;
  const bw = Math.max(2, Math.round(w / 3));
  const bh = Math.max(2, Math.round(h / 3));
  bloomA.setSize(bw, bh);
  bloomB.setSize(bw, bh);
  compositeUniforms.tScene.value = sceneRT.texture;
  compositeUniforms.tBloom.value = bloomA.texture;
  compositeUniforms.uResolution.value.set(window.innerWidth, window.innerHeight);
  scaleEl.textContent = state.scale.toFixed(2) + '×';
}

function onResize() {
  renderer.setSize(window.innerWidth, window.innerHeight, false);
  updateTargetSizes();
}
window.addEventListener('resize', onResize);

// ---------- camera / pointer ----------
function clamp(v, a, b) {
  return Math.min(b, Math.max(a, v));
}

function updateCamera(dt) {
  const idle = (performance.now() - lastInput) / 1000;
  if (!state.paused && pointers.size === 0 && idle > 6) {
    view.az += dt * 0.045;
  }
  const sp = Math.sin(view.polar);
  const cp = Math.cos(view.polar);
  camera.pos.set(
    view.target.x + view.radius * sp * Math.sin(view.az),
    view.target.y + view.radius * cp,
    view.target.z + view.radius * sp * Math.cos(view.az)
  );
  camera.fwd.copy(view.target).sub(camera.pos).normalize();
  camera.right.crossVectors(camera.fwd, WORLD_UP).normalize();
  camera.up.crossVectors(camera.right, camera.fwd).normalize();

  uniforms.uCamPos.value.copy(camera.pos);
  uniforms.uCamRight.value.copy(camera.right);
  uniforms.uCamUp.value.copy(camera.up);
  uniforms.uCamFwd.value.copy(camera.fwd);
  uniforms.uTanHalfFov.value = Math.tan(THREE.MathUtils.degToRad(fov * 0.5));
  uniforms.uAspect.value = window.innerWidth / window.innerHeight;
}

function updatePointer(dt) {
  const now = performance.now();
  pointerStrengthTarget = pointerHold ? 0.95 : (now - lastPointerMove < 180 ? 0.95 : 0);
  pointerStrength += (pointerStrengthTarget - pointerStrength) * (1 - Math.exp(-dt * 6));
  uniforms.uPointerStrength.value = pointerStrength;

  const tanHalf = Math.tan(THREE.MathUtils.degToRad(fov * 0.5));
  const aspect = window.innerWidth / window.innerHeight;
  const dir = new THREE.Vector3()
    .copy(camera.fwd)
    .addScaledVector(camera.right, pointerNDC.x * aspect * tanHalf)
    .addScaledVector(camera.up, pointerNDC.y * tanHalf)
    .normalize();
  if (Math.abs(dir.z) > 1e-4) {
    const t = (0.55 - camera.pos.z) / dir.z;
    if (t > 0) {
      pointerTarget.copy(camera.pos).addScaledVector(dir, t);
      pointerTarget.x = clamp(pointerTarget.x, -2.2, 2.2);
      pointerTarget.y = clamp(pointerTarget.y, 0.15, 2.3);
      pointerTarget.z = 0.55;
    }
  }
  pointerSmooth.lerp(pointerTarget, 1 - Math.exp(-dt * 9));
  uniforms.uPointer.value.copy(pointerSmooth);
}

function updatePointerNDC(clientX, clientY) {
  pointerNDC.x = (clientX / window.innerWidth) * 2 - 1;
  pointerNDC.y = -((clientY / window.innerHeight) * 2 - 1);
  lastPointerMove = performance.now();
  lastInput = performance.now();
  cursorGlow.style.opacity = '0.55';
}

function markInput() {
  lastInput = performance.now();
}

// ---------- input ----------
canvas.addEventListener('pointerdown', (event) => {
  canvas.setPointerCapture(event.pointerId);
  pointers.set(event.pointerId, { x: event.clientX, y: event.clientY });
  updatePointerNDC(event.clientX, event.clientY);
  if (pointers.size === 1) {
    dragging = true;
    lastPointer.x = event.clientX;
    lastPointer.y = event.clientY;
    canvas.style.cursor = 'grabbing';
  } else if (pointers.size === 2) {
    dragging = false;
    pinchDistance = pointerPairDistance();
  }
  markInput();
});

canvas.addEventListener('pointermove', (event) => {
  const p = pointers.get(event.pointerId);
  if (p) {
    p.x = event.clientX;
    p.y = event.clientY;
  }
  updatePointerNDC(event.clientX, event.clientY);
  if (pointers.size === 2) {
    const d = pointerPairDistance();
    if (pinchDistance > 0 && d > 0) {
      view.radius = clamp(view.radius * (pinchDistance / d), 3.3, 8.5);
    }
    pinchDistance = d;
  } else if (dragging && pointers.size === 1) {
    const dx = event.clientX - lastPointer.x;
    const dy = event.clientY - lastPointer.y;
    view.az -= dx * 0.005;
    view.polar = clamp(view.polar - dy * 0.004, 0.92, 1.62);
    lastPointer.x = event.clientX;
    lastPointer.y = event.clientY;
  }
  markInput();
});

function endPointer(event) {
  pointers.delete(event.pointerId);
  if (pointers.size < 2) pinchDistance = 0;
  if (pointers.size === 0) {
    dragging = false;
    canvas.style.cursor = 'grab';
  }
}
canvas.addEventListener('pointerup', endPointer);
canvas.addEventListener('pointercancel', endPointer);
canvas.addEventListener('pointerleave', () => {
  canvas.style.cursor = 'grab';
});

function pointerPairDistance() {
  const vals = Array.from(pointers.values());
  if (vals.length < 2) return 0;
  return Math.hypot(vals[0].x - vals[1].x, vals[0].y - vals[1].y);
}

canvas.addEventListener(
  'wheel',
  (event) => {
    event.preventDefault();
    view.radius = clamp(view.radius * Math.exp(event.deltaY * 0.0012), 3.3, 8.5);
    markInput();
  },
  { passive: false }
);
canvas.addEventListener('contextmenu', (event) => event.preventDefault());

window.addEventListener('keydown', (event) => {
  if (event.target && /^(INPUT|TEXTAREA|SELECT|BUTTON)$/.test(event.target.tagName)) return;
  if (event.code === 'Space') {
    event.preventDefault();
    togglePause();
  } else if (event.key === 'r' || event.key === 'R') {
    resetAll();
  } else if (event.key === 'h' || event.key === 'H') {
    hud.classList.toggle('hidden');
  } else if (event.key === '1') {
    applyQuality('low');
  } else if (event.key === '2') {
    applyQuality('medium');
  } else if (event.key === '3') {
    applyQuality('high');
  } else if (event.key === 'c' || event.key === 'C') {
    setPalette((state.palette + 1) % PALETTES.length);
  }
  markInput();
});

// ---------- UI ----------
let toastTimer = 0;
function toast(message) {
  toastEl.textContent = message;
  toastEl.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toastEl.classList.remove('show'), 1800);
}

function bindRange(id, get, set, format) {
  const input = document.getElementById(id);
  const value = document.getElementById(id + '-value');
  const sync = () => {
    value.textContent = format(Number(input.value));
  };
  input.value = String(get());
  sync();
  input.addEventListener('input', () => {
    set(Number(input.value));
    sync();
    markInput();
  });
  return {
    set(v) {
      input.value = String(v);
      sync();
    },
  };
}

const densityRange = bindRange(
  'density',
  () => state.density,
  (v) => {
    state.density = v;
    uniforms.uDensity.value = v;
  },
  (v) => v.toFixed(2)
);
const flowRange = bindRange(
  'flow',
  () => state.flow,
  (v) => {
    state.flow = v;
    uniforms.uFlow.value = v;
  },
  (v) => v.toFixed(2)
);
const refractionRange = bindRange(
  'refraction',
  () => state.refraction,
  (v) => {
    state.refraction = v;
    uniforms.uRefraction.value = v;
  },
  (v) => v.toFixed(2)
);
const bloomRange = bindRange(
  'bloom',
  () => state.bloom,
  (v) => {
    state.bloom = v;
    compositeUniforms.uBloom.value = v;
  },
  (v) => v.toFixed(2)
);
const scaleRange = bindRange(
  'render-scale',
  () => state.scale,
  (v) => {
    state.adaptive = false;
    document.getElementById('adaptive').checked = false;
    setScale(v, 'user');
  },
  (v) => v.toFixed(2) + '×'
);

function setScale(value, reason) {
  state.scale = clamp(value, 0.4, 0.8);
  updateTargetSizes();
  scaleRange.set(state.scale.toFixed(2));
  state.frames.length = 0;
  if (reason === 'auto') {
    toast('自动画质 · 渲染倍率 ' + state.scale.toFixed(2) + '×');
  }
}

function applyQuality(name) {
  const p = PRESETS[name];
  if (!p) return;
  state.quality = name;
  state.scale = p.scale;
  uniforms.uMaxSteps.value = p.maxSteps;
  uniforms.uSmokeSteps.value = p.smokeSteps;
  uniforms.uReflSteps.value = p.reflSteps;
  updateTargetSizes();
  scaleRange.set(p.scale.toFixed(2));
  state.frames.length = 0;
  for (const button of document.querySelectorAll('[data-quality]')) {
    button.classList.toggle('active', button.dataset.quality === name);
  }
  toast('画质 · ' + p.label + '（' + p.maxSteps + ' 步 / ' + p.smokeSteps + ' 烟步）');
}

function setPalette(index) {
  state.palette = index;
  uniforms.uPalette.value = index;
  for (const button of document.querySelectorAll('[data-palette]')) {
    button.classList.toggle('active', Number(button.dataset.palette) === index);
  }
  toast('配色 · ' + PALETTES[index].name);
}

function togglePause() {
  state.paused = !state.paused;
  pauseBtn.textContent = state.paused ? '继续' : '暂停';
  pauseBtn.classList.toggle('active', state.paused);
  toast(state.paused ? '已暂停' : '继续');
}

function resetAll() {
  view.az = 0.08;
  view.polar = 1.50;
  view.radius = 4.3;
  state.density = 1.0;
  state.flow = 0.7;
  state.refraction = 0.75;
  state.bloom = 0.3;
  state.paused = false;
  pauseBtn.textContent = '暂停';
  pauseBtn.classList.remove('active');
  uniforms.uDensity.value = state.density;
  uniforms.uFlow.value = state.flow;
  uniforms.uRefraction.value = state.refraction;
  compositeUniforms.uBloom.value = state.bloom;
  densityRange.set(state.density);
  flowRange.set(state.flow);
  refractionRange.set(state.refraction);
  bloomRange.set(state.bloom);
  setPalette(0);
  document.getElementById('adaptive').checked = state.adaptive;
  toast('已重置');
  markInput();
}

for (const button of document.querySelectorAll('[data-quality]')) {
  button.addEventListener('click', () => applyQuality(button.dataset.quality));
}
for (const button of document.querySelectorAll('[data-palette]')) {
  button.addEventListener('click', () => setPalette(Number(button.dataset.palette)));
}
document.getElementById('adaptive').addEventListener('change', (event) => {
  state.adaptive = event.target.checked;
  state.frames.length = 0;
});
pauseBtn.addEventListener('click', togglePause);
resetBtn.addEventListener('click', resetAll);
panelToggle.addEventListener('click', () => {
  panel.classList.toggle('collapsed');
  panelToggle.textContent = panel.classList.contains('collapsed') ? '▸' : '▾';
  markInput();
});

if (window.innerWidth < 760) {
  panel.classList.add('collapsed');
  panelToggle.textContent = '▸';
}

// ---------- render ----------
function renderPass(material, target) {
  quad.material = material;
  renderer.setRenderTarget(target);
  renderer.render(quadScene, quadCamera);
}

function renderFrame() {
  renderer.info.reset();

  quad.material = sceneMat;
  renderer.setRenderTarget(sceneRT);
  renderer.render(quadScene, quadCamera);

  brightUniforms.tSrc.value = sceneRT.texture;
  renderPass(brightMat, bloomA);

  blurUniforms.tSrc.value = bloomA.texture;
  blurUniforms.uDir.value.set(1 / bloomA.width, 0);
  renderPass(blurMat, bloomB);

  blurUniforms.tSrc.value = bloomB.texture;
  blurUniforms.uDir.value.set(0, 1 / bloomA.height);
  renderPass(blurMat, bloomA);

  compositeUniforms.tScene.value = sceneRT.texture;
  compositeUniforms.tBloom.value = bloomA.texture;
  compositeUniforms.uTime.value = state.time;
  quad.material = compositeMat;
  renderer.setRenderTarget(null);
  renderer.render(quadScene, quadCamera);
}

let lastTime = performance.now();
let lastStats = performance.now();
let lastHudUpdate = 0;

function updatePerf(rawMs) {
  state.frames.push(rawMs);
  if (state.frames.length > 120) state.frames.shift();
  const f = state.frames;
  if (f.length < 12) return;
  const sum = f.reduce((a, b) => a + b, 0);
  const sorted = f.slice().sort((a, b) => a - b);
  state.perf.avgMs = sum / f.length;
  state.perf.p95Ms = sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * 0.95))];
  state.perf.fps = 1000 / state.perf.avgMs;
  state.perf.count = f.length;
}

function updateHud(now) {
  if (now - lastHudUpdate < 350) return;
  lastHudUpdate = now;
  fpsEl.textContent = state.perf.fps.toFixed(0);
  scaleEl.textContent = state.scale.toFixed(2) + '×';
  stepsEl.textContent =
    uniforms.uMaxSteps.value + ' / ' + uniforms.uSmokeSteps.value + ' / ' + uniforms.uReflSteps.value;
}

function adaptQuality(now) {
  if (!state.adaptive || state.paused || state.frames.length < 90) return;
  if (now - lastAutoScale < 2800) return;
  const fps = state.perf.fps;
  if (fps < 27.5 && state.scale > 0.44) {
    setScale(state.scale - 0.05, 'auto');
    lastAutoScale = now;
  } else if (fps > 56 && state.scale < 0.68) {
    setScale(state.scale + 0.03, 'auto');
    lastAutoScale = now;
  }
}

function frame(now) {
  const rawMs = now - lastTime;
  lastTime = now;
  const dt = Math.min(Math.max(rawMs / 1000, 0), 0.05);

  if (!state.paused) state.time += dt;
  uniforms.uTime.value = state.time;

  updateCamera(dt);
  updatePointer(dt);
  renderFrame();

  updatePerf(rawMs);
  updateHud(now);
  adaptQuality(now);

  if (state.readyFrames < 4) {
    state.readyFrames++;
    if (state.readyFrames === 3) {
      loading.classList.add('done');
      setTimeout(() => loading.remove(), 700);
      window.__prism.ready = true;
    }
  }

  if (performance.now() - lastPointerMove > 700) {
    cursorGlow.style.opacity = '0';
  }
  cursorGlow.style.transform =
    'translate(' + (pointerNDC.x * 0.5 + 0.5) * window.innerWidth + 'px,' +
    (-pointerNDC.y * 0.5 + 0.5) * window.innerHeight + 'px) translate(-50%, -50%)';
}

// ---------- boot ----------
function showFallback(message) {
  if (loading) loading.classList.add('done');
  fallback.textContent = message;
  fallback.classList.add('show');
  fallback.style.display = 'flex';
}

updateTargetSizes();
updateCamera(0);
updatePointer(0);
setPalette(0);
loadingText.textContent = '编译体积着色器…';

// Warm up shader compilation before revealing the scene.
renderFrame();
loadingText.textContent = '点亮镜面房间…';
state.readyFrames = 0;
renderer.setAnimationLoop(frame);

// ---------- test hooks ----------
window.__prism = {
  ready: false,
  state() {
    return {
      ready: window.__prism.ready,
      fps: state.perf.fps,
      avgMs: state.perf.avgMs,
      p95Ms: state.perf.p95Ms,
      frames: state.perf.count,
      scale: state.scale,
      quality: state.quality,
      adaptive: state.adaptive,
      palette: state.palette,
      paletteName: PALETTES[state.palette].name,
      paused: state.paused,
      time: state.time,
      params: {
        density: state.density,
        flow: state.flow,
        refraction: state.refraction,
        bloom: state.bloom,
      },
      steps: {
        max: uniforms.uMaxSteps.value,
        smoke: uniforms.uSmokeSteps.value,
        reflection: uniforms.uReflSteps.value,
      },
      camera: { az: view.az, polar: view.polar, radius: view.radius },
      pointer: {
        x: uniforms.uPointer.value.x,
        y: uniforms.uPointer.value.y,
        strength: uniforms.uPointerStrength.value,
        ndcX: pointerNDC.x,
        ndcY: pointerNDC.y,
      },
      drawCalls: renderer.info.render.calls,
      triangles: renderer.info.render.triangles,
      programs: renderer.info.programs ? renderer.info.programs.length : 0,
      renderer: renderer.getContext().getParameter(renderer.getContext().VERSION),
    };
  },
  setQuality: applyQuality,
  setPalette,
  setScale: (v) => {
    state.adaptive = false;
    document.getElementById('adaptive').checked = false;
    setScale(v, 'user');
  },
  setParams(params = {}) {
    if ('density' in params) {
      state.density = params.density;
      uniforms.uDensity.value = params.density;
      densityRange.set(params.density);
    }
    if ('flow' in params) {
      state.flow = params.flow;
      uniforms.uFlow.value = params.flow;
      flowRange.set(params.flow);
    }
    if ('refraction' in params) {
      state.refraction = params.refraction;
      uniforms.uRefraction.value = params.refraction;
      refractionRange.set(params.refraction);
    }
    if ('bloom' in params) {
      state.bloom = params.bloom;
      compositeUniforms.uBloom.value = params.bloom;
      bloomRange.set(params.bloom);
    }
    if ('adaptive' in params) {
      state.adaptive = !!params.adaptive;
      document.getElementById('adaptive').checked = state.adaptive;
    }
  },
  setCamera({ az, polar, radius } = {}) {
    if (typeof az === 'number') view.az = az;
    if (typeof polar === 'number') view.polar = clamp(polar, 0.92, 1.62);
    if (typeof radius === 'number') view.radius = clamp(radius, 3.3, 8.5);
    markInput();
  },
  setPointer(x, y, hold = false) {
    pointerNDC.set(clamp(x, -1, 1), clamp(y, -1, 1));
    pointerHold = !!hold;
    lastPointerMove = performance.now();
    lastInput = performance.now();
  },
  togglePause,
  reset: resetAll,
  hideHud(hidden = true) {
    hud.classList.toggle('hidden', hidden);
  },
};
