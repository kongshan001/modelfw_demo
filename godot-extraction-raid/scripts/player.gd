extends CharacterBody2D
## 回收员：WASD 移动、鼠标瞄准、左键 hitscan 射击（弹匣/换弹）、Shift 冲刺。
## 只负责自身输入/碰撞/绘制；命中反馈由 main 通过 fired 信号接线。

signal fired(from: Vector2, to: Vector2, hit_kind: String)
signal hurt(amount: float)
signal died()
signal dashed(from: Vector2, dir: Vector2)
signal reload_started()
signal reloaded()
signal notify(text: String, color: Color)

const MAX_HP := 100.0
const MOVE_SPEED := 212.0
const DASH_SPEED := 560.0
const DASH_TIME := 0.16
const DASH_COOLDOWN := 1.0
const DASH_INVULN := 0.18
const HIT_INVULN := 0.40
const MAG_SIZE := 12
const RESERVE_START := 84
const FIRE_INTERVAL := 0.135
const RELOAD_TIME := 1.25
const HITSCAN_RANGE := 980.0
const RADIUS := 11.0
const INK := Color("14131f")

var max_hp := MAX_HP
var hp := MAX_HP
var damage := 17.0
var mag := MAG_SIZE
var reserve := RESERVE_START
var reloading := false
var reload_t := 0.0
var fire_cooldown := 0.0
var recoil := 0.0
var aim_dir := Vector2.RIGHT
var dash_t := 0.0
var dash_cd := 0.0
var dash_dir := Vector2.RIGHT
var invuln := 0.0
var dead := false
var flashlight_on := true
var control_enabled := true
var demo_god := false
var hit_flash := 0.0
var muzzle_flash := 0.0
var walk_phase := 0.0
var knock := Vector2.ZERO
var aim_override := Vector2.ZERO
var use_aim_override := false
var ghosts: Array = []
var _ghost_t := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	z_index = 3
	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)


func _physics_process(delta: float) -> void:
	if fire_cooldown > 0.0:
		fire_cooldown = maxf(0.0, fire_cooldown - delta)
	if invuln > 0.0:
		invuln = maxf(0.0, invuln - delta)
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta)
	if muzzle_flash > 0.0:
		muzzle_flash = maxf(0.0, muzzle_flash - delta)
	recoil = maxf(0.0, recoil - delta * 7.5)
	if dash_cd > 0.0:
		dash_cd = maxf(0.0, dash_cd - delta)
	if reloading:
		reload_t += delta
		if reload_t >= RELOAD_TIME:
			var need := MAG_SIZE - mag
			var take := mini(need, reserve)
			mag += take
			reserve -= take
			reloading = false
			reload_t = 0.0
			reloaded.emit()
	for i in range(ghosts.size() - 1, -1, -1):
		ghosts[i]["life"] = float(ghosts[i]["life"]) - delta
		if float(ghosts[i]["life"]) <= 0.0:
			ghosts.remove_at(i)
	_update_aim()
	if dead:
		velocity = Vector2.ZERO
		queue_redraw()
		return
	if not control_enabled:
		velocity = Vector2.ZERO
		if knock.length_squared() > 4.0:
			velocity = knock
			knock *= maxf(0.0, 1.0 - 9.0 * delta)
			move_and_slide()
		queue_redraw()
		return
	var input_dir := _read_move_input()
	if Input.is_physical_key_pressed(KEY_SHIFT) and input_dir != Vector2.ZERO and dash_cd <= 0.0 and dash_t <= 0.0:
		dash_t = DASH_TIME
		dash_cd = DASH_COOLDOWN
		dash_dir = input_dir.normalized()
		invuln = maxf(invuln, DASH_INVULN)
		dashed.emit(global_position, dash_dir)
	if dash_t > 0.0:
		dash_t -= delta
		velocity = dash_dir * DASH_SPEED
		_ghost_t += delta
		if _ghost_t >= 0.028:
			_ghost_t = 0.0
			ghosts.append({"pos": global_position, "angle": aim_dir.angle(), "life": 0.22})
	else:
		velocity = input_dir * MOVE_SPEED
	if knock.length_squared() > 4.0:
		velocity += knock
		knock *= maxf(0.0, 1.0 - 9.0 * delta)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not get_tree().paused:
		try_fire()
	move_and_slide()
	if input_dir != Vector2.ZERO:
		walk_phase += delta * 11.0
	queue_redraw()


func _read_move_input() -> Vector2:
	var dir := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		dir.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		dir.y += 1.0
	if dir.length_squared() > 0.0:
		return dir.normalized()
	return Vector2.ZERO


func _update_aim() -> void:
	if use_aim_override:
		var d := aim_override - global_position
		if d.length_squared() > 0.01:
			aim_dir = d.normalized()
	else:
		var m := get_global_mouse_position()
		var d2 := m - global_position
		if d2.length_squared() > 0.01:
			aim_dir = d2.normalized()


func try_fire() -> bool:
	if dead or not control_enabled or reloading or fire_cooldown > 0.0:
		return false
	if mag <= 0:
		if reserve > 0:
			start_reload()
		else:
			notify.emit("弹药耗尽", Color("ff6b5e"))
		return false
	mag -= 1
	fire_cooldown = FIRE_INTERVAL
	recoil = 1.0
	muzzle_flash = 0.075
	_fire_hitscan()
	return true


func _fire_hitscan() -> void:
	var from := global_position + aim_dir * 16.0
	var to := from + aim_dir * HITSCAN_RANGE
	var hit_kind := "none"
	var space := get_world_2d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters2D.create(from, to, 1 | 4)
		q.exclude = [get_rid()]
		var res := space.intersect_ray(q)
		if not res.is_empty():
			to = res["position"]
			var col = res["collider"]
			if col != null and col.has_method("take_damage"):
				hit_kind = "enemy"
				col.take_damage(damage, aim_dir, global_position)
			else:
				hit_kind = "wall"
	fired.emit(from, to, hit_kind)


func start_reload() -> bool:
	if dead or reloading or mag >= MAG_SIZE or reserve <= 0:
		return false
	reloading = true
	reload_t = 0.0
	reload_started.emit()
	return true


func take_damage(amount: float, dir := Vector2.ZERO, _from := Vector2.ZERO) -> void:
	if dead or demo_god or invuln > 0.0:
		return
	hp = maxf(0.0, hp - amount)
	invuln = HIT_INVULN
	hit_flash = 0.14
	if dir.length_squared() > 0.001:
		knock = dir.normalized() * 170.0
	hurt.emit(amount)
	if hp <= 0.0:
		dead = true
		reloading = false
		died.emit()


func heal(amount: float) -> float:
	if dead or amount <= 0.0:
		return 0.0
	var before := hp
	hp = minf(max_hp, hp + amount)
	return hp - before


func demo_aim_at(point: Vector2) -> void:
	use_aim_override = true
	aim_override = point
	_update_aim()


func demo_clear_aim() -> void:
	use_aim_override = false


func demo_fire_at(point: Vector2) -> bool:
	use_aim_override = true
	aim_override = point
	_update_aim()
	fire_cooldown = 0.0
	return try_fire()


func demo_move_to(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	knock = Vector2.ZERO


func _poly(pts: PackedVector2Array, fill: Color, outline := INK, width := 2.0) -> void:
	draw_colored_polygon(pts, fill)
	if width > 0.0:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, outline, width, true)


func _draw() -> void:
	# 影子（不随朝向旋转）
	draw_set_transform(Vector2(4, 7), 0.0, Vector2(1.0, 0.72))
	draw_circle(Vector2.ZERO, 13.0, Color(0, 0, 0, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if dead:
		draw_circle(Vector2.ZERO, 10.0, Color(0.95, 0.92, 0.85, 0.5))
		return
	# 冲刺残影
	for g in ghosts:
		var ga := float(g["life"]) / 0.22
		draw_circle((g["pos"] as Vector2) - global_position, 11.0, Color(0.37, 0.89, 0.75, 0.22 * ga))
	draw_set_transform(Vector2.ZERO, aim_dir.angle(), Vector2.ONE)
	var kick := -recoil * 3.5
	var swing := 0.0
	if velocity.length() > 20.0 and dash_t <= 0.0:
		swing = sin(walk_phase) * 4.0
	# 腿
	draw_circle(Vector2(-3, -6 + swing * 0.5), 4.5, Color("2a2942"))
	draw_circle(Vector2(-3, 6 - swing * 0.5), 4.5, Color("2a2942"))
	# 背包
	_poly(PackedVector2Array([Vector2(-14, -6), Vector2(-7, -8), Vector2(-7, 8), Vector2(-14, 6)]), Color("2b8f86"))
	# 手臂
	draw_circle(Vector2(4, -9), 4.6, Color("e4d9c4"))
	draw_circle(Vector2(9, -1), 4.4, Color("e4d9c4"))
	# 躯干
	_poly(PackedVector2Array([
		Vector2(-8, -10), Vector2(5, -11), Vector2(11, -6), Vector2(11, 6),
		Vector2(5, 11), Vector2(-8, 10), Vector2(-10, 5), Vector2(-10, -5),
	]), Color("f2ead8"))
	_poly(PackedVector2Array([Vector2(-1, -6), Vector2(4, -6), Vector2(4, 6), Vector2(-1, 6)]), Color("5fe3c0"), INK, 0.0)
	# 头
	draw_circle(Vector2(3, 0), 7.0, Color("f7efdf"))
	draw_arc(Vector2(3, 0), 7.0, 0, TAU, 22, INK, 2.0, true)
	draw_line(Vector2(6, -5.5), Vector2(7.5, 5.5), Color("1d1c2e"), 3.0, true)
	draw_circle(Vector2(8.5, 0), 2.2, Color("5fe3c0"))
	# 脉冲发射器
	var gun_x := 8.0 + kick
	_poly(PackedVector2Array([
		Vector2(gun_x, -3.2), Vector2(gun_x + 18, -3.2), Vector2(gun_x + 21, -1.5),
		Vector2(gun_x + 21, 1.5), Vector2(gun_x + 18, 3.2), Vector2(gun_x, 3.2),
	]), Color("2c2d47"))
	draw_rect(Rect2(gun_x + 14, -1.4, 5, 2.8), Color("5fe3c0"), true)
	if flashlight_on:
		draw_circle(Vector2(gun_x + 21.5, 0), 2.6, Color("ffe4b0"))
		draw_arc(Vector2(gun_x + 21.5, 0), 4.2, 0, TAU, 12, Color(1.0, 0.86, 0.64, 0.35), 1.2, true)
	# 枪口焰
	if muzzle_flash > 0.0:
		var mf := clampf(muzzle_flash / 0.075, 0.0, 1.0)
		var tip := Vector2(gun_x + 22, 0)
		draw_colored_polygon(PackedVector2Array([
			tip, tip + Vector2(15.0 * mf, 0), tip + Vector2(5.0, -5.0 * mf),
		]), Color(1.0, 0.95, 0.8, 0.9 * mf))
		draw_colored_polygon(PackedVector2Array([
			tip, tip + Vector2(17.0 * mf, 0), tip + Vector2(5.0, 5.0 * mf),
		]), Color(0.37, 0.89, 0.75, 0.9 * mf))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# 换弹进度环
	if reloading:
		var ratio := clampf(reload_t / RELOAD_TIME, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 22.0, -PI * 0.5, -PI * 0.5 + TAU, 32, Color(0, 0, 0, 0.5), 5.0, true)
		draw_arc(Vector2.ZERO, 22.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 32, Color("5fe3c0"), 4.0, true)
	# 受击 / 无敌反馈
	if hit_flash > 0.0:
		draw_arc(Vector2.ZERO, 16.0, 0, TAU, 24, Color(1, 1, 1, hit_flash / 0.14 * 0.8), 3.0, true)
	elif invuln > 0.0 and dash_t <= 0.0:
		draw_arc(Vector2.ZERO, 16.0, 0, TAU, 24, Color(0.37, 0.89, 0.75, 0.35), 2.0, true)
