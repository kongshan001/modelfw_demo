import bpy
import sys
import os

argv = sys.argv
paths = argv[argv.index('--') + 1:] if '--' in argv else []

for path in paths:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
    tris = 0
    verts = 0
    materials = set()
    uv_layers = set()
    color_attrs = set()
    for obj in meshes:
        me = obj.data
        verts += len(me.vertices)
        for poly in me.polygons:
            tris += max(0, len(poly.vertices) - 2)
        for mat in me.materials:
            if mat:
                materials.add(mat.name)
        uv_layers.update(layer.name for layer in me.uv_layers)
        color_attrs.update(attr.name for attr in me.color_attributes)
    xs = []
    ys = []
    zs = []
    for obj in meshes:
        for corner in obj.bound_box:
            v = obj.matrix_world @ __import__('mathutils').Vector(corner)
            xs.append(v.x); ys.append(v.y); zs.append(v.z)
    dims = (max(xs)-min(xs), max(ys)-min(ys), max(zs)-min(zs)) if xs else (0,0,0)
    print('FILE', os.path.basename(path))
    print('  objects', len(meshes), [o.name for o in meshes][:8])
    print('  triangles', tris, 'vertices', verts)
    print('  dimensions_xyz', tuple(round(v, 4) for v in dims))
    print('  min_y', round(min(ys), 4) if ys else None, 'max_y', round(max(ys), 4) if ys else None)
    print('  materials', sorted(materials))
    print('  uv_layers', sorted(uv_layers), 'color_attributes', sorted(color_attrs))
    print('  object_scales', [(o.name, tuple(round(v,3) for v in o.scale)) for o in meshes][:4])
