extends SceneTree
## Forward Mobile (Vulkan) lit stills + 96-frame turntable for the MP4/GIF.
## This machine's GL Compatibility path ignores every light node (verified by
## tools/diag_gl_lighting.gd), so sun + shadows are evidenced here instead.
##
## Run:
##   godot --path blender-godot-pipeline-test --rendering-method mobile \
##         --rendering-driver vulkan -s tools/capture_mobile.gd

const ORBIT_DIR := "/tmp/lantern_orbit_mobile_frames"
const ORBIT_FRAMES := 96
const TARGET := Vector3(0.0, 0.56, 0.0)

var main: Node3D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/shots"))
	DirAccess.make_dir_recursive_absolute(ORBIT_DIR)
	_clear_orbit()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("method=", RenderingServer.get_current_rendering_method(),
			" driver=", RenderingServer.get_current_rendering_driver_name(),
			" window=", DisplayServer.window_get_size())

	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(1.5).timeout

	main.set_hud_visible(true)
	main.set_debug_visible(false)
	main.set_camera(Vector3(2.45, 1.75, 3.0), Vector3(0.0, 0.55, 0.0))
	await _save("res://docs/shots/04_overview_mobile_lighting.png")

	main.set_camera(Vector3(-0.05, 1.10, 1.75), Vector3(-0.95, 0.60, 0.15))
	await _save("res://docs/shots/05_closeup_mobile_lighting.png")

	# 96-frame turntable (24 fps -> 4 s)
	for i in ORBIT_FRAMES:
		var a := TAU * float(i) / float(ORBIT_FRAMES) + 0.55
		var pos := Vector3(cos(a) * 2.35, 1.32 + 0.16 * sin(a * 2.0), sin(a) * 2.35)
		main.set_camera(pos, TARGET)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var err := img.save_png("%s/frame_%04d.png" % [ORBIT_DIR, i])
		if err != OK:
			printerr("save orbit frame failed: ", i, " err=", err)
		if i % 24 == 0:
			print("CAPTURE orbit frame=%d/%d" % [i, ORBIT_FRAMES])

	print("LANTERN_MOBILE_CAPTURE_OK stills=2 orbit_frames=%d" % ORBIT_FRAMES)
	quit(0)


func _save(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var err := img.save_png(path)
	print("SHOT %s %s err=%d" % [path, str(img.get_size()), err])


func _clear_orbit() -> void:
	var dir := DirAccess.open(ORBIT_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("frame_") and f.ends_with(".png"):
			dir.remove(f)
