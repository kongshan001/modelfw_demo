extends SceneTree

# 真实 GPU 性能探针：1280×720 窗口，无垂直同步，自动演示（车辆拨雾 + 三机位切换）。
# 分别测 中（默认）/ 高 / 低 质量与“仅场景”对照，报告 avg/P95/max、draw calls、图元数。
# 用法：godot --path godot-interactive-ground-fog --resolution 1280x720 -s tools/probe_ground_fog.gd
# 输出末行 GROUND_FOG_PROBE_OK；平均 <30fps 时退出码 1。

const WARM := 40
const FRAMES := 240

var _scene


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	_scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(_scene)
	await process_frame
	await create_timer(1.2).timeout
	_scene.set_auto_demo(true)
	await _warm(60)

	print("GPU=%s" % RenderingServer.get_video_adapter_name())
	var medium := await _measure("中", 1, FRAMES)
	var high := await _measure("高", 2, 160)
	var low := await _measure("低", 0, 160)
	var scene_only := await _measure_view("仅场景", 2, 2, 120)
	var density := await _measure_view("密度场", 1, 1, 120)
	print("GROUND_FOG_SUMMARY medium_avg=%.1f medium_p95=%.1f high_avg=%.1f low_avg=%.1f scene_avg=%.1f density_avg=%.1f" % [
			medium["avg"], medium["p95"], high["avg"], low["avg"],
			scene_only["avg"], density["avg"]])
	if medium["avg"] < 30.0:
		printerr("GROUND_FOG_PROBE_FAIL medium avg below 30 fps")
		quit(1)
		return
	print("GROUND_FOG_PROBE_OK quality=medium fps=%.1f p95=%.1fms dc=%d prims=%d" % [
			medium["avg"], medium["p95"], medium["dc"], medium["prims"]])
	quit(0)


func _warm(n: int) -> void:
	for i in n:
		await process_frame


func _measure(label: String, quality: int, frames: int) -> Dictionary:
	_scene.set_quality(quality)
	await _warm(WARM)
	return await _collect(label, frames)


func _measure_view(label: String, view: int, quality: int, frames: int) -> Dictionary:
	_scene.set_quality(quality)
	_scene.set_view_mode(view)
	await _warm(WARM)
	var r := await _collect(label, frames)
	_scene.set_view_mode(0)
	return r


func _collect(label: String, frames: int) -> Dictionary:
	var ms := PackedFloat64Array()
	ms.resize(frames)
	var last := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		ms[i] = float(now - last) / 1000.0
		last = now
	var sorted := ms.duplicate()
	sorted.sort()
	var total := 0.0
	for v in ms:
		total += v
	var avg_ms := total / float(frames)
	var p95 := sorted[int(float(frames) * 0.95)]
	var dc := RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("PROBE %s fps=%.1f avg_ms=%.2f p95_ms=%.2f max_ms=%.2f dc=%d prims=%d" % [
			label, 1000.0 / maxf(avg_ms, 0.001), avg_ms, p95, sorted[frames - 1], dc, prims])
	return {"avg": 1000.0 / maxf(avg_ms, 0.001), "ms": avg_ms, "p95": p95,
			"dc": dc, "prims": prims}
