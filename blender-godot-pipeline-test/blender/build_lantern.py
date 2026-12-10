"""Build an original low-poly wooden lantern and run the Blender 3.4.1 -> glTF/GLB
round-trip test for T-20261210-001 (Blender -> Godot zero-cost asset pipeline).

Everything here is generated from scratch (no external meshes/textures).
Outputs:
  assets/props/lantern/lantern_correct.glb   clean: transforms applied, Y-up, embedded 64x64 palette
  assets/props/lantern/lantern_lod1.glb      decimate 0.35 LOD variant
  assets/props/lantern/lantern_wrong.glb     deliberate error: un-applied scale/rotation/location
  assets/props/lantern/lantern_zup.glb       deliberate error: +Y up disabled (Z-up GLB)
  blender/lantern_palette.png                palette texture (source of the embedded image)
  blender/preview_lantern.png                EEVEE Legacy beauty preview
  blender/lantern_build.blend                editable scene
  blender/export_report.json                 machine-readable export/GLB facts

Run:
  /Applications/Blender.app/Contents/MacOS/Blender -b -P blender/build_lantern.py
"""

import hashlib
import json
import math
import os
import struct

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ASSET_DIR = os.path.join(ROOT, "assets", "props", "lantern")
os.makedirs(ASSET_DIR, exist_ok=True)

REPORT = {
    "task": "T-20261210-001",
    "asset": "WoodLantern (original, project-owned)",
    "blender_version": bpy.app.version_string,
    "python": os.sys.version.split()[0],
    "unit_system": "metric, scale_length=1.0 (1 Blender unit = 1 m)",
    "exports": [],
}

# ---------------------------------------------------------------- helpers


def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_to_linear_rgba(h):
    h = h.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    return (srgb_to_linear(r), srgb_to_linear(g), srgb_to_linear(b), 1.0)


def make_palette_image():
    """64x64 palette: 3 columns x 2 rows of flat swatches. UVs sample swatch centres."""
    width = height = 64
    cols, rows = 3, 2
    colors = [
        "#8a5a33",  # 0 wood
        "#4f3320",  # 1 wood_dark
        "#f2e2bf",  # 2 paper
        "#3c4148",  # 3 metal
        "#b2412f",  # 4 accent (red lacquer)
        "#e8c98f",  # 5 paper_warm
    ]
    img = bpy.data.images.new("LanternPalette", width, height, alpha=False)
    img.colorspace_settings.name = "sRGB"
    pixels = [0.0] * (width * height * 4)
    for idx, hx in enumerate(colors):
        col = idx % cols
        row = idx // cols
        hx = hx.lstrip("#")
        # Write raw sRGB values: Blender saves generated float buffers 1:1 into the
        # PNG, so pre-linearising here would double-darken the texture (verified).
        rgba = (int(hx[0:2], 16) / 255.0, int(hx[2:4], 16) / 255.0,
                int(hx[4:6], 16) / 255.0, 1.0)
        x0 = round(col * width / cols)
        x1 = round((col + 1) * width / cols)
        y0 = round(row * height / rows)
        y1 = round((row + 1) * height / rows)
        for y in range(y0, y1):
            for x in range(x0, x1):
                p = (y * width + x) * 4
                pixels[p:p + 4] = rgba
    img.pixels[:] = pixels
    path = os.path.join(HERE, "lantern_palette.png")
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    img.pack()
    return img


def swatch_center(idx):
    col = idx % 3
    row = idx // 3
    return ((col + 0.5) / 3.0, (row + 0.5) / 2.0)


def assign_swatch(obj, idx):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv = mesh.uv_layers.active
    center = swatch_center(idx)
    for loop_uv in uv.data:
        loop_uv.uv = center


def add_box(name, size, loc, swatch, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    assign_swatch(obj, swatch)
    return obj


def add_cone(name, radius, depth, loc, swatch, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cone_add(
        vertices=4, radius1=radius, radius2=0.0, depth=depth,
        end_fill_type="NGON", location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    assign_swatch(obj, swatch)
    return obj


def add_torus(name, major, minor, loc, swatch, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_torus_add(
        location=loc, rotation=rot, major_radius=major, minor_radius=minor,
        major_segments=12, minor_segments=6)
    obj = bpy.context.active_object
    obj.name = name
    assign_swatch(obj, swatch)
    return obj


def join_objects(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = name
    joined.data.name = name + "Mesh"
    return joined


def finalize_object(obj, cursor_at_origin=True):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    if cursor_at_origin:
        bpy.context.scene.cursor.location = (0.0, 0.0, 0.0)
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    for poly in obj.data.polygons:
        poly.use_smooth = False
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


# ---------------------------------------------------------------- build

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.unit_settings.system = "METRIC"
scene.unit_settings.scale_length = 1.0

palette_img = make_palette_image()

mat = bpy.data.materials.new("LanternPalette")
mat.use_nodes = True
nodes = mat.node_tree.nodes
links = mat.node_tree.links
for node in list(nodes):
    nodes.remove(node)
out = nodes.new("ShaderNodeOutputMaterial")
bsdf = nodes.new("ShaderNodeBsdfPrincipled")
tex = nodes.new("ShaderNodeTexImage")
tex.image = palette_img
tex.interpolation = "Closest"
bsdf.inputs["Roughness"].default_value = 0.86
bsdf.inputs["Metallic"].default_value = 0.0
links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
mat.diffuse_color = hex_to_linear_rgba("#8a5a33")

parts = []
# heights: base 0-0.06, posts 0.06-0.62, cap 0.62-0.67, roof 0.67-0.85, finial 0.85-0.90,
# handle torus centre 0.965 -> total height ~1.05 m
parts.append(add_box("Base", (0.36, 0.36, 0.06), (0, 0, 0.03), 1))          # wood_dark
parts.append(add_box("PaperBox", (0.24, 0.24, 0.52), (0, 0, 0.34), 2))       # paper
for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
    parts.append(add_box(
        "Post", (0.035, 0.035, 0.56), (0.145 * sx, 0.145 * sy, 0.34), 0))    # wood
# red lacquer rails (bottom + top on each of the 4 sides)
for z in (0.105, 0.575):
    for d in (1, -1):
        parts.append(add_box("RailX", (0.31, 0.025, 0.03), (0, 0.145 * d, z), 4))
        parts.append(add_box("RailY", (0.025, 0.31, 0.03), (0.145 * d, 0, z), 4))
parts.append(add_box("TopCap", (0.36, 0.36, 0.05), (0, 0, 0.645), 1))        # wood_dark
parts.append(add_cone("Roof", 0.25, 0.18, (0, 0, 0.76), 1,
                      rot=(0, 0, math.radians(45))))                          # wood_dark
parts.append(add_box("Finial", (0.05, 0.05, 0.05), (0, 0, 0.875), 3))        # metal
parts.append(add_torus("Handle", 0.075, 0.012, (0, 0, 0.965), 3,
                       rot=(math.radians(90), 0, 0)))                         # metal

lantern = join_objects(parts, "WoodLantern")
lantern.data.materials.clear()
lantern.data.materials.append(mat)
tri_count = finalize_object(lantern)
lantern["asset_id"] = "test-wood-lantern"
lantern["license"] = "Original (project-owned) T-20261210-001"
lantern["units"] = "metric; 1 unit = 1 m; +Y up in glTF; front = Blender -Y"

# LOD1 = decimate 0.35
bpy.ops.object.select_all(action="DESELECT")
lantern.select_set(True)
bpy.context.view_layer.objects.active = lantern
bpy.ops.object.duplicate()
lod1 = bpy.context.active_object
lod1.name = "WoodLantern_LOD1"
lod1.data = lod1.data.copy()
lod1.data.name = "WoodLantern_LOD1Mesh"
dec = lod1.modifiers.new("Decimate", "DECIMATE")
dec.ratio = 0.35
lod1.data.calc_loop_triangles()
lod1_tris = len(lod1.data.loop_triangles)

# Wrong variant: un-applied scale / rotation / location (a classic "forgot Ctrl+A")
bpy.ops.object.select_all(action="DESELECT")
lantern.select_set(True)
bpy.context.view_layer.objects.active = lantern
bpy.ops.object.duplicate()
wrong = bpy.context.active_object
wrong.name = "WoodLantern_Wrong"
wrong.data = wrong.data.copy()
wrong.data.name = "WoodLantern_WrongMesh"
wrong.scale = (1.6, 1.6, 1.6)
wrong.rotation_euler = (math.radians(8), 0.0, math.radians(25))
wrong.location = (-0.5, 0.4, 0.0)

# ---------------------------------------------------------------- export


def export_glb(obj, filename, yup=True, extra_note=""):
    path = os.path.join(ASSET_DIR, filename)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    kwargs = dict(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=yup,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_texcoords=True,
        export_normals=True,
        export_animations=False,
        export_cameras=False,
        export_lights=False,
        export_extras=True,
    )
    valid = set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())
    kwargs = {k: v for k, v in kwargs.items() if k in valid or k == "filepath"}
    bpy.ops.export_scene.gltf(**kwargs)
    entry = parse_glb(path)
    entry["file"] = filename
    entry["note"] = extra_note
    entry["export_options"] = {k: (str(v) if k != "filepath" else filename)
                               for k, v in kwargs.items()}
    REPORT["exports"].append(entry)
    print("EXPORT %-22s %8d bytes  tris=%s  nodes=%s" % (
        filename, entry["bytes"], entry["triangles"], entry["node_summary"]))
    return path


def parse_glb(path):
    with open(path, "rb") as f:
        data = f.read()
    magic, version, _length = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67, "bad GLB magic in " + path
    json_len, json_type = struct.unpack_from("<II", data, 12)
    gltf = json.loads(data[20:20 + json_len].decode("utf-8"))
    prim = gltf["meshes"][0]["primitives"][0]
    pos_accessor = gltf["accessors"][prim["attributes"]["POSITION"]]
    tris = 0
    mode = prim.get("mode", 4)
    if "indices" in prim and mode == 4:
        tris = gltf["accessors"][prim["indices"]]["count"] // 3
    nodes = []
    for node in gltf.get("nodes", []):
        nodes.append({
            "name": node.get("name", ""),
            "translation": node.get("translation", [0, 0, 0]),
            "rotation_quat_xyzw": node.get("rotation", [0, 0, 0, 1]),
            "scale": node.get("scale", [1, 1, 1]),
        })
    return {
        "bytes": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
        "glb_version": version,
        "generator": gltf.get("asset", {}).get("generator", ""),
        "up_axis": "Y (glTF spec)" if gltf.get("asset", {}).get("generator") else "?",
        "nodes": nodes,
        "node_summary": ", ".join(n["name"] or "<unnamed>" for n in nodes),
        "triangles": tris,
        "vertices": pos_accessor["count"],
        "position_min": pos_accessor.get("min"),
        "position_max": pos_accessor.get("max"),
        "materials": [m.get("name", "") for m in gltf.get("materials", [])],
        "images": len(gltf.get("images", [])),
        "textures": len(gltf.get("textures", [])),
        "extensions_used": gltf.get("extensionsUsed", []),
    }


export_glb(lantern, "lantern_correct.glb", yup=True,
           extra_note="clean export: all transforms applied, origin at base centre")
export_glb(lod1, "lantern_lod1.glb", yup=True,
           extra_note="decimate ratio 0.35 applied at export via export_apply")
export_glb(wrong, "lantern_wrong.glb", yup=True,
           extra_note="deliberate: scale 1.6 / rot Z 25deg / loc (-0.5,0.4,0) NOT applied")
export_glb(lantern, "lantern_zup.glb", yup=False,
           extra_note="deliberate: export_yup=False, height will lie along Z")

lod1_glb_tris = next(e["triangles"] for e in REPORT["exports"]
                     if e["file"] == "lantern_lod1.glb")
REPORT["mesh"] = {
    "name": "WoodLantern",
    "triangles_lod0": tri_count,
    "triangles_lod1": lod1_glb_tris,
    "lod1_source": "Decimate modifier ratio 0.35, applied by export_apply at export",
    "materials": 1,
    "texture": "lantern_palette.png 64x64 (embedded in GLB)",
    "dimensions_note": "0.36 m x 0.36 m footprint, ~1.05 m tall including handle",
}

# ---------------------------------------------------------------- preview

# Only the clean lantern belongs in the beauty render; keep the error/LOD variants
# in the GLB outputs but out of the camera.
for variant in (lod1, wrong):
    variant.hide_render = True

world = bpy.data.worlds.new("PreviewWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
bg.inputs[0].default_value = (0.025, 0.032, 0.04, 1.0)
bg.inputs[1].default_value = 1.0

bpy.ops.mesh.primitive_plane_add(size=6.0, location=(0, 0, 0))
ground = bpy.context.active_object
ground.name = "PreviewGround"
gmat = bpy.data.materials.new("PreviewGround")
gmat.use_nodes = True
gb = next(n for n in gmat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
gb.inputs["Base Color"].default_value = hex_to_linear_rgba("#3c4038")
gb.inputs["Roughness"].default_value = 0.95
ground.data.materials.append(gmat)

key = bpy.data.lights.new("Key", "AREA")
key.energy = 320.0
key.size = 2.2
key.color = (1.0, 0.83, 0.62)
key_obj = bpy.data.objects.new("Key", key)
key_obj.location = (2.4, -2.6, 2.6)
scene.collection.objects.link(key_obj)
key_obj.rotation_euler = (math.radians(52), 0.0, math.radians(40))

fill = bpy.data.lights.new("Fill", "AREA")
fill.energy = 110.0
fill.size = 3.0
fill.color = (0.55, 0.7, 1.0)
fill_obj = bpy.data.objects.new("Fill", fill)
fill_obj.location = (-2.6, -1.6, 1.8)
scene.collection.objects.link(fill_obj)
fill_obj.rotation_euler = (math.radians(65), 0.0, math.radians(-55))

rim = bpy.data.lights.new("Rim", "SUN")
rim.energy = 1.6
rim.color = (1.0, 0.55, 0.35)
rim_obj = bpy.data.objects.new("Rim", rim)
rim_obj.location = (0.0, 2.5, 2.0)
scene.collection.objects.link(rim_obj)
rim_obj.rotation_euler = (math.radians(-60), 0.0, math.radians(15))

cam_data = bpy.data.cameras.new("PreviewCam")
cam_data.lens = 50
cam = bpy.data.objects.new("PreviewCam", cam_data)
scene.collection.objects.link(cam)
cam.location = (1.8, -2.3, 1.4)
target = bpy.data.objects.new("CamTarget", None)
target.location = (0.0, 0.0, 0.55)
scene.collection.objects.link(target)
track = cam.constraints.new("TRACK_TO")
track.target = target
track.track_axis = "TRACK_NEGATIVE_Z"
track.up_axis = "UP_Y"
scene.camera = cam

scene.render.engine = "BLENDER_EEVEE"
scene.render.resolution_x = 960
scene.render.resolution_y = 540
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = os.path.join(HERE, "preview_lantern.png")
try:
    scene.eevee.taa_render_samples = 32
except AttributeError:
    pass
bpy.ops.render.render(write_still=True)

# ---------------------------------------------------------------- save

blend_path = os.path.join(HERE, "lantern_build.blend")
bpy.ops.wm.save_as_mainfile(filepath=blend_path)

REPORT["preview_png"] = "blender/preview_lantern.png"
REPORT["blend"] = "blender/lantern_build.blend"
REPORT["palette_png"] = "blender/lantern_palette.png"
with open(os.path.join(HERE, "export_report.json"), "w", encoding="utf-8") as f:
    json.dump(REPORT, f, ensure_ascii=False, indent=2)

print("BUILD_LANTERN_OK tris_lod0=%d tris_lod1=%d exports=%d" % (
    tri_count, lod1_tris, len(REPORT["exports"])))
