extends SceneTree
## Headless import verification for the Blender -> Godot GLB round-trip.
## Cross-checks the Godot 4.6 import against blender/export_report.json (parsed by
## the Blender script from the GLB binaries) and runs a real physics query.
##
## Run: godot --headless --path blender-godot-pipeline-test -s tools/verify_import.gd
## Exit 0 = PIPELINE_VERIFY_OK, exit 1 = failures.

const FILES := {
	"correct": "res://assets/props/lantern/lantern_correct.glb",
	"lod1": "res://assets/props/lantern/lantern_lod1.glb",
	"wrong": "res://assets/props/lantern/lantern_wrong.glb",
	"zup": "res://assets/props/lantern/lantern_zup.glb",
}
const REPORT_JSON := "res://blender/export_report.json"

var checks: int = 0
var failures: int = 0
var report: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	_line("Blender 3.4.1 -> GLB -> Godot 4.6 import verification")
	_line("Godot %s" % Engine.get_version_info()["string"])

	var blender_report := _read_export_report()
	var glb_facts: Array = blender_report.get("exports", [])

	# --- geometry / transform / material checks ---------------------------
	var correct := await _inspect_asset("correct", FILES.correct, glb_facts)
	var lod1 := await _inspect_asset("lod1", FILES.lod1, glb_facts)
	var wrong := await _inspect_asset("wrong", FILES.wrong, glb_facts)
	var zup := await _inspect_asset("zup", FILES.zup, glb_facts)

	# --- physics: trimesh from imported mesh ------------------------------
	await _physics_checks()

	# --- summary ----------------------------------------------------------
	_line("")
	_line("SUMMARY checks=%d failures=%d" % [checks, failures])
	var verdict := "PIPELINE_VERIFY_OK" if failures == 0 else "PIPELINE_VERIFY_FAIL"
	_line(verdict)
	var f := FileAccess.open("res://docs/verify_report.txt", FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(report) + "\n")
		f.close()
	print(verdict, " checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _line(text: String) -> void:
	report.append(text)
	print(text)


func _check(cond: bool, label: String, detail: String) -> void:
	checks += 1
	if not cond:
		failures += 1
	_line(("  PASS " if cond else "  FAIL ") + label + " | " + detail)


func _read_export_report() -> Dictionary:
	var f := FileAccess.open(REPORT_JSON, FileAccess.READ)
	if f == null:
		_line("WARN: blender/export_report.json not readable")
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		_line("WARN: export_report.json parse failed")
		return {}
	return parsed as Dictionary


func _fact(glb_facts: Array, file_name: String) -> Dictionary:
	for entry: Dictionary in glb_facts:
		if entry.get("file", "") == file_name:
			return entry
	return {}


func _inspect_asset(key: String, path: String, glb_facts: Array) -> Dictionary:
	_line("")
	_line("[%s] %s" % [key, path])
	var packed: PackedScene = load(path)
	_check(packed != null, key + "_loads", "PackedScene loaded" if packed != null else "load() failed")
	if packed == null:
		return {}
	var inst: Node3D = packed.instantiate()
	root.add_child(inst)
	await process_frame
	var meshes := inst.find_children("*", "MeshInstance3D", true, false)
	_check(not meshes.is_empty(), key + "_has_mesh", "%d MeshInstance3D" % meshes.size())
	if meshes.is_empty():
		return {}
	var mi := meshes[0] as MeshInstance3D
	var mesh: Mesh = mi.mesh
	var tris := mesh.get_faces().size() / 3
	var aabb := _world_aabb(inst)
	var xf := mi.global_transform
	var scale := xf.basis.get_scale()
	var mat := mesh.surface_get_material(0)
	var tex := Vector2i.ZERO
	var has_tex := false
	if mat is BaseMaterial3D:
		var base := mat as BaseMaterial3D
		if base.albedo_texture != null:
			has_tex = true
			tex = base.albedo_texture.get_size()

	var fact := _fact(glb_facts, path.get_file())
	var expected_tris := int(fact.get("triangles", -1))
	var expected_min: Array = fact.get("position_min", [])
	var expected_max: Array = fact.get("position_max", [])

	_line("  AABB size=%s min=%s max=%s" % [str(aabb.size), str(aabb.position),
			str(aabb.position + aabb.size)])
	_line("  mesh.transform scale=%s tris=%d material=%s tex=%s" % [
			str(scale), tris, mat.resource_name if mat else "<none>", str(tex)])

	if key == "correct":
		_check(tris == expected_tris and tris == 342, "correct_tris_match_blender",
				"godot=%d json=%d" % [tris, expected_tris])
		_check(absf(aabb.size.y - 1.052) < 0.02 and absf(aabb.size.x - 0.36) < 0.02
				and absf(aabb.size.z - 0.36) < 0.02, "correct_metric_1u1m",
				"%.3f x %.3f x %.3f m (expected 1.052 m tall, 0.36 m footprint)" % [
					aabb.size.x, aabb.size.y, aabb.size.z])
		_check(absf(aabb.position.y) < 0.005, "correct_pivot_at_base",
				"min.y=%.4f" % aabb.position.y)
		_check(scale.is_equal_approx(Vector3.ONE) and xf.basis.get_rotation_quaternion()
				.is_equal_approx(Quaternion.IDENTITY), "correct_identity_transform",
				"scale=%s rot=%s" % [str(scale), str(xf.basis.get_rotation_quaternion())])
		_check(has_tex and tex == Vector2i(64, 64), "correct_embedded_texture",
				"64x64 palette embedded in GLB -> albedo_texture")
		if expected_min.size() == 3 and expected_max.size() == 3:
			var json_h: float = float(expected_max[1]) - float(expected_min[1])
			_check(absf(aabb.size.y - json_h) < 0.01, "godot_aabb_matches_glb_json",
					"godot=%.4f json=%.4f" % [aabb.size.y, json_h])

	if key == "lod1":
		_check(tris == 118 and tris < 342, "lod1_decimated", "118 tris (LOD0 342, -65%)")
		_check(absf(aabb.size.y - 1.052) < 0.03, "lod1_bounds_kept",
				"height=%.3f m" % aabb.size.y)

	if key == "wrong":
		_check(scale.distance_to(Vector3.ONE) > 0.5, "wrong_baked_scale",
				"imported mesh scale=%s (Blender object scale 1.6 not applied)" % str(scale))
		var mesh_aabb := mesh.get_aabb()
		var naive_center := Vector3(0.0, mesh_aabb.get_center().y, 0.0)
		var delta_center := aabb.get_center() - naive_center
		var delta_size := aabb.size - mesh_aabb.size
		_line("  naive box centre=%s visual AABB centre=%s" % [str(naive_center),
				str(aabb.get_center())])
		_check(delta_center.length() > 0.2, "wrong_center_mismatch",
				"delta=%.3f m" % delta_center.length())
		_check(delta_size.length() > 0.2, "wrong_size_mismatch",
				"delta=%s" % str(delta_size))

	if key == "zup":
		_check(aabb.size.z > aabb.size.y * 2.0, "zup_height_along_z",
				"size=%s — export_yup=False leaves height on Z (Y-up is required)" % str(aabb.size))

	inst.queue_free()
	await process_frame
	return {
		"tris": tris, "aabb": aabb, "scale": scale, "mat": mat, "tex": tex,
	}


func _world_aabb(node: Node) -> AABB:
	var result := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var local := mi.mesh.get_aabb()
		for corner in 8:
			var p: Vector3 = mi.global_transform * local.get_endpoint(corner)
			if first:
				result = AABB(p, Vector3.ZERO)
				first = false
			else:
				result = result.expand(p)
	return result


func _physics_checks() -> void:
	_line("")
	_line("[collision] trimesh from imported mesh vs naive box")
	var probe := Node3D.new()
	root.add_child(probe)

	# correct asset: exact trimesh at the imported transform
	var packed: PackedScene = load(FILES.correct)
	var inst: Node3D = packed.instantiate()
	root.add_child(inst)
	await process_frame
	var mi := inst.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var body := StaticBody3D.new()
	body.name = "CorrectTrimesh"
	body.transform = mi.global_transform
	var shape := CollisionShape3D.new()
	shape.shape = mi.mesh.create_trimesh_shape()
	body.add_child(shape)
	inst.add_child(body)
	await physics_frame
	await physics_frame
	var aabb := _world_aabb(inst)
	var space := probe.get_world_3d().direct_space_state
	var hit := _ray(space, Vector2(aabb.get_center().x, aabb.get_center().z))
	var hit_y := -1.0
	if not hit.is_empty():
		hit_y = (hit["position"] as Vector3).y
	_check(not hit.is_empty() and hit_y > 0.5, "trimesh_ray_hit", "hit y=%.3f" % hit_y)
	inst.queue_free()
	await process_frame

	# wrong asset: naive box from mesh-space AABB at the origin
	packed = load(FILES.wrong)
	inst = packed.instantiate()
	root.add_child(inst)
	await process_frame
	mi = inst.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mesh_aabb := mi.mesh.get_aabb()
	var naive_center := Vector3(0.0, mesh_aabb.get_center().y, 0.0)
	var naive_body := StaticBody3D.new()
	naive_body.name = "NaiveBox"
	naive_body.position = naive_center
	var box_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = mesh_aabb.size
	box_shape.shape = box
	naive_body.add_child(box_shape)
	inst.add_child(naive_body)
	await physics_frame
	await physics_frame
	aabb = _world_aabb(inst)
	var visual_center := aabb.get_center()
	var miss := _ray(space, Vector2(visual_center.x, visual_center.z))
	var box_hit := _ray(space, Vector2(naive_center.x, naive_center.z))
	_line("  naive box centre=%s visual centre=%s" % [str(naive_center), str(visual_center)])
	_check(miss.is_empty(), "naive_box_misses_visual",
			"ray at visual centre -> %s" % ("MISS (mismatch)" if miss.is_empty() else "hit"))
	_check(not box_hit.is_empty(), "naive_box_itself_hit",
			"ray at naive-box centre hits the box, not the art")
	inst.queue_free()
	await process_frame


func _ray(space: PhysicsDirectSpaceState3D, xz: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
			Vector3(xz.x, 3.0, xz.y), Vector3(xz.x, -1.0, xz.y))
	query.collide_with_areas = false
	return space.intersect_ray(query)
