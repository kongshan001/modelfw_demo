extends SceneTree

# 真实 GPU 1280×720 验收截图（≥8 张）：跑 / 跳 / 冲刺 / 连段 / 挑空 / 空斩 / 重击 / 下劈 / 奥义 / 月湖 / 暮寺 / 受击 / 连击高光。
# 用法：godot --path godot-side-action --resolution 1280x720 -s tools/screenshot_side_action.gd

const OUT := "res://docs/shots"
const DT := 1.0 / 60.0

var game: SideGame
var saved: int = 0


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_physics_process(false)
	game.capture_mode = true
	await _run()
	print("SIDE_ACTION_SHOTS_OK count=%d" % saved)
	game.queue_free()
	await process_frame
	quit(0)


func _step(dt: float = DT) -> void:
	game.advance(dt)


func _advance(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds - 0.000001:
		_step()
		t += DT


func _until(pred: Callable, max_seconds: float) -> bool:
	var t: float = 0.0
	while t < max_seconds:
		if pred.call():
			return true
		_step()
		t += DT
	return pred.call()


func _shot(name: String) -> void:
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var path := OUT.path_join(name)
	var err: int = img.save_png(path)
	if err != OK:
		push_error("save failed: " + path)
	else:
		saved += 1
		print("SHOT ", name, " ", img.get_width(), "x", img.get_height())


func _fresh(x: float) -> void:
	game.reset_stage()
	game.debug_clear_enemies()
	game.set_autopilot(false)
	game.player.set_input_axis(0.0)
	game.debug_place_player(x)
	game.hud.banner_t = 0.0
	_advance(0.25)


func _run() -> void:
	# 01 奔跑
	_fresh(330.0)
	game.player.set_input_axis(1.0)
	_advance(0.62)
	await _shot("01_run.png")

	# 02 跳跃（上升段）
	_fresh(400.0)
	game.player.set_input_axis(1.0)
	_advance(0.26)
	game.player.press_jump()
	_advance(0.18)
	await _shot("02_jump.png")

	# 03 冲刺 + 残影
	_fresh(430.0)
	game.player.set_input_axis(1.0)
	_advance(0.28)
	game.player.press_dash()
	_advance(0.13)
	await _shot("03_dash.png")

	# 04 连段第一击（顿帧瞬间）
	_fresh(600.0)
	game.debug_spawn_enemy("brute", 690.0)
	_advance(0.05)
	game.player.press_light()
	await _until(func() -> bool: return game.hitstop_left > 0.0 and game.combo >= 1, 0.5)
	await _shot("04_combo_hit1.png")

	# 05 连段第二击
	_fresh(600.0)
	game.debug_spawn_enemy("brute", 690.0)
	_advance(0.05)
	game.player.press_light()
	_advance(0.17)
	game.player.press_light()
	await _until(func() -> bool: return game.hitstop_left > 0.0 and game.hit_keys.has("atk2"), 0.6)
	await _shot("05_combo_hit2.png")

	# 06 挑空（第三击）
	_fresh(600.0)
	var eb: SideEnemy = game.debug_spawn_enemy("brute", 690.0, 200.0)
	_advance(0.05)
	game.player.press_light()
	_advance(0.16)
	game.player.press_light()
	_advance(0.16)
	game.player.press_light()
	await _until(func() -> bool: return game.hit_keys.has("atk3"), 0.8)
	await _until(func() -> bool: return game.hitstop_left <= 0.0, 0.4)
	_advance(0.11)
	await _shot("06_launcher.png")

	# 07 空中追击（空中斩命中浮空敌人）
	_fresh(600.0)
	var ea: SideEnemy = game.debug_spawn_enemy("brute", 680.0, 200.0)
	game.player.press_jump()
	_advance(0.16)
	ea.position.y = 360.0
	ea.state = "air"
	ea.vy = -40.0
	ea.on_ground = false
	game.player.press_light()
	await _until(func() -> bool: return game.hit_keys.has("air_atk") and game.hitstop_left > 0.0, 1.2)
	await _shot("07_air_combo.png")

	# 08 重击（崩山）
	_fresh(600.0)
	game.debug_spawn_enemy("brute", 700.0, 200.0)
	_advance(0.06)
	game.player.press_heavy()
	await _until(func() -> bool: return game.hit_keys.has("heavy") and game.hitstop_left > 0.0, 0.8)
	await _shot("08_heavy.png")

	# 09 空中下劈（坠星）落地冲击
	_fresh(600.0)
	game.debug_spawn_enemy("brute", 690.0, 200.0)
	_advance(0.05)
	game.debug_place_player(600.0, 250.0)
	game.player.on_floor = false
	game.player._set_state(SidePlayer.State.FALL)
	game.player.press_heavy()
	await _until(func() -> bool: return game.hit_keys.has("plunge"), 1.0)
	await _shot("09_plunge.png")

	# 10 奥义「绯月·千鸟」终结瞬间（对精英）
	_fresh(600.0)
	game.debug_spawn_enemy("elite", 760.0, 260.0)
	game.debug_give_energy(100.0)
	_advance(0.04)
	game.player.press_ult()
	await _until(func() -> bool: return game.player.state == SidePlayer.State.ULT and game.player.ult_final_done and game.hitstop_left > 0.0, 1.4)
	await _shot("10_ultimate.png")

	# 11 月湖区域战斗（灯符灵 + 青岩傀）
	_fresh(1930.0)
	game.debug_spawn_enemy("brute", 2010.0, 200.0)
	game.debug_spawn_enemy("wisp", 2130.0)
	_advance(0.12)
	game.player.press_light()
	await _until(func() -> bool: return game.hitstop_left > 0.0 and game.combo >= 1, 0.6)
	await _shot("11_moon_zone.png")

	# 12 暮寺区域 · 玄岩傀（精英）
	_fresh(3250.0)
	game.debug_spawn_enemy("elite", 3340.0, 300.0)
	_advance(0.15)
	game.player.press_light()
	_advance(0.17)
	game.player.press_light()
	await _until(func() -> bool: return game.hit_keys.has("atk2") and game.hitstop_left > 0.0, 0.9)
	await _shot("12_sunset_elite.png")

	# 13 受击（青岩傀砸击）
	_fresh(600.0)
	game.debug_spawn_enemy("brute", 700.0, 200.0)
	await _until(func() -> bool: return game.player.hp < SideData.P_MAX_HP - 0.5, 4.0)
	await _shot("13_hurt.png")

	# 14 连击高光（自动演示打出高连击）
	_fresh(600.0)
	game.debug_spawn_enemy("brute", 690.0, 700.0)
	game.set_autopilot(true)
	await _until(func() -> bool: return game.combo >= 9 and game.hitstop_left > 0.0, 9.0)
	game.set_autopilot(false)
	await _shot("14_combo_highlight.png")
