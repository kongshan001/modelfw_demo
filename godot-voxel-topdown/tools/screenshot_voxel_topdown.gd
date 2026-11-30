extends SceneTree

# 真实 GPU 截图：1920×1080 SubViewport，HUD 按 1280 设计稿 ×1.5。
# 覆盖全景 / 机器人蓝光 / 火把交互 / 夜景全景 / 行走 / 篝火 / 调试 / 门廊。
# 用法：godot --path godot-voxel-topdown -s tools/screenshot_voxel_topdown.gd

const OUT := "res://docs/screenshots"
const SIZE := Vector2i(1920, 1080)

var _vp: SubViewport
var _scene
var _hud


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await create_timer(1.2).timeout
	_hud = _scene.get_hud()
	_hud.set_capture_scale(1.5)
	_scene.set_debug_visible(false)
	_scene.set_ui_visible(true)
	await create_timer(0.3).timeout

	# 1 · 营地面貌（默认门火把 + 篝火 + 机器人）
	_prepare_robot(Vector3(0.0, 3.0, 3.0), 0.0, 0.0, 0.0)
	_scene.light_all_torches(false)
	_scene.set_torch(0, true)
	_scene.set_torch(1, true)
	_scene.set_view(25.0, 69.0, 26.0)
	_scene.set_ui_visible(true)
	_scene.set_debug_visible(false)
	await _snapshot("01_camp_overview")

	# 2 · 机器人蓝色发光特写
	_prepare_robot(Vector3(1.7, 3.0, 2.2), PI + 0.35, 0.0, 0.0)
	_scene.set_torch(2, true)
	_scene.set_torch(3, true)
	_scene.set_view(32.0, 36.0, 7.6)
	_scene.set_ui_visible(false)
	await _snapshot("02_robot_blue_glow")

	# 3 · 火把交互（提示可见）
	_prepare_robot(Vector3(-5.7, 3.0, 2.2), 0.72, 0.0, 0.0)
	_scene.set_torch(2, true)
	_scene.set_view(-22.0, 42.0, 9.2)
	_scene.set_ui_visible(true)
	await _snapshot("03_torch_interaction")

	# 4 · 夜景全景：全部火把点亮
	_prepare_robot(Vector3(0.0, 3.0, 4.2), 0.0, 0.0, 0.0)
	_scene.light_all_torches(true)
	_scene.set_view(38.0, 72.0, 25.5)
	_scene.set_ui_visible(false)
	await _snapshot("04_night_wide")

	# 5 · 行走：门廊中的定格步态
	_prepare_robot(Vector3(0.3, 3.0, 6.4), 0.0, 1.15, 1.0)
	_scene.set_torch(0, true)
	_scene.set_torch(1, true)
	_scene.set_view(8.0, 40.0, 12.5)
	_scene.set_ui_visible(false)
	await _snapshot("05_walk_path")

	# 6 · 篝火特写（只留篝火暖光）
	_prepare_robot(Vector3(2.6, 3.0, 1.8), 0.98, 0.0, 0.0)
	_scene.light_all_torches(false)
	_scene.set_view(60.0, 36.0, 8.8)
	_scene.set_ui_visible(false)
	await _snapshot("06_campfire")

	# 7 · 调试数据（FPS / draw calls / 实例 / 相机）
	_prepare_robot(Vector3(0.0, 3.0, 2.8), 0.0, 0.0, 0.0)
	_scene.light_all_torches(true)
	_scene.set_view(25.0, 69.0, 26.0)
	_scene.set_ui_visible(true)
	_scene.set_debug_visible(true)
	await create_timer(0.7).timeout
	await _snapshot("07_debug_telemetry")

	# 8 · 门廊正面：火把 + 蓝色符文 + 机器人
	_prepare_robot(Vector3(0.0, 3.0, 10.8), 0.0, 0.0, 0.0)
	_scene.set_torch(0, true)
	_scene.set_torch(1, true)
	_scene.set_torch(2, true)
	_scene.set_view(4.0, 34.0, 10.0)
	_scene.set_ui_visible(false)
	_scene.set_debug_visible(false)
	await _snapshot("08_gate_front")

	print("VOXEL_TOPDOWN_SHOTS_OK")
	quit(0)


func _prepare_robot(pos: Vector3, yaw: float, phase: float, strength: float) -> void:
	_scene.unfreeze_robot()
	_scene.teleport_robot(pos)
	_scene.get_robot().rotation.y = yaw
	_scene.freeze_robot(phase, strength)


func _snapshot(file_name: String) -> void:
	await create_timer(0.45).timeout
	await RenderingServer.frame_post_draw
	var image := _vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT, file_name]
	var err := image.save_png(path)
	if err != OK:
		printerr("save failed ", path, " err=", err)
	print("SHOT %s size=%dx%d" % [file_name, image.get_width(), image.get_height()])
