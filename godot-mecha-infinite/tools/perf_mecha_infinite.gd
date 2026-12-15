extends SceneTree
# 真实 GPU 性能：1280×720 SubViewport / vsync off / 标题待机 + autoplay 战斗。
# 用法：godot --path godot-mecha-infinite --resolution 1280x720 -s tools/perf_mecha_infinite.gd
# 输出 docs/perf.json；末行 PERF_MECHA_INFINITE_OK（autoplay FPS >= 30 且 P95 <= 33.3ms）。

const SIZE := Vector2i(1280, 720)
const OUT := "res://docs/perf.json"
const WARMUP := 90
const SAMPLE := 480

var _vp: SubViewport
var _scene
var _results: Dictionary = {}


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 0
	call_deferred("_run")


func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = SIZE
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	print("GPU=", RenderingServer.get_video_adapter_name(), " | ", RenderingServer.get_video_adapter_vendor())
	print("method=", ProjectSettings.get_setting("rendering/renderer/rendering_method"))
	var loadavg: String = OS.get_environment("CC_LOADAVG")
	if loadavg == "":
		loadavg = "n/a"

	# 1) 标题待机（相机环绕）
	await _wait(WARMUP)
	var title: Dictionary = await _sample(300, "title_idle")
	_results["title_idle"] = title

	# 2) autoplay 战斗（无限流式 + 波次 + 弹幕）
	_scene.autoplay = true
	_scene.start_game()
	await _wait(WARMUP)
	var combat: Dictionary = await _sample(SAMPLE, "autoplay_combat")
	_results["autoplay_combat"] = combat

	var report := {
		"project": "godot-mecha-infinite",
		"task": "T-20261215-013",
		"gpu": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"size": "1280x720",
		"vsync": "off",
		"warmup_frames": WARMUP,
		"sample_frames": SAMPLE,
		"loadavg": loadavg,
		"results": _results,
		"note": "SubViewport 1280x720（含 HUD）；标题待机 + autoplay 战斗（第1-3波）；GL Compatibility 自算光照。",
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var f: FileAccess = FileAccess.open(OUT, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	var ok: bool = float(combat["fps"]) >= 30.0 and float(combat["p95_ms"]) <= 33.3
	print("PERF_MECHA_INFINITE_%s" % ("OK" if ok else "FAIL"))
	quit(0 if ok else 1)


func _sample(frames: int, label: String) -> Dictionary:
	var ms: Array[float] = []
	var last: int = Time.get_ticks_usec()
	var dc_sum: float = 0.0
	var dc_max: int = 0
	var tris_sum: float = 0.0
	var obj_sum: float = 0.0
	var nodes_sum: float = 0.0
	var mem_max: int = 0
	var enemy_alive_sum: float = 0.0
	var enemy_alive_max: int = 0
	var wave_max: int = 0
	var kills_max: int = 0
	var score_max: int = 0
	var bullets_max: int = 0
	var particles_max: int = 0
	var chunks_generated: int = 0
	var live_chunks: int = 0
	for i in frames:
		await process_frame
		var now: int = Time.get_ticks_usec()
		ms.append(float(now - last) / 1000.0)
		last = now
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		dc_sum += float(dc)
		dc_max = maxi(dc_max, dc)
		tris_sum += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		obj_sum += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		nodes_sum += Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		mem_max = maxi(mem_max, int(Performance.get_monitor(Performance.MEMORY_STATIC)))
		var ea: int = _scene.alive_enemy_count()
		enemy_alive_sum += float(ea)
		enemy_alive_max = maxi(enemy_alive_max, ea)
		wave_max = maxi(wave_max, int(_scene.wave))
		kills_max = maxi(kills_max, int(_scene.kills))
		score_max = maxi(score_max, int(_scene.score))
		bullets_max = maxi(bullets_max, int(_scene.vfx.alive_bullet_count()))
		particles_max = maxi(particles_max, int(_scene.vfx.alive_particle_count()))
		chunks_generated = int(_scene.world.chunks_generated_total)
		live_chunks = int(_scene.world.live_count())
	ms.sort()
	var total: float = 0.0
	for v in ms:
		total += v
	var avg: float = total / float(ms.size())
	var p95: float = ms[int(ms.size() * 0.95)]
	var p99: float = ms[int(ms.size() * 0.99)]
	var max_v: float = ms[ms.size() - 1]
	var fps: float = 1000.0 / avg
	var low1: float = 1000.0 / p99
	var out := {
		"avg_ms": snappedf(avg, 0.01),
		"fps": snappedf(fps, 0.1),
		"p95_ms": snappedf(p95, 0.01),
		"p99_ms": snappedf(p99, 0.01),
		"max_ms": snappedf(max_v, 0.01),
		"one_percent_low_fps": snappedf(low1, 0.1),
		"dc_avg": snappedf(dc_sum / float(frames), 0.1),
		"dc_max": dc_max,
		"tris_avg": int(tris_sum / float(frames)),
		"objects_avg": int(obj_sum / float(frames)),
		"nodes_avg": int(nodes_sum / float(frames)),
		"static_mem_max_mb": snappedf(float(mem_max) / 1048576.0, 0.01),
		"enemy_alive_avg": snappedf(enemy_alive_sum / float(frames), 0.1),
		"enemy_alive_max": enemy_alive_max,
		"wave_max": wave_max,
		"kills_max": kills_max,
		"score_max": score_max,
		"bullets_max": bullets_max,
		"particles_max": particles_max,
		"chunks_generated": chunks_generated,
		"live_chunks": live_chunks,
	}
	print("%s fps=%.1f avg=%.2fms p95=%.2fms p99=%.2fms max=%.2fms dc_avg=%.1f dc_max=%d tris=%d nodes=%d enemies_max=%d wave=%d kills=%d chunks=%d" % [
		label, fps, avg, p95, p99, max_v, dc_sum / float(frames), dc_max, out["tris_avg"], out["nodes_avg"],
		enemy_alive_max, wave_max, kills_max, chunks_generated])
	return out


func _wait(n: int) -> void:
	for i in n:
		await process_frame
