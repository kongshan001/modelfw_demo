import {
  Box3,
  Group,
  Matrix4,
  Mesh,
  Quaternion,
  Vector3,
} from 'three';
import {
  bladeGeometry,
  boulderGeometry,
  bellFlowerGeometry,
  flowerCenterGeometry,
  geometryFromPositions,
  leafGeometry,
  leafQuaternion,
  mergeGeometries,
  quaternionFromUp,
  starFlowerGeometry,
  tubeGeometry,
  createAccumulator,
} from './geometry.js';
import { createMaterialSet } from './materials.js';
import { PALETTES } from './color.js';
import { Rng, hashSeed, normalizeSeed } from './rng.js';

const UP = new Vector3(0, 1, 0);
const makeLeafBuckets = () => [createAccumulator(), createAccumulator(), createAccumulator()];
const makePetalBuckets = () => [createAccumulator(), createAccumulator()];
const DEG = Math.PI / 180;

export const CATEGORY_META = {
  tree: { label: '分枝树', short: '树', desc: '递归分枝 + 叶卡树冠' },
  bamboo: { label: '竹 / 草', short: '竹草', desc: '竹节或被风弯曲的草叶' },
  bush: { label: '灌木 / 花', short: '花灌', desc: '低矮枝丛 + 星花 / 绣球 / 铃花' },
  rock: { label: '岩石 / 地被', short: '岩', desc: '切面巨石 + 苔藓 / 积雪 / 地被' },
};

export const PRESETS = {
  tree: [
    {
      name: '春榉', seed: 10241,
      params: {
        height: 2.9, levels: 4, branchAngle: 36, bend: 0.38, thickness: 0.17,
        leafDensity: 0.84, leafSize: 0.2, leafColor: '#6f9e4c',
        flowerColor: '#f2a7c3', flowerAmount: 0, wind: 0.45,
        barkColor: '#5b4636', weep: 0,
      },
    },
    {
      name: '赤枫', seed: 7741,
      params: {
        height: 2.5, levels: 5, branchAngle: 48, bend: 0.52, thickness: 0.14,
        leafDensity: 0.72, leafSize: 0.16, leafColor: '#c46f4a',
        flowerColor: '#e8c95e', flowerAmount: 0.12, wind: 0.55,
        barkColor: '#4a3a32', weep: 0,
      },
    },
    {
      name: '垂柳', seed: 3307,
      params: {
        height: 3.3, levels: 4, branchAngle: 58, bend: 0.78, thickness: 0.13,
        leafDensity: 0.78, leafSize: 0.13, leafColor: '#9fbf63',
        flowerColor: '#dfe8b0', flowerAmount: 0, wind: 0.82,
        barkColor: '#5c5244', weep: 1,
      },
    },
  ],
  bamboo: [
    {
      name: '青玉竹', seed: 5219,
      params: {
        style: 'bamboo', height: 2.4, culms: 7, nodes: 6, thickness: 0.062,
        bend: 0.32, leafDensity: 0.82, leafSize: 0.18, leafColor: '#6f9e4c',
        flowerColor: '#d7cf9a', flowerAmount: 0.22, wind: 0.65,
        barkColor: '#7d9b52',
      },
    },
    {
      name: '芦雪', seed: 8623,
      params: {
        style: 'grass', height: 1.7, culms: 92, nodes: 6, thickness: 0.03,
        bend: 0.55, leafDensity: 0.9, leafSize: 0.22, leafColor: '#a9b47a',
        flowerColor: '#e8e2cc', flowerAmount: 0.8, wind: 0.85,
        barkColor: '#a8a06a',
      },
    },
    {
      name: '金穗芒', seed: 4439,
      params: {
        style: 'grass', height: 1.35, culms: 118, nodes: 6, thickness: 0.028,
        bend: 0.76, leafDensity: 0.86, leafSize: 0.18, leafColor: '#b39a58',
        flowerColor: '#e6c266', flowerAmount: 0.72, wind: 0.8,
        barkColor: '#9b8a55',
      },
    },
  ],
  bush: [
    {
      name: '绣球', seed: 6241,
      params: {
        height: 1.0, stems: 6, branchAngle: 42, bend: 0.3, thickness: 0.035,
        leafDensity: 0.9, leafSize: 0.13, leafColor: '#5e8f49',
        flowerColor: '#9fa8e8', flowerAmount: 0.82, flowerStyle: 'cluster',
        wind: 0.35, barkColor: '#5c4a35',
      },
    },
    {
      name: '野莓', seed: 3187,
      params: {
        height: 0.72, stems: 7, branchAngle: 52, bend: 0.34, thickness: 0.028,
        leafDensity: 0.94, leafSize: 0.115, leafColor: '#4f7d3a',
        flowerColor: '#f3efe2', flowerAmount: 0.9, flowerStyle: 'star',
        wind: 0.4, barkColor: '#6b5943',
      },
    },
    {
      name: '金铃', seed: 9053,
      params: {
        height: 1.25, stems: 5, branchAngle: 46, bend: 0.42, thickness: 0.034,
        leafDensity: 0.84, leafSize: 0.125, leafColor: '#638a44',
        flowerColor: '#e8bf4a', flowerAmount: 0.85, flowerStyle: 'bell',
        wind: 0.48, barkColor: '#514236',
      },
    },
  ],
  rock: [
    {
      name: '苔岩', seed: 7119,
      params: {
        size: 1.2, cuts: 7, moss: 0.82, snow: 0.04, rockColor: '#7d817a',
        groundCover: 0.68, leafSize: 0.1, leafColor: '#6f9a52',
        flowerColor: '#e9dd9a', flowerAmount: 0.2, wind: 0.25,
      },
    },
    {
      name: '雪冠石', seed: 2983,
      params: {
        size: 1.35, cuts: 8, moss: 0.14, snow: 0.86, rockColor: '#9aa0a2',
        groundCover: 0.3, leafSize: 0.09, leafColor: '#8aa58a',
        flowerColor: '#dfe8ee', flowerAmount: 0.1, wind: 0.2,
      },
    },
    {
      name: '裂岩', seed: 8377,
      params: {
        size: 1.02, cuts: 5, moss: 0.36, snow: 0, rockColor: '#8a6f58',
        groundCover: 0.82, leafSize: 0.105, leafColor: '#7d8f4c',
        flowerColor: '#e0b84d', flowerAmount: 0.42, wind: 0.3,
      },
    },
  ],
};

export const PARAM_SCHEMA = {
  tree: [
    { group: '结构', key: 'height', label: '高度', kind: 'range', min: 1.4, max: 4.2, step: 0.05, unit: 'm' },
    { group: '结构', key: 'levels', label: '分枝层级', kind: 'range', min: 2, max: 5, step: 1 },
    { group: '结构', key: 'branchAngle', label: '枝角', kind: 'range', min: 12, max: 72, step: 1, unit: '°' },
    { group: '结构', key: 'bend', label: '弯曲', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '结构', key: 'thickness', label: '粗细', kind: 'range', min: 0.06, max: 0.3, step: 0.005, unit: 'm' },
    { group: '叶片', key: 'leafDensity', label: '叶密度', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '叶片', key: 'leafSize', label: '叶大小', kind: 'range', min: 0.07, max: 0.3, step: 0.005, unit: 'm' },
    { group: '叶片', key: 'leafColor', label: '叶卡颜色', kind: 'color' },
    { group: '花果', key: 'flowerAmount', label: '花量', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '花果', key: 'flowerColor', label: '花色', kind: 'color' },
    { group: '动态', key: 'wind', label: '风动强度', kind: 'range', min: 0, max: 1, step: 0.01 },
  ],
  bamboo: [
    { group: '结构', key: 'style', label: '形态', kind: 'select', options: [['bamboo', '竹'], ['grass', '草']] },
    { group: '结构', key: 'height', label: '高度', kind: 'range', min: 0.7, max: 3.6, step: 0.05, unit: 'm' },
    { group: '结构', key: 'culms', label: '茎数 / 草叶数', kind: 'range', min: 3, max: 160, step: 1 },
    { group: '结构', key: 'nodes', label: '节数', kind: 'range', min: 3, max: 10, step: 1 },
    { group: '结构', key: 'thickness', label: '粗细', kind: 'range', min: 0.015, max: 0.12, step: 0.002, unit: 'm' },
    { group: '结构', key: 'bend', label: '弯曲', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '叶片', key: 'leafDensity', label: '叶密度', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '叶片', key: 'leafSize', label: '叶大小', kind: 'range', min: 0.06, max: 0.3, step: 0.005, unit: 'm' },
    { group: '叶片', key: 'leafColor', label: '叶卡颜色', kind: 'color' },
    { group: '花果', key: 'flowerAmount', label: '穗 / 花量', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '花果', key: 'flowerColor', label: '穗 / 花色', kind: 'color' },
    { group: '动态', key: 'wind', label: '风动强度', kind: 'range', min: 0, max: 1, step: 0.01 },
  ],
  bush: [
    { group: '结构', key: 'height', label: '高度', kind: 'range', min: 0.35, max: 2.2, step: 0.05, unit: 'm' },
    { group: '结构', key: 'stems', label: '主枝数', kind: 'range', min: 3, max: 9, step: 1 },
    { group: '结构', key: 'branchAngle', label: '枝角', kind: 'range', min: 15, max: 75, step: 1, unit: '°' },
    { group: '结构', key: 'bend', label: '弯曲', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '结构', key: 'thickness', label: '粗细', kind: 'range', min: 0.015, max: 0.09, step: 0.002, unit: 'm' },
    { group: '叶片', key: 'leafDensity', label: '叶密度', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '叶片', key: 'leafSize', label: '叶大小', kind: 'range', min: 0.05, max: 0.22, step: 0.005, unit: 'm' },
    { group: '叶片', key: 'leafColor', label: '叶卡颜色', kind: 'color' },
    { group: '花果', key: 'flowerStyle', label: '花型', kind: 'select', options: [['cluster', '绣球'], ['star', '星花'], ['bell', '铃花']] },
    { group: '花果', key: 'flowerAmount', label: '花量', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '花果', key: 'flowerColor', label: '花色', kind: 'color' },
    { group: '动态', key: 'wind', label: '风动强度', kind: 'range', min: 0, max: 1, step: 0.01 },
  ],
  rock: [
    { group: '岩石', key: 'size', label: '尺寸', kind: 'range', min: 0.45, max: 2.6, step: 0.05, unit: 'm' },
    { group: '岩石', key: 'cuts', label: '切面数', kind: 'range', min: 5, max: 11, step: 1 },
    { group: '岩石', key: 'moss', label: '苔藓', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '岩石', key: 'snow', label: '积雪', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '岩石', key: 'rockColor', label: '岩色', kind: 'color' },
    { group: '地被', key: 'groundCover', label: '地被密度', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '地被', key: 'leafSize', label: '地被叶大小', kind: 'range', min: 0.04, max: 0.2, step: 0.005, unit: 'm' },
    { group: '地被', key: 'leafColor', label: '地被颜色', kind: 'color' },
    { group: '地被', key: 'flowerAmount', label: '小花费', kind: 'range', min: 0, max: 1, step: 0.01 },
    { group: '地被', key: 'flowerColor', label: '小花色', kind: 'color' },
    { group: '动态', key: 'wind', label: '风动强度', kind: 'range', min: 0, max: 1, step: 0.01 },
  ],
};

const DEFAULTS = {
  tree: {
    height: 2.9, levels: 4, branchAngle: 36, bend: 0.38, thickness: 0.17,
    leafDensity: 0.84, leafSize: 0.2, leafColor: '#6f9e4c',
    flowerColor: '#f2a7c3', flowerAmount: 0, wind: 0.45,
    barkColor: '#5b4636', weep: 0,
  },
  bamboo: {
    style: 'bamboo', height: 2.4, culms: 7, nodes: 6, thickness: 0.062,
    bend: 0.32, leafDensity: 0.82, leafSize: 0.18, leafColor: '#6f9e4c',
    flowerColor: '#d7cf9a', flowerAmount: 0.22, wind: 0.65,
    barkColor: '#7d9b52',
  },
  bush: {
    height: 1.0, stems: 6, branchAngle: 42, bend: 0.3, thickness: 0.035,
    leafDensity: 0.9, leafSize: 0.13, leafColor: '#5e8f49',
    flowerColor: '#9fa8e8', flowerAmount: 0.82, flowerStyle: 'cluster',
    wind: 0.35, barkColor: '#5c4a35',
  },
  rock: {
    size: 1.2, cuts: 7, moss: 0.82, snow: 0.04, rockColor: '#7d817a',
    groundCover: 0.68, leafSize: 0.1, leafColor: '#6f9a52',
    flowerColor: '#e9dd9a', flowerAmount: 0.2, wind: 0.25,
  },
};

export function defaultParams(type) {
  return { ...DEFAULTS[type] };
}

export function getPreset(type, index) {
  const preset = PRESETS[type][index] || PRESETS[type][0];
  return {
    name: preset.name,
    seed: preset.seed,
    params: sanitizeParams(type, { ...DEFAULTS[type], ...preset.params }),
  };
}

export function sanitizeParams(type, raw) {
  const schema = PARAM_SCHEMA[type];
  const params = { ...DEFAULTS[type], ...(raw || {}) };
  for (const def of schema) {
    if (def.kind === 'range') {
      const n = Number(params[def.key]);
      params[def.key] = Number.isFinite(n) ? Math.min(def.max, Math.max(def.min, n)) : DEFAULTS[type][def.key];
      if (def.step >= 1) params[def.key] = Math.round(params[def.key]);
    } else if (def.kind === 'select') {
      const valid = def.options.map((o) => o[0]);
      if (!valid.includes(params[def.key])) params[def.key] = DEFAULTS[type][def.key];
    } else if (def.kind === 'color') {
      if (!/^#[0-9a-fA-F]{6}$/.test(String(params[def.key]))) {
        params[def.key] = DEFAULTS[type][def.key];
      }
    }
  }
  if (type === 'tree') params.weep = params.weep ? 1 : 0;
  return params;
}

export function randomizeSpec(type, seed) {
  const rng = new Rng(hashSeed(seed) ^ 0xa53c9e17);
  const leafColor = rng.pick(PALETTES.leaves);
  const flowerColor = rng.pick(PALETTES.flowers);
  const barkColor = rng.pick(PALETTES.barks);
  const params = { ...DEFAULTS[type] };
  params.leafColor = leafColor;
  params.flowerColor = flowerColor;
  params.barkColor = barkColor;
  params.leafDensity = rng.range(0.55, 1);
  params.flowerAmount = rng.chance(0.22) ? 0 : rng.range(0.35, 1);
  params.wind = rng.range(0.22, 0.9);

  if (type === 'tree') {
    params.height = rng.range(1.9, 3.8);
    params.levels = rng.int(3, 5);
    params.branchAngle = rng.range(24, 58);
    params.bend = rng.range(0.15, 0.82);
    params.thickness = rng.range(0.1, 0.24);
    params.leafSize = rng.range(0.12, 0.26);
    params.weep = rng.chance(0.16) ? 1 : 0;
    if (params.weep) {
      params.branchAngle = Math.max(params.branchAngle, 46);
      params.leafColor = rng.pick(['#9fbf63', '#88a878', '#b7c47a']);
    }
    params.barkColor = rng.pick(PALETTES.barks);
  } else if (type === 'bamboo') {
    params.style = rng.chance(0.55) ? 'bamboo' : 'grass';
    if (params.style === 'bamboo') {
      params.height = rng.range(1.5, 3.2);
      params.culms = rng.int(4, 12);
      params.nodes = rng.int(4, 8);
      params.thickness = rng.range(0.04, 0.09);
      params.bend = rng.range(0.15, 0.62);
      params.leafSize = rng.range(0.13, 0.24);
      params.flowerAmount = rng.chance(0.5) ? 0 : rng.range(0.15, 0.5);
      params.leafColor = rng.pick(['#6f9e4c', '#7fae5a', '#88a878', '#5d8e46']);
      params.barkColor = rng.pick(['#7d9b52', '#8aa55a', '#6f8f4a']);
    } else {
      params.height = rng.range(0.85, 2.1);
      params.culms = rng.int(62, 152);
      params.bend = rng.range(0.35, 0.9);
      params.leafSize = rng.range(0.12, 0.27);
      params.flowerAmount = rng.range(0.25, 0.95);
      params.leafColor = rng.pick(['#a9b47a', '#b39a58', '#8a9f5a', '#d0a24c', '#9bb35b']);
      params.flowerColor = rng.pick(['#e8e2cc', '#e6c266', '#d7c8a0', '#f0e6c8']);
    }
  } else if (type === 'bush') {
    params.height = rng.range(0.5, 1.8);
    params.stems = rng.int(4, 8);
    params.branchAngle = rng.range(22, 66);
    params.bend = rng.range(0.12, 0.62);
    params.thickness = rng.range(0.022, 0.06);
    params.leafSize = rng.range(0.08, 0.2);
    params.flowerStyle = rng.pick(['cluster', 'star', 'bell']);
    params.flowerAmount = rng.range(0.45, 1);
  } else if (type === 'rock') {
    params.size = rng.range(0.75, 2.1);
    params.cuts = rng.int(5, 10);
    params.moss = rng.range(0.08, 1);
    params.snow = rng.chance(0.4) ? rng.range(0.3, 0.95) : rng.range(0, 0.18);
    params.rockColor = rng.pick(PALETTES.rocks);
    params.groundCover = rng.range(0.25, 1);
    params.leafSize = rng.range(0.06, 0.16);
    params.flowerAmount = rng.chance(0.35) ? 0 : rng.range(0.15, 0.65);
    params.leafColor = rng.pick(PALETTES.leaves);
    params.flowerColor = rng.pick(PALETTES.flowers);
  }
  return { seed: normalizeSeed(seed), params: sanitizeParams(type, params), name: '随机' };
}

// ---------------------------------------------------------------------------
// building blocks

function addMesh(group, name, geometry, material, role, { cast = true, receive = true } = {}) {
  if (!geometry) return null;
  const pos = geometry.getAttribute('position');
  if (!pos || pos.count === 0) {
    geometry.dispose();
    return null;
  }
  const mesh = new Mesh(geometry, material);
  mesh.name = name;
  mesh.userData.part = role;
  mesh.castShadow = cast;
  mesh.receiveShadow = receive;
  group.add(mesh);
  return mesh;
}

function flushLeaves(group, materials, arrays, prefix = 'Leaves') {
  arrays.forEach((bucket, i) => {
    const merged = bucket.build ? bucket.build() : mergeGeometries(bucket);
    if (merged) addMesh(group, `${prefix}_${'ABC'[i]}`, merged, materials.leafMats[i], `${prefix.toLowerCase()}_${'abc'[i]}`);
    if (bucket.clear) bucket.clear();
    else for (const geo of bucket) geo.dispose();
  });
}

function flushFlowers(group, materials, petals, centers) {
  petals.forEach((bucket, i) => {
    const merged = bucket.build ? bucket.build() : mergeGeometries(bucket);
    if (merged) addMesh(group, `Flowers_${'AB'[i]}`, merged, materials.flowerMats[i], `flowers_${'ab'[i]}`);
    if (bucket.clear) bucket.clear();
    else for (const geo of bucket) geo.dispose();
  });
  const center = centers.build ? centers.build() : mergeGeometries(centers);
  if (center) addMesh(group, 'Flower_Centers', center, materials.centerMat, 'flower_centers');
  if (centers.clear) centers.clear();
  else for (const geo of centers) geo.dispose();
}

function perpendicular(dir) {
  const helper = Math.abs(dir.y) > 0.92 ? new Vector3(1, 0, 0) : UP;
  const out = new Vector3().crossVectors(dir, helper);
  if (out.lengthSq() < 1e-7) out.set(0, 0, 1);
  return out.normalize();
}

function triangleStats(group) {
  let triangles = 0;
  let meshes = 0;
  group.traverse((obj) => {
    if (!obj.isMesh) return;
    meshes++;
    const pos = obj.geometry.getAttribute('position');
    if (!pos) return;
    triangles += (obj.geometry.index ? obj.geometry.index.count : pos.count) / 3;
  });
  return { triangles: Math.round(triangles), meshes };
}


function normalizeHeight(group, materials, targetHeight) {
  if (!Number.isFinite(targetHeight) || targetHeight <= 0) return;
  group.updateMatrixWorld(true);
  const box = new Box3().setFromObject(group);
  const actual = box.getSize(new Vector3()).y;
  if (!(actual > 1e-4)) return;
  const k = targetHeight / actual;
  if (Math.abs(k - 1) > 0.01) {
    const scale = new Matrix4().makeScale(k, k, k);
    group.traverse((obj) => {
      if (obj.isMesh) obj.geometry.applyMatrix4(scale);
    });
  }
  for (const material of materials.all || []) {
    const uniforms = material.userData?.windUniforms;
    if (uniforms?.uWindHeight) uniforms.uWindHeight.value = targetHeight;
  }
}

function finalize(type, params, seed, lod, group, materials) {
  group.name = `FoliageForge_${type}_${seed}_LOD${lod}`;
  group.userData = {
    generator: 'Foliage Forge',
    type,
    seed,
    lod,
    params: { ...params },
  };
  const box = new Box3().setFromObject(group);
  const size = new Vector3();
  box.getSize(size);
  const stats = triangleStats(group);
  group.userData.bounds = {
    min: box.min.toArray(),
    max: box.max.toArray(),
    height: Number(size.y.toFixed(3)),
    width: Number(Math.max(size.x, size.z).toFixed(3)),
  };
  return { group, materials, stats, bounds: group.userData.bounds };
}

// ---------------------------------------------------------------------------
// tree

function buildTree(params, seed, lod) {
  const group = new Group();
  const materials = createMaterialSet('tree', params);
  const structRng = new Rng(hashSeed(seed) ^ 0x51ed270b);
  const detailRng = new Rng(hashSeed(seed) ^ 0x9e3779b9);
  const levels = Math.round(params.levels);
  const angle = params.branchAngle * DEG;
  const height = params.height;
  const bend = params.bend;
  const weep = params.weep ? 1 : 0;
  const radial = lod === 0 ? 6 : lod === 1 ? 5 : 4;
  const leafFactor = lod === 0 ? 1 : lod === 1 ? 0.55 : 0.22;
  const leafSizeFactor = lod === 0 ? 1 : lod === 1 ? 1.16 : 1.42;
  const flowerFactor = lod === 0 ? 1 : lod === 1 ? 0.5 : 0.16;
  const branchGeoms = Array.from({ length: levels }, () => []);
  const terminalTips = [];
  const midTips = [];

  function grow(start, initialDir, length, radius, depth) {
    const dir = initialDir.clone().normalize();
    const points = [start.clone()];
    const p = start.clone();
    let current = dir.clone();
    const steps = 4;
    for (let s = 0; s < steps; s++) {
      const wander = new Vector3(
        structRng.normal() * 0.14,
        structRng.normal() * 0.07,
        structRng.normal() * 0.14
      ).multiplyScalar(bend);
      current.add(wander);
      current.y += (weep ? -0.055 * (depth + 0.5) : 0.026) * (0.4 + bend);
      current.normalize();
      p.addScaledVector(current, length / steps);
      p.y = Math.max(p.y, 0.02);
      points.push(p.clone());
    }
    branchGeoms[depth].push(tubeGeometry(
      points,
      radius,
      radius * (depth === 0 ? 0.62 : 0.48),
      radial,
      { capStart: depth === 0 }
    ));
    const end = points[points.length - 1].clone();
    if (depth >= levels - 1) {
      terminalTips.push({ pos: end, dir: current.clone(), depth });
      return;
    }
    if (depth >= levels - 2) {
      midTips.push({ pos: end, dir: current.clone(), depth });
    }

    const perp = perpendicular(current);
    const childRadius = radius * 0.62;
    if (depth === 0) {
      // Monopodial trunk with staggered lateral tiers plus a leader. This
      // avoids the "candelabra" silhouette of a single symmetric fork.
      const tiers = levels >= 4 ? 3 : 2;
      for (let i = 0; i < tiers; i++) {
        const idx = Math.min(points.length - 1, 2 + i);
        const origin = points[idx].clone();
        const azimuth = (i / tiers) * Math.PI * 2 + structRng.range(-0.5, 0.5);
        const axis = perp.clone().applyAxisAngle(current, azimuth);
        const childDir = current.clone().applyAxisAngle(axis, angle * structRng.range(0.9, 1.18));
        childDir.y += weep ? -0.04 : 0.16;
        childDir.normalize();
        grow(
          origin,
          childDir,
          length * (0.92 - i * 0.17) * structRng.range(0.92, 1.06),
          childRadius * (1 - i * 0.08),
          1
        );
      }
      const leader = current.clone()
        .add(new Vector3(structRng.range(-0.09, 0.09), 0.24, structRng.range(-0.09, 0.09)))
        .normalize();
      grow(end, leader, length * 0.82, radius * 0.68, 1);
      return;
    }
    const count = structRng.chance(0.3) ? 3 : 2;
    const childLength = length * structRng.range(0.66, 0.78);
    for (let i = 0; i < count; i++) {
      const azimuth = (i / count) * Math.PI * 2 + structRng.range(-0.4, 0.4);
      const axis = perp.clone().applyAxisAngle(current, azimuth);
      const spread = angle * (i === 0 && count === 3 ? 0.55 : structRng.range(0.78, 1.2));
      const childDir = current.clone().applyAxisAngle(axis, spread);
      childDir.y += weep ? -0.12 : 0.2;
      childDir.normalize();
      grow(end, childDir, childLength, childRadius, depth + 1);
    }
  }

  const trunkDir = new Vector3(structRng.range(-0.05, 0.05), 1, structRng.range(-0.05, 0.05)).normalize();
  grow(new Vector3(0, 0, 0), trunkDir, height * 0.38, params.thickness, 0);

  branchGeoms.forEach((list, depth) => {
    const merged = mergeGeometries(list);
    if (merged) {
      addMesh(group, depth === 0 ? 'Trunk' : `Branch_L${depth}`, merged, materials.bark, `branch_${depth}`);
    }
    for (const geo of list) geo.dispose();
  });

  const baseLeaf = leafGeometry(0.55, 1, 0.13, 0.09);
  const basePetal = starFlowerGeometry(1, 5);
  const baseCenter = flowerCenterGeometry(1);
  const leafGeoms = makeLeafBuckets();
  const petalGeoms = makePetalBuckets();
  const centerGeoms = createAccumulator();
  const m = new Matrix4();
  const q = new Quaternion();
  const scaleVec = new Vector3();

  function addLeafCluster(tip, amountFactor) {
    const count = Math.round((12 + params.leafDensity * 22) * leafFactor * amountFactor);
    for (let i = 0; i < count; i++) {
      const leafDir = tip.dir.clone()
        .add(new Vector3(detailRng.normal(), detailRng.normal() * 0.55, detailRng.normal()).multiplyScalar(0.7))
        .add(new Vector3(0, weep ? -0.55 : 0.28, 0))
        .normalize();
      q.copy(leafQuaternion(leafDir, detailRng.range(0, Math.PI * 2)));
      const offset = new Vector3(detailRng.normal(), detailRng.normal(), detailRng.normal())
        .multiplyScalar(params.leafSize * 0.9);
      const pos = tip.pos.clone().add(offset);
      const scale = params.leafSize * leafSizeFactor * detailRng.range(0.66, 1.2);
      scaleVec.set(scale * detailRng.range(0.78, 1.25), scale, scale);
      m.compose(pos, q, scaleVec);
      leafGeoms[detailRng.int(0, 2)].add(baseLeaf, m);
      if (params.flowerAmount > 0 && detailRng.chance(0.1 * params.flowerAmount * flowerFactor)) {
        addFlower(tip.pos.clone().add(offset.multiplyScalar(0.6)), params.leafSize * 1.0);
      }
    }
  }

  function addFlower(pos, size) {
    const up = new Vector3(detailRng.range(-0.5, 0.5), 1, detailRng.range(-0.5, 0.5)).normalize();
    q.copy(quaternionFromUp(up, detailRng.range(0, Math.PI * 2)));
    const s = size * detailRng.range(0.8, 1.25);
    m.compose(pos, q, scaleVec.set(s, s, s));
    petalGeoms[detailRng.int(0, 1)].add(basePetal, m);
    centerGeoms.add(baseCenter, m);
  }

  for (const tip of terminalTips) addLeafCluster(tip, 1);
  for (const tip of midTips) addLeafCluster(tip, 0.45);
  if (params.flowerAmount > 0) {
    for (const tip of terminalTips) {
      if (!detailRng.chance(params.flowerAmount * 0.55 * flowerFactor)) continue;
      const n = detailRng.int(1, 3);
      for (let i = 0; i < n; i++) {
        addFlower(
          tip.pos.clone().add(new Vector3(
            detailRng.range(-1, 1) * params.leafSize,
            detailRng.range(0, 0.6) * params.leafSize,
            detailRng.range(-1, 1) * params.leafSize
          )),
          params.leafSize * 0.95
        );
      }
    }
  }

  flushLeaves(group, materials, leafGeoms);
  flushFlowers(group, materials, petalGeoms, centerGeoms);
  baseLeaf.dispose();
  basePetal.dispose();
  baseCenter.dispose();
  normalizeHeight(group, materials, params.height);
  return finalize('tree', params, seed, lod, group, materials);
}

// ---------------------------------------------------------------------------
// bamboo / grass

function buildBamboo(params, seed, lod) {
  const group = new Group();
  const materials = createMaterialSet('bamboo', params);
  const structRng = new Rng(hashSeed(seed) ^ 0x51ed270b);
  const detailRng = new Rng(hashSeed(seed) ^ 0x9e3779b9);
  const grass = params.style === 'grass';
  const radial = lod === 0 ? 5 : lod === 1 ? 4 : 3;
  const leafFactor = lod === 0 ? 1 : lod === 1 ? 0.5 : 0.18;
  const flowerFactor = lod === 0 ? 1 : lod === 1 ? 0.45 : 0.12;
  const leafGeoms = makeLeafBuckets();
  const petalGeoms = makePetalBuckets();
  const centerGeoms = createAccumulator();
  const culmGeoms = [];
  const nodeGeoms = [];
  const baseLeaf = bladeGeometry(0.16, 1, 4, grass ? 0.55 + params.bend * 1.05 : 0.28 + params.bend * 0.22);
  const baseGrain = leafGeometry(0.5, 1, 0.18, 0.18);
  const baseRosette = leafGeometry(0.62, 1, 0.09, 0.05);
  const leafCard = leafGeometry(0.38, 1, 0.1, 0.14);
  const basePetal = starFlowerGeometry(1, 4);
  const baseCenter = flowerCenterGeometry(1);
  const m = new Matrix4();
  const q = new Quaternion();
  const scaleVec = new Vector3();
  const leafSize = params.leafSize;
  const height = params.height;
  const windBend = params.bend;

  if (!grass) {
    const count = Math.round(params.culms);
    const spread = 0.2 + height * 0.13;
    const nodes = Math.round(params.nodes);
    const structures = [];
    for (let i = 0; i < count; i++) {
      const base = new Vector3(
        structRng.range(-spread, spread),
        0,
        structRng.range(-spread, spread)
      );
      const tiltDir = new Vector3(structRng.normal(), 0, structRng.normal()).normalize();
      const tilt = structRng.range(0.02, 0.16) + windBend * 0.04;
      const dir = UP.clone().addScaledVector(tiltDir, tilt).normalize();
      const h = height * structRng.range(0.66, 1.08);
      const bendDir = new Vector3(structRng.normal(), 0, structRng.normal()).normalize();
      const bendAmount = windBend * h * structRng.range(0.02, 0.08);
      const points = [];
      for (let n = 0; n <= nodes; n++) {
        const t = n / nodes;
        const p = base.clone().addScaledVector(dir, h * t);
        p.addScaledVector(bendDir, bendAmount * t * t);
        points.push(p);
      }
      const radius = params.thickness * 0.52 * structRng.range(0.82, 1.12);
      culmGeoms.push(tubeGeometry(points, radius, radius * 0.56, radial, { capStart: true }));
      for (let n = 1; n < nodes; n++) {
        const p = points[n];
        const tangent = points[n + 1].clone().sub(points[n - 1]).normalize();
        const ringPts = [p.clone().addScaledVector(tangent, -0.03), p.clone().addScaledVector(tangent, 0.03)];
        nodeGeoms.push(tubeGeometry(ringPts, radius * 1.24, radius * 1.24, Math.max(4, radial - 1), { capStart: true, capEnd: true }));
      }
      structures.push({ points, dir, h, radius });
    }

    for (const culm of structures) {
      const topIndex = culm.points.length - 1;
      const leafStart = Math.max(2, Math.round(nodes * 0.3));
      for (let n = leafStart; n < topIndex; n++) {
        const p = culm.points[n];
        const branches = Math.max(1, Math.round((lod === 2 ? 1 : 2) * detailRng.range(0.7, 1.3)));
        for (let b = 0; b < branches; b++) {
          const azimuth = (b / branches) * Math.PI * 2 + detailRng.range(-0.7, 0.7);
          const outward = new Vector3(
            Math.cos(azimuth),
            detailRng.range(-0.05, 0.22),
            Math.sin(azimuth)
          ).normalize();
          const branchLen = height * detailRng.range(0.05, 0.12) * (1 - (n / topIndex) * 0.3);
          const tip = p.clone().addScaledVector(outward, branchLen);
          culmGeoms.push(tubeGeometry(
            [p, tip],
            culm.radius * 0.2,
            culm.radius * 0.06,
            3,
            { capStart: true }
          ));
          const countLeaves = Math.round((3 + params.leafDensity * 5) * leafFactor);
          for (let k = 0; k < countLeaves; k++) {
            const leafDir = outward.clone()
              .add(new Vector3(detailRng.range(-0.8, 0.8), 0, detailRng.range(-0.8, 0.8)))
              .add(new Vector3(0, detailRng.range(-0.55, 0.12), 0))
              .normalize();
            q.copy(leafQuaternion(leafDir, detailRng.range(0, Math.PI * 2)));
            const pos = tip.clone().add(new Vector3(
              detailRng.range(-0.035, 0.035),
              detailRng.range(-0.02, 0.04),
              detailRng.range(-0.035, 0.035)
            ));
            const s = leafSize * detailRng.range(0.7, 1.15);
            scaleVec.set(s * detailRng.range(0.72, 1.0), s * detailRng.range(1.35, 1.8), s * 0.6);
            m.compose(pos, q, scaleVec);
            leafGeoms[detailRng.int(0, 2)].add(leafCard, m);
          }
        }
        if (detailRng.chance(0.55)) {
          const leafDir = new Vector3(
            detailRng.range(-0.8, 0.8),
            detailRng.range(-0.5, 0.15),
            detailRng.range(-0.8, 0.8)
          ).normalize();
          q.copy(leafQuaternion(leafDir, detailRng.range(0, Math.PI * 2)));
          const s = leafSize * detailRng.range(0.6, 1.0);
          scaleVec.set(s * 0.8, s * 1.5, s * 0.6);
          m.compose(p.clone(), q, scaleVec);
          leafGeoms[detailRng.int(0, 2)].add(leafCard, m);
        }
      }
      // crown leaves fan out from the tip
      const top = culm.points[topIndex];
      const crownCount = Math.round((5 + params.leafDensity * 10) * leafFactor);
      for (let k = 0; k < crownCount; k++) {
        const azimuth = (k / Math.max(1, crownCount)) * Math.PI * 2 + detailRng.range(-0.4, 0.4);
        const leafDir = new Vector3(Math.cos(azimuth), detailRng.range(-0.1, 0.55), Math.sin(azimuth)).normalize();
        q.copy(leafQuaternion(leafDir, detailRng.range(0, Math.PI * 2)));
        const pos = top.clone().add(new Vector3(
          detailRng.range(-0.05, 0.05), detailRng.range(-0.1, 0.02), detailRng.range(-0.05, 0.05)
        ));
        const s = leafSize * detailRng.range(0.65, 1.05);
        scaleVec.set(s * 0.85, s * detailRng.range(1.5, 2.0), s * 0.7);
        m.compose(pos, q, scaleVec);
        leafGeoms[detailRng.int(0, 2)].add(leafCard, m);
      }
      if (params.flowerAmount > 0 && detailRng.chance(params.flowerAmount * 0.85 * flowerFactor)) {
        const countGrains = Math.round((8 + params.flowerAmount * 12) * flowerFactor);
        for (let k = 0; k < countGrains; k++) {
          const az = detailRng.range(0, Math.PI * 2);
          const dir = new Vector3(Math.cos(az) * 0.8, detailRng.range(-0.65, 0.25), Math.sin(az) * 0.8).normalize();
          q.copy(leafQuaternion(dir, detailRng.range(0, Math.PI * 2)));
          const pos = top.clone().add(new Vector3(
            detailRng.range(-0.11, 0.11),
            detailRng.range(-0.1, 0.12),
            detailRng.range(-0.11, 0.11)
          ));
          const s = leafSize * detailRng.range(0.2, 0.34);
          scaleVec.set(s * 0.8, s * 1.55, s);
          m.compose(pos, q, scaleVec);
          petalGeoms[detailRng.int(0, 1)].add(baseGrain, m);
        }
      }
    }
  } else {
    const count = Math.round(params.culms);
    const spread = 0.24 + height * 0.4;
    const structures = [];
    for (let i = 0; i < count; i++) {
      const base = new Vector3(
        structRng.range(-spread, spread),
        0,
        structRng.range(-spread, spread)
      );
      const azimuth = structRng.range(0, Math.PI * 2);
      const tilt = structRng.range(0.07, 0.5);
      const dir = new Vector3(Math.cos(azimuth) * tilt, 1, Math.sin(azimuth) * tilt).normalize();
      const h = height * structRng.range(0.5, 1.08);
      structures.push({ base, dir, h, azimuth });
    }
    const bladeShare = Math.floor(count * leafFactor * 2.0);
    for (let i = 0; i < bladeShare; i++) {
      const b = structures[i % structures.length];
      q.copy(quaternionFromUp(b.dir, b.azimuth + detailRng.range(-0.6, 0.6)));
      const s = leafSize * detailRng.range(0.8, 1.35);
      scaleVec.set(s * 3.0, b.h, s * 3.0);
      m.compose(b.base.clone(), q, scaleVec);
      leafGeoms[detailRng.int(0, 2)].add(baseLeaf, m);
    }
    // broad basal rosette gives the clump a full silhouette
    const rosetteCount = Math.round((16 + params.leafDensity * 18) * leafFactor);
    for (let i = 0; i < rosetteCount; i++) {
      const az = detailRng.range(0, Math.PI * 2);
      const tilt = detailRng.range(0.55, 1.15);
      const dir = new Vector3(Math.cos(az) * Math.sin(tilt), Math.cos(tilt), Math.sin(az) * Math.sin(tilt)).normalize();
      q.copy(quaternionFromUp(dir, detailRng.range(0, Math.PI * 2)));
      const s = leafSize * detailRng.range(0.65, 1.15);
      const pos = new Vector3(Math.cos(az) * 0.06, 0.01, Math.sin(az) * 0.06);
      scaleVec.set(s * 3.2, s * detailRng.range(2.4, 4.2), s * 1.4);
      m.compose(pos, q, scaleVec);
      leafGeoms[detailRng.int(0, 2)].add(baseRosette, m);
    }
    // Dry stems give the grass clump a centre.
    const stemCount = Math.min(10, Math.round(count * 0.08));
    for (let i = 0; i < stemCount; i++) {
      const b = structures[i % structures.length];
      const p0 = b.base.clone();
      const p1 = p0.clone().addScaledVector(b.dir, b.h * 0.9);
      culmGeoms.push(tubeGeometry([p0, p1], 0.006, 0.003, 3, { capStart: true }));
    }
    const panicleCount = Math.round(count * params.flowerAmount * 0.2 * flowerFactor);
    for (let i = 0; i < panicleCount; i++) {
      const b = structures[detailRng.int(0, structures.length - 1)];
      const top = b.base.clone().addScaledVector(b.dir, b.h * detailRng.range(0.82, 1.0));
      culmGeoms.push(tubeGeometry(
        [b.base.clone(), top.clone()],
        0.004,
        0.0016,
        3,
        { capStart: true }
      ));
      const countGrains = detailRng.int(16, 24);
      for (let k = 0; k < countGrains; k++) {
        const az = detailRng.range(0, Math.PI * 2);
        const spread = detailRng.range(0.15, 0.85);
        const dir = new Vector3(
          Math.cos(az) * spread,
          detailRng.range(0.35, 1.0),
          Math.sin(az) * spread
        ).normalize();
        q.copy(leafQuaternion(dir, detailRng.range(0, Math.PI * 2)));
        const pos = top.clone().add(new Vector3(
          detailRng.range(-0.06, 0.06),
          detailRng.range(-0.02, 0.14),
          detailRng.range(-0.06, 0.06)
        ));
        const s = leafSize * detailRng.range(0.34, 0.55);
        scaleVec.set(s * 0.55, s * 1.9, s * 0.55);
        m.compose(pos, q, scaleVec);
        petalGeoms[detailRng.int(0, 1)].add(baseGrain, m);
      }
    }
  }

  const culmsMerged = mergeGeometries(culmGeoms);
  if (culmsMerged) addMesh(group, grass ? 'Grass_Stems' : 'Culms', culmsMerged, materials.bark, 'culms');
  for (const geo of culmGeoms) geo.dispose();
  const nodesMerged = mergeGeometries(nodeGeoms);
  if (nodesMerged) addMesh(group, 'Nodes', nodesMerged, materials.node, 'nodes');
  for (const geo of nodeGeoms) geo.dispose();

  flushLeaves(group, materials, leafGeoms);
  flushFlowers(group, materials, petalGeoms, centerGeoms);
  baseLeaf.dispose();
  baseGrain.dispose();
  baseRosette.dispose();
  leafCard.dispose();
  basePetal.dispose();
  baseCenter.dispose();
  normalizeHeight(group, materials, params.height);
  return finalize('bamboo', params, seed, lod, group, materials);
}

// ---------------------------------------------------------------------------
// bush

function buildBush(params, seed, lod) {
  const group = new Group();
  const materials = createMaterialSet('bush', params);
  const structRng = new Rng(hashSeed(seed) ^ 0x51ed270b);
  const detailRng = new Rng(hashSeed(seed) ^ 0x9e3779b9);
  const radial = lod === 0 ? 5 : lod === 1 ? 4 : 3;
  const leafFactor = lod === 0 ? 1 : lod === 1 ? 0.55 : 0.2;
  const flowerFactor = lod === 0 ? 1 : lod === 1 ? 0.5 : 0.12;
  const leafSize = params.leafSize;
  const stemGeoms = [];
  const leafGeoms = makeLeafBuckets();
  const petalGeoms = makePetalBuckets();
  const centerGeoms = createAccumulator();
  const flowerAnchors = [];
  const stemCount = Math.round(params.stems);
  const angle = params.branchAngle * DEG;
  const baseLeaf = leafGeometry(0.55, 1, 0.13, 0.09);
  const basePetal = starFlowerGeometry(1, 5);
  const baseCenter = flowerCenterGeometry(1);
  const baseBell = bellFlowerGeometry(1);
  const m = new Matrix4();
  const q = new Quaternion();
  const scaleVec = new Vector3();

  function stem(start, dir, length, radius, depth) {
    const points = [start.clone()];
    let current = dir.clone().normalize();
    const p = start.clone();
    const steps = 4;
    for (let s = 0; s < steps; s++) {
      current.add(new Vector3(
        structRng.normal() * 0.1,
        structRng.normal() * 0.05,
        structRng.normal() * 0.1
      ).multiplyScalar(params.bend));
      current.y += 0.035 * (0.4 + params.bend);
      current.normalize();
      p.addScaledVector(current, length / steps);
      p.y = Math.max(p.y, 0.015);
      points.push(p.clone());
    }
    stemGeoms.push(tubeGeometry(points, radius, radius * 0.45, radial, { capStart: depth === 0 }));
    if (depth === 0) {
      for (const t of [0.42, 0.68]) {
        const idx = Math.max(1, Math.min(points.length - 2, Math.round(t * (points.length - 1))));
        const origin = points[idx];
        const sideAz = structRng.range(0, Math.PI * 2);
        const side = new Vector3(Math.cos(sideAz), structRng.range(0.1, 0.4), Math.sin(sideAz)).normalize();
        stem(origin, side, length * structRng.range(0.34, 0.5), radius * 0.55, 1);
      }
    }
    flowerAnchors.push({ pos: points[points.length - 1].clone(), dir: current.clone(), depth });
    // leaves follow the upper stem
    const leafPoints = depth === 0 ? [points[1], points[2], points[3], points[4]] : [points[2], points[3], points[4]];
    for (const lp of leafPoints) {
      const count = Math.round((3 + params.leafDensity * 7) * leafFactor);
      for (let i = 0; i < count; i++) {
        const leafDir = new Vector3(
          detailRng.range(-1, 1),
          detailRng.range(-0.1, 0.8),
          detailRng.range(-1, 1)
        ).normalize();
        q.copy(leafQuaternion(leafDir, detailRng.range(0, Math.PI * 2)));
        const pos = lp.clone().add(new Vector3(
          detailRng.range(-1, 1),
          detailRng.range(-0.4, 0.6),
          detailRng.range(-1, 1)
        ).multiplyScalar(leafSize * 0.8));
        const s = leafSize * detailRng.range(0.75, 1.25);
        scaleVec.set(s * detailRng.range(0.8, 1.2), s, s);
        m.compose(pos, q, scaleVec);
        leafGeoms[detailRng.int(0, 2)].add(baseLeaf, m);
      }
    }
  }

  for (let i = 0; i < stemCount; i++) {
    const azimuth = (i / stemCount) * Math.PI * 2 + structRng.range(-0.35, 0.35);
    const tilt = angle * structRng.range(0.5, 1.0);
    const out = new Vector3(Math.cos(azimuth), 0, Math.sin(azimuth)).multiplyScalar(Math.sin(tilt));
    out.y = Math.cos(tilt);
    const start = new Vector3(
      structRng.range(-0.05, 0.05), 0, structRng.range(-0.05, 0.05)
    );
    stem(
      start,
      out.normalize(),
      params.height * structRng.range(0.58, 1.0),
      params.thickness * structRng.range(0.8, 1.1),
      0
    );
  }

  const stemsMerged = mergeGeometries(stemGeoms);
  if (stemsMerged) addMesh(group, 'Stems', stemsMerged, materials.bark, 'stems');
  for (const geo of stemGeoms) geo.dispose();

  function pushStar(pos, size, dirHint = null) {
    const up = dirHint
      ? dirHint.clone().normalize()
      : new Vector3(detailRng.range(-0.4, 0.4), 1, detailRng.range(-0.4, 0.4)).normalize();
    q.copy(quaternionFromUp(up, detailRng.range(0, Math.PI * 2)));
    const s = size * detailRng.range(0.82, 1.15);
    m.compose(pos, q, scaleVec.set(s, s, s));
    petalGeoms[detailRng.int(0, 1)].add(basePetal, m);
    centerGeoms.add(baseCenter, m);
  }

  function pushBell(pos, size, dirHint) {
    q.copy(quaternionFromUp(dirHint, detailRng.range(0, Math.PI * 2)));
    const s = size * detailRng.range(0.82, 1.18);
    m.compose(pos, q, scaleVec.set(s, s, s));
    petalGeoms[detailRng.int(0, 1)].add(baseBell, m);
    centerGeoms.add(baseCenter, new Matrix4().compose(
      pos.clone().addScaledVector(dirHint, -size * 0.28), q, scaleVec.set(s * 0.6, s * 0.6, s * 0.6)
    ));
  }

  const anchors = flowerAnchors.filter((a) => a.depth >= 0);
  const chosenCount = Math.ceil(anchors.length * (0.25 + params.flowerAmount * 0.75) * flowerFactor);
  for (let i = 0; i < chosenCount; i++) {
    const anchor = anchors[detailRng.int(0, anchors.length - 1)];
    if (params.flowerStyle === 'cluster') {
      const center = anchor.pos.clone().add(new Vector3(0, leafSize * 0.9, 0));
      const n = detailRng.int(7, 12);
      for (let k = 0; k < n; k++) {
        const az = detailRng.range(0, Math.PI * 2);
        const elev = detailRng.range(-0.3, 1);
        const off = new Vector3(Math.cos(az) * 0.7, elev * 0.8, Math.sin(az) * 0.7)
          .normalize()
          .multiplyScalar(leafSize * detailRng.range(0.6, 1.1));
        pushStar(center.clone().add(off), leafSize * 0.5, off.clone().normalize());
      }
    } else if (params.flowerStyle === 'bell') {
      const n = detailRng.int(3, 5);
      for (let k = 0; k < n; k++) {
        const pos = anchor.pos.clone().add(new Vector3(
          detailRng.range(-0.7, 0.7) * leafSize,
          -leafSize * detailRng.range(0.25, 0.9),
          detailRng.range(-0.7, 0.7) * leafSize
        ));
        pushBell(pos, leafSize * 0.95, anchor.dir.clone().add(new Vector3(0, 0.6, 0)).normalize());
      }
    } else {
      const n = detailRng.int(2, 4);
      for (let k = 0; k < n; k++) {
        const pos = anchor.pos.clone().add(new Vector3(
          detailRng.range(-0.7, 0.7) * leafSize,
          detailRng.range(0.1, 0.7) * leafSize,
          detailRng.range(-0.7, 0.7) * leafSize
        ));
        pushStar(pos, leafSize * 0.9);
      }
    }
  }

  flushLeaves(group, materials, leafGeoms);
  flushFlowers(group, materials, petalGeoms, centerGeoms);
  baseLeaf.dispose();
  basePetal.dispose();
  baseCenter.dispose();
  baseBell.dispose();
  normalizeHeight(group, materials, params.height);
  return finalize('bush', params, seed, lod, group, materials);
}

// ---------------------------------------------------------------------------
// rock / ground cover

function faceNormal(pos, i) {
  const ax = pos.getX(i + 1) - pos.getX(i);
  const ay = pos.getY(i + 1) - pos.getY(i);
  const az = pos.getZ(i + 1) - pos.getZ(i);
  const bx = pos.getX(i + 2) - pos.getX(i);
  const by = pos.getY(i + 2) - pos.getY(i);
  const bz = pos.getZ(i + 2) - pos.getZ(i);
  return new Vector3(
    ay * bz - az * by,
    az * bx - ax * bz,
    ax * by - ay * bx
  ).normalize();
}

function buildRock(params, seed, lod) {
  const group = new Group();
  const materials = createMaterialSet('rock', params);
  const structRng = new Rng(hashSeed(seed) ^ 0x51ed270b);
  const detailRng = new Rng(hashSeed(seed) ^ 0x9e3779b9);
  const leafFactor = lod === 0 ? 1 : lod === 1 ? 0.55 : 0.22;
  const flowerFactor = lod === 0 ? 1 : lod === 1 ? 0.5 : 0.12;
  const size = params.size;
  const rockRadius = size * 0.6;
  const rockHeight = size * 1.0;
  const anisotropy = structRng.range(0.86, 1.14);
  const rockGeo = boulderGeometry(rockRadius, rockHeight, params.cuts, structRng, anisotropy);
  addMesh(group, 'Rock', rockGeo, materials.rock, 'rock');

  const pos = rockGeo.getAttribute('position');
  const mossGeoms = [];
  const snowGeoms = [];
  const upFaces = [];
  const tempA = new Vector3();
  const tempB = new Vector3();
  const tempC = new Vector3();
  const centroid = new Vector3();

  for (let i = 0; i < pos.count; i += 3) {
    const normal = faceNormal(pos, i);
    if (normal.y <= 0.04) continue;
    tempA.set(pos.getX(i), pos.getY(i), pos.getZ(i));
    tempB.set(pos.getX(i + 1), pos.getY(i + 1), pos.getZ(i + 1));
    tempC.set(pos.getX(i + 2), pos.getY(i + 2), pos.getZ(i + 2));
    centroid.copy(tempA).add(tempB).add(tempC).multiplyScalar(1 / 3);
    if (normal.y > 0.26) {
      upFaces.push({ p: centroid.clone(), n: normal.clone() });
    }
    const snowChance = params.snow * (normal.y > 0.28 ? 1.0 : 0.12);
    const snowed = detailRng.chance(snowChance);
    if (snowed) {
      const off = normal.clone().multiplyScalar(0.008 + detailRng.range(0, 0.004));
      const arr = [];
      for (const v of [tempA, tempB, tempC]) {
        const out = v.clone().sub(centroid).multiplyScalar(0.985).add(centroid).add(off);
        arr.push(out.x, out.y, out.z);
      }
      snowGeoms.push(geometryFromPositions(arr));
      continue;
    }
    const mossChance = params.moss * (normal.y > 0.2 ? 0.95 : 0.45);
    if (!detailRng.chance(mossChance)) continue;
    if (detailRng.chance(params.moss * 0.35)) {
      const off = normal.clone().multiplyScalar(0.01 + detailRng.range(0, 0.004));
      const arr = [];
      for (const v of [tempA, tempB, tempC]) {
        const out = v.clone().sub(centroid).multiplyScalar(0.97).add(centroid).add(off);
        arr.push(out.x, out.y, out.z);
      }
      mossGeoms.push(geometryFromPositions(arr));
      continue;
    }
    const patchCount = detailRng.int(2, 4);
    for (let k = 0; k < patchCount; k++) {
      let w1 = detailRng.range(0.1, 0.62);
      let w2 = detailRng.range(0.1, 0.62);
      if (w1 + w2 > 0.9) {
        w1 *= 0.5;
        w2 *= 0.5;
      }
      const w3 = 1 - w1 - w2;
      const local = new Vector3()
        .addScaledVector(tempA, w1)
        .addScaledVector(tempB, w2)
        .addScaledVector(tempC, w3);
      const shrink = detailRng.range(0.6, 0.95);
      const off = normal.clone().multiplyScalar(0.009 + detailRng.range(0, 0.006));
      const arr = [];
      for (const v of [tempA, tempB, tempC]) {
        const out = v.clone().sub(local).multiplyScalar(shrink).add(local).add(off);
        arr.push(out.x, out.y, out.z);
      }
      mossGeoms.push(geometryFromPositions(arr));
    }
  }

  const mossMerged = mergeGeometries(mossGeoms);
  if (mossMerged) addMesh(group, 'Moss', mossMerged, materials.moss, 'moss', { cast: false });
  for (const g of mossGeoms) g.dispose();
  const snowMerged = mergeGeometries(snowGeoms);
  if (snowMerged) addMesh(group, 'Snow', snowMerged, materials.snow, 'snow', { cast: false });
  for (const g of snowGeoms) g.dispose();

  const baseLeaf = leafGeometry(0.55, 1, 0.12, 0.1);
  const baseBroad = leafGeometry(0.55, 1, 0.1, 0.08);
  const basePetal = starFlowerGeometry(1, 5);
  const baseCenter = flowerCenterGeometry(1);
  const leafGeoms = makeLeafBuckets();
  const petalGeoms = makePetalBuckets();
  const centerGeoms = createAccumulator();
  const m = new Matrix4();
  const q = new Quaternion();
  const scaleVec = new Vector3();

  // moss tufts anchored to real upward faces of the boulder
  const tuftGeoms = createAccumulator();
  const tuftCount = Math.round((4 + params.moss * 14) * leafFactor);
  for (let i = 0; i < tuftCount && upFaces.length > 0; i++) {
    const face = upFaces[detailRng.int(0, upFaces.length - 1)];
    const n = detailRng.int(2, 4);
    for (let k = 0; k < n; k++) {
      const leafDir = face.n.clone()
        .add(new Vector3(detailRng.range(-0.8, 0.8), detailRng.range(0.1, 0.6), detailRng.range(-0.8, 0.8)))
        .normalize();
      q.copy(leafQuaternion(leafDir, detailRng.range(0, Math.PI * 2)));
      const s = size * detailRng.range(0.03, 0.07);
      const pos2 = face.p.clone().add(new Vector3(
        detailRng.range(-0.05, 0.05), 0.006, detailRng.range(-0.05, 0.05)
      ));
      m.compose(pos2, q, scaleVec.set(s * 1.5, s * 2.1, s * 1.5));
      tuftGeoms.add(baseLeaf, m);
    }
  }
  const tuftMerged = tuftGeoms.build();
  if (tuftMerged) addMesh(group, 'Moss_Tufts', tuftMerged, materials.moss, 'moss_tufts', { cast: false });

  // ground cover ring: grass blades + broad rosette leaves
  const clumpCount = Math.round((8 + params.groundCover * 30) * leafFactor);
  for (let i = 0; i < clumpCount; i++) {
    const azimuth = detailRng.range(0, Math.PI * 2);
    const radius = size * detailRng.range(0.66, 1.45);
    const base = new Vector3(Math.cos(azimuth) * radius, 0, Math.sin(azimuth) * radius);
    const blades = detailRng.int(3, 5);
    for (let k = 0; k < blades; k++) {
      const dir = new Vector3(
        Math.cos(azimuth) * detailRng.range(0.15, 0.55) + detailRng.range(-0.25, 0.25),
        1,
        Math.sin(azimuth) * detailRng.range(0.15, 0.55) + detailRng.range(-0.25, 0.25)
      ).normalize();
      q.copy(quaternionFromUp(dir, detailRng.range(0, Math.PI * 2)));
      const s = params.leafSize * detailRng.range(0.7, 1.25);
      const pos2 = base.clone().add(new Vector3(detailRng.range(-0.07, 0.07), 0, detailRng.range(-0.07, 0.07)));
      scaleVec.set(s * 2.4, s * detailRng.range(2.4, 4.0), s * 2.4);
      m.compose(pos2, q, scaleVec);
      leafGeoms[detailRng.int(0, 2)].add(baseLeaf, m);
    }
    const broad = detailRng.int(1, 2);
    for (let k = 0; k < broad; k++) {
      const tilt = detailRng.range(0.55, 1.05);
      const az2 = azimuth + detailRng.range(-0.45, 0.45);
      const dir = new Vector3(
        Math.cos(az2) * Math.sin(tilt),
        Math.cos(tilt),
        Math.sin(az2) * Math.sin(tilt)
      ).normalize();
      q.copy(quaternionFromUp(dir, detailRng.range(0, Math.PI * 2)));
      const s = params.leafSize * detailRng.range(1.0, 1.8);
      const pos2 = base.clone().add(new Vector3(detailRng.range(-0.06, 0.06), 0.015, detailRng.range(-0.06, 0.06)));
      scaleVec.set(s * 2.2, s * 2.1, s * 1.5);
      m.compose(pos2, q, scaleVec);
      leafGeoms[detailRng.int(0, 2)].add(baseBroad, m);
    }
  }

  const flowerCount = Math.round(params.groundCover * params.flowerAmount * 24 * flowerFactor);
  for (let i = 0; i < flowerCount; i++) {
    const azimuth = detailRng.range(0, Math.PI * 2);
    const radius = size * detailRng.range(0.7, 1.42);
    const pos2 = new Vector3(
      Math.cos(azimuth) * radius,
      params.leafSize * detailRng.range(1.8, 3.2),
      Math.sin(azimuth) * radius
    );
    const up = new Vector3(detailRng.range(-0.5, 0.5), 1, detailRng.range(-0.5, 0.5)).normalize();
    q.copy(quaternionFromUp(up, detailRng.range(0, Math.PI * 2)));
    const s = params.leafSize * detailRng.range(0.55, 0.9);
    m.compose(pos2, q, scaleVec.set(s, s, s));
    petalGeoms[detailRng.int(0, 1)].add(basePetal, m);
    centerGeoms.add(baseCenter, m);
  }

  if (lod < 2) {
    const pebbleGeoms = [];
    const n = detailRng.int(2, 4);
    for (let i = 0; i < n; i++) {
      const a = detailRng.range(0, Math.PI * 2);
      const r = size * detailRng.range(1.12, 1.65);
      const pebble = boulderGeometry(
        size * detailRng.range(0.07, 0.13),
        size * detailRng.range(0.06, 0.11),
        detailRng.int(4, 6),
        detailRng,
        1
      );
      pebble.translate(Math.cos(a) * r, 0, Math.sin(a) * r);
      pebbleGeoms.push(pebble);
    }
    const pebbles = mergeGeometries(pebbleGeoms);
    if (pebbles) addMesh(group, 'Pebbles', pebbles, materials.rock, 'pebbles');
    for (const g of pebbleGeoms) g.dispose();
  }

  flushLeaves(group, materials, leafGeoms, 'GroundCover');
  flushFlowers(group, materials, petalGeoms, centerGeoms);
  baseLeaf.dispose();
  baseBroad.dispose();
  basePetal.dispose();
  baseCenter.dispose();
  normalizeHeight(group, materials, params.size);
  return finalize('rock', params, seed, lod, group, materials);
}

// ---------------------------------------------------------------------------
export function buildPlant(type, rawParams, rawSeed, lod = 0) {
  const params = sanitizeParams(type, rawParams);
  const seed = normalizeSeed(rawSeed);
  const level = Math.max(0, Math.min(2, Math.round(lod)));
  if (type === 'tree') return buildTree(params, seed, level);
  if (type === 'bamboo') return buildBamboo(params, seed, level);
  if (type === 'bush') return buildBush(params, seed, level);
  return buildRock(params, seed, level);
}

export function describePlant(type, params, seed) {
  return `${CATEGORY_META[type].label} · seed ${normalizeSeed(seed)} · ${params.leafColor}`;
}
