extends SceneTree

# 真实 GPU 性能探针（1280×720 原生窗口，关闭 VSync）：
# 默认 800 密度 + HUD，测 300 帧平均 FPS 与 draw calls。
# 用法：godot --path godot-camera-rain-town --resolution 1280x720 -s tools/probe_camera_rain.gd

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	scene.set_ui_visible(true)
	scene.set_rain_on(true)
	scene.set_wet_level(1.0)
	await create_timer(2.0).timeout
	var t0 := Time.get_ticks_usec()
	var frames := 300
	for i in frames:
		await process_frame
	var elapsed := (Time.get_ticks_usec() - t0) / 1000000.0
	print("CAMERA_RAIN_PROBE_OK size=1280x720 fps=%.1f drawcalls=%d drops=%d hud_fps=%d" % [
		frames / elapsed, scene.get_draw_calls(),
		scene.get_rain_field().get_active_count(), scene.get_fps()])
	quit(0)
