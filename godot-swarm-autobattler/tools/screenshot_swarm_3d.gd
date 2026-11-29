extends SceneTree

## T-20261126-033 real-GPU 3D screenshots at 1920x1080.
## Run: godot --path godot-swarm-autobattler -s tools/screenshot_swarm_3d.gd
## Output: docs/shots/3d/*.png + last line SWARM_SHOTS_3D_OK

const OUT_DIR := "res://docs/shots/3d/"

var sv: SubViewport
var holder: Control
var game
var captured: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	sv = SubViewport.new()
	sv.size = Vector2i(1920, 1080)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(sv)
	holder = Control.new()
	holder.size = Vector2(1280, 720)
	holder.scale = Vector2(1.5, 1.5)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.add_child(holder)
	game = load("res://scenes/main.tscn").instantiate()
	holder.add_child(game)
	for i in 5:
		await process_frame

	game.debug_set_view_mode("3d")
	game.debug_reset_shadows()
	game.debug_set_render_scale(1.0)
	game.debug_perf_overlay(false)
	game.debug_hide_toast()

	# 01 — 3D shop preview (flood x100, 1500/side).
	game.debug_flood_scene()
	await _settle(30)
	await _shot("01_shop_3d.png")

	# 02 — 1000 units, live window then pause (clean flash).
	game.debug_mount_battle(1000, 0.0, false, false, false)
	await _settle(45)
	game.debug_get_view().set_paused(true)
	game.debug_clear_3d_flash()
	await _settle(12)
	await _shot("02_battle_3d_1000.png")

	# 03 — 3000 units clean still.
	game.debug_mount_battle(3000, 0.0, false, false, false)
	await _settle(55)
	game.debug_get_view().set_paused(true)
	game.debug_clear_3d_flash()
	await _settle(12)
	await _shot("03_battle_3d_3000.png")

	# 04 — 3000 units with the in-game perf HUD (live).
	game.debug_perf_overlay(true)
	game.debug_mount_battle(3000, 2.5, false, false, false)
	await _settle(45)
	await _shot("04_perf_3d_3000.png")
	game.debug_perf_overlay(false)

	# 05 — 2D fallback with the same mounted battle for comparison.
	game.debug_set_view_mode("2d")
	game.debug_mount_battle(3000, 2.5, false, false, false)
	await _settle(45)
	game.debug_get_view().set_paused(true)
	await _settle(12)
	await _shot("05_battle_2d_3000.png")

	# 06 — 3D 3000 with shadows forced on (degradation evidence).
	game.debug_set_view_mode("3d")
	game.debug_set_shadows(true)
	game.debug_mount_battle(3000, 2.5, false, false, false)
	await _settle(45)
	game.debug_get_view().set_paused(true)
	game.debug_clear_3d_flash()
	await _settle(12)
	await _shot("06_battle_3d_3000_shadows_on.png")
	game.debug_reset_shadows()

	print("SHOT3D_COUNT=", captured.size())
	for p in captured:
		print("SHOT3D_FILE=", p)
	print("SWARM_SHOTS_3D_OK")
	game.queue_free()
	await process_frame
	sv.queue_free()
	quit(0)


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw


func _shot(name: String) -> void:
	var path := ProjectSettings.globalize_path(OUT_DIR + name)
	var img: Image = sv.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("SHOT3D_FAIL empty ", name)
		return
	img.save_png(path)
	var size := img.get_size()
	var bytes := 0
	var f := FileAccess.open(path, FileAccess.READ)
	if f != null:
		bytes = f.get_length()
		f.close()
	print("SHOT3D %s %dx%d bytes=%d" % [name, int(size.x), int(size.y), bytes])
	captured.append(path)
	await process_frame
