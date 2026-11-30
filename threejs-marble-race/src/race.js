// Rolling Rush — marble physics, AI racers, checkpoints and race state.
// Custom sphere-vs-parametric-track collision (no external physics engine).
import * as THREE from 'three';
import { mulberry32 } from './track.js';

export const BALL_RADIUS = 0.62;
const GRAVITY = 26;
const STEER_ACCEL = 9.5;
const AIR_STEER = 0.38;
const BASE_TUCK = 0.25;      // shared downhill tuck, keeps the race about lines, not mashing
const ROLL_RESIST = 0.26;
const AIR_DRAG = 0.0015;
const JUMP_SPEED = 11.5;
const DIVE_ACCEL = 22;
const DIVE_THRUST = 3.2;
const MAX_LATERAL = 8.0;
const BOOST_PUSH = 7.5;
const BOOST_SUSTAIN = 4.0;

function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }

const AI_DEFS = [
  { id: 'ai-amber', name: '琥珀', color: 0xff9a5c, lane: -2.6, skill: 1.02, phase: 1.2 },
  { id: 'ai-celadon', name: '青瓷', color: 0x54d6c3, lane: 0.4, skill: 0.99, phase: 3.7 },
  { id: 'ai-indigo', name: '夜蓝', color: 0x8a7dff, lane: 2.9, skill: 0.96, phase: 5.4 },
];

export class Racer {
  constructor(opts) {
    this.id = opts.id;
    this.name = opts.name;
    this.color = opts.color;
    this.isPlayer = !!opts.isPlayer;
    this.lane = opts.lane;
    this.skill = opts.skill || 1;
    this.phase = opts.phase || 0;
    this.pos = new THREE.Vector3();
    this.vel = new THREE.Vector3();
    this.surf = {};
    this.hint = -1;
    this.s = 0;
    this.progress = 0;
    this.grounded = false;
    this.finished = false;
    this.finishTime = 0;
    this.cpIndex = -1;
    this.splits = [];
    this.respawnS = 0;
    this.boostTimer = 0;
    this.padCooldown = 0;
    this.dashCooldown = 0;
    this.jumpCooldown = 0;
    this.stun = 0;
    this.burstTimer = 0;
    this.aiThrottle = 0;
    this.diving = false;
    this.input = { steer: 0, jumpPressed: false, dive: false, dashL: false, dashR: false };
    this.wallScrape = 0;
    this.bumpCooldown = 0;
    this.trailTimer = 0;
    this.dustTimer = 0;
  }

  placeAt(track, s, lane) {
    const frame = track.sampleAtS(s);
    const H = track.surfaceHeight(s, lane);
    this.pos.copy(frame.p)
      .addScaledVector(frame.r, lane)
      .addScaledVector(frame.u, H + BALL_RADIUS + 0.04);
    this.vel.set(0, 0, 0);
    this.hint = -1;
    this.s = s;
    this.respawnS = s;
    this.progress = clamp(s / track.finishS, 0, 1.2);
    this.grounded = true;
    this.finished = false;
    this.finishTime = 0;
    this.cpIndex = -1;
    this.splits = [];
    this.boostTimer = 0;
    this.padCooldown = 0;
    this.dashCooldown = 0;
    this.jumpCooldown = 0;
    this.stun = 0;
    this.burstTimer = 0;
    this.diving = false;
    this.input.steer = 0;
    this.input.jumpPressed = false;
    this.input.dashL = false;
    this.input.dashR = false;
    track.querySurface(this.pos, -1, this.surf);
  }

  resetToCheckpoint(track, penalty = true) {
    const s = Math.max(track.startS, this.respawnS || track.startS);
    this.placeAt(track, s, 0);
    const frame = track.sampleAtS(s);
    this.vel.copy(frame.t).multiplyScalar(penalty ? 3.5 : 0);
    this.stun = penalty ? 0.35 : 0;
  }

  step(dt, ctx) {
    if (this.finished) return;
    const track = ctx.track;
    const incoming = this.input;

    // --- pre-integration state (uses last frame's ground contact) ---
    const right = track.querySurface(this.pos, this.hint, this.surf);
    const grounded = this.grounded;
    this.boostTimer = Math.max(0, this.boostTimer - dt);
    this.padCooldown = Math.max(0, this.padCooldown - dt);
    this.dashCooldown = Math.max(0, this.dashCooldown - dt);
    this.jumpCooldown = Math.max(0, this.jumpCooldown - dt);
    this.stun = Math.max(0, this.stun - dt);
    this.burstTimer = Math.max(0, this.burstTimer - dt);
    this.wallScrape = Math.max(0, this.wallScrape - dt);
    this.bumpCooldown = Math.max(0, this.bumpCooldown - dt);

    // Steering (air control is weaker). Stun reduces authority.
    const authority = (grounded ? 1 : AIR_STEER) * (this.stun > 0 ? 0.25 : 1);
    const lateral = this.vel.x * right.rx + this.vel.y * right.ry + this.vel.z * right.rz;
    let steer = clamp(incoming.steer, -1, 1);
    const lateralCap = MAX_LATERAL;
    if ((steer > 0 && lateral > lateralCap) || (steer < 0 && lateral < -lateralCap)) steer = 0;
    const steerImpulse = steer * STEER_ACCEL * authority * dt;
    this.vel.x += right.rx * steerImpulse;
    this.vel.y += right.ry * steerImpulse;
    this.vel.z += right.rz * steerImpulse;

    // Dash: burst sideways, small forward carry, cooldown 3.4 s.
    if ((incoming.dashL || incoming.dashR) && this.dashCooldown <= 0) {
      const dir = incoming.dashL ? -1 : 1;
      this.vel.x += right.rx * dir * 5.2 + right.tx * 1.2;
      this.vel.y += right.ry * dir * 5.2 + right.ty * 1.2;
      this.vel.z += right.rz * dir * 5.2 + right.tz * 1.2;
      this.dashCooldown = 3.4;
      this.stun = 0; // dash breaks a slow-down
      ctx.emit('dash', this, { dir });
    }
    incoming.dashL = false;
    incoming.dashR = false;

    // Jump along the surface normal.
    if (incoming.jumpPressed && grounded && this.jumpCooldown <= 0) {
      this.vel.x += right.nx * JUMP_SPEED;
      this.vel.y += right.ny * JUMP_SPEED;
      this.vel.z += right.nz * JUMP_SPEED;
      this.vel.x += right.tx * 0.6;
      this.vel.y += right.ty * 0.6;
      this.vel.z += right.tz * 0.6;
      this.jumpCooldown = 0.6;
      this.grounded = false;
      this.diving = false;
      ctx.emit('jump', this);
    }
    incoming.jumpPressed = false;

    // Dive: press down in the air to convert altitude into a little speed.
    if (!grounded && incoming.dive) {
      this.vel.y -= DIVE_ACCEL * dt;
      this.vel.x += right.tx * DIVE_THRUST * dt;
      this.vel.y += right.ty * DIVE_THRUST * dt;
      this.vel.z += right.tz * DIVE_THRUST * dt;
      this.diving = true;
    }

    // Shared tuck + AI throttle.
    const tuck = (BASE_TUCK + this.aiThrottle) * (this.finished ? 0 : 1);
    this.vel.x += right.tx * tuck * dt;
    this.vel.y += right.ty * tuck * dt;
    this.vel.z += right.tz * tuck * dt;
    if (this.boostTimer > 0) {
      this.vel.x += right.tx * BOOST_SUSTAIN * dt;
      this.vel.y += right.ty * BOOST_SUSTAIN * dt;
      this.vel.z += right.tz * BOOST_SUSTAIN * dt;
    }
    if (this.burstTimer > 0) {
      this.vel.x += right.tx * 3.4 * dt;
      this.vel.y += right.ty * 3.4 * dt;
      this.vel.z += right.tz * 3.4 * dt;
    }

    // Gravity + aero drag.
    this.vel.y -= GRAVITY * dt;
    const speed = this.vel.length();
    if (speed > 0.001) {
      const drag = AIR_DRAG * speed * speed * dt;
      this.vel.multiplyScalar(Math.max(0, speed - drag) / speed);
    }

    // Wind event (lateral force, affects everyone).
    if (ctx.wind && ctx.wind.timer > 0) {
      this.vel.x += right.rx * ctx.wind.dir * ctx.wind.strength * dt;
      this.vel.y += right.ry * ctx.wind.dir * ctx.wind.strength * dt;
      this.vel.z += right.rz * ctx.wind.dir * ctx.wind.strength * dt;
    }

    // Integrate.
    this.pos.addScaledVector(this.vel, dt);

    this._collide(track, dt, ctx);
  }

  _collide(track, dt, ctx) {
    const q = track.querySurface(this.pos, this.hint, this.surf);
    this.hint = q.index;
    this.s = q.s;
    this.progress = q.progress;

    const hw = track.halfWidth;
    const wallLimit = hw - BALL_RADIUS * 0.45;

    // Wall / rail: solid below the rim, fly-over possible above it.
    if (Math.abs(q.uRaw) > wallLimit) {
      const overWall = q.hCenter > q.wallTop + 1.9;
      if (!overWall) {
        const sign = Math.sign(q.uRaw);
        const uC = sign * wallLimit;
        const Hc = track.surfaceHeight(q.s, uC);
        const bx = q.px - q.rx * q.u - q.ux * q.H; // centreline at s (approx)
        const by = q.py - q.ry * q.u - q.uy * q.H;
        const bz = q.pz - q.rz * q.u - q.uz * q.H;
        this.pos.set(
          bx + q.rx * uC + q.ux * (Hc + BALL_RADIUS),
          by + q.ry * uC + q.uy * (Hc + BALL_RADIUS),
          bz + q.rz * uC + q.uz * (Hc + BALL_RADIUS),
        );
        const lat = this.vel.x * q.rx + this.vel.y * q.ry + this.vel.z * q.rz;
        if (sign * lat > 0) {
          this.vel.x -= q.rx * lat * 1.45;
          this.vel.y -= q.ry * lat * 1.45;
          this.vel.z -= q.rz * lat * 1.45;
          this.vel.multiplyScalar(0.92);
          if (this.wallScrape <= 0) {
            this.wallScrape = 0.35;
            ctx.emit('wall', this);
          }
        } else {
          const lat2 = this.vel.x * q.rx + this.vel.y * q.ry + this.vel.z * q.rz;
          if (Math.abs(lat2) > 1) {
            this.vel.x -= q.rx * lat2 * 0.35;
            this.vel.y -= q.ry * lat2 * 0.35;
            this.vel.z -= q.rz * lat2 * 0.35;
          }
        }
        q.u = uC;
        q.dist = BALL_RADIUS;
      }
    }

    // Floor contact.
    const wasGrounded = this.grounded;
    this.grounded = false;
    if (q.dist < BALL_RADIUS) {
      const pen = BALL_RADIUS - q.dist;
      this.pos.x += q.nx * pen;
      this.pos.y += q.ny * pen;
      this.pos.z += q.nz * pen;
      const vn = this.vel.x * q.nx + this.vel.y * q.ny + this.vel.z * q.nz;
      if (vn < 0) {
        const bounce = 1 + 0.32;
        this.vel.x -= q.nx * vn * bounce;
        this.vel.y -= q.ny * vn * bounce;
        this.vel.z -= q.nz * vn * bounce;
      }
      // Tangential rolling resistance.
      const vn2 = this.vel.x * q.nx + this.vel.y * q.ny + this.vel.z * q.nz;
      let tx = this.vel.x - q.nx * vn2;
      let ty = this.vel.y - q.ny * vn2;
      let tz = this.vel.z - q.nz * vn2;
      const ts = Math.hypot(tx, ty, tz);
      const decel = (ROLL_RESIST + AIR_DRAG * ts * ts + (this.stun > 0 ? 5 : 0)) * dt;
      if (ts > 0.001) {
        const k = Math.max(0, ts - decel) / ts;
        tx *= k; ty *= k; tz *= k;
        this.vel.set(tx + q.nx * Math.max(0, vn2), ty + q.ny * Math.max(0, vn2), tz + q.nz * Math.max(0, vn2));
      }
      this.grounded = true;
      if (!wasGrounded && this.diving) {
        // dive landing pays a little speed back
        this.vel.x += q.tx * 2.2;
        this.vel.y += q.ty * 2.2;
        this.vel.z += q.tz * 2.2;
        this.diving = false;
        ctx.emit('diveLand', this);
      }
    } else if (q.dist < BALL_RADIUS + 0.09) {
      // Stay "grounded" for input on tiny ripple separations.
      this.grounded = true;
    } else {
      this.diving = false;
    }

    // Out of bounds: flew over the rim or fell off the ribbon.
    const beyond = Math.abs(q.uRaw) > track.halfWidth + 2.0;
    const fell = this.pos.y < track.samples[q.index].p.y - 22;
    if (beyond || fell) {
      ctx.emit('oob', this);
      this.resetToCheckpoint(track, true);
      this.hint = -1;
      return;
    }

  }
}

export class Race {
  constructor(track) {
    this.track = track;
    this.player = new Racer({
      id: 'player', name: '你', color: 0xffcf5c, lane: -1.2, isPlayer: true,
    });
    this.ais = AI_DEFS.map((d) => new Racer(d));
    this.racers = [this.player, ...this.ais];
    this.boulders = track.boulderDefs.map((b, i) => ({ ...b, id: i, u: b.uCenter }));
    this.events = [];
    this.phase = 'idle';
    this.time = 0;
    this.countdown = 0;
    this.windTimer = 0;
    this.windDir = 1;
    this.nextWindAt = 0;
    this.nextBurstAt = 0;
    this.burstAi = -1;
    this.results = null;
    this.seed = 1;
    this.autopilot = false;
    this.reset(1);
  }

  reset(seed) {
    this.seed = seed >>> 0;
    this.rng = mulberry32(this.seed);
    this.phase = 'idle';
    this.time = 0;
    this.countdown = 0;
    this.results = null;
    this.events.length = 0;
    this.windTimer = 0;
    const lanes = [-3.4, -1.15, 1.15, 3.4];
    // Shuffle which lane the player starts in, keep one per lane.
    const order = [this.player, ...this.ais];
    for (let i = 0; i < order.length; i++) {
      const r = order[i];
      r.placeAt(this.track, this.track.startS, lanes[i]);
      r.lane = lanes[i] * 0.9;
    }
    for (const b of this.boulders) {
      b.u = b.uCenter;
      b.world = this.track.pointAt(b.s, b.u, b.radius).pos;
    }
    this.nextWindAt = 13 + this.rng() * 5;
    this.nextBurstAt = 6 + this.rng() * 4;
    this.burstAi = -1;
  }

  startCountdown() {
    this.phase = 'countdown';
    this.countdown = 3.4;
    this.time = 0;
    this.results = null;
    for (const r of this.racers) r.input.steer = 0;
  }

  emit(type, racer, data = {}) {
    if (this.events.length < 80) this.events.push({ type, racer, ...data });
  }

  update(dt, playerInput) {
    // dt is a fixed sim step; main supplies 1/120.
    if (this.phase === 'countdown') {
      this.countdown -= dt;
      if (this.countdown <= 0) {
        this.phase = 'racing';
        this.countdown = 0;
      }
      return;
    }
    if (this.phase !== 'racing') return;

    this.time += dt;
    this._schedule(dt);

    // AI think + player input.
    for (const r of this.racers) {
      if (r.finished) {
        r.step(dt, { track: this.track, wind: this._wind(), emit: (t, s, d) => this.emit(t, s, d) });
        continue;
      }
      if (r.isPlayer && !this.autopilot) {
        // Same baseline tuck as rivals; the player's edge is line choice and boosts.
        r.aiThrottle = 0.03;
        r.input.steer = playerInput.steer;
        if (playerInput.jumpPressed) r.input.jumpPressed = true;
        r.input.dive = playerInput.dive;
        if (playerInput.dashL) r.input.dashL = true;
        if (playerInput.dashR) r.input.dashR = true;
      } else {
        this._think(r);
      }
      r.step(dt, { track: this.track, wind: this._wind(), emit: (t, s, d) => this.emit(t, s, d) });
    }
    playerInput.jumpPressed = false;
    playerInput.dashL = false;
    playerInput.dashR = false;

    this._boulderCollisions(dt);
    this._ballCollisions();
    this._padsAndCheckpoints();
    this._finishCheck();
  }

  _wind() {
    return { timer: this.windTimer, dir: this.windDir, strength: 5.6 };
  }

  _schedule(dt) {
    // Random wind gusts are the "unpredictable" event: they tug every marble.
    if (this.windTimer <= 0 && this.time >= this.nextWindAt) {
      this.windTimer = 3.2;
      this.windDir = this.rng() < 0.5 ? -1 : 1;
      this.nextWindAt = this.time + 15 + this.rng() * 8;
      this.emit('windStart', null, { dir: this.windDir });
    }
    this.windTimer = Math.max(0, this.windTimer - dt);

    // AI speed bursts: one rival surges for a moment, keeping the pack honest.
    if (this.time >= this.nextBurstAt) {
      this.burstAi = Math.floor(this.rng() * this.ais.length);
      const ai = this.ais[this.burstAi];
      ai.burstTimer = 1.5;
      this.nextBurstAt = this.time + 9 + this.rng() * 7;
      this.emit('burstStart', ai);
    }

    for (const b of this.boulders) {
      b.u = b.uCenter + Math.sin((this.time / b.period) * Math.PI * 2 + b.phase) * b.amp;
    }
  }

  _think(r) {
    const track = this.track;
    const q = track.querySurface(r.pos, r.hint, r.surf);
    const s = q.s;
    const speed = r.vel.length();
    const look = s + 16 + speed * 0.45;
    // Lane weaving: each rival has a stable personality plus a slow sway.
    let targetU = r.lane + Math.sin(look * 0.012 + r.phase) * 2.0;

    // Avoid boulders ahead, predicting where the rolling rock will be on arrival.
    for (const b of this.boulders) {
      const ds = b.s - s;
      if (ds > 2 && ds < 55) {
        const eta = ds / Math.max(9, speed);
        const predicted = b.uCenter + Math.sin(((this.time + eta) / b.period) * Math.PI * 2 + b.phase) * b.amp;
        if (Math.abs(predicted - targetU) < 2.3) {
          targetU = predicted >= 0 ? predicted - 3.9 : predicted + 3.9;
        }
      }
    }
    // Aim at a boost strip often enough to matter, but not perfectly.
    const padChance = r.skill > 1.0 ? 0.72 : 0.5;
    for (const pad of track.boostDefs) {
      const ds = pad.s - s;
      if (ds > 2 && ds < 38 && Math.abs(pad.u - targetU) < 3.8) {
        if ((r.phase * 37 + pad.s * 0.01) % 1 < padChance) targetU = pad.u;
        break;
      }
    }
    // Keep a little air between rivals so they don't lock together.
    for (const other of this.racers) {
      if (other === r || other.finished) continue;
      const ds = other.s - s;
      if (ds > -2 && ds < 7 && Math.abs(other.surf.uRaw - targetU) < 1.7) {
        targetU += targetU >= other.surf.uRaw ? 1.9 : -1.9;
      }
    }
    targetU = clamp(targetU, -track.halfWidth + 1.2, track.halfWidth - 1.2);
    const lateralVel = r.vel.x * q.rx + r.vel.y * q.ry + r.vel.z * q.rz;
    const steer = clamp((targetU - q.uRaw) * 0.5 - lateralVel * 0.09, -1, 1);

    // Rivals keep their wheels down and steer around rocks; jumping is a player option.
    const jump = false;
    if (jump) r.input.jumpPressed = true;

    // Occasional lateral dash to line up a pad when far off line.
    if (Math.abs(targetU - q.uRaw) > 2.6 && r.dashCooldown <= 0 && speed > 12) {
      const hash = Math.sin(r.phase * 91.7 + Math.floor(this.time * 2) * 13.1);
      if (hash > 0.55) r.input[targetU < q.uRaw ? 'dashL' : 'dashR'] = true;
    }

    const wave = Math.sin(this.time * 0.75 + r.phase) * 0.1;
    r.aiThrottle = 0.03 + wave + (r.skill - 1) * 0.12;
    r.input.steer = steer;
    if (jump) r.input.dive = false;
    else r.input.dive = false;
  }

  _boulderCollisions(dt) {
    for (const b of this.boulders) {
      const frame = this.track.pointAt(b.s, b.u, b.radius).pos;
      b.world = frame;
      for (const r of this.racers) {
        if (r.finished) continue;
        const dx = r.pos.x - frame.x;
        const dy = r.pos.y - frame.y;
        const dz = r.pos.z - frame.z;
        const d = Math.hypot(dx, dy, dz);
        const rr = b.radius + BALL_RADIUS;
        if (d < rr && d > 0.0001) {
          const nx = dx / d, ny = dy / d, nz = dz / d;
          const push = rr - d;
          r.pos.x += nx * push;
          r.pos.y += ny * push;
          r.pos.z += nz * push;
          const vn = r.vel.x * nx + r.vel.y * ny + r.vel.z * nz;
          if (vn < 0) {
            r.vel.x -= nx * vn * 1.4;
            r.vel.y -= ny * vn * 1.4;
            r.vel.z -= nz * vn * 1.4;
          }
          r.vel.multiplyScalar(0.88);
          r.stun = Math.max(r.stun, 0.22);
          this.emit('rock', r, { x: frame.x, y: frame.y, z: frame.z });
        }
      }
    }
  }

  _ballCollisions() {
    const rs = this.racers.filter((r) => !r.finished);
    for (let i = 0; i < rs.length; i++) {
      for (let j = i + 1; j < rs.length; j++) {
        const a = rs[i], b = rs[j];
        const dx = b.pos.x - a.pos.x, dy = b.pos.y - a.pos.y, dz = b.pos.z - a.pos.z;
        const d = Math.hypot(dx, dy, dz);
        const rr = BALL_RADIUS * 2;
        if (d < rr && d > 0.0001) {
          const nx = dx / d, ny = dy / d, nz = dz / d;
          const push = (rr - d) * 0.5;
          a.pos.x -= nx * push; a.pos.y -= ny * push; a.pos.z -= nz * push;
          b.pos.x += nx * push; b.pos.y += ny * push; b.pos.z += nz * push;
          const rel = (b.vel.x - a.vel.x) * nx + (b.vel.y - a.vel.y) * ny + (b.vel.z - a.vel.z) * nz;
          if (rel < 0 && (a.bumpCooldown <= 0 || b.bumpCooldown <= 0)) {
            const imp = -rel * 0.5;
            a.vel.x -= nx * imp; a.vel.y -= ny * imp; a.vel.z -= nz * imp;
            b.vel.x += nx * imp; b.vel.y += ny * imp; b.vel.z += nz * imp;
            a.bumpCooldown = 0.32;
            b.bumpCooldown = 0.32;
            this.emit('bump', b, { x: (a.pos.x + b.pos.x) / 2, y: (a.pos.y + b.pos.y) / 2, z: (a.pos.z + b.pos.z) / 2 });
          }
        }
      }
    }
  }

  _padsAndCheckpoints() {
    const track = this.track;
    for (const r of this.racers) {
      if (r.finished) continue;
      if (r.grounded && r.padCooldown <= 0) {
        for (const pad of track.boostDefs) {
          if (Math.abs(r.s - pad.s) < pad.len * 0.5 && Math.abs(r.surf.uRaw - pad.u) < pad.halfW + 0.25) {
            const f = track.sampleAtS(r.s);
            r.vel.addScaledVector(f.t, BOOST_PUSH);
            r.boostTimer = 1.25;
            r.padCooldown = 1.6;
            this.emit('boost', r, { x: r.pos.x, y: r.pos.y, z: r.pos.z });
            break;
          }
        }
      }
      const nextCp = r.cpIndex + 1;
      if (nextCp < track.checkpoints.length && r.s >= track.checkpoints[nextCp]) {
        r.cpIndex = nextCp;
        r.respawnS = track.checkpoints[nextCp];
        r.splits.push({ cp: nextCp + 1, time: this.time });
        if (r.isPlayer) this.emit('checkpoint', r, { cp: nextCp + 1, time: this.time });
      }
    }
  }

  _finishCheck() {
    for (const r of this.racers) {
      if (r.finished) continue;
      if (r.s >= this.track.finishS) {
        r.finished = true;
        r.finishTime = this.time;
        this.emit('finish', r);
      }
    }
    if (this.player.finished && this.phase === 'racing') {
      this.phase = 'finished';
      this.results = this._makeResults();
      this.emit('raceOver');
    }
  }

  _makeResults() {
    const rows = this.racers.map((r) => ({
      id: r.id,
      name: r.name,
      color: r.color,
      isPlayer: r.isPlayer,
      finished: r.finished,
      time: r.finished ? r.finishTime : null,
      progress: r.progress,
    }));
    rows.sort((a, b) => {
      if (a.finished && b.finished) return a.time - b.time;
      if (a.finished) return -1;
      if (b.finished) return 1;
      return b.progress - a.progress;
    });
    rows.forEach((row, i) => { row.place = i + 1; });
    const me = rows.find((r) => r.isPlayer);
    return {
      place: me ? me.place : 0,
      total: this.player.finishTime,
      splits: this.player.splits.slice(),
      rows,
    };
  }

  standings() {
    return this.racers.map((r) => ({
      id: r.id,
      name: r.name,
      color: r.color,
      isPlayer: r.isPlayer,
      finished: r.finished,
      time: r.finished ? r.finishTime : null,
      progress: r.progress,
      s: r.s,
      speed: r.vel.length(),
      u: r.surf.uRaw || 0,
      grounded: r.grounded,
    })).sort((a, b) => {
      if (a.finished && b.finished) return a.time - b.time;
      if (a.finished) return -1;
      if (b.finished) return 1;
      return b.progress - a.progress;
    });
  }
}
