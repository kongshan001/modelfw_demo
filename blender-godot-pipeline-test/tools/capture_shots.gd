extends SceneTree
## GL Compatibility 1280x720 stills (real GPU) for the pipeline test.
## This machine's GL path ignores all light nodes (see tools/diag_gl_lighting.gd),
## so GL stills prove import/material/collision/units, while the lit turntable
## and light/shadow evidence come from tools/capture_mobile.gd (Forward Mobile).
##
## Run: godot --path blender-godot-pipeline-test -s tools/capture_shots.gd

var main: Node3D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/shots"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("method=", RenderingServer.get_current_rendering_method(),
			" driver=", RenderingServer.get_current_rendering_driver_name(),
			" window=", DisplayServer.window_get_size())

	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.2).timeout

	# 1) overview with the verification HUD (GL path, lights not working locally)
	main.set_hud_visible(true)
	main.set_debug_visible(false)
	main.set_camera(Vector3(2.45, 1.75, 3.0), Vector3(0.0, 0.55, 0.0))
	await _save("res://docs/shots/01_overview_gl.png")

	# 2) clean close-up: palette, flat normals, pivot on ground
	main.set_camera(Vector3(-0.05, 1.10, 1.75), Vector3(-0.95, 0.60, 0.15))
	await _save("res://docs/shots/02_correct_closeup_gl.png")

	# 3) collision debug: green = trimesh-matched AABB, red = naive box on the wrong asset
	main.set_debug_visible(true)
	main.set_camera(Vector3(3.4, 1.5, 2.3), Vector3(0.15, 0.55, -0.1))
	await _save("res://docs/shots/03_collision_debug_gl.png")

	print("LANTERN_GL_CAPTURE_OK shots=3")
	quit(0)


func _save(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(path)
	print("SHOT %s %s err=%d" % [path, str(img.get_size()), err])
