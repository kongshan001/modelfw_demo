#!/usr/bin/env python3
"""Generate a tiny valid GLB cube for the three.js blind-test probe."""
import json, struct
from pathlib import Path

positions = [
    (-0.5, -0.5, -0.5), (0.5, -0.5, -0.5), (0.5, 0.5, -0.5), (-0.5, 0.5, -0.5),
    (-0.5, -0.5, 0.5), (0.5, -0.5, 0.5), (0.5, 0.5, 0.5), (-0.5, 0.5, 0.5),
]
# Per-vertex normal = normalized position (adequate for a lit probe).
normals = []
for x, y, z in positions:
    l = (x*x + y*y + z*z) ** 0.5
    normals.append((x/l, y/l, z/l))
indices = [
    0, 2, 1, 0, 3, 2,       # back -Z
    4, 5, 6, 4, 6, 7,       # front +Z
    0, 4, 7, 0, 7, 3,       # left -X
    1, 2, 6, 1, 6, 5,       # right +X
    0, 1, 5, 0, 5, 4,       # bottom -Y
    3, 7, 6, 3, 6, 2,       # top +Y
]
pos_bytes = b''.join(struct.pack('<3f', *p) for p in positions)
nor_bytes = b''.join(struct.pack('<3f', *n) for n in normals)
idx_bytes = b''.join(struct.pack('<H', i) for i in indices)
bin_blob = pos_bytes + nor_bytes + idx_bytes
assert len(pos_bytes) == 96 and len(nor_bytes) == 96 and len(idx_bytes) == 72

gltf = {
    "asset": {"version": "2.0", "generator": "skill-router-probe"},
    "scene": 0,
    "scenes": [{"nodes": [0]}],
    "nodes": [{"mesh": 0, "name": "ProbeCube"}],
    "meshes": [{
        "name": "ProbeCubeMesh",
        "primitives": [{
            "attributes": {"POSITION": 0, "NORMAL": 1},
            "indices": 2, "material": 0, "mode": 4,
        }],
    }],
    "materials": [{
        "name": "ProbeMaterial",
        "pbrMetallicRoughness": {
            "baseColorFactor": [0.35, 0.78, 0.62, 1.0],
            "metallicFactor": 0.1,
            "roughnessFactor": 0.55,
        },
    }],
    "accessors": [
        {"bufferView": 0, "componentType": 5126, "count": 8, "type": "VEC3",
         "min": [-0.5, -0.5, -0.5], "max": [0.5, 0.5, 0.5]},
        {"bufferView": 1, "componentType": 5126, "count": 8, "type": "VEC3"},
        {"bufferView": 2, "componentType": 5123, "count": 36, "type": "SCALAR"},
    ],
    "bufferViews": [
        {"buffer": 0, "byteOffset": 0, "byteLength": 96, "target": 34962},
        {"buffer": 0, "byteOffset": 96, "byteLength": 96, "target": 34962},
        {"buffer": 0, "byteOffset": 192, "byteLength": 72, "target": 34963},
    ],
    "buffers": [{"byteLength": len(bin_blob)}],
}

json_blob = json.dumps(gltf, separators=(',', ':')).encode('utf-8')
json_blob += b' ' * ((4 - len(json_blob) % 4) % 4)
bin_blob += b'\x00' * ((4 - len(bin_blob) % 4) % 4)
total = 12 + 8 + len(json_blob) + 8 + len(bin_blob)
out = bytearray()
out += struct.pack('<III', 0x46546C67, 2, total)
out += struct.pack('<II', len(json_blob), 0x4E4F534A) + json_blob
out += struct.pack('<II', len(bin_blob), 0x004E4942) + bin_blob

target = Path(__file__).resolve().parent / 'assets' / 'probe-cube.glb'
target.parent.mkdir(parents=True, exist_ok=True)
target.write_bytes(out)
print(f'wrote {target} ({len(out)} bytes)')
