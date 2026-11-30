extends SceneTree

# 真实 GPU 性能探针：1280×720，点亮全部火把 + 宽视野（最坏情况），测 240 帧。
# 用法：godot --path godot-voxel-topdown --resolution 1280x720 -s tools/probe_voxel_topdown.gd
# 输出最后一行 VOXEL_TOPDOWN_PROBE_OK / VOXEL_TOPDOWN_PROBE_FAIL。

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
	_scene.set_ui_visible(true)
	_scene.get_world().set_all_torches(true)
	_scene.set_view(30.0, 62.0, 24.0)
	await _wait_frames(WARM_FRAMES)

	var t0 := Time.get_ticks_usec()
	for i in MEASURE_FRAMES:
		await process_frame
	var elapsed := float(Time.get_ticks_usec() - t0) / 1_000_000.0
	var fps := float(MEASURE_FRAMES) / maxf(elapsed, 0.0001)
	var ms := elapsed * 1000.0 / float(MEASURE_FRAMES)
	var dc: int = _scene.get_draw_calls()
	var st: Dictionary = _scene.get_world().stats()
	var res := DisplayServer.window_get_size()
	print("VOXEL_TOPDOWN_PROBE resolution=%dx%d fps=%.1f ms=%.2f engine_fps=%d dc=%d instances=%d batches=%d lights=%d samples=%d" % [
			res.x, res.y, fps, ms, Engine.get_frames_per_second(), dc,
			int(st["voxel_instances"]), int(st["multimesh_count"]),
			_scene.find_children("*", "OmniLight3D", true, false).size(), MEASURE_FRAMES])
	if fps < 30.0:
		printerr("VOXEL_TOPDOWN_PROBE_FAIL fps below 30")
		quit(1)
		return
	print("VOXEL_TOPDOWN_PROBE_OK")
	quit(0)


func _wait_frames(n: int) -> void:
	for i in n:
		await process_frame
