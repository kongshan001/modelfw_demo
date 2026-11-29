extends SceneTree

# 临时诊断工具（T-20261126-018）：导出 640×360 世界/合成纹理，定位水下黑线与描边噪点。
const MAIN_SCENE := "res://scenes/main.tscn"
var main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_position(Vector2i(40, 40))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await process_frame
	main = load(MAIN_SCENE).instantiate()
	root.add_child(main)
	await _frames(90)
	main.set_param("preset", 1)
	main.apply_camera_view(5.0, -3.0, 7.0, Vector3(0.0, -0.2, -2.0), true)
	main.prewarm_simulation(2.0)
	await _frames(10)
	await _save(main.composite_viewport, "/tmp/t018_under_post.png")
	main.set_param("debug", 1)
	await _frames(3)
	await _save(main.composite_viewport, "/tmp/t018_under_raw.png")
	await _save(main.viewport, "/tmp/t018_under_world.png")
	main.set_param("debug", 5)
	await _frames(3)
	await _save(main.composite_viewport, "/tmp/t018_under_mask.png")
	main.set_param("debug", 0)

	main.apply_camera_view(26.0, 60.0, 16.0, Vector3(0.0, 0.1, 0.0), false)
	main.prewarm_simulation(2.0)
	await _frames(5)
	await _save(main.composite_viewport, "/tmp/t018_above_post.png")
	await _save(main.viewport, "/tmp/t018_above_world.png")
	main.set_param("debug", 1)
	await _frames(3)
	await _save(main.composite_viewport, "/tmp/t018_above_raw.png")
	main.set_param("debug", 4)
	await _frames(3)
	await _save(main.composite_viewport, "/tmp/t018_above_outline.png")
	main.set_param("debug", 0)
	print("PROBE_DONE")
	quit(0)


func _save(vp: SubViewport, path: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	img.save_png(path)
	print("SAVE ", path, " ", img.get_size())


func _frames(n: int) -> void:
	for i in n:
		await process_frame
