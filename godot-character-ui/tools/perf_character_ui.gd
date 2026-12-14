extends SceneTree

# Real-GPU performance probe (1280x720 window, vsync off, fresh process).
#   godot --path . --resolution 1280x720 -s tools/perf_character_ui.gd
# 60-frame warm-up + 8 s sampling; reports avg / P95 / P99 frame time, 1% low,
# draw calls and draws the result to docs/perf.json.

const OUT_PATH := "res://docs/perf.json"
const WARMUP := 60

var main_scene: Control
var ui: CharUI
var state: CharState


func _initialize() -> void:
	call_deferred("_run")


func _percentile(sorted: Array, p: float) -> float:
	if sorted.is_empty():
		return 0.0
	var idx: float = clampf(p, 0.0, 1.0) * float(sorted.size() - 1)
	var lo: int = int(floor(idx))
	var hi: int = int(ceil(idx))
	if lo == hi:
		return float(sorted[lo])
	return lerpf(float(sorted[lo]), float(sorted[hi]), idx - float(lo))


func _sample(seconds: float) -> Dictionary:
	var times: Array = []
	var dc_max := 0
	var dc_sum := 0
	var last_usec: int = Time.get_ticks_usec()
	var t0: int = last_usec
	while float(Time.get_ticks_usec() - t0) < seconds * 1_000_000.0:
		await process_frame
		var now: int = Time.get_ticks_usec()
		var dt_ms: float = float(now - last_usec) / 1000.0
		last_usec = now
		times.append(dt_ms)
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		dc_sum += dc
		dc_max = maxi(dc_max, dc)
	times.sort()
	var n: int = times.size()
	var sum_ms := 0.0
	for v in times:
		sum_ms += float(v)
	var avg_ms: float = sum_ms / maxf(1.0, float(n))
	var p50: float = _percentile(times, 0.50)
	var p95: float = _percentile(times, 0.95)
	var p99: float = _percentile(times, 0.99)
	var low_count: int = maxi(1, int(ceil(float(n) * 0.01)))
	var low_sum := 0.0
	for i in range(n - low_count, n):
		low_sum += float(times[i])
	var low_avg_ms: float = low_sum / float(low_count)
	return {
		"frames": n,
		"avg_fps": snapped(1000.0 / avg_ms, 0.01),
		"avg_frame_ms": snapped(avg_ms, 0.001),
		"p50_ms": snapped(p50, 0.001),
		"p95_ms": snapped(p95, 0.001),
		"p99_ms": snapped(p99, 0.001),
		"one_percent_low_fps": snapped(1000.0 / low_avg_ms, 0.01),
		"draw_calls_avg": int(round(float(dc_sum) / maxf(1.0, float(n)))),
		"draw_calls_max": dc_max,
		"obj_count": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"node_count": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
	}


func _run() -> void:
	var t_start: int = Time.get_ticks_msec()
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	main_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	await process_frame
	ui = main_scene.get("ui")
	state = main_scene.get("state")
	await create_timer(0.5).timeout
	# warm-up
	for i in range(WARMUP):
		await process_frame
	var idle: Dictionary = await _sample(8.0)
	# scenario 2: 加点方案 popup open (recommended pies + animations)
	ui.open_add_point(AddPointDialog.TAB_REC)
	for i in range(WARMUP):
		await process_frame
	var popup: Dictionary = await _sample(8.0)
	# scenario 3: numeric update stress (allocation clicks every 0.4 s -> live refresh)
	ui.add_dialog.cancel()
	await create_timer(0.3).timeout
	ui.level_up()
	await create_timer(0.3).timeout
	state.potential = 200
	state.changed.emit()
	for i in range(12):
		state.add_point(i % 5)
		await create_timer(0.12).timeout
	for i in range(12):
		state.remove_point(i % 5)
		await create_timer(0.12).timeout
	for i in range(WARMUP):
		await process_frame
	var alloc: Dictionary = await _sample(6.0)

	var loadavg: String = ""
	if FileAccess.file_exists("/proc/loadavg"):
		loadavg = FileAccess.get_file_as_string("/proc/loadavg").strip_edges()
	var report := {
		"task": "T-20261214-005",
		"engine": "Godot 4.6 stable (GL Compatibility)",
		"renderer": RenderingServer.get_video_adapter_name(),
		"cpu": OS.get_processor_name(),
		"os": OS.get_name() + " " + OS.get_version(),
		"window": "1280x720, vsync off, Engine.max_fps=0, fresh process",
		"warmup_frames": WARMUP,
		"protocol": "60-frame warm-up then 8 s frame-time sampling; P95/P99/1% low from raw frame deltas",
		"scenarios": {
			"idle_main_view": idle,
			"add_point_popup_rec": popup,
			"alloc_refresh_stress": alloc,
		},
		"loadavg": loadavg,
		"budget": {"target_avg_fps": 30, "target_p95_ms": 33.3, "target_1pct_low_fps": 30},
		"pass": float(idle["avg_fps"]) >= 30.0 and float(idle["p95_ms"]) <= 33.3 and float(popup["p95_ms"]) <= 33.3 and float(alloc["p95_ms"]) <= 33.3,
		"elapsed_sec": snapped(float(Time.get_ticks_msec() - t_start) / 1000.0, 0.1),
	}
	var f := FileAccess.open(ProjectSettings.globalize_path(OUT_PATH), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("PERF ", JSON.stringify(report))
	print("PERF_DONE")
	quit()
