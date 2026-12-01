extends Node3D
## 灯湾旅店 · 主控：状态机（标题/营业/烹饪/打烊/结算）、天数、客人刷出、相机、输入接线。

const DAY_LENGTH: float = InnSim.DAY_LENGTH
const COOK_TIME := 1.2
const SPAWN_FIRST := 4.5

var sim: InnSim
var world
var player
var vfx
var ui
var camera: Camera3D
var guests_root: Node3D
var guests: Array = []

var spawn_timer := SPAWN_FIRST
var cooking_recipe := ""
var cooking_progress := 0.0
var goal_toast_shown := false
var _hud_timer := 0.0
var _starve_flash_t := 0.0
var _orbit_angle := 0.8
var _trauma := 0.0
var _shake_t := 0.0
var _autoplay := false
var _autoplay_started_ms := 0
var _autoplay_reported := false
var _autoplay_log_t := 0.0
var _autoplay_dayend_t := 0.0
var bot = null


func _ready() -> void:
	randomize()
	_register_inputs()
	sim = InnSim.new()
	sim.state = "title"

	world = Node3D.new()
	world.set_script(load("res://scripts/world.gd"))
	add_child(world)
	world.setup(self)

	vfx = Node3D.new()
	vfx.set_script(load("res://scripts/vfx.gd"))
	add_child(vfx)
	vfx.setup(self)

	guests_root = Node3D.new()
	guests_root.name = "Guests"
	add_child(guests_root)

	player = CharacterBody3D.new()
	player.set_script(load("res://scripts/player.gd"))
	add_child(player)
	player.setup(self)
	player.position = world.player_spawn
	player.visible = false

	camera = Camera3D.new()
	camera.name = "Camera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.4
	camera.near = 0.5
	camera.far = 80.0
	camera.position = Vector3(11, 12, 11)
	add_child(camera)
	camera.make_current()

	ui = CanvasLayer.new()
	ui.set_script(load("res://scripts/ui.gd"))
	add_child(ui)
	ui.setup(self)
	ui.start_requested.connect(func() -> void:
		if sim.state == "title":
			start_run()
	)
	ui.restart_requested.connect(func() -> void: start_run())
	ui.cook_requested.connect(func() -> void: request_cook())
	ui.close_cooking_requested.connect(func() -> void: close_cooking())
	ui.next_day_requested.connect(func() -> void: continue_day())
	ui.show_title()
	ui.visible = true

	world.set_daylight(0.48, 1)
	_update_camera(0.016, true)

	var args := OS.get_cmdline_user_args()
	if "--autoplay" in args:
		_autoplay = true
		call_deferred("_begin_autoplay")


func _exit_tree() -> void:
	InnMesh.cleanup()
	InnAssets.cleanup()


func _begin_autoplay() -> void:
	await get_tree().create_timer(0.6).timeout
	_autoplay_started_ms = Time.get_ticks_msec()
	start_run()
	bot = Node.new()
	bot.set_script(load("res://scripts/bot.gd"))
	add_child(bot)
	bot.setup(self)


func _register_inputs() -> void:
	_add_key("move_forward", [KEY_W, KEY_UP])
	_add_key("move_back", [KEY_S, KEY_DOWN])
	_add_key("move_left", [KEY_A, KEY_LEFT])
	_add_key("move_right", [KEY_D, KEY_RIGHT])
	_add_key("sprint", [KEY_SHIFT])
	_add_key("interact", [KEY_E])
	_add_key("eat", [KEY_F])
	_add_key("restart", [KEY_R])
	_add_key("toggle_debug", [KEY_F3])
	_add_key("select_1", [KEY_1])
	_add_key("select_2", [KEY_2])
	_add_key("select_3", [KEY_3])


func _add_key(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)


func is_playing() -> bool:
	return sim != null and sim.state == "playing"


func camera_flat_forward() -> Vector3:
	var f := -camera.global_transform.basis.z
	f.y = 0.0
	return f.normalized()


func camera_flat_right() -> Vector3:
	return camera_flat_forward().cross(Vector3.UP).normalized()


# ---------------------------------------------------------------- 流程

func start_run(seed_value := -1) -> void:
	_clear_guests()
	sim.reset(seed_value)
	world.reset_run()
	player.reset(world.player_spawn)
	player.visible = true
	spawn_timer = SPAWN_FIRST
	cooking_recipe = ""
	cooking_progress = 0.0
	goal_toast_shown = false
	ui.hide_title()
	ui.hide_day_end()
	ui.hide_result()
	ui.close_cooking()
	ui.show_hud()
	ui.toast("第 1 天 · 开门营业！")
	world.set_daylight(0.0, 1)
	_update_camera(0.016, true)


func _clear_guests() -> void:
	for g in guests:
		if is_instance_valid(g):
			g.queue_free()
	guests.clear()


func end_day() -> void:
	if sim.state != "playing":
		return
	cooking_recipe = ""
	cooking_progress = 0.0
	ui.close_cooking()
	ui.hide_prompt()
	for g in guests:
		if is_instance_valid(g):
			g.end_of_day()
	_clear_guests()
	world.reset_tables()
	add_shake(0.18)
	if sim.day >= InnSim.DAYS or sim.health <= 0.0:
		sim.finish_run()
		world.set_daylight(1.0, 2)
		ui.show_result(sim)
		ui.hide_hud()
	else:
		sim.state = "day_end"
		ui.show_day_end(sim.day, sim.day_income, sim.daily_served)
		world.set_daylight(1.0, 1)


func continue_day() -> void:
	if sim.state != "day_end":
		return
	sim.advance_day()
	sim.state = "playing"
	world.reset_run()
	spawn_timer = SPAWN_FIRST
	ui.hide_day_end()
	ui.show_hud()
	ui.toast("第 2 天 · 今天争取赚够 %d 金" % InnSim.GOAL_GOLD)
	world.set_daylight(0.0, 2)


# ---------------------------------------------------------------- 烹饪

func open_cooking() -> void:
	if sim.state != "playing":
		return
	sim.state = "cooking"
	player.bot_stop()
	ui.open_cooking()
	cooking_recipe = ""
	cooking_progress = 0.0


func close_cooking() -> void:
	if sim.state != "cooking":
		return
	sim.state = "playing"
	cooking_recipe = ""
	cooking_progress = 0.0
	ui.close_cooking()


func request_cook() -> void:
	if sim.state != "cooking" or cooking_recipe != "":
		return
	var recipe: String = ui.selected_recipe
	if recipe == "":
		return
	if not sim.can_cook(recipe):
		if sim.total_dishes() >= InnSim.CARRY_MAX:
			ui.toast("托盘放不下更多菜了")
		else:
			ui.toast("食材不够：%s" % _missing_text(recipe))
		return
	cooking_recipe = recipe
	cooking_progress = 0.0
	ui.set_cooking_state(true, recipe)


func _missing_text(recipe_id: String) -> String:
	var recipe: Dictionary = InnSim.RECIPES[recipe_id]
	var need: Dictionary = recipe["ingredients"]
	var parts: Array[String] = []
	for id in need:
		var have: int = sim.ingredient_count(id)
		var want := int(need[id])
		if have < want:
			parts.append("%s×%d（有 %d）" % [InnSim.INGREDIENT_NAMES[id], want, have])
	return "、".join(parts)


func bot_cook(recipe_id: String) -> bool:
	## 自动演示/测试用：在灶台直接完成一次烹饪（与人类路径共用 sim.cook）。
	if not sim.cook(recipe_id):
		return false
	var recipe: Dictionary = InnSim.RECIPES[recipe_id]
	vfx.burst(world.cooking.global_position + Vector3(0, 1.0, 0), recipe["color"], 16)
	vfx.popup(world.cooking.global_position + Vector3(0, 1.6, 0), "+1 %s" % recipe["name"], Color("#ffe6a0"))
	ui.toast("出锅：%s" % recipe["name"])
	return true


# ---------------------------------------------------------------- 射鱼

func resolve_arrow(impact: Vector3) -> void:
	vfx.splash(impact)
	add_shake(0.06)
	var caught := false
	for f in world.fish_spots:
		if f.is_alive() and f.try_catch(impact):
			caught = true
			break
	if not caught:
		vfx.popup(impact + Vector3(0, 0.5, 0), "没打中", Color("#cfd8d0"))


# ---------------------------------------------------------------- 客人

func spawn_guest(order_override := "", variant_override := -1) -> Node:
	var table = world.get_free_table()
	if table == null:
		return null
	var order: String = order_override if order_override != "" else sim.pick_order()
	var variant: int = variant_override if variant_override >= 0 else sim.rng.randi_range(0, 2)
	var spawn_pos: Vector3 = world.guest_spawn_points[sim.rng.randi_range(0, world.guest_spawn_points.size() - 1)]
	var guest := Node3D.new()
	guest.name = "Guest"
	guest.set_script(load("res://scripts/guest.gd"))
	guest.position = spawn_pos
	guests_root.add_child(guest)
	guest.setup(self, table, spawn_pos, order, variant)
	table.place_guest(guest)
	guests.append(guest)
	ui.toast("%s 入座了，想吃 %s" % [guest.guest_name, InnSim.RECIPES[order]["name"]])
	return guest


func on_guest_paid(guest, price: int, tip: int) -> void:
	var total := price + tip
	vfx.popup(guest.global_position + Vector3(0, 1.4, 0), "+%d 金" % total, Color("#ffd76a"))
	vfx.burst(guest.global_position + Vector3(0, 0.9, 0), Color("#ffd76a"), 12)
	add_shake(0.14)
	ui.pulse_gold()
	if tip > 0:
		ui.toast("结账 +%d 金（小费 +%d）" % [total, tip])
	else:
		ui.toast("结账 +%d 金" % total)


func on_guest_angry(guest) -> void:
	ui.toast("%s 等太久，生气离开了…" % guest.guest_name)
	ui.flash(Color(0.85, 0.2, 0.15), 0.22)
	add_shake(0.25)


func on_guest_gone(guest) -> void:
	guests.erase(guest)


# ---------------------------------------------------------------- 主循环

func _process(dt: float) -> void:
	if sim == null:
		return
	match sim.state:
		"title":
			_orbit_angle += dt * 0.12
			_title_camera()
			world.set_daylight(0.48, 1)
		"playing":
			_simulate(dt)
		"cooking":
			world.set_daylight(sim.day_t(), sim.day)
			_process_cooking(dt)
			_update_camera(dt)
			_update_prompt()
			ui.sync_bubbles(guests, camera)
			_update_hud(dt)
		"day_end":
			world.set_daylight(1.0, 1)
			_update_camera(dt)
		"result":
			_orbit_angle += dt * 0.08
			_title_camera()
			world.set_daylight(1.0, 2)
	_update_shake(dt)
	if _autoplay:
		if sim.state == "day_end":
			_autoplay_dayend_t += dt
			if _autoplay_dayend_t > 2.0:
				_autoplay_dayend_t = 0.0
				continue_day()
		_autoplay_log_t += dt
		if _autoplay_log_t >= 20.0 and sim.state != "result":
			_autoplay_log_t = 0.0
			print("AUTOPLAY_PROGRESS day=%d t=%.0f gold=%d served=%d unhappy=%d dishes=%d hunger=%.0f guests=%d state=%s" % [
				sim.day, sim.day_time, sim.gold, sim.served, sim.unhappy,
				sim.total_dishes(), sim.hunger, guests.size(), sim.state,
			])
		if sim.state == "result" and not _autoplay_reported:
			_autoplay_reported = true
			var secs := (Time.get_ticks_msec() - _autoplay_started_ms) / 1000.0
			print("AUTOPLAY_RESULT win=%s gold=%d served=%d unhappy=%d health=%.1f mood=%.1f days=%d time_s=%.1f seed=%d" % [
				str(sim.win), sim.gold, sim.served, sim.unhappy, sim.health, sim.mood,
				sim.day, secs, sim.seed_used,
			])
			if "--autoplay-quit" in OS.get_cmdline_user_args():
				get_tree().quit(0 if sim.win else 2)


func _simulate(dt: float) -> void:
	sim.tick(dt)
	if sim.hunger <= 0.0:
		_starve_flash_t -= dt
		if _starve_flash_t <= 0.0:
			_starve_flash_t = 1.6
			ui.flash(Color(0.9, 0.16, 0.12), 0.18)
			add_shake(0.08)
	else:
		_starve_flash_t = 0.0
	world.set_daylight(sim.day_t(), sim.day)
	spawn_timer -= dt
	if spawn_timer <= 0.0 and sim.day_time < DAY_LENGTH - 16.0:
		var interval := 15.0 if sim.day <= 1 else 13.0
		spawn_timer = interval + sim.rng.randf_range(-2.0, 2.0)
		if guests.size() < 3 and world.get_free_table() != null:
			spawn_guest()
	for g in guests.duplicate():
		if is_instance_valid(g):
			g.tick(dt)
	_update_camera(dt)
	_update_prompt()
	ui.sync_bubbles(guests, camera)
	_update_hud(dt)
	if sim.gold >= InnSim.GOAL_GOLD and not goal_toast_shown:
		goal_toast_shown = true
		ui.toast("目标达成！撑到第 2 天打烊")
		ui.flash(Color(1.0, 0.85, 0.4), 0.16)
	if sim.health <= 0.0 or sim.is_day_over():
		end_day()


func _process_cooking(dt: float) -> void:
	if cooking_recipe == "":
		return
	cooking_progress = minf(COOK_TIME, cooking_progress + dt)
	ui.set_cook_progress(cooking_progress / COOK_TIME)
	if cooking_progress >= COOK_TIME:
		var recipe := cooking_recipe
		var ok := sim.cook(recipe)
		cooking_recipe = ""
		cooking_progress = 0.0
		ui.set_cooking_state(false, "")
		if ok:
			var data: Dictionary = InnSim.RECIPES[recipe]
			vfx.burst(world.cooking.global_position + Vector3(0, 1.0, 0), data["color"], 18)
			vfx.popup(world.cooking.global_position + Vector3(0, 1.6, 0), "+1 %s" % data["name"], Color("#ffe6a0"))
			ui.toast("出锅：%s" % data["name"])
		else:
			ui.toast("食材不够，烹饪失败")


func _update_prompt() -> void:
	if player == null or ui == null:
		return
	var target = player.get_prompt_target()
	if target == null or not is_instance_valid(target):
		ui.hide_prompt()
		return
	var screen_pos: Vector2 = camera.unproject_position(target.get_focus_position())
	ui.set_prompt(String(target.get_prompt()), screen_pos, target.is_available())


func _update_hud(dt: float) -> void:
	_hud_timer -= dt
	if _hud_timer > 0.0:
		return
	_hud_timer = 0.1
	ui.update_hud(sim)


func _update_camera(dt: float, snap := false) -> void:
	if player == null:
		return
	var target := Vector3(player.position.x, 0.7, player.position.z) * 0.55 + Vector3(-0.35, 0.0, -0.55)
	var offset := Vector3(0.62, 0.78, 0.62).normalized() * 18.0
	var goal := target + offset
	if snap:
		camera.position = goal
	else:
		camera.position = camera.position.lerp(goal, 1.0 - exp(-6.0 * dt))
	camera.look_at(target + Vector3(0, 0.45, 0), Vector3.UP)
	var size_goal := 10.35
	camera.size = lerpf(camera.size, size_goal, 1.0 - exp(-4.0 * dt))


func _title_camera() -> void:
	var center := Vector3(0, 0.7, 0)
	var pos := center + Vector3(cos(_orbit_angle) * 15.0, 12.5, sin(_orbit_angle) * 15.0)
	camera.position = camera.position.lerp(pos, 0.04) if camera.position.length() > 0.1 else pos
	camera.look_at(center, Vector3.UP)
	camera.size = lerpf(camera.size, 11.2, 0.05)


func add_shake(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func _update_shake(dt: float) -> void:
	_trauma = maxf(0.0, _trauma - dt * 1.6)
	if camera == null:
		return
	if _trauma <= 0.0:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		return
	_shake_t += dt * 30.0
	var s := _trauma * _trauma
	camera.h_offset = 0.09 * s * sin(_shake_t * 1.7)
	camera.v_offset = 0.07 * s * sin(_shake_t * 2.3)


# ---------------------------------------------------------------- 输入

func _unhandled_input(event: InputEvent) -> void:
	if sim == null:
		return
	if event.is_action_pressed("toggle_debug"):
		ui.toggle_debug()
		return
	match sim.state:
		"title":
			if event.is_action_pressed("ui_accept"):
				start_run()
		"day_end":
			if event.is_action_pressed("ui_accept"):
				continue_day()
		"result":
			if event.is_action_pressed("restart"):
				start_run()
		"cooking":
			if event.is_action_pressed("ui_cancel"):
				close_cooking()
			elif event.is_action_pressed("select_1"):
				ui.select_recipe(0)
			elif event.is_action_pressed("select_2"):
				ui.select_recipe(1)
			elif event.is_action_pressed("select_3"):
				ui.select_recipe(2)
			elif event.is_action_pressed("ui_accept"):
				request_cook()


# ---------------------------------------------------------------- 自动演示 / 截图钩子

func debug_teleport(pos: Vector3) -> void:
	player.position = pos
	player.velocity = Vector3.ZERO
	_update_camera(0.016, true)


func debug_set_day_time(t: float) -> void:
	sim.day_time = clampf(t, 0.0, 1.0) * DAY_LENGTH


func debug_spawn_ordering_guest(order: String, variant := 0) -> Node:
	var guest := spawn_guest(order, variant)
	if guest == null:
		return null
	guest.position = guest.seat_pos
	guest.state = "ordering"
	guest.patience = guest.patience_max
	var model: Node3D = guest.model
	if model != null:
		guest._play("Sit_Chair_Idle")
	return guest


func debug_finish_guest(guest) -> void:
	if guest != null and guest.state == "eating":
		guest.eat_timer = 0.05
