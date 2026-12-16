extends SceneTree
# 《眠岳脊行》真实 GPU 性能：1280×720 SubViewport / GL Compatibility / vsync off /
# 预热 60 帧 + 采样 300 帧；报 avg / P95 / P99 / 1% low / dc / tris / loadavg。
# 用例：r02 的 follow / fire / ribs / ledge + r01_follow（迭代前参考，不计入通过线）。
# 用法：godot --path godot-giant-back-trial --resolution 1280x720 -s tools/perf_giant_back.gd
# 写 docs/perf.json；末行 PERF_GIANT_BACK_OK / PERF_GIANT_BACK_FAIL。

const SIZE := Vector2i(1280, 720)
const OUT := "res://docs/perf.json"
const WARMUP := 60
const SAMPLES := 300
const MIN_AVG_FPS := 30.0
const MAX_P95_MS := 33.3

var _vp: SubViewport
var _scene
var _results: Dictionary = {}


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 0
	call_deferred("_run")


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _loadavg() -> String:
	var out := []
	var code := OS.execute("sysctl", ["-n", "vm.loadavg"], out)
	if code == 0 and out.size() > 0:
		return str(out[0]).strip_edges()
	return "n/a"


func _place(x: float, z: float) -> void:
	_scene.player.reset_to(Vector3(x, 0.2, z))
	await _wait(20)


func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = SIZE
	_vp.size_2d_override_stretch = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(30)
	_scene.set_ui_visible(true)
	var loadavg: String = _loadavg()
	print("GPU=", RenderingServer.get_video_adapter_name(), " vendor=", RenderingServer.get_video_adapter_vendor())
	print("method=", str(ProjectSettings.get_setting("rendering/renderer/rendering_method")), " loadavg=", loadavg)

	var cases: Array = [
		{"key": "r02_follow", "iter": 2, "cam": "follow", "px": 0.45, "pz": 5.85, "required": true},
		{"key": "r02_fire", "iter": 2, "cam": "fire", "px": 0.45, "pz": 5.85, "required": true},
		{"key": "r02_ribs", "iter": 2, "cam": "ribs", "px": 0.05, "pz": -7.0, "required": true},
		{"key": "r02_ledge", "iter": 2, "cam": "ledge", "px": 0.45, "pz": -9.3, "required": true},
		{"key": "r01_follow", "iter": 1, "cam": "follow", "px": 0.45, "pz": 5.85, "required": false},
	]
	for c in cases:
		_scene.apply_iteration(int(c["iter"]))
		await _place(float(c["px"]), float(c["pz"]))
		_scene.set_camera(str(c["cam"]), true)
		await _wait(WARMUP)
		var ms: Array[float] = []
		var last: int = Time.get_ticks_usec()
		for i in SAMPLES:
			await process_frame
			var now: int = Time.get_ticks_usec()
			ms.append(float(now - last) / 1000.0)
			last = now
		ms.sort()
		var total := 0.0
		for v in ms:
			total += v
		var avg: float = total / float(ms.size())
		var p95: float = ms[clampi(int(float(ms.size()) * 0.95), 0, ms.size() - 1)]
		var p99: float = ms[clampi(int(float(ms.size()) * 0.99), 0, ms.size() - 1)]
		var low1: float = ms[clampi(int(float(ms.size()) * 0.99), 0, ms.size() - 1)]
		var mx: float = ms[ms.size() - 1]
		var fps: float = 1000.0 / avg
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var objs: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		_results[c["key"]] = {
			"iteration": int(c["iter"]), "camera": str(c["cam"]),
			"avg_ms": snappedf(avg, 0.01), "fps": snappedf(fps, 0.1),
			"p95_ms": snappedf(p95, 0.01), "p99_ms": snappedf(p99, 0.01),
			"max_ms": snappedf(mx, 0.01), "dc": dc, "tris": tris, "objects": objs,
			"required": bool(c["required"]),
		}
		print("%s fps=%.1f avg=%.2fms p95=%.2fms p99=%.2fms max=%.2fms dc=%d tris=%d objs=%d" % [
			c["key"], fps, avg, p95, p99, mx, dc, tris, objs])
		await _wait(10)

	var report := {
		"engine": str(Engine.get_version_info()["string"]),
		"gpu": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"size": "1280x720",
		"viewport": "SubViewport 1280x720 (own_world_3d)",
		"vsync": "off",
		"engine_max_fps": 0,
		"warmup_frames": WARMUP,
		"sample_frames": SAMPLES,
		"loadavg": loadavg,
		"thresholds": {"min_avg_fps": MIN_AVG_FPS, "max_p95_ms": MAX_P95_MS},
		"results": _results,
		"note": "Godot 4.6 GL Compatibility / Intel HD 6000；vsync off；SubViewport 1280×720（含 HUD 与后处理层）。r01_follow 为迭代前参考，不计入通过线。截图里的瞬时 FPS 不作为性能依据。",
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	else:
		printerr("cannot write ", OUT)

	var ok := true
	for k in _results.keys():
		var r: Dictionary = _results[k]
		if not bool(r["required"]):
			continue
		if float(r["fps"]) < MIN_AVG_FPS or float(r["p95_ms"]) > MAX_P95_MS:
			ok = false
			printerr("below threshold: ", k, " fps=", r["fps"], " p95=", r["p95_ms"])
	print("PERF_GIANT_BACK_OK" if ok else "PERF_GIANT_BACK_FAIL")
	quit(0 if ok else 1)
