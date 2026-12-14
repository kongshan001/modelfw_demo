"""Shared helpers for 小铃 / Xiaoling — original wa-fu imouto anime girl.

Adapted from agent-probes/blender-anime-girl/scripts/build_qinghe.py (same repo,
T-20261121-029): scene reset, toon/emission materials, primitive mesh helpers,
ellipsoid face decals, 22-bone armature + nearest weighting, inverted-hull
outline, Principled export material variants.  All character design, palette,
proportions, outfit geometry, textures and animation below are new.

Blender 3.4.1 / EEVEE Legacy on this Intel Mac (4.2 EEVEE Next crashes).
"""

import math
import os

import bpy
import bmesh
from mathutils import Vector

PI = math.pi
TAU = PI * 2.0
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND = os.path.join(ROOT, 'xiaoling.blend')
GLB = os.path.join(ROOT, 'xiaoling.glb')
TEX = os.path.join(ROOT, 'textures')
os.makedirs(TEX, exist_ok=True)

# ── palette (sRGB hex → linear for shader sockets) ─────────────────────────

def srgb(hexstr):
    h = hexstr.lstrip('#')
    rgb = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
                 for c in rgb)


def hx(hexstr):
    h = hexstr.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


PAL = {
    # skin
    'skin': '#F8D9C4', 'skin_shadow': '#E5AE97', 'blush': '#F4A3A0',
    # indigo-dyed hair (藍染) — deliberately not black-to-orange
    'hair': '#2C3A63', 'hair_hi': '#5A72B4', 'hair_dark': '#1F2A4A',
    # teal-emerald eyes
    'iris': '#1E9E8F', 'iris_light': '#A9F2DD', 'iris_deep': '#0E4F4E',
    'iris_hi': '#E6B24A',
    # outfit
    'white': '#FAF4E8', 'white_shade': '#E4DACA',
    'haori': '#2E4272', 'haori_line': '#8FA6DA', 'haori_gold': '#D9B465',
    'red': '#C9372F', 'red_dark': '#962622', 'obi': '#A82A28',
    'obi_gold': '#E0B65A', 'hakama': '#C7362F', 'hakama_dark': '#93241F',
    'hakama_gold': '#E0B65A',
    'gold': '#E0B65A', 'gold_dark': '#A67C32',
    'maple': '#DE4A2E', 'maple_light': '#F29A3B',
    'sole': '#4A2622', 'sandal_strap': '#B6302A',
    # face lines
    'outline': '#241C2A', 'lash': '#2A2230', 'brow': '#3B3158',
    'mouth': '#B64A52',
}

# ── scene / material helpers ────────────────────────────────────────────────

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    sc.eevee.taa_render_samples = 32
    sc.eevee.use_gtao = True
    sc.eevee.gtao_distance = 0.16
    sc.eevee.use_bloom = True
    sc.eevee.bloom_intensity = 0.02
    sc.eevee.bloom_threshold = 1.0
    sc.eevee.bloom_radius = 5.0
    sc.render.resolution_x = 1440
    sc.render.resolution_y = 1800
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = 'PNG'
    sc.render.film_transparent = False
    sc.view_settings.view_transform = 'Standard'
    sc.view_settings.look = 'None'
    sc.view_settings.exposure = 0.0
    sc.render.fps = 24
    sc.frame_start = 0
    sc.frame_end = 48
    return sc


def link(o):
    bpy.context.collection.objects.link(o)
    return o


def set_in(node, names, value):
    for n in names:
        if n in node.inputs:
            node.inputs[n].default_value = value
            return True
    return False


EXPORT_SPEC = {}          # material name -> ('color', rgb) | ('tex', image)


def _base_out(nt):
    nodes, links = nt.nodes, nt.links
    nodes.clear()
    out = nodes.new('ShaderNodeOutputMaterial')
    out.location = (420, 0)
    return nodes, links, out


def mat_toon(name, hexcol=None, img=None, low=0.56, mid=0.82,
             bands=(0.0, 0.34, 0.70), backface=False):
    """EEVEE cel material: Diffuse → Shader-to-RGB → 3-band ramp × base color."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links, out = _base_out(m.node_tree)
    diff = nodes.new('ShaderNodeBsdfDiffuse')
    diff.location = (-520, 260)
    diff.inputs['Color'].default_value = (1, 1, 1, 1)
    s2r = nodes.new('ShaderNodeShaderToRGB')
    s2r.location = (-330, 260)
    ramp = nodes.new('ShaderNodeValToRGB')
    ramp.location = (-140, 260)
    cr = ramp.color_ramp
    cr.interpolation = 'CONSTANT'
    cr.elements[0].position = bands[0]
    cr.elements[0].color = (low * 0.88, low * 0.94, low, 1)
    cr.elements[1].position = bands[1]
    cr.elements[1].color = (mid * 0.96, mid * 0.98, mid, 1)
    e = cr.elements.new(bands[2])
    e.color = (1, 1, 1, 1)
    mix = nodes.new('ShaderNodeMixRGB')
    mix.blend_type = 'MULTIPLY'
    mix.location = (100, 180)
    mix.inputs['Fac'].default_value = 1.0
    emit = nodes.new('ShaderNodeEmission')
    emit.location = (260, 120)
    emit.inputs['Strength'].default_value = 1.0
    links.new(diff.outputs['BSDF'], s2r.inputs['Shader'])
    links.new(s2r.outputs['Color'], ramp.inputs['Fac'])
    links.new(ramp.outputs['Color'], mix.inputs['Color1'])
    if img is not None:
        tex = nodes.new('ShaderNodeTexImage')
        tex.image = img
        tex.location = (-330, -120)
        links.new(tex.outputs['Color'], mix.inputs['Color2'])
        EXPORT_SPEC[name] = ('tex', img)
    else:
        rgb = srgb(hexcol)
        mix.inputs['Color2'].default_value = (*rgb, 1)
        EXPORT_SPEC[name] = ('color', rgb)
    m.diffuse_color = (*srgb(hexcol or '#808080'), 1)
    links.new(mix.outputs['Color'], emit.inputs['Color'])
    links.new(emit.outputs['Emission'], out.inputs['Surface'])
    m.use_backface_culling = backface
    return m


def mat_flat(name, hexcol, rough=0.8, backface=False, blend=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links, out = _base_out(m.node_tree)
    b = nodes.new('ShaderNodeBsdfPrincipled')
    b.location = (200, 0)
    rgb = srgb(hexcol)
    set_in(b, ['Base Color'], (*rgb, 1))
    set_in(b, ['Roughness'], rough)
    set_in(b, ['Specular'], 0.2)
    links.new(b.outputs['BSDF'], out.inputs['Surface'])
    m.diffuse_color = (*rgb, 1)
    m.use_backface_culling = backface
    if blend:
        m.blend_method = 'BLEND'
        m.shadow_method = 'NONE'
    EXPORT_SPEC[name] = ('color', rgb)
    return m


def mat_emit(name, hexcol, strength=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links, out = _base_out(m.node_tree)
    emit = nodes.new('ShaderNodeEmission')
    emit.location = (200, 0)
    emit.inputs['Color'].default_value = (*srgb(hexcol), 1)
    emit.inputs['Strength'].default_value = strength
    links.new(emit.outputs['Emission'], out.inputs['Surface'])
    m.diffuse_color = (*srgb(hexcol), 1)
    EXPORT_SPEC[name] = ('color', srgb(hexcol))
    return m


def mat_emit_tex(name, img, strength=1.0, fallback='#1E9E8F'):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links, out = _base_out(m.node_tree)
    tex = nodes.new('ShaderNodeTexImage')
    tex.image = img
    tex.location = (-200, 0)
    emit = nodes.new('ShaderNodeEmission')
    emit.location = (120, 0)
    emit.inputs['Strength'].default_value = strength
    links.new(tex.outputs['Color'], emit.inputs['Color'])
    links.new(emit.outputs['Emission'], out.inputs['Surface'])
    m.diffuse_color = (*srgb(fallback), 1)
    EXPORT_SPEC[name] = ('tex', img)
    return m


# ── mesh helpers ────────────────────────────────────────────────────────────

PARTS = []


def register(o):
    PARTS.append(o)
    return o


def mesh_obj(name, verts, faces, material, uvs=None, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.validate(clean_customdata=False)
    me.update()
    if uvs is not None:
        layer = me.uv_layers.new(name='UVMap')
        for li, loop in enumerate(me.loops):
            layer.data[li].uv = uvs[loop.vertex_index]
    o = bpy.data.objects.new(name, me)
    link(o)
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = smooth
    return o


def sphere(name, loc, scale, material, seg=28, rings=18, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings,
                                         radius=1.0, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    o.rotation_euler = rot
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def cylinder(name, loc, radius, depth, material, rot=(0, 0, 0), verts=24):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius,
                                        depth=depth, location=loc,
                                        rotation=rot)
    o = bpy.context.object
    o.name = name
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def box(name, loc, scale, material, rot=(0, 0, 0), bevel=0.0, smooth=False):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if bevel > 0.0:
        b = o.modifiers.new('bevel', 'BEVEL')
        b.width = bevel
        b.segments = 2
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=b.name)
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = smooth
    return o


def torus(name, loc, major, minor, material, rot=(0, 0, 0), scale=(1, 1, 1),
          major_seg=32, minor_seg=8):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                     major_segments=major_seg,
                                     minor_segments=minor_seg,
                                     location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.data.materials.append(material)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def tube(name, points, radii, material, segments=24, cap_start=True,
         cap_end=True, uv_scale=1.0, y_scale=1.0):
    """Closed ring tube through points with per-ring radius."""
    verts, uvs, faces = [], [], []
    n = len(points)
    for ring_i, (p, r) in enumerate(zip(points, radii)):
        p = Vector(p)
        if ring_i == 0:
            tangent = Vector(points[1]) - p
        elif ring_i == n - 1:
            tangent = p - Vector(points[-2])
        else:
            tangent = Vector(points[ring_i + 1]) - Vector(points[ring_i - 1])
        q = tangent.to_track_quat('Z', 'Y')
        for i in range(segments):
            a = TAU * i / segments
            local = Vector((math.cos(a) * r, math.sin(a) * r * y_scale, 0.0))
            verts.append(tuple(p + q @ local))
            uvs.append((i / segments * uv_scale, ring_i / max(1, n - 1)))
    for ring_i in range(n - 1):
        start = ring_i * segments
        for i in range(segments):
            j = (i + 1) % segments
            faces.append((start + i, start + j,
                          start + segments + j, start + segments + i))
    if cap_start:
        base = len(verts)
        verts.append(tuple(Vector(points[0])))
        uvs.append((0.5, 0.0))
        for i in range(segments):
            j = (i + 1) % segments
            faces.append((base, j, i))
    if cap_end:
        base = len(verts)
        verts.append(tuple(Vector(points[-1])))
        uvs.append((0.5, 1.0))
        off = (n - 1) * segments
        for i in range(segments):
            j = (i + 1) % segments
            faces.append((base, off + i, off + j))
    return mesh_obj(name, verts, faces, material, uvs=uvs)


def blade(name, base, direction, length, width, thickness, material,
          sections=5, bend=(0, 0, 0), uv_flip=False):
    """Flat tapered hair / cloth blade with a raised centre ridge (quads)."""
    base = Vector(base)
    d = Vector(direction).normalized()
    bend = Vector(bend)
    verts, uvs, faces = [], [], []
    rings = []
    old_side = None
    for i in range(sections):
        t = i / sections
        p = base + d * (length * t) + bend * (t * t)
        tangent = (d + bend * (2.0 * t)).normalized()
        side = tangent.cross(Vector((0, 0, 1)))
        if side.length < 1e-5:
            side = tangent.cross(Vector((0, 1, 0)))
        side.normalize()
        if old_side is not None and side.dot(old_side) < 0:
            side = -side
        old_side = side
        normal = side.cross(tangent).normalized()
        w = width * (1.0 - t ** 1.8)
        th = thickness * (1.0 - t ** 1.5)
        cs = [side * -w,
              side * (-w * 0.45) + normal * th,
              normal * (th * 1.45),
              side * (w * 0.45) + normal * th,
              side * w,
              side * (w * 0.2) + normal * (-th * 0.5)]
        ring = []
        for k, off in enumerate(cs):
            verts.append(tuple(p + off))
            uvs.append(((t if not uv_flip else 1.0 - t), k / len(cs)))
            ring.append(len(verts) - 1)
        rings.append(ring)
    tip = base + d * length + bend
    verts.append(tuple(tip))
    uvs.append(((1.0 if not uv_flip else 0.0), 0.5))
    tip_i = len(verts) - 1
    for i in range(sections - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(len(a)):
            k2 = (k + 1) % len(a)
            faces.append((a[k], a[k2], b[k2], b[k]))
    a = rings[-1]
    for k in range(len(a)):
        k2 = (k + 1) % len(a)
        faces.append((a[k], a[k2], tip_i))
    r0 = rings[0]
    faces.append((r0[0], r0[4], r0[3], r0[2], r0[1]))
    return mesh_obj(name, verts, faces, material, uvs=uvs)


def ribbon(name, points, widths, material, normal_axis=(0, 1, 0)):
    """Flat ribbon strip along points; mirrors across `normal_axis`."""
    verts, uvs, faces = [], [], []
    n = len(points)
    prev_side = None
    rings = []
    axis = Vector(normal_axis)
    for i, (p, w) in enumerate(zip(points, widths)):
        p = Vector(p)
        tangent = (Vector(points[min(i + 1, n - 1)]) -
                   Vector(points[max(i - 1, 0)])).normalized()
        side = tangent.cross(axis)
        if side.length < 1e-5:
            side = Vector((1, 0, 0))
        side.normalize()
        if prev_side is not None and side.dot(prev_side) < 0:
            side = -side
        prev_side = side
        for k, off in enumerate((-1.0, 1.0)):
            verts.append(tuple(p + side * (w * off * 0.5)))
            uvs.append((0.5 + k * 0.5, i / max(1, n - 1)))
        rings.append((len(verts) - 2, len(verts) - 1))
    for i in range(n - 1):
        a0, a1 = rings[i]
        b0, b1 = rings[i + 1]
        faces.append((a0, a1, b1, b0))
    o = mesh_obj(name, verts, faces, material, uvs=uvs)
    o.data.materials[0].use_backface_culling = False
    return o


def panel(name, rows, angles, material, uv_v_repeat=1.0, uv_u_repeat=1.0,
          backface_cull=False):
    """Curved open cloth panel around Z.  angle 0 = front (-Y).
    rows: list of (z, r, y_scale) top→bottom or bottom→top; v = 0 at first row."""
    nang = len(angles)
    nrow = len(rows)
    verts, uvs, faces = [], [], []
    for ri, (z, r, ysc) in enumerate(rows):
        for ai, th in enumerate(angles):
            x = r * math.sin(th)
            y = -r * ysc * math.cos(th)
            verts.append((x, y, z))
            uvs.append((ai / (nang - 1) * uv_u_repeat,
                        ri / (nrow - 1) * uv_v_repeat))
    top_to_bottom = rows[0][0] > rows[-1][0]
    for ri in range(nrow - 1):
        a = ri * nang
        b = (ri + 1) * nang
        for ai in range(nang - 1):
            if top_to_bottom:
                faces.append((a + ai, b + ai, b + ai + 1, a + ai + 1))
            else:
                faces.append((a + ai, a + ai + 1, b + ai + 1, b + ai))
    o = mesh_obj(name, verts, faces, material, uvs=uvs, smooth=True)
    o.data.materials[0].use_backface_culling = backface_cull
    return o


def pleated_skirt(name, rows, material, n_ang=64, n_pleats=14,
                  pleat_depth=0.085, uv_v_repeat=1.0):
    """Closed bell skirt with soft knife pleats.  rows: (z, r, y_scale) top→bottom.
    UV: u = around (0..1 with seam at back), v = 0 at hem → 1 at waist."""
    nrow = len(rows)
    z_top = rows[0][0]
    z_bot = rows[-1][0]
    verts, uvs, faces = [], [], []
    for ri, (z, r, ysc) in enumerate(rows):
        s = (z_top - z) / (z_top - z_bot)          # 0 waist → 1 hem
        for ai in range(n_ang):
            th = TAU * ai / n_ang                  # 0 = front (-Y)
            wave = math.cos(th * n_pleats)
            rr = r * (1.0 + pleat_depth * (0.25 + 0.75 * s) * wave)
            x = rr * math.sin(th)
            y = -rr * ysc * math.cos(th)
            verts.append((x, y, z))
            uvs.append((ai / n_ang, (1.0 - ri / (nrow - 1)) * uv_v_repeat))
    for ri in range(nrow - 1):
        a = ri * n_ang
        b = (ri + 1) * n_ang
        for ai in range(n_ang):
            aj = (ai + 1) % n_ang
            faces.append((a + ai, b + ai, b + aj, a + aj))
    return mesh_obj(name, verts, faces, material, uvs=uvs, smooth=True)


def cloth_bag(name, top_center, width_top, width_mid, width_bot, length,
              thickness, material, sway=0.0, sections=5, uv_v_repeat=1.0):
    """Hanging rounded cloth bag (furisode sleeve pouch) — closed quad pillow."""
    cx, cy, cz = top_center
    verts, uvs, faces = [], [], []
    segs = 16
    rings = []
    for ri in range(sections + 1):
        t = ri / sections
        z = cz - length * t
        # width profile: rounded rectangle that closes at the bottom
        if ri == sections:
            w = width_bot * 0.35
            th = thickness * 0.35
        else:
            if t <= 0.55:
                k = t / 0.55
                w = width_top * (1 - k) + width_mid * k
            else:
                k = (t - 0.55) / 0.45
                w = width_mid * (1 - k) + width_bot * k
            th = thickness * (1.0 - 0.35 * t)
        ring = []
        for si in range(segs):
            a = TAU * si / segs
            # superellipse-ish cross-section (flatter faces, rounded edges)
            ca, sa = math.cos(a), math.sin(a)
            px = cx + sway * t * t + w * (abs(ca) ** 0.65) * (1 if ca >= 0 else -1)
            py = cy + th * (abs(sa) ** 0.65) * (1 if sa >= 0 else -1)
            verts.append((px, py, z))
            uvs.append((si / segs, (1.0 - t) * uv_v_repeat))
            ring.append(len(verts) - 1)
        rings.append(ring)
    for ri in range(sections):
        a, b = rings[ri], rings[ri + 1]
        for si in range(segs):
            sj = (si + 1) % segs
            faces.append((a[si], b[si], b[sj], a[sj]))
    # caps
    top_c = len(verts)
    verts.append((cx, cy, cz))
    uvs.append((0.5, uv_v_repeat))
    for si in range(segs):
        sj = (si + 1) % segs
        faces.append((top_c, rings[0][si], rings[0][sj]))
    bot_c = len(verts)
    verts.append((cx + sway, cy, cz - length))
    uvs.append((0.5, 0.0))
    for si in range(segs):
        sj = (si + 1) % segs
        faces.append((bot_c, rings[-1][sj], rings[-1][si]))
    return mesh_obj(name, verts, faces, material, uvs=uvs, smooth=True)


def star_leaf(name, center, normal, up, radius, material, points=5,
              inner=0.46, thickness=0.004):
    """Flat 5-point maple-ish leaf (extruded star) used for hairpin / floor decor."""
    c = Vector(center)
    n = Vector(normal).normalized()
    u = Vector(up).normalized()
    side = u.cross(n).normalized()
    u = n.cross(side).normalized()
    verts, uvs, faces = [], [], []
    ring = []
    for i in range(points * 2):
        a = PI * 0.5 + PI * i / points          # start pointing up
        r = radius if i % 2 == 0 else radius * inner
        local = side * (math.cos(a) * r) + u * (math.sin(a) * r)
        ring.append(local)
    # front (+n) and back (-n) faces
    for sgn, off in ((1, n * thickness * 0.5), (-1, -n * thickness * 0.5)):
        base = len(verts)
        verts.append(tuple(c + off))
        uvs.append((0.5, 0.5))
        for i in range(points * 2):
            verts.append(tuple(c + ring[i] + off))
            uvs.append((0.5 + 0.5 * math.cos(PI * i / points),
                        0.5 + 0.5 * math.sin(PI * i / points)))
        for i in range(points * 2):
            j = (i + 1) % (points * 2)
            if sgn > 0:
                faces.append((base, base + 1 + i, base + 1 + j))
            else:
                faces.append((base, base + 1 + j, base + 1 + i))
    # rim
    m = points * 2
    f0 = 1
    b0 = 1 + 1 + m
    for i in range(m):
        j = (i + 1) % m
        faces.append((f0 + i, b0 + i, b0 + j, f0 + j))
    return mesh_obj(name, verts, faces, material, uvs=uvs, smooth=False)


# face is an ellipsoid: used to hug eye / brow / blush decals to the head
FACE_C = (0.0, 0.0, 1.258)
FACE_R = (0.118, 0.103, 0.114)


def face_y(x, z):
    t = 1.0 - (x / FACE_R[0]) ** 2 - ((z - FACE_C[2]) / FACE_R[2]) ** 2
    return -FACE_R[1] * math.sqrt(max(0.02, t))


def face_patch(name, cx, cz, rx, rz, material, offset=0.005, rings=4,
               segs=40, surf=None):
    """Oval decal hugging the face surface (analytic ellipsoid or ray-cast)."""
    fy = surf or face_y
    verts, uvs, faces = [], [], []
    verts.append((cx, fy(cx, cz) - offset, cz))
    uvs.append((0.5, 0.5))
    for ri in range(1, rings + 1):
        f = ri / rings
        for si in range(segs):
            a = TAU * si / segs
            dx = math.cos(a) * rx * f
            dz = math.sin(a) * rz * f
            x, z = cx + dx, cz + dz
            verts.append((x, fy(x, z) - offset, z))
            uvs.append((0.5 + dx / (2 * rx), 0.5 + dz / (2 * rz)))
    for si in range(segs):
        j = (si + 1) % segs
        faces.append((0, 1 + si, 1 + j))
    for ri in range(1, rings):
        a = 1 + (ri - 1) * segs
        b = 1 + ri * segs
        for si in range(segs):
            j = (si + 1) % segs
            faces.append((a + si, b + si, b + j, a + j))
    return mesh_obj(name, verts, faces, material, uvs=uvs)


def face_band(name, cx, cz, rx, rz, a0, a1, width, material, offset=0.006,
              segs=24, inner=0.88, surf=None):
    """Curved band over the face surface — eyelash line / brow."""
    fy = surf or face_y
    verts, uvs, faces = [], [], []
    for i in range(segs + 1):
        a = a0 + (a1 - a0) * i / segs
        for k, f in ((0, 1.0), (1, inner)):
            x = cx + math.cos(a) * rx * f
            z = cz + math.sin(a) * rz * f - (width if k else 0.0)
            verts.append((x, fy(x, z) - offset, z))
            uvs.append((i / segs, k))
    for i in range(segs):
        a = i * 2
        faces.append((a, a + 1, a + 3, a + 2))
    o = mesh_obj(name, verts, faces, material, uvs=uvs)
    o.data.materials[0].use_backface_culling = False
    return o


# ── armature ────────────────────────────────────────────────────────────────

ARM = None
BONES = {}
DEFORM = ['hips', 'spine', 'chest', 'neck', 'head',
          'shoulder.L', 'upper_arm.L', 'forearm.L', 'hand.L',
          'shoulder.R', 'upper_arm.R', 'forearm.R', 'hand.R',
          'thigh.L', 'shin.L', 'foot.L', 'toe.L',
          'thigh.R', 'shin.R', 'foot.R', 'toe.R']


def build_armature():
    global ARM
    arm_data = bpy.data.armatures.new('XiaolingRig')
    ARM = link(bpy.data.objects.new('XiaolingRig', arm_data))
    bpy.context.view_layer.objects.active = ARM
    bpy.ops.object.mode_set(mode='EDIT')

    def bone(name, head, tail, parent=None, connect=False, deform=True):
        b = arm_data.edit_bones.new(name)
        b.head = head
        b.tail = tail
        b.use_deform = deform
        if parent:
            b.parent = arm_data.edit_bones[parent]
            b.use_connect = connect
        BONES[name] = (Vector(head), Vector(tail))
        return b

    bone('root', (0, 0, 0), (0, 0, 0.12), deform=False)
    bone('hips', (0, 0, 0.700), (0, 0, 0.770), 'root')
    bone('spine', (0, 0, 0.770), (0, 0, 0.860), 'hips', True)
    bone('chest', (0, 0, 0.860), (0, 0, 0.975), 'spine', True)
    bone('neck', (0, 0, 0.975), (0, 0, 1.068), 'chest', True)
    bone('head', (0, 0, 1.068), (0, 0, 1.368), 'neck', True)
    for s, sy in (('L', 1.0), ('R', -1.0)):
        bone('shoulder.' + s, (sy * 0.015, 0, 0.970),
             (sy * 0.100, 0, 0.968), 'chest')
        bone('upper_arm.' + s, (sy * 0.100, 0, 0.968),
             (sy * 0.186, -0.006, 0.888), 'shoulder.' + s, True)
        bone('forearm.' + s, (sy * 0.186, -0.006, 0.888),
             (sy * 0.252, -0.012, 0.806), 'upper_arm.' + s, True)
        bone('hand.' + s, (sy * 0.252, -0.012, 0.806),
             (sy * 0.300, -0.016, 0.752), 'forearm.' + s, True)
        bone('thigh.' + s, (sy * 0.066, 0, 0.700),
             (sy * 0.070, 0, 0.405), 'hips')
        bone('shin.' + s, (sy * 0.070, 0, 0.405),
             (sy * 0.072, 0, 0.095), 'thigh.' + s, True)
        bone('foot.' + s, (sy * 0.072, 0, 0.095),
             (sy * 0.072, -0.100, 0.035), 'shin.' + s, True)
        bone('toe.' + s, (sy * 0.072, -0.100, 0.035),
             (sy * 0.072, -0.150, 0.028), 'foot.' + s, True)
    bpy.ops.object.mode_set(mode='OBJECT')
    return ARM


# ── weighting ───────────────────────────────────────────────────────────────

def _dist(p, a, b):
    ab = b - a
    t = 0.0 if ab.length_squared < 1e-10 else max(
        0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
    return (p - (a + ab * t)).length


def weight_nearest(o, names, k=2, power=4.0, floor=1e-4):
    groups = {n: o.vertex_groups.new(name=n) for n in names}
    acc = {n: [] for n in names}
    for v in o.data.vertices:
        p = v.co
        ds = sorted((_dist(p, *BONES[n]), n) for n in names)[:k]
        total = 0.0
        vals = []
        for d, n in ds:
            w = 1.0 / ((d + floor) ** power)
            vals.append((n, w))
            total += w
        for n, w in vals:
            acc[n].append((v.index, w / total))
    for n, entries in acc.items():
        for idx, w in entries:
            groups[n].add([idx], w, 'REPLACE')
    return o


def weight_rigid(o, bone_name):
    vg = o.vertex_groups.new(name=bone_name)
    vg.add(list(range(len(o.data.vertices))), 1.0, 'REPLACE')
    return o


# ── joining / outline ───────────────────────────────────────────────────────

def join_union(parts, name, voxel=None, smooth=0.0, iters=2):
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    o = bpy.context.object
    o.name = name
    if voxel:
        rem = o.modifiers.new('voxel', 'REMESH')
        rem.mode = 'VOXEL'
        rem.voxel_size = voxel
        rem.use_smooth_shade = True
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=rem.name)
    if smooth > 0.0:
        sm = o.modifiers.new('smooth', 'SMOOTH')
        sm.factor = smooth
        sm.iterations = iters
        bpy.ops.object.modifier_apply(modifier=sm.name)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def join_character(arm):
    bpy.ops.object.select_all(action='DESELECT')
    for o in PARTS:
        o.select_set(True)
    bpy.context.view_layer.objects.active = PARTS[0]
    bpy.ops.object.join()
    char = bpy.context.object
    char.name = 'Xiaoling'
    char.data.name = 'XiaolingMesh'
    char.parent = arm
    char.matrix_parent_inverse.identity()
    mod = char.modifiers.new('Armature', 'ARMATURE')
    mod.object = arm
    mod.use_vertex_groups = True
    return char


# decal-like materials are skipped by the inverted-hull outline shell
DECAL_MATS = {'EyeWhite', 'EyeIris', 'Pupil', 'EyeHighlight', 'Lash',
              'Brow', 'Blush', 'Mouth', 'SkinShadow'}


def add_outline(char, mat, thickness=0.0032):
    out = char.copy()
    out.data = char.data.copy()
    out.name = 'Xiaoling_Outline'
    link(out)
    out.parent = char.parent
    out.matrix_parent_inverse.identity()
    normals = [v.normal.copy() for v in out.data.vertices]
    for v, n in zip(out.data.vertices, normals):
        v.co += n * thickness
    skip = {i for i, slot in enumerate(out.material_slots)
            if slot.material and slot.material.name.split('.')[0] in DECAL_MATS}
    bm = bmesh.new()
    bm.from_mesh(out.data)
    if skip:
        kill = [f for f in bm.faces if f.material_index in skip]
        bmesh.ops.delete(bm, geom=kill, context='FACES')
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(out.data)
    bm.free()
    out.data.materials.clear()
    out.data.materials.append(mat)
    for p in out.data.polygons:
        p.material_index = 0
    out['role'] = 'outline_shell'
    return out


# ── GLB export with engine-friendly Principled variants ─────────────────────

def build_export_materials():
    cache = {}
    for name, (kind, val) in EXPORT_SPEC.items():
        m = bpy.data.materials.new(name + '_glTF')
        m.use_nodes = True
        nodes, links = m.node_tree.nodes, m.node_tree.links
        b = nodes.get('Principled BSDF')
        if kind == 'tex':
            tex = nodes.new('ShaderNodeTexImage')
            tex.image = val
            tex.location = (-320, 180)
            links.new(tex.outputs['Color'], b.inputs['Base Color'])
        else:
            set_in(b, ['Base Color'], (*val, 1))
        set_in(b, ['Roughness'], 0.8)
        set_in(b, ['Metallic'], 0.0)
        if name == 'OutlineMat':
            m.use_backface_culling = True
            set_in(b, ['Base Color'], (*val, 1))
            m.diffuse_color = (*val, 1)
        base = val if kind == 'color' else srgb(PAL['skin'])
        m.diffuse_color = (base[0], base[1], base[2], 1)
        cache[name] = m
    return cache


def export_glb(char, outline, arm, animated=True):
    export_mats = build_export_materials()
    originals = []
    for o in (char, outline):
        for slot in o.material_slots:
            if slot.material and slot.material.name in export_mats:
                originals.append((slot, slot.material))
                slot.material = export_mats[slot.material.name]
    bpy.ops.object.select_all(action='DESELECT')
    arm.select_set(True)
    char.select_set(True)
    outline.select_set(True)
    bpy.context.view_layer.objects.active = arm
    kwargs = dict(filepath=GLB, export_format='GLB', use_selection=True,
                  export_apply=False, export_yup=True, export_texcoords=True,
                  export_normals=True, export_materials='EXPORT')
    if animated:
        kwargs.update(export_animations=True, export_nla_strips=False,
                      export_nla_strips_merged_animation_name='Idle',
                      export_frame_range=True, export_force_sampling=True,
                      export_anim_single_armature=True)
    else:
        kwargs.update(export_animations=False)
    bpy.ops.export_scene.gltf(**kwargs)
    for slot, mat in originals:
        slot.material = mat
    print('SISTER_GLB_WRITTEN', GLB, os.path.getsize(GLB))
