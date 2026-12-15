extends SceneTree
const SIZE := Vector2i(1280, 720)
var _vp: SubViewport
var _scene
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
	root.add_child(_vp)
	_scene = load("res://scenes/main.tscn").instantiate()
	_vp.add_child(_scene)
	_scene.autoplay = true
	_scene.start_game()
	await _wait(90)
	var env: Environment = _scene.get_node("WorldEnv").environment
	await _measure("baseline")
	_scene.hud.visible = false
	await _measure("hud_off")
	_scene.hud.visible = true
	env.glow_enabled = false
	await _measure("glow_off")
	_scene.hud.visible = false
	await _measure("glow_off+hud_off")
	_scene.world._cloud.visible = false
	await _measure("+cloud_off")
	_scene.world.visible = false
	await _measure("+world_off")
	env.background_mode = Environment.BG_COLOR
	await _measure("+sky_off")
	_scene.mecha.visible = false
	_scene.enemy_view.visible = false
	_scene.vfx.visible = false
	await _measure("+mecha/enemy/vfx off")
	quit(0)
func _measure(label: String) -> void:
	for i in 30:
		await process_frame
	var last: int = Time.get_ticks_usec()
	var total: float = 0.0
	var n: int = 150
	var dc: float = 0.0
	for i in n:
		await process_frame
		var now: int = Time.get_ticks_usec()
		total += float(now - last) / 1000.0
		last = now
		dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var avg: float = total / float(n)
	print("%-24s avg=%.2fms fps=%.1f dc=%.0f" % [label, avg, 1000.0 / avg, dc / float(n)])
func _wait(n: int) -> void:
	for i in n:
		await process_frame
