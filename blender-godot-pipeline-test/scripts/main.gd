extends Node3D
## Blender 3.4.1 -> GLB -> Godot 4.6 round-trip scene (T-20261210-001).
## Original asset only. Builds environment/lights/ground/scale refs in code,
## loads the clean and the deliberately broken GLB, measures AABBs, builds
## trimesh vs naive-box collision, and prints machine-checkable results.

const GLB_CORRECT := "res://assets/props/lantern/lantern_correct.glb"
const GLB_WRONG := "res://assets/props/lantern/lantern_wrong.glb"
const CORRECT_POS := Vector3(-0.95, 0.0, 0.15)
const WRONG_POS := Vector3(0.95, 0.0, 0.0)

var camera: Camera3D
var hud: Label

var checks: int = 0
var failures: int = 0
var hud_lines: PackedStringArray = PackedStringArray()

var correct_root: Node3D
var wrong_root: Node3D
var correct_aabb := AABB()
var wrong_aabb := AABB()
var wrong_mesh_aabb := AABB()
var correct_hit := {}
var wrong_hit := {}
var naive_box_center := Vector3.ZERO
var debug_nodes: Array[Node3D] = []


func _ready() -> void:
	_setup_environment()
	_setup_lights()
	_setup_ground()
	_setup_scale_refs()
	_setup_camera()
	_setup_hud()

	correct_root = _spawn(GLB_CORRECT, CORRECT_POS, deg_to_rad(18.0))
	wrong_root = _spawn(GLB_WRONG, WRONG_POS, 0.0)
	_configure_imported_materials(correct_root)
	_configure_imported_materials(wrong_root)

	_measure()
	_build_collision_bodies_and_debug_boxes()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_physics_queries()
	_check_all()
	_refresh_hud()

	print("LANTERN_SCENE_READY checks=%d failures=%d" % [checks, failures])
	for line in hud_lines:
		print("  ", line)


# ------------------------------------------------------------------ world


func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.26, 0.38, 0.52)
	sky_mat.sky_horizon_color = Color(0.90, 0.85, 0.72)
	sky_mat.ground_bottom_color = Color(0.24, 0.22, 0.18)
	sky_mat.ground_horizon_color = Color(0.62, 0.58, 0.50)
	sky_mat.sun_angle_max = 18.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.3
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)


func _setup_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 20.0
	add_child(sun)

	var fill := OmniLight3D.new()
	fill.name = "Fill"
	fill.position = Vector3(0.4, 1.7, 1.6)
	fill.light_color = Color(0.62, 0.75, 1.0)
	fill.light_energy = 0.7
	fill.omni_range = 5.0
	add_child(fill)


func _setup_ground() -> void:
	var img := Image.create(2, 2, false, Image.FORMAT_RGB8)
	img.set_pixel(0, 0, Color(0.46, 0.50, 0.42))
	img.set_pixel(1, 0, Color(0.54, 0.57, 0.48))
	img.set_pixel(0, 1, Color(0.54, 0.57, 0.48))
	img.set_pixel(1, 1, Color(0.46, 0.50, 0.42))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(5.0, 5.0, 1.0)
	mat.roughness = 0.95
	var plane := PlaneMesh.new()
	plane.size = Vector2(10.0, 10.0)
	var ground := MeshInstance3D.new()
	ground.name = "Ground_1m_checker"
	ground.mesh = plane
	ground.material_override = mat
	add_child(ground)


func _setup_scale_refs() -> void:
	_add_box_ref(Vector3(-2.45, 0.5, -0.7), Vector3.ONE, Color(0.55, 0.58, 0.62), "1 m cube")
	_add_box_ref(Vector3(-2.45, 0.25, 0.35), Vector3(0.5, 0.5, 0.5), Color(0.62, 0.55, 0.5), "0.5 m cube")
	var capsule_mesh := CapsuleMesh.new()
	capsule_mesh.radius = 0.3
	capsule_mesh.height = 1.8
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.35, 0.55, 0.85, 0.35)
	cap_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cap_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var capsule := MeshInstance3D.new()
	capsule.name = "Scale_1m8_capsule"
	capsule.mesh = capsule_mesh
	capsule.material_override = cap_mat
	capsule.position = Vector3(-2.7, 0.9, -2.1)
	add_child(capsule)
	_add_label("1.8 m", Vector3(-2.7, 2.0, -2.1), Color(0.75, 0.85, 1.0), 40)


func _add_box_ref(pos: Vector3, size: Vector3, color: Color, text: String) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	_add_label(text, pos + Vector3(0.0, size.y * 0.5 + 0.18, 0.0), color, 40)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 50.0
	camera.near = 0.05
	camera.far = 60.0
	add_child(camera)
	set_camera(Vector3(2.45, 1.75, 3.0), Vector3(0.0, 0.55, 0.0))
	camera.current = true


func set_camera(pos: Vector3, target: Vector3) -> void:
	camera.position = pos
	camera.look_at(target, Vector3.UP)


func set_hud_visible(visible_now: bool) -> void:
	var layer := get_node_or_null("HUD")
	if layer != null:
		layer.visible = visible_now


func set_debug_visible(visible_now: bool) -> void:
	for node in debug_nodes:
		node.visible = visible_now


func _setup_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	var panel := PanelContainer.new()
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 14
	panel.offset_right = 914
	panel.offset_top = -140
	panel.offset_bottom = -14
	panel.custom_minimum_size = Vector2(900, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.035, 0.05, 0.80)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	hud = Label.new()
	hud.add_theme_font_size_override("font_size", 14)
	hud.add_theme_color_override("font_color", Color(0.92, 0.95, 0.90))
	hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	hud.add_theme_constant_override("shadow_offset_x", 1)
	hud.add_theme_constant_override("shadow_offset_y", 1)
	panel.add_child(hud)
	layer.add_child(panel)


func _add_label(text: String, pos: Vector3, color: Color, size_px: int) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = size_px
	label.pixel_size = 0.0016
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.outline_size = 14
	label.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
	label.modulate = color
	label.position = pos
	label.no_depth_test = true
	add_child(label)


# ------------------------------------------------------------------ assets


func _spawn(path: String, pos: Vector3, yaw: float) -> Node3D:
	var packed: PackedScene = load(path)
	var inst: Node3D = packed.instantiate()
	var holder := Node3D.new()
	holder.name = path.get_file().get_basename()
	holder.position = pos
	holder.rotation.y = yaw
	holder.add_child(inst)
	add_child(holder)
	return holder


func _configure_imported_materials(root: Node) -> void:
	# Palette-atlas gotcha: default Linear Mipmap blends neighbouring flat swatches,
	# muddying the colours at distance. Nearest filtering keeps each swatch pure.
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				(mat as BaseMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST


func _first_mesh(root: Node) -> MeshInstance3D:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return null
	return meshes[0]


func _world_aabb(root: Node) -> AABB:
	var result := AABB()
	var first := true
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	for node in meshes:
		var mi := node as MeshInstance3D
		var local := mi.mesh.get_aabb()
		var xf := mi.global_transform
		for corner in 8:
			var p: Vector3 = xf * local.get_endpoint(corner)
			if first:
				result = AABB(p, Vector3.ZERO)
				first = false
			else:
				result = result.expand(p)
	return result


func _relative_transform(node: Node, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur := node
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _measure() -> void:
	correct_aabb = _world_aabb(correct_root)
	wrong_aabb = _world_aabb(wrong_root)
	var wrong_mesh := _first_mesh(wrong_root)
	wrong_mesh_aabb = wrong_mesh.mesh.get_aabb()
	naive_box_center = WRONG_POS + Vector3(0.0, wrong_mesh_aabb.get_center().y, 0.0)

	var correct_label := "CORRECT · transforms applied"
	_add_label(correct_label, Vector3(CORRECT_POS.x, correct_aabb.end.y + 0.22, CORRECT_POS.z),
			Color(0.5, 0.95, 0.6), 44)
	var wrong_label := "WRONG · scale/rot/loc not applied"
	_add_label(wrong_label, Vector3(WRONG_POS.x, wrong_aabb.end.y + 0.22, WRONG_POS.z),
			Color(1.0, 0.55, 0.45), 44)


func _build_collision_bodies_and_debug_boxes() -> void:
	var correct_mesh := _first_mesh(correct_root)
	# Correct: trimesh collision generated from the imported mesh, exact transform.
	var body := StaticBody3D.new()
	body.name = "Correct_TrimeshBody"
	body.transform = correct_mesh.global_transform
	var shape_node := CollisionShape3D.new()
	shape_node.shape = correct_mesh.mesh.create_trimesh_shape()
	body.add_child(shape_node)
	add_child(body)
	_debug_box("Correct_AABB_debug", correct_aabb, Color(0.30, 0.95, 0.45, 0.14))

	# Wrong: the naive thing to do — box from mesh-space AABB, ignoring baked TRS.
	var naive_body := StaticBody3D.new()
	naive_body.name = "Wrong_NaiveBoxBody"
	naive_body.position = naive_box_center
	var box_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = wrong_mesh_aabb.size
	box_node.shape = box
	naive_body.add_child(box_node)
	add_child(naive_body)
	_debug_box("Wrong_NaiveBox_debug", AABB(naive_box_center - wrong_mesh_aabb.size * 0.5,
			wrong_mesh_aabb.size), Color(0.95, 0.30, 0.25, 0.16))


func _debug_box(name: String, aabb: AABB, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = aabb.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = aabb.get_center()
	mi.visible = false
	debug_nodes.append(mi)
	add_child(mi)


func _ray_at(xz: Vector2) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var from := Vector3(xz.x, 3.0, xz.y)
	var to := Vector3(xz.x, -1.0, xz.y)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = false
	return space.intersect_ray(query)


func _physics_queries() -> void:
	var correct_center := correct_aabb.get_center()
	correct_hit = _ray_at(Vector2(correct_center.x, correct_center.z))
	var wrong_visual_center := wrong_aabb.get_center()
	wrong_hit = _ray_at(Vector2(wrong_visual_center.x, wrong_visual_center.z))


# ------------------------------------------------------------------ checks


func _check(cond: bool, label: String, detail: String) -> void:
	checks += 1
	if not cond:
		failures += 1
	print(("  PASS " if cond else "  FAIL ") + label + " | " + detail)


func _check_all() -> void:
	var correct_mesh := _first_mesh(correct_root)
	var correct_local := correct_mesh.mesh.get_aabb()
	var mat := correct_mesh.mesh.surface_get_material(0)
	var tex_ok := false
	var tex_size := Vector2i.ZERO
	if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
		tex_ok = true
		tex_size = (mat as BaseMaterial3D).albedo_texture.get_size()
	var tris := correct_mesh.mesh.get_faces().size() / 3
	var local_xf := _relative_transform(correct_mesh, correct_root)
	var wrong_mesh := _first_mesh(wrong_root)
	var wrong_local_xf := _relative_transform(wrong_mesh, wrong_root)

	_check(absf(correct_local.size.y - 1.052) < 0.02, "height_1.052m",
			"mesh AABB %.3f x %.3f x %.3f m" % [correct_local.size.x, correct_local.size.y, correct_local.size.z])
	_check(absf(correct_local.size.x - 0.36) < 0.02 and absf(correct_local.size.z - 0.36) < 0.02,
			"footprint_0.36m", "x=%.3f z=%.3f" % [correct_local.size.x, correct_local.size.z])
	_check(absf(correct_aabb.position.y) < 0.005, "pivot_at_base",
			"world AABB min.y=%.4f" % correct_aabb.position.y)
	_check(local_xf.is_equal_approx(Transform3D.IDENTITY), "node_transform_identity",
			"basis scale=%s" % str(local_xf.basis.get_scale()))
	_check(tex_ok and tex_size == Vector2i(64, 64), "embedded_texture_64x64",
			"%s size=%s" % [mat.resource_name if mat else "no material", str(tex_size)])
	_check(tris > 0 and tris < 3000, "tris_under_3k", "%d tris" % tris)

	var delta_center := wrong_aabb.get_center() - naive_box_center
	var delta_size := wrong_aabb.size - wrong_mesh_aabb.size
	var wrong_scale := wrong_local_xf.basis.get_scale()
	_check(wrong_scale.distance_to(Vector3.ONE) > 0.5, "wrong_has_baked_scale",
			"mesh-local scale=%s" % str(wrong_scale))
	_check(delta_center.length() > 0.2, "wrong_center_mismatch",
			"delta centre=%.3f m" % delta_center.length())
	_check(delta_size.length() > 0.2, "wrong_size_mismatch",
			"delta size=%s vs mesh %s" % [str(wrong_aabb.size), str(wrong_mesh_aabb.size)])

	var hit_ok := not correct_hit.is_empty()
	var hit_y := -1.0
	if hit_ok:
		hit_y = (correct_hit["position"] as Vector3).y
	_check(hit_ok and hit_y > 0.5, "trimesh_ray_hit", "hit y=%.3f" % hit_y)
	_check(wrong_hit.is_empty(), "naive_box_misses_visual",
			"ray at visual centre: %s" % ("MISS as expected" if wrong_hit.is_empty() else "hit — mismatch not shown"))

	hud_lines = PackedStringArray([
		"Blender 3.4.1 → GLB → Godot 4.6 (GL Compatibility) · T-20261210-001",
		"CORRECT  mesh %.2f × %.2f × %.2f m · %d tris · node %s · tex %s embedded" % [
			correct_local.size.x, correct_local.size.y, correct_local.size.z, tris,
			"=I" if local_xf.is_equal_approx(Transform3D.IDENTITY) else "≠I", str(tex_size)],
		"WRONG    baked scale %.1f, rot 25°, loc offset · Δcentre %.2f m · Δsize %.2f m" % [
			wrong_scale.x, delta_center.length(), delta_size.length()],
		"COLLISION correct trimesh hit y=%.2f m · naive box at wrong visual centre: %s" % [
			hit_y, "MISS" if wrong_hit.is_empty() else "HIT"],
		"CHECKS %d · failures %d" % [checks, failures],
	])


func _refresh_hud() -> void:
	hud.text = "\n".join(hud_lines)
