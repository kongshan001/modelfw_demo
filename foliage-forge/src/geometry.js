import { ConvexGeometry } from 'three/addons/geometries/ConvexGeometry.js';
import {
  BufferAttribute,
  BufferGeometry,
  Matrix4,
  Quaternion,
  Vector3,
} from 'three';

const UP = new Vector3(0, 1, 0);

export function geometryFromPositions(positions, smoothNormals = false) {
  const geo = new BufferGeometry();
  geo.setAttribute('position', new BufferAttribute(new Float32Array(positions), 3));
  if (smoothNormals) {
    geo.computeVertexNormals();
  } else {
    geo.computeVertexNormals();
  }
  return geo;
}



/**
 * Append-only transformed triangle accumulator. Avoids one BufferGeometry
 * allocation per leaf card while keeping flat (non-indexed) normals.
 */
export function createAccumulator() {
  const positions = [];
  return {
    positions,
    add(geometry, matrix) {
      const arr = geometry.getAttribute('position').array;
      const e = matrix.elements;
      for (let i = 0; i < arr.length; i += 3) {
        const x = arr[i];
        const y = arr[i + 1];
        const z = arr[i + 2];
        positions.push(
          x * e[0] + y * e[4] + z * e[8] + e[12],
          x * e[1] + y * e[5] + z * e[9] + e[13],
          x * e[2] + y * e[6] + z * e[10] + e[14]
        );
      }
    },
    build() {
      if (positions.length === 0) return null;
      return geometryFromPositions(positions);
    },
    clear() {
      positions.length = 0;
    },
    get vertexCount() {
      return positions.length / 3;
    },
  };
}

export function mergeGeometries(geometries) {
  const usable = geometries.filter(Boolean);
  if (usable.length === 0) return null;
  let total = 0;
  for (const geo of usable) {
    if (geo.index) {
      const nonIndexed = geo.toNonIndexed();
      geo.copy(nonIndexed);
    }
    const pos = geo.getAttribute('position');
    if (!pos) continue;
    total += pos.count * 3;
  }
  if (total === 0) return null;
  const positions = new Float32Array(total);
  let cursor = 0;
  for (const geo of usable) {
    const pos = geo.getAttribute('position');
    if (!pos) continue;
    positions.set(pos.array, cursor);
    cursor += pos.array.length;
  }
  if (cursor !== total) {
    const trimmed = positions.slice(0, cursor);
    const out = new BufferGeometry();
    out.setAttribute('position', new BufferAttribute(trimmed, 3));
    out.computeVertexNormals();
    return out;
  }
  const out = new BufferGeometry();
  out.setAttribute('position', new BufferAttribute(positions, 3));
  out.computeVertexNormals();
  out.computeBoundingSphere();
  return out;
}

function ringBasis(tangent, previousNormal = null) {
  let normal;
  if (previousNormal) {
    normal = previousNormal.clone();
    normal.addScaledVector(tangent, -normal.dot(tangent));
    if (normal.lengthSq() < 1e-8) {
      normal = fallbackNormal(tangent);
    }
    normal.normalize();
  } else {
    normal = fallbackNormal(tangent);
  }
  const binormal = new Vector3().crossVectors(tangent, normal).normalize();
  return { normal, binormal };
}

function fallbackNormal(tangent) {
  const helper = Math.abs(tangent.dot(UP)) > 0.92 ? new Vector3(1, 0, 0) : UP;
  return new Vector3().crossVectors(tangent, helper).normalize();
}

/**
 * Low-poly tapered tube along a polyline. Triangles are non-indexed so flat
 * facet normals survive export and Godot import.
 */
export function tubeGeometry(points, radiusStart, radiusEnd, radialSegments = 6, options = {}) {
  if (points.length < 2) return new BufferGeometry();
  const radial = Math.max(3, Math.round(radialSegments));
  const tangents = [];
  for (let i = 0; i < points.length; i++) {
    const prev = points[Math.max(0, i - 1)];
    const next = points[Math.min(points.length - 1, i + 1)];
    const t = new Vector3().subVectors(next, prev);
    if (t.lengthSq() < 1e-9) t.set(0, 1, 0);
    tangents.push(t.normalize());
  }

  const rings = [];
  let prevNormal = null;
  const q = new Quaternion();
  for (let i = 0; i < points.length; i++) {
    if (i > 0) {
      q.setFromUnitVectors(tangents[i - 1], tangents[i]);
      if (prevNormal) prevNormal.applyQuaternion(q);
    }
    const basis = ringBasis(tangents[i], prevNormal);
    prevNormal = basis.normal;
    const t = i / (points.length - 1);
    const ease = Math.pow(t, options.taperPower ?? 0.82);
    const radius = radiusStart + (radiusEnd - radiusStart) * ease;
    const ring = [];
    for (let j = 0; j < radial; j++) {
      const a = (j / radial) * Math.PI * 2;
      ring.push(
        points[i].clone()
          .addScaledVector(basis.normal, Math.cos(a) * radius)
          .addScaledVector(basis.binormal, Math.sin(a) * radius)
      );
    }
    rings.push(ring);
  }

  const positions = [];
  const push = (v) => positions.push(v.x, v.y, v.z);
  for (let i = 0; i < rings.length - 1; i++) {
    for (let j = 0; j < radial; j++) {
      const j2 = (j + 1) % radial;
      const a = rings[i][j];
      const b = rings[i][j2];
      const c = rings[i + 1][j];
      const d = rings[i + 1][j2];
      push(a); push(b); push(c);
      push(b); push(d); push(c);
    }
  }

  if (options.capEnd !== false) {
    const tip = points[points.length - 1].clone()
      .addScaledVector(tangents[tangents.length - 1], Math.max(radiusEnd, 0.004) * 0.55);
    const last = rings[rings.length - 1];
    for (let j = 0; j < radial; j++) {
      push(last[j]); push(last[(j + 1) % radial]); push(tip);
    }
  }
  if (options.capStart) {
    const base = points[0].clone()
      .addScaledVector(tangents[0], -Math.max(radiusStart, 0.004) * 0.4);
    const first = rings[0];
    for (let j = 0; j < radial; j++) {
      push(first[(j + 1) % radial]); push(first[j]); push(base);
    }
  }

  return geometryFromPositions(positions);
}

/** Leaf card: pointed oval with a midrib fold, base at origin, grows +Y. */
export function leafGeometry(width = 0.3, length = 1, fold = 0.16, curve = 0.12) {
  const W = width;
  const L = length;
  const zAt = (t) => curve * L * t * t;
  const B = new Vector3(0, 0, 0);
  const M = new Vector3(0, 0.52 * L, zAt(0.52));
  const T = new Vector3(0, L, zAt(1));
  const L1 = new Vector3(-0.42 * W, 0.32 * L, zAt(0.32) + fold * W);
  const L2 = new Vector3(-0.29 * W, 0.73 * L, zAt(0.73) + fold * W * 0.65);
  const R1 = new Vector3(0.42 * W, 0.32 * L, zAt(0.32) + fold * W);
  const R2 = new Vector3(0.29 * W, 0.73 * L, zAt(0.73) + fold * W * 0.65);

  const positions = [];
  const tri = (a, b, c) => positions.push(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z);
  tri(B, M, L1);
  tri(M, L2, L1);
  tri(L2, M, T);
  tri(B, R1, M);
  tri(M, R1, R2);
  tri(R2, T, M);
  return geometryFromPositions(positions);
}

/** Tapered curved blade for grass / bamboo leaves, base at origin, grows +Y. */
export function bladeGeometry(width = 0.08, length = 1, segments = 4, bend = 0.35) {
  const segs = Math.max(2, Math.round(segments));
  const positions = [];
  const left = [];
  const right = [];
  for (let i = 0; i <= segs; i++) {
    const t = i / segs;
    const w = width * Math.pow(1 - t, 0.8);
    const x = bend * length * t * t;
    const z = bend * length * 0.18 * t * t;
    left.push(new Vector3(x - w * 0.5, t * length, z));
    right.push(new Vector3(x + w * 0.5, t * length, z));
  }
  const push = (v) => positions.push(v.x, v.y, v.z);
  for (let i = 0; i < segs; i++) {
    push(left[i]); push(right[i]); push(right[i + 1]);
    push(left[i]); push(right[i + 1]); push(left[i + 1]);
  }
  const tip = new Vector3(bend * length, length, bend * length * 0.18);
  push(left[segs]); push(right[segs]); push(tip);
  return geometryFromPositions(positions);
}

/** Irregular faceted boulder: convex hull of jittered belt/peak points. */
export function boulderGeometry(radius = 1, height = 1, cuts = 7, rng, anisotropy = 1) {
  const sectors = Math.max(5, Math.round(cuts));
  const points = [];
  const leanX = rng.range(-0.16, 0.16) * radius;
  const leanZ = rng.range(-0.16, 0.16) * radius;
  const add = (a, y, r) => {
    const t = Math.max(0, Math.min(1, y / Math.max(height, 0.001)));
    points.push(new Vector3(
      Math.cos(a) * r * anisotropy + leanX * t,
      Math.max(0, y),
      Math.sin(a) * r + leanZ * t
    ));
  };
  for (let i = 0; i < sectors; i++) {
    const a = (i / sectors) * Math.PI * 2 + rng.range(-0.18, 0.18);
    add(a, height * rng.range(0.18, 0.48), radius * rng.range(0.82, 1.12));
  }
  const upper = Math.max(3, Math.round(sectors * 0.72));
  for (let i = 0; i < upper; i++) {
    const a = (i / upper) * Math.PI * 2 + rng.range(-0.22, 0.22);
    add(a, height * rng.range(0.54, 0.82), radius * rng.range(0.52, 0.9));
  }
  const base = Math.max(3, Math.round(sectors * 0.6));
  for (let i = 0; i < base; i++) {
    const a = (i / base) * Math.PI * 2 + rng.range(-0.25, 0.25);
    add(a, height * rng.range(0.0, 0.055), radius * rng.range(0.48, 0.74));
  }
  for (let i = 0; i < 3; i++) {
    const a = rng.range(0, Math.PI * 2);
    add(a, height * rng.range(0.84, 1.0), radius * rng.range(0.1, 0.34));
  }
  const outliers = 2;
  for (let i = 0; i < outliers; i++) {
    const a = rng.range(0, Math.PI * 2);
    points.push(new Vector3(
      Math.cos(a) * radius * rng.range(0.9, 1.08) * anisotropy,
      height * rng.range(0.28, 0.68),
      Math.sin(a) * radius * rng.range(0.9, 1.08)
    ));
  }
  const geo = new ConvexGeometry(points);
  geo.computeBoundingBox();
  geo.translate(0, -geo.boundingBox.min.y, 0);
  geo.computeBoundingBox();
  geo.computeBoundingSphere();
  return geo;
}

function flipTriangle(positions, i) {
  for (let k = 0; k < 3; k++) {
    const tmp = positions[i + 3 + k];
    positions[i + 3 + k] = positions[i + 6 + k];
    positions[i + 6 + k] = tmp;
  }
}

export function orientTrianglesYUp(positions) {
  for (let i = 0; i < positions.length; i += 9) {
    const ax = positions[i + 3] - positions[i];
    const ay = positions[i + 4] - positions[i + 1];
    const az = positions[i + 5] - positions[i + 2];
    const bx = positions[i + 6] - positions[i];
    const by = positions[i + 7] - positions[i + 1];
    const bz = positions[i + 8] - positions[i + 2];
    const ny = az * bx - ax * bz;
    if (ny < 0) flipTriangle(positions, i);
  }
}

function orientTrianglesOutward(positions) {
  for (let i = 0; i < positions.length; i += 9) {
    const cx = (positions[i] + positions[i + 3] + positions[i + 6]) / 3;
    const cy = (positions[i + 1] + positions[i + 4] + positions[i + 7]) / 3;
    const cz = (positions[i + 2] + positions[i + 5] + positions[i + 8]) / 3;
    const ax = positions[i + 3] - positions[i];
    const ay = positions[i + 4] - positions[i + 1];
    const az = positions[i + 5] - positions[i + 2];
    const bx = positions[i + 6] - positions[i];
    const by = positions[i + 7] - positions[i + 1];
    const bz = positions[i + 8] - positions[i + 2];
    const nx = ay * bz - az * by;
    const ny = az * bx - ax * bz;
    const nz = ax * by - ay * bx;
    if (nx * cx + ny * cy + nz * cz < 0) flipTriangle(positions, i);
  }
}

/** Five/six-petal flat flower, faces +Y, centered at origin. */
export function starFlowerGeometry(size = 0.2, petals = 5) {
  const positions = [];
  const push = (v) => positions.push(v.x, v.y, v.z);
  for (let i = 0; i < petals; i++) {
    const a = (i / petals) * Math.PI * 2;
    const d = new Vector3(Math.cos(a), 0, Math.sin(a));
    const s = new Vector3(-Math.sin(a), 0, Math.cos(a));
    const inner = d.clone().multiplyScalar(size * 0.08);
    const outer = d.clone().multiplyScalar(size * 0.55);
    const innerL = inner.clone().addScaledVector(s, size * 0.055);
    const innerR = inner.clone().addScaledVector(s, -size * 0.055);
    const outerL = outer.clone().addScaledVector(s, size * 0.16);
    const outerR = outer.clone().addScaledVector(s, -size * 0.16);
    outerL.y += size * 0.1;
    outerR.y += size * 0.1;
    innerL.y += size * 0.03;
    innerR.y += size * 0.03;
    push(innerL); push(outerR); push(outerL);
    push(innerL); push(innerR); push(outerR);
  }
  orientTrianglesYUp(positions);
  return geometryFromPositions(positions);
}

export function flowerCenterGeometry(size = 0.2) {
  const positions = [];
  const ring = [];
  const n = 6;
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2;
    ring.push(new Vector3(Math.cos(a) * size * 0.12, size * 0.02, Math.sin(a) * size * 0.12));
  }
  const center = new Vector3(0, size * 0.085, 0);
  const push = (v) => positions.push(v.x, v.y, v.z);
  for (let i = 0; i < n; i++) {
    push(ring[i]); push(center); push(ring[(i + 1) % n]);
  }
  orientTrianglesYUp(positions);
  return geometryFromPositions(positions);
}

/** Hanging bell flower: rim at y=0, opens downward. Center geometry optional. */
export function bellFlowerGeometry(size = 0.22) {
  const positions = [];
  const push = (v) => positions.push(v.x, v.y, v.z);
  const radial = 5;
  const rings = [
    { y: 0.02, r: 0.08 },
    { y: -0.18, r: 0.17 },
    { y: -0.42, r: 0.24 },
    { y: -0.62, r: 0.1 },
  ];
  const ringPoints = rings.map((r) => {
    const pts = [];
    for (let j = 0; j < radial; j++) {
      const a = (j / radial) * Math.PI * 2;
      pts.push(new Vector3(Math.cos(a) * r.r * size, r.y * size, Math.sin(a) * r.r * size));
    }
    return pts;
  });
  for (let i = 0; i < ringPoints.length - 1; i++) {
    for (let j = 0; j < radial; j++) {
      const j2 = (j + 1) % radial;
      const a = ringPoints[i][j];
      const b = ringPoints[i][j2];
      const c = ringPoints[i + 1][j];
      const d = ringPoints[i + 1][j2];
      push(a); push(c); push(b);
      push(b); push(c); push(d);
    }
  }
  orientTrianglesOutward(positions);
  return geometryFromPositions(positions);
}

export function makeTransform(position, quaternion, scale = 1) {
  return new Matrix4().compose(position, quaternion, new Vector3(scale, scale, scale));
}

export function quaternionFromUp(direction, spin = 0) {
  const target = direction.clone().normalize();
  const q = new Quaternion().setFromUnitVectors(UP, target);
  if (spin) {
    const yaw = new Quaternion().setFromAxisAngle(target, spin);
    q.premultiply(yaw);
  }
  return q;
}

export function leafQuaternion(direction, spin = 0) {
  const y = direction.clone().normalize();
  const helper = Math.abs(y.y) > 0.96 ? new Vector3(1, 0, 0) : UP;
  let z = new Vector3().crossVectors(y, helper);
  if (z.lengthSq() < 1e-7) z = new Vector3(1, 0, 0);
  z.normalize();
  const x = new Vector3().crossVectors(y, z).normalize();
  z.crossVectors(x, y).normalize();
  const m = new Matrix4().makeBasis(x, y, z);
  const q = new Quaternion().setFromRotationMatrix(m);
  if (spin) {
    const yaw = new Quaternion().setFromAxisAngle(y, spin);
    q.premultiply(yaw);
  }
  return q;
}

export function triangleCount(geometry) {
  if (!geometry) return 0;
  const pos = geometry.getAttribute('position');
  if (!pos) return 0;
  return geometry.index ? geometry.index.count / 3 : pos.count / 3;
}
