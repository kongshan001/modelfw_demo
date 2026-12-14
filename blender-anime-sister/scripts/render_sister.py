"""Render Xiaoling turnaround / close-up / wireframe / silhouette / turntable.

  /Applications/Blender.app/Contents/MacOS/Blender -b -P scripts/render_sister.py
  /Applications/Blender.app/Contents/MacOS/Blender -b -P scripts/render_sister.py -- --preview
  /Applications/Blender.app/Contents/MacOS/Blender -b -P scripts/render_sister.py -- --only turntable

Blender 3.4.1 / EEVEE Legacy on this machine (4.2 EEVEE Next is not used).
Outputs: renders/{front,three_quarter,side,back,face_closeup,wireframe,
         wireframe_face}.png, renders/_silhouette_raw.png,
         renders/turntable/frame_XX.png, logs/render_times.json
"""

import json
import math
import os
import sys
import time

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND = os.path.join(ROOT, 'xiaoling.blend')
OUT = os.path.join(ROOT, 'renders')
TT = os.path.join(OUT, 'turntable')
LOGS = os.path.join(ROOT, 'logs')
os.makedirs(OUT, exist_ok=True)
os.makedirs(TT, exist_ok=True)

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
PREVIEW = '--preview' in ARGS
ONLY = None
if '--only' in ARGS:
    ONLY = ARGS[ARGS.index('--only') + 1]

bpy.ops.wm.open_mainfile(filepath=BLEND)
sc = bpy.context.scene
cam = bpy.data.objects['Camera']
sc.eevee.taa_render_samples = 8 if PREVIEW else 32
TIMES = {}


def look_at(o, target):
    o.rotation_euler = (Vector(target) - o.location).to_track_quat(
        '-Z', 'Y').to_euler()


def shot(name, loc, target, res=(1440, 1800), lens=70, outdir=OUT, key=None):
    cam.location = loc
    cam.data.lens = lens
    look_at(cam, target)
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.filepath = os.path.join(outdir, name + '.png')
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    dt = time.time() - t0
    TIMES[key or name] = round(dt, 2)
    print('SISTER_RENDER %s %.1fs %dx%d samples=%d engine=%s' % (
        key or name, dt, res[0], res[1], sc.eevee.taa_render_samples,
        sc.render.engine))
    return dt


if PREVIEW:
    shot('preview_front', (0, -3.7, 0.84), (0, 0, 0.73), res=(640, 800))
    shot('preview_3q', (2.25, -2.95, 0.96), (0, 0, 0.73), res=(640, 800))
    shot('preview_face', (0.42, -1.02, 1.335), (0, 0, 1.255),
         res=(720, 720), lens=85)
    shot('preview_side', (3.7, 0, 0.84), (0, 0, 0.73), res=(640, 800))
    shot('preview_back', (0, 3.7, 0.84), (0, 0, 0.73), res=(640, 800))
    print('SISTER_PREVIEW_OK')
    sys.exit(0)

total = 0.0

if ONLY in (None, 'views'):
    total += shot('front', (0, -3.7, 0.84), (0, 0, 0.73))
    total += shot('three_quarter', (2.25, -2.95, 0.96), (0, 0, 0.73))
    total += shot('side', (3.7, 0, 0.84), (0, 0, 0.73))
    total += shot('back', (0, 3.7, 0.84), (0, 0, 0.73))
    total += shot('face_closeup', (0.42, -1.02, 1.335), (0, 0, 1.255),
                  res=(1440, 1440), lens=85)

    # alpha plate for the pure-black silhouette check
    sc.render.film_transparent = True
    hidden = []
    for n in ('Xiaoling_Outline', 'Cyclorama', 'Floor', 'stage_ring',
              'stage_ring_in', 'ContactShadow'):
        o = bpy.data.objects.get(n)
        if o:
            o.hide_render = True
            hidden.append(o)
    for o in bpy.data.objects:
        if o.name.startswith('floor_leaf_'):
            o.hide_render = True
            hidden.append(o)
    total += shot('_silhouette_raw', (0, -3.7, 0.84), (0, 0, 0.73),
                  res=(720, 900))
    sc.render.film_transparent = False
    for o in hidden:
        o.hide_render = False

if ONLY in (None, 'wireframe'):
    # topology plate: duplicate the character, replace with wireframe modifier
    char = bpy.data.objects['Xiaoling']
    wire = char.copy()
    wire.data = char.data.copy()
    wire.name = 'Xiaoling_Wire'
    bpy.context.collection.objects.link(wire)
    for m in list(wire.modifiers):
        wire.modifiers.remove(m)
    wire.parent = None
    wire.data.materials.clear()
    wm = bpy.data.materials.new('WireMat')
    wm.use_nodes = True
    nt = wm.node_tree
    nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    em = nt.nodes.new('ShaderNodeEmission')
    em.inputs['Color'].default_value = (0.05, 0.035, 0.10, 1)
    em.inputs['Strength'].default_value = 1.0
    nt.links.new(em.outputs['Emission'], out.inputs['Surface'])
    wire.data.materials.append(wm)
    wf = wire.modifiers.new('wire', 'WIREFRAME')
    wf.thickness = 0.0011
    wf.use_replace = True
    wf.use_even_offset = True
    wf.use_boundary = True
    char.hide_render = True
    ol = bpy.data.objects.get('Xiaoling_Outline')
    if ol:
        ol.hide_render = True
    sc.eevee.taa_render_samples = 16
    total += shot('wireframe', (0, -3.7, 0.84), (0, 0, 0.73))
    total += shot('wireframe_face', (0.42, -1.02, 1.335), (0, 0, 1.255),
                  res=(1440, 1440), lens=85)
    char.hide_render = False
    if ol:
        ol.hide_render = False
    bpy.data.objects.remove(wire, do_unlink=True)
    sc.eevee.taa_render_samples = 32

if ONLY in (None, 'turntable'):
    sc.eevee.taa_render_samples = 12
    n_frames = 24
    radius, height, target = 3.7, 0.88, (0, 0, 0.73)
    for k in range(n_frames):
        a = 2.0 * math.pi * k / n_frames
        loc = (radius * math.sin(a), -radius * math.cos(a), height)
        total += shot('frame_%02d' % k, loc, target, res=(640, 800),
                      outdir=TT, key='turntable_%02d' % k)
    sc.eevee.taa_render_samples = 32

# persist timings (merge with previous runs when --only was used)
p = os.path.join(LOGS, 'render_times.json')
prev = {}
if ONLY and os.path.exists(p):
    with open(p) as f:
        prev = json.load(f)
prev.update(TIMES)
prev['_total_this_run_s'] = round(total, 2)
with open(p, 'w') as f:
    json.dump(prev, f, indent=1, ensure_ascii=False)
print('SISTER_RENDER_TOTAL %.1fs' % total)
print('SISTER_RENDER_OK')
