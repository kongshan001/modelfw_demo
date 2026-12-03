// 微光沙盘 · Three.js 视图：低分辨率 RT + 调色板后处理 + 程序化沙盘
import * as THREE from 'three';
import {
  GRID, HALF, TOWERS, ENEMIES, towerStats, cellToWorld
} from './data.js';
import {
  makeMaterials, makeDecoration, makeGrass, makeTower, makeEnemy,
  makeBeacon, makeGate, makeLantern, makeProjectile, mergeParts, box
} from './models.js';

THREE.ColorManagement.enabled = false;

const QUALITY = {
  low: { w: 480, h: 270, label: '流畅 480×270' },
  standard: { w: 640, h: 360, label: '标准 640×360' },
  high: { w: 960, h: 540, label: '清晰 960×540' }
};

const PALETTE_COUNT = 20;

function makePostShader() {
  return new THREE.ShaderMaterial({
    uniforms: {
      uScene: { value: null },
      uResolution: { value: new THREE.Vector2(640, 360) },
      uPalette: { value: Array.from({ length: PALETTE_COUNT }, () => new THREE.Color(0, 0, 0)) },
      uPaletteMix: { value: 0.82 },
      uDither: { value: 0.09 },
      uGrain: { value: 0.035 },
      uVignette: { value: 0.36 },
      uTilt: { value: 0.35 },
      uTime: { value: 0 }
    },
    vertexShader: /* glsl */`
      varying vec2 vUv;
      void main() {
        vUv = uv;
        gl_Position = vec4(position.xy, 0.0, 1.0);
      }
    `,
    fragmentShader: /* glsl */`
      precision highp float;
      uniform sampler2D uScene;
      uniform vec2 uResolution;
      uniform vec3 uPalette[${PALETTE_COUNT}];
      uniform float uPaletteMix;
      uniform float uDither;
      uniform float uGrain;
      uniform float uVignette;
      uniform float uTilt;
      uniform float uTime;
      varying vec2 vUv;

      float b2(vec2 q) {
        return mod(q.x * 2.0 + q.y * 3.0, 4.0);
      }
      float bayer4(vec2 p) {
        vec2 q = mod(p, 4.0);
        float lo = b2(mod(q, 2.0));
        float hi = b2(floor(q * 0.5));
        return (lo * 4.0 + hi) / 16.0 - 0.5;
      }

      float hash(vec2 p) {
        p = fract(p * vec2(443.897, 441.423));
        p += dot(p, p.yx + 19.19);
        return fract((p.x + p.y) * p.x);
      }

      vec3 nearestPalette(vec3 c) {
        float best = 1e9;
        vec3 outColor = c;
        for (int i = 0; i < ${PALETTE_COUNT}; i++) {
          vec3 d = c - uPalette[i];
          float dd = dot(d, d);
          if (dd < best) { best = dd; outColor = uPalette[i]; }
        }
        return outColor;
      }

      void main() {
        vec2 px = vUv * uResolution;
        float mini = smoothstep(0.12, 0.52, abs(vUv.y - 0.5));
        vec2 texel = 1.0 / uResolution;
        vec3 c = texture2D(uScene, vUv).rgb;
        if (mini > 0.01) {
          vec3 blur = vec3(0.0);
          blur += texture2D(uScene, vUv + vec2(texel.x, 0.0)).rgb;
          blur += texture2D(uScene, vUv - vec2(texel.x, 0.0)).rgb;
          blur += texture2D(uScene, vUv + vec2(0.0, texel.y)).rgb;
          blur += texture2D(uScene, vUv - vec2(0.0, texel.y)).rgb;
          c = mix(c, blur * 0.25, mini * uTilt);
        }
        float d = bayer4(px) * uDither;
        c += vec3(d);
        c += (hash(px + fract(uTime) * 17.0) - 0.5) * uGrain;
        vec2 v = vUv - 0.5;
        c *= 1.0 - dot(v, v) * uVignette * 2.4;
        c = clamp(c, 0.0, 1.0);
        c = mix(c, nearestPalette(c), uPaletteMix);
        gl_FragColor = vec4(c, 1.0);
      }
    `,
    depthTest: false,
    depthWrite: false,
    toneMapped: false
  });
}

export class WorldView {
  constructor(canvas) {
    this.canvas = canvas;
    this.materials = makeMaterials();
    this.renderer = new THREE.WebGLRenderer({
      canvas, antialias: false, powerPreference: 'high-performance', alpha: false
    });
    this.renderer.setPixelRatio(1);
    this.renderer.autoClear = true;
    this.renderer.outputColorSpace = THREE.LinearSRGBColorSpace;
    this.renderer.toneMapping = THREE.NoToneMapping;
    this.scene = new THREE.Scene();
    this.camera = new THREE.OrthographicCamera(-10, 10, 10, -10, 0.1, 120);
    this.quality = 'standard';
    this.renderW = QUALITY.standard.w;
    this.renderH = QUALITY.standard.h;
    this.rt = new THREE.WebGLRenderTarget(this.renderW, this.renderH, {
      minFilter: THREE.NearestFilter,
      magFilter: THREE.NearestFilter,
      depthBuffer: true
    });
    this.postScene = new THREE.Scene();
    this.postCamera = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
    this.postMat = makePostShader();
    this.postMat.uniforms.uScene.value = this.rt.texture;
    this.postQuad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), this.postMat);
    this.postScene.add(this.postQuad);

    this.worldGroup = new THREE.Group();
    this.scene.add(this.worldGroup);
    this.disposables = [];
    this.time = 0;
    this.menuMode = false;
    this.map = null;
    this.palette = null;
    this.lastSceneCalls = 0;
    this.lastSceneTris = 0;

    this.cam = { yaw: Math.PI * 0.25, pitch: 0.98, zoom: 11.9, target: new THREE.Vector3(0, -0.5, 0) };
    this.defaultCam = { yaw: Math.PI * 0.25, pitch: 0.99, zoom: 11.9, target: new THREE.Vector3(0, -0.45, 0) };

    this.lights = [];
    this.towerViews = new Map();
    this.enemyViews = new Map();
    this.towerGeoCache = new Map();
    this.enemyGeoCache = new Map();
    this.projectilePool = new Map();
    this.rings = [];
    this.sparks = [];
    this.elapsed = 0;
    this.beacon = null;
    this.beaconLight = null;
    this.ambient = null;
    this.shadowInst = null;
    this.hpBg = null;
    this.hpFill = null;
    this.selection = null;
    this.hoverOutline = null;
    this.ghost = null;
    this.buildType = null;
    this.hoverCell = null;

    this.wingGeo = mergeParts([box(0.42, 0.02, 0.24, 0.24, 0, 0, 0xb9a7df)]);
    this.setupCommon();
    this.resizeCanvas();
  }

  setupCommon() {
    const ambient = new THREE.AmbientLight(0xffffff, 0.12);
    this.scene.add(ambient);
    this.hemi = new THREE.HemisphereLight(0x9fb8d8, 0x2a2418, 1.0);
    this.scene.add(this.hemi);
    this.key = new THREE.DirectionalLight(0xffd9a0, 2.8);
    this.key.position.set(9, 16, 7);
    this.scene.add(this.key);
    this.key.target.position.set(0, 0, 0);
    this.scene.add(this.key.target);
    this.fill = new THREE.DirectionalLight(0x8fb8ff, 0.9);
    this.fill.position.set(-10, 9, -8);
    this.scene.add(this.fill);

    const ringGeo = new THREE.RingGeometry(0.965, 1.0, 56);
    ringGeo.rotateX(-Math.PI / 2);
    this.rangeGeo = ringGeo;
    this.selection = new THREE.Mesh(ringGeo, this.materials.ringSel);
    this.selection.visible = false;
    this.scene.add(this.selection);

    const outlineGeo = new THREE.EdgesGeometry(new THREE.BoxGeometry(0.98, 0.14, 0.98));
    this.hoverOutline = new THREE.LineSegments(outlineGeo, new THREE.LineBasicMaterial({
      color: 0xffe0a8, transparent: true, opacity: 0.9
    }));
    this.hoverOutline.visible = false;
    this.scene.add(this.hoverOutline);

    // 敌人血条：背景 + 填充（实例化、面向相机）
    const bgGeo = new THREE.PlaneGeometry(0.74, 0.09);
    const fillGeo = new THREE.PlaneGeometry(1, 0.055);
    fillGeo.translate(0.5, 0, 0);
    this.hpBg = new THREE.InstancedMesh(bgGeo, new THREE.MeshBasicMaterial({
      color: 0x090b10, transparent: true, opacity: 0.8, depthWrite: false
    }), 64);
    this.hpFill = new THREE.InstancedMesh(fillGeo, new THREE.MeshBasicMaterial({
      color: 0xffffff, depthWrite: false
    }), 64);
    this.hpBg.frustumCulled = false;
    this.hpFill.frustumCulled = false;
    this.scene.add(this.hpBg, this.hpFill);

    // 单位脚下光环（提升可读性）
    const ringGeoU = new THREE.RingGeometry(0.28, 0.4, 12);
    ringGeoU.rotateX(-Math.PI / 2);
    this.unitRing = new THREE.InstancedMesh(ringGeoU, new THREE.MeshBasicMaterial({
      color: 0xffffff, transparent: true, opacity: 0.62, depthWrite: false,
      blending: THREE.AdditiveBlending, side: THREE.DoubleSide
    }), 96);
    this.unitRing.frustumCulled = false;
    this.scene.add(this.unitRing);
    this.unitRingColors = { walker: 0x9fe0a0, moth: 0xc9b7ff, brute: 0xffb070, boss: 0x9fe0ff };

    // 接触阴影
    const shGeo = new THREE.PlaneGeometry(1, 1);
    shGeo.rotateX(-Math.PI / 2);
    this.shadowInst = new THREE.InstancedMesh(shGeo, this.materials.shadow, 96);
    this.shadowInst.frustumCulled = false;
    this.scene.add(this.shadowInst);
  }

  setQuality(q) {
    if (!QUALITY[q] || q === this.quality) return false;
    this.quality = q;
    this.renderW = QUALITY[q].w;
    this.renderH = QUALITY[q].h;
    this.rt.dispose();
    this.rt = new THREE.WebGLRenderTarget(this.renderW, this.renderH, {
      minFilter: THREE.NearestFilter,
      magFilter: THREE.NearestFilter,
      depthBuffer: true
    });
    this.postMat.uniforms.uScene.value = this.rt.texture;
    this.resizeCanvas();
    return true;
  }

  resizeCanvas() {
    this.renderer.setSize(this.renderW, this.renderH, false);
    this.postMat.uniforms.uResolution.value.set(this.renderW, this.renderH);
    this.updateCamera();
  }

  updateCamera() {
    const c = this.cam;
    const dist = 46;
    const cp = Math.cos(c.pitch), sp = Math.sin(c.pitch);
    this.camera.position.set(
      c.target.x + Math.sin(c.yaw) * cp * dist,
      c.target.y + sp * dist,
      c.target.z + Math.cos(c.yaw) * cp * dist
    );
    this.camera.up.set(0, 1, 0);
    this.camera.lookAt(c.target);
    const aspect = this.renderW / this.renderH;
    const z = c.zoom;
    this.camera.left = -z * aspect;
    this.camera.right = z * aspect;
    this.camera.top = z;
    this.camera.bottom = -z;
    this.camera.near = 0.1;
    this.camera.far = 140;
    this.camera.updateProjectionMatrix();
  }

  orbit(dx, dy) {
    this.cam.yaw -= dx * 0.006;
    this.cam.pitch = THREE.MathUtils.clamp(this.cam.pitch + dy * 0.005, 0.55, 1.42);
    this.updateCamera();
  }

  zoom(delta) {
    this.cam.zoom = THREE.MathUtils.clamp(this.cam.zoom * (1 + delta * 0.0012), 4.2, 17);
    this.updateCamera();
  }

  pan(dx, dz) {
    const c = this.cam;
    const s = c.zoom * 0.028;
    this.cam.target.x += (Math.cos(c.yaw) * dx - Math.sin(c.yaw) * dz) * s;
    this.cam.target.z += (-Math.sin(c.yaw) * dx - Math.cos(c.yaw) * dz) * s;
    this.cam.target.x = THREE.MathUtils.clamp(this.cam.target.x, -6, 6);
    this.cam.target.z = THREE.MathUtils.clamp(this.cam.target.z, -6, 6);
    this.updateCamera();
  }

  resetCamera() {
    this.cam.yaw = this.defaultCam.yaw;
    this.cam.pitch = this.defaultCam.pitch;
    this.cam.zoom = this.defaultCam.zoom;
    this.cam.target.copy(this.defaultCam.target);
    this.updateCamera();
  }

  togglePitch() {
    this.cam.pitch = this.cam.pitch > 1.15 ? 0.99 : 1.32;
    this.updateCamera();
    return this.cam.pitch;
  }

  // ---------- 构建整个世界 ----------
  rebuild(sim) {
    this.clearWorld();
    this.clearGeoCache();
    this.map = sim.map;
    this.palette = sim.map.def.palette;
    this.applyPalette(this.palette);
    this.buildLights(this.palette);
    this.buildTerrain(this.map, this.palette);
    this.buildDecor(this.map, this.palette);
    this.buildLandmarks(this.map, this.palette);
    this.buildAmbient(this.map, this.palette);
    this.resetViews();
    this.updateCamera();
  }

  clearWorld() {
    for (const l of this.lights) this.scene.remove(l);
    if (this.beaconLight) this.scene.remove(this.beaconLight);
    for (const child of [...this.worldGroup.children]) this.worldGroup.remove(child);
    for (const g of this.disposables) {
      if (g && g.dispose) g.dispose();
    }
    this.disposables.length = 0;
    this.towerViews.clear();
    this.enemyViews.clear();
    this.rings.length = 0;
    this.sparks.length = 0;
    this.projectilePool.clear();
    this.ambient = null;
    this.beacon = null;
    this.beaconLight = null;
    this.lights.length = 0;
    this.sparkMesh = undefined;
  }

  clearGeoCache() {
    for (const cache of [this.towerGeoCache, this.enemyGeoCache]) {
      for (const geo of cache.values()) {
        for (const part of [geo.base?.solid, geo.base?.glow, geo.turret?.solid, geo.turret?.glow, geo.solid, geo.glow]) {
          if (part && part.dispose) part.dispose();
        }
      }
      cache.clear();
    }
  }

  resetViews() {
    if (this.selection) { this.selection.visible = false; }
    if (this.hoverOutline) this.hoverOutline.visible = false;
    this.hoverCell = null;
    if (this.ghost) { this.ghost.visible = false; }
  }

  applyPalette(pal) {
    this.scene.background = new THREE.Color(pal.bg);
    this.scene.fog = new THREE.FogExp2(pal.fog, 0.0075);
    const colors = [];
    const add = (h, k = 1) => {
      const c = new THREE.Color(h);
      c.multiplyScalar(k);
      colors.push(c);
    };
    add(pal.cliffC, 0.7); add(pal.cliffC, 1.0); add(pal.cliffB, 1.0);
    add(pal.cliffA, 1.0); add(pal.cliffA, 1.2); add(pal.topB, 1.0);
    add(pal.topA, 1.0); add(pal.topC, 1.0); add(pal.pathB, 1.0);
    add(pal.pathA, 1.0); add(pal.pathEdge, 1.0); add(pal.rockB, 1.0);
    add(pal.rockA, 1.0); add(pal.accent, 1.0); add(pal.glow, 1.0);
    add(pal.cool, 1.0); add(pal.lamp || pal.accent, 1.0);
    add(pal.lamp || pal.accent, 1.3); add(0xf4ead8, 1.0); add(0x9fe0a0, 1.0);
    const arr = this.postMat.uniforms.uPalette.value;
    for (let i = 0; i < PALETTE_COUNT; i++) arr[i].copy(colors[i] || colors[0]);
  }

  buildLights(pal) {
    this.hemi.color.set(pal.hemiSky);
    this.hemi.groundColor.set(pal.hemiGround);
    this.hemi.intensity = pal.hemiIntensity;
    this.key.color.set(pal.key);
    this.key.intensity = pal.keyIntensity;
    this.fill.color.set(pal.cool);
    this.fill.intensity = 0.9;
  }

  buildTerrain(map, pal) {
    const cells = map.cells;
    const islandCells = cells.filter(c => c.island);
    const unit = new THREE.BoxGeometry(1, 1, 1);
    this.disposables.push(unit);

    const topGeo = unit.clone();
    const topMat = new THREE.MeshLambertMaterial({});
    const topMesh = new THREE.InstancedMesh(topGeo, topMat, islandCells.length);
    topMesh.instanceMatrix.setUsage(THREE.StaticDrawUsage);
    const m = new THREE.Matrix4();
    const pos = new THREE.Vector3();
    const quat = new THREE.Quaternion();
    const scl = new THREE.Vector3();
    const col = new THREE.Color();
    let i = 0;
    for (const cell of islandCells) {
      const h = 0.55 + cell.height;
      pos.set(cell.col - HALF, cell.height - h / 2, cell.row - HALF);
      scl.set(1, h, 1);
      m.compose(pos, quat, scl);
      topMesh.setMatrixAt(i, m);
      if (cell.path) col.set(pal.pathEdge);
      else if (cell.ridge || cell.height > 0.5 || cell.edge) {
        col.set(cell.shade > 0.5 ? pal.rockA : pal.rockB);
        col.multiplyScalar(0.8 + cell.shade * 0.3);
      } else {
        const mix = cell.shade;
        col.set(pal.topB).lerp(new THREE.Color(pal.topA), mix);
        if (cell.dist < 1.5) col.lerp(new THREE.Color(pal.topC), 0.35);
        if (cell.shade > 0.82) col.lerp(new THREE.Color(pal.topC), 0.45);
        if (cell.shade < 0.18) col.multiplyScalar(0.82);
        col.multiplyScalar(0.86 + cell.shade * 0.26);
      }
      topMesh.setColorAt(i, col);
      i++;
    }
    topMesh.instanceColor.needsUpdate = true;
    topMesh.receiveShadow = false;
    topMesh.castShadow = false;
    this.worldGroup.add(topMesh);
    this.disposables.push(topGeo, topMat);

    // 路径石板（略高于地表，双色交错）
    const pathCells = cells.filter(c => c.path);
    if (pathCells.length) {
      const pathGeo = unit.clone();
      const pathMat = new THREE.MeshLambertMaterial({});
      const pathMesh = new THREE.InstancedMesh(pathGeo, pathMat, pathCells.length);
      let j = 0;
      for (const cell of pathCells) {
        const h = 0.62;
        pos.set(cell.col - HALF, 0.06 - h / 2, cell.row - HALF);
        scl.set(0.995, h, 0.995);
        m.compose(pos, quat, scl);
        pathMesh.setMatrixAt(j, m);
        const check = (cell.col + cell.row) % 2 === 0;
        col.set(check ? pal.pathA : pal.pathB);
        col.multiplyScalar(0.92 + cell.shade * 0.16);
        pathMesh.setColorAt(j, col);
        j++;
      }
      pathMesh.instanceColor.needsUpdate = true;
      this.worldGroup.add(pathMesh);
      this.disposables.push(pathGeo, pathMat);
    }

    // 路缘
    const trimGeo = new THREE.BoxGeometry(1, 1, 1);
    const trimMat = new THREE.MeshLambertMaterial({ color: pal.pathEdge });
    const trims = [];
    for (const cell of pathCells) {
      const x = cell.col - HALF, z = cell.row - HALF;
      const neighbors = [
        [0, -1, 1, 0.1, 0.1, -0.5], [0, 1, 1, 0.1, 0.1, 0.5],
        [-1, 0, 0.1, 0.1, 1, 0], [1, 0, 0.1, 0.1, 1, 0]
      ];
      for (const [dx, dz, sx, sy, sz, oz] of neighbors) {
        const nc = this.cellAt(map, cell.col + dx, cell.row + dz);
        if (nc && nc.path) continue;
        trims.push({ x: x + (dx ? dx * 0.47 : 0), z: z + (dz ? dz * 0.47 : 0), sx, sy, sz });
      }
    }
    if (trims.length) {
      const trimMesh = new THREE.InstancedMesh(trimGeo, trimMat, trims.length);
      let k = 0;
      for (const t of trims) {
        pos.set(t.x, 0.11, t.z);
        scl.set(t.sx, t.sy, t.sz);
        m.compose(pos, quat, scl);
        trimMesh.setMatrixAt(k++, m);
      }
      this.worldGroup.add(trimMesh);
      this.disposables.push(trimGeo, trimMat);
    }

    // 分层悬崖侧壁（沙盘地层）
    const edgeCells = islandCells.filter(c =>
      !this.cellAt(map, c.col - 1, c.row)?.island || !this.cellAt(map, c.col + 1, c.row)?.island ||
      !this.cellAt(map, c.col, c.row - 1)?.island || !this.cellAt(map, c.col, c.row + 1)?.island
    );
    if (edgeCells.length) {
      const skirtGeo = unit.clone();
      const skirtMat = new THREE.MeshLambertMaterial({});
      const parts = edgeCells.length * 3;
      const skirt = new THREE.InstancedMesh(skirtGeo, skirtMat, parts);
      const bands = [
        { top: -0.55, h: 0.78, inset: 0.0, color: pal.cliffA, k: 1.0 },
        { top: -1.33, h: 0.78, inset: 0.05, color: pal.cliffB, k: 1.0 },
        { top: -2.11, h: 0.82, inset: 0.11, color: pal.cliffC, k: 1.0 }
      ];
      let n = 0;
      for (const cell of edgeCells) {
        for (const b of bands) {
          const w = 1 - b.inset * 2;
          pos.set(cell.col - HALF, b.top - b.h / 2, cell.row - HALF);
          scl.set(w, b.h, w);
          m.compose(pos, quat, scl);
          skirt.setMatrixAt(n, m);
          col.set(b.color).multiplyScalar(0.88 + cell.shade * 0.2);
          skirt.setColorAt(n, col);
          n++;
        }
      }
      skirt.instanceColor.needsUpdate = true;
      this.worldGroup.add(skirt);
      this.disposables.push(skirtGeo, skirtMat);
    }

    // 建造位虚线环（低对比，提示可建区）
    const padCells = cells.filter(c => c.buildable && c.dist < 4.6);
    if (padCells.length) {
      const padGeo = new THREE.RingGeometry(0.4, 0.46, 18);
      padGeo.rotateX(-Math.PI / 2);
      const padMat = new THREE.MeshBasicMaterial({
        color: pal.pathEdge, transparent: true, opacity: 0.32, depthWrite: false, side: THREE.DoubleSide
      });
      const pads = new THREE.InstancedMesh(padGeo, padMat, padCells.length);
      let pi = 0;
      for (const c of padCells) {
        pos.set(c.col - HALF, c.height + 0.012, c.row - HALF);
        scl.set(0.92, 1, 0.92);
        m.compose(pos, quat, scl);
        pads.setMatrixAt(pi++, m);
      }
      this.worldGroup.add(pads);
      this.disposables.push(padGeo, padMat);
    }

    // 路径碎石
    const pebGeo = new THREE.BoxGeometry(0.14, 0.06, 0.14);
    const pebMat = new THREE.MeshLambertMaterial({ color: pal.pathEdge });
    const pebCount = 70;
    const pebs = new THREE.InstancedMesh(pebGeo, pebMat, pebCount);
    let pn = 0;
    let seed = map.seed >>> 0;
    const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
    while (pn < pebCount) {
      const c = pathCells[Math.floor(rnd() * pathCells.length)];
      if (!c) break;
      pos.set(c.col - HALF + (rnd() - 0.5) * 0.7, 0.1, c.row - HALF + (rnd() - 0.5) * 0.7);
      quat.setFromAxisAngle(new THREE.Vector3(0, 1, 0), rnd() * Math.PI);
      scl.setScalar(0.5 + rnd() * 0.8);
      m.compose(pos, quat, scl);
      pebs.setMatrixAt(pn++, m);
    }
    quat.identity();
    this.worldGroup.add(pebs);
    this.disposables.push(pebGeo, pebMat);
  }

  cellAt(map, col, row) {
    if (col < 0 || row < 0 || col >= GRID || row >= GRID) return null;
    return map.cells[row * GRID + col];
  }

  buildDecor(map, pal) {
    const byType = new Map();
    for (const d of map.decorations) {
      if (!byType.has(d.type)) byType.set(d.type, []);
      byType.get(d.type).push(d);
    }
    for (const [type, list] of byType) {
      const geo = makeDecoration(type, pal);
      const solidGeo = geo.solid;
      const glowGeo = geo.glow;
      const solid = new THREE.InstancedMesh(solidGeo, this.materials.solid, list.length);
      const m = new THREE.Matrix4();
      const pos = new THREE.Vector3(), quat = new THREE.Quaternion(), scl = new THREE.Vector3();
      const e = new THREE.Euler(), col = new THREE.Color();
      list.forEach((d, i) => {
        const cell = this.cellAt(map, d.col, d.row);
        pos.set(d.x, cell ? cell.height : 0, d.z);
        e.set(0, d.rot, 0);
        quat.setFromEuler(e);
        scl.setScalar(d.scale);
        m.compose(pos, quat, scl);
        solid.setMatrixAt(i, m);
        const t = 0.86 + d.tone * 0.24;
        col.setRGB(t, t, t);
        solid.setColorAt(i, col);
      });
      solid.instanceColor.needsUpdate = true;
      this.worldGroup.add(solid);
      this.disposables.push(solidGeo);
      if (glowGeo) {
        const glow = new THREE.InstancedMesh(glowGeo, this.materials.glow, list.length);
        list.forEach((d, i) => {
          const cell = this.cellAt(map, d.col, d.row);
          pos.set(d.x, cell ? cell.height : 0, d.z);
          e.set(0, d.rot, 0); quat.setFromEuler(e); scl.setScalar(d.scale);
          m.compose(pos, quat, scl);
          glow.setMatrixAt(i, m);
          glow.setColorAt(i, col.set(pal.accent).multiplyScalar(0.8 + d.tone * 0.4));
        });
        glow.instanceColor.needsUpdate = true;
        this.worldGroup.add(glow);
        this.disposables.push(glowGeo);
      }
    }

    // 草 / 小石子
    for (const kind of ['tuft', 'stone']) {
      const list = map.grass.filter(g => g.kind === kind);
      if (!list.length) continue;
      const geo = makeGrass(kind, pal);
      const mesh = new THREE.InstancedMesh(geo, this.materials.solid, list.length);
      const m = new THREE.Matrix4();
      const pos = new THREE.Vector3(), quat = new THREE.Quaternion(), scl = new THREE.Vector3();
      const e = new THREE.Euler(), col = new THREE.Color();
      list.forEach((g, i) => {
        pos.set(g.x, g.y, g.z);
        e.set(0, g.rot, 0); quat.setFromEuler(e); scl.setScalar(g.scale);
        m.compose(pos, quat, scl);
        mesh.setMatrixAt(i, m);
        const t = 0.8 + (i % 5) * 0.06;
        col.setRGB(t, t, t);
        mesh.setColorAt(i, col);
      });
      mesh.instanceColor.needsUpdate = true;
      this.worldGroup.add(mesh);
      this.disposables.push(geo);
    }
  }

  buildLandmarks(map, pal) {
    // 灯塔
    const beaconGeo = makeBeacon(pal);
    const beacon = new THREE.Group();
    const solid = new THREE.Mesh(beaconGeo.solid, this.materials.solid);
    const glow = new THREE.Mesh(beaconGeo.glow, this.materials.glow);
    beacon.add(solid, glow);
    beacon.position.set(map.goal.x, 0.12, map.goal.z);
    beacon.scale.setScalar(1.28);
    this.worldGroup.add(beacon);
    this.beacon = { group: beacon, glow, fire: glow };
    this.disposables.push(beaconGeo.solid, beaconGeo.glow);

    const light = new THREE.PointLight(pal.beacon, 26, 16, 2);
    light.position.set(map.goal.x, 3.0, map.goal.z);
    this.scene.add(light);
    this.beaconLight = light;
    this.lights.push(light);

    const spriteMat = this.materials.glowSprite.clone();
    spriteMat.color.set(pal.beacon);
    const sprite = new THREE.Sprite(spriteMat);
    sprite.position.set(map.goal.x, 2.9, map.goal.z);
    sprite.scale.set(4.2, 4.2, 1);
    this.worldGroup.add(sprite);
    this.beacon.sprite = sprite;

    // 出生门（放在第一段岛内路径格）
    let firstInside = null;
    let bestGate = Infinity;
    for (const c of map.cells) {
      if (!c.path) continue;
      const p = cellToWorld(c.col, c.row);
      const d = Math.hypot(p.x - map.spawn.x, p.z - map.spawn.z);
      if (d < bestGate) { bestGate = d; firstInside = c; }
    }
    const gatePos = firstInside ? cellToWorld(firstInside.col, firstInside.row) : map.spawn;
    const gateGeo = makeGate(pal);
    const gate = new THREE.Group();
    gate.add(new THREE.Mesh(gateGeo.solid, this.materials.solid));
    gate.add(new THREE.Mesh(gateGeo.glow, this.materials.glow));
    gate.position.set(gatePos.x, 0.1, gatePos.z);
    gate.scale.setScalar(1.05);
    this.worldGroup.add(gate);
    this.disposables.push(gateGeo.solid, gateGeo.glow);

    // 灯笼：沿路径等距摆放（视觉 + 2 盏真实点光）
    const lanternGeo = makeLantern(pal);
    const spots = [];
    for (let d = 5; d < map.pathLength - 3; d += 7.5) {
      const idx = Math.min(map.coverage.length - 1, Math.floor(d / (map.pathLength / map.coverage.length)));
      const s = map.coverage[idx];
      const s2 = map.coverage[Math.min(map.coverage.length - 1, idx + 1)];
      if (!s || !s2) continue;
      const dx = s2.x - s.x, dz = s2.z - s.z;
      const dl = Math.max(0.001, Math.hypot(dx, dz));
      const nx = -dz / dl, nz = dx / dl;
      const lx = s.x + nx * 1.25;
      const lz = s.z + nz * 1.25;
      const col = Math.round(lx + HALF), row = Math.round(lz + HALF);
      const cell = this.cellAt(map, col, row);
      if (!cell || !cell.island) continue;
      if (cell.path) continue;
      spots.push({ x: lx, z: lz, y: cell.height });
    }
    if (spots.length) {
      const solidMesh = new THREE.InstancedMesh(lanternGeo.solid, this.materials.solid, spots.length);
      const glowMesh = new THREE.InstancedMesh(lanternGeo.glow, this.materials.glow, spots.length);
      const m = new THREE.Matrix4();
      const pos = new THREE.Vector3(), quat = new THREE.Quaternion(), scl = new THREE.Vector3(0.9, 0.9, 0.9);
      spots.forEach((s, i) => {
        pos.set(s.x, s.y, s.z);
        m.compose(pos, quat, scl);
        solidMesh.setMatrixAt(i, m);
        glowMesh.setMatrixAt(i, m);
        glowMesh.setColorAt(i, new THREE.Color(pal.lamp || pal.accent));
      });
      glowMesh.instanceColor.needsUpdate = true;
      this.worldGroup.add(solidMesh, glowMesh);
      this.disposables.push(lanternGeo.solid, lanternGeo.glow);
      for (const s of spots) {
        const mat = this.materials.glowSprite.clone();
        mat.color.set(pal.lamp || pal.accent);
        mat.opacity = 0.6;
        const sp = new THREE.Sprite(mat);
        sp.position.set(s.x, s.y + 1.2, s.z);
        sp.scale.set(2.2, 2.2, 1);
        this.worldGroup.add(sp);
        this.disposables.push(mat);
      }
      // 2 盏真实点光（靠近中段与后段）
      for (const idx of [Math.floor(spots.length * 0.15), Math.floor(spots.length * 0.5), Math.floor(spots.length * 0.82)]) {
        const s = spots[idx];
        if (!s) continue;
        const l = new THREE.PointLight(pal.lamp || pal.accent, 12, 10, 2);
        l.position.set(s.x, 1.35, s.z);
        this.scene.add(l);
        this.lights.push(l);
      }
    }
  }

  buildAmbient(map, pal) {
    const kind = pal.ambient;
    const count = 120;
    const geo = new THREE.BufferGeometry();
    const positions = new Float32Array(count * 3);
    const colors = new Float32Array(count * 3);
    const base = [];
    const c = new THREE.Color();
    const rnd = (() => { let s = map.seed ^ 0x9e3779b9; return () => { s ^= s << 13; s ^= s >>> 17; s ^= s << 5; return ((s >>> 0) / 4294967296); }; })();
    for (let i = 0; i < count; i++) {
      const a = rnd() * Math.PI * 2;
      const r = 4 + rnd() * 9;
      const y = kind === 'snow' ? 2 + rnd() * 7 : 0.5 + rnd() * 5.5;
      base.push({ a, r, y, phase: rnd() * Math.PI * 2, speed: 0.4 + rnd() * 0.8 });
      positions[i * 3] = Math.cos(a) * r;
      positions[i * 3 + 1] = y;
      positions[i * 3 + 2] = Math.sin(a) * r;
      if (kind === 'snow') c.set(0xdceaff);
      else if (kind === 'embers') c.set(i % 3 ? pal.glow : pal.accent);
      else c.set(i % 3 ? pal.accent : pal.cool);
      colors[i * 3] = c.r; colors[i * 3 + 1] = c.g; colors[i * 3 + 2] = c.b;
    }
    geo.setAttribute('position', new THREE.BufferAttribute(positions, 3));
    geo.setAttribute('color', new THREE.BufferAttribute(colors, 3));
    const mat = new THREE.PointsMaterial({
      size: 2.0, sizeAttenuation: false, vertexColors: true,
      transparent: true, opacity: 0.65, depthWrite: false,
      blending: THREE.AdditiveBlending
    });
    const pts = new THREE.Points(geo, mat);
    pts.frustumCulled = false;
    this.worldGroup.add(pts);
    this.disposables.push(geo, mat);
    this.ambient = { kind, base, positions: geo.attributes.position.array, points: pts };
  }

  // ---------- 帧同步 ----------
  sync(sim, dt) {
    this.elapsed += dt;
    this.time += dt;
    this.postMat.uniforms.uTime.value = this.elapsed;

    // 灯塔火焰与光源
    if (this.beacon) {
      const t = this.elapsed;
      const flick = 0.9 + Math.sin(t * 11) * 0.06 + Math.sin(t * 23.7) * 0.04;
      this.beacon.glow.scale.set(flick, flick * (1.05 + Math.sin(t * 7) * 0.08), flick);
      this.beacon.sprite.scale.setScalar(4.0 + Math.sin(t * 8.3) * 0.5);
      if (this.beaconLight) this.beaconLight.intensity = 24 + Math.sin(t * 9.1) * 4 + Math.sin(t * 17.3) * 2;
    }
    for (const l of this.lights) {
      if (l !== this.beaconLight) l.intensity = 8 + Math.sin(this.elapsed * 7 + l.position.x) * 1.6;
    }

    this.syncAmbient(dt);
    this.syncTowers(sim);
    this.syncEnemies(sim);
    this.syncProjectiles(sim);
    this.syncShadows(sim);
    this.syncHealth(sim);
    this.syncUnitRings(sim);

    this.updateEffects(dt);

    if (this.selection) {
      const t = sim.towerById(sim.selectedTowerId);
      if (t) {
        const st = towerStats(t.type, t.level);
        this.selection.visible = true;
        this.selection.material = this.materials.ringSel;
        this.selection.position.set(t.x, 0.16, t.z);
        this.selection.scale.setScalar(st.range);
      } else if (!this.buildType || !this.hoverCell) {
        this.selection.visible = false;
      }
    }
  }

  syncAmbient(dt) {
    if (!this.ambient) return;
    const { kind, base, positions } = this.ambient;
    const t = this.elapsed;
    for (let i = 0; i < base.length; i++) {
      const b = base[i];
      if (kind === 'snow') {
        b.y -= dt * b.speed * 1.3;
        if (b.y < 0.2) b.y += 8;
        positions[i * 3] = Math.cos(b.a + t * 0.06) * b.r;
        positions[i * 3 + 1] = b.y;
        positions[i * 3 + 2] = Math.sin(b.a + t * 0.06) * b.r;
      } else if (kind === 'embers') {
        b.y += dt * b.speed * 0.7;
        if (b.y > 6.5) b.y = 0.3;
        positions[i * 3] = Math.cos(b.a + t * 0.12) * b.r + Math.sin(t * 0.7 + b.phase) * 0.3;
        positions[i * 3 + 1] = b.y;
        positions[i * 3 + 2] = Math.sin(b.a + t * 0.12) * b.r;
      } else {
        positions[i * 3] = Math.cos(b.a + t * 0.08) * b.r + Math.sin(t * 0.6 + b.phase) * 0.35;
        positions[i * 3 + 1] = b.y + Math.sin(t * 0.9 + b.phase) * 0.4;
        positions[i * 3 + 2] = Math.sin(b.a + t * 0.08) * b.r;
      }
    }
    this.ambient.points.geometry.attributes.position.needsUpdate = true;
  }

  towerGeometry(type, level, pal) {
    const key = type + level + (pal ? pal.bg : '');
    if (!this.towerGeoCache.has(key)) {
      this.towerGeoCache.set(key, makeTower(type, level, pal));
    }
    return this.towerGeoCache.get(key);
  }

  buildTowerMesh(group, type, level, pal) {
    const geo = this.towerGeometry(type, level, pal);
    const solid = new THREE.Mesh(geo.base.solid, this.materials.solid);
    solid.position.y = 0.06;
    group.add(solid);
    let glowMesh = null;
    if (geo.base.glow) {
      glowMesh = new THREE.Mesh(geo.base.glow, this.materials.glow);
      glowMesh.position.y = 0.06;
      group.add(glowMesh);
    }
    let turret = null;
    if (geo.turret) {
      turret = new THREE.Group();
      const ts = new THREE.Mesh(geo.turret.solid, this.materials.solid);
      turret.add(ts);
      if (geo.turret.glow) turret.add(new THREE.Mesh(geo.turret.glow, this.materials.glow));
      turret.position.y = 0.06;
      turret.userData.kind = type;
      group.add(turret);
    }
    group.userData.solid = solid;
    group.userData.glow = glowMesh;
    group.userData.turret = turret;
    group.userData.level = level;
  }

  syncTowers(sim) {
    const alive = new Set();
    for (const t of sim.towers) {
      alive.add(t.id);
      let view = this.towerViews.get(t.id);
      if (!view) {
        const group = new THREE.Group();
        this.buildTowerMesh(group, t.type, t.level, this.palette);
        group.position.set(t.x, 0.02, t.z);
        group.scale.setScalar(0.01);
        group.userData.born = this.elapsed;
        this.worldGroup.add(group);
        view = { group, type: t.type, level: t.level };
        this.towerViews.set(t.id, view);
      }
      if (view.level !== t.level) {
        const old = view.group;
        for (const c of [...old.children]) old.remove(c);
        this.buildTowerMesh(old, t.type, t.level, this.palette);
        old.userData.born = this.elapsed;
        old.scale.set(1.06, 1.06, 1.06);
        view.level = t.level;
      }
      const age = this.elapsed - view.group.userData.born;
      const pop = Math.min(1, age / 0.28);
      const s = 0.01 + (1 - Math.pow(1 - pop, 3)) * 0.99;
      // 升级后的轻微回弹
      const bump = view.level > 1 && age < 0.3 ? 1 + (1 - age / 0.3) * 0.06 : 1;
      view.group.scale.setScalar(Math.min(s, 1) * bump * 1.2);
      const turret = view.group.userData.turret;
      if (turret) {
        turret.rotation.y = t.angle;
        if (t.type === 'mint') turret.rotation.y = this.elapsed * 0.6;
      }
      const glow = view.group.userData.glow;
      if (glow && (t.type === 'ember' || t.type === 'frost')) {
        const pulse = 0.92 + Math.sin(this.elapsed * 6 + t.id) * 0.08;
        glow.scale.setScalar(pulse);
      }
    }
    for (const [id, view] of [...this.towerViews]) {
      if (!alive.has(id)) {
        this.worldGroup.remove(view.group);
        this.towerViews.delete(id);
      }
    }
  }

  enemyGeometry(type, pal) {
    const key = type + (pal ? pal.bg : '');
    if (!this.enemyGeoCache.has(key)) this.enemyGeoCache.set(key, makeEnemy(type, pal));
    return this.enemyGeoCache.get(key);
  }

  syncEnemies(sim) {
    const alive = new Set();
    for (const e of sim.enemies) {
      alive.add(e.id);
      let view = this.enemyViews.get(e.id);
      if (!view) {
        const geo = this.enemyGeometry(e.type, this.palette);
        const group = new THREE.Group();
        const body = new THREE.Mesh(geo.solid, this.materials.solid);
        group.add(body);
        const outline = new THREE.Mesh(geo.solid, e.type === 'boss' ? this.materials.outlineBoss : this.materials.outline);
        outline.scale.setScalar(1.08);
        group.add(outline);
        let glow = null;
        if (geo.glow) {
          glow = new THREE.Mesh(geo.glow, this.materials.glow);
          group.add(glow);
        }
        let wings = null;
        let core = null;
        if (geo.wings) {
          wings = new THREE.Group();
          const wl = new THREE.Mesh(this.wingGeo, this.materials.solid);
          const wr = new THREE.Mesh(this.wingGeo, this.materials.solid);
          wl.position.y = 0.47;
          wr.position.y = 0.47;
          wr.scale.x = -1;
          wings.add(wl, wr);
          group.add(wings);
        }
        if (geo.boss && glow) {
          core = glow;
          const auraMat = this.materials.glowSprite.clone();
          auraMat.color.set(this.palette.cool);
          auraMat.opacity = 0.3;
          const aura = new THREE.Sprite(auraMat);
          aura.position.y = 1.2;
          aura.scale.set(3.4, 3.4, 1);
          group.add(aura);
        }
        const scale = ENEMIES[e.type].scale;
        group.scale.setScalar(scale);
        view = { group, wings, core, type: e.type, scale, seed: e.id * 0.7 };
        this.worldGroup.add(group);
        this.enemyViews.set(e.id, view);
      }
      const bob = e.type === 'moth'
        ? 0.55 + Math.sin(this.elapsed * 8 + view.seed) * 0.13
        : e.type === 'boss' ? 0.02 : 0.02 + Math.sin(this.elapsed * 9 + view.seed) * 0.035;
      view.group.position.set(e.x, bob, e.z);
      view.group.rotation.y = e.angle + (e.type === 'moth' ? Math.PI * 0.5 : 0);
      if (view.wings) {
        const flap = Math.sin(this.elapsed * 22 + view.seed) * 0.6;
        view.wings.children[0].rotation.z = flap;
        view.wings.children[1].rotation.z = -flap;
      }
      if (view.core) {
        view.core.rotation.y = this.elapsed * 1.5;
        const s = 0.9 + Math.sin(this.elapsed * 5) * 0.12;
        view.core.scale.setScalar(s);
      }
      view.group.scale.setScalar(view.scale * (e.slow > 0 ? 0.98 : 1));
    }
    for (const [id, view] of [...this.enemyViews]) {
      if (!alive.has(id)) {
        this.worldGroup.remove(view.group);
        this.enemyViews.delete(id);
      }
    }
  }

  syncProjectiles(sim) {
    const used = new Set();
    for (const p of sim.projectiles) {
      used.add(p.id);
      let mesh = this.projectilePool.get(p.id);
      if (!mesh) {
        const geo = makeProjectile(p.towerType);
        const mat = p.towerType === 'bolt' ? this.materials.arrow
          : p.towerType === 'ember' ? this.materials.ember : this.materials.frost;
        mesh = new THREE.Mesh(geo, mat);
        this.worldGroup.add(mesh);
        this.projectilePool.set(p.id, mesh);
      }
      let y = 0.95;
      if (p.towerType === 'ember') {
        const traveled = p.life * p.speed;
        const total = Math.max(1, Math.hypot(p.tx - p.x, p.tz - p.z) + traveled);
        const prog = Math.min(1, traveled / total);
        y = 0.95 + Math.sin(prog * Math.PI) * 1.3;
        mesh.rotation.y += 0.3;
      } else {
        mesh.rotation.y = Math.atan2(p.tx - p.x, p.tz - p.z);
      }
      mesh.position.set(p.x, y, p.z);
    }
    for (const [id, mesh] of [...this.projectilePool]) {
      if (!used.has(id)) {
        this.worldGroup.remove(mesh);
        this.projectilePool.delete(id);
      }
    }
  }

  syncShadows(sim) {
    const m = new THREE.Matrix4();
    const pos = new THREE.Vector3(), quat = new THREE.Quaternion(), scl = new THREE.Vector3();
    let i = 0;
    for (const t of sim.towers) {
      pos.set(t.x, 0.17, t.z);
      scl.set(1.2, 1, 1.2);
      m.compose(pos, quat, scl);
      this.shadowInst.setMatrixAt(i++, m);
    }
    for (const e of sim.enemies) {
      const s = e.type === 'boss' ? 2.2 : e.type === 'brute' ? 1.3 : 0.85;
      pos.set(e.x, 0.185, e.z);
      scl.set(s, 1, s);
      m.compose(pos, quat, scl);
      this.shadowInst.setMatrixAt(i++, m);
      if (i >= 96) break;
    }
    for (let k = i; k < 96; k++) {
      m.makeScale(0, 0, 0);
      this.shadowInst.setMatrixAt(k, m);
    }
    this.shadowInst.count = 96;
    this.shadowInst.instanceMatrix.needsUpdate = true;
  }

  syncUnitRings(sim) {
    const m = new THREE.Matrix4();
    const pos = new THREE.Vector3(), quat = new THREE.Quaternion(), scl = new THREE.Vector3();
    const col = new THREE.Color();
    let i = 0;
    for (const e of sim.enemies) {
      if (i >= 96) break;
      const s = e.type === 'boss' ? 2.4 : e.type === 'brute' ? 1.4 : 1.0;
      pos.set(e.x, 0.235, e.z);
      scl.set(s, 1, s);
      m.compose(pos, quat, scl);
      this.unitRing.setMatrixAt(i, m);
      col.set(this.unitRingColors[e.type] || 0xffffff);
      this.unitRing.setColorAt(i, col);
      i++;
    }
    for (let k = i; k < 96; k++) {
      m.makeScale(0, 0, 0);
      this.unitRing.setMatrixAt(k, m);
    }
    this.unitRing.instanceMatrix.needsUpdate = true;
    if (this.unitRing.instanceColor) this.unitRing.instanceColor.needsUpdate = true;
  }

  syncHealth(sim) {
    const m = new THREE.Matrix4();
    const pos = new THREE.Vector3(), scl = new THREE.Vector3();
    const q = this.camera.quaternion;
    const col = new THREE.Color();
    let i = 0;
    const max = 64;
    for (const e of sim.enemies) {
      if (i >= max) break;
      const lift = e.type === 'boss' ? 2.3 : e.type === 'brute' ? 1.05 : 0.95;
      pos.set(e.x, lift, e.z);
      scl.set(1, 1, 1);
      m.compose(pos, q, scl);
      this.hpBg.setMatrixAt(i, m);
      const pct = Math.max(0, e.hp / e.maxHp);
      pos.set(e.x - 0.34, lift, e.z);
      scl.set(Math.max(0.02, pct * 0.68), 1, 1);
      m.compose(pos, q, scl);
      this.hpFill.setMatrixAt(i, m);
      col.setHSL(0.33 * pct, 0.72, 0.52);
      this.hpFill.setColorAt(i, col);
      i++;
    }
    for (let k = i; k < max; k++) {
      m.makeScale(0, 0, 0);
      this.hpBg.setMatrixAt(k, m);
      this.hpFill.setMatrixAt(k, m);
    }
    this.hpBg.instanceMatrix.needsUpdate = true;
    this.hpFill.instanceMatrix.needsUpdate = true;
    if (this.hpFill.instanceColor) this.hpFill.instanceColor.needsUpdate = true;
  }

  // ---------- 事件特效 ----------
  handleEvents(events) {
    for (const ev of events) {
      if (ev.type === 'impact') this.spawnRing(ev.x, ev.z, ev.towerType, ev.splash ? 1.4 : 0.8);
      else if (ev.type === 'kill') {
        const n = ev.boss ? 26 : ev.enemyType === 'brute' ? 12 : 7;
        this.spawnSparks(ev.x, ev.z, ev.enemyType === 'frost' ? 0x9fe0ff : 0xffb070, n, ev.boss ? 2.2 : 1);
        if (ev.boss) this.spawnRing(ev.x, ev.z, 'frost', 3.2);
      } else if (ev.type === 'build') {
        this.spawnRing(ev.tower.x, ev.tower.z, 'mint', 1.5);
      } else if (ev.type === 'upgrade') {
        this.spawnRing(ev.tower.x, ev.tower.z, 'bolt', 1.8);
      } else if (ev.type === 'sell') {
        this.spawnRing(ev.tower.x, ev.tower.z, 'ember', 1.2);
      } else if (ev.type === 'leak') {
        this.spawnRing(this.map.goal.x, this.map.goal.z, 'ember', 2.6);
      } else if (ev.type === 'waveStart') {
        this.spawnRing(this.map.spawn.x, this.map.spawn.z, 'frost', 2.2);
      }
    }
  }

  spawnRing(x, z, kind, size = 1) {
    if (this.rings.length > 18) return;
    const color = kind === 'ember' ? 0xff8a3c : kind === 'frost' ? 0x9fe0ff
      : kind === 'bolt' ? 0xffd9a0 : 0xf2bd6b;
    const mat = new THREE.MeshBasicMaterial({
      color, transparent: true, opacity: 0.75, side: THREE.DoubleSide,
      depthWrite: false, blending: THREE.AdditiveBlending
    });
    const mesh = new THREE.Mesh(this.rangeGeo, mat);
    mesh.position.set(x, 0.22, z);
    mesh.scale.setScalar(0.4 * size);
    this.worldGroup.add(mesh);
    this.rings.push({ mesh, life: 0, max: 0.55, size });
  }

  spawnSparks(x, z, color, count, power = 1) {
    for (let i = 0; i < count && this.sparks.length < 90; i++) {
      const a = Math.random() * Math.PI * 2;
      const sp = 0.7 + Math.random() * 1.8;
      this.sparks.push({
        x, y: 0.55 + Math.random() * 0.5, z,
        vx: Math.cos(a) * sp * power, vz: Math.sin(a) * sp * power,
        vy: 1.2 + Math.random() * 2.2,
        life: 0, max: 0.55 + Math.random() * 0.35,
        color: new THREE.Color(color), scale: 0.5 + Math.random() * 0.7
      });
    }
  }

  updateEffects(dt) {
    for (const r of this.rings) {
      r.life += dt;
      const t = r.life / r.max;
      r.mesh.scale.setScalar((0.4 + t * 2.2) * r.size);
      r.mesh.material.opacity = Math.max(0, 0.75 * (1 - t));
    }
    this.rings = this.rings.filter(r => {
      if (r.life >= r.max) { this.worldGroup.remove(r.mesh); r.mesh.material.dispose(); return false; }
      return true;
    });

    if (this.sparkMesh === undefined) {
      const geo = new THREE.BoxGeometry(0.09, 0.09, 0.09);
      const mat = new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: 0.95, depthWrite: false });
      this.sparkMesh = new THREE.InstancedMesh(geo, mat, 90);
      this.sparkMesh.frustumCulled = false;
      this.worldGroup.add(this.sparkMesh);
      this.disposables.push(geo, mat);
    }
    const m = new THREE.Matrix4();
    const pos = new THREE.Vector3(), quat = new THREE.Quaternion(), scl = new THREE.Vector3();
    for (let i = 0; i < 90; i++) {
      const s = this.sparks[i];
      if (s) {
        s.life += dt;
        s.vy -= 7.5 * dt;
        s.x += s.vx * dt; s.y += s.vy * dt; s.z += s.vz * dt;
        const t = Math.min(1, s.life / s.max);
        pos.set(s.x, s.y, s.z);
        scl.setScalar(Math.max(0.01, (1 - t) * s.scale));
        m.compose(pos, quat, scl);
        this.sparkMesh.setMatrixAt(i, m);
        this.sparkMesh.setColorAt(i, s.color);
      } else {
        m.makeScale(0, 0, 0);
        this.sparkMesh.setMatrixAt(i, m);
      }
    }
    this.sparks = this.sparks.filter(s => s.life < s.max);
    this.sparkMesh.instanceMatrix.needsUpdate = true;
    if (this.sparkMesh.instanceColor) this.sparkMesh.instanceColor.needsUpdate = true;
  }

  // ---------- 预览 / 拾取 ----------
  setBuildType(type, sim) {
    this.buildType = type;
    if (!this.ghost) {
      const group = new THREE.Group();
      const geo = makeTower(type, 1, this.palette);
      const base = new THREE.Mesh(geo.base.solid, this.materials.ghostOk);
      group.add(base);
      if (geo.base.glow) group.add(new THREE.Mesh(geo.base.glow, this.materials.ghostOk));
      if (geo.turret) {
        const turret = new THREE.Mesh(geo.turret.solid, this.materials.ghostOk);
        turret.position.y = 0.06;
        group.add(turret);
      }
      this.ghost = group;
      this.ghost.userData.type = type;
      this.scene.add(group);
    }
    if (this.ghost.userData.type !== type) {
      this.scene.remove(this.ghost);
      this.ghost = null;
      this.setBuildType(type, sim);
      return;
    }
    this.updateHover(sim);
  }

  clearBuildType(sim) {
    this.buildType = null;
    if (this.ghost) this.ghost.visible = false;
    if (this.hoverOutline) this.hoverOutline.visible = false;
    this.updateHover(sim);
  }

  updateHover(sim) {
    const cell = this.hoverCell;
    if (!cell || !sim) {
      if (this.ghost) this.ghost.visible = false;
      if (this.hoverOutline) this.hoverOutline.visible = false;
      this.selection.visible = !!(sim && sim.towerById(sim.selectedTowerId));
      return;
    }
    const p = cellToWorld(cell.col, cell.row);
    const c = sim.cellAt(cell.col, cell.row);
    const towerHere = sim.towerByCell(cell.col, cell.row);
    if (this.hoverOutline) {
      this.hoverOutline.visible = true;
      this.hoverOutline.position.set(p.x, 0.2, p.z);
    }
    if (this.ghost && this.buildType && !towerHere) {
      this.ghost.visible = true;
      this.ghost.position.set(p.x, 0.06, p.z);
      const ok = !!(c && c.buildable) && sim.gold >= TOWERS[this.buildType].cost;
      this.ghost.traverse(o => {
        if (o.isMesh) o.material = ok ? this.materials.ghostOk : this.materials.ghostBad;
      });
      this.selection.visible = true;
      this.selection.material = ok ? this.materials.ringOk : this.materials.ringBad;
      this.selection.position.set(p.x, 0.16, p.z);
      this.selection.scale.setScalar(TOWERS[this.buildType].range[0]);
    } else {
      if (this.ghost) this.ghost.visible = false;
      const t = sim.towerById(sim.selectedTowerId);
      if (t) {
        this.selection.visible = true;
        this.selection.material = this.materials.ringSel;
        this.selection.position.set(t.x, 0.16, t.z);
        this.selection.scale.setScalar(towerStats(t.type, t.level).range);
      } else {
        this.selection.visible = false;
      }
    }
  }

  pick(clientX, clientY, sim) {
    const rect = this.canvas.getBoundingClientRect();
    const nx = ((clientX - rect.left) / rect.width) * 2 - 1;
    const ny = -((clientY - rect.top) / rect.height) * 2 + 1;
    const raycaster = new THREE.Raycaster();
    raycaster.setFromCamera(new THREE.Vector2(nx, ny), this.camera);
    const plane = new THREE.Plane(new THREE.Vector3(0, 1, 0), -0.18);
    const hit = new THREE.Vector3();
    if (!raycaster.ray.intersectPlane(plane, hit)) return null;
    const col = Math.round(hit.x + HALF);
    const row = Math.round(hit.z + HALF);
    if (col < 0 || row < 0 || col >= GRID || row >= GRID) return { col, row, inside: false };
    const cell = sim.cellAt(col, row);
    return { col, row, inside: !!cell?.island, cell };
  }

  screenOfCell(col, row) {
    const p = cellToWorld(col, row);
    const v = new THREE.Vector3(p.x, 0.3, p.z).project(this.camera);
    return {
      x: (v.x * 0.5 + 0.5) * 1280,
      y: (-v.y * 0.5 + 0.5) * 720
    };
  }

  screenOfTower(tower) {
    const v = new THREE.Vector3(tower.x, 0.6, tower.z).project(this.camera);
    return { x: (v.x * 0.5 + 0.5) * 1280, y: (-v.y * 0.5 + 0.5) * 720 };
  }

  // ---------- 渲染 ----------
  render() {
    this.renderer.setRenderTarget(this.rt);
    this.renderer.render(this.scene, this.camera);
    this.lastSceneCalls = this.renderer.info.render.calls;
    this.lastSceneTris = this.renderer.info.render.triangles;
    this.renderer.setRenderTarget(null);
    this.renderer.render(this.postScene, this.postCamera);
  }

  info() {
    return {
      quality: this.quality,
      rt: `${this.renderW}×${this.renderH}`,
      calls: this.lastSceneCalls,
      triangles: this.lastSceneTris,
      geometries: this.renderer.info.memory.geometries,
      textures: this.renderer.info.memory.textures
    };
  }
}
