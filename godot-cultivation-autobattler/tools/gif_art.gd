extends SceneTree
## 10 秒预览 GIF 帧：时间驱动（确定性），1080x2400 SubViewport 渲染后缩到 432x960。
## 运行：godot --path godot-cultivation-autobattler -s tools/gif_art.gd

const OUT := "res://docs/shots/frames/"
const W := 1080
const H := 2400
const OUT_W := 432
const OUT_H := 960
const FPS := 12
const SECONDS := 8.0

var sv: SubViewport
var preview


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for f in DirAccess.get_files_at(OUT):
		if f.begins_with("f_") and f.ends_with(".png"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(OUT + f))
	sv = SubViewport.new()
	sv.size = Vector2i(W, H)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(sv)
	preview = load("res://scenes/art_preview.tscn").instantiate()
	sv.add_child(preview)
	for i in 4:
		await process_frame
	preview.frozen = true
	var count := int(FPS * SECONDS)
	for i in count:
		preview.set_time(float(i) / FPS)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var img: Image = sv.get_texture().get_image()
		img.resize(OUT_W, OUT_H, Image.INTERPOLATE_LANCZOS)
		var path := ProjectSettings.globalize_path(OUT + "f_%03d.png" % i)
		img.save_png(path)
		if i % 12 == 0:
			print("GIF_FRAME ", i)
	print("GIF_FRAMES_OK ", count)
	preview.queue_free()
	await process_frame
	sv.queue_free()
	quit(0)
