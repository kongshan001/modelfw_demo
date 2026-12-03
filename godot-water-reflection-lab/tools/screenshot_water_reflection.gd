extends SceneTree

# 真实 GPU 截图：正常 + 逐层 + 逐步 + 调试视图 + 昼夜/雨/近景。
# 用法：godot --path godot-water-reflection-lab --resolution 1280x720 -s tools/screenshot_water_reflection.gd

const OUT_DIR := "res://docs/shots"
const SIZE := Vector2i(1280, 720)

var _scene
var _vp: SubViewport
var _count := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_2d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await create_timer(0.6).timeout
	_scene.get_hud().set_stats_visible(false)

	# 01 纯净 hero。
	_scene.set_ui_visible(false)
	_scene.spawn_ripple_world(Vector2(438, 505), 0.45)
	await create_timer(0.45).timeout
	await _snap("01_hero_clean")

	# 02 带参数台。
	_scene.set_ui_visible(true)
	await _snap("02_hero_ui")

	# 03-05 水面三层逐层。
	_scene.reset_lab()
	_scene.get_hud().set_stats_visible(false)
	_all_steps(false)
	_scene.set_layer(0, true)
	_scene.set_layer(1, false)
	_scene.set_layer(2, false)
	await create_timer(0.2).timeout
	await _snap("03_water_base")
	_scene.set_layer(0, false)
	_scene.set_layer(1, true)
	_scene.set_layer(2, false)
	await create_timer(0.2).timeout
	await _snap("04_water_waves")
	_scene.set_layer(0, false)
	_scene.set_layer(1, false)
	_scene.set_layer(2, true)
	await create_timer(0.2).timeout
	await _snap("05_water_foam")

	# 06-09 倒影四步逐步。
	_scene.reset_lab()
	_scene.get_hud().set_stats_visible(false)
	for n in [1, 2, 3, 4]:
		_scene.set_step_preview(n)
		await create_timer(0.25).timeout
		await _snap("0%d_refl_step%d" % [5 + n, n])

	# 10-12 调试视图。
	_scene.set_step_preview(0)
	_scene.set_debug_mode(1)
	await create_timer(0.15).timeout
	await _snap("10_debug_mask")
	_scene.set_debug_mode(2)
	await _snap("11_debug_depth")
	_scene.set_debug_mode(4)
	await create_timer(0.15).timeout
	await _snap("12_debug_rt")

	# 13 夜晚。
	_scene.set_debug_mode(0)
	_scene.set_ui_visible(false)
	_scene.set_night(true)
	_scene.spawn_ripple_world(Vector2(438, 505), 0.8)
	await create_timer(0.5).timeout
	await _snap("13_night")

	# 14 雨。
	_scene.set_night(false)
	_scene.set_ui_visible(true)
	_scene.set_rain(true)
	await create_timer(1.4).timeout
	await _snap("14_rain")

	# 15 角色近景（2× 缩放）。
	_scene.reset_lab()
	_scene.get_hud().set_stats_visible(false)
	_scene.set_ui_visible(false)
	var cam: Camera2D = _scene.get_camera()
	cam.position = Vector2(432, 380)
	cam.zoom = Vector2(2, 2)
	_scene.spawn_ripple_world(Vector2(432, 372), 0.45)
	await create_timer(0.5).timeout
	await _snap("15_character_closeup")

	print("SCREENSHOT_OK n=%d dir=%s" % [_count, OUT_DIR])
	quit(0)


func _all_steps(on: bool) -> void:
	for i in 4:
		_scene.set_step(i, on)


func _snap(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = _vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	var err := img.save_png(path)
	if err != OK:
		printerr("SAVE_FAIL %s err=%d" % [path, err])
	else:
		_count += 1
		print("SHOT %s %dx%d" % [name, img.get_width(), img.get_height()])
	await process_frame
