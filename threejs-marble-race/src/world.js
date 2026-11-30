// Rolling Rush — original low-poly world, gates, hazards and marble meshes.
// All geometry and textures are generated at runtime from code; no external assets.
import * as THREE from 'three';
import { mulberry32 } from './track.js';

const COL = {
  skyTop: 0x2c2a5e,
  skyMid: 0xb85f72,
  skyHorizon: 0xffb377,
  fog: 0xd98d76,
  cliffLow: 0x5b4352,
  cliffMid: 0x8b5b5c,
  cliffHigh: 0xb47c68,
  treeA: 0x2f6458,
  treeB: 0x3f7a63,
  treeC: 0x24514b,
  trunk: 0x6b4634,
  rock: 0x7b5a63,
  boulder: 0x6e4b4a,
  boulderHot: 0xff7a5c,
  cream: 0xfff0d4,
  gold: 0xffc857,
  coral: 0xe0614c,
  teal: 0x2f8f83,
  ink: 0x22243a,
};

export function buildWorld(scene, track) {
  const root = new THREE.Group();
  root.name = 'world';
  scene.add(root);

  scene.fog = new THREE.FogExp2(COL.fog, 0.00115);
  scene.background = new THREE.Color(COL.skyMid);

  addSky(root);
  const lights = addLights(scene);
  const cliffs = addCliffs(root, track);
  addTrees(root, track, cliffs);
  addRocks(root, track, cliffs);
  addRoadsideMarkers(root, track);
  addGates(root, track);
  addArches(root, track);
  addMesas(root, track);
  const boulders = addBoulders(root, track);

  return {
    root,
    lights,
    update(dt, time, race) {
      if (track.boostMaterial) track.boostMaterial.map.offset.y -= dt * 1.7;
      for (let i = 0; i < boulders.meshes.length; i++) {
        const mesh = boulders.meshes[i];
        const def = race.boulders[i];
        if (!def || !def.world) continue;
        mesh.position.copy(def.world);
        mesh.rotation.y += dt * 0.8;
        mesh.rotation.x += dt * 0.35;
        const ring = boulders.rings[i];
        const frame = track.pointAt(def.s, def.u, 0.06);
        ring.position.copy(frame.pos);
        ring.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, 1), frame.frame.u);
        ring.material.opacity = 0.4 + 0.2 * Math.sin(time * 4 + i);
        const marker = boulders.markers[i];
        marker.position.copy(def.world).addScaledVector(frame.frame.u, 2.4 + Math.sin(time * 2.6 + i) * 0.18);
        marker.rotation.y += dt * 2.2;
      }
    },
  };
}

function addSky(root) {
  const geo = new THREE.SphereGeometry(2600, 32, 18);
  const mat = new THREE.ShaderMaterial({
    side: THREE.BackSide,
    depthWrite: false,
    fog: false,
    uniforms: {
      uTop: { value: new THREE.Color(COL.skyTop) },
      uMid: { value: new THREE.Color(COL.skyMid) },
      uHorizon: { value: new THREE.Color(COL.skyHorizon) },
      uSun: { value: new THREE.Vector3(0.42, 0.24, -0.88).normalize() },
    },
    vertexShader: `
      varying vec3 vDir;
      void main() {
        vDir = normalize(position);
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0);
      }
    `,
    fragmentShader: `
      uniform vec3 uTop; uniform vec3 uMid; uniform vec3 uHorizon; uniform vec3 uSun;
      varying vec3 vDir;
      void main() {
        float h = clamp(vDir.y, -1.0, 1.0);
        vec3 col = mix(uHorizon, uMid, smoothstep(-0.02, 0.30, h));
        col = mix(col, uTop, smoothstep(0.22, 0.85, h));
        float sun = pow(max(dot(normalize(vDir), normalize(uSun)), 0.0), 38.0);
        float glow = pow(max(dot(normalize(vDir), normalize(uSun)), 0.0), 4.0);
        col += vec3(1.0, 0.68, 0.38) * sun * 1.1;
        col += vec3(0.9, 0.32, 0.16) * glow * 0.22;
        float band = sin(h * 22.0 + 1.7) * 0.012;
        col += band;
        gl_FragColor = vec4(col, 1.0);
      }
    `,
  });
  const sky = new THREE.Mesh(geo, mat);
  sky.name = 'sky';
  sky.frustumCulled = false;
  root.add(sky);
}

function addLights(scene) {
  const hemi = new THREE.HemisphereLight(0x9fb6ff, 0x6b3f35, 1.15);
  scene.add(hemi);
  const sun = new THREE.DirectionalLight(0xffd2a1, 2.6);
  sun.position.set(-160, 220, -300);
  sun.target.position.set(0, 0, -800);
  scene.add(sun);
  scene.add(sun.target);
  const rim = new THREE.DirectionalLight(0x7fa7ff, 0.55);
  rim.position.set(120, 80, 260);
  scene.add(rim);
  return { hemi, sun, rim };
}

function cliffRise(offset, s, side, k) {
  const base = [0, 5, 12, 22, 34][k];
  const n = Math.sin(s * 0.016 + side * 2.1 + k * 1.7) * (1.2 + k * 0.9)
    + Math.sin(s * 0.047 + k * 3.3) * (0.6 + k * 0.35);
  return base + Math.max(-1.5, n);
}

function addCliffs(root, track) {
  const offsets = [track.halfWidth + 1.0, 8, 18, 30, 46];
  const info = { offsets };
  for (const side of [-1, 1]) {
    const rings = [];
    for (let i = 0; i <= track.sampleCount; i += 3) rings.push(track.samples[i]);
    const verts = [], colors = [], indices = [];
    const c = new THREE.Color();
    for (const smp of rings) {
      const edgeH = track.bowl(track.halfWidth) + track.rampLift(smp.s);
      for (let k = 0; k < offsets.length; k++) {
        const off = offsets[k];
        const h = edgeH - 2.5 + cliffRise(off, smp.s, side, k);
        verts.push(
          smp.p.x + smp.r.x * side * off + smp.u.x * h,
          smp.p.y + smp.r.y * side * off + smp.u.y * h,
          smp.p.z + smp.r.z * side * off + smp.u.z * h,
        );
        const band = 0.5 + 0.5 * Math.sin(smp.s * 0.011 + side);
        c.setHex(COL.cliffLow).lerp(new THREE.Color(COL.cliffMid), Math.min(1, k / 3));
        c.lerp(new THREE.Color(COL.cliffHigh), Math.max(0, (k - 2) / 2) * 0.6 * band);
        c.multiplyScalar(0.86 + 0.14 * Math.sin(smp.s * 0.06 + k));
        colors.push(c.r, c.g, c.b);
      }
    }
    const L = offsets.length;
    for (let ri = 0; ri < rings.length - 1; ri++) {
      for (let k = 0; k < L - 1; k++) {
        const a = ri * L + k;
        const b = a + L;
        if (side > 0) indices.push(a, b, a + 1, b, b + 1, a + 1);
        else indices.push(a, a + 1, b, b, a + 1, b + 1);
      }
    }
    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.Float32BufferAttribute(verts, 3));
    geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
    geo.setIndex(indices);
    geo.computeVertexNormals();
    const mesh = new THREE.Mesh(geo, new THREE.MeshLambertMaterial({
      vertexColors: true, flatShading: true, side: THREE.DoubleSide,
    }));
    mesh.name = side > 0 ? 'cliff-right' : 'cliff-left';
    root.add(mesh);
  }
  return info;
}

function addTrees(root, track, cliffs) {
  const rng = mulberry32(90210);
  const count = 190;
  const coneGeo = new THREE.ConeGeometry(1, 3.6, 7);
  coneGeo.translate(0, 2.6, 0);
  const trunkGeo = new THREE.CylinderGeometry(0.16, 0.22, 1.5, 5);
  trunkGeo.translate(0, 0.75, 0);
  const coneMat = new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true });
  const trunkMat = new THREE.MeshLambertMaterial({ color: COL.trunk, flatShading: true });
  const cones = new THREE.InstancedMesh(coneGeo, coneMat, count);
  const trunks = new THREE.InstancedMesh(trunkGeo, trunkMat, count);
  const m = new THREE.Matrix4();
  const q = new THREE.Quaternion();
  const pos = new THREE.Vector3();
  const scl = new THREE.Vector3();
  const c = new THREE.Color();
  const palette = [COL.treeA, COL.treeB, COL.treeC];
  for (let i = 0; i < count; i++) {
    const s = track.finishS * rng();
    const side = rng() < 0.5 ? -1 : 1;
    const off = 10 + rng() * 24;
    const k = off < 18 ? 1 : off < 30 ? 2 : 3;
    const edgeH = track.bowl(track.halfWidth) + track.rampLift(s);
    const h = edgeH - 2.5 + cliffRise(off, s, side, k);
    const frame = track.sampleAtS(s);
    pos.copy(frame.p).addScaledVector(frame.r, side * off).addScaledVector(frame.u, h);
    const scale = 0.85 + rng() * 1.2;
    scl.set(scale, scale * (0.9 + rng() * 0.4), scale);
    q.setFromAxisAngle(new THREE.Vector3(0, 1, 0), rng() * Math.PI * 2);
    m.compose(pos, q, scl);
    cones.setMatrixAt(i, m);
    trunks.setMatrixAt(i, m);
    c.setHex(palette[Math.floor(rng() * palette.length)]);
    c.offsetHSL(0, 0.02 * rng(), 0.03 * (rng() - 0.5));
    cones.setColorAt(i, c);
  }
  cones.instanceMatrix.needsUpdate = true;
  trunks.instanceMatrix.needsUpdate = true;
  if (cones.instanceColor) cones.instanceColor.needsUpdate = true;
  cones.name = 'trees-cones';
  trunks.name = 'trees-trunks';
  root.add(cones, trunks);
}

function addRocks(root, track, cliffs) {
  const rng = mulberry32(4411);
  const count = 70;
  const geo = new THREE.DodecahedronGeometry(1, 0);
  const mat = new THREE.MeshLambertMaterial({ color: 0xffffff, flatShading: true });
  const rocks = new THREE.InstancedMesh(geo, mat, count);
  const m = new THREE.Matrix4();
  const q = new THREE.Quaternion();
  const pos = new THREE.Vector3();
  const scl = new THREE.Vector3();
  const c = new THREE.Color();
  for (let i = 0; i < count; i++) {
    const s = track.finishS * rng();
    const side = rng() < 0.5 ? -1 : 1;
    const off = 7 + rng() * 26;
    const k = off < 18 ? 1 : off < 30 ? 2 : 3;
    const edgeH = track.bowl(track.halfWidth) + track.rampLift(s);
    const h = edgeH - 2.5 + cliffRise(off, s, side, k);
    const frame = track.sampleAtS(s);
    pos.copy(frame.p).addScaledVector(frame.r, side * off).addScaledVector(frame.u, h);
    const scale = 0.5 + rng() * 1.8;
    scl.set(scale * (0.8 + rng() * 0.7), scale * (0.5 + rng() * 0.5), scale);
    q.setFromEuler(new THREE.Euler(rng() * 3, rng() * 3, rng() * 3));
    m.compose(pos, q, scl);
    rocks.setMatrixAt(i, m);
    c.setHex(COL.rock).offsetHSL(0, 0, (rng() - 0.5) * 0.1);
    rocks.setColorAt(i, c);
  }
  rocks.instanceMatrix.needsUpdate = true;
  if (rocks.instanceColor) rocks.instanceColor.needsUpdate = true;
  rocks.name = 'rocks';
  root.add(rocks);
}

function addRoadsideMarkers(root, track) {
  const count = 2 * 64;
  const geo = new THREE.BoxGeometry(0.14, 0.95, 0.14);
  geo.translate(0, 0.48, 0);
  const mat = new THREE.MeshLambertMaterial({ color: COL.cream, emissive: 0x332211 });
  const inst = new THREE.InstancedMesh(geo, mat, count);
  const m = new THREE.Matrix4();
  const pos = new THREE.Vector3();
  const q = new THREE.Quaternion();
  const scl = new THREE.Vector3(1, 1, 1);
  let idx = 0;
  for (let i = 0; i < 64; i++) {
    const s = (i / 64) * track.finishS;
    for (const side of [-1, 1]) {
      const u = side * (track.halfWidth - 0.25);
      const frame = track.sampleAtS(s);
      const h = track.surfaceHeight(s, u);
      pos.copy(frame.p).addScaledVector(frame.r, u).addScaledVector(frame.u, h);
      q.setFromUnitVectors(new THREE.Vector3(0, 1, 0), frame.u);
      m.compose(pos, q, scl);
      inst.setMatrixAt(idx++, m);
    }
  }
  inst.instanceMatrix.needsUpdate = true;
  inst.name = 'roadside-markers';
  root.add(inst);
}

function bannerTexture(text, accent, sub) {
  const canvas = document.createElement('canvas');
  canvas.width = 1024; canvas.height = 192;
  const ctx = canvas.getContext('2d');
  const accentCss = '#' + accent.toString(16).padStart(6, '0');
  const grad = ctx.createLinearGradient(0, 0, 1024, 0);
  grad.addColorStop(0, '#22243a');
  grad.addColorStop(0.5, '#2e3048');
  grad.addColorStop(1, '#22243a');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 1024, 192);
  ctx.fillStyle = accentCss;
  ctx.fillRect(0, 0, 26, 192);
  ctx.fillRect(998, 0, 26, 192);
  for (let i = 0; i < 6; i++) {
    ctx.save();
    ctx.translate(54 + i * 28, 0);
    ctx.rotate(-0.5);
    ctx.fillStyle = i % 2 ? accentCss : 'rgba(255,240,212,0.28)';
    ctx.fillRect(0, -20, 10, 240);
    ctx.restore();
  }
  ctx.fillStyle = '#fff1d6';
  ctx.font = '800 96px "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", system-ui, sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(text, 512, 92);
  if (sub) {
    ctx.fillStyle = accentCss;
    ctx.font = '600 30px "PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", system-ui, sans-serif';
    ctx.fillText(sub, 512, 158);
  }
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  return tex;
}

function addGates(root, track) {
  const defs = [
    { s: track.startGateS, text: '起点', sub: 'ROLLING RUSH', accent: COL.cream },
    { s: track.checkpoints[0], text: '检查点 1', sub: 'CHECKPOINT', accent: COL.teal },
    { s: track.checkpoints[1], text: '检查点 2', sub: 'CHECKPOINT', accent: COL.teal },
    { s: track.checkpoints[2], text: '检查点 3', sub: 'CHECKPOINT', accent: COL.teal },
    { s: track.finishS, text: '终点', sub: 'FINISH', accent: COL.gold },
  ];
  for (const def of defs) {
    const gate = new THREE.Group();
    const frame = track.sampleAtS(def.s);
    const width = track.halfWidth + 0.9;
    const postGeo = new THREE.BoxGeometry(0.28, 6.2, 0.28);
    const postMat = new THREE.MeshLambertMaterial({ color: COL.cream });
    for (const side of [-1, 1]) {
      const post = new THREE.Mesh(postGeo, postMat);
      post.position.set(side * width, track.bowlDepth + 2.6, 0);
      gate.add(post);
    }
    const banner = new THREE.Mesh(
      new THREE.PlaneGeometry(width * 2, 1.55),
      new THREE.MeshBasicMaterial({ map: bannerTexture(def.text, def.accent, def.sub), side: THREE.DoubleSide, fog: true }),
    );
    banner.position.set(0, track.bowlDepth + 5.05, 0);
    gate.add(banner);
    const p = track.pointAt(def.s, 0, 0).pos;
    gate.position.copy(p);
    const basis = new THREE.Matrix4().makeBasis(frame.r, frame.u, frame.t.clone().negate());
    gate.quaternion.setFromRotationMatrix(basis);
    gate.name = 'gate-' + def.text;
    root.add(gate);
  }
}

function addArches(root, track) {
  const matCream = new THREE.MeshLambertMaterial({ color: COL.cream, flatShading: true });
  const matTeal = new THREE.MeshLambertMaterial({ color: COL.teal, flatShading: true });
  for (let i = 0; i < track.archS.length; i++) {
    for (let k = 0; k < 2; k++) {
      const s = track.archS[i] + k * 3.2;
      const frame = track.sampleAtS(s);
      const arch = new THREE.Mesh(
        new THREE.TorusGeometry(track.halfWidth + 2.0 - k * 0.15, 0.62, 7, 30, Math.PI),
        k === 0 ? matCream : matTeal,
      );
      const p = track.pointAt(s, 0, 0.3).pos;
      arch.position.copy(p);
      const basis = new THREE.Matrix4().makeBasis(frame.r, frame.u, frame.t);
      arch.quaternion.setFromRotationMatrix(basis);
      arch.name = 'arch';
      root.add(arch);
    }
  }
}

function addMesas(root, track) {
  const rng = mulberry32(7727);
  const mat = new THREE.MeshLambertMaterial({ color: 0x6b4a58, flatShading: true });
  for (let i = 0; i < 5; i++) {
    const s = track.finishS * (0.1 + rng() * 0.8);
    const side = rng() < 0.5 ? -1 : 1;
    const off = 180 + rng() * 160;
    const frame = track.sampleAtS(s);
    const p = frame.p.clone().addScaledVector(frame.r, side * off);
    p.y += 30 + rng() * 40;
    const h = 18 + rng() * 16;
    const geo = new THREE.CylinderGeometry(24 + rng() * 22, 34 + rng() * 24, h, 7, 1);
    const mesa = new THREE.Mesh(geo, mat);
    mesa.position.copy(p);
    mesa.rotation.y = rng() * 3;
    root.add(mesa);
    const capH = 8 + rng() * 8;
    const capGeo = new THREE.ConeGeometry(20 + rng() * 16, capH, 7);
    const capMat = new THREE.MeshLambertMaterial({ color: 0x8e625f, flatShading: true });
    const cap = new THREE.Mesh(capGeo, capMat);
    cap.position.copy(p).add(new THREE.Vector3(0, h * 0.5 + capH * 0.42, 0));
    root.add(cap);
  }
}

function addBoulders(root, track) {
  const geo = new THREE.DodecahedronGeometry(0.95, 0);
  const mat = new THREE.MeshLambertMaterial({
    color: 0x5d3b3e, flatShading: true, emissive: 0x3a1310,
  });
  const ringGeo = new THREE.RingGeometry(1.28, 1.62, 28);
  const ringMat = new THREE.MeshBasicMaterial({
    color: COL.boulderHot, transparent: true, opacity: 0.5, side: THREE.DoubleSide,
    blending: THREE.AdditiveBlending, depthWrite: false,
  });
  const markerGeo = new THREE.OctahedronGeometry(0.24, 0);
  const markerMat = new THREE.MeshBasicMaterial({ color: COL.boulderHot });
  const meshes = [];
  const rings = [];
  const markers = [];
  for (let i = 0; i < track.boulderDefs.length; i++) {
    const mesh = new THREE.Mesh(geo, mat);
    mesh.name = 'boulder-' + i;
    mesh.scale.set(1.15, 0.92, 1.15);
    root.add(mesh);
    meshes.push(mesh);
    const ring = new THREE.Mesh(ringGeo, ringMat.clone());
    ring.name = 'boulder-ring-' + i;
    root.add(ring);
    rings.push(ring);
    const marker = new THREE.Mesh(markerGeo, markerMat);
    marker.name = 'boulder-marker-' + i;
    root.add(marker);
    markers.push(marker);
  }
  return { meshes, rings, markers };
}

// --- Marbles -------------------------------------------------------------

export function createMarble(colorHex, isPlayer) {
  const group = new THREE.Group();
  const tex = marbleTexture(colorHex);
  const mat = new THREE.MeshStandardMaterial({
    map: tex,
    roughness: 0.22,
    metalness: 0.28,
    emissive: new THREE.Color(colorHex).multiplyScalar(0.08),
  });
  const ball = new THREE.Mesh(new THREE.SphereGeometry(0.62, 32, 20), mat);
  ball.castShadow = false;
  group.add(ball);

  // Original enamel ring; player gets a brighter cap so it reads at a glance.
  if (isPlayer) {
    const cap = new THREE.Mesh(
      new THREE.SphereGeometry(0.637, 24, 8, 0, Math.PI * 2, 0, 0.55),
      new THREE.MeshBasicMaterial({ color: 0xfff1c9, transparent: true, opacity: 0.22, depthWrite: false }),
    );
    group.add(cap);
    const marker = new THREE.Mesh(
      new THREE.ConeGeometry(0.24, 0.36, 4),
      new THREE.MeshBasicMaterial({ color: 0xffd35c }),
    );
    marker.name = 'player-marker';
    marker.rotation.x = Math.PI;
    marker.position.y = 1.72;
    group.add(marker);
  }

  // Soft blob shadow (no shadow-map cost on the long track).
  const shadow = new THREE.Mesh(
    new THREE.PlaneGeometry(1.9, 1.9),
    new THREE.MeshBasicMaterial({
      map: blobTexture(), transparent: true, opacity: 0.55,
      depthWrite: false, color: 0x2a1a24,
    }),
  );
  shadow.name = 'blob-shadow';

  group.name = 'marble';
  return { group, ball, shadow, marker: group.getObjectByName('player-marker') || null, mat };
}

function marbleTexture(colorHex) {
  const color = new THREE.Color(colorHex);
  const light = color.clone().lerp(new THREE.Color(0xffffff), 0.45).getStyle();
  const dark = color.clone().lerp(new THREE.Color(0x120c18), 0.45).getStyle();
  const base = color.getStyle();
  const canvas = document.createElement('canvas');
  canvas.width = 256; canvas.height = 128;
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = base;
  ctx.fillRect(0, 0, 256, 128);
  // Original swirl bands; deterministic phase from the colour.
  const shift = (colorHex % 97) / 97 * Math.PI * 2;
  for (let i = 0; i < 3; i++) {
    ctx.beginPath();
    ctx.strokeStyle = i === 1 ? light : dark;
    ctx.globalAlpha = i === 1 ? 0.85 : 0.5;
    ctx.lineWidth = 10 + i * 5;
    for (let x = -10; x <= 266; x += 6) {
      const y = 64 + Math.sin(x * 0.033 + shift + i * 1.8) * (16 + i * 7);
      if (x === -10) ctx.moveTo(x, y); else ctx.lineTo(x, y);
    }
    ctx.stroke();
  }
  ctx.globalAlpha = 0.55;
  ctx.fillStyle = light;
  ctx.beginPath();
  ctx.ellipse(72, 38, 26, 12, -0.4, 0, Math.PI * 2);
  ctx.fill();
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = THREE.RepeatWrapping;
  return tex;
}

let blobTex = null;
function blobTexture() {
  if (blobTex) return blobTex;
  const c = document.createElement('canvas');
  c.width = 128; c.height = 128;
  const ctx = c.getContext('2d');
  const g = ctx.createRadialGradient(64, 64, 4, 64, 64, 62);
  g.addColorStop(0, 'rgba(0,0,0,0.8)');
  g.addColorStop(0.55, 'rgba(0,0,0,0.35)');
  g.addColorStop(1, 'rgba(0,0,0,0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 128, 128);
  blobTex = new THREE.CanvasTexture(c);
  return blobTex;
}
