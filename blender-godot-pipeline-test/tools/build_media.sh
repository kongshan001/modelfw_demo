#!/usr/bin/env bash
# Rebuild Godot import verification, screenshots and the MP4/GIF for T-20261210-001.
# Blender step is separate (blender/build_lantern.py, Blender 3.4.1 app required).
#
# Renderer split on this Intel Mac:
#   GL Compatibility  -> stills 01-03 (import/material/collision/units; light nodes are
#                        ignored by this machine's GL driver, see tools/diag_gl_lighting.gd)
#   Forward Mobile    -> stills 04-05 + orbit (sun + shadows verified here)
set -euo pipefail
cd "$(dirname "$0")/.."

# 1) import / re-import GLBs, then cross-check import vs blender/export_report.json
godot --headless --path . --import
godot --headless --path . -s tools/verify_import.gd

# 2) real-GPU 1280x720 stills on the GL Compatibility path
godot --path . -s tools/capture_shots.gd

# 3) lit stills + 96-frame turntable on Forward Mobile (Vulkan)
godot --path . --rendering-method mobile --rendering-driver vulkan -s tools/capture_mobile.gd

# 4) MP4 + lightweight GIF from the lit turntable
ffmpeg -hide_banner -loglevel error -y \
  -framerate 24 -i /tmp/lantern_orbit_mobile_frames/frame_%04d.png \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p -movflags +faststart \
  docs/lantern_orbit.mp4

ffmpeg -hide_banner -loglevel error -y -i docs/lantern_orbit.mp4 \
  -vf "fps=12,scale=720:-1:flags=lanczos,palettegen=max_colors=144:stats_mode=diff" \
  /tmp/lantern_orbit_palette.png
ffmpeg -hide_banner -loglevel error -y -i docs/lantern_orbit.mp4 \
  -i /tmp/lantern_orbit_palette.png \
  -lavfi "fps=12,scale=720:-1:flags=lanczos [x]; [x][1:v] paletteuse=dither=bayer:bayer_scale=3:diff_mode=rectangle" \
  docs/lantern_orbit.gif

ls -lh docs/shots docs/lantern_orbit.mp4 docs/lantern_orbit.gif
echo LANTERN_MEDIA_OK
