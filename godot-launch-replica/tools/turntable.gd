extends SceneTree
## 角色 8 向转台（彩色 + 纯黑剪影）与近景检查，验收 P0-3 剪影/配件。
## 用法：godot --path . --resolution 1280x720 -s tools/turntable.gd
## 输出：docs/art-review/after/turntable_<kind>_<00..07>.png / silhouette_<kind>_<00..07>.png
##       docs/art-review/after/closeup_player_front.png / closeup_player_back.png

const OUT := "res://docs/art-review/after"
const SIZE := 512

var vp: SubViewport
var cam: Camera3D
var root3d: Node3D
var env: WorldEnvironment
var ground: MeshInstance3D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")


func _run() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	root3d = Node3D.new()
	vp.add_child(root3d)

	env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#d9cdb3")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.0
	env.environment = e
	root3d.add_child(env)

	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.6
	cam.near = 0.1
	cam.far = 20.0
	root3d.add_child(cam)
	cam.position = Vector3(0.0, 1.05, 5.0)
	cam.look_at(Vector3(0, 1.0, 0), Vector3.UP)
	cam.make_current()

	# 地面盘 + 角色
	ground = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.9
	disc.bottom_radius = 0.9
	disc.height = 0.04
	disc.radial_segments = 32
	ground.mesh = disc
	ground.material_override = InnMesh.flat_material(Color("#8a7348"))
	root3d.add_child(ground)

	for kind in ["player", "knight", "mage", "bard"]:
		var model := InnAssets.make_character(kind)
		model.name = "Character"
		model.position = Vector3(0, 0, 0)
		root3d.add_child(model)
		var ap := InnAssets.find_animation_player(model)
		if ap != null:
			InnAssets.play(ap, "Idle")
		await _wait(4)
		await _capture_set(kind, model)
		await _wait(2)
	# 玩家前/后近景
	await _closeups()
	vp.queue_free()
	await process_frame
	InnMesh.cleanup()
	InnAssets.cleanup()
	print("LANTERN_BAY_TURNTABLE_OK")
	quit(0)


func _capture_set(kind: String, model: Node3D) -> void:
	var views := 8 if kind == "player" else 4
	for i in views:
		var yaw := TAU * float(i) / float(views)
		model.rotation.y = yaw
		await _wait(2)
		var img := await _snap()
		if img != null:
			img.save_png(ProjectSettings.globalize_path("%s/turntable_%s_%02d.png" % [OUT, kind, i]))
	# 剪影：纯黑材质覆盖
	var saved := []
	for m in root3d.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == ground:
			continue
		saved.append([mi, mi.material_override, mi.get_surface_override_material(0)])
		mi.material_override = _black_mat()
	var views_s := 8 if kind == "player" else 4
	for i in views_s:
		model.rotation.y = TAU * float(i) / float(views_s)
		await _wait(2)
		var img := await _snap()
		if img != null:
			img.save_png(ProjectSettings.globalize_path("%s/silhouette_%s_%02d.png" % [OUT, kind, i]))
	for entry in saved:
		var mi: MeshInstance3D = entry[0]
		mi.material_override = entry[1]
	root3d.remove_child(model)
	model.queue_free()
	await _wait(2)


func _closeups() -> void:
	var model := InnAssets.make_character("player")
	root3d.add_child(model)
	var ap := InnAssets.find_animation_player(model)
	if ap != null:
		InnAssets.play(ap, "Idle")
	await _wait(4)
	model.rotation.y = 0.0
	cam.size = 2.1
	cam.position = Vector3(0.0, 1.0, 5.0)
	cam.look_at(Vector3(0, 1.0, 0), Vector3.UP)
	await _wait(2)
	var a := await _snap()
	if a != null:
		a.save_png(ProjectSettings.globalize_path("%s/closeup_player_front.png" % OUT))
	model.rotation.y = PI
	await _wait(2)
	var b := await _snap()
	if b != null:
		b.save_png(ProjectSettings.globalize_path("%s/closeup_player_back.png" % OUT))


func _snap() -> Image:
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


func _black_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.015, 0.012, 0.02, 1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _wait(n: int) -> void:
	for i in n:
		await process_frame
