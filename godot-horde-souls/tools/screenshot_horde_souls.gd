extends SceneTree

# 1280×720 真 GPU 验收截图（离屏 SubViewport，非离屏性能承诺）。
# godot --path godot-horde-souls --resolution 1280x720 -s tools/screenshot_horde_souls.gd

const OUT_DIR := "res://docs/shots"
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
	player.hit_invuln = 9999.0
	await create_timer(1.6).timeout

	await _shot_arena_wave()
	await _shot_combo_cleave()
	await _shot_parry_shield()
	await _shot_execute()
	await _shot_boss_phase1()
	await _shot_boss_phase3()
	await _shot_horde_wide()
	await _shot_victory()

	print("HORDE_SOULS_SHOTS_OK count=%d size=%s" % [saved, str(VIEW_SIZE)])
	game.queue_free()
	vp.queue_free()
	await process_frame
	quit(0)


func _clear_stage() -> void:
	game.hold_mode = true
	game.fx.clear_effects()
	game.hud.clear_overlays()
	game.player.lock_target = null
	player.hit_invuln = 9999.0
	player.hp = 96.0
	player.stamina = 82.0
	player.heal_charges = 2


func _shot_arena_wave() -> void:
	_clear_stage()
	game.hold_mode = false
	game.debug_set_wave(0, true)
	await create_timer(1.4).timeout
	game.hold_mode = true
	game.horde.set_combat_active(false)
	game.horde.calm()
	game.debug_teleport_player(Vector3(0.0, 0.05, 10.5), 0.0)
	player.hp = 92.0
	player.stamina = 74.0
	game.set_film_camera(Vector3(0.0, 4.8, 18.0), Vector3(0.0, 1.0, -0.5))
	await create_timer(0.35).timeout
	game.hud.clear_overlays()
	await _settle()
	await _shot("01_arena_wave")


func _shot_combo_cleave() -> void:
	_clear_stage()
	game.debug_clear_wave()
	player.spawn_at(Vector3(0.0, 0.05, 3.4), 0.0)
	game.horde.spawn_batch(9, Vector3(0.0, 0.05, 0.7), 1.0, 2.4, 1)
	await create_timer(0.65).timeout
	game.horde.set_combat_active(false)
	game.horde.count = game.horde.count
	game.set_film_camera(Vector3(6.4, 3.8, 7.0), Vector3(0.0, 1.0, 0.6))
	game.hud.clear_overlays()
	await _settle()
	player.stamina = 100.0
	player.request_heavy()
	await create_timer(0.37).timeout
	player.hp = 88.0
	player.stamina = 54.0
	await _shot("02_combo_cleave")
	game.fx.clear_effects()


func _shot_parry_shield() -> void:
	_clear_stage()
	game.debug_clear_wave()
	player.spawn_at(Vector3(0.0, 0.05, 0.9), 0.0)
	var shield := game.debug_spawn_elite("shield", Vector3(0.0, 0.05, -1.9))
	await create_timer(1.35).timeout
	if shield == null:
		return
	shield.state = HsEnemy.State.CHASE
	shield.model_root.position.y = 0.0
	shield.set_physics_process(false)
	shield.global_rotation.y = PI
	player.face_target(shield)
	player.lock_target = shield
	player.state = HsPlayer.State.BLOCK
	player.block_elapsed = 0.05
	player.stamina = 76.0
	shield.debug_force_attack("shield_bash")
	shield.windup_left = 0.12
	shield.windup_duration = 0.78
	shield._update_telegraph(0.9)
	await create_timer(0.06).timeout
	game.player_receive_attack(15.0, shield.global_position, true, "melee")
	shield.on_parried()
	player.face_target(shield)
	game.set_film_camera(Vector3(7.2, 3.9, 1.6), Vector3(0.0, 1.0, -0.6))
	await create_timer(0.08).timeout
	game.hud.clear_overlays()
	game.hud._threat_text = "盾骸卫 · 盾击"
	game.hud._threat_parryable = true
	game.hud._threat_left = 1.2
	await _settle()
	await _shot("03_parry_shield")


func _shot_execute() -> void:
	var shield := _first_elite(HsEnemy.Kind.SHIELD)
	if shield == null:
		return
	player.spawn_at(shield.global_position + Vector3(0.0, 0.05, 1.9), 0.0)
	player.face_target(shield)
	player.lock_target = shield
	shield.state = HsEnemy.State.STAGGER
	shield.stagger_time = 1.4
	shield.riposte_open = true
	player.state = HsPlayer.State.FREE
	player.request_execute()
	await create_timer(0.3).timeout
	game.set_film_camera(Vector3(6.0, 3.4, 1.0), Vector3(0.0, 1.0, -1.2))
	await create_timer(0.08).timeout
	game.hud.clear_overlays()
	await _settle()
	await _shot("04_execute")
	game.fx.clear_effects()


func _shot_boss_phase1() -> void:
	_clear_stage()
	game.debug_clear_wave()
	game.hold_mode = false
	game.debug_start_boss()
	await create_timer(1.5).timeout
	game.hold_mode = true
	if game.boss == null:
		return
	game.boss.set_physics_process(false)
	game.boss.state = HsEnemy.State.CHASE
	game.boss.model_root.position.y = 0.0
	game.boss.debug_force_attack("boss_slam")
	game.boss.windup_left = 0.5
	game.boss.windup_duration = 1.0
	game.boss._update_telegraph(0.55)
	player.spawn_at(Vector3(0.0, 0.05, -1.2), 0.0)
	player.face_target(game.boss)
	player.lock_target = game.boss
	player.hp = 78.0
	player.stamina = 63.0
	game.set_film_camera(Vector3(6.6, 4.1, -1.0), Vector3(0.0, 1.3, -6.2))
	await create_timer(0.3).timeout
	game.hud.clear_overlays()
	await _settle()
	await _shot("05_boss_phase1")


func _shot_boss_phase3() -> void:
	if game.boss == null:
		return
	game.boss.debug_set_hp(0.2)
	game.boss.state = HsEnemy.State.CHASE
	game.boss.model_root.position.y = 0.0
	game.boss.set_physics_process(false)
	game.boss.debug_force_attack("boss_combo")
	game.boss.windup_left = 0.34
	game.boss.windup_duration = 0.68
	game.boss._update_telegraph(0.7)
	player.spawn_at(Vector3(0.0, 0.05, -2.6), 0.0)
	player.face_target(game.boss)
	player.lock_target = game.boss
	player.hp = 44.0
	player.stamina = 38.0
	player.request_roll()
	await create_timer(0.12).timeout
	game.set_film_camera(Vector3(7.4, 4.6, -0.6), Vector3(0.0, 1.5, -6.0))
	await create_timer(0.08).timeout
	game.hud.clear_overlays()
	await _settle()
	await _shot("06_boss_phase3")
	game.fx.clear_effects()


func _shot_horde_wide() -> void:
	_clear_stage()
	game.debug_clear_wave()
	game.hold_mode = false
	game.debug_set_wave(2, true)
	await create_timer(1.6).timeout
	game.hold_mode = true
	game.horde.set_combat_active(false)
	game.horde.calm()
	for enemy in game.enemies:
		if enemy != null and is_instance_valid(enemy):
			enemy.state = HsEnemy.State.CHASE
			enemy.model_root.position.y = 0.0
			enemy.set_physics_process(false)
	game.debug_teleport_player(Vector3(0.0, 0.05, 10.0), 0.0)
	player.hp = 74.0
	player.stamina = 58.0
	player.heal_charges = 1
	game.set_film_camera(Vector3(0.0, 11.0, 25.0), Vector3(0.0, 0.5, -2.5))
	await create_timer(0.35).timeout
	game.hud.clear_overlays()
	await _settle()
	await _shot("07_horde_wide")


func _shot_victory() -> void:
	_clear_stage()
	game.debug_clear_wave()
	game.hold_mode = false
	game.debug_start_boss()
	await create_timer(1.4).timeout
	if game.boss != null:
		game.boss.set_physics_process(false)
		game.boss.state = HsEnemy.State.CHASE
		game.boss.model_root.position.y = 0.0
		game.boss.take_damage(99999.0, 0.0, player.global_position, true)
	game.run_time = 268.0
	game.total_kills = 71
	game.deaths = 2
	player.parry_success_count = 9
	player.dodge_success_count = 14
	player.executions = 3
	await create_timer(2.8).timeout
	await _shot("08_victory")


func _settle() -> void:
	await process_frame
	await process_frame


func _first_elite(kind: HsEnemy.Kind) -> HsEnemy:
	for enemy in game.enemies:
		if enemy != null and is_instance_valid(enemy) and enemy.kind == kind and enemy.is_alive():
			return enemy
	return null


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := vp.get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	image.save_png(path)
	saved += 1
	print("SHOT ", path, " ", image.get_size())
