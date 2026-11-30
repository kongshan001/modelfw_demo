extends SceneTree

## 1280×720 真实 GPU 峰值性能探针：9 塔 Lv2 + 30 高血量敌人 + Boss + VFX。
## Run: godot --path godot-3d-tower-defense --resolution 1280x720 -s tools/perf_td.gd
## Last line: TD_PERF_OK / TD_PERF_WARN

const D := preload("res://scripts/td_data.gd")

var game


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await process_frame
	game.set_process(false)
	game.start_run(424242)
	game.debug_add_gold(9000)
	var kinds: Array[String] = ["archer", "cannon", "frost", "storm"]
	for pad in range(9):
		game.select_pad(pad)
		game.build_tower_at_selected(kinds[pad % kinds.size()])
	for tw in game.towers:
		while tw.level < 2:
			game.select_tower(tw)
			if not game.upgrade_selected():
				break
	game.debug_start_wave(6)
	game.debug_clear_spawn_queue()
	game.debug_force_lives(200)
	game.state = "wave"
	game.wave_index = 5
	game.wave_total = 31
	game.wave_cleared = 0
	for i in range(30):
		var kind := "walker"
		if i % 7 == 3:
			kind = "iron"
		elif i % 5 == 2:
			kind = "runner"
		elif i % 9 == 8:
			kind = "summoner"
		game.debug_spawn_enemy(kind, 6.0 + float(i) * 2.35, 46.0, 1.0)
	var boss = game.debug_spawn_enemy("boss", 22.0, 1.0, 1.0)
	game.boss = boss
	game.clear_selection()
	game.ui.pointer = Vector2(-9999, -9999)
	game.world.set_camera(Vector3(0.5, 0.6, 1.2), 49.0, -4.0)
	for i in range(30):
		game.debug_tick(1.0 / 60.0)
		await process_frame
	# 预热 60 帧
	for i in range(60):
		game.debug_tick(1.0 / 60.0)
		await process_frame
	var times: Array[float] = []
	var dcs: Array[int] = []
	var objs: Array[int] = []
	var max_enemies := 0
	var max_proj := 0
	var sample := 480
	for i in range(sample):
		var t0 := Time.get_ticks_usec()
		game.debug_tick(1.0 / 60.0)
		await process_frame
		var dt := float(Time.get_ticks_usec() - t0) / 1000.0
		times.append(dt)
		dcs.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		objs.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		max_enemies = maxi(max_enemies, game.enemies.size())
		var active := 0
		for p in game.projectiles:
			if p != null and p.active:
				active += 1
		max_proj = maxi(max_proj, active)
		if game.state == "lost":
			break
	times.sort()
	var sum := 0.0
	for v in times:
		sum += v
	var avg_ms := sum / maxf(1.0, float(times.size()))
	var p95 := times[int(times.size() * 0.95)] if times.size() > 0 else 0.0
	var p99 := times[int(times.size() * 0.99)] if times.size() > 0 else 0.0
	var worst := times[times.size() - 1] if times.size() > 0 else 0.0
	var dc_sum := 0
	var dc_max := 0
	for v in dcs:
		dc_sum += v
		dc_max = maxi(dc_max, v)
	var obj_max := 0
	for v in objs:
		obj_max = maxi(obj_max, v)
	var avg_fps := 1000.0 / maxf(0.001, avg_ms)
	print("PERF avg_fps=%.1f avg_ms=%.2f p95=%.2f p99=%.2f max=%.2f dc_avg=%.1f dc_max=%d objects_max=%d enemies_peak=%d projectiles_peak=%d towers=%d samples=%d" % [
		avg_fps, avg_ms, p95, p99, worst, float(dc_sum) / maxf(1.0, float(dcs.size())), dc_max,
		obj_max, max_enemies, max_proj, game.towers.size(), times.size()])
	var data := {
		"engine": "Godot 4.6.stable.official.89cea1439",
		"renderer": "GL Compatibility / OpenGL 4.1",
		"resolution": "1280x720",
		"vsync": false,
		"device": "Intel HD Graphics 6000",
		"avg_fps": snappedf(avg_fps, 0.1),
		"avg_ms": snappedf(avg_ms, 0.01),
		"p95_ms": snappedf(p95, 0.01),
		"p99_ms": snappedf(p99, 0.01),
		"max_ms": snappedf(worst, 0.01),
		"draw_calls_avg": snappedf(float(dc_sum) / maxf(1.0, float(dcs.size())), 0.1),
		"draw_calls_max": dc_max,
		"objects_max": obj_max,
		"enemies_peak": max_enemies,
		"projectiles_peak": max_proj,
		"towers": game.towers.size(),
		"samples": times.size(),
		"state": game.state,
		"note": "Peak fixture: 9 towers Lv2, 30 x 46x-HP enemies, Boss, VFX; simulated with 1/60 debug_tick per rendered frame.",
	}
	var f := FileAccess.open("res://docs/perf_td.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()
	if avg_fps >= 30.0 and p95 <= 33.3:
		print("TD_PERF_OK")
		game.queue_free()
		await process_frame
		quit(0)
	else:
		print("TD_PERF_WARN avg_fps=%.1f p95=%.2f" % [avg_fps, p95])
		game.queue_free()
		await process_frame
		quit(2)
