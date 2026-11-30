// Rolling Rush — original downhill marble track.
// The centreline is a hand-authored spline; the surface is a banked half-pipe.
// Collision is analytic: nearest centreline sample -> local (s, u, h) space.
import * as THREE from 'three';

export const WORLD_UP = new THREE.Vector3(0, 1, 0);

export function mulberry32(seed) {
  let a = seed >>> 0;
  return function next() {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
function smoothstep(a, b, x) {
  const t = clamp((x - a) / (b - a), 0, 1);
  return t * t * (3 - 2 * t);
}

const PALETTE = {
  cream: 0xf4e4c4,
  sand: 0xe9d2aa,
  sandDeep: 0xdcc09a,
  coral: 0xe0614c,
  coralDark: 0xc74d3e,
  teal: 0x2f8f83,
  tealDark: 0x257a70,
  rail: 0xfff3da,
  skirt: 0x4b3a48,
  gold: 0xffc857,
};

export class Track {
  constructor() {
    this.halfWidth = 5.6;
    this.bowlDepth = 1.75;
    this.sampleCount = 1600;
    this.samples = [];
    this.meshGroup = new THREE.Group();
    this.meshGroup.name = 'track';
    this.boostMaterial = null;
    this.checkpoints = [];
    this.finishS = 0;
    this.length = 0;
    this._buildSamples();
    this._defineCourse();
    this._buildMesh();
    this._buildBoosts();
  }

  _buildSamples() {
    // Original serpentine descent: plateau start, S-curves, hairpins, finish runout.
    // The layout is authored for this project only.
    const control = [
      [0, 46, 40], [0, 45.5, 0], [0, 44.5, -40], [0, 43.5, -80],
      [10, 40, -140], [32, 34, -200], [30, 28, -270], [6, 22, -330],
      [-24, 17, -390], [-40, 11, -460], [-22, 5, -530], [10, -1, -590],
      [38, -8, -660], [40, -15, -730], [16, -23, -800], [-20, -31, -860],
      [-46, -40, -930], [-32, -49, -1010], [2, -57, -1070], [36, -66, -1140],
      [52, -75, -1220], [34, -85, -1300], [-4, -94, -1360], [-38, -103, -1430],
      [-34, -113, -1510], [-4, -122, -1580], [24, -130, -1650], [20, -137, -1720],
      [0, -140, -1780], [0, -140, -1850],
    ].map((p) => new THREE.Vector3(p[0], p[1], p[2]));

    const curve = new THREE.CatmullRomCurve3(control, false, 'catmullrom', 0.5);
    curve.updateArcLengths();
    const N = this.sampleCount;
    const pts = curve.getSpacedPoints(N);
    this.length = curve.getLength();
    this.step = this.length / N;

    const rawTangent = [];
    for (let i = 0; i <= N; i++) {
      const a = pts[Math.max(0, i - 1)];
      const b = pts[Math.min(N, i + 1)];
      rawTangent.push(new THREE.Vector3().subVectors(b, a).normalize());
    }

    let s = 0;
    for (let i = 0; i <= N; i++) {
      if (i > 0) s += pts[i].distanceTo(pts[i - 1]);
      const t = rawTangent[i].clone();
      let r = new THREE.Vector3().crossVectors(t, WORLD_UP).normalize();
      let up = new THREE.Vector3().crossVectors(r, t).normalize();

      // Bank into the turn: sample the tangent change over a smoothed window.
      const j0 = Math.max(0, i - 4);
      const j1 = Math.min(N, i + 4);
      const span = Math.max(0.001, (j1 - j0) * this.step);
      const turn = new THREE.Vector3().subVectors(rawTangent[j1], rawTangent[j0]).dot(r) / span;
      const bank = clamp(turn * 42, -0.34, 0.34);
      const cos = Math.cos(bank), sin = Math.sin(bank);
      const rb = r.clone().multiplyScalar(cos).addScaledVector(up, -sin);
      const ub = up.clone().multiplyScalar(cos).addScaledVector(r, sin);
      this.samples.push({ p: pts[i].clone(), t, r: rb, u: ub, s, bank });
    }
  }

  _defineCourse() {
    const finish = this.length - 110;
    this.finishS = finish;
    this.startS = 42;
    this.startGateS = 66;
    this.ramps = [
      { s: finish * 0.175, len: 11, height: 1.5 },
      { s: finish * 0.565, len: 12, height: 1.7 },
    ];
    this.checkpointFractions = [0.25, 0.5, 0.75];
    this.checkpoints = this.checkpointFractions.map((f) => finish * f);

    this.boostDefs = [0.085, 0.215, 0.335, 0.45, 0.585, 0.705, 0.815, 0.92].map((f, i) => ({
      s: finish * f,
      len: 13,
      u: [-2.3, 2.3, 0][i % 3],
      halfW: 1.55,
    }));

    this.boulderDefs = [0.135, 0.295, 0.41, 0.53, 0.655, 0.79].map((f, i) => ({
      s: finish * f,
      uCenter: (i % 2 ? 1 : -1) * 0.9,
      amp: 2.5 + (i % 3) * 0.35,
      period: 3.2 + (i % 4) * 0.5,
      phase: i * 1.7,
      radius: 0.95,
    }));
    this.archFractions = [0.39, 0.76];
    this.archS = this.archFractions.map((f) => finish * f);
    this.bannerS = [this.startGateS, ...this.checkpoints, finish];
  }

  bowl(u) {
    const a = Math.min(Math.abs(u), this.halfWidth) / this.halfWidth;
    return this.bowlDepth * a * a;
  }

  rampLift(s) {
    let h = 0;
    for (const ramp of this.ramps) {
      const t = (s - (ramp.s - ramp.len * 0.5)) / ramp.len;
      if (t > 0 && t < 1) {
        h += ramp.height * smoothstep(0, 0.58, t) * (1 - smoothstep(0.78, 1, t));
      }
    }
    return h;
  }

  surfaceHeight(s, u) {
    return this.bowl(u) + this.rampLift(s);
  }

  sampleAtS(s) {
    const f = clamp(s / this.step, 0, this.sampleCount - 0.0001);
    const i = Math.floor(f);
    const frac = f - i;
    const a = this.samples[i];
    const b = this.samples[Math.min(this.sampleCount, i + 1)];
    return {
      p: a.p.clone().lerp(b.p, frac),
      t: a.t.clone().lerp(b.t, frac).normalize(),
      r: a.r.clone().lerp(b.r, frac).normalize(),
      u: a.u.clone().lerp(b.u, frac).normalize(),
      s,
    };
  }

  // Add a local offset to a frame; used by props, gates and boulders.
  pointAt(s, u, lift = 0, out = new THREE.Vector3()) {
    const f = this.sampleAtS(s);
    out.copy(f.p).addScaledVector(f.r, u).addScaledVector(f.u, this.surfaceHeight(s, u) + lift);
    return { pos: out, frame: f };
  }

  nearestIndex(pos, hint = -1) {
    const S = this.samples;
    let best = -1;
    let bestD = Infinity;
    let lo = 0;
    let hi = this.sampleCount;
    if (hint >= 0) {
      lo = Math.max(0, hint - 70);
      hi = Math.min(this.sampleCount, hint + 70);
    }
    for (let i = lo; i <= hi; i++) {
      const p = S[i].p;
      const dx = pos.x - p.x, dy = pos.y - p.y, dz = pos.z - p.z;
      const d = dx * dx + dy * dy + dz * dz;
      if (d < bestD) { bestD = d; best = i; }
    }
    if (hint >= 0 && (best === lo || best === hi)) return this.nearestIndex(pos, -1);
    return best;
  }

  // Analytic ball-vs-track query. `out` is reused by the caller.
  querySurface(pos, hint, out = {}) {
    const i = this.nearestIndex(pos, hint);
    const smp = this.samples[i];
    const dx = pos.x - smp.p.x, dy = pos.y - smp.p.y, dz = pos.z - smp.p.z;
    const along = dx * smp.t.x + dy * smp.t.y + dz * smp.t.z;
    const uRaw = dx * smp.r.x + dy * smp.r.y + dz * smp.r.z;
    const hCenter = dx * smp.u.x + dy * smp.u.y + dz * smp.u.z;
    const s = clamp(smp.s + along, 0, this.length);
    const u = clamp(uRaw, -this.halfWidth, this.halfWidth);
    const H = this.surfaceHeight(s, u);

    // Surface point at (s, u), using the local frame.
    const sx = smp.p.x + smp.t.x * along + smp.r.x * u + smp.u.x * H;
    const sy = smp.p.y + smp.t.y * along + smp.r.y * u + smp.u.y * H;
    const sz = smp.p.z + smp.t.z * along + smp.r.z * u + smp.u.z * H;

    const dHdu = 2 * this.bowlDepth * u / (this.halfWidth * this.halfWidth);
    const dHds = (this.rampLift(s + 0.45) - this.rampLift(s - 0.45)) / 0.9;
    let nx = smp.u.x - smp.r.x * dHdu - smp.t.x * dHds;
    let ny = smp.u.y - smp.r.y * dHdu - smp.t.y * dHds;
    let nz = smp.u.z - smp.r.z * dHdu - smp.t.z * dHds;
    const nl = Math.hypot(nx, ny, nz) || 1;
    nx /= nl; ny /= nl; nz /= nl;

    const dist = (pos.x - sx) * nx + (pos.y - sy) * ny + (pos.z - sz) * nz;

    out.index = i;
    out.s = s;
    out.uRaw = uRaw;
    out.u = u;
    out.H = H;
    out.hCenter = hCenter;
    out.wallTop = this.bowlDepth + this.rampLift(s);
    out.dist = dist;
    out.progress = clamp(s / this.finishS, 0, 1.2);
    out.px = sx; out.py = sy; out.pz = sz;
    out.nx = nx; out.ny = ny; out.nz = nz;
    out.tx = smp.t.x; out.ty = smp.t.y; out.tz = smp.t.z;
    out.rx = smp.r.x; out.ry = smp.r.y; out.rz = smp.r.z;
    out.ux = smp.u.x; out.uy = smp.u.y; out.uz = smp.u.z;
    return out;
  }

  _colorAt(s, u, color) {
    const a = Math.abs(u) / this.halfWidth;
    const band = Math.floor(s / 72) % 2;
    const wall = band ? new THREE.Color(PALETTE.coral) : new THREE.Color(PALETTE.teal);
    const wallDark = band ? new THREE.Color(PALETTE.coralDark) : new THREE.Color(PALETTE.tealDark);
    const stripe = Math.floor(s / 13) % 2;
    const base = new THREE.Color(stripe ? PALETTE.cream : PALETTE.sand);
    const edge = new THREE.Color(stripe ? PALETTE.sand : PALETTE.sandDeep);
    const rampHere = this.rampLift(s) > 0.12;
    if (rampHere) {
      base.lerp(new THREE.Color(PALETTE.gold), 0.35);
      edge.lerp(new THREE.Color(PALETTE.gold), 0.3);
    }
    base.lerp(edge, Math.min(1, a * 0.6));
    const t = smoothstep(0.6, 0.92, a);
    color.copy(base).lerp(wallDark.clone().lerp(wall, 0.65), t);
    // gentle per-vertex variation so the low-poly surface is not flat
    const n = 0.94 + 0.06 * Math.sin(s * 0.37 + u * 1.7);
    color.multiplyScalar(n);
    return color;
  }

  _buildMesh() {
    const lateral = 14;
    const rings = [];
    for (let i = 0; i <= this.sampleCount; i += 2) rings.push(this.samples[i]);
    if (rings[rings.length - 1] !== this.samples[this.sampleCount]) rings.push(this.samples[this.sampleCount]);

    const verts = [];
    const colors = [];
    const indices = [];
    const c = new THREE.Color();
    for (let ri = 0; ri < rings.length; ri++) {
      const smp = rings[ri];
      for (let j = 0; j <= lateral; j++) {
        const u = -this.halfWidth + (2 * this.halfWidth) * (j / lateral);
        const H = this.surfaceHeight(smp.s, u);
        verts.push(
          smp.p.x + smp.r.x * u + smp.u.x * H,
          smp.p.y + smp.r.y * u + smp.u.y * H,
          smp.p.z + smp.r.z * u + smp.u.z * H,
        );
        this._colorAt(smp.s, u, c);
        colors.push(c.r, c.g, c.b);
      }
    }
    for (let ri = 0; ri < rings.length - 1; ri++) {
      for (let j = 0; j < lateral; j++) {
        const a = ri * (lateral + 1) + j;
        const b = a + lateral + 1;
        indices.push(a, a + 1, b, a + 1, b + 1, b);
      }
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute(verts, 3));
    geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
    geo.setIndex(indices);
    geo.computeVertexNormals();
    const mat = new THREE.MeshLambertMaterial({
      vertexColors: true,
    });
    const surface = new THREE.Mesh(geo, mat);
    surface.name = 'track-surface';
    surface.receiveShadow = false;
    this.meshGroup.add(surface);

    // Low rim walls (visual) + a dark outer skirt that gives the ribbon thickness.
    const rimGeoPos = [];
    const rimGeoCol = [];
    const skirtPos = [];
    const skirtCol = [];
    for (let ri = 0; ri < rings.length; ri++) {
      const smp = rings[ri];
      for (const sign of [-1, 1]) {
        const u = sign * this.halfWidth;
        const H = this.surfaceHeight(smp.s, u);
        const bx = smp.p.x + smp.r.x * u + smp.u.x * H;
        const by = smp.p.y + smp.r.y * u + smp.u.y * H;
        const bz = smp.p.z + smp.r.z * u + smp.u.z * H;
        rimGeoPos.push(bx, by, bz);
        rimGeoPos.push(bx + smp.u.x * 0.55, by + smp.u.y * 0.55, bz + smp.u.z * 0.55);
        const rimCol = new THREE.Color(PALETTE.rail);
        rimGeoCol.push(rimCol.r, rimCol.g, rimCol.b, rimCol.r, rimCol.g, rimCol.b);

        skirtPos.push(bx, by, bz);
        skirtPos.push(bx + smp.u.x * -5.5 + smp.r.x * sign * 0.9, by + smp.u.y * -5.5 + smp.r.y * sign * 0.9, bz + smp.u.z * -5.5 + smp.r.z * sign * 0.9);
        const sk = new THREE.Color(PALETTE.skirt);
        skirtCol.push(sk.r, sk.g, sk.b, sk.r * 0.7, sk.g * 0.7, sk.b * 0.7);
      }
    }
    const rimIndex = [];
    for (let ri = 0; ri < rings.length - 1; ri++) {
      for (let w = 0; w < 2; w++) {
        const a = (ri * 4) + w * 2;
        const b = a + 4;
        rimIndex.push(a, b, a + 1, b, b + 1, a + 1);
      }
    }
    const rimGeo = new THREE.BufferGeometry();
    rimGeo.setAttribute('position', new THREE.Float32BufferAttribute(rimGeoPos, 3));
    rimGeo.setAttribute('color', new THREE.Float32BufferAttribute(rimGeoCol, 3));
    rimGeo.setIndex(rimIndex);
    rimGeo.computeVertexNormals();
    const rim = new THREE.Mesh(rimGeo, new THREE.MeshLambertMaterial({
      vertexColors: true, side: THREE.DoubleSide,
    }));
    rim.name = 'track-rim';
    this.meshGroup.add(rim);

    // Skirt indices are simpler to rebuild as its own strip.
    const skirtGeo = new THREE.BufferGeometry();
    skirtGeo.setAttribute('position', new THREE.Float32BufferAttribute(skirtPos, 3));
    skirtGeo.setAttribute('color', new THREE.Float32BufferAttribute(skirtCol, 3));
    const skirtIndex = [];
    for (let ri = 0; ri < rings.length - 1; ri++) {
      for (let w = 0; w < 2; w++) {
        const a = ri * 4 + w * 2;
        const b = a + 4;
        skirtIndex.push(a, b, a + 1, b, b + 1, a + 1);
      }
    }
    skirtGeo.setIndex(skirtIndex);
    skirtGeo.computeVertexNormals();
    const skirt = new THREE.Mesh(skirtGeo, new THREE.MeshLambertMaterial({
      vertexColors: true, side: THREE.DoubleSide,
    }));
    skirt.name = 'track-skirt';
    this.meshGroup.add(skirt);
  }

  _buildBoosts() {
    const positions = [];
    const uvs = [];
    const indices = [];
    let base = 0;
    for (const pad of this.boostDefs) {
      const seg = 10;
      const lat = 3;
      for (let k = 0; k <= seg; k++) {
        const s = pad.s - pad.len * 0.5 + pad.len * (k / seg);
        for (let j = 0; j <= lat; j++) {
          const u = pad.u - pad.halfW + 2 * pad.halfW * (j / lat);
          const p = this.pointAt(s, u, 0.035).pos;
          positions.push(p.x, p.y, p.z);
          uvs.push(j / lat, (k / seg) * 3);
        }
      }
      for (let k = 0; k < seg; k++) {
        for (let j = 0; j < lat; j++) {
          const a = base + k * (lat + 1) + j;
          const b = a + lat + 1;
          indices.push(a, a + 1, b, a + 1, b + 1, b);
        }
      }
      base += (seg + 1) * (lat + 1);
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3));
    geo.setAttribute('uv', new THREE.Float32BufferAttribute(uvs, 2));
    geo.setIndex(indices);
    geo.computeVertexNormals();
    this.boostMaterial = new THREE.MeshBasicMaterial({
      map: makeChevronTexture(),
      transparent: true,
      opacity: 0.94,
      depthWrite: false,
      side: THREE.DoubleSide,
    });
    const mesh = new THREE.Mesh(geo, this.boostMaterial);
    mesh.name = 'boost-pads';
    mesh.renderOrder = 2;
    this.meshGroup.add(mesh);
  }
}

function makeChevronTexture() {
  const c = document.createElement('canvas');
  c.width = 64; c.height = 128;
  const ctx = c.getContext('2d');
  ctx.clearRect(0, 0, 64, 128);
  // Dark decal base keeps the gold chevrons readable on the cream track.
  ctx.fillStyle = 'rgba(34, 25, 44, 0.72)';
  ctx.fillRect(0, 0, 64, 128);
  ctx.strokeStyle = 'rgba(255, 210, 120, 0.85)';
  ctx.lineWidth = 3;
  ctx.strokeRect(2, 2, 60, 124);
  ctx.strokeStyle = '#ffcf5c';
  ctx.lineWidth = 11;
  ctx.lineJoin = 'round';
  for (const y of [24, 70]) {
    ctx.beginPath();
    ctx.moveTo(12, y + 20);
    ctx.lineTo(32, y);
    ctx.lineTo(52, y + 20);
    ctx.stroke();
  }
  ctx.fillStyle = 'rgba(255, 240, 200, 0.9)';
  ctx.font = 'bold 16px system-ui, sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText('BOOST', 32, 118);
  const tex = new THREE.CanvasTexture(c);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.RepeatWrapping;
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}
