import { BufferAttribute, BufferGeometry, Group, Mesh } from 'three';
import { GLTFExporter } from 'three/addons/exporters/GLTFExporter.js';
import { toExportMaterial } from './materials.js';
import { triangleCount } from './geometry.js';

function exportMeshes(source) {
  const out = [];
  source.traverse((obj) => {
    if (!obj.isMesh) return;
    if (obj.userData?.noExport) return;
    const pos = obj.geometry?.getAttribute('position');
    if (!pos || pos.count === 0) return;
    out.push(obj);
  });
  return out;
}

function mergeForExport(meshes) {
  const byMaterial = new Map();
  for (const mesh of meshes) {
    const material = toExportMaterial(mesh.material);
    if (!byMaterial.has(material)) byMaterial.set(material, []);
    byMaterial.get(material).push(mesh.geometry);
  }
  const materials = [...byMaterial.keys()];
  let totalCount = 0;
  for (const geoms of byMaterial.values()) {
    for (const geo of geoms) {
      const pos = geo.getIndex() ? geo.toNonIndexed().getAttribute('position') : geo.getAttribute('position');
      totalCount += pos.count;
    }
  }
  const positions = new Float32Array(totalCount * 3);
  const normals = new Float32Array(totalCount * 3);
  let vertexCursor = 0;
  let groupStart = 0;
  let materialIndex = 0;
  const geometry = new BufferGeometry();
  for (const [material, geoms] of byMaterial.entries()) {
    let count = 0;
    for (const src of geoms) {
      const geo = src.getIndex() ? src.toNonIndexed() : src;
      const pos = geo.getAttribute('position');
      const nor = geo.getAttribute('normal');
      positions.set(pos.array, vertexCursor * 3);
      if (nor) normals.set(nor.array, vertexCursor * 3);
      vertexCursor += pos.count;
      count += pos.count;
    }
    geometry.addGroup(groupStart, count, materialIndex);
    groupStart += count;
    materialIndex++;
  }
  geometry.setAttribute('position', new BufferAttribute(positions, 3));
  geometry.setAttribute('normal', new BufferAttribute(normals, 3));
  geometry.computeBoundingSphere();
  const mesh = new Mesh(geometry, materials);
  mesh.name = 'FoliageForge_Merged';
  return { mesh, materials };
}

export function buildExportRoot(source, mode = 'merged') {
  const meshes = exportMeshes(source);
  const root = new Group();
  root.name = `${source.name || 'FoliageForge'}_export`;
  if (mode === 'merged') {
    const { mesh } = mergeForExport(meshes);
    root.add(mesh);
    root.userData.exportMode = 'merged';
  } else {
    for (const mesh of meshes) {
      const material = toExportMaterial(mesh.material);
      const clone = new Mesh(mesh.geometry, material);
      clone.name = mesh.name;
      root.add(clone);
    }
    root.userData.exportMode = 'parts';
  }
  root.userData.sourceStats = {
    triangles: meshes.reduce((sum, m) => sum + triangleCount(m.geometry), 0),
    parts: meshes.length,
  };
  return root;
}

export async function exportGLB(source, mode = 'merged') {
  const root = buildExportRoot(source, mode);
  const exporter = new GLTFExporter();
  const buffer = await exporter.parseAsync(root, {
    binary: true,
    onlyVisible: true,
    trs: false,
    includeCustomExtensions: false,
  });
  return { buffer, root };
}

export function exportJSON(state) {
  const payload = {
    format: 'foliage-forge/v1',
    generator: 'Foliage Forge · 植造工坊 (clean-room)',
    type: state.type,
    preset: state.presetName || '自定义',
    seed: state.seed,
    lod: state.lod,
    params: { ...state.params },
    stats: state.stats || null,
    exportedAt: new Date().toISOString(),
  };
  return JSON.stringify(payload, null, 2);
}

export function download(data, filename, mime = 'application/octet-stream') {
  const blob = data instanceof Blob ? data : new Blob([data], { type: mime });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  link.style.display = 'none';
  document.body.appendChild(link);
  link.click();
  requestAnimationFrame(() => {
    link.remove();
    URL.revokeObjectURL(url);
  });
}
