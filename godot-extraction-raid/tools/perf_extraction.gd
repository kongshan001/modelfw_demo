extends SceneTree
## 真实窗口性能采样（1280×720，vsync off，Intel HD 6000 目标 ≥30fps）→ docs/perf.json
## 用法：godot --path godot-extraction-raid --resolution 1280x720 -s tools/perf_extraction.gd

const OUT := "res://docs/perf.json"
const SAVE := "user://afterwave_perf_save.json"
const TARGET_AVG_FPS := 30.0
const TARGET_P95_MS := 33.333

var main
var _base_samples: Array = []
var _raid_samples: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _collect(seconds: float) -> Array:
	var samples: Array = []
	var start := Time.get_ticks_usec()
	var last := start
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append(float(now - last) / 1000.0)
		last = now
		if float(now - start) / 1000000.0 >= seconds:
			break
	return samples


func _stats(samples: Array) -> Dictionary:
	var n := samples.size()
	if n == 0:
		return {}
	var sorted: Array = samples.duplicate()
	sorted.sort()
	var total := 0.0
	for s in sorted:
		total += float(s)
	var mean: float = total / float(n)
	var slow_n: int = maxi(1, int(n * 0.01))
	var slow_total := 0.0
	for i in range(n - slow_n, n):
		slow_total += float(sorted[i])
	var slow_mean: float = slow_total / float(slow_n)
	var p50: float = sorted[int(n * 0.50)]
	var p95: float = sorted[mini(n - 1, int(n * 0.95))]
	var p99: float = sorted[mini(n - 1, int(n * 0.99))]
	return {
		"frames": n,
		"frame_ms_avg": snappedf(mean, 0.01),
		"frame_ms_p50": snappedf(p50, 0.01),
		"frame_ms_p95": snappedf(p95, 0.01),
		"frame_ms_p99": snappedf(p99, 0.01),
		"fps_avg": snappedf(1000.0 / mean, 0.01),
		"fps_median": snappedf(1000.0 / p50, 0.01),
		"fps_1pct_low": snappedf(1000.0 / slow_mean, 0.01),
		"fps_worst_frame": snappedf(1000.0 / float(sorted[n - 1]), 0.01),
	}


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.demo_use_save_path(SAVE)
	main.demo_seed_state()
	await create_timer(1.0).timeout
	_base_samples = await _collect(3.0)
	var base_draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

	main.demo_start_raid()
	main.demo_set_god(true)
	await create_timer(0.6).timeout
	main.demo_stage_combat()
	await create_timer(2.0).timeout
	var draws_max := 0
	var draws_sum := 0
	var draw_count := 0
	var start := Time.get_ticks_usec()
	var last := start
	while true:
		await process_frame
		var now := Time.get_ticks_usec()
		_raid_samples.append(float(now - last) / 1000.0)
		last = now
		var d := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		draws_max = maxi(draws_max, d)
		draws_sum += d
		draw_count += 1
		if float(now - start) / 1000000.0 >= 10.0:
			break
	var objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var mem_mb := snappedf(float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0, 0.1)
	var loadavg := ""
	var out_arr: Array = []
	var code := OS.execute("sysctl", ["-n", "vm.loadavg"], out_arr)
	if code == 0 and out_arr.size() > 0:
		loadavg = str(out_arr[0]).strip_edges()
	var raid_stats := _stats(_raid_samples)
	var base_stats := _stats(_base_samples)
	var passed: bool = float(raid_stats.get("fps_avg", 0.0)) >= TARGET_AVG_FPS and float(raid_stats.get("frame_ms_p95", 999.0)) <= TARGET_P95_MS

	var data := {
		"project": "godot-extraction-raid",
		"task": "T-20261215-004",
		"followup_of": "T-20261214-002",
		"measured_at": Time.get_datetime_string_from_system(true),
		"engine": "Godot %s" % Engine.get_version_info()["string"],
		"renderer": "GL Compatibility",
		"gpu": RenderingServer.get_video_adapter_name(),
		"cpu": OS.get_processor_name(),
		"window": "1280x720",
		"vsync": "off",
		"max_fps": 0,
		"lighting": "sdf_flashlight.gdshader（2D SDF 安全圆 Ray Marching + k·h/t 软阴影，k=12 / 32 步 / 384×240 距离场）",
		"sdf": {
			"resolution": main.sdf_resolution,
			"build_ms": snappedf(float(main.demo_get_sdf_build_ms()), 0.01),
			"steps": int(main.sdf_steps),
			"k": float(main.sdf_k),
		},
		"previous_task": {
			"task": "T-20261214-002",
			"shader": "dusk_overlay.gdshader（无纹理采样）",
			"raid_fps_avg": 52.88,
			"raid_frame_ms_p95": 27.71,
			"raid_fps_1pct_low": 30.66,
			"raid_draw_calls_max": 217,
			"loadavg": "{ 5.24 }",
		},
		"raid_scene": "行动：8 敌人（staged 交火，3 敌人警觉/前摇/弹丸）+ 预烘焙地图 + 单 pass SDF 手电软阴影 shader + HUD 20Hz",
		"warmup_s": 2.0,
		"sample_s": 10.0,
		"loadavg": loadavg,
		"raid": raid_stats,
		"raid_draw_calls": {"max": draws_max, "avg": snappedf(float(draws_sum) / maxf(1.0, float(draw_count)), 0.1)},
		"base": base_stats,
		"base_draw_calls": base_draws,
		"objects_in_frame": objects,
		"node_count": nodes,
		"static_memory_mb": mem_mb,
		"target": {"avg_fps": TARGET_AVG_FPS, "p95_ms": TARGET_P95_MS},
		"passed": passed,
		"note": "共享 macOS 主机，外部负载会显著影响 FPS；loadavg 已记录。正式口径：vsync off、fresh 进程、预热 2s、采样 10s。",
	}
	var abs_path := ProjectSettings.globalize_path(OUT)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t"))
		f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("EXTRACTION_PERF raid_avg=%.2f p95=%.2fms 1pct_low=%.2f draws_max=%d base_avg=%.2f loadavg=%s" % [
		float(raid_stats.get("fps_avg", 0.0)), float(raid_stats.get("frame_ms_p95", 0.0)),
		float(raid_stats.get("fps_1pct_low", 0.0)), draws_max, float(base_stats.get("fps_avg", 0.0)), loadavg,
	])
	print("EXTRACTION_PERF_OK" if passed else "EXTRACTION_PERF_LOW")
	main.free()
	await process_frame
	quit(0)
