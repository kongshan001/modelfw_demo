extends SceneTree
## 真实 GPU 截图（1280×720）：基地 / 地图 / 搜箱 / 交火 ×2 / 背包 / 撤离 / 成功结算 / 阵亡结算。
## 用法：godot --path . -s tools/screenshot_extraction.gd
## 末行：EXTRACTION_SHOTS_OK count=N

const OUT := "res://docs/shots"
const SIZE := Vector2i(1280, 720)
const SAVE := "user://afterwave_capture_save.json"

var vp: SubViewport
var main
var _shots := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	call_deferred("_run")


func _run() -> void:
	vp = SubViewport.new()
	vp.size = SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(vp)
	main = load("res://scenes/main.tscn").instantiate()
	vp.add_child(main)
	await _settle(10)
	main.demo_use_save_path(SAVE)
	main.demo_seed_state()
	await _settle(14)
	await _shot("01_base_1280x720")

	main.demo_start_raid()
	await _settle(24)
	main.demo_set_god(true)
	main.demo_teleport(Vector2(720, 790))
	main.demo_aim_at(Vector2(1150, 720))
	await _settle(22)
	main.demo_set_crosshair(_screen_of(Vector2(1015, 735)))
	await _settle(2)
	await _shot("02_map_1280x720")

	main.hud.announce_time = 0.0
	main.demo_loot_setup()
	await _settle(10)
	main.demo_search_chest(0, 0.55)
	main.demo_set_crosshair(_screen_of(main.demo_get_chests()[0].global_position) + Vector2(44, -36))
	await _settle(5)
	await _shot("03_search_1280x720")

	main.demo_set_manual_interaction(false)
	main.hud.announce_time = 0.0
	main.demo_stage_combat()
	await _settle(8)
	var enemies: Array = main.demo_get_enemies()
	if enemies.size() > 0 and is_instance_valid(enemies[0]):
		main.demo_set_crosshair(_screen_of(enemies[0].global_position))
		main.demo_fire_at(enemies[0].global_position)
	await _settle(1)
	await _shot("04_combat_1280x720")
	await _settle(2)
	if enemies.size() > 1 and is_instance_valid(enemies[1]):
		main.demo_set_crosshair(_screen_of(enemies[1].global_position))
		main.demo_fire_at(enemies[1].global_position)
	await _settle(1)
	await _shot("04b_combat_1280x720")

	main.demo_add_demo_loot()
	main.demo_open_backpack()
	var pack = main.demo_get_backpack()
	var inv = main.demo_get_inventory()
	if pack != null:
		var sel := 0
		for i in range(inv.entries.size()):
			if inv.entries[i]["id"] == "scope_mini":
				sel = int(inv.entries[i]["y"]) * 6 + int(inv.entries[i]["x"])
		pack.selected_index = sel
		pack.hover_pos = Vector2(640, 420)
		pack.refresh()
	await _settle(8)
	await _shot("05_backpack_1280x720")
	main.demo_close_backpack()
	await _settle(2)

	main.demo_set_manual_interaction(false)
	main.demo_freeze_rules(false)
	main.hud.announce_time = 0.0
	for en in enemies:
		if is_instance_valid(en) and en.is_alive():
			en.player = null
			en.state = "PATROL"
			en.target_visible = false
			en.alert_flash = 0.0
	main.demo_extraction_setup()
	main.demo_set_manual_interaction(false)
	await _settle(4)
	main.demo_force_extraction_progress(1.72)
	main.demo_set_crosshair(Vector2(640, 300))
	await _settle(3)
	await _shot("06_extraction_1280x720")

	main.demo_finish(true, "撤离成功")
	await _settle(10)
	await _shot("07_result_success_1280x720")

	main.demo_start_raid()
	await _settle(18)
	main.hud.announce_time = 0.0
	main.demo_add_demo_loot()
	main.demo_set_manual_interaction(true)
	main.demo_finish(false, "阵亡")
	await _settle(10)
	await _shot("08_result_death_1280x720")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("EXTRACTION_SHOTS_OK count=%d" % _shots)
	quit(0)


func _screen_of(world_pos: Vector2) -> Vector2:
	var cam: Camera2D = main.camera
	return (world_pos - cam.get_screen_center_position()) * cam.zoom + Vector2(640, 360)


func _settle(frames: int) -> void:
	for _i in range(maxi(1, frames)):
		await process_frame
	await RenderingServer.frame_post_draw


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = vp.get_texture().get_image()
	var path := OUT + "/" + shot_name + ".png"
	var err := image.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		printerr("FAILED save ", path, " err=", err)
		quit(1)
		return
	_shots += 1
	print("SHOT ", path, " ", image.get_width(), "x", image.get_height())
