"""Validation asserts for the WE3 replica (run inside Blender 3.4.1).

  Blender -b -P scripts/validate_we3.py

A. .blend scene invariants (objects / sizes / cameras / frames / materials / no images)
B. GLB re-import into a fresh scene (objects / tris / bounds)
C. output files: 12 stills (1280x720), 144 rendered frames, MP4/GIF, timings, docs, README links

Last line: WE3_VALIDATE_OK checks=N failures=0
"""
import json
import os
import re
import sys

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND = os.path.join(ROOT, 'wandering_earth3.blend')
GLB = os.path.join(ROOT, 'wandering_earth3.glb')
REN = os.path.join(ROOT, 'renders')
LOGS = os.path.join(ROOT, 'logs')

checks = 0
fails = []


def chk(cond, msg):
    global checks
    checks += 1
    if not cond:
        fails.append(msg)
        print('  FAIL:', msg)


def bbox_world(ob):
    mw = ob.matrix_world
    pts = [mw @ Vector(c) for c in ob.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx


def tris_of(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# ============================================================ A. blend scene
bpy.ops.wm.open_mainfile(filepath=BLEND)
sc = bpy.context.scene
objs = bpy.data.objects
chk(bpy.app.version_string.startswith('3.4'), 'blender 3.4.x (got %s)' % bpy.app.version_string)
chk(sc.render.engine == 'BLENDER_EEVEE', 'engine BLENDER_EEVEE')
chk(sc.render.fps == 12 and sc.frame_start == 0 and sc.frame_end == 143, 'fps 12, frames 0..143')
chk((sc.render.resolution_x, sc.render.resolution_y) == (1280, 720), 'res 1280x720')
chk(len(bpy.data.images) == 0, 'no external images in blend (got %d)' % len(bpy.data.images))
fonts = [f.name for f in bpy.data.fonts]
chk(len(fonts) <= 1, 'no external fonts besides builtin (got %s)' % fonts)

need = ['Terrain_Near', 'Terrain_Far', 'Crater_Core', 'Dome_Panels', 'Dome_Core', 'Dome_Text', 'Dome_Platform',
        'Tower_Truss', 'Tower_Lights', 'Crane_AFrame', 'Crane_Lights', 'Ring_Wall', 'Ring_Ribs', 'Ring_Crown',
        'Ring_OuterWall', 'Ring_Lights', 'Ring_Towers', 'Ring_TowerLights', 'Vehicles', 'Crawlers', 'Roads']
for n in need:
    chk(n in objs, 'object %s exists' % n)
chk(sum(1 for o in objs if o.name.startswith('SnowField_')) == 6, '6 snow fields')
chk(sum(1 for o in objs if o.name.startswith('Mist_')) == 13, '13 mist sheets')
chk(sum(1 for o in objs if o.name.startswith('Aircraft_')) == 6, '6 aircraft')

# dome geometry
mn, mx = bbox_world(objs['Dome_Panels'])
dx, dy, dz = mx.x - mn.x, mx.y - mn.y, mx.z - mn.z
cx, cy, cz = (mn.x + mx.x) / 2, (mn.y + mx.y) / 2, (mn.z + mx.z) / 2
chk(abs(dx - 46.0) < 1.5 and abs(dy - 46.0) < 1.5 and abs(dz - 46.0) < 1.5, 'dome diameter ~46 m (%.1f,%.1f,%.1f)' % (dx, dy, dz))
chk(abs(cx + 75) < 1 and abs(cy - 60) < 1 and abs(cz - 46) < 1, 'dome centre (-75,60,46) (%.1f,%.1f,%.1f)' % (cx, cy, cz))
chk(len(objs['Dome_Panels'].data.polygons) == 1280, 'dome 1280 geodesic panels')
chk(len(objs['Dome_Text'].data.polygons) > 200, 'dome "03" text mesh (>200 polys, got %d)' % len(objs['Dome_Text'].data.polygons))
mn, mx = bbox_world(objs['Dome_Text'])
chk(7.0 < (mx.x - mn.x) < 16.0, 'dome text width plausible (%.1f m)' % (mx.x - mn.x))

# tower / crane / ring
mn, mx = bbox_world(objs['Tower_Truss'])
chk(mx.z > 100 and mn.z < 6, 'tower height >100 m with boom (z %.1f..%.1f)' % (mn.z, mx.z))
chk(tris_of(objs['Tower_Truss']) > 1500, 'tower truss tris >1500')
mn, mx = bbox_world(objs['Crane_AFrame'])
chk(40 < mx.z < 60, 'crane height 40..60 m (%.1f)' % mx.z)
mn, mx = bbox_world(objs['Ring_Wall'])
rr = [((v.co.x - 20.0) ** 2 + (v.co.y - 900.0) ** 2) ** 0.5 for v in objs['Ring_Wall'].data.vertices]
chk(abs(min(rr) - 350.0) < 0.5 and abs(max(rr) - 362.0) < 0.5, 'ring inner wall radii 350..362 (%.1f..%.1f)' % (min(rr), max(rr)))
chk(abs(mn.z) < 0.1 and abs(mx.z - 92.0) < 0.5, 'ring wall z 0..92 (%.1f..%.1f)' % (mn.z, mx.z))
chk(len(objs['Ring_Lights'].data.polygons) == 2080, 'ring lights 2080 dots (got %d)' % len(objs['Ring_Lights'].data.polygons))
mn, mx = bbox_world(objs['Ring_Towers'])
chk(mx.z > 80, 'monolith towers height >80 m (%.1f)' % mx.z)
chk(tris_of(objs['Terrain_Near']) > 30000, 'terrain near >30k tris')
total_tris = sum(tris_of(o) for o in objs if o.type == 'MESH')
chk(total_tris > 150000, 'total tris >150k (%d)' % total_tris)
chk(len(bpy.data.materials) >= 28, 'materials >=28 (%d)' % len(bpy.data.materials))

# cameras + markers + animation
cams = sorted(o.name for o in objs if o.type == 'CAMERA')
chk(cams == ['CamA', 'CamB', 'CamCrater', 'CamDome', 'CamOblique', 'CamTop', 'CamTower'], '7 cameras (%s)' % cams)
mk = sc.timeline_markers
chk(mk.get('shotA') is not None and mk['shotA'].camera and mk['shotA'].camera.name == 'CamA', 'marker shotA -> CamA')
chk(mk.get('shotB') is not None and mk['shotB'].camera and mk['shotB'].camera.name == 'CamB' and mk['shotB'].frame == 84,
    'marker shotB (f84) -> CamB')


def n_keys(ob, path):
    ad = ob.animation_data
    if not ad or not ad.action:
        return 0
    for fc in ad.action.fcurves:
        if fc.data_path == path:
            return len(fc.keyframe_points)
    return 0


chk(n_keys(objs['CamA'], 'location') == 9, 'CamA has 9 location keys (%d)' % n_keys(objs['CamA'], 'location'))
chk(n_keys(objs['CamA_Target'], 'location') == 9, 'CamA_Target has 9 location keys')
chk(n_keys(objs['CamB'], 'location') == 3, 'CamB has 3 location keys')
chk(n_keys(objs['SnowField_1'], 'location') == 2, 'snow field animated (2 location keys)')
chk(n_keys(objs['Aircraft_1'], 'location') == 2, 'aircraft animated')
exp_ok = False
if sc.use_nodes and sc.node_tree:
    for nd in sc.node_tree.nodes:
        if nd.type == 'EXPOSURE' and nd.inputs['Exposure'].is_linked is False:
            ad = sc.node_tree.animation_data
            if ad and ad.action:
                for fc in ad.action.fcurves:
                    if 'Exposure' in fc.data_path and len(fc.keyframe_points) >= 6:
                        exp_ok = True
chk(exp_ok, 'compositor exposure ramp keyframed (>=6 keys)')
chk(sc.eevee.use_bloom, 'EEVEE bloom enabled')
chk(bpy.data.worlds.get('WE3_OvercastSky') is not None, 'overcast world exists')

# ============================================================ B. GLB re-import
glb_size = os.path.getsize(GLB) if os.path.exists(GLB) else 0
chk(glb_size > 1_000_000, 'GLB exists >1MB (%d B)' % glb_size)
glb_tris_expected = 0
for n in ['Terrain_Near', 'Terrain_Far', 'Crater_Core', 'Dome_Panels', 'Dome_Core', 'Dome_Text', 'Dome_Platform',
          'Tower_Truss', 'Crane_AFrame', 'Ring_Wall', 'Ring_Ribs', 'Ring_Crown', 'Ring_OuterWall', 'Ring_Towers',
          'Vehicles', 'Crawlers', 'Roads']:
    glb_tris_expected += tris_of(objs[n])

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=GLB)
imp_meshes = [o for o in bpy.data.objects if o.type == 'MESH']
imp_tris = sum(tris_of(o) for o in imp_meshes)
chk(len(imp_meshes) == 17, 'GLB re-import: 17 mesh objects (got %d)' % len(imp_meshes))
rel = abs(imp_tris - glb_tris_expected) / max(1, glb_tris_expected)
chk(rel < 0.02, 'GLB re-import: tris %d vs expected %d (%.2f%% off)' % (imp_tris, glb_tris_expected, rel * 100))
allz = []
for o in imp_meshes:
    mn, mx = bbox_world(o)
    allz += [mn.z, mx.z]
chk(max(allz) > 95, 'GLB re-import: max z > 95 m (%.1f)' % max(allz))
chk(len(bpy.data.images) == 0, 'GLB re-import: no embedded images (got %d)' % len(bpy.data.images))

# ============================================================ C. outputs/files
still_names = ['01_dome_wide', '02_dome_tower', '03_tower_crane_ring', '04_tower_ring_pan', '05_ring_wall',
               '06_crater_wall_towers', '07_crater_push_in', '08_crater_oblique', '09_ring_topdown',
               '10_dome_detail', '11_tower_detail', '12_crater_low']
for n in still_names:
    p = os.path.join(REN, n + '.png')
    ok = os.path.exists(p) and os.path.getsize(p) > 300_000
    chk(ok, 'still %s exists >300KB' % n)
    if ok:
        img = bpy.data.images.load(p)
        chk(tuple(img.size) == (1280, 720), 'still %s is 1280x720 (got %s)' % (n, tuple(img.size)))
        bpy.data.images.remove(img)

mp4 = os.path.join(REN, 'we3_12s.mp4')
gif = os.path.join(REN, 'we3_12s.gif')
cs = os.path.join(REN, 'contact_sheet.png')
chk(os.path.exists(mp4) and os.path.getsize(mp4) > 1_000_000, 'MP4 exists >1MB (%d)' % (os.path.getsize(mp4) if os.path.exists(mp4) else 0))
chk(os.path.exists(gif) and 100_000 < os.path.getsize(gif) <= 8_000_000, 'GIF exists 0.1..8 MB (%d)' % (os.path.getsize(gif) if os.path.exists(gif) else 0))
chk(os.path.exists(cs) and os.path.getsize(cs) > 200_000, 'contact sheet exists')

frames = [f for f in os.listdir('/tmp/we3_frames') if f.startswith('frame_') and f.endswith('.jpg')] if os.path.isdir('/tmp/we3_frames') else []
chk(len(frames) == 144, '144 rendered video frames present (%d)' % len(frames))
ts = json.load(open(os.path.join(LOGS, 'render_times_stills.json'))) if os.path.exists(os.path.join(LOGS, 'render_times_stills.json')) else {}
tv = json.load(open(os.path.join(LOGS, 'render_times_video.json'))) if os.path.exists(os.path.join(LOGS, 'render_times_video.json')) else {}
chk(len(ts) == 12, 'stills timing log has 12 entries (%d)' % len(ts))
chk(tv.get('frames') == 144 and tv.get('total_seconds', 0) > 10, 'video timing log: 144 frames, total %.1fs' % tv.get('total_seconds', 0))
br = json.load(open(os.path.join(LOGS, 'build_report.json')))
chk(br.get('build_seconds', 999) < 120, 'build time <120s (%.1f)' % br.get('build_seconds', 999))

for d in ['docs/参考拆解.md', 'docs/TECH.md', 'docs/迭代记录.md', 'docs/复刻来源与效果对照.md', 'CREDITS.md', 'README.md']:
    chk(os.path.exists(os.path.join(ROOT, d)) and os.path.getsize(os.path.join(ROOT, d)) > 500, 'doc %s exists' % d)

readme = open(os.path.join(ROOT, 'README.md'), encoding='utf-8').read() if os.path.exists(os.path.join(ROOT, 'README.md')) else ''
chk('## 效果展示' in readme, 'README has 效果展示 section')
links = re.findall(r'!\[[^\]]*\]\(([^)]+)\)', readme)
chk(len([l for l in links if not l.startswith('http')]) >= 2, 'README embeds >=2 local images (%d)' % len(links))
missing = [l for l in links if not l.startswith('http') and not os.path.exists(os.path.join(ROOT, l))]
chk(not missing, 'README image links all exist (missing: %s)' % missing)
chk('.mp4' in readme and '.gif' in readme, 'README links MP4 + GIF')

print('WE3_VALIDATE blender=%s tris=%d glb_tris=%d stills=%d' % (bpy.app.version_string, total_tris, imp_tris, len(still_names)))
if fails:
    print('WE3_VALIDATE_FAIL checks=%d failures=%d' % (checks, len(fails)))
    for f in fails:
        print('  -', f)
    sys.exit(1)
print('WE3_VALIDATE_OK checks=%d failures=0' % checks)
