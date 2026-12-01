extends SceneTree

# P0 美术整改证据截图（1280×720 真实 GPU SubViewport）。
# 01–08 与 T-20261201-004 的 p0_screenshots.gd 同机位（before/after 可直接并排）；
# 09–12 为身份近景（玩家/盾骸卫/重骸/Boss）；HUD 在近景中隐藏以读剪影与材质。
# godot --path godot-horde-souls --resolution 1280x720 -s tools/art_capture.gd

const OUT_DIR := "res://docs/p0-art/shots"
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
	await _shot_identity()

	print("HORDE_SOULS_ART_SHOTS_OK count=%d size=%s" % [saved, str(VIEW_SIZE)])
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
	game.hud.visible = true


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
	await create_timer(0.30).timeout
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
	await create_timer(0.5).timeout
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
	await create_timer(0.18).timeout
	await _settle()
	await _shot("05_boss_break")


func _shot_finisher() -> void:
	if game.boss == null:
		return
	game.play_finisher_camera(game.boss)
	await create_timer(0.3).timeout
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


func _close_camera(pos: Vector3, look: Vector3, fov: float = 52.0) -> void:
	game.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	game.camera.fov = fov
	game.set_film_camera(pos, look)


func _restore_camera() -> void:
	game.clear_film_camera()
	game.set_camera_mode(HsGame.CameraMode.TOPDOWN)


func _hide_others() -> void:
	player.visible = false
	game.horde.visible = false


func _show_others() -> void:
	player.visible = true
	game.horde.visible = true


func _shot_identity() -> void:
	_reset_stage()
	game.debug_clear_wave()
	game.horde.clear()
	game.hud.visible = false
	# 玩家正面 / 背面（背旗/披风）
	game.debug_teleport_player(Vector3(0.0, 0.05, 0.0), PI)
	player.state = HsPlayer.State.FREE
	player.set_physics_process(false)
	_close_camera(Vector3(2.1, 1.7, 3.2), Vector3(0.0, 1.0, 0.0), 46.0)
	await create_timer(0.35).timeout
	await _shot("09_player_close")
	_restore_camera()
	# 背面：玩家保持面向 +Z，相机移到 -Z —— 读背旗/披风/骨白布。
	_close_camera(Vector3(2.6, 1.8, -3.0), Vector3(0.0, 1.05, 0.0), 46.0)
	await create_timer(0.35).timeout
	await _shot("13_player_back")
	_restore_camera()
	player.set_physics_process(true)
	# 盾骸卫近景
	_hide_others()
	player.hit_invuln = 9999.0
	var shield := game.debug_spawn_elite("shield", Vector3(0.0, 0.05, 0.0))
	if shield != null:
		shield.state = HsEnemy.State.CHASE
		shield.model_root.position.y = 0.0
		shield.set_physics_process(false)
		shield.global_rotation.y = PI
		shield._pose_weapon()
		_close_camera(Vector3(4.6, 3.0, 5.4), Vector3(0.0, 2.0, 0.0), 50.0)
		await create_timer(0.35).timeout
		await _shot("10_shield_close")
		_restore_camera()
		game.debug_clear_wave()
	# 重骸近景（举械姿态，展示 1.6× 身高巨械）
	var heavy := game.debug_spawn_elite("heavy", Vector3(0.0, 0.05, 0.0))
	if heavy != null:
		heavy.state = HsEnemy.State.CHASE
		heavy.model_root.position.y = 0.0
		heavy.set_physics_process(false)
		heavy.global_rotation.y = PI
		heavy._pose_weapon()
		_close_camera(Vector3(8.5, 5.2, 10.5), Vector3(0.0, 3.4, 0.0), 55.0)
		await create_timer(0.35).timeout
		await _shot("11_heavy_close")
		_restore_camera()
		game.debug_clear_wave()
	# Boss 近景
	game.debug_start_boss()
	await create_timer(0.4).timeout
	if game.boss != null:
		game.boss.state = HsEnemy.State.CHASE
		game.boss.model_root.position.y = 0.0
		game.boss.set_physics_process(false)
		game.boss.global_position = HsLevel.BOSS_SPAWN + Vector3(0.0, 0.05, 2.0)
		game.boss.global_rotation.y = PI
		game.boss._pose_weapon()
		_close_camera(Vector3(13.0, 8.2, 11.0), Vector3(0.0, 4.8, -5.5), 56.0)
		await create_timer(0.35).timeout
		await _shot("12_boss_close")
	_show_others()
	game.hud.visible = true
	_restore_camera()


func _settle() -> void:
	await process_frame
	await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	image.save_png(path)
	saved += 1
	print("ART_SHOT ", path, " ", image.get_size())
