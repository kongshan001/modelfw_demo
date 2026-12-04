// 像素呼吸实验室 · 物理核心
// 纯数学、无 DOM：弹簧、链、缓动、整像素迟滞。
// 公式来源与许可说明见 CREDITS.md（机制研究 FGTCA/PixelBreath, Apache-2.0）。

export const TAU = Math.PI * 2;
export const clamp = (v, lo, hi) => (v < lo ? lo : v > hi ? hi : v);
export const lerp = (a, b, t) => a + (b - a) * t;
export const smoothstep = (t) => {
  t = clamp(t, 0, 1);
  return t * t * (3 - 2 * t);
};
export const easeOutCubic = (t) => 1 - Math.pow(1 - clamp(t, 0, 1), 3);
export const easeInCubic = (t) => Math.pow(clamp(t, 0, 1), 3);
export const easeInOutCubic = (t) =>
  t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;

// 阻尼弹簧：x'' = -w0^2 (x - target) - 2 zeta w0 x'
// 半隐式欧拉，与参考实现同一积分顺序（先速度后位置）。
export class DampedSpring {
  constructor(x = 0) {
    this.x = x;
    this.v = 0;
  }
  snap(x) {
    this.x = x;
    this.v = 0;
  }
  step(target, w0, zeta, dt) {
    this.v += (-w0 * w0 * (this.x - target) - 2 * zeta * w0 * this.v) * dt;
    this.x += this.v * dt;
  }
}

// 多节弹簧链：每节是独立阻尼弹簧，目标 = 根角 + 卷曲 + 行波。
// 越靠梢部 ω0 越低、ζ 略高，所以根先动、梢后动，形成“一节一节传过去”。
export class SpringChain {
  constructor(n = 8) {
    this.nodes = [];
    this.setCount(n, 0);
  }
  setCount(n, baseAngle = 0) {
    const old = this.nodes;
    this.nodes = [];
    for (let i = 0; i < n; i++) {
      const node = new DampedSpring(baseAngle);
      if (old[i]) {
        node.x = old[i].x;
        node.v = old[i].v;
      }
      this.nodes.push(node);
    }
  }
  reset(baseAngle, curl = 0) {
    const n = this.nodes.length;
    for (let i = 0; i < n; i++) {
      this.nodes[i].snap(baseAngle + curl * (n > 1 ? i / (n - 1) : 0));
    }
  }
  /**
   * @param {number} baseAngle 根部朝向（弧度，0=右，顺时针为正）
   * @param {object} p {w0,zeta,amp,phase,lag,decay,curl,inertia}
   */
  step(baseAngle, p, dt) {
    const n = this.nodes.length;
    const inertia = p.inertia ?? 1;
    const waveMix = 0.55 + 0.45 * inertia;
    const stiffMix = 1.1 - 0.1 * inertia;
    for (let i = 0; i < n; i++) {
      const u = n > 1 ? i / (n - 1) : 0;
      const wave =
        (p.amp ?? 0) *
        Math.pow(p.decay ?? 0.88, i) *
        Math.sin((p.phase ?? 0) - i * (p.lag ?? 0.32)) *
        waveMix;
      const target = baseAngle + (p.curl ?? 0) * i + wave;
      const w0 = p.w0 * stiffMix * (1 - 0.38 * u);
      const zeta = p.zeta * (1 + 0.18 * u);
      this.nodes[i].step(target, w0, zeta, dt);
    }
  }
  warmup(baseAngle, p, dt, steps = 240) {
    for (let i = 0; i < steps; i++) this.step(baseAngle, p, dt);
  }
  angle(i) {
    return this.nodes[Math.min(i, this.nodes.length - 1)].x;
  }
}

// 整像素迟滞：位移在阈值附近时保持上一次整数，避免边缘闪烁。
// 参考实现使用 0.5+0.2 px 的时间迟滞；这里用于呼吸/拖拽等整像素偏移。
export function hystereticRound(value, current, hyst = 0.2) {
  if (Math.abs(value - current) <= 0.5 + hyst) return current;
  return Math.round(value);
}

// 软硬映射：刚度 0..1 -> 固有频率；阻尼 0..1 -> 阻尼比。
// 参考源码 phys_params() 的曲线（3.2e^-1.52soft / 0.7-0.45soft）做实时可调重写。
export function springParams(stiffness, damping, inertia) {
  const s = clamp(stiffness, 0, 1);
  const d = clamp(damping, 0, 1);
  const f0 = 0.75 + 2.7 * s; // 0.75 .. 3.45 Hz
  const zeta = 0.18 + 0.85 * d; // 0.18 .. 1.03
  return {
    w0: TAU * f0,
    zeta,
    f0,
    stiffness: s,
    damping: d,
    inertia,
  };
}
