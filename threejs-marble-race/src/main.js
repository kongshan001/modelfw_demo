// Rolling Rush — boot, input, camera, fixed-step loop and test hooks.
import * as THREE from 'three';
import { Track } from './track.js';
import { Race, BALL_RADIUS } from './race.js';
import { buildWorld, createMarble } from './world.js';
import { Particles } from './particles.js';
import { UI } from './ui.js';

const canvas = document.getElementById('scene');
const renderer = new THREE.WebGLRenderer({
  canvas,
  antialias: false,
  powerPreference: 'high-performance',
});
renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.5));
renderer.setSize(window.innerWidth, window.innerHeight, false);
renderer.outputColorSpace = THREE.SRGBColorSpace;
renderer.toneMapping = THREE.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.12;

const scene = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(62, window.innerWidth / window.innerHeight, 0.1, 3200);
camera.position.set(0, 60, 70);
camera.lookAt(0, 44, 0);

const track = new Track();
scene.add(track.meshGroup);
const world = buildWorld(scene, track);
const race = new Race(track);
const particles = new Particles(scene, 900);
const ui = new UI(track, race);

const views = [];
for (const racer of race.racers) {
  const view = createMarble(racer.color, racer.isPlayer);
  scene.add(view.group);
  scene.add(view.shadow);
  views.push({ racer, ...view });
}

// Original seed comes from the URL (repeatable captures) or the clock.
const params = new URLSearchParams(location.search);
let seed = (parseInt(params.get('seed'), 10) || ((Date.now() ^ 0x9e3779b9) >>> 0)) >>> 0;

const playerInput = {
  steer: 0,
  jumpPressed: false,
  dive: false,
  dashL: false,
  dashR: false,
};

const keys = new Set();
const touch = { left: false, right: false, dive: false };
let cameraMode = 'chase';
let menuTime = 0;
let finishShown = false;
let shake = 0;
let fps = 0;
let fpsFrames = 0;
let fpsElapsed = 0;
let cameraSnap = true;
const lookSmooth = new THREE.Vector3();
const desiredCam = new THREE.Vector3();
const desiredLook = new THREE.Vector3();
const tmpV = new THREE.Vector3();
const tmpV2 = new THREE.Vector3();
const SIM = 1 / 120;
let simAcc = 0;

function updateInput() {
  let steer = 0;
  if (keys.has('KeyA') || keys.has('ArrowLeft')) steer -= 1;
  if (keys.has('KeyD') || keys.has('ArrowRight')) steer += 1;
  if (touch.left) steer -= 1;
  if (touch.right) steer += 1;
  playerInput.steer = steer;
  playerInput.dive = keys.has('KeyS') || keys.has('ArrowDown') || touch.dive;
}

function startRace() {
  seed = (seed + 1) >>> 0;
  race.reset(seed);
  race.startCountdown();
  race.autopilot = false;
  ui.reset();
  ui.hideStart();
  ui.hideFinish();
  ui.hud.classList.remove('hidden');
  finishShown = false;
  simAcc = 0;
  cameraMode = 'chase';
  cameraSnap = true;
  for (const v of views) {
    v.group.position.copy(v.racer.pos);
    v.ball.quaternion.identity();
  }
}

function restartRace() {
  startRace();
}

function returnToMenu() {
  race.phase = 'idle';
  race.reset((seed + 1) >>> 0);
  finishShown = false;
  ui.reset();
  ui.hideFinish();
  ui.showStart();
  ui.hud.classList.add('hidden');
  cameraSnap = true;
  menuTime = 0;
  for (const v of views) {
    v.group.position.copy(v.racer.pos);
    v.ball.quaternion.identity();
  }
}

function toggleCamera() {
  cameraMode = cameraMode === 'chase' ? 'aerial' : 'chase';
  ui.toast(cameraMode === 'chase' ? '视角：追尾' : '视角：高空跟随', 1.2);
}

window.addEventListener('keydown', (e) => {
  const block = ['Space', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'KeyW', 'KeyA', 'KeyS', 'KeyD'];
  if (block.includes(e.code)) e.preventDefault();
  if (e.repeat) return;
  keys.add(e.code);
  if (e.code === 'Enter') {
    if (race.phase === 'idle') startRace();
    else if (race.phase === 'finished') restartRace();
  }
  if (e.code === 'KeyR') {
    if (race.phase === 'racing') {
      race.player.resetToCheckpoint(track, true);
      ui.toast('回到检查点', 1.3);
      burst(race.player.pos, 18, { color: new THREE.Color(0xffd7a0), speed: 3, up: 1.5 });
    } else if (race.phase === 'finished') restartRace();
  }
  if (e.code === 'KeyC') toggleCamera();
  if (race.phase === 'racing') {
    if (e.code === 'Space' || e.code === 'KeyW' || e.code === 'ArrowUp') playerInput.jumpPressed = true;
    if (e.code === 'KeyQ') playerInput.dashL = true;
    if (e.code === 'KeyE') playerInput.dashR = true;
  }
});
window.addEventListener('keyup', (e) => keys.delete(e.code));
window.addEventListener('blur', () => keys.clear());

document.getElementById('btn-start').addEventListener('click', startRace);
document.getElementById('btn-again').addEventListener('click', restartRace);
document.getElementById('btn-menu').addEventListener('click', returnToMenu);

// Touch controls (optional; shown for coarse pointers).
const coarse = window.matchMedia('(pointer: coarse)').matches || 'ontouchstart' in window;
if (coarse) {
  const touchPanel = document.getElementById('touch');
  touchPanel.classList.remove('hidden');
  for (const btn of touchPanel.querySelectorAll('button')) {
    const kind = btn.dataset.touch;
    const down = (ev) => {
      ev.preventDefault();
      if (kind === 'left') touch.left = true;
      if (kind === 'right') touch.right = true;
      if (kind === 'dive') touch.dive = true;
      if (kind === 'jump' && race.phase === 'racing') playerInput.jumpPressed = true;
    };
    const up = (ev) => {
      ev.preventDefault();
      if (kind === 'left') touch.left = false;
      if (kind === 'right') touch.right = false;
      if (kind === 'dive') touch.dive = false;
    };
    btn.addEventListener('pointerdown', down);
    btn.addEventListener('pointerup', up);
    btn.addEventListener('pointercancel', up);
    btn.addEventListener('pointerleave', up);
  }
}

function burst(pos, n, opts) {
  particles.burst(pos, n, opts);
}

function handleEvents() {
  for (const ev of race.events) {
    const p = ev.racer && ev.racer.pos;
    if (ev.type === 'boost') {
      if (p) burst(p, 16, { color: new THREE.Color(0xffcf5c), speed: 3.5, up: 1.2, size: 0.18, life: 0.5 });
      if (ev.racer.isPlayer) {
        ui.flashBoost();
        ui.toast('加速带!', 0.9);
      }
    } else if (ev.type === 'jump') {
      if (p) burst(p, 10, { color: new THREE.Color(0xd9b98a), speed: 1.6, up: 0.6, size: 0.2, life: 0.45, gravity: 3 });
    } else if (ev.type === 'diveLand') {
      if (p) burst(p, 12, { color: new THREE.Color(0xd9b98a), speed: 2.4, up: 1.0, size: 0.22, life: 0.5, gravity: 4 });
      if (ev.racer.isPlayer) shake = Math.max(shake, 0.12);
    } else if (ev.type === 'wall') {
      if (p) burst(p, 12, { color: new THREE.Color(0xffa269), speed: 4.5, up: 2, size: 0.14, life: 0.4, gravity: 10 });
      if (ev.racer.isPlayer) shake = Math.max(shake, 0.22);
    } else if (ev.type === 'rock') {
      if (p) burst(p, 26, { color: new THREE.Color(0xff8a5c), speed: 6, up: 3, size: 0.2, life: 0.65, gravity: 12 });
      if (ev.racer.isPlayer) {
        shake = Math.max(shake, 0.45);
        ui.toast('撞上滚石!', 1.1);
      }
    } else if (ev.type === 'bump') {
      const at = new THREE.Vector3(ev.x, ev.y, ev.z);
      burst(at, 10, { color: new THREE.Color(0xffe2a8), speed: 3, up: 1.5, size: 0.13, life: 0.4 });
      if (ev.racer.isPlayer) shake = Math.max(shake, 0.16);
    } else if (ev.type === 'dash') {
      if (p) {
        const f = track.sampleAtS(ev.racer.s);
        tmpV.copy(f.r).multiplyScalar(ev.dir * 3);
        for (let i = 0; i < 10; i++) {
          particles.spawn(
            p.x, p.y, p.z,
            tmpV.x + (Math.random() - 0.5) * 2, 0.5 + Math.random(), tmpV.z + (Math.random() - 0.5) * 2,
            new THREE.Color(ev.racer.color), 0.14, 0.35, 2, 1.2,
          );
        }
      }
    } else if (ev.type === 'oob') {
      if (p) burst(p, 30, { color: new THREE.Color(0xe0614c), speed: 5, up: 4, size: 0.24, life: 0.8, gravity: 8 });
      if (ev.racer.isPlayer) {
        shake = Math.max(shake, 0.4);
        ui.toast('出界 · 已回到检查点', 1.8);
      }
    } else if (ev.type === 'burstStart') {
      if (ev.racer && !ev.racer.isPlayer) ui.toast(`${ev.racer.name} 加速了!`, 1.1);
    } else if (ev.type === 'finish') {
      if (ev.racer.isPlayer) {
        const p2 = ev.racer.pos;
        for (let i = 0; i < 5; i++) {
          burst(p2, 24, {
            color: new THREE.Color([0xffcf5c, 0xe0614c, 0x54d6c3, 0xfff0d4][i % 4]),
            speed: 6, up: 5, size: 0.24, life: 1.3, gravity: 4,
          });
        }
      }
    }
  }
  race.events.length = 0;
}

function showFinishOnce() {
  if (finishShown || !race.results) return;
  finishShown = true;
  ui.showFinish(race.results);
}

function syncViews(dt) {
  const time = performance.now() * 0.001;
  for (const v of views) {
    const r = v.racer;
    v.group.position.copy(r.pos);
    const q = r.surf;
    const speed = r.vel.length();
    if (speed > 0.1) {
      tmpV.set(q.nx, q.ny, q.nz);
      tmpV2.set(r.vel.x, r.vel.y, r.vel.z);
      tmpV.cross(tmpV2);
      if (tmpV.lengthSq() > 1e-6) {
        tmpV.normalize();
        v.ball.rotateOnWorldAxis(tmpV, (speed * dt) / BALL_RADIUS);
      }
    }
    if (v.marker) v.marker.position.y = 1.72 + Math.sin(time * 3.2) * 0.09;
    // Blob shadow hugs the analytic surface.
    v.shadow.position.set(q.px, q.py, q.pz).addScaledVector(tmpV.set(q.nx, q.ny, q.nz), 0.03);
    v.shadow.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, 1), tmpV);
    const air = Math.max(0, (q.dist || 0) - BALL_RADIUS);
    const s = 1 + Math.min(2.2, air * 0.25);
    v.shadow.scale.set(s, s, 1);
    v.shadow.material.opacity = 0.5 / (1 + air * 0.8);
    // Dust under fast rolling marbles.
    if (r.grounded && speed > 7 && !r.finished) {
      r.dustTimer += dt * (speed > 20 ? 34 : 14);
      while (r.dustTimer > 1) {
        r.dustTimer -= 1;
        const spread = 0.35;
        particles.spawn(
          r.pos.x + (Math.random() - 0.5) * spread,
          r.pos.y - 0.35 + Math.random() * 0.1,
          r.pos.z + (Math.random() - 0.5) * spread,
          -r.vel.x * 0.06 + (Math.random() - 0.5) * 0.8,
          0.5 + Math.random() * 0.8,
          -r.vel.z * 0.06 + (Math.random() - 0.5) * 0.8,
          new THREE.Color(0xd8b78a), 0.1 + Math.random() * 0.08, 0.4 + Math.random() * 0.3, 1.4, 1.2,
        );
      }
    }
    if ((r.boostTimer > 0 || r.burstTimer > 0) && !r.finished) {
      r.trailTimer += dt * 40;
      while (r.trailTimer > 1) {
        r.trailTimer -= 1;
        const c = new THREE.Color(r.color).lerp(new THREE.Color(0xfff0c0), 0.4);
        particles.spawn(
          r.pos.x + (Math.random() - 0.5) * 0.3,
          r.pos.y + (Math.random() - 0.5) * 0.2,
          r.pos.z + (Math.random() - 0.5) * 0.3,
          -r.vel.x * 0.15, 0.4, -r.vel.z * 0.15,
          c, 0.13, 0.35, 0.5, 1.6,
        );
      }
    }
  }
}

function updateCamera(dt) {
  const p = race.player;
  const f = track.sampleAtS(Math.min(track.finishS, p.s + 2));
  const speed = p.vel.length();
  let fov = 62;

  if (race.phase === 'idle') {
    menuTime += dt;
    const anchor = track.pointAt(track.startS + 22, 0, 0.8).pos;
    const intro = track.sampleAtS(track.startS + 10);
    desiredCam.copy(anchor)
      .addScaledVector(intro.t, -30)
      .addScaledVector(intro.u, 13 + Math.sin(menuTime * 0.7) * 0.8)
      .addScaledVector(intro.r, Math.sin(menuTime * 0.16) * 4);
    desiredLook.copy(anchor);
    fov = 57;
  } else if (race.phase === 'finished') {
    menuTime += dt;
    const a = menuTime * 0.5;
    desiredCam.set(p.pos.x + Math.cos(a) * 10, p.pos.y + 5.2, p.pos.z + Math.sin(a) * 10);
    desiredLook.copy(p.pos).add(new THREE.Vector3(0, 0.6, 0));
    fov = 56;
  } else if (cameraMode === 'aerial') {
    desiredCam.copy(p.pos).addScaledVector(f.t, -24).addScaledVector(f.u, 23);
    desiredLook.copy(p.pos).addScaledVector(f.t, 8);
    fov = 64;
  } else {
    const back = 11.8 + speed * 0.07;
    const up = 5.8 + speed * 0.04;
    desiredCam.copy(p.pos).addScaledVector(f.t, -back).addScaledVector(f.u, up);
    desiredLook.copy(p.pos).addScaledVector(f.t, 8 + speed * 0.22).addScaledVector(f.u, 0.7);
    fov = 62 + speed * 0.2 + (p.boostTimer > 0 ? 4 : 0);
    fov = Math.min(fov, 80);
  }

  if (cameraSnap) {
    camera.position.copy(desiredCam);
    lookSmooth.copy(desiredLook);
    cameraSnap = false;
  } else {
    const k = 1 - Math.exp(-(race.phase === 'idle' ? 2.5 : 6.5) * dt);
    camera.position.lerp(desiredCam, k);
    lookSmooth.lerp(desiredLook, 1 - Math.exp(-9 * dt));
  }
  if (shake > 0.001) {
    camera.position.x += (Math.random() - 0.5) * shake;
    camera.position.y += (Math.random() - 0.5) * shake * 0.8;
    camera.position.z += (Math.random() - 0.5) * shake;
    shake *= Math.exp(-7 * dt);
  }
  camera.lookAt(lookSmooth);
  const nextFov = camera.fov + (fov - camera.fov) * (1 - Math.exp(-4 * dt));
  if (Math.abs(nextFov - camera.fov) > 0.01) {
    camera.fov = nextFov;
    camera.updateProjectionMatrix();
  }
}

function simulate(seconds) {
  if (race.phase === 'idle') startRace();
  race.autopilot = true;
  const steps = Math.max(1, Math.round(seconds / SIM));
  for (let i = 0; i < steps; i++) {
    race.update(SIM, playerInput);
    race.events.length = 0;
    if (race.phase === 'finished') break;
  }
  syncViews(1 / 60);
  ui.update(1 / 60);
  if (race.phase === 'finished') showFinishOnce();
  updateCamera(1 / 60);
  return raceState();
}

function advanceTo(progress) {
  if (race.phase === 'idle') startRace();
  race.autopilot = true;
  let guard = 0;
  while (race.phase !== 'finished' && race.player.progress < progress && guard < 240) {
    simulate(1);
    guard += 1;
  }
  return raceState();
}

function raceState() {
  const standing = race.standings();
  const place = standing.findIndex((r) => r.isPlayer) + 1;
  return {
    phase: race.phase,
    time: race.time,
    countdown: race.countdown,
    seed: race.seed,
    autopilot: race.autopilot,
    cameraMode,
    windTimer: race.windTimer,
    player: {
      s: race.player.s,
      progress: race.player.progress,
      speed: race.player.vel.length(),
      kmh: race.player.vel.length() * 3.6,
      place,
      u: race.player.surf.uRaw || 0,
      cp: race.player.cpIndex + 1,
      finished: race.player.finished,
      finishTime: race.player.finishTime,
      checkpointS: race.player.respawnS,
      grounded: race.player.grounded,
      vy: race.player.vel.y,
      inputSteer: race.player.input.steer,
    },
    standings: standing,
    results: race.results,
    fps,
    renderer: {
      calls: renderer.info.render.calls,
      triangles: renderer.info.render.triangles,
      points: renderer.info.render.points,
    },
    trackLength: track.length,
    finishS: track.finishS,
  };
}

// Test hooks used by tools/verify.cjs. They drive the same simulation as play.
window.__game = {
  version: '1.0.0',
  trackLength: track.length,
  finishS: track.finishS,
  start: startRace,
  restart: restartRace,
  menu: returnToMenu,
  toggleCamera,
  setAutopilot: (v) => { race.autopilot = !!v; },
  simulate,
  advanceTo,
  state: raceState,
  rendererInfo: () => ({
    calls: renderer.info.render.calls,
    triangles: renderer.info.render.triangles,
    points: renderer.info.render.points,
    geometries: renderer.info.memory.geometries,
    textures: renderer.info.memory.textures,
    pixelRatio: renderer.getPixelRatio(),
    drawingBuffer: [renderer.domElement.width, renderer.domElement.height],
  }),
  resetPlayer: () => {
    race.player.resetToCheckpoint(track, true);
    return raceState();
  },
};
Object.assign(window, { renderer, scene, camera, track, race });

// Initialize marble views + menu camera.
for (const v of views) {
  v.group.position.copy(v.racer.pos);
  v.shadow.position.copy(v.racer.pos);
}
ui.showStart();

const clock = { last: performance.now() };
renderer.setAnimationLoop(() => {
  const now = performance.now();
  const rawDt = (now - clock.last) / 1000;
  clock.last = now;
  let dt = (!isFinite(rawDt) || rawDt < 0) ? 0 : rawDt;
  dt = Math.min(dt, 0.1);

  fpsFrames += 1;
  fpsElapsed += dt;
  if (fpsElapsed >= 0.5) {
    fps = fpsFrames / fpsElapsed;
    fpsFrames = 0;
    fpsElapsed = 0;
  }

  updateInput();

  if (race.phase === 'countdown') {
    // The countdown runs on wall time so a slow first frame never stretches it.
    race.update(Math.min(rawDt, 0.25), playerInput);
    handleEvents();
  } else if (race.phase === 'racing' || race.phase === 'finished') {
    if (race.phase !== 'finished') {
      simAcc += dt;
      let steps = 0;
      while (simAcc >= SIM && steps < 12) {
        race.update(SIM, playerInput);
        simAcc -= SIM;
        steps += 1;
      }
      if (steps === 12) simAcc = 0;
      handleEvents();
    }
  }

  syncViews(dt);
  world.update(dt, now * 0.001, race);
  particles.update(dt);
  ui.update(dt);
  updateCamera(dt);
  if (race.phase === 'finished') showFinishOnce();

  renderer.render(scene, camera);
});

window.addEventListener('resize', () => {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(window.innerWidth, window.innerHeight, false);
});
