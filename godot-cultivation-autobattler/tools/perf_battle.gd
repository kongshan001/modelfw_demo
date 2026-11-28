extends SceneTree
## Real-GPU offscreen performance probe (no headless): renders the live boss fight
## at 720x1600 and 1080x2400 through SubViewport 2D override (canvas_items stretch).
## Run: godot --path godot-cultivation-autobattler -s tools/perf_battle.gd
## Reports avg FPS, p95 frame time, min FPS and draw calls; PERF_OK at the end.

const BattleScene = preload("res://scenes/battle.tscn")

var views: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run_suite(size: Vector2i, seconds: float) -> Dictionary:
	var sv := SubViewport.new()
	sv.size = size
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	if size != Vector2i(1080, 2400):
		sv.size_2d_override = Vector2i(1080, 2400)
		sv.size_2d_override_stretch = true
	root.add_child(sv)
	var b = BattleScene.instantiate()
	sv.add_child(b)
	views.append({"sv": sv, "b": b})
	for i in 4:
		await process_frame
	b.set_capture_mode(true)
	b.debug_start(77101)
	b.sim.set_auto(true)
	b.sim.set_trust(false)
	b.sim.set_speed(1.0)
	b._refresh_ui()
	b.debug_advance(55.0, 1.0 / 10.0)
	for i in 60:
		b.advance_capture(1.0 / 60.0)
		await process_frame
	var frames: Array = []
	var draw_calls: Array = []
	var last := Time.get_ticks_usec()
	var start := last
	while true:
		b.advance_capture(1.0 / 60.0)
		await process_frame
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frames.append(float(now - last) / 1000.0)
		last = now
		draw_calls.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
		if float(now - start) / 1000000.0 >= seconds:
			break
	var total := float(Time.get_ticks_usec() - start) / 1000000.0
	var avg_fps := float(frames.size()) / maxf(0.001, total)
	frames.sort()
	var p95 := float(frames[int(frames.size() * 0.95)]) if not frames.is_empty() else 0.0
	var min_fps := 1000.0 / maxf(0.001, float(frames[frames.size() - 1]))
	var dc_avg := 0.0
	var dc_max := 0
	for d in draw_calls:
		dc_avg += float(d)
		dc_max = maxi(dc_max, int(d))
	dc_avg /= maxf(1.0, float(draw_calls.size()))
	return {
		"size": size, "frames": frames.size(), "seconds": total,
		"avg_fps": avg_fps, "p95_ms": p95, "min_fps": min_fps,
		"draw_calls_avg": dc_avg, "draw_calls_max": dc_max,
	}


func _free_view(v: Dictionary) -> void:
	(v["b"] as Node).queue_free()
	(v["sv"] as Node).queue_free()
	await process_frame


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var r720: Dictionary = await _run_suite(Vector2i(720, 1600), 8.0)
	print("PERF 720x1600 frames=%d avg_fps=%.1f p95_ms=%.2f min_fps=%.1f dc_avg=%.1f dc_max=%d" % [
		int(r720["frames"]), float(r720["avg_fps"]), float(r720["p95_ms"]), float(r720["min_fps"]),
		float(r720["draw_calls_avg"]), int(r720["draw_calls_max"])])
	await _free_view(views[0])
	var r1080: Dictionary = await _run_suite(Vector2i(1080, 2400), 8.0)
	print("PERF 1080x2400 frames=%d avg_fps=%.1f p95_ms=%.2f min_fps=%.1f dc_avg=%.1f dc_max=%d" % [
		int(r1080["frames"]), float(r1080["avg_fps"]), float(r1080["p95_ms"]), float(r1080["min_fps"]),
		float(r1080["draw_calls_avg"]), int(r1080["draw_calls_max"])])
	await _free_view(views[1])
	print("PERF_FPS_720=%.1f" % float(r720["avg_fps"]))
	print("PERF_OK")
	quit(0)
