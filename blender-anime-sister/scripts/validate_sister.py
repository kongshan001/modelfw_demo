"""Acceptance checks for 小铃 / Xiaoling: GLB round-trip + scene + deliverables.

  /Applications/Blender.app/Contents/MacOS/Blender -b -P scripts/validate_sister.py

Checks: GLB JSON contract, Blender 3.4.1 re-import (bones, meshes, skin weights,
images, action), bounds, textures, renders & turntable media, README links.
Writes logs/validation.json, prints one PASS/FAIL line per check and ends with
`SISTER_VALIDATE_OK checks=N failures=0` (exit 1 on any failure).
"""

import json
import os
import re
import struct
import sys

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GLB = os.path.join(ROOT, 'xiaoling.glb')
BLEND = os.path.join(ROOT, 'xiaoling.blend')
R = os.path.join(ROOT, 'renders')
TEX = os.path.join(ROOT, 'textures')
LOGS = os.path.join(ROOT, 'logs')

CHECKS = []


def check(name, ok, detail=''):
    CHECKS.append({'name': name, 'ok': bool(ok), 'detail': str(detail)})
    print('%s  %s  %s' % ('PASS' if ok else 'FAIL', name, detail))


def read_glb_json(path):
    with open(path, 'rb') as f:
        data = f.read()
    magic, version, length = struct.unpack('<4sII', data[:12])
    assert magic == b'glTF' and version == 2
    off = 12
    while off < length:
        clen, ctype = struct.unpack('<II', data[off:off + 8])
        chunk = data[off + 8: off + 8 + clen]
        if ctype == 0x4E4F534A:
            return json.loads(chunk.decode('utf-8'))
        off += 8 + clen + ((4 - clen % 4) % 4)
    raise RuntimeError('no JSON chunk')


# ── 1) GLB binary contract (no importer involved) ───────────────────────────
gj = read_glb_json(GLB)
glb_bytes = os.path.getsize(GLB)
mats = gj.get('materials', [])
images = gj.get('images', [])
textures = gj.get('textures', [])
anims = gj.get('animations', [])
skins = gj.get('skins', [])
nodes = gj.get('nodes', [])
meshes = gj.get('meshes', [])
check('glb.magic_v2', True, '%d B' % glb_bytes)
check('glb.meshes', len(meshes) == 2,
      [m.get('name') for m in meshes])
prims = sum(len(m.get('primitives', [])) for m in meshes)
check('glb.primitives', prims >= 20, prims)
check('glb.materials', len(mats) >= 20, len(mats))
check('glb.images_embedded', len(images) == 5 and all(
    'bufferView' in i for i in images),
    [i.get('name') for i in images])
check('glb.textures', len(textures) >= 5, len(textures))
tex_mats = sum(1 for m in mats
               if 'baseColorTexture' in m.get('pbrMetallicRoughness', {}))
check('glb.materials_with_texture', tex_mats >= 5, tex_mats)
skins_joints = len(skins[0]['joints']) if skins else 0
check('glb.skin_joints', 16 <= skins_joints <= 24 and len(skins) == 1,
      skins_joints)
check('glb.animations', len(anims) == 1 and anims[0].get('name') == 'Idle',
      [a.get('name') for a in anims])
anim = anims[0] if anims else {'channels': [], 'samplers': []}
check('glb.anim_channels', len(anim.get('channels', [])) >= 10,
      len(anim.get('channels', [])))
acc = gj.get('accessors', [])
in_acc = [acc[s['input']] for s in anim.get('samplers', [])]
dur = max((a.get('max', [0])[0] for a in in_acc), default=0)
check('glb.anim_duration', 1.95 <= dur <= 2.05, '%.3f s' % dur)
check('glb.anim_starts_at_zero', all(a.get('min', [0])[0] <= 1e-4
                                     for a in in_acc), 'min=%.4f' % min(
    a.get('min', [0])[0] for a in in_acc))
# triangle count from primitives
glb_tris = 0
glb_verts = 0
for m in meshes:
    for p in m['primitives']:
        glb_verts += acc[p['attributes']['POSITION']]['count']
        glb_tris += acc[p['indices']]['count'] // 3
check('glb.triangles', glb_tris >= 150000, '%d (char+outline)' % glb_tris)
check('glb.uvs', all('TEXCOORD_0' in p['attributes'] for m in meshes
                     for p in m['primitives']), 'all primitives have UV')
check('glb.normals', all('NORMAL' in p['attributes'] for m in meshes
                         for p in m['primitives']), 'all primitives have normals')
check('glb.skin_attrs', all('JOINTS_0' in p['attributes'] and
                            'WEIGHTS_0' in p['attributes']
                            for m in meshes for p in m['primitives']),
      'all primitives skinned')

# ── 2) Blender 3.4.1 re-import ──────────────────────────────────────────────
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=GLB)
objs = list(bpy.context.scene.objects)
imp_meshes = [o for o in objs if o.type == 'MESH']
arms = [o for o in objs if o.type == 'ARMATURE']
check('reimport.version', bpy.app.version_string.startswith('3.4'),
      bpy.app.version_string)
check('reimport.armature', len(arms) == 1 and len(arms[0].data.bones) == 22,
      '%d bones' % (len(arms[0].data.bones) if arms else 0))
deform_names = {b.name for b in arms[0].data.bones} if arms else set()
imp_tris = 0
imp_verts = 0
min_wsum = 1.0
max_inf = 0
bad_uv = 0
mins = [1e9] * 3
maxs = [-1e9] * 3
for o in imp_meshes:
    me = o.data
    imp_tris += sum(len(p.vertices) - 2 for p in me.polygons)
    imp_verts += len(me.vertices)
    if not me.uv_layers:
        bad_uv += 1
    gnames = [g.name for g in o.vertex_groups]
    for v in me.vertices:
        tot = sum(g.weight for g in v.groups
                  if g.group < len(gnames) and gnames[g.group] in deform_names)
        if tot < 0.995:
            mins[0] = min(mins[0], tot)
            min_wsum = min(min_wsum, tot)
        max_inf = max(max_inf, len(v.groups))
    for v in me.vertices:
        w = o.matrix_world @ v.co
        for k in range(3):
            mins[k] = min(mins[k], w[k])
            maxs[k] = max(maxs[k], w[k])
check('reimport.meshes', len(imp_meshes) == 2,
      [(o.name, len(o.data.polygons)) for o in imp_meshes])
check('reimport.triangles_match', abs(imp_tris - glb_tris) <= 4,
      'imp=%d glb=%d' % (imp_tris, glb_tris))
check('reimport.uv_layers', bad_uv == 0 and all(m.data.uv_layers for m in imp_meshes),
      [len(m.data.uv_layers) for m in imp_meshes])
check('reimport.weights_cover_all', min_wsum >= 0.995,
      'min_sum=%.4f max_inf=%d' % (min_wsum, max_inf))
height = maxs[2] - mins[2]
width = maxs[0] - mins[0]
depth = maxs[1] - mins[1]
check('reimport.bounds_height', 1.38 <= maxs[2] <= 1.50 and abs(mins[2]) < 0.02,
      'z=[%.3f, %.3f] height=%.3f m' % (mins[2], maxs[2], height))
check('reimport.bounds_width_depth', 0.55 <= width <= 0.70 and
      0.30 <= depth <= 0.50, 'w=%.3f d=%.3f' % (width, depth))
imp_imgs = [i for i in bpy.data.images if i.size[0] > 0 and i.name != 'Render Result']
check('reimport.images', len(imp_imgs) == 5,
      [(i.name, tuple(i.size)) for i in imp_imgs])
imp_acts = list(bpy.data.actions)
idle_ok = any('Idle' in a.name for a in imp_acts)
frame_span = 0
if imp_acts:
    fr = imp_acts[0].frame_range
    frame_span = fr[1] - fr[0]
check('reimport.idle_action', idle_ok, [a.name for a in imp_acts])
check('reimport.idle_span_frames', abs(frame_span - 48) <= 1,
      '%s frames @ %d fps' % (frame_span, bpy.context.scene.render.fps))
# animated channel must actually move (sampled pose delta)
arm = arms[0] if arms else None
moved = 0.0
if arm and imp_acts:
    arm.animation_data_create()
    arm.animation_data.action = imp_acts[0]
    sc = bpy.context.scene
    sc.frame_set(12)
    bpy.context.view_layer.update()
    p1 = {pb.name: (pb.matrix @ Vector((0, 0, 0))).copy()
          for pb in arm.pose.bones}
    sc.frame_set(36)
    bpy.context.view_layer.update()
    for pb in arm.pose.bones:
        moved = max(moved, (pb.matrix.translation - p1[pb.name]).length)
check('reimport.idle_moves_bones', moved > 0.003, 'max delta %.4f m' % moved)

# ── 3) project files / textures / renders / media ───────────────────────────
check('files.blend', os.path.exists(BLEND) and os.path.getsize(BLEND) > 5e6,
      '%d B' % os.path.getsize(BLEND))
tex_files = sorted(f for f in os.listdir(TEX) if f.startswith('T_') and
                   f.endswith('.png'))
check('files.textures', len(tex_files) == 7, tex_files)
def png_size(path):
    with open(path, 'rb') as f:
        head = f.read(24)
    if head[:8] != b'\x89PNG\r\n\x1a\n':
        return None
    w, h = struct.unpack('>II', head[16:24])
    return w, h


must_renders = {'front': (1440, 1800), 'three_quarter': (1440, 1800),
                'side': (1440, 1800), 'back': (1440, 1800),
                'face_closeup': (1440, 1440), 'wireframe': (1440, 1800),
                'wireframe_face': (1440, 1440),
                'contact_sheet': (1440, 1928),
                'contact_sheet_25pct': (360, 482),
                'silhouette_front': (720, 900)}
bad_renders = []
for n, sz in must_renders.items():
    fp = os.path.join(R, n + '.png')
    min_b = 1500 if n == 'silhouette_front' else 20000
    if not os.path.exists(fp) or os.path.getsize(fp) < min_b:
        bad_renders.append(n + ':missing')
        continue
    got = png_size(fp)
    if got != sz:
        bad_renders.append('%s:%s!=%s' % (n, got, sz))
check('files.renders', not bad_renders, 'bad=%s' % bad_renders)
tt_frames = [k for k in range(24)
             if os.path.exists(os.path.join(R, 'turntable', 'frame_%02d.png' % k))]
check('files.turntable_frames', len(tt_frames) == 24, len(tt_frames))
gif = os.path.join(R, 'turntable.gif')
mp4 = os.path.join(R, 'turntable.mp4')
tt_info = {}
tjp = os.path.join(LOGS, 'turntable.json')
if os.path.exists(tjp):
    with open(tjp) as f:
        tt_info = json.load(f)
check('files.turntable_gif', os.path.exists(gif)
      and 0 < os.path.getsize(gif) <= 8 * 1024 * 1024
      and tt_info.get('frames') == 24,
      '%d B size=%s frames=%s' % (
          os.path.getsize(gif) if os.path.exists(gif) else 0,
          tt_info.get('gif_size'), tt_info.get('frames')))
check('files.turntable_mp4', os.path.exists(mp4)
      and 1.8 <= (tt_info.get('mp4_duration_s') or 0) <= 2.2,
      '%d B duration=%s s' % (
          os.path.getsize(mp4) if os.path.exists(mp4) else 0,
          tt_info.get('mp4_duration_s')))

# README / docs media links must exist
readme = os.path.join(ROOT, 'README.md')
if os.path.exists(readme):
    txt = open(readme, encoding='utf-8').read()
    m0 = txt.find('## 效果展示')
    sec = txt[m0:txt.find('\n## ', m0 + 3)] if m0 >= 0 else ''
    links = re.findall(r'\]\(([^)]+)\)', sec)
    local = [l for l in links if not l.startswith(('http', '#'))]
    missing_links = [l for l in local
                     if not os.path.exists(os.path.join(ROOT, l))]
    has_img = sum(1 for l in local if l.endswith(('.png', '.jpg'))) >= 3
    has_gif = any(l.endswith('.gif') for l in local)
    has_mp4 = any(l.endswith('.mp4') for l in local)
    check('readme.hero_media', has_img and has_gif and has_mp4,
          'images=%d gif=%s mp4=%s' % (
              sum(1 for l in local if l.endswith('.png')), has_gif, has_mp4))
    check('readme.links_exist', bool(local) and not missing_links,
          'links=%d missing=%s' % (len(local), missing_links))
    check('readme.no_ip_name_in_title',
          '祢豆子' not in txt.split('\n')[0] and '鬼灭' not in txt.split('\n')[0],
          txt.split('\n')[0][:60])
else:
    check('readme.exists', False, 'README.md missing')

for doc in ('docs/TECH.md', 'docs/复刻来源与效果对照.md', 'docs/design.md',
            'CREDITS.md'):
    fp = os.path.join(ROOT, doc)
    check('docs.' + doc, os.path.exists(fp) and os.path.getsize(fp) > 400,
          '%d B' % (os.path.getsize(fp) if os.path.exists(fp) else 0))

# ── 4) summary ──────────────────────────────────────────────────────────────
fails = [c for c in CHECKS if not c['ok']]
report = {
    'task': 'T-20261215-002', 'asset': 'Xiaoling / 小铃',
    'checks_total': len(CHECKS), 'failures': len(fails),
    'glb_bytes': glb_bytes, 'blend_bytes': os.path.getsize(BLEND),
    'glb_json': {
        'meshes': len(meshes), 'primitives': prims, 'materials': len(mats),
        'images': [i.get('name') for i in images], 'textures': len(textures),
        'skins': len(skins), 'joints': skins_joints,
        'animations': [a.get('name') for a in anims],
        'anim_duration_s': round(dur, 4),
        'anim_channels': len(anim.get('channels', [])),
    },
    'reimport': {
        'blender': bpy.app.version_string, 'tris': imp_tris, 'verts': imp_verts,
        'bounds_min': [round(v, 4) for v in mins],
        'bounds_max': [round(v, 4) for v in maxs],
        'height_m': round(height, 4), 'width_m': round(width, 4),
        'depth_m': round(depth, 4),
        'min_weight_sum': round(min_wsum, 5), 'max_influences': max_inf,
        'images': [i.name for i in imp_imgs],
        'actions': [a.name for a in imp_acts],
        'idle_max_bone_delta_m': round(moved, 4),
    },
    'checks': CHECKS,
}
os.makedirs(LOGS, exist_ok=True)
with open(os.path.join(LOGS, 'validation.json'), 'w', encoding='utf-8') as f:
    json.dump(report, f, indent=1, ensure_ascii=False)
print('SISTER_VALIDATE_%s checks=%d failures=%d' % (
    'OK' if not fails else 'FAILED', len(CHECKS), len(fails)))
if fails:
    raise SystemExit(1)
