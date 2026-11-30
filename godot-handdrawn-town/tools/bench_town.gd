extends SceneTree

## 真实 GPU 性能采样：SubViewport 按目标分辨率渲染 5 秒，统计平均 FPS / 1% low / draw calls。
## 用法：godot --path godot-handdrawn-town -s tools/bench_town.gd -- 1280 720 2

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var w := int(args[0]) if args.size() > 0 else 1280
	var h := int(args[1]) if args.size() > 1 else 720
	var msaa := int(args[2]) if args.size() > 2 else 2
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][clampi(msaa, 0, 3)]
	root.add_child(vp)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var scene = load("res://scenes/main.tscn").instantiate()
	vp.add_child(scene)
	await process_frame
	await process_frame
	scene.finish_fade()
	scene.set_ui_visible(false)
	scene.apply_view(0, true)
	scene.set_auto(true)
	for i in 20:
		await process_frame
	var frames := 0
	var elapsed := 0.0
	var frame_times: Array[float] = []
	var start := Time.get_ticks_usec()
	while elapsed < 5.0:
		await process_frame
		frames += 1
		elapsed = float(Time.get_ticks_usec() - start) / 1000000.0
		frame_times.append(elapsed)
	var avg := float(frames) / elapsed
	var fps_values: Array[float] = []
	var prev := 0.0
	for t in frame_times:
		fps_values.append(1.0 / maxf(t - prev, 0.00001))
		prev = t
	fps_values.sort()
	var p1 := fps_values[int(float(fps_values.size()) * 0.01)]
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("BENCH %dx%d msaa=%dx avg_fps=%.1f p1_low=%.1f frames=%d draws=%d prims=%d" % [w, h, 1 << msaa, avg, p1, frames, draws, prims])
	quit(0)
