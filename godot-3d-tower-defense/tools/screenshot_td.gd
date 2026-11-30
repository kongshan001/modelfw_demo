extends SceneTree

## 真实 GPU 1280×720 截图（8 张）。
## Run: godot --path godot-3d-tower-defense -s tools/screenshot_td.gd
## Output: docs/shots/*.png ; last line TD_SHOTS_OK

const D := preload("res://scripts/td_data.gd")
const OUT_DIR := "res://docs/shots/"

var sv: SubViewport
var game
var shots: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	sv = SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	root.add_child(sv)
	game = load("res://scenes/main.tscn").instantiate()
	sv.add_child(game)
	for i in 12:
		await process_frame
	game.set_process(false)
	game.ui.pointer = Vector2(-9999, -9999)

	# 01 总览：4 塔 + 第 2 波进行中
	game.start_run(20261130)
	game.debug_add_gold(500)
	_build([0, "archer", 2, "cannon", 4, "frost", 5, "storm"])
	game.debug_start_wave(2)
	_tick(9.0, 0.05)
	game.clear_selection()
	game.world.set_camera(Vector3(0.4, 0.6, 1.2), 51.0, -4.0)
	_clear_toast()
	await _shot("01_overview.png")

	# 02 建造面板：空圆台 + 悬停卡片
	game.start_run(20261131)
	game.debug_add_gold(300)
	game.select_pad(4)
	game.world.set_camera(Vector3(0.5, 0.6, 2.4), 44.0, -6.0)
	_clear_toast()
	game.ui.pointer = Vector2(89, 626)
	for i in 8:
		await process_frame
	game._update_build_preview()
	for i in 2:
		await process_frame
	await _shot("02_build_menu.png")

	# 03 战斗：7 塔 + 第 5 波 + 额外敌人
	game.start_run(20261132)
	game.debug_add_gold(2000)
	_build([0, "archer", 2, "cannon", 4, "frost", 6, "storm", 1, "archer", 8, "cannon", 5, "frost"])
	_upgrade_all(2)
	game.debug_start_wave(5)
	_tick(10.0, 0.05)
	for i in range(10):
		game.debug_spawn_enemy("walker" if i % 3 != 2 else "iron", 24.0 + float(i) * 2.3, 1.0, 1.0)
	game.debug_tick(1.0)
	game.clear_selection()
	game.world.set_camera(Vector3(0.6, 0.6, 1.5), 47.0, -3.0)
	_clear_toast()
	await _shot("03_battle.png", 2)

	# 04 塔面板：Lv3 重炮
	game.start_run(20261133)
	game.debug_add_gold(2000)
	game.select_pad(2)
	game.build_tower_at_selected("cannon")
	game.upgrade_selected()
	game.upgrade_selected()
	game.world.set_camera(game.world.pad_world_pos(2), 36.0, -8.0)
	_clear_toast()
	game.ui.pointer = Vector2(1200, 640)
	for i in 6:
		await process_frame
	await _shot("04_tower_panel.png")

	# 05 Boss：第 6 波 + Boss 血条
	game.start_run(20261134)
	game.debug_add_gold(2600)
	_build([0, "archer", 2, "cannon", 4, "frost", 6, "storm", 1, "archer", 8, "cannon", 5, "frost", 3, "storm"])
	_upgrade_all(2)
	game.debug_start_wave(6)
	game.debug_clear_spawn_queue()
	var boss = game.debug_spawn_enemy("boss", 22.0, 1.0, 1.0)
	for i in range(8):
		game.debug_spawn_enemy("runner" if i % 2 == 0 else "iron", 25.0 + float(i) * 1.6, 1.0, 1.0)
	game.debug_tick(1.0)
	game.clear_selection()
	game.world.set_camera(boss.global_position + Vector3(0, 0.6, 3.0), 42.0, -6.0)
	_clear_toast()
	await _shot("05_boss.png", 2)

	# 06 胜利结算（数字取 autoplay 实跑代表值；见 TECH/CREDITS）
	game.debug_clear_spawn_queue()
	game.debug_kill_all_enemies()
	game.debug_tick(1.2)
	game.wave_index = 5
	game.kills = 114
	game.leaks_total = 0
	game.elapsed_run = 326.9
	game.lives = 20
	game.gold = 198
	game.best_wave = 6
	_clear_toast()
	game.ui.queue_redraw()
	for i in 6:
		await process_frame
	await _shot("06_victory.png")

	# 07 失败结算：第 6 波 Boss 漏怪
	game.start_run(20261135)
	game.debug_add_gold(600)
	_build([0, "archer", 2, "cannon", 4, "frost", 6, "storm"])
	game.debug_start_wave(6)
	game.debug_clear_spawn_queue()
	game.debug_force_lives(1)
	game.debug_spawn_enemy("boss", game.world.path_total - 0.3, 1.0, 1.0)
	game.debug_tick(0.4)
	game.kills = 88
	game.leaks_total = 7
	game.elapsed_run = 288.4
	game.gold = 120
	game.best_wave = 6
	_clear_toast()
	game.ui.pointer = Vector2(-9999, -9999)
	game.ui.queue_redraw()
	for i in 6:
		await process_frame
	await _shot("07_defeat.png")

	# 08 近景：塔列与敌群
	game.start_run(20261136)
	game.debug_add_gold(1600)
	_build([1, "archer", 2, "cannon", 4, "frost", 6, "storm"])
	_upgrade_all(3)
	game.debug_start_wave(4)
	_tick(9.0, 0.05)
	for i in range(8):
		game.debug_spawn_enemy("summoner" if i == 3 else "walker", 18.0 + float(i) * 2.0, 1.0, 1.0)
	game.debug_tick(1.4)
	game.select_pad(2)
	game.world.set_camera(Vector3(-2.0, 0.6, 3.0), 34.0, -8.0)
	_clear_toast()
	await _wait_for_vfx()
	await _shot("08_closeup.png")

	print("SHOTS=", shots.size(), " ", " ".join(shots))
	print("TD_SHOTS_OK")
	game.queue_free()
	await process_frame
	sv.queue_free()
	await process_frame
	quit(0)


func _build(items: Array) -> void:
	var i := 0
	while i < items.size() - 1:
		game.select_pad(int(items[i]))
		game.build_tower_at_selected(str(items[i + 1]))
		i += 2


func _upgrade_all(to_level: int) -> void:
	for tw in game.towers:
		while tw.level < to_level:
			game.select_tower(tw)
			if not game.upgrade_selected():
				break


func _tick(seconds: float, step: float) -> void:
	var t := 0.0
	while t < seconds:
		game.debug_tick(step)
		t += step


func _clear_toast() -> void:
	game.ui._banner_t = 0.0
	game.ui._toast_t = 0.0
	game.ui.queue_redraw()


func _stage_vfx() -> void:
	game.fx.clear_all()
	var p: Vector3 = game.world.pos_at(game.world.path_total * 0.38)
	game.fx.ring(p, D.C_EMBER, 3.2, 2.0)
	game.fx.glow(p + Vector3(0, 0.6, 0), D.C_EMBER, 1.3, 1.6)
	game.fx.spark(p + Vector3(0, 0.5, 0), D.C_EMBER, 8, 2.8)
	if game.boss != null and is_instance_valid(game.boss):
		var bp: Vector3 = game.boss.global_position
		game.fx.ring(bp, D.C_EMBER, 3.6, 2.0)
		game.fx.glow(bp + Vector3(0, 2.2, 0), D.C_EMBER, 2.4, 1.6)
	game.ui.queue_redraw()


func _wait_for_vfx() -> void:
	for i in range(50):
		var active := false
		for p in game.projectiles:
			if p != null and p.active:
				active = true
				break
		if active:
			break
		game.debug_tick(0.03)
		await process_frame


func _shot(name: String, frames: int = 4) -> void:
	game.fx.clear_all()
	for i in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = sv.get_texture().get_image()
	var path := OUT_DIR + name
	img.save_png(path)
	shots.append(name)
	print("SHOT  ", name, "  ", img.get_size())


func _count_visible(arr: Array) -> int:
	var n := 0
	for node in arr:
		if node != null and is_instance_valid(node) and node.visible:
			n += 1
	return n
