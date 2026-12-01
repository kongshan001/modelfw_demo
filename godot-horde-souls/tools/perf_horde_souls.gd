extends SceneTree

# 真实窗口性能采样（1280×720，Intel HD 6000，vsync off，Engine.max_fps=0）。
# 场景：第 3 波峰值（72 小怪 + 2 精英）→ Boss 实战 → 90+2 压测。
# 镜头为默认 2.5D 正交 rig（非 film camera），HUD 可见。
# 口径：预热 60 帧 + 8s/6s 采样；报 avg / P95 / P99 / draw calls / 同屏敌人数 / loadavg。
# godot --path godot-horde-souls --resolution 1280x720 -s tools/perf_horde_souls.gd

const OUT_JSON := "res://docs/p0-gameplay/perf_p0_gameplay.json"

var game: HsGame
var samples: Array[float] = []
var draw_calls := 0
var objects := 0
var primitives := 0
var peak_enemies := 0


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/p0-gameplay"))
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	await process_frame
	await process_frame
	game = scene as HsGame
	game.set_capture_mode(true)
	game.hud.show_fps = false
	game.hold_mode = true
	game.spawner_enabled = false
	game.player.hit_invuln = 9999.0
	game.set_camera_mode(HsGame.CameraMode.TOPDOWN)
	print("PERF_WINDOW request=1280x720 actual_window=%s root_viewport=%s camera=%s" % [str(DisplayServer.window_get_size()), str(root.size), game.camera_mode_name()])
	await create_timer(2.0).timeout

	# 峰值波次：第 3 波 48 + 补 24 = 72 小怪 + 2 精英
	game.debug_set_wave(2, true)
	await create_timer(0.8).timeout
	game.debug_spawn_horde(24, Vector3(0.0, 0.05, -2.0), 5.0, 9.0)
	game.debug_teleport_player(Vector3(0.0, 0.05, 5.0), 0.0)
	game.horde.set_combat_active(true)
	peak_enemies = _enemy_count()
	await _warmup()
	var wave := await _sample(8.0)
	_print_scene("WAVE3_PEAK", wave)
	game.fx.clear_effects()

	# Boss 实战
	game.debug_clear_wave()
	game.debug_start_boss()
	await create_timer(1.8).timeout
	game.hold_mode = true
	game.boss.set_physics_process(true)
	game.boss.state = HsEnemy.State.CHASE
	game.boss.model_root.position.y = 0.0
	game.boss.attack_cooldown = 0.2
	game.debug_teleport_player(Vector3(0.0, 0.05, 0.0), 0.0)
	game.player.face_target(game.boss)
	peak_enemies = _enemy_count()
	await _warmup()
	var boss := await _sample(6.0)
	_print_scene("BOSS", boss)
	game.fx.clear_effects()

	# 压测：90 小怪 + 2 精英
	game.debug_clear_wave()
	game.debug_spawn_horde(90, Vector3(0.0, 0.05, -2.0), 4.0, 10.0)
	game.debug_spawn_elite("shield", Vector3(-5.0, 0.05, -6.0))
	game.debug_spawn_elite("heavy", Vector3(5.0, 0.05, -6.0))
	game.debug_teleport_player(Vector3(0.0, 0.05, 5.0), 0.0)
	game.horde.set_combat_active(true)
	peak_enemies = _enemy_count()
	await _warmup()
	var stress := await _sample(6.0)
	_print_scene("STRESS_92", stress)

	var pass_p95 := float(wave["p95"]) <= 33.3
	var pass_dc := int(wave["draw_calls"]) <= 150
	var data := {
		"device": OS.get_processor_name(),
		"renderer": RenderingServer.get_video_adapter_name(),
		"api": RenderingServer.get_video_adapter_api_version(),
		"resolution": "1280x720",
		"vsync": "disabled",
		"max_fps": 0,
		"camera": "2.5D orthographic size=16.5, pitch -55deg",
		"wave3_peak": _dict(wave),
		"boss": _dict(boss),
		"stress_92": _dict(stress),
		"peak_enemies": peak_enemies,
		"loadavg": _loadavg(),
		"p95_pass_33_3ms": pass_p95,
		"dc_pass_150": pass_dc,
		"note": "real window; frames sampled over 8s/6s after 60-frame warmup; HUD visible; topdown rig",
	}
	var file := FileAccess.open(ProjectSettings.globalize_path(OUT_JSON), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "  "))
		file.close()
	print("HORDE_SOULS_PERF_OK wave3_avg=%.1f wave3_p95_ms=%.2f dc=%d peak=%d stress_avg=%.1f p95_pass=%s dc_pass=%s" % [
		float(wave["fps"]), float(wave["p95"]), int(wave["draw_calls"]), peak_enemies, float(stress["fps"]), str(pass_p95), str(pass_dc)])
	game.queue_free()
	await process_frame
	quit(0 if pass_p95 and pass_dc else 1)


func _enemy_count() -> int:
	return game.horde.alive_count() + game.enemies.size()


func _warmup() -> void:
	for i in 60:
		await process_frame
	samples.clear()


func _sample(seconds: float) -> Dictionary:
	samples.clear()
	var start := Time.get_ticks_usec()
	var last := start
	var frames := 0
	var last_dc := 0
	var last_obj := 0
	var last_prim := 0
	while float(Time.get_ticks_usec() - start) / 1_000_000.0 < seconds:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append(float(now - last) / 1000.0)
		last = now
		frames += 1
		last_dc = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		last_obj = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
		last_prim = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var elapsed := float(Time.get_ticks_usec() - start) / 1_000_000.0
	var sorted := samples.duplicate()
	sorted.sort()
	var p95 := _pct(sorted, 0.95)
	var p99 := _pct(sorted, 0.99)
	draw_calls = last_dc
	objects = last_obj
	primitives = last_prim
	return {
		"fps": float(frames) / maxf(elapsed, 0.001),
		"p95": p95,
		"p99": p99,
		"p95_fps": 1000.0 / p95 if p95 > 0.0 else 0.0,
		"draw_calls": last_dc,
		"objects": last_obj,
		"primitives": last_prim,
		"frames": frames,
		"seconds": elapsed,
		"enemies": _enemy_count(),
	}


func _pct(sorted: Array, p: float) -> float:
	if sorted.is_empty():
		return 0.0
	var index := clampi(int(float(sorted.size()) * p), 0, sorted.size() - 1)
	return float(sorted[index])


func _dict(result: Dictionary) -> Dictionary:
	return {
		"avg_fps": float(result["fps"]),
		"p95_ms": float(result["p95"]),
		"p99_ms": float(result["p99"]),
		"p95_fps": float(result["p95_fps"]),
		"draw_calls": int(result["draw_calls"]),
		"objects": int(result["objects"]),
		"primitives": int(result["primitives"]),
		"enemies": int(result["enemies"]),
		"frames": int(result["frames"]),
		"seconds": float(result["seconds"]),
	}


func _print_scene(name: String, result: Dictionary) -> void:
	print("PERF_%s avg_fps=%.1f p95_ms=%.2f p99_ms=%.2f p95_fps=%.1f dc=%d objects=%d prims=%d enemies=%d" % [
		name, float(result["fps"]), float(result["p95"]), float(result["p99"]), float(result["p95_fps"]),
		int(result["draw_calls"]), int(result["objects"]), int(result["primitives"]), int(result["enemies"])])


func _loadavg() -> String:
	var output: Array = []
	var code := OS.execute("sysctl", ["-n", "vm.loadavg"], output, true)
	if code == 0 and not output.is_empty():
		return String(output[0]).strip_edges()
	return "n/a"
