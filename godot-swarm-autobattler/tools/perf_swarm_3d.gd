extends SceneTree

## T-20261126-033 3D performance comparison.
## Runs 100/1000/3000 units in 2D fallback and 3D view at 1280x720 + 1920x1080,
## plus 3D/3000/1080p shadow-on and 0.75 render-scale degradation probes.
## Run: godot --path godot-swarm-autobattler -s tools/perf_swarm_3d.gd
## Output: docs/perf_3d.json + last line SWARM_PERF_3D_OK
##
## Sampling is live combat (speed 1x, no perf overlay) for 2.0 s after a
## 20-frame warmup. Shared-host load can move these numbers; read them as a
## real-GPU single-session sample, not a hardware guarantee.

const OUT_JSON := "res://docs/perf_3d.json"
const SAMPLE_US := 2000000

var sv: SubViewport
var holder: Control
var game
var results: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	sv = SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(sv)
	holder = Control.new()
	holder.size = Vector2(1280, 720)
	holder.scale = Vector2.ONE
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(holder)
	game = load("res://scenes/main.tscn").instantiate()
	holder.add_child(game)
	for i in 5:
		await process_frame
	print("PERF3D adapter=", RenderingServer.get_video_adapter_name(),
		" renderer=", RenderingServer.get_video_adapter_api_version())

	for mode in ["2d", "3d"]:
		game.debug_set_view_mode(mode)
		await process_frame
		await process_frame
		for res in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
			_set_resolution(res)
			for units in [100, 1000, 3000]:
				await _measure(mode, res, units)

	# Degradation probes: 3000 units / 1080p.
	game.debug_set_view_mode("3d")
	_set_resolution(Vector2i(1920, 1080))
	await process_frame
	await process_frame
	game.debug_set_shadows(true)
	await _measure("3d", Vector2i(1920, 1080), 3000, "shadows_on")
	game.debug_reset_shadows()
	game.debug_set_render_scale(0.75)
	await process_frame
	await process_frame
	await _measure("3d", Vector2i(1920, 1080), 3000, "scale_0.75")
	game.debug_set_render_scale(1.0)

	var f := FileAccess.open(OUT_JSON, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({
			"task": "T-20261126-033",
			"adapter": RenderingServer.get_video_adapter_name(),
			"renderer": RenderingServer.get_video_adapter_api_version(),
			"engine": Engine.get_version_info(),
			"timestamp": Time.get_datetime_string_from_system(),
			"method": "SubViewport native resolution; live combat; vsync off; 20 warmup frames; 2.0s sample",
			"notes": "script_cpu_ms_est = sim_ms_avg * sim_hz / fps_avg + (3D update ms or 2D render ms); excludes UI/engine. cpu_process_monitor_ms is Godot TIME_PROCESS (smoothed, includes warmup/host stalls), not a per-frame CPU number.",
			"results": results,
		}, "  "))
		f.close()
	print("PERF3D_JSON=", ProjectSettings.globalize_path(OUT_JSON))
	print("MODE   RES        UNITS  AVG    P1     LOW    DRAW  OBJ    CPUest SIMms  UPD3Dms  MAT  SHADOW  SCALE")
	for r in results:
		print("%-5s %-9s %5d  %5.1f  %5.1f  %5.1f  %4d  %5d  %5.2f  %5.2f  %6.2f  %3d  %-6s  %.2f" % [
			String(r["mode"]), String(r["resolution"]), int(r["units_start"]),
			float(r["fps_avg"]), float(r["fps_p1"]), float(r["fps_low"]),
			int(r["draw_calls_max"]), int(r["objects_max"]), float(r["script_cpu_ms_est"]),
			float(r["sim_ms_avg"]), float(r["view3d_update_ms"]), int(r["materials"]),
			"on" if bool(r["shadows"]) else "off", float(r["render_scale"])])
	print("SWARM_PERF_3D_OK")
	game.queue_free()
	await process_frame
	sv.queue_free()
	quit(0)


func _set_resolution(res: Vector2i) -> void:
	sv.size = res
	holder.scale = Vector2(float(res.x) / 1280.0, float(res.y) / 720.0)
	await process_frame
	await process_frame
	await process_frame


func _measure(mode: String, res: Vector2i, units: int, variant: String = "") -> void:
	game.debug_perf_overlay(false)
	game.debug_hide_toast()
	game.debug_mount_battle(units, 0.0, false, false, false)
	game.debug_get_view().set_speed(1.0)
	var warm := 12 if mode == "2d" else 20
	for i in warm:
		await process_frame
	var view = game.debug_get_view()
	var units_start: int = view.total_units()
	var t0 := Time.get_ticks_usec()
	var last := t0
	var deltas: Array[float] = []
	var draws_max := 0
	var objects_max := 0
	var prim_max := 0
	var cpu_ms_sum := 0.0
	var frames := 0
	while Time.get_ticks_usec() - t0 < SAMPLE_US and frames < 800:
		await process_frame
		var now := Time.get_ticks_usec()
		deltas.append(float(now - last) / 1000.0)
		last = now
		frames += 1
		draws_max = maxi(draws_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		objects_max = maxi(objects_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		prim_max = maxi(prim_max, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		cpu_ms_sum += float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
	var elapsed := float(Time.get_ticks_usec() - t0) / 1000000.0
	var sorted := deltas.duplicate()
	sorted.sort()
	var sum := 0.0
	var max_dt := 0.001
	for d in deltas:
		sum += d
		max_dt = maxf(max_dt, d)
	var n := maxi(1, deltas.size())
	var avg_dt := sum / float(n)
	var p99_dt: float = sorted[clampi(int(float(n) * 0.99), 0, n - 1)]
	var avg_fps := 1000.0 / maxf(0.001, avg_dt)
	var p1_fps := 1000.0 / maxf(0.001, p99_dt)
	var low_fps := 1000.0 / max_dt
	var stats3: Dictionary = game.debug_3d_stats() if mode == "3d" else {}
	var units_end: int = view.total_units()
	var sim_hz: float = 1.0 / maxf(0.01, float(view._sim_step))
	var sim_per_frame: float = float(view.avg_sim_ms()) * sim_hz / maxf(1.0, avg_fps)
	var render_per_frame: float = float(stats3.get("update_ms_avg", 0.0)) if mode == "3d" else float(view.avg_render_ms())
	var script_cpu_est: float = sim_per_frame + render_per_frame
	var quality := variant if not variant.is_empty() else ("auto" if mode == "3d" else "baseline")
	var entry := {
		"mode": mode,
		"quality": quality,
		"resolution": "%dx%d" % [res.x, res.y],
		"units_target": units,
		"units_start": units_start,
		"units_end": units_end,
		"frames": deltas.size(),
		"wall_s": snappedf(elapsed, 0.01),
		"fps_avg": snappedf(avg_fps, 0.1),
		"fps_p1": snappedf(p1_fps, 0.1),
		"fps_low": snappedf(low_fps, 0.1),
		"frame_ms_avg": snappedf(avg_dt, 0.01),
		"frame_ms_p99": snappedf(p99_dt, 0.01),
		"frame_ms_max": snappedf(max_dt, 0.01),
		"engine_fps": snappedf(float(Performance.get_monitor(Performance.TIME_FPS)), 0.1),
		"draw_calls_max": draws_max,
		"objects_max": objects_max,
		"primitives_max": prim_max,
		# TIME_PROCESS is Godot's smoothed engine monitor; it can retain warmup
		# spikes and is not a per-frame CPU measurement on this GL host.
		"cpu_process_monitor_ms": snappedf(cpu_ms_sum / float(n), 0.01),
		"cpu_physics_monitor_ms": snappedf(float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0, 0.01),
		"script_cpu_ms_est": snappedf(script_cpu_est, 0.01),
		"sim_hz": snappedf(sim_hz, 0.1),
		"sim_ms_avg": snappedf(view.avg_sim_ms(), 0.01),
		"render_ms_avg": snappedf(view.avg_render_ms() if mode == "2d" else 0.0, 0.01),
		"view3d_update_ms": snappedf(float(stats3.get("update_ms_avg", 0.0)) if mode == "3d" else 0.0, 0.01),
		"fx_active": int(stats3.get("fx_active", view._fx_active)) if mode == "3d" else int(view._fx_active),
		"materials": int(stats3.get("materials", 0)),
		"lights": int(stats3.get("lights", 0)),
		"nodes3d": int(stats3.get("nodes", 0)),
		"multimesh3d": int(stats3.get("unit_multimeshes", 0)),
		"arch_counts": stats3.get("arch_counts", []),
		"shadows": bool(stats3.get("shadows", false)),
		"render_scale": snappedf(float(game.debug_render_scale()) if mode == "3d" else 1.0, 0.01),
		"viewport3d": String(stats3.get("viewport", "")),
		"seed": int(view.battle.seed_value) if view.battle != null else 0,
	}
	results.append(entry)
	print("PERF3D %-5s %s units=%d avg=%.1f p1=%.1f low=%.1f draw=%d cpu=%.2fms sim=%.2fms upd3d=%.2fms shadow=%s scale=%.2f frames=%d" % [
		mode, entry["resolution"], units_start, avg_fps, p1_fps, low_fps, draws_max,
		float(entry["script_cpu_ms_est"]), float(entry["sim_ms_avg"]),
		float(entry["view3d_update_ms"]), "on" if bool(entry["shadows"]) else "off",
		float(entry["render_scale"]), deltas.size()])
