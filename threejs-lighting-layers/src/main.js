import * as THREE from 'three';
import { buildWorld } from './world.js';
import { PostPipeline } from './post.js';

// ---------- 层与参数定义 ----------

const LAYER_DEFS = [
  { key: 'sun', title: '太阳和影子', desc: '暖平行光 + 阴影，决定落点' },
  { key: 'sky', title: '天光', desc: '半球光补天空蓝，暗部有颜色' },
  { key: 'warmcool', title: '冷暖分离', desc: '亮面暖、暗面冷，层次拉开' },
  { key: 'ao', title: '环境光遮蔽', desc: '接触处压暗，物件坐在地上' },
  { key: 'tonemap', title: '色调映射', desc: 'ACES 滚降，亮部不再死白' },
  { key: 'fog', title: '雾', desc: '近处清晰、远处退淡，有纵深' },
  { key: 'rim', title: '轮廓光', desc: '菲涅尔边缘光，角色跳出来' },
  { key: 'bloom', title: '辉光', desc: '亮处外溢，灯笼有了空气感' },
  { key: 'motion', title: '动起来', desc: '水、草、灯、小人、尘埃都动' },
  { key: 'grade', title: '调色 + 暗角', desc: '降绿饱和 + 暗角，收拢视线' },
];

const DEFAULTS = {
  params: {
    exposure: 0.95,
    fogDensity: 0.016,
    bloomStrength: 0.8,
    aoRadius: 0.45,
    aoAmount: 0.8,
    sunAngle: 150,
    warmth: 0.76,
  },
};

const SLIDER_DEFS = [
  { key: 'exposure', label: '曝光', min: 0.45, max: 1.8, step: 0.01, fmt: (v) => v.toFixed(2) },
  { key: 'fogDensity', label: '雾密度', min: 0, max: 0.05, step: 0.001, fmt: (v) => v.toFixed(3) },
  { key: 'bloomStrength', label: '辉光强度', min: 0, max: 1.8, step: 0.01, fmt: (v) => v.toFixed(2) },
  { key: 'aoRadius', label: 'AO 半径', min: 0.15, max: 1.2, step: 0.01, fmt: (v) => v.toFixed(2) },
  { key: 'sunAngle', label: '太阳角度', min: 0, max: 180, step: 1, fmt: (v) => `${v.toFixed(0)}°` },
  { key: 'warmth', label: '冷暖色温', min: 0, max: 1, step: 0.01, fmt: (v) => v.toFixed(2) },
];

// ---------- 渲染器 / 场景 ----------

const canvas = document.getElementById('stage');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: false, powerPreference: 'high-performance' });
renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
renderer.setSize(window.innerWidth, window.innerHeight, false);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.NoToneMapping;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.shadowMap.autoUpdate = false;

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(48, window.innerWidth / window.innerHeight, 0.1, 140);

const world = buildWorld();
scene.add(world.root);
world.root.updateMatrixWorld(true);

// 雾常驻（关闭时密度 0），避免材质重编译
const fog = new THREE.FogExp2(0xa9c2cc, 0);
scene.fog = fog;

// ---------- 灯光 ----------

const SUN_TARGET = new THREE.Vector3(0, 0, 2);
const sunDir = new THREE.Vector3(0, 1, 0);

const ambient = new THREE.AmbientLight(0xdde6e8, 0.30);
scene.add(ambient);

const topLight = new THREE.DirectionalLight(0xffffff, 0.48);
topLight.position.set(1.5, 12, 3.5);
topLight.target.position.set(0, 0, 2);
scene.add(topLight, topLight.target);

const sun = new THREE.DirectionalLight(0xffc07a, 3.4);
sun.castShadow = true;
sun.shadow.mapSize.set(1024, 1024);
sun.shadow.camera.near = 1;
sun.shadow.camera.far = 55;
sun.shadow.camera.left = -16;
sun.shadow.camera.right = 16;
sun.shadow.camera.top = 16;
sun.shadow.camera.bottom = -16;
sun.shadow.bias = -0.0006;
sun.shadow.normalBias = 0.035;
sun.shadow.radius = 3.0;
sun.target.position.copy(SUN_TARGET);
scene.add(sun, sun.target);

const fill = new THREE.DirectionalLight(0x7fa9d9, 0.55);
fill.position.set(-11, 7, 8);
fill.target.position.copy(SUN_TARGET);
scene.add(fill, fill.target);

const hemi = new THREE.HemisphereLight(0x9fcbe8, 0x6b5a3f, 0.0);
scene.add(hemi);

// 调色板（Color 构造时自动转线性）
const C = {
  sunNeutral: new THREE.Color(0xfff2dd),
  sunWarm: new THREE.Color(0xffb160),
  fillNeutral: new THREE.Color(0xbccbd6),
  fillCool: new THREE.Color(0x5e94d8),
  hemiSkyNeutral: new THREE.Color(0xa9c0cc),
  hemiSkyCool: new THREE.Color(0x86c3ef),
  hemiGroundNeutral: new THREE.Color(0x7a7468),
  hemiGroundWarm: new THREE.Color(0x6a5238),
  skyOffZenith: new THREE.Color(0x9aacb4),
  skyOffHorizon: new THREE.Color(0xb6c0c2),
  skyOffGround: new THREE.Color(0x6f7b7d),
  skyOnZenith: new THREE.Color(0x4f8fc9),
  skyOnHorizon: new THREE.Color(0xe9cfa4),
  skyCoolZenith: new THREE.Color(0x3f86c8),
  skyWarmHorizon: new THREE.Color(0xf4c383),
  fogNeutral: new THREE.Color(0xafc0c4),
  fogWarm: new THREE.Color(0xc6bda3),
};

// ---------- 后处理 ----------

const post = new PostPipeline(renderer);
post.setSize();

// ---------- 状态 ----------

const layers = Object.fromEntries(LAYER_DEFS.map((d) => [d.key, true]));
const params = { ...DEFAULTS.params };

function computeSunDir() {
  const az = THREE.MathUtils.degToRad(params.sunAngle);
  const el = THREE.MathUtils.degToRad(33);
  // z 取负：太阳在场景后方，影子朝镜头方向拉长
  sunDir.set(Math.cos(az) * Math.cos(el), Math.sin(el), -Math.sin(az) * Math.cos(el)).normalize();
}

const tmpA = new THREE.Color();
const tmpB = new THREE.Color();

function applyLighting() {
  computeSunDir();
  const warm = THREE.MathUtils.clamp(params.warmth, 0, 1);

  sun.intensity = layers.sun ? 3.4 : 0.0;
  tmpA.copy(C.sunNeutral).lerp(C.sunWarm, layers.warmcool ? warm : 0);
  sun.color.copy(tmpA);
  sun.position.copy(SUN_TARGET).addScaledVector(sunDir, 26);
  sun.target.updateMatrixWorld();

  tmpA.copy(C.fillNeutral).lerp(C.fillCool, warm);
  fill.color.copy(layers.warmcool ? tmpA : C.fillNeutral);
  fill.intensity = layers.warmcool ? 0.36 + 0.42 * warm : 0.0;
  fill.position.copy(SUN_TARGET).addScaledVector(new THREE.Vector3(-sunDir.x, 0.55, -sunDir.z).normalize(), 18);
  fill.target.updateMatrixWorld();

  hemi.intensity = layers.sky ? 0.78 : 0.0;
  tmpA.copy(C.hemiSkyNeutral).lerp(C.hemiSkyCool, layers.warmcool ? warm : 0.15);
  tmpB.copy(C.hemiGroundNeutral).lerp(C.hemiGroundWarm, layers.warmcool ? warm : 0.1);
  hemi.color.copy(tmpA);
  hemi.groundColor.copy(tmpB);

  // 雾
  tmpA.copy(C.fogNeutral).lerp(C.fogWarm, layers.warmcool ? warm * 0.8 : 0);
  fog.color.copy(tmpA);
  fog.density = layers.fog ? params.fogDensity : 0;
  world.setFog(layers.fog, params.fogDensity, fog.color);

  // 轮廓光（菲涅尔）
  world.uniforms.rimStrength.value = layers.rim ? 1.05 : 0.0;
  world.uniforms.rimColor.value.setHex(0xcfe8ff);

  // 太阳 / 天空 / 水
  world.setSun(layers.sun, sunDir, sun.color);

  tmpA.copy(C.skyOffZenith).lerp(C.skyOnZenith, layers.sky ? 1 : 0);
  tmpB.copy(C.skyOffHorizon).lerp(C.skyOnHorizon, layers.sky ? 1 : 0);
  if (layers.sky && layers.warmcool) {
    tmpA.lerp(C.skyCoolZenith, warm * 0.35);
    tmpB.lerp(C.skyWarmHorizon, warm * 0.55);
  }
  world.setSkyColors(tmpA, tmpB, C.skyOffGround);

  world.setWaterColors(
    new THREE.Color(0x5aada8),
    new THREE.Color(0x164a55),
    new THREE.Color(0x9fd1e2),
    new THREE.Color(0x7fb9ad)
  );

  renderer.shadowMap.needsUpdate = true;
}

applyLighting();

// ---------- 机位 ----------

const lanternWorld = new THREE.Vector3();
world.lantern.getWorldPosition(lanternWorld);
const lanternTarget = lanternWorld.clone().add(new THREE.Vector3(0, -0.55, 0));

const CAMERAS = {
  stones: {
    pos: new THREE.Vector3(2.0, 2.35, 12.6),
    target: new THREE.Vector3(0.05, 1.15, 2.4),
    fov: 46,
  },
  bridge: {
    pos: new THREE.Vector3(1.6, 1.15, 3.3),
    target: new THREE.Vector3(3.0, 0.55, 1.85),
    fov: 34,
  },
  lantern: {
    pos: lanternTarget.clone().add(new THREE.Vector3(-1.25, 0.3, 1.75)),
    target: lanternTarget.clone().add(new THREE.Vector3(0, 0.02, 0)),
    fov: 33,
  },
};

let cameraName = 'stones';
const camNow = {
  pos: CAMERAS.stones.pos.clone(),
  target: CAMERAS.stones.target.clone(),
  fov: CAMERAS.stones.fov,
};
let camTween = null;

function setCamera(name, instant = false) {
  if (!CAMERAS[name]) return;
  cameraName = name;
  const dst = CAMERAS[name];
  if (instant) {
    camNow.pos.copy(dst.pos);
    camNow.target.copy(dst.target);
    camNow.fov = dst.fov;
    camTween = null;
    applyCamera();
  } else {
    camTween = {
      fromPos: camNow.pos.clone(),
      fromTarget: camNow.target.clone(),
      fromFov: camNow.fov,
      toPos: dst.pos.clone(),
      toTarget: dst.target.clone(),
      toFov: dst.fov,
      t: 0,
      dur: 1.15,
    };
  }
  document.querySelectorAll('.cam-btn').forEach((b) => b.classList.toggle('is-active', b.dataset.camera === name));
}

function applyCamera() {
  camera.position.copy(camNow.pos);
  camera.fov = camNow.fov;
  camera.updateProjectionMatrix();
  camera.lookAt(camNow.target);
}

function updateCamera(dt) {
  if (!camTween) return;
  camTween.t = Math.min(1, camTween.t + dt / camTween.dur);
  const t = camTween.t;
  const e = t * t * (3 - 2 * t);
  camNow.pos.lerpVectors(camTween.fromPos, camTween.toPos, e);
  camNow.target.lerpVectors(camTween.fromTarget, camTween.toTarget, e);
  camNow.fov = THREE.MathUtils.lerp(camTween.fromFov, camTween.toFov, e);
  applyCamera();
  if (t >= 1) camTween = null;
}

applyCamera();

// ---------- UI ----------

const layerList = document.getElementById('layer-list');
const sliderList = document.getElementById('slider-list');
const layerCountEl = document.getElementById('layer-count');
const fpsEl = document.getElementById('fps');
const toastEl = document.getElementById('toast');
const qualitySelect = document.getElementById('quality');

for (let i = 0; i < LAYER_DEFS.length; i++) {
  const def = LAYER_DEFS[i];
  const label = document.createElement('label');
  label.className = 'layer';
  label.innerHTML = `
    <span class="idx">${String(i + 1).padStart(2, '0')}</span>
    <span class="txt"><b>${def.title}</b><i>${def.desc}</i></span>
    <input type="checkbox" data-layer="${def.key}">
    <span class="switch"></span>`;
  layerList.appendChild(label);
  def.input = label.querySelector('input');
  def.row = label;
  def.input.addEventListener('change', () => setLayer(def.key, def.input.checked, { toast: true }));
}

for (const def of SLIDER_DEFS) {
  const row = document.createElement('div');
  row.className = 'slider-row';
  row.innerHTML = `
    <label for="slider-${def.key}">${def.label}</label>
    <input id="slider-${def.key}" type="range" min="${def.min}" max="${def.max}" step="${def.step}" value="${params[def.key]}">
    <output>${def.fmt(params[def.key])}</output>`;
  sliderList.appendChild(row);
  def.input = row.querySelector('input');
  def.output = row.querySelector('output');
  def.input.addEventListener('input', () => {
    setParam(def.key, parseFloat(def.input.value));
  });
}

function syncLayerUI() {
  let n = 0;
  for (const def of LAYER_DEFS) {
    const on = layers[def.key];
    def.input.checked = on;
    def.row.classList.toggle('is-on', on);
    if (on) n += 1;
  }
  layerCountEl.textContent = `${n} / 10 层`;
}

function syncSliderUI() {
  for (const def of SLIDER_DEFS) {
    def.input.value = String(params[def.key]);
    def.output.textContent = def.fmt(params[def.key]);
  }
}

let toastTimer = 0;
function showToast(msg) {
  toastEl.textContent = msg;
  toastEl.classList.add('is-visible');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toastEl.classList.remove('is-visible'), 1600);
}

function setLayer(key, on, opts = {}) {
  if (!(key in layers)) return;
  layers[key] = Boolean(on);
  syncLayerUI();
  applyLighting();
  if (opts.toast) {
    const def = LAYER_DEFS.find((d) => d.key === key);
    showToast(`${def.title} · ${on ? '开' : '关'}`);
  }
}

function setAll(on, opts = {}) {
  for (const def of LAYER_DEFS) layers[def.key] = Boolean(on);
  syncLayerUI();
  applyLighting();
  if (opts.toast) showToast(on ? '十层全开 · 河谷亮起来' : '十层全关 · 只剩基础环境光和顶光');
}

function setParam(key, value, opts = {}) {
  if (!(key in params)) return;
  params[key] = value;
  applyLighting();
  syncSliderUI();
  if (opts.toast) showToast(`${SLIDER_DEFS.find((d) => d.key === key)?.label || key} · ${value}`);
}

function setQuality(value) {
  if (!['high', 'medium', 'low'].includes(value)) return;
  qualitySelect.value = value;
  post.setQuality(value);
  const cfg = post.settings();
  if (value === 'low') showToast('低质量：AO 关闭，辉光降至 1/8 分辨率');
  else showToast(`质量 · ${value === 'high' ? '高' : '中'}${cfg.aoAllowed ? '' : '（AO 关闭）'}`);
}

function reset(opts = {}) {
  Object.assign(params, DEFAULTS.params);
  for (const def of LAYER_DEFS) layers[def.key] = true;
  qualitySelect.value = 'high';
  post.setQuality('high');
  syncLayerUI();
  syncSliderUI();
  applyLighting();
  setCamera('stones', opts.instant !== false);
  if (opts.toast) showToast('已重置 · 十层全开 / 踏脚石机位');
}

document.getElementById('all-off').addEventListener('click', () => setAll(false, { toast: true }));
document.getElementById('all-on').addEventListener('click', () => setAll(true, { toast: true }));
document.getElementById('reset').addEventListener('click', () => reset({ toast: true, instant: false }));
qualitySelect.addEventListener('change', () => setQuality(qualitySelect.value));
document.querySelectorAll('.cam-btn').forEach((btn) => {
  btn.addEventListener('click', () => setCamera(btn.dataset.camera, false));
});

const hideBtn = document.getElementById('hide-ui');
function toggleUI() {
  const hidden = document.body.classList.toggle('ui-hidden');
  hideBtn.textContent = hidden ? '显示界面' : '隐藏界面';
}
hideBtn.addEventListener('click', toggleUI);

window.addEventListener('keydown', (e) => {
  if (e.target && /input|select|textarea/i.test(e.target.tagName)) return;
  switch (e.key.toLowerCase()) {
    case '1': setCamera('stones', false); break;
    case '2': setCamera('bridge', false); break;
    case '3': setCamera('lantern', false); break;
    case 'a': setAll(false, { toast: true }); break;
    case 'f': setAll(true, { toast: true }); break;
    case 'r': reset({ toast: true, instant: false }); break;
    case 'h': toggleUI(); break;
    default: break;
  }
});

syncLayerUI();
syncSliderUI();
setCamera('stones', true);

// ---------- 尺寸 ----------

function onResize() {
  const w = window.innerWidth;
  const h = window.innerHeight;
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
  renderer.setSize(w, h, false);
  camera.aspect = w / h;
  camera.updateProjectionMatrix();
  post.setSize();
}
window.addEventListener('resize', onResize);
onResize();

// ---------- 主循环 ----------

let last = performance.now();
let animTime = 0;
let elapsed = 0;
let frames = 0;
let fpsFrames = 0;
let fpsTimer = 0;
let fpsValue = 0;
let perf = { calls: 0, triangles: 0, points: 0, passes: 0 };

const gpuInfo = (() => {
  const gl = renderer.getContext();
  const ext = gl.getExtension('WEBGL_debug_renderer_info');
  return {
    vendor: ext ? gl.getParameter(ext.UNMASKED_VENDOR_WEBGL) : 'n/a',
    renderer: ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : 'n/a',
    webgl2: renderer.capabilities.isWebGL2,
    hdr: post.hdr,
  };
})();

function loop(now) {
  const dt = Math.min(0.05, Math.max(0, (now - last) / 1000));
  last = now;
  elapsed += dt;

  if (layers.motion) animTime += dt;
  else animTime = 0;

  // 阴影贴图按需刷新：动态时每 3 帧一次，静止时只由参数变化触发
  if (layers.motion && frames % 3 === 0) renderer.shadowMap.needsUpdate = true;

  world.update(animTime, layers.motion);
  updateCamera(dt);
  post.render(scene, camera, layers, { ...params, time: elapsed });

  frames += 1;
  fpsFrames += 1;
  fpsTimer += dt;
  if (fpsTimer >= 0.5) {
    fpsValue = fpsFrames / fpsTimer;
    fpsFrames = 0;
    fpsTimer = 0;
    fpsEl.textContent = `${fpsValue.toFixed(0)} FPS · ${post.sceneCalls ?? 0} dc`;
  }

  perf = {
    calls: post.sceneCalls ?? 0,
    triangles: post.sceneTriangles ?? 0,
    points: post.scenePoints ?? 0,
    passes: post.passCount,
  };
  window.__demo.frames = frames;

  requestAnimationFrame(loop);
}

window.__demo = {
  ready: true,
  frames: 0,
  layers,
  params,
  world,
  renderer,
  scene,
  camera,
  post,
  gpu: gpuInfo,
  getCamera: () => cameraName,
  setLayer,
  setAll,
  setParam,
  setQuality,
  setCamera: (name, instant = true) => setCamera(name, instant),
  reset: () => reset({ toast: false, instant: true }),
  toggleUI,
  showToast,
  getState: () => ({
    layers: { ...layers },
    params: { ...params },
    camera: cameraName,
    quality: post.quality,
    qualityEffective: post.settings(),
    aoEffective: layers.ao && post.settings().aoAllowed,
    perf: { ...perf, fps: Number(fpsValue.toFixed(1)) },
    gpu: gpuInfo,
    frames,
  }),
};

window.__demo.frames = 0;
requestAnimationFrame(loop);
