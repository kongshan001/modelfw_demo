extends SceneTree
# 真实 GPU 性能：1280×720 SubViewport / vsync off / 预热 75 帧 + 采样 300 帧。
# 8 种做法各 1 + 综合渲染 + 雨 + 浅水高分辨率（160/128 档）。
# 用法：godot --path godot-creek-water-lab --resolution 1280x720 -s tools/perf_creek_water.gd
# 末行 PERF_CREEK_WATER_OK；平均 FPS <30 则 FAIL；写 docs/perf.json。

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
	_vp.size_2d_override_stretch = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(90)
	print("GPU=", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_video_adapter_vendor())
	print("method=", str(ProjectSettings.get_setting("rendering/renderer/rendering_method")))
	var loadavg := _loadavg()
	var cases := [
		{"key": "mode1_sheet", "mode": 0},
		{"key": "mode2_scroll", "mode": 1},
		{"key": "mode3_noise", "mode": 2},
		{"key": "mode4_ribbon", "mode": 3},
		{"key": "mode5_flow", "mode": 4},
		{"key": "mode6_composite", "mode": 5},
		{"key": "mode7_height", "mode": 6},
		{"key": "mode8_shallow", "mode": 7},
		{"key": "mode6_composite_rain", "mode": 5, "rain": true},
		{"key": "mode8_shallow_high", "mode": 7, "hi": true, "optional": true},
	]
	for c in cases:
		_scene.reset_all(false)
		if bool(c.get("rain", false)):
			_scene.set_toggle("rain", true)
			_scene.set_param("rain", 1.0)
		if bool(c.get("hi", false)):
			_scene.set_sim_res(2)
		_scene.set_mode(int(c["mode"]), false)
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
		var extra := ""
		if int(c["mode"]) == 6:
			extra = " wave_steps=%d" % _scene.wave_sim.steps_done
		elif int(c["mode"]) == 7:
			extra = " shallow_steps=%d" % _scene.shallow_sim.steps_done
		_results[c["key"]] = {
			"avg_ms": snappedf(avg, 0.01), "fps": snappedf(fps, 0.1),
			"p95_ms": snappedf(p95, 0.01), "p99_ms": snappedf(p99, 0.01),
			"max_ms": snappedf(mx, 0.01), "dc": dc, "tris": tris,
			"optional": bool(c.get("optional", false)),
		}
		print("%s fps=%.1f avg=%.2fms p95=%.2fms p99=%.2fms max=%.2fms dc=%d tris=%d%s" % [c["key"], fps, avg, p95, p99, mx, dc, tris, extra])
		await _wait(10)
	_scene.reset_all(false)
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
		"config": {
			"wave_grid_default": "128x72",
			"shallow_grid_default": "96x54",
			"ripple_pool": 64,
			"ribbon_vertices": _scene.model.ribbon_vertex_count,
		},
		"note": "SubViewport 1280×720，GL Compatibility，vsync off；HUD 开启。通过线：8 种默认模式 + 综合雨 ≥30 FPS；mode8_shallow_high（可选高分辨率 128×72）单列参考、不计入通过线。mode7/mode8 的模拟在 _process 内按实时 delta 推进（60fps 时分别 1 步 / 2 子步每帧）；mode8_shallow_high 用 128×72 网格（set_sim_res(2)）。截图里的 FPS 是瞬时读数，不作为性能依据。",
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	var ok := true
	for k in _results.keys():
		if bool(_results[k]["optional"]):
			continue
		if float(_results[k]["fps"]) < 30.0:
			ok = false
	print("PERF_CREEK_WATER_OK" if ok else "PERF_CREEK_WATER_FAIL")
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
