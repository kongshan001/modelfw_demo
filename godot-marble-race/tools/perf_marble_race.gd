extends SceneTree

# 真实 GPU 720p 性能探针：隧道段 + 4 弹珠 + UI，预热 60 帧后采样 240 帧。
# 用法：godot --path godot-marble-race --resolution 1280x720 -s tools/perf_marble_race.gd
# 末行 MARBLE_RACE_PERF720_OK / FAIL。

const WARM := 60
const FRAMES := 240

var _scene

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_scene = load("res://scenes/race.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await _stage()
	await _wait(WARM)
	var samples := PackedFloat64Array()
	var last := Time.get_ticks_usec()
	for i in FRAMES:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append(float(now - last) / 1000.0)
		last = now
	samples.sort()
	var avg := 0.0
	for v in samples:
		avg += v
	avg /= float(samples.size())
	var p95 := samples[int(samples.size() * 0.95)]
	var p99 := samples[int(samples.size() * 0.99)]
	var fps := 1000.0 / maxf(avg, 0.001)
	var res := DisplayServer.window_get_size()
	print("MARBLE_RACE_PERF720 res=%dx%d samples=%d avg_ms=%.2f p95_ms=%.2f p99_ms=%.2f fps=%.1f engine_fps=%d dc=%d tris=%d nodes=%d" % [
		res.x, res.y, samples.size(), avg, p95, p99, fps, Engine.get_frames_per_second(),
		_scene.get_draw_calls(), _scene.get_triangles(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	if fps < 30.0 or p95 > 33.3:
		printerr("MARBLE_RACE_PERF720_FAIL fps/p95 below target")
		quit(1)
		return
	print("MARBLE_RACE_PERF720_OK")
	quit(0)

func _stage() -> void:
	_scene.set_seed(12345)
	_scene.set_player_autopilot(true)
	_scene.start_race()
	_scene.skip_countdown()
	var base: float = _scene.track.finish_s * 0.335
	var offsets := [0.0, 1.5, -5.0, -5.0]
	var lanes := [-1.8, 1.8, -2.4, 2.2]
	for i in 4:
		_scene.debug_place_racer(i, base + offsets[i], lanes[i])
	_scene.debug_set_race_time(40.0)
	_scene.snap_camera()
	await _wait(6)

func _wait(n: int) -> void:
	for i in n:
		await process_frame
