"""Build media for the WE3 replica from rendered frames/stills (system python3 + Pillow + ffmpeg).

  python3 scripts/make_media.py

Outputs (committed):
  renders/we3_12s.mp4          144 frames @12 fps -> 12.0 s, 1280x720, H.264, no audio
  renders/we3_12s.gif          12.0 s, 10 fps, 640 px wide, 128-colour palette (<= 8 MB target)
  renders/contact_sheet.png    12 stills, 4x3 grid, labelled
  renders/contact_sheet_25pct.png   25 % thumbnail of the contact sheet (art-review read)
  docs/shots/                  copies of 4 key stills used by README
Outputs (LOCAL ONLY, /tmp, never committed):
  /tmp/wandering_earth3_ref/compare_local.jpg   参考帧 vs 我们的实现 并排对比
"""
import json
import os
import shutil
import subprocess
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REN = os.path.join(ROOT, 'renders')
LOGS = os.path.join(ROOT, 'logs')
FRAMES = '/tmp/we3_frames'
REF = '/tmp/wandering_earth3_ref'

STILLS = [
    ('01_dome_wide', 'S1 03 dome wide (f0)'),
    ('02_dome_tower', 'S1/S2 dome + launch tower (f24)'),
    ('03_tower_crane_ring', 'S2 tower + crane + ring (f44)'),
    ('04_tower_ring_pan', 'S2/S3 pan to ring (f62)'),
    ('05_ring_wall', 'S3 ring outer wall (f83)'),
    ('06_crater_wall_towers', 'S3/S4 inside crater (f84)'),
    ('07_crater_push_in', 'S5 crater push-in (f143)'),
    ('08_crater_oblique', 'S5 oblique over ring'),
    ('09_ring_topdown', 'S6 ring top-down'),
    ('10_dome_detail', 'detail: 03 geodesic dome'),
    ('11_tower_detail', 'detail: launch tower + crawler'),
    ('12_crater_low', 'S4 crater low angle'),
]


def run(cmd):
    print('$', ' '.join(cmd))
    subprocess.run(cmd, check=True)


def main():
    os.makedirs(os.path.join(ROOT, 'docs', 'shots'), exist_ok=True)
    report = {}

    # ---- MP4 from rendered JPEG frames (12 fps, 144 frames) -----------------
    n = len([f for f in os.listdir(FRAMES) if f.endswith('.jpg')])
    assert n == 144, 'expected 144 frames, got %d' % n
    mp4 = os.path.join(REN, 'we3_12s.mp4')
    run(['ffmpeg', '-y', '-v', 'error', '-framerate', '12', '-i', os.path.join(FRAMES, 'frame_%04d.jpg'),
         '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '18', '-movflags', '+faststart', '-an', mp4])
    dur = subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
                                   '-of', 'csv=p=0', mp4]).decode().strip()
    report['mp4'] = {'bytes': os.path.getsize(mp4), 'duration': float(dur)}

    # ---- GIF (adaptive size to stay <= 8 MB) --------------------------------
    gif = os.path.join(REN, 'we3_12s.gif')
    for width, fps, colors in ((640, 10, 128), (560, 10, 112), (480, 10, 96), (480, 8, 64)):
        cmd = ['ffmpeg', '-y', '-v', 'error', '-framerate', '12', '-i', os.path.join(FRAMES, 'frame_%04d.jpg'),
               '-vf', ('fps=%d,scale=%d:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=%d:stats_mode=diff[p];'
                       '[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle') % (fps, width, colors),
               '-loop', '0', gif]
        run(cmd)
        sz = os.path.getsize(gif)
        print('gif attempt %dpx/%dfps/%dc -> %.2f MB' % (width, fps, colors, sz / 1e6))
        if sz <= 8_000_000:
            report['gif'] = {'bytes': sz, 'width': width, 'fps': fps, 'colors': colors}
            break
    gd = subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
                                  '-of', 'csv=p=0', gif]).decode().strip()
    report['gif']['duration'] = float(gd)

    # ---- contact sheet (12 stills, 4x3) --------------------------------------
    W, H = 640, 360
    sheet = Image.new('RGB', (4 * W, 3 * H), (12, 14, 16))
    d = ImageDraw.Draw(sheet)
    for i, (name, label) in enumerate(STILLS):
        im = Image.open(os.path.join(REN, name + '.png')).convert('RGB').resize((W, H), Image.LANCZOS)
        x, y = (i % 4) * W, (i // 4) * H
        sheet.paste(im, (x, y))
        d.rectangle([x, y, x + 250, y + 18], fill=(0, 0, 0))
        d.text((x + 5, y + 3), label, fill=(255, 235, 120))
    cs = os.path.join(REN, 'contact_sheet.png')
    sheet.save(cs)
    sheet.resize((W * 4 * 25 // 100 * 2, H * 3 * 25 // 100 * 2), Image.LANCZOS).save(
        os.path.join(REN, 'contact_sheet_25pct.png'))
    report['contact_sheet'] = {'bytes': os.path.getsize(cs), 'size': list(sheet.size)}

    # ---- README shots (copy 4 key stills) -----------------------------------
    for nm in ('01_dome_wide', '02_dome_tower', '03_tower_crane_ring', '06_crater_wall_towers',
               '07_crater_push_in', '08_crater_oblique', '09_ring_topdown'):
        shutil.copyfile(os.path.join(REN, nm + '.png'), os.path.join(ROOT, 'docs', 'shots', nm + '.png'))

    # ---- LOCAL ONLY comparison sheet (reference trailer frames | our frames) --
    pairs = [
        ('t_8.0.jpg', '01_dome_wide.png', 'ref 8.0s | ours f0'),
        ('t_9.0.jpg', '02_dome_tower.png', 'ref 9.0s | ours f24'),
        ('t_12.5.jpg', '03_tower_crane_ring.png', 'ref 12.5s | ours f44'),
        ('t_15.5.jpg', '06_crater_wall_towers.png', 'ref 15.5s | ours f84'),
        ('t_17.5.jpg', '07_crater_push_in.png', 'ref 17.5s | ours f143'),
        ('t_15.5.jpg', '09_ring_topdown.png', 'ref 36s top-down (approx) | ours CamTop'),
    ]
    if os.path.isdir(os.path.join(REF, 'ref480')):
        cw, ch = 640, 360
        cmp_sheet = Image.new('RGB', (2 * cw, len(pairs) * ch), (10, 10, 12))
        dc = ImageDraw.Draw(cmp_sheet)
        for i, (rf, ours, lab) in enumerate(pairs):
            rp = os.path.join(REF, 'ref480', rf)
            if not os.path.exists(rp):
                continue
            a = Image.open(rp).convert('RGB').resize((cw, ch), Image.LANCZOS)
            b = Image.open(os.path.join(REN, ours)).convert('RGB').resize((cw, ch), Image.LANCZOS)
            cmp_sheet.paste(a, (0, i * ch))
            cmp_sheet.paste(b, (cw, i * ch))
            dc.rectangle([0, i * ch, 320, i * ch + 18], fill=(0, 0, 0))
            dc.text((5, i * ch + 3), lab, fill=(255, 235, 120))
        outp = os.path.join(REF, 'compare_local.jpg')
        cmp_sheet.save(outp, quality=86)
        report['compare_local'] = {'path': outp, 'bytes': os.path.getsize(outp)}
        # a 2-row compact version for feishu preview (local only)
        cmp_sheet.crop((0, ch, 2 * cw, 4 * ch)).save(os.path.join(REF, 'compare_local_2rows.jpg'), quality=88)

    with open(os.path.join(LOGS, 'media_report.json'), 'w') as f:
        json.dump(report, f, indent=1)
    print('WE3_MEDIA_OK', json.dumps(report))


if __name__ == '__main__':
    main()
