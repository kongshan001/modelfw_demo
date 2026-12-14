extends CharacterBody2D
## 三种中继站守卫：拾音猎犬（近战）/ 调频哨兵（远程）/ 主控守夜人（精英）。
## FSM：PATROL → ALERT → CHASE → ATTACK → STAGGER → DEAD；视野受墙体 raycast 遮挡。

signal shoot_requested(from: Vector2, dir: Vector2, damage: float, speed: float)
signal killed(pos: Vector2, archetype: String)
signal alerted(pos: Vector2)

const UI = preload("res://scripts/ui_theme.gd")
const MapScript = preload("res://scripts/station_map.gd")
const SdfFieldScript = preload("res://scripts/sdf_field.gd")
const DUSK_FACTOR := 0.86
const ALERT_TIME := 0.38
const LOSE_TIME := 3.2

const DEFS := {
	"hound": {
		"name": "拾音猎犬", "hp": 58.0, "speed": 126.0, "detect": 255.0,
		"kind": "melee", "attack_range": 50.0, "damage": 14.0, "windup": 0.45, "cooldown": 1.0,
		"radius": 11.0, "stagger": 0.17,
		"color": Color("ff6b5e"), "light": Color("ffb3a8"), "dark": Color("1c1424"),
	},
	"gunner": {
		"name": "调频哨兵", "hp": 72.0, "speed": 94.0, "detect": 350.0, "kind": "ranged",
		"attack_range": 400.0, "keep_range": 245.0, "damage": 9.0, "windup": 0.58, "cooldown": 1.55,
		"bolt_speed": 610.0, "radius": 11.0, "stagger": 0.17,
		"color": Color("ff9a4d"), "light": Color("ffd2a6"), "dark": Color("1c1424"),
	},
	"warden": {
		"name": "主控守夜人", "hp": 185.0, "speed": 102.0, "detect": 430.0, "kind": "ranged",
		"attack_range": 390.0, "keep_range": 230.0, "damage": 8.0, "burst": 3, "burst_gap": 0.12,
		"windup": 0.50, "cooldown": 2.0, "bolt_speed": 670.0,
		"melee_range": 56.0, "melee_damage": 18.0, "radius": 15.0, "stagger": 0.10, "elite": true,
		"color": Color("c678ff"), "light": Color("e9ccff"), "dark": Color("1c1424"),
	},
}

var archetype := "hound"
var def: Dictionary = {}
var max_hp := 58.0
var hp := 58.0
var state := "PATROL"
var state_t := 0.0
var facing := Vector2.RIGHT
var patrol_points: Array = []
var patrol_idx := 0
var wait_t := 0.0
var target_visible := false
var lose_t := 0.0
var last_known := Vector2.ZERO
var attack_kind := "melee"
var attack_cd := 0.0
var burst_left := 0
var burst_t := 0.0
var hit_flash := 0.0
var alert_flash := 0.0
var show_hp_t := 0.0
var knock_vel := Vector2.ZERO
var dead_t := 0.0
var player: CharacterBody2D = null
var radius := 11.0
var sdf_field = null
var _strafe_sign := 1.0
var _strafe_t := 0.0
var _avoid_t := 0.0
var _avoid_dir := 0.0
var _killed_emitted := false


func configure(p_arch: String, p_pos: Vector2, p_patrol: Array, p_player) -> void:
	archetype = p_arch
	def = DEFS[archetype]
	max_hp = float(def["hp"])
	hp = max_hp
	global_position = p_pos
	patrol_points = p_patrol.duplicate()
	patrol_idx = 0
	player = p_player
	radius = float(def["radius"])
	last_known = p_pos


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	z_index = 2
	var shape := CircleShape2D.new()
	shape.radius = radius
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)


func is_alive() -> bool:
	return state != "DEAD"


func effective_detect_range() -> float:
	var mul := 1.0
	if player != null and is_instance_valid(player):
		var fl = player.get("flashlight_on")
		if fl != null and not bool(fl):
			mul = SdfFieldScript.FLASH_OFF_DETECT_MUL
	return float(def["detect"]) * DUSK_FACTOR * mul


## 软阴影遮挡：在物理 LOS 之外，用与 shader 同构的 SDF 安全圆步进计算可见度；
## 落在墙角半影深处（< HIDE_THRESHOLD）时即使射线擦边也不算看见。
func has_clear_sight() -> bool:
	if player == null or not is_instance_valid(player) or player.dead:
		return false
	if sdf_field != null:
		var vis: float = sdf_field.visibility(player.global_position, global_position, SdfFieldScript.DEFAULT_K, SdfFieldScript.DEFAULT_STEPS)
		if vis < SdfFieldScript.HIDE_THRESHOLD:
			return false
	return true


func _can_see_player() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if player.dead:
		return false
	var to_p: Vector2 = player.global_position - global_position
	var dist := to_p.length()
	if dist > effective_detect_range():
		return false
	var space := get_world_2d().direct_space_state
	if space == null:
		return false
	if not MapScript.has_los(space, global_position, player.global_position):
		return false
	return has_clear_sight()


func _face(dir: Vector2) -> void:
	if dir.length_squared() > 0.0001:
		var target := dir.normalized()
		facing = facing.lerp(target, 0.3)
		if facing.length_squared() > 0.0001:
			facing = facing.normalized()


func _enter_alert() -> void:
	state = "ALERT"
	state_t = ALERT_TIME
	alert_flash = 0.65
	velocity = Vector2.ZERO
	if player != null and is_instance_valid(player):
		var d: Vector2 = player.global_position - global_position
		if d.length_squared() > 0.01:
			facing = d.normalized()
	alerted.emit(global_position)


func _enter_attack(kind: String) -> void:
	state = "ATTACK"
	attack_kind = kind
	state_t = 0.0
	burst_left = 0
	burst_t = 0.0
	velocity = Vector2.ZERO
	if player != null and is_instance_valid(player):
		var d: Vector2 = player.global_position - global_position
		if d.length_squared() > 0.01:
			facing = d.normalized()


func _fire_bolt() -> void:
	var speed := float(def.get("bolt_speed", 0.0))
	if speed <= 0.0:
		return
	var muzzle := global_position + facing * (radius + 8.0)
	shoot_requested.emit(muzzle, facing, float(def["damage"]), speed)


func _apply_knock(delta: float) -> void:
	if knock_vel.length_squared() > 4.0:
		velocity = knock_vel
		move_and_slide()
		knock_vel *= maxf(0.0, 1.0 - 10.0 * delta)
	else:
		velocity = Vector2.ZERO


func _physics_process(delta: float) -> void:
	if state == "DEAD":
		dead_t += delta
		queue_redraw()
		if dead_t > 0.55:
			queue_free()
		return
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
	if alert_flash > 0.0:
		alert_flash = maxf(0.0, alert_flash - delta)
	if attack_cd > 0.0:
		attack_cd = maxf(0.0, attack_cd - delta)
	if show_hp_t > 0.0:
		show_hp_t = maxf(0.0, show_hp_t - delta)
	target_visible = _can_see_player()
	if target_visible and player != null:
		last_known = player.global_position
	if state == "STAGGER":
		state_t -= delta
		_apply_knock(delta)
		queue_redraw()
		if state_t <= 0.0:
			state = "CHASE" if target_visible else "PATROL"
			lose_t = 0.0
		return
	match state:
		"PATROL":
			_state_patrol(delta)
		"ALERT":
			_state_alert(delta)
		"CHASE":
			_state_chase(delta)
		"ATTACK":
			_state_attack(delta)
	queue_redraw()


func _state_patrol(delta: float) -> void:
	if target_visible:
		_enter_alert()
		return
	if patrol_points.is_empty():
		velocity = Vector2.ZERO
		return
	var target: Vector2 = patrol_points[patrol_idx]
	var to_target := target - global_position
	if to_target.length() < 10.0:
		velocity = Vector2.ZERO
		wait_t += delta
		if wait_t >= 1.15:
			wait_t = 0.0
			patrol_idx = (patrol_idx + 1) % patrol_points.size()
		return
	wait_t = 0.0
	var dir := to_target.normalized()
	_face(dir)
	velocity = dir * float(def["speed"]) * 0.55
	move_and_slide()


func _state_alert(delta: float) -> void:
	velocity = Vector2.ZERO
	state_t -= delta
	if player != null and is_instance_valid(player):
		_face(player.global_position - global_position)
	if state_t <= 0.0:
		state = "CHASE"
		lose_t = 0.0


func _state_chase(delta: float) -> void:
	if player == null or not is_instance_valid(player) or player.dead:
		state = "PATROL"
		velocity = Vector2.ZERO
		return
	var to_p: Vector2 = player.global_position - global_position
	var dist := to_p.length()
	var dir := to_p.normalized()
	if not target_visible:
		lose_t += delta
		if lose_t > LOSE_TIME:
			lose_t = 0.0
			state = "PATROL"
			velocity = Vector2.ZERO
			return
		var to_last := last_known - global_position
		if to_last.length() > 12.0:
			_face(to_last)
			velocity = to_last.normalized() * float(def["speed"]) * 0.8
		else:
			velocity = Vector2.ZERO
		move_and_slide()
		return
	lose_t = 0.0
	_face(dir)
	if attack_cd <= 0.0:
		if archetype == "hound" and dist <= float(def["attack_range"]):
			_enter_attack("melee")
			return
		if archetype == "warden":
			if dist <= float(def["melee_range"]):
				_enter_attack("melee")
				return
			if dist <= float(def["attack_range"]):
				_enter_attack("ranged")
				return
		if archetype == "gunner" and dist <= float(def["attack_range"]):
			_enter_attack("ranged")
			return
	var move_dir := Vector2.ZERO
	if archetype == "hound":
		move_dir = dir
	else:
		var keep := float(def["keep_range"])
		if dist > keep + 30.0:
			move_dir = dir
		elif dist < keep - 40.0:
			move_dir = -dir
		else:
			_strafe_t -= delta
			if _strafe_t <= 0.0:
				_strafe_t = 1.6
				_strafe_sign = -_strafe_sign
			move_dir = Vector2(-dir.y, dir.x) * _strafe_sign
	if _avoid_t > 0.0:
		_avoid_t -= delta
		move_dir = move_dir.rotated(_avoid_dir)
	var speed_mul := 1.0 if archetype == "hound" else 0.82
	velocity = move_dir * float(def["speed"]) * speed_mul
	move_and_slide()
	if get_slide_collision_count() > 0 and _avoid_t <= 0.0:
		_avoid_t = 0.45
		_avoid_dir = 0.85 if _strafe_sign > 0.0 else -0.85


func _state_attack(delta: float) -> void:
	velocity = Vector2.ZERO
	if attack_kind == "melee":
		state_t += delta
		if state_t >= float(def["windup"]):
			if player != null and is_instance_valid(player) and not player.dead:
				var to_p: Vector2 = player.global_position - global_position
				var reach := float(def.get("melee_range", def["attack_range"])) + 14.0
				if to_p.length() <= reach:
					var space := get_world_2d().direct_space_state
					if MapScript.has_los(space, global_position, player.global_position):
						player.take_damage(float(def.get("melee_damage", def["damage"])), to_p.normalized(), global_position)
			attack_cd = float(def["cooldown"])
			state = "CHASE"
			burst_left = 0
		return
	if state_t < float(def["windup"]):
		state_t += delta
		if player != null and is_instance_valid(player) and not player.dead:
			var d: Vector2 = player.global_position - global_position
			if d.length_squared() > 0.01:
				facing = facing.lerp(d.normalized(), 0.12)
				if facing.length_squared() > 0.0001:
					facing = facing.normalized()
		if state_t >= float(def["windup"]):
			_fire_bolt()
			var burst := int(def.get("burst", 1))
			burst_left = burst - 1
			burst_t = float(def.get("burst_gap", 0.0))
			if burst_left <= 0:
				attack_cd = float(def["cooldown"])
				state = "CHASE"
		return
	burst_t -= delta
	if burst_t <= 0.0:
		_fire_bolt()
		burst_left -= 1
		burst_t = float(def.get("burst_gap", 0.12))
		if burst_left <= 0:
			attack_cd = float(def["cooldown"])
			state = "CHASE"


func take_damage(amount: float, dir: Vector2, from_pos: Vector2) -> void:
	if state == "DEAD":
		return
	hp = maxf(0.0, hp - amount)
	hit_flash = 0.14
	show_hp_t = 2.5
	alert_flash = maxf(alert_flash, 0.45)
	if dir.length_squared() > 0.001:
		knock_vel = dir.normalized() * (60.0 if archetype == "warden" else 130.0)
	if hp <= 0.0:
		_die()
		return
	if not target_visible:
		last_known = from_pos
		if state == "PATROL" or state == "ALERT":
			alert_flash = 0.55
	state = "STAGGER"
	state_t = float(def.get("stagger", 0.17))
	burst_left = 0


func _die() -> void:
	state = "DEAD"
	dead_t = 0.0
	hp = 0.0
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	if not _killed_emitted:
		_killed_emitted = true
		killed.emit(global_position, archetype)


func alert_from_ally(pos: Vector2) -> void:
	if state == "PATROL":
		last_known = pos
		state = "ALERT"
		state_t = ALERT_TIME * 1.4
		alert_flash = 0.5
		velocity = Vector2.ZERO
		if player != null and is_instance_valid(player):
			var d: Vector2 = player.global_position - global_position
			if d.length_squared() > 0.01:
				facing = d.normalized()


func demo_alert() -> void:
	if state == "DEAD":
		return
	state = "CHASE"
	lose_t = 0.0
	target_visible = true
	alert_flash = 0.6
	attack_cd = 0.0
	if player != null and is_instance_valid(player):
		last_known = player.global_position
		var d: Vector2 = player.global_position - global_position
		if d.length_squared() > 0.01:
			facing = d.normalized()


func demo_show_telegraph(kind: String) -> void:
	if state == "DEAD":
		return
	attack_kind = kind
	state = "ATTACK"
	state_t = 0.0
	burst_left = 0
	velocity = Vector2.ZERO
	target_visible = true
	if player != null and is_instance_valid(player):
		var d: Vector2 = player.global_position - global_position
		if d.length_squared() > 0.01:
			facing = d.normalized()


func _poly(pts: PackedVector2Array, fill: Color, outline: Color, width := 2.0) -> void:
	draw_colored_polygon(pts, fill)
	if width > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, outline, width, true)


func _draw() -> void:
	var col: Color = def.get("color", Color("ff6b5e"))
	var light: Color = def.get("light", Color("ffb3a8"))
	var dark: Color = Color("1c1424")
	# 影子
	draw_set_transform(Vector2(4, 7), 0.0, Vector2(1.0, 0.72))
	draw_circle(Vector2.ZERO, radius + 2.0, Color(0, 0, 0, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if state == "DEAD":
		var fade := clampf(1.0 - dead_t / 0.55, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius + dead_t * 26.0, 0, TAU, 24, Color(col.r, col.g, col.b, 0.6 * fade), 3.0, true)
		draw_circle(Vector2.ZERO, radius * (0.7 + 0.3 * fade), Color(col.r, col.g, col.b, 0.75 * fade))
		return
	if archetype == "warden":
		draw_arc(Vector2.ZERO, radius + 10.0, 0, TAU, 28, Color(col.r, col.g, col.b, 0.32), 2.5, true)
	draw_set_transform(Vector2.ZERO, facing.angle(), Vector2.ONE)
	var body_pts := PackedVector2Array()
	match archetype:
		"hound":
			body_pts = PackedVector2Array([
				Vector2(18, 0), Vector2(3, -10), Vector2(-12, -8), Vector2(-17, 0),
				Vector2(-12, 8), Vector2(3, 10),
			])
			_poly(body_pts, col, dark, 2.0)
			_poly(PackedVector2Array([
				Vector2(8, 0), Vector2(0, -6), Vector2(-8, -5), Vector2(-8, 5), Vector2(0, 6),
			]), light, dark, 1.0)
			draw_line(Vector2(7, -7), Vector2(19, -11), col, 3.0, true)
			draw_line(Vector2(7, 7), Vector2(19, 11), col, 3.0, true)
			draw_circle(Vector2(9, -3), 2.2, Color("fff4e0"))
			draw_circle(Vector2(9, 3), 2.2, Color("fff4e0"))
		"gunner":
			draw_circle(Vector2.ZERO, 11.5, col)
			draw_arc(Vector2.ZERO, 11.5, 0, TAU, 24, dark, 2.2, true)
			draw_arc(Vector2(-7, 0), 8.0, 2.2, 4.1, 12, light, 2.5, true)
			draw_line(Vector2(-4, -9), Vector2(-11, -15), dark, 2.0, true)
			draw_circle(Vector2(-11, -15), 2.2, light)
			_poly(PackedVector2Array([
				Vector2(8, -3.0), Vector2(24, -2.5), Vector2(24, 2.5), Vector2(8, 3.0),
			]), Color("2c2d47"), dark, 1.5)
			draw_rect(Rect2(20, -1.5, 4, 3), light, true)
			draw_circle(Vector2(5, 0), 4.2, Color("fff4e0"))
			draw_circle(Vector2(6, 0), 2.1, dark)
		"warden":
			for i in range(6):
				var ang := float(i) * TAU / 6.0
				body_pts.append(Vector2(cos(ang), sin(ang)) * 16.5 + Vector2(2, 0))
			_poly(body_pts, col, dark, 2.5)
			_poly(PackedVector2Array([
				Vector2(2, -17), Vector2(16, -19), Vector2(18, -14), Vector2(6, -12),
			]), dark, dark, 1.0)
			_poly(PackedVector2Array([
				Vector2(2, 17), Vector2(16, 19), Vector2(18, 14), Vector2(6, 12),
			]), dark, dark, 1.0)
			draw_rect(Rect2(12, -17.5, 10, 3.5), Color("2c2d47"), true)
			draw_rect(Rect2(12, 14.0, 10, 3.5), Color("2c2d47"), true)
			draw_circle(Vector2(6, 0), 5.5, Color("fff4e0"))
			draw_circle(Vector2(7, 0), 2.8, dark)
	# 命中闪白
	if hit_flash > 0.0 and body_pts.size() >= 3:
		var wa := clampf(hit_flash / 0.14, 0.0, 1.0) * 0.85
		draw_colored_polygon(body_pts, Color(1, 1, 1, wa))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 攻击前摇提示
	if state == "ATTACK":
		var w := float(def["windup"])
		var ratio := clampf(state_t / maxf(w, 0.01), 0.0, 1.0)
		if attack_kind == "ranged":
			var start := global_position + facing * (radius + 8.0)
			var end := start + facing * float(def["attack_range"])
			draw_line(global_position, end, Color(1.0, 0.42, 0.36, 0.16 + 0.25 * ratio), 2.0, true)
			draw_line(start, end, Color(1.0, 0.42, 0.36, 0.55), 1.5, true)
			draw_circle(start - global_position, 3.0 + 5.0 * ratio, Color(1.0, 0.75, 0.62, 0.9))
		else:
			var melee_r := float(def.get("melee_range", def["attack_range"]))
			draw_arc(Vector2.ZERO, melee_r, facing.angle() - 0.7, facing.angle() + 0.7, 14,
				Color(1.0, 0.42, 0.36, 0.35 + 0.45 * ratio), 4.0, true)
	# 警戒 !
	if alert_flash > 0.0:
		var aa := clampf(alert_flash / 0.65, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius + 16.0 + (0.65 - alert_flash) * 38.0, 0, TAU, 24, Color(1.0, 0.79, 0.47, 0.55 * aa), 2.5, true)
		UI.draw_text_center(self, Rect2(-40, -74, 80, 30), "!", 26, Color(1.0, 0.79, 0.47, aa), true, true)
	# 血条
	if show_hp_t > 0.0 or (state != "PATROL" and state != "DEAD"):
		var bar_w := 44.0 if archetype == "warden" else 32.0
		var bar_h := 5.0
		var bx := -bar_w * 0.5
		var by := -(radius + 28.0)
		draw_rect(Rect2(bx - 1.5, by - 1.5, bar_w + 3.0, bar_h + 3.0), Color(0.05, 0.05, 0.09, 0.85), true)
		draw_rect(Rect2(bx, by, bar_w, bar_h), Color(0.2, 0.14, 0.18, 0.9), true)
		var ratio_hp := clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(bx, by, bar_w * ratio_hp, bar_h), col, true)
