extends SceneTree

# Real-GPU 1280x720 performance probe. vsync off, 30 warm frames, 180
# measured frames for each source mode. Writes docs/perf.json.

const WARM_FRAMES := 30
const MEASURE_FRAMES := 180

var scene


func _initialize() -> void:
	_run()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await create_timer(1.1).timeout
	scene.set_auto(false)
	scene.set_ui_visible(true)
	scene.set_fish_frozen(false)

	var blender := await _measure(0)
	var proc := await _measure(1)
	var res := DisplayServer.window_get_size()
	var dc := int(RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var adapter := str(RenderingServer.get_video_adapter_name())
	var loadavg := _loadavg()

	var report := {
		"engine": Engine.get_version_info()["string"],
		"renderer": adapter,
		"resolution": "%dx%d" % [res.x, res.y],
		"vsync": "disabled",
		"warm_frames": WARM_FRAMES,
		"measure_frames": MEASURE_FRAMES,
		"draw_calls": dc,
		"loadavg": loadavg,
		"modes": {"blender": blender, "procedural": proc},
	}
	var f := FileAccess.open("res://docs/perf.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()

	print("FX_LAB_PROBE blender_fps=%.1f blender_p95=%.2fms proc_fps=%.1f proc_p95=%.2fms dc=%d res=%dx%d" % [
		blender["fps"], blender["p95_ms"], proc["fps"], proc["p95_ms"],
		dc, res.x, res.y])
	var ok: bool = float(blender["fps"]) >= 30.0 and float(proc["fps"]) >= 30.0 \
		and float(blender["p95_ms"]) <= 33.35 and float(proc["p95_ms"]) <= 33.35
	if ok:
		print("FX_LAB_PROBE_OK")
		quit(0)
	else:
		printerr("FX_LAB_PROBE_FAIL (need avg>=30fps and p95<=33.35ms)")
		quit(1)


func _measure(source: int) -> Dictionary:
	scene.set_source(source)
	scene.reset_params()
	scene.set_camera_preset(0, true)
	scene.trigger_ring()
	scene.trigger_slash()
	await _frames(WARM_FRAMES)
	var times: Array[float] = []
	var prev := Time.get_ticks_usec()
	for i in MEASURE_FRAMES:
		if i % 20 == 0:
			scene.trigger_slash()
		if i % 60 == 0:
			scene.trigger_ring()
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - prev) / 1000.0)
		prev = now
	times.sort()
	var total := 0.0
	for t in times:
		total += t
	var mean_ms := total / float(times.size())
	var p95 := times[int(ceil(0.95 * float(times.size()))) - 1]
	var p99 := times[int(ceil(0.99 * float(times.size()))) - 1]
	var min_fps := 1000.0 / maxf(times[times.size() - 1], 0.001)
	return {
		"fps": 1000.0 / maxf(mean_ms, 0.001),
		"mean_ms": mean_ms,
		"p95_ms": p95,
		"p99_ms": p99,
		"min_fps": min_fps,
		"samples": times.size(),
	}


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _loadavg() -> String:
	if OS.get_name() != "macOS":
		return ""
	var out: Array = []
	var code := OS.execute("sysctl", ["-n", "vm.loadavg"], out)
	if code == 0 and out.size() > 0:
		return str(out[0]).strip_edges()
	return ""
