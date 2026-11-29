#!/usr/bin/env python3
"""Render game-assets preview cards + a turntable with Blender 3.4.1 EEVEE Legacy.

    /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
      --python game-assets/tools/render_previews.py -- \
      --manifest game-assets/MANIFEST.json --root game-assets --all

    ... --only kaykit-knight,tripo-car
    ... --turntable kaykit-knight --frames 24 --frame-size 384

Outputs:
    <root>/previews/<id>.png
    <root>/previews/turntable/<id>/frame_%03d.png
Then compose sheets/GIF with make_preview_sheets.py.

Each asset may set optional manifest fields:
    preview_action  - action name to pose the armature (else REST pose)
    preview_hide    - glob list of meshes to hide (weapons/shields not attached)
Preview bounds are computed from visible meshes only. No source-project files are touched.
"""
from __future__ import annotations

import argparse
import fnmatch
import json
import math
import os
import sys
from pathlib import Path

import bpy
from mathutils import Vector

WORLD = (0.80, 0.77, 0.70)
FLOOR = (0.78, 0.75, 0.68)
AZIMUTH = -38.0   # camera front-right for KayKit (front -Y) and Tripo car (front +X)
ELEVATION = 12.0


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--manifest", required=True)
    p.add_argument("--root", required=True)
    p.add_argument("--only", default="")
    p.add_argument("--all", action="store_true")
    p.add_argument("--size", type=int, default=640)
    p.add_argument("--turntable", default="")
    p.add_argument("--frames", type=int, default=24)
    p.add_argument("--frame-size", type=int, default=384)
    p.add_argument("--samples", type=int, default=24)
    p.add_argument("--margin", type=float, default=1.15)
    return p.parse_args(argv)


def setup_scene(samples: int):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.color_depth = "8"
    scene.render.image_settings.compression = 30
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = 0.0
    scene.view_settings.gamma = 1.0
    scene.eevee.taa_render_samples = samples
    scene.eevee.use_gtao = True
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (*WORLD, 1.0)
    bg.inputs[1].default_value = 0.65
    return scene


def import_asset(path: str, spec: dict, scene):
    bpy.ops.import_scene.gltf(filepath=path)
    for obj in scene.objects:
        if obj.type == "ARMATURE":
            action = bpy.data.actions.get(spec.get("preview_action", ""))
            if action:
                if not obj.animation_data:
                    obj.animation_data_create()
                obj.animation_data.action = action
                obj.data.pose_position = "POSE"
                scene.frame_set(int(spec.get("preview_frame", 2)))
            else:
                obj.data.pose_position = "REST"
    hides = spec.get("preview_hide", [])
    for obj in scene.objects:
        if obj.type == "MESH" and any(fnmatch.fnmatchcase(obj.name, pat) for pat in hides):
            obj.hide_render = True


def scene_bounds(scene):
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    found = False
    for obj in scene.objects:
        if obj.type != "MESH" or obj.hide_render:
            continue
        for corner in obj.bound_box:
            w = obj.matrix_world @ Vector(corner)
            mins = Vector((min(mins.x, w.x), min(mins.y, w.y), min(mins.z, w.z)))
            maxs = Vector((max(maxs.x, w.x), max(maxs.y, w.y), max(maxs.z, w.z)))
            found = True
    if not found:
        raise RuntimeError("no visible mesh in GLB")
    return mins, maxs


def add_stage(scene, center: Vector, diameter: float, floor_z: float):
    bpy.ops.mesh.primitive_plane_add(size=diameter * 14, location=(center.x, center.y, floor_z - 0.003))
    floor = bpy.context.object
    floor.name = "PreviewFloor"
    mat = bpy.data.materials.new("PreviewFloor")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*FLOOR, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.95
    floor.data.materials.append(mat)

    def area(loc, energy, size):
        data = bpy.data.lights.new("PreviewLight", "AREA")
        data.energy = energy
        data.size = size
        obj = bpy.data.objects.new("PreviewLight", data)
        scene.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (center - obj.location).to_track_quat("-Z", "Y").to_euler()

    area(center + Vector((diameter * 2.5, -diameter * 2.5, diameter * 3.5)),
         100 * diameter * diameter, diameter * 2.0)
    area(center + Vector((-diameter * 3.5, -diameter * 1.5, diameter * 1.8)),
         35 * diameter * diameter, diameter * 3.0)
    area(center + Vector((0, diameter * 3.5, diameter * 2.8)),
         55 * diameter * diameter, diameter * 2.5)


def add_camera(scene, center: Vector, diameter: float, margin: float):
    data = bpy.data.cameras.new("PreviewCam")
    data.type = "ORTHO"
    data.ortho_scale = diameter * margin
    data.clip_start = 0.001
    data.clip_end = diameter * 200.0
    cam = bpy.data.objects.new("PreviewCam", data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    return cam


def aim(cam, center: Vector, diameter: float, azimuth_deg: float, elevation_deg: float):
    az = math.radians(azimuth_deg)
    el = math.radians(elevation_deg)
    dist = diameter * 6.0
    cam.location = center + Vector((
        math.cos(az) * math.cos(el) * dist,
        math.sin(az) * math.cos(el) * dist,
        math.sin(el) * dist,
    ))
    cam.rotation_euler = (center - cam.location).to_track_quat("-Z", "Y").to_euler()


def prepare(glb: str, spec: dict, samples: int, margin: float):
    scene = setup_scene(samples)
    import_asset(glb, spec, scene)
    mins, maxs = scene_bounds(scene)
    center = (mins + maxs) * 0.5
    diameter = max(maxs.x - mins.x, maxs.y - mins.y, maxs.z - mins.z)
    add_stage(scene, center, diameter, mins.z)
    cam = add_camera(scene, center, diameter, margin)
    azimuth = spec.get("preview_azimuth", AZIMUTH)
    elevation = spec.get("preview_elevation", ELEVATION)
    aim(cam, center, diameter, azimuth, elevation)
    return scene, cam, center, diameter, elevation


def render_asset(glb: str, spec: dict, out: str, size: int, samples: int, margin: float):
    scene, cam, center, diameter, _ = prepare(glb, spec, samples, margin)
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    return diameter


def render_turntable(glb: str, spec: dict, out_dir: str, frames: int, size: int, samples: int, margin: float):
    scene, cam, center, diameter, elevation = prepare(glb, spec, samples, margin)
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    os.makedirs(out_dir, exist_ok=True)
    for i in range(frames):
        aim(cam, center, diameter, 360.0 * i / frames, elevation)
        scene.render.filepath = os.path.join(out_dir, f"frame_{i:03d}.png")
        bpy.ops.render.render(write_still=True)


def main():
    args = parse_args()
    root = Path(args.root).resolve()
    manifest = json.loads(Path(args.manifest).read_text(encoding="utf-8"))
    assets = {a["id"]: a for a in manifest["assets"]}
    only = {s.strip() for s in args.only.split(",") if s.strip()}
    if not args.all and not only and not args.turntable:
        raise SystemExit("pass --all, --only id,id or --turntable id")

    preview_dir = root / "previews"
    preview_dir.mkdir(parents=True, exist_ok=True)
    if args.all or only:
        for asset_id in (sorted(assets) if args.all else sorted(only)):
            spec = assets[asset_id]
            glbs = sorted((root / spec["dir"]).glob("*.glb"))
            if not glbs:
                raise SystemExit(f"{asset_id}: no .glb in {root / spec['dir']}")
            out = preview_dir / f"{asset_id}.png"
            dim = render_asset(str(glbs[0]), spec, str(out), args.size, args.samples, args.margin)
            print(f"PREVIEW {asset_id} -> {out} (max_dim={dim:.3f})", flush=True)

    if args.turntable:
        spec = assets[args.turntable]
        glbs = sorted((root / spec["dir"]).glob("*.glb"))
        out_dir = preview_dir / "turntable" / args.turntable
        render_turntable(str(glbs[0]), spec, str(out_dir), args.frames, args.frame_size,
                         max(8, args.samples // 2), args.margin)
        print(f"TURNTABLE {args.turntable} -> {out_dir} ({args.frames} frames)", flush=True)


if __name__ == "__main__":
    main()
