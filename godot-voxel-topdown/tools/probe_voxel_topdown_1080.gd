extends SceneTree

# 真实 GPU 1080p 离屏探针：1920×1080 SubViewport，全火把 + 宽视野，测 180 帧。
# 用法：godot --path godot-voxel-topdown -s tools/probe_voxel_topdown_1080.gd
# 输出最后一行 VOXEL_TOPDOWN_PROBE_1080_OK / FAIL。

const SIZE := Vector2i(1920, 1080)
const WARM_FRAMES := 30
const MEASURE_FRAMES := 180

var _vp: SubViewport
var _scene


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await create_timer(1.2).timeout
	_scene.get_world().set_all_torches(true)
	_scene.set_view(30.0, 62.0, 24.0)
	await _wait(WARM_FRAMES)
	var t0 := Time.get_ticks_usec()
	for i in MEASURE_FRAMES:
		await process_frame
	var elapsed := float(Time.get_ticks_usec() - t0) / 1_000_000.0
	var fps := float(MEASURE_FRAMES) / maxf(elapsed, 0.0001)
	var ms := elapsed * 1000.0 / float(MEASURE_FRAMES)
	var st: Dictionary = _scene.get_world().stats()
	print("VOXEL_TOPDOWN_PROBE_1080 size=%dx%d fps=%.1f ms=%.2f dc=%d instances=%d batches=%d samples=%d" % [
			SIZE.x, SIZE.y, fps, ms, _scene.get_draw_calls(),
			int(st["voxel_instances"]), int(st["multimesh_count"]), MEASURE_FRAMES])
	if fps < 30.0:
		printerr("VOXEL_TOPDOWN_PROBE_1080_FAIL fps below 30")
		quit(1)
		return
	print("VOXEL_TOPDOWN_PROBE_1080_OK")
	quit(0)


func _wait(n: int) -> void:
	for i in n:
		await process_frame
