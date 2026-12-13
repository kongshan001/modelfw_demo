extends SceneTree

# Real-GPU 1280x720 screenshots for the README/QA bundle.
# Usage: godot --path godot-blender-fx-lab --resolution 1280x720 -s tools/capture_shots.gd

const OUT := "res://docs/shots"
var scene


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await create_timer(1.0).timeout
	scene.set_auto(false)
	await _run()
	print("FX_LAB_SHOTS_OK")
	quit(0)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := OUT.path_join(name)
	var err := img.save_png(path)
	if err != OK:
		push_error("save failed: " + path)
	else:
		print("SHOT ", path, " ", img.get_width(), "x", img.get_height())


func _reset_fx() -> void:
	scene.set_source(0)
	scene.set_ui_visible(false)
	scene.set_auto(false)
	scene.reset_params()
	scene.set_camera_preset(0, true)
	await _wait(0.25)


func _run() -> void:
	await _reset_fx()
	await _wait(0.8)
	await _shot("01_pond_wide.png")

	scene.set_camera_preset(1, true)
	await _wait(0.7)
	await _shot("02_koi_school.png")

	scene.set_camera_preset(2, true)
	scene.set_source(0)
	await _wait(0.6)
	await _shot("03_ribbon_blender.png")

	scene.trigger_slash()
	await _wait(0.17)
	await _shot("04_slash_arc.png")

	scene.set_camera_preset(3, true)
	scene.trigger_ring()
	await _wait(0.62)
	await _shot("05_magic_ring.png")

	scene.set_camera_preset(0, true)
	scene.set_ui_visible(true)
	await _wait(0.5)
	await _shot("06_parameter_panel.png")

	scene.set_ui_visible(false)
	scene.set_camera_preset(2, true)
	scene.set_source(1)
	await _wait(0.7)
	await _shot("07_ribbon_procedural.png")

	scene.set_source(0)
	scene.trigger_slash()
	await _wait(0.16)
	await _shot("08_comparison_blender.png")

	scene.set_source(1)
	scene.trigger_slash()
	await _wait(0.16)
	await _shot("09_comparison_proc.png")

	# a lively mixed showreel still: both effects over the pond
	scene.set_source(0)
	scene.set_ui_visible(false)
	scene.set_camera_preset(0, true)
	scene.trigger_slash()
	scene.trigger_ring()
	await _wait(0.30)
	await _shot("10_combined_showreel.png")

	# same camera + frozen fish clock, both sources (A/B pair)
	await _wait(2.4)
	scene.set_camera_preset(1, true)
	scene.set_source(0)
	scene.set_fish_frozen(true)
	await _wait(0.5)
	await _shot("11_fish_blender.png")
	scene.set_source(1)
	await _wait(0.5)
	await _shot("12_fish_procedural.png")
	scene.set_fish_frozen(false)
