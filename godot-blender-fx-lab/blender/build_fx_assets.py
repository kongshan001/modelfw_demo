"""Original FX mesh set for the Blender -> Godot FX lab (T-20261213-001).

Run with Blender 3.4.1:
  /Applications/Blender.app/Contents/MacOS/Blender -b -P blender/build_fx_assets.py

Outputs (assets/):
  koi/koi_kohaku.glb  3-bone skinned koi, 40-frame Swim loop, vertex colors
  koi/koi_showa.glb   black/red/white variant
  koi/koi_ogon.glb    gold variant
  fx/ribbon.glb       6-bone tapered band, 60-frame Flutter loop, UV + vertex colors
  fx/slash_arc.glb    tapered crescent band, UV along the arc
  fx/magic_ring.glb   concentric annulus + spokes + runes, planar UV

All geometry, colors, rigs and animation are authored here; no third-party assets.
Every export applies object transforms, keeps Y-up and embeds materials.
"""

import bpy
import json
import math
import os
import struct
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSET_KOI = os.path.join(ROOT, "assets", "koi")
ASSET_FX = os.path.join(ROOT, "assets", "fx")
REPORT = os.path.join(ROOT, "blender", "export_report.json")
BLEND = os.path.join(ROOT, "blender", "fx_lab_assets.blend")

for d in (ASSET_KOI, ASSET_FX, os.path.dirname(REPORT)):
    os.makedirs(d, exist_ok=True)

# ---------------------------------------------------------------- utilities


def srgb(hex_str):
    h = hex_str.lstrip("#")
    out = []
    for i in range(0, 6, 2):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return tuple(out)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(a[i] * (1.0 - t) + b[i] * t for i in range(3))


def scale3(c, f):
    return tuple(min(1.0, max(0.0, c[i] * f)) for i in range(3))


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a))) if b != a else 0.0
    return t * t * (3.0 - 2.0 * t)


class MeshBuilder:
    def __init__(self):
        self.verts = []
        self.faces = []
        self.colors = []          # per vertex, linear rgb
        self.loop_uvs = []        # flattened, one (u,v) per loop
        self.weights = {}         # group -> {vertex_index: weight}

    def vert(self, p, color):
        self.verts.append(tuple(p))
        self.colors.append(tuple(color))
        return len(self.verts) - 1

    def face(self, idxs, uvs):
        assert len(idxs) == len(uvs)
        self.faces.append(tuple(idxs))
        self.loop_uvs.extend(uvs)

    def weight(self, idx, groups):
        total = sum(groups.values())
        if total <= 0:
            return
        for name, w in groups.items():
            if w <= 0:
                continue
            d = self.weights.setdefault(name, {})
            d[idx] = d.get(idx, 0.0) + w / total

    def to_object(self, name, material):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.verts, [], self.faces)
        me.update()
        uv = me.uv_layers.new(name="UVMap")
        for i, t in enumerate(self.loop_uvs):
            uv.data[i].uv = t
        attr = me.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="POINT")
        for i, c in enumerate(self.colors):
            attr.data[i].color = (c[0], c[1], c[2], 1.0)
        me.color_attributes.active_color_index = 0
        me.color_attributes.render_color_index = 0
        for poly in me.polygons:
            poly.use_smooth = True
        me.use_auto_smooth = True
        me.auto_smooth_angle = math.radians(55.0)
        me.materials.append(material)
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        for gname, weights in self.weights.items():
            vg = ob.vertex_groups.new(name=gname)
            for vi, w in weights.items():
                vg.add([vi], w, "REPLACE")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        return ob


def vcol_material(name, roughness=0.55, metallic=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = False
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Col"
    attr.location = (-320, 220)
    nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def make_armature(name, bones):
    """bones: list of (name, head, tail, parent_name, roll_axis)."""
    am = bpy.data.armatures.new(name)
    ao = bpy.data.objects.new(name, am)
    bpy.context.collection.objects.link(ao)
    bpy.context.view_layer.objects.active = ao
    bpy.ops.object.mode_set(mode="EDIT")
    created = {}
    for bname, head, tail, parent, roll in bones:
        eb = am.edit_bones.new(bname)
        eb.head = Vector(head)
        eb.tail = Vector(tail)
        eb.align_roll(Vector(roll))
        if parent:
            eb.parent = created[parent]
            eb.use_connect = True
        created[bname] = eb
    bpy.ops.object.mode_set(mode="OBJECT")
    return ao


def bind(mesh_obj, arm_obj):
    mod = mesh_obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm_obj
    mesh_obj.parent = arm_obj


def key_rotation(arm_obj, frame, bone_name, euler, quat=False):
    pb = arm_obj.pose.bones[bone_name]
    pb.rotation_mode = "QUATERNION" if quat else "XYZ"
    if quat:
        pb.rotation_quaternion = euler
        pb.keyframe_insert("rotation_quaternion", frame=frame)
    else:
        pb.rotation_euler = euler
        pb.keyframe_insert("rotation_euler", frame=frame)


def smooth_action(action):
    for fc in action.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = "BEZIER"
            kp.handle_left_type = "AUTO_CLAMPED"
            kp.handle_right_type = "AUTO_CLAMPED"


def export_glb(path, objs, animated, frame_start=0, frame_end=0, apply_mods=False):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    scene = bpy.context.scene
    scene.frame_start = frame_start
    scene.frame_end = frame_end
    scene.frame_set(frame_start)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=apply_mods,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_colors=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_animations=animated,
        export_nla_strips=False,
        export_frame_range=animated,
        export_force_sampling=True,
        export_optimize_animation_size=False,
        export_anim_single_armature=True,
        export_skins=True,
        export_extras=True,
        export_cameras=False,
        export_lights=False,
    )
    print("EXPORTED", path, os.path.getsize(path), "bytes")


# ---------------------------------------------------------------- koi

KOI_PALETTES = {
    "kohaku": {"base": srgb("#f4efe3"), "accent": srgb("#d8503c"), "dark": srgb("#2a2220")},
    "showa": {"base": srgb("#f3eee2"), "accent": srgb("#d14a35"), "dark": srgb("#1d1b20")},
    "ogon": {"base": srgb("#f6d98c"), "accent": srgb("#c98a2e"), "dark": srgb("#8a5a17")},
}


def koi_color(variant, t, theta, z):
    pal = KOI_PALETTES[variant]
    base = pal["base"]
    c = base
    if variant == "ogon":
        c = mix(srgb("#c98a2e"), srgb("#f8e4a0"), 0.55 + 0.45 * math.cos(theta * 2.0 + t * 9.0))
    else:
        c = mix(base, pal["accent"], 0.0)
        blobs = [(0.20, 0.9, 0.17, 1.10), (0.46, -0.7, 0.20, 1.25),
                 (0.72, 2.3, 0.15, 1.00), (0.58, 3.0, 0.12, 0.90)]
        if variant == "showa":
            sumi = 0.5 + 0.5 * math.sin(t * 17.0 + theta * 2.1 + 1.2)
            if sumi > 0.78:
                c = mix(c, pal["dark"], 0.94)
            blobs = blobs[:3]
        for bt, ba, st, sa in blobs:
            d = abs(math.atan2(math.sin(theta - ba), math.cos(theta - ba)))
            g = math.exp(-((t - bt) / st) ** 2 - (d / sa) ** 2)
            if g > 0.22:
                c = mix(c, pal["accent"], smoothstep(0.22, 0.64, g))
    # cream belly
    if z < -0.015:
        c = mix(c, srgb("#fff8ea"), 0.22 * smoothstep(0.0, 0.06, -z))
    # eyes: two dark dots near the head
    eye_d = min(abs(math.atan2(math.sin(theta), math.cos(theta))),
                abs(math.atan2(math.sin(theta - math.pi), math.cos(theta - math.pi))))
    if 0.075 < t < 0.135 and eye_d < 0.34:
        c = mix(c, pal["dark"], 0.95)
    # subtle dorsal darkening
    if z > 0.045:
        c = scale3(c, 0.90)
    return c


def koi_bone_weights(y):
    def g(center, sigma):
        return math.exp(-((y - center) / sigma) ** 2)
    w = {"Root": g(0.18, 0.15), "Mid": g(-0.02, 0.13), "Tail": g(-0.26, 0.17)}
    if y < -0.34:
        w = {"Tail": 1.0}
    return w


def build_koi(variant):
    pal_name = "Koi" + variant.capitalize()
    mat = vcol_material(pal_name + "Skin", roughness=0.48)
    mb = MeshBuilder()
    rings = 26
    seg = 14
    y_head, y_tail = 0.32, -0.34

    def profile(t):
        w = 0.006 + 0.062 * math.sin(math.pi * min(1.0, t * 1.04)) ** 0.92
        h = 0.008 + 0.084 * math.sin(math.pi * min(1.0, t * 1.02)) ** 0.88
        w *= 1.0 - 0.42 * t
        h *= 1.0 - 0.30 * t
        return w, h

    ring_index = []
    for i in range(rings):
        t = i / (rings - 1)
        y = y_head + (y_tail - y_head) * t
        w, h = profile(t)
        row = []
        for j in range(seg):
            th = math.tau * j / seg
            x = w * math.cos(th)
            z = h * math.sin(th)
            if z < 0:
                z *= 0.82
            col = koi_color(variant, t, th, z)
            vi = mb.vert((x, y, z), col)
            mb.weight(vi, koi_bone_weights(y))
            row.append(vi)
        ring_index.append(row)

    for i in range(rings - 1):
        for j in range(seg):
            j2 = (j + 1) % seg
            a, b = ring_index[i][j], ring_index[i][j2]
            c, d = ring_index[i + 1][j2], ring_index[i + 1][j]
            u0, u1 = j / seg, (j + 1) / seg
            v0, v1 = i / (rings - 1), (i + 1) / (rings - 1)
            mb.face((a, b, c, d), ((u0, v0), (u1, v0), (u1, v1), (u0, v1)))

    # caps
    head_tip = mb.vert((0, y_head + 0.012, 0), koi_color(variant, 0.0, 0.0, 0.0))
    tail_tip = mb.vert((0, y_tail - 0.012, 0), koi_color(variant, 1.0, 0.0, 0.0))
    mb.weight(head_tip, koi_bone_weights(y_head))
    mb.weight(tail_tip, koi_bone_weights(y_tail))
    for j in range(seg):
        j2 = (j + 1) % seg
        mb.face((head_tip, ring_index[0][j], ring_index[0][j2]),
                ((0.5, 0.0), (j / seg, 0.0), ((j + 1) / seg, 0.0)))
        mb.face((tail_tip, ring_index[-1][j2], ring_index[-1][j]),
                ((0.5, 1.0), ((j + 1) / seg, 1.0), (j / seg, 1.0)))

    # caudal fin (fan in the y-z plane, forked)
    root = (0.0, -0.335, 0.0)
    root_i = mb.vert(root, koi_color(variant, 0.95, 0.0, 0.0))
    mb.weight(root_i, koi_bone_weights(-0.335))
    perimeter = []
    n = 9
    for k in range(n):
        s = k / (n - 1)
        z = -0.145 + 0.29 * s
        y = -0.615 + 0.085 * (1.0 - abs(2.0 * s - 1.0))
        x = 0.008 * math.sin(s * math.tau * 1.5)
        col = mix(srgb("#f3d7c2"), srgb("#e59a7f"), 0.35 + 0.4 * abs(2 * s - 1))
        vi = mb.vert((x, y, z), col)
        mb.weight(vi, {"Tail": 1.0})
        perimeter.append(vi)
    for k in range(n - 1):
        mb.face((root_i, perimeter[k], perimeter[k + 1]),
                ((0.0, 0.0), (k / (n - 1), 1.0), ((k + 1) / (n - 1), 1.0)))

    # pectoral fins
    for side in (-1, 1):
        p0 = (0.050 * side, 0.095, -0.012)
        p1 = (0.205 * side, 0.030, -0.040)
        p2 = (0.150 * side, 0.115, 0.010)
        base = (0.038 * side, 0.130, 0.000)
        col = mix(srgb("#eecbb6"), srgb("#d98e74"), 0.38)
        idxs = []
        for p in (base, p0, p1, p2):
            vi = mb.vert(p, col)
            mb.weight(vi, koi_bone_weights(p[1]))
            idxs.append(vi)
        mb.face((idxs[0], idxs[1], idxs[2]), ((0, 0), (0.5, 0), (1, 1)))
        mb.face((idxs[0], idxs[2], idxs[3]), ((0, 0), (1, 1), (0.5, 0.2)))

    # dorsal fin ridge
    ridge = [(0.12, 0.075), (0.02, 0.088), (-0.10, 0.070), (-0.22, 0.040)]
    tops = [(0.10, 0.150), (-0.01, 0.170), (-0.13, 0.145), (-0.24, 0.095)]
    ridge_idx = []
    top_idx = []
    for (y, z) in ridge:
        col = mix(koi_color(variant, (y_head - y) / (y_head - y_tail), 1.57, z), srgb("#eecbb6"), 0.3)
        vi = mb.vert((0.0, y, z), col)
        mb.weight(vi, koi_bone_weights(y))
        ridge_idx.append(vi)
    for (y, z) in tops:
        col = mix(srgb("#f2d9c8"), srgb("#dfa48c"), 0.38)
        vi = mb.vert((0.0, y, z), col)
        mb.weight(vi, koi_bone_weights(y))
        top_idx.append(vi)
    for k in range(len(ridge) - 1):
        mb.face((ridge_idx[k], top_idx[k], top_idx[k + 1], ridge_idx[k + 1]),
                ((k / 3.0, 0.0), (k / 3.0, 1.0), ((k + 1) / 3.0, 1.0), ((k + 1) / 3.0, 0.0)))

    ob = mb.to_object("Koi" + variant.capitalize(), mat)

    rig = make_armature("KoiRig" + variant.capitalize(), [
        ("Root", (0, 0.18, 0), (0, 0.0, 0), None, (0, 0, 1)),
        ("Mid", (0, 0.0, 0), (0, -0.17, 0), "Root", (0, 0, 1)),
        ("Tail", (0, -0.17, 0), (0, -0.42, 0), "Mid", (0, 0, 1)),
    ])
    bind(ob, rig)

    # 40-frame swim loop (24 fps). Lateral sway = local Z rotation.
    action = bpy.data.actions.new("Swim")
    action.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = action
    for f in range(0, 41, 5):
        p = math.tau * f / 40.0
        key_rotation(rig, f, "Root", (0.018 * math.sin(p * 2.0), 0.0, 0.055 * math.sin(p)))
        key_rotation(rig, f, "Mid", (0.0, 0.0, 0.105 * math.sin(p - 0.65)))
        key_rotation(rig, f, "Tail", (0.0, 0.0, 0.21 * math.sin(p - 1.30)))
    smooth_action(action)

    out = os.path.join(ASSET_KOI, "koi_%s.glb" % variant)
    export_glb(out, [rig, ob], True, 0, 40, apply_mods=False)
    return out


# ---------------------------------------------------------------- ribbon

def build_ribbon():
    mat = vcol_material("RibbonStreamer", roughness=0.32)
    mb = MeshBuilder()
    rows = 20
    top = srgb("#63f2d4")
    mid = srgb("#77c9ff")
    tip = srgb("#b478ff")
    prev = None
    for i in range(rows):
        t = i / (rows - 1)
        z = -1.58 * t
        cx = 0.09 * math.sin(t * math.pi * 1.25) + 0.02 * math.sin(t * math.pi * 4.0)
        w = 0.24 * (1.0 - 0.58 * t) * (0.86 + 0.14 * math.sin(t * 7.0))
        c = mix(top, mid, smoothstep(0.0, 0.55, t))
        c = mix(c, tip, smoothstep(0.45, 1.0, t))
        left = mb.vert((cx - w, 0.0, z), c)
        right = mb.vert((cx + w, 0.0, z), c)
        mb.weight(left, ribbon_weights(t))
        mb.weight(right, ribbon_weights(t))
        if prev:
            p0, p1 = prev
            mb.face((p0, p1, right, left),
                    ((prev_t, 0.0), (prev_t, 1.0), (t, 1.0), (t, 0.0)))
        prev = (left, right)
        prev_t = t
    ob = mb.to_object("RibbonStreamer", mat)

    bones = []
    names = []
    seg = 6
    length = 1.56
    for i in range(seg):
        z0 = -length * i / seg
        z1 = -length * (i + 1) / seg
        name = "Ribbon%02d" % i
        bones.append((name, (0, 0, z0), (0, 0, z1), names[-1] if names else None, (1, 0, 0)))
        names.append(name)
    rig = make_armature("RibbonRig", bones)
    bind(ob, rig)

    action = bpy.data.actions.new("Flutter")
    action.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = action
    for f in range(0, 61, 5):
        p = math.tau * f / 60.0
        for i, name in enumerate(names):
            amp = 0.055 + 0.032 * i
            key_rotation(rig, f, name, (
                0.035 * math.sin(p * 1.5 + i * 0.7),
                0.0,
                amp * math.sin(p + i * 0.95),
            ))
    smooth_action(action)

    out = os.path.join(ASSET_FX, "ribbon.glb")
    export_glb(out, [rig, ob], True, 0, 60, apply_mods=False)
    return out


def ribbon_weights(t):
    # t is 0 at the anchor, 1 at the tip; blend the two nearest bones.
    seg = 6
    pos = t * seg
    i0 = max(0, min(seg - 1, int(math.floor(pos))))
    frac = pos - i0
    groups = {}
    groups["Ribbon%02d" % i0] = 1.0 - frac
    if i0 + 1 < seg:
        groups["Ribbon%02d" % (i0 + 1)] = frac
    else:
        groups["Ribbon%02d" % i0] = 1.0
    return groups


# ---------------------------------------------------------------- slash arc

def build_slash_arc():
    mat = vcol_material("SlashArc", roughness=0.25)
    mb = MeshBuilder()
    cols = 65
    radius = 1.15
    z_center = 0.78
    white = srgb("#fff6d8")
    gold = srgb("#ffc46b")
    cyan = srgb("#7ce9ff")
    rows = []
    for r_i, v in enumerate((0.0, 0.5, 1.0)):
        row = []
        for i in range(cols):
            t = i / (cols - 1)
            a = math.radians(-66.0 + 132.0 * t)
            width = 0.20 * math.sin(math.pi * t) ** 0.72
            off = (v - 0.5) * 2.0 * width
            x = (radius + off) * math.sin(a)
            z = (radius + off) * math.cos(a) - z_center
            y = 0.085 * math.sin(math.pi * t) + 0.015 * math.cos(a * 3.0)
            edge = abs(v - 0.5) * 2.0
            c = mix(white, gold, 0.35 + 0.35 * edge)
            c = mix(c, cyan, 0.42 * edge ** 2)
            vi = mb.vert((x, y, z), c)
            row.append(vi)
        rows.append(row)
    for r in range(2):
        for i in range(cols - 1):
            a, b = rows[r][i], rows[r + 1][i]
            c, d = rows[r + 1][i + 1], rows[r][i + 1]
            mb.face((a, b, c, d), ((i / (cols - 1), r / 2.0),
                                    (i / (cols - 1), (r + 1) / 2.0),
                                    ((i + 1) / (cols - 1), (r + 1) / 2.0),
                                    ((i + 1) / (cols - 1), r / 2.0)))
    ob = mb.to_object("SlashArc", mat)
    out = os.path.join(ASSET_FX, "slash_arc.glb")
    export_glb(out, [ob], False, 0, 0, apply_mods=True)
    return out


# ---------------------------------------------------------------- magic ring

def build_magic_ring():
    mat = vcol_material("MagicRing", roughness=0.3, metallic=0.15)
    mb = MeshBuilder()
    cyan = srgb("#63efd8")
    blue = srgb("#7fb6ff")
    gold = srgb("#ffd28a")
    seg = 64

    def planar_uv(x, y):
        return (x / 3.2 + 0.5, y / 3.2 + 0.5)

    def add_annulus(r0, r1, segments, c0, c1):
        inner, outer = [], []
        for i in range(segments):
            a = math.tau * i / segments
            x0, y0 = r0 * math.cos(a), r0 * math.sin(a)
            x1, y1 = r1 * math.cos(a), r1 * math.sin(a)
            inner.append(mb.vert((x0, y0, 0), c0))
            outer.append(mb.vert((x1, y1, 0), c1))
        for i in range(segments):
            j = (i + 1) % segments
            mb.face((inner[i], outer[i], outer[j], inner[j]),
                    (planar_uv(*mb.verts[inner[i]][:2]), planar_uv(*mb.verts[outer[i]][:2]),
                     planar_uv(*mb.verts[outer[j]][:2]), planar_uv(*mb.verts[inner[j]][:2])))

    def add_spoke(angle, r0, r1, half_w, color):
        ca, sa = math.cos(angle), math.sin(angle)
        nx, ny = -sa * half_w, ca * half_w
        pts = [(r0 * ca + nx, r0 * sa + ny), (r0 * ca - nx, r0 * sa - ny),
               (r1 * ca - nx, r1 * sa - ny), (r1 * ca + nx, r1 * sa + ny)]
        ids = [mb.vert((p[0], p[1], 0), color) for p in pts]
        mb.face(tuple(ids), tuple(planar_uv(*p) for p in pts))

    def add_diamond(angle, radius, size, color):
        ca, sa = math.cos(angle), math.sin(angle)
        pts = [(size, 0), (0, size * 0.55), (-size, 0), (0, -size * 0.55)]
        ids = []
        for rx, ry in pts:
            x = radius * ca + rx * ca - ry * sa
            y = radius * sa + rx * sa + ry * ca
            ids.append(mb.vert((x, y, 0), color))
        mb.face(tuple(ids), tuple((0.5, 0.5) for _ in ids))

    # concentric rings
    add_annulus(1.44, 1.50, seg, cyan, gold)
    add_annulus(1.18, 1.205, seg, blue, cyan)
    add_annulus(0.905, 0.925, seg, blue, cyan)
    add_annulus(0.355, 0.375, seg, cyan, blue)
    # spokes
    for i in range(8):
        add_spoke(math.tau * i / 8 + math.pi / 8, 0.40, 1.17, 0.0075, mix(blue, cyan, 0.4))
    # rune ticks
    for i in range(32):
        a = math.tau * i / 32
        r1 = 1.40 if i % 2 == 0 else 1.34
        add_spoke(a, 1.225, r1, 0.0065, mix(cyan, gold, 0.35 if i % 2 else 0.8))
    # diamonds on the mid ring
    for i in range(8):
        add_diamond(math.tau * i / 8, 1.30, 0.033, mix(gold, cyan, 0.25))
    # inner crescent arcs
    for q in range(4):
        base = math.tau * q / 4 + 0.22
        inner, outer = [], []
        steps = 16
        for i in range(steps + 1):
            a = base + math.radians(52.0) * (i / steps)
            inner.append(mb.vert((0.60 * math.cos(a), 0.60 * math.sin(a), 0), mix(cyan, blue, 0.35)))
            outer.append(mb.vert((0.665 * math.cos(a), 0.665 * math.sin(a), 0), mix(cyan, gold, 0.35)))
        for i in range(steps):
            mb.face((inner[i], outer[i], outer[i + 1], inner[i + 1]),
                    ((0, 0), (0, 1), (1, 1), (1, 0)))
    ob = mb.to_object("MagicRing", mat)
    out = os.path.join(ASSET_FX, "magic_ring.glb")
    export_glb(out, [ob], False, 0, 0, apply_mods=True)
    return out


# ---------------------------------------------------------------- report

def parse_glb(path):
    data = open(path, "rb").read()
    magic, version, total = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67, "not a GLB: " + path
    offset = 12
    j = None
    bin_len = 0
    while offset < total:
        clen, ctype = struct.unpack_from("<II", data, offset)
        chunk = data[offset + 8:offset + 8 + clen]
        if ctype == 0x4E4F534A:
            j = json.loads(chunk)
        elif ctype == 0x004E4942:
            bin_len = clen
        offset += 8 + clen + ((4 - clen % 4) % 4)
    prims = []
    tri = 0
    for mesh in j.get("meshes", []):
        for p in mesh["primitives"]:
            attrs = sorted(p["attributes"].keys())
            prims.append(attrs)
            idx = p.get("indices")
            if idx is not None:
                tri += j["accessors"][idx]["count"] // 3
            else:
                tri += j["accessors"][p["attributes"]["POSITION"]]["count"] // 3
    pos_min, pos_max = None, None
    for mesh in j.get("meshes", []):
        for p in mesh["primitives"]:
            acc = j["accessors"][p["attributes"]["POSITION"]]
            if "min" in acc:
                mn, mx = acc["min"], acc["max"]
                pos_min = mn if pos_min is None else [min(pos_min[i], mn[i]) for i in range(3)]
                pos_max = mx if pos_max is None else [max(pos_max[i], mx[i]) for i in range(3)]
    anims = []
    for anim in j.get("animations", []):
        dur = 0.0
        for s in anim["samplers"]:
            acc = j["accessors"][s["input"]]
            if "max" in acc:
                dur = max(dur, acc["max"][0])
        anims.append({"name": anim.get("name", ""), "duration": round(dur, 4),
                      "channels": len(anim["channels"])})
    skins = [{"joints": len(s.get("joints", []))} for s in j.get("skins", [])]
    return {
        "file": os.path.relpath(path, ROOT),
        "bytes": len(data),
        "bin_bytes": bin_len,
        "nodes": len(j.get("nodes", [])),
        "meshes": len(j.get("meshes", [])),
        "triangles": tri,
        "primitives": prims,
        "materials": [m.get("name", "") for m in j.get("materials", [])],
        "skins": skins,
        "animations": anims,
        "aabb_min": [round(v, 4) for v in pos_min] if pos_min else None,
        "aabb_max": [round(v, 4) for v in pos_max] if pos_max else None,
        "images": len(j.get("images", [])),
    }


def reimport_check(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    try:
        bpy.ops.import_scene.gltf(filepath=path)
    except Exception as e:
        return {"ok": False, "error": str(e)}
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    arms = [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]
    tris = sum(len(o.data.loop_triangles) if o.data.loop_triangles else 0 for o in meshes)
    for o in meshes:
        o.data.calc_loop_triangles()
    tris = sum(len(o.data.loop_triangles) for o in meshes)
    return {
        "ok": True,
        "meshes": len(meshes),
        "armatures": len(arms),
        "bones": sum(len(a.data.bones) for a in arms),
        "actions": sorted(a.name for a in bpy.data.actions),
        "triangles": tris,
    }


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 24

    built = []
    for variant in ("kohaku", "showa", "ogon"):
        built.append(build_koi(variant))
    built.append(build_ribbon())
    built.append(build_slash_arc())
    built.append(build_magic_ring())

    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    report = {"generator": "godot-blender-fx-lab/blender/build_fx_assets.py",
              "blender": bpy.app.version_string, "assets": []}
    for path in built:
        info = parse_glb(path)
        info["reimport"] = reimport_check(path)
        report["assets"].append(info)
        print("REPORT", info["file"], "tris=%d" % info["triangles"],
              "skins=%s" % info["skins"], "anims=%s" % info["animations"],
              "reimport=%s" % info["reimport"])
    with open(REPORT, "w") as f:
        json.dump(report, f, indent=2)
    print("FX_ASSETS_BUILD_OK assets=%d" % len(report["assets"]))


if __name__ == "__main__":
    main()
