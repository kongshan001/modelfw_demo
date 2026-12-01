// 场景 B · 蒙娜丽莎效应
// 原创程序化肖像：Canvas 手绘 + 2.5D 纸偶 + 可切换的固定/追踪瞳孔。
// 不复制任何参考视频或名画内容。

import * as THREE from 'three';

const DEG = Math.PI / 180;
const CARD_W = 1.6;
const CARD_H = 2.0;
const EYE_UV = [
  { px: 410, py: 500 },
  { px: 614, py: 500 },
];
const EYE_X = EYE_UV.map((e) => (e.px / 1024 - 0.5) * CARD_W);
const EYE_Y = (0.5 - EYE_UV[0].py / 1280) * CARD_H;
const EYE_R = 0.055;
const MAX_PUPIL = 0.036;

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

// ---------- 角色贴图（透明背景，1024×1280） ----------

function createCharacterTexture() {
  const W = 1024;
  const H = 1280;
  const canvas = document.createElement('canvas');
  canvas.width = W;
  canvas.height = H;
  const ctx = canvas.getContext('2d');
  ctx.clearRect(0, 0, W, H);

  const outline = '#f3e7ca';
  const fur = '#e8c79d';
  const furDark = '#c89565';
  const furLight = '#f6e3c2';
  const coat = '#2f4f52';
  const coatDark = '#223c40';
  const scarf = '#d0704c';
  const scarfDark = '#a95038';
  const ink = '#3a2a22';

  // 鹿角（在头后方）
  ctx.strokeStyle = outline;
  ctx.lineWidth = 22;
  ctx.lineCap = 'round';
  for (const side of [-1, 1]) {
    const bx = 512 + 118 * side;
    const by = 330;
    ctx.beginPath();
    ctx.moveTo(bx, by);
    ctx.quadraticCurveTo(bx + 34 * side, 210, bx + 18 * side, 96);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(bx + 20 * side, 205);
    ctx.quadraticCurveTo(bx + 86 * side, 165, bx + 104 * side, 118);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(bx + 12 * side, 150);
    ctx.quadraticCurveTo(bx - 34 * side, 120, bx - 40 * side, 74);
    ctx.stroke();
  }
  ctx.strokeStyle = '#8a6544';
  ctx.lineWidth = 12;
  for (const side of [-1, 1]) {
    const bx = 512 + 118 * side;
    const by = 330;
    ctx.beginPath();
    ctx.moveTo(bx, by);
    ctx.quadraticCurveTo(bx + 34 * side, 210, bx + 18 * side, 96);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(bx + 20 * side, 205);
    ctx.quadraticCurveTo(bx + 86 * side, 165, bx + 104 * side, 118);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(bx + 12 * side, 150);
    ctx.quadraticCurveTo(bx - 34 * side, 120, bx - 40 * side, 74);
    ctx.stroke();
  }

  // 耳朵
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.translate(512 + 258 * side, 398);
    ctx.rotate(0.48 * side);
    ctx.beginPath();
    ctx.ellipse(0, -70, 66, 138, 0, 0, Math.PI * 2);
    ctx.fillStyle = '#f3e7ca';
    ctx.fill();
    ctx.strokeStyle = outline;
    ctx.lineWidth = 10;
    ctx.stroke();
    ctx.beginPath();
    ctx.ellipse(0, -64, 40, 100, 0, 0, Math.PI * 2);
    ctx.fillStyle = '#d98d75';
    ctx.fill();
    ctx.restore();
  }

  // 肩 / 大衣
  ctx.beginPath();
  ctx.moveTo(196, 1280);
  ctx.bezierCurveTo(196, 1064, 292, 986, 410, 950);
  ctx.lineTo(614, 950);
  ctx.bezierCurveTo(732, 986, 828, 1064, 828, 1280);
  ctx.closePath();
  ctx.fillStyle = coat;
  ctx.fill();
  ctx.strokeStyle = outline;
  ctx.lineWidth = 9;
  ctx.stroke();
  // 大衣门襟与扣子
  ctx.strokeStyle = coatDark;
  ctx.lineWidth = 8;
  ctx.beginPath();
  ctx.moveTo(512, 980);
  ctx.lineTo(512, 1270);
  ctx.stroke();
  ctx.fillStyle = '#d8b06a';
  for (let i = 0; i < 3; i++) {
    ctx.beginPath();
    ctx.arc(512, 1100 + i * 62, 8, 0, Math.PI * 2);
    ctx.fill();
  }

  // 围巾
  ctx.beginPath();
  ctx.moveTo(318, 946);
  ctx.quadraticCurveTo(512, 1016, 706, 946);
  ctx.lineTo(694, 1012);
  ctx.quadraticCurveTo(512, 1076, 330, 1012);
  ctx.closePath();
  ctx.fillStyle = scarf;
  ctx.fill();
  ctx.strokeStyle = outline;
  ctx.lineWidth = 7;
  ctx.stroke();
  ctx.strokeStyle = scarfDark;
  ctx.lineWidth = 6;
  ctx.beginPath();
  ctx.moveTo(380, 982);
  ctx.quadraticCurveTo(512, 1032, 644, 982);
  ctx.stroke();
  // 围巾垂下的尾端
  ctx.beginPath();
  ctx.moveTo(672, 982);
  ctx.quadraticCurveTo(756, 1090, 716, 1204);
  ctx.lineTo(662, 1188);
  ctx.quadraticCurveTo(700, 1096, 630, 1008);
  ctx.closePath();
  ctx.fillStyle = scarfDark;
  ctx.fill();
  ctx.strokeStyle = outline;
  ctx.lineWidth = 6;
  ctx.stroke();

  // 头
  ctx.beginPath();
  ctx.ellipse(512, 526, 262, 264, 0, 0, Math.PI * 2);
  ctx.fillStyle = fur;
  ctx.fill();
  ctx.strokeStyle = outline;
  ctx.lineWidth = 12;
  ctx.stroke();

  // 面部上方柔光
  const headGlow = ctx.createRadialGradient(452, 410, 20, 452, 410, 330);
  headGlow.addColorStop(0, 'rgba(255, 248, 226, 0.5)');
  headGlow.addColorStop(0.65, 'rgba(255, 248, 226, 0)');
  ctx.fillStyle = headGlow;
  ctx.beginPath();
  ctx.ellipse(512, 526, 260, 262, 0, 0, Math.PI * 2);
  ctx.fill();

  // 脸侧阴影
  const cheekShade = ctx.createLinearGradient(280, 0, 744, 0);
  cheekShade.addColorStop(0, 'rgba(150, 96, 58, 0.20)');
  cheekShade.addColorStop(0.25, 'rgba(150, 96, 58, 0)');
  cheekShade.addColorStop(0.75, 'rgba(150, 96, 58, 0)');
  cheekShade.addColorStop(1, 'rgba(150, 96, 58, 0.22)');
  ctx.fillStyle = cheekShade;
  ctx.beginPath();
  ctx.ellipse(512, 526, 260, 262, 0, 0, Math.PI * 2);
  ctx.fill();

  // 额发
  ctx.beginPath();
  ctx.moveTo(420, 330);
  ctx.quadraticCurveTo(470, 250, 540, 300);
  ctx.quadraticCurveTo(590, 250, 620, 330);
  ctx.quadraticCurveTo(512, 296, 420, 330);
  ctx.closePath();
  ctx.fillStyle = furDark;
  ctx.fill();
  ctx.strokeStyle = outline;
  ctx.lineWidth = 8;
  ctx.stroke();

  // 眉
  ctx.strokeStyle = '#8f6038';
  ctx.lineWidth = 12;
  ctx.lineCap = 'round';
  for (const side of [-1, 1]) {
    ctx.beginPath();
    ctx.moveTo(512 + 65 * side, 420);
    ctx.quadraticCurveTo(512 + 110 * side, 396, 512 + 148 * side, 420);
    ctx.stroke();
  }

  // 眼白（瞳孔由 3D 圆片绘制）
  for (const e of EYE_UV) {
    ctx.save();
    ctx.translate(e.px, e.py);
    const sclera = ctx.createLinearGradient(0, -52, 0, 52);
    sclera.addColorStop(0, '#fffaf0');
    sclera.addColorStop(1, '#e3d4b4');
    ctx.beginPath();
    ctx.ellipse(0, 0, 64, 48, 0, 0, Math.PI * 2);
    ctx.fillStyle = sclera;
    ctx.fill();
    ctx.strokeStyle = ink;
    ctx.lineWidth = 7;
    ctx.stroke();
    // 上眼睑
    ctx.beginPath();
    ctx.ellipse(0, -27, 60, 26, 0, Math.PI * 1.02, Math.PI * 1.98);
    ctx.strokeStyle = 'rgba(58, 42, 34, 0.55)';
    ctx.lineWidth = 9;
    ctx.stroke();
    ctx.restore();
  }

  // 口鼻
  const muzzle = ctx.createRadialGradient(512, 604, 10, 512, 604, 175);
  muzzle.addColorStop(0, furLight);
  muzzle.addColorStop(1, 'rgba(246, 227, 194, 0.72)');
  ctx.fillStyle = muzzle;
  ctx.beginPath();
  ctx.ellipse(512, 626, 166, 132, 0, 0, Math.PI * 2);
  ctx.fill();
  // 鼻
  ctx.beginPath();
  ctx.moveTo(478, 566);
  ctx.quadraticCurveTo(512, 540, 546, 566);
  ctx.quadraticCurveTo(536, 606, 512, 606);
  ctx.quadraticCurveTo(488, 606, 478, 566);
  ctx.closePath();
  ctx.fillStyle = '#5a3a2e';
  ctx.fill();
  ctx.strokeStyle = outline;
  ctx.lineWidth = 5;
  ctx.stroke();
  // 嘴
  ctx.strokeStyle = ink;
  ctx.lineWidth = 7;
  ctx.beginPath();
  ctx.moveTo(512, 606);
  ctx.lineTo(512, 640);
  ctx.stroke();
  ctx.beginPath();
  ctx.moveTo(448, 662);
  ctx.quadraticCurveTo(512, 714, 576, 662);
  ctx.stroke();
  // 下唇高光
  ctx.strokeStyle = 'rgba(255, 246, 222, 0.6)';
  ctx.lineWidth = 4;
  ctx.beginPath();
  ctx.moveTo(470, 678);
  ctx.quadraticCurveTo(512, 704, 554, 678);
  ctx.stroke();

  // 腮红 + 雀斑
  for (const side of [-1, 1]) {
    const cx = 512 + 196 * side;
    const cy = 636;
    const blush = ctx.createRadialGradient(cx, cy, 6, cx, cy, 78);
    blush.addColorStop(0, 'rgba(224, 132, 102, 0.28)');
    blush.addColorStop(1, 'rgba(224, 132, 102, 0)');
    ctx.fillStyle = blush;
    ctx.beginPath();
    ctx.ellipse(cx, cy, 78, 50, 0, 0, Math.PI * 2);
    ctx.fill();
    for (let i = 0; i < 3; i++) {
      ctx.beginPath();
      ctx.arc(cx - 26 + i * 26, cy + 6 + (i % 2) * 8, 3.2, 0, Math.PI * 2);
      ctx.fillStyle = 'rgba(122, 74, 48, 0.42)';
      ctx.fill();
    }
  }

  // 下巴绒毛
  ctx.strokeStyle = furDark;
  ctx.lineWidth = 5;
  ctx.lineCap = 'round';
  for (const dx of [-40, 0, 40]) {
    ctx.beginPath();
    ctx.moveTo(512 + dx, 748);
    ctx.quadraticCurveTo(512 + dx + 8, 776, 512 + dx + 2, 792);
    ctx.stroke();
  }

  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  return tex;
}

// ---------- 背景画 / 展签 ----------

function createPaintingTexture() {
  const W = 1024;
  const H = 1280;
  const canvas = document.createElement('canvas');
  canvas.width = W;
  canvas.height = H;
  const ctx = canvas.getContext('2d');

  const sky = ctx.createLinearGradient(0, 0, 0, H);
  sky.addColorStop(0, '#241a31');
  sky.addColorStop(0.42, '#5d3949');
  sky.addColorStop(0.66, '#b56f55');
  sky.addColorStop(0.82, '#e2a465');
  sky.addColorStop(1, '#2a1c24');
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, W, H);

  // 星星
  const rng = mulberry32(4242);
  for (let i = 0; i < 90; i++) {
    const x = rng() * W;
    const y = rng() * H * 0.5;
    const r = rng() * 2.1 + 0.4;
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.fillStyle = `rgba(255, 240, 210, ${0.18 + rng() * 0.5})`;
    ctx.fill();
  }

  // 月亮
  const moonX = 722;
  const moonY = 318;
  const moonGlow = ctx.createRadialGradient(moonX, moonY, 20, moonX, moonY, 250);
  moonGlow.addColorStop(0, 'rgba(255, 236, 196, 0.5)');
  moonGlow.addColorStop(1, 'rgba(255, 236, 196, 0)');
  ctx.fillStyle = moonGlow;
  ctx.beginPath();
  ctx.arc(moonX, moonY, 250, 0, Math.PI * 2);
  ctx.fill();
  ctx.beginPath();
  ctx.arc(moonX, moonY, 116, 0, Math.PI * 2);
  ctx.fillStyle = '#f7e7bd';
  ctx.fill();
  ctx.beginPath();
  ctx.arc(moonX - 30, moonY - 18, 20, 0, Math.PI * 2);
  ctx.arc(moonX + 28, moonY + 30, 13, 0, Math.PI * 2);
  ctx.arc(moonX + 12, moonY - 44, 9, 0, Math.PI * 2);
  ctx.fillStyle = 'rgba(206, 178, 128, 0.35)';
  ctx.fill();

  // 鸟
  ctx.strokeStyle = 'rgba(38, 26, 38, 0.65)';
  ctx.lineWidth = 3;
  for (let i = 0; i < 5; i++) {
    const bx = 180 + i * 64;
    const by = 250 + (i % 3) * 42;
    ctx.beginPath();
    ctx.moveTo(bx - 12, by);
    ctx.quadraticCurveTo(bx - 4, by - 7, bx, by);
    ctx.quadraticCurveTo(bx + 4, by - 7, bx + 12, by);
    ctx.stroke();
  }

  // 远山
  const hills = [
    { color: '#4a2e42', base: 820, amp: 100, freq: 1.4, phase: 0.4 },
    { color: '#362335', base: 930, amp: 130, freq: 1.9, phase: 2.1 },
    { color: '#211726', base: 1060, amp: 90, freq: 2.7, phase: 4.2 },
  ];
  for (const h of hills) {
    ctx.beginPath();
    ctx.moveTo(0, H);
    for (let x = 0; x <= W; x += 12) {
      const y = h.base + Math.sin((x / W) * Math.PI * h.freq + h.phase) * h.amp
        + Math.sin((x / W) * Math.PI * h.freq * 2.7 + h.phase * 0.7) * h.amp * 0.24;
      ctx.lineTo(x, y);
    }
    ctx.lineTo(W, H);
    ctx.closePath();
    ctx.fillStyle = h.color;
    ctx.fill();
  }

  // 近景树与湖
  ctx.fillStyle = '#171019';
  ctx.beginPath();
  ctx.moveTo(0, 1190);
  ctx.quadraticCurveTo(300, 1120, 520, 1180);
  ctx.quadraticCurveTo(760, 1240, 1024, 1160);
  ctx.lineTo(1024, 1280);
  ctx.lineTo(0, 1280);
  ctx.closePath();
  ctx.fill();
  ctx.strokeStyle = '#171019';
  ctx.lineWidth = 10;
  ctx.lineCap = 'round';
  ctx.beginPath();
  ctx.moveTo(172, 1182);
  ctx.quadraticCurveTo(186, 1060, 172, 950);
  ctx.stroke();
  for (let i = 0; i < 5; i++) {
    const ang = -0.9 + i * 0.42;
    ctx.beginPath();
    ctx.moveTo(172, 1000 + i * 26);
    ctx.lineTo(172 + Math.cos(ang) * 92, 1000 + i * 26 - Math.abs(Math.sin(ang)) * 70);
    ctx.stroke();
  }

  // 月光倒影：碎光，而不是硬边矩形
  for (let i = 0; i < 26; i++) {
    const y = 902 + i * 14;
    const w = 86 * (1 - i / 30) + 10 + Math.sin(i * 1.7) * 8;
    const alpha = 0.13 * (1 - i / 28);
    ctx.fillStyle = `rgba(247, 231, 189, ${alpha.toFixed(3)})`;
    ctx.beginPath();
    ctx.ellipse(722 + Math.sin(i * 0.9) * 7, y, w, 3.1, 0, 0, Math.PI * 2);
    ctx.fill();
  }

  // 画布质感
  const rng2 = mulberry32(99);
  for (let i = 0; i < 1600; i++) {
    ctx.fillStyle = `rgba(255, 240, 210, ${rng2() * 0.025})`;
    ctx.fillRect(rng2() * W, rng2() * H, 1 + rng2() * 2, 1 + rng2() * 2);
  }
  const vignette = ctx.createRadialGradient(W / 2, H / 2, H * 0.36, W / 2, H / 2, H * 0.78);
  vignette.addColorStop(0, 'rgba(10, 6, 12, 0)');
  vignette.addColorStop(1, 'rgba(10, 6, 12, 0.5)');
  ctx.fillStyle = vignette;
  ctx.fillRect(0, 0, W, H);

  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  return tex;
}

function createPlaqueTexture() {
  const canvas = document.createElement('canvas');
  canvas.width = 512;
  canvas.height = 150;
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = '#120e10';
  ctx.fillRect(0, 0, 512, 150);
  ctx.strokeStyle = 'rgba(227, 187, 119, 0.55)';
  ctx.lineWidth = 3;
  ctx.strokeRect(10, 10, 492, 130);
  ctx.textAlign = 'center';
  ctx.fillStyle = '#e3bb77';
  ctx.font = '600 40px "Songti SC", "Noto Serif SC", "PingFang SC", serif';
  ctx.fillText('《回望》', 256, 62);
  ctx.fillStyle = 'rgba(207, 200, 184, 0.66)';
  ctx.font = '400 21px "PingFang SC", "Noto Sans SC", sans-serif';
  ctx.fillText('程序化纸偶 · 蒙娜丽莎效应实验 / 2026', 256, 108);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createWallTexture() {
  const canvas = document.createElement('canvas');
  canvas.width = 512;
  canvas.height = 512;
  const ctx = canvas.getContext('2d');
  const g = ctx.createLinearGradient(0, 0, 0, 512);
  g.addColorStop(0, '#130e16');
  g.addColorStop(0.55, '#1c141c');
  g.addColorStop(1, '#0b090d');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 512, 512);
  const spot = ctx.createRadialGradient(256, 200, 10, 256, 200, 280);
  spot.addColorStop(0, 'rgba(150, 96, 70, 0.28)');
  spot.addColorStop(1, 'rgba(150, 96, 70, 0)');
  ctx.fillStyle = spot;
  ctx.fillRect(0, 0, 512, 512);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createShadowTexture() {
  const canvas = document.createElement('canvas');
  canvas.width = 256;
  canvas.height = 256;
  const ctx = canvas.getContext('2d');
  const g = ctx.createRadialGradient(128, 128, 8, 128, 128, 126);
  g.addColorStop(0, 'rgba(0, 0, 0, 0.62)');
  g.addColorStop(1, 'rgba(0, 0, 0, 0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 256, 256);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

// ---------- 场景 ----------

export function createPortraitScene() {
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x0a080c);
  scene.fog = new THREE.FogExp2(0x0a080c, 0.03);

  const camera = new THREE.PerspectiveCamera(38, 1, 0.1, 60);
  camera.position.set(0, 0.5, 6);

  // 墙与地面
  const wall = new THREE.Mesh(
    new THREE.PlaneGeometry(16, 9),
    new THREE.MeshBasicMaterial({ map: createWallTexture() }),
  );
  wall.position.set(0, 1.4, -1.8);
  scene.add(wall);

  const floor = new THREE.Mesh(
    new THREE.PlaneGeometry(30, 30),
    new THREE.MeshStandardMaterial({ color: 0x0d0a0e, roughness: 1 }),
  );
  floor.rotation.x = -Math.PI / 2;
  floor.position.y = -1.62;
  scene.add(floor);

  const shadow = new THREE.Mesh(
    new THREE.PlaneGeometry(4.6, 4.0),
    new THREE.MeshBasicMaterial({ map: createShadowTexture(), transparent: true, depthWrite: false }),
  );
  shadow.rotation.x = -Math.PI / 2;
  shadow.position.set(0, -1.615, 0.1);
  scene.add(shadow);

  // 画框与背景画
  const painting = new THREE.Mesh(
    new THREE.PlaneGeometry(2.2, 2.75),
    new THREE.MeshBasicMaterial({ map: createPaintingTexture() }),
  );
  painting.position.set(0, 0.35, 0);
  scene.add(painting);

  const frameMat = new THREE.MeshStandardMaterial({
    color: 0x7a5a3a,
    roughness: 0.42,
    metalness: 0.55,
  });
  const frameDepth = 0.14;
  const bar = (w, h, x, y) => {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(w, h, frameDepth), frameMat);
    mesh.position.set(x, y, 0.05);
    scene.add(mesh);
  };
  bar(2.44, 0.14, 0, 1.79);   // 上
  bar(2.44, 0.14, 0, -1.09);  // 下
  bar(0.14, 3.02, -1.15, 0.35); // 左
  bar(0.14, 3.02, 1.15, 0.35);  // 右

  const plaque = new THREE.Mesh(
    new THREE.PlaneGeometry(1.15, 0.34),
    new THREE.MeshBasicMaterial({ map: createPlaqueTexture() }),
  );
  plaque.position.set(0, -1.22, 0.2);
  scene.add(plaque);

  // 角色纸偶
  const character = new THREE.Group();
  character.position.set(0, 0.45, 0.55);
  scene.add(character);

  const card = new THREE.Mesh(
    new THREE.PlaneGeometry(CARD_W, CARD_H),
    new THREE.MeshStandardMaterial({
      map: createCharacterTexture(),
      transparent: true,
      alphaTest: 0.38,
      roughness: 0.92,
      metalness: 0,
      side: THREE.FrontSide,
    }),
  );
  card.name = 'portrait-card';
  character.add(card);

  // 纸偶背面的柔和投影（固定在画前）
  const cardShadow = new THREE.Mesh(
    new THREE.PlaneGeometry(2.0, 2.35),
    new THREE.MeshBasicMaterial({
      map: createShadowTexture(),
      transparent: true,
      opacity: 0.5,
      depthWrite: false,
    }),
  );
  cardShadow.position.set(0, 0.45, 0.12);
  scene.add(cardShadow);

  // 瞳孔（独立几何，可移动）
  const pupilMeshes = [];
  for (const [i, ex] of EYE_X.entries()) {
    const group = new THREE.Group();
    const irisMat = new THREE.MeshBasicMaterial({ color: 0xb97b3e });
    const pupilMat = new THREE.MeshBasicMaterial({ color: 0x1a120c });
    const glintMat = new THREE.MeshBasicMaterial({ color: 0xfff6e0 });
    const iris = new THREE.Mesh(new THREE.CircleGeometry(0.046, 32), irisMat);
    const pupil = new THREE.Mesh(new THREE.CircleGeometry(0.032, 32), pupilMat);
    pupil.position.z = 0.001;
    const glint = new THREE.Mesh(new THREE.CircleGeometry(0.009, 16), glintMat);
    glint.position.set(-0.012, 0.014, 0.002);
    group.add(iris, pupil, glint);
    group.position.set(ex, EYE_Y, 0.014);
    group.name = `pupil-${i}`;
    character.add(group);
    pupilMeshes.push(group);
  }

  // 视线指示箭头（真实朝向，不是“感觉”）
  const gazeMat = new THREE.MeshBasicMaterial({
    color: 0xffb08a,
    transparent: true,
    opacity: 0.6,
    depthWrite: false,
  });
  const gazeArrow = new THREE.Group();
  const gazeShaft = new THREE.Mesh(new THREE.CylinderGeometry(0.0075, 0.0075, 1.5, 8), gazeMat);
  gazeShaft.rotation.x = Math.PI / 2;
  gazeShaft.position.z = 0.75;
  const gazeTip = new THREE.Mesh(new THREE.ConeGeometry(0.028, 0.1, 12), gazeMat);
  gazeTip.rotation.x = Math.PI / 2;
  gazeTip.position.z = 1.55;
  gazeArrow.add(gazeShaft, gazeTip);
  scene.add(gazeArrow);
  const Z_AXIS = new THREE.Vector3(0, 0, 1);

  // 灯光
  scene.add(new THREE.HemisphereLight(0xb5cbd8, 0x1a1210, 0.32));
  const key = new THREE.DirectionalLight(0xffd8b0, 2.35);
  key.position.set(3.6, 4.6, 4.4);
  scene.add(key);
  const fill = new THREE.DirectionalLight(0x8fa9ff, 0.5);
  fill.position.set(-4.2, 2.4, 3.2);
  scene.add(fill);
  const rim = new THREE.DirectionalLight(0xffb27a, 0.45);
  rim.position.set(0.8, 3.2, -3.4);
  scene.add(rim);

  // 光晕
  const glow = new THREE.Sprite(new THREE.SpriteMaterial({
    map: createShadowTexture(),
    color: 0xc98a5f,
    transparent: true,
    opacity: 0.35,
    blending: THREE.AdditiveBlending,
    depthWrite: false,
  }));
  glow.scale.set(6.2, 6.2, 1);
  glow.position.set(0, 0.9, -1.0);
  scene.add(glow);

  // 浮尘
  const dustCount = 90;
  const dustPos = new Float32Array(dustCount * 3);
  const rng = mulberry32(5150);
  for (let i = 0; i < dustCount; i++) {
    dustPos[i * 3] = (rng() - 0.5) * 6;
    dustPos[i * 3 + 1] = -1.2 + rng() * 3.6;
    dustPos[i * 3 + 2] = -1.0 + rng() * 3.0;
  }
  const dustGeo = new THREE.BufferGeometry();
  dustGeo.setAttribute('position', new THREE.BufferAttribute(dustPos, 3));
  const dust = new THREE.Points(dustGeo, new THREE.PointsMaterial({
    color: 0xffd2a8,
    size: 0.018,
    transparent: true,
    opacity: 0.28,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
  }));
  scene.add(dust);

  let elapsed = 0;

  function wrapDeg(a) {
    let x = a;
    while (x > 180) x -= 360;
    while (x < -180) x += 360;
    return x;
  }

  function update(state, dt) {
    elapsed += dt;

    const autoOffset = state.autoPan ? Math.sin(elapsed * 0.4) * 16 : 0;
    const panEff = THREE.MathUtils.clamp(state.pan + autoOffset, -46, 46);
    const yaw = state.yaw;
    character.rotation.y = yaw * DEG;
    character.updateWorldMatrix(true, false);

    const fit = camera.aspect < 0.95 ? 1.38 : camera.aspect < 1.2 ? 1.2 : 1.0;
    const radius = state.dist * fit;
    const target = new THREE.Vector3(0, 0.32, 0.12);
    const panRad = panEff * DEG;
    camera.position.set(
      target.x + Math.sin(panRad) * radius,
      target.y + 0.06,
      target.z + Math.cos(panRad) * radius,
    );
    camera.lookAt(target);

    // 瞳孔位置
    const cameraLocal = character.worldToLocal(camera.position.clone());
    const eyeMidLocal = new THREE.Vector3(0, EYE_Y, 0.014);
    let pupilErrorRad = 0;
    let clamped = false;
    const aimRad = state.eyeAim * DEG;

    for (let i = 0; i < 2; i++) {
      const eyePos = new THREE.Vector3(EYE_X[i], EYE_Y, 0.014);
      let offX = 0;
      let offY = 0;
      if (state.eyeMode === 'tracking') {
        const dir = cameraLocal.clone().sub(eyePos).normalize();
        const desiredLen = Math.hypot(dir.x, dir.y) * EYE_R;
        const clampedLen = Math.min(desiredLen, MAX_PUPIL);
        const inv = Math.hypot(dir.x, dir.y) || 1;
        offX = (dir.x / inv) * clampedLen;
        offY = (dir.y / inv) * clampedLen;
        const desiredAngle = Math.acos(THREE.MathUtils.clamp(dir.z, -1, 1));
        const achieved = Math.asin(THREE.MathUtils.clamp(clampedLen / EYE_R, 0, 1));
        const err = Math.max(0, desiredAngle - achieved);
        pupilErrorRad = Math.max(pupilErrorRad, err);
        if (desiredLen > MAX_PUPIL + 1e-5) clamped = true;
      } else {
        offX = (state.eyeAim / 12) * MAX_PUPIL;
        offY = 0;
      }
      pupilMeshes[i].position.set(EYE_X[i] + offX, EYE_Y + offY, 0.014);
    }

    let errorDeg;
    if (state.eyeMode === 'tracking') {
      errorDeg = pupilErrorRad / DEG;
    } else {
      errorDeg = Math.abs(wrapDeg(panEff - yaw - state.eyeAim));
    }

    // 视线指示箭头
    const midWorld = character.localToWorld(eyeMidLocal.clone());
    let dirWorld;
    if (state.eyeMode === 'tracking') {
      dirWorld = camera.position.clone().sub(midWorld).normalize();
    } else {
      dirWorld = new THREE.Vector3(Math.sin(aimRad), 0, Math.cos(aimRad))
        .applyQuaternion(character.quaternion)
        .normalize();
    }
    gazeArrow.position.copy(midWorld).addScaledVector(dirWorld, 0.18);
    gazeArrow.quaternion.setFromUnitVectors(Z_AXIS, dirWorld);
    gazeMat.color.setHex(errorDeg > 5 ? 0xff8a7a : 0xffc39a);

    dust.rotation.y += dt * 0.012;

    let level = 'ok';
    let status;
    if (state.eyeMode === 'tracking') {
      if (clamped) {
        level = 'warn';
        status = `真实追踪：眼球到达转动极限（误差 ${errorDeg.toFixed(1)}°）`;
      } else {
        status = '真实追踪：瞳孔一直对着你（误差 ≈0°）';
      }
    } else if (errorDeg <= 5) {
      status = `错觉成立：误差 ${errorDeg.toFixed(1)}°（≤5°）`;
    } else {
      level = 'off';
      status = `错觉失效：误差 ${errorDeg.toFixed(1)}°（>5°）`;
    }

    return {
      yaw: Math.round(yaw),
      pan: Math.round(panEff),
      error: errorDeg,
      mode: state.eyeMode === 'tracking' ? '真实追踪' : '画中固定',
      level,
      status,
      clamped,
    };
  }

  return {
    scene,
    camera,
    update,
    debug: { character, card, cardShadow, pupilMeshes, gazeArrow, key },
  };
}
