class_name SideEnemy
extends Node2D

# 敌人 FSM：青岩傀（brute，近战）/ 灯符灵（wisp，远程）/ 玄岩傀（elite，精英带韧性）。
# 状态：idle / patrol / chase / windup / attack / recover / hitstun / air / stagger / dead。

var game: SideGame
var kind: String = "brute"
var cfg: Dictionary = {}
var hp: float = 100.0
var max_hp: float = 100.0
var state: String = "idle"
var state_t: float = 0.0
var facing: int = -1
var vx: float = 0.0
var vy: float = 0.0
var on_ground: bool = true
var home_x: float = 0.0
var patrol_dir: int = 1
var patrol_wait: float = 0.0
var attack_cooldown: float = 0.0
var attack_checked: bool = true
var attack_emitted: bool = false
var stun_left: float = 0.0
var poise_cur: float = 0.0
var flash_t: float = 0.0
var dead_t: float = 0.0
var base_y: float = SideData.GROUND_Y
var stagger_count: int = 0
var hit_count: int = 0
var removed: bool = false
var facing_lock_t: float = 0.0


func setup(g: SideGame, k: String, x: float, idx: int = 0) -> void:
	game = g
	kind = k
	cfg = SideData.enemy_cfg(k)
	max_hp = float(cfg["hp"])
	hp = max_hp
	home_x = x
	facing = -1
	patrol_dir = 1 if (idx % 2 == 0) else -1
	if kind == "wisp":
		base_y = SideData.GROUND_Y - float(cfg["hover"])
		position = Vector2(x, base_y)
		on_ground = false
	else:
		base_y = SideData.GROUND_Y
		position = Vector2(x, base_y)
		on_ground = true
	state = "idle"
	state_t = 0.0
	attack_cooldown = 0.25 + float(idx % 3) * 0.2


func center() -> Vector2:
	return Vector2(position.x, position.y - float(cfg["height"]) * 0.55)


func hurt_rect() -> Rect2:
	var hw: float = float(cfg["half_w"])
	var h: float = float(cfg["height"])
	return Rect2(position.x - hw, position.y - h, hw * 2.0, h)


func is_alive() -> bool:
	return state != "dead" and not removed


func _set_state(s: String) -> void:
	state = s
	state_t = 0.0


func _player_dx() -> float:
	return game.player.position.x - position.x


func advance(dt: float) -> void:
	state_t += dt
	flash_t = maxf(flash_t - dt, 0.0)
	attack_cooldown = maxf(attack_cooldown - dt, 0.0)
	facing_lock_t = maxf(facing_lock_t - dt, 0.0)
	if state == "dead":
		_dead_update(dt)
		queue_redraw()
		return

	if kind == "wisp":
		_wisp_update(dt)
	else:
		_brute_update(dt)
	queue_redraw()


func _face_player() -> void:
	var dx: float = _player_dx()
	if absf(dx) > 4.0:
		facing = 1 if dx > 0.0 else -1


# ---------------- 近战石傀 ----------------

func _brute_update(dt: float) -> void:
	var speed: float = float(cfg["speed"])
	var pdx: float = _player_dx()
	var adx: float = absf(pdx)
	var aggro: float = float(cfg["aggro"])
	var atk_range: float = float(cfg["attack_range"])
	var player_alive: bool = game.player.state != SidePlayer.State.DEAD

	match state:
		"idle":
			vx = move_toward(vx, 0.0, 900.0 * dt)
			if player_alive and adx < aggro:
				_set_state("chase")
			elif state_t > 1.4:
				_set_state("patrol")
		"patrol":
			if player_alive and adx < aggro:
				_set_state("chase")
				return
			var lo: float = home_x - float(cfg["patrol_half"])
			var hi: float = home_x + float(cfg["patrol_half"])
			vx = float(patrol_dir) * float(cfg["patrol_speed"])
			facing = patrol_dir
			if position.x <= lo:
				patrol_dir = 1
			elif position.x >= hi:
				patrol_dir = -1
			position.x += vx * dt
			position.x = clampf(position.x, lo, hi)
		"chase":
			if not player_alive:
				_set_state("idle")
				return
			_face_player()
			if adx <= atk_range and attack_cooldown <= 0.0:
				_set_state("windup")
				attack_checked = true
				vx = 0.0
				var tele_r: float = float(cfg.get("shock_radius", 86.0)) if kind == "elite" else 84.0
				game.fx.spawn_ring(Vector2(position.x + float(facing) * 40.0, position.y - 6.0), 12.0, tele_r,
					Color(1.0, 0.72, 0.4, 0.75), float(cfg["windup"]), 3.0)
				return
			if adx > atk_range * 0.82:
				vx = float(facing) * speed
			else:
				vx = 0.0
			position.x += vx * dt
			position.x = clampf(position.x, 24.0, SideData.STAGE_W - 24.0)
		"windup":
			vx = 0.0
			if state_t >= float(cfg["windup"]):
				_set_state("attack")
				attack_checked = false
				vx = float(facing) * 120.0
		"attack":
			vx = move_toward(vx, 0.0, 1600.0 * dt)
			position.x += vx * dt
			position.x = clampf(position.x, 24.0, SideData.STAGE_W - 24.0)
			if state_t >= float(cfg["active"]):
				_set_state("recover")
				attack_cooldown = float(cfg["cooldown"])
		"recover":
			vx = move_toward(vx, 0.0, 1200.0 * dt)
			if state_t >= float(cfg["recover"]):
				_set_state("chase" if player_alive and adx < aggro * 1.3 else "idle")
		"hitstun":
			stun_left = maxf(stun_left - dt, 0.0)
			vx = move_toward(vx, 0.0, 1500.0 * dt)
			position.x += vx * dt
			position.x = clampf(position.x, 24.0, SideData.STAGE_W - 24.0)
			if stun_left <= 0.0:
				_set_state("chase" if player_alive and adx < aggro * 1.5 else "idle")
		"stagger":
			vx = move_toward(vx, 0.0, 1400.0 * dt)
			position.x += vx * dt
			if state_t >= float(cfg["stagger"]):
				poise_cur = 0.0
				_set_state("chase" if player_alive and adx < aggro * 1.5 else "idle")
		"air":
			vx = move_toward(vx, 0.0, 240.0 * dt)
			vy = minf(vy + SideData.ENEMY_AIR_GRAVITY * dt, 1300.0)
			position.x += vx * dt
			position.y += vy * dt
			position.x = clampf(position.x, 24.0, SideData.STAGE_W - 24.0)
			stun_left = maxf(stun_left - dt, 0.0)
			if position.y >= SideData.GROUND_Y:
				position.y = SideData.GROUND_Y
				vy = 0.0
				on_ground = true
				game.fx.spawn_dust(Vector2(position.x, position.y), 7, Color(0.85, 0.8, 0.72))
				game.camera.add_trauma(0.10)
				_set_state("hitstun")
				stun_left = maxf(stun_left, 0.22)
		_:
			_set_state("idle")
	if state != "air":
		on_ground = true
		position.y = SideData.GROUND_Y


func _dead_update(dt: float) -> void:
	dead_t += dt
	if not on_ground:
		vy = minf(vy + SideData.ENEMY_AIR_GRAVITY * dt, 1300.0)
		position.x += vx * dt
		position.y += vy * dt
		position.x = clampf(position.x, 24.0, SideData.STAGE_W - 24.0)
		if position.y >= SideData.GROUND_Y:
			position.y = SideData.GROUND_Y
			vy = 0.0
			on_ground = true
	else:
		vx = move_toward(vx, 0.0, 1200.0 * dt)
		position.x += vx * dt
	var fade: float = clampf(1.0 - (dead_t - 0.35) / (SideData.ENEMY_DEATH_TIME - 0.35), 0.0, 1.0)
	modulate.a = fade
	if dead_t >= SideData.ENEMY_DEATH_TIME:
		removed = true


# ---------------- 灯符灵（远程） ----------------

func _wisp_update(dt: float) -> void:
	var speed: float = float(cfg["speed"])
	var pdx: float = _player_dx()
	var adx: float = absf(pdx)
	var aggro: float = float(cfg["aggro"])
	var player_alive: bool = game.player.state != SidePlayer.State.DEAD
	var keep: float = float(cfg["keep_dist"])
	position.y = base_y

	match state:
		"idle":
			vx = move_toward(vx, 0.0, 300.0 * dt)
			if player_alive and adx < aggro:
				_set_state("chase")
			elif state_t > 1.6:
				_set_state("patrol")
		"patrol":
			if player_alive and adx < aggro:
				_set_state("chase")
				return
			var lo: float = home_x - float(cfg["patrol_half"])
			var hi: float = home_x + float(cfg["patrol_half"])
			vx = float(patrol_dir) * float(cfg["patrol_speed"])
			position.x += vx * dt
			if position.x <= lo:
				patrol_dir = 1
			elif position.x >= hi:
				patrol_dir = -1
			position.x = clampf(position.x, lo, hi)
		"chase":
			if not player_alive:
				_set_state("idle")
				return
			_face_player()
			if adx <= float(cfg["attack_range"]) and attack_cooldown <= 0.0 and absf(pdx) > 30.0:
				_set_state("windup")
				vx = 0.0
				game.fx.spawn_ring(Vector2(position.x, position.y - 44.0), 18.0, 42.0,
					Color(1.0, 0.55, 0.3, 0.75), float(cfg["windup"]), 3.0)
				return
			if adx < keep - 50.0:
				vx = -signf(pdx) * speed * 1.3
			elif adx > keep + 80.0:
				vx = signf(pdx) * speed
			else:
				vx = move_toward(vx, 0.0, 400.0 * dt)
			position.x += vx * dt
			position.x = clampf(position.x, 24.0, SideData.STAGE_W - 24.0)
		"windup":
			vx = 0.0
			_face_player()
			if state_t >= float(cfg["windup"]):
				_set_state("attack")
				attack_emitted = false
		"attack":
			if not attack_emitted:
				attack_emitted = true
				game.spawn_enemy_projectile(self)
			if state_t >= float(cfg["active"]):
				_set_state("recover")
				attack_cooldown = float(cfg["cooldown"])
		"recover":
			vx = move_toward(vx, 0.0, 400.0 * dt)
			if state_t >= float(cfg["recover"]):
				_set_state("chase" if player_alive and adx < aggro * 1.3 else "idle")
		"hitstun":
			stun_left = maxf(stun_left - dt, 0.0)
			vx = move_toward(vx, 0.0, 700.0 * dt)
			position.x += vx * dt
			position.x = clampf(position.x, 24.0, SideData.STAGE_W - 24.0)
			if stun_left <= 0.0:
				_set_state("chase" if player_alive and adx < aggro * 1.5 else "idle")
		_:
			_set_state("idle")


# ---------------- 受击 ----------------

func take_hit(data: Dictionary, dir: int) -> Dictionary:
	if state == "dead":
		return {"damage": 0, "killed": false, "staggered": false}
	hit_count += 1
	var dmg: int = int(data.get("damage", 0))
	hp = maxf(hp - float(dmg), 0.0)
	flash_t = 0.12
	var kb: float = float(data.get("kb", 0.0)) * float(cfg["kb_scale"])
	var launch: float = float(data.get("launch", 0.0))
	var stun: float = float(data.get("hitstun", 0.25)) * float(cfg["hitstun_scale"])
	var staggered: bool = false
	var killed: bool = hp <= 0.0

	if killed:
		state = "dead"
		state_t = 0.0
		dead_t = 0.0
		vx = float(dir) * kb * 0.8
		vy = launch if launch < 0.0 else -180.0
		on_ground = false
		attack_checked = true
		modulate.a = 1.0
		return {"damage": dmg, "killed": true, "staggered": false}

	if kind == "elite":
		var poise_max: float = float(cfg["poise"])
		if state != "stagger":
			poise_cur += float(data.get("poise_dmg", 10.0))
		if poise_cur >= poise_max:
			poise_cur = 0.0
			stagger_count += 1
			staggered = true
			_set_state("stagger")
			vx = float(dir) * kb * 0.4
			attack_checked = true
			return {"damage": dmg, "killed": false, "staggered": true}
		# 未破韧：霸体，只吃少量击退
		vx = float(dir) * kb * 0.25
		if state == "hitstun":
			stun_left = maxf(stun_left, stun)
		return {"damage": dmg, "killed": false, "staggered": false}

	# 普通敌人：浮空或硬直
	vx = float(dir) * kb
	if launch < 0.0:
		vy = launch
		on_ground = false
		_set_state("air")
		stun_left = maxf(stun, 0.3)
	else:
		_set_state("hitstun")
		stun_left = stun
	attack_checked = true
	return {"damage": dmg, "killed": false, "staggered": false}


func get_active_attack() -> Dictionary:
	# 返回当前帧可结算的近战攻击信息；由 game 决定是否命中并调用 mark_attack_checked。
	if kind == "wisp":
		return {}
	if state != "attack" or attack_checked:
		return {}
	return {
		"damage": float(cfg["damage"]),
		"kb": float(cfg["kb"]),
		"reach": float(cfg["attack_reach"]),
		"height": float(cfg["attack_height"]),
		"shock_radius": float(cfg.get("shock_radius", 0.0)),
	}


func mark_attack_checked() -> void:
	attack_checked = true


# ---------------- 动画 / 绘制 ----------------

func anim_name() -> String:
	match state:
		"patrol", "chase":
			return "walk"
		"windup":
			return "windup"
		"attack", "recover":
			return "slam"
		"hitstun":
			return "hitstun"
		"air":
			return "air"
		"stagger":
			return "stagger"
		"dead":
			return "dead"
	return "idle"


func anim_time() -> float:
	match state:
		"windup":
			return clampf(state_t / maxf(float(cfg["windup"]), 0.01), 0.0, 1.0)
		"attack":
			return clampf(state_t / maxf(float(cfg["active"]) + 0.18, 0.01) * 0.35, 0.0, 1.0)
		"recover":
			return 0.35 + 0.65 * clampf(state_t / maxf(float(cfg["recover"]), 0.01), 0.0, 1.0)
		"hitstun":
			return minf(state_t, 0.5)
		"dead":
			return minf(dead_t, 0.85)
		"air":
			return state_t
		"stagger":
			return minf(state_t, 0.9)
	return state_t


func _draw() -> void:
	if game == null:
		return
	var b: SideBatch = SideBatch.new()
	if kind == "wisp":
		var tilt: float = 0.0
		var aim: float = 0.0
		if state == "windup":
			aim = clampf(state_t / maxf(float(cfg["windup"]), 0.01), 0.0, 1.0)
		if state == "hitstun" or state == "air":
			tilt = clampf(vx * 0.03, -20.0, 20.0)
		elif state == "chase" or state == "windup":
			tilt = float(facing) * 8.0
		var dead_p: float = clampf(dead_t / SideData.ENEMY_DEATH_TIME, 0.0, 1.0) if state == "dead" else 0.0
		SideArt.draw_wisp(b, game.game_time, tilt, clampf(flash_t / 0.12, 0.0, 1.0),
			hp / max_hp, aim, dead_p)
	else:
		var p: Dictionary = SidePose.sample_enemy(kind, anim_name(), anim_time())
		SideArt.draw_brute(b, kind, p, facing, clampf(flash_t / 0.12, 0.0, 1.0), hp / max_hp)
	b.flush(self)
