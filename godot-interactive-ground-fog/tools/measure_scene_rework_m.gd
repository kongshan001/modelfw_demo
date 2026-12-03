extends SceneTree

# M 档场景预算测量（T-20261203-004）：draw calls / primitives / FPS / P95，
# 以及 world_builder 自报的遮挡物计数。两种视图分别采样：
#   view 0  = 成片（场景 + 雾合成）
#   view 2  = 仅场景（3D pass，无雾合成）
# 用法：FOG_PERF_OUT=res://docs/rework-M/art/perf_before.json godot --path . --resolution 1280x720 -s tools/measure_scene_rework_m.gd

const SIZE := Vector2i(1280, 720)
const WARMUP := 90
const SAMPLES := 300
const FIXED_DT := 1.0 / 60.0

var _vp: SubViewport
var _scene


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_2d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await process_frame
	await create_timer(1.0).timeout
	_scene.set_quality(2)
	_scene.set_auto_demo(false)
	_scene.set_ui_visible(false)
	_scene.set_fixed_step(FIXED_DT)
	_scene.set_player_pose(Vector3(0.0, 0.0, 7.0), 0.0)
	_scene.set_camera_mode(1)
	_scene.get_camera_rig().update(0.0, true)
	_scene.reset_fog()
	await _frames(WARMUP)

	var composited: Dictionary = await _sample("view0_composited")
	_scene.set_view_mode(2)
	await _frames(30)
	var scene_only: Dictionary = await _sample("view2_scene_only")
	_scene.set_view_mode(0)

	var stats: Dictionary = {}
	var wb = _scene.get_node_or_null("WorldViewport/World/Depot")
	if wb != null and wb.has_method("get_stats"):
		stats = wb.get_stats()
	var out := {
		"quality": 2,
		"resolution": "1280x720",
		"composited": composited,
		"scene_only": scene_only,
		"world_stats": stats,
		"camera": "mode1 3/4 · player(0,7)",
		"timestamp": Time.get_datetime_string_from_system(),
	}
	var path := OS.get_environment("FOG_PERF_OUT")
	if path == "":
		path = "res://docs/rework-M/art/perf_after.json"
	var f := FileAccess.open(ProjectSettings.globalize_path(path), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(out, "  "))
		f.close()
	print("REWORK_M_PERF_OK composited_fps=%.1f p95=%.1fms dc=%.0f prims=%.0f | scene_fps=%.1f dc=%.0f prims=%.0f | %s" % [
		composited["avg_fps"], composited["p95_ms"], composited["dc_avg"],
		composited["prims_avg"], scene_only["avg_fps"], scene_only["dc_avg"],
		scene_only["prims_avg"], JSON.stringify(stats)])
	quit(0)


func _sample(label: String) -> Dictionary:
	var times: Array[float] = []
	var dc_sum := 0.0
	var dc_max := 0.0
	var prim_sum := 0.0
	var obj_sum := 0.0
	var last := Time.get_ticks_usec()
	for i in SAMPLES:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		var dc := float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		dc_sum += dc
		dc_max = maxf(dc_max, dc)
		prim_sum += float(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		obj_sum += float(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	# 丢掉前 10% 作为稳定期。
	var keep := int(times.size() * 0.9)
	var sum := 0.0
	for i in keep:
		sum += times[i]
	var avg := sum / float(keep)
	var sorted := times.slice(0, keep)
	sorted.sort()
	var p95: float = sorted[int(clampf(float(keep) * 0.95, 0.0, float(keep - 1)))]
	return {
		"label": label,
		"avg_ms": snappedf(avg, 0.01),
		"avg_fps": snappedf(1000.0 / avg, 0.1),
		"p95_ms": snappedf(p95, 0.01),
		"p99_ms": snappedf(sorted[int(clampf(float(keep) * 0.99, 0.0, float(keep - 1)))], 0.01),
		"dc_avg": snappedf(dc_sum / float(SAMPLES), 0.1),
		"dc_max": snappedf(dc_max, 0.1),
		"prims_avg": snappedf(prim_sum / float(SAMPLES), 1.0),
		"objects_avg": snappedf(obj_sum / float(SAMPLES), 1.0),
	}


func _frames(n: int) -> void:
	for i in n:
		await process_frame
