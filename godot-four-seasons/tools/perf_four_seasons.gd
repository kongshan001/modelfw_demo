extends SceneTree
# 真实 GPU 性能：1280×720 SubViewport / vsync off / 预热 75 + 采样 300 帧 × 4 个代表状态（UI 可见）。
# 用法：godot --path godot-four-seasons --resolution 1280x720 -s tools/perf_four_seasons.gd
# 写 docs/perf.json；末行 PERF_FOUR_SEASONS_OK。要求每个状态 avg FPS >= 30 且 P95 <= 33.33 ms。

const SIZE := Vector2i(1280, 720)
const OUT := "res://docs/perf.json"
const STATES := [
	{"key": "spring_noon_clear", "season": 0, "tod": "noon", "weather": 0, "label": "春·正午·晴（花瓣）"},
	{"key": "summer_noon_rain", "season": 1, "tod": "noon", "weather": 1, "label": "夏·正午·雨（雨丝+涟漪+闪电）"},
	{"key": "autumn_dusk_wind", "season": 2, "tod": "dusk", "weather": 3, "label": "秋·黄昏·风（落叶+石灯）"},
	{"key": "winter_night_snow", "season": 3, "tod": "night", "weather": 2, "label": "冬·夜晚·雪（雪粒子+星空+灯火）"},
]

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
	await _wait(45)
	print("GPU=", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_video_adapter_vendor())
	print("method=", ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	var loadavg: String = OS.get_environment("CC_LOADAVG")
	if loadavg == "":
		loadavg = "n/a"
	for st in STATES:
		_scene.debug_apply(int(st["season"]), str(st["tod"]), int(st["weather"]),
			{"ui": true, "toast_off": true, "char_pos": Vector2(3.6, 8.0), "char_yaw": -0.1})
		await _wait(75)
		var ms: Array[float] = []
		var last: int = Time.get_ticks_usec()
		for i in 300:
			await process_frame
			var now: int = Time.get_ticks_usec()
			ms.append(float(now - last) / 1000.0)
			last = now
		ms.sort()
		var total: float = 0.0
		for v in ms:
			total += v
		var avg: float = total / float(ms.size())
		var p50: float = ms[int(ms.size() * 0.50)]
		var p95: float = ms[int(ms.size() * 0.95)]
		var p99: float = ms[int(ms.size() * 0.99)]
		var max_v: float = ms[ms.size() - 1]
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var fps: float = 1000.0 / avg
		_results[str(st["key"])] = {
			"label": str(st["label"]),
			"fps": snappedf(fps, 0.1), "avg_ms": snappedf(avg, 0.01), "p50_ms": snappedf(p50, 0.01),
			"p95_ms": snappedf(p95, 0.01), "p99_ms": snappedf(p99, 0.01), "max_ms": snappedf(max_v, 0.01),
			"dc": dc, "tris": tris,
		}
		print("%s fps=%.1f avg=%.2fms p50=%.2f p95=%.2fms p99=%.2fms max=%.2fms dc=%d tris=%d" % [
			str(st["key"]), fps, avg, p50, p95, p99, max_v, dc, tris])
		await _wait(10)
	var report := {
		"gpu": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"size": "1280x720", "vsync": "off", "warmup_frames": 75, "sample_frames": 300,
		"loadavg": loadavg,
		"state": "4 representative states, UI visible, character (CC0 KayKit Rogue fallback) at spawn, auto cycle paused",
		"results": _results,
		"note": "SubViewport 1280x720；截图工具的 fps 读数来自 fixed-fps 写盘，不是性能结论。",
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	var ok := true
	for k in _results.keys():
		if float(_results[k]["fps"]) < 30.0 or float(_results[k]["p95_ms"]) > 33.33:
			ok = false
	print("PERF_FOUR_SEASONS_OK" if ok else "PERF_FOUR_SEASONS_FAIL")
	quit(0 if ok else 1)

func _wait(n: int) -> void:
	for i in n:
		await process_frame
