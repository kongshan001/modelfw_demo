extends SceneTree

# Headless GLB round-trip assertions: size, orientation, UV/COLOR attributes,
# bones, animation length and material names.

var checks := 0
var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	print("== FX Lab GLB import verification ==")
	await _check_koi("res://assets/koi/koi_kohaku.glb", "KoiKohakuSkin")
	await _check_koi("res://assets/koi/koi_showa.glb", "KoiShowaSkin")
	await _check_koi("res://assets/koi/koi_ogon.glb", "KoiOgonSkin")
	await _check_ribbon()
	await _check_arc()
	await _check_ring()
	print("FX_LAB_VERIFY_OK checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("PASS ", msg)
	else:
		failures += 1
		print("FAIL ", msg)


func _instantiate(path: String) -> Node:
	var packed := load(path) as PackedScene
	_check(packed != null, "load " + path)
	if packed == null:
		return null
	var inst := packed.instantiate()
	root.add_child(inst)
	return inst


func _first_mesh(inst: Node) -> MeshInstance3D:
	if inst == null:
		return null
	var list := inst.find_children("*", "MeshInstance3D", true, false)
	if list.is_empty():
		return null
	return list[0] as MeshInstance3D


func _arrays(mi: MeshInstance3D) -> Array:
	if mi == null or mi.mesh == null:
		return []
	return mi.mesh.surface_get_arrays(0)


func _has_attr(arrays: Array, idx: int) -> bool:
	if arrays.size() <= idx:
		return false
	if arrays[idx] == null:
		return false
	if arrays[idx] is PackedVector2Array:
		return (arrays[idx] as PackedVector2Array).size() > 0
	if arrays[idx] is PackedColorArray:
		return (arrays[idx] as PackedColorArray).size() > 0
	return true


func _tri_count(arrays: Array) -> int:
	if arrays.size() <= Mesh.ARRAY_INDEX:
		return 0
	var idx = arrays[Mesh.ARRAY_INDEX]
	if idx == null:
		return 0
	return int((idx as PackedInt32Array).size() / 3)


func _check_koi(path: String, material_name: String) -> void:
	var inst := _instantiate(path)
	if inst == null:
		return
	await process_frame
	var mi := _first_mesh(inst)
	var arrays := _arrays(mi)
	_check(mi != null, "koi mesh node " + path)
	_check(_has_attr(arrays, Mesh.ARRAY_TEX_UV), "koi has TEXCOORD_0")
	_check(_has_attr(arrays, Mesh.ARRAY_COLOR), "koi has COLOR_0")
	_check(_tri_count(arrays) == 746, "koi triangle count 746 (got %d)" % _tri_count(arrays))
	var bones := 0
	var skeletons := inst.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		bones = (skeletons[0] as Skeleton3D).get_bone_count()
	_check(bones == 3, "koi skeleton 3 bones (got %d)" % bones)
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var anim_len := -1.0
	if ap != null:
		var names := ap.get_animation_list()
		_check(names.size() >= 1, "koi has an animation")
		if names.size() > 0:
			var anim := ap.get_animation(names[0])
			anim_len = anim.length
			_check(absf(anim_len - 1.6667) < 0.02, "koi animation 1.667s (got %.4f)" % anim_len)
	else:
		_check(false, "koi AnimationPlayer present")
	if mi != null and mi.mesh != null:
		var aabb := mi.mesh.get_aabb()
		_check(absf(aabb.size.z - 0.947) < 0.05, "koi length along -Z/+Z ~0.95 (got %.3f)" % aabb.size.z)
		_check(absf(aabb.size.y - 0.315) < 0.05, "koi height ~0.31 (got %.3f)" % aabb.size.y)
		var mat := mi.mesh.surface_get_material(0)
		var mname := mat.resource_name if mat != null else ""
		_check(mname == material_name, "koi material %s (got %s)" % [material_name, mname])
		# head (-Z) is much wider than the tail fin (+Z)
		var verts = arrays[Mesh.ARRAY_VERTEX]
		if verts != null:
			var head_w := 0.0
			var tail_w := 0.0
			for v in verts:
				var p: Vector3 = v
				if p.z < -0.18:
					head_w = maxf(head_w, absf(p.x))
				if p.z > 0.35:
					tail_w = maxf(tail_w, absf(p.x))
			_check(head_w > tail_w * 2.0,
				"koi head faces -Z (head |x| %.3f > tail |x| %.3f)" % [head_w, tail_w])
	inst.queue_free()


func _check_ribbon() -> void:
	var inst := _instantiate("res://assets/fx/ribbon.glb")
	if inst == null:
		return
	await process_frame
	var mi := _first_mesh(inst)
	var arrays := _arrays(mi)
	_check(mi != null, "ribbon mesh node")
	_check(_has_attr(arrays, Mesh.ARRAY_TEX_UV), "ribbon has TEXCOORD_0")
	_check(_has_attr(arrays, Mesh.ARRAY_COLOR), "ribbon has COLOR_0")
	_check(_tri_count(arrays) == 38, "ribbon triangle count 38 (got %d)" % _tri_count(arrays))
	var bones := 0
	var skeletons := inst.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		bones = (skeletons[0] as Skeleton3D).get_bone_count()
	_check(bones == 6, "ribbon skeleton 6 bones (got %d)" % bones)
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		var names := ap.get_animation_list()
		_check(names.size() >= 1, "ribbon has an animation")
		if names.size() > 0:
			var anim := ap.get_animation(names[0])
			_check(absf(anim.length - 2.5) < 0.03, "ribbon animation 2.5s (got %.4f)" % anim.length)
	else:
		_check(false, "ribbon AnimationPlayer present")
	if mi != null and mi.mesh != null:
		var aabb := mi.mesh.get_aabb()
		_check(absf(aabb.size.y - 1.58) < 0.05, "ribbon hangs 1.58m (got %.3f)" % aabb.size.y)
		_check(absf(aabb.position.y + 1.58) < 0.08, "ribbon origin at the top (min.y %.3f)" % aabb.position.y)
	inst.queue_free()


func _check_arc() -> void:
	var inst := _instantiate("res://assets/fx/slash_arc.glb")
	if inst == null:
		return
	await process_frame
	var mi := _first_mesh(inst)
	var arrays := _arrays(mi)
	_check(mi != null, "slash arc mesh node")
	_check(_has_attr(arrays, Mesh.ARRAY_TEX_UV), "arc has TEXCOORD_0")
	_check(_has_attr(arrays, Mesh.ARRAY_COLOR), "arc has COLOR_0")
	_check(_tri_count(arrays) == 256, "arc triangle count 256 (got %d)" % _tri_count(arrays))
	if mi != null and mi.mesh != null:
		var aabb := mi.mesh.get_aabb()
		_check(absf(aabb.size.x - 2.107) < 0.08, "arc width ~2.1 (got %.3f)" % aabb.size.x)
		_check(aabb.size.z < 0.13, "arc is a thin crescent in Z (got %.3f)" % aabb.size.z)
	inst.queue_free()


func _check_ring() -> void:
	var inst := _instantiate("res://assets/fx/magic_ring.glb")
	if inst == null:
		return
	await process_frame
	var mi := _first_mesh(inst)
	var arrays := _arrays(mi)
	_check(mi != null, "magic ring mesh node")
	_check(_has_attr(arrays, Mesh.ARRAY_TEX_UV), "ring has TEXCOORD_0")
	_check(_has_attr(arrays, Mesh.ARRAY_COLOR), "ring has COLOR_0")
	_check(_tri_count(arrays) == 736, "ring triangle count 736 (got %d)" % _tri_count(arrays))
	if mi != null and mi.mesh != null:
		var aabb := mi.mesh.get_aabb()
		_check(absf(aabb.size.x - 3.0) < 0.06, "ring diameter 3.0 (got %.3f)" % aabb.size.x)
		_check(absf(aabb.size.z - 3.0) < 0.06, "ring depth 3.0 (got %.3f)" % aabb.size.z)
		_check(aabb.size.y < 0.02, "ring is flat in Y (got %.3f)" % aabb.size.y)
	inst.queue_free()
