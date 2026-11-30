// Rolling Rush — pooled additive particles (dust, sparks, boost trails).
import * as THREE from 'three';

export class Particles {
  constructor(scene, max = 900) {
    this.max = max;
    this.cursor = 0;
    this.pos = new Float32Array(max * 3);
    this.vel = new Float32Array(max * 3);
    this.col = new Float32Array(max * 3);
    this.size = new Float32Array(max);
    this.life = new Float32Array(max);
    this.maxLife = new Float32Array(max);
    this.baseSize = new Float32Array(max);
    this.gravity = new Float32Array(max);
    this.drag = new Float32Array(max);
    this.life.fill(0);

    const geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(this.pos, 3));
    geo.setAttribute('aColor', new THREE.BufferAttribute(this.col, 3));
    geo.setAttribute('aSize', new THREE.BufferAttribute(this.size, 1));
    geo.attributes.position.setUsage(THREE.DynamicDrawUsage);
    geo.attributes.aColor.setUsage(THREE.DynamicDrawUsage);
    geo.attributes.aSize.setUsage(THREE.DynamicDrawUsage);
    const mat = new THREE.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      uniforms: { uScale: { value: 280 } },
      vertexShader: `
        attribute float aSize;
        attribute vec3 aColor;
        uniform float uScale;
        varying vec3 vColor;
        void main() {
          vColor = aColor;
          vec4 mv = modelViewMatrix * vec4(position, 1.0);
          gl_PointSize = aSize * (uScale / max(1.0, -mv.z));
          gl_Position = projectionMatrix * mv;
        }
      `,
      fragmentShader: `
        varying vec3 vColor;
        void main() {
          vec2 d = gl_PointCoord - 0.5;
          float a = smoothstep(0.5, 0.08, length(d));
          if (a < 0.01) discard;
          gl_FragColor = vec4(vColor, a * 0.85);
        }
      `,
    });
    this.points = new THREE.Points(geo, mat);
    this.points.frustumCulled = false;
    this.points.renderOrder = 4;
    this.geo = geo;
    scene.add(this.points);
  }

  spawn(x, y, z, vx, vy, vz, color, size, life, gravity = 7, drag = 0.6) {
    const i = this.cursor;
    this.cursor = (this.cursor + 1) % this.max;
    const i3 = i * 3;
    this.pos[i3] = x; this.pos[i3 + 1] = y; this.pos[i3 + 2] = z;
    this.vel[i3] = vx; this.vel[i3 + 1] = vy; this.vel[i3 + 2] = vz;
    this.col[i3] = color.r; this.col[i3 + 1] = color.g; this.col[i3 + 2] = color.b;
    this.baseSize[i] = size;
    this.size[i] = size;
    this.life[i] = life;
    this.maxLife[i] = life;
    this.gravity[i] = gravity;
    this.drag[i] = drag;
  }

  burst(pos, n, opts = {}) {
    const color = opts.color || new THREE.Color(0xffd27a);
    const speed = opts.speed || 4;
    const life = opts.life || 0.6;
    const size = opts.size || 0.22;
    for (let k = 0; k < n; k++) {
      const a = Math.random() * Math.PI * 2;
      const up = (opts.up ?? 2.5) + Math.random() * (opts.upSpread ?? 2.5);
      const sp = speed * (0.4 + Math.random() * 0.9);
      this.spawn(
        pos.x, pos.y, pos.z,
        Math.cos(a) * sp, up, Math.sin(a) * sp,
        color, size * (0.6 + Math.random() * 0.8), life * (0.6 + Math.random() * 0.7),
        opts.gravity ?? 9, opts.drag ?? 0.8,
      );
    }
  }

  update(dt) {
    const { pos, vel, life, maxLife, size, baseSize, gravity, drag } = this;
    for (let i = 0; i < this.max; i++) {
      if (life[i] <= 0) { size[i] = 0; continue; }
      life[i] -= dt;
      if (life[i] <= 0) { size[i] = 0; continue; }
      const i3 = i * 3;
      vel[i3 + 1] -= gravity[i] * dt;
      const damp = Math.max(0, 1 - drag[i] * dt);
      vel[i3] *= damp; vel[i3 + 1] *= damp; vel[i3 + 2] *= damp;
      pos[i3] += vel[i3] * dt;
      pos[i3 + 1] += vel[i3 + 1] * dt;
      pos[i3 + 2] += vel[i3 + 2] * dt;
      const f = life[i] / maxLife[i];
      size[i] = baseSize[i] * (0.35 + 0.65 * f);
    }
    this.geo.attributes.position.needsUpdate = true;
    this.geo.attributes.aSize.needsUpdate = true;
    this.geo.attributes.aColor.needsUpdate = true;
  }
}
