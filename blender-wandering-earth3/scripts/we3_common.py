"""Shared helpers for the 《流浪地球3》 opening-shot procedural replica.

Pure bpy/bmesh/mathutils, Blender 3.4.1 (EEVEE Legacy on Intel Mac).
Everything is generated from code: no external meshes, images, textures or fonts
(only Blender's built-in Bfont for the digits "03").
"""
import math
import random

import bpy
from mathutils import Vector, noise


# ---------------------------------------------------------------- colour utils
def srgb_hex(h):
    """'#rrggbb' -> linear RGBA tuple."""
    h = h.lstrip('#')
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))

    def lin(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(r), lin(g), lin(b), 1.0)


# ---------------------------------------------------------------- noise utils
def fbm(x, y, octaves=3, seed=0.0):
    """Fractal noise in roughly [-1, 1] (deterministic)."""
    s = 0.0
    amp = 1.0
    freq = 1.0
    tot = 0.0
    for _ in range(octaves):
        s += amp * noise.noise(Vector((x * freq + seed * 17.3, y * freq - seed * 9.1, seed * 3.7)))
        tot += amp
        amp *= 0.5
        freq *= 2.03
    return s / tot


def ridged(x, y, octaves=4, seed=0.0):
    """Ridged fractal noise in [0, 1]."""
    s = 0.0
    amp = 1.0
    freq = 1.0
    tot = 0.0
    for _ in range(octaves):
        n = noise.noise(Vector((x * freq + seed * 5.3, y * freq + seed * 11.9, seed * 1.3)))
        n = 1.0 - abs(n)
        s += amp * n * n
        tot += amp
        amp *= 0.5
        freq *= 2.1
    return s / tot


def smoothstep(e0, e1, x):
    if e0 == e1:
        return 1.0 if x >= e1 else 0.0
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


# ---------------------------------------------------------------- geometry kit
class Geo:
    """Accumulates polygons (with per-face material index) into one mesh object."""

    def __init__(self):
        self.v = []
        self.f = []
        self.mi = []

    # -- primitives ---------------------------------------------------------
    def _push(self, verts):
        base = len(self.v)
        self.v.extend((float(p[0]), float(p[1]), float(p[2])) for p in verts)
        return base

    def quad(self, a, b, c, d, mi=0):
        b0 = self._push([a, b, c, d])
        self.f.append((b0, b0 + 1, b0 + 2, b0 + 3))
        self.mi.append(mi)

    def tri(self, a, b, c, mi=0):
        b0 = self._push([a, b, c])
        self.f.append((b0, b0 + 1, b0 + 2))
        self.mi.append(mi)

    def box(self, c, s, mi=0, rot_z=0.0, taper=1.0):
        """Axis-aligned box (centre c, full size s), optional Z rotation / top taper."""
        cx, cy, cz = c
        sx, sy, sz = s[0] / 2.0, s[1] / 2.0, s[2] / 2.0
        cs, sn = math.cos(rot_z), math.sin(rot_z)
        pts = []
        for dz, t in ((-sz, 1.0), (sz, taper)):
            for dx, dy in ((-sx, -sy), (sx, -sy), (sx, sy), (-sx, sy)):
                x = cx + (dx * t) * cs - (dy * t) * sn
                y = cy + (dx * t) * sn + (dy * t) * cs
                z = cz + dz
                pts.append((x, y, z))
        b0 = self._push(pts)
        q = [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        for a, b, c2, d in q:
            self.f.append((b0 + a, b0 + b, b0 + c2, b0 + d))
            self.mi.append(mi)

    def beam(self, p0, p1, w, mi=0, cap=True):
        """Square-section beam between two points."""
        p0 = Vector(p0)
        p1 = Vector(p1)
        d = p1 - p0
        if d.length < 1e-6:
            return
        d.normalize()
        up = Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((1, 0, 0))
        u = d.cross(up).normalized() * (w / 2.0)
        v = d.cross(u).normalized() * (w / 2.0)
        pts = [p0 - u - v, p0 + u - v, p0 + u + v, p0 - u + v,
               p1 - u - v, p1 + u - v, p1 + u + v, p1 - u + v]
        b0 = self._push(pts)
        sides = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        if cap:
            sides += [(3, 2, 1, 0), (4, 5, 6, 7)]
        for a, b, c, e in sides:
            self.f.append((b0 + a, b0 + b, b0 + c, b0 + e))
            self.mi.append(mi)

    def cyl(self, p0, p1, r, segs=8, mi=0, caps=True):
        p0 = Vector(p0)
        p1 = Vector(p1)
        d = p1 - p0
        if d.length < 1e-6:
            return
        d.normalize()
        up = Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((1, 0, 0))
        u = d.cross(up).normalized()
        v = d.cross(u).normalized()
        ring = []
        for i in range(segs):
            a = 2 * math.pi * i / segs
            off = (u * math.cos(a) + v * math.sin(a)) * r
            ring.append((p0 + off, p1 + off))
        b0 = len(self.v)
        for a, b in ring:
            self.v.append((a.x, a.y, a.z))
            self.v.append((b.x, b.y, b.z))
        for i in range(segs):
            j = (i + 1) % segs
            a0, a1 = b0 + 2 * i, b0 + 2 * i + 1
            c0, c1 = b0 + 2 * j, b0 + 2 * j + 1
            self.f.append((a0, c0, c1, a1))
            self.mi.append(mi)
        if caps:
            self.f.append(tuple(b0 + 2 * i for i in reversed(range(segs))))
            self.mi.append(mi)
            self.f.append(tuple(b0 + 2 * i + 1 for i in range(segs)))
            self.mi.append(mi)

    def ring_band(self, center, r0, r1, z0, z1, segs=192, mi=0, a0=0.0, a1=2 * math.pi,
                  inward=False):
        """Closed rectangular-section annulus (like a ring wall / ledge).

        inward=True: the visible face is at radius r0 (inner wall); else at r1.
        """
        cx, cy = center
        full = abs((a1 - a0) - 2 * math.pi) < 1e-6
        n = segs
        count = n if full else n + 1
        b0 = len(self.v)
        for i in range(count):
            a = a0 + (a1 - a0) * i / n
            ca, sa = math.cos(a), math.sin(a)
            for r, z in ((r0, z0), (r1, z0), (r1, z1), (r0, z1)):
                self.v.append((cx + r * ca, cy + r * sa, z))
        for i in range(n):
            j = (i + 1) % count if full else i + 1
            A = b0 + 4 * i
            B = b0 + 4 * j
            for k in range(4):
                k2 = (k + 1) % 4
                self.f.append((A + k, B + k, B + k2, A + k2))
                self.mi.append(mi)

    def annulus_flat(self, center, r0, r1, z, segs=192, mi=0, up=True):
        cx, cy = center
        b0 = len(self.v)
        for i in range(segs):
            a = 2 * math.pi * i / segs
            ca, sa = math.cos(a), math.sin(a)
            self.v.append((cx + r0 * ca, cy + r0 * sa, z))
            self.v.append((cx + r1 * ca, cy + r1 * sa, z))
        for i in range(segs):
            j = (i + 1) % segs
            a0, a1 = b0 + 2 * i, b0 + 2 * i + 1
            c0, c1 = b0 + 2 * j, b0 + 2 * j + 1
            if up:
                self.f.append((a0, c0, c1, a1))
            else:
                self.f.append((a0, a1, c1, c0))
            self.mi.append(mi)

    # -- finalize -----------------------------------------------------------
    def build(self, name, mats, smooth=False, collection=None):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        me.update()
        for m in mats:
            me.materials.append(m)
        if len(mats) > 1:
            me.polygons.foreach_set('material_index', self.mi)
        if smooth:
            for p in me.polygons:
                p.use_smooth = True
        ob = bpy.data.objects.new(name, me)
        (collection or bpy.context.scene.collection).objects.link(ob)
        return ob


# ---------------------------------------------------------------- materials
def make_mat(name, hexcol, rough=0.6, metal=0.0, spec=0.5, emission=None, em_strength=0.0,
             alpha=1.0, blend=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = srgb_hex(hexcol)
    bsdf.inputs['Roughness'].default_value = rough
    bsdf.inputs['Metallic'].default_value = metal
    if 'Specular' in bsdf.inputs:
        bsdf.inputs['Specular'].default_value = spec
    if emission is not None:
        bsdf.inputs['Emission'].default_value = srgb_hex(emission)
        bsdf.inputs['Emission Strength'].default_value = em_strength
    if alpha < 1.0:
        bsdf.inputs['Alpha'].default_value = alpha
        m.blend_method = 'BLEND'
        m.shadow_method = 'NONE'
    return m


def make_emit_mat(name, hexcol, strength):
    """Pure emission material (for lights, snowflakes)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != 'OUTPUT_MATERIAL':
            nt.nodes.remove(n)
    out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')
    em = nt.nodes.new('ShaderNodeEmission')
    em.inputs['Color'].default_value = srgb_hex(hexcol)
    em.inputs['Strength'].default_value = strength
    nt.links.new(em.outputs['Emission'], out.inputs['Surface'])
    return m


def make_mist_mat(name, hexcol='#c3cdd1', strength=1.0, alpha_max=0.55, noise_scale=2.6):
    """Radial-falloff translucent fog sheet (emission + transparent mix, EEVEE BLEND)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.blend_method = 'BLEND'
    m.shadow_method = 'NONE'
    m.show_transparent_back = False
    nt = m.node_tree
    for n in list(nt.nodes):
        if n.type != 'OUTPUT_MATERIAL':
            nt.nodes.remove(n)
    out = next(n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL')

    tc = nt.nodes.new('ShaderNodeTexCoord')
    sep = nt.nodes.new('ShaderNodeSeparateXYZ')
    nt.links.new(tc.outputs['Generated'], sep.inputs['Vector'])

    # radial falloff: r = length((x-0.5)*2, (y-0.5)*2)
    comb = nt.nodes.new('ShaderNodeCombineXYZ')
    for axis in ('X', 'Y'):
        sub = nt.nodes.new('ShaderNodeMath')
        sub.operation = 'SUBTRACT'
        sub.inputs[1].default_value = 0.5
        nt.links.new(sep.outputs[axis], sub.inputs[0])
        mul = nt.nodes.new('ShaderNodeMath')
        mul.operation = 'MULTIPLY'
        mul.inputs[1].default_value = 2.0
        nt.links.new(sub.outputs[0], mul.inputs[0])
        nt.links.new(mul.outputs[0], comb.inputs[axis])
    ln = nt.nodes.new('ShaderNodeVectorMath')
    ln.operation = 'LENGTH'
    nt.links.new(comb.outputs['Vector'], ln.inputs[0])
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.22
    ramp.color_ramp.elements[0].color = (1, 1, 1, 1)
    ramp.color_ramp.elements[1].position = 0.88
    ramp.color_ramp.elements[1].color = (0, 0, 0, 1)
    nt.links.new(ln.outputs['Value'], ramp.inputs['Fac'])

    # noise modulation
    nz = nt.nodes.new('ShaderNodeTexNoise')
    nz.inputs['Scale'].default_value = noise_scale
    nz.inputs['Detail'].default_value = 2.0
    nt.links.new(tc.outputs['Generated'], nz.inputs['Vector'])
    nramp = nt.nodes.new('ShaderNodeValToRGB')
    nramp.color_ramp.elements[0].position = 0.30
    nramp.color_ramp.elements[0].color = (0, 0, 0, 1)
    nramp.color_ramp.elements[1].position = 0.66
    nramp.color_ramp.elements[1].color = (1, 1, 1, 1)
    nt.links.new(nz.outputs['Fac'], nramp.inputs['Fac'])

    m1 = nt.nodes.new('ShaderNodeMath')
    m1.operation = 'MULTIPLY'
    nt.links.new(ramp.outputs['Color'], m1.inputs[0])
    nt.links.new(nramp.outputs['Color'], m1.inputs[1])
    m2 = nt.nodes.new('ShaderNodeMath')
    m2.operation = 'MULTIPLY'
    m2.inputs[1].default_value = alpha_max
    nt.links.new(m1.outputs[0], m2.inputs[0])

    em = nt.nodes.new('ShaderNodeEmission')
    em.inputs['Color'].default_value = srgb_hex(hexcol)
    em.inputs['Strength'].default_value = strength
    tr = nt.nodes.new('ShaderNodeBsdfTransparent')
    mix = nt.nodes.new('ShaderNodeMixShader')
    nt.links.new(m2.outputs[0], mix.inputs['Fac'])
    nt.links.new(tr.outputs[0], mix.inputs[1])
    nt.links.new(em.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs['Surface'])
    return m


def make_snow_mat(name='MAT_TerrainSnow'):
    """Snow terrain: two-tone procedural noise + slight bump, no images."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get('Principled BSDF')
    tc = nt.nodes.new('ShaderNodeTexCoord')
    nz = nt.nodes.new('ShaderNodeTexNoise')
    nz.inputs['Scale'].default_value = 0.022
    nz.inputs['Detail'].default_value = 4.0
    nz.inputs['Roughness'].default_value = 0.6
    nt.links.new(tc.outputs['Object'], nz.inputs['Vector'])
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.36
    ramp.color_ramp.elements[0].color = srgb_hex('#93a1a7')
    ramp.color_ramp.elements[1].position = 0.66
    ramp.color_ramp.elements[1].color = srgb_hex('#cfd6d8')
    nt.links.new(nz.outputs['Fac'], ramp.inputs['Fac'])
    nt.links.new(ramp.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = 0.82
    bsdf.inputs['Specular'].default_value = 0.25
    return m


def link_obj(ob, collection):
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    collection.objects.link(ob)


def new_collection(name):
    c = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(c)
    return c
