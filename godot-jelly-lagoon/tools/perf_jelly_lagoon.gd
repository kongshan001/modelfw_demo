extends SceneTree
# 真实 GPU 性能：1280×720 SubViewport / vsync off / 预热 75 帧 + 采样 300 帧。
# 场景：白天全景（UI 开）/ 白天全景（UI 关）/ 果冻特写 / 夜晚全景。
# 用法：godot --path godot-jelly-lagoon --resolution 1280x720 -s tools/perf_jelly_lagoon.gd
# 末行 PERF_JELLY_LAGOON_OK；平均 FPS <30 则 FAIL；写 docs/perf.json。

const SIZE := Vector2i(1280, 720)
const OUT := "res://docs/perf.json"

var _vp: SubViewport
var _scene
var _results: Dictionary = {}

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 0
	call_deferred("_run")

func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = SIZE
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(90)
	print("GPU=", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_video_adapter_vendor())
	print("method=", ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	var loadavg := _loadavg()
	var cases := [
		{"key": "day_overview_ui", "time": 0, "cam": "overview", "ui": true},
		{"key": "day_overview_no_ui", "time": 0, "cam": "overview", "ui": false},
		{"key": "day_jelly_closeup_no_ui", "time": 0, "cam": "jelly", "ui": false},
		{"key": "night_overview_no_ui", "time": 2, "cam": "overview", "ui": false},
	]
	for c in cases:
		_scene.set_time_mode(int(c["time"]), true)
		_scene.set_camera_preset(str(c["cam"]), true)
		if _scene.hud.ui_visible != bool(c["ui"]):
			_scene.hud.toggle_ui()
		await _wait(75)
		var ms: Array[float] = []
		var last: int = Time.get_ticks_usec()
		for i in 300:
			await process_frame
			var now: int = Time.get_ticks_usec()
			ms.append(float(now - last) / 1000.0)
			last = now
		ms.sort()
		var total := 0.0
		for v in ms:
			total += v
		var avg: float = total / float(ms.size())
		var p95: float = ms[int(ms.size() * 0.95)]
		var p99: float = ms[int(ms.size() * 0.99)]
		var mx: float = ms[ms.size() - 1]
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var fps: float = 1000.0 / avg
		_results[c["key"]] = {
			"avg_ms": snappedf(avg, 0.01), "fps": snappedf(fps, 0.1),
			"p95_ms": snappedf(p95, 0.01), "p99_ms": snappedf(p99, 0.01),
			"max_ms": snappedf(mx, 0.01), "dc": dc, "tris": tris,
		}
		print("%s fps=%.1f avg=%.2fms p95=%.2fms p99=%.2fms max=%.2fms dc=%d tris=%d" % [c["key"], fps, avg, p95, p99, mx, dc, tris])
		await _wait(10)
	_scene.set_time_mode(0, true)
	_scene.set_camera_preset("overview", true)
	if not _scene.hud.ui_visible:
		_scene.hud.toggle_ui()
	var report := {
		"gpu": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"size": "1280x720",
		"vsync": "off",
		"warmup_frames": 75,
		"sample_frames": 300,
		"loadavg": loadavg,
		"results": _results,
		"scene_stats": _scene.get_state()["stats"],
		"note": "SubViewport 1280×720，own_world_3d，GL Compatibility；UI 开/关、果冻特写、夜晚 4 档。",
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	var ok := true
	for k in _results.keys():
		if float(_results[k]["fps"]) < 30.0:
			ok = false
	print("PERF_JELLY_LAGOON_OK" if ok else "PERF_JELLY_LAGOON_FAIL")
	quit(0 if ok else 1)

func _loadavg() -> String:
	var out := []
	var code := OS.execute("sysctl", ["-n", "vm.loadavg"], out)
	if code == 0 and out.size() > 0:
		return str(out[0]).strip_edges()
	return "n/a"

func _wait(n: int) -> void:
	for i in n:
		await process_frame
