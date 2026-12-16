"""Build the 《流浪地球3》 opening-shot procedural replica in Blender 3.4.1.

  /Applications/Blender.app/Contents/MacOS/Blender -b -P scripts/build_we3.py

Everything (terrain, 03 geodesic dome, launch tower, A-frame crane, planetary-engine
ring, monolith towers, vehicles, aircraft, snow, mist, lights, cameras, compositor)
is generated procedurally with bpy/mathutils. No external meshes/textures/images.
The only built-in asset used is Blender's default font (Bfont) for the digits "03".

Outputs: wandering_earth3.blend, wandering_earth3.glb, logs/build_report.json
Last line: WE3_BUILD_OK ...
"""
import json
import math
import os
import random
import sys
import time

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
from we3_common import (Geo, srgb_hex, fbm, ridged, smoothstep, make_mat, make_emit_mat,  # noqa: E402
                        make_mist_mat, make_snow_mat, new_collection)

# ------------------------------------------------------------------ constants
FPS = 12
FRAME_END = 143            # 144 frames -> 12.0 s
RES = (1280, 720)

DOME_C = (-75.0, 60.0)
DOME_R = 23.0
DECK_TOP = 23.0
SPH_Z = DECK_TOP + DOME_R          # 46.0
TOWER_C = (-175.0, 115.0)
TOWER_H = 96.0
CRANE_C = (-75.0, 245.0)
RING_C = (20.0, 900.0)
RING_RI = 350.0
RING_WALL_T = 12.0
RING_TOP = 92.0
RING_CROWN_OUT = 420.0
RING_RIM_OUT = 432.0
RING_SLOPE_OUT = 480.0
RING_TOWER_R = 312.0
RING_N_TOWERS = 26
RING_SEGS = 192
CUT_FRAME = 84             # hard cut to shot B (7.0 s)

NEAR_RECT = (-520.0, 520.0, -420.0, 1420.0)   # x0, x1, y0, y1 of high-res terrain


# ------------------------------------------------------------------ terrain
def terrain_h(x, y):
    r = math.hypot(x - RING_C[0], y - RING_C[1])
    # rolling snow plain
    h = 3.2 * fbm(x * 0.0045, y * 0.0045, 3, seed=1.0) + 0.9 * fbm(x * 0.03, y * 0.03, 2, seed=2.0)
    # flatten around the dome / tower complex
    d_flat = max(abs(x + 115.0) - 135.0, abs(y - 55.0) - 120.0)
    m_flat = 1.0 - smoothstep(-30.0, 70.0, d_flat)
    h *= (1.0 - 0.85 * m_flat)
    # north mountain range
    m_n = smoothstep(1480.0, 2080.0, y)
    h += m_n * (28.0 + 300.0 * ridged(x * 0.0016 + 3.1, y * 0.0016 + 7.7, 4, seed=3.0))
    # side ranges (east / west)
    m_s = smoothstep(0.0, 420.0, abs(x) - 560.0) * smoothstep(-250.0, 250.0, y)
    h += m_s * (24.0 + 190.0 * ridged(x * 0.0019 - 1.7, y * 0.0019 + 2.2, 4, seed=4.0))
    # foreground snow ridge west of the dome complex (seen bottom-left at 9.6 s)
    h += 17.0 * math.exp(-(((x + 262.0) / 70.0) ** 2 + ((y + 15.0) / 48.0) ** 2)) * \
        (0.75 + 0.25 * fbm(x * 0.02, y * 0.02, 2, seed=5.0))
    # low snowy rise east of the tower (ref 12.5 s right foreground)
    h += 11.0 * math.exp(-(((x + 12.0) / 55.0) ** 2 + ((y - 44.0) / 42.0) ** 2)) * \
        (0.7 + 0.3 * fbm(x * 0.025, y * 0.025, 2, seed=6.0))
    # crater interior: flattened floor
    m_in = 1.0 - smoothstep(335.0, 360.0, r)
    h_in = 0.55 * fbm(x * 0.012, y * 0.012, 2, seed=7.0) + 0.18 * fbm(x * 0.05, y * 0.05, 1, seed=8.0)
    h = h * (1.0 - m_in) + h_in * m_in
    # berm around ring outer slope
    h += 12.0 * smoothstep(436.0, 478.0, r) * (1.0 - smoothstep(478.0, 610.0, r))
    return h


def build_terrain_grid(name, xs, ys, mats, skip_cells_inside=None, smooth=True):
    nx, ny = len(xs), len(ys)
    verts = []
    for j in range(ny):
        y = ys[j]
        for i in range(nx):
            x = xs[i]
            verts.append((x, y, terrain_h(x, y)))
    faces = []

    def inside(x0, x1, y0, y1):
        return x0 >= NEAR_RECT[0] and x1 <= NEAR_RECT[1] and y0 >= NEAR_RECT[2] and y1 <= NEAR_RECT[3]

    for j in range(ny - 1):
        for i in range(nx - 1):
            if skip_cells_inside and inside(xs[i], xs[i + 1], ys[j], ys[j + 1]):
                continue
            a = j * nx + i
            faces.append((a, a + 1, a + nx + 1, a + nx))
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    for m in mats:
        me.materials.append(m)
    # material by slope: steep faces -> rock (mat 1)
    mi = [1 if p.normal.z < 0.80 else 0 for p in me.polygons]
    me.polygons.foreach_set('material_index', mi)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# ------------------------------------------------------------------ materials + fog
def apply_depth_fog(mat, fog_col=(0.40, 0.47, 0.50, 1.0), start=60.0, end=1400.0,
                    power=0.7, maxfac=0.86):
    """Mix Principled base colour toward fog colour using EEVEE Camera Data 'View Z Depth'."""
    if not mat.use_nodes:
        return
    nt = mat.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    if bsdf is None:
        return
    sock = bsdf.inputs['Base Color']
    cd = nt.nodes.new('ShaderNodeCameraData')
    sub = nt.nodes.new('ShaderNodeMath'); sub.operation = 'SUBTRACT'; sub.inputs[1].default_value = start
    mx = nt.nodes.new('ShaderNodeMath'); mx.operation = 'MAXIMUM'; mx.inputs[1].default_value = 0.0
    dv = nt.nodes.new('ShaderNodeMath'); dv.operation = 'DIVIDE'; dv.inputs[1].default_value = (end - start)
    mn = nt.nodes.new('ShaderNodeMath'); mn.operation = 'MINIMUM'; mn.inputs[1].default_value = 1.0
    pw = nt.nodes.new('ShaderNodeMath'); pw.operation = 'POWER'; pw.inputs[1].default_value = power
    ml = nt.nodes.new('ShaderNodeMath'); ml.operation = 'MULTIPLY'; ml.inputs[1].default_value = maxfac
    nt.links.new(cd.outputs['View Z Depth'], sub.inputs[0])
    nt.links.new(sub.outputs[0], mx.inputs[0])
    nt.links.new(mx.outputs[0], dv.inputs[0])
    nt.links.new(dv.outputs[0], mn.inputs[0])
    nt.links.new(mn.outputs[0], pw.inputs[0])
    nt.links.new(pw.outputs[0], ml.inputs[0])
    mix = nt.nodes.new('ShaderNodeMixRGB')
    mix.blend_type = 'MIX'
    mix.inputs['Color2'].default_value = fog_col
    if sock.is_linked:
        src = sock.links[0].from_socket
        nt.links.new(src, mix.inputs['Color1'])
    else:
        mix.inputs['Color1'].default_value = sock.default_value
    nt.links.new(mix.outputs['Color'], sock)
    nt.links.new(ml.outputs[0], mix.inputs['Fac'])


def make_materials():
    M = {}
    M['snow'] = make_snow_mat('MAT_TerrainSnow')
    M['rock'] = make_mat('MAT_Rock', '#3d484e', rough=0.9, spec=0.2)
    M['ice_dark'] = make_mat('MAT_IceDark', '#4e5c63', rough=0.8, spec=0.25)
    M['steel_dark'] = make_mat('MAT_SteelDark', '#2b353a', rough=0.55, metal=0.65)
    M['steel_mid'] = make_mat('MAT_SteelMid', '#46545b', rough=0.5, metal=0.55)
    M['steel_light'] = make_mat('MAT_SteelLight', '#7c8a91', rough=0.55, metal=0.35)
    M['dome'] = make_mat('MAT_DomePanel', '#c5cdd0', rough=0.42, metal=0.12, spec=0.55)
    M['dome_seam'] = make_mat('MAT_DomeCore', '#4b5860', rough=0.7)
    M['text'] = make_mat('MAT_TextDark', '#14191b', rough=0.6)
    M['yellow'] = make_mat('MAT_MachineryYellow', '#c39a35', rough=0.5, metal=0.15)
    M['orange'] = make_mat('MAT_MachineryOrange', '#b25a2a', rough=0.55, metal=0.1)
    M['veh_gray'] = make_mat('MAT_VehicleGray', '#5b676d', rough=0.6, metal=0.2)
    M['veh_white'] = make_mat('MAT_VehicleWhite', '#aab4b8', rough=0.6, metal=0.1)
    M['track'] = make_mat('MAT_TrackDark', '#3a444a', rough=0.75, metal=0.2)
    M['core_dark'] = make_mat('MAT_CraterCoreDark', '#4f5e65', rough=0.85, spec=0.15)
    M['core_mid'] = make_mat('MAT_CraterCoreMid', '#84949a', rough=0.85, spec=0.15)
    # emissive materials (no fog mix: lamps stay bright in haze)
    M['emit_warm'] = make_emit_mat('MAT_EmitWarm', '#fff2d8', 5.5)
    M['emit_cool'] = make_emit_mat('MAT_EmitCool', '#d9efff', 4.2)
    M['emit_red'] = make_emit_mat('MAT_EmitRed', '#ff2a1c', 7.5)
    M['snowflake'] = make_emit_mat('MAT_Snowflake', '#e1e8ea', 0.95)
    return M


# ------------------------------------------------------------------ 03 dome
def build_dome(col, M):
    cx, cy = DOME_C
    C = Vector((cx, cy, SPH_Z))
    # --- geodesic panels (icosphere subdiv 3, shrunk toward centroid, on radius R)
    g = Geo()
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
    for f in bm.faces:
        vs = [v.co.copy() for v in f.verts]
        cen = (vs[0] + vs[1] + vs[2]) / 3.0
        pts = []
        for v in vs:
            p = (cen + (v - cen) * 0.955).normalized()
            pts.append(C + p * DOME_R)
        g.tri(pts[0], pts[1], pts[2], 0)
    n_tris = len(bm.faces)
    bm.free()
    dome_panels = g.build('Dome_Panels', [M['dome']], collection=col)
    # --- dark core sphere (shows through panel seams)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=DOME_R * 0.982)
    bmesh.ops.translate(bm, verts=bm.verts, vec=C)
    me = bpy.data.meshes.new('Dome_Core')
    bm.to_mesh(me)
    bm.free()
    me.materials.append(M['dome_seam'])
    for p in me.polygons:
        p.use_smooth = True
    dome_core = bpy.data.objects.new('Dome_Core', me)
    col.objects.link(dome_core)

    # --- "03" + sub text wrapped onto the sphere, facing the camera side (south-south-east)
    n = Vector((0.30, -0.95, 0.06)).normalized()
    up0 = Vector((0, 0, 1))
    t_up = (up0 - n * n.dot(up0)).normalized()
    t_right = t_up.cross(n).normalized()

    def text_mesh(body, height, offset_y, wrap_r, extrude=0.0):
        cu = bpy.data.curves.new('txt_cur', 'FONT')
        cu.body = body
        cu.align_x = 'CENTER'
        cu.align_y = 'CENTER'
        cu.size = 1.0
        cu.extrude = extrude
        cu.fill_mode = 'BOTH'
        ob = bpy.data.objects.new('txt_tmp', cu)
        bpy.context.scene.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        for o in bpy.context.selected_objects:
            o.select_set(False)
        ob.select_set(True)
        bpy.ops.object.convert(target='MESH')
        ob = bpy.context.view_layer.objects.active
        me = ob.data
        xs = [v.co.x for v in me.vertices]
        ys = [v.co.y for v in me.vertices]
        w = max(xs) - min(xs)
        h = max(ys) - min(ys)
        mx = (max(xs) + min(xs)) / 2.0
        my = (max(ys) + min(ys)) / 2.0
        s = height / max(h, 1e-6)
        g = Geo()
        for p in me.polygons:
            pts = []
            for vi in p.vertices:
                v = me.vertices[vi].co
                lx = (v.x - mx) * s
                ly = (v.y - my) * s + offset_y
                d = n * wrap_r + t_right * lx + t_up * ly
                pts.append(C + d.normalized() * (DOME_R + 0.32))
            if len(pts) == 3:
                g.tri(pts[0], pts[1], pts[2], 0)
            elif len(pts) >= 4:
                for k in range(1, len(pts) - 1):
                    g.tri(pts[0], pts[k], pts[k + 1], 0)
        bpy.data.objects.remove(ob, do_unlink=True)
        return g, w * s

    g03, w03 = text_mesh('03', 7.6, 0.6, DOME_R)
    gsub, _ = text_mesh('PLANETARY ENGINE 03  UEG', 0.85, -5.0, DOME_R)
    for f in gsub.f:
        pass
    g03.v.extend(gsub.v)
    base = len(g03.v) - len(gsub.v)
    for f, m in zip(gsub.f, gsub.mi):
        g03.f.append(tuple(i + base for i in f))
        g03.mi.append(m)
    dome_text = g03.build('Dome_Text', [M['text']], collection=col)

    # --- platform (deck + 4 legs + braces + equipment + bridge to tower deck)
    g = Geo()
    SD, SM, SL, YL, TR = 0, 1, 2, 3, 4
    g.box((cx, cy, DECK_TOP - 1.0), (32, 32, 2.0), SM)
    g.box((cx, cy, DECK_TOP + 0.25), (33, 33, 0.5), SL)          # light rim lip
    for sx in (-1, 1):
        for sy in (-1, 1):
            lx, ly = cx + sx * 11.0, cy + sy * 11.0
            g.box((lx, ly, 10.5), (3.4, 3.4, 21.0), SD)
            g.box((lx, ly, 21.0), (4.4, 4.4, 1.6), SM)
    # side cross braces (X) under deck
    for i, (ax, ay, bx, by) in enumerate([
            (cx - 11, cy - 11, cx + 11, cy - 11), (cx + 11, cy - 11, cx + 11, cy + 11),
            (cx + 11, cy + 11, cx - 11, cy + 11), (cx - 11, cy + 11, cx - 11, cy - 11)]):
        g.beam((ax, ay, 2.0), (bx, by, 20.5), 0.9, SD)
        g.beam((ax, ay, 20.5), (bx, by, 2.0), 0.9, SD)
        g.beam((ax, ay, 20.6), (bx, by, 20.6), 1.1, SD)
    # deck equipment boxes + mast
    for k, (ox, oy, sx, sy, sz) in enumerate([(-12, -12, 4, 3, 1.6), (12.5, -11, 3.5, 4, 1.4),
                                               (-12.5, 12, 3.5, 3.5, 2.0), (12.5, 12.5, 4, 3, 1.2),
                                               (0, -13.5, 5, 2.2, 1.0)]):
        g.box((cx + ox, cy + oy, DECK_TOP + 0.5 + sz / 2.0), (sx, sy, sz), SD if k % 2 else SM)
    g.cyl((cx + 13.0, cy - 13.0, DECK_TOP + 1.0), (cx + 13.0, cy - 13.0, DECK_TOP + 9.0), 0.22, 6, SD)
    # bridge + L platform towards tower (x -167..-103, y 107..123 deck; bridge x -110..-103, y 72..110)
    g.box((-135.0, 115.0, 20.4), (64.0, 16.0, 1.6), SM)            # tower front deck
    g.box((-135.0, 115.0, 21.3), (64.0, 16.4, 0.3), SL)
    for px in (-160.0, -138.0, -116.0):
        for py in (109.5, 120.5):
            g.box((px, py, 9.8), (2.4, 2.4, 19.6), SD)
    for py in (109.5, 120.5):
        g.beam((-160.0, py, 2.0), (-138.0, py, 19.0), 0.7, SD)
        g.beam((-138.0, py, 19.0), (-116.0, py, 2.0), 0.7, SD)
    # bridge dome platform -> tower deck (narrow walkway)
    g.box((-106.5, 91.0, 21.0), (7.0, 40.0, 1.2), SM)
    g.box((-106.5, 91.0, 21.75), (7.4, 40.0, 0.3), SL)
    for py in (80.0, 100.0):
        g.box((-106.5, py, 10.0), (2.6, 2.6, 20.0), SD)
        g.beam((-110.0, py, 3.0), (-103.0, py, 19.5), 0.6, SD)
        g.beam((-103.0, py, 3.0), (-110.0, py, 19.5), 0.6, SD)
    dome_platform = g.build('Dome_Platform', [M['steel_dark'], M['steel_mid'], M['steel_light'],
                                              M['yellow'], M['track']], collection=col)
    return dome_panels, dome_core, dome_text, dome_platform, n_tris, w03


# ------------------------------------------------------------------ launch tower
def build_tower(col, M):
    tx, ty = TOWER_C
    g = Geo()
    SD, SM, SL = 0, 1, 2
    half = 7.4
    # 4 corner columns (up to 96) + inner secondary columns
    corners = [(-half, -half), (half, -half), (half, half), (-half, half)]
    for dx, dy in corners:
        g.box((tx + dx, ty + dy, TOWER_H / 2.0), (1.7, 1.7, TOWER_H), SD)
    # tiers every 7.3 m: horizontals + X braces on 4 faces + floor beams
    z = 22.0
    while z <= TOWER_H - 2.0:
        for i in range(4):
            a = corners[i]
            b = corners[(i + 1) % 4]
            p0 = Vector((tx + a[0], ty + a[1], z))
            p1 = Vector((tx + b[0], ty + b[1], z))
            g.beam(p0, p1, 0.8, SD)
            if z + 7.3 <= TOWER_H:
                g.beam(p0, p1 + Vector((0, 0, 7.3)), 0.55, SM)
                g.beam(p1, p0 + Vector((0, 0, 7.3)), 0.55, SM)
        g.beam((tx - half, ty, z), (tx + half, ty, z), 0.6, SD)
        g.beam((tx, ty - half, z), (tx, ty + half, z), 0.6, SD)
        z += 7.3
    # service platforms
    for pz in (38.0, 62.0, 84.0):
        g.box((tx, ty, pz), (24.0, 24.0, 1.1), SM)
        g.box((tx, ty, pz + 0.7), (24.6, 24.6, 0.3), SL)
        for i in range(4):
            ax, ay = corners[i]
            bx, by = corners[(i + 1) % 4]
            for t in (0.15, 0.85):
                px, py = tx + ax + (bx - ax) * t, ty + ay + (by - ay) * t
                g.box((px, py, pz + 1.6), (0.25, 0.25, 1.8), SD)
            g.beam((tx + ax + (bx - ax) * 0.15, ty + ay + (by - ay) * 0.15, pz + 2.45),
                   (tx + ax + (bx - ax) * 0.85, ty + ay + (by - ay) * 0.85, pz + 2.45), 0.22, SD)
    # crown + boom + hanging cables + hooks
    g.box((tx, ty, TOWER_H + 0.8), (17.5, 17.5, 2.2), SM)
    g.beam((tx - 3.0, ty, TOWER_H + 1.0), (tx + 13.5, ty + 5.0, TOWER_H + 17.5), 1.7, SD)
    g.beam((tx - 3.0, ty, TOWER_H + 2.6), (tx + 13.5, ty + 5.0, TOWER_H + 19.0), 0.8, SM)
    tip = Vector((tx + 13.5, ty + 5.0, TOWER_H + 17.5))
    g.cyl((tx - 3.0, ty, TOWER_H + 2.0), tip, 0.22, 5, SD)
    g.cyl(Vector((tx - 6.0, ty + 6.0, TOWER_H + 1.5)), tip, 0.2, 5, SD)
    # two hanging cable trolleys + hooks in front (south) face
    for dx, hang in ((3.2, 40.0), (-2.2, 52.0), (6.5, 33.0)):
        g.cyl((tx + dx, ty - half - 1.0, 88.0), (tx + dx, ty - half - 1.0, hang), 0.16, 5, SD)
        g.box((tx + dx, ty - half - 1.0, hang - 1.2), (1.4, 1.4, 2.4), SD)
        g.box((tx + dx, ty - half - 1.0, hang - 3.2), (2.2, 0.8, 1.6), SM)
    tower_truss = g.build('Tower_Truss', [M['steel_dark'], M['steel_mid'], M['steel_light']], collection=col)

    # lights: red beacons + white work lamps
    gl = Geo()
    red, cool = 0, 1
    for pz in (38.8, 62.8, 84.8):
        for dx, dy in corners:
            ox = 1 if dx > 0 else -1
            oy = 1 if dy > 0 else -1
            gl.box((tx + dx + ox * 1.1, ty + dy + oy * 1.1, pz + 0.5), (0.9, 0.9, 0.9), red)
    gl.box((tx + 13.5, ty + 5.0, TOWER_H + 19.6), (1.2, 1.2, 1.2), red)
    gl.box((tx - 3.0, ty - 4.0, TOWER_H + 2.6), (1.0, 1.0, 1.0), red)
    for pz in (39.2, 63.2, 85.2):
        for k in range(4):
            ox = (-1) ** k * 9.0
            oy = (-1) ** (k // 2) * 10.5
            gl.box((tx + ox, ty + oy, pz + 1.6), (1.3, 0.5, 0.7), cool)
    for k in range(6):
        gl.box((tx - 7.0 + k * 2.8, ty - half - 0.9, 30.0 + (k % 3) * 4.0), (0.8, 0.4, 0.5), cool)
    tower_lights = gl.build('Tower_Lights', [M['emit_red'], M['emit_cool']], collection=col)
    return tower_truss, tower_lights


def add_crawler(gm, gd, gy, center, rot_z=0.0, s=1.0):
    """Add a yellow crawler/hauler to geos: gm=main(yellow/dark slot0=dark?), let's use:
    gm -> slot0 dark, slot1 yellow; gd -> slot0 dark."""
    cx, cy = center[0], center[1]
    cz = terrain_h(cx, cy)
    cs, sn = math.cos(rot_z), math.sin(rot_z)

    def L(dx, dy, dz=0.0):
        return (cx + (dx * cs - dy * sn), cy + (dx * sn + dy * cs), cz + dz)

    # tracks
    for side in (-1, 1):
        gm.box(L(0, side * 3.3 * s, 1.1 * s), (22.0 * s, 2.3 * s, 2.3 * s), 0, rot_z)
    # chassis / body
    gm.box(L(0, 0, 3.3 * s), (20.0 * s, 6.6 * s, 2.4 * s), 1, rot_z)
    gm.box(L(7.2 * s, 0, 5.4 * s), (4.2 * s, 5.4 * s, 2.2 * s), 1, rot_z)     # cab
    gm.box(L(-2.5 * s, 0, 5.5 * s), (7.0 * s, 5.0 * s, 2.0 * s), 1, rot_z)    # cargo pod
    gm.box(L(-2.5 * s, 0, 6.7 * s), (5.0 * s, 3.6 * s, 0.6 * s), 0, rot_z)    # pod lid
    gm.box(L(10.6 * s, 0, 1.6 * s), (1.6 * s, 7.2 * s, 1.6 * s), 0, rot_z)    # front blade
    gm.box(L(0, 0, 4.75 * s), (21.0 * s, 6.9 * s, 0.4 * s), 1, rot_z)         # deck lip
    # exhaust stacks (cables as thin vertical cylinders)
    for dx in (-7.0, -5.8):
        p0 = L(dx * s, 2.4 * s, 4.4 * s)
        gm.cyl(p0, (p0[0], p0[1], p0[2] + 3.2 * s), 0.28 * s, 6, 0)


def build_crane(col, M):
    cx, cy = CRANE_C
    g = Geo()
    SD, SM, SL = 0, 1, 2
    H = 44.0
    # base platform
    g.box((cx, cy, 1.2), (30.0, 18.0, 1.6), SM)
    for px in (-13.0, -4.5, 4.5, 13.0):
        for py in (-7.5, 7.5):
            g.box((cx + px, cy + py, 0.6), (2.2, 2.2, 2.2), SD)
    # two A-frames (at x = +-5.6), legs leaning in to apex
    for sx in (-5.6, 5.6):
        ax = cx + sx
        for sy in (-8.5, 8.5):
            g.beam((ax, cy + sy, 1.8), (ax, cy, H), 1.35, SD)
            # diagonal lattice on each leg
            for t in (0.25, 0.5, 0.75):
                x0, z0 = ax, 1.8 + (H - 1.8) * t
                y0 = cy + sy * (1 - t)
                x1, z1 = ax, 1.8 + (H - 1.8) * (t + 0.17)
                y1 = cy + sy * (1 - t - 0.17)
                g.beam((x0 + 1.0, y0, z0), (x1 - 1.0, y1, z1), 0.45, SM)
                g.beam((x0 - 1.0, y0, z0), (x1 + 1.0, y1, z1), 0.45, SM)
        g.beam((ax, cy - 6.8, 13.0), (ax, cy + 6.8, 13.0), 0.8, SM)
        g.beam((ax, cy - 4.2, 27.0), (ax, cy + 4.2, 27.0), 0.7, SM)
    # apex beam across + apex blocks
    g.box((cx, cy, H + 0.8), (14.0, 3.0, 2.4), SD)
    # jib forward (+Y) + back stay + back mast
    g.beam((cx, cy + 1.0, H - 1.0), (cx, cy + 25.0, H - 5.0), 1.5, SD)
    g.beam((cx, cy + 8.0, H - 2.2), (cx, cy + 16.0, H - 3.6), 0.7, SM)
    g.beam((cx, cy + 16.0, H - 3.6), (cx, cy + 25.0, H - 5.0), 0.7, SM)
    g.beam((cx, cy - 1.0, H - 1.0), (cx, cy - 17.0, 2.0), 1.3, SD)
    g.cyl((cx, cy + 0.5, H + 2.0), (cx, cy + 24.5, H - 4.2), 0.2, 5, SD)
    g.cyl((cx, cy - 0.5, H + 2.0), (cx, cy - 16.0, 3.0), 0.2, 5, SD)
    # hanging hook cable from jib tip
    g.cyl((cx, cy + 22.0, H - 4.6), (cx, cy + 22.0, 16.0), 0.16, 5, SD)
    g.box((cx, cy + 22.0, 14.6), (1.6, 1.6, 2.6), SD)
    # machine house + counterweight at back
    g.box((cx, cy - 6.0, H + 1.5), (11.5, 6.5, 4.6), SM)
    g.box((cx, cy - 6.0, H + 4.0), (12.5, 7.5, 0.5), SL)
    g.box((cx, cy - 12.5, H - 1.5), (9.0, 4.5, 4.0), SD)
    crane = g.build('Crane_AFrame', [M['steel_dark'], M['steel_mid'], M['steel_light']], collection=col)
    gl = Geo()
    for sx in (-5.6, 5.6):
        gl.box((cx + sx, cy, H + 2.6), (1.0, 1.0, 1.0), 0)
    gl.box((cx, cy + 25.0, H - 4.2), (1.0, 1.0, 1.0), 0)
    gl.box((cx, cy, H + 4.6), (1.0, 1.0, 1.0), 0)
    for sx in (-14.0, 14.0):
        gl.box((cx + sx, cy - 8.6, 2.4), (0.8, 0.8, 0.8), 0)
    crane_lights = gl.build('Crane_Lights', [M['emit_red'], M['emit_cool']], collection=col)
    ang = math.radians(32.0)
    ca, sa = math.cos(ang), math.sin(ang)
    for ob in (crane, crane_lights):
        for v in ob.data.vertices:
            dx, dy = v.co.x - cx, v.co.y - cy
            v.co.x = cx + dx * ca - dy * sa
            v.co.y = cy + dx * sa + dy * ca
        ob.data.update()
    return crane, crane_lights


# ------------------------------------------------------------------ planetary engine ring
def build_ring(col, M):
    cx, cy = RING_C
    C = (cx, cy)
    SD, SM, SL, IC = 0, 1, 2, 3
    # --- inner wall cylinder (r 360..372, z 0..82)
    g = Geo()
    g.ring_band(C, RING_RI, RING_RI + RING_WALL_T, 0.0, RING_TOP, segs=RING_SEGS, mi=0)
    ring_wall = g.build('Ring_Wall', [M['steel_dark']], collection=col)

    # --- ribs + horizontal ledges + top edge + crown + rim + outer slope
    g = Geo()
    # 120 vertical ribs on the inner face (protrude 2.6 m inward)
    for i in range(120):
        a = 2 * math.pi * i / 120 + 0.013
        r = RING_RI - 1.1
        g.box((cx + r * math.cos(a), cy + r * math.sin(a), 48.0), (2.6, 1.7, 86.0), SD, rot_z=a)
    # 6 horizontal ledges
    for z in (15.0, 28.0, 41.0, 54.0, 67.0, 80.0):
        g.ring_band(C, RING_RI - 2.9, RING_RI + 1.5, z - 0.75, z + 0.75, segs=RING_SEGS, mi=SM)
    # top light rim
    g.ring_band(C, RING_RI - 0.6, RING_RI + 1.8, RING_TOP - 1.6, RING_TOP + 2.2, segs=RING_SEGS, mi=SL)
    ring_ribs = g.build('Ring_Ribs', [M['steel_dark'], M['steel_mid'], M['steel_light']], collection=col)

    g = Geo()
    # crown deck + 120 radial crown ribs + outer rim
    g.annulus_flat(C, RING_RI, RING_CROWN_OUT, RING_TOP, segs=RING_SEGS, mi=SM, up=True)
    for i in range(120):
        a = 2 * math.pi * (i + 0.5) / 120
        r = (RING_RI + RING_CROWN_OUT) / 2.0
        g.box((cx + r * math.cos(a), cy + r * math.sin(a), RING_TOP + 4.0),
              (RING_CROWN_OUT - RING_RI - 2.0, 2.4, 8.0), SD, rot_z=a)
    g.ring_band(C, RING_CROWN_OUT, RING_RIM_OUT, RING_TOP, RING_TOP + 3.5, segs=RING_SEGS, mi=SL)
    # dark mechanical trough between crown ribs (visual depth ring at inner crown)
    g.ring_band(C, RING_RI + 2.0, RING_RI + 20.0, RING_TOP + 0.05, RING_TOP + 1.5, segs=RING_SEGS, mi=SD)
    ring_crown = g.build('Ring_Crown', [M['steel_dark'], M['steel_mid'], M['steel_light']], collection=col)

    # --- outer wall: vertical ribbed dam wall (r 426..436, z 0..98) + 120 outer ribs
    g = Geo()
    g.ring_band(C, RING_RIM_OUT - 6.0, RING_RIM_OUT + 4.0, 0.0, RING_TOP + 3.5, segs=RING_SEGS, mi=0)
    for i in range(120):
        a = 2 * math.pi * i / 120 + 0.013
        r = RING_RIM_OUT + 5.2
        g.box((cx + r * math.cos(a), cy + r * math.sin(a), 42.0), (2.6, 1.8, 78.0), 1, rot_z=a)
    for z in (30.0, 60.0):
        g.ring_band(C, RING_RIM_OUT + 3.0, RING_RIM_OUT + 8.0, z - 1.2, z + 1.2, segs=RING_SEGS, mi=1)
    ring_outer = g.build('Ring_OuterWall', [M['steel_dark'], M['steel_mid']], collection=col)

    # --- light dots: 5 rows x 240 dots on the inner wall
    g = Geo()
    warm, cool = 0, 1
    rows_z = (18.5, 32.0, 45.5, 59.0, 72.5, 84.5)
    for ri, z in enumerate(rows_z):
        ndots = 240
        for k in range(ndots):
            a = 2 * math.pi * (k + 0.5 * (ri % 2)) / ndots
            da = 0.62 / RING_RI
            dz = 0.62
            r = RING_RI - 1.55
            p = []
            for aa, zz in ((a + da, z - dz), (a - da, z - dz), (a - da, z + dz), (a + da, z + dz)):
                p.append((cx + r * math.cos(aa), cy + r * math.sin(aa), zz))
            g.quad(p[0], p[1], p[2], p[3], mi=0 if (k + ri) % 6 else 1)
    rows_out_z = (24.0, 42.0, 60.0, 78.0)
    for ri, z in enumerate(rows_out_z):
        ndots = 160
        r = RING_RIM_OUT + 7.0
        for k in range(ndots):
            a = 2 * math.pi * (k + 0.5 * (ri % 2)) / ndots
            da = 0.72 / r
            dz = 0.72
            p = []
            for aa, zz in ((a - da, z - dz), (a + da, z - dz), (a + da, z + dz), (a - da, z + dz)):
                p.append((cx + r * math.cos(aa), cy + r * math.sin(aa), zz))
            g.quad(p[0], p[1], p[2], p[3], mi=0 if (k + ri) % 5 else 1)
    ring_lights = g.build('Ring_Lights', [M['emit_warm'], M['emit_cool']], collection=col)

    # --- monolith towers on the crater shelf (r=330), with caps + lights
    rng = random.Random(77)
    g = Geo()
    gl = Geo()
    for i in range(RING_N_TOWERS):
        a = 2 * math.pi * (i + 0.5) / RING_N_TOWERS
        rr = RING_TOWER_R + rng.uniform(-6.0, 6.0)
        h = rng.uniform(58.0, 86.0)
        px, py = cx + rr * math.cos(a), cy + rr * math.sin(a)
        g.box((px, py, h / 2.0 - 1.0), (11.0, 15.0, h + 2.0), 0, rot_z=a)
        g.box((px, py, h + 0.6), (12.6, 16.8, 2.8), 1, rot_z=a)               # cap
        g.box((px, py, 2.0), (17.0, 22.0, 4.0), 0, rot_z=a)                  # plinth
        # vertical fins on the inner-facing side (local -x = towards ring centre)
        cs, sn = math.cos(a), math.sin(a)
        for fy in (-4.4, 4.4):
            fx = -6.0
            (wx, wy) = (px + fx * cs - fy * sn, py + fx * sn + fy * cs)
            g.box((wx, wy, h * 0.55), (1.6, 1.8, h * 0.70), 1, rot_z=a)
        # lights: top beacon block + 2 small slit strips on inner face
        gl.box((px, py, h + 2.8), (2.0, 2.0, 0.9), 1, rot_z=a)
        for fy in (-4.4, 4.4):
            fx = -6.9
            (wx, wy) = (px + fx * cs - fy * sn, py + fx * sn + fy * cs)
            gl.box((wx, wy, h * 0.60), (0.3, 0.5, h * 0.34), 0, rot_z=a)
    # 8 big gate piers on the inner wall
    for k in range(8):
        a = 2 * math.pi * k / 8 + 0.12
        rr = RING_RI - 4.0
        px, py = cx + rr * math.cos(a), cy + rr * math.sin(a)
        g.box((px, py, 46.0), (10.0, 22.0, 94.0), 0, rot_z=a)
        gl.box((px - 5.3 * math.cos(a), py - 5.3 * math.sin(a), 86.0), (0.4, 6.0, 0.8), 1, rot_z=a)
    ring_towers = g.build('Ring_Towers', [M['steel_dark'], M['steel_mid']], collection=col)
    ring_tower_lights = gl.build('Ring_TowerLights', [M['emit_cool'], M['emit_warm']], collection=col)
    return ring_wall, ring_ribs, ring_crown, ring_outer, ring_lights, ring_towers, ring_tower_lights


# ------------------------------------------------------------------ vehicles + roads
def build_crater_core(col, M):
    cx, cy = RING_C
    g = Geo()
    g.annulus_flat((cx, cy), 0.0, 128.0, 1.35, segs=96, mi=0)
    g.annulus_flat((cx, cy), 128.0, 175.0, 1.30, segs=96, mi=1)
    return g.build('Crater_Core', [M['core_dark'], M['core_mid']], collection=col)


def build_vehicles(col, M):
    rng = random.Random(20261216)
    g = Geo()
    # slots: 0 yellow, 1 dark, 2 orange, 3 gray, 4 white
    cols = [0, 0, 0, 1, 1, 1, 2, 3, 3, 4]
    cx, cy = RING_C

    def truck(px, py, size, rot, mi):
        z = terrain_h(px, py) + size[2] * 0.5 - 0.15
        g.box((px, py, z), size, mi, rot_z=rot)
        g.box((px + size[0] * 0.22 * math.cos(rot), py + size[0] * 0.22 * math.sin(rot),
               z + size[2] * 0.62), (size[0] * 0.32, size[1] * 0.86, size[2] * 0.32), mi, rot_z=rot)

    # crater floor scatter
    k = 0
    while k < 78:
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(115.0, 322.0)
        px, py = cx + r * math.cos(a), cy + r * math.sin(a)
        s = rng.choice([0.85, 1.0, 1.1, 1.25, 1.5])
        L = (6.5 + rng.uniform(-1.0, 3.5)) * s
        truck(px, py, (L, 2.7 * s, 2.6 * s), a + math.pi / 2 + rng.uniform(-0.5, 0.5), rng.choice(cols))
        k += 1
    # convoy on the ring road (r ~ 308)
    for i in range(22):
        a = 2 * math.pi * i / 22 + rng.uniform(-0.04, 0.04)
        r = 277.0 + rng.uniform(-5, 5)
        truck(cx + r * math.cos(a), cy + r * math.sin(a), (7.5, 3.0, 2.9), a + math.pi / 2, rng.choice(cols))
    # plain scatter near the tower / dome road
    for i in range(34):
        px = rng.uniform(-200, 80)
        py = rng.uniform(-20, 440)
        if abs(px + 75) < 34 and abs(py - 60) < 34:
            continue
        if abs(px + 170) < 24 and abs(py - 100) < 34:
            continue
        s = rng.choice([0.9, 1.0, 1.2])
        truck(px, py, (6.8 * s, 2.8 * s, 2.6 * s), rng.uniform(0, 6.28), rng.choice(cols))
    vehicles = g.build('Vehicles', [M['yellow'], M['steel_dark'], M['orange'], M['veh_gray'], M['veh_white']],
                       collection=col)

    # roads / tracks: thin strips that follow the terrain
    gr = Geo()

    def strip(pts, width, mi, z_off=0.22):
        left, right = [], []
        for i, (x, y) in enumerate(pts):
            if i == 0:
                dx, dy = pts[1][0] - x, pts[1][1] - y
            elif i == len(pts) - 1:
                dx, dy = x - pts[i - 1][0], y - pts[i - 1][1]
            else:
                dx, dy = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
            ln = math.hypot(dx, dy) or 1.0
            nx, ny = -dy / ln, dx / ln
            hw = width * 0.5
            left.append((x + nx * hw, y + ny * hw, terrain_h(x + nx * hw, y + ny * hw) + z_off))
            right.append((x - nx * hw, y - ny * hw, terrain_h(x - nx * hw, y - ny * hw) + z_off))
        for i in range(len(pts) - 1):
            gr.quad(left[i], right[i], right[i + 1], left[i + 1], mi)

    # main road dome -> tower deck -> north towards crater
    pts = [(-95, 30), (-108, 40), (-120, 62), (-128, 74), (-142, 80), (-150, 96), (-148, 106)]
    strip(pts, 6.0, 0)
    pts = [(-40, 130), (-30, 165), (-22, 190)]
    strip(pts, 7.0, 0)
    pts = [(-105, 195), (-82, 250), (-58, 310), (-34, 375), (-14, 432), (0, 462)]
    strip(pts, 7.0, 0)
    pts = [(-100, 135), (-80, 170), (-55, 205), (-25, 225)]
    strip(pts, 5.0, 0)
    pts = [(-20, 440), (60, 443), (140, 438), (220, 428)]
    strip(pts, 7.0, 0)
    # crater ring road (follows terrain): annulus strips at r 296..320 and a thinner one
    for rr, w in ((278.0, 22.0),):
        pts = [(cx + rr * math.cos(2 * math.pi * i / 160), cy + rr * math.sin(2 * math.pi * i / 160)) for i in range(161)]
        strip(pts, w, 0, z_off=0.2)
    roads = gr.build('Roads', [M['track']], collection=col)
    return vehicles, roads


# ------------------------------------------------------------------ aircraft, snow, mist
def build_aircraft(col, M):
    defs = [
        ((-155.0, 520.0, 152.0), 62.0, 1.0),
        ((-55.0, 405.0, 138.0), 50.0, 0.85),
        ((30.0, 540.0, 165.0), -55.0, 0.95),
        ((95.0, 330.0, 130.0), 44.0, 0.8),
        ((-235.0, 640.0, 178.0), 70.0, 1.1),
        ((70.0, 690.0, 192.0), -40.0, 0.9),
    ]
    objs = []
    for i, (pos, vx, s) in enumerate(defs):
        g = Geo()
        g.box((0, 0, 0), (9.0 * s, 2.3 * s, 2.1 * s), 0)
        g.box((0.5 * s, 0, 0.3 * s), (4.0 * s, 13.5 * s, 0.35 * s), 0)
        g.box((-4.2 * s, 0, 1.3 * s), (1.8 * s, 0.4 * s, 2.2 * s), 0)
        for sy in (-6.4, 6.4):
            g.cyl((1.2 * s, sy * s, 0.9 * s), (1.2 * s, sy * s, 1.9 * s), 0.95 * s, 6, 0)
        g.box((-4.3 * s, 0, 2.6 * s), (0.5, 0.5, 0.5), 0)
        ob = g.build('Aircraft_%d' % (i + 1), [M['steel_dark'], M['emit_red']], collection=col)
        ob.location = pos
        ob.rotation_euler = (0.0, 0.0, 0.35 if vx > 0 else -0.45)
        ob.keyframe_insert('location', frame=0)
        ob.location = (pos[0] + vx, pos[1] + vx * 0.25, pos[2] + 2.0)
        ob.keyframe_insert('location', frame=FRAME_END)
        for fc in ob.animation_data.action.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = 'LINEAR'
        objs.append(ob)
    return objs


def build_snow(col, M):
    rng = random.Random(4242)
    fields = [
        # cx, cy, cz, sx, sy, sz, count, dx, dy, dz
        (-45.0, -55.0, 34.0, 190.0, 190.0, 62.0, 430, 6.0, 2.0, -15.0),
        (-90.0, 130.0, 40.0, 210.0, 200.0, 70.0, 430, 7.0, 2.0, -15.0),
        (-45.0, 300.0, 36.0, 230.0, 210.0, 66.0, 430, 8.0, 2.0, -15.0),
        (15.0, 470.0, 44.0, 200.0, 150.0, 70.0, 300, 5.0, 1.0, -14.0),
        (15.0, 660.0, 40.0, 260.0, 250.0, 74.0, 480, 4.0, 0.0, -14.0),
        (0.0, 880.0, 44.0, 290.0, 290.0, 74.0, 480, 4.0, 0.0, -14.0),
    ]
    wind = Vector((0.52, 0.20, -0.83)).normalized()
    objs = []
    for fi, (cxc, cyc, czc, sx, sy, sz, cnt, dx, dy, dz) in enumerate(fields):
        g = Geo()
        for _ in range(cnt):
            p = Vector((cxc + rng.uniform(-sx / 2, sx / 2), cyc + rng.uniform(-sy / 2, sy / 2),
                        czc + rng.uniform(-sz / 2, sz / 2)))
            big = rng.random() < 0.10
            L = rng.uniform(1.5, 2.6) if big else rng.uniform(0.32, 0.75)
            W = rng.uniform(0.16, 0.26) if big else rng.uniform(0.09, 0.15)
            d = (wind + Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.25, 0.25), rng.uniform(-0.2, 0.2)))).normalized()
            side = d.cross(Vector((0.3, 1.0, 0.2))).normalized()
            a = p + d * (L * 0.5)
            b = p - d * (L * 0.5)
            c1 = p + side * (W * 0.5)
            c2 = p - side * (W * 0.5)
            g.quad(a, c1, b, c2, 0)
        ob = g.build('SnowField_%d' % (fi + 1), [M['snowflake']], collection=col)
        ob.keyframe_insert('location', frame=0)
        ob.location = (dx, dy, dz)
        ob.keyframe_insert('location', frame=FRAME_END)
        for fc in ob.animation_data.action.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = 'LINEAR'
            fc.extrapolation = 'LINEAR'
        objs.append(ob)
    return objs


def build_mist(col):
    specs = [
        # name, (x, y, z), (sx, sy), alpha_max, hex, strength
        ('Mist_A1', (-62.0, -100.0, 16.0), (340.0, 230.0), 0.78, '#d7dfe2', 1.03),
        ('Mist_A2', (-58.0, 2.0, 14.0), (310.0, 230.0), 0.74, '#d2dbde', 1.01),
        ('Mist_A3', (-92.0, 100.0, 13.0), (270.0, 210.0), 0.70, '#ccd6da', 0.99),
        ('Mist_A4', (-86.0, 196.0, 15.0), (270.0, 190.0), 0.64, '#c7d2d6', 0.97),
        ('Mist_A5', (-25.0, 282.0, 22.0), (330.0, 180.0), 0.58, '#c2cdd2', 0.95),
        ('Mist_A6', (10.0, 384.0, 34.0), (350.0, 160.0), 0.54, '#bdc9ce', 0.93),
        ('Mist_A7', (-72.0, 45.0, 31.0), (330.0, 270.0), 0.38, '#d0d9dc', 0.98),
        ('Mist_B1', (20.0, 860.0, 22.0), (520.0, 520.0), 0.58, '#97a6ac', 0.84),
        ('Mist_B2', (20.0, 950.0, 46.0), (420.0, 420.0), 0.46, '#94a3a9', 0.82),
        ('Mist_B3', (20.0, 980.0, 16.0), (560.0, 560.0), 0.52, '#9dabb1', 0.84),
        ('Mist_B4', (20.0, 1110.0, 52.0), (360.0, 300.0), 0.54, '#a3b1b7', 0.82),
        ('Mist_B5', (-150.0, 1170.0, 34.0), (280.0, 220.0), 0.48, '#a6b4ba', 0.80),
        ('Mist_B6', (190.0, 1170.0, 34.0), (280.0, 220.0), 0.48, '#a6b4ba', 0.80),
    ]
    objs = []
    for name, (x, y, z), (sx, sy), amax, hx, st in specs:
        g = Geo()
        hx2, hy2 = sx / 2.0, sy / 2.0
        g.quad((-hx2, -hy2, 0), (hx2, -hy2, 0), (hx2, hy2, 0), (-hx2, hy2, 0), 0)
        mat = make_mist_mat('MAT_' + name, hx, strength=st, alpha_max=amax, noise_scale=2.4)
        ob = g.build(name, [mat], collection=col)
        ob.location = (x, y, z)
        objs.append(ob)
    return objs


# ------------------------------------------------------------------ world, lights, render settings
def setup_world_and_lights(col):
    sc = bpy.context.scene
    # --- world: overcast vertical gradient
    w = bpy.data.worlds.new('WE3_OvercastSky')
    sc.world = w
    w.use_nodes = True
    nt = w.node_tree
    bg = nt.nodes['Background']
    tc = nt.nodes.new('ShaderNodeTexCoord')
    sep = nt.nodes.new('ShaderNodeSeparateXYZ')
    nt.links.new(tc.outputs['Generated'], sep.inputs['Vector'])
    mr = nt.nodes.new('ShaderNodeMapRange')
    mr.inputs['From Min'].default_value = -0.06
    mr.inputs['From Max'].default_value = 0.55
    nt.links.new(sep.outputs['Z'], mr.inputs['Value'])
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = srgb_hex('#bcc8cc')
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = srgb_hex('#56666f')
    e = ramp.color_ramp.elements.new(0.40)
    e.color = srgb_hex('#87969d')
    nt.links.new(mr.outputs['Result'], ramp.inputs['Fac'])
    nt.links.new(ramp.outputs['Color'], bg.inputs['Color'])
    bg.inputs['Strength'].default_value = 0.92

    # --- lights
    def sun(name, to_sun, energy, color, angle=8.0, shadow=True):
        ld = bpy.data.lights.new(name, 'SUN')
        ld.energy = energy
        ld.color = color
        ld.angle = math.radians(angle)
        ld.use_shadow = shadow
        ob = bpy.data.objects.new(name, ld)
        col.objects.link(ob)
        ob.rotation_euler = Vector(to_sun).normalized().to_track_quat('Z', 'Y').to_euler()
        return ob

    sun('Sun_Key', (-0.55, -0.42, 0.72), 2.3, (0.93, 0.96, 1.0), angle=12.0)
    sun('Sun_Fill', (0.62, 0.45, 0.40), 0.55, (0.74, 0.84, 1.0), angle=20.0, shadow=False)
    sun('Sun_Rim', (0.10, 0.85, 0.45), 0.7, (0.85, 0.92, 1.0), angle=15.0, shadow=False)


def setup_render():
    sc = bpy.context.scene
    sc.render.engine = 'BLENDER_EEVEE'
    sc.render.resolution_x, sc.render.resolution_y = RES
    sc.render.resolution_percentage = 100
    sc.render.fps = FPS
    sc.render.fps_base = 1.0
    sc.frame_start = 0
    sc.frame_end = FRAME_END
    sc.frame_current = 0
    ee = sc.eevee
    ee.taa_render_samples = 16
    ee.use_bloom = True
    ee.bloom_threshold = 0.9
    ee.bloom_knee = 0.5
    ee.bloom_radius = 6.0
    ee.bloom_intensity = 0.09
    ee.bloom_color = (1.0, 1.0, 1.0)
    ee.use_gtao = True
    ee.gtao_distance = 6.0
    ee.use_ssr = False
    ee.use_volumetric_lights = False
    ee.shadow_cube_size = '512'
    ee.shadow_cascade_size = '2048'
    ee.use_soft_shadows = True
    ee.bokeh_max_size = 32.0
    sc.view_settings.view_transform = 'Filmic'
    sc.view_settings.look = 'High Contrast'
    sc.view_settings.exposure = 0.0
    sc.view_settings.gamma = 1.0
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGB'
    sc.render.image_settings.compression = 60
    sc.render.film_transparent = False
    sc.render.use_motion_blur = False


def setup_compositor():
    """Exposure ramp: the trailer darkens from shot S1 (bright) to S3/S5 (dark)."""
    sc = bpy.context.scene
    sc.use_nodes = True
    nt = sc.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    rl = nt.nodes.new('CompositorNodeRLayers')
    ex = nt.nodes.new('CompositorNodeExposure')
    comp = nt.nodes.new('CompositorNodeComposite')
    nt.links.new(rl.outputs['Image'], ex.inputs['Image'])
    nt.links.new(ex.outputs['Image'], comp.inputs['Image'])
    ex.inputs['Exposure'].default_value = 0.0
    keys = [(0, 0.0), (24, -0.10), (44, -0.22), (62, -0.38), (83, -0.52), (84, -0.30), (110, -0.46), (143, -0.60)]
    for fr, val in keys:
        ex.inputs['Exposure'].default_value = val
        ex.inputs['Exposure'].keyframe_insert('default_value', frame=fr)
    # gentle contrast curve to recover the cold steel look after exposure drop
    return ex


# ------------------------------------------------------------------ cameras
def make_camera(col, name, lens=30.0):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.sensor_width = 36.0
    cd.clip_start = 0.5
    cd.clip_end = 8000.0
    ob = bpy.data.objects.new(name, cd)
    col.objects.link(ob)
    return ob


def make_target(col, name):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 4.0
    col.objects.link(e)
    return e


def aim(cam, target):
    c = cam.constraints.new('TRACK_TO')
    c.target = target
    c.track_axis = 'TRACK_NEGATIVE_Z'
    c.up_axis = 'UP_Y'


def key_camera(cam, tgt, keys):
    for fr, P, T, lens in keys:
        cam.location = P
        cam.keyframe_insert('location', frame=fr)
        tgt.location = T
        tgt.keyframe_insert('location', frame=fr)
        cam.data.lens = lens
        cam.data.keyframe_insert('lens', frame=fr)


def build_cameras(col):
    sc = bpy.context.scene
    # ---------------- Shot A: dome -> tower -> ring (frames 0..83)
    camA = make_camera(col, 'CamA', 30.0)
    tgtA = make_target(col, 'CamA_Target')
    aim(camA, tgtA)
    keysA = [
        (0,  (-35.0, -165.0, 42.0), (-90.0, 70.0, 42.0), 30.0),
        (14, (-30.0, -100.0, 46.0), (-100.0, 76.0, 43.0), 30.0),
        (24, (-28.0, -35.0, 50.0), (-128.0, 85.0, 44.0), 30.0),
        (34, (-60.0, -6.0, 55.0), (-152.0, 122.0, 46.0), 30.0),
        (44, (-105.0, 20.0, 62.0), (-165.0, 175.0, 44.0), 30.0),
        (54, (-106.0, 55.0, 68.0), (-150.0, 240.0, 48.0), 30.0),
        (64, (-100.0, 90.0, 74.0), (-120.0, 300.0, 50.0), 30.0),
        (74, (-92.0, 120.0, 80.0), (-80.0, 360.0, 48.0), 30.0),
        (83, (-80.0, 150.0, 86.0), (-45.0, 420.0, 46.0), 30.0),
    ]
    key_camera(camA, tgtA, keysA)

    # ---------------- Shot B: inside the crater, looking at the far inner wall (frames 84..143)
    camB = make_camera(col, 'CamB', 28.0)
    tgtB = make_target(col, 'CamB_Target')
    aim(camB, tgtB)
    keysB = [
        (84,  (10.0, 760.0, 104.0), (10.0, 1040.0, 46.0), 28.0),
        (110, (8.0, 850.0, 96.0), (12.0, 1110.0, 45.0), 28.0),
        (143, (6.0, 940.0, 88.0), (14.0, 1180.0, 44.0), 28.0),
    ]
    key_camera(camB, tgtB, keysB)

    # timeline markers bind cameras (hard cut at frame 84)
    m1 = sc.timeline_markers.new('shotA', frame=0)
    m1.camera = camA
    m2 = sc.timeline_markers.new('shotB', frame=CUT_FRAME)
    m2.camera = camB
    sc.camera = camA

    # ---------------- extra still cameras (not bound to markers)
    # oblique high view over the crater (S5-like)
    camO = make_camera(col, 'CamOblique', 26.0)
    tgtO = make_target(col, 'CamOblique_Target')
    aim(camO, tgtO)
    key_camera(camO, tgtO, [(0, (20.0, 430.0, 480.0), (20.0, 900.0, 25.0), 24.0)])
    # top-down view (S6-like)
    camT = make_camera(col, 'CamTop', 36.0)
    camT.location = (20.0, 900.0, 1250.0)
    camT.rotation_euler = (0.0, 0.0, 0.0)
    # dome close-up ("03")
    camD = make_camera(col, 'CamDome', 48.0)
    tgtD = make_target(col, 'CamDome_Target')
    aim(camD, tgtD)
    key_camera(camD, tgtD, [(0, (14.0, -40.0, 50.0), (-71.0, 60.0, 47.0), 48.0)])
    # tower close-up
    camW = make_camera(col, 'CamTower', 34.0)
    tgtW = make_target(col, 'CamTower_Target')
    aim(camW, tgtW)
    key_camera(camW, tgtW, [(0, (-62.0, -12.0, 40.0), (-168.0, 112.0, 55.0), 34.0)])
    # crater wall close (low angle inside crater, S4-like)
    camC = make_camera(col, 'CamCrater', 24.0)
    tgtC = make_target(col, 'CamCrater_Target')
    aim(camC, tgtC)
    key_camera(camC, tgtC, [(0, (-20.0, 590.0, 150.0), (40.0, 1120.0, 25.0), 24.0)])
    return dict(A=camA, B=camB, Oblique=camO, Top=camT, Dome=camD, Tower=camW, Crater=camC)


# ------------------------------------------------------------------ GLB export
def export_glb(path, names):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    chosen = []
    for n in names:
        o = bpy.data.objects.get(n)
        if o is not None:
            o.select_set(True)
            chosen.append(o)
    bpy.context.view_layer.objects.active = chosen[0]
    bpy.ops.export_scene.gltf(
        filepath=path, export_format='GLB', use_selection=True,
        export_apply=True, export_yup=True, export_texcoords=False, export_normals=True,
        export_colors=False, export_materials='EXPORT', export_image_format='NONE',
        export_animations=False, export_cameras=False, export_lights=False, export_extras=True)
    return len(chosen)


# ------------------------------------------------------------------ main
def main():
    t0 = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.name = 'WE3'
    sc.unit_settings.system = 'METRIC'

    setup_render()
    col_env = new_collection('WE3_Environment')
    col_hero = new_collection('WE3_Hero')
    col_fx = new_collection('WE3_FX')
    col_cam = new_collection('WE3_Cameras')
    M = make_materials()

    # terrain
    x0, x1, y0, y1 = NEAR_RECT
    nx, ny = 140, 236
    xs = [x0 + (x1 - x0) * i / (nx - 1) for i in range(nx)]
    ys = [y0 + (y1 - y0) * j / (ny - 1) for j in range(ny)]
    t_near = build_terrain_grid('Terrain_Near', xs, ys, [M['snow'], M['rock']])
    for c in list(t_near.users_collection):
        c.objects.unlink(t_near)
    col_env.objects.link(t_near)
    fx = [-2900.0 + 5800.0 * i / 144 for i in range(145)]
    fy = [-2500.0 + 6100.0 * j / 152 for j in range(153)]
    t_far = build_terrain_grid('Terrain_Far', fx, fy, [M['snow'], M['rock']], skip_cells_inside=True)
    for c in list(t_far.users_collection):
        c.objects.unlink(t_far)
    col_env.objects.link(t_far)

    # hero assets
    dome_panels, dome_core, dome_text, dome_platform, n_dome_tris, w03 = build_dome(col_hero, M)
    tower_truss, tower_lights = build_tower(col_hero, M)
    crane, crane_lights = build_crane(col_hero, M)
    (ring_wall, ring_ribs, ring_crown, ring_outer, ring_lights, ring_towers,
     ring_tower_lights) = build_ring(col_hero, M)
    crater_core = build_crater_core(col_hero, M)
    vehicles, roads = build_vehicles(col_hero, M)
    # crawlers (two yellow haulers: one on tower deck, one on the plain road)
    gm = Geo()
    gd = Geo()
    # second crawler on the ground (terrain_h used inside add_crawler)
    gm2 = Geo()
    add_crawler(gm2, gd, None, (-118.0, 92.0), rot_z=1.25, s=0.92)
    # shift the deck crawler up to the deck top (21.2)
    g_crawler = Geo()
    add_crawler(g_crawler, gd, None, (0.0, 0.0), rot_z=0.0, s=1.0)
    # add_crawler uses terrain_h at its centre; for the deck crawler we move vertex z by delta
    z_deck = 21.2
    dz = z_deck - (terrain_h(-136.0, 115.0))
    g_crawler.v = [(x - 136.0, y + 115.0, z + dz) for (x, y, z) in g_crawler.v]
    for name, gg in (('Crawler_Deck', g_crawler), ('Crawler_Plain', gm2)):
        for (x, y, z) in gg.v:
            gm.v.append((x, y, z))
        base = len(gm.v) - len(gg.v)
        for f, m in zip(gg.f, gg.mi):
            gm.f.append(tuple(i + base for i in f))
            gm.mi.append(m)
    crawlers = gm.build('Crawlers', [M['steel_dark'], M['yellow']], collection=col_hero)

    aircraft = build_aircraft(col_fx, M)
    snow_fields = build_snow(col_fx, M)
    mists = build_mist(col_fx)
    setup_world_and_lights(col_env)
    cams = build_cameras(col_cam)
    setup_compositor()

    # depth fog on opaque materials (not on emissive/mist/snowflake)
    for key in ('snow', 'rock', 'ice_dark', 'steel_dark', 'steel_mid', 'steel_light',
                'dome', 'dome_seam', 'text', 'yellow', 'orange', 'veh_gray', 'veh_white', 'track',
                'core_dark', 'core_mid'):
        start, end = (70.0, 1500.0) if key not in ('snow', 'rock') else (120.0, 1900.0)
        apply_depth_fog(M[key], fog_col=(0.40, 0.47, 0.50, 1.0), start=start, end=end,
                        power=0.72, maxfac=0.88)

    # save
    blend_path = os.path.join(ROOT, 'wandering_earth3.blend')
    bpy.ops.wm.save_as_mainfile(filepath=blend_path, compress=True)
    # export GLB (opaque hero meshes)
    glb_names = ['Terrain_Near', 'Terrain_Far', 'Crater_Core', 'Dome_Panels', 'Dome_Core', 'Dome_Text', 'Dome_Platform',
                 'Tower_Truss', 'Crane_AFrame', 'Ring_Wall', 'Ring_Ribs', 'Ring_Crown', 'Ring_OuterWall',
                 'Ring_Towers', 'Vehicles', 'Crawlers', 'Roads']
    glb_path = os.path.join(ROOT, 'wandering_earth3.glb')
    n_glb = export_glb(glb_path, glb_names)
    for o in bpy.context.selected_objects:
        o.select_set(False)

    # stats
    total_tris = 0
    per_obj = {}
    for o in bpy.data.objects:
        if o.type == 'MESH':
            me = o.data
            tris = sum(len(p.vertices) - 2 for p in me.polygons)
            per_obj[o.name] = {'verts': len(me.vertices), 'polys': len(me.polygons), 'tris': tris}
            total_tris += tris
    report = {
        'blender': bpy.app.version_string,
        'build_seconds': round(time.time() - t0, 2),
        'objects': len(bpy.data.objects),
        'meshes': len(bpy.data.meshes),
        'materials': len(bpy.data.materials),
        'images': len(bpy.data.images),
        'total_tris': total_tris,
        'per_obj': per_obj,
        'dome_panel_tris': n_dome_tris,
        'dome_03_text_width_m': round(w03, 2),
        'fps': FPS, 'frame_start': 0, 'frame_end': FRAME_END,
        'resolution': list(RES),
        'glb_objects': n_glb,
        'glb_bytes': os.path.getsize(glb_path),
        'blend_bytes': os.path.getsize(blend_path),
        'cameras': [o.name for o in bpy.data.objects if o.type == 'CAMERA'],
        'snow_flakes_quads': len(snow_fields),
    }
    os.makedirs(os.path.join(ROOT, 'logs'), exist_ok=True)
    with open(os.path.join(ROOT, 'logs', 'build_report.json'), 'w') as f:
        json.dump(report, f, indent=1)

    # build assertions
    checks = 0
    fails = []

    def chk(cond, msg):
        nonlocal checks
        checks += 1
        if not cond:
            fails.append(msg)

    chk(bpy.app.version_string.startswith('3.4'), 'Blender 3.4.x')
    chk(bpy.data.objects.get('Dome_Panels') is not None, 'Dome_Panels exists')
    chk(bpy.data.objects.get('Dome_Text') is not None, 'Dome_Text exists')
    chk(bpy.data.objects.get('Tower_Truss') is not None, 'Tower_Truss exists')
    chk(bpy.data.objects.get('Crane_AFrame') is not None, 'Crane_AFrame exists')
    chk(bpy.data.objects.get('Ring_Wall') is not None, 'Ring_Wall exists')
    chk(bpy.data.objects.get('Ring_Lights') is not None, 'Ring_Lights exists')
    chk(bpy.data.objects.get('Ring_Towers') is not None, 'Ring_Towers exists')
    chk(bpy.data.objects.get('Vehicles') is not None, 'Vehicles exists')
    chk(bpy.data.objects.get('Terrain_Near') is not None, 'Terrain_Near exists')
    chk(len(snow_fields) == 6, 'six snow fields')
    chk(len(mists) == 13, 'thirteen mist sheets')
    chk(len(aircraft) == 6, 'six aircraft')
    chk(len(bpy.data.images) == 0, 'no external images')
    chk(sc.frame_start == 0 and sc.frame_end == 143 and sc.render.fps == 12, 'frame range 0..143 @12fps')
    chk(tuple(RES) == (sc.render.resolution_x, sc.render.resolution_y), 'resolution 1280x720')
    chk(sc.timeline_markers.get('shotB') is not None and sc.timeline_markers['shotB'].camera.name == 'CamB',
        'marker shotB binds CamB')
    chk(os.path.getsize(glb_path) > 100000, 'GLB non-trivial size')
    chk(n_dome_tris == 1280, 'geodesic dome 1280 panels (icosphere subdiv 3)')
    chk(9.0 < w03 < 14.0, '"03" text width plausible')
    chk(per_obj.get('Ring_Wall', {}).get('tris', 0) > 500, 'ring wall geometry present')
    chk(total_tris > 100000, 'total tris > 100k (terrain + assets)')

    print('WE3_BUILD %d objects, %d tris, %.1fs; glb=%d B blend=%d B' % (
        len(bpy.data.objects), total_tris, time.time() - t0, report['glb_bytes'], report['blend_bytes']))
    if fails:
        print('WE3_BUILD_FAIL checks=%d failures=%d :: %s' % (checks, len(fails), '; '.join(fails)))
        sys.exit(1)
    print('WE3_REPLICA_OK checks=%d failures=0' % checks)


main()
