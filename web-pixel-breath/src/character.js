// 像素呼吸实验室 · 原创角色装配与软体物理
// 分层：围巾/后发/尾巴（后层）/双腿/躯干/头/侧发/手臂/武器/尾巴（前层）。
// 每层有 pivot/锚点/z 语义；尾巴按深度相位迟滞切换前后层。

import {
  DampedSpring,
  SpringChain,
  springParams,
  clamp,
  TAU,
  easeOutCubic,
  easeInCubic,
} from './physics.js';
import {
  C,
  taperedCapsule,
  pixelEllipse,
  stampSprite,
  linePx,
  dot,
  r,
  pixelText,
} from './art.js';

export const DEFAULT_PARAMS = {
  stiffness: 0.52,
  damping: 0.42,
  segments: 8,
  amplitude: 1.0,
  frequency: 0.55,
  tailDepth: 0.6,
  inertia: 1.0,
  zThreshold: 0.12,
  screenShake: true,
};

// 姿势：角度单位为弧度。链根角 0=右、π/2=下、π=左；武器 0=刀尖朝上、顺时针为正。
const POSES = {
  idle: {
    lean: 0.012,
    arm: 1.15,
    weapon: 0.32,
    head: 0.0,
    breathFreq: 0.25,
    breathAmp: 1.6,
    run: 0,
    tailBase: 2.42,
    tailCurl: 0.11,
    braidBase: 2.05,
    braidCurl: 0.06,
    lockLBase: 1.55,
    lockRBase: 1.72,
    lockCurl: 0.03,
    scarfBase: 2.58,
    scarfCurl: 0.06,
    legNear: 0.015,
    legFar: -0.015,
  },
  run: {
    lean: 0.13,
    arm: 0.55,
    weapon: -0.45,
    head: -0.06,
    breathFreq: 0.78,
    breathAmp: 2.2,
    run: 1,
    tailBase: 2.72,
    tailCurl: 0.05,
    braidBase: 2.32,
    braidCurl: 0.025,
    lockLBase: 1.92,
    lockRBase: 2.02,
    lockCurl: 0.012,
    scarfBase: 2.95,
    scarfCurl: 0.02,
    legNear: -0.02,
    legFar: 0.02,
  },
};

function mixPose(a, b, t) {
  const out = {};
  for (const k of Object.keys(a)) out[k] = a[k] + (b[k] - a[k]) * t;
  return out;
}

function attackPoses(base) {
  const windup = {
    ...base,
    lean: -0.1,
    arm: -1.15,
    weapon: -1.05,
    head: -0.05,
    tailBase: base.tailBase - 0.3,
    tailCurl: base.tailCurl * 0.55,
    braidBase: base.braidBase - 0.2,
    lockLBase: base.lockLBase - 0.1,
    lockRBase: base.lockRBase - 0.12,
    scarfBase: base.scarfBase - 0.35,
    legNear: -0.1,
    legFar: 0.12,
  };
  const strike = {
    ...base,
    lean: 0.18,
    arm: 0.55,
    weapon: 2.05,
    head: 0.14,
    tailBase: base.tailBase + 0.34,
    tailCurl: base.tailCurl * 1.25,
    braidBase: base.braidBase + 0.3,
    lockLBase: base.lockLBase + 0.16,
    lockRBase: base.lockRBase + 0.18,
    scarfBase: base.scarfBase + 0.45,
    legNear: 0.12,
    legFar: -0.12,
  };
  return { windup, strike };
}

const rot = (x, y, a) => ({
  x: x * Math.cos(a) - y * Math.sin(a),
  y: x * Math.sin(a) + y * Math.cos(a),
});
const addRot = (p, ox, oy, a) => {
  const v = rot(ox, oy, a);
  return { x: p.x + v.x, y: p.y + v.y };
};

const tailWidth = (u) => 5.5 + 7.5 * Math.sin(Math.PI * u) - 2.5 * u * u;
const braidWidth = (u) => 5.2 - 3.4 * Math.pow(u, 0.9);
const lockWidth = (u) => 4.0 - 2.8 * u;
const scarfWidth = (u) => 5.0 - 3.0 * u;

function chainJoints(root, angles, segLen) {
  const pts = [{ x: root.x, y: root.y }];
  for (let i = 0; i < angles.length; i++) {
    const p = pts[i];
    const shrink = 1 - 0.012 * i;
    pts.push({
      x: p.x + Math.cos(angles[i]) * segLen * shrink,
      y: p.y + Math.sin(angles[i]) * segLen * shrink,
    });
  }
  return pts;
}

function staticAngles(base, curl, n) {
  const arr = [];
  for (let i = 0; i < n; i++) arr.push(base + curl * i);
  return arr;
}

function crosses(ctx, color, x, y, size = 2) {
  linePx(ctx, color, x - size, y, x + size, y);
  linePx(ctx, color, x, y - size, x, y + size);
}

export class CharacterRig {
  constructor(sprites, x = 246, y = 300) {
    this.sprites = sprites;
    this.base = { x, y };
    this.time = 0;
    this.realTime = 0;
    this.phase = 0;
    this.breathPhase = 0;
    this.runPhase = 0;
    this.pose = 'idle';
    this.params = { ...DEFAULT_PARAMS };
    this.attack = { active: false, t: 0, hit: false };
    this.hitStop = 0;
    this.trauma = 0;
    this.tailLayer = 'back';
    this.tailZ = 0;
    this.bob = 0;
    this.lift = 0;
    this._hand = { x: 0, y: 0 };
    this._dbgWeaponTarget = 0.32;
    this._tailGeom = null;
    this.sparks = [];
    this.ghosts = [];
    this.lastWeaponAngle = 0.32;
    this.drag = { active: false, tx: 0, ty: 0, aimRaw: 0, liftRaw: 0 };
    this.signature = 0;

    this.springs = {
      lean: new DampedSpring(POSES.idle.lean),
      head: new DampedSpring(0),
      arm: new DampedSpring(POSES.idle.arm),
      weapon: new DampedSpring(POSES.idle.weapon),
      legNear: new DampedSpring(POSES.idle.legNear),
      legFar: new DampedSpring(POSES.idle.legFar),
      dragAim: new DampedSpring(0),
      dragLift: new DampedSpring(0),
      dragX: new DampedSpring(0),
    };
    this.chains = {
      tail: new SpringChain(this.params.segments),
      braid: new SpringChain(6),
      lockL: new SpringChain(4),
      lockR: new SpringChain(4),
      scarf: new SpringChain(5),
      ahoge: new SpringChain(3),
    };
    this.snapChains();
    // 预热：让链和弹簧进入自然循环，避免首帧“炸开”
    for (let i = 0; i < 300; i++) this.updatePhysics(1 / 120);
    // 让首屏从“尾巴在后”开始
    this.phase = Math.PI;
    for (let i = 0; i < 180; i++) this.updatePhysics(1 / 120);
    this.time = 0;
    this.breathPhase = 0;
    this.runPhase = 0;
    this.trauma = 0;
    this.sparks.length = 0;
    this.ghosts.length = 0;
  }

  snapChains() {
    const p = POSES[this.pose];
    this.chains.tail.setCount(this.params.segments, p.tailBase);
    this.chains.tail.reset(p.tailBase, p.tailCurl);
    this.chains.braid.reset(p.braidBase, p.braidCurl);
    this.chains.lockL.reset(p.lockLBase, p.lockCurl);
    this.chains.lockR.reset(p.lockRBase, p.lockCurl);
    this.chains.scarf.reset(p.scarfBase, p.scarfCurl);
    this.chains.ahoge.reset(-1.15, -0.12);
  }

  setPose(name) {
    if (name === 'attack') {
      this.triggerAttack();
      return;
    }
    if (POSES[name]) {
      // 不 snap：让链与弹簧去追新姿势，保留慢半拍与回弹
      this.pose = name;
      this.signature++;
    }
  }

  triggerAttack() {
    this.attack.active = true;
    this.attack.t = 0;
    this.attack.hit = false;
    this.signature++;
  }

  setParam(name, value) {
    if (!(name in this.params)) return;
    this.params[name] = value;
    if (name === 'segments') {
      const n = clamp(Math.round(value), 5, 8);
      this.params.segments = n;
      const p = this.currentPose();
      this.chains.tail.setCount(n, p.tailBase);
      this.chains.tail.reset(p.tailBase, p.tailCurl);
      this.signature++;
    }
  }

  setDragTarget(x, y) {
    this.drag.tx = x;
    this.drag.ty = y;
    const chest = { x: this.base.x, y: this.base.y - 52 };
    this.drag.aimRaw = clamp((x - chest.x) / 110, -1, 1);
    this.drag.liftRaw = clamp((chest.y - y) / 110, -1, 1);
  }

  startDrag(x, y) {
    this.drag.active = true;
    this.setDragTarget(x, y);
    this.signature++;
  }

  endDrag() {
    this.drag.active = false;
    this.drag.aimRaw = 0;
    this.drag.liftRaw = 0;
    this.signature++;
  }

  currentPose() {
    const base = POSES[this.pose];
    if (!this.attack.active) return base;
    const { windup, strike } = attackPoses(base);
    const t = this.attack.t;
    if (t < 0.3) return mixPose(base, windup, easeOutCubic(t / 0.3));
    if (t < 0.42) return mixPose(windup, strike, easeInCubic((t - 0.3) / 0.12));
    if (t < 0.52) return strike;
    return mixPose(strike, base, easeOutCubic((t - 0.52) / 0.73));
  }

  update(dt) {
    this.realTime += dt;
    this.trauma = Math.max(0, this.trauma - dt * 2.3);
    this.updateSparks(dt);
    this.updateGhosts(dt);
    if (this.hitStop > 0) {
      this.hitStop = Math.max(0, this.hitStop - dt);
      return;
    }
    this.updatePhysics(dt);
  }

  updatePhysics(dt) {
    const base = POSES[this.pose];
    this.time += dt;
    this.phase += TAU * this.params.frequency * dt;
    this.breathPhase += TAU * base.breathFreq * dt;
    this.runPhase += TAU * (1.5 + 1.1 * base.run) * dt;

    if (this.attack.active) {
      this.attack.t += dt;
      if (!this.attack.hit && this.attack.t >= 0.4) {
        this.attack.hit = true;
        this.impact();
      }
      if (this.attack.t >= 1.25) this.attack.active = false;
    }

    const pose = this.currentPose();
    const sp = springParams(this.params.stiffness, this.params.damping, this.params.inertia);
    const zeta = Math.max(0.1, sp.zeta);
    const aimRaw = this.drag.active ? this.drag.aimRaw : 0;
    const liftRaw = this.drag.active ? this.drag.liftRaw : 0;
    this.springs.dragAim.step(aimRaw, sp.w0 * 1.5, Math.max(0.2, zeta), dt);
    this.springs.dragLift.step(liftRaw, sp.w0 * 1.2, Math.max(0.25, zeta), dt);
    this.springs.dragX.step(aimRaw * 5, sp.w0 * 1.4, Math.max(0.22, zeta), dt);
    const aim = this.springs.dragAim.x;
    const lift = this.springs.dragLift.x;

    this.springs.lean.step(pose.lean + aim * 0.36, sp.w0 * 1.25, Math.max(0.14, zeta), dt);
    this.springs.head.step(
      pose.head + aim * 0.18 + Math.sin(this.phase * 0.6) * 0.012,
      sp.w0 * 1.7,
      Math.max(0.18, zeta * 1.05),
      dt
    );
    this.springs.arm.step(pose.arm + aim * 0.7 + lift * 0.15, sp.w0 * 1.55, Math.max(0.12, zeta * 0.95), dt);
    const weaponTarget = pose.weapon + aim * 0.95;
    this._dbgWeaponTarget = weaponTarget;
    this.springs.weapon.step(weaponTarget, sp.w0 * 1.2, Math.max(0.1, zeta * 0.85), dt);

    const runSwing = Math.sin(this.runPhase) * 0.42 * base.run;
    this.springs.legNear.step(pose.legNear + runSwing + aim * 0.12, sp.w0 * 1.7, Math.max(0.2, zeta), dt);
    this.springs.legFar.step(pose.legFar - runSwing - aim * 0.12, sp.w0 * 1.7, Math.max(0.2, zeta), dt);

    const amp = this.params.amplitude;
    const inertia = this.params.inertia;
    this.chains.tail.step(pose.tailBase - aim * 0.5, {
      w0: sp.w0 * 0.95,
      zeta: zeta * 1.1,
      amp: 0.2 * amp,
      phase: this.phase,
      lag: 0.3,
      decay: 0.89,
      curl: pose.tailCurl,
      inertia,
    }, dt);
    this.chains.braid.step(pose.braidBase - aim * 0.35, {
      w0: sp.w0 * 1.25,
      zeta: zeta * 1.02,
      amp: 0.125 * amp,
      phase: this.phase + 0.8,
      lag: 0.34,
      decay: 0.9,
      curl: pose.braidCurl,
      inertia,
    }, dt);
    this.chains.lockL.step(pose.lockLBase - aim * 0.25, {
      w0: sp.w0 * 1.4,
      zeta: zeta * 1.05,
      amp: 0.075 * amp,
      phase: this.phase + 1.5,
      lag: 0.28,
      decay: 0.85,
      curl: pose.lockCurl,
      inertia,
    }, dt);
    this.chains.lockR.step(pose.lockRBase - aim * 0.25, {
      w0: sp.w0 * 1.4,
      zeta: zeta * 1.05,
      amp: 0.075 * amp,
      phase: this.phase - 0.6,
      lag: 0.28,
      decay: 0.85,
      curl: pose.lockCurl,
      inertia,
    }, dt);
    this.chains.scarf.step(pose.scarfBase - aim * 0.55, {
      w0: sp.w0 * 0.9,
      zeta: zeta * 1.14,
      amp: 0.2 * amp,
      phase: this.phase + 0.35,
      lag: 0.4,
      decay: 0.92,
      curl: pose.scarfCurl,
      inertia,
    }, dt);
    this.chains.ahoge.step(-1.18 - aim * 0.3, {
      w0: sp.w0 * 1.55,
      zeta: zeta * 1.08,
      amp: 0.13 * amp,
      phase: this.phase + 2.1,
      lag: 0.3,
      decay: 0.9,
      curl: -0.1,
      inertia,
    }, dt);

    // 呼吸与拖拽抬升：整像素绘制；阴影留在地面
    this.bob = (0.5 - 0.5 * Math.cos(this.breathPhase)) * base.breathAmp;
    this.lift = lift * 4.2;

    // 尾部伪 3D：横向 sin、深度 cos（相差 1/4 周期）
    const depth = this.params.tailDepth;
    this.tailZ = depth * Math.cos(this.phase);
    const th = this.params.zThreshold;
    if (this.tailZ > th) this.tailLayer = 'front';
    else if (this.tailZ < -th) this.tailLayer = 'back';

    // 手/刀尖（供火花与调试）
    const rootY = this.base.y - Math.round(this.bob) - Math.round(this.lift);
    const rootX = this.base.x + Math.round(this.springs.dragX.x);
    const hip = { x: rootX, y: rootY - 27 };
    const lean = this.springs.lean.x;
    const shoulder = addRot(hip, 7, -25, lean);
    const arm = this.springs.arm.x;
    const hand = {
      x: shoulder.x + Math.cos(arm) * 17,
      y: shoulder.y + Math.sin(arm) * 17,
    };
    this._hand = hand;

    // 武器残影
    const wa = this.springs.weapon.x;
    const speed = Math.abs(wa - this.lastWeaponAngle) / Math.max(dt, 1e-4);
    if (this.attack.active && speed > 2.2) {
      this.ghosts.push({ x: hand.x, y: hand.y, a: wa, life: 0.1, max: 0.1 });
      if (this.ghosts.length > 4) this.ghosts.shift();
    }
    this.lastWeaponAngle = wa;
  }

  impact() {
    this.hitStop = 0.055;
    this.trauma = 0.9;
    const a = this.springs.weapon.x;
    const tip = {
      x: this._hand.x + Math.sin(a) * 30,
      y: this._hand.y - Math.cos(a) * 30,
    };
    for (let i = 0; i < 14; i++) {
      const ang = -0.8 + Math.random() * 2.4;
      const spd = 28 + Math.random() * 85;
      this.sparks.push({
        x: tip.x,
        y: tip.y,
        vx: Math.cos(ang) * spd,
        vy: Math.sin(ang) * spd - 20,
        life: 0.18 + Math.random() * 0.22,
        max: 0.4,
        color: i % 3 === 0 ? '#fff0c0' : i % 3 === 1 ? '#ffd27a' : '#ff9a6b',
        size: i % 4 === 0 ? 2 : 1,
      });
    }
  }

  updateSparks(dt) {
    for (const p of this.sparks) {
      p.vy += 150 * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.life -= dt;
    }
    this.sparks = this.sparks.filter((p) => p.life > 0);
  }

  updateGhosts(dt) {
    for (const g of this.ghosts) g.life -= dt;
    this.ghosts = this.ghosts.filter((g) => g.life > 0);
  }

  getShake() {
    if (!this.params.screenShake) return { x: 0, y: 0 };
    const t = this.trauma * this.trauma;
    return {
      x: Math.round(Math.sin(this.realTime * 37.1) * 2.2 * t),
      y: Math.round(Math.sin(this.realTime * 29.3 + 1.3) * 1.6 * t),
    };
  }

  getState() {
    return {
      pose: this.pose,
      attackActive: this.attack.active,
      attackT: this.attack.t,
      attackHit: this.attack.hit,
      tailLayer: this.tailLayer,
      tailZ: this.tailZ,
      phase: this.phase,
      segments: this.params.segments,
      aim: this.springs.dragAim.x,
      lift: this.springs.dragLift.x,
      weaponAngle: this.springs.weapon.x,
      armAngle: this.springs.arm.x,
      lean: this.springs.lean.x,
      hitStop: this.hitStop,
      dragging: this.drag.active,
      params: { ...this.params },
    };
  }

  reset() {
    this.params = { ...DEFAULT_PARAMS };
    this.pose = 'idle';
    this.attack.active = false;
    this.attack.t = 0;
    this.attack.hit = false;
    this.hitStop = 0;
    this.trauma = 0;
    this.drag.active = false;
    this.drag.aimRaw = 0;
    this.drag.liftRaw = 0;
    this.sparks.length = 0;
    this.ghosts.length = 0;
    this.tailLayer = 'back';
    this.tailZ = 0;
    this.time = 0;
    this.phase = 0;
    this.breathPhase = 0;
    this.runPhase = 0;
    this.springs.lean.snap(POSES.idle.lean);
    this.springs.head.snap(0);
    this.springs.arm.snap(POSES.idle.arm);
    this.springs.weapon.snap(POSES.idle.weapon);
    this.springs.legNear.snap(POSES.idle.legNear);
    this.springs.legFar.snap(POSES.idle.legFar);
    this.springs.dragAim.snap(0);
    this.springs.dragLift.snap(0);
    this.springs.dragX.snap(0);
    this.snapChains();
    this.lastWeaponAngle = POSES.idle.weapon;
    this.signature++;
  }

  // ---------------- 绘制 ----------------

  draw(ctx, x, y, opts = {}) {
    const staticView = !!opts.static;
    const base = POSES[this.pose];
    const lean = staticView ? 0 : this.springs.lean.x;
    const headTilt = staticView ? 0 : this.springs.head.x;
    const arm = staticView ? base.arm : this.springs.arm.x;
    const weapon = staticView ? base.weapon : this.springs.weapon.x;
    const legNear = staticView ? base.legNear : this.springs.legNear.x;
    const legFar = staticView ? base.legFar : this.springs.legFar.x;
    const bob = staticView ? 0 : Math.round(this.bob);
    const lift = staticView ? 0 : Math.round(this.lift);
    const rootX = staticView ? x : x + Math.round(this.springs.dragX.x);
    const rootY = y - bob - lift;
    const hip = { x: rootX, y: rootY - 27 };
    const headBase = addRot(hip, 0, -31, lean);
    const headAng = lean + headTilt;
    const shoulder = addRot(hip, 7, -25, lean);
    const hand = {
      x: shoulder.x + Math.cos(arm) * 17,
      y: shoulder.y + Math.sin(arm) * 17,
    };
    const tailRoot = addRot(hip, -9, -3, lean * 0.8);
    const scarfRoot = addRot(hip, 2, -28, lean);
    const braidRoot = addRot(headBase, -8, -26, headAng);
    const lockLRoot = addRot(headBase, -13, -23, headAng);
    const lockRRoot = addRot(headBase, 13, -23, headAng);
    const ahogeRoot = addRot(headBase, 3, -38, headAng);

    const depth = staticView ? 0 : this.params.tailDepth;
    const tailAngles = staticView
      ? staticAngles(base.tailBase, base.tailCurl, this.params.segments)
      : this.chains.tail.nodes.map((n) => n.x);
    const braidAngles = staticView
      ? staticAngles(base.braidBase, base.braidCurl, 6)
      : this.chains.braid.nodes.map((n) => n.x);
    const lockLAngles = staticView
      ? staticAngles(base.lockLBase, base.lockCurl, 4)
      : this.chains.lockL.nodes.map((n) => n.x);
    const lockRAngles = staticView
      ? staticAngles(base.lockRBase, base.lockCurl, 4)
      : this.chains.lockR.nodes.map((n) => n.x);
    const scarfAngles = staticView
      ? staticAngles(base.scarfBase, base.scarfCurl, 5)
      : this.chains.scarf.nodes.map((n) => n.x);
    const ahogeAngles = staticView
      ? staticAngles(-1.18, -0.1, 3)
      : this.chains.ahoge.nodes.map((n) => n.x);

    const tailJoints = chainJoints(tailRoot, tailAngles, 5.2);
    const tailWidths = tailJoints.map((_, i) => tailWidth(i / tailJoints.length));
    const tailTipZ = depth * Math.cos(this.phase);
    const tailLayer = staticView ? 'back' : this.tailLayer;
    if (depth > 0) {
      const n = tailJoints.length;
      for (let i = 0; i < n; i++) {
        const u = i / (n - 1);
        const zi = depth * Math.cos(this.phase - 0.16 * i) * (0.2 + 0.8 * u);
        const s = 1 + 0.12 * zi;
        const p = tailJoints[i];
        tailJoints[i] = {
          x: tailRoot.x + (p.x - tailRoot.x) * s,
          y: tailRoot.y + (p.y - tailRoot.y) * s + 1.2 * zi,
        };
        tailWidths[i] *= 1 + 0.08 * zi;
      }
    }

    drawGroundShadow(ctx, rootX, y + 2, staticView ? 27 : 31, 0.32);

    // 后层：围巾 → 后发 → 尾巴
    drawScarf(ctx, scarfRoot, chainJoints(scarfRoot, scarfAngles, 6), scarfWidth);
    drawBraid(ctx, braidRoot, chainJoints(braidRoot, braidAngles, 6.2), braidWidth);
    if (tailLayer === 'back') {
      drawTail(ctx, tailJoints, tailWidths, tailTipZ);
    }

    // 腿
    const hipNear = addRot(hip, 4.5, 0, lean);
    const hipFar = addRot(hip, -4.5, 0, lean);
    stampSprite(ctx, this.sprites.legFar, hipFar.x, hipFar.y, lean * 0.2 + legFar, 5, 1);
    stampSprite(ctx, this.sprites.legNear, hipNear.x, hipNear.y, lean * 0.2 + legNear, 5, 1);

    // 躯干 / 头
    stampSprite(ctx, this.sprites.torso, hip.x, hip.y, lean, 15, 34);
    stampSprite(ctx, this.sprites.head, headBase.x, headBase.y, headAng, 22, 40);

    // 侧发（前层）
    drawLock(ctx, lockLRoot, chainJoints(lockLRoot, lockLAngles, 5.2), lockWidth, true);
    drawLock(ctx, lockRRoot, chainJoints(lockRRoot, lockRAngles, 5.2), lockWidth, false);
    drawAhoge(ctx, chainJoints(ahogeRoot, ahogeAngles, 5));

    // 前层尾巴
    if (tailLayer === 'front') {
      drawTail(ctx, tailJoints, tailWidths, tailTipZ);
    }

    // 手臂 + 武器
    drawArm(ctx, shoulder, hand, arm);
    // 残影
    for (const g of this.ghosts) {
      const a = Math.max(0, g.life / g.max) * 0.16;
      stampSprite(ctx, this.sprites.weapon, g.x, g.y, g.a, 5, 31, a);
    }
    stampSprite(ctx, this.sprites.weapon, hand.x, hand.y, weapon, 5, 31);

    // 火花
    for (const p of this.sparks) {
      ctx.globalAlpha = clamp(p.life / p.max, 0.15, 1);
      r(ctx, p.color, p.x, p.y, p.size, p.size);
      ctx.globalAlpha = 1;
    }

    if (!staticView) {
      this._tailGeom = {
        root: tailRoot,
        pts: tailJoints,
        z: tailTipZ,
        angles: tailAngles,
        hip,
        headBase,
        shoulder,
        hand,
      };
      this._hand = hand;
      this._weaponAngleDrawn = weapon;
    }
  }

  drawDebug(ctx) {
    const g = this._tailGeom;
    if (!g) return;
    const yel = '#ffd27a';
    const teal = '#79f2c0';
    const red = '#ff8a6a';
    const dim = 'rgba(255,210,122,0.4)';

    // 链关节
    for (const p of g.pts) crosses(ctx, teal, p.x, p.y, 1);
    for (let i = 0; i < g.pts.length - 1; i++) {
      linePx(ctx, dim, g.pts[i].x, g.pts[i].y, g.pts[i + 1].x, g.pts[i + 1].y);
    }
    // 锚点
    crosses(ctx, yel, g.hip.x, g.hip.y, 3);
    crosses(ctx, yel, g.headBase.x, g.headBase.y, 2);
    crosses(ctx, red, g.shoulder.x, g.shoulder.y, 2);
    crosses(ctx, red, g.hand.x, g.hand.y, 2);

    // 尾巴根部相位椭圆（横向 sin / 深度 cos）
    const rx = 31;
    const ry = 9;
    for (let a = 0; a < TAU; a += 0.18) {
      dot(ctx, dim, g.root.x + Math.sin(a) * rx, g.root.y + Math.cos(a) * ry);
    }
    const px = g.root.x + Math.sin(this.phase) * rx;
    const py = g.root.y + Math.cos(this.phase) * ry;
    crosses(ctx, yel, px, py, 1);
    linePx(ctx, 'rgba(255,210,122,0.5)', g.root.x, g.root.y, px, py);

    // Z 标尺
    const bx = Math.round(g.root.x - 44);
    const by = Math.round(g.root.y - 20);
    r(ctx, 'rgba(10,14,24,0.7)', bx - 13, by - 8, 30, 34);
    r(ctx, dim, bx, by, 1, 22);
    r(ctx, dim, bx - 4, by + 11, 9, 1);
    const zy = by + 11 - clamp(g.z, -1, 1) * 11;
    r(ctx, g.z >= 0 ? teal : red, bx - 3, zy, 7, 1);
    pixelText(ctx, 'Z', bx - 11, by - 15, 1, yel);
    pixelText(ctx, (g.z >= 0 ? '+' : '') + g.z.toFixed(2), bx + 3, by - 15, 1, g.z >= 0 ? teal : red);
    pixelText(ctx, this.tailLayer === 'front' ? 'FRONT' : 'BACK', bx - 8, by + 26, 1, this.tailLayer === 'front' ? teal : red);

    // 武器目标 vs 实际
    const hand = g.hand;
    const tgt = this._dbgWeaponTarget;
    const cur = this._weaponAngleDrawn ?? 0;
    linePx(ctx, 'rgba(121,242,192,0.55)', hand.x, hand.y, hand.x + Math.sin(tgt) * 30, hand.y - Math.cos(tgt) * 30);
    linePx(ctx, 'rgba(255,138,106,0.75)', hand.x, hand.y, hand.x + Math.sin(cur) * 30, hand.y - Math.cos(cur) * 30);

    // 拖拽目标
    if (this.drag.active) {
      const tx = this.drag.tx;
      const ty = this.drag.ty;
      crosses(ctx, teal, tx, ty, 4);
      for (let i = 0; i < 6; i++) {
        const t = i / 6;
        dot(ctx, 'rgba(121,242,192,0.5)', hand.x + (tx - hand.x) * t, hand.y + (ty - hand.y) * t);
      }
    }

    // 文本
    pixelText(ctx, 'SEG ' + this.params.segments, Math.round(g.root.x + 20), Math.round(g.root.y + 20), 1, yel);
    pixelText(ctx, 'PHASE ' + (this.phase % TAU).toFixed(1), Math.round(g.root.x + 20), Math.round(g.root.y + 28), 1, yel);
  }
}

// ---- 软体链的像素绘制 ----

function drawAhoge(ctx, pts) {
  const n = pts.length - 1;
  const widths = pts.map((_, i) => 2.2 - 1.3 * (i / pts.length));
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.out, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, widths[i] + 1.1, widths[i + 1] + 1.1);
  }
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.hair, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, widths[i], widths[i + 1]);
  }
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.hairHi, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, 0.6, 0.45);
  }
  const tip = pts[pts.length - 1];
  dot(ctx, C.hairHi, tip.x, tip.y);
}

function drawTail(ctx, pts, widths, z) {
  const n = pts.length - 1;
  // 关节处的椭圆让轮廓呈蓬松的毛簇，而不是一根光滑的胡萝卜
  for (let i = 0; i <= n; i++) {
    pixelEllipse(ctx, C.out, pts[i].x, pts[i].y, widths[i] + 1.6, widths[i] * 1.06 + 1.5);
  }
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.out, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, widths[i] + 1.6, widths[i + 1] + 1.6);
  }
  for (let i = 0; i <= n; i++) {
    pixelEllipse(ctx, C.tail, pts[i].x, pts[i].y, widths[i], widths[i] * 1.06);
  }
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.tail, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, widths[i], widths[i + 1]);
  }
  // 法线：统一取“上方”，用于高光/阴影/毛簇
  const normals = [];
  for (let i = 0; i <= n; i++) {
    const a = pts[Math.min(n, i + 1)];
    const b = pts[Math.max(0, i - 1)];
    const dx = a.x - b.x;
    const dy = a.y - b.y;
    const len = Math.hypot(dx, dy) || 1;
    let nx = -dy / len;
    let ny = dx / len;
    if (ny > 0) {
      nx = -nx;
      ny = -ny;
    }
    normals.push({ nx, ny });
  }
  // 上缘高光
  for (let i = 0; i < n; i++) {
    const o0 = widths[i] * 0.4;
    const o1 = widths[i + 1] * 0.4;
    taperedCapsule(ctx, C.tailHi, pts[i].x + normals[i].nx * o0, pts[i].y + normals[i].ny * o0, pts[i + 1].x + normals[i + 1].nx * o1, pts[i + 1].y + normals[i + 1].ny * o1, 0.9, 0.8);
  }
  // 下缘阴影
  for (let i = 1; i < n; i++) {
    const o0 = widths[i] * 0.5;
    const o1 = widths[i + 1] * 0.5;
    taperedCapsule(ctx, C.tailSh, pts[i].x - normals[i].nx * o0, pts[i].y - normals[i].ny * o0, pts[i + 1].x - normals[i + 1].nx * o1, pts[i + 1].y - normals[i + 1].ny * o1, 1.2, 1.0);
  }
  // 毛簇：沿上下缘伸出几撮，破掉“光滑胡萝卜”轮廓
  const spike = (i, len) => {
    if (i < 1 || i >= n) return;
    const nn = normals[i];
    const bx = pts[i].x + nn.nx * widths[i] * 0.8;
    const by = pts[i].y + nn.ny * widths[i] * 0.8;
    const ex = bx + nn.nx * len;
    const ey = by + nn.ny * len;
    taperedCapsule(ctx, C.out, bx, by, ex, ey, 2.6, 0.7);
    taperedCapsule(ctx, C.tail, bx, by, ex, ey, 1.7, 0.3);
  };
  spike(1, 6.5);
  spike(2, 8.0);
  spike(3, 8.8);
  spike(4, 8.0);
  spike(5, 6.8);
  spike(6, 5.0);
  // 深色环纹（狐尾特征）
  for (const i of [2, 4, 6]) {
    if (i >= n) continue;
    const dx = pts[i + 1].x - pts[i].x;
    const dy = pts[i + 1].y - pts[i].y;
    const len = Math.hypot(dx, dy) || 1;
    const nx = -dy / len;
    const ny = dx / len;
    const half = widths[i] * 0.7;
    taperedCapsule(ctx, C.tailStripe, pts[i].x - nx * half, pts[i].y - ny * half, pts[i].x + nx * half, pts[i].y + ny * half, 1.3, 1.3);
  }
  // 奶油色尾尖（只覆盖最后一节，避免大色块）
  taperedCapsule(ctx, C.tailTip, pts[n - 1].x, pts[n - 1].y, pts[n].x, pts[n].y, widths[n - 1] * 0.8, widths[n] * 0.9);
  pixelEllipse(ctx, C.tailTip, pts[n].x, pts[n].y, Math.max(1.5, widths[n] * 0.8), Math.max(1.5, widths[n] * 0.8));
  // 尾尖小簇
  const tip = pts[pts.length - 1];
  const prev = pts[pts.length - 2];
  const a = Math.atan2(tip.y - prev.y, tip.x - prev.x);
  dot(ctx, C.tailTip, tip.x + Math.cos(a) * 2, tip.y + Math.sin(a) * 2);
  dot(ctx, C.tailTip, tip.x + Math.cos(a - 0.4) * 2, tip.y + Math.sin(a - 0.4) * 2);
  if (z !== undefined && z > 0.2) dot(ctx, 'rgba(255,232,195,0.5)', tip.x + Math.cos(a) * 1, tip.y + Math.sin(a) * 1);
}

function drawBraid(ctx, root, pts, widthFn) {
  const n = pts.length - 1;
  const widths = pts.map((_, i) => widthFn(i / pts.length));
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.out, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, widths[i] + 1.4, widths[i + 1] + 1.4);
  }
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.hair, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, widths[i], widths[i + 1]);
  }
  for (let i = 0; i < n; i++) {
    const dx = pts[i + 1].x - pts[i].x;
    const dy = pts[i + 1].y - pts[i].y;
    const len = Math.hypot(dx, dy) || 1;
    const nx = -dy / len;
    const ny = dx / len;
    taperedCapsule(ctx, C.hairHi, pts[i].x + nx * widths[i] * 0.35, pts[i].y + ny * widths[i] * 0.35, pts[i + 1].x + nx * widths[i + 1] * 0.35, pts[i + 1].y + ny * widths[i + 1] * 0.35, 0.8, 0.7);
  }
  for (const i of [2, 4]) {
    if (i >= n) continue;
    pixelEllipse(ctx, C.hairSh, pts[i].x, pts[i].y, widths[i] * 0.7, 1.2);
  }
  // 红色发绳 + 发梢
  const tip = pts[pts.length - 1];
  pixelEllipse(ctx, C.scarf, tip.x, tip.y, 2, 1.6);
  dot(ctx, C.scarfHi, tip.x, tip.y - 1);
  const prev = pts[pts.length - 2];
  const a = Math.atan2(tip.y - prev.y, tip.x - prev.x);
  dot(ctx, C.hair, tip.x + Math.cos(a) * 2, tip.y + Math.sin(a) * 2);
  dot(ctx, C.hairHi, tip.x + Math.cos(a) * 3, tip.y + Math.sin(a) * 3);
  if (root) dot(ctx, C.hairSh, root.x, root.y);
}

function drawLock(ctx, root, pts, widthFn, left) {
  const n = pts.length - 1;
  const widths = pts.map((_, i) => widthFn(i / pts.length));
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.out, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, widths[i] + 1.2, widths[i + 1] + 1.2);
  }
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, left ? C.hair : C.hairSh, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, widths[i], widths[i + 1]);
  }
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.hairHi, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, 0.6, 0.5);
  }
  if (root) dot(ctx, C.hairDeep, root.x, root.y);
}

function drawScarf(ctx, root, pts, widthFn) {
  const n = pts.length - 1;
  const widths = pts.map((_, i) => widthFn(i / pts.length));
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.out, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, widths[i] + 1.4, widths[i + 1] + 1.4);
  }
  for (let i = 0; i < n; i++) {
    taperedCapsule(ctx, C.scarf, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, widths[i], widths[i + 1]);
  }
  // 下缘阴影
  for (let i = 1; i < n; i++) {
    const dx = pts[i + 1].x - pts[i].x;
    const dy = pts[i + 1].y - pts[i].y;
    const len = Math.hypot(dx, dy) || 1;
    const nx = -dy / len;
    const ny = dx / len;
    taperedCapsule(ctx, C.scarfSh, pts[i].x - nx * widths[i] * 0.35, pts[i].y - ny * widths[i] * 0.35 + 1, pts[i + 1].x - nx * widths[i + 1] * 0.35, pts[i + 1].y - ny * widths[i + 1] * 0.35 + 1, 1, 0.9);
  }
  // 分叉尾
  const tip = pts[pts.length - 1];
  const prev = pts[pts.length - 2];
  const a = Math.atan2(tip.y - prev.y, tip.x - prev.x);
  for (const off of [-0.28, 0.22]) {
    const ex = tip.x + Math.cos(a + off) * 6;
    const ey = tip.y + Math.sin(a + off) * 6;
    taperedCapsule(ctx, C.out, tip.x, tip.y, ex, ey, 2.2, 1.2);
    taperedCapsule(ctx, C.scarf, tip.x, tip.y, ex, ey, 1.4, 0.7);
  }
  dot(ctx, C.scarfHi, tip.x, tip.y - 1);
  if (root) dot(ctx, C.scarfSh, root.x, root.y);
}

function drawArm(ctx, shoulder, hand, angle) {
  // 袖子、袖口、手
  taperedCapsule(ctx, C.out, shoulder.x, shoulder.y, hand.x, hand.y, 4.4, 3.3);
  const t = 0.72;
  const wx = shoulder.x + (hand.x - shoulder.x) * t;
  const wy = shoulder.y + (hand.y - shoulder.y) * t;
  taperedCapsule(ctx, C.tunic, shoulder.x, shoulder.y, wx, wy, 3.2, 2.6);
  taperedCapsule(ctx, C.tunicHi, shoulder.x + 0.5, shoulder.y - 0.5, wx, wy - 0.5, 1.2, 0.9);
  taperedCapsule(ctx, C.cream, wx, wy, hand.x - 1, hand.y - 1, 2.8, 2.4);
  pixelEllipse(ctx, C.out, hand.x, hand.y, 3.3, 3.3);
  pixelEllipse(ctx, C.skin, hand.x, hand.y, 2.6, 2.6);
  pixelEllipse(ctx, C.skinHi, hand.x - 1, hand.y - 1, 1.2, 1.2);
  // 肩甲
  pixelEllipse(ctx, C.tunicSh, shoulder.x, shoulder.y, 4, 3.4);
  pixelEllipse(ctx, C.tunicHi, shoulder.x - 1, shoulder.y - 1, 1.5, 1.5);
}

function drawGroundShadow(ctx, x, y, w, alpha) {
  ctx.globalAlpha = alpha;
  pixelEllipse(ctx, '#05060c', x, y, w, Math.max(3, w * 0.17));
  ctx.globalAlpha = 1;
}
