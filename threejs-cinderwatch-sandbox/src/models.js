// 微光沙盘 · 程序化模型（全部由代码生成，无外部资产）
import * as THREE from 'three';
import { TOWERS } from './data.js';

const _v = new THREE.Vector3();
const _n = new THREE.Vector3();
const _m = new THREE.Matrix4();
const _q = new THREE.Quaternion();
const _e = new THREE.Euler();
const _s = new THREE.Vector3();
const _c = new THREE.Color();

function part(geo, x, y, z, color, rx = 0, ry = 0, rz = 0, sx = 1, sy = 1, sz = 1) {
  return { geo, x, y, z, color, rx, ry, rz, sx, sy, sz };
}

export function box(w, h, d, x, y, z, color, ry = 0, rx = 0, rz = 0) {
  return part(new THREE.BoxGeometry(w, h, d), x, y, z, color, rx, ry, rz);
}

export function cone(r, h, seg, x, y, z, color, ry = 0) {
  return part(new THREE.ConeGeometry(r, h, seg), x, y, z, color, 0, ry, 0);
}

export function octa(r, x, y, z, color) {
  return part(new THREE.OctahedronGeometry(r, 0), x, y, z, color);
}

export function cyl(rt, rb, h, seg, x, y, z, color) {
  return part(new THREE.CylinderGeometry(rt, rb, h, seg), x, y, z, color);
}

// 将多个盒/锥/八面体合并成单个带顶点色的几何体
export function mergeParts(parts) {
  const pos = [], nor = [], col = [], idx = [];
  let offset = 0;
  for (const p of parts) {
    const geo = p.geo;
    const pa = geo.attributes.position;
    const na = geo.attributes.normal;
    const ia = geo.index;
    _e.set(p.rx, p.ry, p.rz);
    _q.setFromEuler(_e);
    _s.set(p.sx, p.sy, p.sz);
    _m.compose(_v.set(p.x, p.y, p.z), _q, _s);
    const nm = new THREE.Matrix3().getNormalMatrix(_m);
    _c.set(p.color);
    for (let i = 0; i < pa.count; i++) {
      _v.fromBufferAttribute(pa, i).applyMatrix4(_m);
      pos.push(_v.x, _v.y, _v.z);
      _n.fromBufferAttribute(na, i).applyMatrix3(nm).normalize();
      nor.push(_n.x, _n.y, _n.z);
      col.push(_c.r, _c.g, _c.b);
    }
    if (ia) {
      for (let i = 0; i < ia.count; i++) idx.push(ia.getX(i) + offset);
    } else {
      for (let i = 0; i < pa.count; i++) idx.push(i + offset);
    }
    offset += pa.count;
    geo.dispose();
  }
  const out = new THREE.BufferGeometry();
  out.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  out.setAttribute('normal', new THREE.Float32BufferAttribute(nor, 3));
  out.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
  out.setIndex(idx);
  out.computeBoundingSphere();
  return out;
}

export function makeMaterials() {
  return {
    solid: new THREE.MeshLambertMaterial({ vertexColors: true }),
    glow: new THREE.MeshBasicMaterial({
      vertexColors: true, transparent: true, opacity: 0.95,
      blending: THREE.AdditiveBlending, depthWrite: false
    }),
    ghostOk: new THREE.MeshBasicMaterial({ color: 0x8fe3a8, transparent: true, opacity: 0.45, depthWrite: false }),
    outline: new THREE.MeshBasicMaterial({ color: 0x0a0d0b, side: THREE.BackSide }),
    ghostBad: new THREE.MeshBasicMaterial({ color: 0xf07a6a, transparent: true, opacity: 0.45, depthWrite: false }),
    ringOk: new THREE.MeshBasicMaterial({ color: 0x9fe6b4, transparent: true, opacity: 0.8, side: THREE.DoubleSide, depthWrite: false }),
    ringBad: new THREE.MeshBasicMaterial({ color: 0xf07a6a, transparent: true, opacity: 0.8, side: THREE.DoubleSide, depthWrite: false }),
    ringSel: new THREE.MeshBasicMaterial({ color: 0xffcf85, transparent: true, opacity: 0.9, side: THREE.DoubleSide, depthWrite: false }),
    arrow: new THREE.MeshBasicMaterial({ color: 0xffd9a0 }),
    ember: new THREE.MeshBasicMaterial({ color: 0xff8a3c }),
    frost: new THREE.MeshBasicMaterial({ color: 0x9fe0ff }),
    white: new THREE.MeshBasicMaterial({ color: 0xffffff }),
    shadow: new THREE.MeshBasicMaterial({
      map: makeRadialTexture(64, 0.0, 0.95), transparent: true, opacity: 0.55,
      depthWrite: false, color: 0x000000
    }),
    outlineBoss: new THREE.MeshBasicMaterial({ color: 0x6fd0ff, side: THREE.BackSide, transparent: true, opacity: 0.55 }),
    glowSprite: new THREE.SpriteMaterial({
      map: makeRadialTexture(64, 0.0, 0.7), transparent: true,
      blending: THREE.AdditiveBlending, depthWrite: false, opacity: 0.85
    })
  };
}

export function makeRadialTexture(size = 64, inner = 0.0, outer = 0.9) {
  const c = document.createElement('canvas');
  c.width = c.height = size;
  const g = c.getContext('2d');
  const grd = g.createRadialGradient(size / 2, size / 2, size * inner * 0.5, size / 2, size / 2, size * outer * 0.5);
  grd.addColorStop(0, 'rgba(255,255,255,1)');
  grd.addColorStop(0.55, 'rgba(255,255,255,0.35)');
  grd.addColorStop(1, 'rgba(255,255,255,0)');
  g.fillStyle = grd;
  g.fillRect(0, 0, size, size);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

// ---------- 装饰 ----------
export function makeDecoration(type, palette) {
  const stoneA = palette.rockA, stoneB = palette.rockB;
  const solid = [];
  const glow = [];
  if (type === 'pine') {
    const trunk = 0x5a4030;
    const a = new THREE.Color(palette.topB).multiplyScalar(0.8).getHex();
    const b = new THREE.Color(palette.topA).multiplyScalar(0.9).getHex();
    const c = new THREE.Color(palette.topC).getHex();
    solid.push(box(0.13, 0.55, 0.13, 0, 0.28, 0, trunk));
    solid.push(cone(0.46, 0.62, 5, 0, 0.74, 0, a));
    solid.push(cone(0.36, 0.54, 5, 0, 1.12, 0, b));
    solid.push(cone(0.25, 0.42, 5, 0, 1.45, 0, c));
  } else if (type === 'dead') {
    const bark = 0x4a382c;
    solid.push(box(0.13, 0.85, 0.13, 0, 0.42, 0, bark, 0.1));
    solid.push(box(0.09, 0.38, 0.09, 0.2, 0.72, 0, bark, 0, 0, -0.5));
    solid.push(box(0.09, 0.34, 0.09, -0.18, 0.62, 0.06, bark, 0, 0.3, 0.55));
    solid.push(box(0.07, 0.26, 0.07, 0.06, 0.98, -0.12, bark, 0, -0.4, 0.2));
  } else if (type === 'crystal') {
    solid.push(box(0.42, 0.16, 0.42, 0, 0.08, 0, stoneB));
    solid.push(octa(0.22, 0, 0.42, 0, palette.cool));
    solid.push(octa(0.14, 0.2, 0.32, 0.06, palette.cool, 0, 0.5));
    solid.push(octa(0.11, -0.18, 0.26, -0.04, palette.cool, 0, 1.1));
    glow.push(octa(0.08, 0, 0.5, 0, 0xffffff));
  } else if (type === 'rock') {
    solid.push(part(new THREE.IcosahedronGeometry(0.34, 0), 0, 0.24, 0, stoneA, 0, 0.3, 0, 1, 0.6, 0.85));
    solid.push(part(new THREE.IcosahedronGeometry(0.2, 0), 0.28, 0.14, 0.14, stoneB, 0, 1.1, 0, 1, 0.7, 0.8));
    solid.push(part(new THREE.IcosahedronGeometry(0.15, 0), -0.22, 0.1, -0.18, stoneB, 0, 2.0, 0, 1, 0.6, 1));
  } else if (type === 'mushroom') {
    solid.push(cyl(0.05, 0.07, 0.3, 5, 0, 0.15, 0, 0xcfc3a8));
    solid.push(cone(0.2, 0.16, 6, 0, 0.36, 0, palette.accent));
    glow.push(octa(0.05, 0, 0.42, 0, 0xffffff));
  } else if (type === 'ember') {
    solid.push(box(0.3, 0.24, 0.3, 0, 0.12, 0, 0x2a1a14));
    solid.push(box(0.12, 0.34, 0.12, 0.06, 0.36, 0.04, 0x3a241a, 0.4, 0, 0.15));
    glow.push(box(0.2, 0.04, 0.2, 0, 0.02, 0, palette.glow));
    glow.push(octa(0.07, 0.08, 0.24, -0.02, palette.accent));
  } else {
    solid.push(cone(0.16, 0.28, 4, 0, 0.14, 0, 0x4f6b45));
  }
  return { solid: mergeParts(solid), glow: glow.length ? mergeParts(glow) : null };
}

export function makeGrass(kind, palette) {
  if (kind === 'stone') return mergeParts([
    part(new THREE.IcosahedronGeometry(0.09, 0), 0, 0.04, 0, palette.rockB, 0, 0.7, 0, 1, 0.5, 0.8)
  ]);
  return mergeParts([
    box(0.035, 0.22, 0.035, 0, 0.11, 0, palette.topC, 0, 0, 0.18),
    box(0.03, 0.16, 0.03, 0.07, 0.08, 0.02, palette.topA, 0, 0, -0.25),
    box(0.03, 0.13, 0.03, -0.06, 0.07, -0.03, palette.topB, 0, 0, 0.4)
  ]);
}

// ---------- 塔 ----------
function towerStone(palette) { return palette.cliffA; }
function towerWood() { return 0x6b4a32; }
function towerMetal() { return 0x8b929c; }

export function makeTower(type, level, palette) {
  const solid = [];
  const glow = [];
  const stone = towerStone(palette);
  const wood = towerWood();
  const metal = towerMetal();
  const accent = TOWERS[type].color;

  // 通用基座
  solid.push(box(0.98, 0.18, 0.98, 0, 0.09, 0, stone));
  solid.push(box(0.74, 0.16, 0.74, 0, 0.25, 0, palette.cliffB));
  if (level >= 2) {
    for (const [sx, sz] of [[-1, -1], [1, -1], [-1, 1], [1, 1]]) {
      solid.push(box(0.1, 0.24, 0.1, sx * 0.38, 0.42, sz * 0.38, stone));
    }
  }
  if (level >= 3) {
    solid.push(box(1.06, 0.06, 1.06, 0, 0.05, 0, accent));
  }

  if (type === 'bolt') {
    solid.push(box(0.56, 0.22, 0.56, 0, 0.42, 0, wood));
    solid.push(box(0.1, 0.46, 0.1, -0.22, 0.7, 0, wood));
    solid.push(box(0.1, 0.46, 0.1, 0.22, 0.7, 0, wood));
    solid.push(box(0.42, 0.1, 0.3, 0, 0.96, 0, wood));
    solid.push(box(0.1, 0.1, 0.44, -0.2, 1.02, 0, metal, 0.55));
    solid.push(box(0.1, 0.1, 0.44, 0.2, 1.02, 0, metal, -0.55));
    solid.push(box(0.06, 0.06, 0.5, 0, 1.02, 0.05, metal));
    if (level >= 2) {
      solid.push(box(0.5, 0.05, 0.36, 0, 1.1, 0, accent));
    }
    if (level >= 3) {
      glow.push(octa(0.07, 0, 1.16, 0.06, accent));
      solid.push(box(0.04, 0.3, 0.04, -0.36, 1.12, -0.3, metal, 0, 0, 0.3));
      glow.push(box(0.1, 0.1, 0.02, -0.4, 1.3, -0.3, accent));
    }
    return {
      base: { solid: mergeParts(solid), glow: glow.length ? mergeParts(glow) : null },
      turret: null
    };
  }

  if (type === 'ember') {
    solid.push(box(0.62, 0.24, 0.62, 0, 0.42, 0, palette.cliffB));
    solid.push(cyl(0.24, 0.3, 0.22, 6, 0, 0.62, 0, stone));
    glow.push(cyl(0.2, 0.22, 0.1, 6, 0, 0.74, 0, palette.glow));
    solid.push(box(0.1, 0.34, 0.1, -0.26, 0.56, -0.2, metal));
    solid.push(box(0.1, 0.34, 0.1, 0.26, 0.56, -0.2, metal));
    solid.push(box(0.12, 0.8, 0.12, 0.34, 0.9, 0.28, palette.cliffA));
    if (level >= 2) solid.push(box(0.72, 0.08, 0.72, 0, 0.34, 0, accent));
    if (level >= 3) {
      solid.push(box(0.1, 0.6, 0.1, -0.34, 0.9, 0.28, palette.cliffA));
      glow.push(octa(0.08, -0.3, 0.95, 0.24, palette.glow));
    }
    // 炮口朝向由 turret 旋转
    const turretSolid = mergeParts([
      box(0.36, 0.2, 0.5, 0, 0, 0, wood, 0, -0.2, 0),
      box(0.2, 0.14, 0.24, 0, 0.05, 0.28, metal)
    ]);
    const turretGlow = mergeParts([octa(0.07, 0, 0.08, 0.28, palette.glow)]);
    return {
      base: { solid: mergeParts(solid), glow: glow.length ? mergeParts(glow) : null },
      turret: { solid: turretSolid, glow: turretGlow }
    };
  }

  if (type === 'frost') {
    solid.push(box(0.5, 0.24, 0.5, 0, 0.42, 0, palette.cliffB));
    solid.push(box(0.34, 0.7, 0.34, 0, 0.84, 0, 0x33465c));
    solid.push(box(0.24, 0.34, 0.24, 0, 1.32, 0, 0x3d5470));
    solid.push(octa(0.3, 0, 1.78, 0, palette.cool));
    glow.push(octa(0.16, 0, 1.78, 0, 0xffffff));
    if (level >= 2) {
      solid.push(octa(0.16, 0.42, 0.7, 0.1, palette.cool));
      solid.push(octa(0.12, -0.4, 0.6, -0.1, palette.cool));
    }
    if (level >= 3) {
      glow.push(octa(0.2, 0, 1.78, 0, palette.cool));
      solid.push(box(0.06, 0.1, 0.06, 0, 2.1, 0, palette.cool));
    }
    return {
      base: { solid: mergeParts(solid), glow: mergeParts(glow) },
      turret: null
    };
  }

  // mint
  solid.push(box(0.6, 0.2, 0.6, 0, 0.4, 0, palette.cliffB));
  solid.push(box(0.1, 0.9, 0.1, 0.3, 0.9, 0.28, wood));
  solid.push(box(0.4, 0.08, 0.08, 0.14, 1.3, 0.28, wood));
  glow.push(box(0.2, 0.24, 0.2, -0.04, 1.22, 0.28, accent));
  solid.push(box(0.18, 0.06, 0.18, -0.04, 1.4, 0.28, metal));
  solid.push(box(0.3, 0.16, 0.3, 0, 0.55, 0, 0x5a4a32));
  glow.push(box(0.24, 0.03, 0.24, 0, 0.69, 0, accent));
  if (level >= 2) {
    solid.push(box(0.08, 0.5, 0.08, -0.3, 0.75, -0.28, wood));
    glow.push(box(0.14, 0.18, 0.14, -0.3, 1.05, -0.28, accent));
  }
  if (level >= 3) {
    solid.push(cyl(0.18, 0.22, 0.1, 6, 0, 0.78, 0.28, metal));
    glow.push(octa(0.1, 0, 1.0, 0.28, 0xffffff));
  }
  return {
    base: { solid: mergeParts(solid), glow: mergeParts(glow) },
    turret: null
  };
}

// ---------- 敌人 ----------
export function makeEnemy(type, palette) {
  const solid = [];
  const glow = [];
  if (type === 'walker') {
    const body = 0x5a7047, dark = 0x3c4f33;
    solid.push(box(0.34, 0.3, 0.26, 0, 0.42, 0, body));
    solid.push(box(0.26, 0.24, 0.24, 0, 0.64, 0.03, dark));
    solid.push(box(0.08, 0.22, 0.08, -0.22, 0.48, 0, body, 0, 0, 0.25));
    solid.push(box(0.08, 0.22, 0.08, 0.22, 0.48, 0, body, 0, 0, -0.25));
    solid.push(box(0.1, 0.2, 0.1, -0.12, 0.2, 0, dark));
    solid.push(box(0.1, 0.2, 0.1, 0.12, 0.2, 0, dark));
    glow.push(box(0.04, 0.04, 0.02, -0.07, 0.67, 0.14, palette.accent));
    glow.push(box(0.04, 0.04, 0.02, 0.07, 0.67, 0.14, palette.accent));
    return { solid: mergeParts(solid), glow: mergeParts(glow) };
  }
  if (type === 'moth') {
    const body = 0x6c5c8a;
    solid.push(box(0.16, 0.14, 0.34, 0, 0.42, 0, body));
    solid.push(box(0.2, 0.1, 0.18, 0, 0.45, 0.22, 0x8a76ad));
    glow.push(box(0.04, 0.04, 0.02, -0.05, 0.48, 0.3, palette.cool));
    glow.push(box(0.04, 0.04, 0.02, 0.05, 0.48, 0.3, palette.cool));
    return { solid: mergeParts(solid), glow: mergeParts(glow), wings: true };
  }
  if (type === 'brute') {
    const shell = 0x7a6048, body = 0x5a4636, plate = 0x99876a;
    solid.push(box(0.5, 0.32, 0.72, 0, 0.42, 0, body));
    solid.push(box(0.62, 0.16, 0.62, 0, 0.62, -0.02, shell));
    solid.push(box(0.5, 0.1, 0.4, 0, 0.72, 0.06, plate));
    solid.push(box(0.28, 0.24, 0.26, 0, 0.46, 0.42, 0x4a3a2c));
    solid.push(box(0.1, 0.2, 0.1, -0.18, 0.1, 0.24, body));
    solid.push(box(0.1, 0.2, 0.1, 0.18, 0.1, 0.24, body));
    solid.push(box(0.1, 0.2, 0.1, -0.18, 0.1, -0.24, body));
    solid.push(box(0.1, 0.2, 0.1, 0.18, 0.1, -0.24, body));
    solid.push(box(0.07, 0.22, 0.07, 0, 0.6, 0.54, 0xcfc0a0, 0, 0.5, 0));
    glow.push(box(0.05, 0.03, 0.02, -0.07, 0.5, 0.55, palette.accent));
    glow.push(box(0.05, 0.03, 0.02, 0.07, 0.5, 0.55, palette.accent));
    return { solid: mergeParts(solid), glow: mergeParts(glow) };
  }
  // boss
  const rock = 0x4a5262, dark = 0x303644, ice = palette.cool;
  solid.push(box(0.8, 0.7, 0.62, 0, 0.95, 0, rock));
  solid.push(box(0.9, 0.24, 0.7, 0, 1.32, 0, dark));
  solid.push(box(0.44, 0.34, 0.42, 0, 1.58, 0.06, 0x5c6678));
  solid.push(box(0.22, 0.3, 0.2, -0.56, 1.2, 0, dark, 0, 0, 0.3));
  solid.push(box(0.22, 0.3, 0.2, 0.56, 1.2, 0, dark, 0, 0, -0.3));
  solid.push(box(0.26, 0.5, 0.26, -0.3, 0.35, 0, dark));
  solid.push(box(0.26, 0.5, 0.26, 0.3, 0.35, 0, dark));
  solid.push(octa(0.16, -0.3, 1.85, 0, ice));
  solid.push(octa(0.16, 0.3, 1.85, 0, ice));
  glow.push(octa(0.26, 0, 1.05, 0.34, ice));
  glow.push(octa(0.1, -0.14, 1.62, 0.28, 0xffffff));
  glow.push(octa(0.1, 0.14, 1.62, 0.28, 0xffffff));
  return { solid: mergeParts(solid), glow: mergeParts(glow), boss: true };
}

// ---------- 地标 ----------
export function makeBeacon(palette) {
  const solid = [];
  const glow = [];
  const stone = palette.cliffA;
  solid.push(box(1.5, 0.3, 1.5, 0, 0.15, 0, stone));
  solid.push(box(1.15, 0.35, 1.15, 0, 0.48, 0, palette.cliffB));
  solid.push(box(0.9, 0.5, 0.9, 0, 0.9, 0, stone));
  solid.push(box(0.68, 0.55, 0.68, 0, 1.43, 0, palette.cliffB));
  solid.push(box(0.5, 0.4, 0.5, 0, 1.9, 0, stone));
  solid.push(cyl(0.38, 0.24, 0.28, 6, 0, 2.22, 0, palette.rockB));
  solid.push(cyl(0.05, 0.05, 0.6, 4, 0, 2.72, 0, palette.rockA));
  for (const [x, z] of [[-0.62, -0.62], [0.62, -0.62], [-0.62, 0.62], [0.62, 0.62]]) {
    solid.push(box(0.16, 0.85, 0.16, x, 0.62, z, palette.cliffB));
  }
  glow.push(cyl(0.2, 0.3, 0.2, 6, 0, 2.38, 0, palette.glow));
  glow.push(cone(0.22, 0.56, 6, 0, 2.65, 0, palette.glow));
  glow.push(octa(0.09, 0.28, 2.2, 0.28, palette.accent));
  glow.push(octa(0.07, -0.3, 2.05, -0.24, palette.accent));
  return { solid: mergeParts(solid), glow: mergeParts(glow) };
}

export function makeGate(palette) {
  const solid = [];
  const glow = [];
  solid.push(box(0.36, 1.5, 0.36, -0.75, 0.75, 0, palette.cliffA, 0, 0, 0.08));
  solid.push(box(0.36, 1.5, 0.36, 0.75, 0.75, 0, palette.cliffA, 0, 0, -0.08));
  solid.push(box(1.9, 0.32, 0.42, 0, 1.55, 0, palette.cliffB));
  solid.push(box(0.5, 0.2, 0.5, 0, 1.78, 0, palette.rockB));
  glow.push(octa(0.24, 0, 0.85, 0, palette.cool));
  glow.push(box(0.1, 1.1, 0.04, 0, 0.8, 0.14, palette.cool));
  return { solid: mergeParts(solid), glow: mergeParts(glow) };
}

export function makeLantern(palette) {
  return {
    solid: mergeParts([
      box(0.1, 1.0, 0.1, 0, 0.5, 0, 0x5a4030),
      box(0.26, 0.06, 0.26, 0, 1.02, 0, 0x3a2c22)
    ]),
    glow: mergeParts([
      box(0.2, 0.24, 0.2, 0, 1.16, 0, palette.lamp || palette.accent),
      octa(0.05, 0, 1.31, 0, 0xffffff)
    ])
  };
}

export function makeProjectile(type) {
  if (type === 'bolt') {
    return mergeParts([
      box(0.05, 0.05, 0.46, 0, 0, 0, 0xffe0a8),
      box(0.16, 0.05, 0.1, 0, 0, 0.2, 0xffd9a0)
    ]);
  }
  if (type === 'ember') {
    return mergeParts([octa(0.13, 0, 0, 0, 0xff8a3c), octa(0.06, 0.1, 0.05, 0, 0xffd9a0)]);
  }
  return mergeParts([octa(0.12, 0, 0, 0, 0x9fe0ff)]);
}
