"""T-20261216-006 可选步骤 5：把 v2 场景做 8s / 1280×720 / 24fps 轻运镜（相机绕主体小幅横移+推拉）。

用法（Blender 3.4.1）：
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
      -P tools/render_orbit.py -- --frames-dir /tmp/trial_orbit --frames 192 --samples 4
随后用 ffmpeg 合成 video/shot.mp4 + video/shot.gif（见 README 复现命令）。
"""
import argparse
import importlib.util
import math
import os
import sys
import time

import bpy
from mathutils import Vector


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--frames-dir", required=True)
    ap.add_argument("--frames", type=int, default=192)
    ap.add_argument("--fps", type=int, default=24)
    ap.add_argument("--samples", type=int, default=4)
    ap.add_argument("--limit", type=int, default=0, help=">0 时只渲染前 N 帧（benchmark）")
    a = ap.parse_args(argv)

    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    spec = importlib.util.spec_from_file_location("build_scene", os.path.join(here, "build_scene.py"))
    bs = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(bs)

    P = dict(bs.V1)
    P.update(bs.VERSIONS["v2"])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bs.setup_world_and_camera(P)
    glb = {n: os.path.join(here, "models", "v2", n + ".glb") for n in bs.ASSET_ORDER}
    bs.place_instance(glb["ground"], (0, 0, 0))
    bs.place_instance(glb["path"], P["path_pos"], P["path_rot_z_deg"])
    bs.place_instance(glb["windmill"], P["wm_pos"], P["wm_rot_z_deg"])
    bs.place_instance(glb["tree"], P["tree_pos"], P["tree_rot_z_deg"])
    bs.place_instance(glb["bush"], P["bush_pos_a"], P["bush_rot_a"], P["bush_scale_a"])
    bs.place_instance(glb["bush"], P["bush_pos_b"], P["bush_rot_b"], P["bush_scale_b"])
    bs.place_instance(glb["rock"], P["rock_a_pos"], P["rock_a_rot"], P["rock_a_scale"])
    bs.place_instance(glb["rock"], P["rock_b_pos"], P["rock_b_rot"], P["rock_b_scale"])

    cam = scene.camera
    scene.eevee.taa_render_samples = a.samples
    os.makedirs(a.frames_dir, exist_ok=True)

    base_pos = Vector(P["cam_pos"])
    target = Vector(P["cam_target"])
    n = a.frames
    todo = min(n, a.limit) if a.limit > 0 else n
    t0 = time.time()
    for i in range(todo):
        u = i / float(n)  # 0..1
        # 轻运镜：绕 target 水平 ±9° 缓慢摆动（sin），同时相机高度 +0.25 m、距离略推近
        ang = math.radians(9.0) * math.sin(2.0 * math.pi * u)
        rel = base_pos - target
        rx = rel.x * math.cos(ang) - rel.y * math.sin(ang)
        ry = rel.x * math.sin(ang) + rel.y * math.cos(ang)
        pos = Vector((target.x + rx, target.y + ry, base_pos.z + 0.25 * math.sin(math.pi * u)))
        cam.location = pos
        cam.rotation_euler = (target - pos).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(a.frames_dir, "frame_%04d.png" % i)
        bpy.ops.render.render(write_still=True)
        if (i + 1) % 24 == 0 or a.limit > 0:
            el = time.time() - t0
            print("ORBIT_PROGRESS %d/%d elapsed=%.1fs per_frame=%.2fs" % (i + 1, todo, el, el / (i + 1)))
    print("ORBIT_OK frames=%d fps=%d samples=%d secs=%.2f" % (todo, a.fps, a.samples, time.time() - t0))


if __name__ == "__main__":
    main()
