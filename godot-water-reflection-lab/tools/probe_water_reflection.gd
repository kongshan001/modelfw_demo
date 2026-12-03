extends SceneTree

# 真实 GPU 性能探针：1280×720 显示、世界 640×360、倒影 RT 320×180。
# 默认 / 关倒影 / 雨 / 隐藏 UI 四组；预热 60 帧 + 8s（变体 4s）采样。
# 口径：vsync off、Engine.max_fps=0、记录 avg / P95 / P99 / min / draw calls / 负载。
# 用法：godot --path godot-water-reflection-lab --resolution 1280x720 -s tools/probe_water_reflection.gd

const SIZE := Vector2i(1280, 720)
const DURATION := 8.0
const SHORT := 4.0
const WARMUP := 60

var _scene
var _vp: SubViewport


func _initialize() -> void:
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_2d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await create_timer(0.8).timeout
	_scene.get_hud().set_stats_visible(false)
	await _warm( WARMUP)

	var cases := []
	var base := await _measure("default", DURATION)
	cases.append(base)
	_scene.set_step(0, false)
	await _warm(20)
	cases.append(await _measure("reflection_off", SHORT))
	_scene.set_step(0, true)
	_scene.set_rain(true)
	await _warm(20)
	cases.append(await _measure("rain_on", SHORT))
	_scene.set_rain(false)
	_scene.set_ui_visible(false)
	await _warm(20)
	cases.append(await _measure("ui_hidden", SHORT))

	var loadavg := _loadavg()
	var report := {
		"engine": "Godot 4.6.stable",
		"renderer": "gl_compatibility",
		"device": "Intel HD Graphics 6000",
		"window": [SIZE.x, SIZE.y],
		"world_viewport": [640, 360],
		"reflection_rt": [320, 180],
		"vsync": false,
		"max_fps": 0,
		"warmup_frames": WARMUP,
		"duration_default_s": DURATION,
		"duration_variant_s": SHORT,
		"loadavg": loadavg,
		"cases": cases,
	}
	_write_json(report)
	print("PROBE base_avg=%.1f p95=%.2fms p99=%.2fms dc=%d" % [
		base["avg_fps"], base["p95_ms"], base["p99_ms"], base["draw_calls_max"]])
	for c in cases:
		print("PROBE case=%s avg=%.1f p95=%.2f p99=%.2f min=%.1f dc_avg=%.0f dc_max=%d" % [
			c["name"], c["avg_fps"], c["p95_ms"], c["p99_ms"], c["min_fps"],
			c["draw_calls_avg"], c["draw_calls_max"]])
	if base["avg_fps"] >= 30.0 and base["p95_ms"] <= 33.3:
		print("WATER_REFLECTION_PROBE_OK")
		quit(0)
	else:
		printerr("WATER_REFLECTION_PROBE_FAIL avg=%.1f p95=%.2f" % [base["avg_fps"], base["p95_ms"]])
		quit(1)


func _warm(frames: int) -> void:
	for i in frames:
		await process_frame


func _measure(label: String, seconds: float) -> Dictionary:
	var times: Array[float] = []
	var dcs: Array[int] = []
	var prims: Array[float] = []
	var start := Time.get_ticks_usec()
	var last := Time.get_ticks_usec()
	while (Time.get_ticks_usec() - start) < int(seconds * 1000000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		dcs.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	times.sort()
	var total := 0.0
	for t in times:
		total += t
	var avg_ms := total / maxf(1.0, float(times.size()))
	var p95: float = times[mini(times.size() - 1, int(float(times.size()) * 0.95))]
	var p99: float = times[mini(times.size() - 1, int(float(times.size()) * 0.99))]
	var dc_total := 0
	var dc_max := 0
	for d in dcs:
		dc_total += d
		dc_max = maxi(dc_max, d)
	var prim_total := 0.0
	for p in prims:
		prim_total += p
	return {
		"name": label,
		"frames": times.size(),
		"avg_ms": round(avg_ms * 100.0) / 100.0,
		"avg_fps": round(1000.0 / maxf(avg_ms, 0.01) * 10.0) / 10.0,
		"p95_ms": round(p95 * 100.0) / 100.0,
		"p99_ms": round(p99 * 100.0) / 100.0,
		"min_fps": round(1000.0 / maxf(times[times.size() - 1], 0.01) * 10.0) / 10.0,
		"max_fps": round(1000.0 / maxf(times[0], 0.01) * 10.0) / 10.0,
		"draw_calls_avg": round(float(dc_total) / maxf(1.0, float(dcs.size()))),
		"draw_calls_max": dc_max,
		"primitives_avg": round(prim_total / maxf(1.0, float(prims.size()))),
		"sample_ms": int(seconds * 1000.0),
	}


func _write_json(report: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var f := FileAccess.open("res://docs/perf.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()


func _loadavg() -> String:
	var out := []
	var code := OS.execute("/usr/bin/uptime", [], out, true)
	if code == 0 and out.size() > 0:
		return String(out[0]).strip_edges()
	return ""
