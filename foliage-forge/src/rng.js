// Deterministic PRNG + seed helpers. No external dependency.
export function hashSeed(input) {
  if (typeof input === 'number' && Number.isFinite(input)) {
    const n = Math.floor(Math.abs(input)) >>> 0;
    return n || 1;
  }
  const text = String(input ?? '');
  let h = 2166136261 >>> 0;
  for (let i = 0; i < text.length; i++) {
    h ^= text.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0 || 1;
}

export function normalizeSeed(input) {
  const n = Math.abs(Math.floor(Number(input) || 0)) % 999999;
  return n || 1;
}

export function mulberry32(seed) {
  let a = seed >>> 0;
  return function next() {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export class Rng {
  constructor(seed) {
    this.seed = hashSeed(seed);
    this._next = mulberry32(this.seed);
    this._spare = null;
  }

  next() {
    return this._next();
  }

  range(min, max) {
    return min + (max - min) * this._next();
  }

  int(min, max) {
    return Math.floor(this.range(min, max + 1));
  }

  chance(p) {
    return this._next() < p;
  }

  sign() {
    return this._next() < 0.5 ? -1 : 1;
  }

  pick(list) {
    return list[Math.min(list.length - 1, Math.floor(this._next() * list.length))];
  }

  normal() {
    if (this._spare !== null) {
      const v = this._spare;
      this._spare = null;
      return v;
    }
    let u = 0;
    let v = 0;
    while (u === 0) u = this._next();
    while (v === 0) v = this._next();
    const mag = Math.sqrt(-2 * Math.log(u));
    this._spare = mag * Math.sin(2 * Math.PI * v);
    return mag * Math.cos(2 * Math.PI * v);
  }
}

export function randomSeed() {
  return Math.floor(1 + Math.random() * 999998);
}
