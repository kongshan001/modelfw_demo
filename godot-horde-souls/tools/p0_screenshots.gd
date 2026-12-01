extends SceneTree

# P0 玩法整改证据截图（1280×720 真 GPU SubViewport）：
# 2.5D 群怪、四段回旋斩、精英破防、完美闪避、Boss 破防、终结镜头、A/B 机位。
# godot --path godot-horde-souls --resolution 1280x720 -s tools/p0_screenshots.gd

const OUT_DIR := "res://docs/p0-gameplay/shots"
const VIEW_SIZE := Vector2i(1280, 720)

var vp: SubViewport
var game: HsGame
var player: HsPlayer
var saved := 0


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	vp = SubViewport.new()
	vp.size = VIEW_SIZE
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED
	root.add_child(vp)
	game = load("res://scenes/main.tscn").instantiate() as HsGame
	vp.add_child(game)
	await process_frame
	await process_frame
	player = game.player
	game.set_capture_mode(true)
	game.hud.show_fps = false
	game.hold_mode = true
	game.spawner_enabled = false
	player.hit_invuln = 9999.0
	await create_timer(1.6).timeout

	await _shot_topdown_horde()
	await _shot_spin()
	await _shot_elite_break()
	await _shot_perfect_dodge()
	await _shot_boss_break()
	await _shot_finisher()
	await _shot_ab("third")
	await _shot_ab("top")

	print("HORDE_SOULS_P0_SHOTS_OK count=%d size=%s" % [saved, str(VIEW_SIZE)])
	game.queue_free()
	vp.queue_free()
	await process_frame
	quit(0)


func _reset_stage() -> void:
	game.hold_mode = true
	game.spawner_enabled = false
	game.fx.clear_effects()
	game.hud.clear_overlays()
	game.player.lock_target = null
	player.hit_invuln = 9999.0
	player.hp = 112.0
	player.stamina = 96.0
	player.heal_charges = 2
	game._slowmo_until_ms = 0
	game._hitstop_until_ms = 0
	Engine.time_scale = 1.0
	game.clear_film_camera()
	game.level.set_boss_mood(false)
	game.run_state = HsGame.RunState.WAVE
	game.wave_index = 2
	game.boss = null
	game.boss_phase_seen = 1
	game.set_camera_mode(HsGame.CameraMode.TOPDOWN)


func _shot_topdown_horde() -> void:
	_reset_stage()
	game.debug_clear_wave()
	game.horde.clear()
	game.debug_teleport_player(Vector3(0.0, 0.05, 0.5), 0.0)
	game.horde.spawn_batch(72, Vector3(0.0, 0.05, 0.0), 4.5, 9.0, 2)
	game.horde.set_combat_active(false)
	await create_timer(0.9).timeout
	game.hud.clear_overlays()
	await _settle()
	await _shot("01_topdown_horde")


func _shot_spin() -> void:
	_reset_stage()
	game.debug_clear_wave()
	game.horde.clear()
	game.debug_teleport_player(Vector3(0.0, 0.05, 4.0), 0.0)
	game.horde.spawn_batch(18, Vector3(0.0, 0.05, 4.0), 2.8, 3.3, 2)
	game.horde.set_combat_active(false)
	await create_timer(0.6).timeout
	player.stamina = 100.0
	player.state = HsPlayer.State.FREE
	player._start_light(3)
	await create_timer(0.33).timeout
	game.hud.clear_overlays()
	await _shot("02_spin_combo4")
	game.fx.clear_effects()


func _shot_elite_break() -> void:
	_reset_stage()
	game.debug_clear_wave()
	game.horde.clear()
	game.debug_teleport_player(Vector3(0.0, 0.05, 3.0), 0.0)
	var shield := game.debug_spawn_elite("shield", Vector3(0.0, 0.05, -2.0))
	if shield == null:
		return
	shield.state = HsEnemy.State.CHASE
	shield.model_root.position.y = 0.0
	shield.set_physics_process(false)
	shield.global_rotation.y = PI
	shield.break_meter = 85.0
	shield.add_break(15.0)
	game._slowmo_until_ms = 0
	Engine.time_scale = 1.0
	player.face_target(shield)
	await create_timer(0.2).timeout
	await _settle()
	await _shot("03_elite_break")
	game.debug_clear_wave()


func _shot_perfect_dodge() -> void:
	_reset_stage()
	game.debug_clear_wave()
	game.horde.clear()
	game.debug_teleport_player(Vector3(0.0, 0.05, 2.0), 0.0)
	var heavy := game.debug_spawn_elite("heavy", Vector3(0.0, 0.05, -3.0))
	if heavy == null:
		return
	heavy.state = HsEnemy.State.WINDUP
	heavy.model_root.position.y = 0.0
	heavy.set_physics_process(false)
	heavy.break_meter = 0.0
	player.state = HsPlayer.State.ROLL
	player.dodge_elapsed = 0.1
	game.player_receive_attack(12.0, heavy.global_position, true, "test")
	game._slowmo_until_ms = 0
	Engine.time_scale = 1.0
	game.set_film_camera(Vector3(6.0, 4.2, 7.0), Vector3(0.0, 1.6, 0.5))
	await create_timer(0.08).timeout
	await _settle()
	await _shot("04_perfect_dodge")
	game.clear_film_camera()
	game.debug_clear_wave()


func _shot_boss_break() -> void:
	_reset_stage()
	game.debug_clear_wave()
	game.debug_start_boss()
	await create_timer(0.4).timeout
	if game.boss == null:
		return
	game.boss.state = HsEnemy.State.CHASE
	game.boss.model_root.position.y = 0.0
	game.boss.set_physics_process(false)
	game.debug_teleport_player(Vector3(0.0, 0.05, 0.0), 0.0)
	player.face_target(game.boss)
	game.boss.break_meter = 85.0
	game.boss.add_break(15.0)
	game._slowmo_until_ms = 0
	Engine.time_scale = 1.0
	await create_timer(0.4).timeout
	await _settle()
	await _shot("05_boss_break")


func _shot_finisher() -> void:
	if game.boss == null:
		return
	game.play_finisher_camera(game.boss)
	await create_timer(0.25).timeout
	game.hud.clear_overlays()
	await _settle()
	await _shot("06_finisher_third")
	game.set_camera_mode(HsGame.CameraMode.TOPDOWN)


func _shot_ab(mode: String) -> void:
	_reset_stage()
	game.debug_clear_wave()
	game.horde.clear()
	game.set_camera_mode(HsGame.CameraMode.THIRD_PERSON if mode == "third" else HsGame.CameraMode.TOPDOWN)
	game.debug_teleport_player(Vector3(0.0, 0.05, 0.5), 0.0)
	game.horde.spawn_batch(72, Vector3(0.0, 0.05, 0.0), 4.5, 9.0, 2)
	game.horde.set_combat_active(false)
	await create_timer(0.9).timeout
	game.hud.clear_overlays()
	await _settle()
	await _shot("07_ab_third" if mode == "third" else "08_ab_top")


func _settle() -> void:
	await process_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	image.save_png(path)
	saved += 1
	print("SHOT ", path, " ", image.get_size())
