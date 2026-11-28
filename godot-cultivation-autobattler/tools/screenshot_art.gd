extends SceneTree
## 真实 GPU 截图：1080x2400 设计稿 + 720x1600 缩放 + 9:19.5 裁切 + 25% 检视。
## 运行：godot --path godot-cultivation-autobattler -s tools/screenshot_art.gd

const OUT := "res://docs/shots/"
const W := 1080
const H := 2400

var sv: SubViewport
var preview


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	sv = SubViewport.new()
	sv.size = Vector2i(W, H)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	sv.transparent_bg = false
	root.add_child(sv)
	preview = load("res://scenes/art_preview.tscn").instantiate()
	sv.add_child(preview)
	for i in 4:
		await process_frame
	preview.frozen = true

	await _shot_at(2.2, "01_gameplay_1080x2400.png")
	await _shot_at(5.4, "02_gameplay_alt_1080x2400.png")

	# 720x1600 (9:20) — downscale of the same design for readability check
	var big := Image.load_from_file(ProjectSettings.globalize_path(OUT + "01_gameplay_1080x2400.png"))
	if big != null:
		var small := big.duplicate()
		small.resize(720, 1600, Image.INTERPOLATE_LANCZOS)
		small.save_png(ProjectSettings.globalize_path(OUT + "03_gameplay_720x1600.png"))
		var q := big.duplicate()
		q.resize(270, 600, Image.INTERPOLATE_LANCZOS)
		q.save_png(ProjectSettings.globalize_path(OUT + "05_gameplay_25pct_270x600.png"))
	# 9:19.5 safe area (crop 30 px top/bottom)
	if big != null:
		var safe := Image.create(W, H - 60, false, big.get_format())
		safe.blit_rect(big, Rect2i(0, 30, W, H - 60), Vector2i(0, 0))
		safe.save_png(ProjectSettings.globalize_path(OUT + "04_gameplay_1080x2340.png"))

	print("ART_SHOTS_OK")
	preview.queue_free()
	await process_frame
	sv.queue_free()
	quit(0)


func _shot_at(time: float, name: String) -> void:
	preview.set_time(time)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = sv.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("SHOT_FAIL ", name)
		return
	var path := ProjectSettings.globalize_path(OUT + name)
	img.save_png(path)
	print("SHOT ", name, " ", img.get_width(), "x", img.get_height())
