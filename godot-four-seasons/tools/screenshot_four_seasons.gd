extends SceneTree
# 真实 GPU 1280×720 截图（公开安全：CC0 KayKit Rogue fallback 角色）。
# 用法：godot --path godot-four-seasons --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_four_seasons.gd
# 若加载到私有角色（--private-model=<外部路径>），截图强制写到 repo 外 ~/Documents/private-assets/demon-slayer/shots/，不入库。
# 末行 FOUR_SEASONS_SHOTS_OK。

const SIZE := Vector2i(1280, 720)

var _vp: SubViewport
var _scene
var _out_dir := ""
var _private_mode := false
var _names: Array[String] = []

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	call_deferred("_run")

func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = SIZE
	_vp.size_2d_override_stretch = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(30)
	var st: Dictionary = _scene.get_state()
	print("GPU=", st["gl"]["renderer"], " method=", st["gl"]["method"], " character=", st["character"]["source"])
	_private_mode = str(st["character"]["source"]) == "private"
	if _private_mode:
		var home: String = OS.get_environment("HOME")
		_out_dir = home.path_join("Documents").path_join("private-assets").path_join("demon-slayer").path_join("shots")
		print("PRIVATE CHARACTER DETECTED · 截图仅写 repo 外：", _out_dir)
	else:
		_out_dir = ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var prefix: String = "private_" if _private_mode else ""

	var face_yaw: float = -0.10  # 相机 yaw=-0.55 时略微侧身面向镜头
	var base_opts := {"char_pos": Vector2(3.6, 8.0), "char_yaw": face_yaw, "ui": false, "toast_off": true}

	# 01 春 · 正午 · 晴
	await _apply(0, "noon", 0, base_opts)
	await _wait(14)
	await _shot(prefix + "01_spring_noon")

	# 02 春 · 黎明 · 晴
	await _apply(0, "dawn", 0, base_opts)
	await _wait(14)
	await _shot(prefix + "02_spring_dawn")

	# 03 夏 · 正午 · 阵雨（对齐闪电脉冲 t≈0.95）
	await _apply(1, "noon", 1, base_opts)
	_scene.debug_set_anim_time(0.86)
	await _wait(7)
	await _shot(prefix + "03_summer_noon_rain")

	# 04 夏 · 黄昏 · 晴
	await _apply(1, "dusk", 0, base_opts)
	await _wait(14)
	await _shot(prefix + "04_summer_dusk")

	# 05 秋 · 黄昏 · 风
	await _apply(2, "dusk", 3, base_opts)
	await _wait(16)
	await _shot(prefix + "05_autumn_dusk_wind")

	# 06 秋 · 正午 · 晴
	await _apply(2, "noon", 0, base_opts)
	await _wait(14)
	await _shot(prefix + "06_autumn_noon")

	# 07 冬 · 正午 · 雪
	await _apply(3, "noon", 2, base_opts)
	await _wait(18)
	await _shot(prefix + "07_winter_noon_snow")

	# 08 冬 · 夜晚 · 雪
	await _apply(3, "night", 2, base_opts)
	await _wait(18)
	await _shot(prefix + "08_winter_night_snow")

	# 09 夏 · 夜晚 · 晴（星月 + 石灯 + 萤火虫）
	await _apply(1, "night", 0, base_opts)
	await _wait(16)
	await _shot(prefix + "09_summer_night")

	# 10 春 · 黄昏 · 晴（UI 可见）
	var ui_opts: Dictionary = base_opts.duplicate()
	ui_opts["ui"] = true
	await _apply(0, "dusk", 0, ui_opts)
	await _wait(12)
	await _shot(prefix + "10_spring_dusk_ui")

	# 11 春 · 正午 · 斩击动作
	await _apply(0, "noon", 0, base_opts)
	await _wait(8)
	_scene.debug_play_action("slash")
	await _wait(12)
	await _shot(prefix + "11_spring_slash")

	# 12 冬 · 黎明 · 晴
	await _apply(3, "dawn", 0, base_opts)
	await _wait(14)
	await _shot(prefix + "12_winter_dawn")

	var ok := true
	for n in _names:
		if not FileAccess.file_exists(_out_dir.path_join(n + ".png")):
			ok = false
			printerr("missing ", n)
	print("FOUR_SEASONS_SHOTS_%s count=%d mode=%s dir=%s" % [
		"OK" if ok else "FAIL", _names.size(), "private" if _private_mode else "public", _out_dir])
	quit(0 if ok else 1)

func _apply(season: int, tod: String, weather: int, opts: Dictionary) -> void:
	_scene.debug_apply(season, tod, weather, opts)
	await process_frame

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = _vp.get_texture().get_image()
	var path: String = _out_dir.path_join(name + ".png")
	var err: int = img.save_png(path)
	if err != OK:
		printerr("FAILED save ", path, " err=", err)
	else:
		print("SHOT ", path, " ", img.get_width(), "x", img.get_height())
		_names.append(name)
