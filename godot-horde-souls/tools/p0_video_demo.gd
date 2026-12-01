extends Node3D

# P0 玩法 10s 演示时间线（Godot Movie Maker 固定 30fps）：
# 2.5D 群怪割草 → 精英破防/处决 → Boss 完美闪避/破防 → 第三人称终结镜头。
# godot --path godot-horde-souls --resolution 1280x720 --write-movie /tmp/p0_gameplay.avi --fixed-fps 30 res://tools/p0_video_demo.tscn

var game: HsGame
var player: HsPlayer


func _ready() -> void:
	game = load("res://scenes/main.tscn").instantiate() as HsGame
	add_child(game)
	game.set_capture_mode(true)
	game.hud.show_fps = false
	game.hold_mode = true
	game.spawner_enabled = false
	await get_tree().process_frame
	await get_tree().process_frame
	player = game.player
	await get_tree().create_timer(1.6).timeout
	_run()


func _run() -> void:
	# 0–3.0s：2.5D 俯视群怪 + 四段连击
	game.set_camera_mode(HsGame.CameraMode.TOPDOWN)
	game.debug_clear_wave()
	game.fx.clear_effects()
	game.hud.clear_overlays()
	game.wave_index = 2
	game.run_state = HsGame.RunState.WAVE
	game.debug_teleport_player(Vector3(0.0, 0.05, 0.5), 0.0)
	player.hit_invuln = 9999.0
	player.hp = 112.0
	player.stamina = 100.0
	game.horde.spawn_batch(72, Vector3(0.0, 0.05, 0.0), 4.5, 9.0, 2)
	game.horde.set_combat_active(true)
	await _wait(0.85)
	game.hud.clear_overlays()
	for i in 6:
		player.stamina = 100.0
		player.request_attack()
		await _wait(0.5)

	# 3.0–5.2s：盾骸卫破防 → 重击 → 处决（2.5D）
	game.debug_clear_wave()
	game.fx.clear_effects()
	game.hud.clear_overlays()
	player.spawn_at(Vector3(0.0, 0.05, 2.0), 0.0)
	player.hit_invuln = 9999.0
	player.hp = 104.0
	player.stamina = 100.0
	var shield := game.debug_spawn_elite("shield", Vector3(0.0, 0.05, -2.4))
	if shield != null:
		shield.state = HsEnemy.State.CHASE
		shield.model_root.position.y = 0.0
		shield.set_physics_process(false)
		shield.global_rotation.y = PI
		shield.break_meter = 85.0
		shield.add_break(15.0)
		game._slowmo_until_ms = 0
		Engine.time_scale = 1.0
		player.face_target(shield)
		player.lock_target = shield
	await _wait(0.45)
	player.state = HsPlayer.State.FREE
	player.request_heavy()
	await _wait(0.95)
	player.spawn_at(Vector3(0.0, 0.05, -0.4), 0.0)
	player.face_target(shield if shield != null else player.lock_target)
	player.state = HsPlayer.State.FREE
	player.request_execute()
	await _wait(1.3)

	# 5.2–7.4s：Boss 完美闪避 + Flash Counter → Break（2.5D）
	game.debug_clear_wave()
	game.fx.clear_effects()
	game.hud.clear_overlays()
	game.debug_start_boss()
	await _wait(0.45)
	game.set_camera_mode(HsGame.CameraMode.TOPDOWN)
	var boss := game.boss
	if boss != null:
		boss.state = HsEnemy.State.CHASE
		boss.model_root.position.y = 0.0
		boss.set_physics_process(false)
		boss.attack_cooldown = 999.0
		boss.debug_force_attack("boss_slam")
		boss.windup_left = 0.3
		boss.windup_duration = 1.0
		boss._update_telegraph(0.75)
	player.spawn_at(Vector3(0.0, 0.05, 0.0), 0.0)
	player.hit_invuln = 0.0
	player.hp = 92.0
	player.stamina = 70.0
	player.face_target(boss)
	player.lock_target = boss
	await _wait(0.25)
	player.state = HsPlayer.State.ROLL
	player.dodge_elapsed = 0.1
	game.player_receive_attack(12.0, boss.global_position if boss != null else Vector3.ZERO, true, "melee")
	game._slowmo_until_ms = 0
	Engine.time_scale = 1.0
	await _wait(0.35)
	if boss != null:
		boss.break_meter = 85.0
		boss.add_break(15.0)
		game._slowmo_until_ms = 0
		Engine.time_scale = 1.0
	await _wait(1.3)

	# 7.4–10.0s：第三人称终结镜头 → 君王陨落
	if boss != null:
		game.play_finisher_camera(boss)
		await _wait(1.1)
		boss.take_damage(99999.0, 0.0, player.global_position, true)
		await _wait(1.5)
	game.hud.clear_overlays()
	await _wait(0.4)
	print("HORDE_SOULS_P0_VIDEO_DONE")
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
