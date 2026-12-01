extends SceneTree

const WARM := 40
const SAMPLE := 2.0
var scene

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	call_deferred("_run")

func _run() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	scene.start_run(20261201)
	for i in 3:
		scene.debug_spawn_ordering_guest(["soup", "fish", "platter"][i], i)
	scene.sim.dishes = {"soup": 2, "fish": 2, "platter": 2}
	scene.debug_teleport(Vector3(0.3, 0.34, -1.2))
	await _wait(WARM)
	await _measure("full")
	scene.ui.visible = false
	await _measure("no_ui")
	scene.world.get_node("Lake").visible = false
	await _measure("no_ui_no_water")
	for n in scene.world.get_children():
		if n is MultiMeshInstance3D:
			n.visible = false
	await _measure("no_ui_no_water_no_mm")
	for n in scene.world.find_children("*", "CPUParticles3D", true, false):
		n.visible = false
	for n in scene.world.find_children("*", "Sprite3D", true, false):
		n.visible = false
	await _measure("no_particles_sprites")
	scene.player.visible = false
	for g in scene.guests:
		g.visible = false
	await _measure("no_chars")
	scene.world.get_node("WorldEnvironment").environment = null
	await _measure("no_env")
	root.msaa_3d = Viewport.MSAA_DISABLED
	await _measure("no_msaa")
	quit(0)

func _measure(tag: String) -> void:
	var last := Time.get_ticks_usec()
	var start := last
	var frames := 0
	while float(Time.get_ticks_usec() - start) / 1000000.0 < SAMPLE:
		await process_frame
		frames += 1
		last = Time.get_ticks_usec()
	var secs := float(Time.get_ticks_usec() - start) / 1000000.0
	print("DIAG %-24s fps=%.1f dc=%d" % [tag, frames / secs, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])

func _wait(n: int) -> void:
	for i in n:
		await process_frame
