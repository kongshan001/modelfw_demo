extends Node3D

# 10 秒演示时间线（供 Godot Movie Maker 以固定 30fps 录制）：
# 潮骸割草 → 盾骸卫弹反/处决 → Boss 一阶段落斩闪避 → 三阶段三连断潮。
# godot --path godot-horde-souls --resolution 1280x720 --write-movie /tmp/hs_movie.avi --fixed-fps 30 res://tools/video_demo.tscn
# ffmpeg -ss 1.6 -t 10 -i /tmp/hs_movie.avi ...（裁掉 1.6s 加载预热）

var game: HsGame
var player: HsPlayer


func _ready() -> void:
	game = load("res://scenes/main.tscn").instantiate() as HsGame
	add_child(game)
	game.set_capture_mode(true)
	game.hud.show_fps = false
	game.hold_mode = true
	await get_tree().process_frame
	await get_tree().process_frame
	player = game.player
	await get_tree().create_timer(1.6).timeout
	_run()


func _run() -> void:
	# 0–2.4s：第 1 波割草
	game.debug_clear_wave()
	game.fx.clear_effects()
	game.debug_set_wave(0, true)
	game.horde.set_combat_active(true)
	game.debug_teleport_player(Vector3(0.0, 0.05, 8.0), 0.0)
	player.hp = 104.0
	player.stamina = 88.0
	game.set_film_camera(Vector3(0.0, 4.9, 17.0), Vector3(0.0, 1.0, -0.5))
	game.hud.clear_overlays()
	await _wait(0.25)
	for i in 6:
		player.request_attack()
		await _wait(0.32)
	await _wait(0.55)

	# 2.4–4.4s：盾骸卫弹反 → 处决
	game.debug_clear_wave()
	game.fx.clear_effects()
	player.spawn_at(Vector3(0.0, 0.05, 0.9), 0.0)
	player.hit_invuln = 0.0
	player.hp = 96.0
	player.stamina = 80.0
	var shield := game.debug_spawn_elite("shield", Vector3(0.0, 0.05, -1.9))
	shield.state = HsEnemy.State.CHASE
	shield.model_root.position.y = 0.0
	shield.global_rotation.y = PI
	shield.set_physics_process(false)
	player.face_target(shield)
	player.lock_target = shield
	game.set_film_camera(Vector3(7.0, 3.9, 1.6), Vector3(0.0, 1.0, -0.6))
	game.hud.clear_overlays()
	await _wait(0.3)
	shield.debug_force_attack("shield_bash")
	shield.windup_left = 0.42
	shield.windup_duration = 0.78
	shield._update_telegraph(0.75)
	await _wait(0.36)
	player.state = HsPlayer.State.BLOCK
	player.block_elapsed = 0.05
	game.player_receive_attack(15.0, shield.global_position, true, "melee")
	shield.on_parried()
	player.face_target(shield)
	await _wait(0.3)
	player.state = HsPlayer.State.FREE
	player.request_execute()
	await _wait(1.04)

	# 4.4–7.0s：Boss 一阶段断锋落斩
	game.debug_clear_wave()
	game.fx.clear_effects()
	game.hud.clear_overlays()
	game.debug_start_boss()
	if game.boss != null:
		game.boss.state = HsEnemy.State.CHASE
		game.boss.model_root.position.y = 0.0
		game.boss.attack_cooldown = 999.0
		game.boss.set_physics_process(true)
	player.spawn_at(Vector3(0.0, 0.05, -2.0), 0.0)
	player.hit_invuln = 9999.0
	player.hp = 86.0
	player.stamina = 74.0
	player.face_target(game.boss)
	player.lock_target = game.boss
	game.set_film_camera(Vector3(8.0, 4.8, 1.0), Vector3(0.0, 1.2, -5.5))
	await _wait(0.5)
	game.hud.clear_overlays()
	if game.boss != null:
		game.boss.debug_force_attack("boss_slam")
		game.boss.windup_left = 0.62
		game.boss.windup_duration = 1.0
		game.boss._update_telegraph(0.55)
	await _wait(0.45)
	player.state = HsPlayer.State.FREE
	player.request_roll()
	await _wait(0.75)
	if game.boss != null:
		game.boss.state = HsEnemy.State.CHASE
		game.boss.attack_cooldown = 999.0
		game.boss.debug_force_attack("boss_sweep")
		game.boss.windup_left = 0.5
		game.boss.windup_duration = 0.82
		game.boss._update_telegraph(0.7)
	player.state = HsPlayer.State.FREE
	await _wait(0.9)

	# 7.0–10.0s：Boss 三阶段三连断潮 + 低血量
	if game.boss != null:
		game.boss.debug_set_hp(0.2)
		game.boss.state = HsEnemy.State.CHASE
		game.boss.model_root.position.y = 0.0
		game.boss.attack_cooldown = 999.0
		game.boss.debug_force_attack("boss_combo")
		game.boss.windup_left = 0.4
		game.boss.windup_duration = 0.68
		game.boss._update_telegraph(0.72)
	player.spawn_at(Vector3(0.0, 0.05, -2.8), 0.0)
	player.face_target(game.boss)
	player.lock_target = game.boss
	player.hp = 47.0
	player.stamina = 40.0
	player.hit_invuln = 9999.0
	game.set_film_camera(Vector3(8.3, 5.0, 1.2), Vector3(0.0, 1.4, -5.2))
	game.hud.clear_overlays()
	await _wait(0.45)
	game.hud.clear_overlays()
	player.request_roll()
	await _wait(0.55)
	if game.boss != null:
		game.boss.state = HsEnemy.State.CHASE
		game.boss.attack_cooldown = 999.0
		game.boss.debug_force_attack("boss_shock")
		game.boss.windup_left = 0.6
		game.boss.windup_duration = 1.15
		game.boss._update_telegraph(0.6)
	player.state = HsPlayer.State.FREE
	await _wait(0.7)
	player.request_roll()
	await _wait(0.65)
	if game.boss != null:
		game.boss.state = HsEnemy.State.CHASE
		game.boss.attack_cooldown = 999.0
		game.boss.debug_force_attack("boss_combo")
		game.boss.windup_left = 0.32
		game.boss.windup_duration = 0.68
		game.boss._update_telegraph(0.8)
	player.state = HsPlayer.State.FREE
	await _wait(0.65)
	game.hud.clear_overlays()
	await _wait(0.2)
	print("HORDE_SOULS_VIDEO_DEMO_DONE")
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
