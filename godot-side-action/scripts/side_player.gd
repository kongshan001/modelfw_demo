class_name SidePlayer
extends Node2D

# 主角「绯影」：状态机 + 手感动力学（加减速 / turnaround / 土狼时间 / 跳跃缓冲 /
# 冲刺无敌帧 / 四段轻击连段 / 空中斩 / 重击 / 下劈 / 奥义 / 受击 / 死亡复活）。

enum State {
	IDLE, RUN, TURN, JUMP, FALL, LAND, DASH, ATTACK, AIR_ATTACK, HEAVY, PLUNGE, ULT, HURT, DEAD,
}

const SCARF_N := 9
const SCARF_SPACING := 9.5

var game: SideGame
var state: int = State.IDLE
var state_t: float = 0.0
var facing: int = 1
var vx: float = 0.0
var vy: float = 0.0
var on_floor: bool = true
var floor_y: float = SideData.GROUND_Y
var platform_idx: int = -1
var hp: float = SideData.P_MAX_HP
var hit_invuln: float = 0.0
var flash_t: float = 0.0
var input_axis: float = 0.0
var jump_held: bool = true
var jump_hold_t: float = 0.0
var coyote_t: float = 0.0
var jump_buffer: float = 0.0
var light_buffer: float = 0.0
var heavy_buffer: float = 0.0
var dash_buffer: float = 0.0
var ult_buffer: float = 0.0
var dash_cd: float = 0.0
var dash_dir: int = 1
var dash_ghost_t: float = 0.0
var dash_from_floor: bool = true
var attack_key: String = ""
var attack_idx: int = -1
var attack_id: int = 0
var attack_hit_spawned: bool = false
var air_hits_used: int = 0
var ult_ticks: int = 0
var ult_final_done: bool = false
var plunge_landed: bool = false
var run_t: float = 0.0
var idle_t: float = 0.0
var trail_time: float = 0.0
var trail_color: Color = SideData.C_CYAN
var scarf: PackedVector2Array = PackedVector2Array()
var scarf_prev: PackedVector2Array = PackedVector2Array()
var _pending_hits: Array[Dictionary] = []
var stats_ult: int = 0
var stats_dash: int = 0
var stats_jumps: int = 0


func setup(g: SideGame) -> void:
	game = g
	position = Vector2(SideData.PLAYER_SPAWN_X, SideData.GROUND_Y)
	_init_scarf()


func _init_scarf() -> void:
	scarf = PackedVector2Array()
	scarf_prev = PackedVector2Array()
	var origin := position + Vector2(-12.0 * float(facing), -126.0)
	for i in range(SCARF_N):
		var p := origin + Vector2(-float(facing) * float(i) * SCARF_SPACING, float(i) * 3.0)
		scarf.append(p)
		scarf_prev.append(p)


func set_input_axis(a: float) -> void:
	input_axis = clampf(a, -1.0, 1.0)


func press_jump() -> void:
	if state == State.DEAD:
		return
	jump_buffer = SideData.P_JUMP_BUFFER
	jump_held = true


func press_light() -> void:
	if state == State.DEAD:
		return
	light_buffer = SideData.P_BUFFER_TIME


func press_heavy() -> void:
	if state == State.DEAD:
		return
	heavy_buffer = SideData.P_BUFFER_TIME


func press_dash() -> void:
	if state == State.DEAD:
		return
	dash_buffer = SideData.P_BUFFER_TIME


func press_ult() -> void:
	if state == State.DEAD:
		return
	ult_buffer = SideData.P_BUFFER_TIME


func _clear_buffers() -> void:
	jump_buffer = 0.0
	light_buffer = 0.0
	heavy_buffer = 0.0
	dash_buffer = 0.0
	ult_buffer = 0.0


func _decay_timers(dt: float) -> void:
	jump_buffer = maxf(jump_buffer - dt, 0.0)
	light_buffer = maxf(light_buffer - dt, 0.0)
	heavy_buffer = maxf(heavy_buffer - dt, 0.0)
	dash_buffer = maxf(dash_buffer - dt, 0.0)
	ult_buffer = maxf(ult_buffer - dt, 0.0)
	dash_cd = maxf(dash_cd - dt, 0.0)
	hit_invuln = maxf(hit_invuln - dt, 0.0)
	flash_t = maxf(flash_t - dt, 0.0)
	if coyote_t > 0.0 and state != State.JUMP and state != State.FALL:
		coyote_t = maxf(coyote_t - dt, 0.0)


func _set_state(s: int) -> void:
	state = s
	state_t = 0.0


func is_invulnerable() -> bool:
	if state == State.DEAD:
		return true
	if state == State.DASH and state_t <= SideData.P_DASH_IFRAMES:
		return true
	if state == State.ULT and state_t <= SideData.ULT_IFRAMES:
		return true
	return hit_invuln > 0.0


func attack_state_done() -> bool:
	return state != State.ATTACK and state != State.AIR_ATTACK and state != State.HEAVY


func is_attacking() -> bool:
	return state == State.ATTACK or state == State.AIR_ATTACK or state == State.HEAVY \
		or state == State.PLUNGE or state == State.ULT


func take_hit_requests() -> Array[Dictionary]:
	var out: Array[Dictionary] = _pending_hits.duplicate()
	_pending_hits.clear()
	return out


func advance(dt: float) -> void:
	state_t += dt
	_decay_timers(dt)
	if state == State.RUN:
		run_t += dt * clampf(absf(vx) / SideData.P_RUN_SPEED, 0.35, 1.3)
	if state == State.IDLE:
		idle_t += dt

	match state:
		State.IDLE, State.RUN:
			_ground_move(dt)
			_try_ground_actions()
		State.TURN:
			vx = move_toward(vx, 0.0, SideData.P_TURN_DECEL * dt)
			position.x += vx * dt
			_clamp_x()
			if state_t >= SideData.P_TURN_TIME:
				_set_state(State.RUN if absf(input_axis) > 0.05 else State.IDLE)
			_try_ground_actions()
		State.LAND:
			vx = move_toward(vx, 0.0, SideData.P_DECEL * dt)
			position.x += vx * dt
			_clamp_x()
			_check_leave_floor()
			if state == State.LAND and state_t >= SideData.P_LAND_TIME:
				_set_state(State.IDLE)
			_try_ground_actions()
		State.JUMP, State.FALL:
			_air_move(dt)
			_try_air_actions()
		State.DASH:
			_dash_update(dt)
		State.ATTACK:
			_attack_update(dt)
		State.AIR_ATTACK:
			_air_attack_update(dt)
		State.HEAVY:
			_heavy_update(dt)
		State.PLUNGE:
			_plunge_update(dt)
		State.ULT:
			_ult_update(dt)
		State.HURT:
			_hurt_update(dt)
		State.DEAD:
			_dead_update(dt)

	_update_trail(dt)
	_update_scarf(dt)
	queue_redraw()


# ---------------- 地面 / 空中移动 ----------------

func _ground_move(dt: float) -> void:
	var want: float = input_axis
	if absf(want) > 0.05:
		var dir: int = 1 if want > 0.0 else -1
		if dir != facing and absf(vx) > 140.0 and signf(vx) != float(dir):
			facing = dir
			_set_state(State.TURN)
			vx = move_toward(vx, 0.0, SideData.P_TURN_DECEL * dt)
			return
		facing = dir
		vx = move_toward(vx, want * SideData.P_RUN_SPEED, SideData.P_ACCEL * dt)
		if state != State.RUN:
			_set_state(State.RUN)
	else:
		vx = move_toward(vx, 0.0, SideData.P_DECEL * dt)
		if absf(vx) < 6.0:
			vx = 0.0
		if state != State.IDLE:
			_set_state(State.IDLE)
	position.x += vx * dt
	_clamp_x()
	_check_leave_floor()


func _check_leave_floor() -> void:
	if not on_floor:
		return
	if platform_idx >= 0:
		var p: Dictionary = SideData.PLATFORMS[platform_idx]
		if absf(position.x - float(p["x"])) > float(p["w"]) * 0.5 + 8.0:
			# 走下平台边缘 → 下落（给土狼时间）
			platform_idx = -1
			floor_y = SideData.GROUND_Y
			on_floor = false
			coyote_t = SideData.P_COYOTE
			_set_state(State.FALL)
			return
	if position.y < floor_y - 1.0:
		floor_y = SideData.GROUND_Y
		position.y = floor_y


func _air_move(dt: float) -> void:
	if absf(input_axis) > 0.05:
		vx = move_toward(vx, input_axis * SideData.P_AIR_SPEED, SideData.P_AIR_ACCEL * dt)
		if absf(vx) > 30.0 and signf(input_axis) != float(facing):
			facing = 1 if input_axis > 0.0 else -1
	else:
		vx = move_toward(vx, 0.0, 500.0 * dt)
	var g: float = SideData.P_GRAVITY
	if state == State.JUMP:
		jump_hold_t += dt
	vy = minf(vy + g * dt, SideData.P_FALL_MAX)
	if state == State.JUMP and vy < SideData.P_JUMP_CUT_VEL and (not jump_held or jump_hold_t > 0.26):
		vy = SideData.P_JUMP_CUT_VEL
	if state == State.JUMP and vy >= 0.0:
		_set_state(State.FALL)
	_integrate_air(dt)


func _integrate_air(dt: float) -> void:
	var prev_y: float = position.y
	position.x += vx * dt
	position.y += vy * dt
	_clamp_x()
	if vy >= 0.0:
		# 地面
		if position.y >= SideData.GROUND_Y:
			_land_on(SideData.GROUND_Y, -1)
			return
		# 单向平台：上一帧在平台上方、这一帧越过平台顶
		for i in range(SideData.PLATFORMS.size()):
			var p: Dictionary = SideData.PLATFORMS[i]
			var py: float = float(p["y"])
			if absf(position.x - float(p["x"])) <= float(p["w"]) * 0.5 + 6.0 and prev_y <= py + 3.0 and position.y >= py:
				_land_on(py, i)
				return


func _land_on(top_y: float, pidx: int) -> void:
	position.y = top_y
	floor_y = top_y
	platform_idx = pidx
	vy = 0.0
	on_floor = true
	coyote_t = 0.0
	air_hits_used = 0
	if state == State.PLUNGE:
		return
	game.fx.spawn_dust(Vector2(position.x, top_y), 5, Color(0.85, 0.82, 0.75))
	game.camera.add_trauma(0.04)
	_set_state(State.LAND)


# ---------------- 地面 / 空中动作 ----------------

func _try_ground_actions() -> void:
	if ult_buffer > 0.0 and game.energy >= SideData.P_ENERGY_MAX:
		ult_buffer = 0.0
		_start_ult()
		return
	if heavy_buffer > 0.0:
		heavy_buffer = 0.0
		_start_heavy()
		return
	if light_buffer > 0.0:
		light_buffer = 0.0
		_start_light(0)
		return
	if dash_buffer > 0.0 and dash_cd <= 0.0:
		dash_buffer = 0.0
		_start_dash()
		return
	if jump_buffer > 0.0 and (on_floor or coyote_t > 0.0):
		jump_buffer = 0.0
		_do_jump()


func _try_air_actions() -> void:
	if ult_buffer > 0.0 and game.energy >= SideData.P_ENERGY_MAX:
		ult_buffer = 0.0
		_start_ult()
		return
	if jump_buffer > 0.0 and coyote_t > 0.0:
		jump_buffer = 0.0
		_do_jump()
		return
	if heavy_buffer > 0.0:
		heavy_buffer = 0.0
		_start_plunge()
		return
	if dash_buffer > 0.0 and dash_cd <= 0.0:
		dash_buffer = 0.0
		_start_dash()
		return
	if light_buffer > 0.0 and air_hits_used < 2:
		light_buffer = 0.0
		_start_air_attack()


func _do_jump() -> void:
	vy = SideData.P_JUMP_VEL
	on_floor = false
	platform_idx = -1
	floor_y = SideData.GROUND_Y
	coyote_t = 0.0
	jump_hold_t = 0.0
	air_hits_used = 0
	stats_jumps += 1
	game.fx.spawn_dust(position, 4, Color(0.85, 0.82, 0.75))
	_set_state(State.JUMP)


func _start_light(idx: int) -> void:
	if absf(input_axis) > 0.2:
		facing = 1 if input_axis > 0.0 else -1
	attack_idx = idx
	attack_key = str(SideData.COMBO_LIGHTS[idx])
	attack_hit_spawned = false
	attack_id += 1
	var data: Dictionary = SideData.ATTACKS[attack_key]
	vx = float(facing) * float(data.get("lunge", 0.0)) * 0.9
	_set_state(State.ATTACK)


func _start_air_attack() -> void:
	attack_key = "air_atk"
	attack_idx = -1
	attack_hit_spawned = false
	attack_id += 1
	air_hits_used += 1
	vy = clampf(vy * 0.35, -200.0, 90.0)
	vx += float(facing) * 40.0
	_set_state(State.AIR_ATTACK)


func _start_heavy() -> void:
	if absf(input_axis) > 0.2:
		facing = 1 if input_axis > 0.0 else -1
	attack_key = "heavy"
	attack_idx = -1
	attack_hit_spawned = false
	attack_id += 1
	vx = float(facing) * 150.0 * 0.7
	_set_state(State.HEAVY)


func _start_plunge() -> void:
	attack_key = "plunge"
	attack_idx = -1
	attack_hit_spawned = false
	attack_id += 1
	plunge_landed = false
	vy = 1080.0
	vx = 0.0
	_set_state(State.PLUNGE)


func _start_dash() -> void:
	var dir: int = facing
	if absf(input_axis) > 0.2:
		dir = 1 if input_axis > 0.0 else -1
	facing = dir
	dash_dir = dir
	dash_from_floor = on_floor
	dash_cd = SideData.P_DASH_CD
	dash_ghost_t = 0.0
	stats_dash += 1
	vx = float(dir) * SideData.P_DASH_SPEED
	vy = 0.0
	game.fx.spawn_dust(position, 5, Color(0.75, 0.92, 1.0))
	_set_state(State.DASH)


func _start_ult() -> void:
	game.energy = maxf(game.energy - SideData.P_ENERGY_MAX, 0.0)
	attack_key = "ult"
	attack_idx = -1
	attack_hit_spawned = true
	attack_id += 1
	ult_ticks = 0
	ult_final_done = false
	vx = 0.0
	vy = 0.0
	stats_ult += 1
	game.on_ult_started()
	_set_state(State.ULT)


# ---------------- 各状态 update ----------------

func _dash_update(dt: float) -> void:
	vx = float(dash_dir) * SideData.P_DASH_SPEED
	vy = 0.0
	position.x += vx * dt
	_clamp_x()
	dash_ghost_t -= dt
	if dash_ghost_t <= 0.0:
		dash_ghost_t = 0.035
		game.fx.spawn_afterimage(position, facing, current_pose(), _local_scarf(), Color(0.45, 0.88, 1.0, 0.5), 0.20)
	if state_t >= 0.12:
		if heavy_buffer > 0.0:
			heavy_buffer = 0.0
			_start_heavy()
			return
		if light_buffer > 0.0:
			light_buffer = 0.0
			_start_light(0)
			return
	if state_t >= SideData.P_DASH_TIME:
		if dash_from_floor and _has_floor_at(position.x, position.y):
			on_floor = true
			_set_state(State.IDLE)
		else:
			on_floor = false
			platform_idx = -1
			floor_y = SideData.GROUND_Y
			coyote_t = SideData.P_COYOTE
			_set_state(State.FALL)


func _has_floor_at(x: float, y: float) -> bool:
	if absf(y - SideData.GROUND_Y) < 1.5:
		return true
	for i in range(SideData.PLATFORMS.size()):
		var p: Dictionary = SideData.PLATFORMS[i]
		if absf(y - float(p["y"])) < 1.5 and absf(x - float(p["x"])) <= float(p["w"]) * 0.5 + 6.0:
			return true
	return false


func _attack_update(dt: float) -> void:
	var data: Dictionary = SideData.ATTACKS[attack_key]
	vx = move_toward(vx, 0.0, 2300.0 * dt)
	position.x += vx * dt
	_clamp_x()
	_check_leave_floor()
	if state != State.ATTACK:
		return
	if not attack_hit_spawned and state_t >= float(data["hit_start"]):
		attack_hit_spawned = true
		_emit_hit(attack_key, data, false)
	var cancel_t: float = float(data["cancel"])
	if state_t >= cancel_t:
		if dash_buffer > 0.0 and dash_cd <= 0.0:
			dash_buffer = 0.0
			_start_dash()
			return
		if heavy_buffer > 0.0:
			heavy_buffer = 0.0
			_start_heavy()
			return
		if jump_buffer > 0.0 and on_floor:
			jump_buffer = 0.0
			_do_jump()
			return
	if attack_idx >= 0 and attack_idx < 3 and state_t >= float(data["chain"]) and light_buffer > 0.0:
		light_buffer = 0.0
		_start_light(attack_idx + 1)
		return
	if state_t >= float(data["dur"]):
		_set_state(State.IDLE)


func _air_attack_update(dt: float) -> void:
	var data: Dictionary = SideData.ATTACKS["air_atk"]
	if not attack_hit_spawned and state_t >= float(data["hit_start"]):
		attack_hit_spawned = true
		_emit_hit("air_atk", data, false)
	if state_t >= float(data["cancel"]):
		if dash_buffer > 0.0 and dash_cd <= 0.0:
			dash_buffer = 0.0
			_start_dash()
			return
		if heavy_buffer > 0.0:
			heavy_buffer = 0.0
			_start_plunge()
			return
	if state_t >= float(data["chain"]) and light_buffer > 0.0 and air_hits_used < 2:
		light_buffer = 0.0
		_start_air_attack()
		return
	vx = move_toward(vx, 0.0, 700.0 * dt)
	vy = minf(vy + SideData.P_GRAVITY * 0.45 * dt, SideData.P_FALL_MAX)
	_integrate_air(dt)
	if state == State.AIR_ATTACK and state_t >= float(data["dur"]):
		_set_state(State.JUMP if vy < 0.0 else State.FALL)


func _heavy_update(dt: float) -> void:
	var data: Dictionary = SideData.ATTACKS["heavy"]
	vx = move_toward(vx, 0.0, 2500.0 * dt)
	position.x += vx * dt
	_clamp_x()
	_check_leave_floor()
	if state != State.HEAVY:
		return
	if not attack_hit_spawned and state_t >= float(data["hit_start"]):
		attack_hit_spawned = true
		_emit_hit("heavy", data, false)
	if state_t >= float(data["cancel"]):
		if dash_buffer > 0.0 and dash_cd <= 0.0:
			dash_buffer = 0.0
			_start_dash()
			return
		if light_buffer > 0.0:
			light_buffer = 0.0
			_start_light(0)
			return
		if jump_buffer > 0.0 and on_floor:
			jump_buffer = 0.0
			_do_jump()
			return
	if state_t >= float(data["dur"]):
		_set_state(State.IDLE)


func _plunge_update(dt: float) -> void:
	if not plunge_landed:
		vy = 1080.0
		vx = move_toward(vx, 0.0, 5000.0 * dt)
		var prev_y: float = position.y
		position.x += vx * dt
		position.y += vy * dt
		_clamp_x()
		# 落地检测（地面 / 平台）
		if position.y >= SideData.GROUND_Y:
			_plunge_land(SideData.GROUND_Y, -1)
			return
		for i in range(SideData.PLATFORMS.size()):
			var p: Dictionary = SideData.PLATFORMS[i]
			var py: float = float(p["y"])
			if absf(position.x - float(p["x"])) <= float(p["w"]) * 0.5 + 6.0 and prev_y <= py + 3.0 and position.y >= py:
				_plunge_land(py, i)
				return
		if state_t > 0.6:
			_plunge_land(SideData.GROUND_Y, -1)
		return
	# 落地后收招
	if state_t >= 0.10:
		if dash_buffer > 0.0 and dash_cd <= 0.0:
			dash_buffer = 0.0
			_start_dash()
			return
		if light_buffer > 0.0:
			light_buffer = 0.0
			_start_light(0)
			return
	if state_t >= float(SideData.ATTACKS["plunge"]["dur"]):
		_set_state(State.IDLE)


func _plunge_land(top_y: float, pidx: int) -> void:
	position.y = top_y
	floor_y = top_y
	platform_idx = pidx
	on_floor = true
	vy = 0.0
	plunge_landed = true
	state_t = 0.0
	air_hits_used = 0
	var data: Dictionary = SideData.ATTACKS["plunge"]
	attack_hit_spawned = true
	_emit_hit("plunge", data, true)
	game.fx.spawn_ring(Vector2(position.x, position.y - 8.0), 24.0, 150.0, SideData.C_EMBER, 0.28, 7.0)
	game.fx.spawn_impact(Vector2(position.x, position.y - 10.0))
	game.fx.spawn_dust(Vector2(position.x, position.y), 10, Color(0.92, 0.82, 0.68))
	game.request_hitstop(0.05)
	game.camera.add_trauma(0.35)
	game.camera.punch_zoom(0.03)
	game.hud.flash = maxf(game.hud.flash, 0.22)


func _ult_update(dt: float) -> void:
	vx = 0.0
	vy = 0.0
	# 多段斩击
	if ult_ticks < SideData.ULT_TICK_TIMES.size() and state_t >= float(SideData.ULT_TICK_TIMES[ult_ticks]):
		ult_ticks += 1
		var data: Dictionary = SideData.ATTACKS["ult_tick"]
		var key := "ult_tick"
		attack_id += 1
		_pending_hits.append({
			"id": attack_id, "key": key, "data": data, "anchor": position,
			"facing": facing, "radial": true, "radius": SideData.ULT_RADIUS,
		})
		# 随机角度的月牙弧 + 残影
		var ang: float = -150.0 + float(ult_ticks) * 61.0
		var d2: Dictionary = data.duplicate()
		d2["arc_start"] = ang
		d2["arc_sweep"] = 130.0
		game.fx.spawn_slash(position + Vector2(0.0, -86.0), facing, d2)
		game.fx.spawn_afterimage(position, facing, current_pose(), _local_scarf(), Color(1.0, 0.55, 0.72, 0.5), 0.24)
		game.camera.add_trauma(0.12)
		trail_time = 0.18
		trail_color = SideData.C_MAGENTA
	if not ult_final_done and state_t >= SideData.ULT_FINAL_TIME:
		ult_final_done = true
		var data2: Dictionary = SideData.ATTACKS["ult_final"]
		attack_id += 1
		_pending_hits.append({
			"id": attack_id, "key": "ult_final", "data": data2, "anchor": position,
			"facing": facing, "radial": true, "radius": 380.0,
		})
		game.fx.spawn_slash(position + Vector2(0.0, -86.0), facing, data2)
		game.fx.spawn_ring(position + Vector2(0.0, -70.0), 30.0, 320.0, SideData.C_CRIMSON, 0.36, 10.0)
		game.fx.spawn_ring(position + Vector2(0.0, -70.0), 16.0, 200.0, SideData.C_CYAN, 0.28, 6.0)
		game.fx.spawn_impact(position + Vector2(0.0, -80.0))
		game.camera.add_trauma(0.6)
		game.camera.punch_zoom(0.07)
		game.hud.flash = maxf(game.hud.flash, 0.30)
		game.on_ult_finish()
	if state_t >= SideData.ULT_DUR:
		if on_floor or _has_floor_at(position.x, position.y):
			on_floor = true
			_set_state(State.IDLE)
		else:
			on_floor = false
			_set_state(State.FALL)


func _hurt_update(dt: float) -> void:
	vx = move_toward(vx, 0.0, 900.0 * dt)
	if not on_floor:
		vy = minf(vy + SideData.P_GRAVITY * dt, SideData.P_FALL_MAX)
		var prev_y: float = position.y
		position.x += vx * dt
		position.y += vy * dt
		_clamp_x()
		if vy >= 0.0 and position.y >= SideData.GROUND_Y:
			position.y = SideData.GROUND_Y
			floor_y = SideData.GROUND_Y
			platform_idx = -1
			on_floor = true
			vy = 0.0
		elif vy >= 0.0:
			for i in range(SideData.PLATFORMS.size()):
				var p: Dictionary = SideData.PLATFORMS[i]
				var py: float = float(p["y"])
				if absf(position.x - float(p["x"])) <= float(p["w"]) * 0.5 + 6.0 and prev_y <= py + 3.0 and position.y >= py:
					position.y = py
					floor_y = py
					platform_idx = i
					on_floor = true
					vy = 0.0
					break
	else:
		position.x += vx * dt
		_clamp_x()
		_check_leave_floor()
	if state == State.HURT and state_t >= SideData.P_HURT_TIME:
		_set_state(State.IDLE if on_floor else State.FALL)


func _dead_update(dt: float) -> void:
	vx = move_toward(vx, 0.0, 1500.0 * dt)
	if not on_floor:
		vy = minf(vy + SideData.P_GRAVITY * dt, SideData.P_FALL_MAX)
		position.x += vx * dt
		position.y += vy * dt
		_clamp_x()
		if position.y >= SideData.GROUND_Y:
			position.y = SideData.GROUND_Y
			on_floor = true
			vy = 0.0
	else:
		position.x += vx * dt
		_clamp_x()
	if state_t >= SideData.P_RESPAWN_TIME:
		game.respawn_player()


# ---------------- 受击 / 复活 ----------------

func take_hit(dmg: float, dir: int, kb: float) -> bool:
	if is_invulnerable():
		return false
	hp = maxf(hp - dmg, 0.0)
	flash_t = 0.12
	vx = float(dir) * kb
	if on_floor:
		vy = 0.0
	else:
		vy = -140.0
	hit_invuln = SideData.P_HURT_IFRAMES
	_clear_buffers()
	attack_hit_spawned = true
	_set_state(State.HURT)
	if hp <= 0.0:
		_set_state(State.DEAD)
		on_floor = on_floor
	return true


func revive(x: float) -> void:
	position = Vector2(x, SideData.GROUND_Y)
	hp = SideData.P_MAX_HP
	vx = 0.0
	vy = 0.0
	on_floor = true
	floor_y = SideData.GROUND_Y
	platform_idx = -1
	hit_invuln = 1.0
	flash_t = 0.0
	coyote_t = 0.0
	air_hits_used = 0
	_clear_buffers()
	_init_scarf()
	_set_state(State.IDLE)


# ---------------- 判定请求 / 特效 ----------------

func _emit_hit(key: String, data: Dictionary, radial: bool) -> void:
	_pending_hits.append({
		"id": attack_id, "key": key, "data": data, "anchor": position,
		"facing": facing, "radial": radial, "radius": float(data.get("range", 100.0)),
	})
	game.fx.spawn_slash(position + Vector2(0.0, -84.0), facing, data)
	trail_time = float(data.get("arc_life", 0.2))
	trail_color = data.get("arc_color", SideData.C_CYAN)


func _update_trail(dt: float) -> void:
	if trail_time > 0.0:
		trail_time = maxf(trail_time - dt, 0.0)
		var tip: Vector2 = position + SideArt.hero_blade_tip_local(current_pose(), facing)
		game.fx.push_trail(tip, trail_color)


func _clamp_x() -> void:
	position.x = clampf(position.x, 48.0, SideData.STAGE_W - 48.0)


# ---------------- 动画 / 外观 ----------------

func anim_name() -> String:
	match state:
		State.IDLE:
			return "idle"
		State.RUN:
			return "run"
		State.TURN:
			return "turn"
		State.JUMP:
			return "jump"
		State.FALL:
			return "fall"
		State.LAND:
			return "land"
		State.DASH:
			return "dash"
		State.ATTACK:
			return attack_key
		State.AIR_ATTACK:
			return "air_atk"
		State.HEAVY:
			return "heavy"
		State.PLUNGE:
			return "plunge"
		State.ULT:
			return "ult"
		State.HURT:
			return "hurt"
		State.DEAD:
			return "dead"
	return "idle"


func anim_time() -> float:
	if state == State.RUN:
		return fposmod(run_t, 0.46)
	if state == State.IDLE:
		return fposmod(idle_t, 2.4)
	return state_t


func current_pose() -> Dictionary:
	return SidePose.sample_hero(anim_name(), anim_time())


func _local_scarf() -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in scarf:
		out.append(p - position)
	return out


func _update_scarf(dt: float) -> void:
	if scarf.size() != SCARF_N:
		_init_scarf()
	var r: Dictionary = SidePose.fk(current_pose(), SidePose.HERO_RIG)
	var head: Vector2 = r["head"]
	var anchor: Vector2 = position + Vector2(head.x * float(facing) - 8.0 * float(facing), head.y + 12.0)
	# 蓄力/减速时风更小
	var wind: Vector2 = Vector2(-float(facing) * 70.0, 0.0)
	for i in range(1, SCARF_N):
		var cur: Vector2 = scarf[i]
		var vel: Vector2 = (cur - scarf_prev[i]) * 0.86
		var nxt: Vector2 = cur + vel + Vector2(0.0, 520.0 * dt * dt) + wind * dt * dt
		scarf_prev[i] = cur
		scarf[i] = nxt
	scarf[0] = anchor
	scarf_prev[0] = anchor
	for _iter in range(2):
		for i in range(1, SCARF_N):
			var d: Vector2 = scarf[i] - scarf[i - 1]
			var l: float = d.length()
			if l > 0.001:
				scarf[i] = scarf[i - 1] + d * (SCARF_SPACING / l)


func _draw() -> void:
	var pose: Dictionary = current_pose()
	var flash: float = clampf(flash_t / 0.12, 0.0, 1.0)
	var glow := Color(0.0, 0.0, 0.0, 0.0)
	if state == State.ATTACK or state == State.AIR_ATTACK or state == State.HEAVY or state == State.ULT:
		var col: Color = SideData.C_CYAN
		if attack_key != "" and SideData.ATTACKS.has(attack_key):
			col = SideData.ATTACKS[attack_key].get("arc_color", SideData.C_CYAN)
		glow = Color(col.r, col.g, col.b, 0.55)
	var sway: float = clampf(float(facing) * vx * 0.055, -36.0, 36.0)
	if game != null:
		sway += sin(game.game_time * 2.6) * 5.0
	# 地面/平台投影
	var shadow_y: float = SideData.GROUND_Y - position.y
	if platform_idx >= 0:
		shadow_y = floor_y - position.y
	var sh_alpha: float = 0.28 if on_floor else clampf(0.28 - (-shadow_y) * 0.0006, 0.06, 0.28)
	var b: SideBatch = SideBatch.new()
	b.draw_set_transform(Vector2(0.0, shadow_y), 0.0, Vector2(1.0, 1.0))
	SideArt.shadow(b, 32.0, 7.0, sh_alpha)
	b.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 受击无敌闪烁
	var opts: Dictionary = {"flash": flash, "glow": glow, "sway": sway}
	SideArt.draw_hero(b, pose, facing, _local_scarf(), opts)
	b.flush(self)
