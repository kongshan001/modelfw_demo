extends SceneTree

# Real-GPU 1280x720 performance probe for Paint Process Lab (T-20261215-006).
# vsync off, Engine.max_fps = 0. Samples each painting stage, single view, and a full
# autoplay run at 4x. Writes docs/perf.json.
# Usage: godot --path godot-paint-process --resolution 1280x720 -s tools/probe_paint_process.gd

const WARM_FRAMES := 12
const SAMPLE_FRAMES := 80
const FULL_MAX_FRAMES := 4000
const STAGE_NAMES_JSON := ["sketch", "lineart", "base", "shade", "detail"]

var scene: Node


func _initialize() -> void:
	_run()


func _loadavg() -> String:
	var out: Array = []
	OS.execute("sysctl", ["-n", "vm.loadavg"], out)
	if out.size() > 0:
		return str(out[0]).strip_edges()
	return ""


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.6).timeout
	scene.pause()

	var segs := {}
	var worst_p95 := 0.0
	var min_avg := 99999.0

	for i in 5:
		var st: PackedFloat64Array = PaintPlan.stage_start_times()
		var start: float = st[i] + PaintPlan.STAGE_DUR[i] * 0.15
		scene.set_view_mode("split")
		scene.set_time(start)
		scene.set_speed_mult(1.0)
		scene.set_stroke_speed(1.0)
		scene.play()
		await _frames(WARM_FRAMES)
		var ms: Array = await _sample(SAMPLE_FRAMES)
		var s: Dictionary = _stats(ms)
		s["draw_calls"] = _dc()
		s["primitives"] = _prims()
		s["start_time"] = snappedf(start, 0.01)
		s["end_time"] = snappedf(scene.time, 0.01)
		segs[STAGE_NAMES_JSON[i]] = s
		worst_p95 = maxf(worst_p95, float(s["p95_ms"]))
		min_avg = minf(min_avg, float(s["avg_fps"]))
		print("PROBE %-8s avg=%6.1f fps  p95=%5.2f ms  dc=%d  t=%.1f..%.1f" % [
			STAGE_NAMES_JSON[i], float(s["avg_fps"]), float(s["p95_ms"]), int(s["draw_calls"]),
			start, float(scene.time)])
		scene.pause()

	# single-scheme view (A) mid-detail
	scene.set_view_mode("A")
	scene.set_time(33.0 + 16.0 * 0.25)
	scene.set_speed_mult(1.0)
	scene.play()
	await _frames(WARM_FRAMES)
	var ms_single: Array = await _sample(SAMPLE_FRAMES)
	var ss: Dictionary = _stats(ms_single)
	ss["draw_calls"] = _dc()
	ss["primitives"] = _prims()
	segs["single_view_A"] = ss
	worst_p95 = maxf(worst_p95, float(ss["p95_ms"]))
	min_avg = minf(min_avg, float(ss["avg_fps"]))
	print("PROBE %-8s avg=%6.1f fps  p95=%5.2f ms  dc=%d" % ["single_A", float(ss["avg_fps"]), float(ss["p95_ms"]), int(ss["draw_calls"])])
	scene.pause()

	# full autoplay: 0 -> 52 s at 4x (~13 s), sample every frame
	scene.set_view_mode("split")
	scene.set_time(0.0)
	scene.set_speed_mult(4.0)
	scene.set_stroke_speed(1.0)
	scene.play()
	var ms_full: Array = []
	var last := Time.get_ticks_usec()
	var frame_count := 0
	var max_dc := 0
	while not scene.finished and frame_count < FULL_MAX_FRAMES:
		await process_frame
		var now := Time.get_ticks_usec()
		if frame_count >= 20:
			ms_full.append(float(now - last) / 1000.0)
		last = now
		frame_count += 1
		if frame_count % 30 == 0:
			max_dc = maxi(max_dc, _dc())
	var sf: Dictionary = _stats(ms_full)
	sf["draw_calls"] = max_dc
	sf["frames"] = frame_count
	sf["finished_time"] = snappedf(scene.time, 0.01)
	segs["full_autoplay_4x"] = sf
	worst_p95 = maxf(worst_p95, float(sf["p95_ms"]))
	min_avg = minf(min_avg, float(sf["avg_fps"]))
	print("PROBE %-8s avg=%6.1f fps  p95=%5.2f ms  dc(max)=%d  frames=%d time=%.1f" % [
		"autoplay", float(sf["avg_fps"]), float(sf["p95_ms"]), max_dc, frame_count, float(scene.time)])
	scene.pause()

	var res := DisplayServer.window_get_size()
	var report := {
		"project": "godot-paint-process",
		"task": "T-20261215-006",
		"engine": Engine.get_version_info()["string"],
		"adapter": str(RenderingServer.get_video_adapter_name()),
		"vendor": str(RenderingServer.get_video_adapter_vendor()),
		"os": OS.get_name(),
		"resolution": "%dx%d" % [res.x, res.y],
		"renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"vsync": "disabled",
		"engine_max_fps": 0,
		"warm_frames": WARM_FRAMES,
		"sample_frames": SAMPLE_FRAMES,
		"loadavg": _loadavg(),
		"timestamp": Time.get_datetime_string_from_system(),
		"strokes": {
			"A_total": int(scene.snapshot_state()["total_a"]),
			"B_total": int(scene.snapshot_state()["total_b"]),
			"triangles_a": int(scene.canvas_a.triangles_total),
			"triangles_b": int(scene.canvas_b.triangles_total),
		},
		"segments": segs,
		"summary": {
			"min_avg_fps": snappedf(min_avg, 0.1),
			"worst_p95_ms": snappedf(worst_p95, 0.01),
			"budget": "avg >= 30 fps, p95 <= 33.3 ms (Intel HD Graphics 6000, 1280x720)",
			"pass": min_avg >= 30.0 and worst_p95 <= 33.35 and bool(sf["finished_time"] >= 51.9),
		},
	}
	var f := FileAccess.open("res://docs/perf.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	else:
		printerr("could not write docs/perf.json")

	if bool(report["summary"]["pass"]):
		print("PAINT_PROCESS_PROBE_OK min_avg_fps=%.1f worst_p95=%.2fms" % [min_avg, worst_p95])
		quit(0)
	else:
		printerr("PAINT_PROCESS_PROBE_FAIL min_avg_fps=%.1f worst_p95=%.2fms" % [min_avg, worst_p95])
		quit(1)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _sample(n: int) -> Array:
	var ms: Array = []
	var last := Time.get_ticks_usec()
	for i in n:
		await process_frame
		var now := Time.get_ticks_usec()
		ms.append(float(now - last) / 1000.0)
		last = now
	return ms


func _stats(ms: Array) -> Dictionary:
	var sorted: Array = ms.duplicate()
	sorted.sort()
	var n := sorted.size()
	if n == 0:
		return {"avg_fps": 0.0, "avg_ms": 0.0, "p95_ms": 0.0, "p99_ms": 0.0, "min_fps": 0.0, "max_ms": 0.0}
	var total := 0.0
	for v in sorted:
		total += float(v)
	var avg_ms: float = total / float(n)
	var p95: float = float(sorted[mini(n - 1, int(ceil(float(n) * 0.95)) - 1)])
	var p99: float = float(sorted[mini(n - 1, int(ceil(float(n) * 0.99)) - 1)])
	var max_ms: float = float(sorted[n - 1])
	return {
		"avg_fps": snappedf(1000.0 / avg_ms, 0.1),
		"avg_ms": snappedf(avg_ms, 0.01),
		"p95_ms": snappedf(p95, 0.01),
		"p99_ms": snappedf(p99, 0.01),
		"min_fps": snappedf(1000.0 / max_ms, 0.1),
		"max_ms": snappedf(max_ms, 0.01),
	}


func _dc() -> int:
	return int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))


func _prims() -> int:
	return int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
