import {
  DataTexture,
  DoubleSide,
  FrontSide,
  MeshStandardMaterial,
  MeshToonMaterial,
  NearestFilter,
  RGBAFormat,
} from 'three';
import { flowerPalette, leafPalette, mossTone, shade } from './color.js';

const gradientData = new Uint8Array([
  148, 148, 148, 255,
  198, 198, 198, 255,
  234, 234, 234, 255,
  255, 255, 255, 255,
]);
const gradientMap = new DataTexture(gradientData, 4, 1, RGBAFormat);
gradientMap.minFilter = NearestFilter;
gradientMap.magFilter = NearestFilter;
gradientMap.generateMipmaps = false;
gradientMap.needsUpdate = true;

const windMaterials = new Set();

const WIND_CHUNK = `
float ffHeight = clamp(position.y / max(uWindHeight, 0.001), 0.0, 1.0);
float ffWeight = pow(ffHeight, 1.55);
float ffPhase = uTime * 1.35 + position.x * 1.15 + position.z * 0.85;
transformed.x += (sin(ffPhase) * 0.16 + sin(ffPhase * 2.63 + 0.7) * 0.045) * uWindStrength * ffWeight;
transformed.z += (cos(ffPhase * 0.82 + 1.3) * 0.11) * uWindStrength * ffWeight;
transformed.y += sin(ffPhase * 1.17) * 0.022 * uWindStrength * ffWeight;
`;

const FLUTTER_CHUNK = `
float ffFlutter = sin(uTime * 4.2 + position.y * 7.0 + position.x * 3.4 + position.z * 2.1);
transformed.x += ffFlutter * 0.022 * uWindStrength * (0.35 + ffWeight * 0.65);
transformed.z += cos(uTime * 3.4 + position.x * 5.0 + position.z * 4.2) * 0.016 * uWindStrength;
`;

function addWind(material, { height = 2, wind = 0.5, flutter = false }) {
  const uniforms = {
    uTime: { value: 0 },
    uWindStrength: { value: Math.max(0, Math.min(2, wind)) },
    uWindHeight: { value: Math.max(0.2, height) },
  };
  material.userData.windUniforms = uniforms;
  material.onBeforeCompile = (shader) => {
    shader.uniforms.uTime = uniforms.uTime;
    shader.uniforms.uWindStrength = uniforms.uWindStrength;
    shader.uniforms.uWindHeight = uniforms.uWindHeight;
    shader.vertexShader = shader.vertexShader
      .replace(
        '#include <common>',
        '#include <common>\nuniform float uTime;\nuniform float uWindStrength;\nuniform float uWindHeight;'
      )
      .replace(
        '#include <begin_vertex>',
        `#include <begin_vertex>\n${WIND_CHUNK}${flutter ? FLUTTER_CHUNK : ''}`
      );
  };
  material.customProgramCacheKey = () => `ff-wind-v2-${flutter ? 'leaf' : 'solid'}`;
  windMaterials.add(material);
  return material;
}

function toon({ name, color, side = FrontSide, height, wind, flutter = false, windFactor = 1 }) {
  const material = new MeshToonMaterial({
    color,
    gradientMap,
    side,
  });
  material.name = name;
  material.userData.role = name;
  addWind(material, { height, wind: wind * windFactor, flutter });
  return material;
}

export function createMaterialSet(type, params) {
  const height = type === 'rock' ? Math.max(0.5, params.size) : params.height;
  const wind = Math.max(0, Math.min(1, params.wind ?? 0.5));
  const leaves = leafPalette(params.leafColor);
  const flowers = flowerPalette(params.flowerColor);
  const bark = params.barkColor || '#5b4636';
  const set = {};

  const leafMats = leaves.map((color, i) => toon({
    name: `Leaf_${'ABC'[i]}`,
    color,
    side: DoubleSide,
    height,
    wind,
    flutter: true,
    windFactor: 1.0,
  }));

  const flowerMats = flowers.slice(0, 2).map((color, i) => toon({
    name: i === 0 ? 'Flower_Petal' : 'Flower_Petal_B',
    color,
    side: DoubleSide,
    height,
    wind,
    flutter: true,
    windFactor: 0.8,
  }));

  const centerMat = toon({
    name: 'Flower_Center',
    color: shade(params.flowerColor, -0.16, 0.16, 0.06),
    side: DoubleSide,
    height,
    wind,
    flutter: false,
    windFactor: 0.75,
  });

  set.leafMats = leafMats;
  set.flowerMats = flowerMats;
  set.centerMat = centerMat;
  set.all = [...leafMats, ...flowerMats, centerMat];

  if (type === 'tree') {
    set.bark = toon({ name: 'Bark', color: bark, height, wind, windFactor: 0.6 });
    set.trunkMats = [set.bark];
  } else if (type === 'bamboo') {
    set.bark = toon({ name: 'Culm', color: shade(bark, 0.02), height, wind, windFactor: 0.72 });
    set.node = toon({ name: 'Node', color: shade(bark, -0.14, 0.03), height, wind, windFactor: 0.7 });
    set.trunkMats = [set.bark, set.node];
  } else if (type === 'bush') {
    set.bark = toon({ name: 'Stem', color: bark, height, wind, windFactor: 0.55 });
    set.trunkMats = [set.bark];
  } else if (type === 'rock') {
    set.rock = toon({ name: 'Rock', color: params.rockColor || '#7d817a', height: 1.2, wind: 0, windFactor: 0 });
    set.moss = toon({ name: 'Moss', color: mossTone(params.leafColor), height: 1.2, wind: 0, windFactor: 0 });
    set.snow = toon({ name: 'Snow', color: '#eef3ec', height: 1.2, wind: 0, windFactor: 0 });
    set.trunkMats = [set.rock, set.moss, set.snow];
  }

  set.all.push(...(set.trunkMats || []));
  if (set.node) set.all.push(set.node);
  set.all = [...new Set(set.all)];
  return set;
}

export function updateWind(time) {
  for (const material of windMaterials) {
    const uniforms = material.userData.windUniforms;
    if (uniforms) uniforms.uTime.value = time;
  }
}

export function disposeMaterialSet(set) {
  if (!set) return;
  for (const material of set.all || []) {
    windMaterials.delete(material);
    material.dispose();
  }
}

export function clearWindRegistry() {
  windMaterials.clear();
}

const exportCache = new WeakMap();

export function toExportMaterial(material) {
  if (exportCache.has(material)) return exportCache.get(material);
  const std = new MeshStandardMaterial({
    color: material.color ? material.color.clone() : 0xffffff,
    roughness: 0.86,
    metalness: 0.0,
    side: material.side,
    flatShading: true,
  });
  std.name = material.name || 'FoliagePart';
  std.userData.role = material.userData.role || std.name;
  exportCache.set(material, std);
  return std;
}

export function gradientMapTexture() {
  return gradientMap;
}
