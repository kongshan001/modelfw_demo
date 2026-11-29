extends SceneTree
var sv: SubViewport
var holder: Control
var game
func _initialize(): _run.call_deferred()
func _run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	sv = SubViewport.new()
	sv.size = Vector2i(1920, 1080)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(sv)
	holder = Control.new()
	holder.size = Vector2(1280, 720)
	holder.scale = Vector2(1.5, 1.5)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(holder)
	game = load("res://scenes/main.tscn").instantiate()
	holder.add_child(game)
	for i in 5: await process_frame
	game.debug_set_view_mode("3d")
	game.debug_flood_scene()
	for i in 30: await process_frame
	await RenderingServer.frame_post_draw
	_save("/tmp/3d_shop.png")
	game.debug_mount_battle(1000, 0.0, false, false, false)
	for i in 45: await process_frame
	game.debug_get_view().set_paused(true)
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	_save("/tmp/3d_1000.png")
	game.debug_mount_battle(3000, 2.5, false, true, false)
	for i in 45: await process_frame
	game.debug_get_view().set_paused(true)
	for i in 15: await process_frame
	await RenderingServer.frame_post_draw
	_save("/tmp/3d_3000.png")
	print("STATS=", game.debug_3d_stats())
	print("SHOT3D_PROBE_OK")
	game.queue_free()
	await process_frame
	quit(0)
func _save(path):
	var img = sv.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("EMPTY")
		return
	img.save_png(path)
	print("SAVED ", path, " ", img.get_size())
