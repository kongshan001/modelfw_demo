extends SceneTree

var sv: SubViewport
var game

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	sv = SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	game = load("res://scenes/main.tscn").instantiate()
	sv.add_child(game)
	for i in 10:
		await process_frame
	game.set_process(false)
	game.ui._banner_t = 0.0
	game.ui._toast_t = 0.0
	game.world.set_camera(Vector3(0, 0.6, 0), 46.0, -4.0)
	game.fx.explosion(Vector3(0, 0.5, 0), Color(1.0, 0.45, 0.1), 9.0)
	game.fx.glow(Vector3(0, 3, 0), Color(0.4, 1.0, 0.8, 1.0), 8.0, 5.0)
	game.fx.beam(Vector3(-5, 4, 0), Vector3(5, 4, 0), Color(1, 0.4, 0.9), 0.4, 5.0)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	sv.get_texture().get_image().save_png("/tmp/td_vfx_probe.png")
	print("VFX_PROBE_OK")
	quit(0)
