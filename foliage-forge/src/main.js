import {
  AmbientLight,
  BackSide,
  Box3,
  BufferGeometry,
  CircleGeometry,
  Color,
  CylinderGeometry,
  DepthFormat,
  DepthTexture,
  DirectionalLight,
  DoubleSide,
  Euler,
  FogExp2,
  Float32BufferAttribute,
  Group,
  HemisphereLight,
  IcosahedronGeometry,
  InstancedMesh,
  LinearSRGBColorSpace,
  Matrix4,
  Mesh,
  MeshToonMaterial,
  NearestFilter,
  NoToneMapping,
  OrthographicCamera,
  PCFSoftShadowMap,
  PerspectiveCamera,
  PlaneGeometry,
  Points,
  PointsMaterial,
  RingGeometry,
  Quaternion,
  Scene,
  ShaderMaterial,
  SphereGeometry,
  SRGBColorSpace,
  UnsignedIntType,
  Vector2,
  Vector3,
  WebGLRenderer,
  WebGLRenderTarget,
} from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import {
  CATEGORY_META,
  PARAM_SCHEMA,
  PRESETS,
  buildPlant,
  defaultParams,
  getPreset,
  randomizeSpec,
  sanitizeParams,
} from './generator.js';
import { disposeMaterialSet, gradientMapTexture, updateWind } from './materials.js';
import { bladeGeometry } from './geometry.js';
import { exportGLB, exportJSON, download } from './exporter.js';
import { randomSeed, normalizeSeed } from './rng.js';

const canvas = document.getElementById('view');
const stage = document.getElementById('stage');
const $ = (id) => document.getElementById(id);

const ui = {
  typeTabs: [...document.querySelectorAll('.typeTab')],
  presets: $('presets'),
  presetHint: $('presetHint'),
  seedInput: $('seedInput'),
  paramGroups: $('paramGroups'),
  paramHint: $('paramHint'),
  galleryRows: $('galleryRows'),
  statFps: $('statFps'),
  statTris: $('statTris'),
  statCalls: $('statCalls'),
  statLod: $('statLod'),
  statPlant: $('statPlant'),
  stageTitle: $('stageTitle'),
  stageMeta: $('stageMeta'),
  exportHint: $('exportHint'),
  lodButtons: [...document.querySelectorAll('#lodButtons button')],
  autoLod: $('autoLod'),
  outline: $('btnOutline'),
  rotate: $('btnRotate'),
  toast: $('toast'),
  help: $('helpModal'),
  fallback: $('fallback'),
  fallbackDetail: $('fallbackDetail'),
};

const state = {
  type: 'tree',
  seed: PRESETS.tree[0].seed,
  params: defaultParams('tree'),
  presetIndex: 0,
  presetName: PRESETS.tree[0].name,
  lod: 0,
  autoLod: false,
  outline: true,
  autoRotate: false,
  fps: 0,
  renderInfo: { triangles: 0, calls: 0 },
  rebuildMs: 0,
};
const memory = {};
const gallery = [];

let renderer;
let scene;
let camera;
let controls;
let postScene;
let postCamera;
let postMaterial;
let renderTarget;
let rtSize = new Vector2();
let plant = null;
let sky;
let platform;
let platformTop;
let particles;
let decorationGroup;
let pendingRebuild = false;
let pendingCapture = false;
let isRebuilding = false;
let exporting = false;
let lastAutoLod = 0;
let fpsAccum = 0;
let fpsFrames = 0;
let lastFrame = performance.now();
let toastTimer = 0;
let helpOpen = false;

const PLATFORM_MAT = new MeshToonMaterial({
  color: '#354a35',
  gradientMap: gradientMapTexture(),
});
const PLATFORM_TOP_MAT = new MeshToonMaterial({
  color: '#5a7248',
  gradientMap: gradientMapTexture(),
});

async function init() {
  try {
    renderer = new WebGLRenderer({
      canvas,
      antialias: false,
      alpha: false,
      preserveDrawingBuffer: true,
      powerPreference: 'high-performance',
    });
  } catch (err) {
    showFallback(err);
    return;
  }
  if (!renderer.capabilities.isWebGL2) {
    showFallback(new Error('WebGL2 is not available'));
    return;
  }
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
  renderer.outputColorSpace = SRGBColorSpace;
  renderer.toneMapping = NoToneMapping;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = PCFSoftShadowMap;
  renderer.setClearColor(0x0b1511, 1);

  scene = new Scene();
  scene.fog = new FogExp2(0x0b1511, 0.022);

  camera = new PerspectiveCamera(38, 1, 0.1, 90);
  controls = new OrbitControls(camera, canvas);
  controls.enableDamping = true;
  controls.dampingFactor = 0.07;
  controls.enablePan = false;
  controls.minPolarAngle = 0.12;
  controls.maxPolarAngle = Math.PI * 0.485;
  controls.minDistance = 1.2;
  controls.maxDistance = 26;
  controls.autoRotateSpeed = 0.75;
  controls.addEventListener('change', () => {
    maybeAutoLod(performance.now(), true);
  });

  buildEnvironment();
  buildPostPipeline();
  resize();
  new ResizeObserver(resize).observe(stage);

  setupUI();
  loadPreset(0, { fit: true, capture: false, silent: true });
  resize();
  renderFrame();
  pendingCapture = true;
  window.__foliage.ready = true;
  window.__foliage.version = '1.0.0';
  console.info('[FoliageForge] ready · three r180 · WebGL2');
  requestAnimationFrame(animate);
}

function buildEnvironment() {
  scene.background = new Color(0x0b1511);

  const skyGeo = new SphereGeometry(45, 32, 20);
  const skyMat = new ShaderMaterial({
    side: BackSide,
    depthWrite: false,
    fog: false,
    uniforms: {
      uTop: { value: new Color('#173028') },
      uHorizon: { value: new Color('#5a7854') },
      uBottom: { value: new Color('#203324') },
      uGlow: { value: new Color('#e9c98e') },
      uSunDir: { value: new Vector3(0.5, 0.55, 0.42).normalize() },
    },
    vertexShader: `
      varying vec3 vDir;
      void main() {
        vec4 world = modelMatrix * vec4(position, 1.0);
        vDir = normalize(world.xyz);
        gl_Position = projectionMatrix * viewMatrix * world;
      }
    `,
    fragmentShader: `
      uniform vec3 uTop;
      uniform vec3 uHorizon;
      uniform vec3 uBottom;
      uniform vec3 uGlow;
      uniform vec3 uSunDir;
      varying vec3 vDir;
      void main() {
        vec3 d = normalize(vDir);
        float h = d.y;
        vec3 col = mix(uHorizon, uTop, smoothstep(0.02, 0.62, h));
        col = mix(uBottom, col, smoothstep(-0.28, 0.02, h));
        float sun = pow(max(dot(d, normalize(uSunDir)), 0.0), 26.0);
        col += uGlow * sun * 0.35;
        float band = smoothstep(0.0, 0.08, abs(h - 0.02));
        col *= mix(0.97, 1.0, band);
        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });
  sky = new Mesh(skyGeo, skyMat);
  sky.frustumCulled = false;
  scene.add(sky);

  const ground = new Mesh(
    new CircleGeometry(48, 64),
    new MeshToonMaterial({ color: '#2b4231', gradientMap: gradientMapTexture() })
  );
  ground.rotation.x = -Math.PI / 2;
  ground.position.y = -0.17;
  ground.receiveShadow = true;
  scene.add(ground);

  platform = new Group();
  const base = new Mesh(
    new CylinderGeometry(1, 1.035, 0.16, 48, 1),
    PLATFORM_MAT
  );
  base.position.y = -0.08;
  base.receiveShadow = true;
  base.castShadow = true;
  platform.add(base);
  platformTop = new Mesh(new CircleGeometry(0.985, 48), PLATFORM_TOP_MAT);
  platformTop.rotation.x = -Math.PI / 2;
  platformTop.position.y = 0.003;
  platformTop.receiveShadow = true;
  platform.add(platformTop);
  const platformRim = new Mesh(
    new RingGeometry(0.93, 0.995, 48),
    new MeshToonMaterial({ color: '#3f5438', gradientMap: gradientMapTexture() })
  );
  platformRim.rotation.x = -Math.PI / 2;
  platformRim.position.y = 0.007;
  platformRim.receiveShadow = true;
  platform.add(platformRim);
  scene.add(platform);

  const hemi = new HemisphereLight(0xe3edd5, 0x283522, 1.45);
  const ambient = new AmbientLight(0x6d8163, 0.35);
  scene.add(ambient);
  scene.add(hemi);

  const key = new DirectionalLight(0xffe2b4, 2.1);
  key.position.set(4.2, 7.5, 3.4);
  key.castShadow = true;
  key.shadow.mapSize.set(1024, 1024);
  key.shadow.camera.left = -6;
  key.shadow.camera.right = 6;
  key.shadow.camera.top = 8;
  key.shadow.camera.bottom = -3;
  key.shadow.camera.near = 0.5;
  key.shadow.camera.far = 24;
  key.shadow.bias = -0.00035;
  key.shadow.normalBias = 0.02;
  scene.add(key);

  const fill = new DirectionalLight(0xa9c9e2, 1.05);
  fill.position.set(-4.8, 3.6, 5.2);
  scene.add(fill);

  const rim = new DirectionalLight(0xd9f4a6, 0.55);
  rim.position.set(-1.5, 2.2, 6);
  scene.add(rim);

  buildDecorations();
}

function buildDecorations() {
  decorationGroup = new Group();
  const stoneMat = new MeshToonMaterial({ color: '#565d50', gradientMap: gradientMapTexture() });
  const tuftMat = new MeshToonMaterial({ color: '#6c8a51', gradientMap: gradientMapTexture(), side: DoubleSide });
  const stoneGeo = new IcosahedronGeometry(1, 0);
  const stones = new InstancedMesh(stoneGeo, stoneMat, 30);
  const m = new Matrix4();
  const q = new Quaternion();
  const e = new Vector3();
  for (let i = 0; i < 30; i++) {
    const a = (i / 30) * Math.PI * 2 + Math.random() * 0.5;
    const r = 3.4 + Math.random() * 7.5;
    const s = 0.08 + Math.random() * 0.26;
    e.set(Math.random() * 0.6, Math.random() * Math.PI, Math.random() * 0.6);
    q.setFromEuler(new Euler(e.x, e.y, e.z, 'XYZ'));
    m.compose(
      new Vector3(Math.cos(a) * r, -0.03, Math.sin(a) * r),
      q,
      new Vector3(s, s * (0.5 + Math.random() * 0.4), s)
    );
    stones.setMatrixAt(i, m);
  }
  stones.instanceMatrix.needsUpdate = true;
  stones.receiveShadow = true;
  decorationGroup.add(stones);

  const blade = bladeGeometry(0.12, 1, 3, 0.65);
  const tufts = new InstancedMesh(blade, tuftMat, 240);
  for (let i = 0; i < 240; i++) {
    const a = Math.random() * Math.PI * 2;
    const r = 3.1 + Math.random() * 11;
    q.setFromAxisAngle(new Vector3(0, 1, 0), Math.random() * Math.PI * 2);
    const s = 0.22 + Math.random() * 0.7;
    m.compose(
      new Vector3(Math.cos(a) * r, -0.02, Math.sin(a) * r),
      q,
      new Vector3(s * 0.5, s, s * 0.5)
    );
    tufts.setMatrixAt(i, m);
  }
  tufts.instanceMatrix.needsUpdate = true;
  decorationGroup.add(tufts);

  const reedGeo = bladeGeometry(0.16, 1, 3, 0.85);
  const reedMat = new MeshToonMaterial({ color: '#7d9a5e', gradientMap: gradientMapTexture(), side: DoubleSide });
  const reeds = new InstancedMesh(reedGeo, reedMat, 48);
  for (let i = 0; i < 48; i++) {
    const a = Math.random() * Math.PI * 2;
    const r = 5.2 + Math.random() * 8.5;
    q.setFromAxisAngle(new Vector3(0, 1, 0), Math.random() * Math.PI * 2);
    const s = 0.7 + Math.random() * 1.1;
    m.compose(
      new Vector3(Math.cos(a) * r, -0.02, Math.sin(a) * r),
      q,
      new Vector3(s * 0.45, s, s * 0.45)
    );
    reeds.setMatrixAt(i, m);
  }
  reeds.instanceMatrix.needsUpdate = true;
  decorationGroup.add(reeds);


  scene.add(decorationGroup);

  const count = 95;
  const positions = new Float32Array(count * 3);
  for (let i = 0; i < count; i++) {
    const a = Math.random() * Math.PI * 2;
    const r = Math.random() * 8;
    positions[i * 3] = Math.cos(a) * r;
    positions[i * 3 + 1] = 0.2 + Math.random() * 4.5;
    positions[i * 3 + 2] = Math.sin(a) * r;
  }
  const pGeo = new BufferGeometry();
  pGeo.setAttribute('position', new Float32BufferAttribute(positions, 3));
  const pMat = new PointsMaterial({
    color: 0xf1dfb2,
    size: 0.035,
    transparent: true,
    opacity: 0.55,
    depthWrite: false,
    sizeAttenuation: true,
  });
  particles = new Points(pGeo, pMat);
  particles.name = 'Pollen';
  scene.add(particles);
}

function buildPostPipeline() {
  postScene = new Scene();
  postCamera = new OrthographicCamera(-1, 1, 1, -1, 0, 1);
  postMaterial = new ShaderMaterial({
    depthTest: false,
    depthWrite: false,
    uniforms: {
      tColor: { value: null },
      tDepth: { value: null },
      uResolution: { value: new Vector2(1, 1) },
      uNear: { value: camera.near },
      uFar: { value: camera.far },
      uStrength: { value: 1 },
      uLineColor: { value: new Color('#141d15') },
    },
    vertexShader: `
      varying vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = vec4(position.xy, 0.0, 1.0);
      }
    `,
    fragmentShader: `
      #include <common>
      uniform sampler2D tColor;
      uniform sampler2D tDepth;
      uniform vec2 uResolution;
      uniform float uNear;
      uniform float uFar;
      uniform float uStrength;
      uniform vec3 uLineColor;
      varying vec2 vUv;

      float viewDistance(vec2 uv) {
        float d = texture2D(tDepth, uv).x;
        float z = (uNear * uFar) / ((uFar - uNear) * d - uFar);
        return -z;
      }

      vec3 lin2srgb(vec3 c) {
        vec3 low = c * 12.92;
        vec3 high = 1.055 * pow(max(c, 0.0), vec3(0.4166667)) - 0.055;
        return mix(high, low, step(c, vec3(0.0031308)));
      }

      void main() {
        vec3 col = texture2D(tColor, vUv).rgb;
        if (uStrength > 0.001) {
          vec2 texel = 1.0 / uResolution;
          float c = viewDistance(vUv);
          float l = viewDistance(vUv - vec2(texel.x, 0.0));
          float r = viewDistance(vUv + vec2(texel.x, 0.0));
          float u = viewDistance(vUv + vec2(0.0, texel.y));
          float d = viewDistance(vUv - vec2(0.0, texel.y));
          float ld = viewDistance(vUv - texel * 1.2);
          float rd = viewDistance(vUv + texel * 1.2);
          float lu = viewDistance(vUv + vec2(-texel.x, texel.y) * 1.2);
          float ru = viewDistance(vUv + texel * vec2(1.0, -1.0) * 1.2);
          float diff = (abs(l - c) + abs(r - c) + abs(u - c) + abs(d - c)) * 0.55
            + (abs(ld - c) + abs(rd - c) + abs(lu - c) + abs(ru - c)) * 0.3;
          diff /= max(c, 0.001);
          float edge = smoothstep(0.01, 0.045, diff) * uStrength;
          edge *= 1.0 - smoothstep(22.0, 34.0, c);
          col = mix(col, uLineColor, clamp(edge, 0.0, 0.95));
        }
        vec2 q = vUv - 0.5;
        float vig = smoothstep(0.95, 0.25, length(q) * 1.28);
        col *= mix(0.84, 1.0, vig);
        float dither = fract(sin(dot(vUv * uResolution, vec2(12.9898, 78.233))) * 43758.5453);
        col += (dither - 0.5) / 255.0;
        col *= 1.1;
        gl_FragColor = vec4(lin2srgb(max(col, 0.0)), 1.0);
      }
    `,
  });
  const quad = new Mesh(new PlaneGeometry(2, 2), postMaterial);
  quad.frustumCulled = false;
  postScene.add(quad);
}

function createRenderTarget(w, h) {
  if (renderTarget) {
    if (renderTarget.depthTexture) renderTarget.depthTexture.dispose();
    renderTarget.dispose();
  }
  const depthTexture = new DepthTexture(w, h);
  depthTexture.format = DepthFormat;
  depthTexture.type = UnsignedIntType;
  depthTexture.minFilter = NearestFilter;
  depthTexture.magFilter = NearestFilter;
  renderTarget = new WebGLRenderTarget(w, h, {
    depthTexture,
    depthBuffer: true,
    stencilBuffer: false,
    samples: 0,
  });
  renderTarget.texture.colorSpace = LinearSRGBColorSpace;
  rtSize.set(w, h);
  postMaterial.uniforms.uResolution.value.set(w, h);
  postMaterial.uniforms.tColor.value = renderTarget.texture;
  postMaterial.uniforms.tDepth.value = renderTarget.depthTexture;
  postMaterial.uniforms.uNear.value = camera.near;
  postMaterial.uniforms.uFar.value = camera.far;
}

function resize() {
  if (!renderer) return;
  const w = Math.max(1, stage.clientWidth);
  const h = Math.max(1, stage.clientHeight);
  renderer.setSize(w, h, false);
  camera.aspect = w / h;
  camera.updateProjectionMatrix();
  const size = renderer.getDrawingBufferSize(new Vector2());
  if (!renderTarget || size.x !== rtSize.x || size.y !== rtSize.y) {
    createRenderTarget(size.x, size.y);
  }
}

function renderFrame() {
  if (!renderer || !plant) return;
  renderer.info.autoReset = false;
  renderer.info.reset();
  renderer.setRenderTarget(renderTarget);
  renderer.render(scene, camera);
  const info = renderer.info.render;
  state.renderInfo = { triangles: info.triangles, calls: info.calls };
  renderer.setRenderTarget(null);
  postMaterial.uniforms.tColor.value = renderTarget.texture;
  postMaterial.uniforms.tDepth.value = renderTarget.depthTexture;
  postMaterial.uniforms.uNear.value = camera.near;
  postMaterial.uniforms.uFar.value = camera.far;
  postMaterial.uniforms.uStrength.value = state.outline ? 1 : 0;
  renderer.render(postScene, postCamera);
}

function animate(now) {
  requestAnimationFrame(animate);
  const dt = Math.min(0.05, (now - lastFrame) / 1000);
  lastFrame = now;
  updateWind(now / 1000);
  if (particles) {
    particles.rotation.y += dt * 0.018;
    particles.position.y = Math.sin(now / 3200) * 0.05;
  }
  if (controls) controls.update();
  maybeAutoLod(now, false);
  renderFrame();
  if (pendingCapture) {
    pendingCapture = false;
    captureGallery();
  }
  fpsAccum += dt;
  fpsFrames++;
  if (fpsAccum >= 0.5) {
    state.fps = Math.round(fpsFrames / fpsAccum);
    ui.statFps.textContent = String(state.fps);
    fpsAccum = 0;
    fpsFrames = 0;
  }
}

// ---------------------------------------------------------------------------
// scene / plant lifecycle

function disposePlant() {
  if (!plant) return;
  scene.remove(plant.group);
  plant.group.traverse((obj) => {
    if (obj.isMesh) obj.geometry.dispose();
  });
  disposeMaterialSet(plant.materials);
  plant = null;
}

function rebuild({ fit = false, capture = false } = {}) {
  if (!renderer || isRebuilding) return;
  isRebuilding = true;
  const t0 = performance.now();
  disposePlant();
  plant = buildPlant(state.type, state.params, state.seed, state.lod);
  scene.add(plant.group);
  updateStageScale();
  if (fit) fitView();
  state.stats = plant.stats;
  state.bounds = plant.bounds;
  ui.statTris.textContent = plant.stats.triangles.toLocaleString('en-US');
  ui.statCalls.textContent = String(plant.stats.meshes);
  ui.statLod.textContent = `LOD${state.lod}`;
  ui.statPlant.textContent = `${plant.bounds.height.toFixed(2)} m`;
  updateStageMeta();
  updateLodButtons();
  ui.exportHint.textContent = `LOD${state.lod} · 米制`;
  saveMemory();
  renderFrame();
  state.rebuildMs = Math.round((performance.now() - t0) * 10) / 10;
  isRebuilding = false;
  if (capture) {
    pendingCapture = true;
    captureGallery();
    pendingCapture = false;
  }
}

function updateStageScale() {
  if (!plant) return;
  const width = Math.max(0.8, plant.bounds.width);
  const radius = Math.max(1.35, width * 0.56 + 0.62);
  platform.scale.set(radius, 1, radius);
}

function fitView() {
  if (!plant) return;
  const h = Math.max(0.6, plant.bounds.height);
  const w = Math.max(0.7, plant.bounds.width);
  const target = new Vector3(0, h * 0.48, 0);
  const fov = camera.fov * Math.PI / 180;
  const distV = (h * 0.62) / Math.tan(fov / 2);
  const distH = (w * 0.72) / (Math.tan(fov / 2) * Math.max(0.4, camera.aspect));
  const dist = Math.max(2.1, Math.min(20, Math.max(distV, distH) * 1.3));
  controls.target.copy(target);
  const az = 0.62;
  const el = 0.25;
  camera.position.set(
    Math.sin(az) * Math.cos(el),
    Math.sin(el),
    Math.cos(az) * Math.cos(el)
  ).multiplyScalar(dist).add(target);
  controls.minDistance = Math.max(0.9, dist * 0.32);
  controls.maxDistance = Math.max(9, dist * 3.2);
  controls.update();
}

function maybeAutoLod(now, force) {
  if (!state.autoLod || !plant) return;
  if (!force && now - lastAutoLod < 260) return;
  lastAutoLod = now;
  const dist = camera.position.distanceTo(controls.target);
  const ratio = dist / Math.max(0.7, plant.bounds.height);
  let next = 0;
  if (ratio > 6.4) next = 2;
  else if (ratio > 3.4) next = 1;
  if (next !== state.lod) {
    state.lod = next;
    rebuild({ fit: false, capture: false });
  }
}

// ---------------------------------------------------------------------------
// UI

function setupUI() {
  for (const tab of ui.typeTabs) {
    tab.addEventListener('click', () => switchType(tab.dataset.type));
  }
  $('btnSeed').addEventListener('click', () => {
    state.seed = randomSeed();
    state.presetIndex = -1;
    state.presetName = '自定义';
    ui.seedInput.value = String(state.seed);
    refreshPresetChips();
    rebuild({ fit: false, capture: true });
  });
  ui.seedInput.addEventListener('change', () => {
    state.seed = normalizeSeed(ui.seedInput.value);
    ui.seedInput.value = String(state.seed);
    state.presetIndex = -1;
    state.presetName = '自定义';
    refreshPresetChips();
    rebuild({ fit: false, capture: false });
  });
  $('btnGenerate').addEventListener('click', () => rebuild({ fit: true, capture: true }));
  $('btnRandom').addEventListener('click', randomizeCurrent);
  $('btnReset').addEventListener('click', () => loadPreset(0, { fit: true, capture: true }));
  $('btnGlbMerged').addEventListener('click', () => doExport('merged'));
  $('btnGlbParts').addEventListener('click', () => doExport('parts'));
  $('btnJson').addEventListener('click', doExportJSON);
  $('btnOutline').addEventListener('click', () => {
    state.outline = !state.outline;
    ui.outline.classList.toggle('on', state.outline);
    toast(state.outline ? '描边已开启' : '描边已关闭');
  });
  $('btnRotate').addEventListener('click', () => {
    state.autoRotate = !state.autoRotate;
    controls.autoRotate = state.autoRotate;
    ui.rotate.classList.toggle('on', state.autoRotate);
  });
  $('btnResetView').addEventListener('click', () => {
    fitView();
    toast('视角已复位');
  });
  for (const btn of ui.lodButtons) {
    btn.addEventListener('click', () => {
      state.autoLod = false;
      ui.autoLod.checked = false;
      state.lod = Number(btn.dataset.lod);
      rebuild({ fit: false, capture: false });
    });
  }
  ui.autoLod.addEventListener('change', () => {
    state.autoLod = ui.autoLod.checked;
    if (state.autoLod) maybeAutoLod(performance.now(), true);
  });
  $('btnClearGallery').addEventListener('click', clearGallery);
  $('btnCleanGallery').addEventListener('click', clearGallery);
  $('btnHelp').addEventListener('click', () => {
    helpOpen = true;
    ui.help.classList.remove('hidden');
  });
  $('btnCloseHelp').addEventListener('click', () => {
    helpOpen = false;
    ui.help.classList.add('hidden');
  });
  ui.help.addEventListener('click', (e) => {
    if (e.target === ui.help) {
      helpOpen = false;
      ui.help.classList.add('hidden');
    }
  });
  document.addEventListener('keydown', (e) => {
    if (e.target instanceof HTMLInputElement || e.target instanceof HTMLSelectElement) return;
    if (e.key === 'r' || e.key === 'R') randomizeCurrent();
    if (e.key === 'g' || e.key === 'G') rebuild({ fit: true, capture: true });
    if (e.key === 'Escape' && helpOpen) {
      helpOpen = false;
      ui.help.classList.add('hidden');
    }
  });
  document.addEventListener('visibilitychange', () => {
    lastFrame = performance.now();
  });
  buildPresets();
  buildParamUI();
  syncControls();
  buildGalleryUI();
}

function switchType(type) {
  if (!CATEGORY_META[type] || type === state.type) return;
  saveMemory();
  state.type = type;
  const saved = memory[type];
  if (saved) {
    state.seed = saved.seed;
    state.params = sanitizeParams(type, saved.params);
    state.presetIndex = saved.presetIndex;
    state.presetName = saved.presetName;
  } else {
    const preset = getPreset(type, 0);
    state.seed = preset.seed;
    state.params = preset.params;
    state.presetIndex = 0;
    state.presetName = preset.name;
  }
  state.lod = 0;
  for (const tab of ui.typeTabs) tab.classList.toggle('is-on', tab.dataset.type === type);
  buildPresets();
  buildParamUI();
  syncControls();
  rebuild({ fit: true, capture: true });
}

function loadPreset(index, { fit = false, capture = false, silent = false } = {}) {
  const preset = getPreset(state.type, index);
  state.seed = preset.seed;
  state.params = preset.params;
  state.presetIndex = index;
  state.presetName = preset.name;
  ui.seedInput.value = String(state.seed);
  refreshPresetChips();
  buildParamUI();
  updateStageMeta();
  rebuild({ fit, capture });
  if (!silent) toast(`已载入预设「${preset.name}」`);
}

function randomizeCurrent() {
  const seed = randomSeed();
  const spec = randomizeSpec(state.type, seed);
  state.seed = spec.seed;
  state.params = spec.params;
  state.presetIndex = -1;
  state.presetName = '随机';
  ui.seedInput.value = String(state.seed);
  refreshPresetChips();
  buildParamUI();
  syncControls();
  rebuild({ fit: true, capture: true });
  toast(`随机生成 · seed ${state.seed}`);
}

function restoreGallery(entry) {
  saveMemory();
  state.type = entry.type;
  state.seed = entry.seed;
  state.params = sanitizeParams(entry.type, entry.params);
  state.presetIndex = entry.presetIndex;
  state.presetName = entry.presetName;
  state.lod = 0;
  for (const tab of ui.typeTabs) tab.classList.toggle('is-on', tab.dataset.type === entry.type);
  buildPresets();
  buildParamUI();
  syncControls();
  rebuild({ fit: true, capture: false });
  toast(`已恢复画廊 · seed ${entry.seed}`);
}

function saveMemory() {
  memory[state.type] = {
    seed: state.seed,
    params: { ...state.params },
    presetIndex: state.presetIndex,
    presetName: state.presetName,
  };
}

function markCustom() {
  if (state.presetIndex !== -1) {
    state.presetIndex = -1;
    state.presetName = state.presetName === '随机' ? '随机' : '自定义';
    refreshPresetChips();
  }
  updateStageMeta();
}

function buildPresets() {
  ui.presets.innerHTML = '';
  PRESETS[state.type].forEach((preset, index) => {
    const btn = document.createElement('button');
    btn.className = 'preset';
    btn.textContent = preset.name;
    btn.title = `seed ${preset.seed}`;
    btn.addEventListener('click', () => loadPreset(index, { fit: true, capture: true }));
    ui.presets.appendChild(btn);
  });
  ui.presetHint.textContent = `${PRESETS[state.type].length} 个预设 + 随机 seed`;
  refreshPresetChips();
}

function refreshPresetChips() {
  [...ui.presets.querySelectorAll('.preset')].forEach((btn, index) => {
    btn.classList.toggle('is-on', index === state.presetIndex);
  });
}

function formatValue(def, value) {
  if (def.kind === 'color') return value;
  if (def.unit) {
    const decimals = def.step < 0.01 ? 3 : def.step < 0.1 ? 2 : 0;
    return `${Number(value).toFixed(decimals)}${def.unit}`;
  }
  if (def.max === 1 && def.step <= 0.01) return `${Math.round(value * 100)}%`;
  return String(Math.round(value));
}

function buildParamUI() {
  ui.paramGroups.innerHTML = '';
  const groups = new Map();
  for (const def of PARAM_SCHEMA[state.type]) {
    if (!groups.has(def.group)) {
      const g = document.createElement('div');
      g.className = 'paramGroup';
      const title = document.createElement('div');
      title.className = 'paramGroupTitle';
      title.textContent = def.group;
      g.appendChild(title);
      groups.set(def.group, g);
      ui.paramGroups.appendChild(g);
    }
    const container = groups.get(def.group);
    if (def.kind === 'range') {
      const row = document.createElement('div');
      row.className = 'paramRow';
      row.dataset.key = def.key;
      const top = document.createElement('div');
      top.className = 'paramTop';
      const label = document.createElement('label');
      label.textContent = def.label;
      label.htmlFor = `param-${def.key}`;
      const value = document.createElement('span');
      value.className = 'paramVal';
      value.textContent = formatValue(def, state.params[def.key]);
      top.append(label, value);
      const input = document.createElement('input');
      input.type = 'range';
      input.id = `param-${def.key}`;
      input.min = String(def.min);
      input.max = String(def.max);
      input.step = String(def.step);
      input.value = String(state.params[def.key]);
      const setPct = () => {
        const pct = ((Number(input.value) - def.min) / (def.max - def.min)) * 100;
        input.style.setProperty('--pct', `${pct}%`);
      };
      setPct();
      input.addEventListener('input', () => {
        state.params[def.key] = Number(input.value);
        value.textContent = formatValue(def, state.params[def.key]);
        setPct();
        markCustom();
        scheduleRebuild();
      });
      row.append(top, input);
      container.appendChild(row);
    } else if (def.kind === 'color') {
      const row = document.createElement('div');
      row.className = 'colorRow';
      row.dataset.key = def.key;
      const label = document.createElement('label');
      label.textContent = def.label;
      label.htmlFor = `param-${def.key}`;
      const input = document.createElement('input');
      input.type = 'color';
      input.id = `param-${def.key}`;
      input.value = state.params[def.key];
      input.addEventListener('input', () => {
        state.params[def.key] = input.value;
        markCustom();
        scheduleRebuild();
      });
      row.append(label, input);
      container.appendChild(row);
    } else if (def.kind === 'select') {
      const row = document.createElement('div');
      row.className = 'colorRow';
      row.dataset.key = def.key;
      const label = document.createElement('label');
      label.textContent = def.label;
      label.htmlFor = `param-${def.key}`;
      const select = document.createElement('select');
      select.id = `param-${def.key}`;
      for (const [value, text] of def.options) {
        const option = document.createElement('option');
        option.value = value;
        option.textContent = text;
        select.appendChild(option);
      }
      select.value = state.params[def.key];
      select.addEventListener('change', () => {
        state.params[def.key] = select.value;
        if (def.key === 'style') {
          if (select.value === 'grass') {
            if (state.params.culms < 30) state.params.culms = 82;
            if (state.params.height > 2.3) state.params.height = 1.7;
          } else {
            if (state.params.culms > 24) state.params.culms = 7;
            if (state.params.height > 3.3) state.params.height = 2.4;
          }
          markCustom();
          buildParamUI();
          scheduleRebuild();
          return;
        }
        markCustom();
        scheduleRebuild();
      });
      row.append(label, select);
      container.appendChild(row);
    }
    if (state.type === 'bamboo' && def.key === 'nodes' && state.params.style === 'grass') {
      const row = container.querySelector('[data-key="nodes"]');
      if (row) row.style.display = 'none';
    }
  }
}

function scheduleRebuild() {
  if (pendingRebuild) return;
  pendingRebuild = true;
  requestAnimationFrame(() => {
    pendingRebuild = false;
    rebuild({ fit: false, capture: false });
  });
}

function syncControls() {
  ui.seedInput.value = String(state.seed);
  for (const tab of ui.typeTabs) tab.classList.toggle('is-on', tab.dataset.type === state.type);
  ui.autoLod.checked = state.autoLod;
  ui.outline.classList.toggle('on', state.outline);
  ui.rotate.classList.toggle('on', state.autoRotate);
  updateStageMeta();
  updateLodButtons();
}

function updateLodButtons() {
  for (const btn of ui.lodButtons) {
    btn.classList.toggle('is-on', Number(btn.dataset.lod) === state.lod);
  }
  ui.statLod.textContent = `LOD${state.lod}`;
}

function updateStageMeta() {
  ui.stageTitle.textContent = state.presetName;
  const bounds = plant?.bounds;
  const h = bounds ? ` · ${bounds.height.toFixed(2)} m` : '';
  ui.stageMeta.textContent = `seed ${state.seed} · ${CATEGORY_META[state.type].label} · LOD${state.lod}${h}`;
}

// ---------------------------------------------------------------------------
// gallery

function thumbnailData() {
  const off = document.createElement('canvas');
  off.width = 320;
  off.height = 240;
  const ctx = off.getContext('2d');
  const src = canvas;
  const sw = src.width;
  const sh = src.height;
  const targetAspect = off.width / off.height;
  const srcAspect = sw / sh;
  let sx = 0, sy = 0, sW = sw, sH = sh;
  if (srcAspect > targetAspect) {
    sW = sh * targetAspect;
    sx = (sw - sW) / 2;
  } else {
    sH = sw / targetAspect;
    sy = (sh - sH) / 2;
  }
  ctx.drawImage(src, sx, sy, sW, sH, 0, 0, off.width, off.height);
  return off.toDataURL('image/jpeg', 0.72);
}

function captureGallery() {
  if (!plant) return;
  let dataUrl;
  try {
    dataUrl = thumbnailData();
  } catch {
    return;
  }
  gallery.unshift({
    id: `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
    dataUrl,
    type: state.type,
    seed: state.seed,
    params: { ...state.params },
    presetIndex: state.presetIndex,
    presetName: state.presetName,
  });
  if (gallery.length > 9) gallery.length = 9;
  buildGalleryUI();
}

function buildGalleryUI() {
  ui.galleryRows.innerHTML = '';
  if (gallery.length === 0) {
    const empty = document.createElement('div');
    empty.className = 'galleryEmpty';
    empty.textContent = '点击「生成」留下缩略图';
    ui.galleryRows.appendChild(empty);
    return;
  }
  for (const entry of gallery) {
    const btn = document.createElement('button');
    btn.className = 'thumb';
    btn.title = `${entry.presetName} · seed ${entry.seed}`;
    const img = document.createElement('img');
    img.src = entry.dataUrl;
    img.alt = `${CATEGORY_META[entry.type].label} seed ${entry.seed}`;
    const cap = document.createElement('span');
    cap.textContent = `${CATEGORY_META[entry.type].short} ${entry.seed}`;
    btn.append(img, cap);
    btn.addEventListener('click', () => restoreGallery(entry));
    ui.galleryRows.appendChild(btn);
  }
}

function clearGallery() {
  gallery.length = 0;
  buildGalleryUI();
  toast('画廊已清空');
}

// ---------------------------------------------------------------------------
// export

async function doExport(mode) {
  if (!plant || exporting) return;
  exporting = true;
  const buttons = [$('btnGlbMerged'), $('btnGlbParts')];
  buttons.forEach((b) => { b.disabled = true; });
  const label = mode === 'merged' ? '合并' : '分部件';
  try {
    const { buffer } = await exportGLB(plant.group, mode);
    const name = `foliage-${state.type}-${state.seed}-lod${state.lod}-${mode}.glb`;
    download(buffer, name, 'model/gltf-binary');
    toast(`已导出 GLB（${label}）· ${(buffer.byteLength / 1024).toFixed(1)} KB`);
    return { buffer, name };
  } catch (err) {
    console.warn('[FoliageForge] GLB export failed', err);
    toast('GLB 导出失败，请查看控制台', true);
    return null;
  } finally {
    buttons.forEach((b) => { b.disabled = false; });
    exporting = false;
  }
}

function doExportJSON() {
  if (!plant) return;
  const text = exportJSON({
    type: state.type,
    presetName: state.presetName,
    seed: state.seed,
    lod: state.lod,
    params: state.params,
    stats: {
      triangles: plant.stats.triangles,
      meshes: plant.stats.meshes,
      bounds: plant.bounds,
    },
  });
  download(text, `foliage-${state.type}-${state.seed}.json`, 'application/json');
  toast('已导出 JSON + seed');
}

function toast(message, isError = false) {
  ui.toast.textContent = message;
  ui.toast.classList.toggle('err', !!isError);
  ui.toast.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => ui.toast.classList.remove('show'), 2200);
}

function showFallback(err) {
  console.warn('[FoliageForge] WebGL2 unavailable:', err?.message || err);
  ui.fallback.classList.remove('hidden');
  ui.fallbackDetail.textContent = err?.message ? `技术信息：${err.message}` : '';
  window.__foliage = window.__foliage || {};
  window.__foliage.ready = false;
  window.__foliage.webgl2 = false;
}

// ---------------------------------------------------------------------------
// test / integration API

window.__foliage = {
  ready: false,
  version: '1.0.0',
  getState: () => ({
    type: state.type,
    seed: state.seed,
    params: { ...state.params },
    presetIndex: state.presetIndex,
    presetName: state.presetName,
    lod: state.lod,
    autoLod: state.autoLod,
    outline: state.outline,
    autoRotate: state.autoRotate,
    fps: state.fps,
    stats: state.stats,
    bounds: state.bounds,
    renderInfo: state.renderInfo,
    rebuildMs: state.rebuildMs,
    galleryCount: gallery.length,
  }),
  getStats: () => ({
    plant: state.stats ? { ...state.stats } : null,
    bounds: state.bounds,
    fps: state.fps,
    render: { ...state.renderInfo },
    rebuildMs: state.rebuildMs,
    galleryCount: gallery.length,
  }),
  setType: (type) => switchType(type),
  setPreset: (index) => loadPreset(index, { fit: true, capture: true }),
  setParam: (key, value) => {
    state.params[key] = value;
    state.params = sanitizeParams(state.type, state.params);
    markCustom();
    const input = document.getElementById(`param-${key}`);
    if (input) {
      input.value = String(state.params[key]);
      input.dispatchEvent(new Event(input.tagName === 'SELECT' ? 'change' : 'input', { bubbles: true }));
    } else {
      buildParamUI();
      rebuild({ fit: false, capture: false });
    }
    return state.params[key];
  },
  setSeed: (seed) => {
    state.seed = normalizeSeed(seed);
    state.presetIndex = -1;
    state.presetName = '自定义';
    ui.seedInput.value = String(state.seed);
    refreshPresetChips();
    rebuild({ fit: false, capture: false });
    return state.seed;
  },
  generate: () => {
    rebuild({ fit: true, capture: true });
    return true;
  },
  randomize: () => {
    randomizeCurrent();
    return state.seed;
  },
  setLod: (lod) => {
    state.autoLod = false;
    ui.autoLod.checked = false;
    state.lod = Math.max(0, Math.min(2, Number(lod) | 0));
    rebuild({ fit: false, capture: false });
    return state.lod;
  },
  setAutoLod: (on) => {
    state.autoLod = !!on;
    ui.autoLod.checked = state.autoLod;
    if (state.autoLod) maybeAutoLod(performance.now(), true);
    return state.autoLod;
  },
  setOutline: (on) => {
    state.outline = !!on;
    ui.outline.classList.toggle('on', state.outline);
  },
  setAutoRotate: (on) => {
    state.autoRotate = !!on;
    controls.autoRotate = state.autoRotate;
    ui.rotate.classList.toggle('on', state.autoRotate);
  },
  setCamera: (azimuth, elevation, distance) => {
    const target = controls.target.clone();
    const dist = Math.max(1, Number(distance) || 6);
    camera.position.set(
      Math.sin(azimuth) * Math.cos(elevation),
      Math.sin(elevation),
      Math.cos(azimuth) * Math.cos(elevation)
    ).multiplyScalar(dist).add(target);
    controls.update();
  },
  fitView: () => fitView(),
  exportGLB: async (mode = 'merged') => {
    const out = await doExport(mode);
    if (!out) throw new Error('GLB export failed');
    return {
      mode,
      bytes: out.buffer.byteLength,
      name: out.name,
      type: state.type,
      seed: state.seed,
      lod: state.lod,
      stats: state.stats,
    };
  },
  exportJSON: () => {
    doExportJSON();
    return true;
  },
  clearGallery,
  getGallery: () => gallery.map((g) => ({
    type: g.type, seed: g.seed, presetName: g.presetName,
  })),
  snapshotCanvas: () => canvas.toDataURL('image/png'),
  getParts: () => (plant ? plant.group.children.map((m) => {
    const pos = m.geometry?.getAttribute('position');
    const box = new Box3().setFromObject(m);
    return {
      name: m.name,
      triangles: pos ? Math.round((m.geometry.index ? m.geometry.index.count : pos.count) / 3) : 0,
      min: box.min.toArray().map((v) => +v.toFixed(2)),
      max: box.max.toArray().map((v) => +v.toFixed(2)),
    };
  }) : []),
  setPartVisibility: (pattern, visible) => {
    if (!plant) return;
    plant.group.traverse((m) => { if (m.isMesh && m.name.includes(pattern)) m.visible = !!visible; });
    renderFrame();
  },
  getRenderer: () => {
    const gl = renderer?.getContext?.();
    if (!gl) return { webgl2: false };
    const ext = gl.getExtension('WEBGL_debug_renderer_info');
    return {
      webgl2: !!renderer.capabilities.isWebGL2,
      vendor: ext ? gl.getParameter(ext.UNMASKED_VENDOR_WEBGL) : gl.getParameter(gl.VENDOR),
      renderer: ext ? gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER),
      pixelRatio: renderer.getPixelRatio(),
      size: { width: canvas.width, height: canvas.height },
    };
  },
  toast,
};

init().catch((err) => {
  showFallback(err);
});
