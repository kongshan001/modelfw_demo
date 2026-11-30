extends SceneTree

## 真实 GPU 性能采样：1280×720，满载波次（24 鸡 + 首领 + 小怪），
## 60 帧预热 + 480 帧采样；输出 avg/P95/P99/1% low、draw calls、峰值单位。
## godot --path godot-chicken-farm-battle --resolution 1280x720 -s tools/perf_chicken.gd

const WARMUP := 60
const SAMPLES := 480
const D = preload("res://scripts/chicken_data.gd")

var vp: SubViewport
var scene: Node


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	vp = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	scene = load("res://scenes/main.tscn").instantiate()
	vp.add_child(scene)
	await process_frame
	await create_timer(0.5).timeout
	scene.tool_demo_battle()
	scene.tool_set_wave(6)
	scene.sim.spawn_queue.clear()
	# 固定满载：首领 + 20 小怪/精英，慢速让编队密度在采样期保持
	scene.tool_spawn("boss", Vector2(900, 366))
	var spots := [
		Vector2(1010, 300), Vector2(1040, 350), Vector2(1050, 420), Vector2(1080, 380),
		Vector2(1110, 320), Vector2(1120, 440), Vector2(1150, 360), Vector2(1180, 400),
		Vector2(980, 330), Vector2(990, 430), Vector2(940, 300), Vector2(950, 450),
		Vector2(880, 280), Vector2(890, 460), Vector2(840, 340), Vector2(830, 410)
	]
	for i in spots.size():
		scene.tool_spawn("golem" if i % 5 == 0 else ("fang" if i % 2 == 0 else "slime"), spots[i])
	scene.tool_set_speed(0.25)
	await process_frame
	await create_timer(0.3).timeout

	for i in WARMUP:
		await process_frame

	var times: Array[float] = []
	var dcs: Array[int] = []
	var peak_units := 0
	var last := Time.get_ticks_usec()
	for i in SAMPLES:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := float(now - last) / 1000.0
		last = now
		times.append(ms)
		dcs.append(int(RenderingServer.get_rendering_info(
			RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
		peak_units = maxi(peak_units, scene.sim.alive_chickens() + scene.sim.alive_monsters())
	var total := 0.0
	var worst := 0.0
	for ms in times:
		total += ms
		worst = maxf(worst, ms)
	var avg_fps := float(SAMPLES) / maxf(0.0001, total / 1000.0)
	times.sort()
	var p95 := times[int(times.size() * 0.95)]
	var p99 := times[int(times.size() * 0.99)]
	var p50 := times[int(times.size() * 0.50)]
	var min_fps := 1000.0 / maxf(0.001, worst)
	var dc_sum := 0
	var dc_peak := 0
	for d in dcs:
		dc_sum += d
		dc_peak = maxi(dc_peak, d)
	var dc_avg := float(dc_sum) / float(dcs.size())
	var adapter := RenderingServer.get_video_adapter_name()
	var data := {
		"timestamp": Time.get_datetime_string_from_system(),
		"resolution": "1280x720",
		"renderer": "GL Compatibility",
		"adapter": adapter,
		"warmup_frames": WARMUP,
		"samples": SAMPLES,
		"staged": "wave6 boss + 16 staged monsters, sim speed 0.25, demo roster 24 chickens",
		"avg_fps": avg_fps,
		"p50_ms": p50,
		"p95_ms": p95,
		"p99_ms": p99,
		"min_fps": min_fps,
		"draw_calls_avg": dc_avg,
		"draw_calls_peak": dc_peak,
		"peak_units": peak_units,
		"node_count": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"object_count": Performance.get_monitor(Performance.OBJECT_COUNT)
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var f := FileAccess.open("res://docs/perf_T-20261130-015.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	print("CHICKEN_PERF avg_fps=%.1f p50=%.2fms p95=%.2fms p99=%.2fms min_fps=%.1f dc_avg=%.1f dc_peak=%d units=%d" % [
		avg_fps, p50, p95, p99, min_fps, dc_avg, dc_peak, peak_units])
	var ok := avg_fps >= 30.0 and p95 <= 33.3
	print("CHICKEN_PERF_OK" if ok else "CHICKEN_PERF_LOW")
	quit(0 if ok else 1)
