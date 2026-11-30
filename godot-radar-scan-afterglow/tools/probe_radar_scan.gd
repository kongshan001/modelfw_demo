extends SceneTree

# 真实 GPU 性能探测：1280×720 窗口，预热全部步骤与两套配色后测 240 帧。
# 用法：godot --path godot-radar-scan-afterglow --resolution 1280x720 -s tools/probe_radar_scan.gd
# 输出 RADAR_SCAN_PROBE_OK fps=... ms=... dc=...。

const WARM_FRAMES := 30
const MEASURE_FRAMES := 240

var _scene


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await create_timer(1.2).timeout

	# 让六个步骤、两套配色、目标组上限和本地坐标分支都先跑过。
	for s in range(6):
		_scene.set_step(s)
		await _wait_frames(3)
	_scene.set_step(5)
	_scene.set_palette(1)
	_scene.set_target_count(16)
	await _wait_frames(4)
	_scene.set_palette(0)
	_scene.set_target_count(12)
	_scene.set_time_override(4.9)
	_scene.set_paused(false)
	_scene.set_ui_visible(true)
	await _wait_frames(WARM_FRAMES)

	var t0 := Time.get_ticks_usec()
	for i in MEASURE_FRAMES:
		await process_frame
	var elapsed := float(Time.get_ticks_usec() - t0) / 1_000_000.0
	var fps := float(MEASURE_FRAMES) / maxf(elapsed, 0.0001)
	var ms := elapsed * 1000.0 / float(MEASURE_FRAMES)
	var dc := RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var res := DisplayServer.window_get_size()
	print("RADAR_SCAN_PROBE resolution=%dx%d fps=%.1f ms=%.2f engine_fps=%d dc=%d samples=%d" % [
			res.x, res.y, fps, ms, Engine.get_frames_per_second(), dc, MEASURE_FRAMES])
	if fps < 30.0:
		printerr("RADAR_SCAN_PROBE_FAIL fps below 30")
		quit(1)
		return
	print("RADAR_SCAN_PROBE_OK")
	quit(0)


func _wait_frames(n: int) -> void:
	for i in n:
		await process_frame
