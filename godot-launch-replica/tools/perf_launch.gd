extends SceneTree

# 真实 GPU 720p 性能探针：白天 3 位客人 + 完整 HUD，夜晚湖景各采样 8s。
# 用法：godot --path godot-launch-replica --resolution 1280x720 -s tools/perf_launch.gd
# 末行 LANTERN_BAY_PERF720_OK / FAIL。

const WARM := 90
const SECONDS := 8.0

var scene


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	call_deferred("_run")


func _run() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	scene.start_run(20261201)
	for i in 3:
		scene.debug_spawn_ordering_guest(["soup", "fish", "platter"][i], i)
	scene.sim.dishes = {"soup": 2, "fish": 2, "platter": 2}
	scene.debug_teleport(Vector3(0.3, 0.34, -1.2))
	await _wait(WARM)
	var day := await _sample("day")
	scene.sim.day = 2
	scene.debug_set_day_time(0.93)
	scene.debug_teleport(Vector3(0.6, 0.34, 5.2))
	await _wait(30)
	var night := await _sample("night")
	var ok: bool = float(day["fps"]) >= 30.0 and float(day["p95"]) <= 33.3 and float(night["fps"]) >= 30.0 and float(night["p95"]) <= 33.3
	if ok:
		print("LANTERN_BAY_PERF720_OK")
		quit(0)
	else:
		printerr("LANTERN_BAY_PERF720_FAIL avg/p95 低于 30fps 门槛")
		quit(1)


func _sample(tag: String) -> Dictionary:
	var samples := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	var start := last
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append(float(now - last) / 1000.0)
		last = now
		if float(now - start) / 1000000.0 >= SECONDS:
			break
	samples.sort()
	var avg := 0.0
	for v in samples:
		avg += v
	avg /= float(samples.size())
	var p95: float = samples[int(samples.size() * 0.95)]
	var p99: float = samples[int(samples.size() * 0.99)]
	var fps := 1000.0 / maxf(avg, 0.001)
	var res := DisplayServer.window_get_size()
	print("LANTERN_BAY_PERF720_%s res=%dx%d frames=%d avg_ms=%.2f p95_ms=%.2f p99_ms=%.2f fps=%.1f dc=%d nodes=%d prims=%d guests=%d" % [
		tag.to_upper(), res.x, res.y, samples.size(), avg, p95, p99, fps,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		scene.guests.size(),
	])
	return {"fps": fps, "p95": p95, "p99": p99}


func _wait(n: int) -> void:
	for i in n:
		await process_frame
