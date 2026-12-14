"""小铃 / Xiaoling — original wa-fu imouto anime girl, procedural build.

  /Applications/Blender.app/Contents/MacOS/Blender -b -P scripts/build_sister.py

Blender 3.4.1 headless / EEVEE Legacy / toon Shader-to-RGB + inverted-hull outline.
Design (all original, see README/docs/design.md): apprentice shrine-maiden
little sister; indigo 藍染 hair with low twin tails, teal-emerald eyes, white
furisode-style kosode with red haneri collar, indigo short haori vest with
seigaiha 青海波 pattern, vermilion obi with back bow + bell charm, knee-length
pleated vermilion hakama, white tabi + zori, maple-leaf kanzashi.
~5.4 heads, 1.39 m to hair top (1.46 m incl. ahoge).

Outputs: xiaoling.blend, xiaoling.glb, textures/T_*.png
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy
from mathutils import Matrix, Vector

from sis_common import *          # noqa: F401,F403
import sis_common as SC
from sis_textures import build_textures

HEAD_OBJ = None


# ── head + face ─────────────────────────────────────────────────────────────

def head_surf(x, z):
    """Ray-cast the real (voxel-remeshed) head from the front → decals hug it."""
    hit, loc, _n, _i = HEAD_OBJ.ray_cast(Vector((x, -0.8, z)), Vector((0, 1, 0)))
    return loc.y if hit else face_y(x, z)


def build_head(M):
    global HEAD_OBJ
    parts = [
        sphere('skull', (0, 0.006, 1.266), (0.114, 0.108, 0.110), M['skin'], 32, 22),
        sphere('cheekL', (0.040, -0.010, 1.212), (0.070, 0.071, 0.064), M['skin'], 24, 16),
        sphere('cheekR', (-0.040, -0.010, 1.212), (0.070, 0.071, 0.064), M['skin'], 24, 16),
        sphere('chin', (0, -0.006, 1.184), (0.046, 0.054, 0.043), M['skin'], 24, 16),
    ]
    head = join_union(parts, 'Head', voxel=0.0045, smooth=0.55, iters=2)
    head.data.materials.clear()
    head.data.materials.append(M['skin'])
    weight_rigid(head, 'head')
    register(head)
    HEAD_OBJ = head

    for sy in (1, -1):
        ear = sphere('ear', (sy * 0.114, 0.006, 1.238),
                     (0.013, 0.022, 0.030), M['skin'], 16, 12)
        weight_rigid(ear, 'head')
        register(ear)

    # big eyes, curved decals hugging the actual head surface
    for sy in (1, -1):
        ex, ez = sy * 0.048, 1.246
        for nm, cx, cz, rx, rz, mat, off, rings, segs in (
            ('eye_white', ex, ez, 0.0330, 0.0395, M['eye_white'], 0.0045, 3, 40),
            ('iris', ex, ez, 0.0272, 0.0288, M['iris'], 0.0062, 3, 36),
            ('pupil', ex, ez, 0.0118, 0.0128, M['pupil'], 0.0074, 2, 28),
            ('hi_big', ex - 0.0098, ez + 0.0115, 0.0078, 0.0078, M['highlight'], 0.0082, 2, 20),
            ('hi_small', ex + 0.0108, ez - 0.0105, 0.0038, 0.0038, M['highlight'], 0.0082, 2, 16),
            ('blush', sy * 0.073, 1.202, 0.0230, 0.0115, M['blush'], 0.0022, 2, 24),
        ):
            p = face_patch(nm, cx, cz, rx, rz, mat, offset=off, rings=rings,
                           segs=segs, surf=head_surf)
            weight_rigid(p, 'head')
            register(p)
        lash = face_band('lash', ex, ez, 0.0368, 0.0438, 0.20, PI - 0.20,
                         0.0088, M['lash'], offset=0.0064, segs=30,
                         inner=0.86, surf=head_surf)
        weight_rigid(lash, 'head')
        register(lash)
        brow_pts = []
        for i in range(5):
            t = i / 4.0
            brow_pts.append((ex - 0.024 + 0.048 * t,
                             1.302 + 0.0045 * math.sin(PI * t)))
        brow = tube('brow', [(x, head_surf(x, z) - 0.0045, z) for x, z in brow_pts],
                    [0.0021] * 5, M['brow'], segments=8)
        weight_rigid(brow, 'head')
        register(brow)

    nose = face_patch('nose', 0.0, 1.215, 0.0055, 0.0040, M['skin_shadow'],
                      offset=0.0022, rings=2, segs=16, surf=head_surf)
    weight_rigid(nose, 'head')
    register(nose)
    smile = [(-0.019, 1.1865), (-0.010, 1.1815), (0.0, 1.1795),
             (0.010, 1.1815), (0.019, 1.1865)]
    mouth = tube('mouth', [(x, head_surf(x, z) - 0.0028, z) for x, z in smile],
                 [0.0025] * 5, M['mouth'], segments=8)
    weight_rigid(mouth, 'head')
    register(mouth)


# ── hair ────────────────────────────────────────────────────────────────────

def rot_uv(o):
    """Swap u/v on the UV layer so hair strands run vertically on spheres."""
    uv = o.data.uv_layers.active.data
    for d in uv:
        u, v = d.uv
        d.uv = (v, u)
    return o


def build_hair(M):
    hair = M['hair']
    cap = sphere('hair_cap', (0, 0.030, 1.270), (0.125, 0.118, 0.122), hair, 36, 24)
    rot_uv(cap)
    weight_rigid(cap, 'head')
    register(cap)
    back = sphere('hair_back', (0, 0.066, 1.185), (0.116, 0.086, 0.148),
                  M['hair_dark'], 32, 22)
    weight_rigid(back, 'head')
    register(back)

    # fringe: 8 overlapping blades draping in front of the forehead from the
    # hairline; tips end at pre-shift z >= 1.305 (world >= 1.283, above brows)
    for i in range(8):
        x = -0.098 + 0.028 * i
        q = min(1.0, abs(x) / 0.098)
        b = Vector((x * 0.94, -0.058 + 0.036 * q * q, 1.366 - 0.010 * q * q))
        d = Vector((x * 1.0, -0.58 + 0.28 * q * q, -1.0)).normalized()
        ln = 0.064 + 0.010 * q
        o = blade('bang_%d' % i, b, d, ln, 0.032, 0.010, hair, sections=5,
                  bend=(x * 0.06, -0.016, -0.002))
        weight_rigid(o, 'head')
        register(o)
    # crown cover layer: 5 short blades from the crown over the bang bases
    for i in range(5):
        x = (i - 2) * 0.034
        q = abs(x) / 0.068
        b = Vector((x * 0.86, -0.014 + 0.022 * q * q, 1.390 - 0.014 * q * q))
        d = Vector((x * 0.9, -0.80 + 0.12 * q * q, -0.80)).normalized()
        o = blade('crown_%d' % i, b, d, 0.060, 0.033, 0.009, hair,
                  sections=4, bend=(x * 0.04, -0.022, -0.014))
        weight_rigid(o, 'head')
        register(o)
    # asymmetric sweep lock across the fringe
    o = blade('bang_sweep', (0.010, -0.074, 1.362), (0.50, -0.34, -1.0),
              0.076, 0.018, 0.008, hair, sections=5,
              bend=(0.030, -0.018, -0.002))
    weight_rigid(o, 'head')
    register(o)
    # cheek-framing side bangs + longer side locks
    for sy in (1, -1):
        o = blade('side_bang', (sy * 0.094, -0.042, 1.330),
                  (sy * 0.10, -0.24, -1.0), 0.140, 0.030, 0.014, hair,
                  sections=6, bend=(sy * 0.006, -0.020, -0.006))
        weight_rigid(o, 'head')
        register(o)
        o = blade('side_lock', (sy * 0.110, 0.000, 1.300),
                  (sy * 0.03, -0.07, -1.0), 0.170, 0.024, 0.012, hair,
                  sections=6, bend=(sy * 0.004, -0.012, -0.004))
        weight_rigid(o, 'head')
        register(o)
    # nape locks over the back volume
    for i in range(5):
        x = (i - 2) * 0.040
        o = blade('nape_%d' % i, (x, 0.116 - 0.008 * abs(i - 2), 1.100),
                  (x * 0.8, 0.16, -1.0), 0.130, 0.034, 0.012, M['hair_dark'],
                  sections=4, bend=(0, 0.014, -0.008))
        weight_rigid(o, 'head')
        register(o)

    # low twin tails: 4 blades per side + mizuhiki cords + bells
    for sy in (1, -1):
        specs = [
            (0.000, 0.000, 0.16, 0.18, 0.420, 0.044, 0.026, 0.030, 0.022),
            (-0.024, 0.006, 0.08, 0.22, 0.380, 0.030, 0.018, 0.014, 0.018),
            (0.024, -0.006, 0.22, 0.12, 0.360, 0.030, 0.018, 0.034, 0.012),
            (0.000, 0.020, 0.15, 0.28, 0.395, 0.032, 0.018, 0.024, 0.032),
        ]
        for k, (ox, oy, dxs, dys, ln, w, th, bx, by) in enumerate(specs):
            b = (sy * (0.098 + ox), 0.070 + oy, 1.238 - 0.006 * k)
            o = blade('twintail_%d' % k, b, (sy * dxs, dys, -1.0), ln, w, th,
                      hair if k != 3 else M['hair_dark'], sections=8,
                      bend=(sy * bx, by, 0.012))
            weight_rigid(o, 'head')
            register(o)
        td = Vector((sy * 0.16, 0.18, -1.0)).normalized()
        rot = td.to_track_quat('Z', 'Y').to_euler()
        tie = torus('tail_tie_red', (sy * 0.106, 0.076, 1.224), 0.033, 0.009,
                    M['red'], rot=rot)
        weight_rigid(tie, 'head')
        register(tie)
        tie2 = torus('tail_tie_white', (sy * 0.111, 0.081, 1.214), 0.034, 0.0045,
                     M['white'], rot=rot)
        weight_rigid(tie2, 'head')
        register(tie2)
        cord = tube('bell_cord', [(sy * 0.124, 0.054, 1.212),
                                  (sy * 0.132, 0.050, 1.196)],
                    [0.0038, 0.0038], M['red_dark'], segments=8)
        weight_rigid(cord, 'head')
        register(cord)
        bell = sphere('tail_bell', (sy * 0.135, 0.048, 1.184),
                      (0.012, 0.012, 0.0135), M['gold'], 16, 12)
        weight_rigid(bell, 'head')
        register(bell)

    # maple-leaf kanzashi on the character's left side (+X)
    n = Vector((0.62, -0.66, 0.42)).normalized()
    up = Vector((0.22, 0.18, 0.95)).normalized()
    side = up.cross(n).normalized()
    up = n.cross(side).normalized()
    base = Vector((0.106, -0.030, 1.338))
    for (du, dv, rad, mat, rot) in (
        (-0.024, 0.004, 0.030, 'maple_light', -0.55),
        (0.022, 0.010, 0.038, 'maple', 0.40),
        (0.002, -0.026, 0.026, 'maple', 2.45),
    ):
        c = base + side * du + up * dv
        up_i = up * math.cos(rot) + side * math.sin(rot)
        leaf = star_leaf('kanzashi_leaf', c, n, up_i, rad, M[mat],
                         points=5, inner=0.46, thickness=0.004)
        weight_rigid(leaf, 'head')
        register(leaf)
    bead = sphere('kanzashi_bead', tuple(base + n * 0.006),
                  (0.0065, 0.0065, 0.0065), M['gold'], 12, 8)
    weight_rigid(bead, 'head')
    register(bead)

    # ahoge
    o = blade('ahoge', (0.008, 0.020, 1.388), (0.28, 0.16, 1.0), 0.056,
              0.010, 0.006, hair, sections=5, bend=(0.024, 0.012, 0.008))
    weight_rigid(o, 'head')
    register(o)


# ── skin body + hands ───────────────────────────────────────────────────────

def build_skin_body(M):
    skin = M['skin']
    parts = []
    torso = tube('torso', [(0, 0, 0.700), (0, 0, 0.755), (0, 0, 0.830),
                           (0, 0, 0.910), (0, 0, 0.975), (0, 0, 1.020)],
                 [0.094, 0.084, 0.076, 0.086, 0.090, 0.076], skin, segments=24)
    torso.scale = (1.0, 0.72, 1.0)
    bpy.context.view_layer.objects.active = torso
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    parts.append(torso)
    parts.append(sphere('hip_vol', (0, 0, 0.715), (0.094, 0.072, 0.076),
                        skin, 24, 16))
    parts.append(tube('neck', [(0, 0, 1.025), (0, 0.004, 1.075),
                               (0, 0.006, 1.130)], [0.027, 0.0245, 0.028],
                      skin, segments=20))
    for sy in (1, -1):
        parts.append(sphere('shoulder', (sy * 0.098, 0, 0.968),
                            (0.043, 0.040, 0.042), skin, 20, 14))
        parts.append(tube('upper_arm', [(sy * 0.098, 0, 0.968),
                                        (sy * 0.143, -0.003, 0.927),
                                        (sy * 0.186, -0.006, 0.888)],
                          [0.030, 0.027, 0.025], skin, segments=18))
        parts.append(sphere('elbow', (sy * 0.186, -0.006, 0.888),
                            (0.026, 0.025, 0.027), skin, 18, 12))
        parts.append(tube('forearm', [(sy * 0.186, -0.006, 0.888),
                                      (sy * 0.220, -0.009, 0.846),
                                      (sy * 0.252, -0.012, 0.806)],
                          [0.024, 0.022, 0.020], skin, segments=18))
        parts.append(sphere('thigh_top', (sy * 0.064, 0, 0.700),
                            (0.058, 0.055, 0.062), skin, 22, 14))
        parts.append(tube('thigh', [(sy * 0.064, 0, 0.700),
                                    (sy * 0.067, 0, 0.550),
                                    (sy * 0.070, 0, 0.410)],
                          [0.054, 0.047, 0.040], skin, segments=20))
        parts.append(sphere('knee', (sy * 0.070, 0, 0.405),
                            (0.040, 0.039, 0.041), skin, 18, 12))
        parts.append(tube('shin', [(sy * 0.070, 0, 0.405),
                                   (sy * 0.071, 0, 0.260),
                                   (sy * 0.072, 0, 0.115)],
                          [0.038, 0.033, 0.026], skin, segments=18))
    body = join_union(parts, 'SkinBody', voxel=0.0055, smooth=0.50, iters=2)
    body.data.materials.clear()
    body.data.materials.append(skin)
    weight_nearest(body, ['hips', 'spine', 'chest', 'neck',
                          'shoulder.L', 'upper_arm.L', 'forearm.L',
                          'shoulder.R', 'upper_arm.R', 'forearm.R',
                          'thigh.L', 'shin.L', 'thigh.R', 'shin.R'],
                   k=2, power=4.5)
    register(body)


def build_hand(M, sy):
    skin = M['skin']
    s = 'L' if sy > 0 else 'R'
    wrist = Vector((sy * 0.252, -0.012, 0.806))
    d = Vector((sy * 0.048, -0.004, -0.054)).normalized()
    side = Vector((0, 1, 0))
    parts = []
    palm_c = wrist + d * 0.020
    rot_y = math.atan2(d.x, d.z)
    parts.append(sphere('palm', palm_c, (0.022, 0.019, 0.030), skin, 20, 14,
                        rot=(0, rot_y, 0)))
    for i in range(4):
        start = palm_c + d * 0.021 + side * ((i - 1.5) * 0.0088)
        parts.append(tube('finger_%d' % i, [start, start + d * 0.014,
                                            start + d * 0.027],
                          [0.0058, 0.0053, 0.0039], skin, segments=10))
    ta = palm_c + Vector((0, -0.017, 0.004))
    tb = ta + Vector((sy * 0.009, -0.012, -0.011))
    parts.append(tube('thumb', [ta, tb], [0.0068, 0.0044], skin, segments=10))
    hand = join_union(parts, 'Hand_' + s)
    weight_rigid(hand, 'hand.' + s)
    register(hand)


# ── outfit ──────────────────────────────────────────────────────────────────

def mirror_pts(pts, sy):
    return [(sy * p[0], p[1], p[2]) for p in pts]


def build_outfit(M):
    # 1) white kosode (kimono-style top)
    kosode = tube('kosode', [(0, 0, 0.800), (0, 0, 0.860), (0, 0, 0.930),
                             (0, 0, 0.995), (0, 0, 1.030)],
                  [0.078, 0.086, 0.088, 0.090, 0.070], M['white'],
                  segments=28, y_scale=0.78)
    weight_nearest(kosode, ['spine', 'chest'], k=2, power=2.5)
    register(kosode)

    # red haneri collar: two flat ribbons crossing at the chest (kimono style)
    collar_a = [(0.040, -0.052, 1.040), (0.024, -0.071, 1.000),
                (-0.010, -0.079, 0.952), (-0.040, -0.075, 0.906)]
    collar_b = [(-0.040, -0.050, 1.040), (-0.024, -0.069, 1.000),
                (0.008, -0.076, 0.952), (0.034, -0.072, 0.910)]
    for nm, pts, w in (('haneri_b', collar_b, [0.030, 0.032, 0.032, 0.030]),
                       ('haneri_a', collar_a, [0.030, 0.032, 0.032, 0.032]),
                       ('haneri_neck', [(0.040, -0.052, 1.040),
                                        (0.036, -0.020, 1.046),
                                        (0.0, 0.004, 1.048),
                                        (-0.036, -0.020, 1.046),
                                        (-0.040, -0.050, 1.040)],
                        [0.028, 0.028, 0.028, 0.028, 0.028])):
        o = ribbon(nm, pts, w, M['red'], normal_axis=(0, -1, 0))
        weight_rigid(o, 'chest')
        register(o)

    # 2) indigo short haori vest (open front, seigaiha texture)
    rows = [(1.028, 0.072, 0.84), (1.002, 0.092, 0.80), (0.970, 0.102, 0.80),
            (0.930, 0.100, 0.80), (0.880, 0.104, 0.80), (0.835, 0.112, 0.82)]
    angles = [0.50 + (TAU - 1.00) * i / 40 for i in range(41)]
    # uv v repeat keeps seigaiha cells ~square: arc length ≈ 0.52 m, height 0.17 m
    haori = panel('haori', rows, angles, M['haori'], uv_v_repeat=0.33,
                  uv_u_repeat=1.0)
    weight_nearest(haori, ['chest', 'spine'], k=2, power=2.0)
    register(haori)
    for sy in (1, -1):
        edge_pts = []
        for (z, r, ysc) in rows:
            th = sy * 0.50
            edge_pts.append((r * math.sin(th), -r * ysc * math.cos(th), z))
        trim = tube('haori_trim', edge_pts, [0.0075] * len(edge_pts), M['red'],
                    segments=10)
        weight_nearest(trim, ['chest', 'spine'], k=2, power=2.0)
        register(trim)
    neck_band = [(0.040, -0.044, 1.036), (0.046, -0.010, 1.046),
                 (0.036, 0.028, 1.052), (0.0, 0.050, 1.054),
                 (-0.036, 0.028, 1.052), (-0.046, -0.010, 1.046),
                 (-0.040, -0.044, 1.036)]
    band = tube('haori_collar', neck_band, [0.012] * len(neck_band), M['red'],
                segments=12)
    weight_rigid(band, 'chest')
    register(band)

    # 3) suzu bell ("小铃") hanging at the collar crossing
    knot = sphere('chest_knot', (0, -0.084, 0.957), (0.012, 0.010, 0.012),
                  M['red_dark'], 16, 12)
    weight_rigid(knot, 'chest')
    register(knot)
    cord = tube('bell_cord_chest', [(0, -0.088, 0.950), (0, -0.094, 0.934)],
                [0.0036, 0.0036], M['red_dark'], segments=8)
    weight_rigid(cord, 'chest')
    register(cord)
    bell = sphere('chest_bell', (0, -0.096, 0.922), (0.0145, 0.0145, 0.0155),
                  M['gold'], 18, 12)
    weight_rigid(bell, 'chest')
    register(bell)
    ring = torus('chest_bell_ring', (0, -0.096, 0.937), 0.0055, 0.0022,
                 M['gold_dark'], rot=(PI / 2, 0, 0), major_seg=16, minor_seg=6)
    weight_rigid(ring, 'chest')
    register(ring)

    # 4) vermilion obi sash + gold cord (obijime) + hanging bell / maple charm
    obi = tube('obi', [(0, 0, 0.742), (0, 0, 0.800), (0, 0, 0.848)],
               [0.098, 0.101, 0.096], M['obi'], segments=36, y_scale=0.82)
    weight_nearest(obi, ['hips', 'spine'], k=2, power=3.0)
    register(obi)
    obijime = torus('obijime', (0, 0, 0.797), 0.1035, 0.0055, M['gold'],
                    scale=(1.0, 0.82, 1.0), major_seg=40, minor_seg=8)
    weight_nearest(obijime, ['hips', 'spine'], k=2, power=3.0)
    register(obijime)
    cknot = sphere('cord_knot', (0, -0.087, 0.797), (0.014, 0.008, 0.010),
                   M['gold'], 14, 10)
    weight_rigid(cknot, 'hips')
    register(cknot)
    for sy in (1, -1):
        pts = [(sy * 0.006, -0.091, 0.790), (sy * 0.012, -0.096, 0.756),
               (sy * 0.015, -0.099, 0.722)]
        cord = tube('cord_end', pts, [0.0045] * 3, M['gold'], segments=8)
        weight_rigid(cord, 'hips')
        register(cord)
    cbell = sphere('cord_bell', (0.015, -0.100, 0.712), (0.0105, 0.0105, 0.0115),
                   M['gold'], 14, 10)
    weight_rigid(cbell, 'hips')
    register(cbell)
    cleaf = star_leaf('cord_leaf', (-0.016, -0.100, 0.706), (0, -1, 0.15),
                      (0.1, 0, 1), 0.020, M['maple'], points=5, inner=0.46,
                      thickness=0.004)
    weight_rigid(cleaf, 'hips')
    register(cleaf)

    # 5) big red back bow on the obi
    bknot = sphere('bow_knot', (0, 0.090, 0.800), (0.020, 0.017, 0.023),
                   M['red_dark'], 18, 14)
    weight_rigid(bknot, 'spine')
    register(bknot)
    for sy in (1, -1):
        loop = blade('bow_loop', (sy * 0.010, 0.090, 0.812),
                     (sy * 0.95, 0.20, 0.42), 0.125, 0.052, 0.018, M['red'],
                     sections=5, bend=(sy * 0.020, 0.016, -0.034))
        weight_rigid(loop, 'spine')
        register(loop)
        tail = blade('bow_tail', (sy * 0.014, 0.090, 0.790),
                     (sy * 0.28, 0.10, -1.0), 0.150, 0.032, 0.012, M['red'],
                     sections=5, bend=(sy * 0.026, 0.020, -0.006))
        weight_rigid(tail, 'spine')
        register(tail)

    # 6) knee-length pleated vermilion hakama skirt
    skirt = pleated_skirt('hakama', [(0.765, 0.094, 0.84), (0.720, 0.106, 0.85),
                                     (0.650, 0.121, 0.86), (0.575, 0.137, 0.87),
                                     (0.500, 0.153, 0.88)],
                          M['hakama'], n_ang=72, n_pleats=14,
                          pleat_depth=0.075)
    weight_nearest(skirt, ['hips', 'thigh.L', 'thigh.R'], k=2, power=2.2)
    register(skirt)

    # 7) furisode-style white sleeves + red cuff rim + hanging pouch
    for sy in (1, -1):
        s = 'L' if sy > 0 else 'R'
        pts = [(sy * 0.092, -0.002, 0.972), (sy * 0.140, -0.006, 0.925),
               (sy * 0.190, -0.010, 0.878), (sy * 0.228, -0.014, 0.836)]
        sleeve = tube('sleeve.' + s, pts, [0.046, 0.052, 0.060, 0.066],
                      M['white'], segments=22, cap_start=True, cap_end=False)
        weight_nearest(sleeve, ['shoulder.' + s, 'upper_arm.' + s,
                                'forearm.' + s], k=2, power=3.0)
        register(sleeve)
        d = (Vector(pts[-1]) - Vector(pts[-2])).normalized()
        p_end = Vector(pts[-1])
        lining = tube('cuff_lining.' + s,
                      [tuple(p_end - d * 0.008), tuple(p_end + d * 0.006)],
                      [0.0678, 0.0670], M['red'], segments=22,
                      cap_start=False, cap_end=False)
        weight_rigid(lining, 'forearm.' + s)
        register(lining)
        pouch = cloth_bag('tamoto.' + s, (sy * 0.214, -0.004, 0.848),
                          0.050, 0.056, 0.046, 0.175, 0.020, M['white'],
                          sway=sy * 0.012, sections=5)
        weight_nearest(pouch, ['upper_arm.' + s, 'forearm.' + s],
                       k=2, power=2.2)
        register(pouch)
        knot_s = sphere('sleeve_knot.' + s, (sy * 0.250, -0.026, 0.848),
                        (0.010, 0.008, 0.010), M['red'], 12, 8)
        weight_rigid(knot_s, 'forearm.' + s)
        register(knot_s)
        for k, ang in enumerate((0.5, -0.5)):
            t = blade('sleeve_ribbon.%d' % k + s,
                      (sy * 0.250, -0.028, 0.846),
                      (sy * (0.5 + 0.4 * k), -0.25, -0.8),
                      0.050, 0.012, 0.005, M['red'], sections=3,
                      bend=(sy * 0.008, -0.004, -0.004))
            weight_rigid(t, 'forearm.' + s)
            register(t)

    # 8) white tabi socks (below-knee) with red cuff band
    for sy in (1, -1):
        s = 'L' if sy > 0 else 'R'
        sock = tube('sock.' + s, [(sy * 0.070, 0, 0.385), (sy * 0.070, 0, 0.300),
                                  (sy * 0.071, 0, 0.200), (sy * 0.072, 0, 0.095)],
                    [0.040, 0.036, 0.033, 0.028], M['white'], segments=20)
        weight_nearest(sock, ['shin.' + s, 'foot.' + s], k=2, power=3.5)
        register(sock)
        band = torus('sock_band.' + s, (sy * 0.070, 0, 0.381), 0.0405, 0.0048,
                     M['red'])
        weight_rigid(band, 'shin.' + s)
        register(band)

    # 9) zori sandals: socked feet + lacquer sole + vermilion hanao straps
    for sy in (1, -1):
        s = 'L' if sy > 0 else 'R'
        foot = sphere('foot.' + s, (sy * 0.072, -0.036, 0.052),
                      (0.043, 0.078, 0.042), M['white'], 20, 14)
        weight_rigid(foot, 'foot.' + s)
        register(foot)
        toe = sphere('toe.' + s, (sy * 0.072, -0.104, 0.040),
                     (0.038, 0.036, 0.030), M['white'], 18, 12)
        weight_rigid(toe, 'toe.' + s)
        register(toe)
        sole = box('sole.' + s, (sy * 0.072, -0.040, 0.015),
                   (0.088, 0.158, 0.022), M['sole'], bevel=0.010)
        weight_rigid(sole, 'foot.' + s)
        register(sole)
        for sgn in (1, -1):
            strap_pts = [(sy * 0.072, -0.122, 0.044),
                         (sy * 0.072 + sgn * 0.024, -0.086, 0.060),
                         (sy * 0.072 + sgn * 0.043, -0.052, 0.030)]
            strap = tube('strap', strap_pts, [0.0060, 0.0058, 0.0055],
                         M['sandal_strap'], segments=8)
            weight_rigid(strap, 'foot.' + s)
            register(strap)

    # 10) kinchaku drawstring pouch on the right hip (asymmetric detail)
    pouch = sphere('kinchaku', (-0.136, -0.030, 0.690), (0.030, 0.025, 0.040),
                   M['pouch'], 22, 16)
    weight_rigid(pouch, 'hips')
    register(pouch)
    draw = torus('kinchaku_draw', (-0.136, -0.030, 0.724), 0.018, 0.0045,
                 M['red'], scale=(1.0, 0.85, 1.0), major_seg=24, minor_seg=8)
    weight_rigid(draw, 'hips')
    register(draw)
    cord = tube('kinchaku_cord', [(-0.126, -0.022, 0.748),
                                  (-0.134, -0.028, 0.727)],
                [0.0040, 0.0040], M['red_dark'], segments=8)
    weight_rigid(cord, 'hips')
    register(cord)
    pb = sphere('kinchaku_bell', (-0.152, -0.050, 0.700),
                (0.009, 0.009, 0.010), M['gold'], 12, 8)
    weight_rigid(pb, 'hips')
    register(pb)


# ── stage / lights / camera ─────────────────────────────────────────────────

def look_at(o, target):
    o.rotation_euler = (Vector(target) - o.location).to_track_quat(
        '-Z', 'Y').to_euler()


def area_light(name, loc, energy, size, color, target=(0, 0, 0.74)):
    l = bpy.data.lights.new(name, 'AREA')
    l.energy = energy
    l.shape = 'DISK'
    l.size = size
    l.color = color
    o = bpy.data.objects.new(name, l)
    link(o)
    o.location = loc
    look_at(o, target)
    return o


def build_stage(M, tex):
    sc = bpy.context.scene
    world = bpy.data.worlds.new('XiaolingWorld')
    world.use_nodes = True
    bg = world.node_tree.nodes['Background']
    bg.inputs['Color'].default_value = (*srgb('#C9D0E4'), 1.0)
    bg.inputs['Strength'].default_value = 0.35
    sc.world = world

    # seamless studio cyclorama (warm cream floor → soft periwinkle top)
    bpy.ops.mesh.primitive_cylinder_add(vertices=96, radius=4.4, depth=6.4,
                                        end_fill_type='NOTHING',
                                        location=(0, 0, 3.1))
    wall = bpy.context.object
    wall.name = 'Cyclorama'
    m = bpy.data.materials.new('Backdrop')
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    nodes.clear()
    out = nodes.new('ShaderNodeOutputMaterial')
    tc = nodes.new('ShaderNodeTexCoord')
    sep = nodes.new('ShaderNodeSeparateXYZ')
    ramp = nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (*srgb('#F8EDDD'), 1)
    ramp.color_ramp.elements[1].position = 0.50
    ramp.color_ramp.elements[1].color = (*srgb('#EDE7E4'), 1)
    e = ramp.color_ramp.elements.new(1.0)
    e.color = (*srgb('#C7D2EC'), 1)
    emit = nodes.new('ShaderNodeEmission')
    emit.inputs['Strength'].default_value = 0.95
    links.new(tc.outputs['Generated'], sep.inputs['Vector'])
    links.new(sep.outputs['Z'], ramp.inputs['Fac'])
    links.new(ramp.outputs['Color'], emit.inputs['Color'])
    links.new(emit.outputs['Emission'], out.inputs['Surface'])
    m.use_backface_culling = False
    wall.data.materials.append(m)
    for p in wall.data.polygons:
        p.use_smooth = True

    # floor
    bpy.ops.mesh.primitive_cylinder_add(vertices=96, radius=4.4, depth=0.06,
                                        location=(0, 0, -0.032))
    floor = bpy.context.object
    floor.name = 'Floor'
    fm = bpy.data.materials.new('FloorMat')
    fm.use_nodes = True
    fnodes, flinks = fm.node_tree.nodes, fm.node_tree.links
    fnodes.clear()
    fout = fnodes.new('ShaderNodeOutputMaterial')
    femit = fnodes.new('ShaderNodeEmission')
    femit.inputs['Color'].default_value = (*srgb('#F4E9DA'), 1)
    femit.inputs['Strength'].default_value = 0.92
    flinks.new(femit.outputs['Emission'], fout.inputs['Surface'])
    floor.data.materials.append(fm)

    # stage rings + scattered maple leaves
    ring = torus('stage_ring', (0, 0, 0.003), 0.470, 0.006, M['red'])
    ring2 = torus('stage_ring_in', (0, 0, 0.003), 0.448, 0.0025, M['gold'])
    spots = [(0.30, -0.14, 0.042, 0.4, 'maple'), (-0.34, 0.04, 0.036, 1.3, 'maple_light'),
             (0.20, 0.26, 0.032, 2.2, 'maple_light'), (-0.22, -0.28, 0.038, 3.0, 'maple'),
             (0.40, 0.14, 0.030, 4.1, 'maple'), (-0.42, -0.14, 0.033, 5.2, 'maple_light'),
             (0.04, 0.36, 0.028, 0.9, 'maple')]
    for i, (fx, fy, rad, ang, mat) in enumerate(spots):
        up = (math.cos(ang), math.sin(ang), 0.0)
        lf = star_leaf('floor_leaf_%d' % i, (fx, fy, 0.006), (0, 0, 1), up,
                       rad, M[mat], points=5, inner=0.46, thickness=0.004)
        lf.data.materials[0].use_backface_culling = False

    # painterly contact shadow
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0, 0, 0.004))
    sh = bpy.context.object
    sh.name = 'ContactShadow'
    sh.scale = (0.76, 0.50, 1.0)
    bpy.context.view_layer.objects.active = sh
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    sm = bpy.data.materials.new('ContactShadowMat')
    sm.use_nodes = True
    nodes, links = sm.node_tree.nodes, sm.node_tree.links
    nodes.clear()
    out = nodes.new('ShaderNodeOutputMaterial')
    t = nodes.new('ShaderNodeTexImage')
    t.image = tex['shadow']
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    bsdf.inputs['Roughness'].default_value = 1.0
    links.new(t.outputs['Color'], bsdf.inputs['Base Color'])
    links.new(t.outputs['Alpha'], bsdf.inputs['Alpha'])
    links.new(bsdf.outputs['BSDF'], out.inputs['Surface'])
    sm.blend_method = 'BLEND'
    sm.shadow_method = 'NONE'
    sm.use_backface_culling = False
    sh.data.materials.append(sm)

    # lights
    area_light('Key', (2.6, -3.2, 3.7), 720, 3.6, (1.0, 0.84, 0.68))
    area_light('Fill', (-2.9, -2.0, 2.0), 250, 3.0, (0.62, 0.74, 1.0))
    area_light('Rim', (0.4, 2.8, 3.1), 520, 2.6, (1.0, 0.72, 0.74))
    area_light('Top', (0, 0, 4.4), 150, 3.0, (1.0, 0.94, 0.86))

    # camera
    cam_d = bpy.data.cameras.new('Camera')
    cam_d.lens = 70
    cam_d.sensor_width = 36
    cam = bpy.data.objects.new('Camera', cam_d)
    link(cam)
    cam.location = (0, -3.7, 0.84)
    look_at(cam, (0, 0, 0.73))
    sc.camera = cam
    return cam


# ── idle animation (2.0 s, 24 fps, frames 0..48, loop) ──────────────────────

def build_idle(arm):
    sc = bpy.context.scene
    sc.render.fps = 24
    sc.frame_start = 0
    sc.frame_end = 48
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode='POSE')
    arm.animation_data_create()
    act = bpy.data.actions.new('Idle')
    arm.animation_data.action = act
    D = math.radians

    def w(f, phase=0.0, mul=1.0):
        return math.sin(TAU * (f / 48.0) * mul + phase)

    def w2(f, phase=0.0):
        return math.sin(TAU * (f / 48.0) * 2.0 + phase)

    pbs = arm.pose.bones
    for pb in pbs:
        pb.rotation_mode = 'XYZ'
    frames = list(range(0, 49, 4))
    for f in frames:
        def setrot(name, rx=0.0, ry=0.0, rz=0.0):
            pb = pbs[name]
            pb.rotation_euler = (D(rx), D(ry), D(rz))
            pb.keyframe_insert('rotation_euler', frame=f)

        def setloc(name, x=0.0, y=0.0, z=0.0):
            pb = pbs[name]
            pb.location = (x, y, z)
            pb.keyframe_insert('location', frame=f)

        # bones are +Z aligned: local X ≈ world X (pitch), local Y along bone,
        # local Z ≈ world -Y (side tilt / yaw for vertical bones)
        setloc('hips', 0.0035 * w(f), 0.0022 * w2(f), 0.0)
        setrot('hips', rx=0.0, ry=0.0, rz=1.1 * w(f))
        setrot('spine', rx=-0.8 * w2(f), rz=-0.8 * w(f))
        setrot('chest', rx=-1.3 * w2(f), rz=0.6 * w(f))
        setrot('neck', rx=0.9 * w2(f, 0.4), rz=-0.6 * w(f))
        setrot('head', rx=1.2 * w2(f, 0.8), rz=2.4 * w(f), ry=0.0)
        for sy, s in ((1, 'L'), (-1, 'R')):
            ph = 0.0 if sy > 0 else 0.55
            setrot('shoulder.' + s, rx=0.9 * w2(f))
            setrot('upper_arm.' + s, rx=3.0 * w(f, ph), rz=1.4 * w2(f, ph))
            setrot('forearm.' + s, rx=2.2 * w(f, ph + 0.6), rz=0.0)
            setrot('hand.' + s, rx=2.4 * w(f, ph + 1.1), rz=0.0)
            setrot('thigh.' + s, rx=0.5 * w(f))
            setrot('shin.' + s, rx=-0.4 * w(f))
    # linear-ish clean loop: Bezier auto-clamped is fine (keys every 4 frames)
    for fc in act.fcurves:
        for kp in fc.keyframe_points:
            kp.interpolation = 'BEZIER'
            kp.handle_left_type = 'AUTO_CLAMPED'
            kp.handle_right_type = 'AUTO_CLAMPED'
    bpy.ops.object.mode_set(mode='OBJECT')
    sc.frame_set(0)
    return act


# ── materials ───────────────────────────────────────────────────────────────

def build_materials(tex):
    M = {}
    M['skin'] = mat_toon('Skin', PAL['skin'], low=0.64, mid=0.87)
    M['skin_shadow'] = mat_toon('SkinShadow', PAL['skin_shadow'], low=0.7, mid=0.9)
    M['blush'] = mat_toon('Blush', PAL['blush'], low=0.80, mid=0.94)
    M['hair'] = mat_toon('Hair', img=tex['hair'], low=0.52, mid=0.82)
    M['hair_dark'] = mat_toon('HairDark', PAL['hair_dark'], low=0.40, mid=0.74)
    M['white'] = mat_toon('WhiteCloth', PAL['white'], low=0.66, mid=0.88)
    M['haori'] = mat_toon('Haori', img=tex['haori'], low=0.64, mid=0.88)
    M['hakama'] = mat_toon('Hakama', img=tex['hakama'], low=0.52, mid=0.82)
    M['obi'] = mat_toon('Obi', img=tex['obi'], low=0.56, mid=0.84)
    M['red'] = mat_toon('Red', PAL['red'], low=0.50, mid=0.80)
    M['red_dark'] = mat_toon('RedDark', PAL['red_dark'], low=0.52, mid=0.82)
    M['gold'] = mat_toon('Gold', PAL['gold'], low=0.46, mid=0.78)
    M['gold_dark'] = mat_toon('GoldDark', PAL['gold_dark'], low=0.46, mid=0.76)
    M['maple'] = mat_toon('Maple', PAL['maple'], low=0.52, mid=0.82)
    M['maple_light'] = mat_toon('MapleLight', PAL['maple_light'], low=0.56, mid=0.84)
    M['pouch'] = mat_toon('Pouch', '#D98A3C', low=0.52, mid=0.82)
    M['sole'] = mat_toon('Sole', PAL['sole'], low=0.55, mid=0.82)
    M['sandal_strap'] = mat_toon('SandalStrap', PAL['sandal_strap'],
                                 low=0.50, mid=0.80)
    M['eye_white'] = mat_toon('EyeWhite', '#FDFBF4', low=0.84, mid=0.95)
    M['iris'] = mat_emit_tex('EyeIris', tex['iris'], 1.0, fallback=PAL['iris'])
    M['pupil'] = mat_emit('Pupil', '#0E1A1A', 1.0)
    M['highlight'] = mat_emit('EyeHighlight', '#FFFFFF', 1.35)
    M['lash'] = mat_emit('Lash', PAL['lash'], 1.0)
    M['brow'] = mat_emit('Brow', PAL['brow'], 1.0)
    M['mouth'] = mat_toon('Mouth', PAL['mouth'], low=0.7, mid=0.9)
    om = mat_flat('OutlineMat', PAL['outline'], rough=1.0, backface=True)
    om.shadow_method = 'NONE'
    M['outline'] = om
    return M


# ── assertions on the built scene ───────────────────────────────────────────

def scene_metrics(char, outline, arm):
    me = char.data
    verts = len(me.vertices)
    tris = sum(len(p.vertices) - 2 for p in me.polygons)
    quads = sum(1 for p in me.polygons if len(p.vertices) == 4)
    ngons = sum(1 for p in me.polygons if len(p.vertices) > 4)
    tris_out = sum(len(p.vertices) - 2 for p in outline.data.polygons)
    xs = [v.co.x for v in me.vertices]
    ys = [v.co.y for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    # weight coverage: every vertex must have total deform weight >= 0.999
    deform_idx = {i for i, g in enumerate(char.vertex_groups)
                  if g.name in SC.DEFORM}
    min_w = 1.0
    max_inf = 0
    uncovered = 0
    for v in me.vertices:
        tot = sum(g.weight for g in v.groups if g.group in deform_idx)
        if tot < 0.999:
            uncovered += 1
        min_w = min(min_w, tot)
        max_inf = max(max_inf, len(v.groups))
    return {
        'verts': verts, 'tris': tris, 'quads': quads, 'ngons': ngons,
        'faces': len(me.polygons),
        'quad_ratio': round(quads / max(1, len(me.polygons)), 4),
        'tris_outline': tris_out, 'verts_outline': len(outline.data.vertices),
        'bounds_min': [round(min(xs), 4), round(min(ys), 4), round(min(zs), 4)],
        'bounds_max': [round(max(xs), 4), round(max(ys), 4), round(max(zs), 4)],
        'dims': [round(max(xs) - min(xs), 4), round(max(ys) - min(ys), 4),
                 round(max(zs) - min(zs), 4)],
        'materials': len(me.materials),
        'bones': len(arm.data.bones),
        'deform_bones': sum(1 for b in arm.data.bones if b.use_deform),
        'min_weight_sum': round(min_w, 5), 'max_influences': max_inf,
        'uncovered_verts': uncovered,
        'uv_layers': [l.name for l in me.uv_layers],
        'action': arm.animation_data.action.name if (
            arm.animation_data and arm.animation_data.action) else None,
    }


def assert_build(m, tex):
    errs = []
    if not (1.38 <= m['bounds_max'][2] <= 1.50):
        errs.append('height out of range: %s' % m['bounds_max'][2])
    if not (-0.01 <= m['bounds_min'][2] <= 0.03):
        errs.append('feet not on ground: %s' % m['bounds_min'][2])
    if m['tris'] < 30000:
        errs.append('too few tris: %d' % m['tris'])
    if m['quad_ratio'] < 0.80:
        errs.append('quad ratio %.3f < 0.80' % m['quad_ratio'])
    if not (16 <= m['bones'] <= 24):
        errs.append('bones %d not in 16..24' % m['bones'])
    if m['min_weight_sum'] < 0.999 or m['uncovered_verts'] != 0:
        errs.append('weight coverage: min=%.4f uncovered=%d' % (
            m['min_weight_sum'], m['uncovered_verts']))
    if m['materials'] < 20:
        errs.append('materials %d < 20' % m['materials'])
    if len(tex) < 4 or len(tex) > 8:
        errs.append('texture count %d not in 4..8' % len(tex))
    if not m['uv_layers']:
        errs.append('no UV layer')
    if m['action'] != 'Idle':
        errs.append('idle action missing')
    # degenerate (zero-area) faces
    deg = sum(1 for p in bpy.data.objects['Xiaoling'].data.polygons
              if p.area < 1e-10)
    m['degenerate_faces'] = deg
    if deg > m['faces'] * 0.005:
        errs.append('degenerate faces %d' % deg)
    if errs:
        raise RuntimeError('SISTER_BUILD_ASSERT_FAILED: ' + '; '.join(errs))


def main():
    reset()
    tex = build_textures()
    M = build_materials(tex)
    arm = build_armature()
    i_head = len(PARTS)
    build_head(M)
    build_hair(M)
    # drop the whole head+hair group 22 mm to shorten the visible neck
    for o in PARTS[i_head:]:
        o.data.transform(Matrix.Translation((0.0, 0.0, -0.022)))
    build_skin_body(M)
    build_hand(M, 1.0)
    build_hand(M, -1.0)
    build_outfit(M)
    char = join_character(arm)
    outline = add_outline(char, M['outline'], thickness=0.0032)
    build_stage(M, tex)
    act = build_idle(arm)
    m = scene_metrics(char, outline, arm)
    assert_build(m, tex)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    export_glb(char, outline, arm, animated=True)
    m['blend_bytes'] = os.path.getsize(BLEND)
    m['glb_bytes'] = os.path.getsize(GLB)
    m['textures'] = sorted(os.path.basename(i.filepath_raw)
                           for i in bpy.data.images if i.name.startswith('T_'))
    m['embedded_textures'] = sorted(e[1].name for e in EXPORT_SPEC.values()
                                    if e[0] == 'tex')
    m['idle_fcurves'] = len(act.fcurves)
    m['idle_frames'] = [bpy.context.scene.frame_start,
                        bpy.context.scene.frame_end]
    print('SISTER_METRICS ' + repr(m))
    print('SISTER_BUILD_OK blend=%s glb=%s tris=%d tris_outline=%d verts=%d '
          'bones=%d mats=%d textures=%d quad_ratio=%.3f height=%.3f m '
          'glb_bytes=%d blend_bytes=%d' % (
              BLEND, GLB, m['tris'], m['tris_outline'], m['verts'],
              m['bones'], m['materials'], len(tex), m['quad_ratio'],
              m['bounds_max'][2], m['glb_bytes'], m['blend_bytes']))


if __name__ == '__main__':
    main()
