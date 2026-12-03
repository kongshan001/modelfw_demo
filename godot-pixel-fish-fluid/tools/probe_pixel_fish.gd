extends SceneTree

# 真实 GPU 性能探针：自动演示 + 预热 + 8s 采样，记录 FPS / P95 / P99 / 1% low / DC / 鱼数 / 网格。
# 运行：godot --path godot-pixel-fish-fluid -s tools/probe_pixel_fish.gd
# 输出：docs/perf_pixel_fish.json（同时打印一行 PIXEL_FISH_PERF ...）。

const WARMUP := 90
const SAMPLE := 480
const OUT_DIR := "res://docs"


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var fish_env := OS.get_environment("PIXEL_FISH_PROBE_FISH")
	if fish_env.is_valid_int():
		main.sim.apply_params({"fish_count": float(int(fish_env))})
	main.start_autoplay()
	Engine.max_fps = 0
	for i in range(WARMUP):
		await process_frame

	var times := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for i in range(SAMPLE):
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
	times.sort()
	var n := times.size()
	var avg := 0.0
	for v in times:
		avg += v
	avg /= float(n)
	var p95 := times[int(clampf(float(n) * 0.95, 0.0, float(n - 1)))]
	var p99 := times[int(clampf(float(n) * 0.99, 0.0, float(n - 1)))]
	var p01 := times[int(clampf(float(n) * 0.01, 0.0, float(n - 1)))]
	var worst := times[n - 1]
	var dc := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var fish_n: int = main.sim.fish.size()
	var step_ms: float = main.fluid.last_step_ms
	var loadavg := _loadavg()
	var result := {
		"resolution": [1280, 720],
		"internal": [640, 360],
		"grid": [64, 36],
		"fish": fish_n,
		"draw_calls": dc,
		"fluid_step_ms": step_ms,
		"frames": n,
		"avg_ms": avg,
		"p95_ms": p95,
		"p99_ms": p99,
		"best_1pct_ms": p01,
		"worst_ms": worst,
		"avg_fps": 1000.0 / avg,
		"p95_fps": 1000.0 / p95,
		"loadavg": loadavg,
		"vsync": "off (project) / Engine.max_fps=0",
		"renderer": "GL Compatibility",
	}
	var out_path := OUT_DIR.path_join("perf_pixel_fish_%d.json" % fish_n)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(result, "  "))
		f.close()
	print("PIXEL_FISH_PERF avg=%.2ffps p95=%.2ffps p99=%.2ffps p95_ms=%.2f dc=%d fish=%d step_ms=%.2f loadavg=%s" % [
		1000.0 / avg, 1000.0 / p95, 1000.0 / p99, p95, dc, fish_n, step_ms, loadavg])
	quit(0)


func _loadavg() -> String:
	var out: Array = []
	if OS.get_name() == "macOS" or OS.get_name() == "Linux":
		var code := OS.execute("sysctl", ["-n", "vm.loadavg"], out, true)
		if code == 0 and out.size() > 0:
			return String(out[0]).strip_edges()
		code = OS.execute("cat", ["/proc/loadavg"], out, true)
		if code == 0 and out.size() > 0:
			return String(out[0]).strip_edges()
	return "n/a"
