extends SceneTree

# Real-GPU 1280x720 screenshots for the README / QA bundle.
# Usage: godot --path godot-astra-vfx --resolution 1280x720 -s tools/screenshot_astra_vfx.gd

const OUT := "res://docs/shots"
const C := preload("res://scripts/fx_catalog.gd")

var scene: Node


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	await create_timer(0.3).timeout
	scene.set_auto(false)
	scene.set_loop_preview(false)
	await _run()
	print("ASTRA_VFX_SHOTS_OK")
	quit(0)


func _shot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var path := OUT.path_join(name)
	var err := img.save_png(path)
	if err != OK:
		push_error("save failed: " + path)
	else:
		print("SHOT ", path, " ", img.get_width(), "x", img.get_height())


func _run() -> void:
	# one hero shot per effect at its catalogued peak progress (full UI visible)
	var names := [
		"holy_pillars", "fire_domes", "void_beams", "red_pillars",
		"crescent_arcs", "star_fall", "fire_ice", "tide_swirl",
		"star_quake", "thunder_dual", "element_arrows", "eclipse_missile",
		"gold_five", "gold_abc", "five_shields", "molten_body",
		"burn_quake",
	]
	for i in C.count():
		var e: Dictionary = C.EFFECTS[i]
		scene.capture_pose(i, float(e["peak"]))
		await _shot("%02d_%s.png" % [i + 1, names[i]])

	# parameter-bench shot: hue-shifted, bigger, heavier
	scene.reset_params()
	scene.set_param("intensity", 1.25)
	scene.set_param("size", 1.2)
	scene.set_param("hue", 0.68)
	scene.set_param("amount", 1.5)
	scene.capture_pose(0, 0.45)
	await _shot("18_param_panel_tuned.png")

	# fullscreen (UI hidden) hero
	scene.reset_params()
	scene.set_fullscreen(true)
	scene.capture_pose(9, 0.72)
	await _shot("19_fullscreen_thunder_dual.png")

	# fullscreen five shields
	scene.capture_pose(14, 0.55)
	await _shot("20_fullscreen_five_shields.png")

	# overview: UI + fire domes at a later beat
	scene.set_fullscreen(false)
	scene.capture_pose(1, 0.36)
	await _shot("21_fire_domes_build.png")
