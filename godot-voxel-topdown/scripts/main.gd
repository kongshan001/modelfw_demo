extends Node3D
# 体素夜营主控：环境 / 世界 / 机器人 / 跟随相机 / HUD / 交互与调试统计的接线。

const VoxelWorld = preload("res://scripts/voxel_world.gd")
const Robot = preload("res://scripts/robot.gd")
const FollowCamera = preload("res://scripts/follow_camera.gd")
const Hud = preload("res://scripts/hud.gd")

var world
var robot
var camera
var hud

var _ui_visible := true
var _debug_visible := false
var _stats_timer := 0.0
var _prompt_text := ""


func _ready() -> void:
	_ensure_inputs()
	_build_environment()
	world = VoxelWorld.new()
	world.name = "VoxelWorld"
	add_child(world)
	robot = Robot.new()
	robot.name = "Robot"
	robot.spawn_point = world.spawn_point
	robot.position = world.spawn_point
	add_child(robot)
	camera = FollowCamera.new()
	camera.name = "FollowCamera"
	camera.target = robot
	add_child(camera)
	camera.set_view(25.0, 66.0, 19.5)
	camera.place_now()
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)
	_refresh_stats()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.027, 0.043, 0.075)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.26, 0.27, 0.27)
	env.ambient_light_energy = 0.92
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.12
	env.tonemap_white = 1.35
	env.glow_enabled = true
	env.glow_intensity = 0.92
	env.glow_strength = 1.05
	env.glow_bloom = 0.18
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.80
	env.glow_hdr_scale = 2.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.10, 0.13, 0.17)
	env.fog_light_energy = 0.55
	env.fog_density = 0.010
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.2
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.name = "NightEnvironment"
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.name = "Moonlight"
	moon.rotation_degrees = Vector3(-58.0, -32.0, 0.0)
	moon.light_color = Color(0.74, 0.80, 0.93)
	moon.light_energy = 0.98
	moon.light_specular = 0.5
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	moon.directional_shadow_max_distance = 58.0
	moon.shadow_bias = 0.05
	moon.shadow_normal_bias = 1.5
	add_child(moon)

	var fill := DirectionalLight3D.new()
	fill.name = "SkyFill"
	fill.rotation_degrees = Vector3(-26.0, 140.0, 0.0)
	fill.light_color = Color(0.40, 0.50, 0.66)
	fill.light_energy = 0.20
	fill.shadow_enabled = false
	add_child(fill)


func _ensure_inputs() -> void:
	_action("move_forward", [KEY_W, KEY_UP])
	_action("move_back", [KEY_S, KEY_DOWN])
	_action("move_left", [KEY_A, KEY_LEFT])
	_action("move_right", [KEY_D, KEY_RIGHT])
	_action("sprint", [KEY_SHIFT])
	_action("jump", [KEY_SPACE])
	_action("interact", [KEY_F])
	_action("reset", [KEY_R])
	_action("toggle_debug", [KEY_F3])
	_action("toggle_ui", [KEY_H])


func _action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	for key in keys:
		var exists := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and (event as InputEventKey).physical_keycode == key:
				exists = true
				break
		if not exists:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _process(delta: float) -> void:
	if robot == null or world == null or camera == null or hud == null:
		return
	robot.camera_yaw = camera.get_yaw_rad()
	if Input.is_action_just_pressed("toggle_debug"):
		_debug_visible = not _debug_visible
		hud.set_debug_visible(_debug_visible)
		_refresh_stats()
	if Input.is_action_just_pressed("toggle_ui"):
		_ui_visible = not _ui_visible
		hud.set_ui_visible(_ui_visible)
	if Input.is_action_just_pressed("reset"):
		robot.respawn()
		camera.snap()
		hud.toast("已回到营地入口")
	if Input.is_action_just_pressed("interact"):
		interact()
	var idx: int = world.nearest_torch(robot.global_position)
	var prompt := ""
	if idx >= 0:
		prompt = "[F] 熄灭火把" if world.is_torch_lit(idx) else "[F] 点亮火把"
	if prompt != _prompt_text:
		_prompt_text = prompt
		hud.set_prompt(prompt)
	_stats_timer -= delta
	if _stats_timer <= 0.0:
		_stats_timer = 0.25
		_refresh_stats()


func _refresh_stats() -> void:
	if hud == null or world == null:
		return
	var st: Dictionary = world.stats()
	var dc := RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var lit := int(st["torch_lit"])
	var total := int(st["torch_total"])
	hud.update_stats(Engine.get_frames_per_second(), dc, int(st["voxel_instances"]), lit, total)
	if _debug_visible:
		var proc_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var vp_size := get_viewport().get_visible_rect().size
		var lines := [
			"FPS %d   进程峰值 %.2f ms" % [Engine.get_frames_per_second(), proc_ms],
			"绘制调用 %d   视口 %d×%d" % [dc, int(vp_size.x), int(vp_size.y)],
			"体素实例 %d   批次 %d" % [int(st["voxel_instances"]), int(st["multimesh_count"])],
			"树 %d  石 %d  道具碰撞 %d" % [
					int(st["tree_count"]), int(st["rock_count"]), int(st["prop_colliders"])],
			"火把 %d/%d   灯光 %d" % [lit, total, world.torch_count() + 2],
			"机器人 x=%.1f z=%.1f  速度 %.2f" % [
					robot.global_position.x, robot.global_position.z, robot.planar_speed()],
			"相机 yaw %.0f°  pitch %.0f°  正交视野 %.1f" % [
					camera.yaw, camera.pitch, camera.view_size],
			"引擎 %s  GL Compatibility" % Engine.get_version_info()["string"],
		]
		hud.update_debug("\n".join(lines))


func interact() -> bool:
	if world == null or robot == null:
		return false
	var idx: int = world.nearest_torch(robot.global_position)
	if idx < 0:
		return false
	var lit: bool = world.toggle_torch(idx)
	var count: int = world.lit_torch_count()
	var total: int = world.torch_count()
	if lit:
		if count >= total:
			hud.toast("营地已全部点亮！")
		else:
			hud.toast("火把已点亮 · %d / %d" % [count, total])
	else:
		hud.toast("火把已熄灭 · %d / %d" % [count, total])
	_refresh_stats()
	_prompt_text = ""
	return lit


# ── 工具 / 测试接口 ─────────────────────────────────────────────────────────

func get_world():
	return world


func get_robot():
	return robot


func get_camera():
	return camera


func get_hud():
	return hud


func teleport_robot(pos: Vector3) -> void:
	if robot == null:
		return
	robot.global_position = pos
	robot.velocity = Vector3.ZERO
	if camera != null:
		camera.snap()


func set_view(new_yaw: float, new_pitch: float, new_view_size: float) -> void:
	if camera != null:
		camera.set_view(new_yaw, new_pitch, new_view_size)


func freeze_robot(phase: float, strength: float) -> void:
	if robot != null:
		robot.freeze_pose(phase, strength)


func unfreeze_robot() -> void:
	if robot != null:
		robot.unfreeze()


func light_all_torches(lit := true) -> void:
	if world != null:
		world.set_all_torches(lit)


func toggle_torch(index: int) -> bool:
	if world == null:
		return false
	var lit: bool = world.toggle_torch(index)
	_refresh_stats()
	return lit


func set_torch(index: int, lit: bool) -> void:
	if world != null:
		world.set_torch_lit(index, lit)
	_refresh_stats()


func set_ui_visible(v: bool) -> void:
	_ui_visible = v
	if hud != null:
		hud.set_ui_visible(v)


func set_debug_visible(v: bool) -> void:
	_debug_visible = v
	if hud != null:
		hud.set_debug_visible(v)
	_refresh_stats()


func get_draw_calls() -> int:
	return RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)


func current_torch_index() -> int:
	if world == null or robot == null:
		return -1
	return world.nearest_torch(robot.global_position)


func get_spawn_point() -> Vector3:
	if world == null:
		return Vector3.ZERO
	return world.spawn_point
