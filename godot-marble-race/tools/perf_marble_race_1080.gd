extends SceneTree

# 真实 GPU 1080p 离屏性能探针：1920×1080 SubViewport，隧道段 + 4 弹珠 + UI。
# 用法：godot --path godot-marble-race -s tools/perf_marble_race_1080.gd

const WARM := 90
const FRAMES := 240
const SIZE := Vector2i(1920, 1080)

var _vp: SubViewport
var _scene

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = Vector2i(1280, 720)
	_vp.size_2d_override_stretch = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/race.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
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
	print("MARBLE_RACE_PERF1080 res=%dx%d samples=%d avg_ms=%.2f p95_ms=%.2f p99_ms=%.2f fps=%.1f dc=%d tris=%d nodes=%d" % [
		SIZE.x, SIZE.y, samples.size(), avg, p95, p99, fps,
		_scene.get_draw_calls(), _scene.get_triangles(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	if fps < 30.0 or p95 > 33.3:
		printerr("MARBLE_RACE_PERF1080_FAIL fps/p95 below target")
		quit(1)
		return
	print("MARBLE_RACE_PERF1080_OK")
	quit(0)

func _wait(n: int) -> void:
	for i in n:
		await process_frame
