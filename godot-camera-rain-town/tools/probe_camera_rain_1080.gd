extends SceneTree

# 真实 GPU 性能探针（1920×1080 离屏，HUD 1.5×，关闭 VSync）。
# 用法：godot --path godot-camera-rain-town -s tools/probe_camera_rain_1080.gd

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_2d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	var scene = load("res://scenes/main.tscn").instantiate()
	vp.add_child(scene)
	await process_frame
	await process_frame
	scene.get_node("HUD").scale = Vector2(1.5, 1.5)
	scene.set_ui_visible(true)
	scene.set_rain_on(true)
	scene.set_wet_level(1.0)
	await create_timer(2.0).timeout
	var t0 := Time.get_ticks_usec()
	var frames := 300
	for i in frames:
		await process_frame
	var elapsed := (Time.get_ticks_usec() - t0) / 1000000.0
	print("CAMERA_RAIN_PROBE_1080_OK size=1920x1080 fps=%.1f drawcalls=%d drops=%d hud_fps=%d" % [
		frames / elapsed, scene.get_draw_calls(),
		scene.get_rain_field().get_active_count(), scene.get_fps()])
	quit(0)
