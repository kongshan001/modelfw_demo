extends SceneTree
## 真实 GPU 截图：1920×1080 SubViewport（2D 画布 1280×720，GUI 按逻辑尺寸布局）。
## 用法：godot --path . -s tools/screenshot_forest_stream.gd
## 输出：docs/shots/*.png；末行 FOREST_STREAM_SHOTS_OK

const OUT := "res://docs/shots"
const SIZE := Vector2i(1920, 1080)

var vp: SubViewport
var main


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")


func _run() -> void:
	vp = SubViewport.new()
	vp.size = SIZE
	vp.size_2d_override = Vector2i(1280, 720)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(vp)
	main = load("res://scenes/main.tscn").instantiate()
	vp.add_child(main)
	await _settle(50)
	main.reset_demo()
	main.demo_set_hud_visible(false)
	main.demo_set_overlay("", false)

	var wide := {"yaw": 33.0, "pitch": 25.0, "dist": 24.0, "focus": Vector3(0.4, 1.45, 1.6)}

	main.demo_set_mode(true)
	_apply_layers_all(true)
	main.demo_set_time(15.5)
	main.demo_set_view(wide["yaw"], wide["pitch"], wide["dist"], wide["focus"])
	await _settle(30)
	await _shot("01_full_wide_1920x1080")

	main.demo_set_mode(false)
	main.demo_set_view(wide["yaw"], wide["pitch"], wide["dist"], wide["focus"])
	await _settle(20)
	await _shot("02_base_mesh_wide_1920x1080")

	main.demo_set_mode(true)
	_apply_layers_all(true)
	main.demo_set_time(16.8)
	main.demo_set_view(18.0, 14.0, 22.0, Vector3(0.0, 3.0, 0.5))
	await _settle(30)
	await _shot("03_fog_beams_1920x1080")

	main.demo_set_time(15.2)
	main.demo_set_view(7.0, 26.0, 9.5, Vector3(2.1, 0.15, 4.4))
	await _settle(24)
	await _shot("04_water_close_1920x1080")

	main.demo_set_time(16.0)
	main.demo_set_view(12.0, 20.0, 7.6, Vector3(-5.1, 0.9, 4.8))
	await _settle(24)
	await _shot("05_fire_close_1920x1080")

	main.demo_set_time(16.9)
	main.demo_set_view(12.0, 11.0, 14.0, Vector3(0.0, 3.2, 0.0))
	await _settle(24)
	await _shot("06_wind_dust_1920x1080")

	print("FOREST_STREAM_SHOTS_OK")
	quit(0)


func _apply_layers_all(on: bool) -> void:
	main.demo_set_layers_all(on)


func _settle(frames: int) -> void:
	for _i in range(maxi(1, frames)):
		await process_frame
	await RenderingServer.frame_post_draw


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	var path := OUT + "/" + shot_name + ".png"
	var err := image.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		printerr("FAILED save ", path, " err=", err)
	else:
		print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
