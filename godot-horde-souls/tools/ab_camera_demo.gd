extends Node3D

# 相机 A/B 演示：同一波 72 只潮骸、同一玩家位置、同一脚本时间线，
# 仅切换 2.5D 俯视 / 第三人称。10s 固定 30fps 录制（Movie Maker）。
# godot --path godot-horde-souls --write-movie /tmp/ab_top.avi --fixed-fps 30 res://tools/ab_camera_demo.tscn -- --camera=top
# godot --path godot-horde-souls --write-movie /tmp/ab_third.avi --fixed-fps 30 res://tools/ab_camera_demo.tscn -- --camera=third

const WAVE_MOBS := 72
const CAMERA_ARG := "--camera="

var game: HsGame
var player: HsPlayer
var mode := "top"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if String(arg).begins_with(CAMERA_ARG):
			mode = String(arg).substr(CAMERA_ARG.length())
	game = load("res://scenes/main.tscn").instantiate() as HsGame
	add_child(game)
	game.set_capture_mode(true)
	game.hud.show_fps = false
	game.hold_mode = true
	game.spawner_enabled = false
	await get_tree().process_frame
	await get_tree().process_frame
	player = game.player
	await get_tree().create_timer(1.2).timeout
	game.set_camera_mode(HsGame.CameraMode.THIRD_PERSON if mode == "third" else HsGame.CameraMode.TOPDOWN)
	game.debug_clear_wave()
	game.fx.clear_effects()
	game.hud.clear_overlays()
	game.wave_index = 2
	game.run_state = HsGame.RunState.WAVE
	game.debug_teleport_player(Vector3(0.0, 0.05, 0.5), 0.0)
	player.hit_invuln = 9999.0
	player.hp = 120.0
	player.stamina = 100.0
	game.horde.spawn_batch(WAVE_MOBS, Vector3(0.0, 0.05, 0.0), 4.5, 9.0, 2)
	game.horde.set_combat_active(true)
	await get_tree().create_timer(0.85).timeout
	game.hud.clear_overlays()
	_run()


func _run() -> void:
	var elapsed := 0.0
	var spawn_tick := 0
	while elapsed < 10.0:
		player.stamina = 100.0
		player.request_attack()
		await get_tree().create_timer(0.5).timeout
		elapsed += 0.5
		if elapsed >= 1.5 and game.horde.alive_count() < 64:
			spawn_tick += 1
			var angle := -0.55 + 0.35 * float(spawn_tick % 4)
			var center := player.global_position + Vector3(sin(angle) * 7.5, 0.0, -cos(angle) * 7.5)
			game.horde.spawn_cluster(center, 10, 2, 2.0)
	print("AB_CAMERA_DEMO_DONE mode=%s alive=%d kills=%d" % [mode, game.horde.alive_count(), game.total_kills])
	game.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
