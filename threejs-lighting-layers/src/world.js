// 原创低模河谷：地形 / 河 / 瀑布 / 踏脚石 / 木桥 / 岩石 / 树 / 草 / 灯笼 / 小旅人
// 所有几何在运行时程序化生成；没有外部贴图、字体或模型。
import * as THREE from 'three';

const TAU = Math.PI * 2;

function mulberry32(seed) {
  let a = seed >>> 0;
  return function rand() {
    a |= 0;
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const rand = mulberry32(20261204);
const sstep = (a, b, x) => {
  const t = Math.min(1, Math.max(0, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};
const lerp = (a, b, t) => a + (b - a) * t;

// ---------- 几何工具 ----------

function colored(geo, hex, variation = 0.07) {
  const g = geo.index ? geo.toNonIndexed() : geo;
  const count = g.getAttribute('position').count;
  if (!g.getAttribute('normal')) g.computeVertexNormals();
  const colors = new Float32Array(count * 3);
  const c = new THREE.Color(hex);
  for (let i = 0; i < count; i += 3) {
    const f = 1 + (rand() * 2 - 1) * variation;
    for (let k = 0; k < 3; k++) {
      const o = (i + k) * 3;
      colors[o] = c.r * f;
      colors[o + 1] = c.g * f;
      colors[o + 2] = c.b * f;
    }
  }
  g.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  return g;
}

function part(geo, hex, { p = [0, 0, 0], r = [0, 0, 0], s = [1, 1, 1], variation = 0.07 } = {}) {
  const m = new THREE.Matrix4().compose(
    new THREE.Vector3(...p),
    new THREE.Quaternion().setFromEuler(new THREE.Euler(...r)),
    new THREE.Vector3(...s)
  );
  geo.applyMatrix4(m);
  return colored(geo, hex, variation);
}

function cylinderBetween(a, b, r0, r1, hex, variation = 0.06, radial = 5) {
  const dir = new THREE.Vector3().subVectors(b, a);
  const len = dir.length();
  const geo = new THREE.CylinderGeometry(r1, r0, len, radial, 1);
  const q = new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), dir.clone().normalize());
  const mid = a.clone().add(b).multiplyScalar(0.5);
  geo.applyMatrix4(new THREE.Matrix4().compose(mid, q, new THREE.Vector3(1, 1, 1)));
  return colored(geo, hex, variation);
}

function mergeGeos(geos) {
  let total = 0;
  for (const g of geos) total += g.getAttribute('position').count;
  const pos = new Float32Array(total * 3);
  const nor = new Float32Array(total * 3);
  const col = new Float32Array(total * 3);
  let off = 0;
  for (const g of geos) {
    const p = g.getAttribute('position');
    const n = g.getAttribute('normal');
    const c = g.getAttribute('color');
    pos.set(p.array, off * 3);
    nor.set(n.array, off * 3);
    col.set(c.array, off * 3);
    off += p.count;
  }
  const out = new THREE.BufferGeometry();
  out.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  out.setAttribute('normal', new THREE.BufferAttribute(nor, 3));
  out.setAttribute('color', new THREE.BufferAttribute(col, 3));
  return out;
}

function jitterRock(geo, amount) {
  const p = geo.getAttribute('position');
  const seen = new Map();
  for (let i = 0; i < p.count; i++) {
    const key = `${p.getX(i).toFixed(3)},${p.getY(i).toFixed(3)},${p.getZ(i).toFixed(3)}`;
    let s = seen.get(key);
    if (!s) {
      s = 1 + (rand() * 2 - 1) * amount;
      seen.set(key, s);
    }
    p.setXYZ(i, p.getX(i) * s, p.getY(i) * s, p.getZ(i) * s);
  }
  geo.computeVertexNormals();
  return geo;
}

// ---------- 地形高度 ----------

export function heightAt(x, z) {
  const ax = Math.abs(x);
  let h = 0.10 + sstep(2.05, 6.5, ax) * 1.15 + sstep(7.5, 13.5, ax) * 0.9;
  h += Math.sin(x * 0.55 + z * 0.32) * 0.11;
  h += Math.cos(x * 0.31 - z * 0.47) * 0.09;
  h += Math.sin((x + z) * 1.17) * 0.045;
  h += (1 - sstep(-26, -8, z)) * 1.35;
  return h;
}

// ---------- 主构建 ----------

export function buildWorld() {
  const root = new THREE.Group();
  root.name = 'valley';

  // 共享 uniform（由 main 更新）
  const uniforms = {
    time: { value: 0 },
    wind: { value: 1 },
    rimStrength: { value: 0 },
    rimColor: { value: new THREE.Color(0xffe0b0) },
  };

  // 所有标准材质都注入菲涅尔轮廓光（第七层）
  function rimPatch(shader) {
    shader.uniforms.uRimStrength = uniforms.rimStrength;
    shader.uniforms.uRimColor = uniforms.rimColor;
    shader.fragmentShader = 'uniform float uRimStrength;\nuniform vec3 uRimColor;\n' + shader.fragmentShader;
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      `#include <opaque_fragment>
      {
        vec3 rimDir = normalize( vViewPosition );
        float rimF = pow( 1.0 - clamp( dot( normal, rimDir ), 0.0, 1.0 ), 3.2 );
        gl_FragColor.rgb += uRimColor * ( rimF * uRimStrength );
      }`
    );
  }

  function stdMat(opts = {}) {
    const m = new THREE.MeshStandardMaterial({
      roughness: 0.92,
      metalness: 0.0,
      flatShading: true,
      ...opts,
    });
    m.onBeforeCompile = rimPatch;
    return m;
  }

  function stdMatNoRim(opts = {}) {
    return new THREE.MeshStandardMaterial({
      roughness: 0.92,
      metalness: 0.0,
      flatShading: true,
      ...opts,
    });
  }

  // 轮廓光只给角色 / 提灯 / 桥木；地形、树叶、岩石保持无描边
  const matVertex = stdMatNoRim({ vertexColors: true });
  const matStone = stdMatNoRim({ vertexColors: true, roughness: 0.88 });
  const matWood = stdMat({ vertexColors: true, roughness: 0.95 });
  const matBark = stdMatNoRim({ vertexColors: true, roughness: 0.95 });
  const matLeaf = stdMatNoRim({ vertexColors: true, roughness: 0.9 });

  function mesh(geo, mat, { cast = true, receive = true, name = '' } = {}) {
    const m = new THREE.Mesh(geo, mat);
    m.castShadow = cast;
    m.receiveShadow = receive;
    m.name = name;
    root.add(m);
    return m;
  }

  // ---------- 天空 ----------
  const skyUniforms = {
    uZenith: { value: new THREE.Color(0x9fb3bd) },
    uHorizon: { value: new THREE.Color(0xb9c4c8) },
    uGround: { value: new THREE.Color(0x6f7b7d) },
    uSunDir: { value: new THREE.Vector3(0, 1, 0) },
    uSunColor: { value: new THREE.Color(0xffd9a6) },
    uSunGlow: { value: 0 },
  };
  const skyMat = new THREE.ShaderMaterial({
    uniforms: skyUniforms,
    side: THREE.BackSide,
    depthWrite: false,
    fog: false,
    vertexShader: `
      varying vec3 vDir;
      void main() {
        vDir = normalize( position );
        gl_Position = projectionMatrix * modelViewMatrix * vec4( position, 1.0 );
      }`,
    fragmentShader: `
      uniform vec3 uZenith, uHorizon, uGround, uSunColor;
      uniform vec3 uSunDir;
      uniform float uSunGlow;
      varying vec3 vDir;
      void main() {
        float h = normalize( vDir ).y;
        vec3 col = mix( uHorizon, uZenith, pow( clamp( h, 0.0, 1.0 ), 0.55 ) );
        col = mix( uGround, col, smoothstep( -0.22, 0.02, h ) );
        float sd = max( dot( normalize( vDir ), normalize( uSunDir ) ), 0.0 );
        col += uSunColor * pow( sd, 220.0 ) * 0.85 * uSunGlow;
        col += uSunColor * pow( sd, 10.0 ) * 0.10 * uSunGlow;
        gl_FragColor = vec4( col, 1.0 );
      }`,
  });
  const sky = new THREE.Mesh(new THREE.SphereGeometry(90, 24, 16), skyMat);
  sky.frustumCulled = false;
  sky.renderOrder = -10;
  root.add(sky);

  // 远景低模云（只做天空层次，不参与阴影/雾）
  const cloudParts = [];
  const cloudDefs = [
    [-17, 15.5, -54, 3], [10, 18, -60, 4], [27, 13.5, -47, 3],
    [-31, 19.5, -63, 3], [-3, 21.5, -72, 2],
  ];
  for (const [cx, cy, cz, n] of cloudDefs) {
    for (let i = 0; i < n; i++) {
      const s = 1.6 + rand() * 1.6;
      cloudParts.push(part(new THREE.IcosahedronGeometry(s, 0), 0xf4ecdc, {
        p: [cx + (rand() - 0.5) * 5.5, cy + (rand() - 0.5) * 1.2, cz + (rand() - 0.5) * 2.2],
        s: [1.6 + rand() * 0.8, 0.55 + rand() * 0.25, 1.2],
        variation: 0.03,
      }));
    }
  }
  const cloudMat = new THREE.MeshBasicMaterial({
    vertexColors: true, transparent: true, opacity: 0.5, fog: false, depthWrite: false,
  });
  const clouds = new THREE.Mesh(mergeGeos(cloudParts), cloudMat);
  clouds.renderOrder = -5;
  clouds.frustumCulled = false;
  root.add(clouds);

  // ---------- 河床与两岸 ----------
  const bankGeos = [];
  for (const sign of [-1, 1]) {
    const geo = new THREE.PlaneGeometry(13, 46, 26, 52);
    geo.rotateX(-Math.PI / 2);
    geo.translate(sign * 8.5, 0, -3);
    const p = geo.getAttribute('position');
    for (let i = 0; i < p.count; i++) p.setY(i, heightAt(p.getX(i), p.getZ(i)));
    const g = geo.toNonIndexed();
    const pp = g.getAttribute('position');
    const col = new Float32Array(pp.count * 3);
    for (let i = 0; i < pp.count; i += 3) {
      const y = (pp.getY(i) + pp.getY(i + 1) + pp.getY(i + 2)) / 3;
      const x = (pp.getX(i) + pp.getX(i + 1) + pp.getX(i + 2)) / 3;
      const z = (pp.getZ(i) + pp.getZ(i + 1) + pp.getZ(i + 2)) / 3;
      const e1x = pp.getX(i + 1) - pp.getX(i);
      const e1y = pp.getY(i + 1) - pp.getY(i);
      const e1z = pp.getZ(i + 1) - pp.getZ(i);
      const e2x = pp.getX(i + 2) - pp.getX(i);
      const e2y = pp.getY(i + 2) - pp.getY(i);
      const e2z = pp.getZ(i + 2) - pp.getZ(i);
      const nx = e1y * e2z - e1z * e2y;
      const ny = e1z * e2x - e1x * e2z;
      const nz = e1x * e2y - e1y * e2x;
      const slope = 1 - Math.abs(ny) / Math.hypot(nx, ny, nz);
      let hex;
      if (y < 0.34) hex = 0xb3a078;
      else if (slope > 0.42) hex = 0x74604a;
      else if (Math.sin(x * 1.3 + z * 0.7) > 0.35) hex = 0x596d3c;
      else hex = 0x6d7f49;
      const c = new THREE.Color(hex);
      const f = 0.9 + rand() * 0.18;
      for (let k = 0; k < 3; k++) {
        const o = (i + k) * 3;
        col[o] = c.r * f;
        col[o + 1] = c.g * f;
        col[o + 2] = c.b * f;
      }
    }
    g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    g.computeVertexNormals();
    bankGeos.push(g);
  }
  mesh(mergeGeos(bankGeos), matVertex, { cast: false, name: 'banks' });

  // 河床（深色，水面下方）
  const bedGeo = new THREE.PlaneGeometry(4.8, 46, 4, 46);
  bedGeo.rotateX(-Math.PI / 2);
  bedGeo.translate(0, -0.38, -3);
  const bedG = colored(bedGeo, 0x3f5a52, 0.06);
  const bed = new THREE.Mesh(bedG, matVertex);
  bed.receiveShadow = false;
  root.add(bed);

  // ---------- 水面 ----------
  const waterUniforms = {
    uTime: uniforms.time,
    uSunDir: { value: new THREE.Vector3(0, 1, 0) },
    uSunColor: { value: new THREE.Color(0xffd7a0) },
    uSunOn: { value: 0 },
    uShallow: { value: new THREE.Color(0x4f9aa0) },
    uDeep: { value: new THREE.Color(0x1c545e) },
    uSky: { value: new THREE.Color(0x9fd1e2) },
    uShore: { value: new THREE.Color(0x7fb9ad) },
    uFogColor: { value: new THREE.Color(0xa9c2cc) },
    uFogDensity: { value: 0.0 },
    uFogOn: { value: 0 },
  };
  const waterGeo = new THREE.PlaneGeometry(4.4, 46, 14, 92);
  waterGeo.rotateX(-Math.PI / 2);
  waterGeo.translate(0, 0.0, -3);
  const waterMat = new THREE.ShaderMaterial({
    uniforms: waterUniforms,
    vertexShader: `
      uniform float uTime;
      varying vec3 vWorld;
      varying vec3 vNormal;
      void main() {
        vec3 p = position;
        float t = uTime;
        float h = sin( p.x * 2.3 + t * 1.1 ) * 0.020
                + sin( p.z * 3.7 - t * 1.4 ) * 0.014
                + sin( ( p.x + p.z ) * 6.2 + t * 2.1 ) * 0.007;
        float dx = cos( p.x * 2.3 + t * 1.1 ) * 0.020 * 2.3
                 + cos( ( p.x + p.z ) * 6.2 + t * 2.1 ) * 0.007 * 6.2;
        float dz = cos( p.z * 3.7 - t * 1.4 ) * 0.014 * 3.7
                 + cos( ( p.x + p.z ) * 6.2 + t * 2.1 ) * 0.007 * 6.2;
        p.y += h;
        vNormal = normalize( vec3( -dx, 1.0, -dz ) );
        vec4 wp = modelMatrix * vec4( p, 1.0 );
        vWorld = wp.xyz;
        gl_Position = projectionMatrix * viewMatrix * wp;
      }`,
    fragmentShader: `
      uniform vec3 uSunDir, uSunColor, uShallow, uDeep, uSky, uShore, uFogColor;
      uniform float uSunOn, uFogDensity, uFogOn, uTime;
      varying vec3 vWorld;
      varying vec3 vNormal;
      void main() {
        vec3 N = normalize( vNormal );
        vec3 V = normalize( cameraPosition - vWorld );
        float fres = pow( 1.0 - clamp( dot( N, V ), 0.0, 1.0 ), 3.0 );
        vec3 col = mix( uDeep, uShallow, clamp( 0.16 + fres * 0.95, 0.0, 1.0 ) );
        col = mix( col, uSky, fres * 0.38 );
        float shore = smoothstep( 2.1, 0.55, abs( vWorld.x ) );
        col = mix( col, uShore, shore * 0.22 );
        float foamLine = smoothstep( 1.72, 1.98, abs( vWorld.x ) )
          * ( 0.55 + 0.45 * sin( vWorld.z * 5.0 - uTime * 2.0 + sin( vWorld.x * 7.0 ) * 2.0 ) );
        col += vec3( 0.42, 0.52, 0.50 ) * foamLine * 0.08;
        vec3 L = normalize( uSunDir );
        vec3 H = normalize( L + V );
        float spec = pow( max( dot( N, H ), 0.0 ), 110.0 );
        col += uSunColor * spec * 2.6 * uSunOn;
        float bands = 0.5 + 0.5 * sin( vWorld.z * 6.0 - uTime * 2.7 + sin( vWorld.x * 3.4 ) * 1.8 + sin( vWorld.z * 1.7 ) * 0.7 );
        col += uSky * bands * 0.045;
        float dist = length( cameraPosition - vWorld );
        float fogF = 1.0 - exp( -uFogDensity * uFogDensity * dist * dist );
        col = mix( col, uFogColor, fogF * uFogOn );
        gl_FragColor = vec4( col, 1.0 );
      }`,
  });
  const water = new THREE.Mesh(waterGeo, waterMat);
  water.receiveShadow = false;
  water.name = 'water';
  root.add(water);

  // ---------- 瀑布 ----------
  const fallUniforms = {
    uTime: uniforms.time,
    uFogColor: { value: new THREE.Color(0xa9c2cc) },
    uFogDensity: { value: 0.0 },
    uFogOn: { value: 0 },
    uBright: { value: 1.0 },
  };
  const fallMat = new THREE.ShaderMaterial({
    uniforms: fallUniforms,
    transparent: true,
    depthWrite: false,
    side: THREE.DoubleSide,
    vertexShader: `
      varying vec2 vUv;
      varying vec3 vWorld;
      void main() {
        vUv = uv;
        vec4 wp = modelMatrix * vec4( position, 1.0 );
        vWorld = wp.xyz;
        gl_Position = projectionMatrix * viewMatrix * wp;
      }`,
    fragmentShader: `
      uniform float uTime, uFogDensity, uFogOn, uBright;
      uniform vec3 uFogColor;
      varying vec2 vUv;
      varying vec3 vWorld;
      void main() {
        float t = uTime;
        float streak = sin( vUv.x * 44.0 + sin( vUv.y * 9.0 + t * 2.6 ) * 2.4 + sin( vUv.x * 15.0 - t * 1.2 ) * 1.3 );
        float n = 0.5 + 0.5 * streak;
        float body = smoothstep( 0.02, 0.20, vUv.y ) * smoothstep( 1.0, 0.86, vUv.y );
        float edge = smoothstep( 0.0, 0.05, vUv.x ) * smoothstep( 1.0, 0.95, vUv.x );
        vec3 col = mix( vec3( 0.28, 0.52, 0.62 ), vec3( 0.78, 0.92, 0.98 ), n );
        col += vec3( 0.65, 0.85, 0.95 ) * pow( n, 7.0 ) * 0.75;
        col *= uBright;
        float alpha = body * edge * ( 0.72 + 0.28 * n );
        float dist = length( cameraPosition - vWorld );
        float fogF = 1.0 - exp( -uFogDensity * uFogDensity * dist * dist );
        col = mix( col, uFogColor, fogF * uFogOn );
        gl_FragColor = vec4( col, alpha );
      }`,
  });
  const waterfall = new THREE.Mesh(new THREE.PlaneGeometry(4.0, 6.0, 1, 8), fallMat);
  waterfall.position.set(0.2, 3.0, -23.4);
  waterfall.renderOrder = 5;
  root.add(waterfall);

  // 瀑布下层的水花亮带
  const foamGeo = new THREE.PlaneGeometry(3.8, 1.1, 1, 1);
  foamGeo.rotateX(-Math.PI / 2);
  const foamMat = new THREE.MeshBasicMaterial({ color: 0xcfe6ea, transparent: true, opacity: 0.28, depthWrite: false });
  const foam = new THREE.Mesh(foamGeo, foamMat);
  foam.position.set(0.2, 0.035, -22.6);
  root.add(foam);

  // ---------- 远景石桥 / 渡槽 ----------
  const farParts = [];
  const stoneTones = [0x69757a, 0x5b686d, 0x748186, 0x505c61];
  const tone = () => stoneTones[Math.floor(rand() * stoneTones.length)];
  // 三根墩柱 + 顶部横梁（形成两个拱形开口）
  for (const px of [-7.4, -1.2, 5.0]) {
    farParts.push(part(new THREE.BoxGeometry(1.7, 5.4, 1.4), tone(), { p: [px, 2.7, -31.5], variation: 0.05 }));
  }
  farParts.push(part(new THREE.BoxGeometry(16.6, 1.25, 1.5), tone(), { p: [-1.2, 5.9, -31.5], variation: 0.05 }));
  for (let i = 0; i < 7; i++) {
    farParts.push(part(new THREE.BoxGeometry(0.55, 0.5, 0.9), tone(), {
      p: [-8.8 + i * 2.6, 6.85, -31.45], variation: 0.05,
    }));
  }
  mesh(mergeGeos(farParts), matStone, { cast: false, receive: false, name: 'far-aqueduct' });

  // ---------- 瀑布后的崖壁（给瀑布和雾一个背景） ----------
  const cliffParts = [];
  const cliffDefs = [
    [-5.4, -24.9, 6.4, 5.2, 3.2],
    [-2.4, -25.3, 2.4, 6.0, 2.8],
    [2.9, -25.3, 2.8, 5.7, 2.8],
    [6.3, -24.9, 6.0, 4.8, 3.2],
    [-1.1, -27.3, 3.4, 6.6, 2.4],
    [1.9, -27.3, 3.4, 6.2, 2.4],
  ];
  for (const [x, z, w, h, d] of cliffDefs) {
    cliffParts.push(part(new THREE.BoxGeometry(w, h, d), tone(), {
      p: [x, h / 2 - 0.35, z], r: [0, (rand() - 0.5) * 0.18, 0], variation: 0.08,
    }));
  }
  // 崖顶乱石
  for (let i = 0; i < 8; i++) {
    const x = -8 + i * 2.2 + (rand() - 0.5);
    cliffParts.push(part(jitterRock(new THREE.IcosahedronGeometry(0.9 + rand() * 0.7, 0), 0.18), tone(), {
      p: [x, 4.6 + rand() * 1.3, -25.6 - rand() * 1.2], r: [rand(), rand() * TAU, rand()], variation: 0.08,
    }));
  }
  // 瀑布口两侧的湿石
  for (const [x, y, z, r] of [[-2.0, 0.5, -23.6, 1.0], [2.3, 0.4, -23.6, 0.9], [-1.2, 5.0, -23.7, 0.7], [1.7, 5.1, -23.7, 0.65]]) {
    cliffParts.push(part(jitterRock(new THREE.IcosahedronGeometry(r, 0), 0.16), 0x6f7d80, {
      p: [x, y, z], r: [rand(), rand() * TAU, rand()], variation: 0.06,
    }));
  }
  mesh(mergeGeos(cliffParts), matStone, { name: 'cliff' });

  // ---------- 岩石 ----------
  const rockParts = [];
  const rockTones = [0x77828a, 0x6a757c, 0x8a948f, 0x5d686e];
  const rockDefs = [
    [-3.2, -20.5, 2.3, 1.9], [2.8, -21.6, 2.6, 2.2], [-2.2, -18.8, 1.5, 1.3],
    [3.7, 0.55, 1.0, 0.75], [3.95, 1.25, 0.75, 0.55], [-3.9, 1.1, 1.4, 1.0],
    [-4.9, 8.5, 1.1, 0.8], [5.2, 9.6, 1.3, 1.0], [6.0, -4.2, 1.7, 1.3],
    [-7.0, -2.0, 1.9, 1.4], [4.4, -10.5, 1.5, 1.1], [-5.4, 13.0, 1.4, 1.1],
    [3.55, 6.85, 0.85, 0.6], [4.6, 7.4, 0.6, 0.45],
    [3.36, 1.95, 0.42, 0.34], [2.72, 1.62, 0.32, 0.26], [3.10, 2.20, 0.26, 0.20],
  ];
  // 水边碎石
  for (let i = 0; i < 22; i++) {
    const side = i % 2 ? 1 : -1;
    const z = -18 + rand() * 34;
    const x = side * (2.15 + rand() * 0.5);
    const r = 0.10 + rand() * 0.20;
    rockDefs.push([x, z, r, r * 0.8]);
  }
  for (const [x, z, r, h] of rockDefs) {
    const geo = jitterRock(new THREE.IcosahedronGeometry(r, 0), 0.16);
    rockParts.push(part(geo, rockTones[Math.floor(rand() * rockTones.length)], {
      p: [x, heightAt(x, z) + h * 0.42, z],
      r: [rand() * 0.4, rand() * TAU, rand() * 0.4],
      s: [1, h / r, 1],
      variation: 0.08,
    }));
  }
  mesh(mergeGeos(rockParts), matStone, { name: 'rocks' });

  // ---------- 踏脚石 ----------
  const stones = [];
  const stoneDefs = [
    [-1.70, 8.18], [-0.98, 8.02], [-0.30, 8.12], [0.38, 8.02], [1.06, 8.14], [1.74, 8.04],
  ];
  const stoneParts = [];
  for (let i = 0; i < stoneDefs.length; i++) {
    const [x, z] = stoneDefs[i];
    const r = 0.51 + (i % 3) * 0.035;
    const g = new THREE.CylinderGeometry(r, r * 1.1, 0.36, 6, 1);
    stoneParts.push(part(g, i % 2 ? 0xb7ae94 : 0xa9a68f, {
      p: [x, 0.16, z], r: [0, rand() * TAU, 0], s: [1, 1, 0.72 + (i % 2) * 0.1], variation: 0.05,
    }));
    stones.push(new THREE.Vector3(x, 0.34, z));
  }
  mesh(mergeGeos(stoneParts), matStone, { name: 'stepping-stones' });

  // ---------- 木桥 ----------
  const woodParts = [];
  const deckY = 1.18;
  const bridgeZ = 1.0;
  for (let i = 0; i < 20; i++) {
    const x = -4.0 + i * 0.42;
    woodParts.push(part(new THREE.BoxGeometry(0.36, 0.09, 2.0), i % 3 === 0 ? 0x8a6240 : 0x765134, {
      p: [x, deckY + (rand() - 0.5) * 0.012, bridgeZ], r: [0, (rand() - 0.5) * 0.02, 0], variation: 0.06,
    }));
  }
  for (const dz of [0.16, 1.84]) {
    woodParts.push(part(new THREE.BoxGeometry(8.6, 0.16, 0.17), 0x5f4129, {
      p: [0, deckY - 0.14, bridgeZ - 1.0 + dz], variation: 0.05,
    }));
  }
  const postTops = [];
  for (const px of [-3.0, 3.0]) {
    for (const dz of [0.16, 1.84]) {
      const pz = bridgeZ - 1.0 + dz;
      const base = heightAt(px, pz) - 0.25;
      const top = deckY + 1.02;
      woodParts.push(part(new THREE.BoxGeometry(0.16, top - base, 0.16), 0x5b3e28, {
        p: [px, (top + base) / 2, pz], variation: 0.05,
      }));
      postTops.push(new THREE.Vector3(px, top, pz));
      // 斜撑
      woodParts.push(cylinderBetween(
        new THREE.Vector3(px, base + 0.35, pz),
        new THREE.Vector3(px * 0.86, deckY - 0.10, pz),
        0.05, 0.05, 0x4f3622, 0.04, 4
      ));
    }
  }
  mesh(mergeGeos(woodParts), matWood, { name: 'bridge-wood' });

  const ropeParts = [];
  for (const dz of [0.16, 1.84]) {
    const pz = bridgeZ - 1.0 + dz;
    const curve = new THREE.CatmullRomCurve3([
      new THREE.Vector3(-3.0, deckY + 1.0, pz),
      new THREE.Vector3(-1.5, deckY + 0.88, pz),
      new THREE.Vector3(0, deckY + 0.82, pz),
      new THREE.Vector3(1.5, deckY + 0.88, pz),
      new THREE.Vector3(3.0, deckY + 1.0, pz),
    ]);
    ropeParts.push(colored(new THREE.TubeGeometry(curve, 28, 0.032, 5, false), 0xbfa77f, 0.03));
    // 竖向绳结
    for (const px of [-2.2, -0.8, 0.8, 2.2]) {
      const y = deckY + 0.94 - Math.cos((px / 3.0) * Math.PI * 0.5) * 0.10;
      ropeParts.push(part(new THREE.CylinderGeometry(0.018, 0.018, 0.75, 4), 0xa8906d, {
        p: [px, y - 0.38, pz], variation: 0.03,
      }));
    }
  }
  mesh(mergeGeos(ropeParts), matWood, { name: 'bridge-rope' });

  // ---------- 树 ----------
  const trunkParts = [];
  const leafParts = [];
  const leafPalette = [0xa94e2b, 0xc26a33, 0xd18f42, 0x7d7a3c, 0x9a3e28, 0xb35a30];
  function tree(x, z, scale) {
    const base = heightAt(x, z) - 0.05;
    const h = 2.5 * scale;
    trunkParts.push(cylinderBetween(
      new THREE.Vector3(x, base, z),
      new THREE.Vector3(x + (rand() - 0.5) * 0.3, base + h, z + (rand() - 0.5) * 0.3),
      0.24 * scale, 0.11 * scale, 0x4b3828, 0.05
    ));
    for (let b = 0; b < 3; b++) {
      const a = rand() * TAU;
      const start = new THREE.Vector3(x, base + h * (0.45 + b * 0.13), z);
      const end = new THREE.Vector3(
        x + Math.cos(a) * (0.8 + rand() * 0.5) * scale,
        start.y + (0.5 + rand() * 0.4) * scale,
        z + Math.sin(a) * (0.8 + rand() * 0.5) * scale
      );
      trunkParts.push(cylinderBetween(start, end, 0.10 * scale, 0.045 * scale, 0x53402e, 0.05, 4));
    }
    const blobs = 6 + Math.floor(rand() * 3);
    for (let i = 0; i < blobs; i++) {
      const a = rand() * TAU;
      const rr = (0.45 + rand() * 0.55) * scale;
      leafParts.push(part(new THREE.IcosahedronGeometry((0.65 + rand() * 0.4) * scale, 0), leafPalette[Math.floor(rand() * leafPalette.length)], {
        p: [
          x + Math.cos(a) * rr,
          base + h + (rand() - 0.3) * 0.9 * scale,
          z + Math.sin(a) * rr,
        ],
        r: [rand() * 0.8, rand() * TAU, rand() * 0.8],
        s: [1, 0.72 + rand() * 0.25, 1],
        variation: 0.09,
      }));
    }
  }
  tree(-5.1, 3.4, 1.35);
  tree(-7.6, -5.5, 1.1);
  tree(-6.4, 11.6, 0.95);
  tree(6.6, -7.4, 1.2);
  tree(7.6, 3.6, 1.0);
  tree(6.1, 12.8, 0.9);
  tree(-9.2, -14.0, 1.25);
  tree(-6.2, -10.2, 1.05);
  tree(5.4, -14.2, 1.1);
  tree(-8.8, 6.8, 0.95);
  tree(8.8, 0.4, 1.0);
  // 灯笼背后的深色树丛（给轮廓光/辉光一个暗背景；避开桥脚机位）
  tree(3.65, 4.95, 0.78);
  // 灌木
  for (const [x, z, s, hex] of [
    [-3.2, 5.2, 0.55, 0x697c43], [3.5, 10.4, 0.6, 0x7d8a48], [-4.0, -8.6, 0.7, 0x5f7440],
    [5.0, -1.2, 0.5, 0x6f7c44], [8.4, 7.5, 0.65, 0x8a7c42],
    [3.55, 4.75, 1.1, 0x46583a], [4.35, 5.3, 0.9, 0x594d36], [2.95, 5.55, 0.8, 0x4f6040],
  ]) {
    leafParts.push(part(new THREE.IcosahedronGeometry(s, 0), hex, {
      p: [x, heightAt(x, z) + s * 0.5, z], s: [1, 0.8, 1], variation: 0.08,
    }));
  }
  mesh(mergeGeos(trunkParts), matBark, { name: 'tree-trunks' });
  mesh(mergeGeos(leafParts), matLeaf, { name: 'tree-leaves' });

  // ---------- 草与花（实例化） ----------
  // 草簇：每实例 3 片交叉草叶（6 三角形），比单叶片更像草地
  const tuftPos = [];
  for (let b = 0; b < 3; b++) {
    const a = (b / 3) * TAU + 0.35;
    const dx = Math.cos(a);
    const dz = Math.sin(a);
    const px = -dz;
    const pz = dx;
    const h = 0.33 + b * 0.035;
    const baseW = 0.028;
    const topW = 0.009;
    const lean = 0.055;
    const v0 = [-px * baseW, 0, -pz * baseW];
    const v1 = [px * baseW, 0, pz * baseW];
    const v2 = [dx * lean + px * topW, h, dz * lean + pz * topW];
    const v3 = [dx * lean - px * topW, h, dz * lean - pz * topW];
    tuftPos.push(...v0, ...v1, ...v2, ...v0, ...v2, ...v3);
  }
  const bladeGeo = new THREE.BufferGeometry();
  bladeGeo.setAttribute('position', new THREE.Float32BufferAttribute(tuftPos, 3));
  bladeGeo.computeVertexNormals();
  const grassMat = new THREE.MeshStandardMaterial({
    color: 0xffffff, roughness: 1.0, metalness: 0.0, flatShading: true, side: THREE.DoubleSide,
  });
  grassMat.onBeforeCompile = (shader) => {
    shader.uniforms.uTime = uniforms.time;
    shader.uniforms.uWind = uniforms.wind;
    shader.vertexShader = 'uniform float uTime;\nuniform float uWind;\n' + shader.vertexShader;
    shader.vertexShader = shader.vertexShader.replace('#include <begin_vertex>', `#include <begin_vertex>
      #ifdef USE_INSTANCING
        float phase = instanceMatrix[3].x * 1.7 + instanceMatrix[3].z * 2.3;
        float sway = sin( uTime * 1.55 + phase ) * 0.085 * uWind;
        transformed.x += sway * position.y;
        transformed.z += sway * 0.45 * position.y;
      #endif
    `);
  };
  const grassCount = 2600;
  const grass = new THREE.InstancedMesh(bladeGeo, grassMat, grassCount);
  const dummy = new THREE.Object3D();
  const cGrass = new THREE.Color();
  let gi = 0;
  let guard = 0;
  while (gi < grassCount && guard < grassCount * 8) {
    guard++;
    const x = (rand() * 2 - 1) * 10.5;
    const z = -14 + rand() * 30;
    if (Math.abs(x) < 2.35) continue;
    if (Math.abs(x) < 3.2 && z > 4.5 && z < 9.2) continue; // 留出灯笼与踏脚石视野
    const y = heightAt(x, z);
    dummy.position.set(x, y - 0.02, z);
    dummy.rotation.y = rand() * TAU;
    const s = 0.6 + rand() * 0.7;
    dummy.scale.set(s, s * (0.75 + rand() * 0.6), s);
    dummy.updateMatrix();
    grass.setMatrixAt(gi, dummy.matrix);
    cGrass.setHSL(0.22 + rand() * 0.08, 0.34 + rand() * 0.2, 0.2 + rand() * 0.13);
    grass.setColorAt(gi, cGrass);
    gi++;
  }
  grass.count = gi;
  grass.castShadow = false;
  grass.receiveShadow = true;
  grass.name = 'grass';
  root.add(grass);

  const flowerGeo = new THREE.IcosahedronGeometry(0.045, 0);
  const flowerMat = stdMatNoRim({ color: 0xffffff, roughness: 1.0 });
  const flowers = new THREE.InstancedMesh(flowerGeo, flowerMat, 140);
  const petals = [0xf2e8c8, 0xe9b96b, 0xd97f86, 0xcfd9a8];
  for (let i = 0; i < 140; i++) {
    let x, z;
    do { x = (rand() * 2 - 1) * 9.5; z = -12 + rand() * 27; } while (Math.abs(x) < 2.5);
    const y = heightAt(x, z) + 0.24 + rand() * 0.18;
    dummy.position.set(x, y, z);
    dummy.rotation.set(rand(), rand() * TAU, rand());
    const s = 0.7 + rand() * 1.1;
    dummy.scale.set(s, s, s);
    dummy.updateMatrix();
    flowers.setMatrixAt(i, dummy.matrix);
    cGrass.set(petals[Math.floor(rand() * petals.length)]);
    flowers.setColorAt(i, cGrass);
  }
  flowers.castShadow = false;
  flowers.receiveShadow = false;
  root.add(flowers);

  // ---------- 灯笼柱 ----------
  const lampParts = [];
  const lampX = 3.25;
  const lampZ = 6.2;
  const lampBase = heightAt(lampX, lampZ);
  const lampTop = lampBase + 2.35;
  lampParts.push(part(new THREE.CylinderGeometry(0.075, 0.10, 2.35, 6), 0x5a402a, {
    p: [lampX, lampBase + 1.175, lampZ], variation: 0.04,
  }));
  lampParts.push(part(new THREE.BoxGeometry(0.8, 0.09, 0.09), 0x5a402a, {
    p: [lampX - 0.4, lampTop - 0.05, lampZ], variation: 0.04,
  }));
  lampParts.push(cylinderBetween(
    new THREE.Vector3(lampX, lampTop - 0.45, lampZ),
    new THREE.Vector3(lampX - 0.52, lampTop - 0.02, lampZ),
    0.035, 0.035, 0x4e3624, 0.03, 4
  ));
  mesh(mergeGeos(lampParts), matWood, { name: 'lamp-post' });

  const lantern = new THREE.Group();
  lantern.name = 'lantern';
  lantern.position.set(lampX - 0.78, lampTop - 0.10, lampZ);
  root.add(lantern);

  const lanternMat = stdMat({ color: 0x3d3228, roughness: 0.7, metalness: 0.25 });
  const glassMat = new THREE.MeshStandardMaterial({
    color: 0xffc978, emissive: 0xff9536, emissiveIntensity: 1.0,
    roughness: 0.35, metalness: 0.0, flatShading: true,
    transparent: true, opacity: 0.72, depthWrite: false,
  });
  glassMat.onBeforeCompile = rimPatch;

  const rope = new THREE.Mesh(new THREE.CylinderGeometry(0.014, 0.014, 0.22, 4), lanternMat);
  rope.position.y = -0.11;
  lantern.add(rope);
  const cap = new THREE.Mesh(new THREE.ConeGeometry(0.22, 0.12, 6), lanternMat);
  cap.position.y = -0.25;
  cap.castShadow = true;
  lantern.add(cap);
  const bottom = new THREE.Mesh(new THREE.CylinderGeometry(0.19, 0.16, 0.06, 6), lanternMat);
  bottom.position.y = -0.66;
  bottom.castShadow = true;
  lantern.add(bottom);
  const glass = new THREE.Mesh(new THREE.CylinderGeometry(0.145, 0.155, 0.34, 6), glassMat);
  glass.position.y = -0.48;
  glass.renderOrder = 3;
  lantern.add(glass);
  const coreMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
  coreMat.color.setRGB(2.3, 1.4, 0.5);
  const core = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.07, 0.20, 6), coreMat);
  core.position.y = -0.50;
  lantern.add(core);
  for (const a of [0, Math.PI / 2, Math.PI, Math.PI * 1.5]) {
    const bar = new THREE.Mesh(new THREE.BoxGeometry(0.022, 0.38, 0.022), lanternMat);
    bar.position.set(Math.cos(a) * 0.165, -0.47, Math.sin(a) * 0.165);
    bar.castShadow = true;
    lantern.add(bar);
  }
  const ring = new THREE.Mesh(new THREE.TorusGeometry(0.10, 0.016, 4, 10), lanternMat);
  ring.position.y = -0.16;
  ring.rotation.x = Math.PI / 2;
  lantern.add(ring);
  for (const y of [-0.31, -0.48, -0.65]) {
    const band = new THREE.Mesh(new THREE.TorusGeometry(0.158, 0.012, 4, 12), lanternMat);
    band.position.y = y;
    band.rotation.x = Math.PI / 2;
    lantern.add(band);
  }

  const lanternLight = new THREE.PointLight(0xffb45e, 7.0, 9.0, 2.0);
  lanternLight.position.set(0, -0.47, 0);
  lanternLight.castShadow = false;
  lantern.add(lanternLight);

  // ---------- 小旅人（原创角色） ----------
  const character = new THREE.Group();
  character.name = 'traveler';
  root.add(character);

  const skin = stdMat({ color: 0xe8bb8e, roughness: 0.85 });
  const coat = stdMat({ color: 0xd6a63f, roughness: 0.95 });
  const coatDark = stdMat({ color: 0x8d6c34, roughness: 0.95 });
  const scarf = stdMat({ color: 0x4f8f8a, roughness: 0.9 });
  const hatMat = stdMat({ color: 0x6d8a4f, roughness: 0.95 });
  const bootMat = stdMat({ color: 0x4a3a2c, roughness: 0.95 });
  const packMat = stdMat({ color: 0x9d5a3a, roughness: 0.95 });
  const eyeMat = new THREE.MeshBasicMaterial({ color: 0x2a211b });

  function addPart(parent, geo, mat, pos, rot = [0, 0, 0], scale = [1, 1, 1]) {
    const m = new THREE.Mesh(geo, mat);
    m.position.set(...pos);
    m.rotation.set(...rot);
    m.scale.set(...scale);
    m.castShadow = true;
    m.receiveShadow = true;
    parent.add(m);
    return m;
  }

  // 身体（斗篷）
  addPart(character, new THREE.CylinderGeometry(0.155, 0.24, 0.52, 7), coat, [0, 0.68, 0]);
  addPart(character, new THREE.CylinderGeometry(0.235, 0.26, 0.12, 7), coatDark, [0, 0.44, 0]);
  // 头
  addPart(character, new THREE.SphereGeometry(0.205, 10, 8), skin, [0, 1.04, 0]);
  // 围巾
  addPart(character, new THREE.CylinderGeometry(0.20, 0.22, 0.09, 8), scarf, [0, 0.87, 0]);
  addPart(character, new THREE.BoxGeometry(0.11, 0.25, 0.055), scarf, [0.13, 0.75, -0.13], [0.18, 0.2, 0.12]);
  // 草帽
  addPart(character, new THREE.CylinderGeometry(0.33, 0.33, 0.028, 9), hatMat, [0, 1.17, 0], [0, 0.12, 0]);
  addPart(character, new THREE.ConeGeometry(0.17, 0.16, 8), hatMat, [0, 1.26, 0], [0, 0.12, 0]);
  // 眼睛
  addPart(character, new THREE.SphereGeometry(0.024, 6, 5), eyeMat, [-0.066, 1.065, 0.188]);
  addPart(character, new THREE.SphereGeometry(0.024, 6, 5), eyeMat, [0.066, 1.065, 0.188]);
  // 背包
  addPart(character, new THREE.BoxGeometry(0.26, 0.30, 0.16), packMat, [0, 0.72, -0.21], [-0.06, 0, 0]);
  addPart(character, new THREE.BoxGeometry(0.05, 0.34, 0.02), coatDark, [-0.12, 0.75, 0.14], [0, 0, -0.28]);
  addPart(character, new THREE.BoxGeometry(0.05, 0.34, 0.02), coatDark, [0.12, 0.75, 0.14], [0, 0, 0.28]);

  // 手臂（枢轴在肩）
  function limb(x, y, len, mat, radius) {
    const pivot = new THREE.Group();
    pivot.position.set(x, y, 0);
    character.add(pivot);
    const meshL = new THREE.Mesh(new THREE.CylinderGeometry(radius, radius * 0.9, len, 5), mat);
    meshL.position.y = -len / 2;
    meshL.castShadow = true;
    pivot.add(meshL);
    return pivot;
  }
  const armL = limb(-0.235, 0.83, 0.34, coat, 0.055);
  const armR = limb(0.235, 0.83, 0.34, coat, 0.055);
  addPart(armL, new THREE.SphereGeometry(0.055, 6, 5), skin, [0, -0.36, 0]);
  addPart(armR, new THREE.SphereGeometry(0.055, 6, 5), skin, [0, -0.36, 0]);

  // 腿（枢轴在髋）
  const legL = new THREE.Group();
  const legR = new THREE.Group();
  legL.position.set(-0.10, 0.44, 0);
  legR.position.set(0.10, 0.44, 0);
  character.add(legL, legR);
  for (const [pivot, side] of [[legL, -1], [legR, 1]]) {
    const l = new THREE.Mesh(new THREE.CylinderGeometry(0.058, 0.05, 0.32, 5), bootMat);
    l.position.y = -0.16;
    l.castShadow = true;
    pivot.add(l);
    const b = new THREE.Mesh(new THREE.BoxGeometry(0.12, 0.09, 0.20), bootMat);
    b.position.set(0, -0.34, 0.035);
    b.castShadow = true;
    pivot.add(b);
  }

  // ---------- 尘埃 / 萤火 ----------
  const fireCount = 26;
  const firePos = new Float32Array(fireCount * 3);
  const firePhase = new Float32Array(fireCount);
  for (let i = 0; i < fireCount; i++) {
    const a = rand() * TAU;
    const rr = 1.2 + rand() * 4.8;
    firePos[i * 3] = Math.cos(a) * rr * 0.75 + 0.6;
    firePos[i * 3 + 1] = 0.5 + rand() * 2.4;
    firePos[i * 3 + 2] = 5.2 + Math.sin(a) * rr;
    firePhase[i] = rand() * TAU;
  }
  const fireGeo = new THREE.BufferGeometry();
  fireGeo.setAttribute('position', new THREE.BufferAttribute(firePos, 3));
  fireGeo.setAttribute('aPhase', new THREE.BufferAttribute(firePhase, 1));
  const fireMat = new THREE.ShaderMaterial({
    uniforms: { uTime: uniforms.time, uDpr: { value: 1 } },
    transparent: true,
    depthWrite: false,
    blending: THREE.AdditiveBlending,
    vertexShader: `
      attribute float aPhase;
      uniform float uTime, uDpr;
      varying float vA;
      void main() {
        vec3 p = position;
        p.x += sin( uTime * 0.55 + aPhase ) * 0.55;
        p.y += sin( uTime * 0.80 + aPhase * 1.7 ) * 0.26;
        p.z += cos( uTime * 0.42 + aPhase * 0.7 ) * 0.45;
        vec4 mv = modelViewMatrix * vec4( p, 1.0 );
        gl_Position = projectionMatrix * mv;
        gl_PointSize = ( 4.5 + 2.0 * sin( uTime * 1.3 + aPhase ) ) * uDpr * ( 26.0 / max( -mv.z, 1.0 ) );
        vA = 0.5 + 0.5 * sin( uTime * 1.1 + aPhase * 2.0 );
      }`,
    fragmentShader: `
      varying float vA;
      void main() {
        vec2 c = gl_PointCoord - 0.5;
        float d = length( c );
        float a = smoothstep( 0.5, 0.0, d ) * vA;
        if ( a < 0.01 ) discard;
        gl_FragColor = vec4( vec3( 2.1, 1.5, 0.7 ) * a, a );
      }`,
  });
  const fireflies = new THREE.Points(fireGeo, fireMat);
  fireflies.frustumCulled = false;
  fireflies.visible = false;
  root.add(fireflies);

  // ---------- 动画 ----------
  const stonePath = [0, 1, 2, 3, 4, 5, 4, 3, 2, 1];
  const characterHome = stones[2].clone();
  character.position.copy(characterHome);
  character.rotation.y = Math.PI * 0.5;

  function update(t, motion) {
    uniforms.time.value = t;
    uniforms.wind.value = motion ? 1 : 0;

    if (motion) {
      const seg = 0.95;
      const cycle = stonePath.length * seg;
      const phase = (t % cycle) / seg;
      const i = Math.floor(phase);
      const f = phase - i;
      const a = stones[stonePath[i]];
      const b = stones[stonePath[Math.min(stonePath.length - 1, i + 1)]];
      const e = f * f * (3 - 2 * f);
      const hop = Math.sin(Math.PI * f) * 0.30;
      character.position.set(lerp(a.x, b.x, e), a.y + hop, lerp(a.z, b.z, e));
      const dir = Math.atan2(b.x - a.x, b.z - a.z);
      character.rotation.y = dir;
      const gait = Math.sin(t * 12.0);
      legL.rotation.x = gait * 0.55;
      legR.rotation.x = -gait * 0.55;
      armL.rotation.x = -gait * 0.45;
      armR.rotation.x = gait * 0.45;
      character.rotation.z = Math.sin(t * 12.0) * 0.035;
      lantern.rotation.z = Math.sin(t * 1.25) * 0.075;
      lantern.rotation.x = Math.sin(t * 0.9 + 1.1) * 0.045;
    } else {
      character.position.copy(characterHome);
      character.rotation.set(0, Math.PI * 0.5, 0);
      legL.rotation.x = 0;
      legR.rotation.x = 0;
      armL.rotation.x = 0;
      armR.rotation.x = 0;
      lantern.rotation.set(0, 0, 0);
    }
    fireflies.visible = motion;
  }

  update(0, false);

  // ---------- 灯光联动 ----------
  const fogColor = new THREE.Color(0xa9c2cc);

  function setSun(on, dir, color) {
    waterUniforms.uSunOn.value = on ? 1 : 0;
    if (dir) {
      waterUniforms.uSunDir.value.copy(dir);
      skyUniforms.uSunDir.value.copy(dir);
    }
    if (color) {
      waterUniforms.uSunColor.value.copy(color);
      skyUniforms.uSunColor.value.copy(color);
    }
    skyUniforms.uSunGlow.value = on ? 1 : 0;
  }

  function setFog(on, density, color) {
    waterUniforms.uFogOn.value = on ? 1 : 0;
    waterUniforms.uFogDensity.value = density;
    fallUniforms.uFogOn.value = on ? 1 : 0;
    fallUniforms.uFogDensity.value = density;
    if (color) {
      waterUniforms.uFogColor.value.copy(color);
      fallUniforms.uFogColor.value.copy(color);
    }
  }

  function setSkyColors(zenith, horizon, ground) {
    skyUniforms.uZenith.value.copy(zenith);
    skyUniforms.uHorizon.value.copy(horizon);
    skyUniforms.uGround.value.copy(ground);
  }

  function setWaterColors(shallow, deep, skyTint, shoreTint) {
    waterUniforms.uShallow.value.copy(shallow);
    waterUniforms.uDeep.value.copy(deep);
    waterUniforms.uSky.value.copy(skyTint);
    if (shoreTint) waterUniforms.uShore.value.copy(shoreTint);
  }

  return {
    root,
    uniforms,
    sky,
    water,
    waterfall,
    lantern,
    lanternLight,
    character,
    fireflies,
    grass,
    stones,
    characterHome,
    update,
    setSun,
    setFog,
    setSkyColors,
    setWaterColors,
    fogColor,
  };
}
