extends SceneTree
## 真实 GPU 截图（1280×720）：SDF 手电软阴影 / 半影 / 关灯 / 调试视图 / A-B / 潜行暴露。
## 用法：godot --path . --resolution 1280x720 -s tools/screenshot_stealth.gd
## 末行：EXTRACTION_STEALTH_SHOTS_OK count=N

const OUT := "res://docs/shots"
const SIZE := Vector2i(1280, 720)
const SAVE := "user://afterwave_stealth_capture_save.json"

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
	main.demo_start_raid()
	await _settle(20)
	main.demo_set_god(true)
	main.demo_freeze_rules(true)
	var enemies: Array = main.demo_get_enemies()
	for en in enemies:
		if is_instance_valid(en):
			en.player = null
			en.state = "PATROL"
			en.target_visible = false
			en.global_position = Vector2(2200, 1320)

	# 01 手电光锥（中庭：光束扫过基座/木箱，投出长影）
	await _pose(Vector2(860, 760), Vector2(1250, 720))
	main.demo_set_crosshair(_screen_of(Vector2(1250, 720)))
	main.hud.announce_time = 0.0
	await _settle(6)
	await _shot("stealth_01_beam_1280x720")

	# 02 墙角近实远柔半影（中庭木箱上角：光擦墙角，投出长影）
	await _pose(Vector2(950, 1110), Vector2(1150, 970))
	main.demo_set_crosshair(Vector2(-1, -1))
	main.hud.announce_time = 0.0
	await _settle(6)
	await _shot("stealth_02_corner_penumbra_1280x720")

	# 03 关闭手电（同一机位：仅剩近身微弱光晕）
	main.demo_set_flashlight(false)
	main.hud.announce_time = 0.0
	await _settle(4)
	await _shot("stealth_03_flashlight_off_1280x720")
	main.demo_set_flashlight(true)

	# 04 SDF 距离场调试
	main.demo_set_debug(1)
	main.hud.announce_time = 0.0
	await _settle(4)
	await _shot("stealth_04_sdf_debug_1280x720")

	# 05 360° 软阴影可见度调试
	await _pose(Vector2(950, 1110), Vector2(1150, 970))
	main.demo_set_debug(2)
	main.hud.announce_time = 0.0
	await _settle(4)
	await _shot("stealth_05_visibility_debug_1280x720")

	# 06 原始光锥 + 半影（不叠暮色）
	main.demo_set_debug(3)
	main.hud.announce_time = 0.0
	await _settle(4)
	await _shot("stealth_06_beam_debug_1280x720")
	main.demo_set_debug(0)

	# 07 A/B：旧 dusk_overlay 同机位对比
	await _pose(Vector2(860, 760), Vector2(1250, 720))
	main.demo_set_lighting_mode("dusk")
	main.demo_set_crosshair(_screen_of(Vector2(1250, 720)))
	main.hud.announce_time = 0.0
	await _settle(4)
	await _shot("stealth_07_ab_dusk_1280x720")
	main.demo_set_lighting_mode("sdf")

	# 08 潜行被发现：交火站位 + 暴露条 + 手电开
	for en in enemies:
		if is_instance_valid(en):
			en.player = main.demo_get_player()
	main.demo_set_manual_interaction(false)
	main.hud.announce_time = 0.0
	main.demo_stage_combat()
	await _settle(16)
	main.hud.announce_time = 0.0
	main.demo_set_crosshair(_screen_of(enemies[1].global_position))
	await _settle(2)
	await _shot("stealth_08_stealth_detected_1280x720")

	# 09 潜行隐蔽：关灯 + 脱离视线（HUD 隐蔽）
	main.demo_set_lighting_mode("sdf")
	await _pose(Vector2(560, 820), Vector2(880, 820))
	main.demo_set_flashlight(false)
	for en in enemies:
		if is_instance_valid(en):
			en.player = null
			en.state = "PATROL"
			en.target_visible = false
			en.global_position = Vector2(2200, 1320)
	main.demo_set_manual_interaction(true)
	main.hud.announce_time = 0.0
	main.demo_set_crosshair(Vector2(-1, -1))
	await _settle(12)
	await _shot("stealth_09_stealth_hidden_1280x720")

	# 10 新光照下的交火（开灯）
	main.demo_set_flashlight(true)
	for en in enemies:
		if is_instance_valid(en):
			en.player = main.demo_get_player()
	main.demo_set_manual_interaction(false)
	main.hud.announce_time = 0.0
	main.demo_stage_combat()
	await _settle(10)
	main.hud.announce_time = 0.0
	if is_instance_valid(enemies[0]) and enemies[0].is_alive():
		main.demo_set_crosshair(_screen_of(enemies[0].global_position))
		main.demo_fire_at(enemies[0].global_position)
	await _settle(1)
	await _shot("stealth_10_combat_sdf_1280x720")

	# 11/12 k 锐度对比（同一墙角位：k=48 硬边 vs k=6 松软半影）
	main.demo_set_manual_interaction(true)
	for en in enemies:
		if is_instance_valid(en):
			en.player = null
			en.state = "PATROL"
			en.target_visible = false
			en.global_position = Vector2(2200, 1320)
	await _pose(Vector2(950, 1110), Vector2(1150, 970))
	main.demo_set_crosshair(Vector2(-1, -1))
	main.demo_set_sdf_params({"k": 48.0})
	main.hud.announce_time = 0.0
	await _settle(4)
	await _shot("stealth_11_penumbra_k48_1280x720")
	main.demo_set_sdf_params({"k": 6.0})
	main.hud.announce_time = 0.0
	await _settle(4)
	await _shot("stealth_12_penumbra_k6_1280x720")
	main.demo_set_sdf_params({"k": 12.0})

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("EXTRACTION_STEALTH_SHOTS_OK count=%d" % _shots)
	quit(0)


func _pose(pos: Vector2, aim: Vector2) -> void:
	main.demo_teleport(pos)
	main.demo_aim_at(aim)
	main.hud.announce_time = 0.0
	await _settle(8)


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
