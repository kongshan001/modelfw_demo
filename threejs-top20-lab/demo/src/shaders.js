// PRISM VESSEL — original fullscreen raymarch shaders.
// Clean-room implementation after the abstract idea of "smoke sealed in glass,
// black mirror room" (Top 19). No third-party shader code or assets.

export const fullscreenVert = /* glsl */ `
varying vec2 vUv;
void main() {
  vUv = uv;
  gl_Position = vec4(position.xy, 0.0, 1.0);
}
`;

export const sceneFrag = /* glsl */ `
precision highp float;

varying vec2 vUv;

uniform vec2 uResolution;
uniform float uTime;
uniform vec3 uCamPos;
uniform vec3 uCamRight;
uniform vec3 uCamUp;
uniform vec3 uCamFwd;
uniform float uTanHalfFov;
uniform float uAspect;

uniform sampler2D uNoise;
uniform vec3 uPointer;
uniform float uPointerStrength;
uniform float uDensity;
uniform float uFlow;
uniform float uRefraction;
uniform float uPalette;
uniform float uMaxSteps;
uniform float uSmokeSteps;
uniform float uReflSteps;


mat3 rotX(float a) { float c = cos(a), s = sin(a); return mat3(1.0, 0.0, 0.0, 0.0, c, s, 0.0, -s, c); }
mat3 rotY(float a) { float c = cos(a), s = sin(a); return mat3(c, 0.0, -s, 0.0, 1.0, 0.0, s, 0.0, c); }
mat3 rotZ(float a) { float c = cos(a), s = sin(a); return mat3(c, s, 0.0, -s, c, 0.0, 0.0, 0.0, 1.0); }

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

// ---------- primitives ----------
float sdRoundBox(vec3 p, vec3 b, float r) {
  vec3 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}
float sdTorusZ(vec3 p, float R, float r) {
  vec2 q = vec2(length(p.xy) - R, p.z);
  return length(q) - r;
}
float sdOcta(vec3 p) {
  p = abs(p);
  return (p.x + p.y + p.z - 1.0) * 0.57735027;
}
float sdHexPrism(vec3 p, vec2 h) {
  const vec3 k = vec3(-0.8660254, 0.5, 0.57735);
  p = abs(p);
  p.xy -= 2.0 * min(dot(k.xy, p.xy), 0.0) * k.xy;
  vec2 d = vec2(
    length(p.xy - vec2(clamp(p.x, -k.z * h.x, k.z * h.x), h.x)) * sign(p.y - h.x),
    p.z - h.y
  );
  return min(max(d.x, d.y), 0.0) + length(max(d, 0.0));
}

// ---------- vessels ----------
float vessel(vec3 p, float id) {
  if (id < 0.5) return 1e5;
  if (id < 1.5) {                       // crystal obelisk
    vec3 q = rotZ(0.20) * (p - vec3(-1.18, 0.76, 0.02));
    q /= vec3(0.44, 0.76, 0.44);
    return sdOcta(q) * 0.44;
  }
  if (id < 2.5) {                       // orb
    vec3 q = p - vec3(1.05, 0.40, 0.28);
    return length(q) - 0.40;
  }
  if (id < 3.5) {                       // standing ring
    vec3 q = rotX(-0.05) * rotY(0.10) * (p - vec3(0.12, 0.82, 0.0));
    return sdTorusZ(q, 0.60, 0.22);
  }
  if (id < 4.5) {                       // hex prism
    vec3 q = rotY(0.45) * rotX(1.5707963) * (p - vec3(-0.62, 0.17, 0.62));
    return sdHexPrism(q, vec2(0.30, 0.17));
  }
  if (id < 5.5) {                       // tall slab
    vec3 q = rotZ(-0.08) * (p - vec3(1.52, 0.62, -0.02));
    return sdRoundBox(q, vec3(0.15, 0.62, 0.28), 0.04);
  }
  return 1e5;
}

vec2 opU(vec2 a, vec2 b) { return (a.x < b.x) ? a : b; }

vec2 mapObjects(vec3 p) {
  vec2 res = vec2(1e5, -1.0);
  res = opU(res, vec2(vessel(p, 1.0), 1.0));
  res = opU(res, vec2(vessel(p, 2.0), 2.0));
  res = opU(res, vec2(vessel(p, 3.0), 3.0));
  res = opU(res, vec2(vessel(p, 4.0), 4.0));
  res = opU(res, vec2(vessel(p, 5.0), 5.0));
  return res;
}

vec3 calcNormal(vec3 p) {
  const vec2 e = vec2(0.0015, -0.0015);
  return normalize(
    e.xyy * mapObjects(p + e.xyy).x +
    e.yyx * mapObjects(p + e.yyx).x +
    e.yxy * mapObjects(p + e.yxy).x +
    e.xxx * mapObjects(p + e.xxx).x
  );
}

// ---------- environment ----------
vec3 env(vec3 rd) {
  float y = clamp(rd.y * 0.5 + 0.5, 0.0, 1.0);
  vec3 col = mix(vec3(0.0006, 0.0004, 0.0016), vec3(0.0022, 0.0012, 0.0055), y);

  vec3 back = normalize(vec3(0.0, 0.10, -1.0));
  col += vec3(0.010, 0.003, 0.020) * pow(max(dot(rd, back), 0.0), 9.0);

  vec3 left = normalize(vec3(-0.80, 0.28, 0.42));
  vec3 right = normalize(vec3(0.90, 0.16, 0.34));
  col += vec3(0.032, 0.008, 0.003) * pow(max(dot(rd, left), 0.0), 22.0);
  col += vec3(0.002, 0.010, 0.026) * pow(max(dot(rd, right), 0.0), 22.0);

  vec3 top = normalize(vec3(0.10, 0.98, 0.20));
  col += vec3(0.050, 0.044, 0.060) * pow(max(dot(rd, top), 0.0), 42.0) * 0.55;

  float az = atan(rd.x, -rd.z);
  float strip = smoothstep(0.10, 0.0, abs(az - 0.62)) + smoothstep(0.10, 0.0, abs(az + 0.52));
  col += vec3(0.030, 0.014, 0.055) * strip * smoothstep(-0.05, 0.45, rd.y);
  return col;
}

vec3 glassTint(float id) {
  if (id < 1.5) return vec3(0.95, 0.55, 1.00);
  if (id < 2.5) return vec3(0.45, 0.85, 1.00);
  if (id < 3.5) return vec3(1.00, 0.62, 0.35);
  if (id < 4.5) return vec3(1.00, 0.45, 0.85);
  if (id < 5.5) return vec3(0.50, 0.60, 1.00);
  return vec3(0.55, 0.55, 0.65);
}

vec3 paletteGlow() {
  if (uPalette > 1.5) return vec3(1.00, 0.30, 0.16);
  if (uPalette > 0.5) return vec3(0.20, 0.62, 1.00);
  return vec3(0.62, 0.22, 1.00);
}

// ---------- smoke ----------
vec3 smokeColor(float n, float d, float id) {
  vec3 deep = vec3(0.002, 0.006, 0.10);
  vec3 cool = vec3(0.10, 0.020, 0.68);
  vec3 hot = vec3(1.90, 0.36, 0.025);
  vec3 core = vec3(2.40, 1.00, 0.22);

  if (uPalette > 1.5) {
    deep = vec3(0.014, 0.001, 0.045);
    cool = vec3(0.65, 0.014, 0.16);
    hot = vec3(2.20, 0.72, 0.07);
    core = vec3(2.60, 1.60, 0.55);
  } else if (uPalette > 0.5) {
    deep = vec3(0.001, 0.010, 0.12);
    cool = vec3(0.020, 0.28, 0.90);
    hot = vec3(1.20, 1.55, 2.10);
    core = vec3(1.80, 2.30, 2.60);
  }

  vec3 col = mix(deep, cool, smoothstep(0.12, 0.80, n));
  col *= 0.35 + 0.65 * d;
  float warm = smoothstep(0.68, 0.92, n * 0.55 + d * 0.45);
  col += hot * pow(warm, 3.0) * 1.15;
  col += core * pow(warm, 8.0) * 1.9;

  float phase = 0.92 + 0.08 * sin(id * 1.9);
  return col * phase;
}

vec4 smokeSample(vec3 p, float id) {
  vec3 q = p;
  q.y -= uTime * uFlow * 0.11;

  vec2 d = q.xz - uPointer.xz;
  float rr = dot(d, d);
  float infl = uPointerStrength * exp(-rr * 1.7);
  float ang = infl * 2.6;
  float cs = cos(ang), sn = sin(ang);
  q.xz = mat2(cs, -sn, sn, cs) * d + uPointer.xz;
  q.xz += normalize(d + vec2(0.0001)) * infl * 0.32;
  q.xz += vec2(sin(q.y * 1.6 + uTime * 0.30), cos(q.y * 1.15 - uTime * 0.22)) * 0.075;

  float ribbonX = sin(q.y * 2.4 + uTime * 0.55 + q.z * 1.2) * 0.13;
  float ribbonZ = cos(q.y * 2.0 - uTime * 0.42 + q.x * 1.1) * 0.13;
  vec3 qr = q + vec3(ribbonX, 0.0, ribbonZ);

  vec2 uvA = qr.xz * 0.55 + vec2(0.0, -uTime * 0.016 * uFlow);
  vec4 a = texture2D(uNoise, uvA, 1.0);

  float swirl = sin(q.y * 1.9 + uTime * 0.32) * 0.5 + cos(q.x * 2.2 - uTime * 0.24) * 0.5;
  vec2 uvB = qr.xz * 1.05
    + vec2((a.a - 0.5) * 0.85, (a.r - 0.5) * 0.55)
    + vec2(swirl * 0.18, q.y * 0.28)
    + vec2(uTime * 0.024 * uFlow, uTime * 0.011 * uFlow);
  vec4 b = texture2D(uNoise, uvB, 1.0);

  vec2 uvC = qr.xy * 0.85 + vec2(-uTime * 0.018 * uFlow, uTime * 0.022 * uFlow);
  vec4 c = texture2D(uNoise, uvC, 1.0);

  float base = a.r * 0.60 + b.g * 0.25 + c.b * 0.15;
  float detail = b.b * 0.50 + c.a * 0.50;
  float shape = smoothstep(0.50, 0.64, base);
  float vein = pow(1.0 - abs(2.0 * (b.g * 0.60 + c.a * 0.40) - 1.0), 2.0);
  float dens = shape * (0.45 + 0.55 * vein) * (0.40 + 0.60 * detail) * 0.7;
  dens *= uDensity;
  dens *= 0.88 + 0.12 * sin(uTime * 0.8 + id * 1.7);
  return vec4(smokeColor(shape, detail, id), dens);
}

vec4 marchSmoke(vec3 ro, vec3 rd, float id, float jitter) {
  float t = 0.012 + jitter * 0.028;
  vec3 acc = vec3(0.0);
  float trans = 1.0;

  for (int i = 0; i < 24; i++) {
    if (i >= int(uSmokeSteps)) break;
    vec3 p = ro + rd * t;
    float sd = vessel(p, id);
    if (sd > -0.0012) break;
    float edge = smoothstep(0.0, 0.055, -sd);
    vec4 s = smokeSample(p, id);
    float dens = s.a * edge;
    if (dens > 0.004) {
      float a = 1.0 - exp(-dens * 0.40);
      acc += s.rgb * a * trans * 1.05;
      trans *= 1.0 - a * 0.45;
    }
    t += clamp(-sd * 0.55 + 0.028, 0.032, 0.10);
  }
  return vec4(acc, trans);
}

// ---------- surface shading ----------
vec3 shadeGlass(vec3 p, vec3 n, vec3 rd, float id) {
  vec3 tint = glassTint(id);
  float ndv = max(dot(n, -rd), 0.0);
  float fres = 0.035 + 0.965 * pow(1.0 - ndv, 5.0);

  vec3 refl = reflect(rd, n);
  vec3 envRefl = env(refl) * (0.55 + 0.45 * tint);

  vec3 refr = refract(rd, n, 1.0 / 1.46);
  if (dot(refr, refr) < 0.001) refr = refl;

  float jitter = hash12(gl_FragCoord.xy + fract(uTime) * 57.0);
  vec4 smoke = marchSmoke(p - n * 0.012, refr, id, jitter);

  float disp = uRefraction * 0.035;
  vec3 envT;
  if (uRefraction > 0.001) {
    envT.r = env(normalize(refr + n * disp)).r;
    envT.g = env(refr).g;
    envT.b = env(normalize(refr - n * disp)).b;
  } else {
    envT = env(refr);
  }

  vec3 trans = envT * tint * (0.15 + 0.30 * (1.0 - fres));
  vec3 glow = tint * 0.004 * (1.0 - fres);
  vec3 col = trans * smoke.a + smoke.rgb + glow + envRefl * fres;

  vec3 L = normalize(vec3(-0.45, 0.85, 0.55));
  vec3 H = normalize(L - rd);
  float spec = pow(max(dot(n, H), 0.0), 150.0);
  col += vec3(1.0, 0.90, 0.78) * spec * 0.70;

  float rim = pow(1.0 - ndv, 3.0);
  col += tint * rim * 0.34;
  col += vec3(0.42, 0.58, 1.00) * pow(1.0 - ndv, 5.0) * 0.42;
  col += vec3(1.00, 0.86, 0.72) * pow(1.0 - ndv, 10.0) * 0.16;
  return col;
}

// ---------- mirror floor ----------
vec3 shadeFloor(vec3 p, vec3 rd) {
  vec3 n = vec3(0.0, 1.0, 0.0);
  vec3 refl = reflect(rd, n);
  vec3 col = vec3(0.0);

  if (uReflSteps > 0.5) {
    float t = 0.035;
    float id = -1.0;
    for (int i = 0; i < 64; i++) {
      if (i >= int(uReflSteps)) break;
      vec3 q = p + refl * t;
      vec2 h = mapObjects(q);
      if (h.x < 0.0015) { id = h.y; break; }
      t += max(h.x * 0.8, 0.002);
      if (t > 14.0) break;
    }
    if (id > 0.5) {
      vec3 q = p + refl * t;
      vec4 s = smokeSample(q, id);
      vec3 tint = glassTint(id);
      col = s.rgb * s.a * 0.40 + tint * 0.010;
    } else {
      col = env(refl) * 0.22;
    }
  } else {
    col = env(refl) * 0.18;
  }

  float fres = 0.10 + 0.90 * pow(1.0 - max(dot(n, -rd), 0.0), 5.0);
  vec3 base = vec3(0.0014, 0.0011, 0.0024);
  col = mix(base, col, fres * 0.72);

  float ao = 0.0;
  ao += exp(-length(p.xz - vec2(-1.18, 0.02)) * 4.2) * 0.55;
  ao += exp(-length(p.xz - vec2(1.05, 0.28)) * 4.8) * 0.55;
  ao += exp(-length(p.xz - vec2(0.12, 0.00)) * 3.4) * 0.45;
  ao += exp(-length(p.xz - vec2(-0.62, 0.62)) * 5.0) * 0.42;
  ao += exp(-length(p.xz - vec2(1.52, -0.02)) * 4.6) * 0.42;
  col *= mix(1.0, 0.20, clamp(ao, 0.0, 0.85));

  float spill = exp(-length(p.xz - vec2(0.05, 0.18)) * 1.05);
  col += paletteGlow() * spill * 0.028;
  return col;
}

// ---------- primary march ----------
float marchObjects(vec3 ro, vec3 rd, out float id) {
  float t = 0.0;
  id = -1.0;
  for (int i = 0; i < 160; i++) {
    if (i >= int(uMaxSteps)) break;
    vec3 p = ro + rd * t;
    vec2 h = mapObjects(p);
    if (h.x < 0.0012) { id = h.y; return t; }
    t += max(h.x * 0.72, 0.0016);
    if (t > 18.0) break;
  }
  return -1.0;
}

void main() {
  vec2 uv = gl_FragCoord.xy / uResolution;
  vec2 ndc = uv * 2.0 - 1.0;

  vec3 rd = normalize(
    uCamFwd
    + uCamRight * (ndc.x * uAspect * uTanHalfFov)
    + uCamUp * (ndc.y * uTanHalfFov)
  );
  vec3 ro = uCamPos;
  ro.y = max(ro.y, 0.22);

  float id = -1.0;
  float tObj = marchObjects(ro, rd, id);
  float tFloor = (rd.y < -0.0001) ? (-ro.y) / rd.y : 1e9;

  vec3 col;
  if (tObj > 0.0 && tObj < tFloor) {
    vec3 p = ro + rd * tObj;
    vec3 n = calcNormal(p);
    col = shadeGlass(p, n, rd, id);
  } else if (tFloor < 1e8 && tFloor < 18.0) {
    col = shadeFloor(ro + rd * tFloor, rd);
  } else {
    col = env(rd);
  }

  // faint screen-space halo behind the still life
  vec2 sc = uv - vec2(0.5, 0.52);
  col += paletteGlow() * exp(-dot(sc, sc) * 9.0) * 0.004;

  gl_FragColor = vec4(max(col, 0.0), 1.0);
}
`;

export const brightFrag = /* glsl */ `
precision highp float;
varying vec2 vUv;
uniform sampler2D tSrc;
uniform float uThreshold;
void main() {
  vec3 c = texture2D(tSrc, vUv).rgb;
  float l = max(c.r, max(c.g, c.b));
  float k = smoothstep(uThreshold, uThreshold + 0.65, l);
  gl_FragColor = vec4(c * k, 1.0);
}
`;

export const blurFrag = /* glsl */ `
precision highp float;
varying vec2 vUv;
uniform sampler2D tSrc;
uniform vec2 uDir;
void main() {
  vec3 c = texture2D(tSrc, vUv).rgb * 0.227027;
  c += texture2D(tSrc, vUv + uDir * 1.3846154).rgb * 0.3162162;
  c += texture2D(tSrc, vUv - uDir * 1.3846154).rgb * 0.3162162;
  c += texture2D(tSrc, vUv + uDir * 3.2307692).rgb * 0.0702703;
  c += texture2D(tSrc, vUv - uDir * 3.2307692).rgb * 0.0702703;
  gl_FragColor = vec4(c, 1.0);
}
`;

export const compositeFrag = /* glsl */ `
precision highp float;
varying vec2 vUv;
uniform sampler2D tScene;
uniform sampler2D tBloom;
uniform float uBloom;
uniform float uExposure;
uniform float uTime;
uniform vec2 uResolution;

vec3 aces(vec3 x) {
  const float a = 2.51, b = 0.03, c = 2.43, d = 0.59, e = 0.14;
  return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}
float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}
vec3 toSRGB(vec3 c) {
  return mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c));
}
void main() {
  vec3 col = texture2D(tScene, vUv).rgb;
  vec3 bloom = texture2D(tBloom, vUv).rgb;
  col += bloom * uBloom;
  col *= uExposure;
  col = aces(col);

  vec2 q = vUv - 0.5;
  col *= 1.0 - dot(q, q) * 0.52;

  float g = hash12(gl_FragCoord.xy + fract(uTime) * 311.0);
  col += (g - 0.5) * 0.007;

  col = toSRGB(col);
  gl_FragColor = vec4(col, 1.0);
}
`;
