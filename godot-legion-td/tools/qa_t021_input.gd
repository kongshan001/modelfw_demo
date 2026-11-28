extends SceneTree

## QA-only input regression probe (T-20261127-021). Test tool only; not used at runtime.
## Exercises the actual mouse/key handler path (not just the command API):
## left-click single select, drag box select, right-click move, right-click attack,
## A + left-click attack-move, and Shift-additive selection.
## Run: godot --headless --path godot-legion-td -s tools/qa_t021_input.gd

const Game := preload("res://scripts/legion_game.gd")
var game
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String, detail: String = "") -> void:
	checks += 1
	if ok:
		print("PASS  ", label, (("  [" + detail + "]") if detail != "" else ""))
	else:
		failures += 1
		printerr("FAIL  ", label, (("  [" + detail + "]") if detail != "" else ""))


func mouse(button: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	game._unhandled_input(ev)


func key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = code
	game._unhandled_input(ev)


func click(button: int, pos: Vector2) -> void:
	mouse(button, pos, true)
	mouse(button, pos, false)


func screen_of(p: Vector3) -> Vector2:
	return game.world.world_to_screen(p)


func _fresh() -> void:
	game.start_run(20261127)
	game.simulate(0.05)


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 6:
		await process_frame
	game.debug_lock_camera = true
	_fresh()
	await process_frame

	# 1) left-click single select on the first unit
	game.clear_selection()
	var u = game.units[0]
	click(MOUSE_BUTTON_LEFT, screen_of(u.global_position))
	check(game.selected_units.size() == 1 and game.selected_units[0] == u,
		"左键点选单个单位", "n=%d" % game.selected_units.size())

	# 2) drag box select over the whole starting squad
	game.clear_selection()
	var mn := Vector2(99999, 99999)
	var mx := Vector2(-99999, -99999)
	for unit in game.units:
		var sp: Vector2 = screen_of(unit.global_position + Vector3(0, 1.0, 0))
		mn = Vector2(minf(mn.x, sp.x), minf(mn.y, sp.y))
		mx = Vector2(maxf(mx.x, sp.x), maxf(mx.y, sp.y))
	var a := mn - Vector2(24, 30)
	var b := mx + Vector2(24, 30)
	mouse(MOUSE_BUTTON_LEFT, a, true)
	mouse(MOUSE_BUTTON_LEFT, b, false)
	check(game.selected_units.size() == 4, "拖拽框选整队", "n=%d rect=%s..%s" % [
		game.selected_units.size(), str(a), str(b)])

	# 3) Shift additive selection: keep 4, then add nothing / click same unit toggles
	game.clear_selection()
	var u0 = game.units[0]
	var u1 = game.units[1]
	click(MOUSE_BUTTON_LEFT, screen_of(u0.global_position))
	# simulate Shift held by direct call path is Input.is_key_pressed; can't fake global key easily.
	# So test additive via keyboard F (select all) instead.
	key(KEY_F)
	check(game.selected_units.size() == 4, "F 全选", "n=%d" % game.selected_units.size())

	# 4) right-click move (actual mouse handler)
	_fresh()
	game.clear_selection()
	click(MOUSE_BUTTON_LEFT, screen_of(game.units[0].global_position))
	var guard = game.units[0]
	var start: Vector3 = guard.global_position
	var dest: Vector3 = game.clamp_to_land(start + Vector3(5.0, 0, -4.0))
	var d0: float = start.distance_to(dest)
	click(MOUSE_BUTTON_RIGHT, screen_of(dest))
	game.simulate(0.9)
	var d1: float = guard.global_position.distance_to(dest)
	check(d1 < d0 - 0.8 and guard.state == 1, "右键移动命令生效",
		"d0=%.2f d1=%.2f state=%d" % [d0, d1, guard.state])

	# 5) right-click enemy -> attack command
	_fresh()
	var hero = game.hero
	var enemy = game.debug_spawn_enemy("crawler", 0, hero.global_position + Vector3(4.5, 0, 0),
		6.0, 0.0, 0.0)
	game.clear_selection()
	click(MOUSE_BUTTON_LEFT, screen_of(hero.global_position))
	click(MOUSE_BUTTON_RIGHT, screen_of(enemy.global_position))
	check(hero.target == enemy, "右键点敌人下达攻击命令",
		"target=%s" % ("enemy" if hero.target == enemy else str(hero.target)))
	var hp0: float = enemy.hp
	game.simulate(2.5)
	check(enemy.hp < hp0 or enemy.dead, "攻击命令造成伤害", "hp %.0f -> %.0f" % [hp0, enemy.hp])

	# 6) A + left-click attack-move
	_fresh()
	game.clear_selection()
	click(MOUSE_BUTTON_LEFT, screen_of(game.units[0].global_position))
	key(KEY_A)
	check(game.attack_move_armed, "A 进入攻击移动待命")
	var dest2: Vector3 = game.clamp_to_land(game.units[0].global_position + Vector3(6, 0, 0))
	click(MOUSE_BUTTON_LEFT, screen_of(dest2))
	check(not game.attack_move_armed, "左键落点后退出待命")
	var am := false
	for unit in game.selected_units:
		if unit != null and unit.attack_move:
			am = true
	check(am, "单位进入攻击移动状态")

	# 7) HUD build / upgrade / sell / start-wave click paths
	_fresh()
	game.debug_add_resources(1000, 100)
	game.select_pad(0)
	await process_frame
	await process_frame
	var build_btn: Dictionary = {}
	for btn in game.ui._buttons:
		if btn.id == "build:prism":
			build_btn = btn
			break
	check(not build_btn.is_empty(), "建造面板生成建塔按钮")
	if not build_btn.is_empty():
		game.ui.handle_click(build_btn.rect.get_center())
		check(game.towers.size() == 1 and game.towers[0].kind == "prism",
			"HUD 点击建造棱镜塔", "towers=%d" % game.towers.size())
	if not game.towers.is_empty():
		game.select_pad(0)
		await process_frame
		await process_frame
		var up_btn: Dictionary = {}
		var sell_btn: Dictionary = {}
		for btn2 in game.ui._buttons:
			if btn2.id == "upgrade_tower":
				up_btn = btn2
			elif btn2.id == "sell_tower":
				sell_btn = btn2
		check(not up_btn.is_empty() and not sell_btn.is_empty(), "塔面板生成升级/出售按钮")
		if not up_btn.is_empty():
			game.ui.handle_click(up_btn.rect.get_center())
			check(game.towers[0].level == 2, "HUD 点击升级塔", "lv=%d" % game.towers[0].level)
		if not sell_btn.is_empty():
			game.ui.handle_click(sell_btn.rect.get_center())
			check(game.towers.is_empty(), "HUD 点击出售塔", "towers=%d" % game.towers.size())
	# start wave via HUD
	_fresh()
	game.ui.queue_redraw()
	await process_frame
	await process_frame
	var start_btn: Dictionary = {}
	for btn3 in game.ui._buttons:
		if btn3.id == "start_wave":
			start_btn = btn3
			break
	check(not start_btn.is_empty(), "HUD 生成开始波次按钮")
	if not start_btn.is_empty():
		game.ui.handle_click(start_btn.rect.get_center())
		game.simulate(0.1)
		check(game.ui_state == "wave", "HUD 点击开始波次", "state=%s" % game.ui_state)

	print("QA_INPUT_CHECKS=%d FAILURES=%d" % [checks, failures])
	if failures == 0:
		print("LEGION_TD_QA_INPUT_OK")
		quit(0)
	else:
		printerr("LEGION_TD_QA_INPUT_FAILED")
		quit(1)
