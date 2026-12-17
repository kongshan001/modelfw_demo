extends SceneTree
# 《星火暖屿》真实 GPU 性能（1280×720 SubViewport / GL Compatibility / vsync off）：
#   预热 60 帧 + 采样 300 帧；报 avg / P95 / P99 / max / dc / tris / objects / loadavg。
#   用例：title / overworld(篝火旁带提示) / fire_blow(37%) / fishing(收线) / build_mid(39/81) / win(满屋+结算)。
# 用法：godot --path godot-astra-game-replica --resolution 1280x720 -s tools/perf_astra_game.gd
# 写 docs/perf.json；末行 PERF_ASTRA_GAME_OK / PERF_ASTRA_GAME_FAIL。

const SIZE := Vector2i(1280, 720)
const OUT := "res://docs/perf.json"
const WARMUP := 60
const SAMPLES := 300
const MIN_AVG_FPS := 30.0
const MAX_P95_MS := 33.3
const GameSim = preload("res://scripts/game_sim.gd")

var _vp: SubViewport
var _scene: Node
var _results: Dictionary = {}


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode_sleep_usec = 0
	call_deferred("_run")


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _loadavg() -> String:
	var out := []
	var code: int = OS.execute("sysctl", ["-n", "vm.loadavg"], out)
	if code == 0 and out.size() > 0:
		return str(out[0]).strip_edges()
	return "n/a"


func _setup_case(key: String) -> Callable:
	# 返回一个「每帧 pin」回调（await 之后调用）：保持代表状态不漂移
	var sim: RefCounted = _scene.sim
	match key:
		"title":
			return func() -> void:
				pass
		"overworld":
			_scene.sim.begin_play()
			_scene.debug_set_player(-3.2, 4.35)
			_scene.debug_snap_camera()
			return func() -> void:
				pass
		"fire_blow":
			_scene.sim.begin_play()
			_scene.debug_set_player(GameSim.CAMPFIRE_POS.x, GameSim.CAMPFIRE_POS.y + 1.8)
			_scene.sim.enter_fire()
			_scene.debug_snap_camera()
			return func() -> void:
				sim.fire_step = 3
				sim.spark_in_tinder = true
				sim.scatter_count = 0
				sim.scatter_cd = 0.0
				sim.heat = 0.37
				sim.wind = 0.5
				sim.blowing = true
		"fishing":
			_scene.sim.begin_play()
			_scene.debug_set_player(GameSim.FISH_POS.x, GameSim.FISH_POS.y)
			_scene.sim.enter_fish()
			_scene.debug_snap_camera()
			return func() -> void:
				sim.fish_state = 3
				sim.tension = 0.62
				sim.distance = 2.4
				sim.reeling = true
		"build_mid":
			_scene.sim.begin_play()
			_scene.debug_set_player(GameSim.HOUSE_POS.x, GameSim.HOUSE_POS.y + 2.0)
			_scene.sim.enter_build()
			_scene.sim.build_count = 39
			_scene.debug_snap_camera()
			return func() -> void:
				sim.build_count = 39
		"win":
			_scene.sim.begin_play()
			_scene.debug_set_player(GameSim.HOUSE_POS.x, GameSim.HOUSE_POS.y + 2.0)
			_scene.sim.enter_build()
			_scene.sim.build_count = 81
			_scene.sim.build_done = true
			_scene.sim.house_done = true
			_scene.sim.tasks_done = {"fire": true, "fish": true, "house": true}
			_scene.sim.score = 1050
			_scene.sim.win_time = 12.0
			_scene.sim.mode = GameSim.Mode.WIN
			_scene.debug_snap_camera()
			return func() -> void:
				pass
	return func() -> void:
		pass


func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.size_2d_override = SIZE
	_vp.size_2d_override_stretch = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	await _wait(30)
	print("GPU=", RenderingServer.get_video_adapter_name(), " vendor=", RenderingServer.get_video_adapter_vendor())
	var loadavg: String = _loadavg()
	print("method=", str(ProjectSettings.get_setting("rendering/renderer/rendering_method")), " loadavg=", loadavg)

	var cases: Array = ["title", "overworld", "fire_blow", "fishing", "build_mid", "win"]
	for key in cases:
		# 复位到 TITLE 再摆该用例
		_scene.sim.reset_state()
		_scene.debug_snap_camera()
		var pin: Callable = _setup_case(key)
		await _wait(6)
		pin.call()
		await _wait(WARMUP)
		var ms: Array[float] = []
		var last: int = Time.get_ticks_usec()
		for i in SAMPLES:
			await process_frame
			pin.call()
			var now: int = Time.get_ticks_usec()
			ms.append(float(now - last) / 1000.0)
			last = now
		ms.sort()
		var total := 0.0
		for v in ms:
			total += v
		var avg: float = total / float(ms.size())
		var p95: float = ms[clampi(int(float(ms.size()) * 0.95), 0, ms.size() - 1)]
		var p99: float = ms[clampi(int(float(ms.size()) * 0.99), 0, ms.size() - 1)]
		var mx: float = ms[ms.size() - 1]
		var fps: float = 1000.0 / avg
		var dc: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var objs: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		_results[key] = {
			"avg_ms": snappedf(avg, 0.01), "fps": snappedf(fps, 0.1),
			"p95_ms": snappedf(p95, 0.01), "p99_ms": snappedf(p99, 0.01),
			"max_ms": snappedf(mx, 0.01), "dc": dc, "tris": tris, "objects": objs,
			"required": true,
		}
		print("%s fps=%.1f avg=%.2fms p95=%.2fms p99=%.2fms max=%.2fms dc=%d tris=%d objs=%d" % [
			key, fps, avg, p95, p99, mx, dc, tris, objs])
		await _wait(8)

	var report := {
		"engine": str(Engine.get_version_info()["string"]),
		"gpu": RenderingServer.get_video_adapter_name(),
		"vendor": RenderingServer.get_video_adapter_vendor(),
		"method": str(ProjectSettings.get_setting("rendering/renderer/rendering_method")),
		"size": "1280x720",
		"viewport": "SubViewport 1280x720 (own_world_3d, 含 HUD 与程序化 3D)",
		"vsync": "off",
		"engine_max_fps": 0,
		"warmup_frames": WARMUP,
		"sample_frames": SAMPLES,
		"loadavg": loadavg,
		"thresholds": {"min_avg_fps": MIN_AVG_FPS, "max_p95_ms": MAX_P95_MS},
		"results": _results,
		"note": "Godot 4.6 GL Compatibility / Intel HD 6000；vsync off；SubViewport 1280×720。fire_blow/fishing 每帧 pin 在代表状态（37% 吹火 / 收线 62%）以测稳定帧时间；截图里的瞬时 FPS 不作为性能依据。",
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs"))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	else:
		printerr("cannot write ", OUT)

	var ok := true
	for k in _results.keys():
		var r: Dictionary = _results[k]
		if float(r["fps"]) < MIN_AVG_FPS or float(r["p95_ms"]) > MAX_P95_MS:
			ok = false
			printerr("below threshold: ", k, " fps=", r["fps"], " p95=", r["p95_ms"])
	print("PERF_ASTRA_GAME_OK" if ok else "PERF_ASTRA_GAME_FAIL")
	quit(0 if ok else 1)
