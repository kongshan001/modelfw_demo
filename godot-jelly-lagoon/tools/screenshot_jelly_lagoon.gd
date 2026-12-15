extends SceneTree
# 真实 GPU 截图矩阵（1280×720）：全景 / 切面分层 / 沙岛 / 栈桥别墅 / 水下珊瑚 / 水上飞机 / 果冻特写 / 参数面板 / 黄昏 / 夜晚 / 果冻晃动 A-B。
# 用法：godot --path godot-jelly-lagoon --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_jelly_lagoon.gd
# 末行 JELLY_LAGOON_SHOTS_OK count=N。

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
	await _wait(30)
	var state: Dictionary = _scene.get_state()
	print("GPU=", state["gl"]["renderer"], " method=", state["gl"]["method"])
	print("STATS=", state["stats"])

	var names: Array[String] = []

	# 1) 全景（干净，隐藏 UI）
	_scene.set_time_mode(0, true)
	_scene.set_camera_preset("overview", true)
	_scene.diorama.seaplane.set_schedule_time(12.0)
	await _set_ui(false)
	await _wait(8)
	await _shot("01_overview", names)

	# 2) 切面分层（显示分层图例 UI）
	await _set_ui(true)
	_scene.set_toggle("cut_view", true)
	await _wait(24)
	await _shot("02_strata_cut", names)

	# 3) 沙岛
	_scene.set_toggle("cut_view", false)
	_scene.set_camera_preset("island", true)
	await _set_ui(false)
	await _wait(10)
	await _shot("03_island", names)

	# 4) 栈桥别墅
	_scene.set_camera_preset("villas", true)
	await _wait(10)
	await _shot("04_boardwalk_villas", names)

	# 5) 水下珊瑚
	_scene.set_camera_preset("reef", true)
	await _wait(10)
	await _shot("05_underwater_reef", names)

	# 6) 水上飞机（巡航中，跟随机位）
	_scene.set_camera_preset("plane", true)
	_scene.diorama.seaplane.set_schedule_time(10.1)
	_scene.rig.follow_plane = true
	await _wait(30)
	_scene.diorama.seaplane.set_schedule_time(10.25)
	await _wait(5)
	await _shot("06_seaplane", names)

	# 7) 果冻特写
	_scene.set_camera_preset("jelly", true)
	await _wait(10)
	await _shot("07_jelly_closeup", names)

	# 8) 参数面板（全景 + 完整 UI）
	_scene.set_camera_preset("overview", true)
	_scene.diorama.seaplane.set_schedule_time(12.5)
	await _set_ui(true)
	await _wait(16)
	await _shot("08_param_panel", names)

	# 9) 黄昏全景（干净）
	await _set_ui(false)
	_scene.set_time_mode(1, true)
	_scene.set_camera_preset("overview", true)
	await _wait(10)
	await _shot("09_overview_dusk", names)

	# 10) 夜晚全景（干净）
	_scene.set_time_mode(2, true)
	await _wait(10)
	await _shot("10_overview_night", names)

	# 11) 切面干净图
	_scene.set_time_mode(0, true)
	_scene.set_camera_preset("cut", true)
	await _wait(10)
	await _shot("11_cut_clean", names)

	# 12) 果冻晃动 A/B（同机位隔 12 帧，供差异统计）
	_scene.set_camera_preset("jelly", true)
	await _wait(10)
	await _shot("12_wobble_a", names)
	await _wait(12)
	await _shot("12_wobble_b", names)

	# 13) 日光下近距离水下珊瑚
	_scene.set_camera_preset("reef", true)
	await _wait(12)
	await _shot("13_reef_clean", names)

	var ok := true
	for n in names:
		if not FileAccess.file_exists("%s/%s.png" % [OUT, n]):
			ok = false
			printerr("missing ", n)
	print("JELLY_LAGOON_SHOTS_OK count=%d" % names.size() if ok else "JELLY_LAGOON_SHOTS_FAIL")
	quit(0 if ok else 1)

func _set_ui(on: bool) -> void:
	if _scene.hud.ui_visible != on:
		_scene.hud.toggle_ui()
	await _wait(2)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String, arr: Array[String]) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = _vp.get_texture().get_image()
	var path: String = "%s/%s.png" % [OUT, name]
	var err: int = image.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		printerr("FAILED save ", path, " err=", err)
	else:
		arr.append(name)
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
