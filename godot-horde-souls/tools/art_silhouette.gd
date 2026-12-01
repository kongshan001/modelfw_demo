extends SceneTree

# P0-1 纯黑剪影采集：高亮背景 + 全材质纯黑，固定正交正面机位。
# 输出 docs/p0-art/silhouette/{player,shield,heavy,boss}.png（512×512）。
# godot --path godot-horde-souls --resolution 1280x720 -s tools/art_silhouette.gd

const OUT_DIR := "res://docs/p0-art/silhouette"
const VIEW := Vector2i(512, 512)

var vp: SubViewport
var game: HsGame
var cam: Camera3D
var backdrop: MeshInstance3D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	vp = SubViewport.new()
	vp.size = VIEW
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	game = load("res://scenes/main.tscn").instantiate() as HsGame
	vp.add_child(game)
	await process_frame
	await process_frame
	game.set_capture_mode(true)
	game.hud.visible = false
	game.hold_mode = true
	game.spawner_enabled = false
	game.horde.visible = false
	game.player.visible = false
	# 亮背景：隐藏关卡与天空，保留一块白色背板；环境调亮但保持无雾。
	game.level.visible = false
	game.level.environment.background_mode = Environment.BG_COLOR
	game.level.environment.background_color = Color(0.92, 0.92, 0.90)
	game.level.environment.fog_enabled = false
	game.level.environment.ambient_light_color = Color(1.0, 1.0, 1.0)
	game.level.environment.ambient_light_energy = 1.0
	backdrop = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(40.0, 40.0)
	backdrop.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.92, 0.92, 0.90)
	backdrop.material_override = mat
	backdrop.position = Vector3(0.0, 4.0, -8.0)
	backdrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(backdrop)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.current = true
	vp.add_child(cam)
	await create_timer(0.8).timeout

	# 玩家
	game.debug_teleport_player(Vector3(0.0, 0.05, 0.0), PI)
	game.player.visible = true
	game.player.set_physics_process(false)
	game.player._pose_equipment(0.0)
	_paint_black(game.player)
	cam.size = 3.2
	cam.position = Vector3(0.0, 1.0, 5.0)
	cam.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)
	await _capture("player")
	game.player.visible = false

	# 盾骸卫
	var shield := game.debug_spawn_elite("shield", Vector3(0.0, 0.05, 0.0))
	if shield != null:
		shield.state = HsEnemy.State.CHASE
		shield.model_root.position.y = 0.0
		shield.set_physics_process(false)
		shield.global_rotation.y = PI
		shield._pose_weapon()
		_paint_black(shield)
		cam.size = 7.2
		cam.position = Vector3(0.0, 2.5, 8.0)
		cam.look_at(Vector3(0.0, 2.5, 0.0), Vector3.UP)
		await _capture("shield")
		shield.visible = false
	# 重骸
	var heavy := game.debug_spawn_elite("heavy", Vector3(0.0, 0.05, 0.0))
	if heavy != null:
		heavy.state = HsEnemy.State.CHASE
		heavy.model_root.position.y = 0.0
		heavy.set_physics_process(false)
		heavy.global_rotation.y = PI
		heavy._pose_weapon()
		_paint_black(heavy)
		cam.size = 11.5
		cam.position = Vector3(0.0, 4.2, 12.0)
		cam.look_at(Vector3(0.0, 4.2, 0.0), Vector3.UP)
		await _capture("heavy")
		heavy.visible = false
	# Boss
	game.debug_start_boss()
	await create_timer(0.5).timeout
	if game.boss != null:
		game.boss.state = HsEnemy.State.CHASE
		game.boss.model_root.position.y = 0.0
		game.boss.set_physics_process(false)
		game.boss.global_position = Vector3(0.0, 0.05, 0.0)
		game.boss.global_rotation.y = PI
		game.boss._pose_weapon()
		game.boss._health_root.visible = false
		_paint_black(game.boss)
		cam.size = 16.5
		cam.position = Vector3(0.0, 5.6, 18.0)
		cam.look_at(Vector3(0.0, 5.6, 0.0), Vector3.UP)
		await _capture("boss")
	print("HORDE_SOULS_SILHOUETTE_OK count=4 size=%s" % str(VIEW))
	game.queue_free()
	vp.queue_free()
	await process_frame
	quit(0)


func _paint_black(node: Node) -> void:
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.0, 0.0, 0.0)
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	for child in _all_nodes(node):
		if child is MeshInstance3D:
			var mesh := child as MeshInstance3D
			if String(mesh.name) == "BlobShadow":
				mesh.visible = false
				continue
			mesh.material_override = black
		elif child is CPUParticles3D or child is Label3D or child is OmniLight3D:
			(child as Node3D).visible = false


func _all_nodes(node: Node) -> Array:
	var result: Array = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		result.append(current)
		for child in current.get_children():
			stack.append(child)
	return result


func _capture(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	image.save_png(path)
	print("SILHOUETTE ", path, " ", image.get_size())
