// 场景 A · 空心脸错觉
// 原创程序化凹面面具：同一张曲面按 sign 翻转 Z，配上手绘脸谱贴图。
// 不复制参考视频中的展品/角色。所有几何与贴图在运行时生成。

import * as THREE from 'three';

const DEG = Math.PI / 180;
const COLS = 96;
const ROWS = 96;

// ---------- 曲面：一张“脸”的深度场 ----------

function smoothstep(a, b, x) {
  const t = Math.min(1, Math.max(0, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
}

function gauss(u, v, cx, cy, sx, sy) {
  const dx = (u - cx) / sx;
  const dy = (v - cy) / sy;
  return Math.exp(-(dx * dx + dy * dy));
}

// 以 u（左右）、v（上下）描述的脸部浮雕；数值越大越“凸出”。
export function relief(u, v) {
  let z = 0.20 * Math.sqrt(Math.max(0, 1 - (u * 0.94) ** 2 * 0.9 - (v * 0.84) ** 2));
  z += 0.16 * gauss(u, v, 0, 0.42, 0.56, 0.24);      // 额头
  z += 0.12 * gauss(u, v, 0, -0.10, 0.15, 0.36);     // 鼻梁（压低，避免像人鼻）
  z += 0.40 * gauss(u, v, 0, -0.36, 0.37, 0.42);     // 宽吻部
  z += 0.08 * gauss(u, v, 0, -0.66, 0.40, 0.06);     // 嘴唇脊
  z += 0.13 * gauss(u, v, -0.56, -0.08, 0.24, 0.30); // 左颊
  z += 0.13 * gauss(u, v, 0.56, -0.08, 0.24, 0.30);  // 右颊
  z += 0.15 * gauss(u, v, -0.36, 0.24, 0.22, 0.10);  // 左眉骨
  z += 0.15 * gauss(u, v, 0.36, 0.24, 0.22, 0.10);   // 右眉骨
  z -= 0.17 * gauss(u, v, -0.35, 0.17, 0.18, 0.135); // 左眼窝
  z -= 0.17 * gauss(u, v, 0.35, 0.17, 0.18, 0.135);  // 右眼窝
  z -= 0.06 * gauss(u, v, -0.17, -0.48, 0.065, 0.05); // 鼻孔
  z -= 0.06 * gauss(u, v, 0.17, -0.48, 0.065, 0.05);
  z -= 0.09 * gauss(u, v, 0, -0.66, 0.40, 0.030);    // 嘴缝
  z += 0.10 * gauss(u, v, 0, -0.84, 0.32, 0.14);     // 下巴
  z += 0.12 * gauss(u, v, -0.55, 0.72, 0.20, 0.16);  // 头顶小角
  z += 0.12 * gauss(u, v, 0.55, 0.72, 0.20, 0.16);
  return z;
}

function maskPoint(u, v, sign, depth) {
  const width = 0.98
    * Math.pow(Math.max(0, 1 - Math.pow(Math.abs(v), 2.4)), 0.45)
    * (1 - 0.16 * Math.max(0, -v));
  const edge = Math.max(Math.abs(u), Math.abs(v));
  const fade = 1 - smoothstep(0.84, 1.0, edge);
  return {
    x: u * width,
    y: v * 1.18 + 0.05,
    z: sign * depth * relief(u, v) * fade,
  };
}

function buildFaceGeometry(sign, depth, cols = COLS, rows = ROWS) {
  const positions = [];
  const uvs = [];
  const indices = [];
  for (let iy = 0; iy <= rows; iy++) {
    const v = -1 + (2 * iy) / rows;
    for (let ix = 0; ix <= cols; ix++) {
      const u = -1 + (2 * ix) / cols;
      const p = maskPoint(u, v, sign, depth);
      positions.push(p.x, p.y, p.z);
      uvs.push((u + 1) / 2, (v + 1) / 2);
    }
  }
  for (let iy = 0; iy < rows; iy++) {
    for (let ix = 0; ix < cols; ix++) {
      const a = iy * (cols + 1) + ix;
      const b = a + 1;
      const c = a + cols + 1;
      const d = c + 1;
      // x 向右、y 向上：该绕序给出 +Z 朝外的法线（凹凸两种符号都成立）
      indices.push(a, b, c, b, d, c);
    }
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  geo.computeBoundingSphere();
  return geo;
}

function buildRimGeometry() {
  const N = 160;
  const positions = [];
  const indices = [];
  const loop = [];
  for (let i = 0; i <= N; i++) {
    const v = -0.999 + (1.998 * i) / N;
    const p = maskPoint(1, v, 1, 0); // z = 0，边界
    loop.push(p);
  }
  for (let i = 0; i <= N; i++) {
    const v = 0.999 - (1.998 * i) / N;
    const p = maskPoint(-1, v, 1, 0);
    loop.push(p);
  }
  // 内环（z≈0）与外环（后移的厚度边）
  for (let i = 0; i < loop.length; i++) {
    const p = loop[i];
    positions.push(p.x, p.y, p.z);
    positions.push(p.x * 1.012, p.y * 1.006 - 0.004, -0.26);
  }
  for (let i = 0; i < loop.length - 1; i++) {
    const a = i * 2;
    const b = a + 1;
    const c = a + 2;
    const d = a + 3;
    indices.push(a, b, c, b, d, c);
  }
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
  geo.setIndex(indices);
  geo.computeVertexNormals();
  return geo;
}

// ---------- 脸谱贴图（Canvas 2D，1024²） ----------

function mulberry32(seed) {
  let a = seed >>> 0;
  return function () {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function createFaceTexture() {
  const W = 1024;
  const H = 1024;
  const canvas = document.createElement('canvas');
  canvas.width = W;
  canvas.height = H;
  const ctx = canvas.getContext('2d');
  const px = (u) => ((u + 1) / 2) * W;
  const py = (v) => ((1 - v) / 2) * H;

  // 1) 底色：深玉 → 亮玉 → 奶油下颌
  const base = ctx.createLinearGradient(0, 0, 0, H);
  base.addColorStop(0.0, '#1f4b45');
  base.addColorStop(0.3, '#3a7b6d');
  base.addColorStop(0.56, '#5c947e');
  base.addColorStop(0.78, '#cdb88f');
  base.addColorStop(1.0, '#ead8ae');
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, W, H);

  // 2) 中央柔光
  const glow = ctx.createRadialGradient(px(0), py(0.28), 40, px(0), py(0.28), 520);
  glow.addColorStop(0, 'rgba(148, 214, 184, 0.20)');
  glow.addColorStop(0.6, 'rgba(148, 214, 184, 0.05)');
  glow.addColorStop(1, 'rgba(148, 214, 184, 0)');
  ctx.fillStyle = glow;
  ctx.fillRect(0, 0, W, H);

  // 3) 鳞片斑点
  const rng = mulberry32(20261201);
  for (let i = 0; i < 900; i++) {
    const x = rng() * W;
    const y = rng() * H;
    const r = 3 + rng() * 9;
    ctx.beginPath();
    ctx.ellipse(x, y, r, r * (0.5 + rng() * 0.6), rng() * Math.PI, 0, Math.PI * 2);
    ctx.fillStyle = rng() > 0.48 ? 'rgba(8, 34, 30, 0.055)' : 'rgba(200, 236, 210, 0.05)';
    ctx.fill();
  }

  // 4) 两侧压暗
  const sideShade = ctx.createLinearGradient(0, 0, W, 0);
  sideShade.addColorStop(0, 'rgba(6, 24, 22, 0.42)');
  sideShade.addColorStop(0.2, 'rgba(6, 24, 22, 0)');
  sideShade.addColorStop(0.8, 'rgba(6, 24, 22, 0)');
  sideShade.addColorStop(1, 'rgba(6, 24, 22, 0.42)');
  ctx.fillStyle = sideShade;
  ctx.fillRect(0, 0, W, H);

  // 5) 吻部与下颌的奶油色块
  const muzzle = ctx.createRadialGradient(px(0), py(-0.36), 30, px(0), py(-0.36), 350);
  muzzle.addColorStop(0, 'rgba(245, 230, 196, 0.98)');
  muzzle.addColorStop(0.6, 'rgba(238, 219, 182, 0.94)');
  muzzle.addColorStop(1, 'rgba(238, 219, 182, 0)');
  ctx.fillStyle = muzzle;
  ctx.beginPath();
  ctx.ellipse(px(0), py(-0.38), 318, 300, 0, 0, Math.PI * 2);
  ctx.fill();
  const jaw = ctx.createLinearGradient(0, py(-0.58), 0, py(-0.98));
  jaw.addColorStop(0, 'rgba(240, 222, 184, 0.7)');
  jaw.addColorStop(1, 'rgba(236, 216, 176, 0.99)');
  ctx.fillStyle = jaw;
  ctx.beginPath();
  ctx.ellipse(px(0), py(-0.74), 268, 200, 0, 0, Math.PI * 2);
  ctx.fill();

  // 6) 眼窝阴影
  for (const side of [-1, 1]) {
    const ex = px(0.35 * side);
    const ey = py(0.17);
    const socket = ctx.createRadialGradient(ex, ey, 10, ex, ey, 125);
    socket.addColorStop(0, 'rgba(8, 30, 27, 0.34)');
    socket.addColorStop(1, 'rgba(8, 30, 27, 0)');
    ctx.fillStyle = socket;
    ctx.beginPath();
    ctx.ellipse(ex, ey, 125, 105, 0, 0, Math.PI * 2);
    ctx.fill();

    // 眉骨
    ctx.strokeStyle = 'rgba(10, 38, 34, 0.88)';
    ctx.lineWidth = 20;
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(ex - 100 * side, ey - 92);
    ctx.quadraticCurveTo(ex, ey - 132, ex + 100 * side, ey - 88);
    ctx.stroke();
  }

  // 7) 大眼睛
  for (const side of [-1, 1]) {
    const ex = px(0.35 * side);
    const ey = py(0.17);
    ctx.save();
    ctx.translate(ex, ey);
    ctx.rotate(-0.06 * side);
    // 眼白
    const sclera = ctx.createLinearGradient(0, -60, 0, 60);
    sclera.addColorStop(0, '#fff9e8');
    sclera.addColorStop(1, '#dfd0ae');
    ctx.beginPath();
    ctx.ellipse(0, 0, 78, 60, 0, 0, Math.PI * 2);
    ctx.fillStyle = sclera;
    ctx.fill();
    ctx.lineWidth = 8;
    ctx.strokeStyle = '#12312c';
    ctx.stroke();
    // 虹膜 / 竖瞳 / 高光
    ctx.beginPath();
    ctx.ellipse(0, 0, 40, 46, 0, 0, Math.PI * 2);
    ctx.fillStyle = '#c08a3c';
    ctx.fill();
    ctx.beginPath();
    ctx.ellipse(0, 1, 19, 34, 0, 0, Math.PI * 2);
    ctx.fillStyle = '#14251f';
    ctx.fill();
    ctx.beginPath();
    ctx.ellipse(-11, -13, 9, 11, 0, 0, Math.PI * 2);
    ctx.fillStyle = '#fdf8e8';
    ctx.fill();
    ctx.beginPath();
    ctx.ellipse(10, 15, 4, 4, 0, 0, Math.PI * 2);
    ctx.fillStyle = 'rgba(253, 248, 232, 0.75)';
    ctx.fill();
    // 上眼睑阴影
    ctx.beginPath();
    ctx.ellipse(0, -38, 74, 30, 0, Math.PI * 1.03, Math.PI * 1.97);
    ctx.strokeStyle = 'rgba(18, 49, 44, 0.45)';
    ctx.lineWidth = 11;
    ctx.stroke();
    ctx.restore();
  }

  // 7.5) 头顶小角与背脊纹路
  for (const side of [-1, 1]) {
    const hx = px(0.55 * side);
    const hy = py(0.70);
    ctx.save();
    ctx.translate(hx, hy);
    ctx.rotate(0.16 * side);
    ctx.beginPath();
    ctx.moveTo(-30, 32);
    ctx.lineTo(30, 32);
    ctx.lineTo(9 * side, -52);
    ctx.closePath();
    ctx.fillStyle = '#e7d6a9';
    ctx.fill();
    ctx.strokeStyle = 'rgba(14, 45, 40, 0.9)';
    ctx.lineWidth = 8;
    ctx.stroke();
    ctx.restore();
  }
  ctx.strokeStyle = 'rgba(9, 38, 34, 0.22)';
  ctx.lineWidth = 13;
  ctx.lineCap = 'round';
  for (let i = 0; i < 3; i++) {
    const y = py(0.60 - i * 0.11);
    ctx.beginPath();
    ctx.moveTo(px(-0.66), y + 10);
    ctx.quadraticCurveTo(px(0), y - 26, px(0.66), y + 10);
    ctx.stroke();
  }

  // 8) 鼻梁高光
  const bridge = ctx.createLinearGradient(px(0), py(0.05), px(0), py(-0.45));
  bridge.addColorStop(0, 'rgba(232, 246, 224, 0.0)');
  bridge.addColorStop(0.5, 'rgba(232, 246, 224, 0.22)');
  bridge.addColorStop(1, 'rgba(232, 246, 224, 0.0)');
  ctx.fillStyle = bridge;
  ctx.fillRect(px(-0.02), py(0.05), px(0.04) - px(-0.02), py(-0.45) - py(0.05));

  // 9) 鼻孔
  for (const side of [-1, 1]) {
    const nx = px(0.17 * side);
    const ny = py(-0.48);
    ctx.beginPath();
    ctx.ellipse(nx, ny, 26, 18, 0.22 * side, 0, Math.PI * 2);
    ctx.fillStyle = '#153a34';
    ctx.fill();
    ctx.beginPath();
    ctx.ellipse(nx - 5 * side, ny - 5, 8, 5, 0, 0, Math.PI * 2);
    ctx.fillStyle = 'rgba(210, 235, 210, 0.35)';
    ctx.fill();
  }

  // 10) 嘴缝 + 小尖牙
  const mx0 = px(-0.54);
  const mx1 = px(0.54);
  const my = py(-0.66);
  const lipY = py(-0.60);
  ctx.strokeStyle = '#163a35';
  ctx.lineWidth = 14;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(mx0, my);
  ctx.quadraticCurveTo(px(0), my + 64, mx1, my);
  ctx.stroke();
  // 下唇高光
  ctx.strokeStyle = 'rgba(250, 238, 206, 0.5)';
  ctx.lineWidth = 5;
  ctx.beginPath();
  ctx.moveTo(mx0 + 30, my + 18);
  ctx.quadraticCurveTo(px(0), my + 74, mx1 - 30, my + 18);
  ctx.stroke();
  // 牙
  for (let i = 0; i < 11; i++) {
    const t = 0.08 + (0.84 * i) / 10;
    const x = (1 - t) * (1 - t) * mx0 + 2 * (1 - t) * t * px(0) + t * t * mx1;
    const y = (1 - t) * (1 - t) * my + 2 * (1 - t) * t * (my + 64) + t * t * my;
    const w = i === 0 || i === 10 ? 24 : 18;
    const h = i === 0 || i === 10 ? 44 : 32;
    ctx.beginPath();
    ctx.moveTo(x - w, y);
    ctx.lineTo(x + w, y);
    ctx.lineTo(x, y - h);
    ctx.closePath();
    ctx.fillStyle = '#f5e9ca';
    ctx.fill();
    ctx.strokeStyle = 'rgba(22, 58, 53, 0.8)';
    ctx.lineWidth = 3;
    ctx.stroke();
  }
  // 嘴角
  for (const side of [-1, 1]) {
    ctx.beginPath();
    ctx.arc(mx0 * (side < 0 ? 1 : 0) + mx1 * (side > 0 ? 1 : 0), my, 10, 0, Math.PI * 2);
    ctx.fillStyle = '#163a35';
    ctx.fill();
  }
  // 唇上阴影让嘴部更有体积
  ctx.fillStyle = 'rgba(22, 58, 53, 0.12)';
  ctx.beginPath();
  ctx.ellipse(px(0), lipY + 18, 185, 34, 0, 0, Math.PI);
  ctx.fill();

  // 11) 脸颊红晕 + 雀斑
  for (const side of [-1, 1]) {
    const cx = px(0.6 * side);
    const cy = py(-0.24);
    const blush = ctx.createRadialGradient(cx, cy, 8, cx, cy, 95);
    blush.addColorStop(0, 'rgba(230, 146, 108, 0.18)');
    blush.addColorStop(1, 'rgba(230, 146, 108, 0)');
    ctx.fillStyle = blush;
    ctx.beginPath();
    ctx.ellipse(cx, cy, 95, 60, 0, 0, Math.PI * 2);
    ctx.fill();
    for (let i = 0; i < 4; i++) {
      ctx.beginPath();
      ctx.arc(cx - 36 + i * 24, cy + 10 + (i % 2) * 9, 3.4, 0, Math.PI * 2);
      ctx.fillStyle = 'rgba(40, 80, 66, 0.4)';
      ctx.fill();
    }
  }

  // 12) 额头纹路：两枚小月牙
  ctx.strokeStyle = 'rgba(12, 44, 39, 0.35)';
  ctx.lineWidth = 8;
  ctx.lineCap = 'round';
  for (const side of [-1, 1]) {
    ctx.beginPath();
    ctx.arc(px(0.17 * side), py(0.46), 42, Math.PI * 0.15, Math.PI * 0.85);
    ctx.stroke();
  }

  // 13) 边缘压暗，和面具厚度融合
  const vignette = ctx.createRadialGradient(W / 2, H / 2, H * 0.34, W / 2, H / 2, H * 0.72);
  vignette.addColorStop(0, 'rgba(4, 16, 14, 0)');
  vignette.addColorStop(1, 'rgba(4, 16, 14, 0.46)');
  ctx.fillStyle = vignette;
  ctx.fillRect(0, 0, W, H);

  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  return tex;
}

// ---------- 场景贴图 ----------

function createBackdropTexture() {
  const canvas = document.createElement('canvas');
  canvas.width = 1024;
  canvas.height = 1024;
  const ctx = canvas.getContext('2d');
  const g = ctx.createLinearGradient(0, 0, 0, 1024);
  g.addColorStop(0, '#05080c');
  g.addColorStop(0.42, '#0c161d');
  g.addColorStop(0.7, '#0a1218');
  g.addColorStop(1, '#05080c');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 1024, 1024);
  const spot = ctx.createRadialGradient(512, 400, 20, 512, 400, 460);
  spot.addColorStop(0, 'rgba(72, 156, 136, 0.32)');
  spot.addColorStop(0.55, 'rgba(40, 100, 92, 0.10)');
  spot.addColorStop(1, 'rgba(20, 60, 56, 0)');
  ctx.fillStyle = spot;
  ctx.fillRect(0, 0, 1024, 1024);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createRadialTexture(inner = 'rgba(0,0,0,0.55)', outer = 'rgba(0,0,0,0)') {
  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 256;
  const ctx = canvas.getContext('2d');
  const g = ctx.createRadialGradient(128, 128, 8, 128, 128, 126);
  g.addColorStop(0, inner);
  g.addColorStop(1, outer);
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 256, 256);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createPlaqueTexture() {
  const canvas = document.createElement('canvas');
  canvas.width = 512;
  canvas.height = 160;
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = '#0a1514';
  ctx.fillRect(0, 0, 512, 160);
  ctx.strokeStyle = 'rgba(227, 187, 119, 0.65)';
  ctx.lineWidth = 4;
  ctx.strokeRect(12, 12, 488, 136);
  ctx.fillStyle = '#e3bb77';
  ctx.font = '600 40px "PingFang SC", "Noto Sans SC", sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText('小岩龙 · 凹面面具', 256, 62);
  ctx.fillStyle = 'rgba(207, 200, 184, 0.65)';
  ctx.font = '400 22px "PingFang SC", "Noto Sans SC", sans-serif';
  ctx.fillText('HOLLOW-FACE STUDY / 2026', 256, 110);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

// ---------- 场景 ----------

export function createMaskScene() {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x070c11);
  scene.fog = new THREE.FogExp2(0x070c11, 0.028);

  const camera = new THREE.PerspectiveCamera(34, 1, 0.1, 60);
  camera.position.set(0, 0.5, 6);

  const faceTexture = createFaceTexture();
  const clipPlane = new THREE.Plane(new THREE.Vector3(1, 0, 0), 0.04);

  const matFace = new THREE.MeshStandardMaterial({
    map: faceTexture,
    roughness: 0.82,
    metalness: 0.04,
    side: THREE.DoubleSide,
    clippingPlanes: [],
  });
  const matCoarseWire = new THREE.MeshNormalMaterial({
    wireframe: true,
    side: THREE.DoubleSide,
  });
  const matNormal = new THREE.MeshNormalMaterial({ side: THREE.DoubleSide });
  const matRim = new THREE.MeshStandardMaterial({
    color: 0x173b37,
    roughness: 0.7,
    metalness: 0.18,
    side: THREE.DoubleSide,
    clippingPlanes: [],
  });

  const maskGroup = new THREE.Group();
  maskGroup.position.y = 0.02;
  scene.add(maskGroup);

  const faceMesh = new THREE.Mesh(buildFaceGeometry(-1, 1), matFace);
  faceMesh.name = 'face';
  const coarseWire = new THREE.Mesh(buildFaceGeometry(-1, 1, 36, 36), matCoarseWire);
  coarseWire.name = 'coarse-wire';
  coarseWire.visible = false;
  const rimMesh = new THREE.Mesh(buildRimGeometry(), matRim);
  rimMesh.name = 'rim';
  maskGroup.add(faceMesh, coarseWire, rimMesh);

  // 展台
  const pedestal = new THREE.Mesh(
    new THREE.CylinderGeometry(0.98, 1.16, 0.62, 56, 1),
    new THREE.MeshStandardMaterial({ color: 0x1a2327, roughness: 0.62, metalness: 0.22 }),
  );
  pedestal.position.y = -1.45;
  scene.add(pedestal);

  const brassRing = new THREE.Mesh(
    new THREE.TorusGeometry(0.985, 0.024, 8, 72),
    new THREE.MeshStandardMaterial({ color: 0xc69b55, roughness: 0.35, metalness: 0.75 }),
  );
  brassRing.rotation.x = Math.PI / 2;
  brassRing.position.y = -1.135;
  scene.add(brassRing);

  const plaque = new THREE.Mesh(
    new THREE.PlaneGeometry(1.05, 0.33),
    new THREE.MeshBasicMaterial({ map: createPlaqueTexture() }),
  );
  plaque.position.set(0, -1.31, 1.055);
  scene.add(plaque);

  // 背景墙 + 光晕 + 地面
  const backdrop = new THREE.Mesh(
    new THREE.PlaneGeometry(18, 10),
    new THREE.MeshBasicMaterial({ map: createBackdropTexture() }),
  );
  backdrop.position.set(0, 1.2, -4.6);
  scene.add(backdrop);

  const halo = new THREE.Sprite(new THREE.SpriteMaterial({
    map: createRadialTexture('rgba(104, 214, 182, 0.28)', 'rgba(104, 214, 182, 0)'),
    transparent: true,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
  }));
  halo.scale.set(7.4, 7.4, 1);
  halo.position.set(0, 0.7, -3.2);
  scene.add(halo);

  const floor = new THREE.Mesh(
    new THREE.PlaneGeometry(36, 36),
    new THREE.MeshStandardMaterial({ color: 0x0a1014, roughness: 1, metalness: 0 }),
  );
  floor.rotation.x = -Math.PI / 2;
  floor.position.y = -1.765;
  scene.add(floor);

  const contact = new THREE.Mesh(
    new THREE.PlaneGeometry(4.2, 4.2),
    new THREE.MeshBasicMaterial({
      map: createRadialTexture('rgba(0, 0, 0, 0.62)', 'rgba(0, 0, 0, 0)'),
      transparent: true,
      depthWrite: false,
    }),
  );
  contact.rotation.x = -Math.PI / 2;
  contact.position.y = -1.762;
  scene.add(contact);

  // 浮尘
  const dustCount = 150;
  const dustPos = new Float32Array(dustCount * 3);
  const dustRng = mulberry32(77);
  for (let i = 0; i < dustCount; i++) {
    dustPos[i * 3] = (dustRng() - 0.5) * 8;
    dustPos[i * 3 + 1] = -1.2 + dustRng() * 4.6;
    dustPos[i * 3 + 2] = -3.3 + dustRng() * 4.2;
  }
  const dustGeo = new THREE.BufferGeometry();
  dustGeo.setAttribute('position', new THREE.BufferAttribute(dustPos, 3));
  const dust = new THREE.Points(dustGeo, new THREE.PointsMaterial({
    color: 0x9fd8c7,
    size: 0.022,
    transparent: true,
    opacity: 0.38,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
  }));
  scene.add(dust);

  // 灯光
  const hemi = new THREE.HemisphereLight(0x94c9c0, 0x201812, 0.46);
  scene.add(hemi);

  const key = new THREE.DirectionalLight(0xffe3c2, 2.3);
  scene.add(key);
  const fill = new THREE.DirectionalLight(0x88a7ff, 0.55);
  fill.position.set(-4.5, 2.2, 3.6);
  scene.add(fill);
  const rim = new THREE.DirectionalLight(0x7cf0cd, 0.58);
  rim.position.set(2.6, 4.4, -4.2);
  scene.add(rim);

  let elapsed = 0;
  let builtSign = -1;
  let builtDepth = 1;
  let lastReveal = 'normal';

  function rebuild(sign, depth) {
    faceMesh.geometry.dispose();
    faceMesh.geometry = buildFaceGeometry(sign, depth);
    coarseWire.geometry.dispose();
    coarseWire.geometry = buildFaceGeometry(sign, depth, 36, 36);
    builtSign = sign;
    builtDepth = depth;
  }

  function statusFor(state, azEff) {
    if (state.geometry === 'convex') {
      return { level: 'warn', text: '凸面对照：几何本身已是凸脸' };
    }
    if (state.reveal === 'wire') return { level: 'off', text: '线框揭示：直接看见内凹骨架' };
    if (state.reveal === 'normals') return { level: 'off', text: '法线揭示：表面朝向暴露了凹陷' };
    if (state.reveal === 'clip') return { level: 'off', text: '剖面揭示：侧壁显示向内凹陷' };
    if (state.lightEl < 6) return { level: 'off', text: '光源在下方：阴影方向与凸脸矛盾' };
    if (Math.abs(azEff) > 55) return { level: 'warn', text: '侧视过强：面具边缘暴露厚度' };
    if (state.lightInt < 0.6) return { level: 'warn', text: '光照过弱：脸形线索不足' };
    if (state.depth < 0.62) return { level: 'warn', text: '凹深过浅：凹陷接近平板' };
    return { level: 'ok', text: '错觉成立：大脑把凹面补成凸脸' };
  }

  function update(state, dt) {
    elapsed += dt;

    if (state.geometry === 'convex') {
      if (builtSign !== 1 || builtDepth !== state.depth) rebuild(1, state.depth);
    } else if (builtSign !== -1 || builtDepth !== state.depth) {
      rebuild(-1, state.depth);
    }

    // 揭示模式
    const wireMode = state.reveal === 'wire';
    faceMesh.visible = !wireMode;
    coarseWire.visible = wireMode;
    let material = matFace;
    if (state.reveal === 'normals') material = matNormal;
    if (faceMesh.material !== material) faceMesh.material = material;
    rimMesh.visible = state.reveal !== 'normals';
    if (lastReveal !== state.reveal) {
      const clip = state.reveal === 'clip';
      matFace.clippingPlanes = clip ? [clipPlane] : [];
      matRim.clippingPlanes = clip ? [clipPlane] : [];
      matFace.needsUpdate = true;
      matRim.needsUpdate = true;
      lastReveal = state.reveal;
    }
    matFace.color.setScalar(state.matLum);

    const autoOffset = state.autoRotate ? Math.sin(elapsed * 0.42) * 24 : 0;
    const azEff = state.az + autoOffset;
    const az = azEff * DEG;
    const el = state.el * DEG;
    const fit = camera.aspect < 0.95 ? 1.52 : camera.aspect < 1.2 ? 1.3 : camera.aspect < 1.45 ? 1.1 : 1.0;
    const radius = state.radius * fit;
    camera.position.set(
      Math.sin(az) * Math.cos(el) * radius,
      0.1 + Math.sin(el) * radius,
      Math.cos(az) * Math.cos(el) * radius,
    );
    camera.lookAt(0, 0.06, 0);

    const lightAz = state.lightAz * DEG;
    const lightEl = state.lightEl * DEG;
    const lr = 7.5;
    key.position.set(
      Math.sin(lightAz) * Math.cos(lightEl) * lr,
      Math.sin(lightEl) * lr,
      Math.cos(lightAz) * Math.cos(lightEl) * lr,
    );
    key.intensity = state.lightInt;
    fill.intensity = 0.18 + state.lightInt * 0.1;

    const status = statusFor(state, azEff);

    dust.rotation.y += dt * 0.015;
    halo.material.opacity = 0.85 + Math.sin(elapsed * 0.6) * 0.06;

    return {
      view: Math.round(azEff),
      geom: state.geometry === 'convex' ? '凸面' : '凹面',
      light: `${Math.round(state.lightAz)}° / ${Math.round(state.lightEl)}°`,
      level: status.level,
      status: status.text,
    };
  }

  return {
    scene,
    camera,
    update,
    material: matFace,
    debug: { faceMesh, coarseWire, rimMesh, key },
  };
}
