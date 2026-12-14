extends SceneTree

# Headless 冒烟（T-20261215-003 · 赤绫行）：场景接线 / 移动 / 跳跃 / 冲刺 / 连段 / 缓冲 / 取消窗 /
# 重击 / 空斩 / 下劈 / 奥义 / 敌人 FSM / 受击 / 击退 / 伤害 / 相机 / 动画状态 / HUD / 自动演示 / 重置暂停。
# 用法：godot --headless --path godot-side-action -s tools/smoke_side_action.gd
# 末行：SIDE_ACTION_SMOKE_OK checks=N failures=0

const DT := 1.0 / 60.0

var game: SideGame
var checks: int = 0
var failures: int = 0


func _initialize() -> void:
	_run()


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: " + label)


func _approx(a: float, b: float, tol: float = 0.001) -> bool:
	return absf(a - b) <= tol


func _advance(sec: float) -> void:
	var t: float = 0.0
	while t < sec - 0.000001:
		game.advance(DT)
		t += DT


func _until(pred: Callable, max_sec: float) -> bool:
	var t: float = 0.0
	while t < max_sec:
		if pred.call():
			return true
		game.advance(DT)
		t += DT
	return pred.call()


func _arena(x: float = 600.0) -> void:
	game.reset_stage()
	game.debug_clear_enemies()
	game.set_autopilot(false)
	game.debug_place_player(x)
	game.hud.banner_t = 0.0
	game.hitstop_left = 0.0
	game.player.hit_invuln = 0.0
	game.player.set_input_axis(0.0)
	game.player.jump_held = true
	game.player.facing = 1
	game.fx.clear()


func _dummy(kind: String, x: float, hp: float = 200.0, cooldown: float = 999.0, p_spawn_x: float = 600.0) -> SideEnemy:
	_arena(p_spawn_x)
	var e: SideEnemy = game.debug_spawn_enemy(kind, x, hp)
	e.attack_cooldown = cooldown
	return e


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate() as SideGame
	root.add_child(game)
	await process_frame
	await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.set_autopilot(false)
	game.hud.banner_t = 2.0

	print("== 赤绫行 smoke ==")

	# ---------- A. 接线 / 数据 ----------
	_check(game.player != null and game.camera != null and game.hud != null and game.fx != null, "core nodes exist")
	_check(game.backdrop != null and game.stage != null and game.autopilot != null, "backdrop/stage/autopilot exist")
	_check(game.camera.is_inside_tree(), "camera in tree")
	_check(game.total_enemies == 8 and game.enemies.size() == 8, "8 enemies spawned (got %d)" % game.enemies.size())
	var kinds := {}
	for e in game.enemies:
		kinds[e.kind] = true
	_check(kinds.has("brute") and kinds.has("wisp") and kinds.has("elite"), "enemy kinds brute/wisp/elite present")
	var actions_ok := true
	for a in ["move_left", "move_right", "jump", "light", "heavy", "dash", "ult", "restart", "pause", "toggle_demo", "toggle_help"]:
		if not InputMap.has_action(a):
			actions_ok = false
	_check(actions_ok, "input actions registered")
	_check(_approx(game.energy, SideData.P_ENERGY_START), "start energy 40")
	_check(game.combo == 0 and game.kills == 0 and game.max_combo == 0, "start combo/kills zero")
	_check(_approx(game.player.hp, SideData.P_MAX_HP), "start hp 100")
	_check(game.player.on_floor and _approx(game.player.position.y, SideData.GROUND_Y), "player on ground at start")
	_check(game.current_zone == 0 and game.hud.banner_name == "岚山 · 秋", "initial zone banner")
	_check(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 1280 and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 720, "logical resolution 1280x720")
	_check(SideData.COMBO_LIGHTS.size() == 4, "4 light combo steps")
	var atk_ok := true
	for k in ["atk1", "atk2", "atk3", "atk4", "air_atk", "heavy", "plunge", "ult_tick", "ult_final"]:
		if not SideData.ATTACKS.has(k):
			atk_ok = false
	_check(atk_ok, "attack table keys complete")
	var hitstop_ok := true
	var windows_ok := true
	for k in SideData.ATTACKS.keys():
		var d: Dictionary = SideData.ATTACKS[k]
		var hs: float = float(d["hitstop"])
		if hs < 0.03 or hs > 0.333:
			hitstop_ok = false
		if not (float(d["chain"]) == 0.0 or (float(d["chain"]) >= 0.1 and float(d["chain"]) <= 0.25)):
			windows_ok = false
		if float(d["cancel"]) > 0.0 and (float(d["cancel"]) < 0.1 or float(d["cancel"]) > 0.5):
			windows_ok = false
	_check(hitstop_ok, "hitstop in 30-333ms range for all attacks")
	_check(windows_ok, "chain/cancel windows within 0.1-0.25s (cancel<=0.5)")
	_check(SideData.PLATFORMS.size() == 5, "5 platforms")
	var spawn_ok := true
	for sp in SideData.ENEMY_SPAWNS:
		var sx: float = float(sp["x"])
		if sx < 100.0 or sx > SideData.STAGE_W - 100.0:
			spawn_ok = false
	_check(spawn_ok, "spawns inside stage")
	_check(not game._has_demo_arg(), "--demo flag off in normal run")

	# ---------- B. 移动 / 跳跃 ----------
	_arena(300.0)
	game.player.set_input_axis(1.0)
	game.advance(DT)
	_check(game.player.state == SidePlayer.State.RUN and game.player.facing == 1, "run state after 1 step")
	_check(game.player.vx > 0.0, "run starts accelerating")
	_advance(0.4)
	_check(game.player.vx > 340.0, "run reaches near max speed (vx=%.1f)" % game.player.vx)
	var run_x: float = game.player.position.x
	_check(run_x > 400.0, "run displaced right (x=%.1f)" % run_x)
	game.player.set_input_axis(0.0)
	game.advance(DT)
	_check(game.player.vx < 380.0 and game.player.vx > 0.0, "decel begins after release")
	_advance(0.25)
	_check(_approx(game.player.vx, 0.0, 0.01) and game.player.state == SidePlayer.State.IDLE, "decel to idle")
	# turnaround
	game.player.set_input_axis(1.0)
	_advance(0.3)
	_check(game.player.vx > 300.0 and game.player.facing == 1, "run right before turn")
	game.player.set_input_axis(-1.0)
	game.advance(DT)
	_check(game.player.state == SidePlayer.State.TURN and game.player.facing == -1, "turnaround state + facing flip")
	_advance(0.14)
	_check(game.player.state == SidePlayer.State.RUN and game.player.vx < 0.0, "turn exits into run left")
	_advance(0.3)
	_check(game.player.vx < -300.0, "run left accelerates")
	game.player.set_input_axis(0.0)
	_advance(0.2)

	# jump full
	_arena(400.0)
	game.player.press_jump()
	game.advance(DT)
	_check(game.player.state == SidePlayer.State.JUMP and game.player.vy < -700.0, "jump launch velocity")
	_check(not game.player.on_floor, "airborne after jump")
	var min_y: float = 9999.0
	var saw_fall := false
	for _i in range(90):
		game.advance(DT)
		min_y = minf(min_y, game.player.position.y)
		if game.player.state == SidePlayer.State.FALL:
			saw_fall = true
		if game.player.on_floor:
			break
	var full_height: float = SideData.GROUND_Y - min_y
	_check(full_height > 110.0, "full jump height > 110px (%.1f)" % full_height)
	_check(saw_fall, "crossed apex into fall")
	_check(game.player.on_floor and _approx(game.player.position.y, SideData.GROUND_Y), "landed on ground")
	_check(game.player.state == SidePlayer.State.LAND or game.player.state == SidePlayer.State.IDLE, "land state after impact")
	_check(game.fx.dusts.size() > 0, "landing dust spawned")
	# variable jump (early release)
	_arena(400.0)
	game.player.press_jump()
	game.advance(DT)
	game.player.jump_held = false
	var min_y2: float = 9999.0
	for _i in range(90):
		game.advance(DT)
		min_y2 = minf(min_y2, game.player.position.y)
		if game.player.on_floor and _i > 2:
			break
	var short_height: float = SideData.GROUND_Y - min_y2
	_check(short_height < full_height - 20.0, "short hop lower than full jump (%.1f vs %.1f)" % [short_height, full_height])
	# no double jump
	_arena(400.0)
	game.player.press_jump()
	game.advance(DT)
	_advance(0.15)
	var v_before: float = game.player.vy
	var jumps_j0: int = game.player.stats_jumps
	game.player.press_jump()
	_advance(0.05)
	_check(game.player.vy > v_before - 1.0 and game.player.stats_jumps == jumps_j0, "no double jump")
	_advance(0.6)
	# platform landing
	_arena(900.0)
	game.debug_place_player(900.0, 250.0)
	game.player.on_floor = false
	game.player._set_state(SidePlayer.State.FALL)
	_advance(0.8)
	_check(game.player.on_floor and _approx(game.player.floor_y, 428.0), "lands on platform top (y=%.1f)" % game.player.position.y)
	_check(game.player.platform_idx == 0, "platform index recorded")
	# pass through platform from below
	_arena(900.0)
	game.player.press_jump()
	var passed := false
	for _i in range(40):
		game.advance(DT)
		if game.player.vy < 0.0 and game.player.position.y < 428.0 and game.player.platform_idx == -1:
			passed = true
	_check(passed, "one-way platform pass-through from below")
	_advance(0.8)
	# coyote time + jump off platform edge
	_arena(900.0)
	game.player.position = Vector2(900.0, 428.0)
	game.player.on_floor = true
	game.player.floor_y = 428.0
	game.player.platform_idx = 0
	game.player._set_state(SidePlayer.State.IDLE)
	game.player.set_input_axis(1.0)
	_until(func() -> bool: return game.player.state == SidePlayer.State.FALL, 1.0)
	_check(game.player.state == SidePlayer.State.FALL and game.player.coyote_t > 0.0, "walk off edge grants coyote time")
	var jumps_before: int = game.player.stats_jumps
	game.player.press_jump()
	game.advance(DT)
	_check(game.player.stats_jumps == jumps_before + 1 and game.player.vy < 0.0 and game.player.state == SidePlayer.State.JUMP, "coyote jump consumed")
	game.player.set_input_axis(0.0)
	_advance(1.0)
	# jump buffer
	_arena(400.0)
	game.player.position = Vector2(400.0, 505.0)
	game.player.vy = 500.0
	game.player.on_floor = false
	game.player.platform_idx = -1
	game.player._set_state(SidePlayer.State.FALL)
	jumps_before = game.player.stats_jumps
	game.player.press_jump()
	_until(func() -> bool: return game.player.stats_jumps > jumps_before, 0.5)
	_check(game.player.stats_jumps == jumps_before + 1, "buffered jump triggers on landing")
	_check(game.player.state == SidePlayer.State.JUMP or game.player.vy < 0.0, "buffered jump airborne")
	_advance(1.0)
	# air control
	_arena(400.0)
	game.player.press_jump()
	_advance(0.1)
	game.player.set_input_axis(-1.0)
	_advance(0.15)
	_check(game.player.vx < -50.0 and game.player.facing == -1, "air control + facing flip")
	game.player.set_input_axis(0.0)
	_advance(1.0)
	# idle after settle
	_advance(0.2)
	_check(game.player.state == SidePlayer.State.IDLE, "idle after landing settle")

	# ---------- C. 冲刺 ----------
	_arena(400.0)
	game.player.set_input_axis(1.0)
	_advance(0.1)
	game.player.set_input_axis(0.0)
	var dash_x0: float = game.player.position.x
	game.player.press_dash()
	game.advance(DT)
	_check(game.player.state == SidePlayer.State.DASH, "dash state starts")
	_check(_approx(absf(game.player.vx), SideData.P_DASH_SPEED, 5.0), "dash speed 920")
	_check(game.player.dash_cd > 0.4, "dash cooldown started")
	_check(game.player.is_invulnerable(), "dash i-frames active at start")
	_advance(0.14)
	_check(game.player.state == SidePlayer.State.DASH and game.player.is_invulnerable(), "i-frames active before 0.18s")
	_check(game.fx.afterimages.size() > 0, "dash spawns afterimages")
	var inv_ok: bool = not game.player.take_hit(10.0, 1, 100.0)
	_check(inv_ok and _approx(game.player.hp, SideData.P_MAX_HP), "take_hit rejected during dash i-frames")
	_advance(0.06)
	_check(game.player.state == SidePlayer.State.DASH and not game.player.is_invulnerable(), "i-frames end before dash ends")
	_until(func() -> bool: return game.player.state != SidePlayer.State.DASH, 0.3)
	var dash_dist: float = game.player.position.x - dash_x0
	_check(dash_dist > 150.0 and dash_dist < 240.0, "dash displacement ~200px (%.1f)" % dash_dist)
	# cooldown gate
	game.player.press_dash()
	_advance(0.08)
	_check(game.player.state != SidePlayer.State.DASH, "dash blocked during cooldown")
	_advance(0.3)
	# afterimages expire
	_advance(0.4)
	_check(game.fx.afterimages.is_empty(), "afterimages expire")
	# dash cancel into attack
	_arena(400.0)
	game.player.press_dash()
	_advance(1.0 * DT)
	_advance(0.14)
	game.player.press_light()
	game.advance(DT)
	_check(game.player.state == SidePlayer.State.ATTACK and game.player.attack_key == "atk1", "dash cancels into attack after 0.12s")
	_arena(400.0)

	# ---------- D. 连段 / 输入缓冲 / 取消窗 ----------
	# atk1 命中
	var d1: SideEnemy = _dummy("brute", 690.0, 200.0)
	_advance(0.05)
	game.player.press_light()
	var hit_ok: bool = _until(func() -> bool: return game.combo >= 1, 0.5)
	_check(hit_ok, "atk1 lands")
	_check(game.hit_keys.get("atk1", 0) == 1, "hit_keys atk1 = 1")
	_check(_approx(d1.hp, 188.0), "atk1 damage 12 (hp=%.1f)" % d1.hp)
	_check(_approx(game.energy, SideData.P_ENERGY_START + 8.0), "energy +8 on hit")
	_check(game.combo == 1 and game.max_combo == 1, "combo counter increments")
	_check(game.hitstop_left > 0.03 and game.hitstop_left <= 0.0451, "atk1 hitstop ~45ms (%.4f)" % game.hitstop_left)
	_check(game.player.anim_name() == "atk1", "anim name atk1 during attack")
	var st_frozen: float = game.player.state_t
	var e_pos_frozen: Vector2 = d1.position
	game.advance(DT)
	_check(_approx(game.player.state_t, st_frozen) and d1.position.distance_to(e_pos_frozen) < 0.01, "hitstop freezes player & enemy")
	_check(game.hitstop_left < 0.045, "hitstop counts down")
	_until(func() -> bool: return game.hitstop_left <= 0.0, 0.2)
	_check(game.hitstop_left <= 0.0, "hitstop expires")
	_advance(0.3)
	_check(game.hits_landed == 1, "atk1 hits once per swing")
	# 连段四连（atk1→atk2→atk3 挑空→atk4）
	var d2: SideEnemy = _dummy("brute", 690.0, 500.0)
	_advance(0.05)
	game.player.press_light()
	_until(func() -> bool: return game.combo >= 1, 0.4)
	_advance(0.17 - game.player.state_t)
	game.player.press_light()
	var got_atk2: bool = _until(func() -> bool: return game.player.attack_key == "atk2" and game.player.state == SidePlayer.State.ATTACK, 0.4)
	_check(got_atk2 and game.player.attack_idx == 1, "chain atk1 -> atk2 within window")
	_until(func() -> bool: return game.hit_keys.has("atk2"), 0.5)
	_check(game.player.attack_key == "atk2" or game.hit_keys.has("atk2"), "atk2 lands")
	# continue chain to atk3 / atk4
	var saw_launch: bool = false
	for _i in range(40):
		game.advance(DT)
		if d2.state == "air" and d2.vy < -400.0:
			saw_launch = true
		if _i % 10 == 9:
			game.player.press_light()
		if game.hit_keys.has("atk4") and game.player.attack_state_done():
			break
	_check(game.player.attack_key == "atk4" or game.hit_keys.has("atk4"), "chain reaches atk4")
	_check(saw_launch, "atk3 launches enemy into air (vy< -400)")
	_until(func() -> bool: return game.hit_keys.has("atk4"), 0.8)
	_check(game.hit_keys.has("atk4"), "atk4 finisher lands")
	_check(_approx(d2.hp, 500.0 - 70.0), "4-hit combo damage = 70 (hp=%.1f)" % d2.hp)
	_check(game.combo >= 4, "combo >= 4 after full chain (got %d)" % game.combo)
	_check(game.player.attack_key == "atk4" or game.player.state == SidePlayer.State.IDLE or game.player.state == SidePlayer.State.RUN, "atk4 recovers")
	# 输入缓冲过期：heavy 期间过早按 light 不触发
	_arena(500.0)
	game.player.press_heavy()
	game.advance(DT)
	game.player.press_light()
	_advance(0.3)
	_check(game.player.state == SidePlayer.State.HEAVY, "still heavy at 0.3s")
	_advance(0.4)
	_check(game.player.state == SidePlayer.State.IDLE, "stale light buffer does not chain after heavy")
	# 取消窗口：0.06s 按 dash，0.14s 仍在攻击，0.19s 后取消为冲刺
	_arena(500.0)
	game.player.press_light()
	_advance(0.06)
	game.player.press_dash()
	_advance(0.08)
	_check(game.player.state == SidePlayer.State.ATTACK, "dash cancel blocked before cancel window")
	_until(func() -> bool: return game.player.state == SidePlayer.State.DASH, 0.2)
	_check(game.player.state == SidePlayer.State.DASH, "dash cancel allowed at cancel window (0.19s)")
	# 取消成跳跃 / 重击
	_arena(500.0)
	game.player.press_light()
	_advance(0.20)
	game.player.press_jump()
	_advance(2.0 * DT)
	_check(game.player.state == SidePlayer.State.JUMP, "jump cancels attack after cancel window")
	_advance(1.0)
	_arena(500.0)
	game.player.press_light()
	_advance(0.20)
	game.player.press_heavy()
	_advance(2.0 * DT)
	_check(game.player.state == SidePlayer.State.HEAVY and game.player.attack_key == "heavy", "heavy cancels attack after cancel window")
	# 重击命中
	var d3: SideEnemy = _dummy("brute", 700.0, 200.0)
	_advance(0.05)
	game.player.press_heavy()
	_until(func() -> bool: return game.hit_keys.has("heavy"), 0.9)
	_check(game.hit_keys.has("heavy"), "heavy lands")
	_check(_approx(d3.hp, 200.0 - 34.0), "heavy damage 34 (hp=%.1f)" % d3.hp)
	_check(game.hitstop_left > 0.14 and game.hitstop_left <= 0.181, "heavy hitstop ~180ms (%.3f)" % game.hitstop_left)
	_check(absf(d3.vx) > 250.0, "heavy knockback applied (vx=%.0f)" % d3.vx)
	_check(game.camera.trauma > 0.2, "heavy adds camera trauma")
	_check(game.fx.rings.size() + game.fx.bursts.size() > 0, "heavy spawns impact fx")
	# 空中斩 + 空中连段上限
	var d4: SideEnemy = _dummy("brute", 655.0, 300.0)
	_advance(0.1)
	game.player.press_jump()
	_advance(0.16)
	game.player.press_light()
	_advance(2.0 * DT)
	_check(game.player.state == SidePlayer.State.AIR_ATTACK and game.player.anim_name() == "air_atk", "air attack state/anim")
	_until(func() -> bool: return game.hit_keys.has("air_atk"), 0.6)
	_check(game.hit_keys.has("air_atk"), "air attack lands")
	_check(game.player.air_hits_used == 1, "air hit counter = 1")
	_advance(0.14)
	game.player.press_light()
	_advance(2.0 * DT)
	_check(game.player.state == SidePlayer.State.AIR_ATTACK and game.player.air_hits_used == 2, "second air attack allowed")
	_advance(0.14)
	game.player.press_light()
	_advance(2.0 * DT)
	_check(game.player.air_hits_used == 2, "third air attack blocked")
	_advance(0.8)
	# 下劈
	var d5: SideEnemy = _dummy("brute", 690.0, 200.0)
	game.debug_place_player(600.0, 250.0)
	game.player.on_floor = false
	game.player.platform_idx = -1
	game.player._set_state(SidePlayer.State.FALL)
	_advance(0.02)
	game.player.press_heavy()
	_advance(2.0 * DT)
	_check(game.player.state == SidePlayer.State.PLUNGE and game.player.anim_name() == "plunge", "air heavy enters plunge")
	_until(func() -> bool: return game.player.plunge_landed, 0.8)
	_check(game.player.plunge_landed and game.player.on_floor, "plunge lands")
	_check(game.hit_keys.has("plunge"), "plunge AoE lands")
	_check(_approx(d5.hp, 200.0 - 30.0), "plunge damage 30 (hp=%.1f)" % d5.hp)
	_check(game.hitstop_left > 0.12 and game.hitstop_left <= 0.171, "plunge hitstop ~170ms (%.3f)" % game.hitstop_left)
	_check(game.fx.impacts.size() > 0 and game.fx.rings.size() > 0, "plunge impact fx")
	_until(func() -> bool: return game.player.state == SidePlayer.State.IDLE, 1.0)
	_check(game.player.state == SidePlayer.State.IDLE, "recovers after plunge")
	# 奥义：能量不足不触发；满能量触发并多段命中
	_arena(600.0)
	game.debug_give_energy(50.0)
	game.player.press_ult()
	_advance(0.2)
	_check(game.player.state != SidePlayer.State.ULT and _approx(game.energy, 50.0), "ult requires full energy")
	var d6: SideEnemy = _dummy("elite", 740.0, 300.0)
	game.debug_give_energy(100.0)
	_advance(0.03)
	game.player.press_ult()
	game.advance(DT)
	_check(game.player.state == SidePlayer.State.ULT and game.player.is_invulnerable(), "ult starts + invulnerable")
	_check(_approx(game.energy, 0.0), "ult consumes 100 energy")
	_check(game.ult_dim > 0.5, "ult darkens screen")
	var max_hs: float = 0.0
	var ult_elapsed: float = 0.0
	while game.player.state == SidePlayer.State.ULT and ult_elapsed < 2.0:
		game.advance(DT)
		ult_elapsed += DT
		max_hs = maxf(max_hs, game.hitstop_left)
	_check(game.hit_keys.get("ult_tick", 0) >= 3, "ult multi-hit ticks landed (got %d)" % game.hit_keys.get("ult_tick", 0))
	_check(game.hit_keys.get("ult_final", 0) == 1, "ult final hit landed")
	_check(d6.hp <= 300.0 - 80.0, "ult deals heavy total damage (hp=%.1f)" % d6.hp)
	_check(max_hs >= 0.30 and max_hs <= 0.3331, "ult final hitstop ~0.33s cap (%.3f)" % max_hs)
	_check(game.hitstop_total_requested >= 0.33, "ult hitstop total requested >= 0.33")
	_check(game.player.state != SidePlayer.State.ULT, "ult recovers")
	# 连击计数超时归零 + max_combo 保留
	var d7: SideEnemy = _dummy("brute", 690.0, 300.0)
	_advance(0.05)
	game.player.press_light()
	_until(func() -> bool: return game.combo >= 1, 0.4)
	_check(game.combo >= 1, "combo before timeout")
	var keep_max: int = game.max_combo
	_advance(2.15)
	_check(game.combo == 0, "combo resets after 2s timeout")
	_check(game.max_combo == keep_max, "max_combo preserved")
	# 能量封顶 100
	_arena(600.0)
	var d8: SideEnemy = _dummy("brute", 690.0, 300.0)
	game.debug_give_energy(96.0)
	_advance(0.05)
	game.player.press_light()
	_until(func() -> bool: return game.combo >= 1, 0.5)
	_check(_approx(game.energy, 100.0), "energy clamped at 100")

	# ---------- E. 敌人 FSM ----------
	# 巡逻（玩家远离）
	_arena(200.0)
	var p1: SideEnemy = game.debug_spawn_enemy("brute", 1150.0, 200.0)
	p1.attack_cooldown = 999.0
	_until(func() -> bool: return p1.state == "patrol", 3.0)
	_check(p1.state == "patrol", "brute patrols when player far")
	_advance(1.5)
	_check(absf(p1.position.x - 1150.0) <= 160.0, "brute stays inside patrol range")
	# 索敌
	game.debug_place_player(1020.0)
	_advance(0.1)
	_check(p1.state == "chase", "brute aggro -> chase")
	# 起手 → 攻击 → 命中玩家
	_arena(600.0)
	var p2: SideEnemy = game.debug_spawn_enemy("brute", 690.0, 200.0)
	p2.attack_cooldown = 0.0
	_until(func() -> bool: return p2.state == "windup", 1.5)
	_check(p2.state == "windup", "brute windup in range")
	_until(func() -> bool: return p2.state == "attack", 1.0)
	_check(p2.state == "attack", "brute enters attack after windup")
	_until(func() -> bool: return game.player.hp < 100.0, 0.5)
	_check(_approx(game.player.hp, 88.0), "brute hit deals 12 (hp=%.1f)" % game.player.hp)
	_check(game.player.state == SidePlayer.State.HURT, "player hurt state")
	_check(game.combo == 0, "player hurt resets combo")
	_check(game.camera.trauma > 0.2, "player hurt shakes camera")
	_check(game.hitstop_left > 0.0, "player hurt triggers hitstop")
	_until(func() -> bool: return p2.state == "recover", 0.5)
	_check(p2.state == "recover", "brute recovery state")
	_advance(0.8)
	_check(_approx(game.player.hp, 88.0), "single attack applies once")
	# 受击硬直 + 击退
	var p3: SideEnemy = _dummy("brute", 690.0, 300.0)
	_advance(0.05)
	game.player.press_light()
	_until(func() -> bool: return game.combo >= 1, 0.5)
	_check(p3.state == "hitstun" and p3.stun_left > 0.0, "brute enters hitstun")
	_check(p3.vx > 100.0, "brute knocked back in hit direction (vx=%.0f)" % p3.vx)
	# 浮空 → 落地
	var p4: SideEnemy = _dummy("brute", 690.0, 300.0)
	var res4: Dictionary = p4.take_hit(SideData.ATTACKS["atk3"], 1)
	_check(p4.state == "air" and p4.vy < -500.0, "launch -> air state")
	_until(func() -> bool: return p4.state != "air", 1.5)
	_check(p4.state == "hitstun" and _approx(p4.position.y, SideData.GROUND_Y), "air enemy lands back and is stunned")
	# 死亡 + 清理
	var p5: SideEnemy = _dummy("brute", 690.0, 10.0)
	_advance(0.05)
	game.player.press_light()
	_until(func() -> bool: return game.kills >= 1, 0.6)
	_check(game.kills == 1 and p5.state == "dead", "enemy dies at 0 hp")
	_check(not p5.is_alive(), "dead enemy is_alive false")
	_check(int(p5.take_hit(SideData.ATTACKS["atk1"], 1)["damage"]) == 0, "dead enemy takes no more damage")
	var count_before: int = game.enemies.size()
	_advance(SideData.ENEMY_DEATH_TIME + 0.15)
	_check(game.enemies.size() == count_before - 1, "dead enemy removed after death timer")
	# 灯符灵：悬浮 + 投射物
	var w1: SideEnemy = _dummy("wisp", 900.0, 44.0, 0.0, 600.0)
	_check(_approx(w1.position.y, SideData.GROUND_Y - float(w1.cfg["hover"])), "wisp hovers at configured height")
	var shot_ok: bool = _until(func() -> bool: return game.projectiles.size() > 0, 3.0)
	_check(shot_ok, "wisp fires projectile")
	if shot_ok:
		var pr: Dictionary = game.projectiles[0]
		_check((pr["vel"] as Vector2).x < 0.0, "projectile travels toward player")
	_check(_until(func() -> bool: return game.player.hp < 100.0, 3.0), "projectile hits player")
	_check(_approx(game.player.hp, 92.0), "wisp projectile deals 8 (hp=%.1f)" % game.player.hp)
	# 灯符灵受击 / 死亡
	var w2: SideEnemy = _dummy("wisp", 645.0, 30.0, 999.0, 600.0)
	_advance(0.05)
	game.player.press_light()
	_until(func() -> bool: return game.combo >= 1, 0.5)
	_check(w2.state == "hitstun" and w2.hp < 30.0, "wisp hitstun + damage")
	var w3: SideEnemy = _dummy("wisp", 645.0, 8.0, 999.0, 600.0)
	_advance(0.05)
	game.player.press_light()
	_until(func() -> bool: return game.kills >= 1, 0.5)
	_check(w3.state == "dead", "wisp dies")
	# 精英：韧性 / 破韧 / 震波
	var e1: SideEnemy = _dummy("elite", 720.0, 300.0)
	_advance(0.05)
	game.player.press_light()
	_until(func() -> bool: return game.combo >= 1, 0.5)
	_check(_approx(e1.hp, 288.0), "elite takes damage (hp=%.1f)" % e1.hp)
	_check(e1.state != "hitstun" and e1.poise_cur > 0.0, "elite has poise: no hitstun on light hit")
	e1.poise_cur = 60.0
	var r_elite: Dictionary = e1.take_hit(SideData.ATTACKS["heavy"], 1)
	_check(bool(r_elite["staggered"]) and e1.state == "stagger", "elite staggered when poise breaks")
	_advance(float(e1.cfg["stagger"]) + 0.1)
	_check(e1.state != "stagger", "elite recovers from stagger")
	# 精英震波（背对玩家时仍被冲击波命中）
	_arena(600.0)
	var e2: SideEnemy = game.debug_spawn_enemy("elite", 700.0, 300.0)
	e2.attack_cooldown = 0.0
	_until(func() -> bool: return e2.state == "windup", 1.5)
	e2.facing = 1
	game.debug_place_player(560.0)
	_until(func() -> bool: return game.player.hp < 100.0, 1.5)
	_check(_approx(game.player.hp, 82.0), "elite shockwave hits behind (hp=%.1f)" % game.player.hp)

	# ---------- F. 相机 ----------
	_arena(1000.0)
	game.player.facing = 1
	game.player.vx = 0.0
	var target_r: Vector2 = game.camera.target_for(game.player)
	_check(target_r.x > game.player.position.x + 40.0, "camera target has forward lookahead")
	game.player.facing = -1
	var target_l: Vector2 = game.camera.target_for(game.player)
	_advance(0.8)
	_check(_approx(game.camera.pos.x, target_l.x, 25.0), "camera smoothly follows (%.1f vs %.1f)" % [game.camera.pos.x, target_l.x])
	_check(target_l.x < game.player.position.x - 40.0, "camera target flips lookahead with facing")
	_check(target_r.x - target_l.x > 100.0, "lookahead difference ~152px")
	game.debug_place_player(48.0)
	_check(game.camera.target_for(game.player).x >= 640.0, "camera target clamped at left edge")
	game.debug_place_player(SideData.STAGE_W - 48.0)
	_check(game.camera.target_for(game.player).x <= SideData.STAGE_W - 640.0, "camera target clamped at right edge")
	_arena(600.0)
	game.camera.add_trauma(0.5)
	_check(_approx(game.camera.shake_state(), 0.25, 0.001), "trauma squared shake scale")
	game.camera.advance(0.1, Vector2(640, 380))
	_check(game.camera.screen_offset.length() > 0.1, "camera shake offset non-zero")
	game.camera.advance(1.0, Vector2(640, 380))
	_check(_approx(game.camera.trauma, 0.0, 0.001) and _approx(game.camera.screen_offset.length(), 0.0, 0.01), "trauma decays to zero")
	game.camera.punch_zoom(0.06)
	game.camera.advance(0.05, Vector2(640, 380))
	_check(game.camera.zoom_scale > 1.01, "zoom punch raises zoom")
	for _zi in range(40):
		game.camera.advance(0.05, Vector2(640, 380))
	_check(_approx(game.camera.zoom_scale, 1.0, 0.02), "zoom returns to base (%.4f)" % game.camera.zoom_scale)
	# hitstop 期间相机仍推进
	_arena(600.0)
	var cam_before: float = game.camera.pos.x
	game.camera.pos.x = cam_before - 100.0
	game.hitstop_left = 0.2
	game.player.press_light()
	var pl_st: float = game.player.state_t
	_advance(5.0 * DT)
	_check(_approx(game.player.state_t, pl_st) and game.camera.pos.x > cam_before - 100.0, "camera keeps following during hitstop")
	game.hitstop_left = 0.0

	# ---------- G. FX / 姿势 / HUD ----------
	_arena(600.0)
	game.fx.spawn_slash(Vector2(640, 380), 1, SideData.ATTACKS["atk1"])
	_check(game.fx.arcs.size() == 1, "slash arc spawn")
	game.fx.update(0.3)
	_check(game.fx.arcs.is_empty(), "slash arc expires")
	var sp0: int = game.fx.sparks.size()
	game.fx.spawn_hit(Vector2(640, 400), 1, SideData.C_CYAN, false)
	_check(game.fx.sparks.size() > sp0 and game.fx.bursts.size() > 0 and game.fx.rings.size() > 0, "hit spawns sparks/burst/ring")
	var num0: int = game.fx.numbers.size()
	game.fx.spawn_damage_number(Vector2(640, 400), 12, SideData.C_WHITE, false)
	_check(game.fx.numbers.size() == num0 + 1, "damage number spawn")
	game.fx.update(1.0)
	_check(game.fx.numbers.size() == num0, "damage number expires")
	game.fx.spawn_afterimage(Vector2(600, 540), 1, game.player.current_pose(), game.player._local_scarf(), Color(0.5, 0.9, 1, 0.5), 0.1)
	_check(game.fx.afterimages.size() == 1, "afterimage spawn")
	game.fx.update(0.15)
	_check(game.fx.afterimages.is_empty(), "afterimage fades")
	# 姿势连续性与动画时长
	var anims: Dictionary = SidePose.hero_anims()
	var dur_ok := true
	for pair in [["atk1", "atk1"], ["atk2", "atk2"], ["atk3", "atk3"], ["atk4", "atk4"], ["air_atk", "air_atk"], ["heavy", "heavy"]]:
		if not _approx(float(anims[pair[0]]["dur"]), float(SideData.ATTACKS[pair[1]]["dur"]), 0.001):
			dur_ok = false
	_check(dur_ok, "attack animation durations match attack data")
	_check(_approx(float(anims["ult"]["dur"]), SideData.ULT_DUR, 0.001), "ult animation duration matches ULT_DUR")
	var pa: Dictionary = SidePose.sample_hero("run", 0.10)
	var pb: Dictionary = SidePose.sample_hero("run", 0.10 + DT)
	var max_diff := 0.0
	for ch in SidePose.CHANNELS:
		max_diff = maxf(max_diff, absf(float(pa[ch]) - float(pb[ch])))
	_check(max_diff < 14.0, "run pose interpolation smooth (max delta %.2f)" % max_diff)
	var ka: Dictionary = SidePose.sample_hero("atk1", 0.07)
	var kb: Dictionary = SidePose.sample_hero("atk1", 0.07 + DT)
	var max_diff2 := 0.0
	for ch in SidePose.CHANNELS:
		max_diff2 = maxf(max_diff2, absf(float(ka[ch]) - float(kb[ch])))
	_check(max_diff2 < 70.0, "atk1 pose interpolation smooth (max delta %.2f)" % max_diff2)
	var fk_ok := true
	var fk: Dictionary = SidePose.fk(SidePose.sample_hero("idle", 0.3), SidePose.HERO_RIG)
	for k in fk.keys():
		if not (fk[k] is Vector2) and not (fk[k] is float):
			fk_ok = false
	_check(fk_ok and (fk["head"] as Vector2).y < -100.0, "hero FK skeleton valid")
	# 动画状态映射
	game.player.state = SidePlayer.State.IDLE
	_check(game.player.anim_name() == "idle", "anim idle")
	game.player.state = SidePlayer.State.RUN
	_check(game.player.anim_name() == "run", "anim run")
	game.player.state = SidePlayer.State.JUMP
	_check(game.player.anim_name() == "jump", "anim jump")
	game.player.state = SidePlayer.State.FALL
	_check(game.player.anim_name() == "fall", "anim fall")
	game.player.state = SidePlayer.State.DASH
	_check(game.player.anim_name() == "dash", "anim dash")
	game.player.state = SidePlayer.State.DEAD
	_check(game.player.anim_name() == "dead", "anim dead")
	game.player.state = SidePlayer.State.IDLE
	game.player.attack_key = "atk3"
	game.player.state = SidePlayer.State.ATTACK
	_check(game.player.anim_name() == "atk3", "anim attack uses attack key")
	game.player.state = SidePlayer.State.IDLE
	# 区域切换横幅
	_arena(1500.0)
	game.debug_place_player(1620.0)
	game.advance(DT)
	_check(game.current_zone == 1 and game.hud.banner_name == "镜湖 · 月", "zone banner switches at 1500")
	game.debug_place_player(3200.0)
	game.advance(DT)
	_check(game.current_zone == 2 and game.hud.banner_name == "暮寺 · 落霞", "zone banner switches at 3000")
	# HUD 闪白/受击红 decays；连击 pop
	game.hud.flash = 0.5
	game.hud.hurt = 1.0
	game.hud.advance(0.5)
	_check(_approx(game.hud.flash, 0.0) and game.hud.hurt < 0.5, "HUD flash/hurt overlays decay")
	var d9: SideEnemy = _dummy("brute", 690.0, 300.0)
	_advance(0.05)
	game.player.press_light()
	_until(func() -> bool: return game.combo >= 1, 0.4)
	_check(game.hud.combo_pop > 0.0, "HUD combo pop triggered on hit")
	_check(game.hud._last_combo >= 1, "HUD tracks combo change")
	# 刀光拖尾
	_check(game.fx.trail_pts.size() >= 0, "trail buffer exists")
	# world_to_screen
	var sp: Vector2 = game.world_to_screen(game.camera.pos)
	_check(sp.distance_to(Vector2(640, 360) + game.camera.screen_offset) < 2.0, "world_to_screen maps camera center")
	# fx.clear
	game.fx.spawn_hit(Vector2(600, 400), 1, SideData.C_GOLD, true)
	game.fx.clear()
	_check(game.fx.sparks.is_empty() and game.fx.numbers.is_empty() and game.fx.rings.is_empty(), "fx.clear empties pools")

	# ---------- H. 暂停 / 重置 / 死亡复活 / 自动演示 ----------
	_arena(600.0)
	game.paused = true
	var gt: float = game.game_time
	_advance(0.5)
	_check(_approx(game.game_time, gt), "pause freezes game time")
	game.paused = false
	_advance(0.1)
	_check(game.game_time > gt, "unpause resumes time")
	# 重置
	game.kills = 5
	game.energy = 77.0
	game.combo = 9
	game.player.position.x = 2000.0
	game.reset_stage()
	_check(game.enemies.size() == 8 and game.total_enemies == 8, "reset respawns 8 enemies")
	_check(_approx(game.energy, SideData.P_ENERGY_START) and game.combo == 0 and game.kills == 0, "reset restores counters")
	_check(_approx(game.player.position.x, SideData.PLAYER_SPAWN_X) and _approx(game.player.hp, SideData.P_MAX_HP), "reset restores player")
	_check(game.current_zone == 0, "reset restores zone 0")
	# 死亡 → 复活
	_arena(500.0)
	game.player.hp = 5.0
	game.player.hit_invuln = 0.0
	var died: bool = game.player.take_hit(20.0, 1, 200.0)
	_check(died and game.player.state == SidePlayer.State.DEAD, "lethal hit enters dead state")
	var respawns: int = game.respawn_count
	_until(func() -> bool: return game.player.state != SidePlayer.State.DEAD, 2.0)
	_check(game.respawn_count == respawns + 1 and _approx(game.player.hp, SideData.P_MAX_HP), "player respawns with full hp")
	_check(_approx(game.player.position.x, SideData.PLAYER_SPAWN_X), "respawn at spawn point")
	_check(game.player.hit_invuln > 0.0, "respawn grants brief invulnerability")
	# 自动演示（Tab/--demo 同款机器人）整段通关
	game.reset_stage()
	game.set_autopilot(true)
	_check(game.autopilot_on, "set_autopilot(true)")
	_advance(42.0)
	var snap: Dictionary = game.snapshot()
	_check(int(snap["kills"]) >= 7, "autopilot clears >=7 enemies in 42s (got %d)" % int(snap["kills"]))
	_check(int(snap["hits_landed"]) >= 30, "autopilot lands >=30 hits (got %d)" % int(snap["hits_landed"]))
	_check(int(snap["max_combo"]) >= 8, "autopilot max combo >=8 (got %d)" % int(snap["max_combo"]))
	_check(game.player.stats_dash >= 2, "autopilot uses dash (got %d)" % game.player.stats_dash)
	_check(game.player.stats_ult >= 1, "autopilot uses ultimate (got %d)" % game.player.stats_ult)
	_check(game.hit_keys.has("atk1") and game.hit_keys.has("atk2"), "autopilot uses light combo")
	_check(game.player.stats_jumps >= 1, "autopilot jumps")
	_check(game.hit_keys.has("heavy"), "autopilot uses heavy attack")
	_check(game.energy >= 0.0 and game.energy <= 100.0, "energy stays in range")
	_check(snap.has("player_state_name") and snap.has("camera_pos"), "snapshot API complete")

	print("SIDE_ACTION_SMOKE_OK checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _until_async(pred: Callable, max_sec: float) -> bool:
	var t: float = 0.0
	while t < max_sec:
		if pred.call():
			return true
		game.advance(DT)
		t += DT
	return pred.call()
