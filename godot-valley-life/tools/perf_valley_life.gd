extends SceneTree
# 真实 GPU 性能：1280×720 SubViewport / vsync off / 营地黄昏 3 客人 + UI。
# 用法：godot --path . --resolution 1280x720 -s tools/perf_valley_life.gd
# 末行 PERF_VALLEY_LIFE_OK；平均 FPS <30 则 FAIL。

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
	await _wait(60)
	_scene.debug_setup(7, "dusk", {
		"lamp": "camp", "waiting": true, "room": 2, "stove": 2, "ferry": 2,
		"rep": 31, "coins": 120, "wood": 10,
		"dishes": {"mushroom_soup": 1, "grilled_fish": 1, "persimmon_mushroom": 1},
		"player": Vector2(6.1, 14.7), "photo": "festival",
	})
	_scene.sim_speed = 0.0
	print("GPU=", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_video_adapter_vendor())
	print("method=", ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	var loadavg: String = OS.get_environment("CC_LOADAVG")
	if loadavg == "":
		loadavg = "n/a"
	for q in ["high", "medium", "low"]:
		_scene.set_quality(q)
		_scene.toast_timer = 0.0
		if _scene.toast != null:
			_scene.toast.modulate.a = 0.0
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
		var p95: float = ms[int(ms.size() * 0.95)]
		var p99: float = ms[int(ms.size() * 0.99)]
		var max_v: float = ms[ms.size() - 1]
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var fps: float = 1000.0 / avg
		_results[q] = {
			"avg_ms": snappedf(avg, 0.01), "fps": snappedf(fps, 0.1),
			"p95_ms": snappedf(p95, 0.01), "p99_ms": snappedf(p99, 0.01),
			"max_ms": snappedf(max_v, 0.01), "dc": dc, "tris": tris,
		}
		print("%s fps=%.1f avg=%.2fms p95=%.2fms p99=%.2fms max=%.2fms dc=%d tris=%d" % [q, fps, avg, p95, p99, max_v, dc, tris])
		await _wait(10)
	var report := {
		"gpu": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"size": "1280x720", "vsync": "off",
		"warmup_frames": 75, "sample_frames": 300, "loadavg": loadavg,
		"state": "Day 7 dusk, camp lamp lit, 3 guests waiting, UI visible, world labels active-only",
		"results": _results,
		"note": "SubViewport 1280x720，不含窗口缩放；截图工具的 10 FPS 是 fixed-fps 写盘读数，不是性能结论。",
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	var ok := true
	for q in _results.keys():
		if float(_results[q]["fps"]) < 30.0:
			ok = false
	print("PERF_VALLEY_LIFE_OK" if ok else "PERF_VALLEY_LIFE_FAIL")
	quit(0 if ok else 1)

func _wait(n: int) -> void:
	for i in n:
		await process_frame
