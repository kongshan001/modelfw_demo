extends SceneTree
# 真实 GPU 截图矩阵（1280×720）：8 种做法各 1 + 高度场干涉 + 浅水闸门 + 选型表 + 参数面板雨 +
# 河道编辑 + 关闭分层对比。
# 用法：godot --path godot-creek-water-lab --resolution 1280x720 --fixed-fps 60 -s tools/screenshot_creek_water.gd
# 末行 CREEK_WATER_SHOTS_OK count=N。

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
	_vp.size_2d_override = SIZE
	_vp.size_2d_override_stretch = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(24)
	var st: Dictionary = _scene.get_state()
	print("GPU=", RenderingServer.get_video_adapter_name(), " method=", str(ProjectSettings.get_setting("rendering/renderer/rendering_method")))
	print("MODEL center_len=%.1f ribbon_verts=%d" % [float(st["model"]["center_len"]), int(st["model"]["ribbon_vertices"])])
	var names: Array[String] = []
	_scene.reset_all(true)
	await _wait(10)

	# 1–3 模式 1–3
	_scene.set_mode(0, false)
	await _wait(24)
	await _shot("01_mode1_sheet", names)
	_scene.set_mode(1, false)
	await _wait(24)
	await _shot("02_mode2_scroll", names)
	_scene.set_mode(2, false)
	await _wait(24)
	await _shot("03_mode3_noise", names)

	# 4 曲线网格（开网格线）
	_scene.set_mode(3, false)
	_scene.set_toggle("grid", true)
	await _wait(24)
	await _shot("04_mode4_ribbon_mesh", names)

	# 5 流场绕流（开流场箭头）
	_scene.set_toggle("grid", false)
	_scene.set_mode(4, false)
	_scene.set_toggle("flow_arrows", true)
	await _wait(24)
	await _shot("05_mode5_flow_arrows", names)

	# 6 综合渲染（五层开）
	_scene.set_toggle("flow_arrows", false)
	_scene.set_mode(5, false)
	await _wait(30)
	await _shot("06_mode6_composite", names)

	# 7 高度场波纹 + 干涉（先后两次点击）
	_scene.set_mode(6, false)
	_scene.wave_sim.reset()
	_scene.click_at(_scene._nearest_water(Vector2(470, 372)))
	await _wait(12)
	_scene.click_at(_scene._nearest_water(Vector2(590, 418)))
	await _wait(26)
	await _shot("07_mode7_height_interference", names)

	# 8 浅水闸门（关闸后推进模拟 2.75 s；先清掉上一模式点击留下的涟漪环）
	_scene.ripple.clear()
	_scene.set_mode(7, false)
	_scene.set_gate(true)
	_scene.shallow_sim.step_n(330)
	await _wait(8)
	await _shot("08_mode8_shallow_gate", names)

	# 9 选型表浮层（底图用综合渲染）
	_scene.set_gate(false)
	_scene.shallow_sim.step_n(200)
	_scene.set_mode(5, false)
	_scene.show_selection = true
	await _wait(14)
	await _shot("09_selection_table", names)

	# 10 参数面板 + 雨（雨丝 + 雨滴涟漪 + 点水涟漪）
	_scene.show_selection = false
	_scene.set_toggle("rain", true)
	_scene.set_param("rain", 0.75)
	_scene.click_at(_scene._nearest_water(Vector2(600, 410)))
	await _wait(46)
	await _shot("10_param_panel_rain", names)

	# 11 河道编辑（改道 + 加宽 + 曲线网格线）
	_scene.set_toggle("rain", false)
	_scene.reset_all(true)
	_scene.set_mode(3, false)
	_scene.set_toggle("grid", true)
	_scene.toggle_edit()
	_scene.set_river_point(3, Vector2(640, 396))
	_scene.set_width_scale(1.22)
	await _wait(16)
	await _shot("11_river_edit", names)

	# 12 综合渲染关闭分层（只留基础水色，便于对照）
	_scene.toggle_edit()
	_scene.reset_all(true)
	_scene.set_mode(5, false)
	_scene.set_toggle("refraction", false)
	_scene.set_toggle("reflection", false)
	_scene.set_toggle("caustics", false)
	_scene.set_toggle("sparkle", false)
	await _wait(24)
	await _shot("12_composite_layers_off", names)

	# 13–16 无 HUD hero 图（H 隐藏 UI；P2-4 效果展示首图）
	_scene.reset_all(true)
	_scene.toggle_ui()
	_scene.set_mode(5, false)
	await _wait(30)
	await _shot("13_hero_composite", names)
	_scene.set_mode(2, false)
	await _wait(24)
	await _shot("14_hero_noise", names)
	_scene.set_mode(6, false)
	_scene.wave_sim.reset()
	_scene.click_at(_scene._nearest_water(Vector2(470, 372)))
	await _wait(12)
	_scene.click_at(_scene._nearest_water(Vector2(590, 418)))
	await _wait(26)
	await _shot("15_hero_height", names)
	_scene.ripple.clear()
	_scene.set_mode(7, false)
	_scene.set_gate(true)
	_scene.shallow_sim.step_n(330)
	await _wait(8)
	await _shot("16_hero_shallow_gate", names)

	# 17 模式 5 速度热图（教学视图：蓝慢 → 红快）
	_scene.toggle_ui()
	_scene.reset_all(true)
	_scene.set_mode(4, false)
	_scene.set_toggle("flow_heat", true)
	await _wait(24)
	await _shot("17_mode5_flow_heatmap", names)

	var ok := true
	for n in names:
		var p: String = "%s/%s.png" % [OUT, n]
		if not FileAccess.file_exists(p):
			ok = false
			printerr("missing ", p)
		else:
			var f := FileAccess.open(p, FileAccess.READ)
			var sz := f.get_length()
			f.close()
			if sz < 20000:
				ok = false
				printerr("too small ", p, " ", sz)
	print("CREEK_WATER_SHOTS_OK count=%d" % names.size() if ok else "CREEK_WATER_SHOTS_FAIL")
	quit(0 if ok else 1)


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
