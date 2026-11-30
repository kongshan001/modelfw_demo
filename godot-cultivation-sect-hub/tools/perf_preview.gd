extends SceneTree
## Real-GPU perf snapshot of the art preview (not a QA gate; T-009 owns perf).
## Run: godot --path godot-cultivation-sect-hub -s tools/perf_preview.gd

const PreviewScene = preload("res://scenes/preview.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("GPU ", RenderingServer.get_video_adapter_name())
	for spec in [[Vector2i(720, 1600), "720x1600"], [Vector2i(1080, 2400), "1080x2400"]]:
		var size: Vector2i = spec[0]
		var sv := SubViewport.new()
		sv.size = size
		if size != Vector2i(1080, 2400):
			sv.size_2d_override = Vector2i(1080, 2400)
			sv.size_2d_override_stretch = true
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(sv)
		var p = PreviewScene.instantiate()
		sv.add_child(p)
		for i in 8:
			await process_frame
		var frames := 0
		var elapsed := 0.0
		var last := Time.get_ticks_usec()
		var dts: Array[float] = []
		var t0 := Time.get_ticks_usec()
		while elapsed < 6.0:
			await process_frame
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			dts.append(float(now - last) / 1000.0)
			last = now
			frames += 1
			elapsed = float(now - t0) / 1000000.0
		dts.sort()
		var avg := 0.0
		for dt in dts:
			avg += dt
		avg /= max(1, dts.size())
		var p95: float = dts[int(dts.size() * 0.95)] if dts.size() > 0 else 0.0
		print("PERF %s avg_fps=%.1f avg_frame=%.2fms p95=%.2fms min_fps=%.1f draw_calls=%d frames=%d" % [
			spec[1], 1000.0 / max(0.001, avg), avg, p95,
			1000.0 / max(0.001, dts[dts.size() - 1] if dts.size() > 0 else 0.001),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			frames])
		p.queue_free()
		await process_frame
		sv.queue_free()
		await process_frame
	quit(0)
