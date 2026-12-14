class_name SideGame
extends Node2D

# 主控：构建场景（背景/地面/玩家/敌人/特效/相机/HUD）、输入、hitstop、命中结算、
# 投射物、区域横幅、自动演示、暂停/重置、测试快照 API。

var player: SidePlayer
var enemies: Array[SideEnemy] = []
var fx: SideFx
var camera: SideCamera
var backdrop: SideBackdrop
var stage: SideStage
var hud: SideHud
var autopilot: SideAutopilot
var _backdrop_layer: CanvasLayer
var _hud_layer: CanvasLayer

var energy: float = SideData.P_ENERGY_START
var combo: int = 0
var combo_timer: float = 0.0
var max_combo: int = 0
var kills: int = 0
var hits_landed: int = 0
var damage_dealt: int = 0
var hit_keys: Dictionary = {}
var game_time: float = 0.0
var hitstop_left: float = 0.0
var hitstop_count: int = 0
var hitstop_total_requested: float = 0.0
var ult_dim: float = 0.0
var paused: bool = false
var autopilot_on: bool = false
var capture_mode: bool = false
var total_enemies: int = 0
var current_zone: int = -1
var projectiles: Array[Dictionary] = []
var respawn_count: int = 0
var _enemy_counter: int = 0
var _spawn_specs: Array = []


func _ready() -> void:
	_setup_input()
	_build_world()
	if _has_demo_arg():
		set_autopilot(true)
	_apply_zone_banner()
	backdrop.advance(0.0, camera.pos.x)
	stage.advance(0.0, camera.pos.x)


func _has_demo_arg() -> bool:
	for a in OS.get_cmdline_args():
		var s: String = str(a)
		if s == "--demo" or s == "-demo":
			return true
	for a in OS.get_cmdline_user_args():
		var s2: String = str(a)
		if s2 == "--demo" or s2 == "-demo":
			return true
	return false


func _add_key_action(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("jump", [KEY_SPACE, KEY_W, KEY_UP])
	_add_key_action("light", [KEY_J])
	_add_key_action("heavy", [KEY_L])
	_add_key_action("dash", [KEY_K, KEY_SHIFT])
	_add_key_action("ult", [KEY_I])
	_add_key_action("restart", [KEY_R])
	_add_key_action("pause", [KEY_P, KEY_ESCAPE])
	_add_key_action("toggle_demo", [KEY_TAB])
	_add_key_action("toggle_help", [KEY_H])


func _build_world() -> void:
	_backdrop_layer = CanvasLayer.new()
	_backdrop_layer.layer = -10
	add_child(_backdrop_layer)
	backdrop = SideBackdrop.new()
	_backdrop_layer.add_child(backdrop)

	stage = SideStage.new()
	stage.game = self
	add_child(stage)

	fx = SideFx.new()
	add_child(fx)

	camera = SideCamera.new()
	add_child(camera)

	player = SidePlayer.new()
	player.setup(self)
	add_child(player)
	player.z_index = 2

	autopilot = SideAutopilot.new()
	_spawn_specs = SideData.ENEMY_SPAWNS.duplicate(true)
	_spawn_all_enemies()

	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)
	hud = SideHud.new()
	hud.game = self
	_hud_layer.add_child(hud)

	camera.snap(player.position.x + 60.0)


func _spawn_all_enemies() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()
	_enemy_counter = 0
	for sp in _spawn_specs:
		_spawn_enemy(str(sp["kind"]), float(sp["x"]), _enemy_counter)
		_enemy_counter += 1
	total_enemies = enemies.size()


func _spawn_enemy(kind: String, x: float, idx: int) -> SideEnemy:
	var e := SideEnemy.new()
	e.setup(self, kind, x, idx)
	add_child(e)
	e.z_index = 0
	enemies.append(e)
	return e


func debug_spawn_enemy(kind: String, x: float, hp_override: float = -1.0) -> SideEnemy:
	var e := _spawn_enemy(kind, x, _enemy_counter)
	_enemy_counter += 1
	if hp_override > 0.0:
		e.max_hp = hp_override
		e.hp = hp_override
	return e


func debug_clear_enemies() -> void:
	for e in enemies:
		if is_instance_valid(e):
			e.queue_free()
	enemies.clear()


func debug_place_player(x: float, y: float = SideData.GROUND_Y) -> void:
	player.position = Vector2(x, y)
	player.vx = 0.0
	player.vy = 0.0
	player.on_floor = absf(y - SideData.GROUND_Y) < 1.0
	player.floor_y = SideData.GROUND_Y
	player.platform_idx = -1
	player._init_scarf()
	camera.snap(x + 60.0)
	backdrop.focus_x = camera.pos.x


func debug_give_energy(v: float) -> void:
	energy = clampf(v, 0.0, SideData.P_ENERGY_MAX)


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("pause"):
		paused = not paused
	if Input.is_action_just_pressed("restart"):
		reset_stage()
	if Input.is_action_just_pressed("toggle_demo"):
		set_autopilot(not autopilot_on)
	if Input.is_action_just_pressed("toggle_help"):
		hud.show_help = not hud.show_help
	if paused:
		return
	if not autopilot_on:
		_read_manual_input()
	advance(delta)


func _read_manual_input() -> void:
	var axis: float = 0.0
	if Input.is_action_pressed("move_left"):
		axis -= 1.0
	if Input.is_action_pressed("move_right"):
		axis += 1.0
	player.set_input_axis(axis)
	player.jump_held = Input.is_action_pressed("jump")
	if Input.is_action_just_pressed("jump"):
		player.press_jump()
	if Input.is_action_just_pressed("light"):
		player.press_light()
	if Input.is_action_just_pressed("heavy"):
		player.press_heavy()
	if Input.is_action_just_pressed("dash"):
		player.press_dash()
	if Input.is_action_just_pressed("ult"):
		player.press_ult()


func set_autopilot(on: bool) -> void:
	autopilot_on = on
	autopilot.reset()
	player.set_input_axis(0.0)
	player._clear_buffers()
	player.jump_held = true


func reset_stage() -> void:
	paused = false
	hitstop_left = 0.0
	ult_dim = 0.0
	projectiles.clear()
	fx.clear()
	energy = SideData.P_ENERGY_START
	combo = 0
	combo_timer = 0.0
	max_combo = 0
	kills = 0
	hits_landed = 0
	damage_dealt = 0
	hit_keys.clear()
	hitstop_count = 0
	hitstop_total_requested = 0.0
	game_time = 0.0
	current_zone = -1
	player.revive(SideData.PLAYER_SPAWN_X)
	autopilot.reset()
	_spawn_all_enemies()
	camera.snap(player.position.x + 60.0)
	hud.combo_pop = 0.0
	hud.flash = 0.0
	hud.hurt = 0.0
	hud.banner_t = 0.0
	hud._last_combo = 0
	_apply_zone_banner()
	backdrop.focus_x = camera.pos.x


func _apply_zone_banner() -> void:
	var zi: int = SideData.zone_index_at(player.position.x)
	if zi != current_zone:
		current_zone = zi
		var z: Dictionary = SideData.ZONES[zi]
		hud.show_banner(str(z["name"]), str(z["sub"]))


func request_hitstop(seconds: float) -> void:
	if seconds <= 0.0:
		return
	hitstop_left = maxf(hitstop_left, minf(seconds, 0.333))
	hitstop_count += 1
	hitstop_total_requested += seconds


func on_ult_started() -> void:
	ult_dim = 1.0
	camera.punch_zoom(0.05)
	camera.add_trauma(0.25)
	hud.flash = maxf(hud.flash, 0.20)
	fx.spawn_ring(player.position + Vector2(0.0, -80.0), 30.0, 250.0, SideData.C_CRIMSON, 0.42, 8.0)


func on_ult_finish() -> void:
	ult_dim = 1.0


# ---------------- 主模拟步 ----------------

func advance(dt: float) -> void:
	if paused:
		return
	if autopilot_on:
		autopilot.think(self, dt)
	game_time += dt
	ult_dim = maxf(ult_dim - dt * 0.85, 0.0)
	_apply_zone_banner()

	if hitstop_left > 0.0:
		hitstop_left = maxf(hitstop_left - dt, 0.0)
		camera.advance(dt, camera.target_for(player))
		hud.advance(dt)
		backdrop.advance(dt, camera.pos.x)
		stage.advance(dt, camera.pos.x)
		return

	player.advance(dt)
	for e in enemies:
		if is_instance_valid(e) and not e.removed:
			e.advance(dt)
	_update_projectiles(dt)
	_resolve_player_hits()
	_resolve_enemy_attacks()
	_cleanup_enemies()
	fx.update(dt)

	combo_timer = maxf(combo_timer - dt, 0.0)
	if combo_timer <= 0.0:
		combo = 0
	camera.advance(dt, camera.target_for(player))
	hud.advance(dt)
	backdrop.advance(dt, camera.pos.x)
	stage.advance(dt, camera.pos.x)
	queue_redraw()


func _cleanup_enemies() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		if enemies[i].removed:
			enemies[i].queue_free()
			enemies.remove_at(i)


# ---------------- 玩家命中结算 ----------------

func _attack_box(anchor: Vector2, facing: int, data: Dictionary) -> Rect2:
	var r: float = float(data.get("range", 100.0))
	var back: float = float(data.get("back", 0.0))
	var h: float = float(data.get("height", 120.0))
	var x0: float = anchor.x - back
	var x1: float = anchor.x + r
	if facing < 0:
		x0 = anchor.x - r
		x1 = anchor.x + back
	return Rect2(x0, anchor.y - h, x1 - x0, h + 12.0)


func _resolve_player_hits() -> void:
	var reqs: Array[Dictionary] = player.take_hit_requests()
	for req in reqs:
		var data: Dictionary = req["data"]
		var anchor: Vector2 = req["anchor"]
		var facing: int = int(req["facing"])
		var radial: bool = bool(req.get("radial", false))
		var radius: float = float(req.get("radius", 100.0))
		var box := _attack_box(anchor, facing, data)
		for e in enemies:
			if not e.is_alive():
				continue
			var hit: bool = false
			if radial:
				var ec: Vector2 = e.center()
				hit = absf(ec.x - anchor.x) <= radius + float(e.cfg["half_w"]) * 0.4 \
					and ec.y >= anchor.y - float(data.get("height", 240.0)) - 80.0 \
					and ec.y <= anchor.y + 90.0
			else:
				hit = box.intersects(e.hurt_rect())
			if hit:
				_apply_player_hit(e, data, req, facing)


func _apply_player_hit(e: SideEnemy, data: Dictionary, req: Dictionary, facing: int) -> void:
	var dir: int = facing
	if bool(req.get("radial", false)):
		dir = 1 if e.position.x >= player.position.x else -1
	var res: Dictionary = e.take_hit(data, dir)
	var dmg: int = int(res.get("damage", 0))
	if dmg <= 0:
		return
	var key: String = str(req.get("key", "atk1"))
	hit_keys[key] = int(hit_keys.get(key, 0)) + 1
	hits_landed += 1
	damage_dealt += dmg
	combo += 1
	combo_timer = SideData.P_COMBO_TIMEOUT
	max_combo = maxi(max_combo, combo)
	energy = minf(SideData.P_ENERGY_MAX, energy + float(data.get("energy", 6.0)))
	var is_big: bool = bool(data.get("big", false))
	request_hitstop(float(data.get("hitstop", 0.05)))
	camera.add_trauma(float(data.get("trauma", 0.1)))
	var zp: float = float(data.get("zoom_punch", 0.0))
	if zp > 0.0:
		camera.punch_zoom(zp)
	var col: Color = data.get("arc_color", SideData.C_CYAN)
	var ecenter: Vector2 = e.center()
	fx.spawn_hit(ecenter, dir, col, is_big)
	fx.spawn_damage_number(ecenter + Vector2(0.0, -float(e.cfg["height"]) * 0.35), dmg,
		SideData.C_GOLD if is_big else SideData.C_WHITE, is_big)
	if bool(res.get("killed", false)):
		kills += 1
		energy = minf(SideData.P_ENERGY_MAX, energy + float(e.cfg.get("gold", 10.0)))
		fx.spawn_ring(ecenter, 20.0, 130.0, col, 0.32, 6.0)
		fx.spawn_dust(e.position, 9, Color(0.82, 0.80, 0.76))
		camera.add_trauma(0.15)
	if bool(res.get("staggered", false)):
		fx.spawn_ring(ecenter, 20.0, 120.0, SideData.C_GOLD, 0.30, 5.0)
		camera.add_trauma(0.2)


# ---------------- 敌人攻击 / 投射物 ----------------

func _resolve_enemy_attacks() -> void:
	for e in enemies:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		var atk: Dictionary = e.get_active_attack()
		if atk.is_empty():
			continue
		var facing: int = e.facing
		var reach: float = float(atk.get("reach", 100.0))
		var h: float = float(atk.get("height", 120.0))
		var x0: float = e.position.x - reach * 0.3
		var x1: float = e.position.x + reach
		if facing < 0:
			x0 = e.position.x - reach
			x1 = e.position.x + reach * 0.3
		var hit_rect := Rect2(x0, e.position.y - h, x1 - x0, h + 12.0)
		var shock: float = float(atk.get("shock_radius", 0.0))
		var p_rect := Rect2(player.position.x - 24.0, player.position.y - SideData.P_BODY_H, 48.0, SideData.P_BODY_H)
		var in_shock: bool = shock > 0.0 and absf(player.position.x - e.position.x) <= shock \
			and absf(player.position.y - e.position.y) <= 150.0
		var will_hit: bool = hit_rect.intersects(p_rect) or in_shock
		# 挥击/震波表现
		fx.spawn_dust(Vector2(e.position.x + float(facing) * reach * 0.55, e.position.y), 6, Color(0.86, 0.82, 0.74))
		if shock > 0.0:
			fx.spawn_ring(Vector2(e.position.x, e.position.y - 10.0), 24.0, shock, Color(1.0, 0.72, 0.4), 0.28, 6.0)
			camera.add_trauma(0.22)
		elif absf(player.position.x - e.position.x) < 320.0:
			camera.add_trauma(0.08)
		if will_hit:
			var pdir: int = 1 if player.position.x >= e.position.x else -1
			if player.take_hit(float(atk["damage"]), pdir, float(atk["kb"])):
				_on_player_hurt(e.position.x, float(atk["damage"]))
		e.mark_attack_checked()


func spawn_enemy_projectile(e: SideEnemy) -> void:
	var origin: Vector2 = e.position + Vector2(0.0, -48.0)
	var target: Vector2 = player.position + Vector2(0.0, -76.0)
	var dv: Vector2 = target - origin
	if dv.length() < 1.0:
		dv = Vector2(float(e.facing), 0.0)
	dv = dv.normalized()
	projectiles.append({
		"pos": origin, "vel": dv * float(e.cfg["proj_speed"]), "age": 0.0,
		"life": float(e.cfg["proj_life"]), "radius": float(e.cfg["proj_radius"]),
		"damage": float(e.cfg["damage"]), "kb": float(e.cfg["kb"]), "owner": e, "spin": 0.0,
	})
	fx.spawn_ring(origin, 8.0, 34.0, Color(1.0, 0.6, 0.32), 0.2, 4.0)


func _update_projectiles(dt: float) -> void:
	var i: int = projectiles.size() - 1
	while i >= 0:
		var pr: Dictionary = projectiles[i]
		pr["age"] = float(pr["age"]) + dt
		var vel: Vector2 = pr["vel"]
		var pos: Vector2 = Vector2(pr["pos"]) + vel * dt
		pr["pos"] = pos
		pr["spin"] = float(pr["spin"]) + dt * 6.5
		var pcenter: Vector2 = player.position + Vector2(0.0, -64.0)
		var hit_player: bool = pos.distance_to(pcenter) <= float(pr["radius"]) + 30.0
		if hit_player:
			var pdir: int = 1 if vel.x >= 0.0 else -1
			if player.take_hit(float(pr["damage"]), pdir, float(pr["kb"])):
				_on_player_hurt(pos.x, float(pr["damage"]))
			fx.spawn_ring(pos, 6.0, 46.0, Color(1.0, 0.55, 0.32), 0.2, 4.0)
			projectiles.remove_at(i)
		elif float(pr["age"]) >= float(pr["life"]) or pos.x < -40.0 or pos.x > SideData.STAGE_W + 40.0:
			projectiles.remove_at(i)
		i -= 1


func _on_player_hurt(src_x: float, dmg: float) -> void:
	combo = 0
	combo_timer = 0.0
	request_hitstop(0.10)
	camera.add_trauma(0.5)
	hud.hurt = 1.0
	hud.flash = maxf(hud.flash, 0.14)
	var dir: int = 1 if player.position.x >= src_x else -1
	fx.spawn_sparks(player.position + Vector2(0.0, -84.0), dir, SideData.C_CRIMSON, 14, 200.0, 480.0)
	fx.spawn_damage_number(player.position + Vector2(0.0, -150.0), int(dmg), Color(1.0, 0.42, 0.42), false)


func respawn_player() -> void:
	respawn_count += 1
	player.revive(SideData.PLAYER_SPAWN_X)
	camera.snap(player.position.x + 60.0)
	combo = 0
	combo_timer = 0.0
	hud.hurt = 0.0


# ---------------- 工具 API ----------------

func world_to_screen(p: Vector2) -> Vector2:
	var z: float = camera.zoom_scale
	return (p - camera.pos) * z + Vector2(640.0, 360.0) + camera.screen_offset


func count_alive() -> int:
	var n: int = 0
	for e in enemies:
		if e.is_alive():
			n += 1
	return n


func snapshot() -> Dictionary:
	var alive: int = 0
	for e in enemies:
		if e.is_alive():
			alive += 1
	return {
		"game_time": game_time, "paused": paused, "autopilot": autopilot_on,
		"energy": energy, "combo": combo, "max_combo": max_combo, "kills": kills,
		"hits_landed": hits_landed, "damage_dealt": damage_dealt,
		"hitstop_left": hitstop_left, "hitstop_count": hitstop_count,
		"enemies": enemies.size(), "alive_enemies": alive, "total_enemies": total_enemies,
		"zone": current_zone, "ult_dim": ult_dim, "projectiles": projectiles.size(),
		"player_state": player.state, "player_state_name": player.anim_name(),
		"player_x": player.position.x, "player_y": player.position.y,
		"player_hp": player.hp, "player_vx": player.vx, "player_vy": player.vy,
		"player_on_floor": player.on_floor, "player_facing": player.facing,
		"camera_pos": camera.pos, "camera_trauma": camera.trauma,
		"hit_keys": hit_keys.duplicate(),
	}


func _queue_redraws() -> void:
	player.queue_redraw()
	for e in enemies:
		if is_instance_valid(e):
			e.queue_redraw()


func _draw() -> void:
	for pr in projectiles:
		var pos: Vector2 = pr["pos"]
		var col := Color(1.0, 0.56, 0.30)
		draw_circle(pos, 28.0, Color(col.r, col.g, col.b, 0.12), true, -1.0, true)
		draw_circle(pos, 17.0, Color(col.r, col.g, col.b, 0.24), true, -1.0, true)
		draw_set_transform(pos, float(pr.get("spin", 0.0)), Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(-9, -12), Vector2(9, -12), Vector2(9, 12), Vector2(-9, 12)]),
			Color(0.97, 0.93, 0.82))
		draw_line(Vector2(0, -8), Vector2(0, 8), Color(0.86, 0.26, 0.24), 2.4, true)
		draw_circle(Vector2.ZERO, 4.5, Color(1.0, 0.78, 0.4), true, -1.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
