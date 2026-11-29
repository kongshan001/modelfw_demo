extends SceneTree

## T-20261126-033 10 s 3D gameplay capture (1920x1080, 15 fps, manual stepping).
## Run: godot --path godot-swarm-autobattler -s tools/video_swarm_3d.gd
## Frames: /tmp/swarmforge_3d_frames_1080/frame_0000.png ...
## Then encode MP4/GIF with ffmpeg.

const FRAME_DIR := "/tmp/swarmforge_3d_frames_1080"
const FPS := 15.0
const TOTAL := 150
const SHOP_FRAMES := 18
const RESULT_AT := 138

var sv: SubViewport
var holder: Control
var game
var saved := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(FRAME_DIR)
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
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw

	game.debug_set_view_mode("3d")
	game.debug_reset_shadows()
	game.debug_set_render_scale(1.0)
	game.debug_perf_overlay(false)
	game.debug_flood_scene()
	game.debug_show_toast("3D 视图 · 8 族 MultiMeshInstance3D · 3000 单位压测")
	for f in SHOP_FRAMES:
		await process_frame
		await RenderingServer.frame_post_draw
		_capture(f)
	game.debug_hide_toast()
	game.debug_video_start(3000)
	game.debug_get_view().set_speed(3.0)
	for f in range(SHOP_FRAMES, RESULT_AT):
		game.debug_video_frame(1.0 / FPS)
		await process_frame
		await RenderingServer.frame_post_draw
		_capture(f)
	game.debug_video_finish()
	for f in range(RESULT_AT, TOTAL):
		await process_frame
		await RenderingServer.frame_post_draw
		_capture(f)
	print("VIDEO3D_FRAMES=", saved, " dir=", FRAME_DIR)
	print("SWARM_VIDEO_3D_OK")
	game.queue_free()
	await process_frame
	sv.queue_free()
	quit(0)


func _capture(index: int) -> void:
	var img: Image = sv.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("VIDEO3D_FRAME_FAIL ", index)
		return
	var path := "%s/frame_%04d.png" % [FRAME_DIR, index]
	img.save_png(path)
	saved += 1
	if saved % 15 == 0:
		print("VIDEO3D_PROGRESS=", saved, " last=", path)
