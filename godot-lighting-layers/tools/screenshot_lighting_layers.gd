extends SceneTree
# 真实 GPU 截图矩阵：全关 / 十层累积 / 全开 / 三机位 / 三张干净 / 低质量 / 动起来开+关。
# 用法：godot --path godot-lighting-layers --fixed-fps 60 -s tools/screenshot_lighting_layers.gd
# 末行 LIGHTING_LAYERS_SHOTS_OK。

const OUT := "res://shots"
const SIZE := Vector2i(1280, 720)

var _vp: SubViewport
var _scene

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")

func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = Vector2i(1280, 720)
	_vp.size_2d_override_stretch = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(20)
	var state: Dictionary = _scene.get_state()
	print("GPU=", state["gl"]["renderer"], " method=", state["gl"]["method"])
	print("INIT layers=", state["layers"], " quality=", state["quality"])

	# 1) 全关（UI 可见）
	_scene.set_all(false, false)
	_scene.set_quality("high")
	_scene.set_camera("stones", true)
	await _wait(8)
	await _shot("01_all_off")
	if _scene.ui_layer.visible:
		_scene.toggle_ui()
	await _wait(3)
	await _shot("00_clean_all_off")
	_scene.toggle_ui()
	await _wait(3)

	# 2) 十层逐个累积（UI 可见，能看到层开关）
	_scene.set_camera("stones", true)
	for i in range(_scene.LAYER_DEFS.size()):
		var key: String = str(_scene.LAYER_DEFS[i]["key"])
		_scene.set_layer(key, true, false)
		await _wait(5)
		await _shot("02_%02d_%s" % [i + 1, key])
	_scene.set_all(true, false)
	await _wait(5)
	await _shot("03_all_on")

	# 3) 三机位（UI 可见）
	_scene.set_camera("bridge", true)
	await _wait(6)
	await _shot("04_camera_bridge")
	_scene.set_camera("lantern", true)
	await _wait(6)
	await _shot("05_camera_lantern")
	_scene.set_camera("stones", true)
	await _wait(6)
	await _shot("06_camera_stones")

	# 4) 干净图（隐藏 UI）
	if _scene.ui_layer.visible:
		_scene.toggle_ui()
	await _wait(4)
	_scene.set_camera("stones", true)
	await _wait(4)
	await _shot("07_clean_stones")
	_scene.set_camera("bridge", true)
	await _wait(4)
	await _shot("08_clean_bridge")
	_scene.set_camera("lantern", true)
	await _wait(4)
	await _shot("09_clean_lantern")

	# 5) 低质量
	_scene.set_quality("low")
	_scene.set_camera("bridge", true)
	await _wait(5)
	await _shot("10_quality_low")
	_scene.set_quality("high")

	# 6) 动起来开 vs 关（干净，踏脚石）
	_scene.set_all(true, false)
	_scene.set_layer("motion", true, false)
	_scene.set_camera("stones", true)
	await _wait(10)
	await _shot("90_motion_on_a")
	await _wait(14)
	await _shot("91_motion_on_b")
	_scene.set_layer("motion", false, false)
	await _wait(2)
	await _shot("92_motion_off_a")
	await _wait(14)
	await _shot("93_motion_off_b")

	var ok := true
	for name in ["00_clean_all_off", "01_all_off", "03_all_on", "04_camera_bridge", "05_camera_lantern", "06_camera_stones",
			"07_clean_stones", "08_clean_bridge", "09_clean_lantern", "10_quality_low",
			"90_motion_on_a", "91_motion_on_b", "92_motion_off_a", "93_motion_off_b"]:
		if not FileAccess.file_exists("%s/%s.png" % [OUT, name]):
			ok = false
			printerr("missing ", name)
	for i in range(1, 11):
		var key: String = str(_scene.LAYER_DEFS[i - 1]["key"])
		if not FileAccess.file_exists("%s/02_%02d_%s.png" % [OUT, i, key]):
			ok = false
			printerr("missing layer ", i, " ", key)
	print("LIGHTING_LAYERS_SHOTS_OK" if ok else "LIGHTING_LAYERS_SHOTS_FAIL")
	quit(0 if ok else 1)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = _vp.get_texture().get_image()
	var path: String = "%s/%s.png" % [OUT, name]
	var err: int = image.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		printerr("FAILED save ", path, " err=", err)
	else:
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
