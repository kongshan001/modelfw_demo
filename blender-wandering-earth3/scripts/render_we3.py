"""Render stills + 12 s animation frames for the WE3 replica (Blender 3.4.1 EEVEE Legacy).

  Blender -b -P scripts/render_we3.py                 # stills + video frames
  Blender -b -P scripts/render_we3.py -- --preview    # 640x360, 8 samples, 4 quick frames -> /tmp/we3_preview
  Blender -b -P scripts/render_we3.py -- --only stills
  Blender -b -P scripts/render_we3.py -- --only video
  Blender -b -P scripts/render_we3.py -- --only test   # 12 composition frames -> /tmp/we3_test

Stills -> renders/*.png (1280x720)
Video frames -> /tmp/we3_frames/frame_0000.jpg ... frame_0143.jpg (JPEG q92 to save disk)
Timings -> logs/render_times.json
"""
import json
import os
import sys
import time

import bpy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND = os.path.join(ROOT, 'wandering_earth3.blend')
OUT = os.path.join(ROOT, 'renders')
LOGS = os.path.join(ROOT, 'logs')
FRAMES = '/tmp/we3_frames'
TEST = '/tmp/we3_test'
PREV = '/tmp/we3_preview'
os.makedirs(OUT, exist_ok=True)
os.makedirs(LOGS, exist_ok=True)

ARGS = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
ONLY = ARGS[ARGS.index('--only') + 1] if '--only' in ARGS else None
PREVIEW = '--preview' in ARGS
TESTMODE = '--only' in ARGS and ONLY == 'test'

bpy.ops.wm.open_mainfile(filepath=BLEND)
sc = bpy.context.scene
CAMS = {o.name: o for o in bpy.data.objects if o.type == 'CAMERA'}
TIMES = {}


def set_cam_for_frame(fr):
    """Marker-bound cameras: shotA (CamA) 0..83, shotB (CamB) 84..143."""
    sc.frame_set(fr)
    sc.camera = CAMS['CamA'] if fr < 84 else CAMS['CamB']


def render_still(name, frame, cam_name=None, res=(1280, 720), samples=16, outdir=OUT, fmt='PNG'):
    set_cam_for_frame(frame)
    saved_markers = []
    if cam_name:
        # timeline-marker camera binding overrides scene.camera at marker frames: unbind temporarily
        for m in sc.timeline_markers:
            saved_markers.append((m, m.camera))
            m.camera = None
        sc.camera = CAMS[cam_name]
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.eevee.taa_render_samples = samples
    if fmt == 'JPEG':
        sc.render.image_settings.file_format = 'JPEG'
        sc.render.image_settings.quality = 92
        path = os.path.join(outdir, name + '.jpg')
    else:
        sc.render.image_settings.file_format = 'PNG'
        sc.render.image_settings.color_mode = 'RGB'
        sc.render.image_settings.compression = 60
        path = os.path.join(outdir, name + '.png')
    sc.render.filepath = path
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    dt = time.time() - t0
    TIMES[name] = round(dt, 2)
    print('WE3_RENDER %-26s frame=%3d cam=%-10s %.2fs %dx%d samples=%d' % (
        name, frame, sc.camera.name, dt, res[0], res[1], samples))
    for m, cam in saved_markers:
        m.camera = cam
    return dt


if TESTMODE or PREVIEW:
    od = PREV if PREVIEW else TEST
    os.makedirs(od, exist_ok=True)
    frames = [0, 24, 44, 62, 83, 84, 120, 143]
    if TESTMODE:
        frames = [0, 14, 24, 34, 44, 54, 64, 74, 83, 84, 110, 143]
    for fr in frames:
        render_still('t_%03d' % fr, fr, res=(640, 360), samples=8, outdir=od, fmt='JPEG')
    # extra cameras
    for nm, fr in (('CamOblique', 84), ('CamTop', 84), ('CamDome', 24), ('CamTower', 44), ('CamCrater', 84)):
        render_still('t_%s' % nm, fr, cam_name=nm, res=(640, 360), samples=8, outdir=od, fmt='JPEG')
    print('WE3_TEST_OK')
    sys.exit(0)

total = 0.0
if ONLY in (None, 'stills'):
    STILLS = [
        ('01_dome_wide', 0, None, 16),
        ('02_dome_tower', 24, None, 16),
        ('03_tower_crane_ring', 44, None, 16),
        ('04_tower_ring_pan', 62, None, 16),
        ('05_ring_wall', 83, None, 16),
        ('06_crater_wall_towers', 84, None, 16),
        ('07_crater_push_in', 143, None, 16),
        ('08_crater_oblique', 84, 'CamOblique', 16),
        ('09_ring_topdown', 84, 'CamTop', 16),
        ('10_dome_detail', 24, 'CamDome', 16),
        ('11_tower_detail', 44, 'CamTower', 16),
        ('12_crater_low', 84, 'CamCrater', 16),
    ]
    for name, fr, cam, smp in STILLS:
        total += render_still(name, fr, cam_name=cam, samples=smp)
    with open(os.path.join(LOGS, 'render_times_stills.json'), 'w') as f:
        json.dump(TIMES, f, indent=1)

if ONLY in (None, 'video'):
    os.makedirs(FRAMES, exist_ok=True)
    for fn in os.listdir(FRAMES):
        os.remove(os.path.join(FRAMES, fn))
    sc.eevee.taa_render_samples = 8
    sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'JPEG'
    sc.render.image_settings.quality = 92
    vt = {}
    t_all = time.time()
    for fr in range(0, 144):
        set_cam_for_frame(fr)
        sc.render.filepath = os.path.join(FRAMES, 'frame_%04d.jpg' % fr)
        t0 = time.time()
        bpy.ops.render.render(write_still=True)
        vt[fr] = round(time.time() - t0, 2)
        if fr % 12 == 0:
            print('WE3_VIDEO frame %3d cam=%s %.2fs' % (fr, sc.camera.name, vt[fr]), flush=True)
    vtotal = time.time() - t_all
    vt['total_seconds'] = round(vtotal, 2)
    vt['frames'] = 144
    vt['avg_seconds'] = round(vtotal / 144.0, 3)
    vt['max_seconds'] = max(v for k, v in vt.items() if isinstance(k, int))
    with open(os.path.join(LOGS, 'render_times_video.json'), 'w') as f:
        json.dump(vt, f, indent=1)
    print('WE3_VIDEO_DONE frames=144 total=%.1fs avg=%.2fs' % (vtotal, vtotal / 144.0))
    total += vtotal

print('WE3_RENDER_ALL_OK total=%.1fs' % total)
