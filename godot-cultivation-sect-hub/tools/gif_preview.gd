extends SceneTree
## Deterministic 12s / 20fps frame capture for GIF+MP4 (540x1200 viewport).
## Preview is driven by set_time(t) so koi/flame/leaf/VFX are reproducible.
## Run: godot --path godot-cultivation-sect-hub -s tools/gif_preview.gd
## Then encode with ffmpeg (see README).

const PreviewScene = preload("res://scenes/preview.tscn")
const FRAMES_DIR := "res://docs/shots/frames/"
const FPS := 20
const SECONDS := 12
const START_T := 2.0


func _initialize() -> void:
	_run.call_deferred()


func _save_frame(idx: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = sv.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("GIF_FRAME_FAIL ", idx)
		return
	img.save_png(ProjectSettings.globalize_path(FRAMES_DIR + "f_%03d.png" % idx))


var sv: SubViewport


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FRAMES_DIR))
	for f in DirAccess.get_files_at(FRAMES_DIR):
		if f.begins_with("f_") and f.ends_with(".png"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(FRAMES_DIR + f))
	sv = SubViewport.new()
	sv.size = Vector2i(540, 1200)
	sv.size_2d_override = Vector2i(1080, 2400)
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(sv)
	var p = PreviewScene.instantiate()
	sv.add_child(p)
	for i in 6:
		await process_frame
	p.set_time(START_T)
	var count := FPS * SECONDS
	for i in count:
		p.set_time(START_T + float(i) / float(FPS))
		await _save_frame(i)
		if i % 40 == 0:
			print("GIF ", i)
	print("GIF_FRAMES_DONE ", count)
	quit(0)
