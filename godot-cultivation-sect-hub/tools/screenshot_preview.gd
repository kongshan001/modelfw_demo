extends SceneTree
## Real-GPU art screenshots: 1080x2400 design + true 720x1600 viewport.
## 1080x2340 / 25% / grayscale / close-ups are post-processed from these.
## Run: godot --path godot-cultivation-sect-hub -s tools/screenshot_preview.gd

const PreviewScene = preload("res://scenes/preview.tscn")
const OUT := "res://docs/shots/"
const DESIGN := Vector2i(1080, 2400)


func _initialize() -> void:
	_run.call_deferred()


func _make_view(size: Vector2i) -> Dictionary:
	var sv := SubViewport.new()
	sv.size = size
	if size != DESIGN:
		sv.size_2d_override = DESIGN
		sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(sv)
	var p = PreviewScene.instantiate()
	sv.add_child(p)
	return {"sv": sv, "p": p}


func _shot(v: Dictionary, name: String, at: float) -> void:
	v["p"].set_time(at)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = (v["sv"] as SubViewport).get_texture().get_image()
	if img == null or img.is_empty():
		printerr("SHOT_FAIL ", name)
		return
	img.save_png(ProjectSettings.globalize_path(OUT + name))
	print("SHOT ", name, " ", img.get_width(), "x", img.get_height())


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for f in DirAccess.get_files_at(OUT):
		if f.begins_with("0") and f.ends_with(".png"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT + f))
	print("GPU ", RenderingServer.get_video_adapter_name())

	var a := _make_view(DESIGN)
	await process_frame
	await process_frame
	await _shot(a, "01_preview_1080x2400.png", 3.2)

	var b := _make_view(Vector2i(720, 1600))
	await process_frame
	await process_frame
	await _shot(b, "02_preview_720x1600.png", 6.4)

	await _shot(a, "03_preview_lingchao_1080x2400.png", 11.0)
	# close-ups for review (raw 1080 crops of real render; no upscaling)
	var img: Image = (a["sv"] as SubViewport).get_texture().get_image()
	var crops := [
		["04_detail_left_540x900.png", Rect2i(0, 560, 540, 900)],
		["05_detail_center_540x900.png", Rect2i(270, 880, 540, 900)],
		["06_detail_right_540x900.png", Rect2i(540, 560, 540, 900)],
	]
	for c in crops:
		var sub := img.get_region(c[1])
		sub.save_png(ProjectSettings.globalize_path(OUT + c[0]))
		print("CROP ", c[0], " ", sub.get_width(), "x", sub.get_height())
	print("SHOTS_OK")
	quit(0)
