extends SceneTree
## Real-GPU gameplay screenshots: 1080x2400 design + true 720x1600 viewport
## (subviewport 720x1600 with size_2d_override 1080x2400 = canvas_items stretch).
## Run: godot --path godot-cultivation-autobattler -s tools/screenshot_battle.gd

const BattleScene = preload("res://scenes/battle.tscn")
const OUT := "res://docs/shots/"
const DESIGN := Vector2i(1080, 2400)

var views: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _make_view(size: Vector2i) -> Dictionary:
	var sv := SubViewport.new()
	sv.size = size
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	sv.transparent_bg = false
	if size != DESIGN:
		sv.size_2d_override = DESIGN
		sv.size_2d_override_stretch = true
	root.add_child(sv)
	var b = BattleScene.instantiate()
	sv.add_child(b)
	views.append({"sv": sv, "b": b})
	return {"sv": sv, "b": b}


func _shot(v: Dictionary, name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = (v["sv"] as SubViewport).get_texture().get_image()
	if img == null or img.is_empty():
		printerr("SHOT_FAIL ", name)
		return
	img.save_png(ProjectSettings.globalize_path(OUT + name))
	print("SHOT ", name, " ", img.get_width(), "x", img.get_height())


func _advance_to_boss_telegraph(b, max_seconds: float) -> void:
	var left := max_seconds
	while left > 0.0:
		var cast: Dictionary = b.sim.boss.get("cast", {}) if not b.sim.boss.is_empty() else {}
		if not cast.is_empty() and str(cast.get("kind", "")) in ["molten", "pulse"]:
			b.debug_advance(0.35, 1.0 / 30.0)
			return
		b.debug_advance(0.25, 1.0 / 30.0)
		left -= 0.25


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var best_path := ProjectSettings.globalize_path("user://shijinxing_best_time_1_7.txt")
	if FileAccess.file_exists(best_path):
		DirAccess.remove_absolute(best_path)
	for old_name in ["01_title_1080x2400.png", "02_battle_w1_1080x2400.png", "03_battle_w3_1080x2400.png",
			"04_boss_telegraph_1080x2400.png", "05_victory_1080x2400.png", "06_defeat_1080x2400.png",
			"07_manual_cast_1080x2400.png", "08_battle_w3_720x1600.png", "09_boss_telegraph_720x1600.png",
			"10_boss_wake_720x1600.png", "11_trust_result_1080x2400.png"]:
		var op := ProjectSettings.globalize_path(OUT + old_name)
		if FileAccess.file_exists(op):
			DirAccess.remove_absolute(op)

	var main := _make_view(DESIGN)
	var b = main["b"]
	await process_frame
	await process_frame
	b.set_capture_mode(true)

	# 01 title
	await _shot(main, "01_title_1080x2400.png")

	# 02 wave 1
	b.debug_start(88001)
	b.sim.set_auto(true)
	b.sim.set_trust(false)
	b.sim.set_speed(1.0)
	b._refresh_ui()
	b.debug_advance(3.6, 1.0 / 60.0)
	await _shot(main, "02_battle_w1_1080x2400.png")

	# 03 wave 3
	b.debug_start(88002)
	b.sim.set_auto(true)
	b.sim.set_trust(false)
	b.sim.set_speed(1.0)
	b._refresh_ui()
	b.debug_advance(29.5, 1.0 / 30.0)
	await _shot(main, "03_battle_w3_1080x2400.png")

	# 04 boss wake (clear silhouette + HUD bar)
	b.debug_start(88003)
	b.sim.set_auto(true)
	b.sim.set_trust(false)
	b.sim.set_speed(1.0)
	b._refresh_ui()
	b.debug_advance(55.8, 1.0 / 30.0)
	await _shot(main, "04_boss_wake_1080x2400.png")

	# 05 boss + telegraphed skill
	_advance_to_boss_telegraph(b, 12.0)
	await _shot(main, "05_boss_telegraph_1080x2400.png")

	# 06 victory (same run): pop core, clear, result
	b.sim.debug_set_boss_hp_ratio(0.49)
	b.debug_advance(2.5, 1.0 / 30.0)
	b.sim.debug_clear_enemies()
	b.debug_advance(0.4, 1.0 / 30.0)
	await _shot(main, "06_victory_1080x2400.png")

	# 07 defeat (timeout with boss on field)
	b.debug_prepare_timeout_defeat()
	b.debug_advance(0.5, 1.0 / 30.0)
	await _shot(main, "07_defeat_1080x2400.png")

	# 08 manual mode, liuhuofu click
	b.debug_start(88007)
	b.sim.set_auto(false)
	b.sim.set_trust(false)
	b.sim.set_speed(1.0)
	b._refresh_ui()
	var clicked := false
	for i in 40:
		var cen: Dictionary = b.sim.get_ally("cen")
		var ready: bool = bool(b.sim.skill_state("cen")["ready"])
		var in_range := false
		for e in b.sim.enemies:
			if bool(e["alive"]) and Vector2(float(cen["x"]), float(cen["y"])).distance_to(
					Vector2(float(e["x"]), float(e["y"]))) <= 420.0:
				in_range = true
		if ready and in_range:
			b._on_card_pressed("cen")
			clicked = true
			break
		b.debug_advance(0.25, 1.0 / 60.0)
	if clicked:
		b.debug_advance(0.45, 1.0 / 60.0)
	await _shot(main, "08_manual_cast_1080x2400.png")
	print("SHOT manual_click=", clicked, " skills=", int(b.sim.stats["skills"]))

	# 09 wave 3 at true 720x1600
	var small := _make_view(Vector2i(720, 1600))
	var b2 = small["b"]
	await process_frame
	await process_frame
	b2.set_capture_mode(true)
	b2.debug_start(88011)
	b2.sim.set_auto(true)
	b2.sim.set_trust(false)
	b2.sim.set_speed(1.0)
	b2._refresh_ui()
	b2.debug_advance(29.5, 1.0 / 30.0)
	await _shot(small, "09_battle_w3_720x1600.png")

	# 10 boss wake at 720x1600
	b2.debug_start(88012)
	b2.sim.set_auto(true)
	b2.sim.set_trust(false)
	b2.sim.set_speed(1.0)
	b2._refresh_ui()
	b2.debug_advance(55.8, 1.0 / 30.0)
	await _shot(small, "10_boss_wake_720x1600.png")

	# 11 trust victory + 3s auto-restart countdown
	b.debug_start(88009)
	b.sim.set_auto(true)
	b.sim.set_trust(false)
	b.sim.set_speed(2.0)
	b._refresh_ui()
	b.debug_advance(27.0, 1.0 / 15.0)
	b._on_trust_pressed()
	b.sim.debug_clear_enemies()
	b.debug_advance(0.2, 1.0 / 30.0)
	await _shot(main, "11_trust_result_1080x2400.png")

	print("BATTLE_SHOTS_OK")
	for v in views:
		(v["b"] as Node).queue_free()
		(v["sv"] as Node).queue_free()
	await process_frame
	quit(0)
