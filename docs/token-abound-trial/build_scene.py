"""T-20261216-006 最小试验 · Blender 3.4.1 程序化重建脚本。

流程（对应 token-abound-office.md §5.2 第 3/6 步）：
  build_parts()      → 从 0 程序化建模 6 个部件（ground/path/windmill/tree/bush/rock）
  export_glbs()      → 每个部件 join 成单 mesh，导出独立 GLB 到 models/<version>/
  assemble_and_render() → 清空场景，重新导入刚导出的 GLB 按 asset-db 布局摆位，
                          同机位（与参考帧 Godot 相机一致）渲染 1280×720 静帧
  v1 → v2 迭代：VERSIONS["v2"] 只覆盖受影响的参数（颜色/亮度/尺寸/位置）

用法：
  /Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup \
      -P build_scene.py -- --version v1 --out-dir <docs/token-abound-trial>
  （若已存在 models/<version>/*.glb 且传入 --render-only，则跳过建模，仅按现有 GLB 摆位渲染）
"""
import argparse
import math
import os
import random
import shutil
import sys
import time

import bpy
from mathutils import Vector

# ---------------------------------------------------------------------------
# 参数（v1 = 按 shot-breakdown.md 量测的第一版；v2 = 迭代轮覆盖）
# 坐标：Blender Z-up。与 Godot 的映射：g2b(gx, gy, gz) = (gx, -gz, gy)
# ---------------------------------------------------------------------------
V1 = {
    # 相机（与参考帧 Godot Camera3D 完全一致）：pos g(0,2.3,9.5) → target g(0,1.9,0)，垂直 FOV 42°
    "cam_pos": (0.0, -9.5, 2.3),
    "cam_target": (0.0, 0.0, 1.9),
    "cam_fov_y_deg": 42.0,
    # 光照
    "sun_hex": "#fff0d4",          # 暖主光（近似参考 (1.0,0.84,0.68) 线性）
    "sun_energy": 3.0,
    "sun_from": (-5.0, -6.0, 8.0), # Godot (-5,8,6) → Blender
    "sun_shadow": True,
    "world_hex": "#6f8fb0",
    "world_strength": 1.0,
    # 地面 / 土路
    "ground_hex": "#5c8a48",
    "path_hex": "#c9a66b",
    "path_pos": (0.6, -2.2, 0.012),
    "path_rot_z_deg": 12.0,
    "path_size": (1.8, 9.0),
    # 风车（canonical 立在原点，底 z=0）
    "wm_pos": (-2.6, 0.0, 0.0),
    "wm_rot_z_deg": 15.0,
    "tower_sides": 8,
    "tower_r_base": 1.24,
    "tower_r_top": 0.95,
    "tower_h": 3.50,
    "tower_hex": "#e2d3a8",
    "roof_r": 1.16,
    "roof_h": 1.30,
    "roof_hex": "#2b3448",
    "trim_hex": "#9a3a38",
    "trim_r_extra": 0.045,
    "trim_h": 0.10,
    # 树
    "tree_pos": (3.3, 1.2, 0.0),
    "tree_rot_z_deg": -20.0,
    "trunk_h": 2.2,
    "trunk_r": 0.18,
    "trunk_hex": "#4a3524",
    "canopy_blobs": 18,
    "canopy_center_z": 3.05,
    "canopy_radii": (1.55, 1.45, 1.15),
    "canopy_blob_r": (0.55, 0.85),
    "canopy_hexes": ["#547f36", "#4f7a33", "#6b8f3c", "#7d9a45"],
    "canopy_seed": 3,
    # 灌木（canonical 原点，高约 1 m）
    "bush_scale_a": 1.5,
    "bush_pos_a": (1.7, -1.2, 0.0),
    "bush_rot_a": 0.0,
    "bush_scale_b": 0.9,
    "bush_pos_b": (-1.0, -2.4, 0.0),
    "bush_rot_b": 60.0,
    "bush_blobs": 9,
    "bush_blob_r": 0.42,
    "bush_hex": "#4c7a3a",
    "bush_flower_hex": "#8f9ad8",
    "bush_flowers": 16,
    "bush_seed": 11,
    # 岩石（canonical 原点，宽 ~2.9 m、高 ~1.1 m）
    "rock_a_scale": 0.62,
    "rock_a_pos": (-4.4, -1.2, 0.0),
    "rock_a_rot": 20.0,
    "rock_b_scale": 0.36,
    "rock_b_pos": (1.5, -2.3, 0.0),
    "rock_b_rot": -35.0,
    "rock_radius": 0.95,
    "rock_scale_xyz": (1.45, 1.15, 0.72),
    "rock_jitter": 0.18,
    "rock_hex": "#7c7f79",
    "rock_seed": 7,
    # 渲染
    "samples": 16,
    "render_size": (1280, 720),
    "dither_intensity": 1.0,
}

# v2：量测 v1 后的"向参考风格靠近"覆盖（对应视频里那句「视频开头向这个风格靠近一些」）。
# 只改受影响项：受光/色值（全场景）、风车尺寸与屋顶宽度（主体 bbox）、树冠/灌木/岩石反照率；
# 机位/地平线/地面尺寸/土路位姿/资产数量均未改（回归见 verification.json）。
V2 = {
    # 1) 受光：主光改到相机正前上方 (0,-6,8)、能量 3.2；环境光强度 0.55（背景仍用 1.0 的纯天空色）
    "sun_from": (0.0, -6.0, 8.0),
    "sun_energy": 3.2,
    "world_strength": 0.55,
    # 2) 关闭 dither：v1 把纯天空 #6f8fb0 抖到 143/144 两个量化 bin，导致主色变成地面绿
    "dither_intensity": 0.0,
    # 3) 反照率按 v2 光照模型反解到参考中位色（albedo_lin = target_lin / (ambient + S/π·cosθ·sun)）
    "ground_hex": "#528341",
    "path_hex": "#b49561",
    "tower_hex": "#f8e8b6",
    "roof_hex": "#2b3649",
    "trim_hex": "#9d3e41",
    "trunk_hex": "#5f4634",
    "canopy_hexes": ["#679b47", "#609142", "#6ca24a", "#70a94d"],
    "bush_hex": "#568c43",
    "bush_flower_hex": "#a7b2ea",
    "rock_hex": "#777c7a",
    # 4) 风车几何：塔身降高 0.5 m、下摆 1.42→1.36、上口 0.93→0.82；转 7.5° 使两个可见面关于主光对称
    "wm_rot_z_deg": 7.5,
    "tower_h": 3.00,
    "tower_r_base": 1.36,
    "tower_r_top": 0.82,
    "roof_r": 1.08,
    # 5) 树冠略收、更透
    "canopy_blob_r": (0.50, 0.78),
    "canopy_radii": (1.48, 1.38, 1.08),
}

VERSIONS = {
    "v1": {},
    "v2": V2,
}

ASSET_ORDER = ["ground", "path", "windmill", "tree", "bush", "rock"]


# ---------------------------------------------------------------------------
# 颜色工具：所有 hex 为 sRGB；Blender 材质/世界色需要线性值
# ---------------------------------------------------------------------------
def srgb_lin(hexcol):
    h = hexcol.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return tuple(out)


def make_mat(name, hexcol, rough=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*srgb_lin(hexcol), 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    if "Specular" in bsdf.inputs:
        bsdf.inputs["Specular"].default_value = 0.0
    return m


# ---------------------------------------------------------------------------
# 建模原语（均作用于当前场景，返回新建对象）
# ---------------------------------------------------------------------------
def _finish(name, mat, parts):
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(mat)
    parts.append(o)
    return o


def add_cone(name, mat, parts, r1, r2, depth, loc, verts=8, rot_z=0.0):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth,
                                    location=loc, rotation=(0, 0, math.radians(rot_z)))
    return _finish(name, mat, parts)


def add_cylinder(name, mat, parts, r, depth, loc, verts=8):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc)
    return _finish(name, mat, parts)


def add_ico(name, mat, parts, r, loc, subdiv=1, scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=r, location=loc)
    o = _finish(name, mat, parts)
    o.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return o


def add_plane(name, mat, parts, size_x, size_y, loc, rot_z=0.0):
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=loc, rotation=(0, 0, math.radians(rot_z)))
    o = _finish(name, mat, parts)
    o.scale = (size_x, size_y, 1.0)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return o


def join_parts(name, parts):
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    o.data.name = name
    return o


# ---------------------------------------------------------------------------
# 六个部件的 canonical 建模（全部在原点，地面 z=0）
# ---------------------------------------------------------------------------
def build_parts(P):
    mats = {}
    def M(key, hexcol, rough=1.0):
        k = (key, hexcol, rough)
        if k not in mats:
            mats[k] = make_mat("%s_%s" % (key, hexcol.lstrip("#")), hexcol, rough)
        return mats[k]

    built = {}

    # 1) ground
    parts = []
    add_plane("ground_plane", M("ground", P["ground_hex"]), parts, 60.0, 60.0, (0, 0, 0))
    built["ground"] = join_parts("ground", parts)

    # 2) path（独立 GLB：1.8 × 9.0 m 土路条）
    parts = []
    add_plane("path_plane", M("path", P["path_hex"]), parts, P["path_size"][0], P["path_size"][1], (0, 0, 0))
    built["path"] = join_parts("path", parts)

    # 3) windmill：8 边锥台塔身 + 8 边锥顶 + 红檐环
    parts = []
    add_cone("wm_tower", M("tower", P["tower_hex"]), parts,
             P["tower_r_base"], P["tower_r_top"], P["tower_h"],
             (0, 0, P["tower_h"] / 2), verts=P["tower_sides"])
    roof_base_z = P["tower_h"] - 0.05
    add_cone("wm_roof", M("roof", P["roof_hex"]), parts,
             P["roof_r"], 0.0, P["roof_h"],
             (0, 0, roof_base_z + P["roof_h"] / 2), verts=P["tower_sides"])
    add_cone("wm_trim", M("trim", P["trim_hex"]), parts,
             P["roof_r"] + P["trim_r_extra"], P["roof_r"] * 0.90, P["trim_h"],
             (0, 0, roof_base_z + P["trim_h"] * 0.35), verts=P["tower_sides"])
    built["windmill"] = join_parts("windmill", parts)

    # 4) tree：锥台树干 + 多色 icosphere 树冠
    parts = []
    add_cone("trunk", M("trunk", P["trunk_hex"]), parts,
             P["trunk_r"] * 1.3, P["trunk_r"] * 0.75, P["trunk_h"],
             (0, 0, P["trunk_h"] / 2), verts=6)
    rng = random.Random(P["canopy_seed"])
    rx, ry, rz = P["canopy_radii"]
    cz = P["canopy_center_z"]
    rmin, rmax = P["canopy_blob_r"]
    for i in range(P["canopy_blobs"]):
        # 球面均匀采样 + 径向抖动，保证树冠是"椭球团簇"
        while True:
            u, v = rng.uniform(-1, 1), rng.uniform(-1, 1)
            w = rng.uniform(-1, 1)
            n = math.sqrt(u * u + v * v + w * w)
            if 0.15 < n <= 1.0:
                break
        rad = rng.uniform(0.55, 1.0)
        loc = (u / n * rx * rad, v / n * ry * rad, cz + w / n * rz * rad)
        col = P["canopy_hexes"][rng.randrange(len(P["canopy_hexes"]))]
        add_ico("canopy_%02d" % i, M("canopy", col), parts, rng.uniform(rmin, rmax), loc, subdiv=1)
    built["tree"] = join_parts("tree", parts)

    # 5) bush：绿球簇 + 淡紫花点（canonical 高约 1 m）
    parts = []
    rng = random.Random(P["bush_seed"])
    n = P["bush_blobs"]
    for i in range(n):
        ang = 2 * math.pi * i / n + rng.uniform(-0.3, 0.3)
        rr = P["bush_blob_r"] * (0.7 if i else 0.0) * rng.uniform(0.5, 1.15)
        loc = (math.cos(ang) * rr, math.sin(ang) * rr, 0.42 + rng.uniform(-0.12, 0.14))
        add_ico("bush_%02d" % i, M("bush", P["bush_hex"]), parts,
                P["bush_blob_r"] * rng.uniform(0.85, 1.2), loc, subdiv=1)
    for i in range(P["bush_flowers"]):
        ang = rng.uniform(0, 2 * math.pi)
        rr = P["bush_blob_r"] * rng.uniform(0.9, 1.45)
        loc = (math.cos(ang) * rr, math.sin(ang) * rr, rng.uniform(0.45, 0.92))
        add_ico("flower_%02d" % i, M("flower", P["bush_flower_hex"]), parts, 0.075, loc, subdiv=1)
    built["bush"] = join_parts("bush", parts)

    # 6) rock：扰动 icosphere（低模）
    parts = []
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=P["rock_radius"], location=(0, 0, 0))
    o = _finish("rock", M("rock", P["rock_hex"]), parts)
    o.scale = P["rock_scale_xyz"]
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    rng = random.Random(P["rock_seed"])
    for v in o.data.vertices:
        f = 1.0 + P["rock_jitter"] * rng.uniform(-1.0, 1.0)
        v.co = v.co * f
    min_z = min(v.co.z for v in o.data.vertices)
    for v in o.data.vertices:
        v.co.z -= min_z
    built["rock"] = join_parts("rock", parts)

    return built


def export_glbs(built, out_dir, version):
    glb_dir = os.path.join(out_dir, "models", version)
    os.makedirs(glb_dir, exist_ok=True)
    paths = {}
    for name in ASSET_ORDER:
        o = built[name]
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        p = os.path.join(glb_dir, name + ".glb")
        bpy.ops.export_scene.gltf(filepath=p, export_format="GLB", use_selection=True, export_apply=True)
        paths[name] = p
    return paths


def wipe_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def setup_world_and_camera(P):
    scene = bpy.context.scene
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    nt = world.node_tree
    bg = next(n for n in nt.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (*srgb_lin(P["world_hex"]), 1.0)
    # 相机看到的背景恒为纯天空色（strength=1.0）；参与照明的环境光强度 = world_strength
    # （v1 两者相同；v2 用 Light Path 解耦，背景色不变）
    sky_lin = srgb_lin(P["world_hex"])
    if abs(P["world_strength"] - 1.0) < 1e-6:
        bg.inputs["Strength"].default_value = 1.0
    else:
        bg.inputs["Strength"].default_value = 1.0
        out = next(n for n in nt.nodes if n.type == "OUTPUT_WORLD")
        amb = nt.nodes.new("ShaderNodeBackground")
        amb.inputs["Color"].default_value = (*sky_lin, 1.0)
        amb.inputs["Strength"].default_value = P["world_strength"]
        lp = nt.nodes.new("ShaderNodeLightPath")
        mix = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs["Fac"])
        nt.links.new(amb.outputs["Background"], mix.inputs[1])
        nt.links.new(bg.outputs["Background"], mix.inputs[2])
        nt.links.new(mix.outputs["Shader"], out.inputs["Surface"])
    scene.world = world

    # Sun
    bpy.ops.object.light_add(type="SUN", location=P["sun_from"])
    sun = bpy.context.active_object
    sun.name = "Sun"
    sun.data.energy = P["sun_energy"]
    sun.data.color = srgb_lin(P["sun_hex"])
    sun.data.use_shadow = P["sun_shadow"]
    d = -Vector(P["sun_from"])
    sun.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()

    # Camera
    bpy.ops.object.camera_add(location=P["cam_pos"])
    cam = bpy.context.active_object
    cam.name = "Camera"
    direction = Vector(P["cam_target"]) - Vector(P["cam_pos"])
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam.data.sensor_fit = "VERTICAL"
    cam.data.angle = math.radians(P["cam_fov_y_deg"])
    cam.data.clip_end = 200.0
    scene.camera = cam

    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = P["samples"]
    scene.eevee.use_gtao = False
    scene.eevee.use_bloom = False
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.render.resolution_x, scene.render.resolution_y = P["render_size"]
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.film_transparent = False
    scene.render.dither_intensity = P.get("dither_intensity", 1.0)
    return scene


def import_glb(path):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.context.scene.objects if o not in before]
    return new


def place_instance(path, pos, rot_z_deg=0.0, scale=1.0):
    objs = import_glb(path)
    for o in objs:
        if o.parent is None:
            o.location = Vector(o.location) + Vector(pos)
            o.rotation_euler.z += math.radians(rot_z_deg)
            o.scale = Vector(o.scale) * scale
    return objs


def assemble_and_render(P, glb_paths, out_png):
    wipe_scene()
    scene = setup_world_and_camera(P)
    place_instance(glb_paths["ground"], (0, 0, 0))
    place_instance(glb_paths["path"], P["path_pos"], P["path_rot_z_deg"])
    place_instance(glb_paths["windmill"], P["wm_pos"], P["wm_rot_z_deg"])
    place_instance(glb_paths["tree"], P["tree_pos"], P["tree_rot_z_deg"])
    place_instance(glb_paths["bush"], P["bush_pos_a"], P["bush_rot_a"], P["bush_scale_a"])
    place_instance(glb_paths["bush"], P["bush_pos_b"], P["bush_rot_b"], P["bush_scale_b"])
    place_instance(glb_paths["rock"], P["rock_a_pos"], P["rock_a_rot"], P["rock_a_scale"])
    place_instance(glb_paths["rock"], P["rock_b_pos"], P["rock_b_rot"], P["rock_b_scale"])

    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    scene.render.filepath = out_png
    t0 = time.time()
    bpy.ops.render.render(write_still=True)
    return time.time() - t0


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--version", default="v1", choices=sorted(VERSIONS.keys()))
    ap.add_argument("--out-dir", default=os.path.dirname(os.path.abspath(__file__)))
    ap.add_argument("--render-only", action="store_true")
    a = ap.parse_args(argv)
    out_dir = os.path.abspath(a.out_dir)

    P = dict(V1)
    P.update(VERSIONS[a.version])
    t_all = time.time()

    bpy.ops.wm.read_factory_settings(use_empty=True)
    glb_dir = os.path.join(out_dir, "models", a.version)

    if a.render_only:
        glb_paths = {n: os.path.join(glb_dir, n + ".glb") for n in ASSET_ORDER}
    else:
        built = build_parts(P)
        glb_paths = export_glbs(built, out_dir, a.version)

    out_png = os.path.join(out_dir, "renders", "%s_1280x720.png" % a.version)
    render_secs = assemble_and_render(P, glb_paths, out_png)

    for n in ASSET_ORDER:
        if not os.path.exists(glb_paths[n]):
            print("MISSING_GLB", n)
            sys.exit(2)
    print("TRIAL_BUILD_OK version=%s glbs=%d render_png=%s render_secs=%.2f total_secs=%.2f" % (
        a.version, len(glb_paths), out_png, render_secs, time.time() - t_all))


if __name__ == "__main__":
    main()
