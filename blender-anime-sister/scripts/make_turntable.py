"""Build the 360° turntable GIF + MP4 from renders/turntable/frame_XX.png.

  python3 scripts/make_turntable.py

24 frames @ 12 fps = 2.0 s seamless loop.  GIF: 480x600, palette-optimised.
MP4: 640x800 H.264 yuv420p (24 fps, each pose held 2 frames → 2.0 s).
"""

import json
import os
import subprocess

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TT = os.path.join(ROOT, 'renders', 'turntable')
OUT = os.path.join(ROOT, 'renders')
N = 24
FPS = 12

frames = [Image.open(os.path.join(TT, 'frame_%02d.png' % k)).convert('RGB')
          for k in range(N)]

# ── GIF (480x600, 12 fps = 2.0 s) ───────────────────────────────────────────
gif_frames = [f.resize((480, 600), Image.LANCZOS) for f in frames]
# quantize against one shared palette built from all frames
strip = Image.new('RGB', (480, 600 * 4))
for i in range(4):
    strip.paste(gif_frames[i * 6], (0, 600 * i))
pal = strip.quantize(colors=128, method=Image.MEDIANCUT)
gif_frames = [f.quantize(palette=pal, dither=Image.FLOYDSTEINBERG)
              for f in gif_frames]
gif_path = os.path.join(OUT, 'turntable.gif')
gif_frames[0].save(gif_path, save_all=True, append_images=gif_frames[1:],
                   duration=int(1000 / FPS), loop=0, optimize=True)

# ── MP4 (640x800, 24 fps, each pose ×2 → 2.0 s) ─────────────────────────────
mp4_path = os.path.join(OUT, 'turntable.mp4')
subprocess.run([
    'ffmpeg', '-y', '-loglevel', 'error',
    '-framerate', str(FPS), '-i', os.path.join(TT, 'frame_%02d.png'),
    '-vf', 'fps=24,format=yuv420p', '-c:v', 'libx264', '-crf', '18',
    '-preset', 'medium', '-movflags', '+faststart', mp4_path,
], check=True)

info = {
    'frames': N, 'fps_gif': FPS,
    'gif_bytes': os.path.getsize(gif_path),
    'gif_size': list(Image.open(gif_path).size),
    'mp4_bytes': os.path.getsize(mp4_path),
}
probe = subprocess.run(
    ['ffprobe', '-v', 'error', '-show_entries', 'format=duration',
     '-of', 'json', mp4_path], capture_output=True, text=True)
try:
    info['mp4_duration_s'] = round(float(
        json.loads(probe.stdout)['format']['duration']), 3)
except Exception:
    info['mp4_duration_s'] = None
with open(os.path.join(ROOT, 'logs', 'turntable.json'), 'w') as f:
    json.dump(info, f, indent=1)
print('TURNTABLE_OK', info)
