extends SceneTree
## Deterministic 12fps frame capture for two 12-13s gameplay clips:
##   intro (x1, manual liuhuofu click) and boss (x2, spawn->core->victory).
## Rendered at 540x1200 (canvas 1080x2400 via size_2d_override).
## Run: godot --path godot-cultivation-autobattler -s tools/gif_battle.gd

const BattleScene = preload("res://scenes/battle.tscn")
const OUT_ROOT := "res://docs/shots/"
const FPS := 12

var sv: SubViewport
var battle


func _initialize() -> void:
	_run.call_deferred()


func _clear_frames(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("f_") and f.ends_with(".png"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(dir + f))


func _save_frame(dir: String, idx: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = sv.get_texture().get_image()
	if img == null or img.is_empty():
		printerr("GIF_FRAME_FAIL ", idx)
		return
	img.save_png(ProjectSettings.globalize_path(dir + "f_%03d.png" % idx))


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var best_path := ProjectSettings.globalize_path("user://shijinxing_best_time_1_7.txt")
	if FileAccess.file_exists(best_path):
		DirAccess.remove_absolute(best_path)
	sv = SubViewport.new()
	sv.size = Vector2i(540, 1200)
	sv.size_2d_override = Vector2i(1080, 2400)
	sv.size_2d_override_stretch = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(sv)
	battle = BattleScene.instantiate()
	sv.add_child(battle)
	for i in 4:
		await process_frame
	battle.set_capture_mode(true)

	# ---- clip 1: x1, auto OFF, manual liuhuofu click -------------------------
	var dir1 := OUT_ROOT + "frames_intro/"
	_clear_frames(dir1)
	battle.debug_start(99001)
	battle.sim.set_auto(false)
	battle.sim.set_trust(false)
	battle.sim.set_speed(1.0)
	battle._refresh_ui()
	var clicked := false
	var count1 := 12 * FPS
	for i in count1:
		if not clicked and i >= 18:
			var cen: Dictionary = battle.sim.get_ally("cen")
			var ready: bool = bool(battle.sim.skill_state("cen")["ready"])
			var in_range := false
			for e in battle.sim.enemies:
				if bool(e["alive"]) and Vector2(float(cen["x"]), float(cen["y"])).distance_to(
						Vector2(float(e["x"]), float(e["y"]))) <= 420.0:
					in_range = true
			if ready and in_range:
				battle._on_card_pressed("cen")
				clicked = true
				print("GIF_MANUAL_CLICK frame=", i, " t=", float(battle.sim.time))
		battle.advance_capture(1.0 / FPS)
		await _save_frame(dir1, i)
		if i % 24 == 0:
			print("GIF_INTRO ", i)
	print("GIF_INTRO_DONE frames=", count1, " clicked=", clicked, " t=", float(battle.sim.time))

	# ---- clip 2: x2 boss spawn -> core -> victory ----------------------------
	var dir2 := OUT_ROOT + "frames_boss/"
	_clear_frames(dir2)
	battle.debug_start(99002)
	battle.sim.set_auto(true)
	battle.sim.set_trust(false)
	battle.sim.set_speed(1.0)
	battle._refresh_ui()
	battle.debug_advance(55.0, 1.0 / 10.0)
	battle.sim.set_speed(2.0)
	battle._refresh_ui()
	var count2 := 13 * FPS
	for i in count2:
		battle.advance_capture(1.0 / FPS)
		await _save_frame(dir2, i)
		if i % 24 == 0:
			print("GIF_BOSS ", i, " t=", float(battle.sim.time))
	print("GIF_BOSS_DONE frames=", count2, " t=", float(battle.sim.time),
		" result=", str(battle.sim.result))
	print("GIF_FRAMES_OK intro=%d boss=%d" % [count1, count2])
	battle.queue_free()
	await process_frame
	sv.queue_free()
	await process_frame
	quit(0)
