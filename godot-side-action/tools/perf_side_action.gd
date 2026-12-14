extends SceneTree

# 真实 GPU 性能探针（1280×720，vsync off，Engine.max_fps = 0）：
#   idle（静置待机） + autoplay（自动演示实战，60 帧预热 + 8 秒采样）。
# 采样口径：关闭引擎 physics_process，逐帧固定步 game.advance(1/60) + 真实 GPU 渲染（避免
#   physics_jitter_fix 在无 vsync 时人为拉长帧间隔）；每个 await process_frame 记录真实帧时间。
# 写 docs/perf.json；打印 SIDE_ACTION_PERF_OK ...
# 用法：godot --path godot-side-action --resolution 1280x720 -s tools/perf_side_action.gd

const WARM_FRAMES := 60
const SAMPLE_SECONDS := 8.0

var game: SideGame
var _last_us: int = 0


func _initialize() -> void:
	_run()


func _loadavg() -> String:
	var out: Array = []
	OS.execute("sysctl", ["-n", "vm.loadavg"], out)
	if out.size() > 0:
		return str(out[0]).strip_edges()
	return ""


func _frame() -> float:
	game.advance(1.0 / 60.0)
	await process_frame
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _last_us) / 1000.0
	_last_us = now
	return ms


func _sample(seconds: float) -> Dictionary:
	var ms_list: Array[float] = []
	var start: int = Time.get_ticks_usec()
	_last_us = start
	while float(Time.get_ticks_usec() - start) / 1000000.0 < seconds:
		var ms: float = await _frame()
		ms_list.append(ms)
	var n: int = ms_list.size()
	if n == 0:
		return {"frames": 0}
	var total: float = 0.0
	for v in ms_list:
		total += v
	var avg_ms: float = total / float(n)
	var sorted: Array[float] = ms_list.duplicate()
	sorted.sort()
	var p50: float = sorted[clampi(int(float(n) * 0.50), 0, n - 1)]
	var p95: float = sorted[clampi(int(float(n) * 0.95), 0, n - 1)]
	var p99: float = sorted[clampi(int(float(n) * 0.99), 0, n - 1)]
	var worst: float = sorted[n - 1]
	var low_count: int = maxi(1, int(float(n) * 0.01))
	var low_sum: float = 0.0
	for i in range(low_count):
		low_sum += sorted[n - 1 - i]
	var low_avg: float = low_sum / float(low_count)
	return {
		"frames": n,
		"seconds": snappedf(float(Time.get_ticks_usec() - start) / 1000000.0, 0.01),
		"avg_fps": snappedf(1000.0 / avg_ms, 0.1),
		"avg_ms": snappedf(avg_ms, 0.01),
		"p50_ms": snappedf(p50, 0.01),
		"p95_ms": snappedf(p95, 0.01),
		"p99_ms": snappedf(p99, 0.01),
		"max_ms": snappedf(worst, 0.01),
		"min_fps": snappedf(1000.0 / worst, 0.1),
		"low1_ms": snappedf(low_avg, 0.01),
		"low1_fps": snappedf(1000.0 / low_avg, 0.1),
		"draw_calls": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		"process_objects": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)),
		"process_primitives": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)),
	}


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game = load("res://scenes/main.tscn").instantiate() as SideGame
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.set_autopilot(false)
	game.capture_mode = true
	await _warm(WARM_FRAMES)
	var idle: Dictionary = await _sample(3.0)
	print("PERF idle avg=%.1f fps p95=%.2f ms dc=%d" % [idle["avg_fps"], idle["p95_ms"], idle["draw_calls"]])

	game.reset_stage()
	game.capture_mode = true
	game.set_autopilot(true)
	await _warm(WARM_FRAMES)
	var battle: Dictionary = await _sample(SAMPLE_SECONDS)
	print("PERF autoplay avg=%.1f fps p95=%.2f ms p99=%.2f ms 1%%low=%.1f fps dc=%d objects=%d primitives=%d kills=%d hits=%d" % [
		battle["avg_fps"], battle["p95_ms"], battle["p99_ms"], battle["low1_fps"],
		battle["draw_calls"], battle["process_objects"], battle["process_primitives"],
		game.kills, game.hits_landed])

	var res: Vector2i = DisplayServer.window_get_size()
	var report := {
		"project": "godot-side-action",
		"task": "T-20261215-003",
		"engine": str(Engine.get_version_info()["string"]),
		"adapter": str(RenderingServer.get_video_adapter_name()),
		"vendor": str(RenderingServer.get_video_adapter_vendor()),
		"os": OS.get_name(),
		"resolution": "%dx%d" % [res.x, res.y],
		"renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"vsync": "disabled",
		"engine_max_fps": 0,
		"warm_frames": WARM_FRAMES,
		"sample_seconds": SAMPLE_SECONDS,
		"method": "fixed-step 60Hz game.advance + real GPU render; engine physics_process off; vsync off; max_fps 0",
		"loadavg": _loadavg(),
		"timestamp": Time.get_datetime_string_from_system(),
		"summary": {
			"idle_avg_fps": idle["avg_fps"],
			"idle_p95_ms": idle["p95_ms"],
			"autoplay_avg_fps": battle["avg_fps"],
			"autoplay_p95_ms": battle["p95_ms"],
			"autoplay_p99_ms": battle["p99_ms"],
			"autoplay_min_fps": battle["min_fps"],
			"autoplay_low1_fps": battle["low1_fps"],
			"max_draw_calls": maxi(int(idle["draw_calls"]), int(battle["draw_calls"])),
			"target_fps": 30,
			"pass": float(battle["avg_fps"]) >= 30.0 and float(battle["p95_ms"]) <= 33.33,
		},
		"idle": idle,
		"autoplay": battle,
	}
	var f := FileAccess.open("res://docs/perf.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	else:
		printerr("could not write docs/perf.json")

	var ok: bool = float(battle["avg_fps"]) >= 30.0 and float(battle["p95_ms"]) <= 33.33
	if ok:
		print("SIDE_ACTION_PERF_OK autoplay_avg=%.1f p95=%.2fms idle_avg=%.1f" % [battle["avg_fps"], battle["p95_ms"], idle["avg_fps"]])
		quit(0)
	else:
		printerr("SIDE_ACTION_PERF_FAIL autoplay_avg=%.1f p95=%.2fms" % [battle["avg_fps"], battle["p95_ms"]])
		quit(1)


func _warm(n: int) -> void:
	for _i in range(n):
		game.advance(1.0 / 60.0)
		await process_frame
