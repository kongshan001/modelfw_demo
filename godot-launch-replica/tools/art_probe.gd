extends SceneTree
## 只读美术探针：打印角色 AABB / 骨骼与配件世界坐标，辅助草帽/围裙/身份道具定位。
## 用法：godot --headless --path . -s tools/art_probe.gd

var scene


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	scene.start_run(20261201)
	await process_frame
	scene.debug_spawn_ordering_guest("soup", 0)
	scene.debug_spawn_ordering_guest("fish", 1)
	scene.debug_spawn_ordering_guest("platter", 2)
	await process_frame
	var p = scene.player
	var model: Node3D = p.model
	await process_frame
	print("PLAYER position=", p.global_position, " model_scale=", model.scale)
	print("PLAYER_AABB ", _aabb(model))
	var skel := model.find_children("*", "Skeleton3D", true, false)
	if not skel.is_empty():
		var sk: Skeleton3D = skel[0]
		print("SKEL ", sk.name, " global=", sk.global_transform.origin)
		for bone in ["head", "spine", "chest", "hips", "hand.l", "hand.r"]:
			var idx := sk.find_bone(bone)
			if idx >= 0:
				print("BONE ", bone, " global=", sk.global_transform * sk.get_bone_global_pose(idx).origin)
	print("WORLD_CHILDREN ", scene.world.get_children().map(func(n): return n.name))
	print("VISIBLE MESHES:")
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh != null and mi.is_visible_in_tree():
			print("  MESH ", mi.name, " parent=", mi.get_parent().name if mi.get_parent() != null else "?", " aabb=", mi.global_transform * mi.mesh.get_aabb())
	print("PLAYER children:")
	for c in model.get_children():
		print("  - ", c.name, " ", c.get_class(), " ", _summ(c))
	var atts := model.find_children("*", "BoneAttachment3D", true, false)
	for a in atts:
		var ba: BoneAttachment3D = a
		if ba.bone_name in ["handslot.l", "handslot.r"]:
			continue
		print("ATTACH bone=", ba.bone_name, " global=", ba.global_transform.origin, " scale=", ba.global_transform.basis.get_scale())
		for child in ba.get_children():
			if child is Node3D:
				print("    child ", child.name, " global=", (child as Node3D).global_transform.origin, " scale=", (child as Node3D).global_transform.basis.get_scale())
			for mi2 in child.find_children("*", "MeshInstance3D", true, false):
				var mm := mi2 as MeshInstance3D
				if mm.mesh != null:
					var box := mm.global_transform * mm.mesh.get_aabb()
					print("      mesh ", mm.name, " aabb=", box, " mat=", mm.material_override)
	for g in scene.guests:
		var gm: Node3D = g.model
		print("GUEST ", g.guest_name, " model_scale=", gm.scale, " aabb=", _aabb(gm))
		var batts := gm.find_children("*", "BoneAttachment3D", true, false)
		for a in batts:
			var ba: BoneAttachment3D = a
			print("  ATTACH bone=", ba.bone_name, " global=", ba.global_transform.origin)
	quit(0)


func _summ(n: Node) -> String:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		return "mesh=%s aabb=%s" % [mi.mesh, _aabb(mi)]
	return ""


func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var box := mi.global_transform * mi.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out
