extends SceneTree
## Reproduction: this Intel-Mac GL Compatibility path ignores every light node.
## Writes /tmp/diag_gl_*: baseline, sun off, ambient off, fill x10, red-cube control.
## Expected: only the red cube changes pixels; all light toggles are pixel-identical.
## Cross-reference: game-tech GT-R13 (Forward Mobile needed for real directional
## light/shadows on this machine).
##
## Run: godot --path blender-godot-pipeline-test -s tools/diag_gl_lighting.gd

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.0).timeout
	main.set_hud_visible(false)
	main.set_debug_visible(false)
	main.set_camera(Vector3(2.45, 1.75, 3.0), Vector3(0.0, 0.55, 0.0))
	var sun: DirectionalLight3D = main.get_node("Sun")
	var fill: OmniLight3D = main.get_node("Fill")
	var env: Environment = (main.get_node("WorldEnvironment") as WorldEnvironment).environment
	print("LIGHT_DIAG renderer=", RenderingServer.get_current_rendering_method(),
			" sun_energy=", sun.light_energy, " fill_energy=", fill.light_energy,
			" ambient_energy=", env.ambient_light_energy)

	# control: a red cube proves frames update
	await _shot("/tmp/diag_gl_00_baseline.png")
	var cube := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.2, 1.2, 1.2)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0, 0)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cube.mesh = mesh
	cube.material_override = mat
	cube.position = Vector3(0.0, 1.6, 1.4)
	main.add_child(cube)
	await _shot("/tmp/diag_gl_05_red_cube_control.png")
	cube.queue_free()
	await process_frame

	sun.visible = false
	await _shot("/tmp/diag_gl_01_sun_off.png")
	env.ambient_light_energy = 0.0
	await _shot("/tmp/diag_gl_02_ambient_off.png")
	fill.light_energy = 7.0
	await _shot("/tmp/diag_gl_03_fill_x10.png")
	print("LIGHT_DIAG_OK (compare md5 of the /tmp/diag_gl_*.png files)")
	quit(0)


func _shot(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(path)
	print("DIAG ", path)
