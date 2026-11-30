extends SceneTree
## 真实窗口 1280×720 HUD 截图（非 SubViewport，FPS 与游戏内一致）。
## 用法：godot --path . --resolution 1280x720 -s tools/screenshot_hud_window.gd
const OUT := "res://docs/shots/09_debug_window_1280x720.png"
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 180:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(ProjectSettings.globalize_path(OUT))
	print("WINDOW_SHOT ", OUT, " ", img.get_width(), "x", img.get_height(), " err=", err)
	quit(0)
