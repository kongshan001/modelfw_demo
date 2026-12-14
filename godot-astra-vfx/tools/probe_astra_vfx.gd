extends SceneTree

# Real-GPU 1280x720 performance probe. vsync off, Engine.max_fps = 0.
# For every effect (looping preview): 15 warm frames + 75 measured frames;
# then 240 frames of auto-play across all effects. Writes docs/perf.json.
# Usage: godot --path godot-astra-vfx --resolution 1280x720 -s tools/probe_astra_vfx.gd

const C := preload("res://scripts/fx_catalog.gd")
const WARM_FRAMES := 15
const MEASURE_FRAMES := 75
const OVERALL_FRAMES := 240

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
	await create_timer(1.0).timeout
	scene.set_auto(false)
	scene.set_loop_preview(true)

	var results := {}
	var worst_p95 := 0.0
	var min_fps := 9999.0
	for i in C.count():
		var e: Dictionary = C.EFFECTS[i]
		scene.select_effect(i, true)
		await _frames(WARM_FRAMES)
		var ms := await _sample(MEASURE_FRAMES)
		var st: Dictionary = _stats(ms)
		st["draw_calls"] = int(RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		st["process_primitives"] = int(RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		results[str(e["id"])] = st
		worst_p95 = maxf(worst_p95, float(st["p95_ms"]))
		min_fps = minf(min_fps, float(st["avg_fps"]))
		print("PROBE %02d %-18s avg=%5.1f fps  p95=%5.2f ms  min=%5.1f fps  dc=%d" % [
			i + 1, str(e["id"]), float(st["avg_fps"]), float(st["p95_ms"]),
			float(st["min_fps"]), int(st["draw_calls"])])

	# overall auto-play sample (cycles all 17 entries)
	scene.set_loop_preview(false)
	scene.set_auto(true)
	scene.select_effect(0, true)
	await _frames(20)
	var ms_all := await _sample(OVERALL_FRAMES)
	var st_all := _stats(ms_all)
	st_all["draw_calls"] = int(RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	scene.set_auto(false)
	scene.stop_current()

	var res := DisplayServer.window_get_size()
	var report := {
		"project": "godot-astra-vfx",
		"task": "T-20261215-001",
		"engine": Engine.get_version_info()["string"],
		"adapter": str(RenderingServer.get_video_adapter_name()),
		"vendor": str(RenderingServer.get_video_adapter_vendor()),
		"os": OS.get_name(),
		"resolution": "%dx%d" % [res.x, res.y],
		"renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"vsync": "disabled",
		"engine_max_fps": 0,
		"warm_frames_per_effect": WARM_FRAMES,
		"measure_frames_per_effect": MEASURE_FRAMES,
		"overall_frames": OVERALL_FRAMES,
		"loadavg": _loadavg(),
		"timestamp": Time.get_datetime_string_from_system(),
		"summary": {
			"min_avg_fps": snappedf(min_fps, 0.1),
			"worst_p95_ms": snappedf(worst_p95, 0.01),
			"max_draw_calls": int(RenderingServer.get_rendering_info(
				RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		},
		"overall_autoplay": st_all,
		"effects": results,
	}
	var f := FileAccess.open("res://docs/perf.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	else:
		printerr("could not write docs/perf.json")

	print("PROBE overall avg=%.1f fps p95=%.2f ms dc=%d" % [
		float(st_all["avg_fps"]), float(st_all["p95_ms"]), int(st_all["draw_calls"])])
	var ok: bool = min_fps >= 30.0 and worst_p95 <= 33.35 and float(st_all["avg_fps"]) >= 30.0
	if ok:
		print("ASTRA_VFX_PROBE_OK min_avg_fps=%.1f worst_p95=%.2fms overall=%.1f" % [
			min_fps, worst_p95, float(st_all["avg_fps"])])
		quit(0)
	else:
		printerr("ASTRA_VFX_PROBE_FAIL min_avg_fps=%.1f worst_p95=%.2fms overall=%.1f" % [
			min_fps, worst_p95, float(st_all["avg_fps"])])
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
	var sorted := ms.duplicate()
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
