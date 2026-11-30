extends SceneTree

# 真实 GPU 截图矩阵（1920×1080 SubViewport + 1280×720 布局图）：
# 标题 / 倒计时 / 比赛 / 加速带 / 滚石 / 隧道 / 高空 / 侧风 / 结算 / 720p 布局。
# 用法：godot --path godot-marble-race --fixed-fps 60 -s tools/screenshot_marble_race.gd
# 末行 MARBLE_RACE_SHOTS_OK。

const OUT := "res://docs/shots"
const SIZE := Vector2i(1920, 1080)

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
	_scene = load("res://scenes/race.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(14)
	await _shot("01_menu_1920")

	_scene.set_seed(12345)
	_scene.set_player_autopilot(true)
	_scene.start_race()
	await _wait(26)
	await _shot("02_countdown_1920")
	_scene.skip_countdown()
	await _wait(190)
	await _shot("03_race_1920")

	# 加速带
	var pad: Dictionary = _scene.track.pads[4]
	await _stage(float(pad["s"]) - 12.0, [0.0, 3.0, -2.0, 6.0], [-2.4, 1.8, -1.8, 2.2], 45.0, 15.0)
	_scene.debug_trigger_boost(0)
	await _wait(12)
	await _shot("04_boost_1920")

	# 摆滚石 + 警示环
	var boulder: Dictionary = _scene.track.boulders[4]
	await _stage(float(boulder["s"]) - 18.0, [0.0, 3.0, -2.0, 6.0], [-1.8, 1.8, -2.4, 2.2], 50.0, 17.0)
	await _wait(8)
	await _shot("05_boulder_1920")

	# 高空视角（开阔 S 弯）
	_scene.camera_mode = 1
	await _stage(_scene.track.finish_s * 0.60, [0.0, 3.0, -2.0, 6.0], [-1.8, 1.8, -2.4, 2.2], 58.0, 20.0)
	await _wait(12)
	await _shot("06_aerial_1920")

	# 侧风
	_scene.camera_mode = 0
	await _stage(_scene.track.finish_s * 0.63, [0.0, 3.0, -2.0, 6.0], [-1.8, 1.8, -2.4, 2.2], 60.0, 20.0)
	_scene.debug_trigger_wind(-1.0)
	await _wait(10)
	await _shot("07_sidewind_1920")

	# 第二段隧道内部
	var tunnel: Vector2 = _scene.track.tunnels[1]
	await _stage(tunnel.x - 8.0, [0.0, 3.0, -2.0, 6.0], [-1.8, 1.8, -2.4, 2.2], 66.0, 21.0)
	await _wait(24)
	await _shot("08_tunnel_1920")

	# 真实跑完一局，拿真实结算
	_scene.camera_mode = 0
	_scene.restart_race()
	_scene.set_seed(24680)
	_scene.set_player_autopilot(true)
	_scene.start_race()
	_scene.skip_countdown()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var finished := false
	for i in 7000:
		await physics_frame
		if _scene.phase == 3:
			finished = true
			break
		if i == 6000:
			_scene.debug_teleport_near_finish()
	if not finished:
		for i in 600:
			await physics_frame
			if _scene.phase == 3:
				finished = true
				break
	await _wait(700)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.size_2d_override = Vector2i(1280, 720)
	await _wait(16)
	_scene.snap_camera()
	await _wait(4)
	await _shot("09_results_1920")
	print("race_finished=", finished, " player_rank=", _scene.player.rank, " player_time=", _scene.player.finish_time, " finalized=", _scene.results_finalized)

	# 1280×720 布局图
	_vp.size = Vector2i(1280, 720)
	_vp.size_2d_override = Vector2i(1280, 720)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_scene.restart_race()
	_scene.set_seed(777)
	_scene.set_player_autopilot(true)
	_scene.start_race()
	_scene.skip_countdown()
	await _stage(_scene.track.finish_s * 0.18, [0.0, 3.0, -2.0, 6.0], [-1.8, 1.8, -2.4, 2.2], 18.0, 16.0)
	await _wait(30)
	await _shot("10_layout_1280")

	var ok := true
	for name in ["01_menu_1920", "02_countdown_1920", "03_race_1920", "04_boost_1920", "05_boulder_1920", "06_aerial_1920", "07_sidewind_1920", "08_tunnel_1920", "09_results_1920", "10_layout_1280"]:
		var path := "%s/%s.png" % [OUT, name]
		if not FileAccess.file_exists(path):
			ok = false
			printerr("missing ", path)
	print("MARBLE_RACE_SHOTS_OK" if ok else "MARBLE_RACE_SHOTS_FAIL")
	quit(0 if ok else 1)

func _stage(base_s: float, offsets: Array, lanes: Array, race_clock: float, speed: float) -> void:
	_scene.set_player_autopilot(true)
	_scene.debug_set_race_time(race_clock)
	for i in 4:
		var s: float = base_s + float(offsets[i])
		_scene.debug_place_racer(i, s, float(lanes[i]))
		var frame: Dictionary = _scene.track.frame_at(s)
		_scene.racers[i].linear_velocity = (frame["tangent"] as Vector3) * speed
	_scene.snap_camera()
	await _wait(8)
	_scene.clear_transient_ui()
	await _wait(10)

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := _vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT, name]
	var err := image.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		printerr("FAILED save ", path, " err=", err)
	else:
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
