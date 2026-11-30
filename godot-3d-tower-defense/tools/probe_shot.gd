extends SceneTree

## Quick visual probe (dev): one 1280x720 frame to /tmp/td_probe.png.
## Run: godot --path godot-3d-tower-defense -s tools/probe_shot.gd

var sv: SubViewport
var game


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	sv = SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	game = load("res://scenes/main.tscn").instantiate()
	sv.add_child(game)
	for i in 10:
		await process_frame
	game.set_process(false)
	game.debug_add_gold(800)
	game.select_pad(2)
	game.build_tower_at_selected("cannon")
	game.select_pad(4)
	game.build_tower_at_selected("frost")
	game.select_pad(0)
	game.build_tower_at_selected("archer")
	game.debug_start_wave(3)
	for i in 200:
		game.debug_tick(0.05)
	game.select_pad(2)
	game.ui.pointer = Vector2(640, 360)
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = sv.get_texture().get_image()
	img.save_png("/tmp/td_probe.png")
	print("PROBE_OK ", img.get_size())
	quit(0)
