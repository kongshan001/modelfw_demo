extends SceneTree

# Headless import check for the exported GLBs.
# Run: godot --headless --path foliage-forge/godot-preview -s tools/check_import.gd

const PATHS := [
	"res://assets/tree-chunju-lod0-merged.glb",
	"res://assets/bamboo-qingyu-lod0-parts.glb",
	"res://assets/bush-xiuqiu-lod0-merged.glb",
	"res://assets/rock-taiyan-lod0-merged.glb",
]

func _initialize() -> void:
	for path in PATHS:
		var packed: PackedScene = load(path)
		if packed == null:
			print("IMPORT_FAIL %s" % path)
			continue
		var inst: Node3D = packed.instantiate()
		root.add_child(inst)
		await process_frame
		var meshes: Array = inst.find_children("*", "MeshInstance3D", true, false)
		var triangles := 0
		var vertices := 0
		var surfaces := 0
		var materials := {}
		var bounds := AABB()
		var have_bounds := false
		var has_uv := false
		for node in meshes:
			var mi := node as MeshInstance3D
			var mesh: Mesh = mi.mesh
			if mesh == null:
				continue
			surfaces += mesh.get_surface_count()
			for s in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				vertices += verts.size()
				var idx = arrays[Mesh.ARRAY_INDEX]
				if idx == null:
					triangles += verts.size() / 3
				else:
					triangles += idx.size() / 3
				var uv = arrays[Mesh.ARRAY_TEX_UV]
				if uv != null:
					has_uv = has_uv or uv.size() > 0
				var mat := mi.get_active_material(s)
				if mat != null:
					materials[mat.resource_name] = true
			var box := mi.global_transform * mi.get_aabb()
			if have_bounds:
				bounds = bounds.merge(box)
			else:
				bounds = box
				have_bounds = true
		var names: Array = materials.keys()
		names.sort()
		print("IMPORT_OK %s | meshes=%d surfaces=%d tris=%d verts=%d size=%s uv=%s materials=%s" % [
			path.get_file(), meshes.size(), surfaces, triangles, vertices,
			str(bounds.size), str(has_uv), str(names)
		])
		inst.queue_free()
		await process_frame
	quit()
